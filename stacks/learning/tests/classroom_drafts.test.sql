-- fixture: none
-- A teacher's first draft with AI (0687): off until the district says so and has its own key, for a class's own teachers and nobody
-- else, never with a student's work in it, and never kept by asking.
\i stacks/learning/tests/classroom_setup.sql
reset role;
create function pg_temp.set_to(p_key text, p_value jsonb) returns void language sql security definer as $$ update settings set value = p_value where key = p_key $$;
create function pg_temp.policy(k text, v jsonb) returns void language plpgsql security definer as $$
declare vid uuid;
begin
  insert into legal_config_versions (version, baseline_version, setting_key, status, effective_date, change_reason, impact, proposed_by, decided_at, org_id)
  values ((select coalesce(max(version), 0) + 1 from legal_config_versions), current_legal_baseline(), k, 'approved', current_date - 1, 'Test', '{}', '00000000-0000-0000-0000-000000000002', now(), 'a0000000-0000-0000-0000-000000000001') returning id into vid;
  insert into legal_config_values (version_id, setting_key, value, decision_reference, org_id) values (vid, k, v, 'Test', 'a0000000-0000-0000-0000-000000000001');
end $$;
create function pg_temp.ask(k text, a jsonb) returns jsonb language sql as $$ select teacher_draft_input(k, a, 'Anthropic', 'm-1') $$;
set role authenticated;
select who(:'TCH');
select save_rubric('Essay', '[{"title": "Ideas", "levels": [{"points": 4, "label": "Masters", "about": "Clear and full"}, {"points": 2, "label": "Meets", "about": "Clear"}]}, {"title": "Neat", "levels": [{"points": 4, "label": "Masters"}, {"points": 2, "label": "Meets"}]}]') ->> 'id' as rub \gset
select save_assignment(:'cls', 'Essay for Ava', 'Write about rivers', 'Daily work', 10, null, current_date + 2, array[:'s1']::uuid[], true) ->> 'id' as w1 \gset
select set_assignment_rubric(:'w1', :'rub');
select grading_desk(:'w1') -> 'assignment' -> 'rubric' -> 0 ->> 'id' as r1 \gset
select save_class_item(:'cls', 'page', 'What a river is', null, 'A river runs to the sea. Bo asked why.', p_published => true) ->> 'id' as pg \gset
select who(:'SA'); select submit_work(:'w1', 'SECRET WORDS OF AVA');
select who(:'TCH');
select jsonb_build_object('class', :'cls', 'topic', 'Rivers', 'count', 4, 'teks', jsonb_build_array(:'s1'), 'kinds', '["choice", "essay", "hack"]'::jsonb) as quiz \gset
select jsonb_build_object('assignment', :'w1', 'student', :'AVA', 'marks', jsonb_build_object(:'r1', 2), 'words', 'Ava, nice start. ava sample should add a map. AVA, try.') as fb \gset

-- ===== Off until it is on, and why =====
select t_ok(not (teacher_draft_ready() ->> 'on')::boolean and teacher_draft_ready() ->> 'why' ~ 'has not turned on', 'It starts off, and the teacher is told so');
select t_ok(pg_temp.ask('quiz', :'quiz') ->> 'reason' ~ 'has not turned on', 'and asking gets the same answer');
reset role; select pg_temp.set_to('lms_teacher_drafts', 'true'); set role authenticated;
select t_ok(not (teacher_draft_ready() ->> 'on')::boolean and teacher_draft_ready() ->> 'why' ~ 'own AI key', 'On with no key, the teacher is told what is missing');
reset role; insert into ai_district_keys (provider, model, key_cipher, last4) values ('anthropic', 'm-1', '\x00', 'test'); set role authenticated;
select t_ok((teacher_draft_ready() ->> 'on')::boolean, 'With the district''s own key it is there');
select t_ok(pg_temp.ask('quiz', :'quiz') ->> 'reason' ~ 'isn''t approved', 'but only for a vendor the district approved');
reset role; select pg_temp.policy('ai.approved_vendors', '["Anthropic", "District"]');
insert into ai_vendors (name, district_hosted, zero_retention, trains_on_data, data_residency) values ('Anthropic', false, true, false, 'us'), ('District', true, true, false, 'us') on conflict do nothing; set role authenticated;

-- ===== What the model may see =====
select pg_temp.ask('quiz', :'quiz') as q \gset
select t_ok(t_allowed(:'q') and :'q'::jsonb -> 'input' ->> 'topic' = 'Rivers' and :'q'::jsonb -> 'input' -> 'kinds' = '["choice", "essay"]' and (:'q'::jsonb -> 'input' ->> 'count')::int = 4 and :'q'::jsonb -> 'input' -> 'teks' -> 0 ->> 'code' = 'T3.1', 'A quiz: the topic, the TEKS, how many and what kinds');
select t_ok(pg_temp.ask('quiz', jsonb_build_object('class', :'cls', 'item', :'pg')) -> 'input' ->> 'text' ~ 'runs to the sea. the student asked', 'or the words of the teacher''s own page, with a student''s name taken out');
select t_ok(not t_allowed(pg_temp.ask('quiz', jsonb_build_object('class', :'cls'))) and not t_allowed(pg_temp.ask('quiz', jsonb_build_object('class', :'cls', 'item', gen_random_uuid()))) and not t_allowed(pg_temp.ask('poem', '{}')) and not t_allowed(pg_temp.ask('quiz', null)), 'Something to go on, and nothing else');
select t_ok(pg_temp.ask('rubric', jsonb_build_object('assignment', :'w1')) -> 'input' ->> 'instructions' = 'Write about rivers' and pg_temp.ask('rubric', jsonb_build_object('assignment', :'w1'))::text !~ 'SECRET|Ava', 'A rubric: the directions, and no work');
select t_ok(pg_temp.ask('feedback', :'fb') ->> 'reason' ~ 'district-hosted', 'Feedback is about a student: the district''s rule on student information decides, and it starts strict');
select teacher_draft_input('feedback', :'fb', 'District', 'local-1') as f \gset
select t_ok(t_allowed(:'f') and :'f'::jsonb -> 'input' -> 'marks' = '[{"row": "Ideas", "level": "Meets", "means": "Clear"}]' and :'f'::jsonb -> 'input' ->> 'words' = 'the student, nice start. the student should add a map. the student, try.', 'On the district''s own model it gets the marks and the teacher''s words');
select t_ok(:'f'::text !~ 'SECRET|points' and :'f' !~* 'ava|sample' and :'f'::jsonb -> 'input' ->> 'title' = 'Essay for the student', 'and not the work, a name or a point');
select t_ok(not t_allowed(teacher_draft_input('feedback', :'fb'::jsonb - 'marks' - 'words', 'District', 'local-1')) and not t_allowed(teacher_draft_input('feedback', :'fb'::jsonb || '{"student": "x"}', 'District', 'local-1')), 'With nothing marked or typed there is nothing to draft from');

-- ===== Teachers only =====
select who(:'TCH2'); select t_ok(not t_allowed(pg_temp.ask('quiz', :'quiz')) and not t_allowed(teacher_draft_input('feedback', :'fb', 'District', 'local-1')), 'Another teacher can''t ask about this class');
select who(:'PRIN'); select t_ok(not t_allowed(teacher_draft_ready()) and not t_allowed(pg_temp.ask('quiz', :'quiz')), 'nor a principal');
select who(:'SA'); select t_ok(not t_allowed(teacher_draft_ready()) and not t_allowed(pg_temp.ask('quiz', :'quiz')) and not t_allowed(pg_temp.ask('rubric', jsonb_build_object('assignment', :'w1'))) and not t_allowed(teacher_draft_input('feedback', :'fb', 'District', 'local-1')) and not t_allowed(ai_route()), 'A student never can, for anything, and is given no way to a model');
select who(:'GA'); select t_ok(not t_allowed(teacher_draft_ready()) and not t_allowed(pg_temp.ask('quiz', :'quiz')) and not t_allowed(ai_route()), 'nor a parent');

-- ===== Asking keeps nothing =====
reset role;
select t_ok((select count(*) from assignments where title ~ 'Rivers') = 0 and (select count(*) from grades) = 0 and (select count(*) from ai_use_log where action like 'teacher.%') > 0 and (select every(reasons::text !~ 'Rivers|map') from ai_use_log), 'No quiz and no grade came of it, and the log has the asking and not the words');
insert into ai_use_log (person_id, vendor, model, use_case, action, outcome) select :'TCH', 'x', 'x', 'drafting', 'teacher.quiz', 'Allowed' from generate_series(1, 60);
set role authenticated; select who(:'TCH'); select t_ok(pg_temp.ask('quiz', :'quiz') ->> 'reason' ~ '60 drafts', 'There is a most in a day');
select save_quiz(:'cls', 'From a draft', '[{"kind": "true_false", "prompt": "Rivers run up", "answer": false, "ai": true}]', '{"ai_drafted": true}') ->> 'id' as z \gset
reset role; select t_ok((select ai_drafted from assignments where id = :'z') and (select items::text !~ '"ai"' from quizzes where assignment = :'z'), 'A quiz the teacher saved from a draft says how it began');
update organizations set kind = 'demo' where id = current_org();
set role authenticated; select t_ok(teacher_draft_ready() ->> 'why' = 'Not connected in this demo.' and pg_temp.ask('quiz', :'quiz') ->> 'reason' = 'Not connected in this demo.', 'The demo says it is not connected, and doesn''t pretend');

reset role; select set_config('k12.org', :'ORG', false);
select t_ok(_draft_no_names('bo helped her. She will improve.', :'cls', :'AVA') = 'the student helped her. She will improve.', 'In feedback a classmate''s first name is taken out however it is typed');
