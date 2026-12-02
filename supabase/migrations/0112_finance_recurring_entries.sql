-- 0112 BF-08 (second part): recurring journal entries.
--
-- Some entries are the same every month: a lease reclassified, a transfer between accounts. A district keys them
-- from memory, and the month they are forgotten is the month the books are wrong. A template holds the entry
-- once; the system drafts it for each month and the month-end checklist says when one has not been posted.
--
-- A template never posts anything. Drafting writes a draft through create_journal_entry, so the same authority,
-- the same per-fund balance rule and the same "someone else posts it" apply as to an entry typed by hand.
--
-- Retention: a template is a setup record, not a journal. Its classification has not been looked up in the TSLAC
-- schedules: UNVERIFIED -- LEGAL REVIEW REQUIRED. It gets the legal-hold guard now, as 0104 did for receipts.

create sequence if not exists jt_seq start 1;

create table journal_templates (
  id           text primary key default 'JT-' || nextval('jt_seq'),
  name         text not null,
  description  text,
  day_of_month int not null default 1 check (day_of_month between 1 and 31),
  lines        jsonb not null default '[]',             -- [{account (key), debit, credit, memo}], as create_journal_entry takes them
  active       boolean not null default true,
  created_by   uuid references people(id),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
select _org_table('journal_templates');
select _legal_hold_guard_on('journal_templates');
alter table journal_templates drop constraint journal_templates_pkey;
alter table journal_templates add primary key (org_id, id);
create unique index journal_templates_name on journal_templates (org_id, lower(name));
create policy journal_templates_staff on journal_templates for select to authenticated using ((select finance_staff()));

-- Does a set of lines balance in every fund? The fund is the account's own, as it is in the journal.
create or replace function _template_unbalanced(p_lines jsonb) returns text
language sql stable security definer set search_path = public as $$
  select string_agg(format('fund %s is off by %s', f.fund, to_char(abs(f.d), 'FM999,999,990.00')), '; ' order by f.fund)
    from (select r.data -> 'fasrg' ->> 'fund' as fund,
                 sum(coalesce((l ->> 'debit')::numeric, 0) - coalesce((l ->> 'credit')::numeric, 0)) as d
            from jsonb_array_elements(p_lines) l
            join records r on r.kind = 'account_code' and r.key = l ->> 'account' and r.org_id = current_org()
           group by 1) f
   where f.d <> 0
$$;
revoke all on function _template_unbalanced(jsonb) from public, anon, authenticated;

create or replace function save_journal_template(p_name text, p_description text, p_day_of_month int, p_lines jsonb, p_active boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; tid text; bad text; missing text;
begin
  a := authorize('finance.journal.enter', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_name), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Give the recurring entry a name. It becomes the description of each month''s entry.');
  end if;
  if p_day_of_month is null or p_day_of_month not between 1 and 31 then
    return jsonb_build_object('allowed', false, 'reason', 'The day of the month is a number from 1 to 31. In a shorter month the entry is dated the last day.');
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'A recurring entry needs at least one line.');
  end if;
  select string_agg(distinct l ->> 'account', ', ') into missing
    from jsonb_array_elements(p_lines) l
   where not exists (select 1 from records r where r.kind = 'account_code' and r.key = l ->> 'account' and r.org_id = current_org());
  if missing is not null then
    return refuse('finance.journal.enter', format('There is no account %s. Add it on Chart of accounts first.', missing), p_name);
  end if;

  insert into journal_templates (name, description, day_of_month, lines, active, created_by)
    values (trim(p_name), nullif(trim(p_description), ''), p_day_of_month, p_lines, coalesce(p_active, true), current_person_id())
  on conflict (org_id, lower(name)) do update
    set description = excluded.description, day_of_month = excluded.day_of_month, lines = excluded.lines,
        active = excluded.active, updated_at = now()
  returning id into tid;
  bad := _template_unbalanced(p_lines);
  perform write_audit('finance.journal.template', 'Allowed', format('%s saved: %s', tid, trim(p_name)));
  return a || jsonb_build_object('id', tid, 'balanced', bad is null, 'reason_unbalanced', bad);
end $$;

create or replace function set_journal_template_active(p_template text, p_active boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('finance.journal.enter', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  update journal_templates set active = p_active, updated_at = now() where id = p_template;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no recurring entry %s.', p_template)); end if;
  perform write_audit('finance.journal.template', 'Allowed', format('%s switched %s', p_template, case when p_active then 'on' else 'off' end));
  return a || jsonb_build_object('id', p_template, 'active', p_active);
end $$;

-- One line at a time, for the importer: a file has a row per line, and the template is whole when its rows are in.
create or replace function add_journal_template_line(p_name text, p_day_of_month int, p_description text,
  p_account text, p_debit numeric, p_credit numeric, p_memo text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare cur journal_templates; line jsonb;
begin
  select * into cur from journal_templates where lower(name) = lower(trim(p_name));
  line := jsonb_strip_nulls(jsonb_build_object('account', p_account, 'debit', nullif(p_debit, 0), 'credit', nullif(p_credit, 0), 'memo', p_memo));
  return save_journal_template(p_name, coalesce(p_description, cur.description), coalesce(p_day_of_month, cur.day_of_month, 1),
           coalesce(cur.lines, '[]'::jsonb) || jsonb_build_array(line), coalesce(cur.active, true));
end $$;

-- Which active templates have no entry in the books for a month.
create or replace function recurring_not_posted(p_month date)
returns table (template text, name text)
language sql stable security definer set search_path = public as $$
  select t.id, t.name from journal_templates t
   where t.org_id = current_org() and t.active
     and not exists (select 1 from journal_entries e
                      where e.source = t.id and e.period = date_trunc('month', p_month)::date and journal_in_books(e.status))
   order by t.name
$$;
revoke all on function recurring_not_posted(date) from public, anon;

-- Draft every active template that has no entry yet for the month, draft or posted. Nothing is posted here.
create or replace function draft_recurring_entries(p_month date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; m date := date_trunc('month', p_month)::date; z date := (date_trunc('month', p_month) + interval '1 month - 1 day')::date;
  t record; r jsonb; made text[] := '{}';
begin
  a := authorize('finance.journal.enter', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  for t in select * from journal_templates x where x.active
            and not exists (select 1 from journal_entries e where e.source = x.id and e.period = m)
            order by x.name loop
    r := create_journal_entry(least(m + (t.day_of_month - 1), z), t.name, t.lines, t.id);
    if (r ->> 'allowed')::boolean then made := made || (r ->> 'id'); end if;
  end loop;
  return a || jsonb_build_object('drafted', coalesce(array_length(made, 1), 0), 'entries', to_jsonb(made), 'month', m);
end $$;

-- ---------------------------------------------------------------- the checklist and the district's list

do $$ declare d text; begin
  d := pg_get_functiondef('period_checklist'::regproc);
  if position('recurring_not_posted' in d) = 0 then
    d := replace(d, $x$'bank_accounts_unreconciled', (select count(*) from bank_accounts_unreconciled((select a from m))),$x$,
                    $x$'bank_accounts_unreconciled', (select count(*) from bank_accounts_unreconciled((select a from m))),
    'recurring_not_posted', (select count(*) from recurring_not_posted((select a from m))),$x$);
    execute d;
  end if;
  d := pg_get_functiondef('period_blockers'::regproc);
  if position('recurring_not_posted' in d) = 0 then
    d := replace(d, $x$    union all
    select 'payables_out_of_tie',$x$, $x$    union all
    select 'recurring_not_posted', (c.j ->> 'recurring_not_posted')::numeric,
           format('%s recurring %s for %s not posted: %s. Draft %s on the Journal screen, then someone else posts %s.',
                  c.j ->> 'recurring_not_posted', case when (c.j ->> 'recurring_not_posted')::int = 1 then 'entry is' else 'entries are' end,
                  to_char(m.a, 'FMMonth YYYY'), (select string_agg(x.name, ', ') from recurring_not_posted(m.a) x),
                  case when (c.j ->> 'recurring_not_posted')::int = 1 then 'it' else 'them' end,
                  case when (c.j ->> 'recurring_not_posted')::int = 1 then 'it' else 'them' end),
           'journal' from c, m where (c.j ->> 'recurring_not_posted')::int > 0
    union all
    select 'payables_out_of_tie',$x$);
    execute d;
  end if;
end $$;

update settings set options = options || '["recurring_not_posted"]'::jsonb
 where key = 'month_close_blockers' and not options ? 'recurring_not_posted';

-- ---------------------------------------------------------------- bulk load

do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''journal_templates''' in d) = 0 then
    d := replace(d, $x$  when 'account_codes' then$x$, $x$  when 'journal_templates' then
    perform _ok(add_journal_template_line(_cell(r,'name'), nullif(_cell(r,'day_of_month'), '')::int, _cell(r,'description'),
      _cell(r,'account'), nullif(_cell(r,'debit'), '')::numeric, nullif(_cell(r,'credit'), '')::numeric, _cell(r,'memo')));
    return 'Added a line to recurring entry ' || _cell(r,'name');
  when 'account_codes' then$x$);
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('journal_templates', 'Recurring journal entries', 'Entries that repeat every month, one row per line. Rows with the same name make one entry. The system drafts it each month and someone else posts it; nothing is posted by loading this file.', 'Accounts Payable (Specialist and above)', '[{"name": "name", "required": true, "type": "text", "help": "The entry''s name. It becomes the description of each month''s entry.", "example": "Monthly copier lease"}, {"name": "day_of_month", "required": false, "type": "number", "help": "1 to 31. In a shorter month the entry is dated the last day. Defaults to 1.", "example": "1"}, {"name": "description", "required": false, "type": "text", "help": "What it is for.", "example": "Reclassify the copier lease to instruction"}, {"name": "account", "required": true, "type": "text", "help": "The key of the account this line posts to.", "example": "199-11-6269.00-101"}, {"name": "debit", "required": false, "type": "number", "help": "Fill in debit or credit, not both.", "example": "400.00"}, {"name": "credit", "required": false, "type": "number", "help": "", "example": ""}, {"name": "memo", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 8)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
