-- Human Resource Stack, timekeeping: kiosks and PINs, punches, corrections, weekly timesheets, overtime and comp time,
-- who approves, what payroll is told, rounding, privacy, and the weekly reminders. People 20-27 as in hr.test.sql.
\set A 'a0000000-0000-0000-0000-000000000001'
\set CHRO '00000000-0000-0000-0000-000000000020'
\set DIR '00000000-0000-0000-0000-000000000021'
\set SPEC '00000000-0000-0000-0000-000000000022'
\set CLERK '00000000-0000-0000-0000-000000000023'
\set PRIN '00000000-0000-0000-0000-000000000024'
\set TINA '00000000-0000-0000-0000-000000000025'
\set AMY '00000000-0000-0000-0000-000000000026'
\set OTTO '00000000-0000-0000-0000-000000000027'

-- ===== Setup: HR on, staff, a calendar, positions, hires and pay =====
reset role;
select set_config('k12.org', :'A', false);
select _enable_stacks(array['hr'], null);
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || n)::uuid from generate_series(20, 27) n;
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'CHRO', :'CHRO', 'Hope Chief', 'CHRO', 4, 'E-20'), (:'DIR', :'DIR', 'Hal Director', 'HR Director', 3, 'E-21'),
  (:'SPEC', :'SPEC', 'Sid Specialist', 'HR Specialist', 2, 'E-22'), (:'CLERK', :'CLERK', 'Cal Clerk', 'HR Clerk', 2, 'E-23'),
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'E-24'), (:'TINA', :'TINA', 'Tina Teacher', 'Teacher', 1, 'E-25'),
  (:'AMY', :'AMY', 'Amy Aide', 'Instructional Aide', 1, 'E-26'), (:'OTTO', :'OTTO', 'Otto Other', 'Teacher', 1, 'E-27');
update org_units set head_person = :'CHRO' where id = 'chro';
update org_units set head_person = :'DIR' where id = 'human_resources';
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'DIR', 'human_resources', 'Director', :'CHRO'), (:'SPEC', 'human_resources', 'Specialist', :'DIR'), (:'CLERK', 'human_resources', 'Clerk', :'DIR');
select _hr_week_start(_hr_local_today()) - 7 as lw \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'DIR', false);
select save_work_calendar('187SEP', '2026-2027', 'Teachers and aides', '2026-08-10', '2027-05-28', array['2026-09-07']::date[], '2026-09-15');
select save_position('P-1', 'Principal', 'RBE', null, '187SEP');
select save_position('A-1', 'Instructional Aide', 'RBE', null, '187SEP', 1, null, null, null, null, 'P-1');
select save_position('T-1', 'Teacher', 'RBE', null, '187SEP', 1, null, null, null, null, 'P-1');
select save_position('T-2', 'Teacher', 'RBE', null, '187SEP');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select record_background_check(p, '2026-07-01', 'Cleared') from unnest(array[:'PRIN', :'TINA', :'AMY', :'OTTO']::uuid[]) p;
select record_registry_check(p, '2026-07-01', 'Not listed') from unnest(array[:'PRIN', :'TINA', :'AMY', :'OTTO']::uuid[]) p;
select set_config('request.jwt.claim.sub', :'DIR', false);
select hire_employee(:'PRIN', 'P-1', '2026-08-03');
select hire_employee(:'AMY', 'A-1', '2026-08-10', 'Part time', 'Hourly', 'Nonexempt');
select hire_employee(:'TINA', 'T-1', '2026-08-10');
select hire_employee(:'OTTO', 'T-2', '2026-08-10');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select set_config('my.r1', (enter_pay_rate(:'AMY', '187SEP', '2026-08-10', 'Aide pay scale, step 2', null, 18.00)) ->> 'id', false);
select set_config('request.jwt.claim.sub', :'DIR', false);
select approve_pay_rate(current_setting('my.r1')::uuid);

-- ===== A kiosk and PINs =====
select set_config('request.jwt.claim.sub', :'CLERK', false);
select t_ok(not t_allowed(register_time_clock('RBE front office', 'RBE')), 'A clerk can''t register a time clock');
select set_config('request.jwt.claim.sub', :'DIR', false);
select r ->> 'id' as clock, r ->> 'key' as ckey from (select register_time_clock('RBE front office', 'RBE') r) x \gset
select t_ok(length(:'ckey') = 24, 'HR registers a kiosk and gets its key once');
reset role;
select t_ok((select key_hash <> :'ckey' and length(key_hash) = 64 from time_clocks where id = :'clock'), 'The key is stored only as a salted hash');
set role authenticated;
select t_ok(not has_table_privilege('authenticated', 'time_pins', 'select'), 'No one can read PINs');
select set_config('request.jwt.claim.sub', :'AMY', false);
select t_ok(not t_allowed(set_time_pin('1234')), 'A PIN can''t be a run like 1234');
select t_ok(t_allowed(set_time_pin('2580')), 'The aide sets her own PIN');
select t_ok(not t_allowed(set_time_pin('4455', :'TINA')), 'An employee can''t set someone else''s PIN');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(t_allowed(set_time_pin('3141', :'TINA')), 'HR sets a PIN for someone who forgot theirs');

-- ===== Punching at the kiosk (signed in as the front office) =====
select t_ok((kiosk_punch(:'clock', 'wrong-key', 'E-26', '2580')) ->> 'reason' like 'This clock isn''t registered%', 'A kiosk without the right key can''t punch');
select t_ok((kiosk_punch(:'clock', :'ckey', 'E-26', '9999')) ->> 'reason' = 'Employee ID or PIN not recognized.', 'A wrong PIN is refused without saying which part was wrong');
select t_ok((kiosk_punch(:'clock', :'ckey', 'E-99', '2580')) ->> 'reason' = 'Employee ID or PIN not recognized.', 'An unknown employee id gets the same answer');
select t_ok((kiosk_punch(:'clock', :'ckey', 'E-26', '2580')) ->> 'kind' = 'In', 'The aide clocks in with her id and PIN');
select t_ok((kiosk_punch(:'clock', :'ckey', 'E-26', '2580')) ->> 'kind' = 'Out', 'The next punch clocks her out');
select t_ok((kiosk_punch(:'clock', :'ckey', 'E-25', '3141')) ->> 'reason' like 'Exempt staff don''t clock in%', 'Exempt staff don''t clock in');
select kiosk_punch(:'clock', :'ckey', 'E-26', '0000') from generate_series(1, 5);
select t_ok((kiosk_punch(:'clock', :'ckey', 'E-26', '2580')) ->> 'reason' like 'Too many tries%', 'Five wrong PINs lock the PIN for 15 minutes');
reset role;
update time_pins set failed = 0, locked_until = null;
set role authenticated;

-- ===== Clocking in from My HR =====
select set_config('request.jwt.claim.sub', :'AMY', false);
select t_ok((punch()) ->> 'kind' = 'In' and ((my_time()) -> 'week' ->> 'on_clock')::boolean, 'She clocks in from My HR and shows as on the clock');
reset role;
update settings set value = 'false' where key = 'hr_time_web_punch';
set role authenticated;
select t_ok(not t_allowed(punch()), 'When the district turns it off, clocking in is at a kiosk only');
reset role;
update settings set value = 'true' where key = 'hr_time_web_punch';
set role authenticated;

-- ===== Last week: corrections from a paper sheet, by the supervisor =====
select set_config('request.jwt.claim.sub', :'AMY', false);
select t_ok(not t_allowed(correct_punch(:'AMY', ((:'lw'::date + 1) + time '07:30') at time zone 'America/Chicago', 'In', 'Forgot')), 'No one corrects their own time');
select set_config('request.jwt.claim.sub', :'OTTO', false);
select t_ok(not t_allowed(correct_punch(:'AMY', ((:'lw'::date + 1) + time '07:30') at time zone 'America/Chicago', 'In', 'x')), 'A colleague can''t correct her time');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(not t_allowed(correct_punch(:'AMY', ((:'lw'::date + 1) + time '07:30') at time zone 'America/Chicago', 'In', '')), 'A correction needs a reason');
select correct_punch(:'AMY', ((:'lw'::date + d) + time '07:30') at time zone 'America/Chicago', 'In', 'From the paper sign-in sheet') from generate_series(1, 5) d;
select correct_punch(:'AMY', ((:'lw'::date + d) + time '16:30') at time zone 'America/Chicago', 'Out', 'From the paper sign-in sheet') from generate_series(1, 4) d;
select id as ts from timesheets where person = :'AMY' and week_start = :'lw' \gset
select t_ok((select hours = 36 and problems = 1 and exceptions ->> 0 like 'Clock-in on % has no clock-out.' from timesheet_status where id = :'ts'),
  'Four full days add up to 36 hours, and Friday''s missing clock-out is flagged');
select t_ok((approve_timesheet(:'ts')) ->> 'reason' like 'Fix the punches first%', 'A week with a missing punch can''t be approved');
select correct_punch(:'AMY', ((:'lw'::date + 5) + time '16:30') at time zone 'America/Chicago', 'Out', 'From the paper sign-in sheet');
select t_ok((select hours = 45 and regular_hours = 40 and overtime_hours = 5 and problems = 0 from timesheet_status where id = :'ts'),
  'Five 9-hour days are 40 regular hours and 5 overtime (29 U.S.C. 207(a))');

-- ===== The employee signs, the supervisor approves, payroll is told =====
select set_config('request.jwt.claim.sub', :'AMY', false);
select t_ok(t_allowed(submit_timesheet(:'lw')), 'She signs her timesheet');
select t_ok(not t_allowed(approve_timesheet(:'ts')), 'No one approves their own timesheet');
select set_config('request.jwt.claim.sub', :'OTTO', false);
select t_ok(not t_allowed(approve_timesheet(:'ts')), 'A colleague can''t approve it');
select t_ok(not exists (select 1 from time_punches where person = :'AMY') and not exists (select 1 from timesheets where person = :'AMY'),
  'A colleague can''t see her punches or timesheets');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(exists (select 1 from timesheet_status where id = :'ts'), 'Her supervisor sees her timesheet');
select t_ok(t_allowed(approve_timesheet(:'ts')), 'Her supervisor approves it');
reset role;
select t_ok(exists (select 1 from events e join event_inbox i on i.event_id = e.id and i.stack = 'payroll'
  where e.name = 'people.timesheet.approved' and (e.payload ->> 'regular_hours')::numeric = 40 and (e.payload ->> 'overtime_hours')::numeric = 5
    and (e.payload ->> 'regular_rate')::numeric = 18 and (e.payload ->> 'overtime_rate')::numeric = 27),
  'Payroll in the CFO''s stack gets 40 regular and 5 overtime hours at $18 and $27');
set role authenticated;
select set_config('request.jwt.claim.sub', :'AMY', false);
select t_ok(exists (select 1 from jsonb_array_elements_text((timesheet_explainer(:'ts')) -> 'lines') l where l like '%1.5 × $18.00 = $27.00 an hour%'),
  'The explainer shows her how overtime was figured');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(not exists (select 1 from jsonb_array_elements_text((timesheet_explainer(:'ts')) -> 'lines') l where l like '%$%'),
  'Her supervisor sees the hours but not her pay');
select t_ok((correct_punch(:'AMY', ((:'lw'::date + 6) + time '09:00') at time zone 'America/Chicago', 'In', 'x')) ->> 'reason' like 'That week is approved%',
  'An approved week can''t be changed');
select t_ok(not t_allowed(reopen_timesheet(:'ts', 'Wrong hours')), 'A supervisor can''t reopen an approved week');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(reopen_timesheet(:'ts', 'Comp time instead of pay')), 'HR reopens it');

-- ===== Comp time instead of overtime pay =====
reset role;
update settings set value = '"Comp time"' where key = 'hr_time_overtime_as';
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(save_comp_agreement(:'AMY', :'lw'::date - 30, null, null, 'Signed form in the personnel file')), 'Comp time needs an agreement on file before the work, so HR records it');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(((approve_timesheet(:'ts')) ->> 'comp_hours')::numeric = 7.5, 'As comp time, 5 overtime hours are 7.5 hours of comp time (29 U.S.C. 207(o))');
reset role;
update settings set value = '"Pay"' where key = 'hr_time_overtime_as';

-- ===== Rounding to the quarter hour =====
update settings set value = '15' where key = 'hr_time_round_minutes';
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select correct_punch(:'AMY', ((:'lw'::date - 4) + time '07:53') at time zone 'America/Chicago', 'In', 'Sheet');
select correct_punch(:'AMY', ((:'lw'::date - 4) + time '12:07') at time zone 'America/Chicago', 'Out', 'Sheet');
reset role;
select t_ok((_hr_time_calc(:'AMY', :'lw'::date - 7)) ->> 'hours' = '4.00', '7:53 to 12:07, rounded to the quarter hour, is 4 hours (29 CFR 785.48(b))');
update settings set value = '0' where key = 'hr_time_round_minutes';

-- ===== The weekly reminders =====
select hr_time_sweep();
select hr_time_sweep();
select t_ok((select count(*) from tasks t join task_assignments a on a.task_id = t.id
  where t.title like 'Approve 1 timesheet for the week of %' and a.assignee = :'PRIN') = 1,
  'The supervisor gets one reminder for the week''s waiting timesheets, not one per sweep');
select t_ok(exists (select 1 from tasks t join task_assignments a on a.task_id = t.id where t.title like '%still need approval' and a.assignee = :'DIR'),
  'When a week is still waiting after the grace days, HR is told');
select t_ok(position('hr_time_sweep()' in pg_get_functiondef('sweep_all_organizations()'::regprocedure)) > 0, 'The hourly sweep runs the time reminders');

-- ===== Trusted code that sees every district still reads this district's settings =====
insert into organizations (id, name, slug, kind) values ('b0000000-0000-0000-0000-0000000000b7', 'Other ISD', 'other-isd-time', 'district') on conflict do nothing;
insert into settings (org_id, key, value, basis, category, label, value_type, owner) values
  ('b0000000-0000-0000-0000-0000000000b7', 'hr_time_zone', '"America/Denver"', 'Other district', 'Human Resources', 'Time zone', 'text', 'department:human_resources'),
  ('b0000000-0000-0000-0000-0000000000b7', 'hr_time_week_start', '1', 'Other district', 'Human Resources', 'Workweek', 'number', 'department:human_resources')
on conflict do nothing;
select t_ok(_hr_tz() = 'America/Chicago' and _hr_week_start('2026-11-26') = '2026-11-22', 'Settings are read for this district only, even by trusted code');
