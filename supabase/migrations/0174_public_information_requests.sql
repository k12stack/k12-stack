-- 0174 Public Information Stack, phase 2: the stack, the request record and its history
-- (docs/work-orders/2026-12-06-public-information.md; design in docs/design/public-information.md).
-- Module `public_information`, department Public Information Office.
--
-- What this is: the district's file on each public information request. The request is kept exactly as it arrived, with
-- when and how it arrived, sealed with a fingerprint. Everything staff do afterwards is a dated entry in its history.
--
-- Rules of the stack, set here:
--   * The original is never changed. The words of the request, when it was received and how it arrived cannot be edited
--     by anyone; the database refuses. Staff keep their own working summary beside it.
--   * The history is append-only. An entry is never edited or removed.
--   * A requestor does not have to give a name. Nothing here asks why the records are wanted.
--   * Each request owns one task in the core engine, so assignment and delegation work as they do everywhere, and the
--     legal hold the core places on a public information task (0070) is placed here too.
--   * No deadline is counted yet. Chapter 552's rules are read into the legal baseline in the next phase; until then the
--     screens show how long ago a request arrived, as a fact, and say that statutory dates are not counted.
--   * Nothing is released from here yet, and no model is used.

insert into stacks (id, name) values ('public_information', 'Public Information') on conflict (id) do nothing;
insert into stack_catalog (app_id, name, default_chief, status, sort)
  values ('public_information', 'Public Information Stack', 'cos', 'live', 41) on conflict (app_id) do nothing;
insert into catalog_departments (department_id, app_id, department_name, stack_id, sort)
  values ('public_information_office', 'public_information', 'Public Information Office', 'public_information', 1) on conflict (department_id) do nothing;

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('pir.view',    'Clerk', null::int, 'Public Information Office: see requests, who made them and their history'),
  ('pir.view',    null, 4, 'Chiefs and the superintendent see public information requests'),
  ('pir.intake',  'Clerk', null, 'Public Information Office: enter a request that arrived by mail, email or in person, and add notes'),
  ('pir.manage',  'Specialist', null, 'Public Information Office Specialist and above: name the coordinator, keep the working summary, move a request along'),
  ('pir.close',   'Manager', null, 'Public Information Office Manager and above close a request or record a withdrawal')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'public_information_office' where action like 'pir.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'public_information_office');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Public Information', v.label, v.value_type, 'department:public_information_office'
  from organizations o, (values
  ('pir_tracking_prefix', '"PIR"'::jsonb, 'A district choice. No law sets it. Tracking numbers read PREFIX-YEAR-NUMBER, counted from 1 each calendar year.', 'Letters at the start of a tracking number', 'text')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ tables
create table pir_counters (year int not null, last_no int not null default 0);
create table pir_requests (
  id uuid primary key default gen_random_uuid(),
  tracking_no text not null,
  -- the original, as it arrived: never edited
  request_text text not null check (length(trim(request_text)) >= 10),
  received_at timestamptz not null, channel text not null check (channel in ('Email', 'Mail', 'In person', 'Fax', 'Other')),
  original_sha256 text not null, original_document uuid references documents(id),
  -- the requestor, as they gave themselves. None of it is required.
  requestor_name text, requestor_email text, requestor_phone text, requestor_address text, requestor_organization text,
  -- what was asked for, as staff read it
  date_from date, date_to date,
  delivery text not null default 'No preference stated' check (delivery in ('Electronic copies', 'Paper copies', 'Inspection in person', 'No preference stated')),
  category text, summary text,
  status text not null default 'Received' check (status in ('Received', 'In progress', 'Awaiting requestor', 'Closed', 'Withdrawn')),
  close_reason text check (close_reason in ('Released in full', 'Released in part', 'No responsive information', 'Withdrawn by the requestor', 'Duplicate of another request', 'Other')),
  closed_at timestamptz, closed_by uuid references people(id),
  coordinator uuid references people(id), task uuid references tasks(id),
  late_entry_reason text,                          -- why it was entered more than a day after it arrived
  sample boolean not null default false, entered_by uuid references people(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check (date_from is null or date_to is null or date_from <= date_to)
);
create table pir_events (
  id bigserial primary key,   -- a default the sandbox copy can renumber (0013); an identity column has none
  request uuid not null references pir_requests(id),
  kind text not null check (kind in ('Received', 'Original attached', 'Coordinator named', 'Details changed', 'Status changed', 'Note', 'Closed', 'Withdrawn', 'Reopened')),
  detail text not null, data jsonb not null default '{}',
  by uuid references people(id), at timestamptz not null default now()
);
select _org_table(t) from unnest(array['pir_counters', 'pir_requests', 'pir_events']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['pir_requests', 'pir_events']::regclass[]) t;
alter table pir_counters add primary key (org_id, year);
create unique index pir_requests_tracking on pir_requests (org_id, tracking_no);
create index on pir_requests (status, received_at);
create index on pir_events (request, at);
revoke select on pir_counters, pir_requests, pir_events from authenticated;

-- The original cannot be edited, by a server function or by anyone else. The scan of the original is attached once.
create or replace function _pir_keep_original() returns trigger language plpgsql set search_path = public as $$
begin
  if new.request_text is distinct from old.request_text or new.received_at is distinct from old.received_at or new.channel is distinct from old.channel
     or new.original_sha256 is distinct from old.original_sha256 or new.tracking_no is distinct from old.tracking_no
     or (old.original_document is not null and new.original_document is distinct from old.original_document) then
    raise exception 'The original request, when it was received and how it arrived are never changed.' using errcode = 'check_violation';
  end if;
  return new;
end $$;
create trigger pir_keep_original before update on pir_requests for each row execute function _pir_keep_original();
create or replace function _pir_history_only_grows() returns trigger language plpgsql set search_path = public as $$
begin
  raise exception 'The history of a request is never edited or removed.' using errcode = 'check_violation';
end $$;
create trigger pir_history_only_grows before update or delete on pir_events for each row execute function _pir_history_only_grows();

-- ------------------------------------------------------------------ helpers
create or replace function _pir_can(p_action text) returns boolean language sql stable security definer set search_path = public as $$
  select check_authority(current_person_id(), p_action, 'public_information_office') is null   -- null means nothing stands in the way
$$;
-- The district's own date and clock, not the database's.
create or replace function _pir_tz() returns text language sql stable security definer set search_path = public as $$
  select coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago')
$$;
create or replace function _pir_today() returns date language sql stable security definer set search_path = public as $$
  select (now() at time zone _pir_tz())::date
$$;
create or replace function _pir_log(p_request uuid, p_kind text, p_detail text, p_data jsonb default '{}') returns void language sql security definer set search_path = public as $$
  insert into pir_events (request, kind, detail, data, by) values (p_request, p_kind, p_detail, coalesce(p_data, '{}'), current_person_id())
$$;
revoke all on function _pir_can(text), _pir_tz(), _pir_today(), _pir_log(uuid, text, text, jsonb) from public, anon, authenticated;

-- ------------------------------------------------------------------ intake
-- A request that reached the district by mail, email, fax or in person, entered by staff. (Filing online is a later phase.)
create or replace function pir_intake(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.intake', 'public_information_office'); f jsonb := coalesce(p_fields, '{}'); me uuid := current_person_id();
        txt text := f ->> 'request_text'; rec timestamptz; yr int; n int; tno text; rid uuid; tid uuid; who text; coord uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(coalesce(trim(txt), '')) < 10 then return refuse('pir.intake', 'Enter the request in the requestor''s own words, exactly as it was written.'); end if;
  if coalesce(f ->> 'channel', '') not in ('Email', 'Mail', 'In person', 'Fax', 'Other') then return refuse('pir.intake', 'Say how it arrived: email, mail, in person, fax or another way.'); end if;
  if nullif(f ->> 'received_at', '') is null then return refuse('pir.intake', 'Give the date and time the district received it.'); end if;
  rec := (f ->> 'received_at')::timestamptz;
  if rec > now() + interval '5 minutes' then return refuse('pir.intake', 'The time it was received cannot be in the future.'); end if;
  if rec < now() - interval '36 hours' and length(coalesce(trim(f ->> 'late_entry_reason'), '')) < 5 then
    return refuse('pir.intake', 'This request arrived more than a day ago. Say why it is being entered now; the reason is kept with the request.'); end if;
  if coalesce(f ->> 'delivery', 'No preference stated') not in ('Electronic copies', 'Paper copies', 'Inspection in person', 'No preference stated') then return refuse('pir.intake', 'That is not a way to deliver records.'); end if;
  if nullif(f ->> 'requestor_email', '') is not null and f ->> 'requestor_email' !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then return refuse('pir.intake', 'That email address does not look right.'); end if;
  if nullif(f ->> 'date_from', '') is not null and nullif(f ->> 'date_to', '') is not null and (f ->> 'date_from')::date > (f ->> 'date_to')::date then return refuse('pir.intake', 'The date range ends before it starts.'); end if;

  -- the year is the district's year on the day it was received
  yr := extract(year from rec at time zone _pir_tz())::int;
  insert into pir_counters (year, last_no) values (yr, 1) on conflict (org_id, year) do update set last_no = pir_counters.last_no + 1 returning last_no into n;
  tno := format('%s-%s-%s', upper(coalesce(nullif(regexp_replace(_setting('pir_tracking_prefix') #>> '{}', '[^A-Za-z0-9]', '', 'g'), ''), 'PIR')), yr, lpad(n::text, 4, '0'));
  who := coalesce(nullif(trim(f ->> 'requestor_name'), ''), 'A requestor who gave no name');
  coord := coalesce((select head_person from org_units where id = 'public_information_office'), me);

  insert into pir_requests (tracking_no, request_text, received_at, channel, original_sha256, requestor_name, requestor_email, requestor_phone, requestor_address, requestor_organization,
      date_from, date_to, delivery, category, late_entry_reason, coordinator, entered_by)
    values (tno, txt, rec, f ->> 'channel', encode(sha256(convert_to(concat_ws(E'\n', tno, to_char(rec at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), f ->> 'channel', txt), 'UTF8')), 'hex'),
      nullif(trim(f ->> 'requestor_name'), ''), nullif(lower(trim(f ->> 'requestor_email')), ''), nullif(trim(f ->> 'requestor_phone'), ''), nullif(trim(f ->> 'requestor_address'), ''), nullif(trim(f ->> 'requestor_organization'), ''),
      nullif(f ->> 'date_from', '')::date, nullif(f ->> 'date_to', '')::date, coalesce(f ->> 'delivery', 'No preference stated'), nullif(trim(f ->> 'category'), ''),
      nullif(trim(f ->> 'late_entry_reason'), ''), coord, me)
    returning id into rid;
  -- the request's task: the core places its legal hold on a public information task (0070)
  insert into tasks (kind, title, details, requestor, created_by)
    values ('public_information', tno || ': ' || left(regexp_replace(txt, '\s+', ' ', 'g'), 80), format('Public information request %s, received %s by %s. Open it in the Public Information Stack.', tno, to_char(rec at time zone _pir_tz(), 'FMMonth FMDD, YYYY'), lower(f ->> 'channel')), who, me)
    returning id into tid;
  insert into task_assignments (task_id, assignee, assigned_by) values (tid, coord, me);
  update pir_requests set task = tid where id = rid;
  perform _pir_log(rid, 'Received', format('Received by %s on %s. Entered by staff%s.', lower(f ->> 'channel'), to_char(rec at time zone _pir_tz(), 'FMMonth FMDD, YYYY "at" FMHH12:MI am'),
                   coalesce(' (' || nullif(trim(f ->> 'late_entry_reason'), '') || ')', '')), jsonb_build_object('channel', f ->> 'channel', 'received_at', rec));
  perform write_audit('pir.intake', 'Allowed', format('Entered %s', tno));
  perform _publish('public_information.request.received', jsonb_build_object('request', rid, 'tracking_no', tno, 'channel', f ->> 'channel', 'received_at', rec), null);
  return a || jsonb_build_object('id', rid, 'tracking_no', tno);
end $$;

-- The scan or file of the original, attached once. It is a document in the document store, with its own fingerprint.
create or replace function pir_attach_original(p_id uuid, p_document uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.intake', 'public_information_office'); r pir_requests; d documents;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from pir_requests where id = p_id;
  if not found then return refuse('pir.intake', 'No such request.'); end if;
  if r.original_document is not null then return refuse('pir.intake', 'The original is already attached. It is not replaced.'); end if;
  select * into d from documents where id = p_document;
  if not found then return refuse('pir.intake', 'No such document.'); end if;
  update pir_requests set original_document = p_document, updated_at = now() where id = p_id;
  perform _pir_log(p_id, 'Original attached', format('The original was attached: %s (fingerprint %s).', d.title, left(d.sha256, 12)), jsonb_build_object('document', p_document, 'sha256', d.sha256));
  return a;
end $$;

-- Staff's working details. The original is not among them. Each change is written to the history with what it was before.
create or replace function pir_update(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); f jsonb := coalesce(p_fields, '{}'); r pir_requests; changed text[] := '{}'; k text; old_v text; new_v text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from pir_requests where id = p_id;
  if not found then return refuse('pir.manage', 'No such request.'); end if;
  if f ?| array['request_text', 'received_at', 'channel', 'tracking_no', 'original_sha256'] then return refuse('pir.manage', 'The original request, when it was received and how it arrived are never changed.'); end if;
  if r.status in ('Closed', 'Withdrawn') then return refuse('pir.manage', 'This request is closed. Reopen it to change it.'); end if;
  if f ? 'delivery' and f ->> 'delivery' not in ('Electronic copies', 'Paper copies', 'Inspection in person', 'No preference stated') then return refuse('pir.manage', 'That is not a way to deliver records.'); end if;
  if nullif(f ->> 'requestor_email', '') is not null and f ->> 'requestor_email' !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then return refuse('pir.manage', 'That email address does not look right.'); end if;
  if nullif(f ->> 'coordinator', '') is not null and not exists (select 1 from people where id = (f ->> 'coordinator')::uuid and active) then return refuse('pir.manage', 'No such person.'); end if;
  foreach k in array array['requestor_name', 'requestor_email', 'requestor_phone', 'requestor_address', 'requestor_organization', 'date_from', 'date_to', 'delivery', 'category', 'summary', 'coordinator'] loop
    if f ? k then
      old_v := to_jsonb(r) ->> k; new_v := nullif(trim(f ->> k), '');
      if old_v is distinct from new_v then changed := changed || k; end if;
    end if;
  end loop;
  if cardinality(changed) = 0 then return a || jsonb_build_object('changed', 0); end if;
  update pir_requests set
    requestor_name = case when f ? 'requestor_name' then nullif(trim(f ->> 'requestor_name'), '') else requestor_name end,
    requestor_email = case when f ? 'requestor_email' then nullif(lower(trim(f ->> 'requestor_email')), '') else requestor_email end,
    requestor_phone = case when f ? 'requestor_phone' then nullif(trim(f ->> 'requestor_phone'), '') else requestor_phone end,
    requestor_address = case when f ? 'requestor_address' then nullif(trim(f ->> 'requestor_address'), '') else requestor_address end,
    requestor_organization = case when f ? 'requestor_organization' then nullif(trim(f ->> 'requestor_organization'), '') else requestor_organization end,
    date_from = case when f ? 'date_from' then nullif(f ->> 'date_from', '')::date else date_from end,
    date_to = case when f ? 'date_to' then nullif(f ->> 'date_to', '')::date else date_to end,
    delivery = coalesce(f ->> 'delivery', delivery),
    category = case when f ? 'category' then nullif(trim(f ->> 'category'), '') else category end,
    summary = case when f ? 'summary' then nullif(trim(f ->> 'summary'), '') else summary end,
    coordinator = case when f ? 'coordinator' then nullif(f ->> 'coordinator', '')::uuid else coordinator end, updated_at = now()
   where id = p_id;
  if 'coordinator' = any (changed) then
    perform _pir_log(p_id, 'Coordinator named', format('Coordinator: %s.', coalesce((select full_name from people where id = nullif(f ->> 'coordinator', '')::uuid), 'no one')), jsonb_build_object('was', r.coordinator));
    if nullif(f ->> 'coordinator', '') is not null and r.task is not null then
      insert into task_assignments (task_id, assignee, assigned_by) select r.task, (f ->> 'coordinator')::uuid, current_person_id()
       where not exists (select 1 from task_assignments x where x.task_id = r.task and x.assignee = (f ->> 'coordinator')::uuid);
    end if;
  end if;
  if cardinality(array_remove(changed, 'coordinator')) > 0 then
    perform _pir_log(p_id, 'Details changed', 'Changed: ' || array_to_string(array(select replace(x, '_', ' ') from unnest(array_remove(changed, 'coordinator')) x), ', ') || '.',
      jsonb_build_object('was', (select jsonb_object_agg(x, to_jsonb(r) -> x) from unnest(array_remove(changed, 'coordinator')) x)));
  end if;
  return a || jsonb_build_object('changed', cardinality(changed));
end $$;

create or replace function pir_note(p_id uuid, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.intake', 'public_information_office');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from pir_requests where id = p_id) then return refuse('pir.intake', 'No such request.'); end if;
  if length(coalesce(trim(p_note), '')) < 3 then return refuse('pir.intake', 'Write the note.'); end if;
  perform _pir_log(p_id, 'Note', trim(p_note));
  return a;
end $$;

-- Received -> In progress <-> Awaiting requestor -> Closed or Withdrawn (a Manager), and back by reopening.
-- A status here is the office's own bookkeeping. It starts, stops and tolls no statutory clock; that comes with the rules.
create or replace function pir_set_status(p_id uuid, p_to text, p_note text default null, p_reason text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r pir_requests; act text; a jsonb;
begin
  select * into r from pir_requests where id = p_id;
  if not found then return refuse('pir.manage', 'No such request.'); end if;
  act := case when p_to in ('Closed', 'Withdrawn') or r.status in ('Closed', 'Withdrawn') then 'pir.close' else 'pir.manage' end;
  a := authorize(act, 'public_information_office');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_to = r.status then return refuse(act, format('This request is already "%s".', r.status)); end if;
  if p_to = 'Closed' and r.status in ('Received', 'In progress', 'Awaiting requestor') then
    if coalesce(p_reason, '') not in ('Released in full', 'Released in part', 'No responsive information', 'Duplicate of another request', 'Other') then return refuse(act, 'Say how it ended: released in full, released in part, no responsive information, a duplicate, or other.'); end if;
    if length(coalesce(trim(p_note), '')) < 5 then return refuse(act, 'Add a note on how the request was answered. It is kept with the request.'); end if;
    update pir_requests set status = 'Closed', close_reason = p_reason, closed_at = now(), closed_by = current_person_id(), updated_at = now() where id = p_id;
    update tasks set status = 'Complete' where id = r.task and status <> 'Complete';
    perform _pir_log(p_id, 'Closed', format('Closed: %s. %s', lower(p_reason), trim(p_note)), jsonb_build_object('reason', p_reason, 'was', r.status));
    perform _publish('public_information.request.closed', jsonb_build_object('request', p_id, 'tracking_no', r.tracking_no, 'reason', p_reason), null);
  elsif p_to = 'Withdrawn' and r.status in ('Received', 'In progress', 'Awaiting requestor') then
    if length(coalesce(trim(p_note), '')) < 10 then return refuse(act, 'Say how the requestor withdrew it and when: in writing, by email, by phone. Whether a request is treated as withdrawn by law is not decided here.'); end if;
    update pir_requests set status = 'Withdrawn', close_reason = 'Withdrawn by the requestor', closed_at = now(), closed_by = current_person_id(), updated_at = now() where id = p_id;
    update tasks set status = 'Complete' where id = r.task and status <> 'Complete';
    perform _pir_log(p_id, 'Withdrawn', 'Withdrawn by the requestor. ' || trim(p_note), jsonb_build_object('was', r.status));
    perform _publish('public_information.request.closed', jsonb_build_object('request', p_id, 'tracking_no', r.tracking_no, 'reason', 'Withdrawn by the requestor'), null);
  elsif p_to = 'In progress' and r.status in ('Closed', 'Withdrawn') then
    if length(coalesce(trim(p_note), '')) < 5 then return refuse(act, 'Say why it is reopened.'); end if;
    update pir_requests set status = 'In progress', close_reason = null, closed_at = null, closed_by = null, updated_at = now() where id = p_id;
    update tasks set status = 'Open' where id = r.task;
    perform _pir_log(p_id, 'Reopened', 'Reopened. ' || trim(p_note), jsonb_build_object('was', r.status));
  elsif (p_to = 'In progress' and r.status in ('Received', 'Awaiting requestor')) or (p_to = 'Awaiting requestor' and r.status in ('Received', 'In progress')) then
    if p_to = 'Awaiting requestor' and length(coalesce(trim(p_note), '')) < 5 then return refuse(act, 'Say what the office is waiting on from the requestor.'); end if;
    update pir_requests set status = p_to, updated_at = now() where id = p_id;
    perform _pir_log(p_id, 'Status changed', format('%s. %s', p_to, coalesce(trim(p_note), '')), jsonb_build_object('was', r.status, 'to', p_to));
  else
    return refuse(act, format('A request that is "%s" does not move to "%s".', r.status, coalesce(p_to, '')));
  end if;
  perform write_audit(act, 'Allowed', format('%s: %s', r.tracking_no, p_to));
  return a;
end $$;

-- ------------------------------------------------------------------ the screens
create or replace function pir_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with t as (select _pir_today() d),
       o as (select r.*, (select d from t) - (r.received_at at time zone _pir_tz())::date age from pir_requests r where r.status in ('Received', 'In progress', 'Awaiting requestor'))
  select jsonb_build_object('allowed', true, 'can_intake', _pir_can('pir.intake'), 'today', (select d from t),
    'deadlines', 'Statutory dates are not counted yet. Pause and confirm each date against Government Code chapter 552 until the rules are read into the system.',
    'counts', jsonb_build_object('open', (select count(*) from o), 'received', (select count(*) from o where status = 'Received'), 'in_progress', (select count(*) from o where status = 'In progress'),
        'awaiting_requestor', (select count(*) from o where status = 'Awaiting requestor'),
        'new_this_month', (select count(*) from pir_requests r, t where date_trunc('month', r.received_at at time zone _pir_tz()) = date_trunc('month', t.d::timestamp)),
        'closed_this_month', (select count(*) from pir_requests r, t where r.status in ('Closed', 'Withdrawn') and date_trunc('month', r.closed_at at time zone _pir_tz()) = date_trunc('month', t.d::timestamp)),
        'no_coordinator', (select count(*) from o where coordinator is null), 'no_original', (select count(*) from o where original_document is null and channel <> 'Email')),
    -- how long each open request has been with the district, in calendar days: a fact, not a deadline
    'ages', (select jsonb_build_object('d0_3', count(*) filter (where age <= 3), 'd4_7', count(*) filter (where age between 4 and 7), 'd8_14', count(*) filter (where age between 8 and 14), 'd15', count(*) filter (where age >= 15)) from o),
    'oldest', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'tracking_no', x.tracking_no, 'age', x.age, 'status', x.status, 'summary', coalesce(x.summary, left(regexp_replace(x.request_text, '\s+', ' ', 'g'), 110)),
                 'coordinator', p.full_name, 'sample', x.sample) order by x.age desc, x.tracking_no), '[]')
               from (select * from o order by age desc, tracking_no limit 8) x left join people p on p.id = x.coordinator),
    'by_channel', (select coalesce(jsonb_agg(jsonb_build_object('channel', c, 'n', n) order by n desc, c), '[]') from (select channel c, count(*) n from pir_requests r, t where r.received_at > t.d - 365 group by 1) x),
    'by_category', (select coalesce(jsonb_agg(jsonb_build_object('category', c, 'n', n) order by n desc, c), '[]') from (select coalesce(category, 'Not categorized') c, count(*) n from pir_requests r, t where r.received_at > t.d - 365 group by 1) x),
    'recent', (select coalesce(jsonb_agg(jsonb_build_object('at', e.at, 'kind', e.kind, 'detail', left(e.detail, 160), 'request', e.request, 'tracking_no', r.tracking_no, 'by', p.full_name) order by e.at desc, e.id desc), '[]')
                 from (select * from pir_events order by at desc, id desc limit 12) e join pir_requests r on r.id = e.request left join people p on p.id = e.by))
   where _pir_can('pir.view')
$$;

create or replace function pir_request_list(p_status text default 'open', p_search text default null) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_intake', _pir_can('pir.intake'), 'today', _pir_today(), 'status', p_status,
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name) order by p.full_name), '[]') from people p where p.active and p.level between 1 and 5
                  and exists (select 1 from role_assignments ra where ra.person_id = p.id and ra.department_id = 'public_information_office')),
    'requests', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'tracking_no', r.tracking_no, 'received_at', r.received_at, 'age', _pir_today() - (r.received_at at time zone _pir_tz())::date,
        'channel', r.channel, 'requestor', coalesce(r.requestor_name, 'No name given'), 'organization', r.requestor_organization, 'status', r.status, 'close_reason', r.close_reason, 'category', r.category,
        'summary', coalesce(r.summary, left(regexp_replace(r.request_text, '\s+', ' ', 'g'), 140)), 'coordinator', p.full_name, 'has_original', r.original_document is not null, 'sample', r.sample)
        order by (r.status in ('Closed', 'Withdrawn')), r.received_at desc), '[]')
      from pir_requests r left join people p on p.id = r.coordinator
     where case coalesce(p_status, 'open') when 'open' then r.status in ('Received', 'In progress', 'Awaiting requestor') when 'closed' then r.status in ('Closed', 'Withdrawn') when 'all' then true else r.status = p_status end
       and (nullif(trim(coalesce(p_search, '')), '') is null or r.tracking_no ilike '%' || trim(p_search) || '%' or r.request_text ilike '%' || trim(p_search) || '%'
            or coalesce(r.requestor_name, '') ilike '%' || trim(p_search) || '%' or coalesce(r.summary, '') ilike '%' || trim(p_search) || '%')))
   where _pir_can('pir.view')
$$;

create or replace function pir_request(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('allowed', true, 'can_intake', _pir_can('pir.intake'), 'can_manage', _pir_can('pir.manage'), 'can_close', _pir_can('pir.close'),
      'id', r.id, 'tracking_no', r.tracking_no, 'status', r.status, 'close_reason', r.close_reason, 'closed_at', r.closed_at,
      'request_text', r.request_text, 'received_at', r.received_at, 'channel', r.channel, 'fingerprint', r.original_sha256, 'late_entry_reason', r.late_entry_reason,
      'age', _pir_today() - (r.received_at at time zone _pir_tz())::date,
      'original', (select jsonb_build_object('id', d.id, 'title', d.title, 'sha256', d.sha256) from documents d where d.id = r.original_document),
      'requestor', jsonb_build_object('name', r.requestor_name, 'email', r.requestor_email, 'phone', r.requestor_phone, 'address', r.requestor_address, 'organization', r.requestor_organization),
      'date_from', r.date_from, 'date_to', r.date_to, 'delivery', r.delivery, 'category', r.category, 'summary', r.summary,
      'coordinator', r.coordinator, 'coordinator_name', cp.full_name, 'entered_by', ep.full_name, 'entered_at', r.created_at, 'sample', r.sample,
      'task', (select jsonb_build_object('id', t.id, 'status', t.status, 'assignees', (select coalesce(jsonb_agg(p.full_name order by p.full_name), '[]') from task_assignments x join people p on p.id = x.assignee where x.task_id = t.id)) from tasks t where t.id = r.task),
      'hold', (select jsonb_build_object('hold_no', h.hold_no, 'status', h.status, 'reason', h.reason) from legal_holds h where h.source_task = r.task order by h.hold_no limit 1),
      'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name) order by p.full_name), '[]') from people p where p.active and p.level between 1 and 5
                    and exists (select 1 from role_assignments ra where ra.person_id = p.id and ra.department_id = 'public_information_office')),
      'history', (select coalesce(jsonb_agg(jsonb_build_object('at', e.at, 'kind', e.kind, 'detail', e.detail, 'by', p.full_name) order by e.at desc, e.id desc), '[]') from pir_events e left join people p on p.id = e.by where e.request = r.id))
    from pir_requests r left join people cp on cp.id = r.coordinator left join people ep on ep.id = r.entered_by where r.id = p_id),
    jsonb_build_object('allowed', false, 'reason', 'No such request.'))
   where _pir_can('pir.view')
$$;

grant execute on function pir_intake(jsonb), pir_attach_original(uuid, uuid), pir_update(uuid, jsonb), pir_note(uuid, text), pir_set_status(uuid, text, text, text),
  pir_overview(), pir_request_list(text, text), pir_request(uuid) to authenticated;
select _hand_functions_to_app();
