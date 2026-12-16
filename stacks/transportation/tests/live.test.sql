-- fixture: none
-- Transportation Stack, phase 6 (0243): live buses. Positions come from a GPS provider (Zonar, read only, pulled by
-- the server) or from the simulator that drives the demo. A stop is reached when the bus comes near it, or passed
-- when the bus reaches a later stop. A run is late when it is behind its stop times by the district's minutes, and
-- only while its bus is reporting. Real lateness raises one event and tells the department head; the simulator's
-- lateness is pretend and tells no one. A parent sees their own child's stop and time, and the bus only near it.
-- Run: core/tests/run.sh stacks/transportation/tests/live.test.sql
\i stacks/student/tests/sis_fixture.sql
\set DIRT '00000000-0000-0000-0000-0000000000d1'
\set ROU  '00000000-0000-0000-0000-0000000000d2'
\set DRV  '00000000-0000-0000-0000-0000000000d3'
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
-- Three school days last week or the week before: a Tuesday, the Wednesday and the Thursday after it (the fixture's
-- calendar has every weekday). Readings come from the past: a reading ahead of the server's clock is refused.
select d as d1, d + 1 as d2, d + 2 as d3 from generate_series(_tr_today() - 13, _tr_today() - 7, interval '1 day') g(d0), lateral (select d0::date as d) x
 where extract(isodow from d0) = 2 \gset
\set tz 'America/Chicago'

select t_ok(not exists (select 1 from unnest(array['tr_positions', 'tr_stop_visits', 'tr_late_runs', 'tr_gps_units', 'tr_gps_connections']) t
              where has_table_privilege('authenticated', t, 'select')),
            'A screen never reads a live table: everything comes through a server function');
select t_ok((select count(distinct key) from settings where key in ('transportation_gps_provider', 'transportation_late_minutes', 'transportation_arrive_meters',
               'transportation_parent_bus_meters', 'transportation_family_late_email', 'transportation_position_days')
               and category = 'Transportation' and owner = 'department:transportation') = 6
        and (select value #>> '{}' from settings where key = 'transportation_gps_provider') = 'Simulator'
        and (select value from settings where key = 'transportation_family_late_email') = 'false'::jsonb,
            'Where positions come from, when a run is late, how near counts and whether families get an email are district settings; the simulator and no email to start');

-- ------------------------------------------------------------------ two routes in force, each with one morning run
set role authenticated;
\set WHO :DIRT
:as
select tr_save_driver(null, :'DRV') ->> 'id' as drv \gset
\set WHO :ROU
:as
select tr_save_depot(null, 'North yard', '100 Depot Rd', 29.600000, -95.600000) ->> 'id' as dep \gset
select tr_save_vehicle(null, jsonb_build_object('number', '14', 'kind', 'School bus', 'capacity', 40, 'depot', :'dep')) ->> 'id' as bus14 \gset
select tr_save_vehicle(null, jsonb_build_object('number', '15', 'kind', 'School bus', 'capacity', 40, 'depot', :'dep')) ->> 'id' as bus15 \gset
select tr_save_tier(null, 'Tier 1', '07:30', '14:50', array[:'RBE']::uuid[]) ->> 'id' as tier \gset
select tr_save_stop(null, 'Elm and 3rd', null, 29.610000, -95.610000) ->> 'id' as s1 \gset
select tr_save_stop(null, 'Oak Park gate', null, 29.620000, -95.620000) ->> 'id' as s2 \gset
select tr_save_stop(null, 'Mill Lane', null, 29.630000, -95.630000) ->> 'id' as s3 \gset
select tr_save_stop(null, 'Birch Court', null, 29.640000, -95.640000) ->> 'id' as s4 \gset
select tr_save_route(null, 'Route 14', :'bus14', :'drv', :'dep') ->> 'id' as r14 \gset
select tr_save_route(null, 'Route 15', :'bus15', null, :'dep') ->> 'id' as r15 \gset
select tr_save_run(null, :'r14', 'Riverbend morning A', 'To school', :'tier', :'RBE') ->> 'id' as run_a \gset
select tr_save_run(null, :'r15', 'Riverbend morning B', 'To school', :'tier', :'RBE') ->> 'id' as run_b \gset
select t_allowed(tr_set_run_stops(:'run_a', jsonb_build_array(jsonb_build_object('stop', :'s1', 'at', '07:05'), jsonb_build_object('stop', :'s2', 'at', '07:12')))) as st1 \gset
select t_allowed(tr_set_run_stops(:'run_b', jsonb_build_array(jsonb_build_object('stop', :'s3', 'at', '07:00'), jsonb_build_object('stop', :'s4', 'at', '07:10')))) as st2 \gset
select (tr_sync_riders() ->> 'added')::int as n1 \gset
reset role;
select id as r_ava from tr_riders where student = :'AVA' \gset
select id as r_cal from tr_riders where student = :'CAL' \gset
select org_id as org from tr_riders limit 1 \gset
set role authenticated;
:as
select t_allowed(tr_assign_rider(:'r_ava', :'run_a', :'s2')) as a1 \gset
select t_allowed(tr_assign_rider(:'r_cal', :'run_b', :'s3')) as a2 \gset
reset role;
update tr_assignments set starts_on = :'d1' where rider in (:'r_ava', :'r_cal');   -- in force on the days below
set role authenticated;
:as
select t_ok(:'st1'::boolean and :'st2'::boolean and :'a1'::boolean and :'a2'::boolean, 'Set up: two runs with a bus each, a rider on each');

-- ------------------------------------------------------------------ who opens the live view
\set WHO :DRV
:as
select t_ok(tr_live() is null and not t_allowed(tr_simulate_now()), 'A driver opens no live view and moves no simulated bus');
\set WHO :TCH
:as
select t_ok(tr_live() is null, 'A teacher opens no live view');

-- ------------------------------------------------------------------ the simulator only drives demo districts
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_simulate_now()) and not (tr_live() ->> 'simulated')::boolean,
            'In a real district nobody moves a simulated bus, and the live view does not call its buses simulated');
reset role;
select set_config('k12.org', :'org', false) \gset
select t_ok((_tr_simulate((:'d1'::date + time '06:58') at time zone :'tz') ->> 'positions')::int = 0 and not exists (select 1 from tr_positions),
            'The simulator writes nothing in a real district, so no parent can be shown a made-up bus');
update organizations set kind = 'demo' where id = :'org';

-- ------------------------------------------------------------------ the simulator drives the day (a demo district)
select t_ok((select count(*) from (select _tr_sim_delay(r, :'d1'::date) as m from unnest(array[:'run_a', :'run_b']::uuid[]) r) x where m = 12) = 1
        and (select count(*) from (select _tr_sim_delay(r, :'d1'::date) as m from unnest(array[:'run_a', :'run_b']::uuid[]) r) x where m = 0) = 1,
            'The simulator runs exactly one run a day twelve minutes late, so the demo always shows one');
select case when _tr_sim_delay(:'run_a', :'d1'::date) = 12 then :'run_a' else :'run_b' end as late_run,
       case when _tr_sim_delay(:'run_a', :'d1'::date) = 12 then :'run_b' else :'run_a' end as ontime_run \gset
select (_tr_simulate((:'d1'::date + time '06:40') at time zone :'tz') ->> 'positions')::int as p0 \gset
select (_tr_simulate((:'d1'::date + time '06:58') at time zone :'tz') ->> 'positions')::int as p1 \gset
select t_ok(:p0 = 0 and :p1 >= 2, 'Before a run starts no bus reports; once runs start, each bus reports');
select (_tr_simulate((:'d1'::date + time '07:40') at time zone :'tz') ->> 'positions')::int as p2 \gset
select t_ok((select count(*) from tr_stop_visits v join tr_run_stops rs on rs.id = v.run_stop where v.day = :'d1' and v.reached_at is not null) = 4,
            'A bus the simulator drives reaches every stop of its run, even when nobody looked while it drove');
select t_ok((select bool_and(abs(extract(epoch from v.reached_at - ((:'d1'::date + rs.at) at time zone :'tz')) / 60
                 - case when rs.run = :'late_run'::uuid then 12 else 0 end) < 0.6)
               from tr_stop_visits v join tr_run_stops rs on rs.id = v.run_stop where v.day = :'d1'),
            'It reaches each stop at the stop''s time, and twelve minutes after it on the late run');
select t_ok((select count(*) = 1 and bool_and(simulated and run = :'late_run'::uuid and minutes >= 10) from tr_late_runs where day = :'d1')
        and not exists (select 1 from events where name = 'transportation.run.late')
        and not exists (select 1 from notifications where topic = 'transportation.run_late')
        and not exists (select 1 from email_outbox where kind = 'transportation_late'),
            'The simulator''s late run is marked simulated and tells no one: no event, no notice, no email');
set role authenticated;
\set WHO :ROU
:as
select tr_live((:'d1'::date + time '07:16') at time zone :'tz') as lv \gset
select t_ok((:'lv'::jsonb ->> 'provider') = 'Simulator' and (:'lv'::jsonb ->> 'school_day')::boolean
        and (select x ->> 'state' from jsonb_array_elements(:'lv'::jsonb -> 'runs') x where x ->> 'run' = :'late_run') = 'Late'
        and (select (x ->> 'minutes_late')::int from jsonb_array_elements(:'lv'::jsonb -> 'runs') x where x ->> 'run' = :'late_run') between 10 and 13
        and (select x ->> 'state' from jsonb_array_elements(:'lv'::jsonb -> 'runs') x where x ->> 'run' = :'ontime_run') = 'Done'
        and jsonb_array_length(:'lv'::jsonb -> 'buses') = 2,
            'Looking back at 7:16, the live view shows the late run late by its minutes, the other run done and both buses on the map');
select t_ok(:'lv'::text !~ 'home|Ava|Cal|rider|Elm|Oak|Mill|Birch', 'The live view names no rider, holds no home and lists no stop');
select t_ok(tr_run_actual(:'late_run', :'d1') -> 'stops' -> 0 ->> 'planned' is not null
        and (tr_run_actual(:'late_run', :'d1') -> 'stops' -> 0 ->> 'state') = 'Reached'
        and (tr_run_actual(:'late_run', :'d1') -> 'stops' -> 0 ->> 'minutes_off')::int = 12,
            'Planned against actual: each stop with its time, when the bus reached it and by how much');
select t_ok(t_allowed(tr_simulate_now()), 'Office staff may move the simulated buses to now while the district uses the simulator');

-- ------------------------------------------------------------------ a real feed: Zonar units (a real district again)
reset role;
update organizations set kind = 'district' where id = :'org';
set role authenticated;
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_set_gps_unit(:'bus14', 'Z-14')), 'A Specialist does not tie a bus to a GPS unit');
\set WHO :DIRT
:as
select t_ok(t_allowed(tr_set_gps_unit(:'bus14', 'Z-14')) and t_allowed(tr_set_gps_unit(:'bus15', 'Z-15'))
        and not t_allowed(tr_set_gps_unit(:'bus15', 'Z-14')), 'A Manager ties each bus to its unit, and one unit to one bus only');
reset role;
update settings set value = '"Zonar"'::jsonb where key = 'transportation_gps_provider';
set role authenticated;
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_simulate_now()), 'Once the district uses Zonar, nobody moves a simulated bus');

reset role;
select set_config('k12.org', :'org', false) \gset
select tr_record_positions(:'org', 'zonar', jsonb_build_array(
  jsonb_build_object('unit', 'Z-99', 'at', (:'d2'::date + time '07:00') at time zone :'tz', 'lat', 29.6, 'lng', -95.6),
  jsonb_build_object('unit', 'Z-14', 'at', (:'d2'::date + time '07:00') at time zone :'tz', 'lat', 291.6, 'lng', -95.6),
  jsonb_build_object('unit', 'Z-14', 'at', (:'d2'::date + time '07:00') at time zone :'tz', 'lat', 29.6, 'lng', -95.6, 'speed_mph', 0),
  jsonb_build_object('unit', 'Z-14', 'at', (:'d2'::date + time '07:06') at time zone :'tz', 'lat', 29.6101, 'lng', -95.6101, 'speed_mph', 3))) as rec \gset
select t_ok((:'rec'::jsonb ->> 'taken')::int = 2 and (:'rec'::jsonb ->> 'unknown')::int = 1 and (:'rec'::jsonb ->> 'refused')::int = 1,
            'A reading from an unknown unit is counted and dropped; one with an impossible point is refused');
select t_ok((select reached_at = (:'d2'::date + time '07:06') at time zone :'tz' from tr_stop_visits v join tr_run_stops rs on rs.id = v.run_stop
              where rs.run = :'run_a' and rs.stop = :'s1' and v.day = :'d2'),
            'Bus 14 within reach of its first stop at 7:06 reaches it then');
set role authenticated;
\set WHO :ROU
:as
select t_ok((select x ->> 'state' from jsonb_array_elements(tr_live((:'d2'::date + time '07:20') at time zone :'tz') -> 'runs') x where x ->> 'run' = :'run_a') = 'No signal',
            'At 7:20 with nothing heard since 7:06, the run shows no signal, not late');
reset role;
select set_config('k12.org', :'org', false) \gset
select tr_record_positions(:'org', 'zonar', jsonb_build_array(
  jsonb_build_object('unit', 'Z-14', 'at', (:'d2'::date + time '07:25') at time zone :'tz', 'lat', 29.615, 'lng', -95.615, 'speed_mph', 0))) as rec2 \gset
select t_ok((select count(*) = 1 and bool_and(not simulated and minutes = 13) from tr_late_runs where day = :'d2' and run = :'run_a'),
            'At 7:25, thirteen minutes past the 7:12 stop it has not reached, the run is late');
select t_ok((select count(*) = 1 and bool_and(payload ->> 'run' = :'run_a' and (payload ->> 'minutes')::int = 13 and payload ? 'day'
               and payload::text !~ 'Oak|Elm|29\.6|stop|home|rider') from events where name = 'transportation.run.late'),
            'Real lateness raises one event, with the run, the day and the minutes, and no stop, point or rider');
select t_ok((select count(*) = 1 and bool_and(person = :'DIRT'::uuid and body ~ '14' and body ~ '13 minutes' and body !~ 'Oak|Elm')
               from notifications where topic = 'transportation.run_late'),
            'The department head is told in the app which bus and how late, with no stop');
select tr_record_positions(:'org', 'zonar', jsonb_build_array(
  jsonb_build_object('unit', 'Z-14', 'at', (:'d2'::date + time '07:27') at time zone :'tz', 'lat', 29.616, 'lng', -95.616))) as rec3 \gset
select t_ok((select minutes from tr_late_runs where day = :'d2' and run = :'run_a') = 15
        and (select count(*) from events where name = 'transportation.run.late') = 1
        and (select count(*) from notifications where topic = 'transportation.run_late') = 1,
            'Still late two minutes on: the minutes grow, and nobody is told twice');
select t_ok(not exists (select 1 from email_outbox where kind = 'transportation_late'), 'Families get no email unless the district turns it on');
select tr_record_positions(:'org', 'zonar', jsonb_build_array(
  jsonb_build_object('unit', 'Z-14', 'at', (:'d2'::date + time '07:29') at time zone :'tz', 'lat', 29.62, 'lng', -95.62))) as rec4 \gset
select t_ok((select v.reached_at is not null from tr_stop_visits v join tr_run_stops rs on rs.id = v.run_stop where rs.run = :'run_a' and rs.stop = :'s2' and v.day = :'d2'),
            'Bus 14 reaches its second stop at 7:29');

-- A bus seen at a later stop has passed the earlier one, even when no reading fell near it. Driving by a later stop
-- long before its time is not reaching it.
select tr_record_positions(:'org', 'zonar', jsonb_build_array(
  jsonb_build_object('unit', 'Z-15', 'at', (:'d2'::date + time '06:46') at time zone :'tz', 'lat', 29.64, 'lng', -95.64))) as rec5a \gset
select t_ok(not exists (select 1 from tr_stop_visits v join tr_run_stops rs on rs.id = v.run_stop where rs.run = :'run_b' and v.day = :'d2'),
            'A bus driving by a later stop well before its time has not reached it, and the stops before it are not marked passed');
select tr_record_positions(:'org', 'zonar', jsonb_build_array(
  jsonb_build_object('unit', 'Z-15', 'at', (:'d2'::date + time '07:09') at time zone :'tz', 'lat', 29.64, 'lng', -95.64))) as rec5 \gset
select t_ok((select v.reached_at is null and v.passed from tr_stop_visits v join tr_run_stops rs on rs.id = v.run_stop where rs.run = :'run_b' and rs.stop = :'s3' and v.day = :'d2'),
            'Bus 15 seen at its second stop has passed its first, with no time claimed for it');

-- ------------------------------------------------------------------ acknowledging a late run
set role authenticated;
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_acknowledge_late(:'run_a', :'d2', 'Seen')), 'A driver does not acknowledge a late run from the office view');
\set WHO :ROU
:as
select t_ok(t_allowed(tr_acknowledge_late(:'run_a', :'d2', 'Called the driver: stuck behind a train')), 'Office staff acknowledge a late run with a note');
reset role;
select t_ok((select acknowledged_by = :'ROU'::uuid and note ~ 'train' from tr_late_runs where day = :'d2' and run = :'run_a'), 'The acknowledgement keeps who and the note');

-- ------------------------------------------------------------------ families, when the district turns it on
update settings set value = 'true'::jsonb where key = 'transportation_family_late_email';
select set_config('k12.org', :'org', false) \gset
begin;
insert into court_orders (order_no, student, document_sha256, uploaded_by, review_status, reviewed_by, reviewed_at, effective_date)
  values (902, :'AVA', repeat('b', 64), :'DIRT', 'reviewed', :'DIRT', now(), current_date - 1) returning id as co0 \gset
insert into court_order_effects (court_order, guardian, permission, effect) values (:'co0', :'MOM', 'authorized_pickup', 'deny');
select tr_record_positions(:'org', 'zonar', jsonb_build_array(
  jsonb_build_object('unit', 'Z-14', 'at', (:'d3'::date + time '07:04') at time zone :'tz', 'lat', 29.6101, 'lng', -95.6101),
  jsonb_build_object('unit', 'Z-14', 'at', (:'d3'::date + time '07:26') at time zone :'tz', 'lat', 29.615, 'lng', -95.615))) as rec6x \gset
select t_ok(not exists (select 1 from email_outbox where kind = 'transportation_late') and exists (select 1 from tr_late_runs where day = :'d3' and run = :'run_a'),
            'A parent an order keeps from pickup gets no late-bus email, though the run is late');
rollback;
select tr_record_positions(:'org', 'zonar', jsonb_build_array(
  jsonb_build_object('unit', 'Z-14', 'at', (:'d3'::date + time '07:04') at time zone :'tz', 'lat', 29.6101, 'lng', -95.6101),
  jsonb_build_object('unit', 'Z-14', 'at', (:'d3'::date + time '07:26') at time zone :'tz', 'lat', 29.615, 'lng', -95.615))) as rec6 \gset
select t_ok((select count(*) = 1 and bool_and(to_email = 'maria@example.org' and subject ~ '14' and body !~ 'Oak|Elm|29\.6|Ava|stop')
               from email_outbox where kind = 'transportation_late'),
            'With the setting on, the parent of a rider whose stop the bus has not reached gets one email: the bus and how late, no stop or name');
select tr_record_positions(:'org', 'zonar', jsonb_build_array(
  jsonb_build_object('unit', 'Z-14', 'at', (:'d3'::date + time '07:28') at time zone :'tz', 'lat', 29.616, 'lng', -95.616))) as rec7 \gset
select t_ok((select count(*) from email_outbox where kind = 'transportation_late') = 1, 'And only one, however long the bus stays late');

-- ------------------------------------------------------------------ the parent's card
select set_config('k12.org', :'org', false) \gset
select _tr_family_bus(:'AVA', :'MOM', (:'d3'::date + time '07:28') at time zone :'tz') as fb \gset
select t_ok((:'fb'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'fb'::jsonb -> 'rides') = 1
        and (:'fb'::jsonb -> 'rides' -> 0 ->> 'stop') = 'Oak Park gate' and (:'fb'::jsonb -> 'rides' -> 0 ->> 'bus') = '14'
        and (:'fb'::jsonb -> 'rides' -> 0 ->> 'state') = 'Late' and (:'fb'::jsonb -> 'rides' -> 0 -> 'near') is not null,
            'A parent sees their child''s own stop, its time, the bus number, that it is late, and the bus when it is near the stop');
select t_ok(:'fb'::text !~ 'Mill|Birch|Elm|Cal|Ben|29\.610000|29\.63|29\.64', 'The card holds no other stop, no stop''s point and no other rider');
select _tr_family_bus(:'AVA', :'MOM', (:'d3'::date + time '07:05') at time zone :'tz') as fb2 \gset
select t_ok((:'fb2'::jsonb -> 'rides' -> 0 -> 'near') = 'null'::jsonb and (:'fb2'::jsonb -> 'rides' -> 0 ->> 'near_note') ~ 'not near',
            'When the bus is not near the stop, the parent is told so and is not shown where it is');
select _tr_family_bus(:'AVA', :'MOM', (:'d3'::date + time '07:50') at time zone :'tz') as fb3 \gset
select t_ok((:'fb3'::jsonb -> 'rides' -> 0 -> 'near') = 'null'::jsonb, 'Once the reading is old the bus is not shown, even where it last was near');
select t_ok(not (_tr_family_bus(:'CAL', :'MOM', (:'d3'::date + time '07:28') at time zone :'tz') ->> 'allowed')::boolean,
            'Not the parent of that student: refused');
begin;
insert into student_restricted_contacts (student, email, reason, set_by) values (:'AVA', 'maria@example.org', 'Protective order', :'DIRT');
select t_ok(not (_tr_family_bus(:'AVA', :'MOM', (:'d3'::date + time '07:28') at time zone :'tz') ->> 'allowed')::boolean,
            'A contact the campus restricted sees nothing of the bus');
rollback;
begin;
insert into court_orders (order_no, student, document_sha256, uploaded_by, review_status, reviewed_by, reviewed_at, effective_date)
  values (901, :'AVA', repeat('a', 64), :'DIRT', 'reviewed', :'DIRT', now(), current_date - 1) returning id as co \gset
insert into court_order_effects (court_order, guardian, permission, effect) values (:'co', :'MOM', 'authorized_pickup', 'deny');
select t_ok(not (_tr_family_bus(:'AVA', :'MOM', (:'d3'::date + time '07:28') at time zone :'tz') ->> 'allowed')::boolean,
            'A reviewed order that denies pickup hides the bus and the stop');
rollback;
begin;
insert into court_orders (order_no, student, document_sha256, uploaded_by, review_status, reviewed_by, reviewed_at, effective_date)
  values (903, :'AVA', repeat('c', 64), :'DIRT', 'reviewed', :'DIRT', now(), current_date - 1) returning id as co2 \gset
insert into court_order_effects (court_order, guardian, permission, effect) values (:'co2', :'MOM', 'contact_restrictions', 'limit');
select t_ok(not (_tr_family_bus(:'AVA', :'MOM', (:'d3'::date + time '07:28') at time zone :'tz') ->> 'allowed')::boolean,
            'An order that restricts contact hides the bus and the stop');
rollback;
begin;
insert into guardians (id, full_name, email) values ('f1000000-0000-0000-0000-0000000000f9', 'Pat Sample', 'pat@example.org');
insert into student_guardians (student, guardian, relationship, is_primary, identity_verified, address_confidential)
  values (:'AVA', 'f1000000-0000-0000-0000-0000000000f9', 'parent', false, true, true);
select t_ok(not (_tr_family_bus(:'AVA', :'MOM', (:'d3'::date + time '07:28') at time zone :'tz') ->> 'allowed')::boolean
        and (_tr_family_bus(:'AVA', 'f1000000-0000-0000-0000-0000000000f9', (:'d3'::date + time '07:28') at time zone :'tz') ->> 'allowed')::boolean,
            'When the campus keeps one guardian''s address confidential, the other guardian is not shown the stop; the protected guardian still is');
rollback;
begin;
update student_guardians set identity_verified = false where student = :'AVA' and guardian = :'MOM';
select t_ok(not (_tr_family_bus(:'AVA', :'MOM', (:'d3'::date + time '07:28') at time zone :'tz') ->> 'allowed')::boolean,
            'A parent the campus has not verified sees nothing');
rollback;
set role authenticated;
\set WHO :MOMU
:as
select t_ok((tr_family_bus(:'AVA') ->> 'allowed')::boolean and not (tr_family_bus(:'CAL') ->> 'allowed')::boolean,
            'Signed in, the parent opens the card for their own child only');
reset role;
select t_ok((select count(*) from disclosure_log where student = :'AVA' and guardian = :'MOM' and area = 'transportation') = 1
        and not exists (select 1 from disclosure_log where student = :'CAL' and area = 'transportation'),
            'Each time a parent opens the card it is logged as a disclosure, as for the rest of the portal; a refusal is not');
set role authenticated;
\set WHO :ROU
:as
select t_ok(not (tr_family_bus(:'AVA') ->> 'allowed')::boolean, 'Staff do not open a parent''s card');

-- ------------------------------------------------------------------ the end of a run
-- A bus that reaches the school (or, from school, its depot) has finished, even when no reading fell near its last stop.
reset role;
select set_config('k12.org', :'org', false) \gset
insert into tr_campus_points (campus, lat, lng, landmark) values (:'RBE', 29.650000, -95.650000, 'Front door bus loop');
select tr_record_positions(:'org', 'zonar', jsonb_build_array(
  jsonb_build_object('unit', 'Z-14', 'at', (:'d3'::date + time '07:40') at time zone :'tz', 'lat', 29.65, 'lng', -95.65))) as rec9 \gset
select t_ok(_tr_run_state(:'run_a', :'d3', (:'d3'::date + time '07:41') at time zone :'tz') ->> 'state' = 'Done'
        and (select cleared_at is not null from tr_late_runs where run = :'run_a' and day = :'d3')
        and _tr_run_state(:'run_a', :'d3', (:'d3'::date + time '07:30') at time zone :'tz') ->> 'state' <> 'Done',
            'A bus that reaches the school has finished its run, with no late alarm left; looking back before then, it had not');
set role authenticated;

-- ------------------------------------------------------------------ the Zonar connection
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_gps_connection_save('acme', 'https://omi.zonarsystems.net/interface.php')), 'A Specialist does not set up the Zonar connection');
\set WHO :DIRT
:as
select t_ok(not t_allowed(tr_gps_connection_save('acme', 'http://omi.zonarsystems.net/interface.php'))
        and not t_allowed(tr_gps_connection_save('acme', 'https://zonarsystems.net.example.com/interface.php'))
        and not t_allowed(tr_gps_connection_save('acme', 'https://omi.zonarsystems.net/interface.php?user=x'))
        and t_allowed(tr_gps_connection_save('acme', 'https://omi.zonarsystems.net/interface.php')),
            'A Manager sets up the connection, only to an https address on Zonar''s own domain with nothing in its query');
reset role;
select tr_gps_due() as due \gset
select t_ok(jsonb_array_length(:'due'::jsonb) = 1 and (:'due'::jsonb -> 0 ->> 'org') = :'org' and (:'due'::jsonb -> 0 ->> 'owner') = :'DIRT'
        and (:'due'::jsonb -> 0 ->> 'base_url') ~ '^https://omi\.zonarsystems\.net/' and :'due'::text !~ 'password|secret',
            'The puller is told which districts use Zonar, where, and whose saved sign-in to use, and never a password');
select tr_gps_pulled(:'org', 'zonar', 'The Zonar request answered 401.') as pl \gset
set role authenticated;
\set WHO :DIRT
:as
select t_ok((tr_live() -> 'connection' ->> 'last_error') ~ '401' and tr_live() -> 'connection' ->> 'account' = 'acme', 'A Manager sees the connection and its last error');
\set WHO :ROU
:as
select t_ok(tr_live() -> 'connection' is null, 'Office staff below Manager do not see the connection');

-- ------------------------------------------------------------------ positions are kept only so long
reset role;
insert into tr_positions (org_id, vehicle, at, lat, lng, source) values (:'org', :'bus14', now() - interval '40 days', 29.6, -95.6, 'zonar');
select tr_record_positions(:'org', 'zonar', jsonb_build_array(jsonb_build_object('unit', 'Z-14', 'at', now(), 'lat', 29.6, 'lng', -95.6))) as rec8 \gset
select t_ok(not exists (select 1 from tr_positions where at < now() - interval '31 days'), 'Readings older than the district''s days are removed');
select t_ok(not exists (select 1 from pg_proc where proname in ('tr_record_positions', 'tr_gps_due', 'tr_gps_pulled', '_tr_simulate', '_tr_family_bus')
              and has_function_privilege('authenticated', oid, 'execute')),
            'Only the server records readings, lists what to pull, runs the simulator by the clock or opens a card for a given parent');
