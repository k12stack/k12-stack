-- Human Resource Stack: credentials, clearances, positions, pay with the late-hire annualizer, privacy, the sweep,
-- sign-up and sandboxes. People 20-29 are added here; 01 is the System Architect from core/tests/seed.sql.
\set A 'a0000000-0000-0000-0000-000000000001'
\set ARCH '00000000-0000-0000-0000-000000000001'
\set CHRO '00000000-0000-0000-0000-000000000020'
\set DIR '00000000-0000-0000-0000-000000000021'
\set SPEC '00000000-0000-0000-0000-000000000022'
\set CLERK '00000000-0000-0000-0000-000000000023'
\set PRIN '00000000-0000-0000-0000-000000000024'
\set TINA '00000000-0000-0000-0000-000000000025'
\set NED '00000000-0000-0000-0000-000000000026'
\set OTTO '00000000-0000-0000-0000-000000000027'

-- ===== Turn HR on in the test district (trusted code, as the wizard would) =====
reset role;
select set_config('k12.org', :'A', false); -- each test file runs in its own session
select t_ok((select status from stack_catalog where app_id = 'hr') = 'live', 'The Human Resource Stack is live');
select _enable_stacks(array['hr'], null);
select t_ok((select reports_to from org_units where id = 'human_resources') = 'chro', 'Human Resources reports to the CHRO');
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || n)::uuid from generate_series(20, 27) n;
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'CHRO', :'CHRO', 'Hope Chief', 'Chief Human Resources Officer', 4, 'E-20'),
  (:'DIR', :'DIR', 'Hal Director', 'Director of Human Resources', 3, 'E-21'),
  (:'SPEC', :'SPEC', 'Sid Specialist', 'HR Specialist', 2, 'E-22'),
  (:'CLERK', :'CLERK', 'Cal Clerk', 'HR Clerk', 2, 'E-23'),
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'E-24'),
  (:'TINA', :'TINA', 'Tina Teacher', 'Teacher', 1, 'E-25'),
  (:'NED', :'NED', 'Ned Newhire', 'Teacher', 1, 'E-26'),
  (:'OTTO', :'OTTO', 'Otto Other', 'Teacher', 1, 'E-27');
update org_units set head_person = :'CHRO' where id = 'chro';
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'DIR', 'human_resources', 'Director', :'CHRO'), (:'SPEC', 'human_resources', 'Specialist', :'DIR'), (:'CLERK', 'human_resources', 'Clerk', :'DIR');

set role authenticated;

-- ===== Catalog, calendar, positions (the Director) =====
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(save_credential_type('SBEC-CLASS', 'Standard Classroom Teacher certificate', 'Certificate', 'TEC 21.003; 19 TAC ch. 232', 5, 150)), 'The HR Director adds a credential type');
select t_ok(t_allowed(save_work_calendar('187SEP', '2026-2027', 'Teachers', '2026-08-10', '2027-05-28',
  array['2026-09-07', '2026-11-23', '2026-11-24', '2026-11-25', '2026-11-26', '2026-11-27', '2026-12-21', '2026-12-22', '2026-12-23',
        '2026-12-24', '2026-12-25', '2026-12-28', '2026-12-29', '2026-12-30', '2026-12-31', '2027-01-01', '2027-01-18']::date[], '2026-09-15')),
  'The HR Director saves the 187SEP calendar');
select t_ok((select checks from calendar_summary where code = '187SEP') = 24 and (select first_pay from calendar_summary where code = '187SEP') = '2026-09-15'
  and (select last_pay from calendar_summary where code = '187SEP') = '2027-08-31', 'Semimonthly pay dates run Sept. 15 to Aug. 31: 24 checks');
select t_ok((select contract_days from calendar_summary where code = '187SEP') = (select count(*) from generate_series('2026-08-10'::date, '2027-05-28', '1 day') d
  where extract(isodow from d) < 6 and d::date not in ('2026-09-07', '2026-11-23', '2026-11-24', '2026-11-25', '2026-11-26', '2026-11-27', '2026-12-21', '2026-12-22',
  '2026-12-23', '2026-12-24', '2026-12-25', '2026-12-28', '2026-12-29', '2026-12-30', '2026-12-31', '2027-01-01', '2027-01-18')), 'Contract days are the weekdays minus holidays');
select t_ok(t_allowed(save_position('P-1', 'Principal, Riverbend', 'RBE', null, '187SEP')), 'A principal position');
select t_ok(t_allowed(save_position('T-1', 'Teacher, Grade 3', 'RBE', null, '187SEP', 1, 'INST', 'SBEC-CLASS', 'Teacher scale', null, 'P-1')), 'A teacher position reporting to the principal');
select t_ok(t_allowed(save_position('T-2', 'Teacher, Grade 4', 'RBE', null, '187SEP', 1, null, 'SBEC-CLASS')), 'A second teacher position (no supervisor)');
select t_ok(t_allowed(save_position('T-3', 'Teacher, Grade 5', 'RBE', null, '187SEP', 1, null, 'SBEC-CLASS', null, null, 'P-1')), 'A vacant teacher position');
select t_ok(not t_allowed(save_position('T-9', 'Teacher', 'NOPE')), 'An unknown campus is refused with a reason');

-- ===== Hiring needs a clearance on file first =====
select t_ok((hire_employee(:'OTTO', 'T-2', current_date)) ->> 'reason' like '%TEC 22.0831, 22.0833%', 'Hiring without a fingerprint clearance is refused, citing TEC 22.0831 and 22.0833');
select set_config('request.jwt.claim.sub', :'CLERK', false);
select t_ok(not t_allowed(record_background_check(:'OTTO', current_date - 30, 'Cleared')), 'A clerk can''t record a clearance');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(not t_allowed(record_background_check(:'OTTO', current_date - 30, 'Arrest on file')), 'Only Cleared or Needs review is stored, never the record itself');
select t_ok(t_allowed(record_background_check(:'PRIN', current_date - 30, 'Cleared')) and t_allowed(record_background_check(:'TINA', current_date - 30, 'Cleared'))
  and t_allowed(record_background_check(:'OTTO', current_date - 30, 'Cleared')) and t_allowed(record_background_check(:'NED', current_date - 5, 'Cleared')),
  'The HR Specialist records clearances (date and result only)');
select t_ok(not t_allowed(record_background_check(:'SPEC', current_date - 5, 'Cleared')), 'No one records their own clearance');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok((hire_employee(:'PRIN', 'P-1', current_date - 20)) ->> 'reason' like '%Do Not Hire Registry%TEC 22A.151%', 'Hiring without a Do Not Hire Registry check is refused (TEC 22A.151)');
select set_config('request.jwt.claim.sub', :'CLERK', false);
select t_ok(not t_allowed(record_registry_check(:'OTTO', current_date - 30, 'Not listed')), 'A clerk can''t record a registry check');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(not t_allowed(record_registry_check(:'OTTO', current_date + 1, 'Not listed')) and not t_allowed(record_registry_check(:'OTTO', current_date, 'Fine')),
  'A registry check is Not listed or Listed, on a day that has happened');
select t_ok(t_allowed(record_registry_check(:'PRIN', current_date - 30, 'Not listed')) and t_allowed(record_registry_check(:'TINA', current_date - 30, 'Not listed'))
  and t_allowed(record_registry_check(:'OTTO', current_date - 30, 'Not listed')) and t_allowed(record_registry_check(:'NED', current_date - 40, 'Not listed')),
  'The HR Specialist records registry checks');
select t_ok((record_registry_check(:'NED', current_date - 1, 'Listed')) ->> 'warning' like '%TEC 22A.151%', 'A listed person comes back with what the law requires');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok((hire_employee(:'NED', 'T-3', current_date + 7)) ->> 'reason' like '%is on the Do Not Hire Registry%', 'A person the latest check found listed can''t be hired');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select record_registry_check(:'NED', current_date, 'Not listed');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(not exists (select 1 from registry_checks), 'Only HR reads registry checks');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(hire_employee(:'PRIN', 'P-1', current_date - 20)) and t_allowed(hire_employee(:'TINA', 'T-1', current_date - 20))
  and t_allowed(hire_employee(:'OTTO', 'T-2', current_date - 20)), 'With clearances on file, the Director hires');
select t_ok((hire_employee(:'NED', 'T-3', current_date + 7)) ->> 'warning' like '%TEC 21.003%', 'Hiring without the required certificate is flagged (TEC 21.003)');
select t_ok(not t_allowed(hire_employee(:'OTTO', 'T-3', current_date)), 'A filled position can''t be filled again');
select t_ok(exists (select 1 from events where name = 'people.employee.hired' and payload ->> 'position' = 'T-1'), 'Hiring publishes people.employee.hired');
select t_ok((select count(*) from onboarding_items where person = :'NED') >= 1 or not exists (select 1 from onboarding_templates), 'Onboarding starts with the hire when a checklist exists');

-- ===== Credentials: a clerk enters, a specialist verifies =====
select set_config('request.jwt.claim.sub', :'CLERK', false);
select set_config('my.cred', (save_credential(:'TINA', 'SBEC-CLASS', '1234567', current_date - 1000, current_date + 60)) ->> 'id', false);
select t_ok(current_setting('my.cred') <> '', 'A clerk can add a credential');
select t_ok(not t_allowed(verify_credential(current_setting('my.cred')::uuid)), 'A clerk can''t verify (approve) a credential');
select t_ok(not t_allowed(save_credential(:'TINA', 'SBEC-CLASS', '1', current_date - 10, null)), 'A credential that renews needs an expiration date');
select save_credential(:'OTTO', 'SBEC-CLASS', '2', current_date - 2000, current_date + 100);
select save_credential(:'OTTO', 'SBEC-CLASS', '3', current_date - 2000, current_date + 20);
select save_credential(:'OTTO', 'SBEC-CLASS', '4', current_date - 2000, current_date - 1);
select save_credential(:'PRIN', 'SBEC-CLASS', '5', current_date - 2000, current_date + 900);
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(t_allowed(verify_credential(current_setting('my.cred')::uuid)), 'The HR Specialist verifies it');
select t_ok((select status from credential_status where number = '1234567') = 'Expiring'
  and (select status from credential_status where number = '2') = 'Active'
  and (select status from credential_status where number = '3') = 'Critical'
  and (select status from credential_status where number = '4') = 'Expired', 'Status changes at 90, 30 and 0 days');
select t_ok((select missing_credential from position_status where code = 'T-3') and not (select missing_credential from position_status where code = 'T-1'),
  'A position filled without its required certificate is flagged');

-- ===== What a missing certificate means (TEC 21.0032) =====
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok((select cert_status from position_status where code = 'T-3') = 'Check' and (select cert_status from position_status where code = 'T-1') is null,
  'A missing certificate on a position with no subject says to set the subject; a covered position says nothing');
select t_ok(not t_allowed(set_position_subject('T-3', 'Recess', 'K-5')), 'A subject outside the list is refused');
select t_ok(t_allowed(set_position_subject('T-3', 'Mathematics', 'K-5')), 'HR sets the subject and grades on a position');
select t_ok((select cert_status = 'Not allowed' and cert_reason like '%TEC 21.0032%' from position_status where code = 'T-3'),
  'A K-5 mathematics teacher without the certificate is not allowed (TEC 21.0032)');
select t_ok(not t_allowed(record_cert_exception('T-3', 'A note from the principal')) and not t_allowed(record_cert_exception('T-3', 'School district teaching permit (TEC 21.055)')),
  'An exception is a permit or a waiver, with where it is on file');
select t_ok(t_allowed(record_cert_exception('T-3', 'School district teaching permit (TEC 21.055)', current_date + 200, 'Board action Aug 10, item 7')), 'HR records a permit');
select t_ok((select cert_status = 'Allowed' and missing_credential from position_status where code = 'T-3'), 'A recorded permit makes it allowed, and it still shows as missing the certificate');
select t_ok(t_allowed(record_cert_exception('T-3', null)), 'HR clears the permit');
select t_ok((select cert_status from position_status where code = 'T-3') = 'Not allowed', 'Clearing the permit puts it back');
select set_setting('hr_cert_delay_plan', 'true'::jsonb);
select t_ok((select cert_status = 'Allowed' and cert_reason like '%approved%' from position_status where code = 'T-3'), 'The district''s approved delay plan covers foundation subjects');
select set_setting('hr_cert_delay_plan', 'false'::jsonb);
select set_position_subject('T-3', 'Science', '6-8');
select t_ok((select cert_status from position_status where code = 'T-3') = 'Check',
  'Other foundation subjects say to check the phase-in year, never a date the law doesn''t give');
select set_config('request.jwt.claim.sub', :'CLERK', false);
select t_ok(not t_allowed(set_position_subject('T-3', 'Mathematics', 'K-5')), 'A clerk can''t change a position''s subject');

-- ===== The contract on file =====
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(not t_allowed(save_contract(:'TINA', 'Term', current_date - 20, current_date + 300)), 'A specialist can''t record a contract');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(not t_allowed(save_contract(:'TINA', 'Handshake', current_date - 20)) and not t_allowed(save_contract(:'TINA', 'Term', current_date - 20)),
  'A contract has a known type, and a term contract has an end date');
select t_ok(not t_allowed(save_contract(:'DIR', 'At-will', current_date - 20)), 'No one records their own contract');
select t_ok(t_allowed(save_contract(:'TINA', 'Probationary', current_date - 20, current_date + 10, current_date - 30, 'Board action, item 9')),
  'An HR Manager records a probationary contract with the board action');
select t_ok(t_allowed(save_contract(:'TINA', 'Term', current_date - 5, current_date + 300)), 'Then a term contract');
select t_ok((select ends = current_date - 6 from employment_contracts where person = :'TINA' and contract_type = 'Probationary')
  and (select contract_type from hr_roster where person = :'TINA') = 'Term', 'A new contract ends the one before it; the roster shows the one in force');
select t_ok((select contract_type from hr_roster where person = :'OTTO') is null, 'An employee with no contract recorded shows none');
select set_config('request.jwt.claim.sub', :'OTTO', false);
select t_ok(not exists (select 1 from employment_contracts where person = :'TINA'), 'A coworker can''t read someone else''s contract');

-- ===== Who can read HR records =====
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok((select count(*) from employee_credentials) = 0 and (select count(*) from hr_employees) = 0 and (select count(*) from pay_rates) = 0,
  'The Architect hat can''t read HR records');
select t_ok(not t_allowed(save_credential(:'TINA', 'SBEC-CLASS', '9', current_date, current_date + 10)), 'The Architect can''t enter HR records');
select set_config('request.jwt.claim.sub', :'TINA', false);
select t_ok((select count(*) from credential_status) = 1 and (select person from credential_status) = :'TINA', 'An employee sees only their own credentials');
select set_config('request.jwt.claim.sub', :'OTTO', false);
select t_ok(not exists (select 1 from credential_status where person = :'TINA'), 'Another teacher can''t see a colleague''s credentials');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(exists (select 1 from credential_status where person = :'TINA') and not exists (select 1 from credential_status where person = :'OTTO'),
  'A supervisor sees their team''s credentials, not other teams''');
select t_ok((select count(*) from pay_rates) = 0, 'Supervisors don''t see pay');
select set_config('request.jwt.claim.sub', :'CHRO', false);
select t_ok((select count(*) from credential_status) = 5, 'The CHRO sees every credential');

-- ===== Pay: the late-hire annualizer and the CFO handoff =====
select set_config('request.jwt.claim.sub', :'CLERK', false);
select t_ok(not t_allowed(enter_pay_rate(:'NED', '187SEP', '2027-01-11', 'Teacher pay scale, step 5', 64200)), 'A clerk can''t set pay');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(not t_allowed(enter_pay_rate(:'SPEC', '187SEP', '2027-01-11', 'x', 50000)), 'No one sets their own pay');
select set_config('my.rate', (enter_pay_rate(:'NED', '187SEP', '2027-01-11', 'Teacher pay scale, step 5', 64200)) ->> 'id', false);
reset role;
select t_ok((select checks from pay_rates where id = current_setting('my.rate')::uuid) = 16, 'Starting Jan. 11, the checks left are Jan. 15 through Aug. 31: 16');
select t_ok((select days_paid from pay_rates where id = current_setting('my.rate')::uuid)
  = (select count(*) from calendar_workdays w join work_calendars c on c.id = w.calendar where c.code = '187SEP' and w.day >= '2027-01-11'),
  'A mid-year hire is paid for the workdays left');
select t_ok((select contract_amount = round(64200::numeric / contract_days, 2) * days_paid and check_amount * (checks - 1) + last_check = contract_amount
  and abs(last_check - check_amount) < 0.25 from pay_rates where id = current_setting('my.rate')::uuid),
  'Pay is the daily rate times the days left, spread evenly; the last check makes the total exact');
set role authenticated;
select t_ok(not t_allowed(approve_pay_rate(current_setting('my.rate')::uuid)), 'The Specialist who entered it can''t approve it');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(approve_pay_rate(current_setting('my.rate')::uuid)), 'The HR Director approves');
reset role;
select t_ok(exists (select 1 from events e join event_inbox i on i.event_id = e.id and i.stack = 'payroll'
  where e.name = 'people.pay_rate.approved' and (e.payload ->> 'checks')::int = 16 and e.payload ->> 'employee_id' = 'E-26'),
  'Payroll in the Business and Finance Stack gets the approved rate (HR sets it, Finance pays it)');
select t_ok(exists (select 1 from stack_relationships where from_app = 'hr' and to_app = 'business_office' and event = 'people.pay_rate.approved'),
  'Core › Stacks shows HR handing pay to the CFO''s stack');
set role authenticated;
select set_config('request.jwt.claim.sub', :'NED', false);
select t_ok(t_allowed(pay_explainer(null)) and jsonb_array_length((pay_explainer(null)) -> 'lines') >= 5
  and (pay_explainer(null)) -> 'lines' ->> 2 like 'You started on Jan 11, 2027%', 'The employee reads a plain-language explainer of their pay');
select t_ok((my_hr()) -> 'pay' ->> 'allowed' = 'true' and (my_hr()) -> 'position' ->> 'code' = 'T-3', 'My HR shows the employee''s position and pay');
select set_config('request.jwt.claim.sub', :'OTTO', false);
select t_ok(not t_allowed(pay_explainer(current_setting('my.rate')::uuid)), 'Another employee can''t read someone''s pay');

-- ===== The sweep raises each stage once =====
reset role;
select hr_sweep();
select set_config('my.n', (select count(*) from events where name in ('people.credential.expiring', 'people.credential.expired'))::text, false);
select hr_sweep();
select t_ok(current_setting('my.n')::int >= 3 and (select count(*) from events where name in ('people.credential.expiring', 'people.credential.expired')) = current_setting('my.n')::int,
  'The sweep raises the expiring and expired events once, not every hour');
select t_ok(exists (select 1 from task_assignments a join tasks t on t.id = a.task_id where a.assignee = :'OTTO' and t.title like '%has expired%'),
  'An expired credential gives the employee a task');
select t_ok(exists (select 1 from task_assignments a join tasks t on t.id = a.task_id where a.assignee = :'PRIN' and t.title like 'Tina Teacher%'),
  'Their supervisor gets the task too');

-- ===== Leaving =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(terminate_employee(:'OTTO', current_date - 2, 'Resignation')), 'The Director records a departure that has happened (one still to come is in end_access.test.sql)');
select t_ok((select status from positions where code = 'T-2') = 'Vacant', 'A departure vacates the position');
reset role;
select t_ok(exists (select 1 from events where name = 'people.employee.terminated' and payload ->> 'employee_id' = 'E-27')
  and exists (select 1 from events where name = 'people.position.vacated' and payload ->> 'position' = 'T-2'), 'Leaving publishes terminated and vacated');
select t_ok(exists (select 1 from audit_log where action = 'people.credential.verify' and outcome = 'Denied')
  and exists (select 1 from audit_log where action = 'people.pay_rate.approve' and outcome = 'Allowed'), 'Every decision is in the audit log, refusals included');

-- ===== District B can't see District A's HR records =====
insert into organizations (id, name, slug) values ('b0000000-0000-0000-0000-00000000000b', 'Second ISD (synthetic)', 'second');
select set_config('k12.org', 'b0000000-0000-0000-0000-00000000000b', false);
insert into people (id, full_name, level) values ('b0000000-0000-0000-0000-0000000000b2', 'Bo Teacher', 1);
insert into credential_types (id, name, kind, basis) values ('SBEC-CLASS', 'Classroom (District B)', 'Certificate', 'Test');
insert into employee_credentials (person, credential_type, number, expires) values ('b0000000-0000-0000-0000-0000000000b2', 'SBEC-CLASS', 'B-1', current_date + 10);
select set_config('k12.org', :'A', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'CHRO', false);
select t_ok(not exists (select 1 from employee_credentials where number = 'B-1') and (select name from credential_types where id = 'SBEC-CLASS') <> 'Classroom (District B)',
  'District A''s HR can''t see District B''s credentials');
reset role;

-- ===== A sandbox copy carries HR with translated ids =====
insert into organizations (id, name, slug, kind, expires_at) values ('c0000000-0000-0000-0000-00000000000c', 'Sandbox', 'sandbox-hr-test', 'sandbox', now() + interval '1 day');
select _clone_org(:'A', 'c0000000-0000-0000-0000-00000000000c', '0 days');
select t_ok((select count(*) from employee_credentials where org_id = 'c0000000-0000-0000-0000-00000000000c') = (select count(*) from employee_credentials where org_id = :'A')
  and not exists (select 1 from employee_credentials c where c.org_id = 'c0000000-0000-0000-0000-00000000000c'
    and not exists (select 1 from people p where p.id = c.person and p.org_id = c.org_id))
  and not exists (select 1 from pay_rates r where r.org_id = 'c0000000-0000-0000-0000-00000000000c'
    and not exists (select 1 from work_calendars w where w.id = r.calendar and w.org_id = r.org_id)),
  'A sandbox clone has its own HR rows pointing at its own people and calendars');

-- ===== Sign-up: a new organization with HR puts Human Resources under the CHRO, run by the Director hat =====
insert into auth.users (id, is_anonymous) values ('00000000-0000-0000-0000-0000000000e1', false);
select set_config('k12.org', '', false);
set role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000e1', false);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","email":"gina@hr-test.example","is_anonymous":false,"app_metadata":{"provider":"google"}}', false);
select set_config('my.neworg', (create_organization('HR Test ISD', array['hr'], true)) ->> 'org', false);
reset role;
select set_config('k12.org', current_setting('my.neworg'), false);
select t_ok((select reports_to from org_units where id = 'human_resources' and org_id = current_setting('my.neworg')::uuid) = 'chro',
  'A new organization with HR has Human Resources under the CHRO');
select t_ok(exists (select 1 from role_assignments a join account_hats h on h.person_id = a.person_id
  where a.org_id = current_setting('my.neworg')::uuid and a.department_id = 'human_resources' and a.role = 'Director' and h.label = 'Director'),
  'The owner''s Director hat runs Human Resources');
select t_ok((select count(*) from authority_rules where action like 'people.%' and org_id = current_setting('my.neworg')::uuid) >= 10,
  'HR''s approver lists come with it');
select t_ok(exists (select 1 from settings where key = 'hr_credential_warn_days' and org_id = current_setting('my.neworg')::uuid), 'HR''s settings come with it');
select set_config('k12.org', :'A', false);
select set_config('request.jwt.claims', '', false);
