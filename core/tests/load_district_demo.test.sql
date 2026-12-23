-- Loading a real district's data (0356): a large file goes in parts, is loaded by the database as the person who sent it,
-- keeps its good rows, and lists the others. Six sheets a district needs on its first day.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_transportation.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fd', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fd", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fd', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.nobody() returns void language sql as $$ select set_config('request.jwt.claims', '', false) $$;
create function pg_temp.who(p text) returns uuid language sql as $$ select person from demo_personas where key = p $$;
-- Sends a whole file the way the screen does
create function pg_temp.send(p_kind text, p_rows jsonb, p_name text default 'file.csv') returns uuid language plpgsql as $$
declare s jsonb := start_load(p_kind, jsonb_array_length(p_rows), p_name); r jsonb;
begin
  if not (s ->> 'allowed')::boolean then raise exception '%', s ->> 'reason'; end if;
  r := add_load_rows((s ->> 'id')::uuid, 1, p_rows);
  if not (r ->> 'complete')::boolean then raise exception 'not complete: %', r; end if;
  return (s ->> 'id')::uuid;
end $$;

-- ===== Sending =====
select pg_temp.nobody();
select t_ok(not t_allowed(start_load('devices', 1)), 'Nobody signed in sends nothing');
select pg_temp.as_('it_director');
select t_ok(start_load('opening_balances', 9000) ->> 'reason' like '%has to balance%', 'A sheet that must balance as a whole is not taken in pieces');
select t_ok(start_load('devices', 6000) ->> 'reason' like 'The demo loads files of up to 5,000%', 'The demo refuses a file that would fill it');
select start_load('devices', 3, 'devices.csv') ->> 'id' as id \gset
select t_ok((add_load_rows(:'id', 1, '[{"asset_tag": "T-1", "name": "One", "location_key": "RBE"}, {"asset_tag": "T-2", "name": "Two", "location_key": "NOWHERE"}]') ->> 'complete')::boolean = false, 'A file waits until all of it has arrived');
select t_ok((add_load_rows(:'id', 1, '[{"asset_tag": "T-1", "name": "One", "location_key": "RBE", "cost": "289.00"}]') ->> 'received')::int = 2, 'and a part sent twice counts once');
select t_ok(not t_allowed(add_load_rows(:'id', 3, '[{"asset_tag": "a"}, {"asset_tag": "b"}]')), 'More rows than the file said are refused');
select pg_temp.as_('hr_director');
select t_ok(not t_allowed(add_load_rows(:'id', 3, '[{"asset_tag": "x"}]')) and not t_allowed(load_problems(:'id')) and not t_allowed(stop_load(:'id')), 'Someone else can''t add to it, read it or stop it');
select t_ok(not exists (select 1 from jsonb_array_elements(my_loads()) x where x ->> 'id' = :'id'), 'or see it');
select pg_temp.as_('it_director');
select t_ok((add_load_rows(:'id', 3, '[{"asset_tag": "T-3", "name": "Three", "location_key": "RBE", "colour": "red"}]') ->> 'complete')::boolean, 'The last part completes it');
select t_ok(not exists (select 1 from records where kind = 'device' and key = 'T-1'), 'Nothing has loaded yet');

-- ===== Loading =====
select t_ok(_loading_for() is null, 'Outside a load, nobody is anybody');
select pg_temp.nobody();
select set_config('k12.org', '', false);
call run_loads(20);
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(current_person_id() is null, 'and after it, nobody is signed in');
select t_ok(exists (select 1 from records where kind = 'device' and key = 'T-1' and data ->> 'cost' = '289.00' and created_by = pg_temp.who('it_director')), 'A good row is loaded, as the person who sent the file');
select pg_temp.as_('it_director');
select t_ok((select x ->> 'status' = 'Done' and (x ->> 'loaded')::int = 1 and (x ->> 'problems')::int = 2 from jsonb_array_elements(my_loads()) x where x ->> 'id' = :'id'), 'and two rows with a problem did not stop it');
select t_ok(load_problems(:'id') #>> '{rows,0,data,asset_tag}' = 'T-2' and load_problems(:'id') #>> '{rows,1,message}' = 'Unknown columns: colour', 'Each is listed with its row and its reason');
select t_ok((select count(*) from load_rows where job = :'id') = 2, 'A row that loaded is not kept');
select t_ok(exists (select 1 from notifications n where n.person = pg_temp.who('it_director') and n.topic = 'core.load_finished' and n.title like '%1 rows loaded, 2 with a problem'), 'The sender is told');
select t_ok(exists (select 1 from import_batches where id = :'id' and status = 'Committed' and row_count = 3 and error_count = 2 and results::text not like '%T-2%'), 'and the file is in the import history without its rows');
set role authenticated;
select t_ok(not has_table_privilege('load_rows', 'select') and not has_table_privilege('load_jobs', 'select') and not has_function_privilege('_load_piece(uuid, numeric)', 'execute')
        and not has_function_privilege('load_employee(text, date, text, text, text, text)', 'execute'), 'The waiting rows and the loader are closed to a browser');
reset role;

-- ===== Authority is the sender's =====
select pg_temp.as_('it_helpdesk');
select pg_temp.send('devices', (select jsonb_agg(jsonb_build_object('asset_tag', 'H-' || g, 'name', 'x', 'location_key', 'RBE')) from generate_series(1, 700) g)) as id \gset
select pg_temp.nobody(); call run_loads(20);
select t_ok((select status = 'Stopped' and stopped_why like 'Every row so far had the same problem: Adding devices needs%' and loaded = 0 from load_jobs where id = :'id')
        and not exists (select 1 from records where kind = 'device' and key like 'H-%'), 'Someone who can''t add a device loads none, and the file stops early');
select pg_temp.as_('it_director');
select pg_temp.send('devices', '[{"asset_tag": "Z-1", "name": "x", "location_key": "RBE"}]') as id \gset
update people set active = false where id = pg_temp.who('it_director');
select pg_temp.nobody(); call run_loads(20);
select t_ok((select stopped_why from load_jobs where id = :'id') = 'The person who sent it no longer has access.' and not exists (select 1 from records where key = 'Z-1') and not exists (select 1 from load_rows where job = :'id'), 'A file stops when its sender''s access ends');
update people set active = true where id = pg_temp.who('it_director');
select pg_temp.as_('it_director');
select start_load('devices', 1, 'x', true) as s \gset
select t_ok((:'s'::jsonb ->> 'starts')::timestamptz >= now() - interval '1 minute' and extract(hour from (:'s'::jsonb ->> 'starts')::timestamptz at time zone 'America/Chicago') >= 20, 'Tonight means the hour the district set');
select stop_load((:'s'::jsonb ->> 'id')::uuid) as x \gset
select t_ok(t_allowed(:'x'), 'and a waiting file can be stopped');

-- ===== Employees, pay, contracts =====
select pg_temp.as_('hr_director');
select code as vacant from positions where status = 'Vacant' order by code limit 1 \gset
select count(*) as events from events where name = 'people.employee.hired' \gset
select pg_temp.send('employees', jsonb_build_array(
  jsonb_build_object('employee_id', 'DEMO-0024', 'hire_date', '2019-08-05', 'position_code', :'vacant'),
  jsonb_build_object('employee_id', 'DEMO-0023', 'hire_date', '2099-01-05'),
  jsonb_build_object('employee_id', 'DEMO-0022', 'hire_date', '2020-08-05', 'position_code', :'vacant'),
  jsonb_build_object('employee_id', 'NOPE', 'hire_date', '2020-08-05'))) as id \gset
select pg_temp.nobody(); call run_loads(20);
select t_ok((select loaded = 1 and problems = 3 from load_jobs where id = :'id'), 'Of four employees one is right');
select t_ok((select string_agg(message, ' | ' order by n) from load_rows where job = :'id') like 'This sheet is for people already on staff%| Position % is already held by someone else.%| There is no active person with employee id NOPE%', 'and each other says why');
select t_ok((select status from positions where code = :'vacant') = 'Filled' and (select count(*) from events where name = 'people.employee.hired') = :events, 'The position is filled, and no new hire notices went out');
select pg_temp.as_('hr_specialist');
select pg_temp.send('employees', '[{"employee_id": "DEMO-0025", "hire_date": "2019-08-05"}]') as id \gset
select pg_temp.nobody(); call run_loads(20);
select t_ok((select problems from load_jobs where id = :'id') = 1, 'A specialist, who can''t hire, can''t load employees');

select pg_temp.as_('hr_specialist');
select pg_temp.send('pay_rates', (select jsonb_agg(jsonb_build_object('employee_id', p.employee_id, 'calendar_code', '226JUL', 'effective', '2026-08-10', 'annual_rate', '61000.00', 'basis', '2026-2027 pay scale'))
  from people p where p.id in (pg_temp.who('hr_director'), pg_temp.who('hr_employee'))) || jsonb_build_array(jsonb_build_object('employee_id', 'DEMO-0024', 'calendar_code', '226JUL', 'effective', '2026-08-10', 'annual_rate', '1', 'hourly_rate', '2', 'basis', 'x')), 'rates.csv') as id \gset
select pg_temp.nobody(); call run_loads(20);
select t_ok((select loaded = 2 and problems = 1 from load_jobs where id = :'id') and (select count(*) from pay_rates where file = :'id' and status = 'Pending') = 2, 'Pay rates load, waiting');
select pg_temp.as_('hr_specialist');
select t_ok(not t_allowed(approve_pay_rate_file(:'id')) and (pay_rate_files() #>> '{0,no}') is not null, 'Whoever sent the file can''t approve it');
select pg_temp.as_('hr_director');
select t_ok(pay_rate_files() #>> '{0,filename}' = 'rates.csv' and (pay_rate_files() #>> '{0,waiting}')::int = 2, 'A second person sees the file as one line');
select approve_pay_rate_file(:'id') as a \gset
select t_ok((:'a'::jsonb ->> 'approved')::int = 1 and (:'a'::jsonb ->> 'left')::int = 0 and (:'a'::jsonb ->> 'own')::boolean, 'and approves it, except their own pay');
select t_ok((select count(*) from pay_rates where file = :'id' and status = 'Pending' and person = pg_temp.who('hr_director')) = 1, 'which waits for someone else');
select pg_temp.as_('hr_specialist');
select pg_temp.send('pay_rates', (select jsonb_build_array(jsonb_build_object('employee_id', p.employee_id, 'calendar_code', '226JUL', 'effective', '2026-08-10', 'annual_rate', '61000.00', 'basis', 'again')) from people p where p.id = pg_temp.who('hr_employee'))) as id \gset
select pg_temp.nobody(); call run_loads(20);
select t_ok((select loaded from load_jobs where id = :'id') = 1 and not exists (select 1 from pay_rates where file = :'id'), 'The same rate sent again is not entered twice');

select pg_temp.as_('hr_director');
select pg_temp.send('employment_contracts', '[{"employee_id": "DEMO-0024", "contract_type": "Term", "starts": "2026-08-05", "ends": "2027-05-28"}, {"employee_id": "DEMO-0024", "contract_type": "Term", "starts": "2026-08-05"}]') as id \gset
select pg_temp.nobody(); call run_loads(20);
select t_ok((select loaded = 1 and problems = 1 from load_jobs where id = :'id') and exists (select 1 from employment_contracts c join people p on p.id = c.person where p.employee_id = 'DEMO-0024' and c.ends = '2027-05-28'), 'Contracts load by the rules of their screen');

-- ===== Drivers and riders =====
select key as office from demo_personas where stack = 'transportation' and role_label ~* 'director|manager' order by key limit 1 \gset
select pg_temp.as_(:'office');
select s.local_id as student, r.id as rider from tr_riders r join students s on s.id = r.student join tr_runs u on u.campus = r.campus and u.active where r.enrolled order by s.local_id limit 1 \gset
select u.name as run, st.name as stop from tr_runs u join tr_run_stops x on x.run = u.id join tr_stops st on st.id = x.stop where u.active and u.campus = (select campus from tr_riders where id = :'rider') order by u.name, st.name limit 1 \gset
select pg_temp.send('transportation_riders', jsonb_build_array(jsonb_build_object('student_id', :'student', 'run', :'run', 'stop', :'stop'), jsonb_build_object('student_id', :'student', 'run', :'run', 'stop', 'Nowhere'), jsonb_build_object('student_id', 'NONE', 'run', :'run', 'stop', :'stop'))) as id \gset
select pg_temp.nobody(); call run_loads(20);
select t_ok((select loaded = 1 and problems = 2 from load_jobs where id = :'id') and exists (select 1 from tr_assignments a join tr_runs u on u.id = a.run where a.rider = :'rider' and u.name = :'run' and a.ends_on is null), 'A rider is put on a run and stop');
select pg_temp.as_(:'office');
update people set employee_id = 'DRV-1' where id = (select person from tr_drivers order by created_at, id limit 1);
select 'DRV-1' as driver \gset
select pg_temp.send('transportation_drivers', jsonb_build_array(jsonb_build_object('employee_id', :'driver', 'depot', (select name from tr_depots order by name limit 1), 'note', 'Loaded'), jsonb_build_object('employee_id', 'DEMO-0024'))) as id \gset
select pg_temp.nobody(); call run_loads(20);
select t_ok((select loaded = 1 and problems = 1 from load_jobs where id = :'id') and exists (select 1 from tr_drivers where note = 'Loaded'), 'A driver on file is updated, and someone outside Transportation is refused');

-- ===== The Import screen still works, by the same rules =====
select pg_temp.as_('it_director');
select import_rows('devices', '[{"asset_tag": "S-1", "name": "x", "location_key": "RBE"}, {"asset_tag": "S-2", "name": "x", "location_key": "NO"}]', true) as r \gset
select t_ok(:'r'::jsonb ->> 'status' = 'Rejected' and not exists (select 1 from records where key = 'S-1'), 'A small file still saves only when every row passes');
select import_rows('devices', (select jsonb_agg(jsonb_build_object('asset_tag', c ->> 'example')) from import_kinds, jsonb_array_elements(columns) c where kind = 'devices' and c ->> 'name' = 'none')) as r \gset
select t_ok(import_rows('devices', (select jsonb_agg(jsonb_build_object('asset_tag', g)) from generate_series(1, 5001) g)) ->> 'reason' = 'This file is over 5,000 rows. Send it as a large file.', 'and a bigger one is pointed to the other way');

-- ===== Nothing is kept longer than it should be =====
update load_jobs set finished_at = now() - interval '15 days' where status = 'Done';
select _forget_loads('a0000000-0000-0000-0000-000000000001') as n \gset
select t_ok(:n > 0 and not exists (select 1 from load_rows r join load_jobs j on j.id = r.job where j.status = 'Done'), 'Rows with a problem are erased after the days the district set');
