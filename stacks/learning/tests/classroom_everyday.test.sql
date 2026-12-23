-- fixture: none
-- Everyday grading (0590 to 0593): work for chosen students, steps that open one after another, the lowest scores left out,
-- the late rule, letters, a teacher's voice and a teacher's pen, and who may see each.
\i stacks/learning/tests/classroom_setup.sql
reset role;
create function pg_temp.set_to(p_key text, p_value jsonb) returns void language sql security definer as $$ update settings set value = p_value where key = p_key $$;
set role authenticated;

-- ===== Work for chosen students =====
select save_assignment(:'cls', 'Extra practice', 'For two', 'Daily work', 10, null, current_date - 3, '{}', false) ->> 'id' as x1 \gset
select t_ok(not t_allowed(set_assignment_students(:'x1', '{}')) and not t_allowed(set_assignment_students(:'x1', array['00000000-0000-0000-0000-000000000099']::uuid[])), 'Someone has to get it, and only the class''s own students');
select t_ok((set_assignment_students(:'x1', array[:'AVA']::uuid[]) ->> 'students')::int = 1 and t_allowed(publish_assignment(:'x1')), 'Terry gives it to Ava alone and posts it');
select g as gb from class_gradebook(:'cls') g \gset
select t_ok((:'gb'::jsonb -> 'assignments' -> 0 ->> 'only_some')::boolean and :'gb'::jsonb -> 'assignments' -> 0 -> 'for' = jsonb_build_array(:'AVA'), 'The gradebook says who it is for');
select t_ok((select s -> 'work' -> :'x1' ->> 'state' from jsonb_array_elements(:'gb'::jsonb -> 'students') s where s ->> 'id' = :'AVA') = 'missing'
   and (select s -> 'work' -> :'x1' from jsonb_array_elements(:'gb'::jsonb -> 'students') s where s ->> 'id' = :'BO') is null, 'It is missing for Ava, and nothing at all for Bo');
select t_ok(jsonb_array_length(grading_desk(:'x1') -> 'students') = 1 and (my_grading_queue() -> 'work' -> 0 ->> 'students')::int = 1, 'Only she is on its list');
select t_ok(not t_allowed(grade_work(:'x1', :'BO', 5)) and not t_allowed(set_override(:'x1', :'BO', now())), 'Bo can''t be given a grade or a date on it');
select t_ok(not t_allowed(enter_scores(:'x1', jsonb_build_array(jsonb_build_object('student', :'BO', 'score', 5)))) or jsonb_array_length(enter_scores(:'x1', jsonb_build_array(jsonb_build_object('student', :'BO', 'score', 5))) -> 'problems') = 1, 'nor through a column of scores');
select who(:'SB');
select t_ok(not t_allowed(my_work_detail(:'x1')) and not t_allowed(submit_work(:'x1', 'hi')) and (select count(*) from assignments where id = :'x1') = 0, 'Bo can''t open it, turn it in, or find it in the table');
select t_ok(my_todo()::text !~ 'Extra practice' and class_page(:'cls')::text !~ 'Extra practice', 'and it is on no list of his');
select who(:'GB');
select t_ok(not t_allowed(family_work_detail(:'BO', :'x1')) and family_grades(:'BO')::text !~ 'Extra practice', 'nor on his parent''s');
select who(:'SA');
select t_ok(my_todo()::text ~ 'Extra practice' and t_allowed(submit_work(:'x1', 'Done')), 'Ava has it and turns it in');
select who(:'TCH');
select t_ok(set_assignment_students(:'x1', array[:'BO']::uuid[]) ->> 'reason' ~ 'Ava Sample already turned this in', 'Work she turned in can''t be taken from her');
select who(:'TCH2');
select t_ok(not t_allowed(set_assignment_students(:'x1')), 'Another teacher doesn''t choose');
select who(:'TCH');
select t_ok((set_assignment_students(:'x1') ->> 'everyone')::boolean and jsonb_array_length(grading_desk(:'x1') -> 'students') = 2, 'Then he gives it to everyone');
select t_ok(t_allowed(set_assignment_students(:'x1', array[:'AVA']::uuid[])), 'and back to Ava');

-- ===== One step after another =====
select save_unit(:'cls', 'Fractions', null, true) ->> 'id' as u1 \gset
select save_unit(:'cls', 'Decimals', null, true) ->> 'id' as u2 \gset
select save_class_item(:'cls', 'page', 'Read this', :'u1', 'Words to read', p_published => true) ->> 'id' as i1 \gset
select save_assignment(:'cls', 'Check', 'Six problems', 'Daily work', 20, null, current_date - 1, '{}', true) ->> 'id' as w1 \gset
select save_class_item(:'cls', 'work', null, :'u1', p_assignment => :'w1') ->> 'id' as i2 \gset
select put_file('answers.pdf', 'answers', 100, null, :'cls') as f1 \gset
select save_class_item(:'cls', 'page', 'Go further', :'u2', 'Secret words', ids(:'f1'), p_published => true) ->> 'id' as i3 \gset
select t_ok(t_allowed(set_next_step(:'i2', null, :'i1')) and t_allowed(set_next_step(null, :'u2', :'i2', 70)), 'The check waits for the page, and the next unit for 70% on the check');
select t_ok(set_next_step(:'i1', null, :'i2') ->> 'reason' ~ 'waiting for itself' and set_next_step(:'i1', null, :'i3') ->> 'reason' ~ 'waiting for itself', 'A step can''t wait for itself, however long the way round');
select t_ok(not t_allowed(set_next_step(:'i3', null, :'i1', 50)) and not t_allowed(set_next_step(:'i3', null, :'i2', 101)) and not t_allowed(set_next_step(:'i3', :'u1', :'i2')), 'A page has no score, a score is out of 100, and it is one thing or one unit');
select t_ok(not t_allowed(arrange_class_page(:'cls', null, jsonb_build_array(jsonb_build_object('id', :'i2', 'unit', :'u2')))) and (select count(*) from jsonb_array_elements(class_page(:'cls') -> 'units' -> 0 -> 'items')) = 2,
   'The check can''t be moved into the unit that waits for it, and nothing moved');
select t_ok(not t_allowed(save_class_item(:'cls', 'work', null, :'u2', p_assignment => :'w1', p_id => :'i2')), 'not by editing it either');
select t_ok(class_page(:'cls') -> 'units' -> 1 -> 'after' ->> 'title' = 'Check' and (class_page(:'cls') -> 'units' -> 1 -> 'after' ->> 'percent')::numeric = 70 and class_page(:'cls') -> 'units' -> 0 -> 'items' -> 1 -> 'after' ->> 'title' = 'Read this', 'The teacher sees what waits for what');
select t_ok((who_waits(:'i2') ->> 'after_title') = 'Read this' and jsonb_array_length(who_waits(:'i2') -> 'waiting') = 2, 'and who is waiting');
select who(:'SA');
select class_page(:'cls') -> 'units' as us \gset
select t_ok(:'us'::jsonb -> 0 -> 'items' -> 1 -> 'waits' ->> 'reason' = 'Opens when you mark "Read this" as done.' and :'us'::jsonb -> 1 -> 'waits' ->> 'reason' = 'Opens when you score at least 70% on "Check".', 'Ava is told what opens each one');
select t_ok(:'us'::text !~ 'Secret words|answers.pdf' and not (:'us'::jsonb -> 1 -> 'items' -> 0 ->> 'open')::boolean, 'and sees nothing that is still closed');
select t_ok((my_work_detail(:'w1') ->> 'waits')::boolean and my_work_detail(:'w1') ->> 'reason' ~ 'Read this' and not t_allowed(submit_work(:'w1', 'x')) and (select count(*) from assignments where id = :'w1') = 0, 'The check itself is closed to her');
reset role; select path as p1 from learning_files where id = :'f1' \gset
set role authenticated;
select t_ok(not learning_file_access(:'p1', false), 'and so is the closed page''s file');
select t_ok(my_todo()::text !~ '"Check"' and (select w ->> 'state' from jsonb_array_elements(student_home() -> 'classes' -> 0 -> 'work') w where w ->> 'title' = 'Check') = 'not_open', 'Past due and still closed is not open yet, never missing');
select t_ok(not t_allowed(mark_item_done(:'i3')) and not t_allowed(mark_item_done(:'i2')), 'She can''t mark something closed done, or work');
select t_ok(t_allowed(mark_item_done(:'i1')), 'She marks the page done');
select t_ok(t_allowed(my_work_detail(:'w1')) and my_todo()::text ~ '"Check"', 'and the check opens');
select t_ok(t_allowed(submit_work(:'w1', 'My answers')) and t_allowed(mark_item_done(:'i1', false)), 'She turns it in');
select t_ok(t_allowed(my_work_detail(:'w1')), 'Work she has started stays open, even if she takes the mark back');
select who(:'GA');
select t_ok(family_class_page(:'AVA', :'cls') -> 'units' = '[]', 'The family doesn''t see a page the teacher hasn''t shared');
select who(:'TCH');
select save_class_page(:'cls', null, true);
select who(:'GA');
select t_ok(family_class_page(:'AVA', :'cls') -> 'units' -> 1 -> 'waits' ->> 'reason' ~ '70%' and family_class_page(:'AVA', :'cls')::text !~ 'Secret words', 'Shared, they see the same steps and nothing closed');
select who(:'TCH');
select t_ok(t_allowed(grade_work(:'w1', :'AVA', 13)), 'She gets 13 of 20');
select who(:'SA');
select t_ok(class_page(:'cls') -> 'units' -> 1 -> 'waits' ->> 'reason' ~ '70%', '65% opens nothing');
select who(:'TCH');
select pg_temp.set_to('lms_grade_release', '"manual"');
select grade_work(:'w1', :'BO', 19);
select who(:'SB');
select t_ok(class_page(:'cls') -> 'units' -> 1 -> 'waits' ->> 'reason' ~ '70%', 'A grade that isn''t out yet opens nothing, so the page doesn''t give it away');
select who(:'TCH');
select release_grades(:'w1');
select pg_temp.set_to('lms_grade_release', '"on_grade"');
select who(:'SB');
select t_ok(class_page(:'cls') -> 'units' -> 1 -> 'waits' = 'null' and class_page(:'cls')::text ~ 'Secret words' and learning_file_access(:'p1', false), 'Out, his 95% opens the next unit and its file');
select who(:'TCH');
select t_ok(jsonb_array_length(who_waits(null, :'u2') -> 'waiting') = 1 and (who_waits(null, :'u2') -> 'waiting' -> 0 ->> 'score')::numeric = 65 and t_allowed(let_student_on(:'i2', :'AVA')), 'He lets Ava go on without the score');
select who(:'SA');
select t_ok(class_page(:'cls') -> 'units' -> 1 -> 'waits' = 'null', 'and it opens for her');
select t_ok(not t_allowed(let_student_on(:'i2', :'AVA')) and not t_allowed(who_waits(:'i2')) and not t_allowed(set_next_step(:'i3')), 'A student lets no one on');
select who(:'TCH');
select t_ok(t_allowed(let_student_on(:'i2', :'AVA', false)) and t_allowed(set_next_step(null, :'u2')), 'He takes it back, then the step itself');
-- A step on work that isn't theirs
select t_ok(t_allowed(set_next_step(null, :'u2', (save_class_item(:'cls', 'work', null, :'u1', p_assignment => :'x1') ->> 'id')::uuid)), 'A unit waits for work only Ava has');
select who(:'SB');
select t_ok(class_page(:'cls') -> 'units' -> 1 -> 'waits' = 'null', 'which holds Bo back from nothing');
-- A quiz as a step
select who(:'TCH');
select save_quiz(:'cls', 'Exit quiz', '[{"id": "q1", "kind": "true_false", "prompt": "1/2 = 0.5", "answer": "true", "points": 10}]', '{}', null, 'Daily work', 10, current_date + 5, true) ->> 'id' as q1 \gset
select t_ok(:'q1' is not null and t_allowed(set_next_step((save_class_item(:'cls', 'work', null, :'u1', p_assignment => :'q1') ->> 'id')::uuid, null, :'i1')) and t_allowed(set_assignment_students(:'q1', array[:'AVA']::uuid[])), 'A quiz can wait, and be for some');
select who(:'SA');
select t_ok((my_quiz(:'q1') ->> 'waits')::boolean and (start_quiz(:'q1') ->> 'waits')::boolean, 'It doesn''t start before its step');
select mark_item_done(:'i1');
select t_ok(t_allowed(start_quiz(:'q1')), 'and then it does');
select who(:'SB');
select t_ok(not t_allowed(my_quiz(:'q1')) and not t_allowed(start_quiz(:'q1')), 'Bo doesn''t have it');
select who(:'TCH');
select t_ok(jsonb_array_length(quiz_results(:'q1') -> 'students') = 1 and set_assignment_students(:'q1', array[:'BO']::uuid[]) ->> 'reason' ~ 'Ava', 'and she has started it, so it stays hers');
reset role; delete from quiz_attempts; delete from submissions where assignment = :'q1'; delete from class_items where assignment = :'q1'; delete from assignment_students where assignment = :'q1'; delete from quizzes; delete from assignments where id = :'q1';
set role authenticated;

-- ===== The lowest left out =====
select who(:'TCH');
select save_assignment(:'cls', 'P2', null, 'Daily work', 10, null, current_date + 3, '{}', true) ->> 'id' as p2 \gset
select save_assignment(:'cls', 'P3', null, 'Daily work', 10, null, current_date + 4, '{}', true) ->> 'id' as p3 \gset
select grade_work(:'x1', :'AVA', 2), grade_work(:'p2', :'AVA', 9);
create function pg_temp.one(p_student text, p_what text) returns text language sql as $$ select s ->> p_what from jsonb_array_elements(class_gradebook((select id from classes limit 1)) -> 'students') s where s ->> 'id' = p_student $$;
select t_ok(pg_temp.one(:'AVA', 'average') = '60.0', '2 of 10, 13 of 20 and 9 of 10 is 60%');
select id as cat from grading_categories where class = :'cls' and name = 'Daily work' \gset
select t_ok(not t_allowed(set_drop_lowest(:'cat', 11)) and not t_allowed(set_drop_lowest(:'cat', null)) and t_allowed(set_drop_lowest(:'cat', 1)), 'He leaves out the lowest one');
select t_ok(pg_temp.one(:'AVA', 'average') = '73.3' and pg_temp.one(:'AVA', 'dropped')::jsonb = jsonb_build_array(:'x1'), 'and the 2 no longer counts: 22 of 30');
select t_ok(pg_temp.one(:'BO', 'average') = '95.0' and pg_temp.one(:'BO', 'dropped') = '[]', 'Bo''s only score always counts');
select t_allowed(set_drop_lowest(:'cat', 10));
select t_ok(pg_temp.one(:'AVA', 'average') = '90.0', 'However many are left out, the best one stays');
select set_drop_lowest(:'cat', 1), grade_work(:'x1', :'AVA', p_excused => true);
select t_ok(pg_temp.one(:'AVA', 'average') = '90.0' and pg_temp.one(:'AVA', 'dropped')::jsonb = jsonb_build_array(:'w1'), 'Excused work isn''t what gets left out');
select grade_work(:'x1', :'AVA', 2);
select who(:'GA');
select t_ok((select (w ->> 'dropped')::boolean from jsonb_array_elements(family_grades(:'AVA') -> 'classes' -> 0 -> 'work') w where w ->> 'title' = 'Extra practice')
   and family_grades(:'AVA') -> 'classes' -> 0 -> 'leaves_out' -> 0 ->> 'category' = 'Daily work' and (family_work_detail(:'AVA', :'x1') -> 'grade' ->> 'dropped')::boolean, 'Her family sees which one, and the rule');
select t_ok(not t_allowed(set_drop_lowest(:'cat', 0)), 'and can''t change it');
select who(:'PRIN');
select t_ok(not t_allowed(set_drop_lowest(:'cat', 0)), 'nor can the principal, who only reads');
select who(:'TCH');
select set_drop_lowest(:'cat', 0);

-- ===== Late work =====
select t_ok(class_gradebook(:'cls') -> 'late_rule' = 'null' and (grade_work(:'w1', :'AVA', 13) ->> 'late_percent')::numeric = 0, 'No rule, nothing off');
select pg_temp.set_to('lms_late_percent_per_day', '10'), pg_temp.set_to('lms_late_percent_most', '30');
select t_ok(pg_temp.one(:'AVA', 'average') = '60.0', 'Turning the rule on changes no grade already given');
reset role;
update submissions set late = true, submitted_at = _due_for(:'w1', :'AVA') + interval '30 hours', late_at = _due_for(:'w1', :'AVA') + interval '30 hours' where assignment = :'w1' and student = :'AVA';
set role authenticated;
select t_ok((student_work(:'w1', :'AVA') ->> 'late_off')::numeric = 20, 'A day and a bit late is two days: he is told before he saves');
select grade_work(:'w1', :'AVA', 18) as g1 \gset
select t_ok((:'g1'::jsonb ->> 'score')::numeric = 18 and (:'g1'::jsonb ->> 'counts')::numeric = 14 and (:'g1'::jsonb ->> 'late_percent')::numeric = 20, 'He gives 18 and it counts 14, with 20% of the 20 points off');
select t_ok(pg_temp.one(:'AVA', 'average') = '62.5' and (select s -> 'work' -> :'w1' ->> 'counts' from jsonb_array_elements(class_gradebook(:'cls') -> 'students') s where s ->> 'id' = :'AVA') = '14.00', 'in the average too: 25 of 40');
select who(:'SA');
select t_ok((my_work_detail(:'w1') -> 'grade' ->> 'score')::numeric = 18 and (my_work_detail(:'w1') -> 'grade' ->> 'counts')::numeric = 14 and my_work_detail(:'w1') -> 'late_off' = 'null', 'She sees the score she earned and what it counts');
select t_ok(not t_allowed(waive_late(:'w1', :'AVA')), 'She can''t waive it');
select who(:'TCH');
select t_ok((waive_late(:'w1', :'AVA') ->> 'counts')::numeric = 18 and (grade_work(:'w1', :'AVA', 17) ->> 'counts')::numeric = 17, 'He takes nothing off, and it stays that way when he grades again');
select t_ok((waive_late(:'w1', :'AVA', false) ->> 'counts')::numeric = 13, 'until he puts the rule back');
reset role;
update submissions set late_at = _due_for(:'w1', :'AVA') + interval '9 days' where assignment = :'w1' and student = :'AVA';
set role authenticated;
select t_ok((grade_work(:'w1', :'AVA', 18) ->> 'late_percent')::numeric = 30 and (grade_work(:'w1', :'AVA', 3) ->> 'counts')::numeric = 0, 'Never more than the most, and never below zero');
select t_ok(t_allowed(return_work(:'w1', :'AVA', 'Fix 3', current_date + 20)) and (grade_work(:'w1', :'AVA', 18) ->> 'late_percent')::numeric = 0, 'A new date that covers it takes nothing off');
select t_ok((grade_work(:'p2', :'AVA', 9) ->> 'late_percent')::numeric = 0, 'Work never turned in online is never late here');
select t_ok((grade_work(:'w1', :'AVA', p_excused => true) ->> 'late_percent')::numeric = 0, 'nor is excused work');
select pg_temp.set_to('lms_late_percent_per_day', '0');

-- ===== Letters =====
select t_ok(pg_temp.one(:'BO', 'letter') is null and class_gradebook(:'cls') -> 'letters' = 'null', 'No letters until the district says so');
reset role;
select t_ok(_letters('A 90, B 80, C 75, D 70, F 0') -> 2 ->> 'letter' = 'C' and _letters('A+ 97, A 90, F 0') is not null, 'A scale reads as written');
select t_ok(_letters('A 90, B 95, F 0') is null and _letters('A 90, B 80') is null and _letters('A 90, a 80, F 0') is null and _letters('90 A, 0 F') is null and _letters('A 190, F 0') is null and _letters('') is null, 'and one that can''t be right doesn''t');
set role authenticated;
select who(:'CNI');
select t_ok(set_setting('lms_letter_scale', '"A 90, B 95, F 0"') ->> 'reason' ~ 'highest first', 'The district''s curriculum office is told how to write it');
select t_ok(t_allowed(set_setting('lms_letter_scale', '"A 90, B 80, C 75, D 70, F 0"')), 'and sets it');
select who(:'TCH');
select t_ok(pg_temp.one(:'BO', 'letter') = 'A', '95 is an A');
select who(:'GB');
select t_ok(family_grades(:'BO') -> 'classes' -> 0 ->> 'letter' = 'A', 'on his family''s page too');
select who(:'CNI');
select t_ok(t_allowed(set_setting('lms_letter_scale', '"OFF"')), 'Off again, however it is typed');

-- ===== A teacher's voice =====
select who(:'TCH');
select voice_comment_path(:'w1', :'AVA', 'm4a', repeat('d', 64), 9000) as vp \gset
select :'vp'::jsonb ->> 'path' as v1 \gset
select t_ok(:'v1' = concat_ws('/', :'ORG', :'cls', 'voice', :'w1', :'AVA', repeat('d', 64) || '.m4a'), 'A recording has a place of its own');
select t_ok(not t_allowed(voice_comment_path(:'w1', :'AVA', 'mp4', repeat('d', 64), 9000)) and not t_allowed(voice_comment_path(:'w1', :'AVA', 'm4a', repeat('d', 64), 9000000)) and not t_allowed(voice_comment_path(:'w1', :'AVA', 'm4a', 'x', 9000)), 'Only sound, and not much of it');
insert into storage.objects (bucket_id, name) values ('learning-files', :'v1');
select t_ok(add_voice_comment(:'w1', :'AVA', :'v1', 9000, 42, ' ') ->> 'reason' ~ 'can''t listen', 'It needs a line of words');
select t_ok(not t_allowed(add_voice_comment(:'w1', :'AVA', :'v1', 9000, 200, 'Look')) and not t_allowed(add_voice_comment(:'w1', :'BO', :'v1', 9000, 42, 'Look')), 'three minutes at most, and it stays with its student');
select t_ok(t_allowed(add_voice_comment(:'w1', :'AVA', :'v1', 9000, 42, 'Look at problem 3 again')), 'Then it is a comment');
select t_ok((student_work(:'w1', :'AVA') -> 'comments' -> 0 ->> 'seconds')::int = 42 and student_work(:'w1', :'AVA') -> 'comments' -> 0 -> 'audio' ->> 'path' = :'v1' and learning_file_access(:'v1', false), 'with its length and its sound');
select return_work(:'w1', :'AVA', 'Once more');
select who(:'SA');
select t_ok(learning_file_access(:'v1', false) and my_work_detail(:'w1') -> 'comments' -> 0 -> 'audio' ->> 'path' = :'v1', 'Sent back, she can listen');
select t_ok(not learning_file_access(:'v1', true) and t_error(format($$insert into storage.objects (bucket_id, name) values ('learning-files', %L)$$, replace(:'v1', 'dddd', 'eeee'))) is not null and not t_allowed(voice_comment_path(:'w1', :'AVA', 'm4a', repeat('e', 64), 9000)), 'and never record in the teacher''s place');
select t_ok(submit_work(:'w1', null, (select jsonb_agg(jsonb_build_object('id', my_work_detail(:'w1') -> 'comments' -> 0 -> 'audio' ->> 'id')))) ->> 'reason' ~ 'didn''t finish', 'or turn the recording in as her own');
select who(:'SB');
select t_ok(not learning_file_access(:'v1', false), 'Bo can''t hear it');
select who(:'GA');
select t_ok(learning_file_access(:'v1', false), 'Her parent can');
select who(:'GB');
select t_ok(not learning_file_access(:'v1', false), 'and no other');
-- Until the work is graded or sent back it is the teacher's alone
select who(:'TCH');
select voice_comment_path(:'p3', :'AVA', 'wav', repeat('f', 64), 9000) ->> 'path' as v2 \gset
insert into storage.objects (bucket_id, name) values ('learning-files', :'v2');
select add_voice_comment(:'p3', :'AVA', :'v2', 9000, 5, 'Nice start');
select who(:'SA');
select t_ok(not learning_file_access(:'v2', false) and my_work_detail(:'p3') -> 'comments' = '[]', 'Before the grade is out she can''t hear it, or see that it is there');
select who(:'TCH');
select t_ok(t_allowed(remove_work_comment((student_work(:'w1', :'AVA') -> 'comments' -> 0 ->> 'id')::uuid)), 'He takes the first one down');
select who(:'SA');
select t_ok(not learning_file_access(:'v1', false), 'and it can''t be opened any more');

-- ===== A teacher's pen =====
select put_file('page.pdf', 'page', 500, :'p3', null) as sf \gset
select submit_work(:'p3', null, ids(:'sf'));
select who(:'TCH');
\set ink '[{"t": "pen", "c": "red", "w": 0.004, "p": [0.1, 0.1, 0.20001, 0.2], "x": "extra"}, {"t": "light", "c": "yellow", "w": 0.03, "p": [0.5, 0.5]}]'
select t_ok((save_work_marks(:'p3', :'AVA', :'sf', 1, :'ink') ->> 'strokes')::int = 2, 'He draws on page 1');
select t_ok(student_work(:'p3', :'AVA') -> 'marks' -> 0 -> 'strokes' -> 0 = '{"t": "pen", "c": "red", "w": 0.00400, "p": [0.1000, 0.1000, 0.2000, 0.2000]}', 'and only what a stroke has is kept');
select t_ok(not t_allowed(save_work_marks(:'p3', :'AVA', :'sf', 1, '[{"t": "pen", "c": "red", "w": 0.004, "p": [2, 0.1]}]')) and not t_allowed(save_work_marks(:'p3', :'AVA', :'sf', 1, '[{"t": "stamp", "c": "red", "w": 0.004, "p": [0, 0.1]}]'))
   and not t_allowed(save_work_marks(:'p3', :'AVA', :'sf', 1, '[{"t": "pen", "c": "<b>", "w": 0.004, "p": [0, 0.1]}]')) and not t_allowed(save_work_marks(:'p3', :'AVA', :'sf', 1, '[{"t": "pen", "c": "red", "w": 0.004, "p": [0, "0.1"]}]')) and not t_allowed(save_work_marks(:'p3', :'AVA', :'sf', 1, '{}')), 'Anything else is refused');
select t_ok(not t_allowed(save_work_marks(:'p3', :'BO', :'sf', 1, :'ink')) and not t_allowed(save_work_marks(:'w1', :'AVA', :'sf', 1, :'ink')), 'as is another student''s file');
select who(:'SA');
select t_ok(my_work_detail(:'p3') -> 'marks' = '[]' and not t_allowed(save_work_marks(:'p3', :'AVA', :'sf', 1, '[]')), 'She doesn''t see it before the grade, and can''t rub it out');
select who(:'TCH');
select grade_work(:'p3', :'AVA', 8);
select who(:'SA');
select t_ok(jsonb_array_length(my_work_detail(:'p3') -> 'marks' -> 0 -> 'strokes') = 2, 'With the grade, she does');
select who(:'GA');
select t_ok(jsonb_array_length(family_work_detail(:'AVA', :'p3') -> 'marks') = 1, 'and so does her parent');
select t_ok(exists (select 1 from jsonb_array_elements(family_screen(:'AVA', 'Work', :'p3') -> 'sections') s where s ->> 'title' = 'On the page'), 'who is offered the marked pages');
select who(:'PRIN');
select t_ok(jsonb_array_length(student_work(:'p3', :'AVA') -> 'marks') = 1 and not t_allowed(save_work_marks(:'p3', :'AVA', :'sf', 1, '[]')), 'The principal reads it and changes nothing');
select who(:'TCH');
select t_ok(t_allowed(save_work_marks(:'p3', :'AVA', :'sf', 1, '[]')) and student_work(:'p3', :'AVA') -> 'marks' = '[]', 'He clears the page');

-- ===== What the described pages say (0593) =====
select who(:'TCH');
select pg_temp.set_to('lms_late_percent_per_day', '10'), set_drop_lowest(:'cat', 1);
reset role; update submissions set late = true, late_at = _due_for(:'p3', :'AVA') + interval '1 hour' where assignment = :'p3' and student = :'AVA'; set role authenticated;
select grade_work(:'p3', :'AVA', 8), set_next_step(null, :'u2', :'i1');
select who(:'GA');
select t_ok(family_screen(:'AVA', 'Class', :'cls')::text ~ '7 of 10' and family_screen(:'AVA', 'Class', :'cls')::text ~ '8 before 10% off for lateness' and family_screen(:'AVA', 'Class', :'cls')::text ~ 'leaves out the lowest: 1 in Daily work', 'A family reads what a late score counts, and what is left out');
select t_ok(family_screen(:'AVA', 'Class', :'cls')::text !~ 'mark_item_done', 'and can''t mark a step done for a child');
select who(:'SA');
select mark_item_done(:'i1', false);
select t_ok(student_screen('Class', :'cls')::text ~ 'Not open yet' and student_screen('Class', :'cls')::text ~ 'mark_item_done' and student_screen('Class', :'cls')::text !~ 'Secret words', 'The student''s page offers the step, and shows nothing closed');

-- ===== A copied class keeps the shape, not the students =====
select who(:'PRIN');
select save_class('MATH3', 'RBE', '2027-28', '01', '1', 'terry@d.example') ->> 'id' as c2 \gset
select who(:'TCH');
select t_ok(t_allowed(copy_class(:'cls', :'c2')), 'He copies the class to next year');
select t_ok((select count(*) from jsonb_array_elements(class_page(:'c2') -> 'units') u where u -> 'after' ->> 'title' = 'Read this') = 1 and (class_page(:'c2') -> 'units' -> 0 -> 'items' -> 1 -> 'after' ->> 'title') = 'Read this', 'Its steps come along and point at the copies');
select t_ok(not exists (select 1 from assignments where class = :'c2' and only_some) and (select drop_lowest from grading_categories where class = :'c2' and name = 'Daily work') = 1, 'so does what is left out; who the work was for doesn''t');

-- ===== Nobody reads the tables =====
select t_ok(t_error('select 1 from assignment_students') ~ 'permission' and t_error('select 1 from class_item_progress') ~ 'permission' and t_error('select 1 from work_marks') ~ 'permission', 'The new tables are read only through the functions');
select t_ok(t_error(format('select _late_off(%L, %L)', :'w1', :'AVA')) ~ 'permission' and t_error(format('select _average_rows(%L, %L, false)', :'cls', :'BO')) ~ 'permission', 'and so are their workings');
