-- Elevate: a district's own walkthrough form, and a walkthrough saved once however often it is sent (0833). An answer is never evidence,
-- a rating or a number for a person.
-- Run: core/tests/run.sh stacks/elevate/tests/walkthrough_forms.test.sql
-- fixture: none
set timezone = 'America/Chicago';
\set DIR '00000000-0000-0000-0000-0000000000a1'
\set SPC '00000000-0000-0000-0000-0000000000a2'
\set PRN '00000000-0000-0000-0000-0000000000b1'
\set TCH '00000000-0000-0000-0000-0000000000b2'
\set TC2 '00000000-0000-0000-0000-0000000000b3'
\set CCH '00000000-0000-0000-0000-0000000000b5'
\set OUT '00000000-0000-0000-0000-0000000000b6'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'TCH'), (:'TC2'), (:'CCH'), (:'OUT');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dee Marsh', 'Director of Educator Effectiveness', 3, 'dee@district.example'), (:'SPC', :'SPC', 'Sy Boone', 'Appraisal Specialist', 2, 'sy@district.example'),
  (:'PRN', :'PRN', 'Paz Ruiz', 'Principal', 3, 'paz@district.example'), (:'TCH', :'TCH', 'Tia Cole', 'Teacher, grade 4', 1, 'tia@district.example'),
  (:'TC2', :'TC2', 'Ted Shaw', 'Teacher, grade 5', 1, 'ted@district.example'), (:'CCH', :'CCH', 'Cora Bell', 'Instructional Coach', 2, 'cora@district.example'),
  (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('educator_effectiveness', 'Educator Effectiveness', 'department', 'supt', :'DIR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'educator_effectiveness', 'Director'), (:'SPC', 'educator_effectiveness', 'Specialist'),
  (:'PRN', 'campus_t', 'Director'), (:'TCH', 'campus_t', 'Clerk'), (:'TC2', 'campus_t', 'Clerk');
update authority_rules set department = 'educator_effectiveness' where action like 'elevate.%' and role_min is not null;

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;
set role authenticated;

-- ===== set up: T-TESS approved, a cycle, Paz appraises Tia and Ted, one shared formal visit, one agreed goal =====
select pg_temp.as_user(:'SPC');
select elevate_framework_adopt('ttess') ->> 'id' as fw \gset
select elevate_framework_save(:'fw', '{"effective_from":"2016-08-01","policy_reference":"DNA(LOCAL)","board_action":"MIN-2016-06-14 item 9"}') is not null as ok \gset
select elevate_cycle_save(null, jsonb_build_object('name', 'This year', 'starts', current_date - 120, 'ends', current_date + 200)) ->> 'id' as cy \gset
select elevate_appraiser_save(jsonb_build_object('person', :'PRN', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate (synthetic)', 'certified_on', current_date - 400)) is not null as ok \gset
select pg_temp.as_user(:'DIR');
select elevate_framework_approve(:'fw') is not null as ok \gset
select pg_temp.as_user(:'SPC');
select elevate_assign(:'cy', :'TCH', :'PRN', :'fw') ->> 'id' as e1 \gset
select elevate_assign(:'cy', :'TC2', :'PRN', :'fw') ->> 'id' as e2 \gset
select elevate_orientation_record(:'TCH', 'T-TESS', current_date - 20) is not null as ok \gset

reset role;
create function pg_temp.said(p uuid) returns text language sql security definer as $$ select string_agg(body || coalesce(' [' || (select string_agg(code, ',' order by code) from elv_evidence_tags t where t.evidence = v.id) || ']', ''), ' | ' order by noted_at, body) from elv_evidence v where observation = p and not superseded $$;
grant execute on function pg_temp.said(uuid) to authenticated;
set role authenticated;

-- ===== The office writes a form =====
select pg_temp.as_user(:'PRN');
select t_ok(not t_allowed(elevate_walk_form_save(null, 'My own form')) and not t_allowed(shared_screen('elevate', 'Walkthrough forms')), 'A principal uses the district''s forms and writes none');
select pg_temp.as_user(:'SPC');
select elevate_walk_form_save(null, 'Ten-minute look', 'What we look for this fall.', 'T-TESS') ->> 'id' as f1 \gset
select t_ok(not t_allowed(elevate_walk_form_save(null, 'x')) and elevate_walk_form_save(null, 'Other form', null, 'NOPE') ->> 'reason' ~ 'approved', 'A form has a name and looks at a framework the district approved');
select t_ok(elevate_walk_form_status(:'f1', 'In use') ->> 'reason' ~ 'Add a question', 'An empty form isn''t used');
select t_ok(elevate_walk_question_save(null, :'f1', 'Students explain their thinking', 'scale', array['One']) ->> 'reason' ~ '2 to 8' and elevate_walk_question_save(null, :'f1', 'Students explain their thinking', 'scale', array['a', 'A']) ->> 'reason' ~ 'different'
   and elevate_walk_question_save(null, :'f1', 'Students explain', 'scale', array['a', 'b'], '9.9') ->> 'reason' ~ 'dimensions' and not t_allowed(elevate_walk_question_save(null, :'f1', 'Students explain', 'stars')), 'A scale has different answers, and a dimension is one of the framework''s');
select t_ok(t_allowed(elevate_walk_question_save(null, :'f1', 'Students explain their thinking', 'scale', array['Not yet', 'Some', 'Most', 'All'], '2.5', '2.1', true)) and t_allowed(elevate_walk_question_save(null, :'f1', 'The goal is posted', 'yesno'))
   and t_allowed(elevate_walk_question_save(null, :'f1', 'One thing to try next', 'words')), 'Three questions: a scale, a yes or no, and words');
reset role;
select id as q1 from elv_walk_questions where position = 1 \gset
select id as q2 from elv_walk_questions where position = 2 \gset
select id as q3 from elv_walk_questions where position = 3 \gset
set role authenticated;
select t_ok(jsonb_array_length(elevate_walk_kit() -> 'forms') = 0 and t_allowed(elevate_walk_question_move(:'q2', true)) and t_allowed(elevate_walk_form_status(:'f1', 'In use')), 'A draft is offered to nobody; then it is in use');
select t_ok(shared_screen('elevate', 'Walkthrough forms')::text ~ 'Ten-minute look' and shared_screen('elevate', 'Walkthrough forms', :'f1') -> 'sections' -> 0 -> 'rows' -> 0 ->> 'title' = 'The goal is posted'
   and shared_screen('elevate', 'Walkthrough forms', :'f1')::text ~ 'never a rating' and shared_screen('elevate', 'Walkthrough forms', :'f1')::text ~ 'at least 5 teachers', 'The office reads the forms, in the order it chose, and no answers before enough teachers were visited');

-- ===== A walkthrough from a phone that had no signal =====
select pg_temp.as_user(:'PRN');
select elevate_walk_kit() as kit \gset
select t_ok((select p ->> 'framework' from jsonb_array_elements(:'kit'::jsonb -> 'people') p where p ->> 'id' = :'TCH') = :'fw' and jsonb_array_length(:'kit'::jsonb -> 'frameworks' -> :'fw' -> 'dimensions') = 16 and jsonb_array_length(:'kit'::jsonb -> 'forms' -> 0 -> 'questions') = 3, 'The phone keeps who may be visited, their framework''s dimensions, and the forms');
select jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Walkthrough', 'started_at', now() - interval '3 hours', 'minutes', 12, 'setting', 'Grade 4 math', 'form', :'f1',
  'answers', jsonb_build_array(jsonb_build_object('question', :'q1', 'answer', 'Most', 'words', 'Six of eight tables explained why, in their own words.'), jsonb_build_object('question', :'q2', 'answer', 'Yes')),
  'notes', jsonb_build_array(jsonb_build_object('mark', 'n-0001', 'body', 'Teacher asked each table to compare two methods.', 'codes', '["2.1", "9.9"]'::jsonb, 'noted_at', now() - interval '170 minutes'), jsonb_build_object('mark', 'n-0002', 'body', 'short')),
  'feedback', '{"working": "Every table had something to say."}'::jsonb) as walk \gset
select elevate_walk_save('walk-12345678', :'walk') as r \gset
select :'r'::jsonb ->> 'id' as o1 \gset
select t_ok(t_allowed(:'r') and :'r'::jsonb -> 'problems' ->> 0 ~ '^"short"' and jsonb_array_length(:'r'::jsonb -> 'problems') = 1, 'It is saved whole; the note too short to be evidence is named, and nothing else is lost');
select t_ok(pg_temp.said(:'o1') = 'Teacher asked each table to compare two methods. [2.1] | Six of eight tables explained why, in their own words. [2.1,2.5]', 'The note and the words under a question are evidence, under the dimensions they name');
select t_ok((elevate_walk_save('walk-12345678', :'walk') ->> 'id') = :'o1' and jsonb_array_length(elevate_observation(:'o1') -> 'evidence') = 2, 'Sent again, it is the same visit with the same evidence');
select t_ok(jsonb_array_length(elevate_observations() -> 'recorded') = 1 and elevate_observation(:'o1') -> 'form' -> 'questions' -> 1 ->> 'answer' = 'Most' and elevate_observation(:'o1') -> 'feedback' ->> 'working' ~ 'Every table' and (elevate_observation(:'o1') ->> 'minutes')::int = 12, 'One visit, with its form, its minutes and its feedback');
select t_ok(elevate_walk_save('walk-x', :'walk') ->> 'reason' ~ 'mark of its own' and elevate_walk_save('walk-99999999', :'walk'::jsonb || jsonb_build_object('employee', :'OUT', 'purpose', 'Formative coaching')) ->> 'allowed' = 'false', 'Only people they may visit, and only with a mark');
select t_ok(elevate_walk_save('later-0000001', jsonb_build_object('observation', :'o1', 'answers', jsonb_build_array(jsonb_build_object('question', :'q1', 'answer', 'Loads')))) -> 'problems' ->> 0 ~ 'choose one of the answers', 'An answer is one of the form''s');

-- ===== Never a rating =====
select t_ok(not t_allowed(elevate_rate(:'e1', '3.1', 3, 'The form says so, and it says it clearly enough.')), 'A form alone supports no rating');
select t_ok((elevate_evaluation(:'e1')::text) !~ 'Most', 'and the appraisal page doesn''t show an answer as anything');
select t_ok(elevate_observation_share(:'o1') ->> 'allowed' = 'false' and elevate_observation_share(:'o1') ->> 'reason' ~ 'Students explain their thinking', 'A question that must be answered is, before the visit is shared');
select t_ok(elevate_walk_save('later-0000002', jsonb_build_object('observation', :'o1', 'answers', jsonb_build_array(jsonb_build_object('question', :'q1', 'answer', 'All', 'words', 'All eight tables explained why, in their own words.'), jsonb_build_object('question', :'q2', 'answer', 'Yes')))) -> 'problems' = '[]', 'He looks again and corrects it');
select t_ok(pg_temp.said(:'o1') ~ 'All eight tables' and pg_temp.said(:'o1') !~ 'Six of eight', 'The corrected words replace the earlier entry');
select t_ok(t_allowed(elevate_observation_share(:'o1')), 'and shares it');

-- ===== The teacher, and the office =====
select pg_temp.as_user(:'TCH');
select t_ok(elevate_observation(:'o1') -> 'form' -> 'questions' @> '[{"ask": "Students explain their thinking", "answer": "All"}]' and elevate_observation(:'o1') -> 'forms' = 'null', 'The teacher reads the same answers');
select pg_temp.as_user(:'TC2');
select t_ok(not t_allowed(elevate_observation(:'o1')), 'and another teacher doesn''t');
select pg_temp.as_user(:'SPC');
select t_ok(t_allowed(elevate_walk_question_save(:'q1', :'f1', 'Students say why', 'choice', array['Few', 'Many'])) and t_allowed(elevate_walk_question_remove(:'q2')) and t_allowed(elevate_walk_question_remove(:'q3')), 'The office rewrites the form');
select pg_temp.as_user(:'TCH');
select t_ok(elevate_observation(:'o1') -> 'form' -> 'questions' @> '[{"ask": "Students explain their thinking", "answer": "All"}, {"ask": "The goal is posted", "answer": "Yes"}]', 'and a visit already made keeps the question as it was asked');
select pg_temp.as_user(:'PRN');
select t_ok(elevate_walk_save('later-0000003', jsonb_build_object('observation', :'o1', 'notes', jsonb_build_array(jsonb_build_object('mark', 'n-0009', 'body', 'Exit slips were read before the bell.')), 'answers', jsonb_build_array(jsonb_build_object('question', :'q1', 'answer', 'Few')))) -> 'problems' ->> 0 ~ 'was shared', 'After sharing, a note can still be added and the answers stay');
reset role;
select t_ok((select count(*) from elv_walk_answers where observation = :'o1') = 2 and (select count(*) from elv_walk_questions where form = :'f1' and not gone) = 1 and not exists (select 1 from elv_walk_questions where id = :'q3'), 'A question someone answered is kept behind the scenes; one nobody answered is gone');
set role authenticated;

-- ===== A coaching walkthrough, and what the office counts =====
select t_ok(t_allowed(elevate_walk_save('coach-0000001', jsonb_build_object('employee', :'TC2', 'purpose', 'Formative coaching', 'kind', 'Walkthrough', 'started_at', now(), 'form', :'f1', 'answers', jsonb_build_array(jsonb_build_object('question', :'q1', 'answer', 'Few'))))), 'A coaching walkthrough uses it too');
reset role; update settings set value = '3' where key = 'elevate_min_group'; set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok(shared_screen('elevate', 'Walkthrough forms', :'f1')::text ~ 'at least 3 teachers' and shared_screen('elevate', 'Walkthrough forms', :'f1')::text !~ 'Tia', 'Two teachers are too few to count, and nobody is named');
select elevate_walk_form_status(:'f1', 'Put away') \g /dev/null
select pg_temp.as_user(:'PRN');
select t_ok(jsonb_array_length(elevate_walk_kit() -> 'forms') = 0, 'Put away, it is offered no more');
