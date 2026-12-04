-- 0145 Wave 1, Phase C: SR-02 collections, runs and sign-off; SR-03 checks and "would fail today".
-- (docs/work-orders/2026-12-03-money-and-people-loop.md; decision 0003, G3 and G5.)
--
-- A Core service, not a stack. A collection (a state submission) lists its feeds: each a report_feed registered by the
-- stack that owns the rows (0144), and the department that signs that part. Core builds a run from the feeds, checks
-- it against the collection's rules, collects one signature per part, seals the file with its hash and records the
-- agency's receipt. Core never reads a stack's table.
--
--   Draft -> Checked (built and checked) -> Signed (every part signed) -> Sealed (file stored with its hash) -> Submitted
--
-- WHO SIGNS (G5): no new authority level. A part is signed by a Manager or above in the department that feeds it (or
-- the chief over it), never by whoever built the run. Sealing and submitting take a Manager or above, never the builder.
--
-- NO STATE LAYOUT IS LOADED. A collection, its record types, code tables and rules are loaded only from the agency's
-- own published standards (R-01, TEA's Texas Education Data Standards), and R-01 is not supplied. This migration
-- builds the machinery and loads no collection: Core › Reporting says "Layout not loaded. Pause and confirm."
-- (SR-04, No file). The tests prove it with a fixture collection that exists only in the test.
--
-- SR-03. Rules are data: required, code (the value is in one of the collection's code tables), pattern, max_length.
-- A state rule (report_rules) exists only if it was loaded from R-01, and an error blocks sealing. A district's own
-- check (local_report_rules) is labelled "District check" and only ever warns. report_check_today() rebuilds the rows
-- the way a run would and keeps report_findings current: a finding closes on its own when its record is fixed.
--
-- Retention: a sealed state submission is a district record. Its retention series is not read from the knowledge base
-- here: UNVERIFIED — LEGAL REVIEW REQUIRED. Runs and files carry the legal hold guard and are never deleted by a function.

insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('core.report.build',  null::text, 2, 'Staff: build and check a state report run'),
  ('core.report.sign',   'Manager', null::int, 'A Manager or above in the department that feeds a part signs that part (never the builder)'),
  ('core.report.seal',   'Manager', null, 'A Manager or above seals a fully signed run (never the builder)'),
  ('core.report.submit', 'Manager', null, 'A Manager or above records the agency''s receipt for a sealed run'),
  ('core.report.rule',   'Manager', null, 'A Manager or above adds a district check (it only warns)')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

-- ------------------------------------------------------------------ global: what a collection is (from R-01 only)
create table report_collections (
  id             text primary key check (id ~ '^[a-z0-9_]+$'),
  name           text not null,
  agency         text not null,
  layout_version text not null,
  source_id      text not null,             -- the row in the source pack it was read from (R-01, P-03, ...)
  verified       date,                      -- the date the source was read; null renders "Pause and confirm"
  formatter      regprocedure,              -- f(p_run uuid) returns text; null = one JSON object per line
  fixture        boolean not null default false   -- tests only: never listed, never in the nightly check
);
create table report_collection_feeds (
  collection     text not null references report_collections(id) on delete cascade,
  feed_key       text not null,             -- a report_feed in core_providers
  department_work text not null,            -- a key of the departments setting (dept_for) or an org unit id
  label          text not null,
  primary key (collection, feed_key)
);
create table report_record_types (
  collection  text not null references report_collections(id) on delete cascade,
  record_type text not null,
  label       text not null,
  fields      jsonb not null default '[]',
  primary key (collection, record_type)
);
create table report_code_tables (
  collection text not null references report_collections(id) on delete cascade,
  code_table text not null,
  code       text not null,
  label      text not null,
  primary key (collection, code_table, code)
);
create table report_rules (
  id          text primary key,
  collection  text not null references report_collections(id) on delete cascade,
  record_type text not null,
  severity    text not null check (severity in ('error', 'warning')),
  check_kind  text not null check (check_kind in ('required', 'code', 'pattern', 'max_length')),
  field       text not null,
  arg         text,                          -- code table, pattern or length
  message     text not null,
  source_ref  text not null                  -- section and page in the source file
);
do $$ declare t text; begin
  foreach t in array array['report_collections', 'report_collection_feeds', 'report_record_types', 'report_code_tables', 'report_rules'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (true)', t || '_read', t);
    execute format('grant select on %I to authenticated, k12_app', t);
  end loop;
end $$;

-- ------------------------------------------------------------------ per district: runs, signatures, files, findings
create table report_runs (
  id           uuid primary key default gen_random_uuid(),
  collection   text not null references report_collections(id),
  as_of        date not null,
  status       text not null default 'Draft' check (status in ('Draft', 'Checked', 'Signed', 'Sealed', 'Submitted')),
  built_by     uuid references people(id),
  built_at     timestamptz not null default now(),
  sealed_by    uuid references people(id),
  sealed_at    timestamptz,
  sha256       text check (sha256 ~ '^[0-9a-f]{64}$'),
  document     uuid references documents(id),
  submitted_by uuid references people(id),
  submitted_at timestamptz,
  receipt      text
);
create table report_run_rows (
  run         uuid not null references report_runs(id),
  feed_key    text not null,
  record_type text not null,
  record_key  text not null,
  source_ref  text,
  data        jsonb not null default '{}'
);
create table report_signoffs (
  run        uuid not null references report_runs(id),
  feed_key   text not null,
  department text not null,
  signed_by  uuid not null references people(id),
  signed_at  timestamptz not null default now(),
  primary key (run, feed_key)
);
create table report_files (
  run        uuid primary key references report_runs(id),
  content    text not null,
  sha256     text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  created_at timestamptz not null default now()
);
create table local_report_rules (
  id          text not null,
  collection  text not null references report_collections(id),
  record_type text not null,
  check_kind  text not null check (check_kind in ('required', 'code', 'pattern', 'max_length')),
  field       text not null,
  arg         text,
  message     text not null,
  saved_by    uuid references people(id),
  saved_at    timestamptz not null default now()
);
create table report_findings (
  id          bigserial primary key,
  run         uuid references report_runs(id),      -- null: the daily "would fail today" check
  collection  text not null references report_collections(id),
  rule_id     text not null,
  rule_source text not null check (rule_source in ('state', 'district')),
  severity    text not null check (severity in ('error', 'warning')),
  record_type text not null,
  record_key  text not null,
  source_ref  text,                                -- where the record lives in the app, so the line clicks through
  message     text not null,
  opened_at   timestamptz not null default now(),
  closed_at   timestamptz
);
select _org_table(t) from unnest(array['report_runs', 'report_run_rows', 'report_signoffs', 'report_files',
                                       'local_report_rules', 'report_findings']::regclass[]) t;
alter table local_report_rules add primary key (org_id, id);
select _legal_hold_guard_on(t) from unnest(array['report_runs', 'report_run_rows', 'report_signoffs', 'report_files']::regclass[]) t;
create index on report_run_rows (run);
create index on report_findings (collection, closed_at);
create policy report_staff on report_runs for select to authenticated using ((select current_level()) between 1 and 5);
create policy report_staff on report_run_rows for select to authenticated using ((select current_level()) between 1 and 5);
create policy report_staff on report_signoffs for select to authenticated using ((select current_level()) between 1 and 5);
create policy report_staff on report_files for select to authenticated using ((select current_level()) between 1 and 5);
create policy report_staff on local_report_rules for select to authenticated using ((select current_level()) between 1 and 5);
create policy report_staff on report_findings for select to authenticated using ((select current_level()) between 1 and 5);

-- A sealed run is never edited: a change means a new run.
create or replace function _report_sealed_guard() returns trigger language plpgsql security definer set search_path = public as $$
declare st text;
begin
  -- A whole organization being removed (a demo sandbox purge) takes its runs with it; organizations has its own guard.
  if tg_op = 'DELETE' and not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  if tg_table_name = 'report_runs' then
    if old.status in ('Sealed', 'Submitted') and not (old.status = 'Sealed' and new.status = 'Submitted'
         and new.sha256 = old.sha256 and new.collection = old.collection and new.as_of = old.as_of) then
      raise exception 'Run % is sealed and can''t be changed. Build a new run instead.', old.id;
    end if;
    return new;
  end if;
  if tg_table_name = 'report_files' then raise exception 'A sealed file is stored once and never changed.'; end if;
  select status into st from report_runs where id = coalesce(new.run, old.run);
  if st in ('Sealed', 'Submitted') then raise exception 'Run % is sealed and can''t be changed. Build a new run instead.', coalesce(new.run, old.run); end if;
  return coalesce(new, old);
end $$;
create trigger report_sealed_guard before update on report_runs for each row execute function _report_sealed_guard();
create trigger report_sealed_guard before insert or update or delete on report_run_rows for each row execute function _report_sealed_guard();
create trigger report_sealed_guard before insert or update or delete on report_signoffs for each row execute function _report_sealed_guard();
create trigger report_sealed_guard before update or delete on report_files for each row execute function _report_sealed_guard();

-- ------------------------------------------------------------------ the checks (SR-03)
-- Each rule against each row of its record type. Rows: a jsonb array of {record_type, record_key, source_ref, data}.
create or replace function _report_check(p_collection text, p_rows jsonb)
returns table (rule_id text, rule_source text, severity text, record_type text, record_key text, source_ref text, message text)
language sql stable security definer set search_path = public as $$
  with r as (select x ->> 'record_type' rt, x ->> 'record_key' rk, x ->> 'source_ref' sr, x -> 'data' d
               from jsonb_array_elements(coalesce(p_rows, '[]')) x),
  rules as (
    select id, 'state' src, severity, record_type, check_kind, field, arg, message from report_rules where collection = p_collection
    union all
    select id, 'district', 'warning', record_type, check_kind, field, arg, message from local_report_rules where collection = p_collection)
  select q.id, q.src, q.severity, r.rt, r.rk, r.sr, q.message
    from rules q join r on r.rt = q.record_type
   where case q.check_kind
           when 'required' then coalesce(r.d ->> q.field, '') = ''
           when 'code' then coalesce(r.d ->> q.field, '') <> '' and not exists (
                  select 1 from report_code_tables c where c.collection = p_collection and c.code_table = q.arg and c.code = r.d ->> q.field)
           when 'pattern' then coalesce(r.d ->> q.field, '') <> '' and (r.d ->> q.field) !~ q.arg
           when 'max_length' then length(coalesce(r.d ->> q.field, '')) > q.arg::int
         end
$$;

-- Every feed's rows for a collection, as of a date. Refuses when a feed has no registered provider.
create or replace function _report_rows(p_collection text, p_as_of date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f record; out jsonb := '[]'; got jsonb;
begin
  for f in select * from report_collection_feeds where collection = p_collection order by feed_key loop
    got := call_provider('report_feed', f.feed_key, jsonb_build_object('as_of', p_as_of));
    out := out || (select coalesce(jsonb_agg(x || jsonb_build_object('feed_key', f.feed_key)), '[]') from jsonb_array_elements(got) x);
  end loop;
  return out;
end $$;

create or replace function _report_unready(p_collection text) returns text language sql stable security definer set search_path = public as $$
  select case
    when not exists (select 1 from report_collections where id = p_collection) then 'There is no such collection.'
    when not exists (select 1 from report_collection_feeds where collection = p_collection) then 'Layout not loaded. Pause and confirm.'
    when exists (select 1 from report_collection_feeds f where f.collection = p_collection
                  and not exists (select 1 from core_providers p where p.kind = 'report_feed' and p.key = f.feed_key))
      then format('Layout not loaded. Pause and confirm. No stack supplies %s yet.',
                  (select string_agg(f.label, ', ') from report_collection_feeds f where f.collection = p_collection
                     and not exists (select 1 from core_providers p where p.kind = 'report_feed' and p.key = f.feed_key)))
  end
$$;

-- ------------------------------------------------------------------ SR-02 build, sign, seal, submit
create or replace function build_report_run(p_collection text, p_as_of date default current_date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; why text; rid uuid; rows jsonb; n int; errs int; warns int;
begin
  a := authorize('core.report.build');
  if not (a ->> 'allowed')::boolean then return a; end if;
  why := _report_unready(p_collection);
  if why is not null then return refuse('core.report.build', why, p_collection); end if;
  insert into report_runs (collection, as_of, built_by) values (p_collection, coalesce(p_as_of, current_date), current_person_id()) returning id into rid;
  rows := _report_rows(p_collection, coalesce(p_as_of, current_date));
  insert into report_run_rows (run, feed_key, record_type, record_key, source_ref, data)
    select rid, x ->> 'feed_key', x ->> 'record_type', x ->> 'record_key', x ->> 'source_ref', coalesce(x -> 'data', '{}')
      from jsonb_array_elements(rows) x;
  get diagnostics n = row_count;
  insert into report_findings (run, collection, rule_id, rule_source, severity, record_type, record_key, source_ref, message)
    select rid, p_collection, c.rule_id, c.rule_source, c.severity, c.record_type, c.record_key, c.source_ref, c.message
      from _report_check(p_collection, rows) c;
  select count(*) filter (where severity = 'error'), count(*) filter (where severity = 'warning') into errs, warns
    from report_findings where run = rid;
  update report_runs set status = 'Checked' where id = rid;
  perform write_audit('core.report.build', 'Allowed', format('%s as of %s: %s rows, %s errors, %s warnings', p_collection, p_as_of, n, errs, warns));
  return a || jsonb_build_object('id', rid, 'rows', n, 'errors', errs, 'warnings', warns);
end $$;

create or replace function sign_report_part(p_run uuid, p_feed text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r report_runs; f report_collection_feeds; dept text;
begin
  select * into r from report_runs where id = p_run;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such run. Look it up on Core › Reporting.'); end if;
  select * into f from report_collection_feeds where collection = r.collection and feed_key = p_feed;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('%s is not a part of this collection.', p_feed)); end if;
  dept := coalesce(dept_for(f.department_work), f.department_work);
  a := authorize('core.report.sign', dept, null, array[r.built_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.status <> 'Checked' then
    return refuse('core.report.sign', format('This run is %s, so its parts can''t be signed now.', lower(r.status)), p_run::text);
  end if;
  if exists (select 1 from report_signoffs where run = p_run and feed_key = p_feed) then
    return refuse('core.report.sign', format('%s is already signed.', f.label), p_run::text);
  end if;
  insert into report_signoffs (run, feed_key, department, signed_by) values (p_run, p_feed, dept, current_person_id());
  if not exists (select 1 from report_collection_feeds x where x.collection = r.collection
                  and not exists (select 1 from report_signoffs s where s.run = p_run and s.feed_key = x.feed_key)) then
    update report_runs set status = 'Signed' where id = p_run;
  end if;
  perform write_audit('core.report.sign', 'Allowed', format('%s signed for run %s', f.label, p_run));
  return a || jsonb_build_object('id', p_run, 'status', (select status from report_runs where id = p_run));
end $$;

-- The file: the collection's formatter, or one JSON object per line in a fixed order.
create or replace function _report_file(p_run uuid) returns text language plpgsql stable security definer set search_path = public as $$
declare fmt regprocedure; out text;
begin
  select c.formatter into fmt from report_runs r join report_collections c on c.id = r.collection where r.id = p_run;
  if fmt is not null then execute format('select %s($1)', fmt::regproc) into out using p_run; return out; end if;
  return (select string_agg(jsonb_build_object('record_type', record_type, 'record_key', record_key, 'data', data)::text, E'\n'
                            order by record_type, record_key, feed_key)
            from report_run_rows where run = p_run);
end $$;

create or replace function seal_report_run(p_run uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r report_runs; body text; sha text; d jsonb; n int;
begin
  select * into r from report_runs where id = p_run for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such run. Look it up on Core › Reporting.'); end if;
  a := authorize('core.report.seal', null, null, array[r.built_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.status <> 'Signed' then
    return refuse('core.report.seal', format('Every part must be signed first. This run is %s.', lower(r.status)), p_run::text);
  end if;
  select count(*) into n from report_findings where run = p_run and severity = 'error' and rule_source = 'state' and closed_at is null;
  if n > 0 then
    return refuse('core.report.seal', format('%s state check(s) would fail. Fix the records and build a new run.', n), p_run::text);
  end if;
  body := coalesce(_report_file(p_run), '');
  sha := encode(sha256(convert_to(body, 'UTF8')), 'hex');
  insert into report_files (run, content, sha256) values (p_run, body, sha);
  d := file_document(format('%s as of %s', (select name from report_collections where id = r.collection), r.as_of), 'state_report', sha, null,
                     jsonb_build_array(jsonb_build_object('kind', 'report_run', 'id', p_run)));
  update report_runs set status = 'Sealed', sealed_by = current_person_id(), sealed_at = now(), sha256 = sha,
                         document = (d ->> 'id')::uuid where id = p_run;
  perform write_audit('core.report.seal', 'Allowed', format('Run %s sealed, sha256 %s', p_run, sha));
  perform _publish('core.report.sealed', jsonb_build_object('run', p_run, 'collection', r.collection, 'as_of', r.as_of, 'sha256', sha), null);
  return a || jsonb_build_object('id', p_run, 'sha256', sha);
end $$;

create or replace function mark_report_submitted(p_run uuid, p_receipt text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r report_runs;
begin
  select * into r from report_runs where id = p_run for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such run. Look it up on Core › Reporting.'); end if;
  a := authorize('core.report.submit', null, null, array[r.built_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.status <> 'Sealed' then return refuse('core.report.submit', 'Only a sealed run can be marked submitted.', p_run::text); end if;
  if coalesce(trim(p_receipt), '') = '' then
    return refuse('core.report.submit', 'Record the agency''s receipt: its confirmation number or the filed receipt document.', p_run::text);
  end if;
  update report_runs set status = 'Submitted', submitted_by = current_person_id(), submitted_at = now(), receipt = trim(p_receipt) where id = p_run;
  perform write_audit('core.report.submit', 'Allowed', format('Run %s submitted, receipt %s', p_run, trim(p_receipt)));
  perform _publish('core.report.submitted', jsonb_build_object('run', p_run, 'collection', r.collection, 'receipt', trim(p_receipt)), null);
  return a || jsonb_build_object('id', p_run, 'status', 'Submitted');
end $$;

-- ------------------------------------------------------------------ SR-03 district checks and the daily check
create or replace function save_local_report_rule(p_id text, p_collection text, p_record_type text, p_check_kind text,
                                                  p_field text, p_arg text, p_message text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('core.report.rule');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from report_collections where id = p_collection) then
    return refuse('core.report.rule', 'There is no such collection loaded.', p_collection);
  end if;
  if p_check_kind not in ('required', 'code', 'pattern', 'max_length') or coalesce(trim(p_message), '') = '' or coalesce(trim(p_field), '') = '' then
    return refuse('core.report.rule', 'A district check needs a kind (required, code, pattern or max_length), a field and the message people will see.');
  end if;
  insert into local_report_rules (id, collection, record_type, check_kind, field, arg, message, saved_by)
    values (p_id, p_collection, p_record_type, p_check_kind, p_field, p_arg, trim(p_message), current_person_id())
    on conflict (org_id, id) do update set record_type = excluded.record_type, check_kind = excluded.check_kind, field = excluded.field,
      arg = excluded.arg, message = excluded.message, saved_by = excluded.saved_by, saved_at = now();
  perform write_audit('core.report.rule', 'Allowed', format('District check %s on %s (warns only)', p_id, p_collection));
  return a || jsonb_build_object('id', p_id);
end $$;

-- "Would fail today": every loaded, ready collection (or the one named), rebuilt as a run would be. Opens new
-- findings, closes the ones that no longer occur. Runs for the current organization; the nightly job loops over all.
create or replace function report_check_today(p_collection text default null) returns int
language plpgsql security definer set search_path = public as $$
declare c record; rows jsonb; today jsonb; opened int; total int := 0;
begin
  for c in select id from report_collections
            where (p_collection is null and not fixture) or id = p_collection loop
    continue when _report_unready(c.id) is not null;
    rows := _report_rows(c.id, current_date);
    today := (select coalesce(jsonb_agg(to_jsonb(k)), '[]') from _report_check(c.id, rows) k);
    update report_findings f set closed_at = now()
     where f.run is null and f.collection = c.id and f.closed_at is null
       and not exists (select 1 from jsonb_to_recordset(today) t(rule_id text, record_type text, record_key text)
                        where t.rule_id = f.rule_id and t.record_type = f.record_type and t.record_key = f.record_key);
    insert into report_findings (collection, rule_id, rule_source, severity, record_type, record_key, source_ref, message)
      select c.id, t.rule_id, t.rule_source, t.severity, t.record_type, t.record_key, t.source_ref, t.message
        from jsonb_to_recordset(today) t(rule_id text, rule_source text, severity text, record_type text, record_key text, source_ref text, message text)
       where not exists (select 1 from report_findings f where f.run is null and f.collection = c.id and f.closed_at is null
                          and f.rule_id = t.rule_id and f.record_type = t.record_type and f.record_key = t.record_key);
    get diagnostics opened = row_count;
    if opened > 0 then
      perform _publish('core.report.finding_opened', jsonb_build_object('collection', c.id, 'opened', opened), null);
    end if;
    total := total + (select count(*) from report_findings where run is null and collection = c.id and closed_at is null);
  end loop;
  return total;
end $$;
revoke all on function report_check_today(text) from public, anon, authenticated;

create or replace function report_check_all() returns int language plpgsql security definer set search_path = public as $$
declare o uuid; n int := 0;
begin
  if not exists (select 1 from report_collections where not fixture) then return 0; end if;
  for o in select id from organizations where status = 'Active' loop
    perform set_config('k12.org', o::text, true);
    n := n + report_check_today();
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;
revoke all on function report_check_all() from public, anon, authenticated;
select cron.schedule('report-check', '40 9 * * *', 'select public.report_check_all()');   -- 3:40 am Central

-- What Core › Reporting shows: each collection, whether it can run, and what would fail today.
create or replace function reporting_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'collections', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'agency', c.agency, 'layout_version', c.layout_version,
        'source_id', c.source_id, 'verified', c.verified, 'unready', _report_unready(c.id),
        'parts', (select coalesce(jsonb_agg(jsonb_build_object('feed', f.feed_key, 'label', f.label, 'department', coalesce(dept_for(f.department_work), f.department_work))), '[]')
                    from report_collection_feeds f where f.collection = c.id)) order by c.name)
       from report_collections c where not c.fixture), '[]'),
    'would_fail', (select count(*) from report_findings where run is null and closed_at is null and severity = 'error'),
    'warnings', (select count(*) from report_findings where run is null and closed_at is null and severity = 'warning'))
  where (select current_level()) between 1 and 5
$$;
grant execute on function reporting_overview() to authenticated;
grant execute on function build_report_run(text, date), sign_report_part(uuid, text), seal_report_run(uuid),
                          mark_report_submitted(uuid, text), save_local_report_rule(text, text, text, text, text, text, text) to authenticated;

select _hand_functions_to_app();
