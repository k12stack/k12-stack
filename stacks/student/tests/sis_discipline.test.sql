-- fixture: none
-- SIS phase 5 (0157): referrals, encrypted narratives, an administrator's decision, parent notice, removals, the restraint log.
\i stacks/student/tests/sis_fixture.sql
insert into discipline_codes (kind, code, label, removal) values ('behavior', 'B1', 'Classroom disruption', false), ('action', 'CONF', 'Parent conference', false), ('action', 'ISS', 'In-school suspension', true);

set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(not t_allowed(report_incident(:'OAK', now() - interval '1 hour', 'B1', 'Threw a chair across the room.', jsonb_build_array(jsonb_build_object('student', :'BEN')))), 'A teacher can''t file a referral at another campus');
select t_ok(not t_allowed(report_incident(:'RBE', now() - interval '1 hour', 'ZZ', 'Threw a chair across the room.', jsonb_build_array(jsonb_build_object('student', :'AVA')))), 'The behavior must be on the district''s list');
select t_ok(not t_allowed(report_incident(:'RBE', now() - interval '1 hour', 'B1', 'Threw a chair across the room.', jsonb_build_array(jsonb_build_object('student', :'BEN')))), 'Students must be at that campus');
select report_incident(:'RBE', now() - interval '1 hour', 'B1', 'Ava threw a chair across the room; Cal was hit on the arm.',
  jsonb_build_array(jsonb_build_object('student', :'AVA', 'role', 'involved'), jsonb_build_object('student', :'CAL', 'role', 'harmed')), 'Room 12') ->> 'id' as inc \gset
select t_ok(:'inc' is not null, 'A teacher files a referral');
select t_ok(not t_allowed(incident_detail(:'inc')), 'and can''t read it back in full');
select t_ok(jsonb_array_length(discipline_overview() -> 'mine') = 1 and jsonb_array_length(discipline_overview() -> 'incidents') = 0, 'The teacher sees only that their referral was filed');
reset role;
select t_ok((select position('chair' in encode(narrative_enc, 'escape')) from discipline_incidents) = 0 and (select narrative_enc is not null from discipline_incidents), 'The narrative is ciphertext in the table');
select t_ok((select count(*) from notifications where topic = 'student.discipline_referral' and person in (:'PRIN', :'AP')) = 2, 'The campus administrators are told');

-- The administrators who handle discipline read it; each opening is logged against every student in it.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok(not t_allowed(incident_detail(:'inc')), 'A counselor is not a discipline administrator by default');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRN2')::text, false);
select t_ok(not t_allowed(incident_detail(:'inc')), 'Nor is a principal at another campus');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'AP')::text, false);
select t_ok(incident_detail(:'inc') ->> 'narrative' like 'Ava threw a chair%', 'The assistant principal reads the narrative');
reset role;
select t_ok((select count(distinct student) from sensitive_access_log where action = 'decrypt' and field = 'discipline_incidents.narrative_enc' and person = :'AP') = 2, 'Opening it is logged against both students');

-- Deciding: an action from the list, for an involved student, never by the reporter; removal needs days.
set role authenticated;
select t_ok(not t_allowed(assign_discipline_action(:'inc', :'CAL', 'CONF', current_date)), 'No action for the student who was harmed');
select t_ok(not t_allowed(assign_discipline_action(:'inc', :'AVA', 'ISS', current_date, 0)), 'A removal needs a number of days');
select t_ok(t_allowed(assign_discipline_action(:'inc', :'AVA', 'ISS', current_date, 2, 'Second referral this month; parent asked for a plan.')), 'The assistant principal assigns two days');
select t_ok(not t_allowed(close_incident(:'inc')), 'It can''t be closed until the parent has been told');
select t_ok(t_allowed(record_discipline_notice((incident_detail(:'inc') #>> '{actions,0,id}')::uuid, 'Phone call with Ms. Sample')), 'Parent notice is recorded');
select t_ok(t_allowed(close_incident(:'inc')), 'and the incident is closed');
select t_ok(not t_allowed(assign_discipline_action(:'inc', :'AVA', 'CONF', current_date)), 'A closed incident takes no more actions');
reset role;
select t_ok((select count(*) from events where name = 'student.discipline.action_assigned' and payload ->> 'removal' = 'true' and not payload ? 'narrative') = 1, 'Other stacks hear that a removal was assigned, and nothing else');

-- "No one decides their own referral."
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select report_incident(:'RBE', now() - interval '2 hours', 'B1', 'Repeated refusal to leave the hallway after the bell.', jsonb_build_array(jsonb_build_object('student', :'CAL'))) ->> 'id' as inc2 \gset
select t_ok(not t_allowed(assign_discipline_action(:'inc2', :'CAL', 'CONF', current_date)), 'Whoever filed a referral can''t decide it');

-- Removal watch, the restraint log, and what a parent sees.
reset role; update settings set value = '2' where key = 'sis_discipline_removal_watch_days'; set role authenticated;
select t_ok((discipline_overview() #>> '{removals,0,student}') = 'Sample, Ava' and (discipline_overview() #>> '{removals,0,days}')::numeric = 2, 'Removal days are totalled for the year and watched');
select t_ok(not t_allowed(log_restraint(:'AVA', now(), 'restraint', 3, '', 'x')), 'A restraint entry needs who, when and what happened');
select t_ok(t_allowed(log_restraint(:'AVA', now() - interval '3 hours', 'restraint', 3, 'P. Principal, A. Assistant', 'Held by the forearms for about three minutes to stop her striking another student.')), 'The principal logs a restraint');
select t_ok((discipline_overview() #>> '{restraints,0,parent_notified_on}') is null, 'It shows parent notice still to do');
select t_ok(t_allowed(record_restraint_notice((discipline_overview() #>> '{restraints,0,id}')::uuid, 'Phone call', current_date, current_date)), 'Notice is recorded');
select t_ok(restraint_detail((discipline_overview() #>> '{restraints,0,id}')::uuid) ->> 'description' like 'Held by the forearms%', 'The description opens for the administrator');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(restraint_detail((select id from (select 1) q, lateral (select null::uuid id) z)) is null, 'and for nobody else');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'MOMU')::text, false);
select t_ok((family_discipline(:'AVA') #>> '{actions,0,action}') = 'In-school suspension' and not (family_discipline(:'AVA') #> '{actions,0}') ? 'narrative', 'The parent sees what was decided, not the narrative');
select t_ok(not t_allowed(family_discipline(:'CAL')), 'and nothing about another child');
reset role;
select t_ok((select position('forearms' in encode(description_enc, 'escape')) from restraint_log) = 0, 'The restraint description is ciphertext');
select t_ok(not exists (select 1 from sis_export_kinds where 'high' = any (classes)), 'No export kind carries highly restricted records');
select set_config('k12.sis_key', '', false);
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(report_incident(:'RBE', now() - interval '1 hour', 'B1', 'Something that must not be stored in the clear.', jsonb_build_array(jsonb_build_object('student', :'AVA'))) ->> 'reason' like 'Encryption key not set%',
  'With no key, a referral is refused rather than stored in the clear');
reset role;

-- Review findings (0160).
select set_config('k12.sis_key', 'test-key-test-key-test-key-test-key-0001', false);
select id as act from discipline_actions limit 1 \gset
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select t_ok(not t_allowed(reveal_student_field('discipline_actions', 'days', :'act', 'Parent asked how long')), 'The campus office can''t reveal a discipline field one at a time');
select t_ok(not t_allowed(reveal_student_field('discipline_actions', 'action_code', :'act', 'Parent asked')), 'nor the action');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok(not t_allowed(reveal_student_field('discipline_actions', 'days', :'act', 'Checking')), 'Even an administrator opens discipline on its own screen, not by reveal');
select t_ok(t_allowed(request_student_export('roster', 'Sign-in sheet for the assembly', 'Printed', null, array[:'AVA']::uuid[])), 'The principal asks for an export');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(sis_protection_overview() is null, 'A teacher has no Data protection screen');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select t_ok(jsonb_array_length(sis_protection_overview() -> 'exports') = 0, 'The campus office doesn''t see other people''s exports');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRN2')::text, false);
select t_ok(jsonb_array_length(sis_protection_overview() -> 'exports') = 0, 'An approver at another campus doesn''t see it either');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false);
select t_ok(jsonb_array_length(sis_protection_overview() -> 'exports') = 1, 'Student Services sees every export');
reset role;
select t_ok(not exists (select 1 from sis_fields where tbl like 'discipline%' and class <> 'high'), 'Every discipline field is highly restricted');
