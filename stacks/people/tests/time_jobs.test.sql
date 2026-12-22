-- Second jobs and extra duty, comp time, badges, a kiosk with no connection, places, shifts, daylight saving, and a
-- file from another clock (0320, 0322). People, places and pay are made up.
-- fixture: shared (accounts INST, T1, SUP)
\set A 'a0000000-0000-0000-0000-000000000001'
\set DIR '00000000-0000-0000-0000-000000000021'
\set SPEC '00000000-0000-0000-0000-000000000022'
\set PRIN '00000000-0000-0000-0000-000000000024'
\set TEA '00000000-0000-0000-0000-000000000025'
\set AMY '00000000-0000-0000-0000-000000000026'
\set COACH '00000000-0000-0000-0000-000000000027'
\set SAL '00000000-0000-0000-0000-000000000028'
reset role;
select set_config('k12.org', :'A', false);
select _enable_stacks(array['hr', 'business_office', 'campus'], null);
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || n)::uuid from generate_series(20, 29) n on conflict do nothing;
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'DIR', :'DIR', 'Hal Director', 'HR Director', 3, 'E-21'), (:'SPEC', :'SPEC', 'Sid Specialist', 'HR Specialist', 2, 'E-22'),
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'E-24'), (:'TEA', :'TEA', 'Tina Teacher', 'Teacher', 1, 'E-25'),
  (:'AMY', :'AMY', 'Amy Aide', 'Aide', 1, 'E-26'), (:'COACH', :'COACH', 'Cole Coach', 'Athletics Coordinator', 2, 'E-27'),
  (:'SAL', :'SAL', 'Sal Secretary', 'Secretary', 1, 'E-28');
update org_units set head_person = :'DIR' where id = 'human_resources';
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'human_resources', 'Director'), (:'SPEC', 'human_resources', 'Specialist');
select _hr_week_start(_hr_local_today()) - 14 as w1, _hr_week_start(_hr_local_today()) - 7 as w2, _hr_local_today() as today \gset
create or replace function pg_temp.at_(d date, t time) returns timestamptz language sql as $$ select (d + t) at time zone 'America/Chicago' $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'DIR', false);
select save_work_calendar('260X', extract(year from :'w1'::date - 60)::int || '-' || extract(year from :'w1'::date - 60)::int + 1, 'Twelve-month staff', :'w1'::date - 60, :'w1'::date + 280, array[]::date[], :'w1'::date - 30);
select save_position('P-1', 'Principal', 'RBE', null, '260X');
select save_position(c, 'Staff', 'RBE', null, '260X', 1, 'INST', null, null, null, 'P-1') from unnest(array['T-1', 'A-1', 'C-1', 'S-1']) c;
select set_config('request.jwt.claim.sub', :'SPEC', false);
select record_background_check(p, :'w1'::date - 90, 'Cleared'), record_registry_check(p, :'w1'::date - 90, 'Not listed') from unnest(array[:'PRIN', :'TEA', :'AMY', :'COACH', :'SAL']::uuid[]) p;
select set_config('request.jwt.claim.sub', :'DIR', false);
select hire_employee(:'PRIN', 'P-1', :'w1'::date - 60);
select hire_employee(:'TEA', 'T-1', :'w1'::date - 60, 'Full time', 'Salaried', 'Exempt');
select hire_employee(:'AMY', 'A-1', :'w1'::date - 60, 'Full time', 'Hourly', 'Nonexempt');
select hire_employee(:'COACH', 'C-1', :'w1'::date - 60, 'Full time', 'Salaried', 'Exempt');
select hire_employee(:'SAL', 'S-1', :'w1'::date - 60, 'Full time', 'Salaried', 'Nonexempt');
select set_config('request.jwt.claim.sub', :'SPEC', false);
create temp table rates as
  select (enter_pay_rate(:'AMY', '260X', :'w1'::date - 60, 'Aide scale', null, 20.00)) ->> 'id' as id
  union all select (enter_pay_rate(:'SAL', '260X', :'w1'::date - 60, 'Office scale', 52000)) ->> 'id'
  union all select (enter_pay_rate(:'TEA', '260X', :'w1'::date - 60, 'Teacher scale', 62400)) ->> 'id';
select set_config('request.jwt.claim.sub', :'DIR', false);
select approve_pay_rate(id::uuid) from rates;

-- ===== Extra duty is asked for before the work and approved by someone else =====
select set_config('request.jwt.claim.sub', :'AMY', false);
select t_ok((request_extra_duty(:'AMY', 'Game gate', :'today', :'today'::date + 30, null, 10, null, 'Hourly', 45)) ->> 'reason' like 'Human Resources sets pay%', 'Only HR enters a rate');
select t_ok((request_extra_duty(:'AMY', 'Game gate', :'today', :'today'::date + 30, null, null, null, 'Flat', null, 200)) ->> 'reason' like 'This person earns overtime%',
  'Someone who earns overtime is never paid a flat amount for extra work');
select t_ok((request_extra_duty(:'AMY', 'Game gate', :'today'::date - 3, :'today'::date, null, 4)) ->> 'reason' like 'Extra duty is approved before%', 'A day that has passed goes through HR');
select t_ok((request_extra_duty(:'TEA', 'Tutoring', :'today', :'today'::date + 5, null, 4)) ->> 'reason' like 'Extra duty is asked for by%', 'No one asks for a colleague');
select t_ok((request_extra_duty(:'AMY', 'Game gate', :'today', :'today'::date + 30, '[{"account": "INST", "percent": 60}]', 10)) ->> 'reason' like 'The percents add up to 60%', 'Accounts add up to 100');
select r ->> 'id' as gate, (r ->> 'estimate')::numeric as est from (select request_extra_duty(:'AMY', 'Game gate', :'today', :'today'::date + 30, null, 10, 'Six home games') r) x \gset
select t_ok(:'est'::numeric = 200, 'Ten hours at her $20 rate is an estimate of $200');
select t_ok((select splits = '[{"account": "INST", "percent": 100}]' from time_jobs where id = :'gate'), 'With no account chosen, her own job''s account is used');
select t_ok((decide_extra_duty(:'gate', true)) ->> 'reason' like 'No one approves their own%', 'She can''t approve her own');
select set_config('request.jwt.claim.sub', :'TEA', false);
select t_ok(not t_allowed(decide_extra_duty(:'gate', true)), 'A colleague can''t approve it');
select t_ok(not exists (select 1 from time_jobs), 'or see it');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok((decide_extra_duty(:'gate', false)) ->> 'reason' like 'Say why%', 'A no needs a reason');
select t_ok(t_allowed(decide_extra_duty(:'gate', true)), 'Her supervisor approves it');
reset role;
select t_ok((select count(*) from notifications n join time_jobs j on j.id = :'gate' and n.person = j.person where n.topic = 'people.extra_duty_decided' and n.title like 'Extra duty approved: %') = 1, 'She is told it was approved');
set role authenticated;
select r ->> 'id' as own from (select request_extra_duty(:'TEA', 'Saturday tutoring', :'today', :'today'::date + 30, '[{"account": "T1", "percent": 100}]', 6) r) x \gset
select t_ok((decide_extra_duty(:'own', true)) ->> 'reason' like 'You asked for this%', 'A supervisor doesn''t approve what they asked for');

-- ===== A flat amount for exempt staff, paid once the work is confirmed =====
select set_config('request.jwt.claim.sub', :'SPEC', false);
select r ->> 'id' as club from (select request_extra_duty(:'TEA', 'Robotics club', :'today'::date - 20, :'today', '[{"account": "INST", "percent": 60}, {"account": "T1", "percent": 40}]', null, 'Fall', 'Flat', null, 500) r) x \gset
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(t_allowed(decide_extra_duty(:'club', true)), 'The supervisor approves the club sponsor''s flat amount');
select set_config('request.jwt.claim.sub', :'TEA', false);
select t_ok((confirm_extra_duty(:'club', :'today')) ->> 'reason' like 'No one confirms their own%', 'The teacher can''t confirm their own work');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(((confirm_extra_duty(:'club', :'today')) ->> 'amount')::numeric = 500, 'The supervisor confirms it was done');
select t_ok(not t_allowed(confirm_extra_duty(:'club', :'today')), 'once');
reset role;
select t_ok((select count(*) = 2 and sum(amount) = 500 and min(amount) = 200 and bool_and(code = 'XDUTY') from pay_items where source = 'extra:' || :'club'),
  'Payroll holds $300 and $200, one for each account');

-- ===== Two jobs at two rates in one week =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'SPEC', false);
select r ->> 'id' as bus from (select request_extra_duty(:'AMY', 'Bus monitor', :'w1', :'today'::date + 60, '[{"account": "T1", "percent": 100}]', 100, null, 'Hourly', 14, null, 'Second job', null, :'COACH') r) x \gset
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(decide_extra_duty(:'bus', true)), 'HR''s director approves a second job the specialist entered');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select correct_punch(:'AMY', pg_temp.at_(:'w1'::date + d, '08:00'), 'In', 'Sheet'), correct_punch(:'AMY', pg_temp.at_(:'w1'::date + d, '16:00'), 'Out', 'Sheet') from generate_series(1, 5) d;
select t_ok(not t_allowed(correct_punch(:'AMY', pg_temp.at_(:'w1'::date + 1, '16:30'), 'In', 'Sheet', :'gate')), 'A punch can''t be put on a job that wasn''t open that day');
select correct_punch(:'AMY', pg_temp.at_(:'w1'::date + d, '16:30'), 'In', 'Sheet', :'bus'), correct_punch(:'AMY', pg_temp.at_(:'w1'::date + d, '18:30'), 'Out', 'Sheet') from generate_series(1, 5) d;
select id as ts from timesheets where person = :'AMY' and week_start = :'w1' \gset
-- 40 h x $20 + 10 h x $14 = $940; / 50 h = $18.80; half of it on 10 overtime hours = $94.00
reset role;
select t_ok((select regular_rate = 18.8 and overtime_hours = 10 from timesheets where id = :'ts'), 'The regular rate is the weighted average of both jobs (29 CFR 778.115)');
set role authenticated;
reset role;
select t_ok((select round(sum((l ->> 'regular_hours')::numeric * (l ->> 'regular_rate')::numeric + (l ->> 'overtime_hours')::numeric * (l ->> 'overtime_rate')::numeric), 2) = 1034
             from timesheets t, jsonb_array_elements(t.lines) l where t.id = :'ts'), '40 hours at $20, 10 at $14 and half of $18.80 on 10 overtime hours come to $1,034');
set role authenticated;
select t_ok(not has_column_privilege('timesheets', 'lines', 'select') and not has_column_privilege('timesheets', 'regular_rate', 'select') and has_column_privilege('timesheets', 'regular_hours', 'select'),
  'A supervisor reads the hours of the week, and never the pay on its lines');
select t_ok((approve_timesheet(:'ts')) ->> 'reason' like 'These hours are confirmed first: 10 hours of Bus monitor, by Cole Coach%', 'The second job''s supervisor confirms its hours first');
select t_ok(not t_allowed(confirm_job_hours(:'ts', :'bus')), 'and no one else does');
select set_config('request.jwt.claim.sub', :'COACH', false);
select t_ok(((confirm_job_hours(:'ts', :'bus')) ->> 'hours')::numeric = 10, 'They confirm the 10 hours');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select correct_punch(:'AMY', pg_temp.at_(:'w1'::date + 6, '08:00'), 'In', 'Sheet', :'bus'), correct_punch(:'AMY', pg_temp.at_(:'w1'::date + 6, '09:00'), 'Out', 'Sheet');
select t_ok((approve_timesheet(:'ts')) ->> 'reason' like 'These hours are confirmed first: 11 hours%', 'When the hours change, they are confirmed again');
select set_config('request.jwt.claim.sub', :'COACH', false);
select confirm_job_hours(:'ts', :'bus');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(t_allowed(approve_timesheet(:'ts')), 'Then the week is approved');
reset role;
select t_ok((select count(distinct account) = 2 from pay_hours where timesheet = :'ts'), 'Payroll gets each job''s hours on its own account');

-- ===== Clocking in to a job, changing jobs, and leaving =====
insert into time_clocks (id, name, key_hash, key_salt, active) values ('00000000-0000-0000-0000-00000000c10c', 'Test kiosk', _hr_hash('s', 'key'), 's', true);
\set CK '00000000-0000-0000-0000-00000000c10c'
set role authenticated;
select set_config('request.jwt.claim.sub', :'SPEC', false);
select make_time_badge(:'AMY') ->> 'code' as badge \gset
select t_ok(length(:'badge') = 14, 'A badge holds a random code, not the employee number');
select t_ok(not t_allowed(make_time_badge(:'TEA')), 'Exempt staff get no badge');
reset role;
select t_ok(not exists (select 1 from time_badges where code_hash like '%' || :'badge' || '%'), 'Only a hash of it is kept');
set role authenticated;
select kiosk_punch(:'CK', 'key', null, null, :'badge') as k \gset
select t_ok((:'k'::jsonb ->> 'choose')::boolean and jsonb_array_length(:'k'::jsonb -> 'jobs') = 2 and not exists (select 1 from time_punches where source = 'Kiosk'),
  'With two other jobs open, the kiosk asks which one and records nothing yet');
select t_ok((kiosk_punch(:'CK', 'key', null, null, :'badge', :'bus')) ->> 'message' like 'Clocked in to Bus monitor%', 'She picks the bus');
reset role; update time_punches set punched_at = punched_at - interval '2 hours' where person = :'AMY' and source = 'Kiosk'; set role authenticated;
select t_ok((kiosk_punch(:'CK', 'key', null, null, :'badge', 'regular', 'Switch')) ->> 'message' like 'Changed to your regular work%', 'She changes to her regular work without clocking out');
select t_ok((select count(*) = 3 from time_punches where person = :'AMY' and source = 'Kiosk'), 'which writes the out and the in together');
reset role; update time_punches set punched_at = punched_at - interval '1 hour' where person = :'AMY' and source = 'Kiosk'; set role authenticated;
select t_ok((kiosk_punch(:'CK', 'key', null, null, :'badge', null, 'Out')) ->> 'kind' = 'Out', 'and she clocks out');
select t_ok((kiosk_punch(:'CK', 'key', null, null, 'NOTABADGE12345')) ->> 'reason' like 'Badge not recognized%', 'A made-up badge is refused');
reset role; update settings set value = 'true' where key = 'hr_time_badge_pin'; set role authenticated;
select t_ok((kiosk_punch(:'CK', 'key', null, null, :'badge')) ->> 'needs_pin' = 'true', 'A district can ask for the PIN with the badge');
reset role; update settings set value = 'false' where key = 'hr_time_badge_pin'; set role authenticated;
select make_time_badge(:'AMY') ->> 'code' as badge2 \gset
select t_ok(not t_allowed(kiosk_punch(:'CK', 'key', null, null, :'badge')), 'A new badge stops the old one');
select t_ok(t_allowed(stop_time_badge(:'AMY')) and not t_allowed(kiosk_punch(:'CK', 'key', null, null, :'badge2')), 'and a lost one can be stopped');

-- ===== A kiosk that lost its connection =====
select set_config('request.jwt.claim.sub', :'SPEC', false);
select set_time_pin('2580', :'AMY');
-- last week, so today's punches don't get in the way; the kiosk's clock is 10 minutes fast
select jsonb_build_array(jsonb_build_object('ref', 'kiosk-0002', 'at', pg_temp.at_(:'w2'::date + 2, '16:10'), 'employee_id', 'E-26', 'pin', '2580', 'kind', 'Out', 'job', 'regular'),
                         jsonb_build_object('ref', 'kiosk-0001', 'at', pg_temp.at_(:'w2'::date + 2, '08:10'), 'employee_id', 'E-26', 'pin', '2580', 'kind', 'In', 'job', 'regular'),
                         jsonb_build_object('ref', 'kiosk-0003', 'at', pg_temp.at_(:'w2'::date + 2, '08:15'), 'employee_id', 'E-26', 'pin', '1111', 'kind', 'In')) as kept \gset
select kiosk_sync(:'CK', 'key', now() + interval '10 minutes', :'kept') as s1 \gset
select t_ok((select count(*) filter (where (x ->> 'taken')::boolean) = 2 from jsonb_array_elements(:'s1'::jsonb -> 'results') x), 'Kept punches are taken, and the wrong PIN is refused without stopping the rest');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok((select regular_hours = 8 from timesheets where person = :'AMY' and week_start = :'w2') and
            exists (select 1 from time_punches where client_ref = 'kiosk-0001' and offline and to_char(punched_at at time zone 'America/Chicago', 'HH24:MI') = '08:00'),
  'The kiosk''s fast clock is corrected: 8:00 to 4:00, 8 hours');
select kiosk_sync(:'CK', 'key', now() + interval '10 minutes', :'kept');
select t_ok((select count(*) = 2 from time_punches where client_ref like 'kiosk-%'), 'Sending them again changes nothing');
select t_ok((kiosk_sync(:'CK', 'key', now(), jsonb_build_array(jsonb_build_object('ref', 'kiosk-0009', 'at', now() - interval '20 days', 'employee_id', 'E-26', 'pin', '2580', 'kind', 'In'))) -> 'results' -> 0 ->> 'reason')
  like 'This punch is more than 14 days old%', 'A punch kept too long goes to HR');

-- ===== Where a phone is =====
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(t_allowed(save_time_place('Riverbend Elementary', null, 29.60, -95.60, 200)), 'HR lists a place');
select t_ok(not t_allowed(save_time_place('Nowhere', null, 95, 10)), 'A point has to be on the map');
reset role; update settings set value = '"Flag"' where key = 'hr_time_places'; update time_punches set punched_at = punched_at - interval '3 hours' where source = 'Kiosk' and not offline; set role authenticated;
select set_config('request.jwt.claim.sub', :'AMY', false);
select t_ok((punch('In', null, 29.6005, -95.6001, 20, null, 'Phone')) ->> 'place' = 'Inside', 'Clocking in at the school is inside');
reset role; update time_punches set punched_at = punched_at - interval '30 minutes' where source = 'Phone'; set role authenticated;
select t_ok((punch('Out', null, 29.70, -95.60, 20, null, 'Phone')) ->> 'message' like '%away from the listed places%', 'Clocking out seven miles away is taken and flagged');
select t_ok(not exists (select 1 from information_schema.columns where table_name = 'time_punches' and column_name in ('lat', 'lng')), 'The map point itself is never kept');
reset role; update settings set value = '"Refuse"' where key = 'hr_time_places'; update time_punches set punched_at = punched_at - interval '30 minutes' where source = 'Phone'; set role authenticated;
select t_ok((punch('In', null, 29.70, -95.60, 20, null, 'Phone')) ->> 'reason' like '%All time worked is paid.', 'A district can refuse it, and the person is told to have the time added');
reset role; update settings set value = '"Off"' where key = 'hr_time_places'; update settings set value = 'true' where key = 'hr_time_face_id'; set role authenticated;
select t_ok((punch('In', null, null, null, null, null, 'Phone')) ->> 'face_id' = 'true', 'A district can ask for Face ID on a phone');
select t_ok(t_allowed(punch('In', null, null, null, null, true, 'Phone')), 'and takes the punch once the phone says it matched');
reset role; update settings set value = 'false' where key = 'hr_time_face_id'; set role authenticated;

-- ===== Shifts say what to look at and never change pay =====
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(t_allowed(save_work_shift(array[1, 2, 3], '07:30', '16:00', :'w2', :'AMY')), 'HR gives her a shift, Monday to Wednesday');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select correct_punch(:'AMY', pg_temp.at_(:'w2'::date + 4, '09:00'), 'In', 'Sheet'), correct_punch(:'AMY', pg_temp.at_(:'w2'::date + 4, '10:00'), 'Out', 'Sheet');
select t_ok((select array_agg(x ->> 'kind' order by x ->> 'day', x ->> 'kind') from timesheets, jsonb_array_elements(flags) x where person = :'AMY' and week_start = :'w2')
  = array['Missed', 'Late', 'Missed', 'Unscheduled'], 'Monday and Wednesday were missed, Tuesday started late, Thursday had no shift');
select t_ok((select regular_hours = 9 from timesheets where person = :'AMY' and week_start = :'w2'), 'and the hours are still the hours worked');

-- ===== The hour that daylight saving time takes and gives =====
reset role;
insert into time_punches (person, punched_at, kind, source) values
  (:'SAL', pg_temp.at_('2026-03-07', '22:00'), 'In', 'Correction'), (:'SAL', pg_temp.at_('2026-03-08', '06:00'), 'Out', 'Correction'),
  (:'SAL', pg_temp.at_('2026-10-31', '22:00'), 'In', 'Correction'), (:'SAL', pg_temp.at_('2026-11-01', '06:00'), 'Out', 'Correction');
select t_ok((_hr_time_calc(:'SAL', '2026-03-01') ->> 'hours')::numeric + (_hr_time_calc(:'SAL', '2026-03-08') ->> 'hours')::numeric = 7, '10 PM to 6 AM on the night the clocks go forward is 7 hours');
select t_ok((_hr_time_calc(:'SAL', '2026-10-25') ->> 'hours')::numeric + (_hr_time_calc(:'SAL', '2026-11-01') ->> 'hours')::numeric = 9, 'and 9 hours on the night they go back');

-- ===== A salaried person who earns overtime =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select correct_punch(:'SAL', pg_temp.at_(:'w1'::date + d, '08:00'), 'In', 'Sheet'), correct_punch(:'SAL', pg_temp.at_(:'w1'::date + d, '17:00'), 'Out', 'Sheet') from generate_series(1, 5) d;
reset role;
select t_ok((select sum((l ->> 'regular_hours')::numeric) = 0 and sum((l ->> 'overtime_hours')::numeric) = 5 and bool_and((l ->> 'beyond_salary')::boolean)
             from timesheets t, jsonb_array_elements(t.lines) l where t.person = :'SAL' and t.week_start = :'w1'), 'Her salary covers 40 hours, and the 5 beyond it are listed to be paid');
set role authenticated;

-- ===== Comp time =====
reset role; update settings set value = '"Comp time"' where key = 'hr_time_overtime_as'; set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(not t_allowed(save_comp_agreement(:'SAL', :'w1'::date - 7)), 'A supervisor doesn''t record the agreement');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(not t_allowed(save_comp_agreement(:'SAL', :'w1'::date - 7, 300)), 'More than 240 hours is only for the jobs the law names');
select t_ok(t_allowed(save_comp_agreement(:'SAL', :'w1'::date - 7, 6)), 'HR records it, with this person''s own limit of 6 hours');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok((select (r ->> 'comp_hours')::numeric = 6 and (r ->> 'overtime_paid')::numeric = 1 from (select approve_timesheet(id) r from timesheets where person = :'SAL' and week_start = :'w1') x),
  '5 overtime hours are 7.5 of comp time: 6 fit under the limit and 1 hour is paid as overtime');
select set_config('request.jwt.claim.sub', :'SAL', false);
select t_ok(leave_balance(:'SAL', 'COMP') = 0.75, 'It shows as three quarters of an 8-hour day off');
select request_absence(:'SAL', 'COMP', :'today'::date + 7 + (8 - extract(isodow from :'today'::date)::int) % 7, :'today'::date + 7 + (8 - extract(isodow from :'today'::date)::int) % 7) ->> 'id' as ab \gset
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(approve_absence(:'ab')), 'She takes a day of comp time');
select t_ok((select sum(hours) between -0.05 and 0.05 from comp_ledger where person = :'SAL'), 'which uses all of it');
select withdraw_absence(:'ab', 'Plans changed');
reset role;
select t_ok(coalesce((select sum(hours) = 6 from comp_ledger where person = :'SAL'), false), 'and gives it back when the leave is cancelled');
set role authenticated;
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(not t_allowed(correct_comp_time(:'SAL', -10, 'Entered wrong')), 'A correction can''t go below zero');
select r ->> 'id' as po from (select cash_out_comp(:'SAL', 6) r) x \gset
select t_ok(not t_allowed(decide_comp_payout(:'po', true)), 'Whoever asked for a payout doesn''t approve it');
select set_config('request.jwt.claim.sub', :'DIR', false);
select round(6 * round(daily_rate / hours_per_day, 2), 2) as six from pay_rates where person = :'SAL' \gset
select t_ok(abs(((decide_comp_payout(:'po', true)) ->> 'amount')::numeric - :six) <= 0.02, 'Six hours are paid at her regular rate');
reset role;
select t_ok((select abs(amount - :six) <= 0.02 and code = 'COMP' from pay_items where source = 'comp:' || :'po'), 'and payroll has it to pay');
update settings set value = '"Pay"' where key = 'hr_time_overtime_as';

-- ===== A file from another clock =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(t_allowed(import_time_punch('E-28', :'w2'::date + 1, '08:00', 'in', null, 'Front office clock')) and t_allowed(import_time_punch('E-28', :'w2'::date + 1, '12:00', 'Out')), 'HR loads punches from a file');
select t_ok((import_time_punch('E-28', :'w2'::date + 1, '08:00', 'in')) ->> 'already' = 'true', 'The same row twice counts once');
select t_ok(not t_allowed(import_time_punch('E-28', :'w1'::date + 1, '07:00', 'In')), 'An approved week isn''t changed by a file');
select t_ok(not t_allowed(import_time_punch('E-25', :'w2'::date + 1, '08:00', 'In')), 'Nor are exempt staff clocked in by one');
select t_ok((select (r ->> 'loaded')::int = 1 or r::text like '%E-28%' from (select import_rows('time_punches', jsonb_build_array(jsonb_build_object('employee_id', 'E-28', 'date', (:'w2'::date + 2)::text, 'time', '08:00', 'in_or_out', 'In', 'job', '', 'clock', 'Front office')), false) r) x), 'Bulk import takes the same rows');
