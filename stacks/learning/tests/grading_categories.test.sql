-- fixture: none
-- 0831: a class's own categories and weights, the district's default and its lock, and every average that reads them.
\i stacks/student/tests/sis_fixture.sql
\set P1 'f5000000-0000-0000-0000-000000000001'
insert into grading_periods (id, year, seq, name, starts_on, ends_on, status) values (:'P1', :'YEAR', 1, 'First nine weeks', current_date - 60, current_date + 5, 'Open');
insert into academic_sessions (id, name, kind, starts_on, ends_on) values ('a5000000-0000-0000-0000-000000000831', 'Six weeks A', 'grading_period', current_date - 60, current_date - 1);
update courses set academic = true, uil_exempt = false;
insert into role_assignments (person_id, department_id, role) select :'STUD', id, 'Director' from org_units where id = 'curriculum_instruction';
select _start_categories(:'CLS'), _start_categories(:'CLS2') \g /dev/null
create function pg_temp.cat(p text) returns uuid language sql security definer as $$ select id from grading_categories where class = 'f4200000-0000-0000-0000-000000000001' and name = p $$;
create function pg_temp.set_to(p_key text, p_value jsonb) returns void language sql security definer as $$ update settings set value = p_value where key = p_key $$;
insert into assignments (id, class, title, category, points, status, publish_at, due_at, created_by) values
  ('f7000000-0000-0000-0000-000000000001', :'CLS', 'Essay', pg_temp.cat('Assessments'), 100, 'published', now() - interval '20 days', now() - interval '10 days', :'TCH'),
  ('f7000000-0000-0000-0000-000000000002', :'CLS', 'Set 1', pg_temp.cat('Daily work'), 100, 'published', now() - interval '20 days', now() - interval '9 days', :'TCH');
insert into grades (assignment, student, score, graded_by) values ('f7000000-0000-0000-0000-000000000001', :'AVA', 60, :'TCH'), ('f7000000-0000-0000-0000-000000000002', :'AVA', 100, :'TCH'),
  ('f7000000-0000-0000-0000-000000000001', :'CAL', 90, :'TCH'), ('f7000000-0000-0000-0000-000000000002', :'CAL', 90, :'TCH');
create function pg_temp.avgs() returns text language sql security definer as $$ select _class_average('f4200000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-000000000001', false) || ' ' || _period_average('f4200000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-000000000001', current_date - 60, current_date) $$;
set role authenticated;

-- ===== The teacher =====
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false) \g /dev/null
select t_ok(class_categories(:'CLS') @> '{"locked": false, "same": true, "total": 100}' and jsonb_array_length(class_categories(:'CLS') -> 'categories') = 2 and class_categories(:'CLS') -> 'categories' -> 0 @> '{"name": "Assessments", "weight": 60, "work": 1}', 'A teacher sees the class''s categories, their percents and how much work is in each');
select t_ok(pg_temp.avgs() = '76.0 76.0', 'With 60 and 40 Ava has 76');
select t_ok(save_categories(:'CLS', jsonb_build_array(jsonb_build_object('id', pg_temp.cat('Assessments'), 'name', 'Tests', 'weight', 80), jsonb_build_object('id', pg_temp.cat('Daily work'), 'name', 'Daily work', 'weight', 20))) @> '{"allowed": true, "changed": 1}', 'She makes tests 80 and daily work 20; one average changes, and Cal''s does not');
select t_ok(pg_temp.avgs() = '68.0 68.0', 'and Ava''s is 68, in the class and in the period');
select t_ok((select (s ->> 'average')::numeric from jsonb_array_elements(class_gradebook(:'CLS') -> 'students') s where s ->> 'id' = :'AVA') = 68 and class_gradebook(:'CLS') -> 'assignments' @> '[{"title": "Essay", "category": "Tests"}]', 'The gradebook says so, and the essay is still in the renamed category');
select t_ok(t_allowed(post_class_grades(:'CLS', :'P1')), 'She posts the period');
reset role;
select t_ok((select grade from posted_grades where student = :'AVA' and period = :'P1') = 68, 'The report card carries the new average');
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false) \g /dev/null
select t_ok(eligibility_watch('a5000000-0000-0000-0000-000000000831')::text ~ 'Sample, Ava', 'and at 68 she is on the eligibility watch, where 76 was not');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false) \g /dev/null
select t_ok(save_categories(:'CLS', '[{"name": "A", "weight": 50}, {"name": "B", "weight": 45}]') ->> 'reason' ~ 'add up to 95' and save_categories(:'CLS', '[{"name": "A", "weight": 50}, {"name": " a", "weight": 50}]') ->> 'reason' ~ 'same name'
   and save_categories(:'CLS', '[]') ->> 'reason' ~ '1 to 12' and not t_allowed(save_categories(:'CLS', '[{"name": "", "weight": 100}]')) and not t_allowed(save_categories(:'CLS', '[{"name": "A", "weight": -5}, {"name": "B", "weight": 105}]')) and not t_allowed(save_categories(:'CLS', '[{"id": "f7000000-0000-0000-0000-000000000009", "name": "A", "weight": 100}]')),
  'The percents add up to 100, names are different, and nothing is negative or from another class');
select t_ok(save_categories(:'CLS', jsonb_build_array(jsonb_build_object('id', pg_temp.cat('Tests'), 'name', 'Tests', 'weight', 100))) @> '{"allowed": false, "choose": true, "names": "Daily work"}', 'A category with work in it isn''t taken out before she says where the work goes');
select t_ok(t_allowed(save_categories(:'CLS', jsonb_build_array(jsonb_build_object('id', pg_temp.cat('Tests'), 'name', 'All work', 'weight', 100, 'drop', 1)), 'All work')) and pg_temp.avgs() = '100.0 100.0', 'then it moves there, and the lowest score is left out');
select t_ok(t_allowed(save_categories(:'CLS', null, 'Daily work')) and pg_temp.avgs() = '80.0 80.0', 'She can take the district''s own set back');
select t_ok(t_allowed(save_categories(:'CLS', jsonb_build_array(jsonb_build_object('id', pg_temp.cat('Assessments'), 'name', 'Daily work', 'weight', 60), jsonb_build_object('id', pg_temp.cat('Daily work'), 'name', 'Assessments', 'weight', 40)))), 'Two categories can trade names');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH2')::text, false) \g /dev/null
select t_ok(not t_allowed(class_categories(:'CLS')) and not t_allowed(save_categories(:'CLS')), 'Another teacher can''t look or change');

-- ===== The district =====
select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false) \g /dev/null
select t_ok(set_setting('lms_categories', '"Homework 30, Tests 60"') ->> 'reason' ~ 'adding up to 100' and set_setting('lms_categories', '"Homework"') ->> 'reason' ~ 'adding up to 100', 'The curriculum office is told how to write the set');
select t_ok(t_allowed(set_setting('lms_categories', '"Homework 30, Quizzes 20, Tests 50"')), 'and sets it');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false) \g /dev/null
select save_class('MATH4', 'RBE', 'This year', '09', '5') ->> 'id' as c9 \gset
reset role;
select t_ok((select string_agg(name || ' ' || trim_scale(weight), ', ' order by name) from grading_categories where class = :'c9') = 'Homework 30, Quizzes 20, Tests 50', 'A new class starts with them');
update grading_categories set name = 'Labs' where class = :'c9' and name = 'Quizzes';
set role authenticated;
select save_class('MATH4', 'RBE', 'This year', '09', '6') \g /dev/null
reset role;
select t_ok((select count(*) from grading_categories where class = :'c9') = 3, 'Loading the class again adds nothing to what the class has');
select pg_temp.set_to('lms_categories_locked', 'true') \g /dev/null
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false) \g /dev/null
select t_ok(class_categories(:'CLS') @> '{"locked": true, "same": false}' and save_categories(:'CLS', '[{"name": "A", "weight": 100}]') ->> 'reason' ~ 'Your district sets', 'While the district holds them a teacher can''t change them');
select t_ok(save_categories(:'CLS') @> '{"choose": true}' and t_allowed(save_categories(:'CLS', null, 'Tests')), 'only take the district''s');
select t_ok(class_categories(:'CLS') @> '{"same": true}', 'and then the class matches');
select t_ok(t_allowed(set_drop_lowest(pg_temp.cat('Homework'), 1)), 'How many low scores to leave out is still hers');

-- ===== A class from a published schedule, and a copy =====
reset role;
insert into classes (id, course, campus, session, section, period, name) values ('f4200000-0000-0000-0000-000000000012', :'CRS', :'RBE', :'SESS', '12', '3', 'Math 4 - P3');
insert into class_staff (class, person, role) values ('f4200000-0000-0000-0000-000000000012', :'TCH', 'teacher');
select t_ok(pg_get_functiondef('learning_on_schedule_published(bigint)'::regprocedure) ~ '_start_categories\(cls\)', 'A class made from a schedule gets categories too');
select _start_categories('f4200000-0000-0000-0000-000000000012'), pg_temp.set_to('lms_categories_locked', 'false') \g /dev/null
set role authenticated;
select save_categories(:'CLS', jsonb_build_array(jsonb_build_object('id', pg_temp.cat('Tests'), 'name', 'Projects', 'weight', 70), jsonb_build_object('id', pg_temp.cat('Homework'), 'name', 'Homework', 'weight', 30)), 'Homework') \g /dev/null
select t_ok(copy_class(:'CLS', 'f4200000-0000-0000-0000-000000000012', 7) @> '{"work": 2, "no_category": 0}', 'The class is copied');
reset role;
select t_ok((select string_agg(name || ' ' || trim_scale(weight), ', ' order by name) from grading_categories where class = 'f4200000-0000-0000-0000-000000000012') = 'Homework 30, Projects 70', 'and the copy has the same categories, adding up to 100');
select t_ok(_category_list('Daily work 40%, Major grades 60 %') = '[{"name": "Daily work", "weight": 40}, {"name": "Major grades", "weight": 60}]' and _category_list('A 50, a 50') is null and _category_list('') is null, 'The list is read however the percents are written');
