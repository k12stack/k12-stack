-- The pay errors found on 2026-12-22, each followed from the time clock all the way to a drafted pay run. Every check
-- here failed on the code before 0320 and 0321. People and pay are made up.
-- fixture: shared (accounts); people 20-27 as in time.test.sql.
\set A 'a0000000-0000-0000-0000-000000000001'
\set DIR '00000000-0000-0000-0000-000000000021'
\set SPEC '00000000-0000-0000-0000-000000000022'
\set PRIN '00000000-0000-0000-0000-000000000024'
\set RAY '00000000-0000-0000-0000-000000000025'
\set COM '00000000-0000-0000-0000-000000000026'
\set NIT '00000000-0000-0000-0000-000000000027'
\set PAT '00000000-0000-0000-0000-000000000028'
\set LEA '00000000-0000-0000-0000-000000000029'
reset role;
select set_config('k12.org', :'A', false);
select _enable_stacks(array['hr', 'business_office'], null);
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || n)::uuid from generate_series(20, 29) n;
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'DIR', :'DIR', 'Hal Director', 'HR Director', 3, 'E-21'), (:'SPEC', :'SPEC', 'Sid Specialist', 'HR Specialist', 2, 'E-22'),
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'E-24'), (:'RAY', :'RAY', 'Ray Raise', 'Aide', 1, 'E-25'),
  (:'COM', :'COM', 'Cam Comp', 'Aide', 1, 'E-26'), (:'NIT', :'NIT', 'Nia Night', 'Custodian', 1, 'E-27'),
  (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'E-28'), (:'LEA', :'LEA', 'Lea Leave', 'Aide', 1, 'E-29');
update org_units set head_person = :'DIR' where id = 'human_resources';
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'human_resources', 'Director'), (:'SPEC', 'human_resources', 'Specialist'), (:'PAT', 'payroll', 'Specialist');
update authority_rules set department = 'payroll' where action like 'payroll.%';
-- three whole weeks ago, so every week has ended; a calendar around them
select _hr_week_start(_hr_local_today()) - 14 as w1, _hr_week_start(_hr_local_today()) - 7 as w2, _hr_week_start(_hr_local_today()) as now_wk \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'DIR', false);
select save_work_calendar('260X', extract(year from :'w1'::date - 60)::int || '-' || extract(year from :'w1'::date - 60)::int + 1, 'Twelve-month staff', :'w1'::date - 60, :'w1'::date + 280, array[]::date[], :'w1'::date - 30);
select save_position('P-1', 'Principal', 'RBE', null, '260X');
select save_position(c, 'Aide', 'RBE', null, '260X', 1, 'INST', null, null, null, 'P-1') from unnest(array['A-1', 'A-2', 'A-3', 'A-4']) c;
select set_config('request.jwt.claim.sub', :'SPEC', false);
select record_background_check(p, :'w1'::date - 90, 'Cleared'), record_registry_check(p, :'w1'::date - 90, 'Not listed') from unnest(array[:'PRIN', :'RAY', :'COM', :'NIT', :'LEA']::uuid[]) p;
select set_config('request.jwt.claim.sub', :'DIR', false);
select hire_employee(:'PRIN', 'P-1', :'w1'::date - 60);
select hire_employee(p, c, :'w1'::date - 60, 'Full time', 'Hourly', 'Nonexempt') from (values (:'RAY'::uuid, 'A-1'), (:'COM', 'A-2'), (:'NIT', 'A-3'), (:'LEA', 'A-4')) x(p, c);
select set_config('request.jwt.claim.sub', :'SPEC', false);
create temp table rates as select p, (enter_pay_rate(p, '260X', :'w1'::date - 60, 'Aide scale, step 1', null, 20.00)) ->> 'id' as id from unnest(array[:'RAY', :'COM', :'NIT', :'LEA']::uuid[]) p;
select set_config('request.jwt.claim.sub', :'DIR', false);
select approve_pay_rate(id::uuid) from rates;
-- punches from a paper sheet, entered by the supervisor
create or replace function pg_temp.day(p uuid, d date, f time, t time) returns void language sql as $$
  select correct_punch(p, (d + f) at time zone 'America/Chicago', 'In', 'Paper sheet'); select correct_punch(p, (d + t) at time zone 'America/Chicago', 'Out', 'Paper sheet') $$;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select pg_temp.day(:'RAY', wk + d, '08:00', '16:00') from unnest(array[:'w1', :'w2']::date[]) wk, generate_series(1, 5) d;

-- ===== 1. A raise that starts between two weeks on one check =====
select set_config('request.jwt.claim.sub', :'SPEC', false);
select (enter_pay_rate(:'RAY', '260X', :'w2', 'Aide scale, step 2', null, 25.00)) ->> 'id' as raise \gset
select set_config('request.jwt.claim.sub', :'DIR', false);
select approve_pay_rate(:'raise');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(bool_and(t_allowed(approve_timesheet(id))), 'Both weeks are approved, after the raise was') from timesheets where person = :'RAY' and week_start in (:'w1', :'w2');
select set_config('request.jwt.claim.sub', :'PAT', false);
select save_pay_group('HOURLY', 'Hourly', 'biweekly', 'Hourly');
select assign_pay_group(p, 'HOURLY') from unnest(array[:'RAY', :'COM', :'NIT', :'LEA']::uuid[]) p;
select draft_pay_run('HOURLY', :'now_wk'::date) ->> 'id' as run \gset
select t_ok((select sum(amount) from pay_run_lines where run = :'run' and person = :'RAY' and kind = 'earning') = 1800,
  'A raise between two weeks: 40 hours at $20 and 40 at $25 come to $1,800, not $2,000 or $1,000');

-- ===== 2. Overtime given as comp time is kept, and paid when it can't be =====
reset role;
update settings set value = '"Comp time"' where key = 'hr_time_overtime_as';
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select pg_temp.day(:'COM', :'w1'::date + d, '08:00', '17:00') from generate_series(1, 5) d;
select approve_timesheet(id) from timesheets where person = :'COM' and week_start = :'w1';
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('HOURLY', :'now_wk'::date);
select t_ok((select sum(amount) from pay_run_lines where run = :'run' and person = :'COM' and kind = 'earning') = 950,
  'With no comp time agreement, 45 hours at $20 pay 40 x 20 and 5 x 30: overtime is never both unpaid and unkept');
reset role;
update settings set value = '"Pay"' where key = 'hr_time_overtime_as';

-- ===== 3. A shift that crosses the end of the workweek =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select correct_punch(:'NIT', ((:'w2'::date - 1) + time '22:00') at time zone 'America/Chicago', 'In', 'Paper sheet');   -- Saturday night
select correct_punch(:'NIT', (:'w2'::date + time '06:00') at time zone 'America/Chicago', 'Out', 'Paper sheet');         -- to Sunday morning
select t_ok((select jsonb_array_length(exceptions) = 0 and regular_hours = 2 from timesheets where person = :'NIT' and week_start = :'w1'),
  'Saturday 10 PM to Sunday 6 AM: 2 hours belong to the week that ends at midnight, with nothing missing');
select t_ok((select jsonb_array_length(exceptions) = 0 and regular_hours = 6 from timesheets where person = :'NIT' and week_start = :'w2'),
  'and 6 hours to the week that starts there');
select t_ok((select count(*) = 2 from time_punches where person = :'NIT' and voided_at is null), 'The two punches stay as they were made');
select approve_timesheet(id) from timesheets where person = :'NIT' and week_start in (:'w1', :'w2');
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('HOURLY', :'now_wk'::date);
select t_ok((select sum(amount) from pay_run_lines where run = :'run' and person = :'NIT' and kind = 'earning') = 160, 'and payroll pays all 8 hours');

-- ===== 4. Paid leave reaches an hourly person's check, and an unpaid day is not lost twice =====
select set_config('request.jwt.claim.sub', :'PRIN', false);
select pg_temp.day(:'LEA', :'w1'::date + d, '08:00', '16:00') from generate_series(1, 3) d;
reset role;
insert into leave_ledger (person, leave_type, school_year, entry_date, days, kind) values (:'LEA', 'LSL', _hr_school_year(_hr_person_calendar(:'LEA', :'w1'), :'w1'), :'w1'::date - 30, 1, 'Grant');
set role authenticated;
select set_config('request.jwt.claim.sub', :'LEA', false);
select request_absence(:'LEA', 'LSL', :'w1'::date + 4, :'w1'::date + 5) ->> 'id' as ab \gset
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(((approve_absence(:'ab')) ->> 'unpaid_days')::numeric = 1, 'Two days off with one day of leave: one is paid from leave and one is unpaid');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select approve_timesheet(id) from timesheets where person = :'LEA' and week_start = :'w1';
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('HOURLY', :'now_wk'::date);
select t_ok((select sum(amount) from pay_run_lines where run = :'run' and person = :'LEA' and kind = 'earning') = 640,
  'Three days worked and one day of paid leave are 32 hours at $20; the unpaid day is simply not paid');
