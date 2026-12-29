-- 0815: an employee whose week is not sent hears once, on the first weekday morning after it ends.
-- Run: core/tests/run.sh stacks/people/tests/timesheet_reminder.test.sql
-- fixture: none
\set A 'a0000000-0000-0000-0000-000000000001'
\set AMY '00000000-0000-0000-0000-000000000026'
\set BO '00000000-0000-0000-0000-000000000027'
\set EVE '00000000-0000-0000-0000-000000000028'
select set_config('k12.org', :'A', false);
select _enable_stacks(array['hr'], null);
insert into auth.users (id) values (:'AMY'), (:'BO'), (:'EVE');
insert into people (id, auth_user_id, full_name, title, level, employee_id, email) values (:'AMY', :'AMY', 'Amy Aide', 'Instructional Aide', 1, 'E-26', 'amy@example.org'),
  (:'BO', :'BO', 'Bo Custodian', 'Custodian', 1, 'E-27', 'bo@example.org'), (:'EVE', :'EVE', 'Eve Exempt', 'Teacher', 1, 'E-28', 'eve@example.org');
insert into hr_employees (person, status, flsa, hire_date) values (:'AMY', 'Active', 'Nonexempt', current_date - 400), (:'BO', 'Active', 'Nonexempt', current_date - 400), (:'EVE', 'Active', 'Exempt', current_date - 400);
-- today is the first day of a workweek, so the week before has just ended
update settings set value = to_jsonb(extract(dow from _hr_local_today())::int) where key = 'hr_time_week_start';
select _hr_week_start(_hr_local_today()) - 7 as wk \gset
insert into time_punches (person, punched_at, kind, source) select p, ((:'wk'::date + 1) + t) at time zone _hr_tz(), k, 'Web' from unnest(array[:'AMY', :'BO', :'EVE']::uuid[]) p, (values (time '08:00', 'In'), (time '12:00', 'Out')) v(t, k);
select set_config('request.jwt.claims', jsonb_build_object('sub', :'BO')::text, false) \gset
set role authenticated;
select submit_timesheet(:'wk') as sent \gset
reset role;
select t_ok(t_allowed(:'sent'::jsonb), 'One of them sends their week');
update settings set value = 'false' where key = 'hr_time_notices_on';
select _daily_timesheet_notices() as n \gset
select t_ok(:n = 0, 'Switched off, nobody hears');
update settings set value = 'true' where key = 'hr_time_notices_on';
select _daily_timesheet_notices() as n \gset
select t_ok(:n = 1 and (select count(*) = 1 and bool_and(person = :'AMY' and title = 'Send your hours for the week of ' || to_char(:'wk'::date, 'FMMonth FMDD') and body ~ ('approve them by ' || to_char(:'wk'::date + 9, 'FMMonth FMDD')) and link = '#/campus/my-hr') from notifications where topic = 'people.timesheet_not_sent'),
            'The one who did not hears, with the week and the day it has to be approved; not the one who sent it, nor staff who don''t clock in');
select t_ok((select count(*) from email_outbox where to_email = 'amy@example.org') = 1 and (select body = 'Your hours for last week are not sent yet' from (select _push_words('people.timesheet_not_sent') ->> 'body' as body) w), 'by email too, and a phone shows only that');
select _daily_timesheet_notices() as n \gset
select t_ok(:n = 0, 'The next morning says nothing more');
-- the last day of the week: the approval days of the week before are over
delete from time_alerts; delete from timesheets;
update settings set value = to_jsonb((extract(dow from _hr_local_today())::int + 1) % 7) where key = 'hr_time_week_start';
update time_punches set punched_at = punched_at - interval '7 days';
select _daily_timesheet_notices() as n \gset
select t_ok(:n = 0 and not exists (select 1 from time_alerts where key like 'send:%'), 'A week past its approval days is HR''s already, and is not brought up');
select t_ok(not has_function_privilege('authenticated', '_daily_timesheet_notices()', 'execute'), 'Nobody signed in calls it');
