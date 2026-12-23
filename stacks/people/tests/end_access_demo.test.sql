-- People leaving in the demo district (supabase/seed/demo_leaving.sql, 0350): Human Resources finds each case, a visitor
-- can end someone's access and see it happen, and loading the seed twice adds nothing.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_leaving.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
create temp table n1 as select (select count(*) from staff_departures) d, (select count(*) from people) p, (select count(*) from events) e, (select count(*) from class_staff) c;
\i supabase/seed/demo_leaving.sql
select t_ok((select (n1.*)::text from n1) = (select (x.*)::text from (select (select count(*) from staff_departures) d, (select count(*) from people) p, (select count(*) from events) e, (select count(*) from class_staff) c) x),
  'Loading it again adds nothing');
select t_ok(not exists (select 1 from staff_departures d join demo_personas p on p.person = d.person), 'No demo login is leaving');
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fc', true), ('d0000000-0000-0000-0000-0000000000fb', false) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fc", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fc', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.lena() returns void language sql as $$ select set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fb", "role": "authenticated"}', false) $$;
\set LENA 'd1000000-0000-0000-0000-000000000005'

select pg_temp.as_('hr_director');
select people_leaving() as pl \gset
select t_ok((select string_agg(x ->> 'name', ', ') from jsonb_array_elements(:'pl'::jsonb -> 'leaving') x) = 'Luis Romero, Marcus Webb', 'Two people are working out their notice');
select t_ok((:'pl'::jsonb #>> '{leaving,1,flags,0}') = 'Leads Lakeview Middle. Name someone else.' and (:'pl'::jsonb #>> '{leaving,0,flags,0}') is null, 'and the campus with nobody named to lead it is flagged');
select t_ok((select string_agg(x ->> 'name', ', ') from jsonb_array_elements(:'pl'::jsonb -> 'left') x) = 'Nina Calder, Dale Pruitt, Iris Fontaine', 'Three people left');
select t_ok(exists (select 1 from jsonb_array_elements(hr_app_positions() -> 'people') x where x ->> 'name' = 'Iris Fontaine (left)' and (x ->> 'left')::boolean), 'Iris can be picked to be hired again');
select t_ok((hire_employee('e5000000-0000-0000-0000-000000000003', 'T-FHS-303', current_date) ->> 'rehired')::boolean, 'and is hired again on her record');

-- A teacher with a class, signed in, whose access is ended
reset role;
update people set auth_user_id = 'd0000000-0000-0000-0000-0000000000fb' where id = :'LENA';
select set_config('request.jwt.claims', '{}', false);
set role authenticated;
select pg_temp.lena();
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(current_person_id() = :'LENA' and exists (select 1 from class_staff where person = :'LENA'), 'Lena is signed in and sees her class');
reset role;
select pg_temp.as_('hr_director');
select t_ok(t_allowed(end_access_now(:'LENA', 'Termination')), 'Human Resources ends her access');
set role authenticated;
select pg_temp.lena();
select t_ok(current_person_id() is null and not exists (select 1 from class_staff) and not exists (select 1 from student_guardians), 'Her open session reads no class and no student');
reset role;
select t_ok(not exists (select 1 from class_staff where person = :'LENA' and ends_on is null), 'Her place on the class has an end date');

-- The hourly job, in the demo: nobody else is ended
select t_ok((hr_access_sweep() ->> 'ended')::int = 0, 'The hourly job has nothing to do until the last day');
select t_ok((select count(*) from staff_departures where status = 'Planned') = 2, 'and the two on notice are still here');
