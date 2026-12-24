-- The demo's district test and master course (demo_district_tests.sql, 0594 and 0595), and that a visitor's own copy of the
-- demo reads the same: what a teacher changed is still the one thing that teacher changed.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_everyday_grading.sql
\i supabase/seed/demo_district_tests.sql
-- Loading it again changes nothing
\i supabase/seed/demo_district_tests.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

select t_ok((select count(*) from district_tests where org_id = current_org()) = 2 and (select count(*) from master_courses where org_id = current_org()) = 1, 'Two district tests and one master course, once however often it loads');
select t_ok((select count(distinct k.campus) from district_test_copies c join classes k on k.id = c.class) = 2, 'The test went to classes at two campuses');
select t_ok((select count(*) from quiz_attempts t join district_test_copies c on c.assignment = t.assignment where t.submitted_at is not null) = 18 and (select count(*) from quiz_attempts t join district_test_copies c on c.assignment = t.assignment where t.waiting > 0) = 2, 'Eighteen papers are in and two wait for a mark');
select t_ok(not exists (select 1 from grades g join district_test_copies c on c.assignment = g.assignment where g.released_at is not null), 'No student sees a result yet');
select t_ok((select count(*) from class_follows where stopped_at is null) = 2 and (select count(*) from followed_parts where kind = 'page') = 2, 'Two classes follow the master course');
select t_ok((select every(name ~ '\((demo|synthetic)\)' or name ~ 'Winter|Fall') from classes where status = 'district'), 'What the office wrote says it is made up');

-- ===== As the people who use it =====
insert into auth.users (id, is_anonymous) select md5('dt' || key)::uuid, true from demo_personas where key in ('learning_cao', 'learning_teacher', 'learning_principal', 'supt_learning');
insert into demo_sessions (auth_user_id, persona) select md5('dt' || key)::uuid, key from demo_personas where key in ('learning_cao', 'learning_teacher', 'learning_principal', 'supt_learning');
create function pg_temp.as_(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('dt' || p)::uuid::text, false) $$;
create function pg_temp.scr(p_screen text, p_ref text default null) returns jsonb language sql as $$ select shared_screen('learning', p_screen, p_ref, null, true) $$;
create function pg_temp.first_ref(p jsonb) returns text language sql as $$ select r -> 'open' ->> 'ref' from jsonb_array_elements(p -> 'sections') s, jsonb_array_elements(s -> 'rows') r where r -> 'open' is not null and r ->> 'title' !~ '^Winter' limit 1 $$;
create function pg_temp.states(p jsonb) returns text language sql as $$ select string_agg(r ->> 'status', ',' order by r ->> 'status') from jsonb_array_elements(p -> 'sections') s, jsonb_array_elements(s -> 'rows') r where r ? 'status' $$;
set role authenticated;
select pg_temp.as_('learning_cao');
select pg_temp.first_ref(pg_temp.scr('District tests')) as tid, pg_temp.first_ref(pg_temp.scr('Master courses')) as mid \gset
select pg_temp.scr('District tests', :'tid') as s \gset
select t_ok(:'s'::jsonb -> 'tiles' -> 0 ->> 'value' = '18 of 20' and :'s' ~ 'Cypress Creek' and :'s' ~ 'Riverbend' and :'s' !~ 'Whitfield|Haddad|Rivera', 'The office sees both campuses, and no student');
select t_ok(pg_temp.scr('Master courses', :'mid')::text ~ 'new to 2 classes', 'and one new page not sent yet');
select pg_temp.as_('learning_principal');
select t_ok(pg_temp.scr('District tests', :'tid') -> 'tiles' -> 0 ->> 'value' = '11 of 12' and pg_temp.scr('District tests', :'tid')::text !~ 'Cypress', 'The principal sees Riverbend alone');
select t_ok(not t_allowed(pg_temp.scr('Master courses')), 'and has no Master courses');
select pg_temp.as_('supt_learning');
select t_ok(pg_temp.scr('District tests', :'tid')::text ~ 'notice first' and pg_temp.scr('District tests', :'tid') -> 'sections' = '[]', 'The superintendent reads the student records notice first');
select acknowledge_record_notice('student') is not null as x \gset
select t_ok(pg_temp.scr('District tests', :'tid') -> 'tiles' -> 0 ->> 'value' = '18 of 20' and pg_temp.scr('District tests', :'tid') -> 'actions' = '[]', 'and then the whole of it');
select pg_temp.as_('learning_teacher');
select t_ok(pg_temp.scr('District tests', :'tid') -> 'tiles' -> 0 ->> 'value' = '11 of 12', 'The teacher sees their own class');
select t_ok(pg_temp.states(pg_temp.scr('Master courses', pg_temp.first_ref(pg_temp.scr('Master courses')))) = 'Same as the district''s,Same as the district''s,Same as the district''s,You changed it', 'and the one page they rewrote');
reset role;

-- ===== A visitor's own copy =====
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000dd', true);
select set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000dd", "role": "authenticated", "is_anonymous": true}', false), set_config('request.jwt.claim.sub', 'd0000000-0000-0000-0000-0000000000dd', false), set_config('k12.org', '', false);
select t_ok(t_allowed(start_demo('learning_teacher')), 'A visitor opens the demo as the teacher');
select t_ok(current_org() <> 'a0000000-0000-0000-0000-000000000001', 'in a copy of their own');
set role authenticated;
select pg_temp.first_ref(pg_temp.scr('Master courses')) as mine \gset
select t_ok(pg_temp.states(pg_temp.scr('Master courses', :'mine')) = 'Same as the district''s,Same as the district''s,Same as the district''s,You changed it', 'where the same one page is the teacher''s own and the rest still follow');
select t_ok(pg_temp.scr('District tests', pg_temp.first_ref(pg_temp.scr('District tests'))) -> 'tiles' -> 0 ->> 'value' = '11 of 12', 'and the district test has its papers');
select t_ok(take_district_version((select r -> 'actions' -> 0 -> 'args' ->> 'p_part' from jsonb_array_elements(pg_temp.scr('Master courses', :'mine') -> 'sections') s, jsonb_array_elements(s -> 'rows') r where r ->> 'status' = 'You changed it')::uuid) ->> 'allowed' = 'true', 'The visitor can take the district''s version back');
reset role;
