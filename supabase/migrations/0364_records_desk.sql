-- 0364: the records officer's screens: classify, see what is due, propose, approve, hold, certificate
-- (docs/work-orders/2026-12-23-records-retention.md). Basis: docs/knowledge-base/texas-records-management and
-- docs/knowledge-base/legal-governance (sections 03, 05, 06). No series, period or citation is added here.
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - the rules of 0070 and 0071 had no screen at all, on the website or the phone. Nobody could name the records officer
--     or record that a schedule was adopted either, so no record could ever become due;
--   - any staff member, a teacher too, could change the date a record's period counts from, and make it due;
--   - any staff member could carry out an approved destruction, and a director of any department could sign as "the
--     department head";
--   - one record that something else still points to stopped a whole request with a database error;
--   - the stored file of a destroyed document stayed in storage while its certificate said every copy was processed;
--   - eligible_for_disposition took its first 200 records before it looked at which were due, so it could miss all of them;
--   - a person asked to keep records under a hold was never told; a hold could be placed that covered nothing.
--
-- What holds, as before: no date is computed from a period that is not VERIFIED and simple (_retention_state); destruction
-- waits for the people the district requires, checked here; a hold always blocks, at the database; nothing in this file
-- approves or destroys by itself, and no schedule or assistant calls it.

-- A visitor's private copy of the demo gives every record a new id. A record named in words (a classification, a request to
-- destroy) kept the old one, so in the copy it pointed at nothing.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'records desk: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('governance.hold_notice', 'governance', 'Records you keep are under a legal hold', true, '{inapp,email}', 'Legal hold {hold}: keep these records', 'Some records you keep may not be changed, thrown away or deleted until the hold ends. Open it to see which, and say you have read it.', '#/campus/legal-holds'),
  ('governance.destruction_sign', 'governance', 'A request to destroy records needs your approval', false, '{inapp,email}', 'Request {request} needs your approval', 'Look at each record before you sign. Nothing is destroyed until everyone the district requires has signed.', '#/governance/records?r=request:{id}')
on conflict (topic) do nothing;

-- The records officer, counsel and the superintendent. The System Architect never.
create function _records_office(p_person uuid default current_person_id()) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people where id = p_person and active and level = 5)
      or exists (select 1 from legal_role_holders h join people p on p.id = h.person_id and p.active and p.level between 1 and 5
                  where h.person_id = p_person and h.ended_at is null and h.role in ('records_management_officer', 'legal_counsel'))
$$;

do $$ begin
  perform pg_temp.swap('_clone_org(uuid,uuid,interval)', $x$        elsif a.typ = 'tstzrange' then$x$, $x$        elsif a.attname = 'record_id' and a.typ = 'text' and exists (select 1 from pg_attribute x where x.attrelid = t.tbl and x.attname = 'table_name' and not x.attisdropped) then
          -- a record named by its table and id (0364)
          expr := 'coalesce((select m.new from _clone_map m where m.tbl = to_regclass(''public.'' || quote_ident(t.table_name)) and m.old = t.record_id), t.record_id)';
        elsif t.relname = 'grievances' and a.attname = 'source_ref' then
          expr := 'coalesce((select m.new from _clone_map m where m.tbl = ''er_cases''::regclass and m.old = t.source_ref), t.source_ref)';
        elsif a.typ = 'tstzrange' then$x$);
end $$;

-- ================================================================== Kinds of records a person can work with here
-- Only a table whose deletes a hold can stop. Student records are not on it: they have no mapped series yet (docs/backlog.md).
create function _record_kinds() returns table (tbl text, label text)
language sql stable security definer set search_path = public as $$
  select v.t, v.l from (values
    ('documents', 'Filed documents', 1), ('tasks', 'Tasks', 2), ('work_orders', 'Work orders', 3), ('work_order_photos', 'Work order photos', 4), ('inspections', 'Inspections', 5),
    ('requisitions', 'Requisitions', 10), ('purchase_orders', 'Purchase orders', 11), ('invoices', 'Invoices', 12), ('solicitations', 'Bids and proposals', 13), ('contract_reviews', 'Contract reviews', 14), ('bank_statements', 'Bank statements', 15), ('expense_reports', 'Expense reports', 16),
    ('agenda_items', 'Board agenda items', 20), ('meeting_recordings', 'Board meeting recordings', 21), ('grievances', 'Grievances', 22), ('pir_requests', 'Public information requests', 23), ('comm_messages', 'Messages sent to the public', 24),
    ('applications', 'Job applications', 30), ('hr_employees', 'Employee records', 31), ('email_outbox', 'Emails the district sent', 32),
    ('tr_trips', 'Bus trips', 40), ('tr_inspections', 'Bus inspections', 41), ('tr_vehicle_readings', 'Vehicle readings', 42), ('tr_rider_counts', 'Bus rider counts', 43), ('ss_drills', 'Safety drills', 44)) v(t, l, o)
   where exists (select 1 from pg_trigger g where g.tgrelid = to_regclass('public.' || v.t) and g.tgname = 'legal_hold_guard') order by v.o
$$;
create function _record_can_go(p_table text) returns boolean
language sql stable security definer set search_path = public as $$
  select _record_key_column(p_table) is not null and exists (select 1 from pg_trigger g where g.tgrelid = to_regclass('public.' || quote_ident(p_table)) and g.tgname = 'legal_hold_guard')
     and p_table not in ('closed_session_records', 'closed_session_log', 'grievance_entries', 'agenda_versions', 'policy_versions')
$$;
create function _record_label(p_table text) returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select label from _record_kinds() where tbl = p_table), initcap(replace(p_table, '_', ' '))) $$;

-- A record as a person knows it: its title and its own date
create function _record_words(p_table text, p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare m jsonb; k text := _record_key_column(p_table);
begin
  if k is null then return null; end if;
  execute format('select to_jsonb(t) from %I t where t.%I::text = $1', p_table, k) into m using p_id;
  if m is null then return null; end if;
  if p_table = 'hr_employees' then m := m || jsonb_build_object('title', (select full_name from people where id::text = m ->> 'person')); end if;
  return jsonb_build_object('title', left(_hire_strip(coalesce(nullif(m ->> 'title', ''), nullif(m ->> 'case_no', ''), nullif(m ->> 'request_no', ''), nullif(m ->> 'subject', ''), nullif(m ->> 'name', ''), nullif(m ->> 'number', ''), left(p_id, 40))), 140),
    'date', (_record_date(m))::text);
end $$;
create function _record_date(m jsonb) returns date
language sql stable security definer set search_path = public as $$
  select (nullif(coalesce(m ->> 'created_at', m ->> 'filed_at', m ->> 'uploaded_at', m ->> 'received_at', m ->> 'sent_at', m ->> 'recorded_on', m ->> 'read_on', m ->> 'counted_on', m ->> 'created_on', m ->> 'day'), ''))::timestamptz::date $$;

-- ================================================================== Classify
-- What a series counts from, or null when its period is not one the system may count
create function _retention_counts_from(p_series text) returns text
language sql stable security definer set search_path = public as $$
  select x ->> 'trigger' from (select _retention_state(p_series, '{}') x) y where x ->> 'state' = 'trigger_unknown' $$;

do $$ begin
  -- The date a period counts from is changed by the records office, or by the person who set it
  perform pg_temp.swap('classify_record(text,text,text[],jsonb)', $x$  foreach s in array p_series loop
    insert into record_classifications$x$, $x$  if not _records_office(me) and exists (select 1 from record_classifications c, jsonb_each_text(coalesce(p_triggers, '{}')) n
       where c.table_name = p_table and c.record_id = p_id and c.series_number = any (p_series) and c.classified_by is distinct from me and c.trigger_dates ->> n.key is not null and c.trigger_dates ->> n.key is distinct from n.value) then
    return refuse('records.classify', 'The records officer changes the date a record''s time is counted from.', p_table || ':' || p_id);
  end if;
  foreach s in array p_series loop
    insert into record_classifications$x$);
end $$;

create function classify_records(p_table text, p_ids text[], p_series text, p_date date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); s text := upper(left(trim(coalesce(p_series, '')), 6)) || substr(trim(coalesce(p_series, '')), 7); trig text; x text; w jsonb; d jsonb; r jsonb; n int := 0; undated int := 0;
begin
  if not _records_office(me) then return refuse('records.classify', 'The records officer, counsel or the superintendent marks records here.', p_table); end if;
  if not exists (select 1 from _record_kinds() where tbl = p_table) then return jsonb_build_object('allowed', false, 'reason', 'Choose a kind of record from the list.'); end if;
  if cardinality(coalesce(p_ids, '{}')) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Choose at least one record.'); end if;
  if cardinality(p_ids) > 500 then return jsonb_build_object('allowed', false, 'reason', 'Mark at most 500 at a time.'); end if;
  if p_date is not null and p_date > current_date then return jsonb_build_object('allowed', false, 'reason', 'The date the time is counted from can''t be in the future.'); end if;
  if not exists (select 1 from retention_series where series_number = s and record_type = 'series') then return jsonb_build_object('allowed', false, 'reason', format('%s isn''t a series in the state schedules on file. Find its number under Retention series.', coalesce(nullif(trim(p_series), ''), 'That'))); end if;
  trig := _retention_counts_from(s);
  foreach x in array p_ids loop
    w := _record_words(p_table, x);
    continue when w is null;
    -- the record's own date stands in only for "from when it was made"; any other start is a date a person enters
    d := case when trig is null then '{}'::jsonb when p_date is not null then jsonb_build_object(trig, p_date) when trig = 'created' and w ->> 'date' is not null then jsonb_build_object('created', w ->> 'date') else '{}'::jsonb end;
    if trig is not null and d = '{}' then undated := undated + 1; end if;
    r := classify_record(p_table, x, array[s], d);
    if not (r ->> 'allowed')::boolean then return r; end if;
    n := n + 1;
  end loop;
  return jsonb_build_object('allowed', true, 'marked', n, 'series', s, 'undated', undated, 'say', format('%s marked %s.%s', _gc_n(n, 'record', 'records'), s,
    case when trig is null then ' Its period isn''t one the system may count, so a person decides each one.' when undated > 0 then format(' %s still need the %s date before anything is counted.', undated, replace(trig, '_', ' ')) else '' end));
end $$;

-- What is due: only what the rules can count, found first and checked record by record after
create or replace function eligible_for_disposition(p_series text default null, p_limit int default 200) returns jsonb
language sql stable security definer set search_path = public as $$
  with st as materialized (select c.series_number, c.trigger_dates, _retention_state(c.series_number, c.trigger_dates) ->> 'state' as state
                             from (select distinct series_number, trigger_dates from record_classifications) c),
  -- a record with two series waits for both, so one that is still running or can't be counted takes it off
  due as (select c.table_name, c.record_id from record_classifications c join st on st.series_number = c.series_number and st.trigger_dates = c.trigger_dates
           group by 1, 2 having bool_and(st.state in ('expired', 'destroy_by')) and (p_series is null or bool_or(c.series_number = p_series)))
  select case when (select current_level()) between 1 and 5 then coalesce((select jsonb_agg(g) from (
      select g from (select disposition_gates(table_name, record_id) g from due order by table_name, record_id limit greatest(1, least(p_limit, 1000)) * 3) y where (g ->> 'eligible')::boolean limit greatest(1, least(p_limit, 1000))) z), '[]') else '[]'::jsonb end
$$;

-- ================================================================== Propose, sign, decline
alter table disposition_requests add column department text, add column cancelled_by uuid references people(id), add column cancelled_at timestamptz, add column cancel_reason text;
comment on column disposition_requests.department is 'The department of the person who asked: its head, or the chief over it, signs as the department head (0364).';

create function _disposition_sign_as(r disposition_requests, p_person uuid) returns text[]
language sql stable security definer set search_path = public as $$
  select case when r.status <> 'pending_approval' or r.requested_by = p_person or exists (select 1 from disposition_approvals a where a.request_id = r.id and a.approver = p_person)
              or not exists (select 1 from people where id = p_person and active and level between 1 and 5) then '{}'::text[]
    else (select coalesce(array_agg(x), '{}') from unnest(r.required_roles) x
           where not exists (select 1 from disposition_approvals a where a.request_id = r.id and a.role = x) and _holds_disposition_role(p_person, x)
             and (x <> 'department_head' or r.department is null or person_rank(p_person, r.department) >= 5 or chief_over(p_person, r.department))) end
$$;
create function _disposition_ask_signers(p_request uuid) returns void
language plpgsql security definer set search_path = public as $$
declare r disposition_requests;
begin
  select * into r from disposition_requests where id = p_request;
  perform notify(p.id, 'governance.destruction_sign', jsonb_build_object('request', 'DR-' || r.request_no, 'id', r.id), null)
    from people p where p.active and p.level between 2 and 5 and p.level <> 5 and cardinality(_disposition_sign_as(r, p.id)) > 0
     and (p.id in (select person_id from legal_role_holders where ended_at is null) or p.id in (select head_person from org_units where head_person is not null) or p.id in (select person_id from role_assignments a where a.department_id = r.department));
end $$;
do $$ begin
  perform pg_temp.swap('request_destruction(jsonb,text,text,text)', $x$    g := disposition_gates(it ->> 'table', it ->> 'id');$x$, $x$    g := disposition_gates(it ->> 'table', it ->> 'id');
    if not _record_can_go(it ->> 'table') then g := g || jsonb_build_object('eligible', false, 'reasons', jsonb_build_array('This kind of record isn''t destroyed here: a hold couldn''t stop it, or it is kept as a record of what was done.')); end if;
    if (g ->> 'eligible')::boolean and exists (select 1 from disposition_items i join disposition_requests q on q.id = i.request_id and q.status in ('pending_approval', 'approved') where i.table_name = it ->> 'table' and i.record_id = it ->> 'id') then
      g := g || jsonb_build_object('eligible', false, 'reasons', jsonb_build_array('It is already in another request.')); end if;$x$);
  perform pg_temp.swap('request_destruction(jsonb,text,text,text)', $x$(request_no, category, confidentiality, reason, required_roles, requested_by)
  values (n, p_category, p_confidentiality, p_reason, _disposition_roles(p_category), me) returning id into rid;$x$, $x$(request_no, category, confidentiality, reason, required_roles, requested_by, department)
  values (n, p_category, p_confidentiality, p_reason, _disposition_roles(p_category), me,
    (select a.department_id from role_assignments a where a.person_id = me and assignment_active(a) order by a.starts limit 1)) returning id into rid;$x$);
  perform pg_temp.swap('request_destruction(jsonb,text,text,text)', $x$  return jsonb_build_object('allowed', true, 'id', rid,$x$, $x$  perform _disposition_ask_signers(rid);
  return jsonb_build_object('allowed', true, 'id', rid,$x$);
  perform pg_temp.swap('approve_destruction(uuid,text,text)', $x$  if exists (select 1 from disposition_approvals where request_id = p_request and approver = me) then$x$, $x$  if p_role = 'department_head' and r.department is not null and not (person_rank(me, r.department) >= 5 or chief_over(me, r.department)) then
    return refuse('records.disposition.approve', format('The head of %s, or the chief over it, signs as the department head.', coalesce((select name from org_units where id = r.department), 'that department')), 'DR-' || r.request_no);
  end if;
  if exists (select 1 from disposition_approvals where request_id = p_request and approver = me) then$x$);
end $$;

create function cancel_destruction(p_request uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r disposition_requests;
begin
  select * into r from disposition_requests where id = p_request for update;
  if not found or r.status not in ('pending_approval', 'approved') then return jsonb_build_object('allowed', false, 'reason', 'Only a request that hasn''t been carried out can be stopped.'); end if;
  if not (r.requested_by = me or _records_office(me) or cardinality(_disposition_sign_as(r, me)) > 0 or exists (select 1 from disposition_approvals where request_id = r.id and approver = me)) then
    return refuse('records.disposition.cancel', 'The person who asked, someone asked to sign it, or the records office stops a request.', 'DR-' || r.request_no); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why. The reason is kept.'); end if;
  update disposition_requests set status = 'cancelled', cancelled_by = me, cancelled_at = now(), cancel_reason = trim(p_reason) where id = r.id;
  perform write_audit('records.disposition.cancel', 'Allowed', format('DR-%s: %s', r.request_no, trim(p_reason)));
  return jsonb_build_object('allowed', true);
end $$;

-- ================================================================== Carry it out, copy by copy
create table disposition_copies (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references disposition_requests(id), log_id uuid references disposition_log(id), title text not null,
  system text not null, kind text not null, bucket text, path text, action text not null, ages_out_on date,
  done_at timestamptz, done_by uuid references people(id), note text
);
select _org_table('disposition_copies');
create index disposition_copies_request on disposition_copies (request_id);
create index disposition_copies_path on disposition_copies (path) where path is not null and done_at is null;
create trigger disposition_copies_keep before delete on disposition_copies for each row execute function _disposition_log_permanent();
comment on table disposition_copies is 'Each other place a destroyed record lived: its stored file, an index, a backup. The certificate is complete when every line is done (0364).';

create function _disposition_may_run(r disposition_requests, p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people where id = p_person and active and level between 2 and 5)
     and (r.requested_by = p_person or _records_office(p_person) or exists (select 1 from disposition_approvals a where a.request_id = r.id and a.approver = p_person)) $$;

-- Where a record's file is, by its table. The demo's sample papers belong to the app and are not files of the district's.
create function _record_file(p_table text, m jsonb) returns text[]
language sql immutable set search_path = public as $$
  select case when p_table = 'documents' and m ->> 'storage_path' is not null and m ->> 'storage_path' not like 'sample:%' then array['district-documents', m ->> 'storage_path']
              when p_table = 'work_order_photos' and m ->> 'path' is not null then array['work-order-photos', m ->> 'path']
              when p_table in ('closed_papers', 'grievance_files') and m ->> 'path' is not null then array['board-files', m ->> 'path'] end $$;

create or replace function execute_destruction(p_request uuid, p_method text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  me uuid := current_person_id(); r disposition_requests; it disposition_items; g jsonb; w jsonb; m jsonb; f text[]; lid uuid;
  allowed_methods jsonb; done int := 0; skipped jsonb := '[]'; copies jsonb; approvals jsonb; cert text; retention jsonb; keep_days int := (legal_value('edisposal.backup_expiry_days') #>> '{}')::int; con text; waiting int;
begin
  select * into r from disposition_requests where id = p_request for update;
  if not found or r.status <> 'approved' then return jsonb_build_object('allowed', false, 'reason', 'Only an approved request can be carried out.'); end if;
  if not _disposition_may_run(r, me) then
    return refuse('records.disposition.execute', 'The person who asked, someone who signed it, or the records office carries out destruction.', 'DR-' || r.request_no);
  end if;
  allowed_methods := legal_value('edisposal.methods_by_class') -> r.confidentiality;
  if p_method in ('delete', 'recycle_bin', 'revoke_access') or not coalesce(allowed_methods ? p_method, false) then
    return jsonb_build_object('allowed', false, 'reason',
      format('"%s" isn''t an approved method for %s records. Allowed: %s. A plain delete, recycle bin or loss of access is never secure destruction.',
             p_method, r.confidentiality, (select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(allowed_methods, '[]')) x)));
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('by', approver, 'role', role, 'at', at) order by at), '[]') into approvals from disposition_approvals where request_id = p_request;
  cert := case when (legal_value('disposition.certificate_required'))::boolean then 'DC-' || r.request_no end;
  for it in select * from disposition_items where request_id = p_request loop
    g := disposition_gates(it.table_name, it.record_id);   -- asked again now: a hold placed since the approvals wins
    if not (g ->> 'eligible')::boolean or not _record_can_go(it.table_name) then
      skipped := skipped || jsonb_build_object('table', it.table_name, 'id', it.record_id, 'reasons', g -> 'reasons');
      continue;
    end if;
    w := _record_words(it.table_name, it.record_id);
    execute format('select to_jsonb(t) from %I t where t.%I::text = $1', it.table_name, _record_key_column(it.table_name)) into m using it.record_id;
    f := _record_file(it.table_name, m);
    select coalesce(jsonb_agg(jsonb_build_object('system', l.system, 'kind', l.kind, 'copy_ref', l.copy_ref,
             'action', case when l.kind = 'backup' then format('ages out within %s days', keep_days) else p_method end)), '[]')
      into copies from record_lineage l where l.table_name = it.table_name and l.record_id = it.record_id;
    select coalesce(jsonb_object_agg(c.series_number, _retention_state(c.series_number, c.trigger_dates)), '{}') into retention
      from record_classifications c where c.table_name = it.table_name and c.record_id = it.record_id;
    begin
      execute format('delete from %I where %I::text = $1', it.table_name, _record_key_column(it.table_name)) using it.record_id;
      insert into disposition_log (request_id, table_name, record_id, series, retention, method, copies, approvals, certificate_id, executed_by)
      values (p_request, it.table_name, it.record_id, g -> 'series', retention, p_method,
              jsonb_build_array(jsonb_build_object('system', 'k12stack', 'kind', 'primary', 'action', p_method))
                || case when f is not null then jsonb_build_array(jsonb_build_object('system', f[1], 'kind', 'file', 'copy_ref', f[2], 'action', p_method)) else '[]'::jsonb end || copies,
              approvals, cert, me) returning id into lid;
      insert into disposition_copies (request_id, log_id, title, system, kind, bucket, path, action)
        select p_request, lid, w ->> 'title', 'Stored file', 'file', f[1], f[2], p_method where f is not null;
      insert into disposition_copies (request_id, log_id, title, system, kind, action, ages_out_on)
        select p_request, lid, w ->> 'title', l.system, l.kind, case when l.kind = 'backup' then 'ages out' else p_method end, case when l.kind = 'backup' then current_date + keep_days end
          from record_lineage l where l.table_name = it.table_name and l.record_id = it.record_id;
      delete from record_classifications where table_name = it.table_name and record_id = it.record_id;
      delete from record_lineage where table_name = it.table_name and record_id = it.record_id;
      done := done + 1;
    exception
      when foreign_key_violation then   -- this record alone stays, with the reason
        get stacked diagnostics con = table_name;
        skipped := skipped || jsonb_build_object('table', it.table_name, 'id', it.record_id, 'reasons', jsonb_build_array(format('Other records still point to it (%s). It stays until they are gone.', lower(_record_label(con)))));
      when raise_exception then
        if sqlerrm like '%legal hold%' then
          raise exception 'A legal hold appeared during destruction; nothing in this request was destroyed.' using errcode = 'P0001';
        end if;
        skipped := skipped || jsonb_build_object('table', it.table_name, 'id', it.record_id, 'reasons', jsonb_build_array(sqlerrm));
    end;
  end loop;
  if done = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'Nothing was destroyed. ' || coalesce(skipped -> 0 -> 'reasons' ->> 0, 'No record in this request is due now.'), 'skipped', skipped);
  end if;
  update disposition_requests set status = 'executed', method = p_method, certificate_id = cert, executed_by = me, executed_at = now() where id = p_request;
  select count(*) into waiting from disposition_copies where request_id = p_request and done_at is null and ages_out_on is null;
  perform write_audit('records.disposition.execute', 'Allowed', format('DR-%s: %s destroyed by %s, %s skipped', r.request_no, done, p_method, jsonb_array_length(skipped)));
  perform _publish('governance.disposition.executed', jsonb_build_object('request_no', r.request_no, 'destroyed', done), null);
  return jsonb_build_object('allowed', true, 'destroyed', done, 'skipped', skipped, 'certificate_id', cert, 'copies_waiting', waiting,
                            'complete_when', case when waiting > 0 then format('%s confirmed gone; ', _gc_n(waiting, 'other copy is', 'other copies are')) else '' end || format('backups age out within %s days', keep_days));
end $$;

-- A stored file may be deleted only when its record was destroyed here and the caller may finish the request
create function disposed_file_access(p_bucket text, p_name text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from disposition_copies c join disposition_requests r on r.id = c.request_id and r.status = 'executed'
    where c.path = p_name and c.bucket = p_bucket and c.done_at is null and c.org_id = current_org() and _disposition_may_run(r, current_person_id())) $$;
drop policy if exists disposed_files_delete on storage.objects;
create policy disposed_files_delete on storage.objects for delete to authenticated using ((select public.disposed_file_access(bucket_id, name)));
drop policy if exists disposed_files_read on storage.objects;   -- the storage service reads the row it is about to delete
create policy disposed_files_read on storage.objects for select to authenticated using ((select public.disposed_file_access(bucket_id, name)));

create function confirm_copy_destroyed(p_copy uuid, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c disposition_copies; r disposition_requests; left_ int;
begin
  select * into c from disposition_copies where id = p_copy for update;
  select * into r from disposition_requests where id = c.request_id;
  if c.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such copy.'); end if;
  if not _disposition_may_run(r, current_person_id()) then return refuse('records.disposition.copy', 'The people on the request, or the records office, confirm a copy is gone.', 'DR-' || r.request_no); end if;
  if c.done_at is not null then return jsonb_build_object('allowed', false, 'reason', 'That copy is already confirmed.'); end if;
  if c.path is null and coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say how it was destroyed and by whom.'); end if;
  update disposition_copies set done_at = now(), done_by = current_person_id(), note = coalesce(nullif(trim(p_note), ''), 'The stored file was removed.') where id = c.id;
  select count(*) into left_ from disposition_copies where request_id = r.id and done_at is null and (ages_out_on is null or ages_out_on > current_date);
  perform write_audit('records.disposition.copy', 'Allowed', format('DR-%s: %s', r.request_no, c.system));
  return jsonb_build_object('allowed', true, 'left', left_);
end $$;

create function disposition_certificate(p_request uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r disposition_requests;
begin
  select * into r from disposition_requests where id = p_request and status = 'executed';
  if r.id is null or not (_records_office() or r.requested_by = current_person_id() or exists (select 1 from disposition_approvals a where a.request_id = r.id and a.approver = current_person_id())) then
    return jsonb_build_object('allowed', false, 'reason', 'That certificate isn''t open to you.'); end if;
  return jsonb_build_object('allowed', true, 'certificate_id', r.certificate_id, 'request_no', r.request_no, 'reason', r.reason, 'method', r.method, 'executed_at', r.executed_at, 'executed_by', (select full_name from people where id = r.executed_by),
    'complete', not exists (select 1 from disposition_copies c where c.request_id = r.id and c.done_at is null and (c.ages_out_on is null or c.ages_out_on > current_date)),
    'approvals', (select coalesce(jsonb_agg(jsonb_build_object('name', p.full_name, 'role', a.role, 'at', a.at) order by a.at), '[]') from disposition_approvals a join people p on p.id = a.approver where a.request_id = r.id),
    'records', (select coalesce(jsonb_agg(jsonb_build_object('kind', _record_label(l.table_name), 'id', l.record_id, 'series', l.series, 'retention', l.retention, 'at', l.executed_at) order by l.executed_at, l.record_id), '[]') from disposition_log l where l.request_id = r.id),
    'copies', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'title', c.title, 'system', c.system, 'kind', c.kind, 'bucket', c.bucket, 'path', c.path, 'ages_out_on', c.ages_out_on, 'done_at', c.done_at, 'done_by', (select full_name from people where id = c.done_by), 'note', c.note) order by c.done_at nulls first, c.title), '[]') from disposition_copies c where c.request_id = r.id));
end $$;

-- ================================================================== Holds
create function _hold_notice_sent() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return null; end if;
  perform notify(new.custodian, 'governance.hold_notice', jsonb_build_object('hold', (select 'H-' || hold_no from legal_holds where id = new.hold_id)), null);
  return null;
end $$;
create trigger legal_hold_notices_told after insert on legal_hold_notices for each row execute function _hold_notice_sent();
do $$ begin
  perform pg_temp.swap('place_hold(text,text,jsonb,text,uuid,uuid[],text)', $x$  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;$x$, $x$  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if not exists (select 1 from jsonb_each(p_scope) x where jsonb_typeof(x.value) = 'array' and jsonb_array_length(x.value) > 0 or jsonb_typeof(x.value) = 'string' and x.value #>> '{}' <> '') then
    return jsonb_build_object('allowed', false, 'reason', 'Say which records it covers. A hold that names nothing protects nothing.'); end if;$x$);
end $$;
create function add_hold_custodians(p_hold uuid, p_people uuid[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare h legal_holds; n int;
begin
  select * into h from legal_holds where id = p_hold and status = 'active';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No active hold with that id.'); end if;
  if not (_may_place_hold(current_person_id()) or h.responsible_contact = current_person_id()) then return refuse('legal.hold.notice', 'Only the hold''s contact, counsel, the records officer or the superintendent sends a notice.', 'H-' || h.hold_no); end if;
  insert into legal_hold_notices (hold_id, custodian) select h.id, p.id from people p where p.id = any (coalesce(p_people, '{}')) and p.active and p.level between 1 and 5 on conflict do nothing;
  get diagnostics n = row_count;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'Choose someone who hasn''t had this notice yet.'); end if;
  perform write_audit('legal.hold.notice', 'Allowed', format('H-%s: %s told', h.hold_no, n));
  return jsonb_build_object('allowed', true, 'told', n);
end $$;
create function review_hold(p_hold uuid, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare h legal_holds; nxt date;
begin
  select * into h from legal_holds where id = p_hold and status = 'active' for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No active hold with that id.'); end if;
  if not (_may_place_hold(current_person_id()) or h.responsible_contact = current_person_id()) then return refuse('legal.hold.review', 'Only the hold''s contact, counsel, the records officer or the superintendent reviews it.', 'H-' || h.hold_no); end if;
  if length(trim(coalesce(p_note, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say why it still stands.'); end if;
  nxt := current_date + coalesce(h.review_interval_days, (legal_value('holds.review_interval_days'))::int);
  update legal_holds set next_review_date = nxt where id = h.id;
  perform write_audit('legal.hold.review', 'Allowed', format('H-%s still stands: %s', h.hold_no, trim(p_note)));
  return jsonb_build_object('allowed', true, 'next_review', nxt);
end $$;
-- An end to a named role, by the same person who gives it
create function end_legal_role(p_role text, p_person uuid, p_reference text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) <> 5 then return refuse('legal.role.end', 'Only the superintendent records who holds a legal role.', p_role); end if;
  if coalesce(trim(p_reference), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Cite the decision that ends it.'); end if;
  update legal_role_holders set ended_at = now() where role = p_role and person_id = p_person and ended_at is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'They don''t hold that role now.'); end if;
  perform write_audit('legal.role.end', 'Allowed', format('%s ended for %s (%s)', p_role, p_person, trim(p_reference)));
  return jsonb_build_object('allowed', true);
end $$;

-- ================================================================== The screens
create function _records_role_words(p_role text) returns text language sql immutable set search_path = public as $$
  select case p_role when 'records_management_officer' then 'records management officer' when 'legal_counsel' then 'counsel' when 'department_head' then 'department head' else replace(p_role, '_', ' ') end $$;
create function _records_method_words(p_method text) returns text language sql immutable set search_path = public as $$
  select initcap(left(replace(p_method, '_', ' '), 1)) || substr(replace(p_method, '_', ' '), 2) $$;
create function _gov_desk_records(p_ref text, p_q text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); office boolean := _records_office(); lvl int := coalesce(current_level(), 0); part text := split_part(coalesce(p_ref, ''), ':', 1); arg text := split_part(coalesce(p_ref, ''), ':', 2);
        r disposition_requests; c jsonb; due jsonb; acts jsonb := '[]'; rows_ jsonb; roles text[]; k record; n_due int; q text := lower(nullif(trim(coalesce(p_q, '')), '')); cats jsonb; col text;
begin
  -- one request: the records office, the person who asked, and anyone asked to sign or who signed
  if part = 'request' then
    if arg !~ '^[0-9a-f-]{36}$' then return null; end if;
    select * into r from disposition_requests where id = arg::uuid;
    roles := case when r.id is not null then _disposition_sign_as(r, me) end;
    if r.id is null or not (office or r.requested_by = me or cardinality(roles) > 0 or exists (select 1 from disposition_approvals a where a.request_id = r.id and a.approver = me)) then return null; end if;
    if r.status = 'executed' then
      c := disposition_certificate(r.id);
      return jsonb_build_object('title', coalesce('Certificate ' || r.certificate_id, 'Request DR-' || r.request_no), 'intro', format('%s destroyed by %s on %s.', _gc_n(jsonb_array_length(c -> 'records'), 'record was', 'records were'), lower(_records_method_words(r.method)), _gc_when(r.executed_at)),
        'note', case when (c ->> 'complete')::boolean then 'Complete. Every copy is gone.' else 'Not complete yet. Each copy below is confirmed, or ages out of the backups, before this certificate is.' end,
        'tiles', jsonb_build_array(_gc_tile('Records', jsonb_array_length(c -> 'records')::text), _gc_tile('Copies to confirm', (select count(*) from jsonb_array_elements(c -> 'copies') x where x ->> 'done_at' is null and x ->> 'ages_out_on' is null)::text, case when (c ->> 'complete')::boolean then 'ok' else 'warn' end),
          _gc_tile('Method', _records_method_words(r.method)), _gc_tile('Carried out by', _hire_strip(c ->> 'executed_by'))),
        'sections', jsonb_build_array(
          _gc_sec('Other copies', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', x ->> 'title', 'detail', x ->> 'system' || coalesce(' · ' || (x ->> 'note'), ''),
              'status', case when x ->> 'done_at' is not null then 'Gone, confirmed ' || _gc_day((x ->> 'done_at')::timestamptz::date) || ' by ' || _hire_strip(x ->> 'done_by') when x ->> 'ages_out_on' is not null then 'Ages out of the backups by ' || _gc_day((x ->> 'ages_out_on')::date) else 'Still there' end,
              'tone', case when x ->> 'done_at' is not null then 'ok' when x ->> 'ages_out_on' is null then 'bad' end,
              'actions', case when x ->> 'done_at' is null and x ->> 'ages_out_on' is null and _disposition_may_run(r, me) then case when x ->> 'path' is not null
                then jsonb_build_array(_gc_a('erase', 'Remove the stored file', 'confirm_copy_destroyed', jsonb_build_object('p_copy', x ->> 'id', 'p_note', null), '[]', jsonb_build_object('kind', 'erase', 'file', jsonb_build_object('bucket', x ->> 'bucket', 'path', x ->> 'path'), 'style', 'destructive', 'submit', 'Remove it', 'confirm', 'The file is deleted from the district''s storage and can''t be brought back.', 'done', 'Removed.')))
                else jsonb_build_array(_gc_a('gone', 'Confirm it is gone', 'confirm_copy_destroyed', jsonb_build_object('p_copy', x ->> 'id'), jsonb_build_array(_gc_f('n', 'How it was destroyed, and by whom', 'long', true, null, '{"arg": "p_note"}')), '{"submit": "Confirm", "done": "Confirmed."}')) end else '[]'::jsonb end))), '[]') from jsonb_array_elements(c -> 'copies') x), 'No other copy was on record.'),
          _gc_sec('What was destroyed', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', (x ->> 'kind') || ' ' || left(x ->> 'id', 36), 'detail', 'Series ' || (select string_agg(y, ', ') from jsonb_array_elements_text(x -> 'series') y),
              'facts', (select jsonb_agg(jsonb_build_array(e.key, concat_ws(', ', e.value ->> 'period', 'counted from ' || _gc_day((e.value ->> 'trigger_date')::date), 'due ' || _gc_day((e.value ->> 'eligible_on')::date)))) from jsonb_each(x -> 'retention') e)))), '[]') from jsonb_array_elements(c -> 'records') x)),
          _gc_sec('Who approved it', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'a' || o, 'title', _hire_strip(x ->> 'name'), 'detail', 'As ' || _records_role_words(x ->> 'role') || ', ' || _gc_when((x ->> 'at')::timestamptz))) order by o), '[]') from jsonb_array_elements(c -> 'approvals') with ordinality y(x, o)), 'No one.', '{"footer": "This record is permanent."}')));
    end if;
    if cardinality(roles) > 0 then
      acts := acts || (select jsonb_agg(_gc_a('sign-' || x, 'Approve as ' || _records_role_words(x), 'approve_destruction', jsonb_build_object('p_request', r.id, 'p_role', x), jsonb_build_array(_gc_f('n', 'Note', 'long', false, null, '{"arg": "p_note"}')),
        '{"submit": "Approve", "style": "primary", "confirm": "You are saying you looked at each record and it may be destroyed. Nothing is destroyed until everyone required has signed.", "done": "Signed."}')) from unnest(roles) x);
    end if;
    if r.status = 'approved' and _disposition_may_run(r, me) then
      acts := acts || _gc_a('run', 'Destroy them now', 'execute_destruction', jsonb_build_object('p_request', r.id), jsonb_build_array(_gc_f('m', 'How', 'choice', true, null, jsonb_build_object('arg', 'p_method', 'options',
          (select jsonb_agg(jsonb_build_object('value', x, 'label', _records_method_words(x))) from jsonb_array_elements_text(coalesce(legal_value('edisposal.methods_by_class') -> r.confidentiality, '[]')) x)))),
        '{"submit": "Destroy them", "style": "destructive", "confirm": "This can''t be undone. Each record is checked again first, and one under a hold stays.", "done": "{destroyed} destroyed. Certificate {certificate_id}."}');
    end if;
    if r.status in ('pending_approval', 'approved') and (r.requested_by = me or office or cardinality(roles) > 0 or exists (select 1 from disposition_approvals a where a.request_id = r.id and a.approver = me)) then
      acts := acts || _gc_a('stop', case when r.requested_by = me then 'Take it back' else 'Decline it' end, 'cancel_destruction', jsonb_build_object('p_request', r.id), jsonb_build_array(_gc_f('why', 'Why', 'long', true, null, '{"arg": "p_reason"}')), '{"submit": "Stop the request", "style": "destructive", "done": "Stopped. Nothing was destroyed."}');
    end if;
    return jsonb_build_object('title', 'Request DR-' || r.request_no, 'intro', format('Asked for by %s on %s. %s', (select _hire_strip(full_name) from people where id = r.requested_by), _gc_day(r.requested_at::date), r.reason),
      'note', case r.status when 'cancelled' then 'Stopped by ' || (select _hire_strip(full_name) from people where id = r.cancelled_by) || ': ' || r.cancel_reason
        when 'approved' then 'Approved. Each record is checked again when it is carried out.' else 'Still to sign: ' || (select string_agg(_records_role_words(x), ', ') from unnest(r.required_roles) x where not exists (select 1 from disposition_approvals a where a.request_id = r.id and a.role = x)) || '. Each is a different person, and never the one who asked.' end,
      'actions', acts, 'sections', jsonb_build_array(
        _gc_sec('Records in it', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', i.id, 'title', coalesce(y.w ->> 'title', 'No longer there'), 'detail', concat_ws(' · ', _record_label(i.table_name), 'Made ' || _gc_day((y.w ->> 'date')::date)),
            'status', case when (y.g ->> 'eligible')::boolean then 'Due' else 'Not now: ' || (y.g -> 'reasons' ->> 0) end, 'tone', case when (y.g ->> 'eligible')::boolean then 'ok' else 'bad' end,
            'facts', (select coalesce(jsonb_agg(jsonb_build_array(rc.series_number, concat_ws('. ', (select title from retention_series s where s.series_number = rc.series_number and s.record_type = 'series' order by edition desc limit 1), 'Period: ' || (_retention_state(rc.series_number, rc.trigger_dates) ->> 'period'),
                         'Counted from ' || _gc_day((_retention_state(rc.series_number, rc.trigger_dates) ->> 'trigger_date')::date), case when rc.trigger_dates ->> 'created' is not null and rc.trigger_dates ->> 'created' is distinct from y.w ->> 'date' then 'LOOK: the record''s own date is ' || _gc_day((y.w ->> 'date')::date) end,
                         'Marked by ' || coalesce((select _hire_strip(full_name) from people where id = rc.classified_by), 'a rule')))), '[]') from record_classifications rc where rc.table_name = i.table_name and rc.record_id = i.record_id)))), '[]')
          from disposition_items i cross join lateral (select _record_words(i.table_name, i.record_id) w, disposition_gates(i.table_name, i.record_id) g) y where i.request_id = r.id)),
        _gc_sec('Who has signed', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', a.id, 'title', _hire_strip(p.full_name), 'detail', concat_ws(' · ', 'As ' || _records_role_words(a.role), _gc_when(a.at), a.note), 'tone', 'ok')) order by a.at), '[]') from disposition_approvals a join people p on p.id = a.approver where a.request_id = r.id), 'No one yet.')));
  end if;
  if not office then
    if lvl not between 2 and 4 and not _gov_can('governance.view') then return null; end if;
    if p_ref is not null then return null; end if;
    select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', 'DR-' || x.request_no || ': ' || left(x.reason, 100), 'detail', 'Asked for ' || _gc_day(x.requested_at::date), 'status', initcap(replace(x.status, '_', ' ')), 'open', jsonb_build_object('screen', 'Records', 'ref', 'request:' || x.id))) order by x.requested_at desc), '[]') into rows_
      from disposition_requests x where x.requested_by = me or cardinality(_disposition_sign_as(x, me)) > 0 or exists (select 1 from disposition_approvals a where a.request_id = x.id and a.approver = me);
    return jsonb_build_object('title', 'Records', 'intro', 'The records officer, counsel and the superintendent mark records, see what is due and place holds. Here are the requests you asked for or are asked to sign.', 'sections', jsonb_build_array(_gc_sec('Requests to destroy records', rows_, 'None.')));
  end if;

  if part = 'series' then
    return jsonb_build_object('title', 'Retention series', 'intro', 'The state library''s schedules on file. A period is the least time a record is kept: a district may keep it longer, never less (Local Gov''t Code §203.042).',
      'search', jsonb_build_object('prompt', 'Search numbers, titles and descriptions', 'q', p_q), 'sections', jsonb_build_array(_gc_sec(case when q is null then 'The first 60' else 'Matches' end,
        (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', s.series_number, 'title', s.series_number || ': ' || s.title, 'detail', coalesce(s.retention_period, 'No period on file'), 'status', case when s.verification_status <> 'VERIFIED' then 'Needs review: nothing is counted from it' when _retention_counts_from(s.series_number) is null then 'A person decides: nothing is counted from it' else 'Counted from ' || replace(_retention_counts_from(s.series_number), '_', ' ') end,
            'tone', case when s.verification_status <> 'VERIFIED' then 'warn' end, 'facts', jsonb_build_array(jsonb_build_array('What it covers', s.description), jsonb_build_array('Remarks', s.remarks), jsonb_build_array('Schedule', s.schedule_code || ', ' || s.edition)))) order by s.series_number), '[]')
          from (select distinct on (series_number) * from retention_series x where x.record_type = 'series' and (q is null or position(q in lower(concat_ws(' ', x.series_number, x.title, x.description))) > 0) order by series_number, edition desc limit 60) s), 'No series matches.')));
  end if;

  if part = 'classify' then
    if not exists (select 1 from _record_kinds() where tbl = arg) then return null; end if;
    col := _record_key_column(arg);
    execute format($f$select coalesce(jsonb_agg(jsonb_build_object('id', z.id, 'w', _record_words(%L, z.id))), '[]') from (select t.%I::text id from %I t
        where not exists (select 1 from record_classifications c where c.table_name = %L and c.record_id = t.%I::text) and ($1 is null or position($1 in lower(to_jsonb(t)::text)) > 0) order by 1 limit 40) z$f$, arg, col, arg, arg, col) into rows_ using q;
    return jsonb_build_object('title', _record_label(arg), 'intro', 'Records of this kind that have no retention series yet, forty at a time. Mark them, and the next forty come up.', 'search', jsonb_build_object('prompt', 'Find records by their words', 'q', p_q),
      'actions', case when jsonb_array_length(rows_) > 0 then jsonb_build_array(_gc_a('mark', 'Mark these', 'classify_records', jsonb_build_object('p_table', arg, 'p_ids', '[]'::jsonb), jsonb_build_array(
          _gc_f('series', 'Series number', 'text', true, null, '{"arg": "p_series", "help": "For example GR1075-19. Find it under Retention series."}'),
          _gc_f('d', 'Date the time counts from', 'date', false, null, '{"arg": "p_date", "help": "Leave it blank to use each record''s own date, when the series counts from the day it was made."}'))
        || (select jsonb_agg(_gc_f('r' || o, left(x -> 'w' ->> 'title', 90), 'yesno', true, 'Yes', jsonb_build_object('arg', 'p_ids', 'as', 'flag', 'item', x ->> 'id')) order by o) from jsonb_array_elements(rows_) with ordinality y(x, o)), '{"submit": "Mark them", "style": "primary", "done": "{say}"}')) else '[]'::jsonb end,
      'sections', jsonb_build_array(_gc_sec('Not marked yet', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', x -> 'w' ->> 'title', 'detail', 'Made ' || _gc_day((x -> 'w' ->> 'date')::date)))), '[]') from jsonb_array_elements(rows_) x), case when q is null then 'Every one is marked.' else 'None matches.' end)));
  end if;

  if part = 'due' then
    due := eligible_for_disposition(null, 200);
    select coalesce(jsonb_agg(jsonb_build_object('value', x, 'label', initcap(left(replace(x, '_', ' '), 1)) || substr(replace(x, '_', ' '), 2)) order by x), '[]') into cats from jsonb_object_keys(legal_value('disposition.approval_matrix')) x where x <> 'under_hold';
    return jsonb_build_object('title', 'Due to be destroyed', 'intro', 'Records whose whole time has passed, in a schedule the Board adopted, with no hold on them. Being on this list is not permission: a person asks, and others approve.',
      'sections', (select coalesce(jsonb_agg(_gc_sec(s.series || ': ' || coalesce(s.t, ''), s.rws, null, jsonb_build_object('footer', s.period, 'actions', jsonb_build_array(_gc_a('ask-' || s.series, 'Ask to destroy these', 'request_destruction', '{"p_items": []}',
            jsonb_build_array(_gc_f('cat', 'Kind of record', 'choice', true, null, jsonb_build_object('arg', 'p_category', 'options', cats)), _gc_f('conf', 'Are any of them confidential?', 'choice', true, 'confidential', '{"arg": "p_confidentiality", "options": [{"value": "confidential", "label": "Yes, or not sure"}, {"value": "public", "label": "No, all are open to the public"}]}'),
              _gc_f('why', 'Why now', 'long', true, 'Their time under the adopted schedule has passed.', '{"arg": "p_reason"}')) || s.flags, '{"submit": "Send for approval", "style": "primary", "done": "Request DR-{request_no} is waiting for approval. Nothing is destroyed yet."}'))))
          order by s.series), '[]') from (
        select z.series, (select title from retention_series t where t.series_number = z.series and t.record_type = 'series' order by edition desc limit 1) t, (select 'Period: ' || retention_period from retention_series t where t.series_number = z.series and t.record_type = 'series' order by edition desc limit 1) period,
               jsonb_agg(_gc_row(jsonb_build_object('id', (z.g ->> 'table') || ':' || (z.g ->> 'id'), 'title', z.w ->> 'title', 'detail', concat_ws(' · ', _record_label(z.g ->> 'table'), 'Made ' || _gc_day((z.w ->> 'date')::date)), 'status', case when z.busy then 'Already in a request' else 'Due' end))) rws,
               coalesce(jsonb_agg(_gc_f('i' || z.o, left(z.w ->> 'title', 90), 'yesno', true, 'Yes', jsonb_build_object('arg', 'p_items', 'as', 'flag', 'item', jsonb_build_object('table', z.g ->> 'table', 'id', z.g ->> 'id')))) filter (where not z.busy and z.o2 <= 40), '[]') flags
          from (select g, o, g -> 'series' ->> 0 series, _record_words(g ->> 'table', g ->> 'id') w, row_number() over (partition by g -> 'series' ->> 0 order by o) o2,
                       exists (select 1 from disposition_items i join disposition_requests d on d.id = i.request_id and d.status in ('pending_approval', 'approved') where i.table_name = g ->> 'table' and i.record_id = g ->> 'id') busy from jsonb_array_elements(due) with ordinality y(g, o)) z group by z.series) s),
      'empty', case when jsonb_array_length(due) = 0 then 'Nothing is due. A record comes up here when it is marked, its schedule is recorded as adopted, and its whole time has passed.' end);
  end if;
  if p_ref is not null then return null; end if;

  -- the front page
  n_due := jsonb_array_length(eligible_for_disposition(null, 200));
  if lvl = 5 then
    acts := acts || _gc_a('name', 'Name the records officer or counsel', 'assign_legal_role', '{}', jsonb_build_array(_gc_f('role', 'Role', 'choice', true, 'records_management_officer', '{"arg": "p_role", "options": [{"value": "records_management_officer", "label": "Records management officer"}, {"value": "legal_counsel", "label": "Counsel"}]}'),
        _gc_f('who', 'Who', 'choice', true, null, '{"arg": "p_person", "list": "staff"}'), _gc_f('ref', 'The decision that names them', 'text', true, null, '{"arg": "p_reference", "help": "Board minutes, a contract or an appointment."}')), '{"submit": "Name them", "done": "Recorded."}');
  end if;
  return jsonb_build_object('title', 'Records and retention', 'private', true,
    'intro', 'Mark records with their series, see what is due, and ask for destruction. Others approve it, and a hold always stops it.',
    'note', case when not exists (select 1 from legal_role_holders where role = 'records_management_officer' and ended_at is null) then 'No one is recorded as the records management officer. The superintendent names one here.' end,
    'tiles', jsonb_build_array(_gc_tile('Due now', n_due::text || case when n_due = 200 then ' or more' else '' end, case when n_due > 0 then 'warn' end, null, '{"screen": "Records", "ref": "due"}'),
      _gc_tile('Marked with a series', (select count(distinct (table_name, record_id)) from record_classifications)::text), _gc_tile('Retention series', (select count(distinct series_number) from retention_series where record_type = 'series')::text, null, 'search them', '{"screen": "Records", "ref": "series"}'),
      _gc_tile('Active holds', (select count(*) from legal_holds where status = 'active')::text, null, null, '{"screen": "Legal holds"}'),
      _gc_tile('Records officer', coalesce((select string_agg(_hire_strip(p.full_name), ', ') from legal_role_holders h join people p on p.id = h.person_id where h.role = 'records_management_officer' and h.ended_at is null), 'Not named'))),
    'actions', acts, 'lists', jsonb_build_object('staff', (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', _hire_strip(full_name) || coalesce(', ' || title, '')) order by full_name), '[]') from people where active and level between 2 and 4 and lvl = 5)),
    'sections', jsonb_build_array(
      _gc_sec('Requests to destroy records', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', 'DR-' || x.request_no || ': ' || left(x.reason, 100), 'detail', concat_ws(' · ', _gc_n((select count(*) from disposition_items i where i.request_id = x.id), 'record', 'records'), 'Asked for by ' || (select _hire_strip(full_name) from people where id = x.requested_by), _gc_day(x.requested_at::date)),
          'status', case x.status when 'pending_approval' then 'Waiting for ' || coalesce((select string_agg(_records_role_words(y), ', ') from unnest(x.required_roles) y where not exists (select 1 from disposition_approvals a where a.request_id = x.id and a.role = y)), 'a second person') when 'approved' then 'Approved, not carried out' when 'executed' then coalesce(x.certificate_id, 'Carried out') || case when exists (select 1 from disposition_copies dc where dc.request_id = x.id and dc.done_at is null and dc.ages_out_on is null) then ', copies still to confirm' else '' end else 'Stopped' end,
          'tone', case x.status when 'pending_approval' then 'warn' when 'approved' then 'warn' when 'executed' then 'ok' end, 'open', jsonb_build_object('screen', 'Records', 'ref', 'request:' || x.id))) order by x.requested_at desc), '[]') from (select * from disposition_requests order by requested_at desc limit 100) x), 'No one has asked to destroy anything.'),
      _gc_sec('Who holds a records role', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', h.role || ':' || h.person_id, 'title', _hire_strip(p.full_name), 'detail', initcap(left(_records_role_words(h.role), 1)) || substr(_records_role_words(h.role), 2) || coalesce(' · ' || h.reference, ''),
          'actions', case when lvl = 5 then jsonb_build_array(_gc_a('end', 'End the role', 'end_legal_role', jsonb_build_object('p_role', h.role, 'p_person', h.person_id), jsonb_build_array(_gc_f('ref', 'The decision that ends it', 'text', true, null, '{"arg": "p_reference"}')),
            '{"submit": "End it", "style": "destructive", "done": "Ended. What they signed stays on the record."}')) else '[]'::jsonb end)) order by h.role, p.full_name), '[]') from legal_role_holders h join people p on p.id = h.person_id where h.ended_at is null), 'No one yet.'),
      _gc_sec('Kinds of records', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', t.tbl, 'title', t.label, 'detail', (select _gc_n(count(distinct rc.record_id), 'is', 'are') from record_classifications rc where rc.table_name = t.tbl) || ' marked', 'open', jsonb_build_object('screen', 'Records', 'ref', 'classify:' || t.tbl)))), '[]') from _record_kinds() t), 'None.', '{"footer": "Student records are not here: no series has been matched to them yet."}'),
      _gc_sec('Adopted schedules', (select jsonb_agg(_gc_row(jsonb_build_object('id', v.k, 'title', v.t, 'detail', 'Its periods count for destruction only after the Board has adopted it.',
          'status', case legal_value('records.schedule_' || v.k || '.adopted') #>> '{}' when 'yes' then 'Adopted' when 'no' then 'Not adopted' else 'Not confirmed' end || coalesce('. A change is waiting for ' || (select string_agg(_records_role_words(m), ', ') from legal_config_versions cv, unnest(legal_change_missing_roles(cv.id)) m where cv.setting_key = 'records.schedule_' || v.k || '.adopted' and cv.status = 'pending_approval'), ''),
          'tone', case when legal_value('records.schedule_' || v.k || '.adopted') #>> '{}' = 'yes' then 'ok' else 'warn' end,
          'actions', case when exists (select 1 from legal_config_versions cv where cv.setting_key = 'records.schedule_' || v.k || '.adopted' and cv.status = 'pending_approval') then
              (select coalesce(jsonb_agg(_gc_a('ok-' || m, 'Approve as ' || _records_role_words(m), 'approve_legal_change', jsonb_build_object('p_version', cv.id, 'p_role', m), jsonb_build_array(_gc_f('n', 'Note', 'long', false, null, '{"arg": "p_note"}')), '{"submit": "Approve", "style": "primary", "confirm": "Once everyone has approved, this schedule''s periods can make records due.", "done": "Approved."}')), '[]')
                 from legal_config_versions cv, unnest(legal_change_missing_roles(cv.id)) m where cv.setting_key = 'records.schedule_' || v.k || '.adopted' and cv.status = 'pending_approval' and cv.proposed_by is distinct from me and _holds_legal_role(me, m) and not exists (select 1 from legal_config_approvals a where a.version_id = cv.id and a.approver = me))
            when legal_value('records.schedule_' || v.k || '.adopted') #>> '{}' is distinct from 'yes' then jsonb_build_array(_gc_a('adopt', 'Record that the Board adopted it', 'propose_legal_change', jsonb_build_object('p_key', 'records.schedule_' || v.k || '.adopted', 'p_value', 'yes'),
                jsonb_build_array(_gc_f('ref', 'The Board''s action', 'text', true, null, '{"arg": "p_decision_reference", "help": "The meeting date and item, or the filing with the state library."}'), _gc_f('why', 'Note', 'text', true, 'The Board adopted this schedule', '{"arg": "p_reason"}')), '{"submit": "Send for approval", "done": "Sent. The records officer and counsel each approve it before it counts."}')) else '[]'::jsonb end))) from (values ('sd', 'Schedule SD: school districts', 1), ('gr', 'Schedule GR: records common to all local governments', 2), ('tx', 'Schedule TX: property taxation', 3)) v(k, t, o)))));
end $$;

create function _gov_hold_scope_words(p_scope jsonb) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_array(
    jsonb_build_array('Every record of these kinds', (select string_agg(_record_label(x), ', ') from jsonb_array_elements_text(coalesce(p_scope -> 'tables', '[]')) x)),
    jsonb_build_array('In these series', (select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(p_scope -> 'series', '[]')) x)),
    jsonb_build_array('Of these departments', (select string_agg(coalesce((select name from org_units where id = x), x), ', ') from jsonb_array_elements_text(coalesce(p_scope -> 'departments', '[]')) x)),
    jsonb_build_array('Kept by', (select string_agg(coalesce((select _hire_strip(full_name) from people where id::text = x), x), ', ') from jsonb_array_elements_text(coalesce(p_scope -> 'custodians', '[]')) x)),
    jsonb_build_array('Made from', _gc_day(nullif(p_scope ->> 'date_from', '')::date)), jsonb_build_array('Made to', _gc_day(nullif(p_scope ->> 'date_to', '')::date)),
    jsonb_build_array('Named one by one', (select _gc_n(count(*), 'record', 'records') from jsonb_array_elements_text(coalesce(p_scope -> 'records', '[]')) having count(*) > 0))) $$;
create function _gov_hold_fields(p_at text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_array(
    _gc_f('kind', 'Every record of this kind', 'choice', false, null, jsonb_build_object('arg', p_at || '.tables', 'as', 'add', 'none', 'Any kind', 'options', (select jsonb_agg(jsonb_build_object('value', tbl, 'label', label)) from _record_kinds()))),
    _gc_f('series', 'Series numbers', 'text', false, null, jsonb_build_object('arg', p_at || '.series', 'as', 'list', 'blank', 'omit', 'help', 'Separate them with commas.')),
    _gc_f('dept', 'Department', 'choice', false, null, jsonb_build_object('arg', p_at || '.departments', 'as', 'add', 'none', 'Any department', 'options', (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', name) order by name), '[]') from org_units where kind = 'department'))),
    _gc_f('from', 'Made on or after', 'date', false, null, jsonb_build_object('arg', p_at || '.date_from', 'blank', 'omit')), _gc_f('to', 'Made on or before', 'date', false, null, jsonb_build_object('arg', p_at || '.date_to', 'blank', 'omit'))) $$;

create function _gov_desk_holds(p_ref text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); office boolean := _records_office(); h legal_holds; mine jsonb; may boolean; acts jsonb := '[]'; staff jsonb; rel boolean; n int;
begin
  select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', 'Legal hold H-' || l.hold_no, 'detail', 'Keep these records as they are. Don''t change, throw away or delete them, on paper or anywhere else, until you are told the hold has ended.',
      'status', case when x.acknowledged_at is null then 'You haven''t said you read it' else 'Read ' || _gc_day(x.acknowledged_at::date) end, 'tone', case when x.acknowledged_at is null then 'bad' else 'ok' end,
      'facts', _gov_hold_scope_words(l.scope) || jsonb_build_array(jsonb_build_array('Ask', (select _hire_strip(full_name) from people where id = l.responsible_contact))),
      'actions', case when x.acknowledged_at is null then jsonb_build_array(_gc_a('ack', 'I have read it', 'acknowledge_hold', jsonb_build_object('p_hold', l.id), '[]', '{"style": "primary", "done": "Thank you. It is on the record."}')) end)) order by l.hold_no desc), '[]') into mine
    from legal_hold_notices x join legal_holds l on l.id = x.hold_id and l.status = 'active' where x.custodian = me;
  if not office then
    if jsonb_array_length(mine) = 0 then return null; end if;
    return jsonb_build_object('title', 'Legal holds', 'private', true, 'intro', 'Records you keep that may not be changed or destroyed (Local Gov''t Code §202.002).', 'sections', jsonb_build_array(_gc_sec('Your notices', mine)));
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', _hire_strip(full_name) || coalesce(', ' || title, '')) order by full_name), '[]') into staff from people where active and level between 1 and 5;
  if p_ref is null then
    return jsonb_build_object('title', 'Legal holds', 'private', true, 'intro', 'While a hold stands, the records it covers can''t be destroyed by anyone, here or in any stack (Local Gov''t Code §202.002). Ending one destroys nothing.',
      'tiles', jsonb_build_array(_gc_tile('Active', (select count(*) from legal_holds where status = 'active')::text), _gc_tile('Due for a review', (select count(*) from legal_holds where status = 'active' and next_review_date <= current_date)::text, case when exists (select 1 from legal_holds where status = 'active' and next_review_date <= current_date) then 'warn' else 'ok' end),
        _gc_tile('Notices not read', (select count(*) from legal_hold_notices x join legal_holds l on l.id = x.hold_id and l.status = 'active' where x.acknowledged_at is null)::text)),
      'lists', jsonb_build_object('staff', staff),
      'actions', jsonb_build_array(_gc_a('place', 'Place a hold', 'place_hold', '{"p_scope": {}, "p_custodians": []}', jsonb_build_array(_gc_f('matter', 'Name of the matter', 'text', true, null, '{"arg": "p_matter"}'),
          _gc_f('type', 'What brings it about', 'choice', true, null, jsonb_build_object('arg', 'p_matter_type', 'options', (select jsonb_agg(jsonb_build_object('value', k, 'label', initcap(left(replace(k, '_', ' '), 1)) || substr(replace(k, '_', ' '), 2)) order by k) from (select jsonb_object_keys(legal_value('holds.triggers')) k union select 'other') z))),
          _gc_f('why', 'Why', 'long', true, null, '{"arg": "p_reason"}')) || _gov_hold_fields('p_scope') || jsonb_build_array(_gc_f('who', 'Tell this person to keep their records', 'choice', false, null, '{"arg": "p_custodians", "as": "add", "list": "staff", "none": "No one yet", "help": "Add more people after it is placed."}')),
        '{"submit": "Place the hold", "style": "primary", "intro": "Fill in at least one line that says which records. When you fill in several, a record has to match them all.", "done": "Hold H-{hold_no} is in place."}')),
      'sections', case when jsonb_array_length(mine) > 0 then jsonb_build_array(_gc_sec('Your notices', mine)) else '[]'::jsonb end || jsonb_build_array(_gc_sec('Active holds', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', l.id, 'title', 'H-' || l.hold_no || ': ' || l.matter_name, 'detail', concat_ws(' · ', 'Placed ' || _gc_day(l.date_initiated), (select _hire_strip(full_name) from people where id = l.responsible_contact)),
            'status', case when l.next_review_date <= current_date then 'Review was due ' || _gc_day(l.next_review_date) else 'Next review ' || _gc_day(l.next_review_date) end, 'tone', case when l.next_review_date <= current_date then 'warn' end, 'open', jsonb_build_object('screen', 'Legal holds', 'ref', l.id))) order by l.hold_no desc), '[]') from legal_holds l where l.status = 'active'), 'No hold is active.'),
        _gc_sec('Ended', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', l.id, 'title', 'H-' || l.hold_no || ': ' || l.matter_name, 'detail', concat_ws(' · ', 'Ended ' || _gc_day(l.released_at::date), (select _hire_strip(full_name) from people where id = l.released_by), l.release_note)))), '[]') from (select * from legal_holds where status = 'released' order by released_at desc limit 50) l), 'None.')));
  end if;
  if p_ref !~ '^[0-9a-f-]{36}$' then return null; end if;
  select * into h from legal_holds where id = p_ref::uuid;
  if h.id is null then return null; end if;
  may := h.status = 'active' and (_may_place_hold(me) or h.responsible_contact = me);
  rel := h.status = 'active' and (current_level() = 5 and legal_value('holds.release_authority') ? 'superintendent' or exists (select 1 from legal_role_holders x where x.person_id = me and x.ended_at is null and legal_value('holds.release_authority') ? x.role));
  if may then
    acts := acts || _gc_a('tell', 'Tell someone to keep their records', 'add_hold_custodians', jsonb_build_object('p_hold', h.id, 'p_people', '[]'::jsonb), jsonb_build_array(_gc_f('who', 'Who', 'choice', true, null, '{"arg": "p_people", "as": "add", "list": "staff"}')), '{"submit": "Send the notice", "done": "They are told."}')
      || _gc_a('more', 'Add to what it covers', 'extend_hold_scope', jsonb_build_object('p_hold', h.id, 'p_add', '{}'::jsonb), _gov_hold_fields('p_add'), '{"submit": "Add", "intro": "A line of a new sort narrows the hold, because a record has to match every line. To cover more records of another sort, place a second hold.", "done": "Saved."}')
      || _gc_a('review', 'Record a review', 'review_hold', jsonb_build_object('p_hold', h.id), jsonb_build_array(_gc_f('n', 'Why it still stands', 'long', true, null, '{"arg": "p_note"}')), '{"submit": "Record", "done": "Next review {next_review}."}');
  end if;
  if rel then acts := acts || _gc_a('end', 'End the hold', 'release_hold', jsonb_build_object('p_hold', h.id), jsonb_build_array(_gc_f('n', 'How the matter was settled', 'long', true, null, '{"arg": "p_note"}')), '{"submit": "End it", "style": "destructive", "confirm": "Its records go back to their normal time. Nothing is destroyed by this.", "done": "Ended."}'); end if;
  select count(*) into n from (select distinct table_name, record_id from record_classifications) c where _hold_covers(h.scope, c.table_name, c.record_id, coalesce((select jsonb_build_object('created_at', w ->> 'date') from (select _record_words(c.table_name, c.record_id) w) z), '{}'));
  return jsonb_build_object('title', 'H-' || h.hold_no || ': ' || h.matter_name, 'private', true, 'intro', h.reason, 'lists', jsonb_build_object('staff', staff),
    'note', case when h.status = 'released' then 'Ended ' || _gc_day(h.released_at::date) || ': ' || h.release_note when not rel then 'Ending it is for ' || (select string_agg(_records_role_words(x), ' or ') from jsonb_array_elements_text(legal_value('holds.release_authority')) x) || '.' end,
    'tiles', jsonb_build_array(_gc_tile('Contact', (select _hire_strip(full_name) from people where id = h.responsible_contact)), _gc_tile('Placed', _gc_day(h.date_initiated)), _gc_tile('Next review', _gc_day(h.next_review_date), case when h.status = 'active' and h.next_review_date <= current_date then 'warn' end), _gc_tile('Marked records it covers', n::text, null, 'records with no series are covered too')),
    'actions', acts, 'sections', jsonb_build_array(_gc_sec('What it covers', jsonb_build_array(_gc_row(jsonb_build_object('id', 'scope', 'title', 'A record has to match every line', 'detail', 'Records named one by one are always covered.', 'facts', _gov_hold_scope_words(h.scope))))),
      _gc_sec('Who was told', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', (select _hire_strip(full_name) from people where id = x.custodian), 'detail', 'Told ' || _gc_when(x.sent_at), 'status', case when x.acknowledged_at is null then 'Not read yet' else 'Read ' || _gc_when(x.acknowledged_at) end, 'tone', case when x.acknowledged_at is null then 'warn' else 'ok' end)) order by x.sent_at), '[]') from legal_hold_notices x where x.hold_id = h.id), 'No one yet.')));
end $$;

do $$ begin
  perform pg_temp.swap('_gov_desk(text,text,text)', $x$when 'Grievances' then _gov_desk_grievances(p_ref) end;$x$, $x$when 'Grievances' then _gov_desk_grievances(p_ref) when 'Records' then _gov_desk_records(p_ref, p_q) when 'Legal holds' then _gov_desk_holds(p_ref) end;$x$);
  perform pg_temp.swap('governance_app_screen(text,text,text)', $x$  if p_screen in ('District policies', 'Closed papers', 'Grievances') then$x$, $x$  if p_screen in ('District policies', 'Closed papers', 'Grievances', 'Records', 'Legal holds') then$x$);
  perform pg_temp.swap('governance_todo(jsonb)', $x$  union all
  select 'grievance:' || s.id,$x$, $x$  union all
  select 'destruction:' || r.id, 'Approve or decline: destroy records, DR-' || r.request_no, 'Look at each record before you sign', r.requested_at::date + 14, '#/governance/records?r=request:' || r.id
    from disposition_requests r where r.status = 'pending_approval' and cardinality(_disposition_sign_as(r, current_person_id())) > 0
  union all
  select 'hold:' || x.id, 'Read legal hold H-' || h.hold_no, 'Records you keep may not be changed or destroyed', x.sent_at::date + 3, '#/campus/legal-holds'
    from legal_hold_notices x join legal_holds h on h.id = x.hold_id and h.status = 'active' where x.custodian = current_person_id() and x.acknowledged_at is null
  union all
  select 'hold-review:' || h.id, 'Review legal hold H-' || h.hold_no, 'Say whether it still stands', h.next_review_date, '#/governance/legal-holds?r=' || h.id
    from legal_holds h where h.status = 'active' and h.responsible_contact = current_person_id() and h.source_task is null and h.next_review_date <= current_date + 7
  union all
  select 'grievance:' || s.id,$x$);
  perform pg_temp.swap('_stack_parts_stack_now(text)', $x$    union select 'hearer' from me$x$, $x$    union select 'custodian' from me where p_stack = 'campus' and exists (select 1 from legal_hold_notices x join legal_holds h on h.id = x.hold_id and h.status = 'active' where x.custodian = me.id)
    union select 'hearer' from me$x$);
  perform pg_temp.swap('_campus_app_may(text,text)', $x$'My team', 'Grievances')$x$, $x$'My team', 'Grievances', 'Legal holds')$x$);
end $$;

insert into app_menu_screens (stack, screen, needs) values
  ('campus', 'Legal holds', array['part:custodian']::text[]),
  ('governance', 'Records', array['part:staff', 'part:cabinet', 'part:counsel']::text[]),
  ('governance', 'Legal holds', array['part:counsel']::text[]);
select _register_app_screen('campus', 'Legal holds', 'Employee', 'Legal holds', 'lock.shield', '_campus_app_may(text,text)', 66);
select _register_app_screen('governance', 'Records', 'Board and Governance', 'Records and retention', 'archivebox', '_app_menu_may(text,text)', 170);
select _register_app_screen('governance', 'Legal holds', 'Board and Governance', 'Legal holds', 'lock.shield', '_app_menu_may(text,text)', 175);

-- ================================================================== The public side, one answer for the website and the phone
-- The Board pages a person reaches from the district's own page: the public policies, the grievance path, and the trustee's
-- portal and packets. Same shape as governance_app_screen. "signin" is said beside a sign-in box; nothing private comes with it.
create function _gov_portal_grievances(p_district text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := public_grievance_guide(p_district); m jsonb; acts jsonb := '[]'; secs jsonb := '[]'; d jsonb := o -> 'days';
begin
  if not (o ->> 'found')::boolean then return null; end if;
  m := my_grievances(p_district);
  -- Turned off, people still read the ones they filed
  if not (o ->> 'open')::boolean and jsonb_array_length(coalesce(m -> 'grievances', '[]')) = 0 then
    return jsonb_build_object('title', 'File a grievance', 'intro', 'This district doesn''t take grievances on this page. Ask its Board office how to file.', 'sections', '[]'::jsonb);
  end if;
  if (m ->> 'allowed')::boolean then
    acts := case when not (o ->> 'open')::boolean then '[]'::jsonb else jsonb_build_array(_gc_a('file', 'File a grievance', 'file_public_grievance', jsonb_build_object('p_district', p_district), jsonb_build_array(
      _gc_f('kind', 'I am a', 'choice', true, 'Parent or guardian', jsonb_build_object('arg', 'p_fields.filer_kind', 'options', _gc_words(array['Parent or guardian', 'Student', 'Community member']))),
      _gc_f('name', 'Your name', 'text', true, null, '{"arg": "p_fields.name"}'), _gc_f('phone', 'Phone', 'text', false, null, '{"arg": "p_fields.phone"}'),
      _gc_f('student', 'Student, if it is about one', 'text', false, null, '{"arg": "p_fields.student"}'),
      _gc_f('campus', 'Campus', 'choice', false, null, jsonb_build_object('arg', 'p_fields.campus', 'none', 'Not about a campus', 'options', o -> 'campuses')),
      _gc_f('knew', 'The day you learned of it', 'date', true, null, '{"arg": "p_fields.knew_on"}'),
      _gc_f('inf', 'Did you first try to settle it by talking with the district?', 'yesno', true, 'No', '{"arg": "p_fields.informal", "as": "bool"}'),
      _gc_f('told', 'The day the district told you how to file', 'date', false, null, '{"arg": "p_fields.told_on", "when": {"field": "inf", "is": "Yes"}, "blank": "omit", "help": "Leave it blank if it did not."}'),
      _gc_f('title', 'Short title', 'text', true, null, '{"arg": "p_fields.title"}'), _gc_f('summary', 'What happened', 'long', true, null, '{"arg": "p_fields.summary"}'),
      _gc_f('relief', 'What you ask the district to do', 'long', true, null, '{"arg": "p_fields.relief"}'),
      _gc_f('about', 'Who it is about', 'text', false, null, '{"arg": "p_fields.about", "help": "Full names. No one named here hears it."}'),
      _gc_f('head', 'Is it about the principal or the person in charge?', 'yesno', true, 'No', '{"arg": "p_fields.about_head", "as": "bool"}'),
      _gc_f('open', 'If the Board hears it, do you ask for an open or a closed meeting?', 'choice', false, null, jsonb_build_object('arg', 'p_fields.wants_open', 'none', 'No choice yet', 'options', _gc_words(array['Open', 'Closed'])))),
      '{"submit": "File it", "style": "primary", "confirm": "It goes to the district. The people who hear it, and the Board office, can read it. No one else can.", "done": "Filed as {case_no}. Follow it on this page."}')) end;
    secs := jsonb_build_array(_gc_sec('Your grievances', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', g ->> 'id', 'title', (g ->> 'case_no') || ': ' || (g ->> 'title'),
        'detail', concat_ws(' · ', 'Filed ' || _gc_day((g ->> 'filed_on')::date), 'Level: ' || (g ->> 'level')),
        'status', case when g ->> 'status' = 'Decided' then 'Decided' || coalesce('. Appeal by ' || _gc_day((g ->> 'appeal_by')::date), '') else g ->> 'status' end, 'tone', case g ->> 'status' when 'Open' then 'warn' when 'Decided' then 'ok' end,
        'facts', jsonb_build_array(jsonb_build_array('What happened', g ->> 'summary'), jsonb_build_array('What you asked for', g ->> 'relief')),
        'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', (s ->> 'level') || ': ' || (s ->> 'who'), 'detail', concat_ws('. ',
              coalesce('Heard ' || _gc_day((s ->> 'heard_on')::date), 'Hearing ' || _gc_when((s ->> 'hearing_at')::timestamptz) || coalesce(', ' || (s ->> 'hearing_place'), ''), 'Hearing due by ' || _gc_day((s ->> 'hearing_due')::date)),
              case when s ->> 'decided_on' is null then 'Decision due by ' || _gc_day((s ->> 'decision_due')::date) end,
              (s ->> 'outcome') || ' on ' || _gc_day((s ->> 'decided_on')::date), s ->> 'decision', 'Granted: ' || nullif(s ->> 'relief', '')))), '[]') from jsonb_array_elements(g -> 'steps') s)
          || (select coalesce(jsonb_agg(jsonb_build_object('title', case when (e ->> 'mine')::boolean then 'You: ' || lower(e ->> 'kind') else e ->> 'kind' end, 'detail', _gc_when((e ->> 'at')::timestamptz) || '. ' || (e ->> 'body'))), '[]') from jsonb_array_elements(g -> 'entries') e),
        'actions', (select coalesce(jsonb_agg(_gc_a('paper-' || (f ->> 'id'), 'Open ' || (f ->> 'title'), 'my_grievance_file', jsonb_build_object('p_district', p_district, 'p_file', f ->> 'id'), '[]', '{"kind": "paper", "done": "Opened."}')), '[]') from jsonb_array_elements(g -> 'files') f)
          || case when (g ->> 'can_add')::boolean then jsonb_build_array(
               _gc_a('add', 'Add to it', 'my_grievance_step', jsonb_build_object('p_district', p_district, 'p_id', g ->> 'id', 'p_kind', 'Add'), jsonb_build_array(_gc_f('t', 'What you are adding', 'long', true, null, '{"arg": "p_text"}')), '{"submit": "Add it", "done": "Added."}'),
               _gc_a('paper', 'Add a paper', 'add_my_grievance_file', jsonb_build_object('p_district', p_district, 'p_id', g ->> 'id'), jsonb_build_array(_gc_f('t', 'Title of the paper', 'text', true, null, '{"arg": "p_title"}')),
                 jsonb_build_object('kind', 'upload', 'place', jsonb_build_object('kind', 'my_grievance', 'ref', g ->> 'id', 'district', p_district), 'submit', 'Add it', 'done', 'Added. The people hearing it can read it.'))) else '[]'::jsonb end
          || case when (g ->> 'can_appeal')::boolean and g ->> 'status' = 'Decided' then jsonb_build_array(_gc_a('appeal', 'Appeal the decision', 'my_grievance_step', jsonb_build_object('p_district', p_district, 'p_id', g ->> 'id', 'p_kind', 'Appeal'),
               jsonb_build_array(_gc_f('t', 'Why the decision should change', 'long', true, null, '{"arg": "p_text"}')), '{"submit": "Appeal", "style": "primary", "done": "Appealed. It goes to the next level."}')) else '[]'::jsonb end
          || case when g ->> 'status' in ('Open', 'Decided') then jsonb_build_array(_gc_a('withdraw', 'Withdraw it', 'my_grievance_step', jsonb_build_object('p_district', p_district, 'p_id', g ->> 'id', 'p_kind', 'Withdraw'),
               jsonb_build_array(_gc_f('t', 'Why, if you want to say', 'long', false, null, '{"arg": "p_text"}')), '{"submit": "Withdraw it", "style": "destructive", "confirm": "The district stops hearing it. The record is kept.", "done": "Withdrawn."}')) else '[]'::jsonb end)) order by n), '[]')
      from jsonb_array_elements(m -> 'grievances') with ordinality y(g, n)), 'You have none here.'));
  end if;
  return jsonb_strip_nulls(jsonb_build_object('title', 'File a grievance', 'intro', 'A grievance is a formal complaint. The district hears it, decides in writing, and you can appeal each decision up to the Board of Trustees.',
    'note', (o ->> 'note') || ' An employee files in the staff app, under My HR.', 'signin', case when not (m ->> 'allowed')::boolean then 'Sign in with your email to file, and to follow yours. Only you and the people hearing it can read it.' end, 'private', (m ->> 'allowed')::boolean))
    || jsonb_build_object('actions', acts, 'sections', secs || jsonb_build_array(
      _gc_sec('Who hears it', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'l' || n, 'title', 'Step ' || n, 'detail', l)) order by n) from jsonb_array_elements_text(o -> 'levels') with ordinality y(l, n))),
      _gc_sec('The days that count', jsonb_build_array(
        _gc_row(jsonb_build_object('id', 'd1', 'title', format('%s days to file', d ->> 'file'), 'detail', format('Counted from the day you learned of it. If you first tried to settle it by talking, you have %s days, or %s days from the day the district told you how to file, whichever is later.', d ->> 'informal', d ->> 'told'))),
        _gc_row(jsonb_build_object('id', 'd2', 'title', format('%s days to appeal', d ->> 'appeal'), 'detail', 'Counted from the day of the decision.')),
        _gc_row(jsonb_build_object('id', 'd3', 'title', format('%s days to decide', d ->> 'decision'), 'detail', format('Counted from the hearing. The Board has %s days.', d ->> 'board_decide')))))));
end $$;

create function _gov_portal_trustee(p_district text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare h jsonb := trustee_home(p_district);
begin
  if not (h ->> 'trustee')::boolean then
    return jsonb_build_object('title', 'Trustee portal', 'intro', 'Packets, questions for staff, and your own training record.', 'signin', 'Sign in with the email address Board Services has on file for you.', 'sections', '[]'::jsonb);
  end if;
  return jsonb_build_object('title', 'Trustee portal', 'private', true, 'intro', concat_ws(', ', h -> 'member' ->> 'name', h -> 'member' ->> 'office') || '.', 'note', 'Staff see how many times a packet was opened, never who opened it.',
    'sections', jsonb_build_array(
      _gc_sec('Upcoming meetings', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', m ->> 'id', 'title', _gc_day((m ->> 'date')::date) || ', ' || (m ->> 'kind') || ' meeting', 'detail', concat_ws(' · ', _gc_time((m ->> 'time')::time), m ->> 'place'),
          'status', case when m -> 'packet' ->> 'id' is null then case when (m ->> 'agenda_published')::boolean then 'Agenda published, no packet yet' else 'No agenda yet' end
                         else 'Packet version ' || (m -> 'packet' ->> 'version') || ', ' || _gc_n((m -> 'packet' ->> 'items')::int, 'item', 'items') || case when (m -> 'packet' ->> 'agenda_changed')::boolean then '. The agenda has changed since' when (m -> 'packet' ->> 'opened')::boolean then '. You opened it' else '' end end,
          'tone', case when (m -> 'packet' ->> 'agenda_changed')::boolean then 'warn' when m -> 'packet' ->> 'id' is not null then 'ok' end, 'open', case when m -> 'packet' ->> 'id' is not null then jsonb_build_object('screen', 'Packet', 'ref', m -> 'packet' ->> 'id') end)) order by n), '[]')
        from jsonb_array_elements(h -> 'meetings') with ordinality y(m, n)), 'No upcoming meeting is scheduled.', jsonb_build_object('actions', (select coalesce(jsonb_agg(_gc_a('ask-' || (m ->> 'id'), 'Ask about ' || _gc_day((m ->> 'date')::date), 'ask_trustee_question', jsonb_build_object('p_district', p_district, 'p_meeting', m ->> 'id', 'p_item', null),
          jsonb_build_array(_gc_f('i', 'About', 'choice', false, null, jsonb_build_object('arg', 'p_item', 'none', 'The meeting in general', 'options', (select coalesce(jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', x ->> 'title')), '[]') from jsonb_array_elements(m -> 'items') x))),
            _gc_f('q', 'Your question', 'long', true, null, '{"arg": "p_question"}')), '{"title": "Ask staff a question", "submit": "Send", "done": "Sent to Board Services.", "intro": "The answer goes to every trustee. Do not put anything from a closed session in a question."}') order by n), '[]') from jsonb_array_elements(h -> 'meetings') with ordinality y(m, n)))),
      _gc_sec('Closed-session papers', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', c ->> 'id', 'title', c ->> 'title', 'detail', _gc_day((c ->> 'date')::date) || ' meeting. It closes when the meeting day is over. Do not share it.',
          'actions', jsonb_build_array(_gc_a('open', 'Open the paper', 'trustee_closed_paper', jsonb_build_object('p_district', p_district, 'p_paper', c ->> 'id'), '[]', '{"kind": "paper", "done": "Opened."}'))))), '[]') from jsonb_array_elements(h -> 'closed_papers') c), 'None is open to you now.'),
      _gc_sec('Questions', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', q ->> 'id', 'title', q ->> 'question', 'detail', concat_ws(' · ', q ->> 'asked_by', _gc_when((q ->> 'asked_at')::timestamptz), 'about ' || (q ->> 'item')), 'status', case when q ->> 'answer' is null then 'Waiting for an answer' else 'Answered ' || _gc_day((q ->> 'answered_at')::timestamptz::date) end,
          'tone', case when q ->> 'answer' is null then 'warn' else 'ok' end, 'body', q ->> 'answer', 'actions', case when q ->> 'answer' is null and (q ->> 'mine')::boolean then jsonb_build_array(_gc_a('wd', 'Withdraw it', 'withdraw_trustee_question', jsonb_build_object('p_district', p_district, 'p_question', q ->> 'id'), '[]', '{"done": "Withdrawn."}')) else '[]'::jsonb end)) order by n), '[]')
        from jsonb_array_elements(h -> 'questions') with ordinality y(q, n)), 'No questions yet.', '{"footer": "Every answer goes to every trustee."}'),
      _gc_sec('Your training', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 't' || n, 'title', t ->> 'name', 'detail', concat_ws(' · ', t ->> 'basis', (t ->> 'hours_done') || ' of ' || (t ->> 'hours_needed') || ' hours', 'due ' || _gc_day((t ->> 'due_on')::date)), 'status', t ->> 'status')) order by n), '[]')
        from jsonb_array_elements(h -> 'training') with ordinality y(t, n)), 'No training is being tracked for you yet.', '{"footer": "Board Services records each completion. Ask them if something here is wrong."}')));
end $$;

create function _gov_portal_packet(p_district text, p_ref text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k jsonb;
begin
  if coalesce(p_ref, '') !~ '^[0-9a-f-]{36}$' then return null; end if;
  k := trustee_packet(p_district, p_ref::uuid);
  if not (k ->> 'allowed')::boolean then return k; end if;
  return jsonb_build_object('title', 'Packet for ' || _gc_day((k -> 'meeting' ->> 'date')::date), 'private', true, 'intro', concat_ws(' ', k -> 'meeting' ->> 'kind', 'meeting. Version', k ->> 'version', 'published', _gc_day((k ->> 'published_at')::timestamptz::date) || '.', k ->> 'note'),
    'note', case when (k ->> 'agenda_changed')::boolean then 'The agenda has changed since this packet was published. Board Services will publish a new one. ' else '' end || 'Opening it is counted, not named.'
      || case when (k ->> 'closed_left_out')::int > 0 then ' ' || _gc_n((k ->> 'closed_left_out')::int, 'closed-session item is', 'closed-session items are') || ' not in it.' else '' end,
    'sections', jsonb_build_array(_gc_sec('Items', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', i ->> 'item', 'title', (i ->> 'position') || '. ' || (i ->> 'title'), 'detail', concat_ws(' · ', i ->> 'section', _gc_item_type(i ->> 'action_type'), _gc_money((i ->> 'amount')::numeric), i ->> 'funding_source'),
        'facts', jsonb_build_array(jsonb_build_array('Summary', i ->> 'summary'), jsonb_build_array('Background', i ->> 'background'), jsonb_build_array('Staff recommendation', i ->> 'recommendation')),
        'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', d ->> 'title', 'detail', 'No file is stored for this one. Ask Board Services.')), '[]') from jsonb_array_elements(coalesce(i -> 'documents', '[]')) d where not coalesce((d ->> 'file')::boolean, false)),
        'actions', (select coalesce(jsonb_agg(_gc_a('paper-' || (d ->> 'id'), 'Open ' || (d ->> 'title'), 'trustee_paper', jsonb_build_object('p_district', p_district, 'p_packet', k ->> 'id', 'p_document', d ->> 'id'), '[]', '{"kind": "paper", "done": "Opened."}')), '[]') from jsonb_array_elements(coalesce(i -> 'documents', '[]')) d where (d ->> 'file')::boolean))) order by (i ->> 'position')::int), '[]')
      from jsonb_array_elements(k -> 'items') i), 'This packet has no items.', jsonb_build_object('footer', 'Fingerprint (SHA-256): ' || coalesce(k ->> 'fingerprint', 'none')))));
end $$;

create function _gov_portal_policies(p_district text, p_ref text, p_q text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; ps jsonb;
begin
  if p_ref is not null then
    if p_ref !~ '^[0-9a-f-]{36}$' then return null; end if;
    o := public_policy(p_district, p_ref::uuid);
    if not (o ->> 'allowed')::boolean then return o; end if;
    return jsonb_build_object('title', (o ->> 'code') || ' (' || upper(o ->> 'kind') || ') ' || (o ->> 'title'), 'intro', coalesce('Adopted ' || _gc_day((o ->> 'adopted_on')::date), 'No adoption date on file') || '. Version ' || (o ->> 'version') || ', in force.',
      'sections', jsonb_build_array(_gc_sec('The policy', '[]', 'The text is not on file here. Ask the district for the adopted copy.', jsonb_build_object('text', o ->> 'body'))));
  end if;
  o := public_policies(p_district, p_q);
  if not (o ->> 'found')::boolean then return null; end if;
  ps := coalesce(o -> 'policies', '[]');
  return jsonb_build_object('title', 'Board policies', 'intro', case when (o ->> 'open')::boolean then 'Policies the Board of Trustees has adopted and that are in force today.' else 'The district hasn''t put any policy on this page. Ask it for the one you need.' end,
    'search', case when (o ->> 'open')::boolean then jsonb_build_object('prompt', 'Search codes, titles and text', 'q', o ->> 'q') end,
    'sections', (select coalesce(jsonb_agg(_gc_sec('Section ' || sec, rws) order by sec), '[]') from (
      select left(x ->> 'code', 1) sec, jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', (x ->> 'code') || ' (' || upper(x ->> 'kind') || ') ' || (x ->> 'title'),
          'detail', concat_ws(' · ', coalesce('Adopted ' || _gc_day((x ->> 'adopted_on')::date), 'No adoption date on file'), case when x ->> 'found_in' = 'text' then 'Found in the text' end), 'open', jsonb_build_object('screen', 'Policies', 'ref', x ->> 'id'))) order by x ->> 'code') rws
        from jsonb_array_elements(ps) x group by 1) z),
    'empty', case when jsonb_array_length(ps) = 0 and (o ->> 'open')::boolean then 'No policy matches.' end);
end $$;

-- Anyone may ask: each part asks again who is there (_gov_trustee_for, _grievance_visitor), and the policies are the public ones
create function public_board_screen(p_district text, p_screen text, p_ref text default null, p_q text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r jsonb; ref text := nullif(trim(coalesce(p_ref, '')), ''); q text := left(nullif(trim(coalesce(p_q, '')), ''), 100);
begin
  r := case p_screen when 'Policies' then _gov_portal_policies(p_district, ref, q) when 'Grievance' then _gov_portal_grievances(p_district) when 'Trustee' then _gov_portal_trustee(p_district) when 'Packet' then _gov_portal_packet(p_district, ref) end;
  if r is null then return jsonb_build_object('allowed', false, 'reason', 'That page is not here. Check the link, or ask the district.'); end if;
  return jsonb_build_object('allowed', true, 'screen', p_screen, 'stack', 'portal', 'ref', ref) || r;
end $$;

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('_records_office', '_record_kinds', '_record_can_go', '_record_label', '_record_words', '_record_date', '_retention_counts_from', 'classify_records',
      '_disposition_sign_as', '_disposition_ask_signers', 'cancel_destruction', '_disposition_may_run', '_record_file', 'disposed_file_access', 'confirm_copy_destroyed', 'disposition_certificate', '_hold_notice_sent', 'add_hold_custodians', 'review_hold', 'end_legal_role',
      '_records_role_words', '_records_method_words', '_gov_desk_records', '_gov_hold_scope_words', '_gov_hold_fields', '_gov_desk_holds', 'execute_destruction', 'eligible_for_disposition',
      '_gov_portal_grievances', '_gov_portal_trustee', '_gov_portal_packet', '_gov_portal_policies', 'public_board_screen') loop
    execute format('revoke all on function %s from public, anon', f);
    if f::text !~ '^_' then execute format('grant execute on function %s to authenticated', f); end if;
  end loop;
end $$;
grant execute on function public_board_screen(text, text, text, text) to anon;

select _hand_functions_to_app();
