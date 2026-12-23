-- fixture: none
-- Copying a class to the next year, and bringing in a course file unit by unit, with undo (0403).
\i stacks/learning/tests/classroom_setup.sql
-- ===== This year's class =====
select save_unit(:'cls', 'Unit 1', null, true) ->> 'id' as u1 \gset
select put_file('notes.pdf', 'notes', 4000, null, :'cls') as f1 \gset
select save_class_item(:'cls', 'page', 'Read this', :'u1', 'Hello', ids(:'f1'), '[]', null, null, true);
select save_assignment(:'cls', 'Poster', 'Draw', 'Daily work', 20, null, current_date + 3, array[:'s1']::uuid[], true) ->> 'id' as a1 \gset
select set_assignment_files(:'a1', ids(:'f1'));
select set_assignment_rubric(:'a1', (save_rubric('R', '[{"title": "Clear", "levels": [{"points": 2}, {"points": 0}]}]') ->> 'id')::uuid);
select save_class_item(:'cls', 'work', '', :'u1', null, '[]', '[]', :'a1');
select save_question_bank('Mine') ->> 'id' as bank \gset
select save_questions(:'bank', '[{"kind": "true_false", "prompt": "1 = 1", "answer": true}]');
select save_quiz(:'cls', 'Quick quiz', jsonb_build_array('{"kind": "number", "prompt": "2 + 2", "answer": {"value": "4"}}'::jsonb || jsonb_build_object('files', ids(:'f1')), jsonb_build_object('draw', jsonb_build_object('bank', :'bank', 'count', 1, 'points', 1))), '{}', null, 'Assessments', null, current_date + 4, true) ->> 'id' as z1 \gset
select who(:'SA'); select submit_work(:'a1', 'mine');
select who(:'PRIN');
select save_class('MATH3', 'RBE', '2027-28', '01', '1', 'terry@d.example') ->> 'id' as nxt \gset
select save_class('MATH3', 'RBE', '2027-28', '02', '2', 'tina@d.example') ->> 'id' as tina \gset
select enroll_student(:'nxt', 'S-1002');

-- ===== Copy =====
select who(:'TCH2');
select t_ok(not t_allowed(copy_class(:'cls', :'tina')), 'Another teacher can''t copy a class that isn''t offered');
select who(:'TCH');
select t_ok(not t_allowed(copy_class(:'cls', :'tina')) and not t_allowed(copy_class(:'cls', :'cls')), 'and nobody copies into a class they don''t teach');
select t_ok(course_sources(:'nxt') -> 'sources' -> 0 ->> 'name' like 'Math, Grade 3%', 'Next year''s class offers this year''s to copy');
select copy_class(:'cls', :'nxt', 365) as c \gset
select t_ok(:'c'::jsonb @> '{"units": 1, "pages": 1, "work": 1, "quizzes": 1}', 'Units, pages, work and quizzes come over');
select t_ok((select bool_and(status = 'draft') and count(*) = 2 and max(due_at)::date > current_date + 360 from assignments where class = :'nxt'), 'as drafts, with the dates moved a year');
select class_page(:'nxt') as p \gset
select t_ok(:'p'::jsonb -> 'units' -> 0 -> 'items' -> 0 -> 'files' -> 0 ->> 'name' = 'notes.pdf' and not (:'p'::jsonb -> 'units' -> 0 ->> 'published')::boolean, 'Its page has the file, not yet posted');
select t_ok((copy_class(:'cls', :'nxt') ->> 'work')::int = 0 and jsonb_array_length(class_page(:'nxt') -> 'units') = 1, 'Copying again brings nothing twice');
reset role;
select t_ok(not exists (select 1 from submissions s join assignments a on a.id = s.assignment where a.class = :'nxt'), 'No student work is copied');
select t_ok((select rubric -> 0 ->> 'title' from assignments where class = :'nxt' and kind = 'work') = 'Clear', 'The rubric is');
select path as np from learning_files where class = :'nxt' limit 1 \gset
set role authenticated;
-- Bo is in this year's class too, where the page is open, so ask about the new class's copy alone
reset role;
select t_ok(not exists (select 1 from learning_files f where f.class = :'nxt' and _class_file_shown(f, :'BO', false)), 'A copied file waits with its draft page');
set role authenticated; select who(:'TCH'); select post_unit((:'p'::jsonb -> 'units' -> 0 ->> 'id')::uuid); reset role;
select t_ok((select _class_file_shown(f, :'BO', false) from learning_files f where f.class = :'nxt' limit 1), 'and opens once its unit is posted');
set role authenticated; select who(:'SB');
select t_ok(learning_file_access(:'np', false), 'A student in the class can open it');
select who(:'TCH'); select save_class_page(:'cls', null, false, true);
select who(:'TCH2');
select copy_class(:'cls', :'tina') as c2 \gset
select t_ok((:'c2'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'c2'::jsonb -> 'left_out') = 1, 'Offered to the course''s other teachers, it can be; a private question bank stays behind and is named');

-- ===== A course file =====
select who(:'TCH');
select t_ok(not t_allowed(start_course_import(:'tina', 'x.imscc', repeat('a', 64))), 'A file goes only into a class the teacher teaches');
select start_course_import(:'cls', 'Grade 3 math.imscc', repeat('a', 64), '[{"what": "2 discussions", "why": "They come as assignments.", "names": ["Talk 1", "Talk 2"]}]') ->> 'import' as imp \gset
select add_import_unit(:'imp', jsonb_build_object('title', 'From Schoology', 'items', jsonb_build_array(
  jsonb_build_object('kind', 'page', 'title', 'Syllabus', 'body', '# Welcome', 'files', ids(:'f1')),
  jsonb_build_object('kind', 'work', 'title', 'Essay', 'body', 'Write', 'points', '50', 'links', '[{"url": "https://example.org"}]'::jsonb),
  jsonb_build_object('kind', 'quiz', 'title', 'Test 1', 'questions', '[{"kind": "true_false", "prompt": "Yes?", "answer": true}, {"kind": "choice", "prompt": "No key"}]'::jsonb),
  jsonb_build_object('kind', 'quiz', 'title', 'Test 2', 'questions', '[]'::jsonb)))) as r \gset
select t_ok(:'r'::jsonb -> 'added' @> '{"units": 1, "pages": 1, "work": 1, "quizzes": 1, "questions": 1}', 'A unit comes in with its page, work and quiz');
select t_ok(jsonb_array_length(:'r'::jsonb -> 'problems') = 2, 'and what couldn''t be used is named');
select t_ok((add_import_bank(:'imp', 'Schoology bank', '[{"kind": "essay", "prompt": "Why?"}, {"kind": "x"}]') ->> 'questions')::int = 1, 'A question bank comes to the teacher alone');
select who(:'TCH2');
select t_ok(not t_allowed(add_import_unit(:'imp', '{"items": []}')) and not t_allowed(finish_course_import(:'imp')) and not t_allowed(undo_course_import(:'imp')), 'Nobody else adds to it or undoes it');
select who(:'TCH');
select finish_course_import(:'imp') as f \gset
select t_ok(jsonb_array_length(:'f'::jsonb -> 'left_out') = 4 and :'f'::jsonb -> 'counts' ->> 'banks' = '1', 'Finished, it keeps the list of what didn''t come');
select t_ok(not t_allowed(start_course_import(:'cls', 'again.imscc', repeat('a', 64))), 'The same file isn''t brought in twice');
select who(:'SA');
select t_ok(class_page(:'cls')::text not like '%From Schoology%', 'Students see none of it until it is posted');
select who(:'TCH');
select id as essay from assignments where class = :'cls' and title = 'Essay' \gset
select publish_assignment(:'essay');
select undo_course_import(:'imp') as u \gset
select t_ok((:'u'::jsonb ->> 'work_kept')::int = 1 and (select count(*) from assignments where class = :'cls') = 3, 'Undone, the draft quiz is gone and the assignment already posted stays');
select t_ok(class_page(:'cls') -> 'units' -> 1 -> 'items' -> 0 ->> 'title' = 'Essay' and my_question_banks()::text not like '%Schoology bank%', 'on the page where it was');
select t_ok(t_allowed(start_course_import(:'cls', 'again.imscc', repeat('a', 64))), 'and the file can come in again');

-- Undo leaves what the teacher has rewritten since
select start_course_import(:'cls', 'second.imscc', repeat('b', 64)) ->> 'import' as imp2 \gset
select add_import_unit(:'imp2', jsonb_build_object('title', 'Second file', 'items', jsonb_build_array(
  jsonb_build_object('kind', 'work', 'title', 'Left alone', 'body', 'x', 'points', '10'), jsonb_build_object('kind', 'work', 'title', 'Rewrite me', 'body', 'x', 'points', '10'),
  jsonb_build_object('kind', 'quiz', 'title', 'Quiz to change', 'questions', '[{"kind": "true_false", "prompt": "Yes?", "answer": true}]'::jsonb),
  jsonb_build_object('kind', 'quiz', 'title', 'Quiz left alone', 'questions', '[{"kind": "true_false", "prompt": "Yes?", "answer": true}]'::jsonb))));
select finish_course_import(:'imp2');
select id as rw from assignments where class = :'cls' and title = 'Rewrite me' \gset
select id as rq from assignments where class = :'cls' and title = 'Quiz to change' \gset
select save_assignment(:'cls', 'Rewrite me', 'My own directions now', 'Daily work', 10, null, null, '{}', false, null, :'rw');
select save_quiz(:'cls', 'Quiz to change', '[{"id": "q1", "kind": "true_false", "prompt": "Really?", "answer": false}]', '{}', null, 'Assessments', null, null, false, :'rq');
select undo_course_import(:'imp2') as u \gset
select t_ok((:'u'::jsonb ->> 'work_kept')::int = 2 and (select array_agg(title order by title) from assignments where class = :'cls' and title in ('Left alone', 'Rewrite me', 'Quiz to change', 'Quiz left alone')) = array['Quiz to change', 'Rewrite me'],
  'Undo takes back what came in as it came, and leaves what Terry has rewritten');
