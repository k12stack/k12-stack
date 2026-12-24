-- The demo's class work sent later and class notices (demo_class_notices.sql, 0686), and AI drafts, which no demo connects (0687).
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_everyday_grading.sql
\i supabase/seed/demo_checkout.sql
\i supabase/seed/demo_family.sql
\i supabase/seed/demo_class_notices.sql
create temp table was as select (select jsonb_agg(to_jsonb(n) - 'made_at' - 'changed_at' - 'read_at' order by n.id) from class_notices n) as notices, (select count(*) from notifications where topic = 'learning.class_notice') as bells,
  (select jsonb_agg(said_at order by id) from submissions where said_at is not null) as said;
-- Loading it again changes nothing
\i supabase/seed/demo_class_notices.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select notices from was) = (select jsonb_agg(to_jsonb(n) - 'made_at' - 'changed_at' - 'read_at' order by n.id) from class_notices n), 'Loading the notices again changes nothing');
select t_ok((select bells from was) = (select count(*) from notifications where topic = 'learning.class_notice') and (select bells from was) = 1, 'the teacher has one, once');
select t_ok((select said from was) = (select jsonb_agg(said_at order by id) from submissions where said_at is not null) and (select count(*) = 1 from submissions where said_at is not null), 'and one piece of work waited for a signal, by the same two hours');
select t_ok((select every(said_at < submitted_at and said_by = 'phone') from submissions where said_at is not null), 'The phone''s time is before the school''s, and says it is the phone''s');
select t_ok((select count(*) from class_notices where student is not null) = 2 and (select count(*) from class_notices where guardian is not null) = 2, 'a student and a parent each have two');

insert into auth.users (id) select md5('cn' || k)::uuid from unnest(array['learning_teacher', 'student_high', 'family_parent']) k on conflict do nothing;
insert into demo_sessions (auth_user_id, persona, org_id) select md5('cn' || k)::uuid, k, current_org() from unnest(array['learning_teacher', 'student_high', 'family_parent']) k;
create function pg_temp.be(k text) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', md5('cn' || k)::uuid)::text, false), set_config('request.jwt.claim.sub', md5('cn' || k)::uuid::text, false) $$;

select pg_temp.be('learning_teacher');
set role authenticated;
select t_ok(teacher_draft_ready() = '{"allowed": true, "on": false, "why": "Not connected in this demo."}', 'The demo''s teacher reads that AI drafts are not connected here');
select t_ok(teacher_draft_input('quiz', jsonb_build_object('class', my_classes() -> 'teaching' -> 0 ->> 'id', 'topic', 'Fractions'), 'district', 'any') - 'allowed' = '{"reason": "Not connected in this demo."}', 'and nothing is handed to a model for a class they teach');
select t_ok(shared_screen('learning', 'Class notices', null, null, true) ->> 'screen' = 'Class notices', 'The teacher''s Class notices opens');
select t_ok(not exists (select 1 from jsonb_path_query(shared_screen('learning', 'Class notices', null, null, true), '$.**.rows[*]') r where r::text ~ 'Hugo'), 'and names no student');
reset role;

select pg_temp.be('student_high');
set role authenticated;
select t_ok(student_app() -> 'screens' @> '[{"screen": "Class notices"}]', 'The demo''s student has Class notices');
select t_ok(student_screen('Class notices', null, null)::text  ~ 'Due tomorrow: 1', 'and what they were told lately');
select t_ok((teacher_draft_ready() ->> 'on')::boolean is not true and (teacher_draft_input('quiz', '{"topic": "Fractions"}', 'district', 'any') ->> 'allowed')::boolean is not true, 'No student can ask AI for a draft');
reset role;

select pg_temp.be('family_parent');
set role authenticated;
select t_ok(family_app()::text ~ '"screen": "Class notices"', 'The demo''s parent has Class notices');
select t_ok((teacher_draft_ready() ->> 'on')::boolean is not true, 'and no AI');
reset role;
select t_ok(not exists (select 1 from push_subscriptions where student is not null or guardian is not null), 'No device in the demo is set to be told anything');
