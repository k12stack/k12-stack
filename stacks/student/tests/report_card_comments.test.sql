-- fixture: none
-- 0784: the teacher's comment for each student goes out with the posted grades, and Student Services sets a course's extra weight.
\i stacks/student/tests/sis_fixture.sql
\set P1 'f5000000-0000-0000-0000-000000000001'
insert into grading_periods (id, year, seq, name, starts_on, ends_on, status) values (:'P1', :'YEAR', 1, 'First nine weeks', current_date - 40, current_date + 20, 'Upcoming');
create function kid(p_student uuid) returns jsonb language sql as $$
  select k from jsonb_array_elements(grades_overview() -> 'my_classes') c, jsonb_array_elements(c -> 'kids') k where k ->> 'id' = p_student::text $$;

set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(kid(:'AVA') is null and grades_overview() -> 'weights' = 'null', 'With no period open there is no one to write to, and a teacher sets no weights');
reset role; update grading_periods set status = 'Open'; set role authenticated;
select t_ok(kid(:'AVA') ->> 'name' like '%, Ava', 'The class list comes with the open period');
select t_ok(t_allowed(post_class_grades(:'CLS', :'P1', jsonb_build_object(:'AVA', 'Reads aloud with care.', :'CAL', 'Ask about missing work.')))
  and kid(:'AVA') ->> 'comment' = 'Reads aloud with care.', 'The comments are posted and read back');
select t_ok(t_allowed(post_class_grades(:'CLS', :'P1', jsonb_build_object(:'CAL', ''))) and kid(:'CAL') ->> 'comment' is null and kid(:'AVA') ->> 'comment' = 'Reads aloud with care.',
  'A comment sent empty comes off, and one not sent stays');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH2')::text, false);
select t_ok(kid(:'AVA') is null, 'Another teacher reads none of it');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok(report_card(:'AVA', :'P1')::text like '%Reads aloud with care.%', 'The report card carries the comment');
select t_ok(not t_allowed(set_course_weight(:'CRS', 5, 'Honors')), 'The counselor can''t set a weight');

select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false);
select t_ok(not (grades_overview() #>> '{weights,on}')::boolean and jsonb_array_length(grades_overview() #> '{weights,courses}') > 0, 'Student Services sees every course and that the weighted average is off');
select t_ok(not t_allowed(set_course_weight(:'CRS', -1)) and not t_allowed(set_course_weight(:'CRS', 100)) and not t_allowed(set_course_weight(gen_random_uuid(), 5)), 'A weight is 0 to under 100, on a real course');
select t_ok(t_allowed(set_course_weight(:'CRS', 5, 'Honors')), 'It saves a course''s extra points');
select t_ok(exists (select 1 from jsonb_array_elements(grades_overview() #> '{weights,courses}') w
  where w ->> 'id' = :'CRS' and (w ->> 'extra')::numeric = 5 and w ->> 'label' = 'Honors'), 'and reads them back');
reset role;
insert into transcript_entries (student, course, course_title, subject, grade, credit_attempted, credit_earned, year_name) values (:'AVA', :'CRS', 'Math 4', 'Math', 90, 1, 1, 'This year');
update settings set value = 'true' where key = 'sis_gpa_weighted';
select t_ok((_student_gpa(:'AVA') ->> 'average')::numeric = 90 and (_student_gpa(:'AVA') ->> 'weighted')::numeric = 95, 'and the weighted average uses them');
