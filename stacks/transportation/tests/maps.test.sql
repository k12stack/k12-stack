-- fixture: none
-- Transportation Stack, phase 3 (0233): the map. A stop is moved on the map, every change to a stop or to a run's
-- stops is a version a person can undo, and the map never carries a rider's home.
-- Run: core/tests/run.sh stacks/transportation/tests/maps.test.sql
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

select t_ok(not has_table_privilege('authenticated', 'tr_versions', 'select'), 'A screen never reads the history table: it comes through a server function');
select t_ok((select count(*) from settings where key in ('transportation_map_background', 'transportation_map_file') and category = 'Transportation' and owner = 'department:transportation') = 2
            and (select value #>> '{}' from settings where key = 'transportation_map_background') = 'None',
            'The map background is a district setting, and it starts as None: nothing is fetched from outside');

set role authenticated;
\set WHO :ROU
:as
select tr_save_depot(null, 'North yard', '100 Depot Rd', 29.60, -95.60) ->> 'id' as dep \gset
select tr_save_vehicle(null, jsonb_build_object('number', '14', 'kind', 'School bus', 'capacity', 40, 'depot', :'dep')) ->> 'id' as bus \gset
select tr_save_tier(null, 'Tier 1', '07:30', '14:50', array[:'RBE']::uuid[]) ->> 'id' as tier \gset
select tr_save_stop(null, 'Elm and 3rd', 'North-east corner', 29.61, -95.61) ->> 'id' as s1 \gset
select tr_save_stop(null, 'Oak Park gate', null, 29.62, -95.62) ->> 'id' as s2 \gset
select tr_save_stop(null, 'Mill Lane', null, null, null) ->> 'id' as s3 \gset
select tr_save_route(null, 'Route 14', :'bus', null, :'dep') ->> 'id' as route \gset
select tr_save_run(null, :'route', 'Riverbend morning', 'To school', :'tier', :'RBE') ->> 'id' as run \gset
select t_allowed(tr_set_run_stops(:'run', jsonb_build_array(jsonb_build_object('stop', :'s1', 'at', '07:05'), jsonb_build_object('stop', :'s2', 'at', '07:12')))) as did \gset
select (tr_sync_riders() ->> 'added')::int as n1 \gset
reset role;
select id as r_ava from tr_riders where student = :'AVA' \gset
set role authenticated;
select t_allowed(tr_set_home_point(:'r_ava', 29.512345, -95.698765, 'Entered by a person')) as home \gset
select t_allowed(tr_assign_rider(:'r_ava', :'run', :'s2')) as asg \gset

-- ------------------------------------------------------------------ the map read
select tr_map() as m \gset
select t_ok(:'did'::boolean and :'home'::boolean and :'asg'::boolean and (:'m'::jsonb ->> 'allowed')::boolean and (:'m'::jsonb ->> 'can_route')::boolean
            and jsonb_array_length(:'m'::jsonb -> 'stops') = 3 and jsonb_array_length(:'m'::jsonb -> 'depots') = 1 and jsonb_array_length(:'m'::jsonb -> 'runs') = 1,
            'The map lists the depots, the stops and the runs');
select t_ok(:'m'::jsonb #>> '{runs,0,name}' = 'Riverbend morning' and :'m'::jsonb #> '{runs,0,line}' = '[[-95.61, 29.61], [-95.62, 29.62]]'::jsonb
            and :'m'::jsonb ->> 'line_note' like '%not the road%',
            'A run is drawn as straight lines from stop to stop, and the map says they are not the road');
select t_ok(exists (select 1 from jsonb_array_elements(:'m'::jsonb -> 'stops') x where x ->> 'id' = :'s2' and (x ->> 'boarding')::int = 1)
            and exists (select 1 from jsonb_array_elements(:'m'::jsonb -> 'stops') x where x ->> 'id' = :'s3' and x ->> 'lat' is null) and (:'m'::jsonb ->> 'stops_without_point')::int = 1,
            'A stop shows how many board there; a stop with no point is counted, not guessed');
select t_ok(:'m'::text !~ '29\.51|95\.69|Ava|home_lat|Sample' and not (:'m'::jsonb ? 'riders'), 'The map carries no rider''s home, and no rider''s name');
select t_ok(:'m'::jsonb #>> '{tiles,provider}' = 'None' and :'m'::jsonb #>> '{tiles,file}' is null, 'With the setting at None the map names no map file');
\set WHO :TCH
:as
select t_ok(tr_map() is null, 'A teacher does not open the map');
\set WHO :DRV
:as
select t_ok(tr_map() is null and not t_allowed(tr_move_stop(:'s1', 29.7, -95.7)), 'A driver neither opens the map nor moves a stop');
\set WHO :SUPT
:as
select t_ok(tr_map() is not null and not (tr_map() ->> 'can_route')::boolean and not t_allowed(tr_move_stop(:'s1', 29.7, -95.7)), 'The superintendent reads the map and moves nothing');

-- ------------------------------------------------------------------ moving a stop is a version
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_move_stop(:'s1', 129.7, -95.7)) and not t_allowed(tr_move_stop(:'s1', null, null)) and not t_allowed(tr_move_stop(gen_random_uuid(), 29.7, -95.7)),
            'A stop is moved to a point on the globe, and it has to be a stop on file');
select tr_move_stop(:'s1', 29.611111, -95.611111) as mv \gset
reset role;
select t_ok(t_allowed(:'mv'::jsonb) and (select lat = 29.611111 and lng = -95.611111 from tr_stops where id = :'s1')
            and (select count(*) from tr_versions where stop = :'s1') = 2
            and (select label = 'Moved Elm and 3rd' and person = :'ROU' and (before ->> 'lat')::numeric = 29.61 and (after ->> 'lat')::numeric = 29.611111 from tr_versions where id = (:'mv'::jsonb ->> 'version')::uuid),
            'The routing specialist drags a stop: the old point and the new one are kept, with who moved it');
set role authenticated;
select t_allowed(tr_save_stop(:'s1', 'Elm and 3rd', 'North-east corner', 29.611111, -95.611111)) as same \gset
reset role;
select t_ok(:'same'::boolean and (select count(*) from tr_versions where stop = :'s1') = 2, 'Saving a stop with nothing changed writes no version');
set role authenticated;
select t_ok(jsonb_array_length(tr_map() -> 'history') = 5 and tr_map() #>> '{history,0,label}' = 'Moved Elm and 3rd' and tr_map() #>> '{history,0,by}' = 'Rui Ortega'
            and (tr_map() #>> '{history,0,can_undo}')::boolean, 'The map lists the changes, newest first, with who made each');

-- ------------------------------------------------------------------ undo
\set WHO :SUPT
:as
select t_ok(not t_allowed(tr_undo((:'mv'::jsonb ->> 'version')::uuid)), 'Reading the map is not leave to undo a change');
\set WHO :ROU
:as
select tr_undo((:'mv'::jsonb ->> 'version')::uuid) as un \gset
reset role;
select t_ok(t_allowed(:'un'::jsonb) and (select lat = 29.61 and lng = -95.61 from tr_stops where id = :'s1')
            and (select undone_by is not null from tr_versions where id = (:'mv'::jsonb ->> 'version')::uuid)
            and (select label = 'Undid: Moved Elm and 3rd' and undoes = (:'mv'::jsonb ->> 'version')::uuid from tr_versions where id = (:'un'::jsonb ->> 'version')::uuid),
            'Undo puts the stop back, and the undo is itself a line in the history');
set role authenticated;
select t_ok(not t_allowed(tr_undo((:'mv'::jsonb ->> 'version')::uuid)) and tr_undo((:'mv'::jsonb ->> 'version')::uuid) ->> 'reason' like '%already%', 'A change is undone once');
select t_allowed(tr_undo((:'un'::jsonb ->> 'version')::uuid)) as redo \gset
select t_ok(:'redo'::boolean and (tr_map() -> 'stops')::text like '%29.611111%', 'Undoing the undo moves it again');
select t_ok(tr_map() #>> '{history,0,label}' = 'Redid: Moved Elm and 3rd', 'An undo that is undone reads as done again, not as an undo of an undo');
select tr_move_stop(:'s2', 29.622, -95.622) as mv2 \gset
select t_allowed(tr_move_stop(:'s2', 29.623, -95.623)) as did \gset
select t_ok(:'did'::boolean and not t_allowed(tr_undo((:'mv2'::jsonb ->> 'version')::uuid)) and tr_undo((:'mv2'::jsonb ->> 'version')::uuid) ->> 'reason' like '%changed again%',
            'An older change cannot be undone over a newer one: undo the newer one first');

-- ------------------------------------------------------------------ a run's stops are versions too
select tr_set_run_stops(:'run', jsonb_build_array(jsonb_build_object('stop', :'s2', 'at', '07:02'), jsonb_build_object('stop', :'s1', 'at', '07:09'), jsonb_build_object('stop', :'s3', 'at', '07:15'))) as rs \gset
reset role;
select t_ok(t_allowed(:'rs'::jsonb) and (select count(*) from tr_versions where run = :'run') = 2
            and (select before_stops = array[:'s1', :'s2']::uuid[] and after_stops = array[:'s2', :'s1', :'s3']::uuid[] and before_times = array['07:05', '07:12'] and label = 'Changed the stops of Riverbend morning'
                   from tr_versions where id = (:'rs'::jsonb ->> 'version')::uuid),
            'Changing the stops of a run keeps the order and times it had before');
set role authenticated;
select t_allowed(tr_set_run_stops(:'run', jsonb_build_array(jsonb_build_object('stop', :'s2', 'at', '07:02'), jsonb_build_object('stop', :'s1', 'at', '07:09'), jsonb_build_object('stop', :'s3', 'at', '07:15')))) as same \gset
reset role;
select t_ok(:'same'::boolean and (select count(*) from tr_versions where run = :'run') = 2, 'Saving the same stops again writes no version');
set role authenticated;
select tr_undo((:'rs'::jsonb ->> 'version')::uuid) as un2 \gset
reset role;
select t_ok(t_allowed(:'un2'::jsonb) and (select array_agg(stop order by seq) = array[:'s1', :'s2']::uuid[] and array_agg(to_char(at, 'HH24:MI') order by seq) = array['07:05', '07:12'] from tr_run_stops where run = :'run'),
            'Undo puts the run''s stops and times back');
set role authenticated;
select tr_set_run_stops(:'run', jsonb_build_array(jsonb_build_object('stop', :'s2', 'at', '07:12'), jsonb_build_object('stop', :'s3', 'at', '07:20'))) as rs2 \gset
select t_allowed(tr_assign_rider(:'r_ava', :'run', :'s3')) as did \gset
select t_ok(t_allowed(:'rs2'::jsonb) and :'did'::boolean and not t_allowed(tr_undo((:'rs2'::jsonb ->> 'version')::uuid)) and tr_undo((:'rs2'::jsonb ->> 'version')::uuid) ->> 'reason' like '%Riders board at Mill Lane%',
            'Undo will not take a stop off a run while riders board there');

-- ------------------------------------------------------------------ adding and retiring a stop
select tr_save_stop(null, 'Canal St', null, 29.64, -95.64) ->> 'id' as s4 \gset
reset role;
select id as v_add from tr_versions where stop = :'s4' \gset
select t_ok((select label = 'Added Canal St' and before is null from tr_versions where id = :'v_add'), 'Adding a stop is a line in the history');
set role authenticated;
select t_allowed(tr_undo(:'v_add')) as did \gset
reset role;
select t_ok(:'did'::boolean and (select not active from tr_stops where id = :'s4'), 'Undoing an added stop takes it out of use; nothing is erased');
select t_ok(not exists (select 1 from tr_versions where label ~* 'Ava|29\.51') and not exists (select 1 from information_schema.columns where table_name = 'tr_versions' and column_name ~ 'rider|student|home'),
            'The history is about stops and runs. It holds nothing about a rider');

-- ------------------------------------------------------------------ what a change is called, and which can be undone
set role authenticated;
select tr_save_stop(null, 'Pine Row', null, null, null) ->> 'id' as s5 \gset
select t_allowed(tr_save_stop(:'s5', 'Pine Row', null, 29.65, -95.65)) as placed \gset
select t_allowed(tr_save_stop(:'s5', 'Pine Row East', null, 29.65, -95.65)) as renamed \gset
select t_allowed(tr_save_stop(:'s5', 'Pine Row East', null, 29.65, -95.65, false)) as retired \gset
select t_allowed(tr_save_stop(:'s5', 'Pine Row East', null, 29.65, -95.65, true)) as back \gset
select t_allowed(tr_save_stop(:'s5', 'Pine Row East', null, null, null, true)) as cleared \gset
reset role;
select t_ok(:'placed'::boolean and :'renamed'::boolean and :'retired'::boolean and :'back'::boolean and :'cleared'::boolean
            and (select array_agg(label order by at) from tr_versions where stop = :'s5')
                = array['Added Pine Row', 'Placed Pine Row on the map', 'Renamed Pine Row to Pine Row East', 'Took Pine Row East out of use', 'Put Pine Row East back in use', 'Took Pine Row East off the map'],
            'Each kind of change to a stop is named for what it did');
set role authenticated;
select t_ok((select count(*) = 6 and count(*) filter (where (h ->> 'can_undo')::boolean) = 1
                    and bool_and((h ->> 'can_undo')::boolean = (h ->> 'label' = 'Took Pine Row East off the map'))
               from jsonb_array_elements(tr_map() -> 'history') h where h ->> 'label' like '%Pine Row%'),
            'Undo is offered on the newest change to a stop, and not on the ones under it');
select t_ok((select bool_and(not (h ->> 'can_undo')::boolean) and count(*) = 2 from jsonb_array_elements(tr_map() -> 'history') h
              where h ->> 'id' in (:'mv2'::jsonb ->> 'version', :'rs2'::jsonb ->> 'version')),
            'Undo is not offered where it would be refused: a stop moved again since, and a run whose undo would strand riders');
select tr_save_stop(null, 'Spare corner', null, null, null, false) ->> 'id' as s6 \gset
reset role;
select id as v6 from tr_versions where stop = :'s6' \gset
set role authenticated;
select t_ok(not t_allowed(tr_undo(:'v6')) and tr_undo(:'v6') ->> 'reason' like '%already out of use%'
            and not (select (h ->> 'can_undo')::boolean from jsonb_array_elements(tr_map() -> 'history') h where h ->> 'id' = :'v6'),
            'An undo that would change nothing is refused and not offered');
reset role;

-- ------------------------------------------------------------------ the district's map file
select set_config('request.jwt.claims', '', false) \g /dev/null
update settings set value = '"District map file"' where key = 'transportation_map_background';
update settings set value = '"https://example.supabase.co/storage/v1/object/public/maps/district.pmtiles"' where key = 'transportation_map_file';
set role authenticated;
\set WHO :ROU
:as
select t_ok(tr_map() #>> '{tiles,provider}' = 'District map file' and tr_map() #>> '{tiles,file}' like 'https://%district.pmtiles', 'With a district map file set, the map names it');
reset role;
update settings set value = '"http://example.com/x.pmtiles"' where key = 'transportation_map_file';
set role authenticated;
select t_ok(tr_map() #>> '{tiles,file}' is null and tr_map() #>> '{tiles,problem}' like '%https%', 'A map file address that is not https is not handed to the screen, and the map says why');

reset role;
update settings set value = '"https://example.supabase.co/storage/v1/object/public/maps/d?token=a&f=.pmtiles"' where key = 'transportation_map_file';
set role authenticated;
select tr_map() -> 'tiles' as q1 \gset
reset role;
update settings set value = '"https://example.supabase.co/storage/v1/object/public/maps/d.pmtiles#x.pmtiles"' where key = 'transportation_map_file';
set role authenticated;
select t_ok(:'q1'::jsonb ->> 'file' is null and :'q1'::jsonb ->> 'problem' like '%question mark%' and tr_map() #>> '{tiles,file}' is null,
            'A map file address with a query or a fragment is not handed to the screen: nothing signed, nothing hidden after the name');

select coalesce(tr_map() ->> 'sample', 'missing') as before_sample \gset
reset role;
update tr_stops set sample = true where id = :'s1';
set role authenticated;
select t_ok(:'before_sample' = 'false' and (tr_map() ->> 'sample') = 'true', 'The map says when its stops are sample data');

-- ------------------------------------------------------------------ a second district (a sandbox copy is in core/tests/sandbox_full_demo.test.sql)
reset role;
\set B 'b0000000-0000-0000-0000-00000000007c'
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second-maps');
select set_config('k12.org', :'B', false);
set role k12_app;
select t_ok((select count(*) from tr_versions) = 0, 'Another district sees none of this history');
with u as (update tr_stops set lat = 1.0 where id = :'s1' returning 1) select count(*) as touched from u \gset
select t_ok(:touched = 0 and not exists (select 1 from tr_stops where id = :'s1') and not exists (select 1 from tr_versions where id = (:'mv'::jsonb ->> 'version')::uuid),
            'From another district, the first district''s stop and its changes are not there to move or undo, even by id');
reset role;
select t_ok((select lat <> 1.0 from tr_stops where id = :'s1'), 'and the stop is where the first district left it');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
