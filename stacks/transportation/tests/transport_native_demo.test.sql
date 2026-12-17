-- Trips and bus incidents on the phone, on the demo district: the to-dos the app opens natively (seating a requested
-- trip, filing a bus incident in Student Records, closing it) run the stack's own functions as the people the demo
-- gives them to, and nobody else gets them. No migration: the app calls tr_trip, tr_assign_trip, tr_incident,
-- tr_file_referral and tr_close_incident (0245, 0246).
-- Run: core/tests/run.sh stacks/transportation/tests/transport_native_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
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
insert into auth.users (id, is_anonymous) select md5('tn' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('tn' || key)::uuid, key from demo_personas where person is not null;
create function tn_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('tn' || p_persona)::uuid::text, false) $$;
create function tn_key(p_source text, p_like text) returns text language sql as $$
  select i ->> 'key' from jsonb_array_elements(my_work() -> 'items') i where i ->> 'source' = p_source and i ->> 'key' like p_like order by i ->> 'key' limit 1 $$;
grant execute on function tn_as(text), tn_key(text, text) to authenticated;
set role authenticated;

-- ===== Seating a trip =====
select tn_as('transportation_specialist');
select tn_key('transportation.trips', 'tr-trip:%:schedule') as seat_key \gset
select split_part(:'seat_key', ':', 2) as trip \gset
select t_ok(:'seat_key' like 'tr-trip:TRIP-%:schedule', 'A requested trip waits on Transportation for a bus');
select t_ok((tr_trip(:'trip') ->> 'allowed')::boolean and (tr_trip(:'trip') -> 'can' ->> 'schedule')::boolean, 'The trip opens with the buses and drivers to pick');
select t_ok(tr_trip(:'trip') -> 'rec' ->> 'tone' = 'bad', 'Before a bus is on it, the checks stop it');
select tr_trip(:'trip') -> 'choices' -> 'vehicles' -> 0 ->> 'id' as bus, tr_trip(:'trip') -> 'choices' -> 'drivers' -> 0 ->> 'id' as driver,
       (tr_trip(:'trip') -> 'trip' ->> 'students')::int as riders, (tr_trip(:'trip') -> 'trip' ->> 'adults')::int as grown \gset
select t_ok(not (tr_assign_trip(:'trip', jsonb_build_array(jsonb_build_object('vehicle', :'bus', 'driver', :'driver', 'students', :riders),
                                                            jsonb_build_object('vehicle', :'bus', 'students', 0))) ->> 'allowed')::boolean,
  'A bus is listed once');
select t_ok((tr_assign_trip(:'trip', jsonb_build_array(jsonb_build_object('vehicle', :'bus', 'driver', :'driver', 'students', :riders, 'adults', :grown))) ->> 'allowed')::boolean,
  'Put a bus and a driver on the trip from the phone');
select t_ok(jsonb_array_length(tr_trip(:'trip') -> 'assigned') = 1 and tr_trip(:'trip') -> 'assigned' -> 0 ->> 'driver_name' is not null,
  'The trip shows the bus and its driver');
select t_ok(tn_key('transportation.trips', 'tr-trip:' || :'trip' || ':schedule') is null, 'Once seated, it is off Transportation''s list');

select tn_as('campus_teacher');
select t_ok(not (tr_assign_trip(:'trip', '[]') ->> 'allowed')::boolean, 'A teacher cannot seat a trip');

-- ===== A bus incident, filed by the campus =====
select tn_as('campus_principal');
select tn_key('transportation.incidents', 'tr-incident:%') as inc_key \gset
select split_part(:'inc_key', ':', 2)::uuid as inc \gset
select t_ok((tr_incident(:'inc') ->> 'allowed')::boolean, 'The bus incident opens for the campus');
select t_ok(jsonb_array_length(tr_incident(:'inc') -> 'behaviors') > 0, 'with the district''s behaviors to pick from');
select t_ok(tr_incident(:'inc') -> 'referrals' @> '[{"mine": true, "filed": false}]', 'It is theirs to file');
select t_ok(not (tr_file_referral(:'inc', 'NOT-A-CODE') ->> 'allowed')::boolean, 'A behavior comes from the district''s list');
select tr_incident(:'inc') -> 'behaviors' -> 0 ->> 'code' as behavior \gset
select t_ok((tr_file_referral(:'inc', :'behavior') ->> 'allowed')::boolean, 'File it in Student Records from the phone');
select t_ok(tn_key('transportation.incidents', 'tr-incident:' || :'inc' || ':%') is null, 'Once filed, it is off the campus''s list');
select t_ok(not (tr_close_incident(:'inc', 'The campus handled it with the family.') ->> 'allowed')::boolean, 'Only the Transportation office closes it');

-- ===== Closed by the office =====
select tn_as('transportation_director');
select t_ok((tr_incident(:'inc') -> 'can' ->> 'close')::boolean, 'The office can close it');
select t_ok(not (tr_close_incident(:'inc', 'done') ->> 'allowed')::boolean, 'Closing needs a note someone could read later');
select t_ok((tr_close_incident(:'inc', 'The campus filed it and talked with the family.') ->> 'allowed')::boolean, 'Close it with a note');
select t_ok(tr_incident(:'inc') ->> 'status' = 'Closed', 'It is closed');

-- ===== Nobody else =====
select tn_as('hr_employee');
select t_ok(not (tr_incident(:'inc') ->> 'allowed')::boolean and not tr_incident(:'inc') ? 'what', 'Someone else gets no detail of the incident');
select t_ok(not (tr_assign_trip(:'trip', '[]') ->> 'allowed')::boolean and not coalesce((tr_trip(:'trip') -> 'can' ->> 'schedule')::boolean, false), 'and cannot seat a trip');
reset role;
