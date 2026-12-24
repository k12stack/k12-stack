-- fixture: none
-- Master courses (0681): built once by the curriculum office, followed by classes; new things arrive as drafts, a teacher's
-- own change stays, started work never moves, and who may do each. Synthetic.
\i stacks/learning/tests/classroom_setup.sql
reset role;
create function db(p_sql text) returns text language plpgsql security definer as $$ declare r text; begin execute p_sql into r; return r; end $$;
create function mc(p_ref text default null) returns jsonb language sql as $$ select shared_screen('learning', 'Master courses', p_ref, null, true) $$;
-- What a class's copy of one thing is called now, its words and its state; by the title it was sent with or has now
create function part(p_class uuid, p_title text) returns uuid language sql security definer as $$ select p.id from followed_parts p left join class_items i on i.id = p.item left join assignments a on a.id = i.assignment where p.class = p_class and p_title in (p.title, i.title, a.title) limit 1 $$;
create function row_of(p jsonb, p_title text) returns jsonb language sql as $$ select r from jsonb_array_elements(p -> 'sections') s, jsonb_array_elements(s -> 'rows') r where r ->> 'title' = p_title limit 1 $$;
grant execute on function db(text), mc(text), part(uuid, text), row_of(jsonb, text) to authenticated;
insert into auth.users (id) values ('00000000-0000-0000-0000-000000000026');
insert into people (id, auth_user_id, full_name, title, level, email) values ('00000000-0000-0000-0000-000000000026', '00000000-0000-0000-0000-000000000026', 'Lou Lakeview', 'Teacher', 2, 'lou@d.example');
insert into role_assignments (person_id, department_id, role, supervisor) values ('00000000-0000-0000-0000-000000000026', 'campus_lms', 'Teacher', :'OTHER');
set role authenticated;
select who(:'PRIN');
select save_class('MATH3', 'RBE', '2026-27', '02', '2', 'tina@d.example') ->> 'id' as cls2 \gset
select who(:'OTHER');
select save_class('MATH3', 'LMS', '2026-27', '01', '1', 'lou@d.example') ->> 'id' as cls3 \gset
select db($$select id from courses where code = 'MATH3'$$) as math \gset

-- ===== Building it, with the screens teachers have =====
select who(:'TCH');
select t_ok(not t_allowed(create_master_course('Mine', :'math')), 'A teacher doesn''t start a master course');
select who(:'CNI');
select t_ok(not t_allowed(create_master_course('', :'math')) and not t_allowed(create_master_course('X', gen_random_uuid())), 'It has a name and a course');
select create_master_course('Math 3, district master', :'math') ->> 'id' as m \gset
select t_ok(my_classes() -> 'teaching' -> 0 ->> 'id' = :'m' and class_page(:'m') -> 'class' ->> 'campus' = 'Master course' and class_page(:'m') ->> 'viewer' = 'teacher', 'The office finds it among its classes and opens its page');
select t_ok(t_allowed(class_gradebook(:'m')) and t_allowed(course_sources(:'m')) and t_allowed(my_quizzes()), 'and its gradebook, its quizzes and Bring in a course');
select save_unit(:'m', 'Unit 1: Fractions', 'Parts of a whole', true) ->> 'id' as u1 \gset
select put_file('lines.pdf', 'lines', 100, null, :'m') as f1 \gset
select save_class_item(:'m', 'page', 'What a fraction means', :'u1', 'Equal parts.', ids(:'f1'), p_published => true) ->> 'id' as i1 \gset
select save_assignment(:'m', 'Number lines', 'Draw three.', null, 10, p_standards => array[:'s1']::uuid[]) ->> 'id' as w1 \gset
select save_class_item(:'m', 'work', null, :'u1', p_assignment => :'w1') ->> 'id' as i2 \gset
select save_question_bank('Office bank', 'MATH3') ->> 'id' as bank \gset
select save_questions(:'bank', '[{"kind": "true_false", "prompt": "1/2 is 2/4", "answer": true}]') is not null as x \gset
select save_quiz(:'m', 'Fractions quiz', jsonb_build_array('{"id": "q1", "kind": "number", "prompt": "1 divided by 2", "answer": {"value": "1/2"}}'::jsonb, jsonb_build_object('id', 'q2', 'draw', jsonb_build_object('bank', :'bank', 'count', 1, 'points', 1))), '{"minutes": 20}') ->> 'id' as z1 \gset
select save_class_item(:'m', 'work', null, :'u1', p_assignment => :'z1') ->> 'id' as i3 \gset
select set_next_step(:'i2', null, :'i1') is not null as x \gset
select t_ok(quiz_editor(:'z1') -> 'district' ->> 'role' = 'master', 'Its quizzes open in the same editor, marked as the district''s');
select t_ok(send_master_changes(:'m') ->> 'reason' ~ 'No class follows', 'With no class, there is nothing to send');
select who(:'TCH');
select t_ok(not t_allowed(class_page(:'m')) and not t_allowed(quiz_editor(:'z1')) and not t_allowed(copy_class(:'m', :'cls')) and mc(:'m') ->> 'title' is null, 'No teacher opens the office''s own copy');
select who(:'PRIN');
select t_ok(not t_allowed(class_page(:'m')) and not t_allowed(mc()), 'nor does a principal');

-- ===== Classes follow, and nothing moves until Send =====
select who(:'CNI');
select t_ok((add_master_followers(:'m', 'c0000000-0000-0000-0000-000000000001') ->> 'added')::int = 2, 'Riverbend''s two classes follow it');
select t_ok(db(format('select count(*) from class_items where class = %L', :'cls')) = '0', 'and nothing has moved yet');
select t_ok(row_of(mc(:'m'), 'Fractions quiz') ->> 'status' = 'Can''t go yet' and row_of(mc(:'m'), 'Fractions quiz') ->> 'detail' ~ 'isn''t shared' and row_of(mc(:'m'), 'Number lines') ->> 'detail' ~ 'new to 2 classes', 'The screen says what is new and what can''t go, and why');
select t_ok((send_master_changes(:'m') ->> 'sent')::int = 2 and db(format('select count(*) from assignments where class = %L', :'cls')) = '1', 'Send brings the rest');
select t_ok(not t_allowed(send_master_changes(:'m')), 'and a second press has nothing to do');
select save_question_bank('Office bank', 'MATH3', true, :'bank') is not null as x \gset
select t_ok(mc(:'m')::text ~ 'Send the changes to 2 classes' and t_allowed(send_master_changes(:'m')), 'With the bank shared, the quiz goes too');
select who(:'TCH');
select class_page(:'cls') as pg \gset
select t_ok(:'pg'::jsonb -> 'units' -> 0 ->> 'title' = 'Unit 1: Fractions' and jsonb_array_length(:'pg'::jsonb -> 'units' -> 0 -> 'items') = 3 and not (:'pg'::jsonb -> 'units' -> 0 ->> 'published')::boolean, 'Terry has the unit with its page, its work and its quiz');
select t_ok((select bool_and(coalesce(i -> 'work' ->> 'status', 'draft') = 'draft' and i -> 'work' ->> 'due_at' is null and not coalesce((i ->> 'open')::boolean, false)) from jsonb_array_elements(:'pg'::jsonb -> 'units' -> 0 -> 'items') i), 'all of it draft, with no due date');
select t_ok((select i -> 'after' ->> 'title' from jsonb_array_elements(:'pg'::jsonb -> 'units' -> 0 -> 'items') i where i ->> 'title' = 'Number lines') = 'What a fraction means', 'and what has to come first came along');
select t_ok(exists (select 1 from my_work() w where w::text ~ 'New from the district in Math') or my_work()::text ~ 'New from the district in Math', 'It is on Terry''s own list');
select t_ok(mc() ::text ~ 'New from the district' and t_allowed(mc('class:' || :'cls')) and mc()::text !~ 'New from the district', 'until Terry looks');
select who(:'SA');
select t_ok(class_page(:'cls')::text !~ 'Fractions', 'Students see none of it yet');

-- ===== A teacher's own change stays =====
select who(:'TCH');
select db(format('select item from followed_parts where id = %L', part(:'cls', 'What a fraction means'))) as mi1, db(format('select work from followed_parts where id = %L', part(:'cls', 'Number lines'))) as mw1, db(format('select unit from followed_parts where class = %L and kind = ''unit''', :'cls')) as mu1, db(format('select work from followed_parts where id = %L', part(:'cls', 'Fractions quiz'))) as mz1 \gset
select t_ok(t_allowed(save_class_item(:'cls', 'page', 'What a fraction means', :'mu1', 'Equal parts, my way.', p_published => true, p_id => :'mi1')) and row_of(mc('class:' || :'cls'), 'What a fraction means') ->> 'status' = 'You changed it', 'Terry rewrites the page, and the screen says so');
select t_ok(t_allowed(save_assignment(:'cls', 'Number lines', 'Draw three.', 'Daily work', 10, null, current_date + 3, array[:'s1']::uuid[], p_id => :'mw1')) and row_of(mc('class:' || :'cls'), 'Number lines') ->> 'status' = 'Same as the district''s', 'A due date and a category are the class''s own, and it still follows');
select who(:'CNI');
select t_ok(t_allowed(save_class_item(:'m', 'page', 'What a fraction means', :'u1', 'Equal parts of one whole.', ids(:'f1'), p_published => true, p_id => :'i1')) and t_allowed(save_assignment(:'m', 'Number lines', 'Draw four.', null, 12, p_standards => array[:'s1']::uuid[], p_id => :'w1')), 'The office changes both');
select t_ok(row_of(mc(:'m'), 'What a fraction means') ->> 'detail' ~ 'changes in 1 class · 1 teacher keeps their own' and row_of(mc(:'m'), 'Number lines') ->> 'detail' ~ 'changes in 2 classes', 'and is told before sending that one teacher keeps their own');
select t_ok((send_master_changes(:'m') ->> 'sent')::int = 2, 'Send');
select t_ok(db(format('select body from class_items where id = %L', :'mi1')) = 'Equal parts, my way.' and db(format('select instructions || trim_scale(points) || (due_at is not null) || (category is not null) from assignments where id = %L', :'mw1')) = 'Draw four.12true' || 'true', 'Terry''s page is as Terry wrote it; the work is the new one, with its own due date');
select who(:'TCH2');
select t_ok(class_page(:'cls2')::text ~ 'Equal parts of one whole', 'Tina''s page has the new words');
select t_ok(not t_allowed(take_district_version(part(:'cls', 'What a fraction means'))), 'Tina doesn''t choose for Terry');
select who(:'TCH');
select t_ok(t_allowed(take_district_version(part(:'cls', 'What a fraction means'))) and db(format('select body from class_items where id = %L', :'mi1')) = 'Equal parts of one whole.' and row_of(mc('class:' || :'cls'), 'What a fraction means') ->> 'status' = 'Same as the district''s', 'Terry takes the district''s version back, and it follows again');

-- ===== Started work never moves =====
select t_ok(t_allowed(save_unit(:'cls', 'Unit 1: Fractions', 'Parts of a whole', true, p_id => :'mu1')) and t_allowed(publish_assignment(:'mw1')), 'Terry posts it');
select who(:'SA');
select t_ok(t_allowed(mark_item_done(:'mi1')) and t_allowed(submit_work(:'mw1', 'Here')), 'Ava reads the page and turns the work in');
select who(:'CNI');
select t_ok(t_allowed(save_class_item(:'m', 'page', 'What a fraction means', :'u1', 'Third try.', ids(:'f1'), p_published => true, p_id => :'i1')) and t_allowed(save_assignment(:'m', 'Number lines', 'Draw five.', null, 15, p_standards => array[:'s1']::uuid[], p_id => :'w1')), 'The office changes both again');
select t_ok(row_of(mc(:'m'), 'Number lines') ->> 'detail' ~ '1 class has started it' and (send_master_changes(:'m') ->> 'sent')::int = 1, 'and is told one class has started');
select t_ok(db(format('select instructions || trim_scale(points) from assignments where id = %L', :'mw1')) = 'Draw four.12' and db(format('select body from class_items where id = %L', :'mi1')) = 'Equal parts of one whole.', 'What Ava worked on is exactly as it was');
select who(:'TCH');
select t_ok(take_district_version(part(:'cls', 'Number lines')) ->> 'reason' ~ 'student has started' and row_of(mc('class:' || :'cls'), 'Number lines') ->> 'status' = 'A student has started it', 'not even Terry can write over it from here');

-- ===== Taken off: by a teacher, and by the office =====
select t_ok(t_allowed(remove_class_item(db(format('select item from followed_parts where id = %L', part(:'cls', 'Fractions quiz')))::uuid)) and row_of(mc('class:' || :'cls'), 'Fractions quiz') ->> 'status' = 'You took it off', 'Terry takes the quiz off the page');
select who(:'CNI');
select t_ok(t_allowed(save_class_item(:'m', 'page', 'New this week', :'u1', 'Fresh.', p_published => true)) and t_allowed(send_master_changes(:'m')), 'Something new is sent');
select who(:'TCH');
select t_ok(class_page(:'cls')::text ~ 'New this week' and class_page(:'cls') -> 'units' -> 0 ->> 'items' !~ 'Fractions quiz', 'It comes, and the quiz stays off');
select t_ok(t_allowed(take_district_version(part(:'cls', 'Fractions quiz'))) and class_page(:'cls') -> 'units' -> 0 ->> 'items' ~ 'Fractions quiz' and db(format('select count(*) from assignments where class = %L and kind = ''quiz''', :'cls')) = '1', 'until Terry brings it back, the same quiz and not a second one');
select who(:'CNI');
select t_ok(t_allowed(remove_unit(:'u1')), 'The office takes the whole unit off its master');
select t_ok(row_of(mc(:'m'), 'Fractions quiz') ->> 'detail' ~ 'goes from 2 classes' and row_of(mc(:'m'), 'Number lines') ->> 'detail' ~ 'stays in 1 class' and t_allowed(send_master_changes(:'m')), 'It is told what goes and what stays');
select t_ok(db(format('select string_agg(coalesce(a.title, i.title), '','' order by i.position) from class_items i left join assignments a on a.id = i.assignment where i.class = %L', :'cls')) = 'What a fraction means,Number lines' and db(format('select count(*) from submissions where assignment = %L', :'mw1')) = '1', 'What Ava started stays with Terry''s class, and her work with it');
select t_ok(db(format('select count(*) from class_items where class = %L', :'cls2')) = '0' and db(format('select count(*) from class_units where class = %L', :'cls2')) = '0' and db(format('select count(*) from assignments where class = %L', :'cls2')) = '0', 'Tina''s untouched drafts are gone');
select who(:'TCH');
select t_ok(row_of(mc('class:' || :'cls'), 'Number lines') ->> 'status' = 'No longer the district''s', 'Terry sees what is Terry''s now');

-- ===== Stopping, coming back, and joining late =====
select who(:'CNI');
select save_class_item(:'m', 'page', 'Welcome to Math 3', null, 'Hello.', p_published => true) ->> 'id' as i9 \gset
select t_ok(t_allowed(send_master_changes(:'m')), 'A page at the top');
select who(:'TCH2');
select t_ok(not t_allowed(stop_following(:'cls')) and t_allowed(stop_following(:'cls2')) and class_page(:'cls2')::text ~ 'Welcome to Math 3', 'Tina stops following, and keeps what came');
select who(:'CNI');
select t_ok(t_allowed(save_class_item(:'m', 'page', 'Welcome to Math 3', null, 'Hello again.', p_published => true, p_id => :'i9')) and (send_master_changes(:'m') ->> 'sent')::int = 1, 'The next change skips Tina''s class');
select t_ok((add_master_followers(:'m') ->> 'added')::int = 1 and db(format('select body from class_items where class = %L', :'cls3')) = 'Hello again.', 'Everyone else is added: Lakeview''s class, with what was last sent. Tina''s choice stands');
select t_ok(t_allowed(save_class_item(:'m', 'page', 'Half written', null, 'Not ready', p_published => true)), 'The office is in the middle of something');
select who(:'TCH2');
select t_ok(t_allowed(follow_master_course(:'cls2', :'m')) and class_page(:'cls2')::text ~ 'Hello again' and class_page(:'cls2')::text !~ 'Half written', 'Tina comes back and gets what was sent, not what is half written');
select t_ok(not t_allowed(follow_master_course(:'cls', :'m')) and not t_allowed(follow_master_course(:'cls2', :'cls3')) and not t_allowed(send_master_changes(:'m')) and not t_allowed(add_master_followers(:'m')) and not t_allowed(put_away_master_course(:'m')), 'only for her own class, and none of the office''s steps');
select t_ok(mc('class:' || :'cls') ->> 'title' is null and mc(:'m') ->> 'title' is null, 'and she reads neither Terry''s list nor the office''s');
select who(:'SA');
select t_ok(not t_allowed(mc()) and not t_allowed(follow_master_course(:'cls', :'m')) and not t_allowed(take_district_version(part(:'cls', 'Number lines'))), 'A student has none of this');

-- ===== Filling it from a class, a slow day, and putting it away =====
select who(:'TCH');
select t_ok(t_allowed(save_class_page(:'cls', null, false, true)), 'Terry offers the class for copying');
select who(:'CNI');
select create_master_course('From Terry', :'math') ->> 'id' as m2 \gset
select t_ok((select count(*) from jsonb_array_elements(course_sources(:'m2') -> 'sources')) = 1 and t_allowed(copy_class(:'cls', :'m2')) and not t_allowed(copy_class(:'cls2', :'m2')), 'A master course can start from a class its teacher offers, and from no other');
select t_ok(db(format('select count(*) from submissions s join assignments a on a.id = s.assignment where a.class = %L', :'m2')) = '0', 'with no student''s work in it');
reset role;
select set_config('k12.org', :'ORG', false);
update class_follows set waiting_since = now() where class = :'cls3';
update master_courses set sent_at = clock_timestamp() where class = :'m';
select t_ok(_district_sweep() >= 1, 'What doesn''t fit in a few seconds is finished by the sweep');
select t_ok((select waiting_since is null and exists (select 1 from class_items where class = :'cls3' and title = 'Half written') from class_follows where class = :'cls3'), 'and it arrived');
set role authenticated;
select who(:'SUPT');
select acknowledge_record_notice('student') is not null as x \gset
select t_ok(t_allowed(mc(:'m')) and mc(:'m') -> 'actions' = '[]' and not t_allowed(send_master_changes(:'m')), 'The superintendent reads it and changes nothing');
select who(:'CNI');
select t_ok(t_allowed(put_away_master_course(:'m')) and mc(:'m') ->> 'title' is null and db('select count(*) from class_follows where stopped_at is null') = '0' and db(format('select count(*) from class_items where class = %L', :'cls3')) = '2', 'Put away, its classes keep everything and stop following');
select t_ok((add_master_followers(:'m2') ->> 'added')::int = 3, 'and can follow another');

-- ===== A new name waits for Send, and what was just posted stays =====
select create_master_course('Math 3, second look', :'math') ->> 'id' as m3 \gset
select save_unit(:'m3', 'Sent unit', 'x', true) ->> 'id' as v1 \gset
select save_class_item(:'m3', 'page', 'Going page', :'v1', 'Words', p_published => true) ->> 'id' as v2 \gset
reset role; delete from class_follows where class in (:'cls', :'cls2'); set role authenticated; select who(:'CNI');
select add_master_followers(:'m3', 'c0000000-0000-0000-0000-000000000001') ->> 'added' as n \gset
select t_ok(:n = 2 and t_allowed(send_master_changes(:'m3')), 'Two classes have it');
select save_unit(:'m3', 'NOT READY YET', 'x', true) is not null as x \gset
reset role; delete from class_follows where class = :'cls2'; set role authenticated; select who(:'TCH2');
select t_ok(t_allowed(follow_master_course(:'cls2', :'m3')) and db(format('select count(*) from class_units where class = %L and title = ''NOT READY YET''', :'cls2')) = '0', 'A class that joins now doesn''t get the unit nobody sent');
select who(:'CNI'); select remove_class_item(:'v2') is not null as x \gset
reset role; select set_config('k12.org', :'ORG', false);
select jsonb_agg(to_jsonb(x)) as plan from _master_plan(:'m3', :'cls') x where what = 'remove' \gset
update class_items set published = true where class = :'cls' and title = 'Going page';
select _master_send(:'cls', now(), :'plan') as n \gset
select t_ok(:'plan' ~ 'remove' and exists (select 1 from class_items where class = :'cls' and title = 'Going page'), 'A page the teacher posted a moment ago isn''t removed');
