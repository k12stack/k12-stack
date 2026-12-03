-- Human Resource Stack, leave and absence: balances, the order they're used, docking, how each leave type counts,
-- limits, who approves, and the plain-language explainer. People 20-27 as in hr.test.sql.
\set A 'a0000000-0000-0000-0000-000000000001'
\set CHRO '00000000-0000-0000-0000-000000000020'
\set DIR '00000000-0000-0000-0000-000000000021'
\set SPEC '00000000-0000-0000-0000-000000000022'
\set CLERK '00000000-0000-0000-0000-000000000023'
\set PRIN '00000000-0000-0000-0000-000000000024'
\set TINA '00000000-0000-0000-0000-000000000025'
\set NED '00000000-0000-0000-0000-000000000026'
\set OTTO '00000000-0000-0000-0000-000000000027'

-- ===== Setup: HR on, staff, a calendar, positions, hires and pay (as in hr.test.sql) =====
reset role;
select set_config('k12.org', :'A', false);
select _enable_stacks(array['hr'], null);
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || n)::uuid from generate_series(20, 27) n;
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'CHRO', :'CHRO', 'Hope Chief', 'CHRO', 4, 'E-20'), (:'DIR', :'DIR', 'Hal Director', 'HR Director', 3, 'E-21'),
  (:'SPEC', :'SPEC', 'Sid Specialist', 'HR Specialist', 2, 'E-22'), (:'CLERK', :'CLERK', 'Cal Clerk', 'HR Clerk', 2, 'E-23'),
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'E-24'), (:'TINA', :'TINA', 'Tina Teacher', 'Teacher', 1, 'E-25'),
  (:'NED', :'NED', 'Ned Newhire', 'Teacher', 1, 'E-26'), (:'OTTO', :'OTTO', 'Otto Other', 'Teacher', 1, 'E-27');
update org_units set head_person = :'CHRO' where id = 'chro';
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'DIR', 'human_resources', 'Director', :'CHRO'), (:'SPEC', 'human_resources', 'Specialist', :'DIR'), (:'CLERK', 'human_resources', 'Clerk', :'DIR');
set role authenticated;
select set_config('request.jwt.claim.sub', :'DIR', false);
select save_work_calendar('187SEP', '2026-2027', 'Teachers', '2026-08-10', '2027-05-28',
  array['2026-09-07', '2026-11-23', '2026-11-24', '2026-11-25', '2026-11-26', '2026-11-27', '2026-12-21', '2026-12-22', '2026-12-23',
        '2026-12-24', '2026-12-25', '2026-12-28', '2026-12-29', '2026-12-30', '2026-12-31', '2027-01-01', '2027-01-18']::date[], '2026-09-15');
select save_position('P-1', 'Principal', 'RBE', null, '187SEP');
select save_position('T-1', 'Teacher', 'RBE', null, '187SEP', 1, null, null, null, null, 'P-1');
select save_position('T-2', 'Teacher', 'RBE', null, '187SEP');
select save_position('T-3', 'Teacher', 'RBE', null, '187SEP', 1, null, null, null, null, 'P-1');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select record_background_check(p, '2026-07-01', 'Cleared') from unnest(array[:'PRIN', :'TINA', :'OTTO', :'NED']::uuid[]) p;
select record_registry_check(p, '2026-07-01', 'Not listed') from unnest(array[:'PRIN', :'TINA', :'OTTO', :'NED']::uuid[]) p;
select set_config('request.jwt.claim.sub', :'DIR', false);
select hire_employee(:'PRIN', 'P-1', '2026-08-03');
select hire_employee(:'TINA', 'T-1', '2026-08-10');
select hire_employee(:'OTTO', 'T-2', '2026-08-10');
select hire_employee(:'NED', 'T-3', '2027-01-11');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select set_config('my.r1', (enter_pay_rate(:'TINA', '187SEP', '2026-08-10', 'Teacher pay scale', 61000)) ->> 'id', false);
select set_config('my.r2', (enter_pay_rate(:'OTTO', '187SEP', '2026-08-10', 'Teacher pay scale', 61000)) ->> 'id', false);
select set_config('my.r3', (enter_pay_rate(:'NED', '187SEP', '2027-01-11', 'Teacher pay scale', 64200)) ->> 'id', false);
select set_config('request.jwt.claim.sub', :'DIR', false);
select approve_pay_rate(current_setting('my.r1')::uuid), approve_pay_rate(current_setting('my.r2')::uuid), approve_pay_rate(current_setting('my.r3')::uuid);

-- ===== Leave types and grants =====
select set_config('request.jwt.claim.sub', :'CLERK', false);
select t_ok(not t_allowed(grant_annual_leave('2026-2027')), 'A clerk can''t grant leave');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(t_allowed(grant_annual_leave('2026-2027')), 'The HR Specialist grants the year''s leave');
select t_ok((select count(*) from leave_types) = 9 and (select counts from leave_types where id = 'FML') = 'workweeks'
  and (select counts from leave_types where id = 'TDL') = 'calendar_days' and (select counts from leave_types where id = 'STPB') = 'workdays',
  'The Texas leave types come with HR, each saying how it is counted');
select t_ok((grant_annual_leave('2026-2027')) ->> 'granted' = '0', 'Granting twice adds nothing');
select t_ok(leave_balance(:'TINA', 'LSL') = 5 and leave_balance(:'TINA', 'STPB') = 5, 'A full-year teacher gets 5 local and 5 state personal days (TEC 22.003)');
select t_ok(leave_balance(:'NED', 'STPB') = (select floor(5.0 * days_paid / contract_days / 0.5 + 0.5) * 0.5 from pay_rates where id = current_setting('my.r3')::uuid)
  and leave_balance(:'NED', 'STPB') < 5, 'A mid-year hire''s grant is prorated by days paid and rounded to the half day');
select t_ok(leave_balance(:'TINA', 'VAC') = 0, 'Vacation goes only to 12-month calendars');

-- ===== Workdays, balances, approval =====
select set_config('request.jwt.claim.sub', :'TINA', false);
select set_config('my.a1', (request_absence(:'TINA', 'LSL', '2026-10-16', '2026-10-20', null, null, 'Out sick')) ->> 'id', false);
select t_ok((select workdays = 3 and calendar_days = 5 and charged = '{"LSL": 3}' and unpaid_days = 0 from absences where id = current_setting('my.a1')::uuid),
  'Friday to Tuesday is 3 workdays: the weekend doesn''t count against local sick leave');
select t_ok(not t_allowed(approve_absence(current_setting('my.a1')::uuid)), 'No one approves their own absence');
select set_config('request.jwt.claim.sub', :'CLERK', false);
select t_ok(not t_allowed(approve_absence(current_setting('my.a1')::uuid)), 'An HR clerk can''t approve absences');
select set_config('request.jwt.claim.sub', :'OTTO', false);
select t_ok(not exists (select 1 from absences where person = :'TINA'), 'Another teacher can''t see a colleague''s absences');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(t_allowed(approve_absence(current_setting('my.a1')::uuid)), 'The supervisor approves their own team''s absence');
select t_ok(leave_balance(:'TINA', 'LSL') = 2, 'Local sick leave goes from 5 to 2');

-- A holiday inside the dates isn't charged
select set_config('request.jwt.claim.sub', :'TINA', false);
select set_config('my.a2', (request_absence(:'TINA', 'LSL', '2026-11-30', '2026-12-04')) ->> 'id', false);
select t_ok((select charged = '{"LSL": 2, "STPB": 3}' and unpaid_days = 0 from absences where id = current_setting('my.a2')::uuid),
  'When local sick runs out, state personal covers the rest');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select approve_absence(current_setting('my.a2')::uuid);
select set_config('request.jwt.claim.sub', :'TINA', false);
select set_config('my.a3', (request_absence(:'TINA', 'LSL', '2027-01-04', '2027-01-08')) ->> 'id', false);
select t_ok((select charged = '{"STPB": 2}' and unpaid_days = 3 and dock_amount = round(3 * daily_rate, 2) and daily_rate > 0 from absences where id = current_setting('my.a3')::uuid),
  'When every balance runs out, the rest is unpaid at the daily rate');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select approve_absence(current_setting('my.a3')::uuid);
reset role;
select t_ok(exists (select 1 from events e join event_inbox i on i.event_id = e.id and i.stack = 'finance'
  where e.name = 'people.absence.approved' and (e.payload ->> 'unpaid_days')::numeric = 3 and (e.payload ->> 'dock_amount')::numeric > 0),
  'Payroll in the CFO''s stack is told how many days to dock and at what rate');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TINA', false);
select t_ok(exists (select 1 from jsonb_array_elements_text((leave_explainer(current_setting('my.a3')::uuid)) -> 'lines') l
  where l like '3 days aren''t covered by any leave you have, so they are unpaid%'), 'The explainer tells the employee why pay was docked');
select t_ok(exists (select 1 from jsonb_array_elements_text((leave_explainer(current_setting('my.a1')::uuid)) -> 'lines') l
  where l like '%3 of these 5 calendar days are workdays%'), 'The explainer says how the days were counted');
select t_ok(((my_leave()) -> 'balances' -> 0 ->> 'balance')::numeric = 0 and jsonb_array_length((my_leave()) -> 'absences') = 3, 'My leave shows balances and absences');

-- ===== The employee chooses the order; FMLA counts workweeks and has a limit =====
select set_config('request.jwt.claim.sub', :'OTTO', false);
select set_config('my.a4', (request_absence(:'OTTO', 'FML', '2026-10-05', '2026-10-13', null, array['STPB', 'LSL'])) ->> 'id', false);
select t_ok((select charged = '{"STPB": 5, "LSL": 2}' and workdays = 7 from absences where id = current_setting('my.a4')::uuid),
  'Paid balances run alongside FMLA in the order the employee chose (TEC 22.003(a))');
select t_ok((select fml_eligible is false and fml_notice_due is not null and fml_basis -> 'lines' ->> 0 like '%12 are needed (29 U.S.C. 2611(2)(A)(i))%' from absences where id = current_setting('my.a4')::uuid),
  'A family and medical leave request is checked for eligibility: under 12 months of service is not eligible yet');
select t_ok(not exists (select 1 from absence_status where leave_type <> 'FML' and (fml_notice_due is not null or fml_eligible is not null)), 'Other leave carries no eligibility');
reset role;
select t_ok(exists (select 1 from tasks t join task_assignments a on a.task_id = t.id where t.title like 'Family and medical leave: send the eligibility notice by%'),
  'HR gets a task to send the eligibility notice within five business days (29 CFR 825.300(b))');
set role authenticated;
select set_config('request.jwt.claim.sub', :'OTTO', false);
select t_ok(((fmla_eligibility(:'OTTO')) ->> 'allowed')::boolean and not ((fmla_eligibility(:'TINA')) ->> 'allowed')::boolean, 'An employee sees their own eligibility, not a coworker''s');
select t_ok(not t_allowed(record_fmla_notice(current_setting('my.a4')::uuid, 'Eligibility')), 'An employee can''t record their own notice');
select set_config('my.a5', (request_absence(:'OTTO', 'FML', '2027-02-01', '2027-05-14')) ->> 'id', false);
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(not t_allowed(record_fmla_notice(current_setting('my.a4')::uuid, 'Designation')), 'The designation notice follows the eligibility notice');
select t_ok(t_allowed(record_fmla_notice(current_setting('my.a4')::uuid, 'Eligibility', current_date, true)), 'HR records the eligibility notice, and can correct eligibility when earlier service counts');
select t_ok(t_allowed(record_fmla_notice(current_setting('my.a4')::uuid, 'Designation')), 'Then the designation notice');
select t_ok((select fml_eligible and fml_notice_sent = current_date and fml_designation_sent = current_date from absence_status where id = current_setting('my.a4')::uuid),
  'Both notices show on the absence');
select t_ok(t_allowed(approve_absence(current_setting('my.a4')::uuid)), 'HR approves the first FMLA absence');
select t_ok((approve_absence(current_setting('my.a5')::uuid)) ->> 'reason' like 'Family and medical leave allows 12 workweeks in 12 months%',
  'More than 12 workweeks of FMLA in 12 months is refused (29 U.S.C. 2612)');

-- ===== Calendar days, paid leave without balances, limits per year =====
select set_config('request.jwt.claim.sub', :'CLERK', false);
select set_config('my.a6', (request_absence(:'NED', 'TDL', '2027-02-05', '2027-02-08')) ->> 'id', false);
select t_ok((select calendar_days = 4 and workdays = 2 from absences where id = current_setting('my.a6')::uuid), 'Temporary disability leave counts calendar days (TEC 21.409)');
select set_config('my.a7', (request_absence(:'NED', 'MIL', '2027-02-15', '2027-03-09')) ->> 'id', false);
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok((approve_absence(current_setting('my.a7')::uuid)) ->> 'reason' like 'Military leave allows 15 workdays a year%', 'Military leave is limited to 15 workdays a year (Gov''t Code 437.202)');
select set_config('request.jwt.claim.sub', :'CLERK', false);
select t_ok(not t_allowed(request_absence(:'NED', 'ASLT', '2027-03-01', '2027-03-05')), 'Assault leave needs the date of the assault (TEC 22.003(b))');
select set_config('my.a8', (request_absence(:'NED', 'JURY', '2027-03-22', '2027-03-23')) ->> 'id', false);
select t_ok((select charged = '{}' and unpaid_days = 0 from absences where id = current_setting('my.a8')::uuid), 'Jury duty is paid without using a balance');
select t_ok(not t_allowed(request_absence(:'NED', 'JURY', '2027-03-23', '2027-03-24')), 'Overlapping absences are refused');

-- ===== Cancelling gives the days back =====
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(withdraw_absence(current_setting('my.a1')::uuid, 'Entered in error')), 'HR cancels an approved absence');
select t_ok(leave_balance(:'TINA', 'LSL') = 3, 'The days come back to the balance');

-- ===== Opening balances =====
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(t_allowed(adjust_leave(:'NED', 'STPB', 12, 'Transferred from another Texas district', 'Carryover')), 'State personal leave transfers in from another district');
select set_config('request.jwt.claim.sub', :'CLERK', false);
select t_ok(not t_allowed(adjust_leave(:'NED', 'LSL', 3, 'x')), 'A clerk can''t change a balance');
reset role;
