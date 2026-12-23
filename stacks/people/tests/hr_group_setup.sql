-- Shared by the tests of 0570 to 0575: Human Resource on, a chief, a director, a manager, a specialist and a clerk, a principal with two
-- teachers, a custodian, two years of calendars, and this year's pay. Signed in as the specialist when it ends.
\set A 'a0000000-0000-0000-0000-000000000001'
\set CHRO '00000000-0000-0000-0000-000000000020'
\set DIR '00000000-0000-0000-0000-000000000021'
\set SPEC '00000000-0000-0000-0000-000000000022'
\set CLERK '00000000-0000-0000-0000-000000000023'
\set PRIN '00000000-0000-0000-0000-000000000024'
\set TINA '00000000-0000-0000-0000-000000000025'
\set NED '00000000-0000-0000-0000-000000000026'
\set OTTO '00000000-0000-0000-0000-000000000027'
\set MONA '00000000-0000-0000-0000-000000000028'
reset role;
select set_config('k12.org', :'A', false);
select _enable_stacks(array['hr', 'campus', 'business_office'], null);
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || n)::uuid from generate_series(20, 28) n;
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'CHRO', :'CHRO', 'Hope Chief', 'CHRO', 4, 'E-20'), (:'DIR', :'DIR', 'Hal Director', 'HR Director', 3, 'E-21'),
  (:'SPEC', :'SPEC', 'Sid Specialist', 'HR Specialist', 2, 'E-22'), (:'CLERK', :'CLERK', 'Cal Clerk', 'HR Clerk', 2, 'E-23'),
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'E-24'), (:'TINA', :'TINA', 'Tina Teacher', 'Teacher', 1, 'E-25'),
  (:'NED', :'NED', 'Ned Newhire', 'Teacher', 1, 'E-26'), (:'OTTO', :'OTTO', 'Otto Other', 'Custodian', 1, 'E-27'), (:'MONA', :'MONA', 'Mona Manager', 'HR Manager', 3, 'E-28');
update org_units set head_person = :'CHRO' where id = 'chro';
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'DIR', 'human_resources', 'Director', :'CHRO'), (:'MONA', 'human_resources', 'Manager', :'DIR'), (:'SPEC', 'human_resources', 'Specialist', :'DIR'), (:'CLERK', 'human_resources', 'Clerk', :'DIR');
-- The new tables are read only through their functions, so the tests look at them with this
create function look(p text) returns text language plpgsql security definer set search_path = public as $$ declare r text; begin execute 'select (' || p || ')::text' into r; return r; end $$;
grant execute on function look(text) to authenticated;
set role authenticated;
create or replace function pg_temp.as_(p uuid) returns void language sql as $$ select set_config('request.jwt.claim.sub', p::text, false) $$;
select pg_temp.as_(:'DIR');
select save_work_calendar('187SEP', '2026-2027', 'Teachers', '2026-08-10', '2027-05-28', array['2026-09-07', '2026-11-23', '2026-11-24', '2026-11-25', '2026-11-26', '2026-11-27', '2027-01-01', '2027-01-18']::date[], '2026-09-15');
select save_work_calendar('187SEP', '2027-2028', 'Teachers', '2027-08-09', '2028-05-26', array['2027-09-06', '2027-11-22', '2027-11-23', '2027-11-24', '2027-11-25', '2027-11-26']::date[], '2027-09-15');
select save_position('P-1', 'Principal', 'RBE', null, '187SEP');
select save_position('T-1', 'Teacher', 'RBE', null, '187SEP', 1, null, null, 'Teacher scale', null, 'P-1');
select save_position('T-3', 'Teacher', 'RBE', null, '187SEP', 1, null, null, 'Teacher scale', null, 'P-1');
select save_position('X-1', 'Custodian', 'RBE', null, '187SEP', 1, null, null, 'Auxiliary 2');
select pg_temp.as_(:'SPEC');
select record_background_check(p, '2026-07-01', 'Cleared') from unnest(array[:'PRIN', :'TINA', :'OTTO', :'NED']::uuid[]) p;
select record_registry_check(p, '2026-07-01', 'Not listed') from unnest(array[:'PRIN', :'TINA', :'OTTO', :'NED']::uuid[]) p;
select pg_temp.as_(:'DIR');
select hire_employee(:'PRIN', 'P-1', '2026-08-03');
select hire_employee(:'TINA', 'T-1', '2026-08-10');
select hire_employee(:'OTTO', 'X-1', '2026-08-10');
select hire_employee(:'NED', 'T-3', '2026-08-10');
select pg_temp.as_(:'SPEC');
select set_config('my.r1', (enter_pay_rate(:'TINA', '187SEP', '2026-08-10', 'Teacher pay scale', 61000)) ->> 'id', false);
select set_config('my.r3', (enter_pay_rate(:'NED', '187SEP', '2026-08-10', 'Teacher pay scale', 64200)) ->> 'id', false);
select pg_temp.as_(:'DIR');
select approve_pay_rate(current_setting('my.r1')::uuid), approve_pay_rate(current_setting('my.r3')::uuid);
select pg_temp.as_(:'SPEC');
