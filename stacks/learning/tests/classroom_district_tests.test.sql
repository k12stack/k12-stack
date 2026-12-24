-- fixture: none
-- District tests (0680): one test written once, given to every class of a course, taken as any quiz, its results counted by
-- campus, class, TEKS and question, and who may see each. Synthetic.
\i stacks/learning/tests/classroom_setup.sql
reset role;
-- Lakeview has a class of its own on the same course, with seven students; Riverbend's two classes have two and six
create function pg_temp.kids(p_n int, p_from int, p_campus uuid) returns uuid[] language plpgsql security definer as $$
declare i int; r uuid[] := '{}'; s uuid; begin
  for i in p_from .. p_from + p_n - 1 loop insert into auth.users (id) values (md5('kid' || i)::uuid); insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, auth_user_id)
    values (md5('kid' || i)::uuid, 'S-' || i, 'Kid', 'Number ' || i, current_date - interval '14 years', '3', p_campus, md5('kid' || i)::uuid) returning id into s; r := r || s; end loop; return r; end $$;
select pg_temp.kids(6, 2001, 'c0000000-0000-0000-0000-000000000001') as six \gset
select pg_temp.kids(7, 3001, 'c0000000-0000-0000-0000-000000000002') as seven \gset
insert into auth.users (id) values ('00000000-0000-0000-0000-000000000026');
insert into people (id, auth_user_id, full_name, title, level, email) values ('00000000-0000-0000-0000-000000000026', '00000000-0000-0000-0000-000000000026', 'Lou Lakeview', 'Teacher', 2, 'lou@d.example');
insert into role_assignments (person_id, department_id, role, supervisor) values ('00000000-0000-0000-0000-000000000026', 'campus_lms', 'Teacher', :'OTHER');
\set LOU '00000000-0000-0000-0000-000000000026'
create function dt(p_sql text) returns text language plpgsql security definer as $$ declare r text; begin execute p_sql into r; return r; end $$;
-- One student takes a class's copy and answers: q1 right or wrong, q2 right or wrong, q3 in words
create function sits(p_quiz uuid, p_student uuid, p_one boolean, p_two boolean, p_say text default null) returns jsonb language plpgsql as $$
declare st jsonb; p jsonb; a jsonb := '{}'; begin
  perform who((select dt(format('select auth_user_id from students where id = %L', p_student))::uuid));
  st := start_quiz(p_quiz, 'maple'); if not (st ->> 'allowed')::boolean then return st; end if;
  for p in select * from jsonb_array_elements(st -> 'attempt' -> 'questions') loop
    if p ->> 'kind' = 'choice' then a := a || jsonb_build_object(p ->> 'id', (select c ->> 'id' from jsonb_array_elements(p -> 'choices') c where c ->> 'text' = case when p_one then '1/2' else '1/3' end)); end if;
    if p ->> 'kind' = 'number' then a := a || jsonb_build_object(p ->> 'id', case when p_two then '0.75' else '9' end); end if;
    if p ->> 'kind' = 'essay' and p_say is not null then a := a || jsonb_build_object(p ->> 'id', p_say); end if;
  end loop;
  return hand_in_quiz((st -> 'attempt' ->> 'id')::uuid, a); end $$;
grant execute on function dt(text), sits(uuid, uuid, boolean, boolean, text) to authenticated;
create function scr(p_ref text default null) returns jsonb language sql as $$ select shared_screen('learning', 'District tests', p_ref, null, true) $$;
create function grp(p jsonb, p_section text, p_title text) returns jsonb language sql as $$ select r from jsonb_array_elements(p -> 'sections') s, jsonb_array_elements(s -> 'rows') r where s ->> 'title' = p_section and r ->> 'title' ~ p_title limit 1 $$;
create function tile(p jsonb, p_label text) returns text language sql as $$ select t ->> 'value' from jsonb_array_elements(p -> 'tiles') t where t ->> 'label' = p_label $$;
grant execute on function scr(text), grp(jsonb, text, text), tile(jsonb, text) to authenticated;
set role authenticated;
select who(:'PRIN');
select save_class('MATH3', 'RBE', '2026-27', '02', '2', 'tina@d.example') ->> 'id' as cls2 \gset
select count(enroll_student(:'cls2', 'S-' || n)) from generate_series(2001, 2006) n;
select who(:'OTHER');
select save_class('MATH3', 'LMS', '2026-27', '01', '1', 'lou@d.example') ->> 'id' as cls3 \gset
select count(enroll_student(:'cls3', 'S-' || n)) from generate_series(3001, 3007) n;
select dt($$select id from courses where code = 'MATH3'$$) as math \gset

-- ===== Writing it =====
select who(:'TCH');
select t_ok(not t_allowed(create_district_test('Mine', :'math')), 'A teacher doesn''t start a district test');
select who(:'PRIN');
select t_ok(not t_allowed(create_district_test('Mine', :'math')), 'nor does a principal');
select who(:'CNI');
select t_ok(not t_allowed(create_district_test(' ', :'math')) and not t_allowed(create_district_test('X', gen_random_uuid())), 'It has a name and a course');
select create_district_test('Fall common test', :'math') as made \gset
select :'made'::jsonb ->> 'id' as test, :'made'::jsonb ->> 'quiz' as tq \gset
select t_ok(quiz_editor(:'tq') -> 'district' ->> 'role' = 'test' and quiz_editor(:'tq') -> 'items' = '[]', 'Curriculum opens it in the same editor as any quiz');
select t_ok(not t_allowed(give_district_test(:'test')) and give_district_test(:'test') ->> 'reason' ~ 'Write the questions', 'An empty test goes nowhere');
\set QC '{"id": "q1", "kind": "choice", "prompt": "Which is one half?", "choices": [{"id": "a", "text": "1/3"}, {"id": "b", "text": "1/2"}, {"id": "c", "text": "2/3"}], "answer": "b", "points": 2}'
\set QN '{"id": "q2", "kind": "number", "prompt": "3 divided by 4", "answer": {"value": "3/4", "within": "0"}, "points": 2}'
\set QE '{"id": "q3", "kind": "essay", "prompt": "Explain your thinking", "points": 4}'
select dt(format($$select class from assignments where id = %L$$, :'tq')) as tcls \gset
select put_file('graph.png', 'graph', 100, null, :'tcls') as pic \gset
select jsonb_build_array(:'QC'::jsonb || jsonb_build_object('standards', jsonb_build_array(:'s1'), 'files', ids(:'pic')), :'QN'::jsonb || jsonb_build_object('standards', jsonb_build_array(:'s2'))) as items \gset
select t_ok(t_allowed(save_quiz(:'tcls', 'Fall common test', :'items', '{"minutes": 40, "attempts": 1, "show": "answers", "code": "maple"}', 'Work alone', null, null, null, true, :'tq')), 'They write the questions and the rules, with a picture');
select t_ok(dt(format('select status from assignments where id = %L', :'tq')) = 'draft', 'and the office''s own copy is never posted');
select who(:'TCH');
select t_ok(not t_allowed(quiz_editor(:'tq')) and not t_allowed(preview_quiz(:'tq')) and not t_allowed(save_quiz(:'tcls', 'x', :'items', '{}', null, null, null, null, false, :'tq')) and scr()::text !~ 'Fall common', 'No teacher sees it before it is given');
select who(:'CNI');
select t_ok(give_district_test(:'test') ->> 'reason' ~ 'days first', 'It needs its days');
select t_ok(not t_allowed(save_district_test_days(:'test', current_date, '08:00', current_date - 1, '16:00')) and not t_allowed(save_district_test_days(:'test', current_date, '08:00', current_date + 1, '16:00', true, true)) and not t_allowed(save_district_test_days(:'test', current_date, 'noon', current_date + 1, '16:00')), 'It closes after it opens, and counting needs a category');
select t_ok(t_allowed(save_district_test_days(:'test', current_date - 1, '08:00', current_date + 5, '16:00')), 'Its days are set');
select t_ok(t_allowed(change_district_test_places(:'test', null, 'c0000000-0000-0000-0000-000000000001')), 'Riverbend alone, first');
select t_ok(scr(:'test')::text ~ 'Give it to 2 classes' and grp(scr(:'test'), 'The test', 'Questions') ->> 'detail' = '2 questions · 4 points · 40 minutes · 1 try · Start word: maple', 'The screen says how many classes that is, and the rules');
select t_ok(not t_allowed(change_district_test_places(:'test', :'math', null, false)), 'One course always stays');
select who(:'TCH');
select t_ok(not t_allowed(give_district_test(:'test')) and not t_allowed(change_district_test_places(:'test', :'math')) and not t_allowed(save_district_test_days(:'test', current_date, '08:00', current_date + 5, '16:00')), 'A teacher does none of this');

-- ===== Giving it =====
select who(:'CNI');
select t_ok((give_district_test(:'test') ->> 'given')::int = 2, 'Both Riverbend classes get their own copy');
select t_ok(not t_allowed(give_district_test(:'test')), 'once each');
select dt(format('select assignment from district_test_copies where test = %L and class = %L', :'test', :'cls')) as q1, dt(format('select assignment from district_test_copies where test = %L and class = %L', :'test', :'cls2')) as q2 \gset
select t_ok(t_allowed(change_district_test_places(:'test', null, 'c0000000-0000-0000-0000-000000000001', false)) and scr(:'test')::text ~ 'Give it to 1 more class', 'Opened to every campus, one more class is found');
select t_ok((give_district_test(:'test') ->> 'given')::int = 1, 'and given it');
select dt(format('select assignment from district_test_copies where test = %L and class = %L', :'test', :'cls3')) as q3 \gset
select t_ok(dt(format($$select status || ' ' || late_allowed || ' ' || coalesce(category::text, 'none') || ' ' || created_by from assignments where id = %L$$, :'q3')) = 'published false none ' || :'LOU', 'A copy is the class''s own quiz, posted, and in no class average');
select who(:'TCH');
select t_ok(quiz_editor(:'q1') -> 'district' ->> 'role' = 'copy' and quiz_editor(:'q1') -> 'district' ->> 'reason' ~ 'Curriculum and Instruction', 'Its teacher can read it, and is told why it can''t be changed');
select t_ok(save_quiz(:'cls', 'Mine now', :'items', '{}', null, null, null, null, false, :'q1') ->> 'reason' ~ 'district test' and save_assignment(:'cls', 'Mine', p_id => :'q1') ->> 'reason' ~ 'district test'
   and not t_allowed(set_assignment_files(:'q1', '[]')) and not t_allowed(set_assignment_rubric(:'q1')) and not t_allowed(set_assignment_students(:'q1', array[:'AVA']::uuid[])), 'No way round changes a copy');
select t_ok((select (q ->> 'district')::boolean from jsonb_array_elements(my_quizzes() -> 'quizzes') q where q ->> 'id' = :'q1'), 'It is marked in the list of quizzes');
select save_class('MATH3', 'RBE', '2026-27', '09') is not null as x \gset
select t_ok(copy_class(:'cls', :'cls') ->> 'allowed' = 'false', 'A class isn''t copied onto itself');
select who(:'TCH2');
select t_ok(not t_allowed(set_extra_time(:'cls', :'AVA', 50)), 'Another teacher doesn''t touch Terry''s class');
select who(:'TCH');
select t_ok(t_allowed(set_extra_time(:'cls', :'AVA', 50)), 'Extra time works as with any quiz');

-- ===== Taking it =====
select who(:'SA');
select t_ok(my_quiz(:'q1') ->> 'minutes' = '60' and (my_quiz(:'q1') ->> 'needs_code')::boolean and not t_allowed(start_quiz(:'q1', 'oak')), 'Ava has her extra time and needs the start word');
select t_ok(learning_file_access(dt(format('select path from learning_files where class = %L limit 1', :'cls')), false) is not null, 'and the picture is listed for her class');
select t_ok(t_allowed(sits(:'q1', :'AVA', true, false)) and not sits(:'q1', :'BO', false, false) ? 'x', 'Both take it');
select who(:'SA');
select t_ok(my_quiz(:'q1') -> 'grade' = 'null' and not (my_quiz(:'q1') -> 'attempts' -> 0 ? 'score') and student_home()::text !~ '"score": 2', 'Neither sees a result yet');
select who(:'GA');
select t_ok(family_grades(:'AVA')::text !~ '"score": 2', 'nor does a parent');
select who(:'TCH');
select t_ok(release_grades(:'q1') ->> 'reason' ~ 'releases its results', 'and the teacher can''t let it out early');
select t_ok(t_allowed(grade_work(:'q1', :'BO', 1, 'Look at 1 again')) and dt(format('select count(*) from grades where assignment = %L and released_at is not null', :'q1')) = '0', 'not even by grading it by hand');
select t_ok((select (s ->> 'average') is null from jsonb_array_elements(class_gradebook(:'cls') -> 'students') s where s ->> 'id' = :'AVA'), 'It isn''t in Ava''s average');
select count(sits(:'q2', k, n <= 4, n <= 2)) from unnest(:'six'::uuid[]) with ordinality u(k, n);
select count(sits(:'q3', k, n <= 6, n <= 6)) from unnest(:'seven'::uuid[]) with ordinality u(k, n) where n < 7;

-- ===== Results, and who sees what =====
select who(:'CNI');
select scr(:'test') as s \gset
select t_ok(tile(:'s', 'Turned in') = '14 of 15', 'The office sees how many turned it in');
select t_ok(grp(:'s', 'By campus', 'Riverbend') ->> 'value' = '44%' and grp(:'s', 'By campus', 'Lakeview') ->> 'value' = '100%', 'each campus''s average');
select t_ok(grp(:'s', 'By TEKS', 'T3.1') ->> 'value' = '79%' and grp(:'s', 'By question', '^1\. Which') ->> 'value' = '79%' and grp(:'s', 'By question', '^2\. ') ->> 'value' = '57%', 'each TEKS and each question');
select t_ok((select l ->> 'value' from jsonb_array_elements(grp(:'s', 'By question', '^1\. Which') -> 'lines') l where l ->> 'title' = '1/2 (right)') = '11', 'and what students chose');
select t_ok(:'s' !~ 'Number 2|Ava|Bo ' and scr(:'test')::text !~ 'Sample', 'No student is named');
select scr(:'test' || '|c0000000-0000-0000-0000-000000000001') as s1 \gset
select t_ok(grp(:'s1', 'By class', '\(01\)') ->> 'value' = 'Hidden' and grp(:'s1', 'By class', '\(02\)') ->> 'value' = 'Hidden' and tile(:'s1', 'Average') = '44%', 'A class of two is hidden, and so is the other one, which would give it away');
select t_ok(dt($$select count(*) from audit_log where action = 'learning.district_test.view' and outcome = 'Allowed'$$)::int >= 2, 'Each opening is logged');
select who(:'PRIN');
select scr(:'test') as s \gset
select t_ok(tile(:'s', 'Turned in') = '8 of 8' and grp(:'s', 'By class', '\(01\)') ->> 'value' = '25%' and :'s' !~ 'Lakeview|Lou', 'A principal sees their own campus, by class');
select t_ok((scr(:'test' || '|c0000000-0000-0000-0000-000000000002') ->> 'title') is null, 'and not another''s');
select who(:'TCH2');
select scr(:'test') as s \gset
select t_ok(tile(:'s', 'Turned in') = '6 of 6' and :'s' !~ '\(01\)' and grp(:'s', 'By class', '\(02\)') -> 'open' ->> 'ref' = :'q2', 'A teacher sees their own class, and opens its papers from there');
select who(:'SA');
select t_ok(not t_allowed(scr(:'test')) and not t_allowed(scr()), 'A student has no such screen');
select who(:'GA');
select t_ok(not t_allowed(scr(:'test')), 'nor a parent');
reset role; select t_ok(has_function_privilege('authenticated', '_district_results(uuid,uuid[],text,boolean,boolean)', 'execute') is false, 'Nobody asks for the numbers past the screen'); set role authenticated;

-- ===== The office fixes a question =====
select who(:'CNI');
select t_ok(save_quiz(:'tcls', 'Fall common test', :'items'::jsonb || jsonb_build_array(:'QE'::jsonb), '{"minutes": 40}', null, null, null, null, false, :'tq') ->> 'reason' ~ 'Students have started', 'Once a class has started, questions aren''t added');
select t_ok((save_quiz(:'tcls', 'Fall common test', jsonb_set(:'items', '{1,answer}', '{"value": "9", "within": "0"}'), '{"minutes": 40, "attempts": 1, "show": "answers", "code": "maple"}', 'Work alone', null, null, null, false, :'tq') ->> 'marked_again')::int = 14, 'The key is wrong, so they fix it once');
select t_ok(grp(scr(:'test'), 'By question', '^2\. ') ->> 'value' = '43%' and dt('select count(*) from quiz_remarks') = '0', 'and every paper in every class is marked again');
select t_ok(dt(format('select score from grades where assignment = %L and student = %L', :'q1', :'BO')) = '1.00', 'A score a teacher gave by hand stays');

-- ===== Letting results out =====
select t_ok(release_district_results(:'test') ->> 'reason' ~ 'open until', 'Not while a class can still take it');
select who(:'TCH');
select t_ok(not t_allowed(release_district_results(:'test')) and not t_allowed(take_back_district_test(:'test', :'cls')) and not t_allowed(put_away_district_test(:'test')), 'and never by a teacher');
select who(:'CNI');
select t_ok(not t_allowed(put_away_district_test(:'test')), 'A test still open stays on the list');
select t_ok(t_allowed(save_district_test_days(:'test', current_date - 3, '08:00', current_date - 1, '08:00', true, true, 'assessments')), 'The office closes it early and decides it counts');
select t_ok(dt(format('select count(*) from assignments a join grading_categories g on g.id = a.category where a.id in (%L, %L, %L) and g.name = ''Assessments''', :'q1', :'q2', :'q3')) = '3', 'Each class''s own category is found');
select t_ok((release_district_results(:'test') ->> 'released')::int = 14, 'Then every student''s result goes out at once');
select t_ok(not t_allowed(release_district_results(:'test')) and not t_allowed(save_district_test_days(:'test', current_date, '08:00', current_date + 5, '16:00')) and not t_allowed(give_district_test(:'test')), 'After that it doesn''t open again, anywhere');
select who(:'SA');
select t_ok((my_quiz(:'q1') -> 'grade' ->> 'score')::numeric = 4 and my_quiz(:'q1') -> 'attempts' -> 0 ? 'score', 'Ava sees hers, with the key put right');
select who(:'TCH');
select t_ok((select (s ->> 'average')::numeric from jsonb_array_elements(class_gradebook(:'cls') -> 'students') s where s ->> 'id' = :'AVA') = 100, 'and it is in her average');
select dt(format('select id from grading_categories where class = %L and name = ''Daily work''', :'cls')) as daily, dt(format('select id from grading_categories where class = %L and name = ''Daily work''', :'cls2')) as daily2 \gset
select t_ok(t_allowed(set_district_test_category(:'q1', :'daily')) and not t_allowed(set_district_test_category(:'q1', :'daily2')) and not t_allowed(set_district_test_category(:'q2', :'daily2')), 'Its teacher may choose another of their own categories');

-- ===== Given by mistake =====
select who(:'CNI');
select create_district_test('Spring draft', :'math') as made \gset
select :'made'::jsonb ->> 'id' as t2, :'made'::jsonb ->> 'quiz' as tq2 \gset
select dt(format('select class from assignments where id = %L', :'tq2')) as tcls2 \gset
select t_ok(t_allowed(save_quiz(:'tcls2', 'Spring draft', jsonb_build_array(:'QE'::jsonb), '{"attempts": 1}', null, null, null, null, false, :'tq2')) and t_allowed(save_district_test_days(:'t2', current_date - 1, '08:00', current_date + 5, '16:00', false)) and (give_district_test(:'t2') ->> 'given')::int = 3, 'A test left for teachers to post');
select dt(format('select assignment from district_test_copies where test = %L and class = %L', :'t2', :'cls')) as d1, dt(format('select assignment from district_test_copies where test = %L and class = %L', :'t2', :'cls2')) as d2 \gset
select who(:'SA');
select t_ok(not t_allowed(my_quiz(:'d1')), 'isn''t there for students yet');
select who(:'TCH');
select t_ok(t_allowed(publish_assignment(:'d1')), 'Terry posts it');
select t_ok(t_allowed(sits(:'d1', :'AVA', true, true, 'Two equal parts')), 'and Ava writes');
select who(:'CNI');
select t_ok(tile(scr(:'t2'), 'Waiting for a mark') = '1' and tile(scr(:'t2'), 'Average') = 'Hidden', 'The office sees that a paper waits for a mark');
select t_ok(take_back_district_test(:'t2', :'cls2') ->> 'say' ~ 'Nobody had started' and dt(format('select count(*) from assignments where id = %L', :'d2')) = '0', 'Taken back from a class where nobody started, it is gone');
select t_ok(take_back_district_test(:'t2', :'cls') ->> 'say' ~ 'teacher''s own quiz' and dt(format('select count(*) from quiz_attempts where assignment = %L', :'d1')) = '1', 'Where Ava started, it stays with her work');
select who(:'TCH');
select t_ok(t_allowed(save_assignment(:'cls', 'Mine now', p_id => :'d1')), 'and now it is Terry''s to change');

-- ===== A copied class, a class with nobody in it, and a big day =====
select who(:'PRIN');
select save_class('MATH3', 'RBE', '2026-27', '03', '3', 'terry@d.example') ->> 'id' as cls4 \gset
select who(:'TCH');
select t_ok(t_allowed(copy_class(:'cls', :'cls4')) and dt(format('select count(*) from assignments where class = %L and title = ''Fall common test''', :'cls4')) = '0', 'A copied class doesn''t bring the district''s test along');
reset role;
select t_ok(t_error(format('insert into class_enrollments (class, student) values (%L, %L)', :'tcls', :'AVA')) ~ 'no students' and t_error(format('insert into class_staff (class, person) values (%L, %L)', :'tcls', :'TCH')) ~ 'no students', 'Nobody is put in the district''s own copy');
select t_ok(t_error(format($$insert into classes (course, name) values (%L, 'x')$$, :'math')) ~ 'classes_place_check', 'and an ordinary class still has its campus and its term');
select set_config('k12.org', :'ORG', false);
update district_tests set giving = true, released_at = null, closes_at = now() + interval '1 day' where id = :'t2';
select t_ok(_district_sweep() >= 2, 'What doesn''t fit in a few seconds is finished by the sweep');
select t_ok(not (select giving from district_tests where id = :'t2'), 'and then it is done');
set role authenticated;
select who(:'SUPT');
select t_ok(scr(:'test')::text ~ 'notice first', 'The superintendent sees the student records notice first');
select acknowledge_record_notice('student') is not null as x \gset
select t_ok(t_allowed(scr(:'test')) and scr(:'test') -> 'actions' = '[]' and not t_allowed(release_district_results(:'t2')), 'The superintendent reads it and changes nothing');

-- ===== The job that goes through every district (nobody signed in, no district chosen) =====
reset role;
select set_config('k12.org', '', false), who(null);
update district_tests set giving = true, closes_at = now() + interval '1 day' where id = :'t2';
select t_ok((select count(*) from pg_proc where proname in ('quiz_time_sweep_all', 'learning_sweep_all', 'class_notices_run_all') and prosecdef) = 0, 'The jobs that go through every district read the list as the database''s own timer');
select quiz_time_sweep_all() is not null as x \gset
select set_config('k12.org', :'ORG', false);
select t_ok(not (select giving from district_tests where id = :'t2'), 'and reach a district nobody chose for them');

-- ===== One waiting paper isn't told by what is left out =====
delete from quiz_attempts x using district_test_copies c where c.assignment = x.assignment and c.test = :'test' and c.class = :'cls' and x.student = :'AVA';
insert into quiz_attempts (assignment, student, number, paper, answers, marks, score, possible, waiting, submitted_at, started_at)
  select c.assignment, :'AVA', 99, '[{"id": "w1", "kind": "choice", "prompt": "Q", "points": 1}]', '{"w1": "a"}', '{"w1": {"points": 0}}', null, 1, 1, now(), now() from district_test_copies c where c.test = :'test' and c.class = :'cls';
select t_ok((select count(*) from jsonb_array_elements(_district_results(:'test', null, 'campus', true) -> 'questions') q where q ->> 'id' = 'w1') = 0
        and (select count(*) from jsonb_array_elements(_district_results(:'test', array[:'cls']::uuid[], 'class', false) -> 'questions') q where q ->> 'id' = 'w1') = 1, 'A paper still waiting for a mark is in no question the district sees, and in its own class''s');
delete from quiz_attempts where number = 99;

-- ===== Released before it is put away, and after the last student with more days =====
update district_tests set given_at = now() - interval '9 days', released_at = null, closes_at = now() - interval '1 hour' where id = :'t2';
select assignment as left_ from district_test_copies where test = :'t2' and class = :'cls2' \gset
insert into assignment_overrides (assignment, student, due_at) values (:'left_', md5('kid2006')::uuid, now() + interval '3 days') on conflict do nothing;
update assignment_overrides set due_at = now() + interval '3 days' where assignment = :'left_' and student = md5('kid2006')::uuid;
delete from quiz_attempts where assignment = :'left_' and student = md5('kid2006')::uuid;
set role authenticated; select who(:'CNI');
select t_ok(put_away_district_test(:'t2') ->> 'reason' ~ 'Release the results first' and scr(:'t2')::text !~ 'Put it away', 'A closed test isn''t put away with its results still held');
select t_ok(release_district_results(:'t2') ->> 'reason' ~ '^1 student has more days', 'and the answers wait for a student who has more days');
reset role; update assignment_overrides set due_at = now() - interval '1 minute' where assignment = :'left_'; set role authenticated; select who(:'CNI');
select t_ok(t_allowed(release_district_results(:'t2')) and t_allowed(put_away_district_test(:'t2')), 'Then both are allowed');
