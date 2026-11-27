-- 0022 Human Resource Stack, phase 4: employee relations.
--
-- Four kinds of case in one place, each with its own rules, all confidential:
-- * Progressive discipline. A documented verbal warning, a written warning, a final written warning, a suspension
--   without pay, then a recommendation to terminate. Each step stays active for hr_discipline_active_months; the next
--   step is suggested from the employee's active steps in the same category. Skipping a step takes a reason (serious
--   misconduct can start higher). A supervisor issues the first two steps for their own team; the rest need HR
--   (Manager+). The employee acknowledges receipt and may respond in writing; acknowledging isn't agreeing.
--   For an employee on a Chapter 21 contract (a position that requires a certificate), a suspension without pay or a
--   termination needs board action (TEC 21.104, 21.156, 21.211), so it waits as Pending board action. For anyone else
--   the suspension takes effect and payroll in the CFO's stack is told to dock the days at the daily rate
--   (full-day disciplinary suspensions, 29 CFR 541.602(b)(5)).
-- * Investigations, handled like work orders: HR opens one, a Manager assigns an investigator with a due date, the
--   investigator logs interviews and evidence and records a finding, a Manager closes it. The subject never sees it.
--   A substantiated finding of educator misconduct starts the superintendent's report to SBEC, due within seven business
--   days (TEC 21.006). An investigation may say a student was involved, never who.
-- * Grievances under DGBA(LOCAL): filed within hr_grievance_file_days business days of the event (later is flagged
--   untimely), a decision at each level within hr_grievance_response_days business days, an appeal within
--   hr_grievance_appeal_days business days. Level One is the supervisor, Level Two the Superintendent's designee (HR's
--   head), Level Three the Board.
-- * Accommodations: disability (42 U.S.C. 12112), pregnancy (42 U.S.C. 2000gg-1) and religion (42 U.S.C. 2000e(j)).
--   The request, the interactive process, the decision and a review date. Never a diagnosis or medical detail: medical
--   records stay in HR's separate confidential file outside K12 Stack (42 U.S.C. 12112(d); 29 CFR 1630.14). The
--   supervisor is told only what to provide.
--
-- Who sees what: HR (Specialist and up), the CHRO and the Superintendent see every case. An investigator sees what
-- they're assigned. Employees see their own discipline, grievances and accommodations, never an investigation.
-- Supervisors see the discipline of their own team and the grievances they decide.

-- ===========================================================================
-- 1. Cases and their notes
-- ===========================================================================
create table er_cases (
  id uuid primary key default gen_random_uuid(),
  case_no text not null,
  kind text not null check (kind in ('Discipline', 'Investigation', 'Grievance', 'Accommodation')),
  person uuid not null references people(id) on delete cascade deferrable,   -- the employee the case is about (or who filed it)
  title text not null,
  summary text,
  status text not null,
  opened_by uuid references people(id) deferrable,
  opened_on date not null default current_date,
  assigned_to uuid references people(id) deferrable,                        -- investigator, or who decides the grievance level
  due date,
  closed_on date,
  outcome text,
  -- discipline
  category text check (category in ('Attendance', 'Conduct', 'Performance', 'Policy', 'Safety')),
  step int check (step between 1 and 5),
  skip_reason text,
  expectations text,
  days_suspended numeric(4,1),
  daily_rate numeric(12,4),
  dock_amount numeric(12,2),
  board_action boolean not null default false,
  expires_on date,
  acknowledged_at timestamptz,
  employee_response text,
  -- investigation
  allegation text check (allegation in ('Harassment or discrimination', 'Educator misconduct', 'Workplace misconduct', 'Policy violation', 'Retaliation', 'Other')),
  complainant uuid references people(id) deferrable,
  involves_student boolean not null default false,
  finding text check (finding in ('Substantiated', 'Not substantiated', 'Inconclusive')),
  sbec_report_due date,
  -- grievance
  event_date date,
  level int check (level between 1 and 3),
  untimely boolean not null default false,
  relief text,
  -- accommodation
  basis text check (basis in ('Disability (ADA)', 'Pregnancy (PWFA)', 'Religious practice')),
  requested text,
  granted text,
  review_on date,
  created_at timestamptz not null default now()
);
select _org_table('er_cases');
alter table er_cases add constraint er_cases_no unique (org_id, case_no);
create index er_cases_person on er_cases (person, kind);

create table er_notes (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references er_cases(id) on delete cascade deferrable,
  kind text not null check (kind in ('Note', 'Interview', 'Evidence', 'Step', 'Decision', 'Appeal', 'Response')),
  body text not null,
  visible_to_employee boolean not null default false,
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now()
);
select _org_table('er_notes');
create index er_notes_case on er_notes (case_id, entered_at);

create table er_alerts (key text not null, task uuid, event bigint, created_at timestamptz not null default now());
select _org_table('er_alerts');
alter table er_alerts add primary key (org_id, key);

-- HR (Specialist and up), the chief over HR, the Superintendent
create or replace function er_staff(p_person uuid default null) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    person_rank(coalesce(p_person, current_person_id()), 'human_resources') >= 2
    or chief_over(coalesce(p_person, current_person_id()), 'human_resources')
    or (select level from people where id = coalesce(p_person, current_person_id()) and active) = 5, false)
$$;

create policy er_read on er_cases for select to authenticated using (
  (select er_staff())
  or assigned_to = (select current_person_id())
  or (person = (select current_person_id()) and kind <> 'Investigation')
  or (kind = 'Discipline' and hr_reports_to(person, (select current_person_id()))));
create policy er_read on er_notes for select to authenticated using (
  (select er_staff())
  or exists (select 1 from er_cases c where c.id = case_id and c.assigned_to = (select current_person_id()))
  or (visible_to_employee and exists (select 1 from er_cases c where c.id = case_id and c.person = (select current_person_id()) and c.kind <> 'Investigation')));
create policy er_read on er_alerts for select to authenticated using ((select er_staff()));
grant select on er_cases, er_notes, er_alerts to authenticated;

insert into settings (org_id, key, value, basis, category, label, value_type, owner, min_value, max_value)
select o.id, s.key, s.value::jsonb, s.basis, 'Human Resources', s.label, s.vt, 'department:human_resources', s.mn, s.mx
from organizations o cross join (values
  ('hr_discipline_active_months', '12', 'number', 'DH(LOCAL) and district practice: how long a discipline step counts toward the next one.', 'Discipline stays active for (months)', 3::numeric, 36::numeric),
  ('hr_investigation_days', '30', 'number', 'District practice: calendar days to finish an investigation.', 'Days to finish an investigation', 5, 120),
  ('hr_grievance_file_days', '15', 'number', 'DGBA(LOCAL): business days after the event to file a grievance.', 'Business days to file a grievance', 5, 30),
  ('hr_grievance_response_days', '10', 'number', 'DGBA(LOCAL): business days to decide each level.', 'Business days to decide a grievance level', 5, 30),
  ('hr_grievance_appeal_days', '10', 'number', 'DGBA(LOCAL): business days to appeal to the next level.', 'Business days to appeal a grievance', 5, 30),
  ('hr_accommodation_days', '10', 'number', 'District practice: business days to decide an accommodation request (the interactive process, 29 CFR 1630.2(o)(3)).', 'Business days to decide an accommodation', 3, 30)
) as s(key, value, vt, basis, label, mn, mx)
on conflict do nothing;

insert into authority_rules (org_id, action, role_min, note)
select o.id, r.action, r.role_min, r.note
from organizations o cross join (values
  ('people.er.open', 'Specialist', 'Open an investigation, or a case for someone'),
  ('people.er.assign', 'Manager', 'Assign an investigator'),
  ('people.er.close', 'Manager', 'Close an investigation'),
  ('people.discipline.issue', 'Manager', 'Final warnings, suspensions and termination recommendations; a supervisor issues the first two steps'),
  ('people.grievance.decide', 'Manager', 'Decide a grievance at Level One when there is no supervisor'),
  ('people.grievance.board', 'Director', 'Record the Board''s decision at Level Three'),
  ('people.accommodation.decide', 'Manager', 'Decide an accommodation request')
) as r(action, role_min, note)
where not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = r.action);

-- ===========================================================================
-- 2. Helpers
-- ===========================================================================
create or replace function _er_setting(p_key text, p_default int) returns int language sql stable set search_path = public as $$
  select hr_setting_int(p_key, p_default)
$$;

-- Business days: Monday to Friday
create or replace function _er_add_business_days(p_from date, p_days int) returns date language sql immutable as $$
  select d::date from generate_series(p_from + 1, p_from + p_days * 2 + 14, interval '1 day') d
  where extract(isodow from d) < 6 order by d offset greatest(p_days, 1) - 1 limit 1
$$;
create or replace function _er_business_days_between(p_from date, p_to date) returns int language sql immutable as $$
  select count(*)::int from generate_series(p_from + 1, p_to, interval '1 day') d where extract(isodow from d) < 6
$$;

create or replace function _er_case_no() returns text language sql volatile security definer set search_path = public as $$
  select 'ER-' || extract(year from current_date) || '-' || lpad((coalesce(max(substr(case_no, 9)::int), 0) + 1)::text, 4, '0')
  from er_cases where case_no like 'ER-' || extract(year from current_date) || '-%'
$$;

create or replace function _er_note(p_case uuid, p_kind text, p_body text, p_visible boolean) returns void
language sql security definer set search_path = public as $$
  insert into er_notes (case_id, kind, body, visible_to_employee, entered_by) values (p_case, p_kind, p_body, p_visible, current_person_id())
$$;

-- A Chapter 21 contract employee: their position requires a certificate
create or replace function _er_contract_employee(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from position_assignments a join positions p on p.id = a.position
    join credential_types t on t.org_id = p.org_id and t.id = p.credential_type
    where a.person = p_person and a.starts <= current_date and (a.ends is null or a.ends >= current_date) and t.kind = 'Certificate')
$$;

create or replace function _er_step_name(p_step int) returns text language sql immutable as $$
  select (array['Documented verbal warning', 'Written warning', 'Final written warning', 'Suspension without pay', 'Recommendation to terminate'])[p_step]
$$;

create or replace function _er_task(p_key text, p_title text, p_details text, p_due date, p_people uuid[], p_event text, p_payload jsonb)
returns boolean language plpgsql security definer set search_path = public as $$
declare tid uuid; ev bigint; p uuid;
begin
  if exists (select 1 from er_alerts where key = p_key) then return false; end if;
  ev := _publish(p_event, p_payload, null);
  insert into tasks (kind, title, details, due) values ('other', p_title, p_details, p_due) returning id into tid;
  foreach p in array coalesce((select array_agg(distinct x) from unnest(p_people) x where x is not null), '{}'::uuid[]) loop
    insert into task_assignments (task_id, assignee) values (tid, p);
    perform _publish('core.task.assigned', jsonb_build_object('task', tid, 'assignee', p), ev);
  end loop;
  insert into er_alerts (key, task, event) values (p_key, tid, ev);
  return true;
end $$;

create or replace function _er_hr_head() returns uuid language sql stable security definer set search_path = public as $$
  select coalesce((select head_person from org_units where id = 'human_resources'), (select head_person from org_units where id = 'chro'))
$$;

-- ===========================================================================
-- 3. Progressive discipline
-- ===========================================================================
-- The step the employee's active record points to next, in a category
create or replace function discipline_next_step(p_person uuid, p_category text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare top int; act jsonb;
begin
  if not (er_staff() or hr_reports_to(p_person, current_person_id())) then
    return jsonb_build_object('allowed', false, 'reason', 'Only HR and the employee''s supervisors see discipline.');
  end if;
  select max(step) into top from er_cases where kind = 'Discipline' and person = p_person and category = p_category
    and status in ('Issued', 'Acknowledged', 'Pending board action') and (expires_on is null or expires_on >= current_date);
  select coalesce(jsonb_agg(jsonb_build_object('case_no', case_no, 'step', step, 'name', _er_step_name(step), 'issued', opened_on, 'expires', expires_on, 'category', category) order by opened_on), '[]')
    into act from er_cases where kind = 'Discipline' and person = p_person and status in ('Issued', 'Acknowledged', 'Pending board action')
    and (expires_on is null or expires_on >= current_date);
  return jsonb_build_object('allowed', true, 'next_step', least(coalesce(top, 0) + 1, 5), 'next_name', _er_step_name(least(coalesce(top, 0) + 1, 5)),
    'active', act, 'contract', _er_contract_employee(p_person));
end $$;

create or replace function issue_discipline(p_person uuid, p_category text, p_step int, p_title text, p_description text,
  p_expectations text, p_days_suspended numeric default null, p_skip_reason text default null, p_investigation uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a jsonb; nxt int; contract boolean; cid uuid; no text; rate numeric; st text; ev bigint; months int;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if me = p_person then return refuse('people.discipline.issue', 'No one disciplines themselves.', null); end if;
  if p_step is null or p_step not between 1 and 5 then return refuse('people.discipline.issue', 'Pick a step from 1 to 5.', null); end if;
  if p_step <= 2 and hr_supervisor(p_person) = me then
    perform write_audit('people.discipline.issue', 'Allowed', 'supervisor');
  else
    a := authorize('people.discipline.issue', 'human_resources', null, array[p_person]);
    if not (a ->> 'allowed')::boolean then
      return jsonb_build_object('allowed', false, 'reason', case when p_step <= 2 then a ->> 'reason'
        else 'A final warning, suspension or termination recommendation is issued by HR (Manager or above).' end);
    end if;
  end if;
  if not exists (select 1 from hr_employees where person = p_person and status <> 'Terminated') then
    return refuse('people.discipline.issue', 'Only a current employee can be disciplined.', null);
  end if;
  if coalesce(trim(p_title), '') = '' or coalesce(trim(p_description), '') = '' or coalesce(trim(p_expectations), '') = '' then
    return refuse('people.discipline.issue', 'Say what happened, and what is expected from now on.', null);
  end if;
  nxt := least(coalesce((select max(step) from er_cases where kind = 'Discipline' and person = p_person and category = p_category
    and status in ('Issued', 'Acknowledged', 'Pending board action') and (expires_on is null or expires_on >= current_date)), 0) + 1, 5);
  if p_step > nxt and coalesce(trim(p_skip_reason), '') = '' then
    return refuse('people.discipline.issue', format('The next step for %s is %s. To go higher, say why (serious misconduct can start at a higher step).',
      lower(p_category), lower(_er_step_name(nxt))), null);
  end if;
  if p_step = 4 and (p_days_suspended is null or p_days_suspended <= 0 or p_days_suspended <> floor(p_days_suspended)) then
    return refuse('people.discipline.issue', 'A suspension without pay is in whole days (29 CFR 541.602(b)(5)).', null);
  end if;
  contract := _er_contract_employee(p_person);
  st := case when p_step >= 4 and contract then 'Pending board action' when p_step = 5 then 'Recommended' else 'Issued' end;
  if p_step = 4 and not contract then
    rate := (select daily_rate from pay_rates where person = p_person and status = 'Approved' order by effective desc limit 1);
  end if;
  months := _er_setting('hr_discipline_active_months', 12);
  no := _er_case_no();
  insert into er_cases (case_no, kind, person, title, summary, status, opened_by, assigned_to, category, step, skip_reason, expectations,
    days_suspended, daily_rate, dock_amount, board_action, expires_on, due)
  values (no, 'Discipline', p_person, trim(p_title), trim(p_description), st, me, me, p_category, p_step, nullif(trim(p_skip_reason), ''),
    trim(p_expectations), case when p_step = 4 then p_days_suspended end, rate, case when rate is not null then round(rate * p_days_suspended, 2) end,
    p_step >= 4 and contract, (current_date + make_interval(months => months))::date, current_date + 3)
  returning id into cid;
  perform _er_note(cid, 'Step', format('%s issued (%s).', _er_step_name(p_step), lower(p_category)), true);
  if p_investigation is not null then
    perform _er_note(cid, 'Note', 'Follows investigation ' || coalesce((select case_no from er_cases where id = p_investigation), '?'), false);
  end if;
  ev := _publish('people.discipline.issued', jsonb_build_object('case', cid, 'person', p_person, 'step', p_step, 'category', p_category, 'status', st), null);
  if p_step = 4 and not contract then
    perform _publish('people.discipline.suspension', jsonb_build_object('case', cid, 'person', p_person,
      'employee_id', (select employee_id from people where id = p_person), 'days', p_days_suspended, 'daily_rate', rate,
      'dock_amount', round(rate * p_days_suspended, 2)), ev);
  end if;
  if p_step >= 4 and contract or p_step = 5 then
    perform _er_task('board:' || cid, format('%s: %s needs %s', no, lower(_er_step_name(p_step)),
        case when contract then 'board action' else 'the Superintendent''s decision' end),
      case when contract then 'This employee is on a Chapter 21 contract. A suspension without pay or termination goes to the Board on the Superintendent''s recommendation (TEC 21.104, 21.156, 21.211). Pay doesn''t change until the Board acts.'
        else 'A recommendation to terminate an at-will employee is decided by the Superintendent or designee (DCD(LOCAL)).' end,
      current_date + 5, array[_er_hr_head()], 'people.discipline.board_action', jsonb_build_object('case', cid, 'person', p_person, 'step', p_step));
  end if;
  return jsonb_build_object('allowed', true, 'id', cid, 'case_no', no, 'status', st, 'recommended_step', nxt, 'contract', contract,
    'dock_amount', case when rate is not null then round(rate * p_days_suspended, 2) end);
end $$;

-- The employee signs for receipt and may answer in writing (DH: the response goes in the file with the action)
create or replace function acknowledge_discipline(p_id uuid, p_response text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c er_cases;
begin
  select * into c from er_cases where id = p_id and kind = 'Discipline';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such discipline.'); end if;
  if c.person is distinct from current_person_id() then return refuse('people.discipline.acknowledge', 'Only the employee acknowledges their own discipline.', null); end if;
  if c.acknowledged_at is not null then return refuse('people.discipline.acknowledge', 'Already acknowledged.', null); end if;
  update er_cases set acknowledged_at = now(), employee_response = nullif(trim(p_response), ''),
    status = case when status = 'Issued' then 'Acknowledged' else status end where id = p_id;
  if nullif(trim(p_response), '') is not null then perform _er_note(p_id, 'Response', trim(p_response), true); end if;
  perform write_audit('people.discipline.acknowledge', 'Allowed', c.case_no);
  return jsonb_build_object('allowed', true, 'note', 'Acknowledging means you received it, not that you agree. Your response is kept with it.');
end $$;

-- HR rescinds an action (overturned on appeal, a grievance, or the Board), or records the Board's decision
create or replace function resolve_discipline(p_id uuid, p_outcome text, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; c er_cases; rate numeric;
begin
  select * into c from er_cases where id = p_id and kind = 'Discipline';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such discipline.'); end if;
  a := authorize('people.discipline.issue', 'human_resources', null, array[c.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_outcome not in ('Rescinded', 'Board approved', 'Board declined') or coalesce(trim(p_note), '') = '' then
    return refuse('people.discipline.issue', 'Rescinded, Board approved or Board declined, with a note.', null);
  end if;
  if p_outcome like 'Board%' and c.status <> 'Pending board action' then return refuse('people.discipline.issue', 'Only an action waiting on the Board.', null); end if;
  update er_cases set status = case p_outcome when 'Board approved' then 'Issued' else p_outcome end, outcome = trim(p_note),
    closed_on = case when p_outcome <> 'Board approved' then current_date end where id = p_id;
  perform _er_note(p_id, 'Decision', p_outcome || ': ' || trim(p_note), true);
  if p_outcome = 'Board approved' and c.step = 4 then
    rate := (select daily_rate from pay_rates where person = c.person and status = 'Approved' order by effective desc limit 1);
    update er_cases set daily_rate = rate, dock_amount = round(rate * days_suspended, 2) where id = p_id;
    perform _publish('people.discipline.suspension', jsonb_build_object('case', p_id, 'person', c.person,
      'employee_id', (select employee_id from people where id = c.person), 'days', c.days_suspended, 'daily_rate', rate,
      'dock_amount', round(rate * c.days_suspended, 2), 'board', true), null);
  elsif p_outcome = 'Rescinded' and c.dock_amount > 0 then
    perform _publish('people.discipline.rescinded', jsonb_build_object('case', p_id, 'person', c.person,
      'employee_id', (select employee_id from people where id = c.person), 'dock_amount_reversed', c.dock_amount), null);
  end if;
  return a;
end $$;

-- ===========================================================================
-- 4. Investigations, assigned like work orders
-- ===========================================================================
create or replace function open_investigation(p_subject uuid, p_allegation text, p_title text, p_summary text,
  p_complainant uuid default null, p_involves_student boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; cid uuid; no text;
begin
  a := authorize('people.er.open', 'human_resources', null, array[p_subject]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_title), '') = '' or coalesce(trim(p_summary), '') = '' then return refuse('people.er.open', 'Say what is alleged.', null); end if;
  no := _er_case_no();
  insert into er_cases (case_no, kind, person, title, summary, status, opened_by, allegation, complainant, involves_student, due)
  values (no, 'Investigation', p_subject, trim(p_title), trim(p_summary), 'New', current_person_id(), p_allegation, p_complainant,
    coalesce(p_involves_student, false), current_date + _er_setting('hr_investigation_days', 30))
  returning id into cid;
  perform _er_note(cid, 'Note', 'Opened.' || case when p_involves_student then ' A student is involved; the student is not named here.' else '' end, false);
  perform _publish('people.investigation.opened', jsonb_build_object('case', cid, 'allegation', p_allegation), null);
  return jsonb_build_object('allowed', true, 'id', cid, 'case_no', no);
end $$;

create or replace function assign_investigation(p_id uuid, p_investigator uuid, p_due date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; c er_cases; tid uuid;
begin
  select * into c from er_cases where id = p_id and kind = 'Investigation';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such investigation.'); end if;
  a := authorize('people.er.assign', 'human_resources', null, array[c.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_investigator in (c.person, c.complainant) then return refuse('people.er.assign', 'The investigator can''t be the subject or the person who complained.', null); end if;
  if hr_reports_to(p_investigator, c.person) then return refuse('people.er.assign', 'The investigator can''t report to the person being investigated.', null); end if;
  if c.status in ('Closed') then return refuse('people.er.assign', 'This investigation is closed.', null); end if;
  update er_cases set assigned_to = p_investigator, status = case when status = 'New' then 'Assigned' else status end, due = coalesce(p_due, due) where id = p_id;
  perform _er_note(p_id, 'Note', 'Assigned to ' || (select full_name from people where id = p_investigator) || ', due ' || to_char(coalesce(p_due, c.due), 'FMMon FMDD, YYYY') || '.', false);
  insert into tasks (kind, title, details, due) values ('other', c.case_no || ': investigate', 'Confidential. Open Human Resources › Relations to see the allegation, log interviews and evidence, and record a finding.', coalesce(p_due, c.due))
  returning id into tid;
  insert into task_assignments (task_id, assignee) values (tid, p_investigator);
  perform _publish('core.task.assigned', jsonb_build_object('task', tid, 'assignee', p_investigator), null);
  return a;
end $$;

-- A note on any case: HR, the investigator assigned, or whoever decides the grievance level
create or replace function add_case_note(p_id uuid, p_kind text, p_body text, p_visible_to_employee boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c er_cases; me uuid := current_person_id();
begin
  select * into c from er_cases where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such case.'); end if;
  if me is null or not (er_staff() or c.assigned_to = me) then return refuse('people.er.note', 'Only HR or the person assigned adds to a case.', null); end if;
  if me = c.person then return refuse('people.er.note', 'No one adds to a case about themselves.', null); end if;
  if c.status = 'Closed' then return refuse('people.er.note', 'This case is closed.', null); end if;
  if p_kind not in ('Note', 'Interview', 'Evidence') or coalesce(trim(p_body), '') = '' then return refuse('people.er.note', 'A note, interview or evidence, with what was said or found.', null); end if;
  perform _er_note(p_id, p_kind, trim(p_body), coalesce(p_visible_to_employee, false) and c.kind <> 'Investigation');
  if c.kind = 'Investigation' and c.status = 'Assigned' then update er_cases set status = 'Investigating' where id = p_id; end if;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function record_finding(p_id uuid, p_finding text, p_summary text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c er_cases; me uuid := current_person_id(); v_due date;
begin
  select * into c from er_cases where id = p_id and kind = 'Investigation';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such investigation.'); end if;
  if c.assigned_to is distinct from me then return refuse('people.er.finding', 'The assigned investigator records the finding.', null); end if;
  if p_finding not in ('Substantiated', 'Not substantiated', 'Inconclusive') or coalesce(trim(p_summary), '') = '' then
    return refuse('people.er.finding', 'Substantiated, not substantiated or inconclusive, with the reasons.', null);
  end if;
  if c.allegation = 'Educator misconduct' and p_finding = 'Substantiated' then v_due := _er_add_business_days(current_date, 7); end if;
  update er_cases set finding = p_finding, status = 'Finding made', outcome = trim(p_summary), sbec_report_due = v_due where id = p_id;
  perform _er_note(p_id, 'Decision', p_finding || ': ' || trim(p_summary), false);
  if v_due is not null then
    perform _er_task('sbec:' || p_id, c.case_no || ': report to SBEC by ' || to_char(v_due, 'FMMon FMDD'),
      'Substantiated educator misconduct. The superintendent reports to the State Board for Educator Certification within seven business days (TEC 21.006; 19 TAC 249.14). File it at tea.texas.gov and note the date in the case.',
      v_due, array[_er_hr_head(), coalesce((select head_person from org_units where kind = 'superintendent' and head_person is not null limit 1), (select id from people where level = 5 and active order by created_at limit 1))], 'people.investigation.sbec_report_due',
      jsonb_build_object('case', p_id, 'due', v_due));
  end if;
  perform _publish('people.investigation.finding', jsonb_build_object('case', p_id, 'finding', p_finding), null);
  return jsonb_build_object('allowed', true, 'sbec_report_due', v_due);
end $$;

create or replace function close_investigation(p_id uuid, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; c er_cases;
begin
  select * into c from er_cases where id = p_id and kind = 'Investigation';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such investigation.'); end if;
  a := authorize('people.er.close', 'human_resources', null, array[c.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.finding is null then return refuse('people.er.close', 'Record a finding first.', null); end if;
  if coalesce(trim(p_note), '') = '' then return refuse('people.er.close', 'Say what follows (discipline, training, no action).', null); end if;
  update er_cases set status = 'Closed', closed_on = current_date where id = p_id;
  perform _er_note(p_id, 'Decision', 'Closed: ' || trim(p_note), false);
  return a;
end $$;

-- ===========================================================================
-- 5. Grievances (DGBA(LOCAL))
-- ===========================================================================
create or replace function _er_level_decider(p_person uuid, p_level int) returns uuid
language sql stable security definer set search_path = public as $$
  select case p_level when 1 then coalesce(hr_supervisor(p_person), _er_hr_head())
    when 2 then coalesce((select head_person from org_units where id = 'chro'), _er_hr_head()) else null end
$$;

create or replace function file_grievance(p_event_date date, p_title text, p_summary text, p_relief text, p_person uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); who uuid := coalesce(p_person, current_person_id()); a jsonb; cid uuid; no text; late boolean; dec uuid;
  file_days int := _er_setting('hr_grievance_file_days', 15);
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if who <> me then
    a := authorize('people.er.open', 'human_resources', null, array[who]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  if p_event_date is null or p_event_date > current_date then return refuse('people.grievance.file', 'Enter the date of what you''re grieving.', null); end if;
  if coalesce(trim(p_title), '') = '' or coalesce(trim(p_summary), '') = '' or coalesce(trim(p_relief), '') = '' then
    return refuse('people.grievance.file', 'Say what happened and what you are asking for (DGBA(LOCAL)).', null);
  end if;
  late := _er_business_days_between(p_event_date, current_date) > file_days;
  dec := _er_level_decider(who, 1);
  if dec = who then dec := _er_level_decider(who, 2); end if;
  no := _er_case_no();
  insert into er_cases (case_no, kind, person, title, summary, relief, status, opened_by, event_date, level, untimely, assigned_to, due)
  values (no, 'Grievance', who, trim(p_title), trim(p_summary), trim(p_relief), 'Level One', me, p_event_date, 1, late, dec,
    _er_add_business_days(current_date, _er_setting('hr_grievance_response_days', 10)))
  returning id into cid;
  perform _er_note(cid, 'Step', format('Filed at Level One %s business days after the event.%s', _er_business_days_between(p_event_date, current_date),
    case when late then format(' Policy allows %s; the district may dismiss it as untimely.', file_days) else '' end), true);
  perform _er_task('grievance:' || cid || ':1', no || ': grievance Level One decision due ' || to_char(_er_add_business_days(current_date, _er_setting('hr_grievance_response_days', 10)), 'FMMon FMDD'),
    'Hold a conference with the employee and decide in writing (DGBA(LOCAL)). Open Human Resources › Relations.',
    _er_add_business_days(current_date, _er_setting('hr_grievance_response_days', 10)), array[dec], 'people.grievance.filed', jsonb_build_object('case', cid, 'level', 1));
  return jsonb_build_object('allowed', true, 'id', cid, 'case_no', no, 'untimely', late, 'due', _er_add_business_days(current_date, _er_setting('hr_grievance_response_days', 10)));
end $$;

create or replace function decide_grievance(p_id uuid, p_outcome text, p_decision text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c er_cases; me uuid := current_person_id(); a jsonb;
begin
  select * into c from er_cases where id = p_id and kind = 'Grievance';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such grievance.'); end if;
  if me = c.person then return refuse('people.grievance.decide', 'No one decides their own grievance.', null); end if;
  if c.status not like 'Level%' then return refuse('people.grievance.decide', 'This level is already decided.', null); end if;
  if c.level = 3 then
    a := authorize('people.grievance.board', 'human_resources', null, array[c.person]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  elsif c.assigned_to is distinct from me then
    a := authorize('people.grievance.decide', 'human_resources', null, array[c.person]);
    if not (a ->> 'allowed')::boolean then return jsonb_build_object('allowed', false, 'reason', 'The person who decides this level does, or HR.'); end if;
  end if;
  if p_outcome not in ('Granted', 'Denied', 'Partly granted', 'Dismissed as untimely') or coalesce(trim(p_decision), '') = '' then
    return refuse('people.grievance.decide', 'Granted, denied, partly granted or dismissed as untimely, with the reasons in writing.', null);
  end if;
  update er_cases set status = case when c.level = 3 or p_outcome = 'Granted' then 'Closed' else 'Decided' end, outcome = p_outcome,
    closed_on = case when c.level = 3 or p_outcome = 'Granted' then current_date end,
    due = case when c.level < 3 and p_outcome <> 'Granted' then _er_add_business_days(current_date, _er_setting('hr_grievance_appeal_days', 10)) end
  where id = p_id;
  perform _er_note(p_id, 'Decision', format('Level %s (%s): %s. %s', c.level, case c.level when 1 then 'supervisor' when 2 then 'Superintendent''s designee' else 'Board' end,
    p_outcome, trim(p_decision)), true);
  perform _publish('people.grievance.decided', jsonb_build_object('case', p_id, 'level', c.level, 'outcome', p_outcome), null);
  return jsonb_build_object('allowed', true, 'appeal_by', case when c.level < 3 and p_outcome <> 'Granted' then _er_add_business_days(current_date, _er_setting('hr_grievance_appeal_days', 10)) end);
end $$;

create or replace function appeal_grievance(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c er_cases; nxt int; dec uuid; v_due date;
begin
  select * into c from er_cases where id = p_id and kind = 'Grievance';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such grievance.'); end if;
  if c.person is distinct from current_person_id() then return refuse('people.grievance.appeal', 'The employee who filed it appeals.', null); end if;
  if c.status <> 'Decided' or c.level >= 3 then return refuse('people.grievance.appeal', 'There is no decision to appeal.', null); end if;
  if c.due < current_date then return refuse('people.grievance.appeal', 'The time to appeal has passed (DGBA(LOCAL)).', null); end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('people.grievance.appeal', 'Say why the decision should change.', null); end if;
  nxt := c.level + 1;
  dec := _er_level_decider(c.person, nxt);
  v_due := _er_add_business_days(current_date, _er_setting('hr_grievance_response_days', 10));
  update er_cases set level = nxt, status = case nxt when 2 then 'Level Two' else 'Level Three' end, assigned_to = dec,
    due = case when nxt = 2 then v_due end where id = p_id;
  perform _er_note(p_id, 'Appeal', format('Appealed to Level %s: %s', nxt, trim(p_reason)), true);
  perform _er_task('grievance:' || p_id || ':' || nxt,
    c.case_no || case when nxt = 2 then ': grievance Level Two decision due ' || to_char(v_due, 'FMMon FMDD') else ': grievance appealed to the Board' end,
    case when nxt = 2 then 'Hold a conference and decide in writing (DGBA(LOCAL)).'
      else 'Place it on a Board agenda; the Board hears it in closed session unless the employee asks for open (Gov''t Code 551.074). Record the Board''s decision in Relations.' end,
    coalesce(v_due, current_date + 30), array[coalesce(dec, _er_hr_head())], 'people.grievance.appealed', jsonb_build_object('case', p_id, 'level', nxt));
  return jsonb_build_object('allowed', true, 'level', nxt, 'due', v_due);
end $$;

-- ===========================================================================
-- 6. Accommodations (no medical details here)
-- ===========================================================================
create or replace function request_accommodation(p_basis text, p_requested text, p_person uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); who uuid := coalesce(p_person, current_person_id()); a jsonb; cid uuid; no text; v_due date;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if who <> me then
    a := authorize('people.er.open', 'human_resources', null, array[who]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  if p_basis not in ('Disability (ADA)', 'Pregnancy (PWFA)', 'Religious practice') then return refuse('people.accommodation.request', 'Pick the basis for the request.', null); end if;
  if coalesce(trim(p_requested), '') = '' then return refuse('people.accommodation.request', 'Say what change at work would help.', null); end if;
  v_due := _er_add_business_days(current_date, _er_setting('hr_accommodation_days', 10));
  no := _er_case_no();
  insert into er_cases (case_no, kind, person, title, summary, status, opened_by, basis, requested, assigned_to, due)
  values (no, 'Accommodation', who, 'Accommodation request', null, 'Requested', me, p_basis, trim(p_requested), _er_hr_head(), v_due) returning id into cid;
  perform _er_note(cid, 'Step', 'Requested. HR will contact you to talk it through (the interactive process). Don''t send medical records here; HR keeps them in a separate confidential file.', true);
  perform _er_task('accommodation:' || cid, no || ': accommodation request, decide by ' || to_char(v_due, 'FMMon FMDD'),
    'Meet with the employee (the interactive process, 29 CFR 1630.2(o)(3)). Keep any medical documentation in HR''s confidential medical file, not in K12 Stack (42 U.S.C. 12112(d)).',
    v_due, array[_er_hr_head()], 'people.accommodation.requested', jsonb_build_object('case', cid, 'basis', p_basis));
  return jsonb_build_object('allowed', true, 'id', cid, 'case_no', no, 'due', v_due);
end $$;

create or replace function decide_accommodation(p_id uuid, p_status text, p_granted text, p_note text, p_review_on date default null, p_medical_on_file boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c er_cases; sup uuid;
begin
  select * into c from er_cases where id = p_id and kind = 'Accommodation';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such request.'); end if;
  a := authorize('people.accommodation.decide', 'human_resources', null, array[c.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_status = 'In discussion' then
    update er_cases set status = 'In discussion' where id = p_id;
    perform _er_note(p_id, 'Step', coalesce(nullif(trim(p_note), ''), 'Meeting with the employee to talk through options.'), true);
    return a;
  end if;
  if p_status not in ('Approved', 'Approved with an alternative', 'Not approved', 'Withdrawn') or coalesce(trim(p_note), '') = '' then
    return refuse('people.accommodation.decide', 'Approved, approved with an alternative, not approved or withdrawn, with the reasons.', null);
  end if;
  if p_status like 'Approved%' and coalesce(trim(p_granted), '') = '' then return refuse('people.accommodation.decide', 'Say exactly what will be provided.', null); end if;
  update er_cases set status = p_status, granted = nullif(trim(p_granted), ''), outcome = trim(p_note), review_on = p_review_on,
    closed_on = current_date where id = p_id;
  perform _er_note(p_id, 'Decision', p_status || '. ' || trim(p_note) || case when p_medical_on_file then ' Medical documentation is in HR''s confidential file.' else '' end, true);
  sup := hr_supervisor(c.person);
  if p_status like 'Approved%' and sup is not null then
    perform _er_task('provide:' || p_id, 'Provide an approved accommodation for ' || replace((select full_name from people where id = c.person), ' (synthetic)', ''),
      'Provide: ' || trim(p_granted) || '. Keep this confidential; the reason isn''t shared with supervisors (29 CFR 1630.14(c)).',
      current_date + 5, array[sup], 'people.accommodation.approved', jsonb_build_object('case', p_id));
  end if;
  return a;
end $$;

-- ===========================================================================
-- 7. My records, the sweep, views
-- ===========================================================================
create or replace function my_relations() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or coalesce(current_level(), 6) = 6 then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.'); end if;
  return jsonb_build_object('allowed', true,
    'cases', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'case_no', c.case_no, 'kind', c.kind, 'title', c.title, 'status', c.status,
        'opened_on', c.opened_on, 'step', c.step, 'step_name', _er_step_name(c.step), 'category', c.category, 'expectations', c.expectations,
        'summary', case when c.kind <> 'Accommodation' then c.summary end, 'days_suspended', c.days_suspended, 'expires_on', c.expires_on,
        'acknowledged_at', c.acknowledged_at, 'level', c.level, 'due', c.due, 'outcome', c.outcome, 'basis', c.basis, 'requested', c.requested,
        'granted', c.granted, 'review_on', c.review_on, 'untimely', c.untimely,
        'notes', (select coalesce(jsonb_agg(jsonb_build_object('kind', n.kind, 'body', n.body, 'at', n.entered_at) order by n.entered_at), '[]')
          from er_notes n where n.case_id = c.id and n.visible_to_employee)) order by c.opened_on desc), '[]')
      from er_cases c where c.person = me and c.kind <> 'Investigation'));
end $$;

create or replace function hr_relations_sweep() returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record; n_inv int := 0; n_ack int := 0; n_gr int := 0; n_acc int := 0; n_rev int := 0;
begin
  if current_org() is null then return jsonb_build_object('skipped', 'no organization'); end if;
  if not exists (select 1 from er_cases limit 1) then return jsonb_build_object('cases', 0); end if;
  for r in select * from er_cases where kind = 'Investigation' and status not in ('Closed', 'Finding made') and due < current_date loop
    if _er_task('late:' || r.id, r.case_no || ': investigation past due', 'The investigation was due ' || to_char(r.due, 'FMMon FMDD') || '. Reassign it or set a new date.',
      current_date + 2, array[_er_hr_head()], 'people.investigation.overdue', jsonb_build_object('case', r.id)) then n_inv := n_inv + 1; end if;
  end loop;
  for r in select * from er_cases where kind = 'Discipline' and acknowledged_at is null and status in ('Issued', 'Pending board action', 'Recommended') and opened_on + 3 < current_date loop
    if _er_task('ack:' || r.id, r.case_no || ': acknowledge a discipline notice', 'Open My HR to read it and acknowledge that you received it. You can add a written response; it is kept with the notice.',
      current_date + 3, array[r.person], 'people.discipline.acknowledgment_due', jsonb_build_object('case', r.id)) then n_ack := n_ack + 1; end if;
  end loop;
  for r in select * from er_cases where kind = 'Grievance' and status like 'Level%' and due < current_date loop
    if _er_task('glate:' || r.id || ':' || r.level, r.case_no || ': grievance decision overdue at Level ' || r.level,
      'Policy requires a written decision within the response time (DGBA(LOCAL)). Without one, the employee may appeal to the next level.',
      current_date + 1, array[r.assigned_to, _er_hr_head()], 'people.grievance.overdue', jsonb_build_object('case', r.id, 'level', r.level)) then n_gr := n_gr + 1; end if;
  end loop;
  for r in select * from er_cases where kind = 'Accommodation' and status in ('Requested', 'In discussion') and due < current_date loop
    if _er_task('alate:' || r.id, r.case_no || ': accommodation decision overdue', 'Unreasonable delay can itself be a failure to accommodate. Meet with the employee and decide.',
      current_date + 1, array[_er_hr_head()], 'people.accommodation.overdue', jsonb_build_object('case', r.id)) then n_acc := n_acc + 1; end if;
  end loop;
  for r in select * from er_cases where kind = 'Accommodation' and status like 'Approved%' and review_on is not null and review_on <= current_date + 14 loop
    if _er_task('review:' || r.id || ':' || r.review_on, r.case_no || ': review an accommodation by ' || to_char(r.review_on, 'FMMon FMDD'),
      'Check with the employee that the accommodation still works.', r.review_on, array[_er_hr_head()], 'people.accommodation.review_due', jsonb_build_object('case', r.id)) then n_rev := n_rev + 1; end if;
  end loop;
  return jsonb_build_object('investigations_late', n_inv, 'acknowledgments', n_ack, 'grievances_late', n_gr, 'accommodations_late', n_acc, 'reviews', n_rev);
end $$;

do $$
declare def text;
begin
  select pg_get_functiondef('sweep_all_organizations()'::regprocedure) into def;
  def := replace(def, E'\r', '');
  if def is null or position('hr_time_sweep()' in def) = 0 then raise exception 'hr relations: sweep_all_organizations changed; update this migration'; end if;
  if position('hr_relations_sweep()' in def) = 0 then
    execute replace(def, 'hr_time_sweep()', 'hr_time_sweep(), ''relations'', hr_relations_sweep()');
  end if;
end $$;

create view er_case_status with (security_invoker = true) as
select c.id, c.case_no, c.kind, c.person, p.full_name, p.employee_id, c.title, c.status, c.opened_on, c.due, c.closed_on,
  c.assigned_to, a.full_name as assigned_name, c.category, c.step, _er_step_name(c.step) as step_name, c.days_suspended, c.dock_amount,
  c.board_action, c.expires_on, c.acknowledged_at, c.allegation, c.involves_student, c.finding, c.sbec_report_due, c.event_date,
  c.level, c.untimely, c.basis, c.granted, c.review_on, c.outcome,
  (c.due < current_date and c.closed_on is null and c.status not in ('Finding made', 'Decided', 'Issued', 'Acknowledged')) as overdue
from er_cases c join people p on p.id = c.person left join people a on a.id = c.assigned_to;
grant select on er_case_status to authenticated;

insert into subscriptions (stack, pattern, purpose) values
  ('finance', 'people.discipline.suspension', 'Payroll: dock the suspension days at the daily rate'),
  ('finance', 'people.discipline.rescinded', 'Payroll: give back pay docked for a rescinded suspension')
on conflict do nothing;

do $$
declare f text;
begin
  foreach f in array array['_er_setting(text, integer)', '_er_case_no()', '_er_note(uuid, text, text, boolean)', '_er_contract_employee(uuid)',
      '_er_task(text, text, text, date, uuid[], text, jsonb)', '_er_hr_head()', '_er_level_decider(uuid, integer)', 'hr_relations_sweep()'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke all on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('revoke all on function %s from authenticated', f); end if;
  end loop;
  foreach f in array array['er_staff(uuid)', 'discipline_next_step(uuid, text)', 'issue_discipline(uuid, text, integer, text, text, text, numeric, text, uuid)',
      'acknowledge_discipline(uuid, text)', 'resolve_discipline(uuid, text, text)', 'open_investigation(uuid, text, text, text, uuid, boolean)',
      'assign_investigation(uuid, uuid, date)', 'add_case_note(uuid, text, text, boolean)', 'record_finding(uuid, text, text)',
      'close_investigation(uuid, text)', 'file_grievance(date, text, text, text, uuid)', 'decide_grievance(uuid, text, text)',
      'appeal_grievance(uuid, text)', 'request_accommodation(text, text, uuid)',
      'decide_accommodation(uuid, text, text, text, date, boolean)', 'my_relations()'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke all on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('grant execute on function %s to authenticated', f); end if;
  end loop;
end $$;

select _hand_functions_to_app();
