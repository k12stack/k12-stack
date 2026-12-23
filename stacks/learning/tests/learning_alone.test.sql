-- Teaching and Learning used by itself (0530): a class with real students, a grade, a notice, and a finished grading period.
create function pg_temp.in_(p_n text, p_mail text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"20000000-0000-0000-0000-0000000000%s","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"%s","user_metadata":{"full_name":"Gina Ortiz"}}', p_n, p_mail), false) $$;
create function pg_temp.loaded(p_kind text, p_rows text) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows::jsonb, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.said(p_kind text, p_rows text) returns text language sql as $$
  select string_agg(x ->> 'message', '; ') from jsonb_array_elements(import_rows(p_kind, p_rows::jsonb, true, 'x.csv') -> 'results') x $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
insert into auth.users (id, email, email_confirmed_at, is_anonymous) select ('20000000-0000-0000-0000-0000000000' || x.n)::uuid, x.mail, now(), false
  from (values ('a1', 'gina@alone.example'), ('b1', 'pat@alone.example'), ('b2', 'tess@alone.example'), ('b3', 'cass@alone.example'), ('b4', 'dee@alone.example')) x(n, mail);
select set_config('k12.org', '', false);
set role authenticated;
select pg_temp.in_('a1', 'gina@alone.example');
select t_ok(t_allowed(create_organization('Alone ISD', '{learning}', true)), 'A district starts with Teaching and Learning only');
select t_ok(pg_temp.hat('Director') and pg_temp.loaded('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"},{"kind":"location","key":"SES","name":"Southside Elementary"}]') = 'Committed', 'It has two schools');
select t_ok(pg_temp.hat('System Architect') and t_allowed(save_org_unit('campus_nes', 'Northside Elementary', 'campus', 'cao', null, 'NES')) and t_allowed(save_org_unit('campus_ses', 'Southside Elementary', 'campus', 'cao', null, 'SES')), 'on its org chart');
select t_ok(pg_temp.loaded('people', '[{"email":"pat@alone.example","full_name":"Pat Moss","level":"3","employee_id":"E1","department":"NES","job_title":"Principal"},{"email":"tess@alone.example","full_name":"Tess Rowe","level":"1","employee_id":"E2","department":"NES","job_title":"Teacher"}]') = 'Committed', 'with a principal and a teacher');
reset role;
select t_ok(not _stack_on('student') and (select count(*) from role_capabilities where org_id = current_org() and capability in ('campus.students.view', 'campus.family.manage')) = 10, 'Student Records is off, and the campus roles may still keep students: the same ten grants it gives');
set role authenticated;
select t_ok((select count(*) from jsonb_array_elements(my_import_kinds('learning') -> 'kinds') k where k ->> 'kind' in ('students', 'student_families', 'school_years', 'school_calendar')) = 4, 'Its Import screen offers students, families and the school year');
select t_ok(pg_temp.hat('Director') and pg_temp.loaded('school_years', '[{"school_year":"This year","first_day":"' || (current_date - 60) || '","last_day":"' || (current_date + 120) || '"}]') = 'Committed', 'The Director loads the school year');
select t_ok((select status = 'Current' from school_years) and (select count(*) > 100 from school_days where kind = 'instruction'), 'It is the current one, with its weekdays filled in');
select t_ok(pg_temp.loaded('school_calendar', '[{"school_year":"Another","day":"' || current_date || '","kind":"holiday"}]') ~ 'no school year called Another', 'A day in a year that isn''t loaded says so');
select t_ok(pg_temp.loaded('school_calendar', '[{"school_year":"This year","day":"' || (current_date + 7) || '","kind":"holiday","campus_key":"XXX"}]') ~ 'no campus with the key XXX', 'and a campus key that is wrong never becomes a day off for everyone');
select t_ok(pg_temp.loaded('academic_sessions', '[{"name":"Year","kind":"school_year","starts_on":"' || (current_date - 60) || '","ends_on":"' || (current_date + 120) || '"},{"name":"First period","kind":"grading_period","starts_on":"' || (current_date - 60) || '","ends_on":"' || (current_date + 1) || '","parent":"Year"},{"name":"Last period","kind":"grading_period","starts_on":"' || (current_date + 60) || '","ends_on":"' || (current_date + 120) || '","parent":"Year"}]') = 'Committed'
  and pg_temp.loaded('courses', '[{"course_code":"MATH3","title":"Math, Grade 3","foundation":"yes"}]') = 'Committed', 'with its terms and a course');
select t_ok(pg_temp.loaded('students', '[{"student_id":"S-1","first_name":"Leo","last_name":"Rivera","birth_date":"2017-03-04","campus_key":"NES"}]') ~ 'Only campus staff', 'The office of Curriculum and Instruction still can''t load a student');
select pg_temp.in_('b1', 'pat@alone.example');
select t_ok(pg_temp.loaded('students', '[{"student_id":"S-1","first_name":"Leo","last_name":"Rivera","birth_date":"2017-03-04","grade":"3","campus_key":"NES"},{"student_id":"S-2","first_name":"Mia","last_name":"Chen","birth_date":"2017-05-04","grade":"3","campus_key":"NES"}]') = 'Committed', 'The principal loads the students');
select t_ok(pg_temp.loaded('students', '[{"student_id":"S-9","first_name":"Ana","last_name":"Diaz","birth_date":"2017-05-04","campus_key":"SES"}]') ~ 'Only campus staff', 'of their own campus and no other');
select t_ok(pg_temp.loaded('student_families', '[{"student_id":"S-1","full_name":"Maria Rivera","email":"maria@family.example","relationship":"parent","primary_caregiver":"yes"}]') = 'Committed', 'and a parent');
select t_ok(pg_temp.loaded('classes', '[{"course_code":"MATH3","campus_key":"NES","term":"Year","section":"01","teacher_email":"tess@alone.example"}]') = 'Committed'
  and pg_temp.loaded('enrollments', '[{"course_code":"MATH3","campus_key":"NES","term":"Year","section":"01","student_id":"S-1"},{"course_code":"MATH3","campus_key":"NES","term":"Year","section":"01","student_id":"S-2"}]') = 'Committed', 'then the class and its list');
select pg_temp.in_('b2', 'tess@alone.example');
select t_ok(pg_temp.loaded('students', '[{"student_id":"S-3","first_name":"Ana","last_name":"Diaz","birth_date":"2017-05-04","campus_key":"NES"}]') ~ 'Only campus staff', 'A teacher doesn''t load students');
select id as cls from classes \gset
select t_ok(jsonb_array_length(class_gradebook(:'cls') -> 'students') = 2, 'The teacher opens a gradebook with the students in it');
select grade_posting(:'cls') as gp \gset
select t_ok((:'gp'::jsonb ->> 'here')::boolean and jsonb_array_length(:'gp'::jsonb -> 'periods') = 1 and :'gp'::jsonb #>> '{periods,0,name}' = 'First period', 'and is offered the grading period that has started');
select t_ok(t_allowed(post_class_grades(:'cls', (:'gp'::jsonb #>> '{periods,0,id}')::uuid)), 'The teacher finishes the period');
select t_ok(grade_posting(:'cls') #>> '{periods,0,posted_at}' is not null, 'and the gradebook says when');
select t_ok(not t_allowed(post_class_grades(:'cls', (select id from academic_sessions where name = 'Last period'))) and not t_allowed(post_class_grades(:'cls', (select id from academic_sessions where name = 'Year'))), 'Not a period that hasn''t started, and not a whole year');
reset role;
select payload as ev from events where name = 'learning.grades.posted' order by id desc limit 1 \gset
select t_ok(:'ev'::jsonb ->> 'course_code' = 'MATH3' and :'ev'::jsonb ->> 'grading_period' = 'First period' and :'ev'::jsonb ->> 'campus_key' = 'NES' and :'ev'::jsonb ->> 'teacher_email' = 'tess@alone.example'
  and :'ev'::jsonb #>> '{grades,0,student_id}' ~ '^S-', 'What goes out can be matched by another student system');
select t_ok(:'ev' !~* 'rivera|chen|mia', 'and names no student');
-- turned on later, Student Records takes its place back
insert into org_stacks (org_id, stack_id) values (current_org(), 'student');
select t_ok((select count(*) from role_capabilities where org_id = current_org() and capability in ('campus.students.view', 'campus.family.manage')) = 10, 'Turning Student Records on adds no second set');
set role authenticated;
select t_ok(not (grade_posting(:'cls') ->> 'here')::boolean, 'and posting moves to Report cards');
select pg_temp.in_('a1', 'gina@alone.example');
select t_ok(not t_allowed(save_school_year('Next', current_date + 200, current_date + 400)), 'and the calendar goes back to Student Services');
