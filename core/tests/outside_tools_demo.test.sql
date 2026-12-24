-- The demo's outside tools and live class (demo_outside_tools.sql, 0694, 0695): shown, and connected to nothing.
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
\i supabase/seed/demo_outside_tools.sql
create function pg_temp.all_() returns jsonb language sql as $$ select jsonb_build_array((select jsonb_agg(to_jsonb(t) - 'approved_at' order by t.id) from lti_tools t), (select jsonb_agg(to_jsonb(r) - 'asked_at' - 'answered_at' order by r.id) from lti_tool_requests r), (select jsonb_agg(to_jsonb(m) - 'made_at' order by m.id) from class_meetings m)) $$;
create temp table was as select pg_temp.all_() j;
\i supabase/seed/demo_outside_tools.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select j from was) = pg_temp.all_() and (select count(*) from lti_tools) = 3 and (select count(*) from class_meetings) = 1, 'Loading it again changes nothing');
select t_ok(not exists (select 1 from lms_connections where kind in ('lti', 'live_class', 'class_video') and status = 'on'), 'Nothing is connected');
insert into auth.users (id) select md5('ot' || k)::uuid from unnest(array['learning_teacher', 'student_high', 'family_parent', 'cao', 'architect', 'principal']) k on conflict do nothing;
insert into demo_sessions (auth_user_id, persona, org_id) select md5('ot' || key)::uuid, key, current_org() from demo_personas where key in ('learning_teacher', 'student_high', 'family_parent', 'cao', 'architect', 'principal');
create function pg_temp.be(k text) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', md5('ot' || k)::uuid)::text, false), set_config('request.jwt.claim.sub', md5('ot' || k)::uuid::text, false) $$;
select k.id as m3 from classes k join courses co on co.id = k.course where co.code = 'DEMO-MATH3' and k.status = 'active' order by k.name limit 1 \gset
select l.id as lnk, l.class as rd from lti_links l limit 1 \gset
set role authenticated;
select pg_temp.be('learning_teacher');
select t_ok(shared_screen('learning', 'Live class', :'m3') ->> 'note' = 'Not connected in this demo.' and shared_screen('learning', 'Live class', :'m3')::text like '%Math help by video%' and shared_screen('learning', 'Live class', :'m3')::text not like '%zoom.us%', 'The teacher sees the class that meets by video, and that it is not connected');
select t_ok(shared_screen('learning', 'Outside tools')::text like '%Story Maker%' and shared_screen('learning', 'Outside tools')::text not like '%Quiet Test%', 'what they asked for, and only approved tools');
select t_ok(lti_begin_launch(:'lnk') ->> 'reason' = 'Not connected in this demo.' and class_tools(:'rd') ->> 'off' = 'Not connected in this demo.', 'and no tool opens');
select t_ok(not t_allowed(join_class_meeting('0e695000-0000-0000-0000-000000000001')), 'nor the room');
reset role;
-- A child of this class, as if it were their own sign-in
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (md5('ot-mia')::uuid); update students set auth_user_id = md5('ot-mia')::uuid where id = 'd5000000-0000-0000-0000-000000000001';
select t_ok(jsonb_path_exists(_doors('student', :'m3', 'd5000000-0000-0000-0000-000000000001'), '$[*] ? (@.why == "Not connected in this demo.")'), 'A student''s page says so too, with no way in');
select t_ok(jsonb_path_exists(_doors('family', :'m3', 'd5000000-0000-0000-0000-000000000001'), '$[*] ? (@.title == "Math help by video")') and _doors('family', :'m3', 'd5000000-0000-0000-0000-000000000001')::text !~ 'zoom|join_class', 'and a family reads only when it is');
