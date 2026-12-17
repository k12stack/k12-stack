-- fixture: none
-- Safety and Security Stack, phase 6 (0266): campus coverage and good cause exceptions, mental health training counts,
-- the public information officer, marshal regulations and sheriff meetings, and the equipment register with its tests.
-- Run: core/tests/run.sh stacks/safety/tests/people_equipment.test.sql
\i stacks/safety/tests/safety_fixture.sql

select t_ok(not exists (select 1 from pg_proc where proname ~ '^_?ss_|safety_' and pg_get_functiondef(oid) ~* '\mcompliant\M|\mcompliance\M'),
            'No function says compliant');
select t_ok((select bool_and(not has_table_privilege('authenticated', c.oid, 'select')) from pg_class c
              where c.relkind = 'r' and c.relname in ('ss_coverage', 'ss_training_counts', 'ss_people_log', 'ss_equipment', 'ss_equipment_tests')),
            'A screen never reads a coverage, training, people, equipment or test table');
select t_ok(not exists (select 1 from information_schema.columns where table_name in ('ss_coverage', 'ss_training_counts') and column_name ~ 'person|name|officer_id'),
            'Coverage and training hold counts, never who');
select t_ok(not has_function_privilege('authenticated', 'governance_on_safety_exception(bigint)', 'execute'), 'Only the event bus runs the board handler');

set role authenticated;
\set WHO :SPC
:as
select ss_build_calendar() \gset cal_
select t_ok(not t_allowed(ss_save_coverage(:'RBE', null, '{"how": "Armed officer present"}')), 'A safety specialist does not record coverage');

-- ------------------------------------------------------------------ coverage
\set WHO :MGR
:as
select t_ok(t_allowed(ss_save_coverage(:'RBE', null, '{"how": "Armed officer present", "officer_kind": "School resource officer", "officers": "1"}')),
            'The safety manager records that Riverbend has an armed officer');
select t_ok(not t_allowed(ss_save_coverage(:'OAK', null, '{"how": "Good cause exception"}'))
            and not t_allowed(ss_save_coverage(:'OAK', null, '{"how": "Sometimes"}'))
            and not t_allowed(ss_save_coverage(:'OAK', 'next year', '{"how": "Armed officer present"}')),
            'An exception needs its alternative standard, and coverage needs a kind and a school year');
select ss_save_coverage(:'OAK', null, '{"how": "Good cause exception", "alternative_standard": "Two trained guardians and a camera feed to the district police dispatch"}') \gset ex_
select (:'ex_ss_save_coverage'::jsonb ->> 'id') as ex \gset
select t_ok(t_allowed(:'ex_ss_save_coverage') and (:'ex_ss_save_coverage'::jsonb ->> 'asked_board')::boolean, 'An exception not yet renewed this year asks the board');
reset role;
select t_ok((select status = 'Proposed' and action_type = 'approval' and title like '%renew the good cause exception%' and title not like '%guardian%'
               from agenda_items where source_kind = 'safety_exception' and source_ref = :'ex'),
            'Board and Governance proposes the renewal, without the alternative standard in its title');
set role authenticated;
select t_ok(not (ss_save_coverage(:'OAK', null, '{"how": "Good cause exception", "alternative_standard": "Two trained guardians and a camera feed"}') ->> 'asked_board')::boolean,
            'Saving it again does not ask twice');
select t_ok((select c ->> 'state' = 'Board renewal due' from jsonb_array_elements(ss_people() -> 'coverage') c where c ->> 'campus' = :'OAK')
            and (ss_today() #>> '{district_more,people,renewals_due}')::int = 1,
            'People and Today show the renewal due');
select ss_save_coverage(:'OAK', null, jsonb_build_object('how', 'Good cause exception', 'alternative_standard', 'Two trained guardians and a camera feed',
  'board_claimed_on', current_date - 1)) \gset rn_
select t_ok((:'rn_ss_save_coverage'::jsonb ->> 'counted')::boolean, 'The board''s renewal counts on the calendar');
select t_ok((select c ->> 'state' = 'Exception renewed' from jsonb_array_elements(ss_people() -> 'coverage') c where c ->> 'campus' = :'OAK'), 'and shows renewed');

-- ------------------------------------------------------------------ training
select t_ok(not t_allowed(ss_save_training_count(current_date, 100, 120)) and not t_allowed(ss_save_training_count(current_date + 1, 100, 10)),
            'A training count cannot have more trained than in scope, or a day ahead');
select t_ok((ss_save_training_count(current_date, 200, 90) ->> 'share')::int = 45, 'The count gives the share trained');
select t_ok((ss_people() #>> '{training,share}')::int = 45
            and ((ss_people() #>> '{training,target}') is null or (ss_people() #>> '{training,short_by}')::int = greatest(0, ceil(200 * (ss_people() #>> '{training,target}')::int / 100.0)::int - 90)),
            'People shows the share against the rule''s target for the year, and how many short');

-- ------------------------------------------------------------------ people log
select t_ok(not t_allowed(ss_log_people('Public information officer appointed', current_date - 100, null))
            and not t_allowed(ss_log_people('Lunch with the sheriff', current_date, null)),
            'The public information officer is named, and the kind is one of the list');
select t_ok(t_allowed(ss_log_people('Public information officer appointed', current_date - 100, :'MGR'))
            and t_allowed(ss_log_people('Sheriff meeting attended', current_date - 3, :'DIRS', 'County school safety meeting'))
            and t_allowed(ss_log_people('Marshal regulations adopted', current_date - 60)),
            'The manager records the officer, a sheriff meeting and the marshal regulations');
select t_ok((ss_people() #>> '{pio,certify_by}')::date = current_date + 265 and (ss_people() #>> '{pio,certified_on}') is null
            and jsonb_array_length(ss_people() -> 'sheriff_meetings') >= 0 and (ss_people() ->> 'marshal_regs_on')::date = current_date - 60,
            'People shows when the officer must be certified by, and the regulations'' day');

-- ------------------------------------------------------------------ equipment
\set WHO :PRIN
:as
select ss_save_equipment(null, :'RBE', '{"kind": "Silent panic alert", "location": "Room 101"}') \gset pa_
select ss_save_equipment(null, :'RBE', '{"kind": "AED", "location": "Front office", "expires_on": "2000-01-01"}') \gset aed_
select (:'pa_ss_save_equipment'::jsonb ->> 'id') as pa, (:'aed_ss_save_equipment'::jsonb ->> 'id') as aed \gset
select t_ok(t_allowed(:'pa_ss_save_equipment') and t_allowed(:'aed_ss_save_equipment'), 'A principal keeps their own campus''s equipment register');
select t_ok(not t_allowed(ss_save_equipment(null, :'OAK', '{"kind": "Radio", "location": "Office"}'))
            and not t_allowed(ss_save_equipment(null, :'RBE', '{"kind": "Other", "location": "Office"}'))
            and not t_allowed(ss_save_equipment(null, :'RBE', '{"kind": "Radio"}')),
            'not another campus''s, and an item says what it is and where');
select t_ok((select (c ->> 'panic_alerts')::int = 1 and not (c ->> 'has_breaching_tool')::boolean
               and (select i ->> 'state' from jsonb_array_elements(c -> 'items') i where i ->> 'id' = :'pa') = 'Never tested'
               and (select i ->> 'state' from jsonb_array_elements(c -> 'items') i where i ->> 'id' = :'aed') = 'Expired'
             from jsonb_array_elements(ss_equipment() -> 'campuses') c),
            'The register shows panic alerts counted, no breaching tool, one item never tested and one expired');
select t_ok(ss_equipment(:'OAK') is null, 'A principal does not see another campus''s equipment');

\set WHO :CLK
:as
select t_ok(not t_allowed(ss_test_equipment(:'pa', current_date, false, null)), 'A failed test says what did not work');
select ss_test_equipment(:'pa', current_date, false, 'No signal reached dispatch') \gset t1_
select (:'t1_ss_test_equipment'::jsonb ->> 'deficiency') as tdef \gset
select t_ok(t_allowed(:'t1_ss_test_equipment') and :'tdef' <> '', 'A safety clerk records a failed test, and it opens a deficiency');
reset role;
select t_ok((select source = 'Equipment test' and problem = 'Does not work' and door is null and item like 'Silent panic alert%' and status = 'Repair opened' from ss_deficiencies where id = :'tdef'),
            'The deficiency names the equipment, and a repair is opened in Work Order');
set role authenticated;
select t_ok((select i ->> 'state' from jsonb_array_elements(ss_equipment(:'RBE') #> '{campuses,0,items}') i where i ->> 'id' = :'pa') = 'Failed its last test',
            'It shows failed its last test');
select t_ok(t_allowed(ss_test_equipment(:'pa', current_date, true, 'Signal reached dispatch in four seconds'))
            and (select i ->> 'state' from jsonb_array_elements(ss_equipment(:'RBE') #> '{campuses,0,items}') i where i ->> 'id' = :'pa') = 'Ready',
            'A passing test shows it ready');
select t_ok(not t_allowed(ss_test_equipment(:'pa', current_date + 1, true)), 'A test is not recorded ahead');

\set WHO :SPC
:as
select t_ok((ss_today(:'RBE') #>> '{campuses,0,equipment,needs_attention}')::int = 1, 'Today counts the expired AED for Riverbend');

-- ------------------------------------------------------------------ who sees what
\set WHO :TCH
:as
select t_ok(ss_people() is null and ss_equipment() is null, 'A teacher sees no people or equipment');
\set WHO :SUPT
:as
select t_ok(ss_people() is not null and jsonb_array_length(ss_equipment() -> 'campuses') >= 2, 'The superintendent reads people and every campus''s equipment');
reset role;
select t_ok((select count(*) >= 2 from ss_access_log where person = :'SUPT' and what in ('People', 'Equipment')), 'and each read is logged');
set role authenticated;
\set WHO '00000000-0000-0000-0000-000000000009'
:as
select t_ok(ss_people() is null and ss_equipment() is null, 'A trustee sees nothing');
