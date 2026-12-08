-- Public Information Stack, phase 4: what the office asks of each department, and what each department says it searched.
-- Work order docs/work-orders/2026-12-06-public-information.md (row 4); design docs/design/public-information.md.
--
--   * An assignment asks one department or campus to search: what is asked, where to look, and an internal due date.
--     It is also an assignment on the request's task in the core engine, so it shows wherever a person's tasks show.
--   * A department sees what the office wrote for it: what is asked, where to look, the dates, the tracking number.
--     It does not see who asked or the request as it arrived (Tex. Gov't Code §552.223: requests are treated alike).
--   * A certification is the department's own statement: where it searched, how, what it found, and anything it did
--     not search and why. It is signed by a person, kept as written, and never edited. The office can send it back;
--     the next certification is a new row.
--   * A search is never shown as complete while a department has still to certify, and a request is not closed as
--     released or as "no responsive information" while one has. Nothing here says a search found everything: it says
--     who searched where, and what they reported.
--   * Internal due dates, reminders and escalation are the district's own practice, not law. Their numbers are
--     district settings. The dates the law sets are in the legal baseline (0176) and are not changed here.
--   * Reminders and escalation are notification topics a person can tune. They carry a tracking number and a date,
--     never what was asked.

create table pir_assignments (
  id uuid primary key default gen_random_uuid(),
  request uuid not null references pir_requests(id), unit text not null,                                       -- an org unit of this district: a department or a campus
  person uuid not null references people(id),                 -- who is asked; the head of the unit unless the office names someone
  task_assignment uuid references task_assignments(id),
  asked text not null check (length(trim(asked)) >= 10), where_to_look text,
  due date not null,
  status text not null default 'Assigned' check (status in ('Assigned', 'Certified', 'Cancelled')),
  certification bigint,                                       -- the certification that stands, if any
  sent_back int not null default 0, sent_back_reason text, cancelled_reason text,
  reminded_at timestamptz, overdue_at timestamptz, escalated_at timestamptz,
  assigned_by uuid references people(id), assigned_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  sample boolean not null default false
);
create table pir_certifications (
  id bigserial primary key, assignment uuid not null references pir_assignments(id), request uuid not null references pir_requests(id),
  places text not null check (length(trim(places)) >= 5),     -- where they searched
  method text not null check (length(trim(method)) >= 5),     -- how: the words, the dates, who was asked
  not_searched text,                                          -- anything that may hold records and was not searched, and why
  found text not null check (found in ('Records found', 'Nothing responsive')),
  record_count int check (record_count >= 0), hours numeric(6, 2) check (hours >= 0),
  statement text not null,                                    -- the sentence the person agreed to, as shown to them
  by uuid not null references people(id), at timestamptz not null default now(),
  check (found <> 'Records found' or record_count >= 1), check (found <> 'Nothing responsive' or coalesce(record_count, 0) = 0)
);
select _org_table(t) from unnest(array['pir_assignments', 'pir_certifications']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['pir_assignments', 'pir_certifications']::regclass[]) t;
create unique index pir_assignments_one_open on pir_assignments (request, unit) where status <> 'Cancelled';
create index on pir_assignments (person) where status = 'Assigned';
create index on pir_certifications (assignment, id);
revoke select on pir_assignments, pir_certifications from authenticated;
create trigger pir_certifications_only_grow before update or delete on pir_certifications for each row execute function _pir_history_only_grows();

alter table pir_events drop constraint pir_events_kind_check;
alter table pir_events add constraint pir_events_kind_check check (kind in ('Received', 'Original attached', 'Coordinator named', 'Details changed', 'Status changed', 'Note', 'Closed', 'Withdrawn', 'Reopened',
  'Entry corrected',
  'Made available', 'Certified a later date', 'No responsive information notice', 'Previous determination notice', 'Ruling requested', 'Requestor told of ruling request', 'Ruling submission sent',
  'Comments copied to requestor', 'Third party involved', 'Third party notified', 'AG asked for more', 'More sent to AG', 'AG decision received', 'Acted on AG decision', 'Clarification sent', 'Clarification answered',
  'Cost estimate sent', 'Cost estimate answered', 'Deposit required', 'Deposit received', 'Programming or manipulation needed', 'Programming extension noticed', 'Programming statement sent', 'Programming statement answered',
  'Department asked', 'Assignment changed', 'Assignment cancelled', 'Search certified', 'Certification sent back'));

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, x.k, x.v::jsonb, x.b, 'Public Information', x.l, 'number', 'department:public_information_office'
  from organizations o, (values
    ('pir_internal_due_days', '3', 'A district practice. No law sets it. The due date the office offers when it asks a department to search, in business days from the day it asks.', 'Business days a department is given to search'),
    ('pir_remind_days_before', '1', 'A district practice. No law sets it. A reminder goes to the person asked this many business days before their due date.', 'Business days before the due date to remind'),
    ('pir_escalate_after_days', '1', 'A district practice. No law sets it. An assignment this many business days past due is raised with the Public Information Office.', 'Business days past due before the office is told')) x(k, v, b, l)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('public_information.asked', 'public_information', 'Public information: a search is asked of you', false, '{inapp,email}', 'Records search {tracking_no}: due {due}',
   'The Public Information Office has asked {unit} to search for records for request {tracking_no}. Your answer is due {due}. Open Department work to see what is asked and where to look.', '#/public_information/department-work?a={assignment}'),
  ('public_information.reminder', 'public_information', 'Public information: a search is due soon', false, '{inapp,email}', 'Records search {tracking_no} is due {due}',
   'The search asked of {unit} for request {tracking_no} is due {due}. Certify what you searched and what you found in Department work.', '#/public_information/department-work?a={assignment}'),
  ('public_information.overdue', 'public_information', 'Public information: a search is past due', false, '{inapp,email}', 'Records search {tracking_no} was due {due}',
   'The search asked of {unit} for request {tracking_no} was due {due} and is not certified. The district''s own dates under the Public Information Act keep running.', '#/public_information/department-work?a={assignment}'),
  ('public_information.escalated', 'public_information', 'Public information: a department is past due', false, '{inapp,email}', '{unit} is past due on {tracking_no}',
   '{unit} was asked to search for request {tracking_no} by {due} and has not certified. Open the request to see every department and date.', '#/public_information/requests?r={request}'),
  ('public_information.certified', 'public_information', 'Public information: a department certified its search', false, '{inapp}', '{unit} certified its search for {tracking_no}',
   '{unit} reported: {found}. Open the request to read what was searched and anything that was not.', '#/public_information/requests?r={request}'),
  ('public_information.sent_back', 'public_information', 'Public information: a certification was sent back', false, '{inapp,email}', 'Records search {tracking_no}: more is asked',
   'The Public Information Office sent back the certification from {unit} for request {tracking_no}. Open Department work to see why. A new answer is due {due}.', '#/public_information/department-work?a={assignment}')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t where t.module = 'public_information' on conflict do nothing;

-- ------------------------------------------------------------------ who
-- The person a unit's work goes to: its head, or failing that its most senior role holder.
create or replace function _pir_unit_lead(p_unit text) returns uuid language sql stable security definer set search_path = public as $$
  select coalesce((select u.head_person from org_units u join people p on p.id = u.head_person and p.active where u.id = p_unit),
    (select ra.person_id from role_assignments ra join people p on p.id = ra.person_id and p.active
      where ra.department_id = p_unit and ra.starts <= current_date and (ra.ends is null or ra.ends >= current_date)
      order by role_rank(ra.role) desc, p.full_name limit 1))
$$;
-- Whether the signed-in person answers for an assignment: the person asked, anyone it was handed down to in the task
-- engine, or the head of the unit.
create or replace function _pir_answers_for(a pir_assignments) returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and (a.person = current_person_id()
    or exists (select 1 from org_units u where u.id = a.unit and u.head_person = current_person_id())
    or exists (with recursive t as (select id, assignee from task_assignments where id = a.task_assignment
                                    union all select c.id, c.assignee from task_assignments c join t on c.parent_id = t.id)
               select 1 from t where assignee = current_person_id()))
$$;
create or replace function _pir_search(p_request uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('asked', count(*) filter (where status <> 'Cancelled'), 'certified', count(*) filter (where status = 'Certified'), 'open', count(*) filter (where status = 'Assigned'),
    'overdue', count(*) filter (where status = 'Assigned' and due < _pir_today()),
    'complete', count(*) filter (where status = 'Certified') > 0 and count(*) filter (where status = 'Assigned') = 0,
    'gaps', (select count(*) from pir_assignments x join pir_certifications c on c.id = x.certification where x.request = p_request and x.status = 'Certified' and nullif(trim(coalesce(c.not_searched, '')), '') is not null))
    from pir_assignments where request = p_request
$$;
-- The district's next date on a request that is still open: what an internal due date should come before.
create or replace function _pir_next_date(r pir_requests) returns date language sql stable security definer set search_path = public as $$
  select min((e ->> 'due')::date) from jsonb_array_elements(_pir_deadlines(r)) e where e ->> 'who' = 'district' and e ->> 'state' in ('open', 'passed') and not coalesce((e ->> 'optional')::boolean, false)
$$;
revoke all on function _pir_unit_lead(text), _pir_answers_for(pir_assignments), _pir_search(uuid), _pir_next_date(pir_requests) from public, anon, authenticated;

-- ------------------------------------------------------------------ the office asks
create or replace function pir_assign(p_request uuid, p_unit text, p_asked text, p_where text default null, p_due date default null, p_person uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); r pir_requests; u org_units; who uuid; v_due date; ta uuid; aid uuid; nxt date; warn text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from pir_requests where id = p_request;
  if r.id is null then return refuse('pir.manage', 'No such request.'); end if;
  if r.status in ('Closed', 'Withdrawn') then return refuse('pir.manage', format('%s is %s.', r.tracking_no, lower(r.status))); end if;
  select * into u from org_units where id = p_unit and kind in ('department', 'campus');
  if u.id is null then return refuse('pir.manage', 'Choose a department or a campus.'); end if;
  if length(trim(coalesce(p_asked, ''))) < 10 then return refuse('pir.manage', 'Say what the department is asked to find, in a sentence it can act on.'); end if;
  if exists (select 1 from pir_assignments where request = p_request and unit = p_unit and status <> 'Cancelled') then
    return refuse('pir.manage', format('%s is already asked on this request. Change that assignment, or send its certification back.', u.name)); end if;
  who := coalesce(p_person, _pir_unit_lead(p_unit));
  if who is null then return refuse('pir.manage', format('%s has no head and no staff with a role. Name the person to ask.', u.name)); end if;
  if not exists (select 1 from people where id = who and active and level between 1 and 5) then return refuse('pir.manage', 'That person is not active district staff.'); end if;
  v_due := coalesce(p_due, _pir_add_business_days(_pir_today(), coalesce((_setting('pir_internal_due_days') #>> '{}')::int, 3)));
  if v_due < _pir_today() then return refuse('pir.manage', 'The due date has already passed.'); end if;
  nxt := _pir_next_date(r);
  if nxt is not null and v_due >= nxt then warn := format('This is due on or after the district''s own next date for the request, %s. An internal due date is meant to come before it.', to_char(nxt, 'FMMonth FMDD, YYYY')); end if;
  if r.task is not null then
    insert into task_assignments (task_id, assignee, assigned_by, note) values (r.task, who, current_person_id(), 'Records search for ' || r.tracking_no) returning id into ta;
    update tasks set status = 'Open' where id = r.task and status = 'Complete';
    perform _publish('core.task.assigned', jsonb_build_object('task', r.task, 'assignee', who), null);
  end if;
  insert into pir_assignments (request, unit, person, task_assignment, asked, where_to_look, due, assigned_by, sample)
    values (p_request, p_unit, who, ta, trim(p_asked), nullif(trim(coalesce(p_where, '')), ''), v_due, current_person_id(), r.sample) returning id into aid;
  perform _pir_log(p_request, 'Department asked', format('%s was asked to search, due %s. Asked of %s.', u.name, to_char(v_due, 'FMMonth FMDD, YYYY'), (select full_name from people where id = who)),
                   jsonb_build_object('assignment', aid, 'unit', p_unit, 'due', v_due));
  if r.status = 'Received' then update pir_requests set status = 'In progress', updated_at = now() where id = p_request; end if;
  perform notify(who, 'public_information.asked', jsonb_build_object('tracking_no', r.tracking_no, 'unit', u.name, 'due', to_char(v_due, 'FMMonth FMDD'), 'assignment', aid, 'request', p_request));
  perform write_audit('pir.manage', 'Allowed', format('%s: asked %s', r.tracking_no, u.name));
  return a || jsonb_build_object('id', aid, 'due', v_due, 'warning', warn);
end $$;

-- Change what is asked, where to look, the due date or the person. A certified assignment is sent back instead.
create or replace function pir_update_assignment(p_id uuid, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); x pir_assignments; r pir_requests; who uuid; v_due date; ta uuid; what text[] := '{}';
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into x from pir_assignments where id = p_id;
  if x.id is null then return refuse('pir.manage', 'No such assignment.'); end if;
  if x.status <> 'Assigned' then return refuse('pir.manage', format('This assignment is %s. %s', lower(x.status), case x.status when 'Certified' then 'Send the certification back to ask for more.' else 'Ask the department again.' end)); end if;
  select * into r from pir_requests where id = x.request;
  if p ? 'asked' and length(trim(coalesce(p ->> 'asked', ''))) < 10 then return refuse('pir.manage', 'Say what the department is asked to find, in a sentence it can act on.'); end if;
  v_due := coalesce(nullif(p ->> 'due', '')::date, x.due);
  if v_due <> x.due and v_due < _pir_today() then return refuse('pir.manage', 'The due date has already passed.'); end if;
  who := coalesce(nullif(p ->> 'person', '')::uuid, x.person);
  if who <> x.person and not exists (select 1 from people where id = who and active and level between 1 and 5) then return refuse('pir.manage', 'That person is not active district staff.'); end if;
  ta := x.task_assignment;
  if who <> x.person and r.task is not null then
    -- the old person's assignment, and anything they handed down, ends; the new person gets their own
    with recursive t as (select id from task_assignments where id = x.task_assignment union all select c.id from task_assignments c join t on c.parent_id = t.id)
    update task_assignments set status = 'Done', completed_at = now(), note = coalesce(note || ' ', '') || 'Reassigned by the Public Information Office.' where id in (select id from t) and completed_at is null;
    insert into task_assignments (task_id, assignee, assigned_by, note) values (r.task, who, current_person_id(), 'Records search for ' || r.tracking_no) returning id into ta;
    perform _publish('core.task.assigned', jsonb_build_object('task', r.task, 'assignee', who), null);
  end if;
  if p ? 'asked' and trim(p ->> 'asked') <> x.asked then what := what || 'what is asked'::text; end if;
  if p ? 'where_to_look' and coalesce(nullif(trim(p ->> 'where_to_look'), ''), '') <> coalesce(x.where_to_look, '') then what := what || 'where to look'::text; end if;
  if v_due <> x.due then what := what || format('the due date, to %s', to_char(v_due, 'FMMonth FMDD, YYYY')); end if;
  if who <> x.person then what := what || format('the person asked, to %s', (select full_name from people where id = who)); end if;
  if cardinality(what) = 0 then return a; end if;
  update pir_assignments set asked = case when p ? 'asked' then trim(p ->> 'asked') else asked end,
      where_to_look = case when p ? 'where_to_look' then nullif(trim(p ->> 'where_to_look'), '') else where_to_look end,
      due = v_due, person = who, task_assignment = ta, updated_at = now(),
      reminded_at = case when v_due <> x.due or who <> x.person then null else reminded_at end, overdue_at = case when v_due <> x.due or who <> x.person then null else overdue_at end,
      escalated_at = case when v_due <> x.due or who <> x.person then null else escalated_at end
    where id = p_id;
  perform _pir_log(x.request, 'Assignment changed', format('%s: changed %s.', (select name from org_units where id = x.unit), array_to_string(what, '; ')), jsonb_build_object('assignment', p_id));
  if who <> x.person then
    perform notify(who, 'public_information.asked', jsonb_build_object('tracking_no', r.tracking_no, 'unit', (select name from org_units where id = x.unit), 'due', to_char(v_due, 'FMMonth FMDD'), 'assignment', p_id, 'request', x.request));
  end if;
  perform write_audit('pir.manage', 'Allowed', format('%s: assignment changed', r.tracking_no));
  return a;
end $$;

create or replace function _pir_end_task_assignment(p_ta uuid, p_status text, p_count int, p_note text) returns void language sql security definer set search_path = public as $$
  with recursive t as (select id from task_assignments where id = p_ta union all select c.id from task_assignments c join t on c.parent_id = t.id)
  update task_assignments set status = case when id = p_ta or status = 'Assigned' then p_status else status end, records_found = case when id = p_ta then p_count else records_found end,
         note = case when id = p_ta then coalesce(p_note, note) else note end, completed_at = now()
   where id in (select id from t) and completed_at is null
$$;
revoke all on function _pir_end_task_assignment(uuid, text, int, text) from public, anon, authenticated;

create or replace function pir_cancel_assignment(p_id uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); x pir_assignments;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into x from pir_assignments where id = p_id;
  if x.id is null then return refuse('pir.manage', 'No such assignment.'); end if;
  if x.status <> 'Assigned' then return refuse('pir.manage', format('This assignment is already %s.', lower(x.status))); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('pir.manage', 'Say why this department''s search is not needed. The reason is kept with the request.'); end if;
  update pir_assignments set status = 'Cancelled', cancelled_reason = trim(p_reason), updated_at = now() where id = p_id;
  perform _pir_end_task_assignment(x.task_assignment, 'Done', null, 'Cancelled by the Public Information Office: ' || trim(p_reason));
  perform _pir_log(x.request, 'Assignment cancelled', format('%s: no longer asked. %s', (select name from org_units where id = x.unit), trim(p_reason)), jsonb_build_object('assignment', p_id));
  perform write_audit('pir.manage', 'Allowed', format('assignment %s cancelled', p_id));
  return a;
end $$;

-- ------------------------------------------------------------------ the department answers
create or replace function _pir_statement() returns text language sql immutable set search_path = public as $$
  select 'I searched the places listed here, in the way described, and this is what I found. I have listed anything I know of that may hold records and that I did not search.'::text
$$;
create or replace function pir_certify(p_id uuid, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare x pir_assignments; r pir_requests; me uuid := current_person_id(); n int; cid bigint; found text := p ->> 'found'; uname text;
begin
  select * into x from pir_assignments where id = p_id;
  if x.id is null or me is null or not _pir_answers_for(x) then return refuse('pir.certify', 'This search was not asked of you or your department.'); end if;
  select * into r from pir_requests where id = x.request;
  if x.status <> 'Assigned' then return refuse('pir.certify', format('This assignment is already %s.', lower(x.status))); end if;
  if length(trim(coalesce(p ->> 'places', ''))) < 5 then return refuse('pir.certify', 'Say where you searched: the mailboxes, drives, systems, cabinets or people.'); end if;
  if length(trim(coalesce(p ->> 'method', ''))) < 5 then return refuse('pir.certify', 'Say how you searched: the words, the dates, who you asked.'); end if;
  if found is null or found not in ('Records found', 'Nothing responsive') then return refuse('pir.certify', 'Say what you found: records, or nothing responsive.'); end if;
  n := nullif(p ->> 'record_count', '')::int;
  if found = 'Records found' and coalesce(n, 0) < 1 then return refuse('pir.certify', 'Say how many records you found. An estimate is fine; say so in how you searched.'); end if;
  if found = 'Nothing responsive' and coalesce(n, 0) > 0 then return refuse('pir.certify', 'You gave a number of records and said nothing was responsive. Choose one.'); end if;
  if not coalesce((p ->> 'agree')::boolean, false) then return refuse('pir.certify', 'Read the statement and agree to it. It is your own account of your search.'); end if;
  insert into pir_certifications (assignment, request, places, method, not_searched, found, record_count, hours, statement, by)
    values (p_id, x.request, trim(p ->> 'places'), trim(p ->> 'method'), nullif(trim(coalesce(p ->> 'not_searched', '')), ''), found, case when found = 'Records found' then n end,
            nullif(p ->> 'hours', '')::numeric, _pir_statement(), me) returning id into cid;
  update pir_assignments set status = 'Certified', certification = cid, updated_at = now() where id = p_id;
  perform _pir_end_task_assignment(x.task_assignment, case found when 'Records found' then 'Records submitted' else 'Nothing responsive' end, case when found = 'Records found' then n end, 'Certified in the Public Information Stack.');
  select name into uname from org_units where id = x.unit;
  perform _pir_log(x.request, 'Search certified', format('%s certified its search: %s%s.%s', uname, lower(found), case when found = 'Records found' then format(' (%s)', n) else '' end,
                     case when nullif(trim(coalesce(p ->> 'not_searched', '')), '') is not null then ' It listed something it did not search.' else '' end),
                   jsonb_build_object('assignment', p_id, 'certification', cid, 'found', found));
  if r.coordinator is not null and r.coordinator <> me then
    perform notify(r.coordinator, 'public_information.certified', jsonb_build_object('tracking_no', r.tracking_no, 'unit', uname, 'found', lower(found), 'request', x.request, 'assignment', p_id));
  end if;
  perform write_audit('pir.certify', 'Allowed', format('%s: %s certified', r.tracking_no, uname));
  return jsonb_build_object('allowed', true, 'certification', cid);
end $$;

-- The office reads a certification and asks for more. The certification stays; the next one is a new row.
create or replace function pir_send_back(p_id uuid, p_reason text, p_due date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); x pir_assignments; r pir_requests; v_due date; ta uuid; uname text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into x from pir_assignments where id = p_id;
  if x.id is null then return refuse('pir.manage', 'No such assignment.'); end if;
  if x.status <> 'Certified' then return refuse('pir.manage', 'Only a certified search is sent back.'); end if;
  select * into r from pir_requests where id = x.request;
  if r.status in ('Closed', 'Withdrawn') then return refuse('pir.manage', format('%s is %s. Reopen it first.', r.tracking_no, lower(r.status))); end if;
  if length(trim(coalesce(p_reason, ''))) < 10 then return refuse('pir.manage', 'Say what more is asked. The department reads this.'); end if;
  v_due := coalesce(p_due, _pir_add_business_days(_pir_today(), coalesce((_setting('pir_internal_due_days') #>> '{}')::int, 3)));
  if v_due < _pir_today() then return refuse('pir.manage', 'The due date has already passed.'); end if;
  if r.task is not null then
    insert into task_assignments (task_id, assignee, assigned_by, note) values (r.task, x.person, current_person_id(), 'Records search for ' || r.tracking_no || ': more is asked') returning id into ta;
    update tasks set status = 'Open' where id = r.task and status = 'Complete';
  end if;
  update pir_assignments set status = 'Assigned', certification = null, sent_back = sent_back + 1, sent_back_reason = trim(p_reason), due = v_due, task_assignment = coalesce(ta, task_assignment),
         reminded_at = null, overdue_at = null, escalated_at = null, updated_at = now() where id = p_id;
  select name into uname from org_units where id = x.unit;
  perform _pir_log(x.request, 'Certification sent back', format('%s: its certification was sent back. %s New due date %s.', uname, trim(p_reason), to_char(v_due, 'FMMonth FMDD, YYYY')), jsonb_build_object('assignment', p_id, 'was', x.certification));
  perform notify(x.person, 'public_information.sent_back', jsonb_build_object('tracking_no', r.tracking_no, 'unit', uname, 'due', to_char(v_due, 'FMMonth FMDD'), 'assignment', p_id, 'request', x.request));
  perform write_audit('pir.manage', 'Allowed', format('%s: certification from %s sent back', r.tracking_no, uname));
  return a;
end $$;

-- When a request is closed or withdrawn, what is still asked of a department ends with it.
create or replace function _pir_close_assignments() returns trigger language plpgsql security definer set search_path = public as $$
declare x record;
begin
  if new.status in ('Closed', 'Withdrawn') and old.status not in ('Closed', 'Withdrawn') then
    for x in select id, task_assignment from pir_assignments where request = new.id and status = 'Assigned' loop
      update pir_assignments set status = 'Cancelled', cancelled_reason = format('The request was %s.', lower(new.status)), updated_at = now() where id = x.id;
      perform _pir_end_task_assignment(x.task_assignment, 'Done', null, format('The request was %s.', lower(new.status)));
    end loop;
  end if;
  return new;
end $$;
create trigger pir_close_assignments after update of status on pir_requests for each row execute function _pir_close_assignments();

-- ------------------------------------------------------------------ reminders and escalation
-- Once a weekday morning. Each notice is sent once for a due date; a new due date or person starts again.
create or replace function _pir_sweep() returns int language plpgsql security definer set search_path = public as $$
declare x record; today date := _pir_today(); n int := 0; who uuid; head uuid;
        before int := coalesce((_setting('pir_remind_days_before') #>> '{}')::int, 1); after int := coalesce((_setting('pir_escalate_after_days') #>> '{}')::int, 1);
begin
  for x in select a.*, r.tracking_no, r.coordinator, u.name unit_name, u.head_person
             from pir_assignments a join pir_requests r on r.id = a.request and r.status in ('Received', 'In progress', 'Awaiting requestor') join org_units u on u.id = a.unit
            where a.status = 'Assigned' loop
    if x.due >= today and x.reminded_at is null and _pir_business_days_between(today, x.due) <= before then
      perform notify(x.person, 'public_information.reminder', jsonb_build_object('tracking_no', x.tracking_no, 'unit', x.unit_name, 'due', to_char(x.due, 'FMMonth FMDD'), 'assignment', x.id, 'request', x.request));
      update pir_assignments set reminded_at = now() where id = x.id; n := n + 1;
    end if;
    if x.due < today and x.overdue_at is null then
      for who in select distinct p from unnest(array[x.person, x.head_person]) p where p is not null loop
        perform notify(who, 'public_information.overdue', jsonb_build_object('tracking_no', x.tracking_no, 'unit', x.unit_name, 'due', to_char(x.due, 'FMMonth FMDD'), 'assignment', x.id, 'request', x.request));
        n := n + 1;
      end loop;
      update pir_assignments set overdue_at = now() where id = x.id;
    end if;
    if x.due < today and x.escalated_at is null and _pir_business_days_between(x.due, today) >= after then
      for who in select distinct p from (select x.coordinator p union
          select ra.person_id from role_assignments ra where ra.department_id = 'public_information_office' and ra.role = 'Director' and ra.starts <= current_date and (ra.ends is null or ra.ends >= current_date)) q where p is not null loop
        perform notify(who, 'public_information.escalated', jsonb_build_object('tracking_no', x.tracking_no, 'unit', x.unit_name, 'due', to_char(x.due, 'FMMonth FMDD'), 'assignment', x.id, 'request', x.request));
        n := n + 1;
      end loop;
      update pir_assignments set escalated_at = now() where id = x.id;
    end if;
  end loop;
  return n;
end $$;
create or replace function pir_sweep_all() returns int language plpgsql security definer set search_path = public as $$
declare o record; n int := 0;
begin
  -- A visitor's sandbox sends no notices.
  for o in select s.org_id from org_stacks s join organizations g on g.id = s.org_id where s.stack_id = 'public_information' and g.kind <> 'sandbox' loop
    perform set_config('k12.org', o.org_id::text, true);
    n := n + _pir_sweep();
  end loop;
  return n;
end $$;
revoke all on function _pir_sweep(), pir_sweep_all() from public, anon, authenticated;
do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'public-information-sweep';
    perform cron.schedule('public-information-sweep', '5 13 * * 1-5', 'select pir_sweep_all()');   -- 7:05 am Central (8:05 in summer), Monday to Friday
  end if;
end $$;

-- ------------------------------------------------------------------ the screens
-- One assignment as a screen shows it. A department is not shown who asked or the request as it arrived.
create or replace function _pir_assignment_json(x pir_assignments, p_office boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', x.id, 'request', case when p_office then x.request end, 'tracking_no', r.tracking_no, 'unit', x.unit, 'unit_name', u.name, 'person', x.person, 'person_name', p.full_name,
      'asked', x.asked, 'where_to_look', x.where_to_look, 'date_from', r.date_from, 'date_to', r.date_to, 'due', x.due, 'status', x.status, 'assigned_at', x.assigned_at,
      'overdue', x.status = 'Assigned' and x.due < _pir_today(),
      'left', case when x.status = 'Assigned' and x.due >= _pir_today() then _pir_business_days_between(_pir_today(), x.due) end,
      'late_for_request', x.status = 'Assigned' and _pir_next_date(r) is not null and x.due >= _pir_next_date(r),
      'sent_back', x.sent_back, 'sent_back_reason', case when x.status = 'Assigned' then x.sent_back_reason end, 'cancelled_reason', x.cancelled_reason,
      'request_open', r.status in ('Received', 'In progress', 'Awaiting requestor'), 'sample', x.sample,
      'handed_to', (with recursive t as (select id, assignee, status from task_assignments where id = x.task_assignment
                                         union all select c.id, c.assignee, c.status from task_assignments c join t on c.parent_id = t.id)
                    select string_agg(hp.full_name, ', ' order by hp.full_name) from t join people hp on hp.id = t.assignee where t.status = 'Assigned' and t.assignee <> x.person),
      'certification', (select jsonb_build_object('id', c.id, 'places', c.places, 'method', c.method, 'not_searched', c.not_searched, 'found', c.found, 'record_count', c.record_count, 'hours', c.hours,
                          'statement', c.statement, 'by', cp.full_name, 'at', c.at) from pir_certifications c join people cp on cp.id = c.by where c.id = x.certification),
      'earlier', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'places', c.places, 'method', c.method, 'not_searched', c.not_searched, 'found', c.found, 'record_count', c.record_count,
                          'by', cp.full_name, 'at', c.at) order by c.id desc), '[]') from pir_certifications c join people cp on cp.id = c.by where c.assignment = x.id and c.id is distinct from x.certification))
    from pir_requests r, org_units u, people p where r.id = x.request and u.id = x.unit and p.id = x.person
$$;
revoke all on function _pir_assignment_json(pir_assignments, boolean) from public, anon, authenticated;

-- Department work. Any staff member may open it: it lists what is asked of them, of anyone who handed it to them, and of
-- a unit they head. The office also sees every department's.
create or replace function pir_department_work(p_scope text default 'mine') returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'office', _pir_can_view(), 'can_manage', _pir_can('pir.manage'), 'scope', case when p_scope = 'all' and _pir_can_view() then 'all' else 'mine' end,
      'today', _pir_today(), 'statement', _pir_statement(),
      'mine', (select coalesce(jsonb_agg(_pir_assignment_json(x, false) order by (x.status <> 'Assigned'), x.due, x.assigned_at), '[]')
                 from pir_assignments x where x.status <> 'Cancelled' and _pir_answers_for(x)),
      'all', case when p_scope = 'all' and _pir_can_view() then
               (select coalesce(jsonb_agg(_pir_assignment_json(x, true) order by (x.status <> 'Assigned'), x.due, x.assigned_at), '[]')
                  from pir_assignments x join pir_requests r on r.id = x.request where x.status <> 'Cancelled' and (x.status = 'Assigned' or r.status in ('Received', 'In progress', 'Awaiting requestor'))) end,
      'by_unit', case when p_scope = 'all' and _pir_can_view() then
               (select coalesce(jsonb_agg(jsonb_build_object('unit', q.unit, 'name', q.name, 'open', q.open, 'overdue', q.overdue, 'certified', q.certified) order by q.overdue desc, q.open desc, q.name), '[]')
                  from (select x.unit, u.name, count(*) filter (where x.status = 'Assigned') open, count(*) filter (where x.status = 'Assigned' and x.due < _pir_today()) overdue,
                               count(*) filter (where x.status = 'Certified') certified
                          from pir_assignments x join org_units u on u.id = x.unit where x.status <> 'Cancelled' group by 1, 2) q) end)
   where current_person_id() is not null and coalesce(current_level(), 0) between 1 and 5
$$;
create or replace function pir_assignment(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select _pir_assignment_json(x, _pir_can_view()) || jsonb_build_object('allowed', true, 'office', _pir_can_view(), 'can_manage', _pir_can('pir.manage'), 'mine', _pir_answers_for(x),
        'statement', _pir_statement(), 'task_assignment', case when x.person = current_person_id() and x.status = 'Assigned' then x.task_assignment end,
        'summary', case when _pir_can_view() then (select r.summary from pir_requests r where r.id = x.request) end,
        'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name) order by p.full_name), '[]') from people p
                    where p.active and p.id <> current_person_id() and exists (select 1 from role_assignments ra where ra.person_id = p.id and ra.department_id = x.unit
                                 and ra.starts <= current_date and (ra.ends is null or ra.ends >= current_date))))
      from pir_assignments x where x.id = p_id and (_pir_can_view() or _pir_answers_for(x))),
    jsonb_build_object('allowed', false, 'reason', 'This search was not asked of you or your department.'))
   where current_person_id() is not null
$$;

create or replace function pir_set_status(p_id uuid, p_to text, p_note text default null, p_reason text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r pir_requests; act text; a jsonb; n int; waiting text;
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
    -- An answer that rests on a search is not recorded while a department has still to say what it searched.
    if p_reason in ('Released in full', 'Released in part', 'No responsive information') then
      select count(*), string_agg(u.name, ', ' order by u.name) into n, waiting from pir_assignments x join org_units u on u.id = x.unit where x.request = p_id and x.status = 'Assigned';
      if n > 0 then return refuse(act, format('The search is not complete: %s still to certify (%s). Wait for the certification, or cancel the assignment with the reason it is not needed.', case when n = 1 then '1 department has' else n || ' departments have' end, waiting)); end if;
    end if;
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

create or replace function pir_request(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('allowed', true, 'can_intake', _pir_can('pir.intake'), 'can_manage', _pir_can('pir.manage'), 'can_close', _pir_can('pir.close'),
      'id', r.id, 'tracking_no', r.tracking_no, 'status', r.status, 'close_reason', r.close_reason, 'closed_at', r.closed_at,
      'request_text', r.request_text, 'received_at', r.received_at, 'channel', r.channel, 'fingerprint', r.original_sha256, 'late_entry_reason', r.late_entry_reason,
      'age', _pir_today() - (r.received_at at time zone _pir_tz())::date, 'today', _pir_today(),
      'original', (select jsonb_build_object('id', d.id, 'title', d.title, 'sha256', d.sha256) from documents d where d.id = r.original_document),
      'requestor', jsonb_build_object('name', r.requestor_name, 'email', r.requestor_email, 'phone', r.requestor_phone, 'address', r.requestor_address, 'organization', r.requestor_organization),
      'date_from', r.date_from, 'date_to', r.date_to, 'delivery', r.delivery, 'category', r.category, 'summary', r.summary,
      'coordinator', r.coordinator, 'coordinator_name', cp.full_name, 'entered_by', ep.full_name, 'entered_at', r.created_at, 'sample', r.sample,
      'task', (select jsonb_build_object('id', t.id, 'status', t.status, 'assignees', (select coalesce(jsonb_agg(p.full_name order by p.full_name), '[]') from task_assignments x join people p on p.id = x.assignee where x.task_id = t.id)) from tasks t where t.id = r.task),
      'hold', (select jsonb_build_object('hold_no', h.hold_no, 'status', h.status, 'reason', h.reason) from legal_holds h where h.source_task = r.task order by h.hold_no limit 1),
      'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name) order by p.full_name), '[]') from people p where p.active and p.level between 1 and 5
                    and exists (select 1 from role_assignments ra where ra.person_id = p.id and ra.department_id = 'public_information_office')),
      'start', _pir_start(r), 'dates', _pir_deadlines(r),
      -- phase 4: what each department was asked, and what it certified
      'search', _pir_search(r.id), 'next_date', _pir_next_date(r),
      'default_due', _pir_add_business_days(_pir_today(), coalesce((_setting('pir_internal_due_days') #>> '{}')::int, 3)),
      'units', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name, 'kind', u.kind, 'lead', lp.full_name) order by (u.kind = 'campus'), u.name), '[]')
                  from org_units u left join people lp on lp.id = _pir_unit_lead(u.id) where u.kind in ('department', 'campus')),
      'assignments', (select coalesce(jsonb_agg(_pir_assignment_json(x, true) order by (x.status = 'Cancelled'), x.due, x.assigned_at), '[]') from pir_assignments x where x.request = r.id),
      'clock_kinds', (select jsonb_agg(jsonb_build_object('kind', k.kind, 'says', k.says, 'fields', k.fields, 'citation', ru.citation) order by k.sort)
                        from pir_clock_kinds k left join pir_rules ru on ru.key = k.rule_key and ru.superseded_on is null),
      'history', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'at', e.at, 'kind', e.kind, 'detail', e.detail, 'by', p.full_name, 'on', e.data ->> 'on',
            'dated', e.kind in (select kind from pir_clock_kinds),
            'corrected', exists (select 1 from pir_events v where v.request = r.id and v.kind = 'Entry corrected' and (v.data ->> 'voids')::bigint = e.id)) order by e.at desc, e.id desc), '[]')
          from pir_events e left join people p on p.id = e.by where e.request = r.id))
    from pir_requests r left join people cp on cp.id = r.coordinator left join people ep on ep.id = r.entered_by where r.id = p_id),
    jsonb_build_object('allowed', false, 'reason', 'No such request.'))
   where _pir_can_view()
$$;

create or replace function pir_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with t as (select _pir_today() d, coalesce((_setting('pir_due_soon_days') #>> '{}')::int, 3) soon),
       o as (select r.*, (select d from t) - (r.received_at at time zone _pir_tz())::date age, _pir_tenth(r) tenth from pir_requests r where r.status in ('Received', 'In progress', 'Awaiting requestor'))
  select jsonb_build_object('allowed', true, 'can_intake', _pir_can('pir.intake'), 'today', (select d from t), 'soon_days', (select soon from t),
    'deadlines', 'Dates are counted from the rules on the Legal screen, each read from Government Code chapter 552 on the day shown there. They are not legal advice. A date the district''s counsel has not confirmed says so.',
    'counts', jsonb_build_object('open', (select count(*) from o), 'received', (select count(*) from o where status = 'Received'), 'in_progress', (select count(*) from o where status = 'In progress'),
        'awaiting_requestor', (select count(*) from o where status = 'Awaiting requestor'),
        'new_this_month', (select count(*) from pir_requests r, t where date_trunc('month', r.received_at at time zone _pir_tz()) = date_trunc('month', t.d::timestamp)),
        'closed_this_month', (select count(*) from pir_requests r, t where r.status in ('Closed', 'Withdrawn') and date_trunc('month', r.closed_at at time zone _pir_tz()) = date_trunc('month', t.d::timestamp)),
        'no_coordinator', (select count(*) from o where coordinator is null),
        'searches_open', (select count(*) from pir_assignments x join o on o.id = x.request where x.status = 'Assigned'),
        'searches_overdue', (select count(*) from pir_assignments x join o on o.id = x.request, t where x.status = 'Assigned' and x.due < t.d), 'no_original', (select count(*) from o where original_document is null and channel <> 'Email'),
        'tenth_passed', (select count(*) from o where tenth ->> 'state' = 'passed'),
        'tenth_soon', (select count(*) from o, t where tenth ->> 'state' = 'open' and (tenth ->> 'left')::int <= t.soon),
        'tenth_not_counted', (select count(*) from o where tenth ->> 'state' = 'not counted')),
    -- how long each open request has been with the district, in calendar days: a fact, not a deadline
    'ages', (select jsonb_build_object('d0_3', count(*) filter (where age <= 3), 'd4_7', count(*) filter (where age between 4 and 7), 'd8_14', count(*) filter (where age between 8 and 14), 'd15', count(*) filter (where age >= 15)) from o),
    'oldest', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'tracking_no', x.tracking_no, 'age', x.age, 'status', x.status, 'summary', coalesce(x.summary, left(regexp_replace(x.request_text, '\s+', ' ', 'g'), 110)),
                 'coordinator', p.full_name, 'sample', x.sample, 'tenth', x.tenth - 'says' - 'note') order by coalesce((x.tenth ->> 'due')::date, (x.received_at at time zone _pir_tz())::date), x.tracking_no), '[]')
               from (select * from o order by coalesce((tenth ->> 'due')::date, (received_at at time zone _pir_tz())::date), tracking_no limit 8) x left join people p on p.id = x.coordinator),
    'by_channel', (select coalesce(jsonb_agg(jsonb_build_object('channel', c, 'n', n) order by n desc, c), '[]') from (select channel c, count(*) n from pir_requests r, t where r.received_at > t.d - 365 group by 1) x),
    'by_category', (select coalesce(jsonb_agg(jsonb_build_object('category', c, 'n', n) order by n desc, c), '[]') from (select coalesce(category, 'Not categorized') c, count(*) n from pir_requests r, t where r.received_at > t.d - 365 group by 1) x),
    'recent', (select coalesce(jsonb_agg(jsonb_build_object('at', e.at, 'kind', e.kind, 'detail', left(e.detail, 160), 'request', e.request, 'tracking_no', r.tracking_no, 'by', p.full_name) order by e.at desc, e.id desc), '[]')
                 from (select * from pir_events order by at desc, id desc limit 12) e join pir_requests r on r.id = e.request left join people p on p.id = e.by))
   where _pir_can_view()
$$;

grant execute on function pir_assign(uuid, text, text, text, date, uuid), pir_update_assignment(uuid, jsonb), pir_cancel_assignment(uuid, text), pir_certify(uuid, jsonb), pir_send_back(uuid, text, date),
  pir_department_work(text), pir_assignment(uuid) to authenticated;
revoke all on function _pir_statement(), _pir_close_assignments() from public, anon, authenticated;
select _hand_functions_to_app();
