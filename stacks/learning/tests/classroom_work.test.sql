-- fixture: none
-- Turning in files, photos and links, rubrics, comments on the work, sending it back, and who may open what (0400).
\i stacks/learning/tests/classroom_setup.sql
select save_assignment(:'cls', 'Fractions poster', 'Draw it', 'Daily work', 20, null, current_date + 3, array[:'s1']::uuid[], true) ->> 'id' as a1 \gset

-- ===== Files =====
select who(:'SA');
select t_ok(not t_allowed(learning_file_path('run.exe', repeat('a', 64), 100, :'a1')), 'A program can''t be turned in');
select t_ok(not t_allowed(learning_file_path('page.html', repeat('a', 64), 100, :'a1')), 'nor a web page');
select t_ok(not t_allowed(learning_file_path('big.mp4', repeat('a', 64), 27 * 1048576, :'a1')), 'nor a file over the district''s limit (25 MB)');
select t_ok(not t_allowed(learning_file_path('x.pdf', 'nothash', 100, :'a1')), 'nor one without its hash');
select learning_file_path('Photo.JPEG', repeat('a', 64), 2000, :'a1') ->> 'path' as p1 \gset
select t_ok(:'p1' = concat_ws('/', :'ORG', :'cls', 'work', :'a1', :'AVA', repeat('a', 64) || '.jpg'), 'The server names the place: district, class, assignment, student');
select t_ok(not t_allowed(add_learning_file(:'p1', 'Photo.JPEG', 2000)), 'A file that was never stored isn''t recorded');
insert into storage.objects (bucket_id, name) values ('learning-files', :'p1');
select add_learning_file(:'p1', 'Photo.JPEG', 2000) -> 'file' ->> 'id' as f1 \gset
select t_ok(:'f1' is not null, 'Stored, it is');
select t_ok(t_error(format($$insert into storage.objects (bucket_id, name) values ('learning-files', %L)$$, replace(:'p1', :'AVA', :'BO'))) is not null, 'Ava can''t store a file in Bo''s work');
select t_ok(t_error(format($$insert into storage.objects (bucket_id, name) values ('learning-files', %L)$$, concat_ws('/', :'ORG', :'cls', 'shared', repeat('c', 64) || '.pdf'))) is not null, 'or in the class''s files');
select t_ok(not t_allowed(learning_file_path('x.pdf', repeat('a', 64), 100, null, :'cls')), 'and isn''t given a place there');

-- ===== Turning in =====
select t_ok(t_allowed(save_draft(:'a1', 'Started', ids(:'f1'))), 'She saves a draft with the photo');
select t_ok(not t_allowed(submit_work(:'a1', null, null, '[{"url": "javascript:alert(1)"}]')), 'A link has to be a web address');
select submit_work(:'a1', 'My poster', null, '[{"url": "https://example.org/poster", "label": "Poster online"}]', 'The blue part is one half') as sub \gset
select t_ok(:'sub'::jsonb -> 'files' = '["Photo.JPEG"]' and :'sub'::jsonb -> 'links' = '["Poster online"]' and (:'sub'::jsonb ->> 'attempt')::int = 1, 'She turns in words, the photo from her draft and a link, and the receipt names them');
select t_ok(not t_allowed(submit_work(:'a1', 'Again')), 'Turned in is turned in: take it back first');
select t_ok(not t_allowed(save_draft(:'a1', 'Changed')), 'and a draft can''t change it');
select my_work_detail(:'a1') as d \gset
select t_ok((:'d'::jsonb ->> 'can_take_back')::boolean and not (:'d'::jsonb ->> 'can_turn_in')::boolean and :'d'::jsonb -> 'work' -> 'files' -> 0 ->> 'path' = :'p1', 'Her page shows it and lets her take it back');
select who(:'SB');
select t_ok(not learning_file_access(:'p1', false), 'Bo can''t open Ava''s photo');
select t_ok((select count(*) from storage.objects) = 0, 'and storage shows him nothing');
select t_ok(not t_allowed(submit_work(:'a1', null, ids(:'f1'))), 'or turn it in as his');
select who(:'TCH2');
select t_ok(not learning_file_access(:'p1', false) and not t_allowed(student_work(:'a1', :'AVA')) and not t_allowed(grading_desk(:'a1')), 'A teacher who doesn''t teach the class sees none of it');
select who(:'OTHER');
select t_ok(not t_allowed(grading_desk(:'a1')), 'nor another campus''s principal');
select who(:'GB');
select t_ok(not learning_file_access(:'p1', false) and not t_allowed(family_work_detail(:'AVA', :'a1')), 'nor another student''s parent');
select who(:'PRIN');
select t_ok(t_allowed(student_work(:'a1', :'AVA')) and learning_file_access(:'p1', false), 'The campus''s principal may read it');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'learning.work.view' and actor = :'PRIN'), 'and that is logged');
set role authenticated;
select t_ok(not t_allowed(add_work_comment(:'a1', :'AVA', 'Hm')) and not t_allowed(return_work(:'a1', :'AVA', 'Fix')) and not t_allowed(grade_work(:'a1', :'AVA', 10)), 'but not comment, send back or grade');

-- ===== Rubrics =====
select who(:'TCH');
select t_ok(not t_allowed(save_rubric('Empty', '[]')) and not t_allowed(save_rubric('One level', '[{"title": "Clear", "levels": [{"points": 4}]}]')), 'A rubric has rows, and each row has levels');
select t_ok(not t_allowed(save_rubric('Twice', '[{"title": "Clear", "levels": [{"points": 4}, {"points": 4}]}]')), 'with different points');
select save_rubric('Poster', jsonb_build_array(
  jsonb_build_object('title', 'Shows the fraction', 'standard', :'s2', 'levels', '[{"points": 1, "label": "Starting"}, {"points": 4, "label": "Got it"}, {"points": 2, "label": "Close"}]'::jsonb),
  jsonb_build_object('title', 'Neat and labeled', 'levels', '[{"points": 4}, {"points": 0}]'::jsonb))) ->> 'id' as r1 \gset
select t_ok(my_rubrics() -> 'rubrics' -> 0 ->> 'points' = '8' and my_rubrics() -> 'rubrics' -> 0 -> 'criteria' -> 0 -> 'levels' -> 0 ->> 'label' = 'Got it', 'Saved, best level first, worth 8');
select who(:'TCH2');
select t_ok(jsonb_array_length(my_rubrics() -> 'rubrics') = 0, 'Another teacher sees it only if it is shared');
select t_ok(not t_allowed(save_rubric('Mine now', '[{"title": "a", "levels": [{"points": 1}, {"points": 0}]}]', false, :'r1')), 'and never changes it');
select who(:'SA');
select t_ok(not t_allowed(my_rubrics()), 'Students don''t open the rubric list');
select who(:'TCH');
select t_ok(t_allowed(set_assignment_rubric(:'a1', :'r1')), 'Terry puts it on the poster');
select save_rubric('Poster', '[{"id": "r101", "title": "Changed", "levels": [{"points": 1}, {"points": 0}]}]', true, :'r1');
select grading_desk(:'a1') as g \gset
select t_ok(:'g'::jsonb -> 'assignment' -> 'rubric' -> 0 ->> 'title' = 'Shows the fraction', 'Changing the rubric later doesn''t change the assignment''s copy');
select t_ok(jsonb_array_length(:'g'::jsonb -> 'students') = 2 and :'g'::jsonb -> 'students' -> 0 ->> 'state' = 'submitted' and :'g'::jsonb -> 'students' -> 1 ->> 'state' = 'not_started', 'The grading screen lists everyone and where they stand');
select t_ok(not t_allowed(grade_work(:'a1', :'AVA', null, null, '{}', false, false, '{"r101": {"points": 4}}')), 'Every row needs a level');
select t_ok(not t_allowed(grade_work(:'a1', :'AVA', null, null, '{}', false, false, '{"r101": {"points": 3}, "r102": {"points": 4}}')), 'one the rubric has');

-- ===== Comments, and sending it back =====
select add_work_comment(:'a1', :'AVA', 'Label this half', :'f1', 1, 0.4, 0.25, true) as c \gset
select t_ok((:'c'::jsonb ->> 'allowed')::boolean, 'Terry pins a comment to a spot on the photo');
select t_ok(not t_allowed(add_work_comment(:'a1', :'BO', 'x', :'f1')), 'A comment goes only on that student''s file');
select t_ok((grading_desk(:'a1') -> 'saved_comments' -> 0 ->> 'body') = 'Label this half', 'and keeps it to use again');
select who(:'SA');
select t_ok(my_work_detail(:'a1') -> 'comments' = '[]', 'Ava doesn''t see it until it is graded or sent back');
select who(:'TCH');
select t_ok(not t_allowed(return_work(:'a1', :'AVA', '')) and not t_allowed(return_work(:'a1', :'BO', 'Fix')), 'Sending back says what to fix, on work that was turned in');
select t_ok(t_allowed(return_work(:'a1', :'AVA', 'Label both halves')), 'Terry sends it back');
select who(:'SA');
select my_work_detail(:'a1') as d \gset
select t_ok(:'d'::jsonb ->> 'state' = 'returned' and :'d'::jsonb -> 'work' ->> 'returned_note' = 'Label both halves' and :'d'::jsonb -> 'comments' -> 0 ->> 'body' = 'Label this half' and (:'d'::jsonb ->> 'can_turn_in')::boolean, 'Ava sees what to fix, and can');
select t_ok((select w ->> 'state' from jsonb_array_elements(my_todo() -> 'todo') w) = 'returned', 'and it is back on her list');
select put_file('poster2.png', 'poster2', 3000, :'a1', null) as f2 \gset
select t_ok((submit_work(:'a1', null, ids(:'f2')) ->> 'attempt')::int = 2, 'She turns in a second try');
select t_ok(jsonb_array_length(my_work_detail(:'a1') -> 'history') = 2 and my_work_detail(:'a1') -> 'history' -> 1 -> 'files' -> 0 ->> 'name' = 'Photo.JPEG', 'and the first is kept');

-- ===== Grading with the rubric =====
select who(:'TCH');
select t_ok((grade_work(:'a1', :'AVA', null, 'Better', '{}', false, false, '{"r101": {"points": 2, "note": "Almost"}, "r102": {"points": 4}}') ->> 'score')::numeric = 15, 'The rubric gives the score: 6 of 8 is 15 of 20');
select t_ok((student_work(:'a1', :'AVA') -> 'grade' -> 'levels' ->> :'s2') = '2', 'A row tied to a TEKS is evidence on it (2 of 4 points, level 2)');
select t_ok(not t_allowed(set_assignment_rubric(:'a1', null)), 'Once work is scored with it, the rubric stays');
select who(:'SA');
select my_work_detail(:'a1') as d \gset
select t_ok(:'d'::jsonb ->> 'state' = 'graded' and :'d'::jsonb -> 'grade' -> 'rubric' -> 'r101' ->> 'note' = 'Almost' and not (:'d'::jsonb ->> 'can_turn_in')::boolean, 'Ava sees her score, the row and the note');
select t_ok(not t_allowed(submit_work(:'a1', 'Sneaking in more')), 'Graded work isn''t turned in again unless the teacher sends it back');
select t_ok(not t_allowed(save_draft(:'a1', 'Changing what was graded')) and my_work_detail(:'a1')::text not like '%Changing what%', 'nor changed under the grade');
select t_ok(not learning_file_access(concat_ws('/', :'ORG', repeat('-', 36), 'shared', repeat('a', 64) || '.pdf'), false), 'A made-up place for a file is a plain no');
select who(:'GA');
select t_ok(family_work_detail(:'AVA', :'a1') -> 'grade' ->> 'score' = '15.00' and learning_file_access(:'p1', false), 'and so does her parent, with the files');
select who(:'TCH');
select return_work(:'a1', :'AVA', 'One more time', current_date + 5);
select t_ok((class_gradebook(:'cls') -> 'students' -> 0 ->> 'average')::numeric = 75, 'The grade stays in her average while she fixes it');
select who(:'SA');
select submit_work(:'a1', 'Third');
select who(:'TCH');
select t_ok((class_gradebook(:'cls') -> 'students' -> 0 -> 'work' -> :'a1' ->> 'state') = 'submitted', 'The new try waits for the teacher');
select t_ok((class_gradebook(:'cls') -> 'students' -> 0 ->> 'average')::numeric = 75, 'and the old grade still counts until it is scored');

-- ===== A column of scores =====
select t_ok((enter_scores(:'a1', jsonb_build_array(jsonb_build_object('student', :'AVA', 'score', '18'), jsonb_build_object('student', :'BO', 'score', ''))) ->> 'saved')::int = 1, 'A column of scores saves what was typed and leaves blanks alone');
select t_ok((student_work(:'a1', :'AVA') -> 'grade' ->> 'feedback') = 'Better' and student_work(:'a1', :'AVA') -> 'grade' -> 'rubric' <> '{}', 'and keeps the feedback and the rubric');
select t_ok(jsonb_array_length(enter_scores(:'a1', jsonb_build_array(jsonb_build_object('student', :'BO', 'score', '99'))) -> 'problems') = 1, 'A score that can''t be is named');

reset role; select t_ok(_web_links('[{"url": "https://example.org?doc=1"}, {"url": "https://example.org#top"}]') is not null and _web_links('[{"url": "javascript:x"}]') is null, 'A link may go straight to a question mark'); set role authenticated;

-- ===== Held grades =====
reset role; update settings set value = '"manual"' where key = 'lms_grade_release'; set role authenticated;
select save_assignment(:'cls', 'Held', null, 'Daily work', 10, null, current_date + 3, '{}', true) ->> 'id' as a2 \gset
select who(:'SB'); select submit_work(:'a2', 'Done');
select who(:'TCH'); select add_work_comment(:'a2', :'BO', 'Secret until released'); select grade_work(:'a2', :'BO', 9, 'Good');
select who(:'SB');
select t_ok(my_work_detail(:'a2') -> 'grade' = 'null' and my_work_detail(:'a2') -> 'comments' = '[]' and my_work_detail(:'a2') ->> 'state' = 'submitted', 'A held grade, its feedback and its comments stay hidden');
select who(:'TCH'); select release_grades(:'a2');
select who(:'SB');
select t_ok(my_work_detail(:'a2') -> 'grade' ->> 'score' = '9.00' and jsonb_array_length(my_work_detail(:'a2') -> 'comments') = 1, 'until the teacher releases them');

-- ===== Nobody reads the tables =====
select t_ok(t_error('select * from learning_files') is not null and t_error('select * from work_comments') is not null and t_error('select * from submission_versions') is not null and t_error('select * from rubrics') is not null, 'Files, comments, tries and rubrics are read only through the server');
