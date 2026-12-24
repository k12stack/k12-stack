-- fixture: none
-- Transportation Stack (0761 to 0763): roads, addresses and turn by turn. A road map and an address book come in by the
-- worker's door and change nothing until a person puts them in use; homes are placed and measured inside the database;
-- a close call, a private road and an unknown address wait for a person; a second person confirms; and a route's
-- description follows one-way roads, keeps its earlier versions and gives its miles to the worksheet only on a person's word.
-- Run: core/tests/run.sh stacks/transportation/tests/roads.test.sql
\i stacks/student/tests/sis_fixture.sql
\set DIRT '00000000-0000-0000-0000-0000000000d1'
\set ROU  '00000000-0000-0000-0000-0000000000d2'
\set DRV  '00000000-0000-0000-0000-0000000000d3'
\set MGR  '00000000-0000-0000-0000-0000000000d4'
insert into auth.users (id) values (:'DIRT'), (:'ROU'), (:'DRV'), (:'MGR');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'DIRT', :'DIRT', 'Dana Rhodes', 'Director of Transportation', 3), (:'ROU', :'ROU', 'Rui Ortega', 'Routing Specialist', 2),
  (:'DRV', :'DRV', 'Dev Barton', 'Bus Driver', 1), (:'MGR', :'MGR', 'Mina Graves', 'Transportation Manager', 2);
insert into org_units (id, name, kind, reports_to, head_person) values ('transportation', 'Transportation', 'department', 'coo', :'DIRT');
insert into department_stacks values ('transportation', 'transportation');
insert into role_assignments (person_id, department_id, role) values (:'DIRT', 'transportation', 'Director'), (:'ROU', 'transportation', 'Specialist'),
  (:'DRV', 'transportation', 'Clerk'), (:'MGR', 'transportation', 'Manager');
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null;
insert into sis_share_settings (key, enabled) values ('transportation.riders', true);
-- A made-up town: the school sits at the corner of Elm Street and 1st Street. Corners are a hundredth of a degree apart:
-- 0.6909 miles north to south, 0.6008 miles west to east.
update records set data = data || '{"lat": 29.60, "lng": -95.70}'::jsonb where id = :'RBE';
\set as 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'
select current_org() as org \gset
insert into tr_workers (name, secret_hash) values ('Loader', 'none') returning id as w \gset

select t_ok((select bool_and(not has_table_privilege('authenticated', t, 'select')) from unnest(array['tr_road_maps', 'tr_road_segments', 'tr_road_graph', 'tr_road_measures', 'tr_address_files', 'tr_address_streets', 'tr_home_lookups', 'tr_directions']) t)
  and not has_function_privilege('authenticated', 'tr_worker_roads(uuid, uuid, text, jsonb)', 'execute') and not has_function_privilege('authenticated', 'tr_worker_addresses(uuid, uuid, text, jsonb)', 'execute'),
  'A screen reads no road, address or distance table, and only the worker''s door loads a map');

-- ------------------------------------------------------------------ street names and addresses
select t_ok((select count(distinct _tr_street_key(x)) = 1 from unnest(array['North Elm Street', 'N. Elm St', 'N ELM ST', 'n elm street']) x) and _tr_street_key('Farm to Market Road 1092') = 'FM 1092'
  and _tr_street_key('State Highway 6 South') = _tr_street_key('HWY 6 S') and _tr_street_key('First Street') = _tr_street_key('1st St') and _tr_street_key('Ave C') = _tr_street_key('Avenue C') and _tr_street_key('North Street') = 'NORTH ST' and _tr_street_key(' ') is null,
  'One street has one spelling, however it is written');
select t_ok((select (num, key, city, zip) = (1204, 'N ELM ST', 'ROSEWOOD', '77001') from _tr_address_parts('1204B N. Elm Street, Apt 5, Rosewood, TX 77001-1234'))
  and (select (num, key, zip) = (12, 'OAK LN', '77001') from _tr_address_parts('12 Oak Ln Rosewood TX 77001')) and (select key is null from _tr_address_parts('PO Box 9, Rosewood, TX 77001')) and (select key is null from _tr_address_parts('Elm Street')),
  'An address is read into its number, street, city and ZIP code, and a box number is not a street address');

-- ------------------------------------------------------------------ loading
select t_ok(tr_worker_roads(:'org', gen_random_uuid(), 'start', '{"source": "Made up"}') ->> 'error' is not null and tr_worker_roads(:'org', :'w', 'start', '{}') ->> 'error' is not null, 'An unknown worker, or a map with no source, is turned away');
-- A free database holds 500 MB, so a statewide file is refused before it fills one, and what had arrived is deleted
select tr_worker_roads(:'org', :'w', 'start', '{"source": "A whole state"}') ->> 'map' as big \gset
select tr_worker_roads(:'org', :'w', 'rows', jsonb_build_object('map', :'big', 'rows', jsonb_build_array(jsonb_build_array(200001, 1, 2, 0.1, 'Far Road', 0, 1, 30, jsonb_build_array(31000000, -97000000, 31001000, -97000000))))) ->> 'error' as told \gset
select t_ok(:'told' like '%200,000 stretches%' and not exists (select 1 from tr_road_maps where id = :'big'), 'A road file far larger than a county is refused, and its part-loaded map is deleted');
select tr_worker_addresses(:'org', :'w', 'start', '{"source": "A whole state"}') ->> 'file' as bigf \gset
insert into tr_address_streets (file, key, core, name, numbers, lats, lngs) select :'bigf', 'FAR RD', 'FAR', 'Far Rd', a, a, a from (select array_agg(g) a from generate_series(1, 750000) g) x;
select tr_worker_addresses(:'org', :'w', 'rows', jsonb_build_object('file', :'bigf', 'rows', '[]'::jsonb)) ->> 'error' is not null as empty_told \gset
select tr_worker_addresses(:'org', :'w', 'rows', jsonb_build_object('file', :'bigf', 'rows', jsonb_build_array(jsonb_build_array('Near Rd', null, null, jsonb_build_array(1), jsonb_build_array(31000000), jsonb_build_array(-97000000))))) ->> 'error' as told \gset
select t_ok(:'empty_told'::boolean and :'told' like '%750,000 addresses%' and not exists (select 1 from tr_address_files where id = :'bigf'), 'and so is an address file');
select tr_worker_roads(:'org', :'w', 'start', '{"source": "Made-up town", "made_on": "2026-12-01", "credit": "Made up"}') ->> 'map' as map \gset
-- streets run east to west (Elm at 29.60, Oak at 29.61, Main at 29.62), 1st to 5th run north. Corner n = row * 5 + column + 1.
-- Oak Street is one-way, west to east. 5th Street between Oak and Main is private.
\set roads '(select jsonb_agg(jsonb_build_array(n, a, b, mi, nm, ow, pub, 30, line) order by n) from (select row_number() over () n, q.* from (select i * 5 + j + 1 a, i * 5 + j + 2 b, 0.6008 mi, (array[''Elm Street'', ''Oak Street'', ''Main Street''])[i + 1] nm, (i = 1)::int ow, 1 pub, jsonb_build_array(29600000 + i * 10000, -95700000 + j * 10000, 29600000 + i * 10000, -95700000 + (j + 1) * 10000) line from generate_series(0, 2) i, generate_series(0, 3) j union all select i * 5 + j + 1, (i + 1) * 5 + j + 1, 0.6909, (array[''1st'', ''2nd'', ''3rd'', ''4th'', ''5th''])[j + 1] || '' Street'', 0, case when i = 1 and j = 4 then 0 else 1 end, jsonb_build_array(29600000 + i * 10000, -95700000 + j * 10000, 29600000 + (i + 1) * 10000, -95700000 + j * 10000) from generate_series(0, 1) i, generate_series(0, 4) j) q) z)'
select t_ok((tr_worker_roads(:'org', :'w', 'rows', jsonb_build_object('map', :'map', 'rows', :roads)) ->> 'kept')::int = 22
  and tr_worker_roads(:'org', :'w', 'finish', jsonb_build_object('map', :'map', 'segments', 23)) ->> 'error' like '23 roads were sent and 22 arrived%'
  and (tr_worker_roads(:'org', :'w', 'finish', jsonb_build_object('map', :'map', 'segments', 22)) ->> 'ready')::boolean, 'A road map is ready only when every road that was sent arrived');
select t_ok((select state = 'Ready' and segments = 22 and places = 15 from tr_road_maps where id = :'map') and _tr_road_map() is null, 'A loaded map is not in use until a person says so');
select tr_worker_addresses(:'org', :'w', 'start', '{"source": "Made-up address book"}') ->> 'file' as file \gset
select t_ok((tr_worker_addresses(:'org', :'w', 'rows', jsonb_build_object('file', :'file', 'rows', jsonb_build_array(
    jsonb_build_array('Main Street', 'Rosewood', '77001', '[100, 110, 301]'::jsonb, '[29620000, 29620000, 29620100]'::jsonb, '[-95699000, -95695000, -95662000]'::jsonb),
    jsonb_build_array('5th St', 'Rosewood', '77001', '[20, 80]'::jsonb, '[29602000, 29615000]'::jsonb, '[-95660200, -95660200]'::jsonb),
    jsonb_build_array('Elm Street', 'Rosewood', '77001', '[12, 340]'::jsonb, '[29600100, 29600100]'::jsonb, '[-95698000, -95666700]'::jsonb),
    jsonb_build_array('Elm Street', 'Otherville', '77009', '[12]'::jsonb, '[29700000]'::jsonb, '[-95500000]'::jsonb)))) ->> 'kept')::int = 4
  and tr_worker_addresses(:'org', :'w', 'finish', jsonb_build_object('file', :'file', 'points', 9)) ->> 'error' is not null
  and (tr_worker_addresses(:'org', :'w', 'finish', jsonb_build_object('file', :'file', 'points', 8)) ->> 'points')::int = 8, 'An address book is ready only when every address that was sent arrived');

set role authenticated;
\set WHO :DRV
:as
select t_ok(not (tr_use_road_map(:'map') ->> 'allowed')::boolean and not (tr_use_address_file(:'file') ->> 'allowed')::boolean and not (tr_place_homes(:'RBE') ->> 'allowed')::boolean and not (tr_measure_homes(:'RBE') ->> 'allowed')::boolean and tr_find_place('12 Elm Street') is null,
  'A driver puts no map in use, places no home and measures none');
\set WHO :ROU
:as
select tr_sync_riders() \g /dev/null
select t_ok(tr_place_homes(:'RBE') ->> 'reason' like 'No address book is in use%' and tr_measure_homes(:'RBE') ->> 'reason' like 'No road map is in use%', 'With no map in use, the answer says so');
select t_ok((tr_use_road_map(:'map') ->> 'allowed')::boolean and (tr_use_address_file(:'file') ->> 'allowed')::boolean, 'A person who manages routes puts the map and the address book in use');
select t_ok((tr_find_place('Oak St and 3rd St') -> 'places' -> 0 ->> 'lat')::numeric = 29.61 and (tr_find_place('Oak St and 3rd St') -> 'places' -> 0 ->> 'lng')::numeric = -95.68 and tr_find_place('Oak St and Nowhere Rd') ->> 'reason' like 'Those two streets do not meet%'
  and (tr_find_place('12 Elm St, Rosewood, TX 77001') -> 'places' -> 0 ->> 'lng')::numeric = -95.698, 'A stop''s point is found by its corner or its address');
reset role;

-- ------------------------------------------------------------------ homes from addresses
select id as r_ava from tr_riders where student = :'AVA' \gset
select id as r_ben from tr_riders where student = :'BEN' \gset
update tr_riders set campus = :'RBE' where id in (:'r_ava', :'r_ben');
update students set campus = :'RBE' where id in (:'AVA', :'BEN');
create temp table more as select n, gen_random_uuid() st, gen_random_uuid() rd, gen_random_uuid() g from generate_series(1, 6) n;
insert into students (id, local_id, first_name, last_name, grade, campus) select st, 'T' || n, 'Town' || n, 'Rider' || n, '4', :'RBE' from more;
insert into tr_riders (id, student, campus) select rd, st, :'RBE' from more on conflict do nothing;
insert into guardians (id, full_name, email, address) select g, 'Guardian ' || n, 'g' || n || '@example.org', (array['301 Main Street, Rosewood, TX 77001', '340 Elm St, Rosewood, TX 77001', '80 5th Street, Rosewood, TX 77001', '104 Main St, Rosewood, TX 77001', '7 Nowhere Road, Rosewood, TX 77001', '100 Main St, Rosewood, TX 77001'])[n] from more;
insert into student_guardians (student, guardian, is_primary, active, relationship, address_confidential) select st, g, true, true, 'parent', n = 6 from more;
select id as r1 from tr_riders where student = (select st from more where n = 1) \gset
select id as r2 from tr_riders where student = (select st from more where n = 2) \gset
select id as r3 from tr_riders where student = (select st from more where n = 3) \gset
select id as r4 from tr_riders where student = (select st from more where n = 4) \gset
select id as r5 from tr_riders where student = (select st from more where n = 5) \gset
select id as r6 from tr_riders where student = (select st from more where n = 6) \gset
set role authenticated;
:as
select tr_place_homes(:'RBE') as placed \gset
reset role;
select t_ok((:'placed'::jsonb ->> 'placed')::int = 3 and (:'placed'::jsonb ->> 'look')::int = 1 and (select (home_lat, home_lng, home_source) = (29.6201, -95.662, 'Address lookup') from tr_riders where id = :'r1'), 'A campus''s homes are placed from the addresses Student Records shares');
select t_ok((select result = 'Look at this' and why like 'The house number is not in the book%' from tr_home_lookups where rider = :'r4') and (select home_lng between -95.699 and -95.695 from tr_riders where id = :'r4'),
  'A house number the book does not have is placed between its neighbors, for a person to look at');
select t_ok((select result = 'Not found' and why = 'The book has no street of that name.' from tr_home_lookups where rider = :'r5') and (select result = 'No address' from tr_home_lookups where rider = :'r6') and (select home_lat is null from tr_riders where id = :'r6'),
  'An unknown street is said to be unknown, and a confidential address is never looked up');
select t_ok(not exists (select 1 from tr_home_lookups where to_jsonb(tr_home_lookups)::text ~* 'nowhere|main|elm') and not exists (select 1 from audit_log where detail ~* 'nowhere road|301 main'), 'No address is kept beside a lookup or in the audit log');
set role authenticated;
:as
select t_ok((tr_place_homes(:'RBE') ->> 'looked_up')::int = 0 and (tr_home_ok(:'r4') ->> 'allowed')::boolean and not (tr_home_ok(:'r4') ->> 'allowed')::boolean, 'A second press looks nothing up again, and a person settles a marked point once');
select tr_set_home_point(:'r5', 29.605, -95.6601, 'Entered by a person') \g /dev/null
reset role;
update guardians set address = '12 Elm Street, Rosewood, TX 77001' where id in (select g from more where n in (4, 5));
set role authenticated;
:as
select t_ok((tr_place_homes(:'RBE') ->> 'placed')::int = 1, 'A changed address is looked up again');
reset role;
select t_ok((select home_lng = -95.698 from tr_riders where id = :'r4') and (select home_source = 'Entered by a person' from tr_riders where id = :'r5'), 'and a point a person entered is never replaced');

-- ------------------------------------------------------------------ the two-mile measure
set role authenticated;
:as
select t_ok((tr_measure_homes(:'RBE') ->> 'measured')::int = 5 and (tr_measure_homes(:'RBE') ->> 'measured')::int = 0, 'A campus''s homes are measured once, and again only when something moved');
reset role;
-- 301 Main: up 1st (1.3818), along Main to longitude -95.662 (3.8 blocks of 0.6008). The way along Oak is the same length and one-way the right way.
select t_ok((select miles = 3.66 and problem is null and home_off_feet between 30 and 45 from tr_road_measures where rider = :'r1'), 'The shortest way is measured from the campus to the public road at the home');
select t_ok((select miles = 2.00 from tr_road_measures where rider = :'r2') and (select problem like 'The home is on a private road%' from tr_road_measures where rider = :'r3'), 'A home on a private road is said to be one');
select t_ok((select why like '%A person measures this one.' from _tr_measure_now(:'r3')) and (select close_ from _tr_measure_now(:'r2')) and not (select close_ from _tr_measure_now(:'r1')), 'A distance close to two miles, or with a problem, waits for a person');
-- one-way: from the corner of Oak and 5th back to 1st along Oak is not allowed, so the way goes round
select t_ok((select round((_tr_road_reach(:'map', s.n, s.miles, 60))[6]::numeric, 2) = 3.78 from tr_road_segments s where s.map = :'map' and s.name = 'Oak Street' and s.b = 10), 'A one-way street is driven one way');
set role authenticated;
:as
select t_ok(tr_record_eligibility(:'r1', 'Two or more miles', 3.5, 'Measured on the road map') ->> 'reason' like '%not typed%' and tr_record_eligibility(:'r3', 'Two or more miles', null, 'Measured on the road map') ->> 'reason' like '%private road%',
  'A road distance is worked out, never typed, and never recorded where a person has to look');
select t_ok((tr_record_measured(:'RBE') ->> 'recorded')::int = 2, 'A campus''s clear distances are recorded at once');
reset role;
select t_ok((select category = 'Two or more miles' and distance_miles = 3.66 and measured_how = 'Measured on the road map' and state = 'Pause and confirm' and measure_detail ->> 'source' = 'Made-up town' from tr_eligibility where rider = :'r1' and current)
  and not exists (select 1 from tr_eligibility where rider in (:'r2', :'r3', :'r4')), 'Recording a campus writes only the clear distances of two miles or more, and leaves the rest');
select t_ok((select measure_detail::text !~ '29\.6|95\.6' from tr_eligibility where rider = :'r1' and current), 'What a record keeps of its measurement holds no point');
set role authenticated;
:as
select t_ok(not (tr_confirm_measured(:'RBE') ->> 'allowed')::boolean, 'A specialist does not confirm');
\set WHO :MGR
:as
select t_ok((tr_confirm_measured(:'RBE', 'Road map of December 1') ->> 'confirmed')::int >= 1 and not (tr_confirm_measured(:'RBE') ->> 'allowed')::boolean, 'A Manager who did not record them confirms a campus at once');
select t_ok((select x ->> 'text' like 'The road map shows 3.66 miles along public roads%' and (x ->> 'ok')::boolean from jsonb_array_elements(tr_eligibility_check(:'r1') -> 'checks') x where x ->> 'name' = 'Road map')
  and tr_eligibility_check(:'r1') -> 'measures' ? 'Measured on the road map' and not tr_eligibility_check(:'r3') -> 'measures' ? 'Measured on the road map', 'The check card shows the road map''s distance and offers it only when it can carry a record');
select t_ok((select (c ->> 'measured')::int = 5 and (c ->> 'close')::int = 1 and (c ->> 'problems')::int >= 1 and (c ->> 'to_confirm')::int = 0 from jsonb_array_elements(tr_homes() -> 'campuses') c where c ->> 'id' = :'RBE'), 'The office sees where homes and distances stand at each campus');
select t_ok((select count(*) from jsonb_array_elements(tr_homes_to_look(:'RBE') -> 'riders') x where x ->> 'rider' in (:'r2', :'r3', :'r6')) = 3 and tr_homes_to_look(:'RBE')::text !~ '29\.6[012]|95\.6|Elm St', 'and who a person needs to look at, with no home in the list');
reset role;
update tr_riders set home_lat = 29.60, home_lng = -95.698 where id = :'r1';
select t_ok(not exists (select 1 from tr_road_measures where rider = :'r1'), 'A home that moves loses its distance');
insert into tr_eligibility (rider, category, distance_miles, measured_how, recorded_by) values (:'r2', 'Two or more miles', 2.00, 'Measured on the road map', :'ROU');
insert into tr_campus_points (campus, lat, lng, landmark) values (:'RBE', 29.61, -95.70, 'Flagpole at the front door');
set role authenticated;
:as
select t_ok(tr_confirm_eligibility(:'r2') ->> 'reason' like 'The campus landmark moved since%', 'A distance to a landmark that moved is not confirmed');
\set WHO :ROU
:as

-- ------------------------------------------------------------------ turn by turn
reset role;
insert into tr_depots (name, lat, lng) values ('North yard', 29.62, -95.70) returning id as depot \gset
insert into tr_stops (name, lat, lng) values ('Main and 3rd', 29.62, -95.68), ('Oak at 4th', 29.61, -95.672) ;
insert into tr_routes (name, depot) values ('Route 5', :'depot') returning id as rt \gset
insert into tr_runs (route, name, direction, campus) values (:'rt', 'Riverbend morning', 'To school', :'RBE') returning id as am \gset
insert into tr_run_stops (run, stop, seq, at) select :'am', id, row_number() over (order by name desc), time '07:00' + row_number() over (order by name desc) * interval '5 min' from tr_stops where name in ('Main and 3rd', 'Oak at 4th');
insert into tr_runs (route, name, direction, campus) values (:'rt', 'Riverbend afternoon', 'From school', :'RBE') returning id as pm \gset
insert into tr_run_stops (run, stop, seq, at) select :'pm', id, 1, '15:30' from tr_stops where name = 'Main and 3rd';
set role authenticated;
\set WHO :DRV
:as
select t_ok(not (tr_write_directions(:'rt') ->> 'allowed')::boolean and tr_directions(:'rt') is null, 'A driver writes no description here');
\set WHO :ROU
:as
select tr_write_directions(:'rt') as wrote \gset
select t_ok((:'wrote'::jsonb ->> 'whole')::boolean and (:'wrote'::jsonb ->> 'version')::int = 1 and (tr_write_directions(:'rt') ->> 'changed')::boolean = false, 'A route is described once, and writing it again with nothing changed adds no version');
select tr_directions(:'rt') as dr \gset
reset role;
select t_ok((select array_agg(l ->> 'from' || ' > ' || (l ->> 'to') order by o) from jsonb_array_elements(:'dr'::jsonb -> 'description' -> 'legs') with ordinality x(l, o))
  = array['North yard > Oak at 4th', 'Oak at 4th > Main and 3rd', 'Main and 3rd > ' || _tr_campus_name(:'RBE'), _tr_campus_name(:'RBE') || ' > North yard', 'North yard > ' || _tr_campus_name(:'RBE'), _tr_campus_name(:'RBE') || ' > Main and 3rd', 'Main and 3rd > North yard'],
  'The description begins and ends where the bus is parked, and goes back there between morning and afternoon');
select t_ok((select array_agg(x ->> 'say' order by o) from jsonb_array_elements(:'dr'::jsonb -> 'description' -> 'legs' -> 1 -> 'steps') with ordinality s(x, o)) = array['Go east on Oak Street', 'Turn left on 4th Street', 'Turn left on Main Street'], 'It is written turn by turn, with the way to turn and the street');
select t_ok((select bool_and(l ->> 'found' = 'true') and round(sum((l ->> 'miles')::numeric), 1) = (:'dr'::jsonb -> 'description' ->> 'miles')::numeric from jsonb_array_elements(:'dr'::jsonb -> 'description' -> 'legs') l)
  and (select s ->> 'so_far' = :'dr'::jsonb -> 'description' ->> 'miles' from jsonb_array_elements(:'dr'::jsonb -> 'description' -> 'legs' -> -1 -> 'steps') with ordinality x(s, o) order by o desc limit 1), 'Every part has its miles, and the last line is the whole route''s');
-- The last stop is a corner the bus reaches facing east. It does not turn round in the road, and Oak Street runs the other way, so the way back goes round by Elm.
select t_ok((select array_agg(x ->> 'say' order by o) from jsonb_array_elements(:'dr'::jsonb -> 'description' -> 'legs' -> -1 -> 'steps') with ordinality s(x, o)) = array['Go south on 3rd Street', 'Turn right on Elm Street', 'Turn right on 1st Street'] and :'dr' !~ 'Town1|Rider1|Ava', 'No part drives a one-way street the wrong way, and no rider is named');
select t_ok(_tr_tenths(0.04) = 'under 0.1' and _tr_tenths(0.099) = 'under 0.1' and _tr_tenths(0.26) = '0.3', 'A part under a tenth of a mile is not rounded up');
set role authenticated;
\set WHO :DRV
:as
select t_ok(not (tr_accept_directions((:'wrote'::jsonb ->> 'id')::uuid, 'Driven on December 3') ->> 'allowed')::boolean, 'Someone who does not keep the reports does not accept its miles');
\set WHO :DIRT
:as
select t_ok(tr_accept_directions((:'wrote'::jsonb ->> 'id')::uuid, '') ->> 'reason' like 'Say how it was checked%' and (tr_accept_directions((:'wrote'::jsonb ->> 'id')::uuid, 'Driven on December 3 and read from the odometer') ->> 'allowed')::boolean, 'Its miles are accepted with how they were checked');
reset role;
select t_ok((select report_daily_miles = (:'dr'::jsonb -> 'description' ->> 'miles')::numeric from tr_routes where id = :'rt'), 'and become the route''s daily miles');
insert into tr_run_stops (run, stop, seq, at) select :'pm', id, 2, '15:40' from tr_stops where name = 'Oak at 4th';
set role authenticated;
:as
select t_ok(not (tr_directions(:'rt') -> 'description' ->> 'fresh')::boolean and (select x ->> 'state' = 'Out of date' from jsonb_array_elements(tr_directions_list() -> 'routes') x where x ->> 'route' = :'rt'), 'A changed route says its description is out of date');
select tr_write_directions(:'rt') ->> 'version' as v2 \gset
select t_ok(:v2 = 2 and jsonb_array_length(tr_directions(:'rt') -> 'versions') = 2 and tr_directions(:'rt', (:'wrote'::jsonb ->> 'id')::uuid) -> 'description' ->> 'state' = 'Earlier'
  and tr_directions(:'rt') -> 'description' ->> 'name' = 'Route 5, description 2', 'A changed way is a new description with its own name, and the earlier one is kept');
reset role;
select t_ok(exists (select 1 from record_classifications where table_name = 'tr_directions' and record_id = :'wrote'::jsonb ->> 'id' and series_number = 'SD3500-06' and trigger_dates ? 'superseded'), 'and filed from the day it was replaced');
update tr_stops set lat = null, lng = null where name = 'Oak at 4th';
set role authenticated;
:as
select t_ok(tr_write_directions(:'rt') ->> 'reason' like 'No point is on file for Oak at 4th%', 'A stop with no point is named');
reset role;

-- ------------------------------------------------------------------ the wall, and the rest
\set B 'b0000000-0000-0000-0000-00000000007e'
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second-roads');
select set_config('k12.org', :'B', false) \g /dev/null
set role k12_app;
select t_ok(not exists (select 1 from tr_road_segments) and not exists (select 1 from tr_road_graph) and not exists (select 1 from tr_address_streets) and not exists (select 1 from tr_road_measures) and not exists (select 1 from tr_home_lookups) and not exists (select 1 from tr_directions) and _tr_road_map() is null,
  'Another district sees none of these roads, addresses, distances or descriptions');
reset role;
select set_config('k12.org', :'org', false) \g /dev/null
select t_ok(tr_worker_roads(:'B', :'w', 'start', '{"source": "Made up"}') ->> 'error' is not null, 'and a worker loads only into its own district');
select set_config('k12.org', :'org', false) \g /dev/null
set role authenticated;
\set WHO :ROU
:as
select t_ok((tr_remove_road_map(:'map') ->> 'allowed')::boolean and (tr_remove_address_file(:'file') ->> 'allowed')::boolean, 'A map and an address book are taken out by a person');
reset role;
select t_ok(not exists (select 1 from tr_road_segments) and not exists (select 1 from tr_road_measures) and (select count(*) from tr_directions) = 2, 'Its roads and distances go with it, and the descriptions stay');

-- ------------------------------------------------------------------ home points from a file
insert into tr_address_files (source, state) values ('Made-up address book', 'In use') returning id as file \gset
select _tr_address_rows(:'file', '[["Main Street", "Rosewood", "77001", [301], [29620100], [-95662000]]]') \g /dev/null
update tr_riders set home_lat = null, home_lng = null, home_source = null where id in (:'r1', :'r2', :'r3');
set role authenticated;
\set WHO :ROU
:as
select import_rows('transportation_homes', '[{"student_id": "T3", "address": "9 Nowhere Rd, Rosewood, TX 77001"}, {"student_id": "NOPE", "address": "301 Main St, Rosewood, TX 77001"}]') as got \gset
select import_rows('transportation_homes', '[{"student_id": "T1", "address": "301 Main St, Rosewood, TX 77001"}, {"student_id": "T2", "latitude": "29.6012", "longitude": "-95.68"}]', true) \g /dev/null
reset role;
select t_ok((select home_source = 'Address lookup' and home_lat = 29.6201 from tr_riders where id = :'r1') and (select home_source = 'Imported with the address' and home_lat = 29.6012 from tr_riders where id = :'r2')
  and (select home_lat is null from tr_riders where id = :'r3') and :'got' like '%The address of student T3 was not found%' and :'got' like '%Student NOPE is not on the riders list%', 'A file gives home points by address or by latitude and longitude, and says which rows it could not use');
