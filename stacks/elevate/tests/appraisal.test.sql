-- Elevate Stack, phases 2 and 3 (0186, 0187): who appraises whom, visits, evidence, feedback, goals, ratings, the
-- employee's side, the close, and district trends. Coaching stays apart from appraisal; a rating rests on evidence
-- the employee can see; an appraisal keeps its framework version; nothing is scored by a machine or totalled.
-- Run: core/tests/run.sh stacks/elevate/tests/appraisal.test.sql
-- fixture: none
-- Dates are the district's (_elv_today, America/Chicago), so the test's own dates are too, whatever the runner's clock zone.
set timezone = 'America/Chicago';
\set DIR '00000000-0000-0000-0000-0000000000a1'
\set SPC '00000000-0000-0000-0000-0000000000a2'
\set PRN '00000000-0000-0000-0000-0000000000b1'
\set TCH '00000000-0000-0000-0000-0000000000b2'
\set TC2 '00000000-0000-0000-0000-0000000000b3'
\set AP  '00000000-0000-0000-0000-0000000000b4'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'TCH'), (:'TC2'), (:'AP');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dee Marsh', 'Director of Educator Effectiveness', 3, 'dee@district.example'), (:'SPC', :'SPC', 'Sy Boone', 'Appraisal Specialist', 2, 'sy@district.example'),
  (:'PRN', :'PRN', 'Paz Ruiz', 'Principal', 3, 'paz@district.example'), (:'TCH', :'TCH', 'Tia Cole', 'Teacher, grade 4', 1, 'tia@district.example'),
  (:'TC2', :'TC2', 'Ted Shaw', 'Teacher, grade 5', 1, 'ted@district.example'), (:'AP', :'AP', 'Ana Pike', 'Assistant Principal', 2, 'ana@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('educator_effectiveness', 'Educator Effectiveness', 'department', 'supt', :'DIR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'educator_effectiveness', 'Director'), (:'SPC', 'educator_effectiveness', 'Specialist'),
  (:'PRN', 'campus_t', 'Director'), (:'AP', 'campus_t', 'Manager'), (:'TCH', 'campus_t', 'Clerk'), (:'TC2', 'campus_t', 'Clerk');
update authority_rules set department = 'educator_effectiveness' where action like 'elevate.%' and role_min is not null;

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;
set role authenticated;

-- ===== set up: an approved framework, a cycle =====
select pg_temp.as_user(:'SPC');
select elevate_framework_adopt('ttess') ->> 'id' as fw \gset
select elevate_framework_adopt('ttess2-pilot') ->> 'id' as fw2 \gset
select t_ok(t_allowed(elevate_framework_save(:'fw', '{"effective_from":"2016-08-01","policy_reference":"DNA(LOCAL)","board_action":"MIN-2016-06-14 item 9"}'))
        and t_allowed(elevate_framework_save(:'fw2', jsonb_build_object('effective_from', current_date + 300, 'policy_reference', 'DNA(LOCAL)', 'board_action', 'MIN item 4', 'pilot_participant', 'TEA letter (synthetic)'))), 'Two frameworks are drafted');
select elevate_cycle_save(null, jsonb_build_object('name', 'This year', 'starts', current_date - 120, 'ends', current_date + 200)) ->> 'id' as cy \gset
select t_ok(elevate_assign(:'cy', :'TCH', :'PRN', :'fw') ->> 'reason' like '%only under an approved framework%', 'Nothing is assigned under a draft');
select pg_temp.as_user(:'DIR');
select t_ok(t_allowed(elevate_framework_approve(:'fw')) and t_allowed(elevate_framework_approve(:'fw2')), 'The Director approves both');

-- ===== who appraises whom =====
select pg_temp.as_user(:'SPC');
select t_ok(elevate_assign(:'cy', :'TCH', :'TCH', :'fw') ->> 'reason' like '%appraises themselves%', 'No one appraises themselves');
select t_ok(elevate_assign(:'cy', :'TCH', :'PRN', :'fw') ->> 'reason' like '%no current authorization on file%', 'An appraiser needs a current authorization on file, where the district''s setting asks for one');
select t_ok(not t_allowed(elevate_appraiser_save(jsonb_build_object('person', :'PRN', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate', 'certified_on', current_date + 5)))
        and t_allowed(elevate_appraiser_save(jsonb_build_object('person', :'PRN', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate (synthetic)', 'certified_on', current_date - 400)))
        and t_allowed(elevate_appraiser_save(jsonb_build_object('person', :'AP', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate (synthetic)', 'certified_on', current_date - 900, 'expires_on', current_date - 10))),
            'The office records what is on file: one current, one expired');
select t_ok(elevate_assign(:'cy', :'TC2', :'AP', :'fw') ->> 'reason' like '%no current authorization%', 'An expired authorization does not count');
select t_ok(elevate_assign(:'cy', :'TCH', :'PRN', :'fw2') ->> 'reason' like '%not in effect during%never applied to a year%', 'A framework is never applied to a year it was not in effect for');
select elevate_assign(:'cy', :'TCH', :'PRN', :'fw') ->> 'id' as e1 \gset
select elevate_assign(:'cy', :'TC2', :'PRN', :'fw') ->> 'id' as e2 \gset
select t_ok(:'e1' is not null and :'e2' is not null and not t_allowed(elevate_assign(:'cy', :'TCH', :'PRN', :'fw')), 'Paz appraises Tia and Ted; the same appraisal is not assigned twice');
-- Tia and Ted are new to T-TESS in this district, so each has an orientation first (19 TAC 150.1006; counted in 0191)
select t_ok(t_allowed(elevate_orientation_record(:'TCH', 'T-TESS', current_date - 20)) and t_allowed(elevate_orientation_record(:'TC2', 'T-TESS', current_date - 20)), 'The office records Tia''s and Ted''s T-TESS orientation');
reset role;
select t_ok((select campus = 'campus_t' and status = 'Assigned' from elv_evaluations where id = :'e1') and exists (select 1 from elv_events where evaluation = :'e1' and kind = 'Assigned' and data ->> 'version' = '2016' and data ->> 'fingerprint' ~ '^[0-9a-f]{64}$')
        and exists (select 1 from events where name = 'elevate.evaluation.assigned'), 'The appraisal records its campus and the framework version and fingerprint it started with');
do $$ begin
  begin update elv_evaluations set framework = (select id from elv_frameworks where short = 'T-TESS 2 pilot'); raise exception 'the framework was swapped';
  exception when check_violation then null; end;
end $$;
select t_ok((select framework = :'fw' from elv_evaluations where id = :'e1'), 'Not even the database owner moves an appraisal to another framework version');
set role authenticated;

-- ===== the employee's page before anything is shared =====
select pg_temp.as_user(:'TCH');
select t_ok((elevate_my() -> 'appraisals' -> 0 ->> 'appraiser') = 'Paz Ruiz' and (elevate_evaluation(:'e1') ->> 'role') = 'employee' and (elevate_evaluation(:'e1') -> 'framework' ->> 'version') = '2016'
        and not t_allowed(elevate_evaluation(:'e2')) and elevate_command_center() is null and elevate_instruction() is null, 'Tia sees her own appraisal, her appraiser and the framework version; not Ted''s, and no one else''s lists');
select elevate_goal_save(null, jsonb_build_object('evaluation', :'e1', 'kind', 'Professional growth', 'statement', 'Plan checks for understanding into every math lesson.', 'measure', 'Lesson plans and visit evidence')) ->> 'id' as g1 \gset
select t_ok(:'g1' is not null and not t_allowed(elevate_goal_save(null, jsonb_build_object('evaluation', :'e1', 'kind', 'Bonus', 'statement', 'Not a kind of goal at all.')))
        and not t_allowed(elevate_goal_save(:'g1', '{"status":"Agreed"}')) and not t_allowed(elevate_goal_save(null, jsonb_build_object('evaluation', :'e2', 'kind', 'Student growth', 'statement', 'A goal on someone else''s appraisal.'))),
            'Tia writes a goal; she does not agree her own goal or write on Ted''s appraisal');

-- ===== a formal visit, its evidence and its feedback =====
select t_ok(not t_allowed(elevate_observation_save(null, jsonb_build_object('employee', :'TC2', 'purpose', 'Formative coaching', 'kind', 'Walkthrough', 'started_at', now() - interval '1 hour'))), 'A teacher does not record visits on a colleague');
select pg_temp.as_user(:'AP');
select t_ok(elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() - interval '1 hour')) ->> 'reason' like 'Only the assigned appraiser%',
            'Only the assigned appraiser records a formal appraisal visit');
select pg_temp.as_user(:'PRN');
select t_ok(t_allowed(elevate_goal_save(:'g1', '{"status":"Agreed"}')) and not t_allowed(elevate_goal_save(:'g1', '{"statement":"Reworded after agreement, quietly."}')), 'Paz agrees the goal; an agreed goal is not reworded');
select t_ok(not t_allowed(elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'kind', 'Formal observation', 'started_at', now())))
        and not t_allowed(elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Coaching conversation', 'started_at', now() - interval '1 hour')))
        and not t_allowed(elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() + interval '2 days'))),
            'A visit says what it is for, is of a kind that fits, and is not in the future');
select elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() - interval '2 hours', 'minutes', 50, 'setting', 'Grade 4 math')) ->> 'id' as o1 \gset
select elevate_evidence_add(jsonb_build_object('observation', :'o1', 'body', 'Teacher asked three students to explain how they regrouped; two used the place value chart.', 'codes', '["2.5","2.2"]'::jsonb)) ->> 'id' as v1 \gset
select t_ok(:'v1' is not null and not t_allowed(elevate_evidence_add(jsonb_build_object('observation', :'o1', 'body', 'Filed under a dimension this framework does not have.', 'codes', '["D2.C"]'::jsonb)))
        and not t_allowed(elevate_evidence_add(jsonb_build_object('observation', :'o1', 'body', 'short'))), 'Evidence is filed under the framework''s own dimensions, several at once, and says something');
select t_ok((select count(*) = 1 from jsonb_array_elements(elevate_observation(:'o1') -> 'evidence')) and (elevate_observation(:'o1') -> 'notes')::text like '%Say what was observed%'
        and (elevate_observation(:'o1') -> 'notes')::text like '%Nothing is named as working well%', 'The feedback check names what a draft is missing');
select t_ok(t_allowed(elevate_observation_save(:'o1', '{"feedback":{"observed":"Great lesson! Students regrouped with the chart.","working":"Asking students to explain their steps.","improve":"Check every table before moving on."}}')), 'A draft is saved as it is written');
select t_ok((elevate_observation(:'o1') -> 'notes')::text like '%general praise%' and (elevate_observation(:'o1') -> 'notes')::text like '%no action or support%', 'It flags general praise and an improvement with no support beside it; it blocks nothing');
select pg_temp.as_user(:'TCH');
select t_ok(not t_allowed(elevate_observation(:'o1')) and (select count(*) = 0 from jsonb_array_elements(elevate_evaluation(:'e1') -> 'visits'))
        and (select count(*) = 0 from jsonb_array_elements(elevate_evaluation(:'e1') -> 'domains') d, jsonb_array_elements(d -> 'dimensions') m, jsonb_array_elements(m -> 'evidence') x), 'A draft visit and its evidence are not shown to the employee');
select pg_temp.as_user(:'PRN');
select t_ok(elevate_rate(:'e1', '2.5', 3, 'Checks for understanding were used with part of the class.') ->> 'reason' like 'No appraisal evidence is filed%', 'A rating does not rest on a visit the employee has not been shown');
select t_ok(t_allowed(elevate_observation_share(:'o1')) and not t_allowed(elevate_observation_share(:'o1')) and elevate_observation_save(:'o1', '{"minutes":10}') ->> 'reason' like '%has been shared%', 'Paz shares the visit; a shared visit is not reworked');
reset role;
select t_ok((select status = 'In progress' from elv_evaluations where id = :'e1') and exists (select 1 from events where name = 'elevate.observation.shared' and payload ->> 'purpose' = 'Formal appraisal'), 'The appraisal moves to in progress and the sharing is announced');
do $$ begin
  begin update elv_evidence set body = 'Rewritten afterwards.'; raise exception 'evidence was edited';
  exception when check_violation then null; end;
  begin delete from elv_evidence; raise exception 'evidence was removed';
  exception when check_violation then null; end;
  begin update elv_observations set purpose = 'Formative coaching'; raise exception 'a visit changed purpose';
  exception when check_violation then null; end;
end $$;
select t_ok((select body like 'Teacher asked three%' from elv_evidence where id = :'v1'), 'Evidence is never edited or removed, and a visit never changes purpose');
set role authenticated;

-- ===== the employee reads, answers and adds =====
select pg_temp.as_user(:'TCH');
select t_ok((elevate_observation(:'o1') ->> 'role') = 'employee' and (elevate_observation(:'o1') -> 'notes') = '[]'::jsonb and t_allowed(elevate_respond(jsonb_build_object('observation', :'o1', 'body', 'The chart was new that week. I will bring the exit tickets.')))
        and not t_allowed(elevate_respond(jsonb_build_object('evaluation', :'e2', 'body', 'On someone else''s.'))), 'Tia reads the shared visit and answers it in her own words');
select elevate_evidence_add(jsonb_build_object('evaluation', :'e1', 'source', 'Assessment data', 'body', 'Exit tickets from the week of the visit, with my notes on regrouping errors.', 'codes', '["1.2"]'::jsonb)) ->> 'id' as v2 \gset
reset role;
select t_ok((select source = 'Teacher-provided evidence' and author = :'TCH' from elv_evidence where id = :'v2'), 'What the employee adds is marked as teacher-provided, whatever was asked');
set role authenticated;
select pg_temp.as_user(:'PRN');
select t_ok(elevate_evidence_add(jsonb_build_object('evaluation', :'e1', 'source', 'Direct observation', 'body', 'Something seen in a classroom with no visit recorded.')) ->> 'reason' like '%recorded on a visit%', 'What an appraiser saw in a classroom is recorded on a visit');
select elevate_evidence_add(jsonb_build_object('observation', :'o1', 'supersedes', :'v1', 'body', 'Teacher asked three students to explain how they regrouped; all three used the place value chart.')) ->> 'id' as v3 \gset
reset role;
select t_ok((select superseded from elv_evidence where id = :'v1') and (select supersedes = :'v1' and not superseded from elv_evidence where id = :'v3') and (select count(*) = 2 from elv_evidence_tags where evidence = :'v3'),
            'A correction is a new entry that keeps the old one and its filing');
set role authenticated;

-- ===== coaching stays apart from appraisal =====
select pg_temp.as_user(:'PRN');
select elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formative coaching', 'kind', 'Walkthrough', 'started_at', now() - interval '30 minutes',
    'feedback', '{"observed":"Students sorted fraction cards in pairs and argued about one-half and two-fourths."}'::jsonb)) ->> 'id' as o2 \gset
select t_ok(t_allowed(elevate_evidence_add(jsonb_build_object('observation', :'o2', 'body', 'Pairs sorted fraction cards and argued about equivalence without prompting.', 'codes', '["3.3"]'::jsonb))) and t_allowed(elevate_observation_share(:'o2')), 'A walkthrough is recorded and shared as coaching');
select t_ok(elevate_rate(:'e1', '3.3', 4, 'Students argued about mathematics with each other.') ->> 'reason' like 'No appraisal evidence is filed%', 'Coaching evidence does not carry a rating');
select t_ok(elevate_observation_use(:'o2', 'The teacher asked that it count.') ->> 'reason' like '%keeps coaching visits out of appraisal%', 'Under the district''s default setting a coaching visit is never appraisal evidence');
reset role;
update settings set value = '"appraiser_marks_each"' where key = 'elevate_formative_in_appraisal';
set role authenticated;
select pg_temp.as_user(:'AP');
select t_ok(not t_allowed(elevate_observation_use(:'o2', 'Someone who is not the appraiser.')), 'Where the setting allows it, only the assigned appraiser marks a visit');
select pg_temp.as_user(:'PRN');
select t_ok(not t_allowed(elevate_observation_use(:'o2', 'short')) and t_allowed(elevate_observation_use(:'o2', 'Tia asked that this walkthrough count toward 3.3.')) and t_allowed(elevate_rate(:'e1', '3.3', 4, 'Students argued about mathematics with each other.')),
            'With a reason the employee sees, that one visit becomes appraisal evidence and can carry a rating');
select pg_temp.as_user(:'TCH');
select t_ok(exists (select 1 from jsonb_array_elements(elevate_evaluation(:'e1') -> 'visits') v where (v ->> 'in_appraisal')::boolean and v ->> 'in_appraisal_reason' like 'Tia asked%')
        and exists (select 1 from jsonb_array_elements(elevate_evaluation(:'e1') -> 'history') h where h ->> 'kind' like 'Coaching visit marked%'), 'Tia sees which visit was marked and why');

-- ===== priorities are context, not criteria =====
select pg_temp.as_user(:'SPC');
select elevate_priority_save(null, '{"name":"Every student explains their thinking","kind":"Instructional priority"}') ->> 'id' as p1 \gset
select t_ok(t_allowed(elevate_priority_link(:'p1', :'fw', '2.5')) and not t_allowed(elevate_priority_link(:'p1', :'fw', '9.9')), 'A priority is put beside a real dimension');
select pg_temp.as_user(:'PRN');
select t_ok((select m -> 'priorities' ->> 0 = 'Every student explains their thinking' from jsonb_array_elements(elevate_evaluation(:'e1') -> 'domains') d, jsonb_array_elements(d -> 'dimensions') m where m ->> 'code' = '2.5')
        and elevate_rate(:'e1', 'Every student explains their thinking', 3, 'Rating the priority itself, as if it were a criterion.') ->> 'reason' like '%Only the approved framework''s own criteria are rated%',
            'The appraiser sees the priority beside the dimension, and it cannot be rated');

-- ===== ratings, the summative, the acknowledgment, the close =====
select t_ok(not t_allowed(elevate_rate(:'e1', '2.5', 9, 'A level this framework does not have, with a reason.')) and not t_allowed(elevate_rate(:'e1', '2.5', 3, 'too short'))
        and not t_allowed(elevate_rate(:'e1', '2.5', null, 'This dimension does not apply to this teacher.', true)) and t_allowed(elevate_rate(:'e1', '2.5', 3, 'Checks for understanding reached three students; the plan is to reach every table.')),
            'A rating is a level of this framework with a written reason; a dimension is set aside only where the framework makes it optional');
select t_ok(elevate_summative_share(:'e1') ->> 'reason' like 'Not every dimension is rated yet:%', 'The summative is not shared until every dimension is rated');
select t_ok(t_allowed(elevate_conference_save(null, jsonb_build_object('evaluation', :'e1', 'kind', 'End of year', 'held_at', now() - interval '10 minutes', 'notes', 'Reviewed evidence across the year.'))), 'A conference is recorded');
select elevate_evidence_add(jsonb_build_object('evaluation', :'e1', 'source', 'Conference', 'body', 'End of year conference: reviewed lesson plans, data binder, parent log and PD record together.',
  'codes', (select jsonb_agg(code) from unnest(array['1.1','1.2','1.3','1.4','2.1','2.2','2.3','2.4','2.5','3.1','3.2','3.3','4.1','4.2','4.3','4.4']) code))) ->> 'id' as v4 \gset
select count(*) as rated from (select elevate_rate(:'e1', c, 3, 'Seen in the evidence reviewed at the end of year conference.') from unnest(array['1.1','1.2','1.3','1.4','2.1','2.2','2.3','2.4','3.1','3.2','4.1','4.2','4.3','4.4']) c) x \gset
reset role;
select t_ok((select count(*) = 16 from elv_ratings where evaluation = :'e1') and (select count(*) = 16 from elv_evidence_tags where evidence = :'v4') and (select count(*) = 1 from elv_evidence where id = :'v4'), 'One piece of evidence sits under sixteen dimensions without being copied');
select t_ok(not exists (select 1 from information_schema.columns where table_name like 'elv_%' and column_name ~ '(score|total|overall|average|composite)'), 'No table holds a score, a total or an overall rating');
set role authenticated;
select pg_temp.as_user(:'TCH');
select t_ok((select count(*) = 0 from jsonb_array_elements(elevate_evaluation(:'e1') -> 'domains') d, jsonb_array_elements(d -> 'dimensions') m where m -> 'rating' <> 'null'::jsonb) and not t_allowed(elevate_acknowledge(:'e1')),
            'Before the summative is shared the employee sees no rating and has nothing to acknowledge');
select pg_temp.as_user(:'SPC');
select elevate_measure_save(null, jsonb_build_object('name', 'Grade-level unit assessments (synthetic)', 'kind', 'District assessment', 'method', 'Pre-test and post-test on each unit; growth is the change between them.',
  'expected', 'A gain of at least one band between pre-test and post-test.', 'source', 'District assessment platform export')) ->> 'id' as gm \gset
select pg_temp.as_user(:'DIR');
select elevate_measure_approve(:'gm') is not null as ok \gset
select pg_temp.as_user(:'PRN');
select t_ok(elevate_summative_share(:'e1') ->> 'reason' like 'Student performance is not rated yet%', 'A T-TESS summative includes the performance of the teacher''s students (19 TAC 150.1002(d))');
select t_ok(elevate_rate(:'e1', 'SP', 3, 'Most of the class met the unit growth target.') ->> 'reason' like 'Enter the student growth results first%', 'Student performance is rated beside results, not before them');
select elevate_growth_result(jsonb_build_object('evaluation', :'e1', 'measure', :'gm', 'students', 22, 'met', 15, 'period', 'Fall units 1 to 3')) is not null as ok \gset
select t_ok(t_allowed(elevate_rate(:'e1', 'SP', 3, 'Fifteen of twenty-two students met the unit growth target.')), 'Paz rates student performance beside the result');
select pg_temp.as_user(:'PRN');
select t_ok(t_allowed(elevate_summative_share(:'e1')) and elevate_rate(:'e1', '2.5', 4, 'Changed my mind after sharing the summative.') ->> 'reason' like '%not changed afterwards%' and not t_allowed(elevate_close(:'e1')), 'Paz shares the summative; ratings then hold; closing without an acknowledgment needs a reason');
select pg_temp.as_user(:'TCH');
select t_ok((select count(*) = 16 from jsonb_array_elements(elevate_evaluation(:'e1') -> 'domains') d, jsonb_array_elements(d -> 'dimensions') m where m -> 'rating' ->> 'rationale' is not null)
        and t_allowed(elevate_respond(jsonb_build_object('evaluation', :'e1', 'body', 'I disagree with 2.4 and have attached my small-group plans.'))) and t_allowed(elevate_acknowledge(:'e1')), 'Tia now sees every rating with its reason, answers, and acknowledges receipt');
select pg_temp.as_user(:'PRN');
select t_ok(t_allowed(elevate_close(:'e1')), 'Paz closes the appraisal');
reset role;
select t_ok((select status = 'Closed' from elv_evaluations where id = :'e1') and (select payload ? 'employee' and payload ->> 'version' = '2016' and not payload::text ~* '(rank|level|rating)' from events where name = 'elevate.evaluation.completed'),
            'The close is announced with the framework version and no rating');
do $$ begin
  begin update elv_evaluations set status = 'In progress' where status = 'Closed'; raise exception 'a closed appraisal was reopened';
  exception when check_violation then null; end;
  begin update elv_events set detail = 'rewritten'; raise exception 'the history was edited';
  exception when check_violation then null; end;
end $$;
select t_ok((select status = 'Closed' from elv_evaluations where id = :'e1'), 'A closed appraisal and its history do not change');
set role authenticated;
select pg_temp.as_user(:'TCH');
select t_ok(not t_allowed(elevate_evidence_add(jsonb_build_object('evaluation', :'e1', 'body', 'Something added after the close.'))) and (elevate_my() -> 'appraisals' -> 0 ->> 'status') = 'Closed', 'Nothing is added to a closed appraisal, and it stays in the employee''s history');

-- ===== the appraiser's list and district trends =====
select pg_temp.as_user(:'PRN');
select t_ok((elevate_command_center() -> 'counts' ->> 'people')::int = 1 and (elevate_command_center() -> 'people' -> 0 ->> 'employee') = 'Ted Shaw' and (elevate_command_center() -> 'people' -> 0 ->> 'next') like 'No goals yet%'
        and (select count(*) = 3 from jsonb_array_elements(elevate_observations() -> 'may_visit')), 'Paz''s list shows who is left and what comes next, and she may visit the three people at the campus she leads');
select t_ok((elevate_instruction() ->> 'office')::boolean is false and (select count(*) = 1 from jsonb_array_elements(elevate_instruction() -> 'campuses')), 'A principal sees trends for the campus they lead');
select pg_temp.as_user(:'DIR');
select t_ok((elevate_instruction() -> 'counts' ->> 'appraisals')::int = 2 and (elevate_instruction() -> 'counts' ->> 'visits')::int = 2 and (elevate_instruction() ->> 'min_group')::int = 5
        and (select bool_and((d -> 'ratings' ->> 'hidden')::boolean) from jsonb_array_elements(elevate_instruction() -> 'dimensions') d)
        and (select (d ->> 'evidence')::int >= 1 from jsonb_array_elements(elevate_instruction() -> 'dimensions') d where d ->> 'code' = '3.3')
        and not (elevate_instruction())::text ~ '(Tia Cole|Ted Shaw)', 'The office sees counts by campus and dimension; ratings for a group under five are hidden; no one is named');
select t_ok((elevate_office() -> 'appraisals' -> 0 ->> 'employee') is not null and not t_allowed(elevate_cycle_save(:'cy', '{"status":"Closed"}')), 'The office lists every appraisal, and a cycle with open appraisals is not closed');
select t_ok(elevate_assign(null, null, :'AP', null, :'e2', 'Paz is on leave.') ->> 'reason' like '%no current authorization%' and not t_allowed(elevate_assign(null, null, :'TC2', null, :'e2', 'Self.')), 'A new appraiser meets the same tests');
