-- fixture: none
-- Transportation Stack, phase 9 (0246): special transportation and incidents.
-- What a student's plan requires of the ride (a wheelchair spot, a car seat or vest, an aide, door-to-door) is a
-- restricted record: entered from the plan Student Records shows, never in a list, an event, a notification or a routing
-- job, opened by Transportation office staff with a reason written down, and by the driver or aide of the rider's run
-- that day. Incidents on a bus keep what happened encrypted and name students by id; a behavior incident goes to the
-- campus to file in Student Records. A collision keeps what Education Code 34.015 asks for the yearly report, with no
-- names. The evacuation drill log is the district's own record: no rule for it was read.
-- Run: core/tests/run.sh stacks/transportation/tests/special.test.sql
\i stacks/student/tests/sis_fixture.sql
\set DIRT '00000000-0000-0000-0000-0000000000e1'
\set ROU  '00000000-0000-0000-0000-0000000000e2'
\set DRV  '00000000-0000-0000-0000-0000000000e3'
\set AID  '00000000-0000-0000-0000-0000000000e4'
insert into auth.users (id) values (:'DIRT'), (:'ROU'), (:'DRV'), (:'AID');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'DIRT', :'DIRT', 'Dana Rhodes', 'Director of Transportation', 3), (:'ROU', :'ROU', 'Rui Ortega', 'Routing Specialist', 2),
  (:'DRV', :'DRV', 'Dev Barton', 'Bus Driver', 1), (:'AID', :'AID', 'Ali Diaz', 'Bus Aide', 1);
insert into org_units (id, name, kind, reports_to, head_person) values ('transportation', 'Transportation', 'department', 'coo', :'DIRT');
insert into department_stacks values ('transportation', 'transportation');
insert into role_assignments (person_id, department_id, role) values (:'DIRT', 'transportation', 'Director'), (:'ROU', 'transportation', 'Specialist'),
  (:'DRV', 'transportation', 'Clerk'), (:'AID', 'transportation', 'Clerk');
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null;
insert into sis_share_settings (key, enabled) values ('transportation.riders', true);
\set as 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'
insert into school_days (year, day) select :'YEAR', _tr_today() where not exists (select 1 from school_days where day = _tr_today());
select _tr_today() as today \gset
insert into discipline_codes (kind, code, label) values ('behavior', 'B1', 'Classroom disruption');
-- Ava has a special education plan in force; Cal has none.
insert into program_cases (student, program, status) values (:'AVA', 'special_education', 'Active');

select t_ok(not exists (select 1 from unnest(array['tr_rider_needs', 'tr_run_aides', 'tr_incidents', 'tr_incident_students', 'tr_incident_referrals',
                                                   'tr_collisions', 'tr_collision_injuries', 'tr_drills']) t where has_table_privilege('authenticated', t, 'select')),
            'A screen never reads a special transportation or incident table: everything comes through a server function');
select t_ok(exists (select 1 from core_providers where kind = 'todo' and key = 'transportation.incidents'),
            'The campus sees a bus incident to file on its list');

-- ------------------------------------------------------------------ two routes, a rider on each
set role authenticated;
\set WHO :DIRT
:as
select tr_save_driver(null, :'DRV') ->> 'id' as drv \gset
\set WHO :ROU
:as
select tr_save_vehicle(null, jsonb_build_object('number', '14', 'kind', 'School bus', 'capacity', 40)) ->> 'id' as bus14 \gset
select tr_save_vehicle(null, jsonb_build_object('number', '15', 'kind', 'School bus', 'capacity', 40, 'wheelchair_positions', 2, 'three_point_belts', true)) ->> 'id' as bus15 \gset
select tr_save_tier(null, 'Tier 1', '07:30', '14:50', array[:'RBE']::uuid[]) ->> 'id' as tier \gset
select tr_save_stop(null, 'Elm and 3rd', null, 29.610000, -95.610000) ->> 'id' as s1 \gset
select tr_save_stop(null, 'Mill Lane', null, 29.630000, -95.630000) ->> 'id' as s3 \gset
select tr_save_route(null, 'Route 14', :'bus14', :'drv') ->> 'id' as r14 \gset
select tr_save_route(null, 'Route 15', :'bus15', null) ->> 'id' as r15 \gset
select tr_save_run(null, :'r14', 'Riverbend morning A', 'To school', :'tier', :'RBE') ->> 'id' as run_a \gset
select tr_save_run(null, :'r15', 'Riverbend morning B', 'To school', :'tier', :'RBE') ->> 'id' as run_b \gset
select t_allowed(tr_set_run_stops(:'run_a', jsonb_build_array(jsonb_build_object('stop', :'s1', 'at', '07:05')))) as st1 \gset
select t_allowed(tr_set_run_stops(:'run_b', jsonb_build_array(jsonb_build_object('stop', :'s3', 'at', '07:00')))) as st2 \gset
select (tr_sync_riders() ->> 'added')::int as n1 \gset
reset role;
select id as r_ava from tr_riders where student = :'AVA' \gset
select id as r_cal from tr_riders where student = :'CAL' \gset
set role authenticated;
:as
select t_allowed(tr_assign_rider(:'r_ava', :'run_a', :'s1')) as a1 \gset
select t_allowed(tr_assign_rider(:'r_cal', :'run_b', :'s3')) as a2 \gset
reset role;
update tr_assignments set starts_on = :'today'::date - 1 where rider in (:'r_ava', :'r_cal');
set role authenticated;
:as
select t_ok(:'st1'::boolean and :'st2'::boolean and :'a1'::boolean and :'a2'::boolean, 'Set up: Ava rides run A on bus 14 with Dev, Cal rides run B on bus 15');

-- ------------------------------------------------------------------ what a plan requires of the ride
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_record_need(:'r_ava', jsonb_build_object('plan', 'Special education', 'wheelchair', true, 'plan_date', :'today'::date - 20))),
            'A driver does not enter what a plan requires');
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_record_need(:'r_cal', jsonb_build_object('plan', 'Special education', 'wheelchair', true, 'plan_date', :'today'::date - 20))),
            'Nothing is entered for a student Student Records shows no plan for');
select t_ok(not t_allowed(tr_record_need(:'r_ava', jsonb_build_object('plan', 'Section 504', 'wheelchair', true, 'plan_date', :'today'::date - 20))),
            'The plan named is the one Student Records shows: Ava has a special education plan, not a Section 504 plan');
select t_ok(not t_allowed(tr_record_need(:'r_ava', jsonb_build_object('plan', 'Special education', 'plan_date', :'today'::date - 20))),
            'A record says what the plan requires of the ride');
select t_ok(not t_allowed(tr_record_need(:'r_ava', jsonb_build_object('plan', 'Special education', 'wheelchair', true, 'plan_date', :'today'::date + 3))),
            'The plan was read on or before today');
select t_ok(not t_allowed(tr_record_need(:'r_ava', jsonb_build_object('plan', 'Special education', 'restraint', 'Rope', 'plan_date', :'today'::date - 20))),
            'A restraint is a car seat, a safety vest or another the plan names');
select tr_record_need(:'r_ava', jsonb_build_object('plan', 'Special education', 'wheelchair', true, 'restraint', 'Safety vest', 'aide', true,
       'door_to_door', true, 'plan_date', :'today'::date - 20, 'note', 'Uses the blue vest from the front office. Her mother meets the bus.')) as need1 \gset
select t_ok(t_allowed(:'need1'::jsonb), 'The routing specialist enters what Ava''s plan requires: a wheelchair spot, a safety vest, an aide and door-to-door');
reset role;
select t_ok((select count(*) = 1 and bool_and(position('blue vest' in encode(note_enc, 'escape')) = 0) and bool_and(recorded_by = :'ROU') from tr_rider_needs),
            'The note is encrypted with the student records key, and who entered it is kept');
set role authenticated;
select t_ok(tr_riders()::text not like '%Safety vest%' and tr_riders()::text not like '%door%' and tr_overview()::text not like '%Safety vest%',
            'The Riders list and the overview never show what a plan requires');
reset role;
select t_ok(not exists (select 1 from events where payload::text like '%' || (:'need1'::jsonb ->> 'id') || '%' or payload::text like '%Safety vest%'),
            'No event carries what a plan requires');
set role authenticated;
select t_ok(t_allowed(tr_record_need(:'r_ava', jsonb_build_object('plan', 'Special education', 'wheelchair', true, 'plan_date', :'today'::date - 2))),
            'Entering it again from a newer plan replaces the open record');
reset role;
select t_ok((select count(*) from tr_rider_needs where rider = :'r_ava' and ends_on is null) = 1 and (select count(*) from tr_rider_needs where rider = :'r_ava') = 2,
            'One record is open at a time; the one it replaced is kept, ended');
set role authenticated;
select tr_record_need(:'r_ava', jsonb_build_object('plan', 'Special education', 'wheelchair', true, 'restraint', 'Safety vest', 'aide', true,
       'door_to_door', true, 'plan_date', :'today'::date - 1, 'note', 'Uses the blue vest from the front office. Her mother meets the bus.')) ->> 'id' as need \gset

-- The Special transportation screen: who has a record, and what each run lacks, in counts. What a plan requires opens with a reason.
select tr_special() as sp \gset
select t_ok((:'sp'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'sp'::jsonb -> 'riders') = 1
        and (:'sp'::jsonb #> '{riders,0}') ? 'name' and not ((:'sp'::jsonb #> '{riders,0}') ? 'restraint') and :'sp'::text not like '%blue vest%',
            'The list names the rider with a record and the run, and keeps what the plan requires closed');
select t_ok(exists (select 1 from jsonb_array_elements(:'sp'::jsonb -> 'runs') r, jsonb_array_elements(r -> 'checks') c
                     where r ->> 'id' = :'run_a' and c ->> 'tone' = 'bad' and c ->> 'detail' like '%wheelchair%')
        and exists (select 1 from jsonb_array_elements(:'sp'::jsonb -> 'runs') r, jsonb_array_elements(r -> 'checks') c
                     where r ->> 'id' = :'run_a' and c ->> 'tone' = 'warn' and c ->> 'detail' like '%aide%'),
            'Run A stops: 1 rider needs a wheelchair spot and bus 14 has none. And no aide is named, though a rider needs one');
select t_ok(not t_allowed(tr_need_reveal(:'r_ava', 'look')), 'Opening it takes a reason someone could read later');
select tr_need_reveal(:'r_ava', 'Planning the wheelchair spot for run A') as rv \gset
select t_ok(t_allowed(:'rv'::jsonb) and :'rv'::jsonb ->> 'restraint' = 'Safety vest' and (:'rv'::jsonb ->> 'aide')::boolean
        and :'rv'::jsonb ->> 'note' like '%blue vest%' and :'rv'::jsonb ->> 'plan' = 'Special education',
            'With a reason, the specialist reads what the plan requires and the note');
reset role;
select t_ok(exists (select 1 from tr_reveals where rider = :'r_ava' and person = :'ROU' and what = 'Plan-required transportation' and reason like 'Planning%')
        and exists (select 1 from sensitive_access_log where student = :'AVA' and person = :'ROU' and field = 'tr_rider_needs.note'),
            'Who opened it, when and why is written down, and the note is logged against the student');
set role authenticated;
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_need_reveal(:'r_ava', 'I am her teacher and want to know')) and not t_allowed(tr_special()),
            'A teacher does not open a rider''s plan-required transportation');

-- ------------------------------------------------------------------ an aide on the run, and the driver's day
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_set_run_aide(:'run_a', :'AID')), 'A driver does not name an aide');
\set WHO :ROU
:as
select t_ok(t_allowed(tr_set_run_aide(:'run_a', :'AID')), 'The specialist names Ali as run A''s aide');
select t_ok(not exists (select 1 from jsonb_array_elements(tr_special() -> 'runs') r, jsonb_array_elements(r -> 'checks') c
                         where r ->> 'id' = :'run_a' and c ->> 'detail' like '%aide%' and c ->> 'tone' <> 'ok'),
            'Run A has its aide now');
\set WHO :DRV
:as
select tr_my_bus() as mb \gset
select t_ok(exists (select 1 from jsonb_array_elements(:'mb'::jsonb -> 'runs') r where r ->> 'id' = :'run_a' and (r ->> 'needs')::int = 1)
        and :'mb'::text not like '%Safety vest%',
            'My bus tells Dev that 1 rider on run A has needs from a plan, without saying which or what');
select tr_my_run_needs(:'run_a') as mn \gset
select t_ok(t_allowed(:'mn'::jsonb) and :'mn'::jsonb #>> '{riders,0,restraint}' = 'Safety vest' and (:'mn'::jsonb #>> '{riders,0,door_to_door}')::boolean
        and not (:'mn'::jsonb #> '{riders,0}' ? 'note'),
            'Dev opens what the riders on his run today need, and the note stays closed');
select t_ok(not t_allowed(tr_my_run_needs(:'run_b')), 'He does not open another run''s');
select tr_run_riders(:'run_a') as rr \gset
select t_ok(t_allowed(:'rr'::jsonb) and jsonb_array_length(:'rr'::jsonb -> 'riders') = 1 and :'rr'::jsonb #>> '{riders,0,student}' = :'AVA'
        and :'rr'::jsonb #>> '{riders,0,name}' is not null and :'rr'::text not like '%Safety vest%',
            'Dev lists who rides run A today, by name, to say who was involved in an incident, and nothing a plan requires');
select t_ok(not t_allowed(tr_run_riders(:'run_b')), 'He does not list another run''s riders');
reset role;
select t_ok(exists (select 1 from tr_reveals where rider = :'r_ava' and person = :'DRV' and what = 'Plan-required transportation' and reason = 'Serving on today''s run'),
            'The driver''s opening is written down too, as serving on today''s run');
select t_ok((select (detail ->> 'rows')::int from sensitive_access_log where person = :'DRV' and action = 'share' order by id desc limit 1) = 1,
            'Looking up names for run A shares and logs only the one student asked about, not the district''s roster');
set role authenticated;
\set WHO :AID
:as
select t_ok((tr_my_bus() ->> 'allowed')::boolean and jsonb_array_length(tr_my_bus() -> 'runs') = 1 and t_allowed(tr_my_run_needs(:'run_a')),
            'Ali, the aide, sees run A on My bus and opens what its riders need');
select tr_need_reveal(:'r_ava', 'Checking her note before the run') as rva \gset
select t_ok(t_allowed(:'rva'::jsonb) and :'rva'::jsonb ->> 'note' like '%blue vest%', 'The aide opens the note with a reason');
select t_ok(not (:'rva'::jsonb ? 'plan') and not (:'rva'::jsonb ? 'plan_date'),
            'Opening the note does not tell the aide which kind of plan the student has');
select t_ok(t_allowed(tr_my_run_stops(:'run_a')) and jsonb_typeof(tr_my_run_stops(:'run_a') -> 'stops') = 'array'
              and not exists (select 1 from jsonb_array_elements(tr_my_run_stops(:'run_a') -> 'stops') x where x ? 'student' or x ? 'names'),
            'CarPlay (0279): the aide gets run A''s stops in order, with rider counts and no names');

-- ------------------------------------------------------------------ incidents
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_my_run_stops(:'run_a')), 'Someone not on the run does not get its stops');
select t_ok(not t_allowed(tr_report_incident(jsonb_build_object('run', :'run_a', 'kind', 'Student behavior', 'what', 'Shouting at another rider near the back',
          'at', now() - interval '1 hour', 'students', jsonb_build_array(:'AVA')))),
            'Someone not on the run and not in Transportation does not report a bus incident');
select t_ok(not t_allowed(tr_run_riders(:'run_a')), 'Nor list who rides it');
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_report_incident(jsonb_build_object('run', :'run_a', 'kind', 'Student behavior', 'what', 'Shouting at another rider near the back',
          'at', now() - interval '1 hour', 'students', jsonb_build_array(:'CAL')))),
            'A driver names only riders on the run');
select t_ok(not t_allowed(tr_report_incident(jsonb_build_object('run', :'run_a', 'kind', 'Fight', 'what', 'Shouting at another rider near the back',
          'at', now() - interval '1 hour', 'students', jsonb_build_array(:'AVA')))),
            'An incident is a student behavior, an injury, a medical event, a collision, equipment or other');
select t_ok(not t_allowed(tr_report_incident(jsonb_build_object('run', :'run_a', 'kind', 'Student behavior', 'what', 'Bad',
          'at', now() - interval '1 hour', 'students', jsonb_build_array(:'AVA')))),
            'It says what happened, in a sentence');
select t_ok(not t_allowed(tr_report_incident(jsonb_build_object('run', :'run_a', 'kind', 'Student behavior', 'what', 'Shouting at another rider near the back',
          'at', now() + interval '1 day', 'students', jsonb_build_array(:'AVA')))),
            'It happened already');
select tr_report_incident(jsonb_build_object('run', :'run_a', 'kind', 'Student behavior', 'what', 'Shouting at another rider near the back',
       'at', now() - interval '1 hour', 'where', 'Back seats', 'students', jsonb_build_array(:'AVA'))) as inc \gset
select t_ok(t_allowed(:'inc'::jsonb), 'Dev reports a behavior incident on run A, naming Ava');
select :'inc'::jsonb ->> 'id' as inc_id \gset
reset role;
select t_ok((select position('Shouting' in encode(what_enc, 'escape')) = 0 and status = 'Referred' and vehicle = :'bus14' and campus = :'RBE' from tr_incidents where id = :'inc_id'),
            'What happened is encrypted; the incident is on bus 14, from Riverbend, and goes to the campus');
select t_ok((select count(*) = 1 and bool_and(payload #>> '{students,0,student}' = :'AVA' and payload ->> 'kind' = 'Student behavior'
                    and payload::text not like '%Ava%' and payload::text not like '%Shouting%')
               from events where name = 'transportation.incident.reported'),
            'Student Records hears transportation.incident.reported with the incident, the kind and the students by id, and nothing they said or are called');
select t_ok((select count(*) = 1 from tr_incident_referrals where incident = :'inc_id' and campus = :'RBE' and filed_at is null), 'A referral waits at Riverbend');
set role authenticated;
\set WHO :ROU
:as
select tr_incidents() as il \gset
select t_ok(jsonb_array_length(:'il'::jsonb -> 'incidents') = 1 and :'il'::text not like '%Shouting%' and :'il'::text not like '%Ava%',
            'The office list shows the incident without what happened or who');
\set WHO :PRIN
:as
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'transportation.incidents' and x ->> 'link' = '#/transportation/incidents'), 'The principal has the incident to file on the list');
select tr_incident(:'inc_id') as one \gset
select t_ok(t_allowed(:'one'::jsonb) and :'one'::jsonb ->> 'what' like 'Shouting%' and :'one'::jsonb #>> '{students,0,name}' like 'Ava%',
            'The principal opens it: what happened and who');
reset role;
select t_ok(exists (select 1 from sensitive_access_log where student = :'AVA' and person = :'PRIN' and field = 'tr_incidents.what'), 'Opening it is logged against the student');
set role authenticated;
\set WHO :PRN2
:as
select t_ok(not t_allowed(tr_incident(:'inc_id')) and not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'transportation.incidents'),
            'Oak''s principal does not see Riverbend''s incident');
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_incident(:'inc_id')), 'A teacher does not open it');
\set WHO :PRIN
:as
select t_ok(not t_allowed(tr_file_referral(:'inc_id', 'B9')), 'Filing takes a behavior from the district''s list');
select tr_file_referral(:'inc_id', 'B1') as fr \gset
select t_ok(t_allowed(:'fr'::jsonb) and not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'transportation.incidents'),
            'The principal files it in Student Records from the bus incident, and it leaves the list');
reset role;
select t_ok((select count(*) = 1 from discipline_incidents d join discipline_students s on s.incident = d.id
              where d.campus = :'RBE' and s.student = :'AVA' and d.location = 'Bus 14, Back seats' and d.id = (:'fr'::jsonb ->> 'discipline')::uuid)
        and (select filed_by = :'PRIN' and discipline is not null from tr_incident_referrals where incident = :'inc_id'),
            'Student Records has its referral, on bus 14, and the bus incident records it was filed and by whom');
set role authenticated;
select t_ok(not t_allowed(tr_file_referral(:'inc_id', 'B1')), 'It is filed once');

-- ------------------------------------------------------------------ a collision, as 34.015 asks
\set WHO :DRV
:as
select tr_report_incident(jsonb_build_object('vehicle', :'bus14', 'kind', 'Collision', 'what', 'A car backed into the bus at the Elm stop.',
       'at', now() - interval '2 hours')) as col \gset
select t_ok(t_allowed(:'col'::jsonb), 'Dev reports a collision on his bus');
select :'col'::jsonb ->> 'id' as col_id \gset
select t_ok(not t_allowed(tr_record_collision(:'col_id', jsonb_build_object('belts', 'None', 'students', 12, 'adults', 1, 'injuries', '[]'::jsonb))),
            'The collision record is completed by the office');
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_record_collision(:'col_id', jsonb_build_object('belts', 'Some', 'students', 12, 'adults', 1, 'injuries', '[]'::jsonb))),
            'Seat belts are lap and shoulder (three-point), lap only, or none');
select t_ok(not t_allowed(tr_record_collision(:'col_id', jsonb_build_object('belts', 'None', 'students', 1, 'adults', 1,
          'injuries', jsonb_build_array(jsonb_build_object('who', 'Student', 'injury', 'Bruise', 'belt', 'No'), jsonb_build_object('who', 'Student', 'injury', 'Cut', 'belt', 'No'))))),
            'No more students are injured than were involved');
select t_ok(not t_allowed(tr_record_collision(:'col_id', jsonb_build_object('belts', 'None', 'students', 12, 'adults', 1,
          'injuries', jsonb_build_array(jsonb_build_object('who', 'Student', 'injury', 'Bruise', 'belt', 'Maybe'))))),
            'For each injury, whether a belt was worn is yes, no or not known');
select t_ok(t_allowed(tr_record_collision(:'col_id', jsonb_build_object('belts', 'Lap only', 'students', 12, 'adults', 1,
          'injuries', jsonb_build_array(jsonb_build_object('who', 'Student', 'injury', 'Bruise', 'belt', 'Yes'), jsonb_build_object('who', 'Adult', 'injury', 'Sprain', 'belt', 'Not known'))))),
            'The specialist records it: lap belts, 12 students and 1 adult involved, a student bruised wearing a belt, the driver sprained');
select tr_collision_report(:'today'::date - 30, :'today') as cr \gset
select t_ok(jsonb_array_length(:'cr'::jsonb -> 'collisions') = 1 and :'cr'::jsonb #>> '{collisions,0,bus_type}' = 'School bus'
        and :'cr'::jsonb #>> '{collisions,0,belts}' = 'Lap only' and (:'cr'::jsonb #>> '{collisions,0,students}')::int = 12
        and jsonb_array_length(:'cr'::jsonb #> '{collisions,0,injuries}') = 2 and :'cr'::jsonb ->> 'state' = 'Pause and confirm'
        and :'cr'::text not like '%Dev%' and :'cr'::text not like '%backed%',
            'The collision worksheet has what the law asks, no names and nothing said, and asks a person to confirm the agency''s form before filing');
select t_ok(t_allowed(tr_close_incident(:'col_id', 'The other driver''s insurer has the report.')) and not t_allowed(tr_close_incident(:'col_id', 'Again, closed.')),
            'The office closes an incident once, saying why');

-- ------------------------------------------------------------------ evacuation drills: the district's own record
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_record_drill(:'today', :'run_a', 18, null)), 'A teacher does not record a bus drill');
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_record_drill(:'today'::date + 1, :'run_a', 18, null)), 'A drill is recorded once it has happened');
select t_ok(not t_allowed(tr_record_drill(:'today', :'run_b', 18, null)), 'A driver records drills on his own runs');
select t_ok(t_allowed(tr_record_drill(:'today', :'run_a', 18, 'Front and rear doors.')), 'Dev records an evacuation drill on run A with 18 riders');
\set WHO :ROU
:as
select tr_drills() as dr \gset
select t_ok(jsonb_array_length(:'dr'::jsonb -> 'drills') = 1 and :'dr'::jsonb ->> 'rule' like '%not read%',
            'The drill log lists it and says the rule for drills was not read, so the district decides how often');

-- ------------------------------------------------------------------ ending a record
select t_ok(not t_allowed(tr_end_need(:'r_ava', 'x')), 'Ending a record says why');
select t_ok(t_allowed(tr_end_need(:'r_ava', 'The plan no longer requires special transportation.')), 'The specialist ends Ava''s record when the plan changes');
\set WHO :DRV
:as
select t_ok(jsonb_array_length(tr_my_run_needs(:'run_a') -> 'riders') = 0, 'Run A has no rider with needs from a plan now');

-- ------------------------------------------------------------------ a later aide named between two others
\set WHO :ROU
:as
select t_ok(t_allowed(tr_set_run_aide(:'run_a', :'ROU', :'today'::date + 5)) and t_allowed(tr_set_run_aide(:'run_a', :'DIRT', :'today'::date + 2)),
            'The specialist names Rui from day 5, then Dana from day 2');
reset role;
select t_ok((select count(*) from tr_run_aides where run = :'run_a' and starts_on <= :'today'::date + 3 and (ends_on is null or ends_on >= :'today'::date + 3)) = 1
        and (select person from tr_run_aides where run = :'run_a' and starts_on <= :'today'::date + 3 and (ends_on is null or ends_on >= :'today'::date + 3)) = :'DIRT'
        and (select ends_on from tr_run_aides where run = :'run_a' and person = :'AID') = :'today'::date + 1,
            'Run A has one aide on any day: Ali until day 1, then Dana');
select t_ok(pg_get_functiondef('tr_file_referral(uuid,text)'::regprocedure) ~* 'for update'
        and pg_get_functiondef('tr_file_referral(uuid,text)'::regprocedure) ~ 'id = f\.id and filed_at is null',
            'Filing a referral locks it and files it only while it is unfiled, so two clicks at once file it once');
set role authenticated;
