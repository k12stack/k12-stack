-- A copy of a Google or Microsoft file for each student (0688): the demo is not connected, says so, and nothing in it can start one.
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
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('ee000000-0000-0000-0000-00000000c001', true), ('ee000000-0000-0000-0000-00000000c002', true);
insert into demo_sessions (auth_user_id, persona) values ('ee000000-0000-0000-0000-00000000c001', 'learning_teacher'), ('ee000000-0000-0000-0000-00000000c002', 'learning_principal');
select id as post from assignments where title = 'Fraction poster' \gset
set role authenticated;
select set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-00000000c001', false);
select t_ok((select count(*) = 2 and bool_and(not (s ->> 'open')::boolean and s ->> 'why' = 'Not connected in this demo.') from jsonb_array_elements(class_copies_state(:'post') -> 'services') s), 'The demo''s teacher sees Google and Microsoft, and that neither is connected');
select t_ok(class_copies_start(:'post', 'google_files', '{"id":"x1","kind":"doc","name":"X"}') ->> 'reason' = 'Not connected in this demo.' and class_copies_may(:'post', 'microsoft_files') ->> 'reason' = 'Not connected in this demo.', 'and can''t start any');
select t_ok((select bool_and(not (value ->> 'signed_in')::boolean) from jsonb_each(my_connections() -> 'connections')), 'Nobody is signed in anywhere');
select set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-00000000c002', false);
select t_ok(not t_allowed(class_copies_state(:'post')), 'The principal doesn''t make copies for someone else''s class');
reset role;
select t_ok((select count(*) from class_copies) = 0 and (select count(*) from connection_tokens where provider in ('google_files', 'microsoft_files')) = 0, 'and the demo holds none');
