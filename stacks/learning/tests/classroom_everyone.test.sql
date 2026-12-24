-- fixture: none
-- Easy for everyone (0682): the words kept with a file, the check beside Save, what is left in a class and by campus, and reading
-- a quiz aloud. Who may see and change each.
\i stacks/learning/tests/classroom_setup.sql
create function pg_temp.rules(j jsonb) returns text language sql as $$ select coalesce(string_agg(x ->> 'rule', ',' order by o), '') from jsonb_array_elements(j -> 'findings') with ordinality z(x, o) $$;

-- ===== What the check finds in words =====
select t_ok(pg_temp.rules(check_class_words(:'cls', E'# One\n## Two\nRead [Fractions practice](https://a.example/x) and write.')) = '', 'A page in good order has nothing said about it');
select t_ok(pg_temp.rules(check_class_words(:'cls', 'Go [here](https://a.example/x), [click here!](https://a.example/y), or [este enlace](https://a.example/z).')) = 'link_here,link_here,link_here', 'A link called here, in English or Spanish');
select t_ok(pg_temp.rules(check_class_words(:'cls', 'See https://a.example/x and [www.a.example](https://a.example/).')) = 'link_bare,link_bare', 'A bare address, and one used as a link''s words');
select t_ok(pg_temp.rules(check_class_words(:'cls', E'# One\n## Two\n# Three\n### Four')) = 'heading', 'A heading that skips a level');
select t_ok(pg_temp.rules(check_class_words(:'cls', E'# One\n### Two')) = '', 'but not when nobody used the level between: the page closes that gap by itself');
select t_ok(pg_temp.rules(check_class_words(:'cls', 'PLEASE BRING YOUR SIGNED PERMISSION FORM TOMORROW')) = 'capitals' and pg_temp.rules(check_class_words(:'cls', 'NASA and the USA sent TEKS to STAAR')) = '', 'A long run of capitals, and not a few short names');
select t_ok(check_class_words(:'cls', E'# One\n## Two\n# Three\n### Four\n- PLEASE BRING YOUR SIGNED PERMISSION FORM. THANK YOU') ->> 'fixed' = E'# One\n## Two\n# Three\n## Four\n- Please bring your signed permission form. Thank you', 'It offers the same words with both put right');
select t_ok(check_class_words(:'cls', 'Go [here](https://a.example/x).') ->> 'fixed' is null, 'and nothing when only the teacher can say it better');
select t_ok(pg_temp.rules(check_class_words(:'cls', null, '[]', '[{"url":"https://a.example/x","label":"a.example/x"},{"url":"https://a.example/y","label":"Practice"}]')) = 'link_bare', 'A link beside the page is looked at too');
select t_ok(check_class_words(:'cls', repeat('A ', 200) || repeat('[', 5000)) ->> 'allowed' = 'true', 'Odd words don''t stop it');

-- ===== Words kept with a file =====
select put_file('map.jpg', 'map', 100, null, :'cls') as pic, put_file('talk.mp4', 'talk', 100, null, :'cls') as vid, put_file('sheet.pdf', 'sheet', 100, null, :'cls') as pdf, put_file('notes.docx', 'notes', 100, null, :'cls') as doc \gset
select t_ok(pg_temp.rules(check_class_words(:'cls', null, ids(:'pic', :'vid', :'pdf', :'doc'))) = 'picture,video,pdf_look', 'A picture and a video with no words, a PDF nobody has opened, and nothing about a Word file');
select save_class_item(:'cls', 'page', 'Where we live', null, 'Look at the map.', ids(:'pic', :'vid', :'pdf'), p_published => true) ->> 'id' as pg \gset
select save_assignment(:'cls', 'Map work', 'Color it in', null, 10, null, current_date + 3, '{}', true) ->> 'id' as w1 \gset
select t_ok(t_allowed(set_assignment_files(:'w1', ids(:'pic'))), 'The same picture goes with an assignment');
select t_ok(not t_allowed(save_file_words(:'pic', '  ')) and not t_allowed(save_file_words(:'vid', null, true)) and not t_allowed(save_file_words(:'pic', repeat('x', 501))), 'No empty words, a video is never decoration, and a picture''s words are short');
select t_ok(t_allowed(save_file_words(:'pic', 'A map of the four regions of Texas.')) and t_allowed(save_file_words(:'vid', repeat('word ', 1000))) and t_allowed(note_file_text(:'pdf', false)), 'Terry writes them, and the PDF turns out to be a picture of a page');
select t_ok(pg_temp.rules(check_class_words(:'cls', null, ids(:'pic', :'vid', :'pdf'))) = 'pdf', 'Only the PDF is left');
select who(:'SA');
select t_ok((select f ->> 'words' from jsonb_array_elements(class_page(:'cls') -> 'top' -> 0 -> 'files') f where f ->> 'id' = :'pic') = 'A map of the four regions of Texas.', 'Ava gets the words with the picture on the page');
select t_ok(my_work_detail(:'w1') -> 'assignment' -> 'files' -> 0 ->> 'words' = 'A map of the four regions of Texas.', 'and on the assignment');
select t_ok(not t_allowed(save_file_words(:'pic', 'Mine')) and not t_allowed(note_file_text(:'pdf', true)) and not t_allowed(check_class_words(:'cls', 'x')) and not t_allowed(fix_class_words('page', :'pg')), 'She can change none of it');
select who(:'GA');
select t_ok(family_work_detail(:'AVA', :'w1') -> 'assignment' -> 'files' -> 0 ->> 'words' ~ 'four regions' and family_screen(:'AVA', 'Work', :'w1')::text ~ 'four regions', 'Her parent gets them too, on both apps');
select t_ok(not t_allowed(save_file_words(:'pic', 'Mine')), 'and can''t change them');
select who(:'TCH2');
select t_ok(not t_allowed(save_file_words(:'pic', 'Mine')) and not t_allowed(check_class_words(:'cls', 'x', ids(:'pic'))) and not t_allowed(set_read_aloud(:'cls', :'AVA')), 'Nor can a teacher of another class');
select who(:'PRIN');
select t_ok(not t_allowed(save_file_words(:'pic', 'Mine')) and not t_allowed(fix_class_words('page', :'pg')), 'nor the principal');
-- What a student turned in is never looked over or described by anyone but its owner's teacher's own tools
select who(:'SA');
select put_file('mine.jpg', 'mine', 100, :'w1', null) as mine \gset
select who(:'TCH');
select t_ok(not t_allowed(save_file_words(:'mine', 'x')) and pg_temp.rules(check_class_words(:'cls', null, ids(:'mine'))) = '', 'A student''s own file has no words added to it, and the check says nothing about it');

-- ===== What is left in the class =====
select save_class_item(:'cls', 'page', 'Poem', null, E'# One\n## Two\n# Three\n### Four\nGo [here](https://a.example/x)', p_published => true) ->> 'id' as bad \gset
select shared_screen('learning', 'Easy for everyone') as s \gset
select t_ok(t_allowed(:'s'::jsonb) and :'s'::jsonb -> 'tiles' -> 0 ->> 'value' = '3' and :'s'::jsonb::text ~ 'PDFs that can''t be read aloud' and :'s'::jsonb::text ~ 'Links to reword', 'Terry''s list has the PDF, the link and the heading');
select t_ok(:'s'::jsonb::text !~* 'by campus', 'and no other campus''s counts');
select t_ok(t_allowed(fix_class_words('page', :'bad')) and (select i ->> 'body' from jsonb_array_elements(class_page(:'cls') -> 'top') i where i ->> 'id' = :'bad') ~ '## Four', 'One press puts the headings in order');
select t_ok(not t_allowed(fix_class_words('page', :'bad')) and not t_allowed(fix_class_words('nothing', :'bad')), 'and a second has nothing to do');
select t_ok(jsonb_path_exists(shared_screen('learning', 'Easy for everyone'), '$.sections[*].rows[*].actions[*] ? (@.call == "save_file_words")'), 'Words for the PDF can be added right there');
reset role; select to_fix as n1 from class_items where id = :'bad' \gset
select t_ok(:n1 = 1, 'The count kept with the page followed the change'); set role authenticated;

-- ===== By campus, with no names =====
select who(:'PRIN');
select shared_screen('learning', 'Easy for everyone') as s \gset
select t_ok(jsonb_array_length(jsonb_path_query_first(:'s', '$.sections[*] ? (@.title == "By campus").rows')) = 1 and :'s'::jsonb::text ~ '1 PDF' and :'s'::jsonb::text ~ '1 link or heading', 'The principal sees what is left at one campus');
select t_ok(:'s'::jsonb::text !~ 'Terry|Poem|sheet.pdf|Math', 'and no teacher, class, page or file');
select who(:'OTHER');
select t_ok(shared_screen('learning', 'Easy for everyone')::text !~ 'Riverbend', 'Another principal doesn''t see it');
select who(:'CNI');
select t_ok(shared_screen('learning', 'Easy for everyone')::text ~ 'Riverbend' and shared_screen('learning', 'Easy for everyone')::text !~ 'Terry|Poem', 'The curriculum office sees every campus, and no names');
select who(:'SA');
select t_ok(not t_allowed(shared_screen('learning', 'Easy for everyone')), 'A student has no such screen');
select who(:'GA');
select t_ok(not t_allowed(shared_screen('learning', 'Easy for everyone')), 'nor a parent');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'learning.access.view'), 'A leader''s reading is logged');
set role authenticated;

-- ===== Reading a quiz aloud =====
select who(:'TCH');
select save_quiz(:'cls', 'Reading check', jsonb_build_array(jsonb_build_object('kind', 'true_false', 'prompt', 'Slack means loose.', 'points', 1, 'answer', true, 'files', ids(:'pic'))), '{"attempts": 2, "read_aloud_off": true}', null, null, null, null, true) ->> 'id' as z \gset
select t_ok((quiz_editor(:'z') -> 'settings' ->> 'read_aloud_off')::boolean and not (preview_quiz(:'z') ->> 'read_aloud')::boolean, 'Terry turns reading aloud off for a quiz that tests reading');
select t_ok(t_allowed(set_read_aloud(:'cls', :'BO')) and not t_allowed(set_read_aloud(:'cls', '00000000-0000-0000-0000-000000000099')), 'Bo always has it');
select t_ok((select bool_or((s ->> 'read_aloud')::boolean) and not bool_and((s ->> 'read_aloud')::boolean) from jsonb_array_elements(quiz_results(:'z') -> 'students') s), 'and only his line says so');
select who(:'SA');
select t_ok(not (my_quiz(:'z') ->> 'read_aloud')::boolean and my_quiz(:'z')::text !~ 'Bo', 'Ava''s quiz isn''t read aloud, and says nothing of Bo');
select t_ok(start_quiz(:'z') -> 'attempt' -> 'questions' -> 0 -> 'files' -> 0 ->> 'words' ~ 'four regions', 'A picture in a question has its words all the same');
select who(:'SB');
select t_ok((my_quiz(:'z') ->> 'read_aloud')::boolean, 'Bo''s is');
select t_ok(not t_allowed(set_read_aloud(:'cls', :'BO', false)), 'A student doesn''t set it');
select who(:'TCH');
select t_ok(t_allowed(save_quiz(:'cls', 'Reading check', (select quiz_editor(:'z') -> 'items'), '{"attempts": 2}', null, null, null, null, true, :'z')) and (quiz_editor(:'z') -> 'settings' ->> 'read_aloud_off')::boolean, 'Saving from an app that doesn''t know about it leaves it as it was');

-- ===== A copied course keeps the words, and the quiz's choice =====
select who(:'PRIN');
select save_class('MATH3', 'RBE', '2026-27', '02', '2', 'terry@d.example') ->> 'id' as c2 \gset
select who(:'TCH');
select t_ok(t_allowed(copy_class(:'cls', :'c2')), 'Terry copies the course');
reset role;
select t_ok((select count(*) from learning_files where class = :'c2' and words ~ 'four regions') = 1 and (select has_text = false from learning_files where class = :'c2' and ext = 'pdf'), 'with its files'' words');
select t_ok((select bool_and(read_aloud_off) from quizzes z join assignments a on a.id = z.assignment where a.class = :'c2'), 'and its reading quiz still isn''t read aloud');
select t_ok(not has_table_privilege('authenticated', 'class_read_aloud', 'select') and not has_table_privilege('anon', 'class_read_aloud', 'select'), 'Nobody reads the list of who has it from the table');

-- ===== A district test: not read aloud in every class, and its directions are the office's =====
select set_config('k12.org', :'ORG', false);
select id as math from courses where code = 'MATH3' \gset
set role authenticated; select who(:'CNI');
select create_district_test('Reading test', :'math') as made \gset
select :'made'::jsonb ->> 'id' as dt, :'made'::jsonb ->> 'quiz' as dq \gset
reset role; select class as dcls from assignments where id = :'dq' \gset
set role authenticated; select who(:'CNI');
select save_quiz(:'dcls', 'Reading test', '[{"kind": "true_false", "prompt": "Yes?", "answer": true, "points": 1}]', '{"read_aloud_off": true}', E'### first\n\nREAD THIS CAREFULLY NOW', null, null, null, true, :'dq') ->> 'allowed' as x \gset
select save_district_test_days(:'dt', current_date - 1, '08:00', current_date + 5, '16:00');
select t_ok(t_allowed(give_district_test(:'dt')), 'A district reading test is given');
reset role; select c.assignment as copy_ from district_test_copies c where c.test = :'dt' and c.class = :'cls' \gset
select t_ok((select bool_and(z.read_aloud_off) from quizzes z join district_test_copies c on c.assignment = z.assignment where c.test = :'dt'), 'and is read aloud in no class');
update quizzes set read_aloud_off = false where assignment = :'dq'; select _district_sync(:'dq', false);
select t_ok((select not bool_or(z.read_aloud_off) from quizzes z join district_test_copies c on c.assignment = z.assignment where c.test = :'dt'), 'until the office changes its mind');
set role authenticated; select who(:'TCH');
select t_ok(fix_class_words('quiz', :'copy_') ->> 'reason' ~ 'district test', 'A teacher''s "Fix it" doesn''t change one class''s copy');
