-- The demo's class lists and grades (demo_student_system.sql, 0690): the link is off, and the preview, the made-up list and the file work.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_everyday_grading.sql
\i supabase/seed/demo_student_system.sql
-- Loading it again changes nothing
\i supabase/seed/demo_student_system.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('ee000000-0000-0000-0000-00000000f001', true), ('ee000000-0000-0000-0000-00000000f002', true), ('ee000000-0000-0000-0000-00000000f003', true);
insert into demo_sessions (auth_user_id, persona) values ('ee000000-0000-0000-0000-00000000f001', 'learning_teacher'), ('ee000000-0000-0000-0000-00000000f002', 'learning_cao'), ('ee000000-0000-0000-0000-00000000f003', 'core');
create function pg_temp.sees(p_ref text default null) returns jsonb language sql as $$ select shared_screen('learning', 'Class lists and grades', p_ref) $$;
select t_ok((select count(*) from grade_sends) = 1 and not exists (select 1 from lms_connections where kind = 'student_system' and status = 'on') and student_links_due() = '[]', 'One file, once however often it loads, and nothing is ever due to go out');
select class || ':' || period as ref, id as g from grade_sends \gset
set role authenticated;
select set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-00000000f001', false);
select t_ok(pg_temp.sees() ->> 'note' ~ 'Not connected in this demo', 'The teacher is told nothing is connected');
select t_ok(pg_temp.sees(:'ref')::text ~ '"status": "Changed"' and pg_temp.sees(:'ref')::text ~ '"status": "Not sent"' and pg_temp.sees(:'ref')::text ~ '"status": "In the file"', 'and sees one changed, one never sent and the rest in the file');
select t_ok(grade_file(:'g') ->> 'text' ~ 'DEMO-S' and grade_file(:'g') ->> 'text' !~ 'Rivera|Foster', 'The file has numbers and no names');
select t_ok(not t_allowed(try_sample_class_lists()), 'A teacher doesn''t load class lists');
select set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-00000000f002', false);
select t_ok(not t_allowed(ask_class_lists()) and ask_class_lists() ->> 'reason' = 'Not connected in this demo.', 'No list is read from outside');
-- A student in the course that the made-up club copies comes first, as a random id sometimes puts them: that one would be a move and nobody would leave
reset role;
update class_enrollments set id = '00000000-0000-0000-0000-000000000001' where id = (select e.id from class_enrollments e join classes c on c.id = e.class and c.status = 'active' join courses co on co.id = c.course join records l on l.id = c.campus
  where e.ends_on is null or e.ends_on >= current_date order by coalesce(c.source_id, 'class-' || co.code || '-' || l.key || '-' || c.section) limit 1);
set role authenticated;
select t_ok(t_allowed(try_sample_class_lists()), 'A made-up one is');
reset role; select id as p, mark as m, counts ->> 'really_ended' as ended from roster_pulls \gset
set role authenticated;
select t_ok(:'ended' = '1' and pg_temp.sees('pull:' || :'p')::text ~ 'Reading club' and pg_temp.sees('pull:' || :'p')::text ~ 'Newcomer', 'It has a new class, someone who leaves and someone nobody knows');
select t_ok(t_allowed(decide_class_lists(:'p', true, :'m')), 'and it can be accepted');
select set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-00000000f003', false);
select t_ok(core_app_screen('Connections') ->> 'note' = 'Not connected in this demo.' and save_student_system(true, 'Sample', '1.1', 'https://sis.example', 'https://sis.example/t', true) ->> 'reason' = 'Not connected in this demo.'
  and save_student_sign_in(true, true) ->> 'reason' = 'Not connected in this demo.' and not t_allowed(student_system_may_key()), 'The System Architect can look, and turn nothing on');
reset role;
select t_ok(pg_get_functiondef('_settings_start_unanswered()'::regprocedure) ~ $$'lms_send_each_score', 'false'$$, 'A new district starts with it all off');
