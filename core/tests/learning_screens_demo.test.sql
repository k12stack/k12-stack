-- The Teaching and Learning screens on the phone (migration 0293), on the demo district. Who gets each one in
-- my_app_areas() follows the website's menu (0281); the two new readers (TEKS and Courses) return what the website's
-- row security gives anyone signed in; and the website's own readers the phone calls keep each role to its own work:
-- a teacher their own classes and students, a campus leader their campus.
-- Run from the repo root, on a database with 0293 applied:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/learning_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_learning_screens.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('le5' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('le5' || key)::uuid, key from demo_personas where person is not null;
create function le5_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('le5' || p_persona)::uuid::text, false) $$;
-- The person's Teaching and Learning screens, by their website menu name (the stack's own twenty-two, not the shared ones).
create function le5_screens() returns text[] language sql as $$
  select coalesce(array_agg(s.v ->> 'screen' order by a.n, s.n), '{}')
    from jsonb_array_elements(my_app_areas()) with ordinality a(v, n), jsonb_array_elements(a.v -> 'screens') with ordinality s(v, n)
   where s.v ->> 'stack' = 'learning' and s.v ->> 'screen' not in ('Settings', 'Import', 'Signatures') $$;
-- What the district holds, counted as the test's owner (nobody signed in reads these tables whole).
create function le5_count(p_what text) returns bigint language plpgsql security definer as $$
declare n bigint;
begin
  execute format('select count(*) from %s', p_what) into n;
  return n;
end $$;
-- A class by its name, and the people who teach it and the campus it is at, read as the test's owner.
create function le5_class(p_name text) returns uuid language sql security definer as $$
  select id from classes where name like p_name || '%' order by name limit 1 $$;
create function le5_teaches(p_person uuid) returns uuid[] language sql security definer as $$
  select coalesce(array_agg(distinct s.class), '{}') from class_staff s join classes c on c.id = s.class
   where s.person = p_person and c.status = 'active' $$;
create function le5_campus_classes(p_campus_name text) returns uuid[] language sql security definer as $$
  select coalesce(array_agg(c.id), '{}') from classes c join records r on r.id = c.campus
   where r.name like p_campus_name || '%' and c.status = 'active' $$;
create function le5_enrolled(p_class uuid) returns bigint language sql security definer as $$
  select count(*) from class_enrollments where class = p_class and (ends_on is null or ends_on >= current_date) $$;
grant execute on function le5_as(text), le5_screens(), le5_count(text), le5_class(text), le5_teaches(uuid), le5_campus_classes(text),
                          le5_enrolled(uuid) to authenticated;

create temp table le5_all (screen text, sort int);
insert into le5_all values ('My classes', 10), ('Course pages', 15), ('Master courses', 16), ('Easy for everyone', 17), ('Family messages', 18), ('Class notices', 19), ('Gradebook', 20), ('Grade work', 22), ('Picture sign-in', 23), ('Quizzes', 24), ('District tests', 25), ('Rubrics', 26), ('Grading alerts', 30), ('Falling behind', 35), ('Progress notices', 40), ('Class lists and grades', 45), ('Library', 50),
  ('Campus', 60), ('Notice tracker', 70), ('Eligibility', 80), ('TEKS coverage', 90), ('Material reviews', 100), ('Class tools', 110), ('Outside tools', 111), ('Live class', 112),
  ('Rosters', 120), ('Connections', 130), ('TEKS', 140), ('Courses', 150);
grant select on le5_all to authenticated;
create temp table le5_seen (persona text, screens text[]);
grant select, insert on le5_seen to authenticated;

-- ===================================================================== Registration
select t_ok((select count(*) from app_screens a join le5_all x on x.screen = a.screen and x.sort = a.sort
              where a.stack = 'learning' and a.area = 'Teaching and Learning' and a.may = '_app_menu_may(text,text)'::regprocedure) = 29,
            'Twenty-nine Teaching and Learning screens are registered, each shown as the website''s menu shows it');
select t_ok((select array_agg(screen order by sort) from app_screens where stack = 'learning')
              = array['My classes', 'Course pages', 'Master courses', 'Easy for everyone', 'Family messages', 'Class notices', 'Gradebook', 'Grade work', 'Picture sign-in', 'Quizzes', 'District tests', 'Rubrics', 'Grading alerts', 'Falling behind', 'Progress notices', 'Class lists and grades', 'Library', 'Campus', 'Notice tracker', 'Eligibility',
                      'TEKS coverage', 'Material reviews', 'Class tools', 'Outside tools', 'Live class', 'Rosters', 'Connections', 'TEKS', 'Courses',
                      'Settings', 'Import'],
            'in the website''s menu order, in the same area as Settings and Import (Signatures is in the work list, 0299)');
select t_ok((select bool_and(exists (select 1 from app_menu_screens m where m.stack = 'learning' and m.screen = x.screen)) from le5_all x),
            'and every one is on the website''s menu (0281)');
select t_ok(not exists (select 1 from pg_proc where pronamespace = 'public'::regnamespace and proname like 'public\_%'
                          and proname like '%learning%'),
            'No new function is a public_ one');
select t_ok(not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname like 'learning\_app\_%'
                          and not coalesce(array_to_string(p.proconfig, ',') like '%search_path=public%', false)),
            'Every new function sets its search path');
select t_ok((select bool_and(p.prosecdef and pg_get_userbyid(p.proowner) = 'k12_app') from pg_proc p
              where p.pronamespace = 'public'::regnamespace and p.proname in ('learning_app_teks', 'learning_app_courses'))
              and (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and proname like 'learning\_app\_%') = 2,
            'The two new readers run as the app, which reads only its own district');
select t_ok(has_function_privilege('authenticated', 'learning_app_teks()', 'execute')
              and has_function_privilege('authenticated', 'learning_app_courses()', 'execute')
              and not has_function_privilege('anon', 'learning_app_teks()', 'execute')
              and not has_function_privilege('anon', 'learning_app_courses()', 'execute'),
            'and only signed-in people may call them');
select t_ok((select coalesce(array_agg(key order by key), '{}') from core_providers where kind = 'answer' and module = 'learning')
              = array['learning.grading_alerts', 'learning.progress_notices']
              and not exists (select 1 from core_providers where fn::text like 'learning\_app\_%'),
            'Nothing new is offered to Siri for the stack: its two answers stay counts only (0276)');
set role authenticated;

-- ===================================================================== The teacher (Grade 3, Riverbend)
select le5_as('learning_teacher');
insert into le5_seen values ('teacher', le5_screens());
select t_ok((select screens from le5_seen where persona = 'teacher')
              = array['My classes', 'Course pages', 'Master courses', 'Easy for everyone', 'Family messages', 'Class notices', 'Gradebook', 'Grade work', 'Picture sign-in', 'Quizzes', 'District tests', 'Rubrics', 'Grading alerts', 'Falling behind', 'Progress notices', 'Class lists and grades', 'Library', 'Class tools', 'Outside tools', 'Live class', 'Connections', 'TEKS'],
            'The teacher gets the teacher''s screens, as the website''s menu shows them');
select t_ok(not ((select screens from le5_seen where persona = 'teacher') && array['Campus', 'Notice tracker', 'Eligibility', 'TEKS coverage',
                                                                                   'Material reviews', 'Rosters', 'Courses']),
            'and not the campus leader''s or Curriculum and Instruction''s');

create temp table le5_t_classes as select my_classes() r;
select t_ok((select (select array_agg((x ->> 'id')::uuid order by x ->> 'id') from jsonb_array_elements(r -> 'teaching') x)
                    = (select array_agg(c order by c::text) from unnest(le5_teaches('d0000000-0000-0000-0000-000000000012')) c)
                and coalesce(jsonb_array_length(nullif(r -> 'campus', 'null'::jsonb)), 0) = 0 from le5_t_classes),
            'My classes lists exactly the classes the teacher teaches, and no one else''s');

create temp table le5_t_book as select class_gradebook(le5_class('Math, Grade 3')) r;
select t_ok((select r ->> 'viewer' = 'teacher' and jsonb_array_length(r -> 'students') = le5_enrolled(le5_class('Math, Grade 3'))
                and jsonb_array_length(r -> 'assignments') > 0 from le5_t_book),
            'The gradebook of their own class shows its students and work, for them to grade');
select t_ok((select bool_and(x ? 'average' and x ? 'work' and x ? 'mastery') from le5_t_book, jsonb_array_elements(r -> 'students') x),
            'with each student''s average, work and TEKS mastery');
select t_ok(not t_allowed(class_gradebook(le5_class('Biology'))), 'A class at another campus that they don''t teach is refused');
select t_ok((select bool_and((x ->> 'class')::uuid = any (le5_teaches('d0000000-0000-0000-0000-000000000012')))
               from jsonb_array_elements(my_grading_alerts() -> 'items') x)
              and jsonb_array_length(my_grading_alerts() -> 'items') > 0,
            'Grading alerts are only for their own classes, and the demo has some');

create temp table le5_t_notices as select my_progress_notices() r;
select t_ok((select jsonb_array_length(r -> 'notices') >= 1 and jsonb_array_length(r -> 'needed') >= 1 from le5_t_notices),
            'Progress notices shows the notice the demo sent and the student who needs this period''s');
select t_ok((select bool_and(x ->> 'class_name' like 'Math, Grade 3%' or x ->> 'class_name' like 'Reading, Grade 3%')
               from le5_t_notices, jsonb_array_elements(r -> 'notices') x),
            'all from their own classes');
select t_ok((select bool_and((x ->> 'overdue')::boolean) from le5_t_notices, jsonb_array_elements(r -> 'notices') x
              where x ->> 'status' = 'sent'),
            'with the unsigned one past its return days shown as overdue');

select t_ok(t_allowed(class_tools(le5_class('Reading, Grade 3')))
              and jsonb_array_length(class_tools(le5_class('Reading, Grade 3')) -> 'links') > 0,
            'Class tools shows the tools in their own class');
select t_ok(not t_allowed(class_tools(le5_class('Biology'))), 'and refuses another teacher''s class');
select t_ok(t_allowed(curriculum_library(null, null)) and (curriculum_library(null, null) ->> 'can_write')::boolean
              and jsonb_array_length(curriculum_library(null, null) -> 'agreements') > 0,
            'The library is open to them, with the supplemental agreement offered to them to sign');
select t_ok(t_allowed(my_connections()), 'Connections is open to them');

select t_ok(t_allowed(learning_app_teks()) and jsonb_array_length(learning_app_teks() -> 'standards') = le5_count('standards'),
            'TEKS lists every standard, as the website reads them');
select t_ok((select bool_and(x ? 'code' and x ? 'statement' and x ? 'staar_designation' and x ? 'tac_section' and x ? 'active')
               from jsonb_array_elements(learning_app_teks() -> 'standards') x),
            'with the columns the website shows');
select t_ok(t_allowed(learning_app_courses()) and jsonb_array_length(learning_app_courses() -> 'courses') = le5_count('courses'),
            'Courses lists the catalog, which everyone signed in may read');

select t_ok(not t_allowed(campus_grading_timeliness()) and not t_allowed(notice_tracker()) and not t_allowed(eligibility_watch(null))
              and not t_allowed(materials_coverage()) and not t_allowed(material_reviews()),
            'The campus leader''s and Curriculum and Instruction''s readers refuse the teacher');
select t_ok(not t_allowed(oneroster_import('{}'::jsonb, true)), 'and so does the OneRoster import');

-- ===================================================================== The principal (Riverbend)
select le5_as('learning_principal');
insert into le5_seen values ('principal', le5_screens());
select t_ok((select screens from le5_seen where persona = 'principal')
              = array['My classes', 'Course pages', 'Easy for everyone', 'Family messages', 'Gradebook', 'Picture sign-in', 'District tests', 'Grading alerts', 'Falling behind', 'Progress notices', 'Class lists and grades', 'Library', 'Campus', 'Notice tracker', 'Eligibility',
                      'TEKS coverage', 'Material reviews', 'Connections', 'TEKS'],
            'The principal gets the campus leader''s screens');
select t_ok(not ((select screens from le5_seen where persona = 'principal') && array['Class tools', 'Outside tools', 'Live class', 'Grade work', 'Quizzes', 'Rubrics', 'Rosters', 'Courses']),
            'and not Class tools or grading (they teach no class) or Curriculum and Instruction''s Rosters and Courses');

create temp table le5_p_classes as select my_classes() r;
select t_ok((select (select array_agg((x ->> 'id')::uuid order by x ->> 'id') from jsonb_array_elements(r -> 'campus') x)
                    = (select array_agg(c order by c::text) from unnest(le5_campus_classes('Riverbend Elementary')) c) from le5_p_classes),
            'My classes lists every class at their campus, and none at another');
select t_ok((class_gradebook(le5_class('Math, Grade 3')) ->> 'viewer') = 'campus'
              and (select r ->> 'viewer' = 'campus' from (select class_gradebook(le5_class('Reading, Grade 3')) r) x),
            'A class at their campus opens read-only');
select t_ok(not t_allowed(class_gradebook(le5_class('Biology'))), 'and a class at another campus is refused');

create temp table le5_p_campus as select campus_grading_timeliness() r;
select t_ok((select t_allowed(r) and jsonb_array_length(r -> 'teachers') > 0 from le5_p_campus), 'Campus grading shows their teachers');
select t_ok((select bool_and((i ->> 'class')::uuid = any (le5_campus_classes('Riverbend Elementary')))
               from le5_p_campus, jsonb_array_elements(r -> 'teachers') t, jsonb_array_elements(t -> 'items') i),
            'with only their campus''s overdue grading');

create temp table le5_p_tracker as select notice_tracker() r;
select t_ok((select t_allowed(r) and jsonb_array_length(r -> 'campuses') = 1 and r -> 'campuses' -> 0 ->> 'key' = 'RBE' from le5_p_tracker),
            'The notice tracker is for their campus only');
select t_ok((select jsonb_array_length(r -> 'twelve_week') >= 1 and (select sum((t ->> 'overdue')::int) from jsonb_array_elements(r -> 'teachers') t) >= 1
               from le5_p_tracker),
            'with the demo''s 12-week notice waiting and the teacher''s overdue notice counted');
select t_ok((select bool_and(x ->> 'class_name' not like 'Biology%') from le5_p_tracker, jsonb_array_elements(r -> 'teachers') t,
                                                                         jsonb_array_elements(t -> 'items') x),
            'and none of another campus''s notices');

create temp table le5_p_elig as select eligibility_watch(null) r;
select t_ok((select t_allowed(r) and jsonb_array_length(r -> 'periods') > 0 and jsonb_array_length(r -> 'students') > 0 from le5_p_elig),
            'Eligibility shows the grading periods and the students on the watch');
select t_ok((select bool_and(c ->> 'class' like 'Math, Grade 3%' or c ->> 'class' like 'Reading, Grade 3%' or c ->> 'class' like 'Kindergarten%')
               from le5_p_elig, jsonb_array_elements(r -> 'students') s, jsonb_array_elements(s -> 'classes') c),
            'from their campus''s classes only');
select t_ok(t_allowed(materials_coverage()) and t_allowed(material_reviews()), 'TEKS coverage and Material reviews are open to them');
select t_ok(not t_allowed(class_tools(le5_class('Math, Grade 3'))), 'Class tools is for the class''s teachers, not the principal');

-- ===================================================================== The Chief Academic Officer
select le5_as('learning_cao');
insert into le5_seen values ('cao', le5_screens());
select t_ok((select screens from le5_seen where persona = 'cao') @> (select array_agg(screen) from le5_all where screen not in ('Class tools', 'Live class', 'Grade work', 'Class notices')),
            'The Chief Academic Officer gets every screen but Class tools, Live class, Grade work and Class notices, which are a teacher''s');
select t_ok(t_allowed(materials_coverage()) and jsonb_array_length(materials_coverage() -> 'courses') > 0
              and jsonb_array_length(material_reviews() -> 'requests') > 0 and (material_reviews() ->> 'can_decide')::boolean,
            'with the district''s TEKS coverage and the review requests to decide');
select t_ok((curriculum_library(null, null) ->> 'can_approve')::boolean
              and jsonb_array_length(curriculum_library(null, null) -> 'to_approve') > 0,
            'and the library''s materials waiting for approval');

-- ===================================================================== Someone the stack isn't for
select le5_as('campus_custodian');
insert into le5_seen values ('custodian', le5_screens());
select t_ok((select screens from le5_seen where persona = 'custodian') = '{}', 'The custodian gets none of the stack''s screens');
select t_ok(coalesce(jsonb_array_length(nullif(my_classes() -> 'teaching', 'null'::jsonb)), 0) = 0 and not t_allowed(class_gradebook(le5_class('Math, Grade 3')))
              and not t_allowed(campus_grading_timeliness()) and not t_allowed(eligibility_watch(null)),
            'and the readers give them no class and no student');

-- ===================================================================== The superintendent
select le5_as('supt_learning');
insert into le5_seen values ('supt', le5_screens());
select t_ok((select screens from le5_seen where persona = 'supt') = (select array_agg(screen order by sort) from le5_all),
            'The superintendent, who reads everything, gets every screen');

-- ===================================================================== Not signed in
select set_config('request.jwt.claim.sub', '', false);
select t_ok(not t_allowed(learning_app_teks()) and not t_allowed(learning_app_courses())
              and learning_app_teks() -> 'standards' is null and learning_app_courses() -> 'courses' is null,
            'Nobody signed in reads the TEKS or the catalog through the phone''s readers');
select t_ok(jsonb_array_length(my_app_areas()) = 0, 'and sees no screen');
reset role;
