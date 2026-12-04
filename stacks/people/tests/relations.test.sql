-- Human Resource Stack, employee relations: progressive discipline (and suspensions payroll docks), investigations
-- assigned like work orders (and the SBEC report), grievances by level, accommodations without medical details,
-- privacy, and the reminders. People 20-28 as in hr.test.sql.
\set A 'a0000000-0000-0000-0000-000000000001'
\set CHRO '00000000-0000-0000-0000-000000000020'
\set DIR '00000000-0000-0000-0000-000000000021'
\set SPEC '00000000-0000-0000-0000-000000000022'
\set CLERK '00000000-0000-0000-0000-000000000023'
\set PRIN '00000000-0000-0000-0000-000000000024'
\set TINA '00000000-0000-0000-0000-000000000025'
\set AMY '00000000-0000-0000-0000-000000000026'
\set OTTO '00000000-0000-0000-0000-000000000027'
\set SUPT '00000000-0000-0000-0000-000000000028'

-- ===== Setup =====
reset role;
select set_config('k12.org', :'A', false);
select _enable_stacks(array['hr'], null);
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || n)::uuid from generate_series(20, 28) n;
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'CHRO', :'CHRO', 'Hope Chief', 'CHRO', 4, 'E-20'), (:'DIR', :'DIR', 'Hal Director', 'HR Director', 3, 'E-21'),
  (:'SPEC', :'SPEC', 'Sid Specialist', 'HR Specialist', 2, 'E-22'), (:'CLERK', :'CLERK', 'Cal Clerk', 'HR Clerk', 2, 'E-23'),
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'E-24'), (:'TINA', :'TINA', 'Tina Teacher', 'Teacher', 1, 'E-25'),
  (:'AMY', :'AMY', 'Amy Aide', 'Instructional Aide', 1, 'E-26'), (:'OTTO', :'OTTO', 'Otto Other', 'Teacher', 1, 'E-27'),
  (:'SUPT', :'SUPT', 'Sam Superintendent', 'Superintendent', 5, 'E-28');
update org_units set head_person = :'CHRO' where id = 'chro';
update org_units set head_person = :'DIR' where id = 'human_resources';
update org_units set head_person = :'SUPT' where kind = 'superintendent';
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'DIR', 'human_resources', 'Director', :'CHRO'), (:'SPEC', 'human_resources', 'Specialist', :'DIR'), (:'CLERK', 'human_resources', 'Clerk', :'DIR');
set role authenticated;
select set_config('request.jwt.claim.sub', :'DIR', false);
select save_credential_type('SBEC-CLASS', 'Standard Classroom Teacher certificate', 'Certificate', 'TEC 21.003', 5, 150);
select save_work_calendar('187SEP', '2026-2027', 'Teachers and aides', '2026-08-10', '2027-05-28', array['2026-09-07']::date[], '2026-09-15');
select save_position('P-1', 'Principal', 'RBE', null, '187SEP');
select save_position('A-1', 'Instructional Aide', 'RBE', null, '187SEP', 1, null, null, null, null, 'P-1');
select save_position('T-1', 'Teacher', 'RBE', null, '187SEP', 1, null, 'SBEC-CLASS', null, null, 'P-1');
select save_position('T-2', 'Teacher', 'RBE', null, '187SEP', 1, null, null, null, null, 'P-1');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select record_background_check(p, '2026-07-01', 'Cleared') from unnest(array[:'PRIN', :'TINA', :'AMY', :'OTTO']::uuid[]) p;
select set_config('request.jwt.claim.sub', :'DIR', false);
select hire_employee(:'PRIN', 'P-1', '2026-08-03');
select hire_employee(:'AMY', 'A-1', '2026-08-10', 'Full time', 'Hourly', 'Nonexempt');
select hire_employee(:'TINA', 'T-1', '2026-08-10');
select hire_employee(:'OTTO', 'T-2', '2026-08-10');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select set_config('my.r1', (enter_pay_rate(:'AMY', '187SEP', '2026-08-10', 'Aide pay scale', null, 18.00)) ->> 'id', false);
select set_config('my.r2', (enter_pay_rate(:'TINA', '187SEP', '2026-08-10', 'Teacher pay scale', 61000)) ->> 'id', false);
select set_config('request.jwt.claim.sub', :'DIR', false);
select approve_pay_rate(current_setting('my.r1')::uuid), approve_pay_rate(current_setting('my.r2')::uuid);

-- ===== Progressive discipline =====
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok((issue_discipline(:'AMY', 'Attendance', 1, 'Late three times', 'Arrived after 7:30 on Nov 3, 5 and 10.', 'Arrive by 7:30 or call the office before.')) ->> 'case_no' like 'ER-%-0001',
  'A supervisor documents a verbal warning for their own team');
select t_ok(not t_allowed(issue_discipline(:'AMY', 'Attendance', 3, 'x', 'x', 'x', null, 'serious')), 'A supervisor can''t issue a final warning; HR does');
select set_config('request.jwt.claim.sub', :'OTTO', false);
select t_ok(not exists (select 1 from er_cases where person = :'AMY'), 'A colleague can''t see her discipline');
select t_ok(not t_allowed(issue_discipline(:'AMY', 'Attendance', 1, 'x', 'x', 'x')), 'Someone who isn''t her supervisor or HR can''t discipline her');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok((issue_discipline(:'AMY', 'Attendance', 3, 'Late again', 'Late Nov 17.', 'Arrive by 7:30.')) ->> 'reason' like 'The next step for attendance is written warning%',
  'Skipping a step needs a reason; the next step comes from her active record');
select t_ok(t_allowed(issue_discipline(:'AMY', 'Attendance', 3, 'Left students unattended', 'Left the classroom without coverage on Nov 17.', 'Never leave students without an adult.', null, 'Student safety')),
  'HR can go to a higher step with a reason');
select t_ok((discipline_next_step(:'AMY', 'Attendance')) ->> 'next_step' = '4' and (discipline_next_step(:'AMY', 'Conduct')) ->> 'next_step' = '1',
  'The next step is suggested by category');
select t_ok(((issue_discipline(:'AMY', 'Attendance', 4, 'No-call absence', 'Absent Nov 20 without calling.', 'Call before 7:00 when absent.', 2)) ->> 'dock_amount')::numeric > 0,
  'A suspension without pay for an at-will employee takes effect');
reset role;
select t_ok(exists (select 1 from events e join event_inbox i on i.event_id = e.id and i.stack = 'payroll' where e.name = 'people.discipline.suspension'
  and (e.payload ->> 'days')::numeric = 2 and (e.payload ->> 'dock_amount')::numeric > 0), 'Payroll in the CFO''s stack is told to dock the suspension days');
set role authenticated;
select t_ok(not t_allowed(issue_discipline(:'AMY', 'Attendance', 4, 'x', 'x', 'x', 1.5)), 'A suspension is in whole days (29 CFR 541.602(b)(5))');
select t_ok(not t_allowed(issue_discipline(:'DIR', 'Conduct', 1, 'x', 'x', 'x')), 'No one disciplines themselves');
select t_ok((issue_discipline(:'TINA', 'Conduct', 4, 'Unprofessional conduct', 'Shouted at a parent on Nov 12.', 'Keep conferences professional.', 3, 'Serious conduct')) ->> 'status' = 'Pending board action',
  'For a teacher on a Chapter 21 contract, a suspension without pay waits for the Board (TEC 21.104, 21.156)');
reset role;
select t_ok(not exists (select 1 from events where name = 'people.discipline.suspension' and payload ->> 'person' = :'TINA')
  and exists (select 1 from tasks where title like '%needs board action'), 'Her pay doesn''t change until the Board acts; HR gets a task');
set role authenticated;
select id as tina_case from er_cases where person = :'TINA' and kind = 'Discipline' \gset
select t_ok(t_allowed(resolve_discipline(:'tina_case', 'Board approved', 'Board action Dec 8, item 12')), 'HR records the Board''s approval');
reset role;
select t_ok(exists (select 1 from events where name = 'people.discipline.suspension' and payload ->> 'person' = :'TINA' and (payload ->> 'board')::boolean),
  'Then payroll is told to dock it');
set role authenticated;

-- The employee acknowledges, and may respond
select set_config('request.jwt.claim.sub', :'AMY', false);
select id as amy_case from er_cases where person = :'AMY' and step = 1 \gset
select t_ok((select count(*) from er_case_status where person = :'AMY' and kind = 'Discipline') = 3, 'She sees her own discipline');
select t_ok(t_allowed(acknowledge_discipline(:'amy_case', 'The bus was late on Nov 5.')), 'She acknowledges and responds in writing');
select t_ok(not t_allowed(acknowledge_discipline(:'amy_case')), 'Acknowledging twice is refused');
select t_ok(exists (select 1 from jsonb_array_elements((my_relations()) -> 'cases') c where c ->> 'id' = :'amy_case'
  and exists (select 1 from jsonb_array_elements(c -> 'notes') n where n ->> 'kind' = 'Response')), 'Her response is kept with the notice');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(not t_allowed(acknowledge_discipline((select id from er_cases where person = :'AMY' and step = 3))), 'Only the employee acknowledges');

-- ===== Investigations, assigned like work orders =====
select set_config('request.jwt.claim.sub', :'CLERK', false);
select t_ok(not t_allowed(open_investigation(:'OTTO', 'Educator misconduct', 'x', 'x')), 'A clerk can''t open an investigation');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select (open_investigation(:'OTTO', 'Educator misconduct', 'Inappropriate messages', 'A parent reports messages to a student on a personal phone.', :'TINA', true)) ->> 'id' as inv \gset
select t_ok((select status = 'New' and involves_student from er_cases where id = :'inv'), 'HR opens an investigation; it says a student is involved, not who');
select set_config('request.jwt.claim.sub', :'OTTO', false);
select t_ok(not exists (select 1 from er_cases where kind = 'Investigation'), 'The subject never sees the investigation');
select t_ok(not exists (select 1 from jsonb_array_elements((my_relations()) -> 'cases') c where c ->> 'kind' = 'Investigation'), 'Not in My HR either');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(not t_allowed(assign_investigation(:'inv', :'SPEC')), 'A specialist can''t assign an investigation');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(not t_allowed(assign_investigation(:'inv', :'TINA')), 'The person who complained can''t investigate');
select t_ok(not t_allowed(assign_investigation(:'inv', :'OTTO')), 'The subject can''t investigate');
select t_ok(t_allowed(assign_investigation(:'inv', :'SPEC')), 'An HR Manager assigns an investigator, with a due date');
reset role;
select t_ok(exists (select 1 from tasks t join task_assignments a on a.task_id = t.id where t.title like 'ER-%: investigate' and a.assignee = :'SPEC'),
  'The investigator gets a task, like a work order');
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(not t_allowed(add_case_note(:'inv', 'Interview', 'x')), 'Someone not on the case can''t add to it');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(t_allowed(add_case_note(:'inv', 'Interview', 'Interviewed the parent; screenshots received.', true)), 'The investigator logs an interview');
select t_ok((select status = 'Investigating' from er_cases where id = :'inv')
  and not (select bool_or(visible_to_employee) from er_notes where case_id = :'inv'), 'Investigation notes are never shown to the subject');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(not t_allowed(record_finding(:'inv', 'Substantiated', 'x')), 'Only the assigned investigator records the finding');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok((record_finding(:'inv', 'Substantiated', 'Messages confirmed; they violate DH(LOCAL) electronic communication rules.')) ->> 'sbec_report_due' is not null,
  'A substantiated finding of educator misconduct starts the SBEC report clock (TEC 21.006)');
reset role;
select t_ok(exists (select 1 from tasks t join task_assignments a on a.task_id = t.id where t.title like '%report to SBEC by%' and a.assignee = :'SUPT'),
  'The superintendent gets the SBEC report task, due in seven business days');
set role authenticated;
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(not t_allowed(close_investigation(:'inv', 'Discipline to follow')), 'A specialist can''t close it');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(close_investigation(:'inv', 'Discipline to follow')), 'An HR Manager closes it');

-- ===== Grievances by level (DGBA(LOCAL)) =====
select set_config('request.jwt.claim.sub', :'AMY', false);
select (file_grievance(current_date - 5, 'Duty schedule', 'I was given two extra bus duties without notice.', 'Share bus duty evenly.')) ->> 'id' as gr \gset
select t_ok((select level = 1 and assigned_to = :'PRIN' and not untimely from er_cases where id = :'gr'), 'She files at Level One; her supervisor decides it');
select t_ok(((file_grievance(current_date - 40, 'Old issue', 'x', 'y')) ->> 'untimely')::boolean, 'A grievance filed after 15 business days is flagged untimely');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(exists (select 1 from er_cases where id = :'gr'), 'The person deciding the level sees the grievance');
select set_config('request.jwt.claim.sub', :'OTTO', false);
select t_ok(not t_allowed(decide_grievance(:'gr', 'Denied', 'x')), 'A colleague can''t decide it');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok((decide_grievance(:'gr', 'Denied', 'Duties follow the posted rotation.')) ->> 'appeal_by' is not null, 'Level One is decided in writing, with an appeal deadline');
select t_ok(not t_allowed(appeal_grievance(:'gr', 'x')), 'Only the employee appeals');
select set_config('request.jwt.claim.sub', :'AMY', false);
select t_ok((appeal_grievance(:'gr', 'The rotation was not posted.')) ->> 'level' = '2', 'She appeals to Level Two');
select t_ok((select assigned_to = :'CHRO' from er_cases where id = :'gr'), 'The Superintendent''s designee decides Level Two');
select set_config('request.jwt.claim.sub', :'CHRO', false);
select decide_grievance(:'gr', 'Denied', 'The rotation was emailed Aug 1.');
select set_config('request.jwt.claim.sub', :'AMY', false);
select t_ok((appeal_grievance(:'gr', 'I never got the email.')) ->> 'level' = '3', 'And to the Board at Level Three');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(not t_allowed(decide_grievance(:'gr', 'Denied', 'x')), 'Only an HR Director records the Board''s decision');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(decide_grievance(:'gr', 'Partly granted', 'Board: post the rotation each semester.')), 'An HR Director records the Board''s decision');
select t_ok((select status = 'Closed' from er_cases where id = :'gr'), 'The Board''s decision closes it');
select set_config('request.jwt.claim.sub', :'AMY', false);
select t_ok((select count(*) from jsonb_array_elements((my_relations()) -> 'cases') c, jsonb_array_elements(c -> 'notes') n
  where c ->> 'id' = :'gr' and n ->> 'kind' = 'Decision') = 3, 'She sees every level''s decision');

-- ===== Accommodations: no medical details, and the supervisor is told only what to provide =====
select (request_accommodation('Disability (ADA)', 'A stool at the front desk during morning duty.')) ->> 'id' as acc \gset
select t_ok((select status = 'Requested' and assigned_to = :'DIR' from er_cases where id = :'acc'), 'She asks for an accommodation');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(not exists (select 1 from er_cases where id = :'acc'), 'Her supervisor can''t see the request or its basis');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(not t_allowed(decide_accommodation(:'acc', 'Approved', 'A stool', 'ok')), 'A specialist can''t decide it');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(decide_accommodation(:'acc', 'In discussion', null, 'Met Dec 1 to talk through options.')), 'HR records the interactive process');
select t_ok(t_allowed(decide_accommodation(:'acc', 'Approved', 'A stool at the front desk for morning duty', 'Reasonable and effective.', current_date + 180, true)),
  'HR approves it, with a review date');
reset role;
select t_ok(exists (select 1 from tasks t join task_assignments a on a.task_id = t.id where a.assignee = :'PRIN' and t.title like 'Provide an approved accommodation%'
  and t.details like '%stool%' and t.details not like '%Disability%'), 'The supervisor is told what to provide, not why');

-- ===== The reminders =====
update er_cases set opened_on = current_date - 6 where id = :'tina_case';
select hr_relations_sweep();
select hr_relations_sweep();
select t_ok((select count(*) from tasks t join task_assignments a on a.task_id = t.id where a.assignee = :'TINA' and t.title like '%acknowledge a discipline notice') = 1,
  'An unacknowledged notice gives the employee one reminder');
select t_ok(position('hr_relations_sweep()' in pg_get_functiondef('sweep_all_organizations()'::regprocedure)) > 0, 'The hourly sweep runs the reminders');
select t_ok((select count(distinct case_no) = count(*) from er_cases), 'Every case has its own number');
