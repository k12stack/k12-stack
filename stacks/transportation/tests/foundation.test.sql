-- fixture: none
-- Transportation Stack, phase 2 (0232): the foundation. Depots, vehicles, drivers, tiers, stops, routes, runs,
-- riders that arrive from Student Records by event, eligibility that waits for a person, and assignments.
-- Run: core/tests/run.sh stacks/transportation/tests/foundation.test.sql
\i stacks/student/tests/sis_fixture.sql
\set DIRT '00000000-0000-0000-0000-0000000000d1'
\set ROU  '00000000-0000-0000-0000-0000000000d2'
\set DRV  '00000000-0000-0000-0000-0000000000d3'
\set DRV2 '00000000-0000-0000-0000-0000000000d4'
insert into auth.users (id) values (:'DIRT'), (:'ROU'), (:'DRV'), (:'DRV2');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'DIRT', :'DIRT', 'Dana Rhodes', 'Director of Transportation', 3), (:'ROU', :'ROU', 'Rui Ortega', 'Routing Specialist', 2),
  (:'DRV', :'DRV', 'Dev Barton', 'Bus Driver', 1), (:'DRV2', :'DRV2', 'Ines Vale', 'Bus Driver', 1);
insert into org_units (id, name, kind, reports_to, head_person) values ('transportation', 'Transportation', 'department', 'coo', :'DIRT');
insert into department_stacks values ('transportation', 'transportation');
insert into role_assignments (person_id, department_id, role) values (:'DIRT', 'transportation', 'Director'), (:'ROU', 'transportation', 'Specialist'), (:'DRV', 'transportation', 'Clerk');
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null;
\set as 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'

select t_ok((select status from stack_catalog where app_id = 'transportation') = 'live', 'The Transportation Stack is live in the catalog');
select t_ok((select bool_and(not has_table_privilege('authenticated', c.oid, 'select')) and count(*) >= 12 from pg_class c
              where c.relkind = 'r' and c.relnamespace = 'public'::regnamespace and c.relname like 'tr\_%' and c.relname not in ('tr_sources', 'tr_requirements')),
            'A screen never reads a transportation table: every read is a server function');
select t_ok(not exists (select 1 from pg_proc where proname ~ '^_?tr_' and pg_get_functiondef(oid) ~* 'compliant|eligible for funding|qualif'),
            'No function says compliant, eligible for funding or qualifies');

set role authenticated;
-- ------------------------------------------------------------------ who opens what
\set WHO :TCH
:as
select t_ok(tr_overview() is null and tr_fleet() is null and tr_routes() is null and tr_drivers() is null and tr_riders() is null, 'A teacher opens nothing in Transportation');
select t_ok(not t_allowed(tr_save_depot(null, 'North yard')), 'and cannot add a depot');
\set WHO :DRV
:as
select t_ok(tr_overview() is null and tr_riders() is null, 'A driver holds the Clerk role and opens no office screen');
\set WHO :PRIN
:as
select t_ok(tr_overview() is null and tr_riders() is null and tr_routes() is null, 'A campus principal opens nothing in Transportation yet');
\set WHO :SUPT
:as
select t_ok(tr_overview() is not null and not (tr_overview() ->> 'can_route')::boolean, 'The superintendent reads the overview and changes nothing');
select t_ok(not t_allowed(tr_save_depot(null, 'North yard')), 'The superintendent cannot add a depot');

-- ------------------------------------------------------------------ depots and vehicles
\set WHO :ROU
:as
select tr_save_depot(null, 'North yard', '100 Depot Rd', 29.60, -95.60) ->> 'id' as dep \gset
select t_ok(:'dep' is not null, 'The routing specialist adds a depot');
select t_ok(not t_allowed(tr_save_depot(null, 'north yard')), 'Two depots cannot share a name');
select tr_save_vehicle(null, jsonb_build_object('number', '14', 'kind', 'School bus', 'capacity', 2, 'three_point_belts', true, 'model_year', 2024, 'depot', :'dep')) ->> 'id' as bus \gset
select t_ok(:'bus' is not null, 'and a bus with its seats');
select t_ok(not t_allowed(tr_save_vehicle(null, '{"number":"14","kind":"School bus","capacity":48}')), 'Two vehicles cannot share a number');
select t_ok(not t_allowed(tr_save_vehicle(null, '{"number":"15","kind":"School bus","capacity":0}')), 'A vehicle needs at least one seat');
select t_ok(not t_allowed(tr_save_vehicle(null, '{"number":"15","kind":"Hovercraft","capacity":10}')), 'and a kind the stack knows');
select t_allowed(tr_save_vehicle(:'bus', '{"number":"14","kind":"School bus","capacity":2,"note":"Lift on order"}')) as did \gset
reset role;
select t_ok(:'did'::boolean and (select note from tr_vehicles where id = :'bus') = 'Lift on order'
            and (select three_point_belts from tr_vehicles where id = :'bus') is null, 'Saving again replaces what was there; a blank seat belt answer means not recorded');
set role authenticated;
select t_ok((tr_fleet() #>> '{vehicles,0,number}') = '14' and (tr_fleet() #>> '{depots,0,name}') = 'North yard' and tr_fleet() -> 'rule' ->> 'cite' = '547.701(e)',
            'Fleet lists them, with what was read about seat belts beside the answer');

-- ------------------------------------------------------------------ drivers: people, not copies
select t_ok(not t_allowed(tr_save_driver(null, :'DRV', :'dep')), 'Naming a driver takes a Manager or above');
\set WHO :DIRT
:as
select t_ok(not t_allowed(tr_save_driver(null, :'TCH', :'dep')), 'A driver is a person who works in the Transportation department');
select tr_save_driver(null, :'DRV', :'dep') ->> 'id' as drv \gset
select t_ok(:'drv' is not null and not t_allowed(tr_save_driver(null, :'DRV', :'dep')), 'The director names a driver, once');
select t_ok((tr_drivers() #>> '{drivers,0,name}') = 'Dev Barton' and not exists (select 1 from information_schema.columns where table_name = 'tr_drivers' and column_name in ('full_name', 'name', 'email', 'licence', 'license')),
            'The driver''s name comes from the person; the stack keeps no copy and no credential');
select t_ok((tr_drivers() -> 'people')::text like '%' || :'ROU' || '%' and (tr_drivers() -> 'people')::text not like '%' || :'DRV' || '%'
            and (tr_drivers() -> 'people')::text not like '%' || :'TCH' || '%', 'Only people in the department who are not yet drivers are offered');

-- ------------------------------------------------------------------ tiers, stops, routes and runs, by hand
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_save_tier(null, 'Tier 1', '07:30', '14:50', array[gen_random_uuid()])), 'A tier names campuses the district has');
select tr_save_tier(null, 'Tier 1', '07:30', '14:50', array[:'RBE']::uuid[]) ->> 'id' as tier \gset
select t_ok(:'tier' is not null and (tr_routes() #>> '{tiers,0,bells_from}') like '%Transportation%', 'A tier holds bell times as Transportation entered them, and says so');
select t_ok(not t_allowed(tr_save_stop(null, 'Elm and 3rd', null, 95.0, -95.6)), 'A stop''s point must be on the globe');
select tr_save_stop(null, 'Elm and 3rd', 'North-east corner', 29.61, -95.61) ->> 'id' as s1 \gset
select tr_save_stop(null, 'Oak Park gate', null, 29.62, -95.62) ->> 'id' as s2 \gset
select tr_save_stop(null, 'Mill Lane', null, 29.63, -95.63) ->> 'id' as s3 \gset
select tr_save_route(null, 'Route 14', :'bus', :'drv', :'dep') ->> 'id' as route \gset
select t_ok(:'route' is not null and not t_allowed(tr_save_route(null, 'route 14')), 'A route is a bus''s day, named once');
select t_ok(not t_allowed(tr_save_run(null, :'route', 'Morning', 'Sideways', :'tier', :'RBE')), 'A run goes to school or from school');
select tr_save_run(null, :'route', 'Riverbend morning', 'To school', :'tier', :'RBE') ->> 'id' as run \gset
select tr_save_run(null, :'route', 'Riverbend afternoon', 'From school', :'tier', :'RBE') ->> 'id' as run_pm \gset
select t_ok(not t_allowed(tr_set_run_stops(:'run', jsonb_build_array(jsonb_build_object('stop', gen_random_uuid(), 'at', '07:05')))), 'A run stops only at stops on file');
select t_allowed(tr_set_run_stops(:'run', jsonb_build_array(jsonb_build_object('stop', :'s1', 'at', '07:05'), jsonb_build_object('stop', :'s2', 'at', '07:12')))) as did \gset
reset role;
select t_ok(:'did'::boolean and (select count(*) from tr_run_stops where run = :'run') = 2 and (select stop from tr_run_stops where run = :'run' and seq = 2) = :'s2', 'The stops of a run are kept in order with their times');
set role authenticated;
select t_ok(t_allowed(tr_set_run_stops(:'run_pm', jsonb_build_array(jsonb_build_object('stop', :'s2', 'at', '15:10')))), 'The afternoon run has its own stops');

-- ------------------------------------------------------------------ riders arrive from Student Records
select t_ok((tr_overview() ->> 'riders')::int = 0, 'Nobody rides until Student Records says who is enrolled');
select t_ok(not t_allowed(tr_sync_riders()) and tr_sync_riders() ->> 'reason' like '%Riders for routing%', 'Bringing in enrolled students needs the share Student Records controls, and says so when it is off');
reset role;
insert into sis_share_settings (key, enabled) values ('transportation.riders', true);
set role authenticated;
select (tr_sync_riders() ->> 'added')::int as n1 \gset
select (tr_sync_riders() ->> 'added')::int as n2 \gset
reset role;
select t_ok(:n1 = 3 and (select count(*) from tr_riders) = 3 and :n2 = 0, 'With the share on, each enrolled student becomes a rider once');
select id as r_ava from tr_riders where student = :'AVA' \gset
select id as r_ben from tr_riders where student = :'BEN' \gset
select id as r_cal from tr_riders where student = :'CAL' \gset
set role authenticated;
select t_ok(not exists (select 1 from information_schema.columns where table_name = 'tr_riders' and column_name ~ 'name|grade|address|birth|guardian'),
            'A rider is the student''s id and what is only transportation''s: no name, grade or address is copied');
select t_ok(exists (select 1 from jsonb_array_elements(tr_riders() -> 'riders') x where x ->> 'name' = 'Ava Sample' and x ->> 'grade' = '4' and x ->> 'campus_name' = 'Riverbend Elementary'),
            'The list shows names, read from Student Records at that moment');
select t_ok(tr_riders()::text !~ 'Elm St|address|home_lat|pickup', 'and never an address or who picks up');
-- a withdrawal and a new enrollment arrive as events
\set WHO :SEC
:as
select t_ok(t_allowed(withdraw_student(:'CAL', current_date, null, 'Moved')), 'Student Records withdraws a student');
reset role;
select t_ok((select not enrolled from tr_riders where id = :'r_cal'), 'and the rider is marked as no longer enrolled, by event');
delete from tr_riders where id = :'r_cal';
set role authenticated;
select t_ok(t_allowed(enroll_in_school(:'CAL', :'RBE', '4')), 'Student Records enrolls a student');
reset role;
select t_ok((select enrolled and campus = :'RBE' from tr_riders where student = :'CAL'), 'and a rider appears, by event');
select id as r_cal from tr_riders where student = :'CAL' \gset
set role authenticated;

-- ------------------------------------------------------------------ the home point is masked
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_set_home_point(:'r_ava', 129.5, -95.6, 'Entered by a person')), 'A home point must be on the globe');
select t_ok(t_allowed(tr_set_home_point(:'r_ava', 29.512345, -95.698765, 'Entered by a person')), 'The routing specialist enters a home point');
select t_ok(tr_riders()::text !~ '29\.51|95\.69' and exists (select 1 from jsonb_array_elements(tr_riders() -> 'riders') x where x ->> 'id' = :'r_ava' and (x ->> 'has_home')::boolean),
            'The list says a point is on file and does not show it');
select t_ok(not t_allowed(tr_rider_reveal(:'r_ava', 'because')), 'Opening it takes a reason someone could read later');
select t_ok((tr_rider_reveal(:'r_ava', 'Checking the stop for a parent call') ->> 'home_lat')::numeric = 29.512345
            and tr_rider_reveal(:'r_ava', 'Checking the stop for a parent call') ->> 'address' = '12 Elm St', 'With a reason, the point and the address open');
\set WHO :SUPT
:as
select t_ok(not t_allowed(tr_rider_reveal(:'r_ava', 'Curious about this rider')), 'Reading the list is not leave to open a home: the superintendent is refused');
\set WHO :PRIN
:as
select t_ok(not t_allowed(tr_rider_reveal(:'r_ava', 'The rider goes to my campus')), 'The rider''s own principal is refused too, until the campus view is built');
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_rider_reveal(:'r_ava', 'The rider is in my class')), 'and a teacher');
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_rider_reveal(:'r_ava', 'I drive this rider''s bus')), 'and a driver');
reset role;
select t_ok((select count(*) from tr_reveals where rider = :'r_ava' and person = :'ROU' and reason = 'Checking the stop for a parent call') = 2, 'Each opening is written down with who and why');
select t_ok((select count(*) from tr_reveals) = 2, 'A refusal, or a reason too short to read later, opens nothing and writes nothing');
set role authenticated;

-- ------------------------------------------------------------------ eligibility waits for a person
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_record_eligibility(:'r_ava', 'Special transportation in a plan')) and not t_allowed(tr_record_eligibility(:'r_ava', 'School of origin')),
            'Plan-required transportation and school of origin are not recorded yet: they come as restricted records');
select t_ok(tr_record_eligibility(:'r_ava', 'Two or more miles') ->> 'state' = 'Pause and confirm' and tr_riders() #>> '{riders,0,eligibility,state}' is not null,
            'A category is recorded and says Pause and confirm');
\set WHO :DIRT
:as
select t_ok(not t_allowed(tr_confirm_eligibility(:'r_ava')), 'Two or more miles cannot be confirmed with no distance on record');
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_record_eligibility(:'r_ava', 'Two or more miles', 2.4, 'Built-in estimate')) and not t_allowed(tr_record_eligibility(:'r_ava', 'Two or more miles', 2.4, 'From a routing engine')),
            'An estimate or a routing engine''s answer cannot be typed (0234): the server works the estimate out, and it is never enough to confirm (distance.test.sql)');
select t_allowed(tr_record_eligibility(:'r_ava', 'Two or more miles', 1.2, 'Measured on a map by a person')) as did \gset
\set WHO :DIRT
:as
select t_ok(:'did'::boolean and not t_allowed(tr_confirm_eligibility(:'r_ava')), 'A measured distance under two miles does not fit the category');
select t_ok(t_allowed(tr_record_eligibility(:'r_ava', 'Two or more miles', 2.4, 'Measured on a map by a person', 'Along Elm and Mill')), 'A measured distance is recorded with how it was measured');
select t_ok(not t_allowed(tr_confirm_eligibility(:'r_ava')) and tr_confirm_eligibility(:'r_ava') ->> 'reason' like '%own work%', 'No one confirms a category they recorded themselves: the director is refused');
\set WHO :ROU
:as
select t_allowed(tr_record_eligibility(:'r_ava', 'Two or more miles', 2.4, 'Measured on a map by a person', 'Along Elm and Mill')) as did \gset
select t_ok(:'did'::boolean and not t_allowed(tr_confirm_eligibility(:'r_ava')), 'A Specialist records; confirming takes a Manager or above');
\set WHO :DIRT
:as
select t_allowed(tr_confirm_eligibility(:'r_ava')) as did \gset
reset role;
select t_ok(:'did'::boolean and (select state = 'Confirmed' and confirmed_by = :'DIRT' and recorded_by = :'ROU' from tr_eligibility where rider = :'r_ava' and current), 'The director confirms what the specialist recorded, by name');
set role authenticated;
\set WHO :ROU
:as
select t_allowed(tr_record_eligibility(:'r_cal', 'Hazardous area')) as did \gset
\set WHO :DIRT
:as
select t_ok(:'did'::boolean and not t_allowed(tr_confirm_eligibility(:'r_cal')) and not t_allowed(tr_confirm_eligibility(:'r_cal', 'Area 3 in the board''s policy: no sidewalk on Mill Lane')),
            'A hazardous area is not confirmed on a typed sentence (0234): it takes an area drawn from the board''s confirmed policy (distance.test.sql)');
reset role;
select t_ok((select count(*) from tr_eligibility where rider = :'r_ava') = 4 and (select count(*) from tr_eligibility where rider = :'r_ava' and current) = 1, 'Earlier answers are kept; one is current');
set role authenticated;
select t_ok(exists (select 1 from jsonb_array_elements(tr_riders() -> 'riders') x where x ->> 'id' = :'r_ava' and x #>> '{eligibility,category}' = 'Two or more miles'
              and x #>> '{eligibility,cite}' = '48.151(b)(1)' and x #>> '{eligibility,state}' = 'Confirmed' and x #>> '{eligibility,measured_how}' = 'Measured on a map by a person'),
            'The list shows the category with its source, the measurement and who stands behind it');

-- ------------------------------------------------------------------ assignments
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_assign_rider(:'r_ava', :'run', :'s3')), 'A rider is assigned to a stop the run makes');
select t_ok(not t_allowed(tr_assign_rider(:'r_ben', :'run', :'s1')) and tr_assign_rider(:'r_ben', :'run', :'s1') ->> 'reason' like '%Riverbend Elementary%', 'and to a run that serves the rider''s campus');
select t_ok(t_allowed(tr_assign_rider(:'r_ava', :'run', :'s1')), 'The routing specialist assigns a rider to a run and a stop');
select t_ok(t_allowed(tr_assign_rider(:'r_ava', :'run', :'s2')), 'Assigning again moves the rider');
reset role;
select t_ok((select count(*) from tr_assignments where rider = :'r_ava' and ends_on is null) = 1 and (select count(*) from tr_assignments where rider = :'r_ava') = 2
            and (select stop from tr_assignments where rider = :'r_ava' and ends_on is null) = :'s2', 'One assignment is open for each direction; the earlier one is closed, not erased');
select t_ok((select count(*) from events where name = 'transportation.rider.assigned') = 2
            and not exists (select 1 from events where name like 'transportation.%' and (payload ? 'stop' or payload ? 'home_lat' or payload ? 'name' or payload ? 'address')),
            'Other stacks hear that a rider was assigned, never the stop, the home or a name');
set role authenticated;
select t_ok(t_allowed(tr_assign_rider(:'r_ava', :'run_pm', :'s2')) and t_allowed(tr_assign_rider(:'r_cal', :'run', :'s1')) and t_allowed(tr_assign_rider(:'r_cal', :'run_pm', :'s2')), 'Morning and afternoon are separate assignments');
select t_ok(exists (select 1 from jsonb_array_elements(tr_riders() -> 'riders') x where x ->> 'id' = :'r_ava' and x #>> '{to_school,run}' = 'Riverbend morning' and x #>> '{from_school,run}' = 'Riverbend afternoon')
            and tr_riders()::text !~ 'Oak Park gate|Elm and 3rd', 'The list names the rider''s runs and not the stop');
select t_ok((tr_rider_reveal(:'r_ava', 'Checking the stop for a parent call') #>> '{stops,0,stop}') = 'Oak Park gate', 'The stop opens with the home, for a reason');
select t_ok((tr_run(:'run') #>> '{stops,1,riders}')::int = 1 and tr_run(:'run')::text !~ 'Ava|Sample', 'A run shows how many board at each stop, without names');
select t_ok((tr_overview() ->> 'assigned')::int = 2 and (tr_overview() ->> 'unassigned')::int = 1, 'The overview counts who has a run and who does not');
select t_allowed(tr_save_vehicle(:'bus', '{"number":"14","kind":"School bus","capacity":1}')) as did \gset
select t_ok(:'did'::boolean
            and exists (select 1 from jsonb_array_elements(tr_routes() -> 'routes') r, jsonb_array_elements(r -> 'runs') x where x ->> 'id' = :'run' and (x ->> 'over')::boolean and (x ->> 'riders')::int = 2 and (x ->> 'seats')::int = 1)
            and (tr_overview() ->> 'runs_over')::int = 2, 'More riders than seats is shown on the run. It is a warning a person reads, not a refusal');
reset role;
select id as asg_cal from tr_assignments where rider = :'r_cal' and run = :'run_pm' and ends_on is null \gset
set role authenticated;
select t_allowed(tr_end_assignment(:'asg_cal', current_date, 'Parent pickup in the afternoon')) as did \gset
select t_ok(:'did'::boolean
            and (tr_overview() ->> 'runs_over')::int = 1, 'An assignment is ended with a reason');

-- ------------------------------------------------------------------ the wrong role changes nothing
reset role;
select id as asg_ava from tr_assignments where rider = :'r_ava' and run = :'run' and ends_on is null \gset
set role authenticated;
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_assign_rider(:'r_cal', :'run', :'s2')) and not t_allowed(tr_end_assignment(:'asg_ava', current_date, 'Not mine to end'))
            and not t_allowed(tr_set_home_point(:'r_cal', 29.6, -95.6, 'Entered by a person')) and not t_allowed(tr_record_eligibility(:'r_cal', 'Not eligible'))
            and not t_allowed(tr_confirm_eligibility(:'r_cal')) and not t_allowed(tr_clear_review(:'r_cal', 'Looked at it')) and not t_allowed(tr_sync_riders())
            and tr_run(:'run') is null, 'A driver assigns, ends, measures, records, confirms and clears nothing, and opens no run');
\set WHO :PRIN
:as
select t_ok(not t_allowed(tr_assign_rider(:'r_cal', :'run', :'s2')) and not t_allowed(tr_set_home_point(:'r_cal', 29.6, -95.6, 'Entered by a person'))
            and not t_allowed(tr_record_eligibility(:'r_cal', 'Not eligible')) and tr_run(:'run') is null, 'and neither does a campus principal');
\set WHO :SUPT
:as
select t_ok(not t_allowed(tr_assign_rider(:'r_cal', :'run', :'s2')) and not t_allowed(tr_confirm_eligibility(:'r_cal')) and not t_allowed(tr_sync_riders()), 'The superintendent reads and does not assign or confirm');
reset role;
select t_ok((select count(*) from tr_assignments where rider = :'r_ava' and ends_on is null) = 2 and (select home_lat from tr_riders where id = :'r_cal') is null, 'and nothing changed');
set role authenticated;

-- ------------------------------------------------------------------ what Student Records announces changes the rider
\set WHO :STUD
:as
select t_ok(t_allowed(transfer_student(:'AVA', :'OAK', current_date)), 'Student Records moves a student to another campus');
reset role;
select t_ok((select campus = :'OAK' and review like '%campus%' from tr_riders where id = :'r_ava') and not exists (select 1 from tr_assignments where rider = :'r_ava' and ends_on is null)
            and (select count(*) from tr_assignments where rider = :'r_ava' and end_reason = 'Changed campus') = 2,
            'The rider follows: the old runs end and the rider is listed for a person to look at');
select _publish('student.court_order.reviewed', jsonb_build_object('student', :'CAL', 'status', 'Verified'), null) \g /dev/null
select t_ok((select review is not null and review !~* 'court' from tr_riders where id = :'r_cal'), 'A reviewed court order lists the rider for a person to look at');
set role authenticated;
\set WHO :SUPT
:as
select t_ok(tr_riders()::text !~* 'court' and exists (select 1 from jsonb_array_elements(tr_riders() -> 'riders') x where x ->> 'id' = :'r_cal' and x ->> 'review' like '%Student Records asked%'),
            'The list says Student Records asked for a check, and never why');
\set WHO :ROU
:as
select t_ok(tr_rider_reveal(:'r_cal', 'Checking the stop after the flag') ->> 'review_detail' like '%court order%', 'Why opens with the rider, for a written reason');
select ((tr_overview() ->> 'to_review')::int = 2 and not t_allowed(tr_clear_review(:'r_cal', '')) and t_allowed(tr_clear_review(:'r_cal', 'Stop and pickup checked with the campus office'))) as did \gset
select t_ok(:'did'::boolean and (tr_overview() ->> 'to_review')::int = 1, 'A person clears the flag and says what they checked');
select t_ok(tr_rider_reveal(:'r_cal', 'Checking the flag is gone') ->> 'review_detail' is null, 'and the reason for the flag goes with it');
\set WHO :STUD
:as
select t_ok(t_allowed(withdraw_student(:'BEN', current_date, null, 'Moved')), 'Student Records withdraws another student');
reset role;
select t_ok((select not enrolled from tr_riders where id = :'r_ben'), 'and that rider is no longer enrolled');
set role authenticated;

-- ------------------------------------------------------------------ what the rules ask
\set WHO :ROU
:as
select t_ok(jsonb_array_length(tr_rules_overview() -> 'sources') = 20 and jsonb_array_length(tr_rules_overview() -> 'requirements') = 58
            and (tr_rules_overview() ->> 'not_read')::int = 9, 'What the rules ask lists every source and item from phase 1, and how many sources were not read');
\set WHO :TCH
:as
select t_ok(tr_rules_overview() is null, 'It opens for the people the stack opens for');

-- ------------------------------------------------------------------ import
\set WHO :ROU
:as
select (import_rows('transportation_vehicles', '[{"number":"22","kind":"School bus","capacity":"71","three_point_belts":"yes","depot":"North yard"},{"number":"23","kind":"Passenger van","capacity":"12"}]', true) ->> 'errors')::int as e1 \gset
select (import_rows('transportation_vehicles', '[{"number":"24","kind":"School bus","capacity":"many"}]', true) ->> 'errors')::int as e2 \gset
select (import_rows('transportation_stops', '[{"name":"Canal St","latitude":"29.64","longitude":"-95.64","description":"By the footbridge"},{"name":"Elm and 3rd","latitude":"29.611","longitude":"-95.611"}]', true) ->> 'errors')::int as e3 \gset
select (import_rows('transportation_runs', '[{"route":"Route 22","run":"Riverbend morning 22","direction":"To school","campus":"RBE","tier":"Tier 1","stops":"Canal St; Elm and 3rd","times":"07:01; 07:09"}]', true) ->> 'errors')::int as e4 \gset
select (import_rows('transportation_runs', '[{"route":"Route 22","run":"Bad","direction":"To school","campus":"RBE","stops":"No such stop"}]', true) ->> 'errors')::int as e5 \gset
reset role;
select t_ok(:e1 = 0
            and (select capacity from tr_vehicles where number = '22') = 71 and (select three_point_belts from tr_vehicles where number = '22') and (select three_point_belts from tr_vehicles where number = '23') is null,
            'Vehicles load from a sheet');
select t_ok(:e2 = 1, 'and a bad row is refused with its reason');
select t_ok(:e3 = 0
            and (select count(*) from tr_stops) = 4 and (select lat from tr_stops where name = 'Elm and 3rd') = 29.611, 'Stops load from a sheet; a name already on file is updated');
select t_ok(:e4 = 0
            and (select count(*) from tr_run_stops rs join tr_runs r on r.id = rs.run where r.name = 'Riverbend morning 22') = 2 and exists (select 1 from tr_routes where name = 'Route 22'),
            'Runs load from a sheet with their stops in order');
select t_ok(:e5 = 1, 'A run that names a stop not on file is refused');
set role authenticated;
\set WHO :TCH
:as
select t_ok((import_rows('transportation_stops', '[{"name":"Nope","latitude":"29.6","longitude":"-95.6"}]', true) ->> 'errors')::int = 1, 'The import asks the same permission as the screen');

-- ------------------------------------------------------------------ wording, and a second district
reset role;
select t_ok(not exists (select 1 from tr_requirements where (label || ' ' || asks || ' ' || coalesce(confirm, '')) ~* '\mcompliant\M|eligible for funding|qualif(y|ies) for funding'),
            'Nothing that was read says the district is compliant or that a rider counts for funding');
\set B 'b0000000-0000-0000-0000-00000000007b'
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second-transportation');
select set_config('k12.org', :'B', false);
insert into tr_depots (name) values ('North yard');
insert into tr_vehicles (number, kind, capacity) values ('14', 'School bus', 48);
insert into tr_stops (name, lat, lng) values ('Their corner', 30.1, -96.1);
insert into tr_routes (name) values ('Their route');
select t_ok((select count(*) from tr_depots where lower(name) = 'north yard' and org_id = :'B') = 1 and (select count(*) from tr_vehicles where number = '14' and org_id = :'B') = 1
            and (select count(distinct org_id) from tr_depots where lower(name) = 'north yard') = 2,
            'Two districts may each have a North yard and a bus 14');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role k12_app;
select t_ok((select count(*) from tr_stops where name = 'Their corner') = 0 and (select count(*) from tr_routes where name = 'Their route') = 0
            and (select count(*) from tr_depots where lower(name) = 'north yard') = 1 and (select count(*) from tr_riders) > 0,
            'Inside one district, even the server functions'' own role sees nothing of another district''s transportation');
select set_config('k12.org', :'B', false);
select t_ok((select count(*) from tr_riders) = 0 and (select count(*) from tr_reveals) = 0 and (select count(*) from tr_assignments) = 0 and (select count(*) from tr_eligibility) = 0,
            'and the second district sees no rider, opening, assignment or category of the first');
reset role;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
