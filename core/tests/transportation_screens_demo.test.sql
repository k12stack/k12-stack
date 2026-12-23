-- Transportation's website screens on the phone (migration 0286), on the demo district: who gets each screen in the
-- phone's Areas list, that each screen's reader (the website's own tr_ function) answers on the demo and refuses
-- someone outside the office, the record notice before Riders and Special transportation, and that no screen shows more
-- than the website: no rider's home in a list, no rider on the map, and no bus position that isn't reported.
-- Fixture: the demo seeds, as stacks/transportation/tests/transport_native_demo.test.sql loads them (the riders come
-- from Student Records' demo students). Run from the repo root, on a database with 0286 and core/tests/helpers.sql:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/transportation_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_transportation.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('tr3' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('tr3' || key)::uuid, key from demo_personas where person is not null;
create function tr3_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('tr3' || p_persona)::uuid::text, false) $$;
-- The Transportation screens in the signed-in person's Areas list, in order.
create function tr3_screens() returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'screen' order by o), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') with ordinality s(x, o)
   where a ->> 'area' = 'Transportation' and x ->> 'screen' not in ('Settings', 'Import') $$;
-- A rider the test opens, read as the test's owner.
create function tr3_rider() returns uuid language sql security definer as $$
  select r.id from tr_riders r where r.enrolled and r.home_lat is not null order by r.id limit 1 $$;
create function tr3_incidents() returns bigint language sql security definer as $$ select count(*) from tr_incidents $$;
grant execute on function tr3_as(text), tr3_screens(), tr3_rider(), tr3_incidents() to authenticated;

select t_ok((select count(*) from app_screens where stack = 'transportation'
               and screen in ('Overview', 'Riders', 'Stops and routes', 'Map', 'Drivers', 'Fleet', 'Trips', 'Special transportation',
                              'Incidents', 'What the rules ask')) = 10,
            'The ten Transportation website screens are phone screens');
select t_ok(not exists (select 1 from app_screens where stack = 'transportation' and screen in ('State reports', 'My bus')),
            'State reports stays on the website, and My bus is the phone''s own screen');
select t_ok((select count(*) from tr_gps_units) = 0 and (select count(*) from tr_positions) = 0,
            'The demo reports no live bus position, and none is made up');
set role authenticated;

-- ===================================================================== The Transportation office
select tr3_as('transportation_director');
select t_ok(tr3_screens() = array['Overview', 'Riders', 'Stops and routes', 'Map', 'Drivers', 'Fleet', 'Trips', 'Special transportation',
                                  'Incidents', 'What the rules ask'],
            'The Director of Transportation gets every Transportation screen, in the website menu''s order');
select t_ok((tr_overview() ->> 'allowed')::boolean and (tr_overview() ->> 'riders')::int > 0 and (tr_overview() ->> 'runs')::int > 0,
            'Overview: the dashboard counts riders and runs');
select t_ok((record_notice('student') ->> 'needs_ack')::boolean, 'Riders: the district''s record notice comes first');
select t_ok((acknowledge_record_notice('student') ->> 'allowed')::boolean, 'The director acknowledges it, and the yes is logged');
select t_ok(not (record_notice('student') ->> 'needs_ack')::boolean, 'and the screen opens without asking again');
select t_ok(jsonb_array_length(tr_riders(null) -> 'riders') > 0 and (tr_riders(null) ->> 'can_reveal')::boolean,
            'Riders lists the riders, and the director may open a rider''s home with a reason');
select t_ok(not exists (select 1 from jsonb_array_elements(tr_riders(null) -> 'riders') r
                         where r ? 'address' or r ? 'home_lat' or r ? 'home_lng' or r ? 'pickup_adults'),
            'No rider''s address, home point or pickup adults is in the list');
select t_ok(not (tr_rider_reveal(tr3_rider(), 'look') ->> 'allowed')::boolean,
            'A rider''s home and stop do not open without a reason someone could read later');
select t_ok(tr_rider_reveal(tr3_rider(), 'Checking the stop for the new run') ->> 'home_lat' is not null,
            'and open with one');
select t_ok((tr_eligibility_check(tr3_rider()) ->> 'allowed')::boolean, 'The check card opens for a rider');
select t_ok(jsonb_array_length(tr_routes() -> 'routes') > 0 and jsonb_array_length(tr_routes() -> 'stops') > 0,
            'Stops and routes: the routes, their runs and the stops');
select t_ok((tr_run((select (r -> 'runs' -> 0 ->> 'id')::uuid from jsonb_array_elements(tr_routes() -> 'routes') r limit 1)) ->> 'allowed')::boolean,
            'A run opens with how many board at each stop');
select t_ok(not exists (select 1 from jsonb_array_elements((select tr_run((r -> 'runs' -> 0 ->> 'id')::uuid)
                                                             from jsonb_array_elements(tr_routes() -> 'routes') r limit 1) -> 'stops') s
                         where s ? 'student' or s ? 'students'),
            'and names no rider');
select t_ok(jsonb_array_length(tr_map() -> 'stops') > 0 and jsonb_array_length(tr_map() -> 'runs') > 0,
            'Map: stops and runs to draw');
select t_ok(not exists (select 1 from jsonb_array_elements(tr_map() -> 'stops') s where s ? 'student' or s ? 'home_lat'),
            'and no rider is on it');
select t_ok(jsonb_array_length(tr_hazards() -> 'policies') > 0, 'Map: the hazardous-area policy and its areas');
select t_ok((tr_live(null) ->> 'allowed')::boolean and jsonb_array_length(tr_live(null) -> 'buses') = 0,
            'Map: no live position is reported in the demo, and the phone says so plainly');
select t_ok(jsonb_array_length(tr_drivers() -> 'drivers') > 0 and (tr_coverage(null) ->> 'allowed')::boolean,
            'Drivers: the drivers, and who drives each route today');
select t_ok(jsonb_array_length(tr_fleet() -> 'vehicles') > 0 and jsonb_array_length(tr_fleet() -> 'checklist') > 0,
            'Fleet: the vehicles and the district''s inspection checklist');
select t_ok(jsonb_array_length(tr_trips(null) -> 'trips') > 0 and (tr_trip_rates() ->> 'allowed')::boolean,
            'Trips: the trips, and what a trip costs');
select t_ok(jsonb_array_length(tr_special() -> 'riders') > 0 and jsonb_array_length(tr_drills() -> 'drills') > 0,
            'Special transportation: riders with needs from a plan, and the drills');
select t_ok(not exists (select 1 from jsonb_array_elements(tr_special() -> 'riders') r
                         where r ? 'wheelchair' or r ? 'restraint' or r ? 'note' or r ? 'plan'),
            'and what a rider needs is not in the list: it opens one rider at a time');
select t_ok(jsonb_array_length(tr_incidents() -> 'incidents') > 0 and (tr_incidents() ->> 'office')::boolean,
            'Incidents: every incident, for the office');
select t_ok((tr_collision_report(current_date - 60, current_date + 1) ->> 'allowed')::boolean, 'and the collision worksheet');
select t_ok(jsonb_array_length(tr_rules_overview() -> 'requirements') > 0, 'What the rules ask: what was read, by topic');

select tr3_as('transportation_specialist');
select t_ok('Riders' = any (tr3_screens()) and 'Map' = any (tr3_screens()), 'The Routing Specialist gets the office screens too');

-- ===================================================================== A bus driver
select tr3_as('transportation_driver');
select t_ok(tr3_screens() = array['Trips', 'Incidents'],
            'A bus driver gets Trips and Incidents, not the office screens that would only say they are not theirs');
select t_ok(tr_overview() is null and tr_riders(null) is null and tr_routes() is null and tr_map() is null
              and tr_drivers() is null and tr_fleet() is null and tr_rules_overview() is null,
            'and the office readers answer the driver with nothing, as on the website');
select t_ok(not (tr_special() ->> 'allowed')::boolean, 'Special transportation refuses the driver');
select t_ok(not (tr_incidents() ->> 'office')::boolean
              and (select count(*) from jsonb_array_elements(tr_incidents() -> 'incidents')) < tr3_incidents(),
            'Incidents shows the driver only their own');
select t_ok(not (tr_rider_reveal(tr3_rider(), 'Checking the stop for the new run') ->> 'allowed')::boolean,
            'and a driver cannot open a rider''s home');

-- ===================================================================== Outside the stack
select tr3_as('campus_teacher');
select t_ok(tr3_screens() = '{}'::text[], 'A teacher gets no Transportation screen in Areas');
select t_ok(tr_overview() is null and tr_riders(null) is null, 'and the office readers answer nothing');
select t_ok(jsonb_array_length(tr_incidents() -> 'incidents') = 0, 'and sees no incident');
select t_ok((tr_trips(null) ->> 'allowed')::boolean, 'Any staff member may still ask for a trip bus, from their to-dos and the assistant');

select tr3_as('supt_campus');
select t_ok('Overview' = any (tr3_screens()) and not ('Special transportation' = any (tr3_screens())),
            'The superintendent reads the office screens, but not Special transportation, which is the office''s own');
