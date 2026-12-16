-- fixture: none
-- Transportation Stack, phase 5 (0241): scenarios. A scenario is a whole proposed set of runs, kept apart from what is
-- in force. It is compared, driven as a dry run, published a campus or a tier at a time, and can be rolled back. The
-- built-in planner proposes inside a draft and says its numbers are estimates. Notices are drafts a person sends.
-- Run: core/tests/run.sh stacks/transportation/tests/scenarios.test.sql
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
select _tr_today() as today \gset

select t_ok(not exists (select 1 from unnest(array['tr_scenarios', 'tr_scenario_runs', 'tr_scenario_stops', 'tr_scenario_riders', 'tr_dry_runs', 'tr_publications',
              'tr_publication_runs', 'tr_publication_assignments', 'tr_notices']) t where has_table_privilege('authenticated', t, 'select')),
            'A screen never reads a scenario table: everything comes through a server function');
select t_ok((select count(*) from settings where key in ('transportation_estimate_speed_mph', 'transportation_bell_margin_minutes') and category = 'Transportation'
               and owner = 'department:transportation' and value_type = 'number') = 2,
            'The speed and the minutes before the bell behind an estimated time are district settings');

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
select t_ok(:'st1'::boolean and :'st2'::boolean and :'st3'::boolean and :'cp'::boolean and :'a1'::boolean and :'a2'::boolean and :'a3'::boolean, 'Set up: three runs in force with a rider on each');

-- ------------------------------------------------------------------ who starts a scenario
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_create_scenario('A driver''s plan')) and tr_scenarios() is null, 'A driver neither starts a scenario nor opens the list');
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_create_scenario('A teacher''s plan')) and tr_scenarios() is null, 'A teacher neither starts a scenario nor opens the list');
\set WHO :SUPT
:as
select t_ok(not t_allowed(tr_create_scenario('The superintendent''s plan')) and (tr_scenarios() ->> 'allowed')::boolean and not (tr_scenarios() ->> 'can_manage')::boolean,
            'The superintendent reads the scenarios and starts none');
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_create_scenario(' ')), 'A scenario needs a name');
select tr_create_scenario('Bell change', 'Fewer stops on B', current_date + 14) as c1 \gset
select :'c1'::jsonb ->> 'id' as scn \gset
select t_ok(t_allowed(:'c1'::jsonb) and (:'c1'::jsonb ->> 'runs')::int = 3 and (:'c1'::jsonb ->> 'riders')::int = 3, 'A new scenario starts as a copy of what is in force: its runs and where each rider boards');
select t_ok(not t_allowed(tr_create_scenario('bell change')), 'Two scenarios do not share a name');
select tr_scenarios() as ls \gset
select t_ok((:'ls'::jsonb ->> 'can_manage')::boolean and not (:'ls'::jsonb ->> 'can_publish')::boolean and :'ls'::jsonb #>> '{scenarios,0,name}' = 'Bell change' and :'ls'::jsonb #>> '{scenarios,0,state}' = 'Draft',
            'The list shows the scenario as a draft, and a Specialist builds but does not publish');

select tr_scenario(:'scn') as d \gset
select x ->> 'id' as sa from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'name' = 'Riverbend morning A' \gset
select x ->> 'id' as sb from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'name' = 'Riverbend morning B' \gset
select x ->> 'id' as so from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'name' = 'Oak morning' \gset
select t_ok(jsonb_array_length(:'d'::jsonb -> 'runs') = 3
            and (select (x ->> 'riders')::int = 1 and jsonb_array_length(x -> 'stops') = 2 and x #>> '{stops,1,name}' = 'Oak Park gate' and x #>> '{stops,1,at}' = '07:12' and (x #>> '{stops,1,riders}')::int = 1
                        and not (x ->> 'changed')::boolean and (x ->> 'seats')::int = 40 and x ->> 'driver_name' = 'Dev Barton'
                   from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'id' = :'sa'),
            'A scenario shows each run with its bus, its driver, its stops and how many board at each');
select t_ok(:'d'::text !~ '\mAva\M|\mCal\M|\mBen\M|Sample|home_lat|S-100' and not (:'d'::jsonb ? 'riders'), 'A scenario shows counts, never who boards where');

select tr_scenario_compare(:'scn') as k \gset
select t_ok((:'k'::jsonb ->> 'riders_moved')::int = 0 and (:'k'::jsonb #>> '{in_force,runs}')::int = 3 and (:'k'::jsonb #>> '{scenario,runs}')::int = 3
            and (:'k'::jsonb #>> '{in_force,buses}')::int = 2 and (:'k'::jsonb #>> '{scenario,buses}')::int = 2 and (:'k'::jsonb ->> 'riders_without_seat')::int = 0,
            'A fresh copy compares as no change');
select t_ok((:'k'::jsonb #>> '{in_force,miles}')::numeric > 0 and (:'k'::jsonb #>> '{in_force,miles_known_for}')::int = 2 and :'k'::jsonb ->> 'miles_note' like '%estimate%' and :'k'::jsonb ->> 'miles_note' like '%not road%',
            'Miles are an estimate from straight lines, counted only for runs whose points are all on file, and the compare says so');
select t_ok((:'k'::jsonb #>> '{in_force,longest_minutes}')::int = 10 and :'k'::jsonb ->> 'minutes_note' like '%first stop%last stop%', 'Time on a run is read from the stop times a person entered, first stop to last');

-- ------------------------------------------------------------------ editing a draft leaves what is in force alone
select t_ok(not t_allowed(tr_scenario_set_stops(:'sb', jsonb_build_array(jsonb_build_object('stop', :'s4', 'at', '07:10')))), 'A stop where riders board in the scenario is not taken off its run');
select t_ok(not t_allowed(tr_scenario_set_stops(:'sb', jsonb_build_array(jsonb_build_object('stop', :'s3', 'at', '7 o''clock'), jsonb_build_object('stop', :'s4')))), 'A stop time is a 24-hour time');
select tr_scenario_move_stop(:'sb', :'s3', :'sa') as mv \gset
select tr_scenario(:'scn') as d \gset
select t_ok(t_allowed(:'mv'::jsonb) and (:'mv'::jsonb ->> 'riders')::int = 1
            and (select jsonb_array_length(x -> 'stops') = 3 and x #>> '{stops,2,name}' = 'Mill Lane' and (x ->> 'riders')::int = 2 and (x ->> 'changed')::boolean from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'id' = :'sa')
            and (select jsonb_array_length(x -> 'stops') = 1 and (x ->> 'riders')::int = 0 from jsonb_array_elements(:'d'::jsonb -> 'runs') x where x ->> 'id' = :'sb'),
            'Moving a stop to another run takes its riders with it');
select t_ok(not t_allowed(tr_scenario_move_stop(:'sa', :'s2', :'so')), 'A stop does not move to a run for another campus while riders board there');
select t_allowed(tr_scenario_set_stops(:'sa', jsonb_build_array(jsonb_build_object('stop', :'s3', 'at', '06:58'), jsonb_build_object('stop', :'s2', 'at', '07:06'), jsonb_build_object('stop', :'s1', 'at', '07:12')))) as reord \gset
select t_ok(:'reord'::boolean, 'A run''s stops are put in a new order with new times');
select t_ok(not t_allowed(tr_scenario_save_run(:'scn', :'sa', :'r14', 'Riverbend morning A', 'From school', :'tier', :'RBE')) and not t_allowed(tr_scenario_save_run(:'scn', :'sa', :'r14', 'Riverbend morning A', 'To school', :'tier', :'OAK')),
            'A run that stands for one in force keeps its direction and its campus');
select t_allowed(tr_scenario_save_run(:'scn', :'sb', :'r15', 'Riverbend morning B', 'To school', :'tier', :'RBE', false)) as closed \gset
select t_ok(:'closed'::boolean, 'A run with no riders in the scenario is set to close');
select tr_scenario_save_run(:'scn', null, null, 'Riverbend morning C', 'To school', :'tier', :'RBE') as nr \gset
select :'nr'::jsonb ->> 'id' as sc \gset
select t_ok(t_allowed(:'nr'::jsonb) and :'sc' is not null, 'A new run is added to the scenario, with or without a bus yet');
select tr_scenario_compare(:'scn') as k \gset
select t_ok((:'k'::jsonb ->> 'riders_moved')::int = 1 and (:'k'::jsonb ->> 'runs_closed')::int = 1 and (:'k'::jsonb ->> 'runs_new')::int = 1 and (:'k'::jsonb ->> 'runs_changed')::int = 1
            and (:'k'::jsonb #>> '{scenario,runs}')::int = 3 and (:'k'::jsonb #>> '{scenario,buses}')::int = 1 and (:'k'::jsonb #>> '{scenario,longest_minutes}')::int = 14
            and (select (x ->> 'riders_moved')::int = 1 and (x ->> 'runs_changed')::int = 1 from jsonb_array_elements(:'k'::jsonb -> 'stages') x where x ->> 'campus' = :'RBE')
            and (select (x ->> 'riders_moved')::int = 0 from jsonb_array_elements(:'k'::jsonb -> 'stages') x where x ->> 'campus' = :'OAK'),
            'The compare counts riders moved, runs closed, new and changed, buses and time, and breaks it down by campus');
reset role;
select t_ok((select array_agg(stop order by seq) from tr_run_stops where run = :'run_a') = array[:'s1', :'s2']::uuid[] and (select active from tr_runs where id = :'run_b')
            and (select run = :'run_b' and stop = :'s3' from tr_assignments where rider = :'r_cal' and ends_on is null) and (select count(*) from tr_runs) = 3,
            'Nothing in force changed while the draft was edited');
set role authenticated;

-- ------------------------------------------------------------------ one rider placed by hand
select t_ok(not t_allowed(tr_scenario_place_rider(:'scn', :'r_ben', :'sa', :'s1')), 'A rider is not placed on a run for another campus');
select t_ok(not t_allowed(tr_scenario_place_rider(:'scn', :'r_ava', :'sa', :'s4')), 'A rider is placed at a stop the run makes');
select tr_scenario_place_rider(:'scn', :'r_ava', :'sa', :'s1') as pl \gset
select t_ok(t_allowed(:'pl'::jsonb) and (tr_scenario_compare(:'scn') ->> 'riders_moved')::int = 2, 'A rider is placed at another stop of the run');
select tr_scenario_place_rider(:'scn', :'r_ava', :'sa', :'s2') as pl \gset
select t_ok(t_allowed(:'pl'::jsonb) and (tr_scenario_compare(:'scn') ->> 'riders_moved')::int = 1, 'And put back');

-- ------------------------------------------------------------------ the check card before a publish
\set WHO :DIRT
:as
select tr_publish_check(:'scn', :'RBE') as pc \gset
select t_ok(not (:'pc'::jsonb ->> 'can_publish')::boolean
            and exists (select 1 from jsonb_array_elements(:'pc'::jsonb -> 'checks') x where x ->> 'name' = 'Dry run started' and (x ->> 'ok') = 'false'),
            'A draft is not published: the dry run comes first');
select t_ok(not t_allowed(tr_publish(:'scn', :'RBE')), 'The server refuses to publish a draft');
select t_ok(not t_allowed(tr_publish_check(:'scn', null, null)), 'A stage is a campus, a tier, or both');
\set WHO :ROU
:as
select t_ok(t_allowed(tr_scenario_set_state(:'scn', 'Dry run')) and not t_allowed(tr_scenario_set_state(:'scn', 'Published')), 'A Specialist starts the dry run; nobody sets a scenario to Published by hand');
\set WHO :DIRT
:as
select tr_publish_check(:'scn', :'RBE') as pc \gset
select t_ok(not (:'pc'::jsonb ->> 'can_publish')::boolean
            and exists (select 1 from jsonb_array_elements(:'pc'::jsonb -> 'checks') x where x ->> 'name' = 'A bus for every run' and (x ->> 'ok') = 'false' and x ->> 'text' like '%Riverbend morning C%')
            and exists (select 1 from jsonb_array_elements(:'pc'::jsonb -> 'checks') x where x ->> 'name' = 'Dry runs' and (x ->> 'ok') = 'false' and x ->> 'text' like '%Riverbend morning A%'),
            'The card stops on a run with no bus and on a changed run nobody has driven');
\set WHO :ROU
:as
select t_ok(t_allowed(tr_scenario_save_run(:'scn', :'sc', :'r15', 'Riverbend morning C', 'To school', :'tier', :'RBE')) and t_allowed(tr_scenario_set_stops(:'sc', jsonb_build_array(jsonb_build_object('stop', :'s4', 'at', '07:10')))),
            'The new run gets a bus and a stop');
select t_ok(not t_allowed(tr_record_dry_run(:'sa', :'drv', :'today'::date, 'Problem')) and not t_allowed(tr_record_dry_run(:'sa', :'drv', (:'today'::date + 3), 'Works')) and not t_allowed(tr_record_dry_run(:'sa', gen_random_uuid(), current_date, 'Works')),
            'A dry run names a driver on file and a day that has come, and a problem says what it was');
select t_ok(t_allowed(tr_record_dry_run(:'sa', :'drv', :'today'::date, 'Problem', 'The turn at Mill Lane is too tight for bus 14')), 'A dry run that found a problem is written down');
\set WHO :DIRT
:as
select t_ok(exists (select 1 from jsonb_array_elements(tr_publish_check(:'scn', :'RBE') -> 'checks') x where x ->> 'name' = 'Dry runs' and (x ->> 'ok') = 'false' and x ->> 'text' like '%problem%'),
            'A dry run that found a problem does not clear the run');
\set WHO :ROU
:as
select t_ok(t_allowed(tr_record_dry_run(:'sa', :'drv', :'today'::date, 'Works')) and t_allowed(tr_record_dry_run(:'sc', :'drv', :'today'::date, 'Works')), 'Dry runs that worked are written down');
select t_allowed(tr_scenario_set_stops(:'sa', jsonb_build_array(jsonb_build_object('stop', :'s3', 'at', '06:57'), jsonb_build_object('stop', :'s2', 'at', '07:06'), jsonb_build_object('stop', :'s1', 'at', '07:12')))) as again \gset
\set WHO :DIRT
:as
select t_ok(:'again'::boolean and exists (select 1 from jsonb_array_elements(tr_publish_check(:'scn', :'RBE') -> 'checks') x where x ->> 'name' = 'Dry runs' and (x ->> 'ok') = 'false'),
            'Changing a run''s stops after its dry run asks for another dry run');
\set WHO :ROU
:as
select t_ok(t_allowed(tr_record_dry_run(:'sa', :'drv', :'today'::date, 'Works')), 'The run is driven again');
select t_ok(not t_allowed(tr_publish(:'scn', :'RBE')), 'A Specialist does not publish');

-- ------------------------------------------------------------------ notices are drafts a person sends
select tr_draft_notices(:'scn', :'RBE') as dn \gset
select tr_scenario(:'scn') as d \gset
select x ->> 'id' as n_par from jsonb_array_elements(:'d'::jsonb -> 'notices') x where x ->> 'audience' = 'Parents' \gset
select x ->> 'id' as n_drv from jsonb_array_elements(:'d'::jsonb -> 'notices') x where x ->> 'audience' = 'Drivers' and x ->> 'route_name' = 'Route 14' \gset
select t_ok(t_allowed(:'dn'::jsonb) and (:'dn'::jsonb ->> 'drafted')::int = 3 and jsonb_array_length(:'d'::jsonb -> 'notices') = 3, 'Notices are drafted: one for the campus''s families and one for each route with a changed run');
select t_ok((select x ->> 'body' !~ 'Elm|Oak Park|Mill Lane|Birch|0[67]:[0-9][0-9]' and x ->> 'body' ~ 'Riverbend Elementary' and x ->> 'state' = 'Draft' and x ->> 'body' !~ '\mAva\M|\mCal\M|\mBen\M|Sample'
               from jsonb_array_elements(:'d'::jsonb -> 'notices') x where x ->> 'id' = :'n_par'),
            'The families'' notice names the campus and the day, and never a stop, a time or a child');
select t_ok((select x ->> 'body' ~ 'Mill Lane' and x ->> 'body' ~ '06:57' and x ->> 'body' ~ 'Riverbend morning A' and x ->> 'body' !~ '\mAva\M|\mCal\M|\mBen\M|Sample' and x ->> 'body' !~ 'Oak morning'
               from jsonb_array_elements(:'d'::jsonb -> 'notices') x where x ->> 'id' = :'n_drv'),
            'A driver''s notice lists the changed run''s stops and times, and no rider');
select t_ok(:'d'::jsonb ->> 'notices_note' like '%sends nothing%', 'The screen says the system sends nothing');
select t_ok(not t_allowed(tr_mark_notice_sent(:'n_par', ' ')) and t_allowed(tr_save_notice(:'n_par', 'Bus changes at Riverbend', 'Dear families, bus routes for Riverbend Elementary change soon. Call the Transportation office to learn your child''s stop.'))
            and t_allowed(tr_mark_notice_sent(:'n_par', 'Emailed by the campus office')),
            'A person edits a notice, sends it outside the system, and says how it went');
select t_ok(not t_allowed(tr_save_notice(:'n_par', 'Changed after sending', 'A notice that was sent is not edited afterwards.')), 'A notice marked sent is not edited');
select t_ok((tr_draft_notices(:'scn', :'RBE') ->> 'drafted')::int = 2 and jsonb_array_length(tr_scenario(:'scn') -> 'notices') = 3, 'Drafting again replaces the drafts and keeps what was sent');

-- ------------------------------------------------------------------ publishing a stage
\set WHO :DIRT
:as
select tr_publish_check(:'scn', :'RBE') as pc \gset
select t_ok((:'pc'::jsonb ->> 'can_publish')::boolean and not exists (select 1 from jsonb_array_elements(:'pc'::jsonb -> 'checks') x where (x ->> 'ok') = 'false')
            and exists (select 1 from jsonb_array_elements(:'pc'::jsonb -> 'checks') x where x ->> 'name' = 'Notices' and x -> 'ok' = 'null'::jsonb and x ->> 'text' like '%Drivers%')
            and (:'pc'::jsonb #>> '{stage,riders_moved}')::int = 1 and (:'pc'::jsonb #>> '{stage,runs}')::int = 3,
            'With the dry runs done the stage can be published; a notice not yet sent is a warning a person reads');
select tr_publish(:'scn', :'RBE') as pb \gset
select :'pb'::jsonb ->> 'id' as pub \gset
reset role;
select id as run_c from tr_runs where name = 'Riverbend morning C' \gset
select t_ok(t_allowed(:'pb'::jsonb) and (:'pb'::jsonb ->> 'riders_moved')::int = 1 and :'pb'::jsonb ->> 'state' = 'Published in part', 'The Director publishes the Riverbend stage; Oak is still to come');
select t_ok((select array_agg(stop order by seq) from tr_run_stops where run = :'run_a') = array[:'s3', :'s2', :'s1']::uuid[] and (select to_char(at, 'HH24:MI') from tr_run_stops where run = :'run_a' and stop = :'s3') = '06:57'
            and not (select active from tr_runs where id = :'run_b') and (select active and route = :'r15' from tr_runs where id = :'run_c')
            and (select array_agg(stop order by seq) from tr_run_stops where run = :'run_c') = array[:'s4']::uuid[],
            'What is in force now has the scenario''s stops and times, the closed run is closed and the new run exists');
select t_ok((select run = :'run_a' and stop = :'s3' and starts_on = _tr_today() and publication = :'pub' from tr_assignments where rider = :'r_cal' and ends_on is null)
            and (select count(*) = 1 from tr_assignments where rider = :'r_cal' and ends_on is not null and end_reason = 'Scenario published')
            and (select count(*) = 1 from tr_assignments where rider = :'r_ava') and (select run = :'run_o' from tr_assignments where rider = :'r_ben' and ends_on is null),
            'The rider the scenario moved has a new assignment from today and the old one is ended; riders it did not move are untouched');
select t_ok((select count(*) = 1 from tr_versions where run = :'run_a' and label like 'Published%Bell change%'), 'The change to the run''s stops is in the map''s history, named for the scenario');
select t_ok((select count(*) = 1 and bool_and(payload ->> 'scenario' = :'scn' and (payload ->> 'riders_moved')::int = 1 and payload::text !~ 'Mill|29\.6|stop|home') from events where name = 'transportation.scenario.published'),
            'One event says a scenario was published, with ids and counts and no stop or home');
set role authenticated;
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_scenario_set_stops(:'sa', jsonb_build_array(jsonb_build_object('stop', :'s3'), jsonb_build_object('stop', :'s2'), jsonb_build_object('stop', :'s1'))))
            and not t_allowed(tr_scenario_move_stop(:'sa', :'s1', :'sc')), 'A published run of a scenario is not edited');
select t_ok((select (x ->> 'published')::boolean from jsonb_array_elements(tr_scenario(:'scn') -> 'runs') x where x ->> 'id' = :'sa')
            and (select not (x ->> 'published')::boolean from jsonb_array_elements(tr_scenario(:'scn') -> 'runs') x where x ->> 'id' = :'so'), 'The scenario shows which runs are published');
\set WHO :DIRT
:as
select t_ok(not t_allowed(tr_publish(:'scn', :'RBE')), 'A stage is published once');

-- Editing a scenario's stops locks the scenario first, as applying a routing answer and publishing do, so the three
-- cannot interleave (checked on the function's text: one session cannot race itself).
reset role;
select t_ok((select bool_and(p.prosrc ~ 'from tr_scenarios where id = [^;]*for update'
                            and strpos(p.prosrc, 'from tr_scenarios where id') < strpos(p.prosrc, 'for update;'))
               from pg_proc p where p.proname in ('tr_scenario_set_stops', 'tr_scenario_move_stop') and p.pronamespace = 'public'::regnamespace),
            'Setting a run''s stops and moving a stop lock the scenario before anything else');
set role authenticated;
:as
-- ------------------------------------------------------------------ rolling a stage back
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_roll_back(:'pub', 'The turn at Mill Lane does not work in the rain')), 'A Specialist does not roll back');
\set WHO :DIRT
:as
select t_ok(not t_allowed(tr_roll_back(:'pub', 'oops')), 'A rollback says why');
-- A rider's run before the publish may not be one this publish changed (another stage's, or edited in force since).
-- The rollback would put them back on it: if that run is now closed, or no longer makes their stop, it is refused.
reset role;
begin;
delete from tr_publication_runs where publication = :'pub' and run = :'run_b';
delete from tr_run_stops where run = :'run_b' and stop = :'s3';
set role authenticated;
:as
select tr_roll_back(:'pub', 'The turn at Mill Lane does not work in the rain') as rbx \gset
reset role;
select t_ok(not t_allowed(:'rbx'::jsonb) and :'rbx'::jsonb ->> 'reason' like '%Move them first%'
            and (select run = :'run_a' from tr_assignments where rider = :'r_cal' and ends_on is null)
            and (select rolled_back_at is null from tr_publications where id = :'pub'),
            'A rollback that would put a rider back on a closed run, or at a stop the run no longer makes, is refused and changes nothing, even when that run was not part of this publish');
rollback;
set role authenticated;
:as
select tr_roll_back(:'pub', 'The turn at Mill Lane does not work in the rain') as rb \gset
reset role;
select t_ok(t_allowed(:'rb'::jsonb) and (:'rb'::jsonb ->> 'riders_returned')::int = 1 and (:'rb'::jsonb ->> 'left_as_is')::int = 0
            and (select array_agg(stop order by seq) from tr_run_stops where run = :'run_a') = array[:'s1', :'s2']::uuid[] and (select to_char(at, 'HH24:MI') from tr_run_stops where run = :'run_a' and stop = :'s1') = '07:05'
            and (select active from tr_runs where id = :'run_b') and not (select active from tr_runs where id = :'run_c')
            and (select run = :'run_b' and stop = :'s3' and starts_on = _tr_today() and publication is null from tr_assignments where rider = :'r_cal' and ends_on is null)
            and (select count(*) = 1 from tr_assignments where rider = :'r_cal' and end_reason = 'Rolled back')
            and (select rolled_back_at is not null and rollback_reason like 'The turn%' from tr_publications where id = :'pub')
            and (select state from tr_scenarios where id = :'scn') = 'Dry run',
            'The rollback puts the runs, their stops and the moved rider back as they were, closes the run it had added, and keeps its reason');
select t_ok((select count(*) = 1 from tr_versions where run = :'run_a' and label like 'Rolled back%Bell change%'), 'The rollback is in the map''s history too');
set role authenticated;
select t_ok(not t_allowed(tr_roll_back(:'pub', 'A second time, to see what happens')), 'A stage is rolled back once');

-- published again, then a rider is moved by hand: a rollback leaves that rider where the person put them
select tr_publish(:'scn', :'RBE') as pb2 \gset
select :'pb2'::jsonb ->> 'id' as pub2 \gset
\set WHO :ROU
:as
select t_ok(t_allowed(:'pb2'::jsonb) and t_allowed(tr_assign_rider(:'r_cal', :'run_a', :'s2')), 'Published again, and afterwards a person moves the rider by hand');
\set WHO :DIRT
:as
select tr_roll_back(:'pub2', 'Rolling back the second publish as well') as rb2 \gset
reset role;
select t_ok(t_allowed(:'rb2'::jsonb) and (:'rb2'::jsonb ->> 'left_as_is')::int = 1 and (:'rb2'::jsonb ->> 'riders_returned')::int = 0
            and :'rb2'::jsonb ->> 'note' like '%1 rider%' and (select run = :'run_a' and stop = :'s2' from tr_assignments where rider = :'r_cal' and ends_on is null),
            'A rider someone moved by hand after the publish is left where they are, and the rollback says so');
set role authenticated;

-- ------------------------------------------------------------------ a rider the scenario forgot is not left without a seat
\set WHO :ROU
:as
select t_allowed(tr_assign_rider(:'r_cal', :'run_b', :'s3')) as back \gset
select tr_create_scenario('Close B') ->> 'id' as scn2 \gset
select x ->> 'id' as sb2 from jsonb_array_elements(tr_scenario(:'scn2') -> 'runs') x where x ->> 'name' = 'Riverbend morning B' \gset
select t_ok(:'back'::boolean and not t_allowed(tr_scenario_save_run(:'scn2', :'sb2', :'r15', 'Riverbend morning B', 'To school', :'tier', :'RBE', false)), 'A run is not set to close while riders are on it in the scenario');
select t_ok(t_allowed(tr_scenario_place_rider(:'scn2', :'r_cal', null, null)) and t_allowed(tr_scenario_save_run(:'scn2', :'sb2', :'r15', 'Riverbend morning B', 'To school', :'tier', :'RBE', false))
            and t_allowed(tr_scenario_set_state(:'scn2', 'Dry run')),
            'Taking a rider''s line out of a scenario leaves the rider as in force');
\set WHO :DIRT
:as
select tr_publish_check(:'scn2', :'RBE') as pc2 \gset
select t_ok(not (:'pc2'::jsonb ->> 'can_publish')::boolean and (tr_scenario_compare(:'scn2') ->> 'riders_without_seat')::int = 1
            and exists (select 1 from jsonb_array_elements(:'pc2'::jsonb -> 'checks') x where x ->> 'name' = 'No rider left without a seat' and (x ->> 'ok') = 'false' and x ->> 'text' like '1 rider%')
            and not t_allowed(tr_publish(:'scn2', :'RBE')),
            'A stage that would leave a rider on a closed run is not published');
\set WHO :ROU
:as
select t_ok(t_allowed(tr_scenario_set_state(:'scn2', 'Set aside')) and not t_allowed(tr_scenario_save_run(:'scn2', null, :'r15', 'Another run', 'To school', :'tier', :'RBE'))
            and not t_allowed(tr_scenario_set_state(:'scn2', 'Dry run')),
            'A scenario set aside is closed to edits and stays set aside');

-- ------------------------------------------------------------------ what changed in force after the copy
select tr_create_scenario('Stale') ->> 'id' as scn3 \gset
select t_allowed(tr_set_run_stops(:'run_a', jsonb_build_array(jsonb_build_object('stop', :'s1', 'at', '07:04'), jsonb_build_object('stop', :'s2', 'at', '07:12')))) as live \gset
select t_ok(:'live'::boolean and t_allowed(tr_scenario_set_state(:'scn3', 'Dry run')), 'A run in force is changed after a scenario was copied from it');
\set WHO :DIRT
:as
select t_ok(exists (select 1 from jsonb_array_elements(tr_publish_check(:'scn3', :'RBE') -> 'checks') x where x ->> 'name' = 'Changed in force since the copy' and x -> 'ok' = 'null'::jsonb and x ->> 'text' like '%Riverbend morning A%'),
            'The card warns that publishing would replace a change made in force after the copy');

-- ------------------------------------------------------------------ the built-in planner proposes inside a draft
\set WHO :ROU
:as
select tr_create_scenario('Planned by the built-in estimate') ->> 'id' as scn4 \gset
select t_ok(not t_allowed(tr_scenario_optimise(:'scn4', :'OAK', 'To school')), 'The planner needs the campus''s point: Oak has none');
select tr_scenario_optimise(:'scn4', :'RBE', 'To school') as op \gset
select tr_scenario(:'scn4') as d4 \gset
select t_ok(t_allowed(:'op'::jsonb) and (:'op'::jsonb ->> 'runs_used')::int = 1 and (:'op'::jsonb ->> 'runs_left_empty')::int = 1 and (:'op'::jsonb ->> 'stops')::int = 2 and (:'op'::jsonb ->> 'riders')::int = 2
            and :'op'::jsonb ->> 'label' like '%estimate%' and :'op'::jsonb ->> 'label' like '%not road%',
            'The planner puts both riders'' stops on one run, leaves the other run empty for a person to decide, and says its numbers are estimates');
select t_ok((select x #>> '{stops,0,name}' = 'Mill Lane' and x #>> '{stops,1,name}' = 'Oak Park gate' and jsonb_array_length(x -> 'stops') = 2 and (x ->> 'riders')::int = 2 and (x ->> 'seats')::int = 40
                    and x ->> 'proposed_by' = 'Built-in estimate' and (x ->> 'times_estimated')::boolean
                    and x #>> '{stops,0,at}' < x #>> '{stops,1,at}' and x #>> '{stops,1,at}' < '07:20' and x #>> '{stops,1,at}' > '07:00'
               from jsonb_array_elements(:'d4'::jsonb -> 'runs') x where x ->> 'name' = 'Riverbend morning A')
            and (select jsonb_array_length(x -> 'stops') = 0 and (x ->> 'riders')::int = 0 from jsonb_array_elements(:'d4'::jsonb -> 'runs') x where x ->> 'name' = 'Riverbend morning B'),
            'The far stop comes first on the bigger bus, and the times are worked back from ten minutes before the bell and marked as estimates');
select t_ok((tr_scenario_compare(:'scn4') ->> 'riders_moved')::int = 1 and (tr_scenario_compare(:'scn4') ->> 'riders_without_seat')::int = 0, 'Every rider the planner moved still has a seat');
reset role;
select t_ok((select array_agg(stop order by seq) from tr_run_stops where run = :'run_b') = array[:'s3', :'s4']::uuid[], 'The planner wrote nothing in force');
update tr_vehicles set capacity = 1 where id in (:'bus14', :'bus15');
set role authenticated;
select tr_create_scenario('Small buses') ->> 'id' as scn5 \gset
select tr_scenario_optimise(:'scn5', :'RBE', 'To school') as op5 \gset
select t_ok(t_allowed(:'op5'::jsonb) and (:'op5'::jsonb ->> 'runs_used')::int = 2 and (:'op5'::jsonb ->> 'runs_left_empty')::int = 0, 'With one seat a bus, each stop gets its own run');
select x ->> 'id' as sb5 from jsonb_array_elements(tr_scenario(:'scn5') -> 'runs') x where jsonb_array_length(x -> 'stops') = 1 and x ->> 'name' = 'Riverbend morning B' \gset
select tr_create_scenario('One small bus') ->> 'id' as scn6 \gset
select x ->> 'id' as sb6 from jsonb_array_elements(tr_scenario(:'scn6') -> 'runs') x where x ->> 'name' = 'Riverbend morning B' \gset
select x ->> 'id' as sa6 from jsonb_array_elements(tr_scenario(:'scn6') -> 'runs') x where x ->> 'name' = 'Riverbend morning A' \gset
select t_ok(t_allowed(tr_scenario_move_stop(:'sb6', :'s3', :'sa6')) and t_allowed(tr_scenario_save_run(:'scn6', :'sb6', :'r15', 'Riverbend morning B', 'To school', :'tier', :'RBE', false)), 'A scenario with one run left for two riders and one seat');
select tr_scenario_optimise(:'scn6', :'RBE', 'To school') as op6 \gset
select t_ok(not t_allowed(:'op6'::jsonb) and :'op6'::jsonb ->> 'reason' like '%2 runs%' and (select jsonb_array_length(x -> 'stops') = 3 from jsonb_array_elements(tr_scenario(:'scn6') -> 'runs') x where x ->> 'id' = :'sa6'),
            'When the riders need more runs than the scenario has, the planner says how many and changes nothing');
reset role;
update tr_stops set lat = null, lng = null where id = :'s3';
set role authenticated;
select t_ok(not t_allowed(tr_scenario_optimise(:'scn5', :'RBE', 'To school')) and tr_scenario_optimise(:'scn5', :'RBE', 'To school') ->> 'reason' like '%Mill Lane%', 'The planner names a stop with no point and does not guess one');
select t_ok(not t_allowed(tr_scenario_optimise(:'scn', :'RBE', 'To school')), 'The planner does not rewrite a scenario that is past draft');
