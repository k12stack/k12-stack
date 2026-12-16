-- fixture: none
-- Transportation Stack, phase 4 (0234): distance and eligibility. A distance says how it was measured, the built-in
-- estimate is worked out by the server and never decides, a hazardous area is a shape that rests on the board's
-- adopted policy, and the check card says what the record shows and what was read, never that a rider qualifies.
-- Run: core/tests/run.sh stacks/transportation/tests/distance.test.sql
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
-- The campus's point is the campus's own record (Core). Riverbend has one; Oak does not.
update records set data = data || '{"lat": 29.6012, "lng": -95.6205}'::jsonb where id = :'RBE';
\set as 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'

select t_ok(not has_table_privilege('authenticated', 'tr_hazard_policies', 'select') and not has_table_privilege('authenticated', 'tr_hazard_areas', 'select') and not has_table_privilege('authenticated', 'tr_campus_points', 'select'),
            'A screen never reads the policy or area tables: they come through server functions');
select t_ok((select value #>> '{}' from settings where key = 'transportation_distance_provider') = 'Built-in estimate'
            and (select options from settings where key = 'transportation_distance_provider') = '["Built-in estimate"]'::jsonb
            and (select (value #>> '{}')::numeric = 1.3 and min_value = 1 and max_value = 2 from settings where key = 'transportation_estimate_factor')
            and (select value #>> '{}' from settings where key = 'transportation_measuring_standard') = ''
            and (select count(*) >= 5 and count(*) filter (where category is distinct from 'Transportation' or owner is distinct from 'department:transportation') = 0 from settings where key like 'transportation_%'),
            'How distance is worked out is a district setting: the built-in estimate is the one choice that works today, its factor has limits, and the measuring standard starts empty');

set role authenticated;
\set WHO :ROU
:as
select tr_sync_riders() \g /dev/null
reset role;
select id as r_ava from tr_riders where student = :'AVA' \gset
select id as r_ben from tr_riders where student = :'BEN' \gset
select id as r_cal from tr_riders where student = :'CAL' \gset
set role authenticated;

-- ------------------------------------------------------------------ the check card and the built-in estimate
\set WHO :DRV
:as
select t_ok(tr_eligibility_check(:'r_ava') is null and tr_hazards() is null, 'A driver has no check card and no list of hazardous areas');
\set WHO :SUPT
:as
select t_ok(tr_eligibility_check(:'r_ava') is null and tr_hazards() is not null, 'The superintendent reads the areas, and not a rider''s check card: it says how far a home is');
\set WHO :ROU
:as
select tr_eligibility_check(:'r_ava') as card \gset
select t_ok((:'card'::jsonb ->> 'allowed')::boolean and :'card'::jsonb -> 'estimate' = 'null'::jsonb and :'card'::jsonb -> 'record' = 'null'::jsonb
            and exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'checks') c where c ->> 'name' = 'Home point' and c -> 'ok' is distinct from 'true'::jsonb and c ->> 'fix' is not null),
            'With no home point the card works nothing out, and says what is missing and how to correct it');
select t_ok(t_allowed(tr_set_home_point(:'r_ava', 29.6212, -95.6205, 'Entered by a person')), 'A home point is entered');
select tr_eligibility_check(:'r_ava') as card \gset
select t_ok((:'card'::jsonb #>> '{estimate,miles}')::numeric = 1.80 and (:'card'::jsonb #>> '{estimate,straight_miles}')::numeric = 1.38
            and (:'card'::jsonb #>> '{estimate,factor}')::numeric = 1.3 and :'card'::jsonb #>> '{estimate,how}' = 'Built-in estimate' and :'card'::jsonb #>> '{estimate,provider}' = 'builtin',
            'The built-in estimate is the straight line times the district''s factor: 1.38 miles becomes 1.80');
select t_ok(:'card' !~ '29\.62|95\.62|home_lat|home_lng', 'The card says how far, and never where: the home point is not on it');
select t_ok(:'card' !~* 'qualif|is eligible for funding', 'No card says a rider qualifies for anything');
select t_ok(exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'rules') q where q ->> 'code' = 'elig.two_miles' and q ->> 'cite' = '48.151(b)(1)' and q ->> 'citation' is not null)
            and exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'rules') q where q ->> 'code' = 'guide.distance' and q ->> 'confirm' like '%estimate%'),
            'The card carries what was read, with its source: the two-mile rule and how the agency asks distance to be measured');
select t_ok(exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'checks') c where c ->> 'name' = 'Measuring standard' and c -> 'ok' is distinct from 'true'::jsonb),
            'The card says the district has not written down the landmarks it measures between');
select t_ok(not (:'card'::jsonb -> 'measures') ? 'From a routing engine' and (:'card'::jsonb -> 'measures') ? 'Built-in estimate' and (:'card'::jsonb -> 'measures') ? 'Measured on a map by a person',
            'A person can choose a measure a person can make; a routing engine''s answer is not one of them');

select tr_record_eligibility(:'r_ava', 'Two or more miles', 2.4, 'Built-in estimate') as typed \gset
select t_ok(not t_allowed(:'typed'::jsonb) and :'typed'::jsonb ->> 'reason' like '%worked out%', 'A built-in estimate cannot be typed: the server works it out');
select tr_record_eligibility(:'r_ava', 'Two or more miles', 2.4, 'From a routing engine') as typed \gset
select t_ok(not t_allowed(:'typed'::jsonb) and :'typed'::jsonb ->> 'reason' like '%routing engine%', 'and a person cannot type a routing engine''s answer');
select t_allowed(tr_record_eligibility(:'r_ava', 'Two or more miles', null, 'Built-in estimate')) as did \gset
reset role;
select t_ok(:'did'::boolean and (select distance_miles = 1.80 and measured_how = 'Built-in estimate' and (measure_detail ->> 'straight_miles')::numeric = 1.38 and (measure_detail ->> 'factor')::numeric = 1.3
                                   and measure_detail::text !~ '29\.6|95\.6' from tr_eligibility where rider = :'r_ava' and current),
            'Recording the built-in estimate keeps the number with what it was made from, and not the points');
set role authenticated;
\set WHO :DIRT
:as
select t_ok(not t_allowed(tr_confirm_eligibility(:'r_ava')) and tr_confirm_eligibility(:'r_ava') ->> 'reason' like '%estimate%', 'Nothing is decided on an estimate: the director cannot confirm it');
\set WHO :ROU
:as
select t_ok(exists (select 1 from jsonb_array_elements(tr_eligibility_check(:'r_ava') -> 'checks') c where c ->> 'name' = 'Distance' and c -> 'ok' = 'false'::jsonb and c ->> 'text' like '%estimate%'),
            'and the card shows it as a stop, with the reason');
select t_ok(not t_allowed(tr_record_eligibility(:'r_cal', 'Two or more miles', null, 'Built-in estimate'))
            and tr_record_eligibility(:'r_cal', 'Two or more miles', null, 'Built-in estimate') ->> 'reason' like '%home point%', 'No home point, no estimate');
select t_ok(t_allowed(tr_set_home_point(:'r_ben', 29.59, -95.64, 'Entered by a person'))
            and not t_allowed(tr_record_eligibility(:'r_ben', 'Two or more miles', null, 'Built-in estimate'))
            and tr_record_eligibility(:'r_ben', 'Two or more miles', null, 'Built-in estimate') ->> 'reason' like '%campus%',
            'A campus with no point on its own record, no estimate');
-- the landmark Transportation measures to at a campus
select t_ok(not t_allowed(tr_set_campus_point(:'OAK', 129.6, -95.65, 'Bus loop on Oak Street')) and not t_allowed(tr_set_campus_point(:'OAK', 29.60, -95.65, ' '))
            and not t_allowed(tr_set_campus_point(gen_random_uuid(), 29.60, -95.65, 'Bus loop on Oak Street')), 'A campus point is on the globe, names its landmark and belongs to a campus');
select t_allowed(tr_set_campus_point(:'OAK', 29.60, -95.65, 'Bus loop on Oak Street')) as did \gset
select tr_eligibility_check(:'r_ben') as card \gset
select t_ok(:'did'::boolean and (:'card'::jsonb #>> '{estimate,miles}')::numeric between 1.1 and 1.3
            and exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'checks') c where c ->> 'name' = 'Campus point' and c -> 'ok' = 'true'::jsonb and c ->> 'text' like '%Bus loop on Oak Street%'),
            'Transportation sets the landmark it measures to at a campus, and the card names it');
select t_allowed(tr_set_campus_point(:'RBE', 29.70, -95.6205, 'Flagpole at the front door')) as did \gset
select t_ok(:'did'::boolean and (tr_eligibility_check(:'r_ava') #>> '{estimate,straight_miles}')::numeric between 5.3 and 5.6, 'Where Transportation set a landmark, it is used in place of the campus record''s point');
select t_ok(exists (select 1 from jsonb_array_elements(tr_hazards() -> 'campuses') c where c ->> 'name' = 'Oak Middle' and c ->> 'source' = 'Transportation' and c ->> 'landmark' = 'Bus loop on Oak Street' and (c ->> 'lat')::numeric = 29.60)
            and (tr_hazards() ->> 'can_route')::boolean, 'The campus points are listed with where each came from');
select t_allowed(tr_set_campus_point(:'RBE', null, null, null)) as did \gset
select t_ok(:'did'::boolean and (tr_eligibility_check(:'r_ava') #>> '{estimate,miles}')::numeric = 1.80
            and exists (select 1 from jsonb_array_elements(tr_eligibility_check(:'r_ava') -> 'checks') c where c ->> 'name' = 'Campus point' and c -> 'ok' = 'true'::jsonb and c ->> 'text' like '%campus''s own record%')
            and exists (select 1 from jsonb_array_elements(tr_hazards() -> 'campuses') c where c ->> 'name' = 'Riverbend Elementary' and c ->> 'source' = 'Campus record'),
            'Taking the landmark off goes back to the point on the campus''s own record');
reset role;
update settings set value = '1.5'::jsonb where key = 'transportation_estimate_factor';
set role authenticated;
select t_ok((tr_eligibility_check(:'r_ava') #>> '{estimate,miles}')::numeric = 2.07, 'The factor is the district''s: at 1.5 the same line reads 2.07 miles');
reset role;
update settings set value = '9'::jsonb where key = 'transportation_estimate_factor';
set role authenticated;
select t_ok((tr_eligibility_check(:'r_ava') #>> '{estimate,factor}')::numeric = 1.3, 'A factor outside 1 to 2 is not used: the estimate falls back to 1.3');
reset role;
update settings set value = '1.3'::jsonb where key = 'transportation_estimate_factor';
update settings set value = '"osrm"'::jsonb where key = 'transportation_distance_provider';
set role authenticated;
select tr_eligibility_check(:'r_ava') as card \gset
select t_ok(:'card'::jsonb -> 'estimate' = 'null'::jsonb and :'card'::jsonb ->> 'estimate_note' like '%routing worker%'
            and not t_allowed(tr_record_eligibility(:'r_ava', 'Two or more miles', null, 'Built-in estimate')),
            'A road engine answers through the district''s routing worker, which is not connected: the card says so and works nothing out');
reset role;
update settings set value = '"google"'::jsonb where key = 'transportation_distance_provider';
set role authenticated;
select t_ok(tr_eligibility_check(:'r_ava') -> 'estimate' = 'null'::jsonb and tr_eligibility_check(:'r_ava') ->> 'estimate_note' like '%not built%', 'Google is not built, and the card says so');
reset role;
update settings set value = '"Built-in estimate"'::jsonb where key = 'transportation_distance_provider';
update settings set value = '"From the campus flagpole to the end of the driveway, along public roads"'::jsonb where key = 'transportation_measuring_standard';
set role authenticated;
select t_ok(exists (select 1 from jsonb_array_elements(tr_eligibility_check(:'r_ava') -> 'checks') c where c ->> 'name' = 'Measuring standard' and c -> 'ok' = 'true'::jsonb and c ->> 'text' like '%flagpole%'),
            'Once the district writes its measuring standard down, the card shows it');
select t_ok(t_allowed(tr_record_eligibility(:'r_ava', 'Two or more miles', 4.0, 'Measured on a map by a person', 'Along Elm and Mill')), 'A person measures and records 4.0 miles');
select t_ok(exists (select 1 from jsonb_array_elements(tr_eligibility_check(:'r_ava') -> 'checks') c where c ->> 'name' = 'Record and estimate' and c -> 'ok' = 'null'::jsonb and c ->> 'text' like '%1.80%' and c ->> 'text' like '%4.00%'),
            'When the record and the estimate are far apart the card asks a person to look again, and decides nothing');
select t_ok(t_allowed(tr_record_eligibility(:'r_ava', 'Two or more miles', 2.1, 'Measured on a map by a person', 'Along Elm and Mill')), 'The measurement is corrected to 2.1 miles');
select tr_eligibility_check(:'r_ava') as card \gset
select t_ok(not exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'checks') c where c ->> 'name' = 'Record and estimate' and c -> 'ok' is distinct from 'true'::jsonb)
            and exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'checks') c where c ->> 'name' = 'Distance' and c -> 'ok' = 'true'::jsonb and c ->> 'text' like '%2.10%' and c ->> 'text' like '%Rui Ortega%')
            and exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'checks') c where c ->> 'name' = 'Confirmed by a second person' and c -> 'ok' = 'null'::jsonb),
            'A measured distance of two miles or more passes, with who measured it, and the card waits for a second person');
\set WHO :DIRT
:as
select t_ok(t_allowed(tr_confirm_eligibility(:'r_ava')), 'The director confirms a measured distance');
\set WHO :ROU
:as
select t_ok(exists (select 1 from jsonb_array_elements(tr_eligibility_check(:'r_ava') -> 'checks') c where c ->> 'name' = 'Confirmed by a second person' and c -> 'ok' = 'true'::jsonb and c ->> 'text' like '%Dana Rhodes%'),
            'and the card says who confirmed');

-- ------------------------------------------------------------------ the board's policy and its areas
select tr_save_hazard_policy(null, 'Hazardous traffic areas, 2026-27', current_date - 30, 'Board minutes of the adoption meeting, item 9') as pol_r \gset
select :'pol_r'::jsonb ->> 'id' as pol \gset
select t_ok(t_allowed(:'pol_r'::jsonb) and :'pol_r'::jsonb ->> 'state' = 'Pause and confirm', 'The routing specialist records the board''s policy; it waits for a second person');
select t_ok(not t_allowed(tr_save_hazard_policy(null, 'HZ', current_date - 30, 'Board minutes, item 9'))
            and not t_allowed(tr_save_hazard_policy(null, 'Hazardous traffic areas, 2027-28', null, 'Board minutes, item 9'))
            and not t_allowed(tr_save_hazard_policy(null, 'Hazardous traffic areas, 2027-28', current_date - 30, '  ')),
            'A policy needs a title, the date the board adopted it and where the adopted document is kept');
\set SQ '[[29.615, -95.63], [29.615, -95.61], [29.63, -95.61], [29.63, -95.63]]'
select t_ok(not t_allowed(tr_save_hazard_area(null, :'pol', 'Mill Lane crossing', 'Hazardous traffic conditions', 'No sidewalk and a four-lane crossing', '[[29.615, -95.63], [29.615, -95.61]]'::jsonb))
            and not t_allowed(tr_save_hazard_area(null, :'pol', 'Mill Lane crossing', 'Hazardous traffic conditions', 'No sidewalk and a four-lane crossing', '[[129.6, -95.63], [29.615, -95.61], [29.63, -95.61]]'::jsonb))
            and not t_allowed(tr_save_hazard_area(null, :'pol', 'Mill Lane crossing', 'Hazardous traffic conditions', 'No sidewalk and a four-lane crossing', '{"a": 1}'::jsonb))
            and not t_allowed(tr_save_hazard_area(null, :'pol', 'Mill Lane crossing', 'Hazardous traffic conditions', 'No sidewalk and a four-lane crossing', '[[29.615, -95.63], "x", [29.63, -95.61]]'::jsonb)),
            'An area is a shape of three or more points on the globe');
select t_ok(not t_allowed(tr_save_hazard_area(null, :'pol', 'Mill Lane crossing', 'Dangerous', 'No sidewalk and a four-lane crossing', :'SQ'::jsonb))
            and not t_allowed(tr_save_hazard_area(null, :'pol', 'Mill Lane crossing', 'Hazardous traffic conditions', ' ', :'SQ'::jsonb))
            and not t_allowed(tr_save_hazard_area(null, gen_random_uuid(), 'Mill Lane crossing', 'Hazardous traffic conditions', 'No sidewalk and a four-lane crossing', :'SQ'::jsonb)),
            'An area says which of the two kinds it is, what the board said makes it so, and which policy names it');
select tr_save_hazard_area(null, :'pol', 'Mill Lane crossing', 'Hazardous traffic conditions', 'No sidewalk and a four-lane crossing', :'SQ'::jsonb) as area_r \gset
select :'area_r'::jsonb ->> 'id' as area \gset
select t_ok(t_allowed(:'area_r'::jsonb), 'The routing specialist draws the area the policy names');
select t_ok(not t_allowed(tr_save_hazard_area(null, :'pol', 'mill lane crossing', 'Hazardous traffic conditions', 'No sidewalk', :'SQ'::jsonb)), 'Two areas in use do not share a name');
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_save_hazard_policy(null, 'Hazardous traffic areas, 2027-28', current_date, 'Board minutes, item 2'))
            and not t_allowed(tr_save_hazard_area(null, :'pol', 'Depot Street', 'Hazardous traffic conditions', 'No shoulder', :'SQ'::jsonb))
            and not t_allowed(tr_retire_hazard_area(:'area')) and not t_allowed(tr_confirm_hazard_policy(:'pol')) and not t_allowed(tr_end_hazard_policy(:'pol', current_date))
            and not t_allowed(tr_set_campus_point(:'OAK', 29.61, -95.65, 'Front door')),
            'A driver changes none of it');
\set WHO :SUPT
:as
select tr_hazards() as hz \gset
select t_ok(:'hz'::jsonb #>> '{policies,0,title}' = 'Hazardous traffic areas, 2026-27' and :'hz'::jsonb #>> '{policies,0,state}' = 'Pause and confirm'
            and :'hz'::jsonb #>> '{policies,0,recorded_by}' = 'Rui Ortega' and :'hz'::jsonb #>> '{areas,0,name}' = 'Mill Lane crossing'
            and jsonb_array_length(:'hz'::jsonb #> '{areas,0,shape}') = 4 and (:'hz'::jsonb #>> '{areas,0,counts}') = 'false' and :'hz'::jsonb #>> '{areas,0,why_not}' like '%confirm%'
            and (:'hz'::jsonb ->> 'can_write') = 'false' and (:'hz'::jsonb ->> 'can_confirm') = 'false',
            'The list shows each policy, who recorded it, its areas as shapes, and that an area does not count until its policy is confirmed');
select t_ok(exists (select 1 from jsonb_array_elements(:'hz'::jsonb -> 'rules') q where q ->> 'code' = 'fund.hazard_board') and exists (select 1 from jsonb_array_elements(:'hz'::jsonb -> 'rules') q where q ->> 'code' = 'guide.hazard_effective')
            and :'hz' !~* 'qualif', 'with what was read about the board naming the areas and the date they count from');

-- a rider in the category: the area is chosen, never typed
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_record_eligibility(:'r_cal', 'Two or more miles', 2.5, 'Measured on a map by a person', null, :'area'))
            and not t_allowed(tr_record_eligibility(:'r_cal', 'Hazardous area', null, null, null, gen_random_uuid())),
            'An area goes with the Hazardous area category only, and it is one of the district''s own');
select t_ok(t_allowed(tr_record_eligibility(:'r_ben', 'Hazardous area')), 'The category can be recorded before the area is chosen');
select t_allowed(tr_record_eligibility(:'r_cal', 'Hazardous area', null, null, null, :'area')) as did \gset
\set WHO :DIRT
:as
select tr_confirm_eligibility(:'r_ben', 'Area 3 in the board''s policy: no sidewalk on Mill Lane') as no_area \gset
select tr_confirm_eligibility(:'r_cal') as no_pol \gset
select t_ok(not t_allowed(:'no_area'::jsonb) and :'no_area'::jsonb ->> 'reason' like '%Choose the area%', 'A typed sentence is no longer enough: with no area chosen, the category is not confirmed');
select t_ok(:'did'::boolean and not t_allowed(:'no_pol'::jsonb) and :'no_pol'::jsonb ->> 'reason' like '%has not been confirmed%', 'and neither is one whose policy no second person has confirmed');
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_confirm_hazard_policy(:'pol')), 'Confirming the board''s adoption takes a Manager or above');
select tr_save_hazard_policy(null, 'High-risk areas, 2027-28', current_date + 10, 'Agenda for the coming meeting, item 4') ->> 'id' as pol2 \gset
\set WHO :MGR
:as
select tr_save_hazard_policy(null, 'Walking program areas, 2026-27', current_date - 5, 'Board minutes, item 12') ->> 'id' as pol3 \gset
select t_ok(not t_allowed(tr_confirm_hazard_policy(:'pol3')) and tr_confirm_hazard_policy(:'pol3') ->> 'reason' like '%own work%', 'No one confirms a policy they recorded themselves');
select tr_confirm_hazard_policy(:'pol2') as early \gset
select t_ok(not t_allowed(:'early'::jsonb) and :'early'::jsonb ->> 'reason' like '%has not come%', 'A policy the board has not adopted yet is not confirmed');
select t_allowed(tr_confirm_hazard_policy(:'pol')) as did \gset
reset role;
select t_ok(:'did'::boolean and (select state = 'Confirmed' and confirmed_by = :'MGR' and recorded_by = :'ROU' from tr_hazard_policies where id = :'pol'), 'The manager confirms the adoption date against the board''s record, by name');
set role authenticated;
select t_ok((tr_hazards() #>> '{areas,0,counts}') = 'true' and tr_hazards() #>> '{areas,0,why_not}' is null, 'and its areas count from then');
\set WHO :DIRT
:as
select t_allowed(tr_confirm_eligibility(:'r_cal')) as did \gset
reset role;
select t_ok(:'did'::boolean and (select state = 'Confirmed' and hazard_area = :'area' and distance_miles is null from tr_eligibility where rider = :'r_cal' and current),
            'With the area chosen and its policy confirmed, the director confirms the category; the record keeps which area');
set role authenticated;
\set WHO :ROU
:as
select t_ok(t_allowed(tr_set_home_point(:'r_cal', 29.62, -95.62, 'Entered by a person')), 'The rider''s home point is entered, inside the area as drawn');
select t_allowed(tr_record_eligibility(:'r_cal', 'Hazardous area', null, 'Built-in estimate', null, :'area')) as did \gset
\set WHO :DIRT
:as
select t_ok(:'did'::boolean and not t_allowed(tr_confirm_eligibility(:'r_cal')) and tr_confirm_eligibility(:'r_cal') ->> 'reason' like '%estimate%', 'An estimate decides nothing here either');
\set WHO :ROU
:as
select t_allowed(tr_record_eligibility(:'r_cal', 'Hazardous area', 2.5, 'Measured on a map by a person', null, :'area')) as did \gset
\set WHO :DIRT
:as
select t_ok(:'did'::boolean and not t_allowed(tr_confirm_eligibility(:'r_cal')) and tr_confirm_eligibility(:'r_cal') ->> 'reason' like '%within two miles%',
            'The category is for riders within two miles: a record of 2.5 miles is not confirmed in it');
\set WHO :ROU
:as
select t_allowed(tr_record_eligibility(:'r_cal', 'Hazardous area', 1.3, 'Measured on a map by a person', null, :'area')) as did \gset
select tr_eligibility_check(:'r_cal') as card \gset
select t_ok(:'did'::boolean and not (:'card'::jsonb ? 'inside') and :'card'::jsonb #>> '{record,area,name}' = 'Mill Lane crossing'
            and exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'checks') c where c ->> 'name' = 'Hazardous area' and c -> 'ok' = 'true'::jsonb and c ->> 'text' like '%Mill Lane crossing%')
            and exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'checks') c where c ->> 'name' = 'Home point and the area' and c -> 'ok' = 'true'::jsonb)
            and exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'areas') x where x ->> 'id' = :'area' and (x ->> 'counts')::boolean)
            and :'card' !~ '29\.62|95\.62' and :'card' !~* 'qualif',
            'The card names the area, the policy it rests on and that the home point is inside it as drawn, without the point');
\set WHO :DIRT
:as
select t_ok(t_allowed(tr_confirm_eligibility(:'r_cal')), 'A measured 1.3 miles in a named area of a confirmed policy is confirmed');
-- a home outside the shape is shown, and does not decide
\set WHO :ROU
:as
select t_ok(t_allowed(tr_set_home_point(:'r_cal', 29.60, -95.60, 'Entered by a person')), 'The home point is corrected to a place outside the shape');
select t_ok(exists (select 1 from jsonb_array_elements(tr_eligibility_check(:'r_cal') -> 'checks') c where c ->> 'name' = 'Home point and the area' and c -> 'ok' = 'null'::jsonb and c ->> 'text' like '%outside%'),
            'A home point outside the area as drawn is a question for a person, not a stop: the category is about the walk to school');

-- the policy changes after riders rest on it
select t_ok(t_allowed(tr_save_hazard_policy(:'pol', 'Hazardous traffic areas, 2026-27', current_date - 20, 'Board minutes of the adoption meeting, item 9')), 'The adoption date on a confirmed policy is corrected');
select tr_hazards() as hz \gset
select t_ok((select p ->> 'state' from jsonb_array_elements(:'hz'::jsonb -> 'policies') p where p ->> 'id' = :'pol') = 'Pause and confirm' and (:'hz'::jsonb #>> '{areas,0,counts}') = 'false' and (:'hz'::jsonb ->> 'to_review')::int = 1
            and (:'hz'::jsonb #>> '{areas,0,riders}')::int = 1,
            'A changed policy waits for a second person again, and the one rider confirmed on its area is counted for another look');
select t_ok(exists (select 1 from jsonb_array_elements(tr_eligibility_check(:'r_cal') -> 'checks') c where c ->> 'name' = 'Hazardous area' and c -> 'ok' = 'false'::jsonb and c ->> 'text' like '%has not been confirmed%'),
            'and that rider''s card says why');
\set WHO :MGR
:as
select t_allowed(tr_confirm_hazard_policy(:'pol')) as did \gset
select t_ok(:'did'::boolean and (tr_hazards() ->> 'to_review')::int = 0, 'Confirmed again, nothing waits');
\set WHO :ROU
:as
select t_allowed(tr_retire_hazard_area(:'area')) as did \gset
select t_ok(:'did'::boolean and (tr_hazards() ->> 'to_review')::int = 1 and (tr_hazards() #>> '{areas,0,active}') = 'false'
            and not exists (select 1 from jsonb_array_elements(tr_eligibility_check(:'r_cal') -> 'areas') x where x ->> 'id' = :'area')
            and not t_allowed(tr_record_eligibility(:'r_ben', 'Hazardous area', null, null, null, :'area')),
            'An area taken out of use is not offered for new records, and riders resting on it are counted for another look');
select t_allowed(tr_retire_hazard_area(:'area', true)) as did \gset
select t_ok(:'did'::boolean and (tr_hazards() ->> 'to_review')::int = 0, 'It can be put back in use');
select not t_allowed(tr_end_hazard_policy(:'pol', current_date + 400)) and t_allowed(tr_end_hazard_policy(:'pol', current_date - 2)) as did \gset
select t_ok(:'did'::boolean and (tr_hazards() #>> '{areas,0,counts}') = 'false'
            and tr_hazards() #>> '{areas,0,why_not}' like '%ended%' and (tr_hazards() ->> 'to_review')::int = 1,
            'A policy that has ended carries no new confirmation, and its riders are counted for another look');
select t_allowed(tr_end_hazard_policy(:'pol', null)) as did \gset
select t_ok(:'did'::boolean and (tr_hazards() #>> '{areas,0,counts}') = 'false'
            and (select p ->> 'state' from jsonb_array_elements(tr_hazards() -> 'policies') p where p ->> 'id' = :'pol') = 'Pause and confirm',
            'Taking the end date off an ended policy is a change: it waits for a second person before its areas carry a confirmation again');
select t_ok(not t_allowed(tr_confirm_hazard_policy(:'pol')), 'and the person who took it off is not that second person');
\set WHO :MGR
:as
select t_allowed(tr_confirm_hazard_policy(:'pol')) as did \gset
select t_ok(:'did'::boolean and (tr_hazards() #>> '{areas,0,counts}') = 'true', 'Confirmed by the manager, it is in force again');

-- ------------------------------------------------------------------ a confirmation describes what was confirmed
-- The areas are part of what the second person confirmed. One person alone cannot add, redraw or move an area under a
-- confirmed policy and keep the confirmation.
\set WHO :ROU
:as
select tr_save_hazard_area(:'area', :'pol', 'Mill Lane crossing', a ->> 'kind', a ->> 'conditions', a -> 'shape') as same from jsonb_array_elements(tr_hazards() -> 'areas') a where a ->> 'id' = :'area' \gset
select t_ok(t_allowed(:'same'::jsonb) and (tr_hazards() #>> '{areas,0,counts}') = 'true', 'Saving an area with nothing changed leaves the confirmation as it is');
select tr_save_hazard_area(:'area', :'pol', 'Mill Lane crossing', 'Hazardous traffic conditions', 'No sidewalk and a four-lane crossing with no signal', '[[30.40,-95.10],[30.40,-95.00],[30.50,-95.00],[30.50,-95.10]]'::jsonb) as moved \gset
select tr_hazards() as hz \gset
select t_ok(t_allowed(:'moved'::jsonb) and (select p ->> 'state' from jsonb_array_elements(:'hz'::jsonb -> 'policies') p where p ->> 'id' = :'pol') = 'Pause and confirm'
            and (:'hz'::jsonb #>> '{areas,0,counts}') = 'false' and (:'hz'::jsonb ->> 'to_review')::int = 1,
            'Redrawing an area under a confirmed policy sends the policy back to wait for a second person, and the rider confirmed on it is counted for another look');
select tr_eligibility_check(:'r_cal') as card \gset
select t_ok(exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'checks') c where c ->> 'name' = 'Hazardous area' and c -> 'ok' = 'false'::jsonb)
            and :'card' not like '%Confirmed against the board%'
            and not exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'checks') c where c ->> 'name' = 'Home point and the area'),
            'The rider''s card no longer shows the earlier confirmation, and does not say whether the home is inside a shape no second person has seen');
select t_ok(not t_allowed(tr_confirm_hazard_policy(:'pol')), 'The person who redrew it does not confirm it');
\set WHO :MGR
:as
select t_ok(t_allowed(tr_confirm_hazard_policy(:'pol')), 'The manager confirms the policy with its area as redrawn');
\set WHO :ROU
:as
select tr_save_hazard_area(null, :'pol', 'Depot Road bend', 'Hazardous traffic conditions', 'A blind bend with no shoulder', '[[29.50,-95.70],[29.50,-95.69],[29.51,-95.69]]'::jsonb) as added \gset
select t_ok(t_allowed(:'added'::jsonb) and not exists (select 1 from jsonb_array_elements(tr_hazards() -> 'areas') a where (a ->> 'counts')::boolean),
            'Adding an area to a confirmed policy also waits for the second person: the new area carries no confirmation it was never given');
\set WHO :MGR
:as
select t_ok(t_allowed(tr_confirm_hazard_policy(:'pol')), 'Confirmed with both areas');
\set WHO :ROU
:as
select tr_save_hazard_policy(null, 'Draft areas for next year', current_date - 1, 'Not yet before the board, working copy') ->> 'id' as pol2 \gset
select tr_save_hazard_area(null, :'pol2', 'Probe box', 'Hazardous traffic conditions', 'A working copy, not adopted', '[[29.60,-95.61],[29.60,-95.60],[29.61,-95.60]]'::jsonb) ->> 'id' as area2 \gset
select t_ok(not (select (a ->> 'counts')::boolean from jsonb_array_elements(tr_hazards() -> 'areas') a where a ->> 'id' = :'area2'), 'An area under a policy no one has confirmed carries no confirmation');
select tr_save_hazard_area(:'area2', :'pol', 'Probe box', 'Hazardous traffic conditions', 'A working copy, not adopted', '[[29.60,-95.61],[29.60,-95.60],[29.61,-95.60]]'::jsonb) as hop \gset
select t_ok(t_allowed(:'hop'::jsonb) and not exists (select 1 from jsonb_array_elements(tr_hazards() -> 'areas') a where (a ->> 'counts')::boolean),
            'Moving an area under a confirmed policy does not lend it that confirmation: the policy waits again');
\set WHO :MGR
:as
select t_ok(t_allowed(tr_confirm_hazard_policy(:'pol')), 'The manager confirms what the policy now holds');

-- ------------------------------------------------------------------ nothing is decided on an estimate, whichever way the decision goes
\set WHO :ROU
:as
select t_allowed(tr_record_eligibility(:'r_ava', 'Not eligible', null, 'Built-in estimate')) as did \gset
\set WHO :DIRT
:as
select t_ok(:'did'::boolean and not t_allowed(tr_confirm_eligibility(:'r_ava')) and tr_confirm_eligibility(:'r_ava') ->> 'reason' like '%estimate%',
            'Not eligible is the answer that leaves a student without a ride: it is not confirmed on an estimate either');
select t_ok(exists (select 1 from jsonb_array_elements(tr_eligibility_check(:'r_ava') -> 'checks') c where c ->> 'name' = 'Distance' and c -> 'ok' = 'false'::jsonb and c ->> 'text' like '%estimate%'),
            'and the card says so before anyone presses Confirm');
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_record_eligibility(:'r_ava', 'Two or more miles', 1.996, 'Measured on a map by a person'))
            and tr_record_eligibility(:'r_ava', 'Two or more miles', 1.996, 'Measured on a map by a person') ->> 'reason' like '%two decimal%',
            'A typed 1.996 miles is not rounded up to two miles: a distance is given to two decimal places at most');
select t_allowed(tr_record_eligibility(:'r_ava', 'Not eligible', 2.5, 'Measured on a map by a person')) as did \gset
select t_ok(:'did'::boolean and exists (select 1 from jsonb_array_elements(tr_eligibility_check(:'r_ava') -> 'checks') c where c ->> 'name' = 'Distance' and c -> 'ok' = 'null'::jsonb and c ->> 'text' like '%two miles or more%'),
            'Not eligible at a measured two miles or more can be right (the reason is something other than distance), so the card asks a person to look');
\set WHO :DIRT
:as
select t_ok(t_allowed(tr_confirm_eligibility(:'r_ava', 'Attends by transfer from outside the attendance zone')), 'and a second person can confirm it');

-- ------------------------------------------------------------------ moving the place a campus is measured to leaves a record
\set WHO :ROU
:as
select t_allowed(tr_set_campus_point(:'RBE', 29.6100, -95.6200, 'Bus loop gate')) as did \gset
select tr_hazards() as hz \gset
reset role;
select t_ok(:'did'::boolean and (select count(*) from audit_log where action = 'transportation.campus_point.set' and actor = :'ROU' and detail like '%Bus loop gate%' and detail like '%29.61%') = 1
            and (select c ->> 'set_by' = 'Rui Ortega' and c ->> 'set_at' is not null from jsonb_array_elements(:'hz'::jsonb -> 'campuses') c where c ->> 'id' = :'RBE'),
            'Each move of a campus landmark is in the audit log with the point, and the Map screen shows who set it and when');
set role authenticated;
select t_allowed(tr_set_campus_point(:'RBE', null, null, null)) as did \gset
reset role;
select t_ok(:'did'::boolean and (select count(*) from audit_log where action = 'transportation.campus_point.set' and actor = :'ROU' and detail like '%Riverbend%taken off%') = 2,
            'Taking a landmark off is in the audit log too: both times Riverbend''s was taken off in this test');
select t_ok(not exists (select 1 from events where payload::text ~ '29\.6|hazard|Mill Lane'), 'Nothing about an area or a distance goes out in an event');

-- ------------------------------------------------------------------ a second district
\set B 'b0000000-0000-0000-0000-00000000007d'
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second-distance');
select set_config('k12.org', :'B', false);
set role k12_app;
select t_ok((select count(*) from tr_hazard_policies) = 0 and (select count(*) from tr_hazard_areas) = 0, 'Another district sees none of these policies or areas');
with u as (update tr_hazard_areas set name = 'Theirs now' where id = :'area' returning 1) select count(*) as touched from u \gset
select t_ok(:touched = 0, 'and cannot change one by id');
reset role;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select name = 'Mill Lane crossing' from tr_hazard_areas where id = :'area'), 'The area is as the first district left it');
