-- 0544: take a load back (docs/design/start-your-district.md).
--
-- The first file is often the wrong file. While a file loads, every row it adds, changes or removes is written down with what
-- was there before, and the load can be taken back whole for as long as the district keeps loads (load_keep_days). It is
-- refused when anything has been changed or built on it since, and for money, pay, grades and other official records, which
-- are corrected and never erased. The copies of what was there before are erased when the time is up.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'undo a load: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create table load_changes (
  id bigserial primary key, load uuid not null, tbl text not null, op "char" not null, key_ jsonb not null,
  before_ jsonb, after_ text,          -- what was there (for a change or a removal), and a fingerprint of what the load left
  at timestamptz not null default now(), org_id uuid not null default current_org() references organizations(id) on delete cascade
);
create index load_changes_load on load_changes (load, id);
select _org_table('load_changes');
revoke all on load_changes from anon, authenticated;
alter table import_batches add column undone_at timestamptz, add column undone_by uuid references people(id) on delete set null deferrable;
alter table import_kinds add column no_undo text;     -- why a load of this kind is corrected, never taken back
update import_kinds set no_undo = 'It is money or pay, which is corrected with an entry and never erased.' where kind in ('opening_balances', 'open_invoices', 'open_purchase_orders', 'open_order_lines', 'capital_assets', 'old_trial_balance', 'history_summaries', 'bank_statement_lines', 'utility_bill_payments',
  'payroll_ytd', 'payroll_hours', 'payroll_register', 'payroll_people', 'pay_rates', 'pay_stubs', 'rental_payments', 'time_punches', 'leave_balances', 'journal_templates', 'vendor_bank_details', 'pay_app_payments', 'project_spending', 'person_deductions', 'bond_sales');
update import_kinds set no_undo = 'It is part of an official record, which is corrected and never erased.' where kind in ('past_credits', 'period_grades', 'attendance_history', 'records_requests', 'elevate_past_appraisals', 'credentials', 'clearances', 'registry_checks', 'training_records');

create function _load_change() returns trigger language plpgsql security definer set search_path = public as $$
declare o jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end; w jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
begin
  if o is not distinct from w then return null; end if;
  insert into load_changes (load, tbl, op, key_, before_, after_, org_id)
    select current_setting('k12.load')::uuid, tg_table_name, left(tg_op, 1)::"char", (select jsonb_object_agg(k, coalesce(w, o) -> k) from unnest(tg_argv) k), o, md5(w::text), (coalesce(w, o) ->> 'org_id')::uuid;
  return null;
end $$;
do $do$ declare t record; begin
  for t in select c.relname, (select string_agg(quote_literal(a.attname), ', ' order by u.o) from unnest(k.conkey) with ordinality u(n, o) join pg_attribute a on a.attrelid = c.oid and a.attnum = u.n) keys
             from pg_class c join pg_constraint k on k.conrelid = c.oid and k.contype = 'p' where c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
              and exists (select 1 from pg_attribute x where x.attrelid = c.oid and x.attname = 'org_id' and not x.attisdropped)
              -- records of what happened stay, whatever is taken back
              and c.relname !~ '(_log|_outbox|_events)$' and c.relname not in ('events', 'event_inbox', 'notifications', 'load_changes', 'load_jobs', 'load_rows', 'import_batches', 'hand_overs', 'setup_tasks', 'setup_open', 'setup_matches', 'stacks_off', 'user_org', 'org_members', 'org_stacks', 'account_hats') loop
    execute format('create trigger z_load_change after insert or update or delete on %I for each row when (coalesce(current_setting(''k12.load'', true), '''') <> '''') execute function _load_change(%s)', t.relname, t.keys);
  end loop;
end $do$;

create function _undo_window() returns interval language sql stable security definer set search_path = public as $$
  select make_interval(days => coalesce((select (value #>> '{}')::int from settings where key = 'load_keep_days'), 14)) $$;
-- Why a load cannot be taken back now, or null when it can
create function _undo_blocked(p_batch uuid) returns text language plpgsql stable security definer set search_path = public as $$
declare b import_batches; w text;
begin
  select * into b from import_batches where id = p_batch;
  if b.id is null or b.status <> 'Committed' then return 'Nothing from that file was loaded.'; end if;
  if b.undone_at is not null then return 'That load was already taken back.'; end if;
  if b.created_by is distinct from current_person_id() and not _may_set_up() then return 'Whoever loaded it, or a System Architect, takes a load back.'; end if;
  select no_undo into w from import_kinds where kind = b.kind; if w is not null then return w; end if;
  if b.created_at < now() - _undo_window() then return 'The time to take this load back has passed.'; end if;
  if not exists (select 1 from load_changes where load = p_batch) then return 'This load changed nothing, or was made before loads could be taken back.'; end if;
  return null;
end $$;

create function undo_load(p_batch uuid, p_do boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare why text := _undo_blocked(p_batch); c record; n int := 0; cur text; w text; cols text; fk record; cnt int; b import_batches;
begin
  if why is not null then return refuse('core.import.undo', why, p_batch::text); end if;
  select * into b from import_batches where id = p_batch for update;
  select count(*) into cnt from load_changes where load = p_batch;
  -- Anything that points at a row this load added, and is not itself part of the load, was built on it
  for fk in select k.conrelid::regclass::text ref_tbl, r.relname as from_tbl, a.attname as ref_col, t.attname as key_col from pg_constraint k join pg_class r on r.oid = k.confrelid
              join lateral (select x.attname from unnest(k.conkey) u(n) join pg_attribute x on x.attrelid = k.conrelid and x.attnum = u.n where x.attname <> 'org_id') a on true
              join lateral (select x.attname from unnest(k.confkey) u(n) join pg_attribute x on x.attrelid = k.confrelid and x.attnum = u.n where x.attname <> 'org_id') t on true
             where k.contype = 'f' and r.relname in (select distinct tbl from load_changes where load = p_batch and op = 'I') and (select count(*) from unnest(k.conkey) u(n) join pg_attribute x on x.attrelid = k.conrelid and x.attnum = u.n where x.attname <> 'org_id') = 1
               and k.conrelid::regclass::text !~ '(_log|_outbox|_events)$' and k.conrelid::regclass::text not in ('events', 'load_changes', 'import_batches', 'notifications') loop
    execute format('select count(*) from %1$s r where r.%2$I::text in (select key_ ->> %3$L from load_changes where load = $1 and tbl = %4$L and op = ''I'')
        and not exists (select 1 from load_changes m where m.load = $1 and m.tbl = %5$L and to_jsonb(r) @> m.key_)', fk.ref_tbl, fk.ref_col, fk.key_col, fk.from_tbl, fk.ref_tbl) into n using p_batch;
    if n > 0 then return refuse('core.import.undo', format('Something has been built on this load since (%s in %s). Fix the rows instead, or remove what was built first.', n, replace(fk.ref_tbl, '_', ' ')), p_batch::text); end if;
  end loop;
  if not p_do then return jsonb_build_object('allowed', true, 'changes', cnt, 'file', b.filename, 'at', b.created_at); end if;
  begin
    set constraints all deferred;
    -- a row touched several times goes back in one step: from how the load left it to how the load found it
    for c in select l.*, (select string_agg(format('t.%I::text = %L', k, l.key_ ->> k), ' and ') from jsonb_object_keys(l.key_) k) cond
               from (select tbl, key_, min(id) id, (array_agg(op order by id))[1] first_, (array_agg(before_ order by id))[1] before_, (array_agg(op order by id desc))[1] last_, (array_agg(after_ order by id desc))[1] after_
                       from load_changes where load = p_batch group by tbl, key_) l where not (first_ = 'I' and last_ = 'D') order by id desc loop
      execute format('select md5(to_jsonb(t)::text) from %I t where %s', c.tbl, c.cond) into cur;
      if cur is distinct from (case when c.last_ <> 'D' then c.after_ end) then raise exception 'k12_undo:A row of this load has been changed since. Taking the load back would lose that change.'; end if;
      if c.first_ = 'I' then execute format('delete from %I t where %s', c.tbl, c.cond); continue; end if;
      select string_agg(quote_ident(attname), ', ' order by attnum) into cols from pg_attribute where attrelid = c.tbl::regclass and attnum > 0 and not attisdropped and attgenerated = '';
      if c.last_ = 'D' then execute format('insert into %1$I (%2$s) select %2$s from jsonb_populate_record(null::%1$I, $1)', c.tbl, cols) using c.before_;
      else execute format('update %1$I t set (%2$s) = (select %2$s from jsonb_populate_record(null::%1$I, $1)) where %3$s', c.tbl, cols, c.cond) using c.before_; end if;
    end loop;
    set constraints all immediate;
  exception when others then
    w := case when sqlerrm like 'k12_undo:%' then substr(sqlerrm, 10) when sqlstate = '23503' then 'Something has been built on this load since. Fix the rows instead.' else 'Part of this load is on a record that can''t be erased. Correct the rows instead.' end;
    return refuse('core.import.undo', w, p_batch::text);
  end;
  update import_batches set undone_at = now(), undone_by = current_person_id() where id = p_batch;
  delete from load_changes where load = p_batch;
  perform write_audit('core.import.undo', 'Allowed', format('%s: %s changes taken back', b.kind, cnt));
  perform _publish('core.import.undone', jsonb_build_object('kind', b.kind, 'batch', p_batch), null);
  return jsonb_build_object('allowed', true, 'undone', cnt);
end $$;

-- The files a person loaded lately (an architect: everyone's), and whether each can be taken back
create function recent_loads(p_kinds text[] default null) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'kind', b.kind, 'title', k.title, 'file', b.filename, 'rows', b.row_count, 'at', b.created_at, 'by', p.full_name, 'undone_at', b.undone_at, 'why_not', _undo_blocked(b.id)) order by b.created_at desc), '[]')
    from (select * from import_batches where status = 'Committed' and current_person_id() is not null and (created_by = current_person_id() or _may_set_up()) and (p_kinds is null or kind = any (p_kinds)) order by created_at desc limit 40) b
    join import_kinds k on k.kind = b.kind left join people p on p.id = b.created_by $$;

do $do$ begin
  perform pg_temp.swap('_forget_loads(uuid)', E'\nbegin\n', E'\nbegin\n  delete from load_changes where org_id = p_org and at < now() - _undo_window();   -- the copies of what was there before (0544)\n');
end $do$;
select _hand_functions_to_app();
