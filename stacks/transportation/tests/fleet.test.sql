-- fixture: none
-- Transportation Stack, phase 7 (0244): drivers and the fleet. Whether a driver may be put on a route is read from
-- Human Resource's records (the credentials the district names, as a setting), never copied and never shown with a
-- number. A driver who is off for the day is covered by another who passes the same check; the leave type is never
-- shown. Each bus gets a pre-trip and a post-trip inspection as a to-do in the driver's App. A failed item raises
-- transportation.inspection.failed, which opens a work order; a failed item the district marks critical takes the bus
-- out of service. Odometer and fuel readings are kept with the bus and an odometer never goes backwards unasked.
-- Run: core/tests/run.sh stacks/transportation/tests/fleet.test.sql
\i stacks/student/tests/sis_fixture.sql
\set DIRT '00000000-0000-0000-0000-0000000000d1'
\set ROU  '00000000-0000-0000-0000-0000000000d2'
\set DRV  '00000000-0000-0000-0000-0000000000d3'
\set KIM  '00000000-0000-0000-0000-0000000000d4'
\set LEE  '00000000-0000-0000-0000-0000000000d5'
\set MAX  '00000000-0000-0000-0000-0000000000d6'
insert into auth.users (id) values (:'DIRT'), (:'ROU'), (:'DRV'), (:'KIM'), (:'LEE'), (:'MAX');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'DIRT', :'DIRT', 'Dana Rhodes', 'Director of Transportation', 3), (:'ROU', :'ROU', 'Rui Ortega', 'Routing Specialist', 2),
  (:'DRV', :'DRV', 'Dev Barton', 'Bus Driver', 1), (:'KIM', :'KIM', 'Kim Alvarez', 'Bus Driver', 1), (:'LEE', :'LEE', 'Lee Moss', 'Bus Driver', 1),
  (:'MAX', :'MAX', 'Max Ibarra', 'Bus Driver', 1);
insert into org_units (id, name, kind, reports_to, head_person) values ('transportation', 'Transportation', 'department', 'coo', :'DIRT');
insert into department_stacks values ('transportation', 'transportation'), ('transportation', 'facilities');
insert into role_assignments (person_id, department_id, role) values (:'DIRT', 'transportation', 'Director'), (:'ROU', 'transportation', 'Specialist'),
  (:'DRV', 'transportation', 'Clerk'), (:'KIM', 'transportation', 'Clerk'), (:'LEE', 'transportation', 'Clerk'), (:'MAX', 'transportation', 'Clerk');
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null;
\set as 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'
-- Today is a school day here, whatever day the test runs.
insert into school_days (year, day) select :'YEAR', _tr_today() where not exists (select 1 from school_days where day = _tr_today());
select _tr_today() as today, _tr_today() + 1 as tomorrow \gset

-- Human Resource's records: two credential types, and what each driver holds. Numbers stay in Human Resource.
insert into credential_types (id, name, kind, renew_years, basis) values
  ('SBD', 'School bus driver certificate', 'Certificate', 3, '37 TAC 14.35'), ('MED', 'Medical examiner''s certificate', 'Certificate', 1, '37 TAC 14.12');
insert into employee_credentials (person, credential_type, number, issued, expires, verified_by, verified_at) values
  (:'DRV', 'SBD', 'SBD-111', :'today'::date - 300, :'today'::date + 400, :'DIRT', now()),
  (:'DRV', 'MED', 'SECRET-MED-1', :'today'::date - 370, :'today'::date - 5, :'DIRT', now()),
  (:'KIM', 'SBD', 'SBD-222', :'today'::date - 1000, :'today'::date + 10, :'DIRT', now()),
  (:'KIM', 'MED', 'MED-222', :'today'::date - 30, :'today'::date + 335, null, null),
  (:'LEE', 'SBD', 'SBD-333', :'today'::date - 30, :'today'::date + 900, :'DIRT', now()),
  (:'LEE', 'MED', 'MED-333', :'today'::date - 30, :'today'::date + 335, :'DIRT', now()),
  (:'MAX', 'SBD', 'SBD-444', :'today'::date - 30, :'today'::date + 900, :'DIRT', now()),
  (:'MAX', 'MED', 'MED-444', :'today'::date - 30, :'today'::date + 335, :'DIRT', now());
insert into leave_types (id, name, source, counts, paid, balance, basis) values ('SICKX', 'Sick leave for a test', 'Local', 'workdays', true, false, 'Test');

select t_ok(not exists (select 1 from unnest(array['tr_inspection_items', 'tr_inspections', 'tr_inspection_answers', 'tr_vehicle_readings', 'tr_coverage']) t
              where has_table_privilege('authenticated', t, 'select')),
            'A screen never reads a fleet table: everything comes through a server function');
select t_ok((select value from settings where key = 'transportation_driver_credentials') = '[]'::jsonb
        and (select value #>> '{}' from settings where key = 'transportation_credential_warning_days') = '30'
        and (select count(*) from settings where key in ('transportation_driver_credentials', 'transportation_credential_warning_days') and owner = 'department:transportation') = 2,
            'Which credentials a driver must hold is a district setting, empty to start, with a warning window of 30 days');
select t_ok(exists (select 1 from subscriptions where stack = 'facilities' and pattern = 'transportation.inspection.failed' and handler = 'facilities_on_inspection_failed'),
            'Work Order hears a failed inspection');
-- A new district's settings are copied from the demo's by insert (0014): the demo's credential codes do not come along,
-- since the new district's Human Resource has none of them and every driver would read as not ready.
create temp table cred_setting as select * from settings where key = 'transportation_driver_credentials';
delete from settings where key = 'transportation_driver_credentials';
update cred_setting set value = '["SCHOOL-BUS", "DOT-MEDICAL"]';
insert into settings select * from cred_setting;
select t_ok((select value from settings where key = 'transportation_driver_credentials') = '[]'::jsonb,
            'A new district never inherits the demo''s credential codes: the setting arrives empty');
-- "This school year" starts in the month the district's fiscal year starts, whichever month that is.
select value as fy_month from settings where key = 'fiscal_year_start_month' \gset
update settings set value = '1' where key = 'fiscal_year_start_month';
select t_ok(_tr_year_start('2026-12-16') = '2026-01-01' and _tr_year_start('2026-01-01') = '2026-01-01', 'A year that starts in January starts on Jan 1 of the same year');
update settings set value = '7' where key = 'fiscal_year_start_month';
select t_ok(_tr_year_start('2026-12-16') = '2026-07-01' and _tr_year_start('2026-03-01') = '2025-07-01', 'A year that starts in July starts on the last Jul 1');
update settings set value = :'fy_month' where key = 'fiscal_year_start_month';

-- ------------------------------------------------------------------ drivers, a route each for two of them, two buses
set role authenticated;
\set WHO :DIRT
:as
select tr_save_driver(null, :'DRV') ->> 'id' as drv \gset
select tr_save_driver(null, :'KIM') ->> 'id' as kim \gset
select tr_save_driver(null, :'LEE') ->> 'id' as lee \gset
select tr_save_driver(null, :'MAX') ->> 'id' as max \gset
\set WHO :ROU
:as
select tr_save_depot(null, 'North yard', '100 Depot Rd', 29.600000, -95.600000) ->> 'id' as dep \gset
select tr_save_vehicle(null, jsonb_build_object('number', '14', 'kind', 'School bus', 'capacity', 40, 'depot', :'dep')) ->> 'id' as bus14 \gset
select tr_save_vehicle(null, jsonb_build_object('number', '15', 'kind', 'School bus', 'capacity', 40, 'depot', :'dep')) ->> 'id' as bus15 \gset

-- With no credential named, nothing is checked, and the card says so.
select t_ok((tr_driver_check(:'drv') ->> 'ready')::boolean and (tr_driver_check(:'drv') ->> 'none_required')::boolean,
            'With no credential named in the setting, a driver is not held back, and the card says nothing is checked');
reset role;
update settings set value = '["SBD", "MED"]' where key = 'transportation_driver_credentials';
set role authenticated;
\set WHO :ROU
:as
select tr_driver_check(:'drv') as c_dev \gset
select t_ok(not (:'c_dev'::jsonb ->> 'ready')::boolean
        and exists (select 1 from jsonb_array_elements(:'c_dev'::jsonb -> 'items') i where i ->> 'type' = 'MED' and i ->> 'state' = 'Expired')
        and exists (select 1 from jsonb_array_elements(:'c_dev'::jsonb -> 'items') i where i ->> 'type' = 'SBD' and i ->> 'state' = 'Valid'),
            'A driver whose medical certificate has expired is not ready; the certificate in date shows as valid');
select t_ok(position('SECRET' in :'c_dev') = 0 and position('SBD-111' in :'c_dev') = 0,
            'The check never shows a credential''s number');
select tr_driver_check(:'kim') as c_kim \gset
select t_ok((:'c_kim'::jsonb ->> 'ready')::boolean
        and exists (select 1 from jsonb_array_elements(:'c_kim'::jsonb -> 'items') i where i ->> 'type' = 'SBD' and i ->> 'state' = 'Expiring')
        and exists (select 1 from jsonb_array_elements(:'c_kim'::jsonb -> 'items') i where i ->> 'type' = 'MED' and i ->> 'state' = 'Not verified'),
            'A certificate expiring within the window warns, and one Human Resource has not verified says so; neither holds a driver back');
select t_ok(not (tr_driver_check(:'drv', :'today'::date + 395) -> 'items') @> '[{"type": "SBD", "state": "Valid"}]'
        and (tr_driver_check(:'drv', :'today'::date + 395) -> 'items') @> '[{"type": "SBD", "state": "Expiring"}]',
            'The check is for a day: the same certificate is expiring when the day is near its end');

-- Putting a driver on a route reads the check.
select tr_save_route(null, 'Route 14', :'bus14', :'drv', :'dep') as r_bad \gset
select t_ok(not t_allowed(:'r_bad') and :'r_bad'::jsonb ->> 'reason' like '%Medical examiner''s certificate expired%',
            'A driver whose required credential has expired is not put on a route, and the refusal says which');
select tr_save_route(null, 'Route 14', :'bus14', :'kim', :'dep') ->> 'id' as r14 \gset
select t_ok(:'r14' <> '', 'A driver whose credentials are in date is put on a route');
select tr_save_route(null, 'Route 15', :'bus15', null, :'dep') ->> 'id' as r15 \gset
select t_ok(t_allowed(tr_save_route(:'r14', 'Route 14 north', :'bus14', :'kim', :'dep')), 'Renaming a route does not ask the check again of the same driver');

-- A driver reads their own card and nobody else's; a teacher reads none.
\set WHO :DRV
:as
select t_ok(t_allowed(tr_driver_check(:'drv')), 'A driver reads their own check');
select t_ok(not t_allowed(tr_driver_check(:'kim')), 'A driver does not read another driver''s check');
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_driver_check(:'kim')), 'Someone outside Transportation reads no driver''s check');

-- ------------------------------------------------------------------ coverage for a driver who is off
reset role;
insert into absences (person, leave_type, starts, ends, workdays, calendar_days, status) values (:'KIM', 'SICKX', :'tomorrow', :'tomorrow', 1, 1, 'Approved');
set role authenticated;
\set WHO :ROU
:as
select tr_coverage(:'tomorrow') as cov \gset
select t_ok(exists (select 1 from jsonb_array_elements(:'cov'::jsonb -> 'routes') r where r ->> 'id' = :'r14' and r ->> 'state' = 'Absent'),
            'A route whose driver is off that day needs a driver');
select t_ok(position('SICKX' in :'cov') = 0 and position('Sick' in :'cov') = 0, 'Coverage never shows why a driver is off');
select t_ok(not t_allowed(tr_cover_route(:'r14', :'tomorrow', :'drv')), 'A driver who is not ready does not cover a route');
select t_ok(not t_allowed(tr_cover_route(:'r14', :'tomorrow', :'kim')), 'The driver who is off does not cover their own route');
select t_ok(not t_allowed(tr_cover_route(:'r14', :'today'::date - 1, :'lee')), 'Coverage is for today or a day ahead');
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_cover_route(:'r14', :'tomorrow', :'lee')), 'A driver does not arrange coverage');
\set WHO :ROU
:as
select t_ok(t_allowed(tr_cover_route(:'r14', :'tomorrow', :'lee', 'Kim is off')), 'A Specialist puts a ready driver on the route for the day');
select t_ok(exists (select 1 from jsonb_array_elements(tr_coverage(:'tomorrow') -> 'routes') r
                     where r ->> 'id' = :'r14' and r ->> 'state' = 'Covered' and r ->> 'covering_name' = 'Lee Moss'),
            'The route shows who covers it that day');
-- A driver who covers a route ahead is not made the regular driver of another for that day.
select tr_save_route(:'r15', 'Route 15', :'bus15', :'lee', :'dep') as r_lee \gset
select t_ok(not t_allowed(:'r_lee') and :'r_lee'::jsonb ->> 'reason' like 'Lee Moss covers Route 14 north on%',
            'A driver covering a route on a day ahead is not made the regular driver of another route, which would put them on two');
select t_ok(t_allowed(tr_cover_route(:'r14', :'tomorrow', null)), 'Coverage can be taken off');
select t_ok(exists (select 1 from jsonb_array_elements(tr_coverage(:'tomorrow') -> 'routes') r where r ->> 'id' = :'r14' and r ->> 'state' = 'Absent'), 'Taken off, the route needs a driver again');
-- A driver covering one route that day is not put on a second for the same day.
select t_ok(t_allowed(tr_save_route(:'r15', 'Route 15', :'bus15', :'lee', :'dep')), 'Lee takes Route 15 as a regular route');
select t_ok(not t_allowed(tr_cover_route(:'r14', :'today', :'lee')), 'A driver with a route of their own that day does not cover another unless their own is covered');
reset role;
insert into absences (person, leave_type, starts, ends, workdays, calendar_days, status) values (:'KIM', 'SICKX', :'today'::date + 3, :'today'::date + 3, 1, 1, 'Requested');
set role authenticated;
\set WHO :ROU
:as
select t_ok(exists (select 1 from jsonb_array_elements(tr_coverage(:'today'::date + 3) -> 'routes') r where r ->> 'id' = :'r14' and r ->> 'state' = 'Asked off'),
            'A day off that is asked for and not decided shows as asked off');
-- With their own route covered, a driver covers another; that first cover then stays until the second comes off.
select t_ok(t_allowed(tr_cover_route(:'r15', :'tomorrow', :'max')), 'Max covers Lee''s Route 15 for the day');
select t_ok(t_allowed(tr_cover_route(:'r14', :'tomorrow', :'lee')), 'so Lee, with their own route covered, covers Route 14 north');
select tr_cover_route(:'r15', :'tomorrow', null) as r_off \gset
select t_ok(not t_allowed(:'r_off') and :'r_off'::jsonb ->> 'reason' like 'Lee Moss covers Route 14 north that day%',
            'Route 15''s cover does not come off while Lee covers Route 14 north, which would put Lee on two routes');
-- A cover is read again whenever it is shown: a covering driver since off, or no longer ready, shows so.
reset role;
insert into absences (person, leave_type, starts, ends, workdays, calendar_days, status) values (:'MAX', 'SICKX', :'tomorrow', :'tomorrow', 1, 1, 'Approved');
set role authenticated;
\set WHO :ROU
:as
select t_ok(exists (select 1 from jsonb_array_elements(tr_coverage(:'tomorrow') -> 'routes') r where r ->> 'id' = :'r15' and r ->> 'state' = 'Cover is off' and r ->> 'covering_name' = 'Max Ibarra')
        and exists (select 1 from jsonb_array_elements(tr_coverage(:'tomorrow') -> 'routes') r where r ->> 'id' = :'r14' and r ->> 'state' = 'Covered'),
            'A route whose covering driver is since off that day shows so; a sound cover still shows as covered');
select t_ok(t_allowed(tr_cover_route(:'r14', :'tomorrow', null)) and t_allowed(tr_cover_route(:'r15', :'tomorrow', null)), 'Both covers come off, in turn');
select t_ok(t_allowed(tr_cover_route(:'r15', :'today', :'max')), 'Max covers Route 15 today');
reset role;
insert into absences (person, leave_type, starts, ends, workdays, calendar_days, status) values (:'MAX', 'SICKX', :'today', :'today', 1, 1, 'Approved');
set role authenticated;
\set WHO :ROU
:as
select t_ok((tr_overview() ->> 'routes_to_cover')::int = 1, 'The overview counts a route whose cover is off as a route to cover');
reset role;
delete from absences where person = :'MAX';
delete from tr_coverage where route = :'r15';

-- ------------------------------------------------------------------ the checklist
\set WHO :KIM
:as
select t_ok(not t_allowed(tr_save_inspection_item(null, 'Pre-trip', 'Brakes', true)), 'A driver does not change the checklist');
\set WHO :ROU
:as
select tr_save_inspection_item(null, 'Pre-trip', 'Brakes', true, 1) ->> 'id' as i_brakes \gset
select tr_save_inspection_item(null, 'Pre-trip', 'Lights and signals', false, 2) ->> 'id' as i_lights \gset
select tr_save_inspection_item(null, 'Post-trip', 'No one left on the bus', true, 1) ->> 'id' as i_child \gset
select t_ok(not t_allowed(tr_save_inspection_item(null, 'Mid-trip', 'Mirrors', false)), 'An inspection is a pre-trip or a post-trip');
select t_ok(not t_allowed(tr_save_inspection_item(null, 'Pre-trip', 'brakes', false)), 'An item is on a checklist once');

-- ------------------------------------------------------------------ the driver's to-do and the inspection
\set WHO :KIM
:as
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'title' = 'Pre-trip inspection: bus 14' and x ->> 'link' = '#/transportation/my-bus'),
            'The driver of a bus today has its pre-trip inspection waiting in the App');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'title' like 'Post-trip%'), 'The post-trip waits until the pre-trip is done');
select t_ok((tr_my_bus() -> 'buses' -> 0 ->> 'number') = '14' and jsonb_array_length(tr_my_bus() -> 'checklist' -> 'Pre-trip') = 2, 'My bus shows the driver''s bus and its checklist');
select t_ok(not t_allowed(tr_submit_inspection(:'bus14', 'Pre-trip', jsonb_build_array(jsonb_build_object('item', :'i_brakes', 'ok', true)))), 'Every item on the checklist is answered');
select t_ok(not t_allowed(tr_submit_inspection(:'bus14', 'Pre-trip', jsonb_build_array(jsonb_build_object('item', :'i_brakes', 'ok', true), jsonb_build_object('item', :'i_lights', 'ok', false)))),
            'A failed item says what is wrong');
select t_ok(not t_allowed(tr_submit_inspection(:'bus14', 'Pre-trip', jsonb_build_array(jsonb_build_object('item', :'i_brakes', 'ok', true), jsonb_build_object('item', :'i_child', 'ok', true)))),
            'An answer is for an item on this checklist');
select tr_submit_inspection(:'bus14', 'Pre-trip', jsonb_build_array(jsonb_build_object('item', :'i_brakes', 'ok', true), jsonb_build_object('item', :'i_lights', 'ok', true)), 1000) as ins1 \gset
select t_ok(t_allowed(:'ins1') and :'ins1'::jsonb ->> 'result' = 'Passed', 'The driver records a passed pre-trip inspection with the odometer');
select t_ok(not t_allowed(tr_submit_inspection(:'bus14', 'Pre-trip', jsonb_build_array(jsonb_build_object('item', :'i_brakes', 'ok', true), jsonb_build_object('item', :'i_lights', 'ok', true)))),
            'A driver records one pre-trip a day for a bus, so a second tap records nothing twice');
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'title' = 'Post-trip inspection: bus 14')
        and not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'title' like 'Pre-trip%'),
            'Once the pre-trip is done, the post-trip waits in the App');
select t_ok(not t_allowed(tr_submit_inspection(:'bus14', 'Post-trip', jsonb_build_array(jsonb_build_object('item', :'i_child', 'ok', true)), 900)),
            'The odometer does not go backwards on an inspection');
select t_ok(t_allowed(tr_record_reading(:'bus14', null, 31.5)), 'The driver of the bus records fuel');
select t_ok(not t_allowed(tr_record_reading(:'bus15', null, 20)), 'A driver records readings only for the bus they drive today');
select t_ok(not t_allowed(tr_submit_inspection(:'bus15', 'Pre-trip', jsonb_build_array(jsonb_build_object('item', :'i_brakes', 'ok', true), jsonb_build_object('item', :'i_lights', 'ok', true)))),
            'A driver does not inspect a bus they are not driving today');
\set WHO :DRV
:as
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'title' like '%inspection%'), 'A driver with no bus today has no inspection waiting');
select t_ok(t_allowed(tr_my_bus()) and jsonb_array_length(tr_my_bus() -> 'buses') = 0, 'My bus opens for a driver with no bus today, and lists none');
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_my_bus()), 'My bus is only for a driver named in Transportation');
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_submit_inspection(:'bus14', 'Pre-trip', '[]')), 'Someone outside Transportation records no inspection');

-- A failed critical item opens a work order and takes the bus out of service; the event carries ids and counts only.
\set WHO :ROU
:as
select tr_submit_inspection(:'bus15', 'Post-trip', jsonb_build_array(jsonb_build_object('item', :'i_child', 'ok', true))) as post_first \gset
select t_ok(not t_allowed(:'post_first') and :'post_first'::jsonb ->> 'reason' like '%pre-trip%', 'A post-trip follows the day''s pre-trip on that bus');
select tr_submit_inspection(:'bus15', 'Pre-trip', jsonb_build_array(jsonb_build_object('item', :'i_brakes', 'ok', false, 'note', 'Soft pedal'), jsonb_build_object('item', :'i_lights', 'ok', true)), 52000) as ins2 \gset
select t_ok(t_allowed(:'ins2') and :'ins2'::jsonb ->> 'result' = 'Failed' and (:'ins2'::jsonb ->> 'out_of_service')::boolean,
            'Transportation office staff record an inspection of any bus; a failed critical item takes the bus out of service');
reset role;
select t_ok((select status from tr_vehicles where id = :'bus15') = 'Out of service', 'The bus is out of service');
select t_ok(exists (select 1 from events e where e.name = 'transportation.inspection.failed' and e.payload ->> 'inspection' = :'ins2'::jsonb ->> 'id'
                      and (select array_agg(k order by k) from jsonb_object_keys(e.payload) k) = array['critical', 'failed', 'inspection', 'kind', 'vehicle']
                      and (e.payload ->> 'failed')::int = 1 and (e.payload ->> 'critical')::boolean),
            'A failed inspection raises one event with the inspection, the bus, the kind and the counts, and no name');
select t_ok(exists (select 1 from work_orders w where w.client_ref = 'tr-inspection:' || (:'ins2'::jsonb ->> 'id') and w.priority = 'High'
                      and w.title = 'Bus 15: pre-trip inspection failed' and w.detail like '%Brakes: Soft pedal%' and w.kind = 'Inspection follow-up'),
            'Work Order opens a high-priority repair for the failed brakes, saying what the driver found');
select t_ok(exists (select 1 from event_inbox i join events e on e.id = i.event_id where e.name = 'transportation.inspection.failed' and i.stack = 'facilities' and i.status = 'Handled'),
            'Work Order handled the event');
set role authenticated;
\set WHO :ROU
:as
select tr_submit_inspection(:'bus14', 'Post-trip', jsonb_build_array(jsonb_build_object('item', :'i_child', 'ok', true)), 1040) as ins3 \gset
select t_ok(t_allowed(:'ins3'), 'The post-trip inspection is recorded');
select tr_save_inspection_item(null, 'Post-trip', 'Interior lights', false, 2) ->> 'id' as i_int \gset
select tr_submit_inspection(:'bus14', 'Post-trip', jsonb_build_array(jsonb_build_object('item', :'i_child', 'ok', true), jsonb_build_object('item', :'i_int', 'ok', false, 'note', 'Rear light out'))) as ins4 \gset
select t_ok(:'ins4'::jsonb ->> 'result' = 'Failed' and not (:'ins4'::jsonb ->> 'out_of_service')::boolean, 'A failed item that is not critical leaves the bus in service');
reset role;
select t_ok((select status from tr_vehicles where id = :'bus14') = 'In service'
        and exists (select 1 from work_orders w where w.client_ref = 'tr-inspection:' || (:'ins4'::jsonb ->> 'id') and w.priority = 'Medium'),
            'and opens a medium-priority repair');

-- ------------------------------------------------------------------ readings
set role authenticated;
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_record_reading(:'bus14', 500, null, 'oops')), 'An odometer reading below the last one needs a reason of a few words');
select t_ok(t_allowed(tr_record_reading(:'bus14', 500, null, 'Odometer replaced')), 'Office staff correct an odometer with a reason');
select t_ok(not t_allowed(tr_record_reading(:'bus14', null, null)), 'A reading has an odometer or fuel');
select tr_fleet() as fl \gset
select t_ok(exists (select 1 from jsonb_array_elements(:'fl'::jsonb -> 'vehicles') v where v ->> 'number' = '14' and (v ->> 'odometer')::int = 500
                      and v -> 'today' ->> 'Pre-trip' = 'Passed' and (v ->> 'gallons_this_year')::numeric = 31.5),
            'The fleet shows the last odometer, today''s inspections and the fuel this year');
select t_ok(exists (select 1 from jsonb_array_elements(:'fl'::jsonb -> 'failed') f where f ->> 'number' = '15' and f ->> 'work_order' like 'WO-%' and f ->> 'items' = 'Brakes: Soft pedal'),
            'The fleet lists the failed inspection with its work order');
select t_ok(jsonb_array_length(:'fl'::jsonb -> 'checklist') = 4, 'The fleet shows the checklist');
select tr_drivers() as dr \gset
select t_ok(exists (select 1 from jsonb_array_elements(:'dr'::jsonb -> 'drivers') d where d ->> 'name' = 'Dev Barton' and not (d -> 'check' ->> 'ready')::boolean)
        and exists (select 1 from jsonb_array_elements(:'dr'::jsonb -> 'drivers') d where d ->> 'name' = 'Kim Alvarez' and (d -> 'check' ->> 'ready')::boolean),
            'Drivers shows who is ready to drive');
select t_ok((tr_overview() ->> 'drivers_not_ready')::int = 1 and (tr_overview() ->> 'inspections_failed_today')::int = 2, 'The overview counts drivers not ready and failed inspections today');
reset role;
