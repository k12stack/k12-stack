-- fixture: none
-- Transportation Stack, phase 5 (0242): the routing worker. A district may run a small program beside its own road
-- data. It enrolls with a one-time code, reads routing jobs and answers them. A job holds points and counts: no
-- rider, no name of a stop, a campus or a person, and no id from the database. An answer is checked before it is
-- kept, and it changes nothing until a person applies it to a draft that still matches what was asked.
-- Run: core/tests/run.sh stacks/transportation/tests/routing.test.sql
\i stacks/student/tests/sis_fixture.sql
\set DIRT '00000000-0000-0000-0000-0000000000d1'
\set ROU  '00000000-0000-0000-0000-0000000000d2'
\set DRV  '00000000-0000-0000-0000-0000000000d3'
\set WRK  '9b000000-0000-0000-0000-000000000001'
\set WRK2 '9b000000-0000-0000-0000-000000000002'
insert into auth.users (id) values (:'DIRT'), (:'ROU'), (:'DRV');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'DIRT', :'DIRT', 'Dana Rhodes', 'Director of Transportation', 3), (:'ROU', :'ROU', 'Rui Ortega', 'Routing Specialist', 2),
  (:'DRV', :'DRV', 'Dev Barton', 'Bus Driver', 1);
insert into org_units (id, name, kind, reports_to, head_person) values ('transportation', 'Transportation', 'department', 'coo', :'DIRT');
insert into department_stacks values ('transportation', 'transportation');
insert into role_assignments (person_id, department_id, role) values (:'DIRT', 'transportation', 'Director'), (:'ROU', 'transportation', 'Specialist'), (:'DRV', 'transportation', 'Clerk');
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null;
insert into sis_share_settings (key, enabled) values ('transportation.riders', true);
\set as 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'
select current_setting('k12.org') as org \gset

select t_ok(not exists (select 1 from unnest(array['tr_workers', 'tr_worker_enrollments', 'tr_routing_jobs']) t where has_table_privilege('authenticated', t, 'select')),
            'A screen never reads a worker, a setup code or a routing job: everything comes through a server function');
select t_ok(not has_function_privilege('authenticated', 'tr_worker_jobs(uuid, uuid, text, text)', 'execute') and not has_function_privilege('authenticated', 'tr_worker_answer(uuid, uuid, uuid, jsonb)', 'execute')
            and not has_function_privilege('anon', 'tr_worker_jobs(uuid, uuid, text, text)', 'execute') and not has_function_privilege('anon', 'tr_worker_answer(uuid, uuid, uuid, jsonb)', 'execute')
            and has_function_privilege('service_role', 'tr_worker_jobs(uuid, uuid, text, text)', 'execute') and has_function_privilege('service_role', 'tr_worker_answer(uuid, uuid, uuid, jsonb)', 'execute'),
            'Only the worker''s own door calls the two worker functions: no signed-in person and no visitor');
select t_ok((select count(*) from settings where key = 'transportation_stop_minutes' and category = 'Transportation' and owner = 'department:transportation' and value_type = 'number') = 1,
            'The minutes a bus spends at a stop are a district setting');
select t_ok((select count(*) from authority_rules where action = 'transportation.worker.manage' and role_min = 'Manager') = 1, 'Adding or removing a routing worker is for a Manager and above');

-- ------------------------------------------------------------------ what is in force: two runs for Riverbend, one for Oak
set role authenticated;
\set WHO :DIRT
:as
select tr_save_driver(null, :'DRV') ->> 'id' as drv \gset
\set WHO :ROU
:as
select tr_save_depot(null, 'North yard', '100 Depot Rd', 29.60, -95.60) ->> 'id' as dep \gset
select tr_save_vehicle(null, jsonb_build_object('number', '14', 'kind', 'School bus', 'capacity', 40, 'depot', :'dep')) ->> 'id' as bus14 \gset
select tr_save_vehicle(null, jsonb_build_object('number', '15', 'kind', 'School bus', 'capacity', 20, 'depot', :'dep')) ->> 'id' as bus15 \gset
select tr_save_tier(null, 'Tier 1', '07:30', '14:50', array[:'RBE', :'OAK']::uuid[]) ->> 'id' as tier \gset
select tr_save_stop(null, 'Elm and 3rd', null, 29.61, -95.61) ->> 'id' as s1 \gset
select tr_save_stop(null, 'Oak Park gate', null, 29.62, -95.62) ->> 'id' as s2 \gset
select tr_save_stop(null, 'Mill Lane', null, 29.63, -95.63) ->> 'id' as s3 \gset
select tr_save_stop(null, 'Birch Court', null, 29.64, -95.60) ->> 'id' as s4 \gset
select tr_save_stop(null, 'Cedar Way', null, 29.70, -95.70) ->> 'id' as s5 \gset
select tr_save_route(null, 'Route 14', :'bus14', :'drv', :'dep') ->> 'id' as r14 \gset
select tr_save_route(null, 'Route 15', :'bus15', null, :'dep') ->> 'id' as r15 \gset
select tr_save_run(null, :'r14', 'Riverbend morning A', 'To school', :'tier', :'RBE') ->> 'id' as run_a \gset
select tr_save_run(null, :'r15', 'Riverbend morning B', 'To school', :'tier', :'RBE') ->> 'id' as run_b \gset
select tr_save_run(null, :'r14', 'Oak morning', 'To school', :'tier', :'OAK') ->> 'id' as run_o \gset
select t_allowed(tr_set_run_stops(:'run_a', jsonb_build_array(jsonb_build_object('stop', :'s1', 'at', '07:05'), jsonb_build_object('stop', :'s2', 'at', '07:12')))) as st1 \gset
select t_allowed(tr_set_run_stops(:'run_b', jsonb_build_array(jsonb_build_object('stop', :'s3', 'at', '07:00'), jsonb_build_object('stop', :'s4', 'at', '07:10')))) as st2 \gset
select t_allowed(tr_set_run_stops(:'run_o', jsonb_build_array(jsonb_build_object('stop', :'s5', 'at', '06:40')))) as st3 \gset
select t_allowed(tr_set_campus_point(:'RBE', 29.60, -95.60, 'The flagpole at the front door')) as cp \gset
select (tr_sync_riders() ->> 'added')::int as n1 \gset
reset role;
select id as r_ava from tr_riders where student = :'AVA' \gset
select id as r_cal from tr_riders where student = :'CAL' \gset
select id as r_ben from tr_riders where student = :'BEN' \gset
set role authenticated;
select t_allowed(tr_assign_rider(:'r_ava', :'run_a', :'s2')) as a1 \gset
select t_allowed(tr_assign_rider(:'r_cal', :'run_b', :'s3')) as a2 \gset
select t_allowed(tr_assign_rider(:'r_ben', :'run_o', :'s5')) as a3 \gset
select tr_create_scenario('Road plan') ->> 'id' as scn \gset
select tr_scenario(:'scn') as d \gset
select x ->> 'id' as sa from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'name' = 'Riverbend morning A' \gset
select x ->> 'id' as sb from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'name' = 'Riverbend morning B' \gset
select t_ok(:'st1'::boolean and :'st2'::boolean and :'st3'::boolean and :'cp'::boolean and :'a1'::boolean and :'a2'::boolean and :'a3'::boolean and :'sa' is not null and :'sb' is not null,
            'Set up: three runs in force with a rider on each, and a draft scenario copied from them');

-- ------------------------------------------------------------------ adding a worker
select t_ok(not t_allowed(tr_create_worker_enrollment('District server')), 'A Specialist does not add a routing worker');
select tr_request_routing(:'scn', :'RBE', 'To school') as q0 \gset
select t_ok(not t_allowed(:'q0'::jsonb) and :'q0'::jsonb ->> 'reason' ilike '%no routing worker%' and :'q0'::jsonb ->> 'reason' ilike '%built-in planner%',
            'With no routing worker, road routing is refused in plain words that point to the built-in planner');
\set WHO :DIRT
:as
select t_ok(not t_allowed(tr_create_worker_enrollment('  ')), 'A routing worker needs a name');
select tr_create_worker_enrollment('District server') as en \gset
select :'en'::jsonb ->> 'code' as code \gset
select t_ok(t_allowed(:'en'::jsonb) and :'code' ~ '^[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}$' and (:'en'::jsonb ->> 'expires_at')::timestamptz between now() + interval '50 minutes' and now() + interval '70 minutes',
            'A Manager or above gets a setup code that is shown once and lasts an hour');
select tr_routing() as rt \gset
select t_ok((:'rt'::jsonb ->> 'codes_waiting')::int = 1 and jsonb_array_length(:'rt'::jsonb -> 'workers') = 0 and :'rt'::text not like '%' || :'code' || '%',
            'The screen counts the codes that wait and never shows one again');
reset role;
select t_ok((select code_hash = encode(extensions.digest(:'code', 'sha256'), 'hex') and used_at is null from tr_worker_enrollments), 'Only the code''s hash is stored');
-- the worker's door (the edge function) enrolls the worker with the code; here the test stands in for it
insert into tr_workers (id, name, secret_hash, enrolled_at, last_seen, created_by) values (:'WRK', 'District server', repeat('a', 64), now(), now() - interval '2 hours', :'DIRT');
update tr_worker_enrollments set used_at = now(), worker = :'WRK';
set role authenticated;

\set WHO :DRV
:as
select t_ok(tr_routing() is null and tr_routing(:'scn') is null and not t_allowed(tr_request_routing(:'scn', :'RBE', 'To school')), 'A driver neither opens road routing nor asks for it');
\set WHO :TCH
:as
select t_ok(tr_routing() is null and not t_allowed(tr_request_routing(:'scn', :'RBE', 'To school')), 'A teacher neither opens road routing nor asks for it');
\set WHO :ROU
:as
select tr_routing(:'scn') as rt \gset
select t_ok(t_allowed(:'rt'::jsonb) and (:'rt'::jsonb ->> 'can_ask')::boolean and not (:'rt'::jsonb ->> 'can_manage')::boolean and jsonb_array_length(:'rt'::jsonb -> 'workers') = 1
            and :'rt'::jsonb #>> '{workers,0,name}' = 'District server' and not (:'rt'::jsonb #>> '{workers,0,connected}')::boolean and (:'rt'::jsonb ->> 'codes_waiting')::int = 0
            and jsonb_array_length(:'rt'::jsonb -> 'jobs') = 0 and :'rt'::text !~ 'secret|hash|aaaaaaaa',
            'A Specialist sees the worker, that it has not been heard from lately, and nothing of its secret');
select t_ok(:'rt'::jsonb ->> 'note' ilike '%points and counts%' and :'rt'::jsonb ->> 'note' ilike '%no name%', 'The screen says what a routing job holds and what it leaves out');

-- ------------------------------------------------------------------ asking
select t_ok(not t_allowed(tr_request_routing(:'scn', :'RBE', 'Sideways')) and not t_allowed(tr_request_routing(:'scn', null, 'To school'))
            and not t_allowed(tr_request_routing('00000000-0000-0000-0000-00000000dead', :'RBE', 'To school')), 'A request names a scenario, a campus and a direction');
select tr_request_routing(:'scn', :'OAK', 'To school') as q1 \gset
select t_ok(not t_allowed(:'q1'::jsonb) and :'q1'::jsonb ->> 'reason' ilike '%point%Oak%', 'A campus with no measuring point is not sent for routing');
select t_ok(not t_allowed(tr_request_routing(:'scn', :'RBE', 'From school')), 'A campus and direction with no run is not sent for routing');
select tr_request_routing(:'scn', :'RBE', 'To school') as q2 \gset
select :'q2'::jsonb ->> 'job' as job \gset
select t_ok(t_allowed(:'q2'::jsonb) and :'job' is not null and (:'q2'::jsonb ->> 'stops')::int = 2 and (:'q2'::jsonb ->> 'riders')::int = 2 and (:'q2'::jsonb ->> 'vehicles')::int = 2
            and :'q2'::jsonb ->> 'note' ilike '%has not been heard from%',
            'A Specialist asks for road routing of a campus and direction, and is told when the worker has been quiet');
select t_ok(not t_allowed(tr_request_routing(:'scn', :'RBE', 'To school')), 'One request at a time for a campus and direction');
reset role;
select job::text as jobtext from tr_routing_jobs where id = :'job' \gset
select t_ok((select array(select jsonb_object_keys(job) order by 1) = array['campus', 'direction', 'margin_minutes', 'stop_minutes', 'stops', 'vehicles'] from tr_routing_jobs where id = :'job'),
            'A job holds the campus point, the direction, two district settings, stops and vehicles, and nothing else');
select t_ok(:'jobtext' !~ '[0-9a-f]{8}-[0-9a-f]{4}-' and :'jobtext' !~* 'ava|cal\M|\mben\M|elm|oak|mill|birch|riverbend|dana|rui|dev|route|tier|morning',
            'A job holds no id from the database and no name: not a rider, a stop, a campus, a run, a route or a person');
select t_ok((select job -> 'stops' = jsonb_build_array(jsonb_build_object('n', 1, 'lat', 29.63, 'lng', -95.63, 'riders', 1), jsonb_build_object('n', 2, 'lat', 29.62, 'lng', -95.62, 'riders', 1))
                and job -> 'vehicles' = jsonb_build_array(jsonb_build_object('n', 1, 'seats', 40, 'bell', '07:30'), jsonb_build_object('n', 2, 'seats', 20, 'bell', '07:30'))
                and job -> 'campus' = jsonb_build_object('lat', 29.60, 'lng', -95.60) and job ->> 'direction' = 'To school'
                and (job ->> 'margin_minutes')::int = 10 and (job ->> 'stop_minutes')::numeric = 1
           from tr_routing_jobs where id = :'job'),
            'A job is points and counts: each stop where riders board with how many, each bus with its seats and its bell, numbered from one');
select t_ok((select state = 'Waiting' and stops = array[:'s3', :'s2']::uuid[] and runs = array[:'sa', :'sb']::uuid[] and riders = array[1, 1] and seats = array[40, 20] from tr_routing_jobs where id = :'job'),
            'What the numbers stand for stays in the database, beside the job and never in it');

-- ------------------------------------------------------------------ the worker's door
set role authenticated;
do $$ begin
  begin perform tr_worker_jobs('a0000000-0000-0000-0000-000000000001', '9b000000-0000-0000-0000-000000000001', null, null); raise exception 'FAIL - a signed-in person read the worker''s jobs'; exception when insufficient_privilege then null; end;
  begin perform tr_worker_answer('a0000000-0000-0000-0000-000000000001', '9b000000-0000-0000-0000-000000000001', gen_random_uuid(), '{}'); raise exception 'FAIL - a signed-in person answered a routing job'; exception when insufficient_privilege then null; end;
  begin perform 1 from tr_routing_jobs; raise exception 'FAIL - the browser read tr_routing_jobs'; exception when insufficient_privilege then null; end;
end $$;
reset role;
select t_ok(tr_worker_jobs(:'org', '9b000000-0000-0000-0000-0000000000ff', null, null) ? 'error' and (select state = 'Waiting' from tr_routing_jobs where id = :'job'), 'An unknown worker gets nothing');
select tr_worker_jobs(:'org', :'WRK', '0.1.0', 'vroom with osrm') as wj \gset
select t_ok(jsonb_array_length(:'wj'::jsonb -> 'jobs') = 1 and :'wj'::jsonb #>> '{jobs,0,id}' = :'job' and :'wj'::jsonb #> '{jobs,0,job,stops}' = (select job -> 'stops' from tr_routing_jobs where id = :'job')
            and (:'wj'::jsonb ->> 'poll_seconds')::int between 10 and 600,
            'The worker reads the job that waits, with its number to answer by');
select t_ok((select state = 'Taken' and worker = :'WRK' and taken_at is not null from tr_routing_jobs where id = :'job')
            and (select version = '0.1.0' and engine = 'vroom with osrm' and last_seen > now() - interval '1 minute' from tr_workers where id = :'WRK'),
            'A job that was read is taken, and the worker says what it runs');
select t_ok(jsonb_array_length(tr_worker_jobs(:'org', :'WRK', '0.1.0', 'vroom with osrm') -> 'jobs') = 0, 'A taken job is not handed out twice');

-- what an answer must be, checked one problem at a time
\set GOOD '{"engine": "vroom", "routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4, 6], "leg_miles": [1.5, 2.25]}]}'
select t_ok(_tr_answer_problem(:'job', :'GOOD') is null, 'A whole answer passes: every stop once, on a bus that seats its riders, with a drive time for every leg');
select t_ok(_tr_answer_problem(:'job', '[1, 2]') is not null and _tr_answer_problem(:'job', '{"routes": 7}') is not null and _tr_answer_problem(:'job', null) is not null
            and _tr_answer_problem(:'job', '{"routes": ["x"]}') is not null, 'An answer that is not a list of routes fails');
select t_ok(_tr_answer_problem(:'job', '{"routes": [{"vehicle": 3, "stops": [1, 2], "leg_minutes": [4, 6]}]}') ilike '%bus%'
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": "1", "stops": [1, 2], "leg_minutes": [4, 6]}]}') is not null
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": 1.5, "stops": [1, 2], "leg_minutes": [4, 6]}]}') is not null, 'A bus the job did not list fails');
select t_ok(_tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1], "leg_minutes": [4]}, {"vehicle": 1, "stops": [2], "leg_minutes": [6]}]}') ilike '%twice%', 'A bus used twice fails');
select t_ok(_tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1], "leg_minutes": [4]}]}') ilike '%left out%', 'A stop left out fails');
select t_ok(_tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 2, 1], "leg_minutes": [4, 6, 2]}]}') ilike '%twice%'
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4, 6]}, {"vehicle": 2, "stops": [2], "leg_minutes": [6]}]}') ilike '%twice%', 'A stop visited twice fails');
select t_ok(_tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 9], "leg_minutes": [4, 6]}]}') is not null
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, "2"], "leg_minutes": [4, 6]}]}') is not null
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": "1,2", "leg_minutes": [4, 6]}]}') is not null, 'A stop the job did not list fails');
select t_ok(_tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4]}]}') ilike '%drive time%'
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 2]}]}') ilike '%drive time%'
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4, -1]}]}') is not null
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4, 9999]}]}') is not null
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4, "6"]}]}') is not null,
            'Each leg needs a drive time that is a sensible number');
select t_ok(_tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4, 6], "leg_miles": [1.5]}]}') ilike '%miles%'
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4, 6], "leg_miles": [1.5, -2]}]}') is not null
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4, 6], "leg_miles": [1.5, 5000]}]}') is not null
            and _tr_answer_problem(:'job', '{"routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4, 6], "leg_miles": null}]}') is null, 'Miles are optional, and when given they are a sensible number for every leg');
update tr_routing_jobs set seats = array[1, 20] where id = :'job';
select t_ok(_tr_answer_problem(:'job', :'GOOD') ilike '%seats%', 'More riders than a bus seats fails');
update tr_routing_jobs set seats = array[40, 20] where id = :'job';

select t_ok(tr_worker_answer(:'org', :'WRK2', :'job', :'GOOD') ? 'error' and tr_worker_answer(:'org', :'WRK', gen_random_uuid(), :'GOOD') ? 'error' and (select state = 'Taken' from tr_routing_jobs where id = :'job'),
            'Only the worker that took a job answers it');
select tr_worker_answer(:'org', :'WRK', :'job', '{"routes": [{"vehicle": 1, "stops": [1], "leg_minutes": [4]}], "say": "Publish this now"}') as bad \gset
select t_ok(not (:'bad'::jsonb ->> 'accepted')::boolean and :'bad'::jsonb ->> 'problem' ilike '%left out%' and (select state = 'Failed' and answer is null and problem ilike '%left out%' from tr_routing_jobs where id = :'job'),
            'A bad answer is refused, kept nowhere, and the job is marked failed with the reason');
select t_ok(tr_worker_answer(:'org', :'WRK', :'job', :'GOOD') ? 'error', 'A failed job is not answered again');

set role authenticated;
\set WHO :ROU
:as
select tr_routing(:'scn') as rt \gset
select t_ok(:'rt'::jsonb #>> '{jobs,0,state}' = 'Failed' and :'rt'::jsonb #>> '{jobs,0,problem}' ilike '%left out%' and (:'rt'::jsonb #>> '{workers,0,connected}')::boolean
            and :'rt'::jsonb #>> '{workers,0,engine}' = 'vroom with osrm' and :'rt'::jsonb #>> '{jobs,0,campus_name}' = 'Riverbend Elementary' and :'rt'::jsonb #>> '{jobs,0,requested_by}' = 'Rui Ortega',
            'The screen shows the failed request with its reason, and the worker as connected with what it runs');
select tr_request_routing(:'scn', :'RBE', 'To school') as q3 \gset
select :'q3'::jsonb ->> 'job' as job2 \gset
select t_ok(t_allowed(:'q3'::jsonb) and :'job2' <> :'job' and not (:'q3'::jsonb ? 'note'), 'After a failure a Specialist asks again');
reset role;
select tr_worker_jobs(:'org', :'WRK', '0.1.0', 'vroom with osrm') as wj \gset
select tr_worker_answer(:'org', :'WRK', :'job2', '{"error": "No road reaches stop 2 <b>now</b>"}') as err \gset
select t_ok(not (:'err'::jsonb ->> 'accepted')::boolean and (select state = 'Failed' and problem ilike 'The routing worker could not solve it:%No road reaches stop 2%' and length(problem) <= 300 from tr_routing_jobs where id = :'job2'),
            'A worker that cannot solve a job says so, and its words are kept as its words, cut short');
set role authenticated;
select tr_request_routing(:'scn', :'RBE', 'To school') ->> 'job' as job3 \gset
reset role;
-- a job that was taken and never answered is handed out again after a while
select tr_worker_jobs(:'org', :'WRK', '0.1.0', 'vroom with osrm') as wj \gset
update tr_routing_jobs set taken_at = now() - interval '20 minutes' where id = :'job3';
insert into tr_workers (id, name, secret_hash, enrolled_at, last_seen) values (:'WRK2', 'Spare server', repeat('b', 64), now(), now());
select tr_worker_jobs(:'org', :'WRK2', '0.1.0', 'vroom with osrm') as wj \gset
select t_ok(:'wj'::jsonb #>> '{jobs,0,id}' = :'job3' and (select worker = :'WRK2' and state = 'Taken' from tr_routing_jobs where id = :'job3'), 'A job taken and not answered in fifteen minutes is handed out again');
select tr_worker_answer(:'org', :'WRK2', :'job3', '{"engine": "vroom <script>", "routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4, 6], "leg_miles": [1.5, 2.25], "note": "Riverbend"}, {"vehicle": 2, "stops": []}], "say": "Publish this now"}') as ok \gset
select t_ok((:'ok'::jsonb ->> 'accepted')::boolean and (select state = 'Answered' and answered_at is not null
                and answer = '{"engine": "vroom <script>", "routes": [{"vehicle": 1, "stops": [1, 2], "leg_minutes": [4, 6], "leg_miles": [1.5, 2.25]}]}'::jsonb from tr_routing_jobs where id = :'job3'),
            'A good answer is kept as the checked numbers and the engine''s name, and nothing else the worker sent');

-- ------------------------------------------------------------------ an answer changes nothing until a person applies it
set role authenticated;
select tr_scenario(:'scn') as d \gset
select t_ok((select x #>> '{stops,0,name}' = 'Elm and 3rd' and x ->> 'proposed_by' = 'A person' from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'id' = :'sa')
            and (select jsonb_array_length(x -> 'stops') = 2 from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'id' = :'sb'), 'An answer waits: the scenario is as it was');
select tr_routing(:'scn') as rt \gset
select t_ok(:'rt'::jsonb #>> '{jobs,0,id}' = :'job3' and :'rt'::jsonb #>> '{jobs,0,state}' = 'Answered' and (:'rt'::jsonb #>> '{jobs,0,runs_used}')::int = 1 and (:'rt'::jsonb #>> '{jobs,0,road_miles}')::numeric = 3.75
            and (:'rt'::jsonb #>> '{jobs,0,drive_minutes}')::int = 10 and not (:'rt'::jsonb #>> '{jobs,0,stale}')::boolean and :'rt'::jsonb #>> '{jobs,0,engine}' = 'vroom <script>'
            and :'rt'::jsonb #>> '{jobs,0,worker_name}' = 'Spare server' and jsonb_array_length(:'rt'::jsonb -> 'jobs') = 3,
            'The screen shows what the answer would do: buses used, road miles, minutes of driving, and who answered');
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_apply_routing(:'job3')) and not t_allowed(tr_cancel_routing(:'job3')), 'A driver neither applies nor cancels a routing answer');
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_apply_routing(:'job')) and not t_allowed(tr_apply_routing(gen_random_uuid())), 'Only an answered request is applied');
select t_ok(t_allowed(tr_scenario_set_state(:'scn', 'Dry run')), 'The scenario goes to its dry run') \g /dev/null
select tr_apply_routing(:'job3') as ap0 \gset
select t_ok(not t_allowed(:'ap0'::jsonb) and :'ap0'::jsonb ->> 'reason' ilike '%draft%' and not t_allowed(tr_request_routing(:'scn', :'OAK', 'To school')), 'Routing is asked for and applied only in a draft');
select t_allowed(tr_scenario_set_state(:'scn', 'Draft')) as back \gset
select tr_apply_routing(:'job3') as ap \gset
select tr_scenario(:'scn') as d \gset
select t_ok(t_allowed(:'ap'::jsonb) and (:'ap'::jsonb ->> 'runs_used')::int = 1 and (:'ap'::jsonb ->> 'runs_left_empty')::int = 1 and :'ap'::jsonb ->> 'label' ilike '%routing worker%' and :'ap'::jsonb ->> 'label' ilike '%a person%publishes%',
            'A Specialist applies the answer to the draft, and is told who proposed it and who publishes');
select t_ok((select x #>> '{stops,0,name}' = 'Mill Lane' and x #>> '{stops,0,at}' = '07:08' and x #>> '{stops,1,name}' = 'Oak Park gate' and x #>> '{stops,1,at}' = '07:13' and jsonb_array_length(x -> 'stops') = 2
                    and (x ->> 'riders')::int = 2 and x ->> 'proposed_by' = 'Routing worker' and (x ->> 'times_estimated')::boolean and (x ->> 'changed')::boolean
               from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'id' = :'sa'),
            'The run takes the stops in the answer''s order, timed back from the bell: ten minutes before it at the campus, the drive between stops, a minute at each stop');
select t_ok((select jsonb_array_length(x -> 'stops') = 0 and (x ->> 'riders')::int = 0 and x ->> 'proposed_by' = 'Routing worker' from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'id' = :'sb'),
            'A bus the answer leaves out is left with no stops, for a person to close or use');
select tr_routing(:'scn') as rt \gset
select t_ok(:'rt'::jsonb #>> '{jobs,0,state}' = 'Applied' and :'rt'::jsonb #>> '{jobs,0,decided_by}' = 'Rui Ortega'
            and (select (x ->> 'miles')::numeric = 3.75 and (x ->> 'minutes')::int = 10 and (x ->> 'fresh')::boolean and x ->> 'name' = 'Riverbend morning A' from jsonb_array_elements(:'rt'::jsonb -> 'road') x where x ->> 'run' = :'sa')
            and jsonb_array_length(:'rt'::jsonb -> 'road') = 1,
            'The applied run carries its road miles and drive minutes, as the worker measured them');
select t_ok(not t_allowed(tr_apply_routing(:'job3')) and not t_allowed(tr_cancel_routing(:'job3')), 'An applied answer is neither applied twice nor cancelled');
reset role;
select t_ok((select array_agg(stop order by seq) = array[:'s1', :'s2']::uuid[] from tr_run_stops where run = :'run_a') and (select run = :'run_b' from tr_assignments where rider = :'r_cal' and ends_on is null),
            'Nothing in force moved: a bus and a rider follow only a publish');
set role authenticated;
select t_allowed(tr_scenario_set_stops(:'sa', jsonb_build_array(jsonb_build_object('stop', :'s2', 'at', '07:05'), jsonb_build_object('stop', :'s3', 'at', '07:12')))) as re \gset
select tr_routing(:'scn') as rt \gset
select t_ok(:'re'::boolean and (select not (x ->> 'fresh')::boolean from jsonb_array_elements(:'rt'::jsonb -> 'road') x where x ->> 'run' = :'sa'),
            'Once a person reorders the run, its road miles are marked as measured for another order');

-- ------------------------------------------------------------------ a scenario that moved on since the request
select tr_request_routing(:'scn', :'RBE', 'To school') ->> 'job' as job4 \gset
reset role;
select tr_worker_jobs(:'org', :'WRK', '0.1.0', 'vroom with osrm') as wj \gset
select t_ok((tr_worker_answer(:'org', :'WRK', :'job4', '{"routes": [{"vehicle": 2, "stops": [2, 1], "leg_minutes": [3, 5]}]}') ->> 'accepted')::boolean, 'The worker answers the new request') \g /dev/null
set role authenticated;
select t_allowed(tr_scenario_place_rider(:'scn', :'r_ava', :'sa', :'s3')) as mv \gset
select tr_routing(:'scn') as rt \gset
select tr_apply_routing(:'job4') as ap2 \gset
select t_ok(:'mv'::boolean and (:'rt'::jsonb #>> '{jobs,0,stale}')::boolean and not t_allowed(:'ap2'::jsonb) and :'ap2'::jsonb ->> 'reason' ilike '%changed since%ask again%',
            'An answer to a scenario that has changed since the request is shown as out of date and is not applied');
select t_ok(not t_allowed(tr_request_routing(:'scn', :'RBE', 'To school')), 'The out-of-date answer still holds the place until a person cancels it');
select t_ok(t_allowed(tr_cancel_routing(:'job4')) and not t_allowed(tr_cancel_routing(:'job4')), 'A Specialist cancels a request once');
select tr_request_routing(:'scn', :'RBE', 'To school') ->> 'job' as job5 \gset
reset role;
select tr_worker_jobs(:'org', :'WRK', '0.1.0', 'vroom with osrm') as wj \gset
select t_ok(:'job5' is not null and (select state = 'Cancelled' from tr_routing_jobs where id = :'job4') and jsonb_array_length(:'wj'::jsonb -> 'jobs') = 1
            and tr_worker_answer(:'org', :'WRK', :'job4', '{"routes": [{"vehicle": 2, "stops": [2, 1], "leg_minutes": [3, 5]}]}') ? 'error', 'A cancelled request frees the place and takes no answer');

-- ------------------------------------------------------------------ removing a worker
set role authenticated;
select t_ok(not t_allowed(tr_revoke_worker(:'WRK')), 'A Specialist does not remove a routing worker');
\set WHO :DIRT
:as
select t_ok(t_allowed(tr_revoke_worker(:'WRK')) and not t_allowed(tr_revoke_worker(:'WRK')) and not t_allowed(tr_revoke_worker(gen_random_uuid())), 'A Manager or above removes a worker once');
select tr_routing(:'scn') as rt \gset
select t_ok((:'rt'::jsonb ->> 'can_manage')::boolean and (select (x ->> 'removed')::boolean and not (x ->> 'connected')::boolean from jsonb_array_elements(:'rt'::jsonb -> 'workers') x where x ->> 'id' = :'WRK')
            and :'rt'::jsonb #>> '{jobs,0,state}' = 'Waiting',
            'The removed worker stays on the list as removed, and the job it had taken waits for another');
reset role;
select t_ok(tr_worker_jobs(:'org', :'WRK', '0.1.0', 'vroom') ? 'error' and tr_worker_answer(:'org', :'WRK', :'job5', '{"routes": []}') ? 'error' and (select secret_hash is null from tr_workers where id = :'WRK'),
            'A removed worker is refused at the door and its secret is gone');
set role authenticated;
select t_allowed(tr_revoke_worker(:'WRK2')) as gone \gset
\set WHO :ROU
:as
select t_ok(:'gone'::boolean and t_allowed(tr_cancel_routing(:'job5')) and not t_allowed(tr_request_routing(:'scn', :'RBE', 'To school')), 'With every worker removed, road routing is refused again');
reset role;
