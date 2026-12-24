-- The demo's class of young children (demo_young_children.sql, 0692), and a visitor in a private copy of the demo.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_everyday_grading.sql
\i supabase/seed/demo_young_children.sql
-- Loading it again changes nothing
\i supabase/seed/demo_young_children.sql
select set_config('k12.sis_key', coalesce(nullif(current_setting('k12.sis_key', true), ''), repeat('k', 40)), false);
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false), set_config('k12.test_door', 'closed', false);
select id as kls from classes where name like 'Story and number time%' \gset
select t_ok((select count(*) from picture_classes where open) = 1 and (select count(*) from picture_students where class = :'kls') = 6 and (select count(*) from picture_badges where class = :'kls' and stopped_at is null) = 6 and (select count(*) from assignments where class = :'kls') = 3, 'One class of six uses it, with three pieces of work, once however often it loads');
select t_ok((select every(m.sha256 is not null) from learning_files f left join made_up_files m on m.sha256 = f.sha256 where f.class = :'kls'), 'and every file in it is one of our own');
select t_ok((select value #>> '{}' ~ 'no real counsel' from settings where org_id = current_org() and key = 'lms_picture_counsel'), 'The demo says no real counsel agreed to anything');
select t_ok(not exists (select 1 from students s join picture_students x on x.student = s.id where s.auth_user_id is not null), 'None of the six has an account');

-- A visitor's private copy: the teacher opens the class, and a child comes in
insert into auth.users (id, is_anonymous) values ('ee000000-0000-0000-0000-00000000c0a1', true);
select set_config('k12.org', '', false), set_config('request.jwt.claims', '{"sub":"ee000000-0000-0000-0000-00000000c0a1","is_anonymous":true}', false), set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-00000000c0a1', false);
set role authenticated;
select t_ok(t_allowed(start_demo('learning_teacher')), 'A visitor works as the teacher, in a copy of their own');
select shared_screen('learning', 'Picture sign-in') as screen \gset
select t_ok(:'screen'::jsonb -> 'pick' ->> 'ref' <> :'kls' and jsonb_array_length((select s -> 'rows' from jsonb_array_elements(:'screen'::jsonb -> 'sections') s where s ->> 'title' = 'Children')) = 6 and :'screen' ~ '1 of 3 in', 'The page opens on the class that uses it, with six children and what is in');
select open_picture_device((:'screen'::jsonb -> 'pick' ->> 'ref')::uuid) as dev \gset
select t_ok((:'dev'::jsonb ->> 'made_up')::boolean, 'The class opens on this device, any hour of the day');
select picture_badge_sheet((:'screen'::jsonb -> 'pick' ->> 'ref')::uuid) -> 'blocks' -> 1 -> 'x' -> 0 ->> 'code' as code \gset
reset role; set role anon;
select set_config('request.jwt.claims', '', false), set_config('request.jwt.claim.sub', '', false);
select public_picture_faces(:'dev'::jsonb ->> 'device') as faces \gset
select t_ok(jsonb_array_length(:'faces'::jsonb -> 'faces') = 6 and :'faces' !~ '"name"', 'Six pictures, no names');
select public_picture_tap(:'dev'::jsonb ->> 'device', :'faces'::jsonb -> 'faces' -> 5 ->> 'key') ->> 'session' as s \gset
select public_picture_today(:'s') as today \gset
select t_ok((:'today'::jsonb ->> 'made_up')::boolean and jsonb_array_length(:'today'::jsonb -> 'items') = 3, 'Three things to do');
select i ->> 'id' as animal from jsonb_array_elements(:'today'::jsonb -> 'items') i where i ->> 'title' like 'Draw%' \gset
select i ->> 'id' as apples from jsonb_array_elements(:'today'::jsonb -> 'items') i where i ->> 'title' like 'Count%' \gset
select t_ok((public_picture_add(:'s', :'animal', 'drawing', 'png', repeat('a', 64), 500) ->> 'made_up_only')::boolean and (public_picture_add(:'s', :'animal', 'photo', 'jpg', repeat('b', 64), 500) ->> 'made_up_only')::boolean, 'A visitor''s own drawing or photo is not taken');
select public_picture_add(:'s', :'animal', 'drawing', 'png', '5b8a4ead9c62eabb7c63a2a0b5ff9accd9ef2741ebce4714bcfd3bd676c8c1d5', 6300) as f \gset
select t_ok(t_allowed(public_picture_turn_in(:'s', :'animal', array[(:'f'::jsonb ->> 'id')]::uuid[])), 'Ours is, and it goes to the teacher');
select t_ok(jsonb_array_length(public_picture_quiz(:'s', :'apples') -> 'questions') = 2 and public_picture_quiz(:'s', :'apples') -> 'questions' -> 0 -> 'pictures' -> 0 ->> 'url' = '/app/samples/class-five-apples.png', 'The quiz has its picture');
select t_ok(t_allowed(public_picture_badge(:'code')), 'A printed badge opens the same copy');
reset role;
select set_config('k12.org', '', false), set_config('request.jwt.claims', '{"sub":"ee000000-0000-0000-0000-00000000c0a1","is_anonymous":true}', false), set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-00000000c0a1', false);
set role authenticated;
select t_ok(shared_screen('learning', 'Picture sign-in')::text ~ 'Badge used' , 'The teacher sees the badge was used');
reset role;
-- The two copies don't mix
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

select t_ok((select count(*) from picture_sessions where org_id = 'a0000000-0000-0000-0000-000000000001') = 0 and (select count(distinct org_id) from picture_classes) = 2, 'Nothing the visitor did reached the demo itself');
