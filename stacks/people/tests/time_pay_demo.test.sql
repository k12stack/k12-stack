-- The demo district's time and pay data (supabase/seed/demo_time_pay.sql): each demo login finds its part, and loading
-- the seed twice adds nothing.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_business_screens.sql
\i supabase/seed/demo_time_pay.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
create temp table n1 as select (select count(*) from time_jobs) j, (select count(*) from pay_splits) s, (select count(*) from grant_time_records) g, (select count(*) from work_shifts) w, (select count(*) from comp_ledger) c, (select count(*) from sub_days) d, (select count(*) from events) e;
\i supabase/seed/demo_time_pay.sql
select t_ok((select (n1.*)::text from n1) = (select (x.*)::text from (select (select count(*) from time_jobs) j, (select count(*) from pay_splits) s, (select count(*) from grant_time_records) g, (select count(*) from work_shifts) w, (select count(*) from comp_ledger) c, (select count(*) from sub_days) d, (select count(*) from events) e) x),
  'Loading it again adds nothing');
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fd', true) on conflict do nothing;
select set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fd", "role": "authenticated", "is_anonymous": true}', false);
create function pg_temp.as_(p text) returns void language sql as $$ insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fd', p) on conflict (auth_user_id) do update set persona = excluded.persona $$;
-- After a school break the aide has no work last week. One day of it gives the principal that week, whatever day this runs.
insert into time_punches (person, punched_at, kind, source, entered_by)
select a, (wk - 5 + v.at) at time zone _hr_tz(), v.kind, 'Web', a
  from (select 'd0000000-0000-0000-0000-000000000013'::uuid a, _hr_week_start(_hr_local_today()) wk) x, (values (time '07:30', 'In'), (time '15:30', 'Out')) v(at, kind)
 where not exists (select 1 from timesheets where person = a and week_start = wk - 7);
select _hr_timesheet_sync('d0000000-0000-0000-0000-000000000013', _hr_week_start(_hr_local_today()) - 7);
select pg_temp.as_('campus_principal');
select team_time_app() as tm \gset
select t_ok((:'tm'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'tm'::jsonb -> 'weeks') >= 2, 'The principal finds last week''s timesheets on My team');
select t_ok((select count(*) filter (where (x ->> 'can_decide')::boolean) = 1 and count(*) filter (where (x ->> 'can_confirm')::boolean) = 1 from jsonb_array_elements(:'tm'::jsonb -> 'extra_duty') x), 'extra duty to decide, and finished work to confirm');
select t_ok(jsonb_array_length(:'tm'::jsonb -> 'grant_records') = 1 and jsonb_array_length(sub_days_app() -> 'confirmed') + jsonb_array_length(sub_days_app() -> 'waiting') > 0, 'a time record to confirm, and substitutes'' days');
select t_ok((select count(distinct x ->> 'source') = 4 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' in ('people.timesheets', 'people.extra_duty', 'people.grant_time_confirm', 'employee.sub_days')) and jsonb_array_length(my_work() -> 'unavailable') = 0,
  'and all four in the work list');
select pg_temp.as_('campus_teacher');
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'people.grant_time_sign'), 'The teacher has a time record to sign');
select pg_temp.as_('hr_hourly');
select t_ok(jsonb_array_length(my_time() -> 'jobs') = 1 and jsonb_array_length(my_time() -> 'extra_duty') = 2, 'The aide can clock in to Saturday tutoring');
select pg_temp.as_('hr_director');
select t_ok((select count(*) = 1 and min((x ->> 'balance')::numeric) = 12 from jsonb_array_elements(hr_jobs_app() -> 'comp') x) and jsonb_array_length(hr_jobs_app() -> 'shifts') = 3 and jsonb_array_length(hr_jobs_app() -> 'badges') = 1, 'HR sees comp time, shifts and a badge');
select t_ok((select count(*) = 1 from time_places) and not exists (select 1 from settings where org_id = current_org() and key = 'hr_time_places' and value <> '"Off"'), 'Places are listed, and the demo doesn''t check them until HR turns it on');
