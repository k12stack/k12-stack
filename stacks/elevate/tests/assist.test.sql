-- Elevate Stack, phase 11 (0197): drafting help for the observer, by keyword rules or, when the district allows it and
-- ai_check approves, by a named model. Suggestions only: the observer accepts or declines each.
-- Run: core/tests/run.sh stacks/elevate/tests/assist.test.sql
-- fixture: none
-- Dates are the district's (_elv_today, America/Chicago), so the test's own dates are too, whatever the runner's clock zone.
set timezone = 'America/Chicago';
\set DIR '00000000-0000-0000-0000-0000000000a1'
\set SPC '00000000-0000-0000-0000-0000000000a2'
\set PRN '00000000-0000-0000-0000-0000000000b1'
\set TCH '00000000-0000-0000-0000-0000000000b2'
\set TC2 '00000000-0000-0000-0000-0000000000b3'
\set OUT '00000000-0000-0000-0000-0000000000b6'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'TCH'), (:'TC2'), (:'OUT');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dee Marsh', 'Director of Educator Effectiveness', 3, 'dee@district.example'), (:'SPC', :'SPC', 'Sy Boone', 'Appraisal Specialist', 2, 'sy@district.example'),
  (:'PRN', :'PRN', 'Paz Ruiz', 'Principal', 3, 'paz@district.example'), (:'TCH', :'TCH', 'Tia Cole', 'Teacher, grade 4', 1, 'tia@district.example'),
  (:'TC2', :'TC2', 'Ted Shaw', 'Teacher, grade 5', 1, 'ted@district.example'), (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('educator_effectiveness', 'Educator Effectiveness', 'department', 'supt', :'DIR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'educator_effectiveness', 'Director'), (:'SPC', 'educator_effectiveness', 'Specialist'),
  (:'PRN', 'campus_t', 'Director'), (:'TCH', 'campus_t', 'Clerk'), (:'TC2', 'campus_t', 'Clerk');
update authority_rules set department = 'educator_effectiveness' where action like 'elevate.%' and role_min is not null;

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;

-- ===== set up: one T-TESS appraisal taken to a shared summative =====
set role authenticated;
select pg_temp.as_user(:'SPC');
select elevate_framework_adopt('ttess') ->> 'id' as fw \gset
select elevate_framework_save(:'fw', '{"effective_from":"2016-08-01","policy_reference":"DNA(LOCAL)","board_action":"MIN-2016-06-14 item 9"}') is not null as ok \gset
select elevate_cycle_save(null, jsonb_build_object('name', 'This year', 'starts', current_date - 120, 'ends', current_date + 200)) ->> 'id' as cy \gset
select elevate_appraiser_save(jsonb_build_object('person', :'PRN', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate (synthetic)', 'certified_on', current_date - 400)) is not null as ok \gset
select elevate_measure_save(null, jsonb_build_object('name', 'Grade-level unit assessments (synthetic)', 'kind', 'District assessment', 'method', 'Pre-test and post-test on each unit; growth is the change between them.',
  'expected', 'A gain of at least one band between pre-test and post-test.', 'source', 'District assessment platform export')) ->> 'id' as gm \gset
select pg_temp.as_user(:'DIR');
select elevate_framework_approve(:'fw') is not null as ok \gset
select elevate_measure_approve(:'gm') is not null as ok \gset
select pg_temp.as_user(:'SPC');
select elevate_assign(:'cy', :'TCH', :'PRN', :'fw') ->> 'id' as e1 \gset
select elevate_orientation_record(:'TCH', 'T-TESS', current_date - 30) is not null as ok \gset
select pg_temp.as_user(:'PRN');
select elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() - interval '3 hours', 'minutes', 50)) ->> 'id' as o1 \gset
select elevate_evidence_add(jsonb_build_object('observation', :'o1', 'body', 'Students explained their strategies to a partner before sharing with the class.',
  'codes', '["1.1","1.2","1.3","1.4","2.1","2.2","2.3","2.4","2.5","3.1","3.2","3.3","4.1","4.2","4.3","4.4"]'::jsonb)) is not null as ok \gset
select elevate_observation_save(:'o1', jsonb_build_object('feedback', jsonb_build_object('observed',
  'Students planned a fair test in pairs and named the variable they would change. The teacher asked each pair to justify its prediction before starting.'))) is not null as ok \gset
select elevate_evidence_add(jsonb_build_object('observation', :'o1', 'body', 'Pairs recorded results in a shared table and compared them aloud.')) ->> 'id' as v2 \gset

-- ===== rules, with no model =====
select t_ok(elevate_suggestions(:'o1') ->> 'ai' = 'never' and jsonb_array_length(elevate_suggestions(:'o1') -> 'pending') = 0, 'Nothing is suggested until the observer asks');
select t_ok(t_allowed(elevate_suggest(:'o1', 'Organize notes')) and t_allowed(elevate_suggest(:'o1', 'Feedback draft')), 'Paz asks the rules to organize her notes and gather a first draft');
select t_ok((select bool_and(g ->> 'made_by' = 'rules') and count(*) = 2 from jsonb_array_elements(elevate_suggestions(:'o1') -> 'pending') g)
        and (select jsonb_array_length(g -> 'content' -> 'pieces') = 2 from jsonb_array_elements(elevate_suggestions(:'o1') -> 'pending') g where g ->> 'kind' = 'Organize notes'),
            'Each suggestion says rules made it; the notes are split into two pieces of evidence');
reset role;
select t_ok(_elv_match((select framework from elv_observations where id = :'o1'), 'Students worked together, communicating their thinking to a partner.') is not null
        and not exists (select 1 from elv_evidence_tags t join elv_evidence v on v.id = t.evidence where v.id = :'v2'), 'Nothing is filed before the observer accepts');
set role authenticated;
select (select g ->> 'id' from jsonb_array_elements(elevate_suggestions(:'o1') -> 'pending') g where g ->> 'kind' = 'Feedback draft') as fd \gset
select t_ok(t_allowed(elevate_suggestion_decide(:'fd', true)), 'Paz accepts the draft');
reset role;
select t_ok((select observed like 'Students planned a fair test%' from elv_feedback where observation = :'o1'), 'Accepting never overwrites what the observer wrote');
set role authenticated;
select (select g ->> 'id' from jsonb_array_elements(elevate_suggestions(:'o1') -> 'pending') g where g ->> 'kind' = 'Organize notes') as org \gset
select t_ok(t_allowed(elevate_suggestion_decide(:'org', false)) and not t_allowed(elevate_suggestion_decide(:'org', true)), 'She declines the organized notes; a decision stands');

-- ===== a model, only as policy allows =====
select t_ok((elevate_assist_input(:'o1', 'Dimensions', null, null) ->> 'use') = 'rules' and (elevate_assist_input(:'o1', 'Dimensions', 'Anthropic', 'm1') ->> 'why') like '%setting keeps visit notes from any model%',
            'With no model, or with the district''s setting at never, rules stand in');
reset role;
update settings set value = '"policy"' where key = 'elevate_ai_visits';
set role authenticated;
select t_ok((elevate_assist_input(:'o1', 'Dimensions', 'Anthropic', 'm1') ->> 'why') like 'District AI policy does not allow it%', 'With the setting at policy, Core''s ai_check still decides, and says why not');
reset role;
select t_ok(exists (select 1 from ai_use_log where use_case = 'drafting' and outcome = 'Denied' and 'personnel_records' = any(data_categories)), 'The refusal is in the AI use log, with the data categories asked about');
set role authenticated;
select t_ok((elevate_assist_save(:'o1', 'Dimensions', jsonb_build_array(jsonb_build_object('evidence', :'v2', 'codes', jsonb_build_array('2.4', '9.9'), 'reason', 'Students compared results.'),
                                                                          jsonb_build_object('evidence', gen_random_uuid(), 'codes', jsonb_build_array('2.4'))), 'District', 'local-1') ->> 'kept') = '1',
            'What a model suggests is checked: only real evidence of this visit and real dimensions are kept');
select (select g ->> 'id' from jsonb_array_elements(elevate_suggestions(:'o1') -> 'pending') g where g ->> 'made_by' = 'model') as md \gset
select t_ok((select g ->> 'model' = 'local-1' from jsonb_array_elements(elevate_suggestions(:'o1') -> 'pending') g where g ->> 'id' = :'md') and t_allowed(elevate_suggestion_decide(:'md', true)),
            'The suggestion names the model; Paz accepts it');
reset role;
select t_ok((select array_agg(code) = array['2.4'] from elv_evidence_tags where evidence = :'v2'), 'Accepting files the evidence under the dimension, and only that one');
set role authenticated;
select pg_temp.as_user(:'TCH');
select t_ok(not t_allowed(elevate_suggestions(:'o1')) and not t_allowed(elevate_suggest(:'o1', 'Dimensions')), 'The teacher sees no drafting help on a visit of hers');
select pg_temp.as_user(:'PRN');
select t_ok((elevate_assist_save(:'o1', 'Organize notes', '[{"body":"Pairs named the variable they would change.","codes":["2.4","nope"]},{"body":"short"}]', 'District', 'local-1') ->> 'kept') = '1'
        and (elevate_assist_save(:'o1', 'Feedback draft', '{"working":"Pairs justified predictions before testing.","grade":"Distinguished"}', 'District', 'local-1') ->> 'kept') = '1',
            'Organized notes and a feedback draft from a model keep only the fields and dimensions that exist');
select t_ok((select bool_and(not (g -> 'content') ? 'grade') from jsonb_array_elements(elevate_suggestions(:'o1') -> 'pending') g), 'A model cannot slip a rating into a draft');
