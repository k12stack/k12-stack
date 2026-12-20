-- fixture: none
-- Transportation Stack, phase 11 (0248): questions a person can ask K12 Stack's assistant, how transportation records
-- are kept, and the wall between districts.
--   * "Where is bus 14", "Who rides stop Elm and 3rd" and "What if bus 14 is out" are answers (0226): matched by words
--     on the person's device, answered by the server as that person, read only. No AI service sees them.
--   * Answers carry counts, runs and times. Never a rider's name, a home, a stop's place on the map or a coordinate.
--   * Records are classified to the State's records schedule (TSLAC Schedule SD, SD3500) at their own close point,
--     from a map that only migrations write. No destruction date is set here, and nothing is destroyed.
-- Run: core/tests/run.sh stacks/transportation/tests/assistant.test.sql
\i stacks/student/tests/sis_fixture.sql
\set DIRT '00000000-0000-0000-0000-0000000000f1'
\set ROU  '00000000-0000-0000-0000-0000000000f2'
\set DRV  '00000000-0000-0000-0000-0000000000f3'
insert into auth.users (id) values (:'DIRT'), (:'ROU'), (:'DRV');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'DIRT', :'DIRT', 'Dana Rhodes', 'Director of Transportation', 3), (:'ROU', :'ROU', 'Rui Ortega', 'Routing Specialist', 2),
  (:'DRV', :'DRV', 'Dev Barton', 'Bus Driver', 1);
insert into org_units (id, name, kind, reports_to, head_person) values ('transportation', 'Transportation', 'department', 'coo', :'DIRT');
insert into department_stacks values ('transportation', 'transportation');
insert into org_stacks (org_id, stack_id) values ('a0000000-0000-0000-0000-000000000001', 'transportation') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'DIRT', 'transportation', 'Director'), (:'ROU', 'transportation', 'Specialist'), (:'DRV', 'transportation', 'Clerk');
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null;
insert into sis_share_settings (key, enabled) values ('transportation.riders', true);
\set as 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'
\set tz 'America/Chicago'
-- A Tuesday one or two weeks back: a school day in the fixture's calendar, so readings on it are in the past.
select d as d1 from generate_series(_tr_today() - 13, _tr_today() - 7, interval '1 day') g(d0), lateral (select d0::date as d) x where extract(isodow from d0) = 2 \gset
create function t_ask(p_key text, p_facts jsonb default '{}') returns jsonb language sql as $$
  select answer_step(p_key, 'answer', jsonb_build_object('facts', p_facts)) -> 'answer' $$;
create function t_keys() returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'key' order by x ->> 'key'), '{}') from jsonb_array_elements(my_answers() -> 'items') x where x ->> 'key' like 'transportation.%'
     and x ->> 'key' <> 'transportation.my_trips' $$;
-- "Where my trips stand" (0252) is about a person's own trips, so anyone on staff is offered it; see trips_app_demo.

-- ------------------------------------------------------------------ the answers are there, and only read
select t_ok((select count(*) from core_providers where kind = 'answer' and module = 'transportation'
               and key in ('transportation.bus', 'transportation.stop', 'transportation.bus_out')) = 3,
            'Three questions about the buses are offered to K12 Stack''s assistant');
select t_ok(not exists (select 1 from pg_proc where proname in ('transportation_bus_answer', 'transportation_stop_answer', 'transportation_bus_out_answer') and provolatile <> 's'),
            'Each answer only reads: the server runs it in a read-only transaction, so it can change nothing and log nothing');

-- ------------------------------------------------------------------ a fleet, two routes, two riders
set role authenticated;
\set WHO :DIRT
:as
select tr_save_driver(null, :'DRV') ->> 'id' as drv \gset
\set WHO :ROU
:as
select tr_save_vehicle(null, jsonb_build_object('number', '14', 'kind', 'School bus', 'capacity', 40)) ->> 'id' as bus14 \gset
select tr_save_vehicle(null, jsonb_build_object('number', '15', 'kind', 'School bus', 'capacity', 40)) ->> 'id' as bus15 \gset
select tr_save_vehicle(null, jsonb_build_object('number', '16', 'kind', 'School bus', 'capacity', 71)) ->> 'id' as bus16 \gset
select tr_save_vehicle(null, jsonb_build_object('number', '17', 'kind', 'School bus', 'capacity', 71)) ->> 'id' as bus17 \gset
select tr_save_vehicle(null, jsonb_build_object('number', 'V3', 'kind', 'Passenger van', 'capacity', 14)) ->> 'id' as van3 \gset
select tr_save_tier(null, 'Tier 1', '07:30', '14:50', array[:'RBE']::uuid[]) ->> 'id' as tier \gset
select tr_save_stop(null, 'Elm and 3rd', null, 29.610000, -95.610000) ->> 'id' as s1 \gset
select tr_save_stop(null, 'Oak Park gate', null, 29.620000, -95.620000) ->> 'id' as s2 \gset
select tr_save_stop(null, 'Mill Lane', null, 29.630000, -95.630000) ->> 'id' as s3 \gset
select tr_save_route(null, 'Route 14', :'bus14', :'drv') ->> 'id' as r14 \gset
select tr_save_route(null, 'Route 15', :'bus15', null) ->> 'id' as r15 \gset
select tr_save_run(null, :'r14', 'Riverbend morning A', 'To school', :'tier', :'RBE') ->> 'id' as run_a \gset
select tr_save_run(null, :'r14', 'Riverbend afternoon A', 'From school', :'tier', :'RBE') ->> 'id' as run_p \gset
select tr_save_run(null, :'r15', 'Riverbend morning B', 'To school', :'tier', :'RBE') ->> 'id' as run_b \gset
select t_allowed(tr_set_run_stops(:'run_a', jsonb_build_array(jsonb_build_object('stop', :'s1', 'at', '07:05'), jsonb_build_object('stop', :'s2', 'at', '07:12')))) as st1 \gset
select t_allowed(tr_set_run_stops(:'run_p', jsonb_build_array(jsonb_build_object('stop', :'s2', 'at', '15:10'), jsonb_build_object('stop', :'s1', 'at', '15:20')))) as st2 \gset
select t_allowed(tr_set_run_stops(:'run_b', jsonb_build_array(jsonb_build_object('stop', :'s3', 'at', '07:00'), jsonb_build_object('stop', :'s2', 'at', '07:10')))) as st3 \gset
select (tr_sync_riders() ->> 'added')::int as n1 \gset
reset role;
select id as r_ava from tr_riders where student = :'AVA' \gset
select id as r_cal from tr_riders where student = :'CAL' \gset
select id as r_ben from tr_riders where student = :'BEN' \gset
set role authenticated;
:as
select t_allowed(tr_assign_rider(:'r_ava', :'run_a', :'s2')) and t_allowed(tr_assign_rider(:'r_ava', :'run_p', :'s2'))
   and t_allowed(tr_assign_rider(:'r_cal', :'run_b', :'s2')) as a1 \gset
reset role;
update tr_assignments set starts_on = :'d1'::date - 30 where rider in (:'r_ava', :'r_cal');
-- Ben rode Route 14 last month; that assignment has ended and is not counted.
insert into tr_assignments (rider, run, stop, direction, starts_on, ends_on, end_reason) values (:'r_ben', :'run_a', :'s1', 'To school', :'d1'::date - 60, :'d1'::date - 40, 'Moved');
update tr_vehicles set status = 'Out of service' where id = :'bus17';
select t_ok(:'st1'::boolean and :'st2'::boolean and :'st3'::boolean and :'a1'::boolean, 'Set up: two routes, three runs, two riders in force and one who has left');

-- ------------------------------------------------------------------ who may ask
set role authenticated;
\set WHO :DRV
:as
select t_ok(t_keys() = '{}', 'A driver is offered none of the transportation questions: they open no office screen');
select t_ok(not t_allowed(answer_step('transportation.bus', 'answer', '{"facts":{"bus":"14"}}')), 'and asking anyway is refused');
\set WHO :ROU
:as
select t_ok(t_keys() = '{transportation.bus,transportation.bus_out,transportation.stop,transportation.today}', 'Transportation office staff are offered all four, with today''s drivers out and buses down (0276)');
\set WHO :PRIN
:as
select t_ok(t_keys() = '{}', 'A principal is not offered them: reading the buses is the Transportation office''s and the chiefs''');

-- ------------------------------------------------------------------ where is bus 14
\set WHO :ROU
:as
select answer_step('transportation.bus', 'choices', '{"fact":"bus"}') -> 'answer' as ch \gset
select t_ok(:'ch'::jsonb @> '[{"value":"14","label":"Bus 14"}]' and :'ch'::jsonb @> '[{"value":"V3","label":"Passenger van V3"}]',
            'A person picks a bus by the number painted on it');
select t_ok((t_ask('transportation.bus') -> 'missing') = '["bus"]', 'With no bus named, the answer asks which bus');
select t_ok(t_ask('transportation.bus', '{"bus":"99"}') ->> 'say' = 'I found no bus 99.', 'A number that is no bus says so');
reset role;
-- Bus 14 on its morning run: the first stop reached 12 minutes behind, the last reading a minute later.
insert into tr_positions (vehicle, at, lat, lng, speed_mph, heading, source)
  values (:'bus14', (:'d1'::date + time '07:17') at time zone :'tz', 29.611, -95.611, 18, 90, 'simulator');
insert into tr_stop_visits (run_stop, day, reached_at, passed, source)
  select id, :'d1', (:'d1'::date + time '07:17') at time zone :'tz', false, 'simulator' from tr_run_stops where run = :'run_a' and seq = 1;
-- The helper behind the answer is private: it runs here as the database owner, in the office's district.
:as
select _tr_bus_answer(:'bus14', (:'d1'::date + time '07:18') at time zone :'tz') as b \gset
select t_ok(:'b'::jsonb ->> 'say' like 'Bus 14 is on Riverbend morning A, 12 minutes late. It has made 1 of 2 stops. Its last reading came at 07:17.%',
            'Where is bus 14: the run it is on, how late, how many stops it has made and when it last reported');
select t_ok(:'b'::jsonb ->> 'say' like '%These are simulated readings.%', 'and it says when the readings come from the simulator, not the bus');
select t_ok(:'b'::text !~ 'Elm|Oak Park|Mill|29\.6|95\.6|Ava|Cal ',
            'It names no stop, no coordinate and no rider: a stop can be a family''s door');
select t_ok(jsonb_array_length(:'b'::jsonb -> 'rows') = 2 and (:'b'::jsonb -> 'rows' -> 0 ->> 'tone') = 'warn'
        and (:'b'::jsonb -> 'rows' -> 0 ->> 'label') = 'Riverbend morning A' and (:'b'::jsonb -> 'rows' -> 1 ->> 'value') = 'Not started',
            'The card lists the bus''s runs that day, the late one marked');
select t_ok(_tr_bus_answer(:'bus14', (:'d1'::date + time '12:00') at time zone :'tz') ->> 'say' like 'Bus 14''s next run is Riverbend afternoon A at 15:10.%',
            'Between runs it says the next one');
select t_ok(_tr_bus_answer(:'bus14', (:'d1'::date + time '06:00') at time zone :'tz') ->> 'say' like 'Bus 14''s next run is Riverbend morning A at 07:05.%',
            'Before the day starts, the first run');
select t_ok(_tr_bus_answer(:'bus16', (:'d1'::date + time '07:18') at time zone :'tz') ->> 'say' = 'Bus 16 has no run today.',
            'A spare bus has no run');
select t_ok(_tr_bus_answer(:'bus17', (:'d1'::date + time '07:18') at time zone :'tz') ->> 'say' = 'Bus 17 is out of service.',
            'A bus out of service says so');
select t_ok(_tr_bus_answer(:'bus15', (:'d1'::date + time '07:05') at time zone :'tz') ->> 'say' like 'Bus 15 should be on Riverbend morning B, but no reading has come from it today.%',
            'A bus that should be running and has not reported says so, rather than guess');
-- Runs chained across tiers: bus 14 finishes run A with a stop never marked reached, then starts run C at 07:30. Asked
-- at 07:35 it is on run C, not "late on run A".
reset role;
insert into tr_runs (route, name, direction, tier, campus) select route, 'Riverbend morning C', direction, tier, campus from tr_runs where id = :'run_a' returning id as run_c \gset
insert into tr_run_stops (run, seq, stop, at) values (:'run_c', 1, :'s3', '07:30'), (:'run_c', 2, :'s1', '07:40');
insert into tr_positions (vehicle, at, lat, lng, speed_mph, heading, source)
  values (:'bus14', (:'d1'::date + time '07:34') at time zone :'tz', 29.612, -95.612, 18, 90, 'simulator');
insert into tr_stop_visits (run_stop, day, reached_at, passed, source)
  select id, :'d1', (:'d1'::date + time '07:31') at time zone :'tz', false, 'simulator' from tr_run_stops where run = :'run_c' and seq = 1;
select t_ok(_tr_bus_answer(:'bus14', (:'d1'::date + time '07:35') at time zone :'tz') ->> 'say' like 'Bus 14 is on Riverbend morning C,%',
            'With runs chained, it names the run the bus is on now, not an earlier one with a stop left unmarked');
delete from tr_runs where id = :'run_c';
delete from tr_positions where vehicle = :'bus14' and at = (:'d1'::date + time '07:34') at time zone :'tz';
set role authenticated;
select t_ok((select t.j ->> 'link' = '#/transportation/map' and not (t.j ->> 'private')::boolean and t.j -> 'facts' = '{"bus":"14"}'
               from (select t_ask('transportation.bus', '{"bus":"14"}') j) t),
            'Asked through the assistant, it answers for now and links to the map');

-- ------------------------------------------------------------------ who rides a stop
select t_ok((answer_step('transportation.stop', 'choices', '{"fact":"stop"}') -> 'answer') @> '[{"label":"Oak Park gate"}]', 'A person picks a stop by its name');
select (select c ->> 'value' from jsonb_array_elements(answer_step('transportation.stop', 'choices', '{"fact":"stop"}') -> 'answer') c where c ->> 'label' = 'Oak Park gate') as s2k \gset
select t_ask('transportation.stop', jsonb_build_object('stop', :'s2k')) as s \gset
select t_ok(:'s'::jsonb ->> 'say' = 'Oak Park gate has 2 riders assigned today: 1 on Riverbend afternoon A, 1 on Riverbend morning A, 1 on Riverbend morning B. Their names open on Riders, where opening them is written down.',
            'Who rides a stop: how many on each run, counting only assignments in force today');
select t_ok(:'s'::text !~ 'Ava|Cal|Ben|Sample', 'and never their names: those open on the Riders screen, with a reason that is logged');
select (select c ->> 'value' from jsonb_array_elements(answer_step('transportation.stop', 'choices', '{"fact":"stop"}') -> 'answer') c where c ->> 'label' = 'Elm and 3rd') as s1k \gset
select t_ok(t_ask('transportation.stop', jsonb_build_object('stop', :'s1k')) ->> 'say' = 'No rider is assigned to Elm and 3rd today.',
            'A stop whose only rider has left has none');

-- ------------------------------------------------------------------ what if bus 14 is out
reset role;
insert into tr_trips (id, campus, kind, purpose, destination, leaves_at, returns_at, students, adults, account, status, requested_by)
  values ('TRIP-T1', :'RBE', 'Field trip', 'Science center visit', 'Science center', now() + interval '3 days', now() + interval '3 days 5 hours', 30, 3,
          (select id from records where kind = 'location' limit 1), 'Approved', :'ROU'),
         ('TRIP-T2', :'RBE', 'Field trip', 'Too far ahead', 'Zoo', now() + interval '30 days', now() + interval '30 days 5 hours', 30, 3,
          (select id from records where kind = 'location' limit 1), 'Approved', :'ROU');
insert into tr_trip_vehicles (trip, vehicle) values ('TRIP-T1', :'bus14'), ('TRIP-T2', :'bus14');
select (select count(*) from tr_assignments) + (select count(*) from tr_routes) + (select count(*) from tr_trips) + (select count(*) from tr_coverage) as before_n \gset
set role authenticated;
:as
select t_ask('transportation.bus_out', '{"bus":"14"}') as w \gset
select t_ok(:'w'::jsonb ->> 'say' like 'If bus 14 is out, Route 14 needs another bus for 2 runs carrying 1 rider, and 1 trip in the next 14 days needs one too.%',
            'What if bus 14 is out: the runs it carries with how many riders, and its trips in the next two weeks');
select t_ok(:'w'::jsonb ->> 'say' like '%2 buses in service have no route: Bus 16 with 71 seats, Passenger van V3 with 14 seats.%',
            'and which buses in service have no route, with their seats; a bus out of service is not offered');
select t_ok(:'w'::jsonb ->> 'say' like '%Nothing is changed until a person changes Route 14.', 'It changes nothing, and says so');
select t_ok(:'w'::text !~ 'Ava|Cal|Science center|Elm|Oak Park', 'It names no rider, stop or trip destination');
reset role;
select t_ok((select count(*) from tr_assignments) + (select count(*) from tr_routes) + (select count(*) from tr_trips) + (select count(*) from tr_coverage) = :'before_n',
            'Nothing was changed by asking');
set role authenticated;
:as
select t_ok(t_ask('transportation.bus_out', '{"bus":"16"}') ->> 'say' like 'Bus 16 has no route and no trip in the next 14 days.%', 'A spare bus being out changes no route');

-- ------------------------------------------------------------------ how the records are kept
reset role;
select t_ok(not has_table_privilege('authenticated', 'tr_retention_map', 'insert') and not has_table_privilege('k12_app', 'tr_retention_map', 'update'),
            'Which series each record is kept under is code: no person and no server function rewrites it');
select t_ok(not exists (select 1 from tr_retention_map m where m.series_number is not null
                         and not exists (select 1 from retention_series s where s.series_number = m.series_number and s.verification_status = 'VERIFIED' and s.record_type = 'series')),
            'Every series named is on the State''s schedule, as verified in the records knowledge base');
select t_ok(not exists (select 1 from tr_retention_map m where to_regclass('public.' || m.table_name) is null), 'Every record in the map is a table the stack keeps');
insert into tr_inspections (vehicle, kind, day, odometer, result) values (:'bus14', 'Pre-trip', :'d1', 50210, 'Passed');
select t_ok(exists (select 1 from record_classifications c join tr_inspections i on i.id::text = c.record_id
                     where c.table_name = 'tr_inspections' and c.series_number = 'SD3500-07c' and c.source = 'default_map'
                       and c.trigger_dates ->> 'created' = :'d1'),
            'A bus inspection is kept as a daily activity record (SD3500-07c, 2 years from its day)');
select t_ok(exists (select 1 from record_classifications where table_name = 'tr_vehicles' and record_id = :'bus14' and series_number = 'SD3500-07a'),
            'A vehicle is kept as its vehicle master record (SD3500-07a), for as long as it has value; no date is computed');
select t_ok(exists (select 1 from record_classifications c join tr_assignments a on a.id::text = c.record_id
                     where a.rider = :'r_ben' and c.series_number = 'SD3500-04' and c.trigger_dates ->> 'created' = (:'d1'::date - 40)::text)
        and not exists (select 1 from record_classifications c join tr_assignments a on a.id::text = c.record_id where a.rider = :'r_ava'),
            'A rider''s assignment is kept as eligible rider documentation (SD3500-04) once it ends, three years from its last day');
update tr_trips set status = 'Completed', completed_at = now() where id = 'TRIP-T1';
select t_ok(exists (select 1 from record_classifications where table_name = 'tr_trips' and record_id = 'TRIP-T1' and series_number = 'SD3500-07d'),
            'A completed trip is kept as a bus usage report (SD3500-07d)');
select t_ok(not exists (select 1 from record_classifications where table_name = 'tr_trips' and record_id = 'TRIP-T2'), 'A trip that has not happened is not yet');
select t_ok((_retention_state('SD3500-07c', jsonb_build_object('created', :'d1')) ->> 'state') = 'running'
        and (_retention_state('SD3500-07a', '{}') ->> 'state') = 'needs_human_rule',
            'Core works out the plain periods; LA and compound ones wait for a person, and nothing is destroyed without a person''s approval');
set role authenticated;
\set WHO :DIRT
:as
select tr_records_kept() as rk \gset
select t_ok((:'rk'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'rk'::jsonb -> 'records') >= 8
        and :'rk'::jsonb ->> 'says' like '%Not legal advice%' and :'rk'::jsonb ->> 'positions' like '%GR1000-50%',
            'The office reads how each kind of record is kept, and that GPS readings follow no transportation series yet');
\set WHO :DRV
:as
select t_ok(tr_records_kept() is null, 'A driver does not');

-- ------------------------------------------------------------------ GPS readings are kept while a legal hold on them is on
-- The purge decides once (not row by row), and only a hold on the buses' records holds the readings: a public
-- information request's automatic hold, on the request alone, does not.
reset role;
insert into tr_positions (vehicle, at, lat, lng, source) values (:'bus14', now() - interval '400 days', 29.6, -95.6, 'simulator');
insert into legal_holds (hold_no, matter_name, matter_type, responsible_contact, scope, reason)
  values (900, 'Public information request: bus schedule', 'public_information_request', :'DIRT', '{"records":["tasks:00000000-0000-0000-0000-000000000900"]}', 'A request');
select _tr_purge_positions() as purged \gset
select t_ok(not exists (select 1 from tr_positions where at < now() - interval '365 days'), 'A hold on something else, such as a public information request, does not keep the readings');
insert into tr_positions (vehicle, at, lat, lng, source) values (:'bus14', now() - interval '400 days', 29.6, -95.6, 'simulator');
insert into legal_holds (hold_no, matter_name, matter_type, responsible_contact, scope, reason)
  values (901, 'Bus collision claim', 'other', :'DIRT', '{"departments":["transportation"]}', 'A claim about a bus collision');
select _tr_purge_positions() as purged \gset
select t_ok(exists (select 1 from tr_positions where at < now() - interval '365 days') and :purged = 0,
            'While a hold on Transportation''s records is on, the purge deletes no GPS reading');
delete from tr_positions where vehicle = :'bus14' and at < now() - interval '365 days';
select t_ok(not exists (select 1 from tr_positions where at < now() - interval '365 days'), 'A person can still delete a reading: only the purge waits');
insert into tr_positions (vehicle, at, lat, lng, source) values (:'bus14', now() - interval '400 days', 29.6, -95.6, 'simulator');
update legal_holds set status = 'released' where hold_no = 901;
select _tr_purge_positions() as purged \gset
select t_ok(not exists (select 1 from tr_positions where at < now() - interval '365 days'), 'Once it is released, they are deleted after the district''s days again');
update legal_holds set status = 'released' where hold_no = 900;
-- A demo sandbox is made-up data: Core lets it be deleted with a hold on (0070), and its readings go with it.
\set C 'c0000000-0000-0000-0000-00000000011c'
insert into organizations (id, name, slug, kind) values (:'C', 'Sandbox (synthetic)', 'sandbox-transportation-11', 'sandbox');
select set_config('k12.org', :'C', false);
insert into tr_vehicles (number, kind, capacity, status) values ('C1', 'School bus', 48, 'In service') returning id as busc \gset
insert into tr_positions (vehicle, at, lat, lng, source) values (:'busc', now() - interval '400 days', 29.6, -95.6, 'simulator');
insert into legal_holds (hold_no, matter_name, matter_type, responsible_contact, scope, reason)
  values (902, 'Practice hold', 'other', :'DIRT', '{"departments":["transportation"]}', 'Practice');
select _tr_purge_positions() as purged \gset
select t_ok(not exists (select 1 from tr_positions where vehicle = :'busc'), 'A demo sandbox''s readings are deleted as usual: a hold there holds made-up data');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
delete from organizations where id = :'C';
select t_ok(not exists (select 1 from organizations where id = :'C'), 'and the sandbox can still be deleted');

-- ------------------------------------------------------------------ filing at the close point, and not in a copy
select set_config('k12.cloning', 'on', false);
insert into tr_inspections (vehicle, kind, day, odometer, result) values (:'bus15', 'Pre-trip', :'d1', 40100, 'Passed') returning id as insc \gset
select set_config('k12.cloning', '', false);
select t_ok(not exists (select 1 from record_classifications where table_name = 'tr_inspections' and record_id = :'insc'),
            'A sandbox copy being made files nothing: the copy is the district''s sandbox, not its records');
insert into tr_rider_counts (route, counted_on, riders) values (:'r14', :'d1', 9) returning id as rc \gset
select t_ok(exists (select 1 from record_classifications where table_name = 'tr_rider_counts' and record_id = :'rc'), 'A rider count is filed under SD3500-04');
delete from tr_rider_counts where id = :'rc';
select t_ok(not exists (select 1 from record_classifications where table_name = 'tr_rider_counts' and record_id = :'rc'),
            'A count removed as a mistake leaves no filing behind that points at nothing');
set role authenticated;
\set WHO :DIRT
:as
select t_ok((tr_records_kept(p_year => gen_random_uuid()) ->> 'allowed')::boolean, 'The Records kept tab answers with the school year the screen has picked');
reset role;

-- ------------------------------------------------------------------ the wall between districts
select t_ok(not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
                         where n.nspname = 'public' and c.relkind = 'r' and c.relname like 'tr\_%' and c.relname not in ('tr_requirements', 'tr_sources', 'tr_retention_map')
                           and not (c.relrowsecurity and exists (select 1 from pg_attribute a where a.attrelid = c.oid and a.attname = 'org_id' and not a.attisdropped)
                                    and exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname and p.policyname = 'org_wall'))),
            'Every transportation table belongs to one district, behind the wall between districts');
select t_ok(not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
                         where n.nspname = 'public' and c.relkind = 'r' and c.relname like 'tr\_%'
                           and (has_table_privilege('anon', c.oid, 'select') or (c.relname not in ('tr_requirements', 'tr_sources') and has_table_privilege('authenticated', c.oid, 'select')))),
            'No screen and no signed-out visitor reads a transportation table directly');
\set B 'b0000000-0000-0000-0000-00000000011b'
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second-transportation-11');
select set_config('k12.org', :'B', false);
insert into tr_vehicles (number, kind, capacity, status) values ('14', 'School bus', 48, 'Out of service'), ('B9', 'School bus', 48, 'In service');
insert into tr_stops (name, lat, lng) values ('Their corner', 30.1, -96.1);
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;
\set WHO :ROU
:as
select t_ok(t_ask('transportation.bus', '{"bus":"B9"}') ->> 'say' = 'I found no bus B9.'
        and not ((answer_step('transportation.bus', 'choices', '{"fact":"bus"}') -> 'answer') @> '[{"value":"B9"}]')
        and not ((answer_step('transportation.stop', 'choices', '{"fact":"stop"}') -> 'answer') @> '[{"label":"Their corner"}]'),
            'Asking about another district''s bus or stop finds nothing');
select t_ok(t_ask('transportation.bus', '{"bus":"14"}') ->> 'say' not like '%out of service%', 'and their bus 14 is not ours');
select t_ok(not (t_ask('transportation.bus_out', '{"bus":"14"}') ->> 'say' like '%B9%'), 'Their spare bus is not offered as ours');
reset role;
