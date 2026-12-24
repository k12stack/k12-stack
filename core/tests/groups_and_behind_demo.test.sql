-- The demo's group work and Falling behind (demo_groups_and_behind.sql, 0598 and 0599).
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_everyday_grading.sql
\i supabase/seed/demo_groups_and_behind.sql
-- Loading it again changes nothing
\i supabase/seed/demo_groups_and_behind.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('ee000000-0000-0000-0000-00000000c001', true), ('ee000000-0000-0000-0000-00000000c002', true);
insert into demo_sessions (auth_user_id, persona) values ('ee000000-0000-0000-0000-00000000c001', 'learning_teacher'), ('ee000000-0000-0000-0000-00000000c002', 'learning_principal');

select t_ok((select count(*) from assignments where org_id = current_org() and group_work) = 2 and (select count(*) from assignment_groups) = 6, 'Two pieces of group work with three groups each, once however often it loads');
select id as post from assignments where title = 'Fraction poster' \gset
select id as walk from assignments where title = 'Fraction walk' \gset
select t_ok((select count(*) = 3 and count(distinct (body, files::text, edits, turned_in_by)) = 1 from submissions where assignment = :'post' and state = 'submitted'), 'One group''s poster is turned in, the same on all three copies');
select t_ok((select every(m.sha256 is not null) from learning_files f left join made_up_files m on m.sha256 = f.sha256), 'with a picture that is one of our own');
select t_ok((select count(distinct score) = 3 and count(*) filter (where from_group is null) = 1 from grades where assignment = :'walk'), 'The walk has a grade for each group and one student with their own');
select t_ok((select category is null from assignments where id = :'walk'), 'and moves nobody''s average');
select t_ok((select every(last_day <= _access_today()) and count(*) > 20 from class_last_opened), 'A day is kept for each student and class');
select t_ok((select value #>> '{}' from settings where org_id = current_org() and key = 'lms_last_opened') = 'true', 'because the demo turns it on');
set role authenticated;
select set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-00000000c001', false);
select t_ok(jsonb_array_length(assignment_groups_of(:'post') -> 'groups') = 3 and jsonb_array_length(assignment_groups_of(:'post') -> 'earlier') = 1 and (select count(*) from jsonb_array_elements(assignment_groups_of(:'post') -> 'students') s where s ->> 'group' is null) = 1, 'The teacher sees three groups, one student in none, and earlier groups to use again');
select t_ok(shared_screen('learning', 'Falling behind')::text ~ 'Rivera, Mia' and shared_screen('learning', 'Falling behind')::text ~ 'Last opened class work', 'Falling behind has someone on it, and the day column');
select set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-00000000c002', false);
select t_ok(shared_screen('learning', 'Falling behind')::text !~ 'Rivera' and shared_screen('learning', 'Falling behind') -> 'tiles' -> 0 ->> 'label' = 'Students with a reason', 'The principal sees counts first');
reset role;
-- A real district starts with it off
select t_ok(pg_get_functiondef('_settings_start_unanswered()'::regprocedure) ~ $$'lms_last_opened', 'false'$$, 'A new district starts with nothing kept');
