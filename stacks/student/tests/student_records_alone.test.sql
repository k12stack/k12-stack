-- Student Records used by itself (0530): enrollment, roll, and a period's grades with no gradebook.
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
select t_ok(t_allowed(create_organization('Alone ISD', '{student_records}', true)), 'A district starts with Student Records only');
reset role;
select _sis_setup(id) from organizations where slug = 'alone-isd';
set role authenticated;
select t_ok(pg_temp.hat('Director') and pg_temp.loaded('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"},{"kind":"location","key":"SES","name":"Southside Elementary"}]') = 'Committed', 'It has two schools');
select t_ok(pg_temp.hat('System Architect') and t_allowed(save_org_unit('campus_nes', 'Northside Elementary', 'campus', 'cao', null, 'NES')) and t_allowed(save_org_unit('campus_ses', 'Southside Elementary', 'campus', 'cao', null, 'SES')), 'on its org chart');
select t_ok(pg_temp.loaded('people', '[{"email":"pat@alone.example","full_name":"Pat Moss","level":"3","employee_id":"E1","department":"NES","job_title":"Principal"},{"email":"tess@alone.example","full_name":"Tess Rowe","level":"1","employee_id":"E2","department":"NES","job_title":"Teacher"}]') = 'Committed', 'with a principal and a teacher');
select t_ok(pg_temp.loaded('courses', '[{"course_code":"X","title":"X"}]') ~ 'Director of Student Services', 'The architect doesn''t load courses');
select t_ok(pg_temp.hat('Director') and pg_temp.loaded('courses', '[{"course_code":"MATH3","title":"Math, Grade 3","subject":"Mathematics"},{"course_code":"READ3","title":"Reading, Grade 3"}]') = 'Committed', 'With Teaching and Learning off, the Director of Student Services loads the courses');
select t_ok(pg_temp.loaded('school_years', '[{"school_year":"This year","first_day":"' || (current_date - 60) || '","last_day":"' || (current_date + 120) || '"}]') = 'Committed'
  and pg_temp.loaded('grading_periods', '[{"school_year":"This year","order":"1","name":"First period","starts_on":"' || (current_date - 60) || '","ends_on":"' || (current_date - 20) || '"},{"school_year":"This year","order":"2","name":"Second period","starts_on":"' || (current_date - 19) || '","ends_on":"' || (current_date + 40) || '"}]') = 'Committed', 'the school year and its grading periods');
select t_ok(pg_temp.loaded('grading_periods', '[{"school_year":"Other","order":"1","name":"P","starts_on":"2026-01-01","ends_on":"2026-02-01"}]') ~ 'no school year called Other', 'A period in a year that isn''t loaded says so');
select t_ok(pg_temp.loaded('enrollment_codes', '[{"kind":"entry","code":"E1","label":"New to the district"},{"kind":"exit","code":"X1","label":"Moved away"}]') = 'Committed'
  and pg_temp.loaded('attendance_codes', '[{"code":"A","label":"Absent","kind":"absent"}]') = 'Committed', 'and its codes');
select pg_temp.in_('b1', 'pat@alone.example');
select t_ok(pg_temp.loaded('courses', '[{"course_code":"ART3","title":"Art"}]') ~ 'Director of Student Services', 'A principal doesn''t change the district''s courses');
select t_ok(pg_temp.loaded('students', '[{"student_id":"S-1","first_name":"Leo","last_name":"Rivera","birth_date":"2017-03-04","grade":"3","campus_key":"NES"},{"student_id":"S-2","first_name":"Mia","last_name":"Chen","birth_date":"2017-05-04","grade":"3","campus_key":"NES"}]') = 'Committed', 'The principal loads the students');
select t_ok(pg_temp.loaded('student_enrollments', '[{"student_id":"S-1","campus_key":"NES","grade":"3","entered_on":"' || (current_date - 60) || '","entry_code":"E1"},{"student_id":"S-2","campus_key":"NES","grade":"3","entered_on":"' || (current_date - 60) || '","exited_on":"' || (current_date - 5) || '","exit_code":"X1"}]') = 'Committed', 'and the days each came and left');
select t_ok((select count(*) from jsonb_array_elements(enrollment_overview() -> 'moves') m where m ->> 'student' = 'Mia Chen' and m ->> 'code' = 'Moved away') = 1, 'A student here since the first day who left last week shows in Entries and exits');
select t_ok(pg_temp.loaded('student_enrollments', '[{"student_id":"S-1","campus_key":"NES","entered_on":"' || (current_date - 58) || '"}]') ~ 'already enrolled', 'Two stays never overlap');
select t_ok(pg_temp.loaded('student_enrollments', '[{"student_id":"S-1","campus_key":"SES","entered_on":"' || (current_date - 58) || '"}]') ~ 'isn''t part of your role', 'and another campus''s students are not theirs to enter');
select t_ok(pg_temp.loaded('student_enrollments', '[{"student_id":"S-1","campus_key":"NES","entered_on":"' || (current_date - 60) || '","entry_code":"ZZ"}]') ~ 'no entry code ZZ', 'A code that isn''t on file is caught');
reset role;
select id as y from school_years \gset
set role authenticated;
select t_ok((schedule_overview() ->> 'alone')::boolean and jsonb_array_length(schedule_overview() -> 'courses') = 2, 'Scheduling has courses to pick');
select t_ok(t_allowed(save_schedule_section(:'y', (select id from records where key = 'NES'), (select id from courses where code = 'MATH3'), '01', '1', (select id from people where email = 'tess@alone.example'))), 'A section is made');
select t_ok(t_allowed(save_course_request((select id from students where local_id = 'S-1'), (select id from courses where code = 'MATH3'), 1, false)) and t_allowed(run_scheduler(:'y', (select id from records where key = 'NES'))), 'a student is seated');
select t_ok(t_allowed(publish_schedule(:'y', (select id from records where key = 'NES'))), 'and the schedule is published');
reset role;
select t_ok((select count(*) from classes) = 1 and (select count(*) from class_enrollments) = 1, 'which makes the class, with no other stack to make it');
select t_ok((select payload #>> '{sections,0,teacher_email}' = 'tess@alone.example' and payload #>> '{sections,0,students,0,student_id}' = 'S-1' and payload::text !~* 'rivera' from events where name = 'student.schedule.published' order by id desc limit 1), 'What goes out can be matched by a classroom program, and names no student');
set role authenticated;
select pg_temp.in_('b2', 'tess@alone.example');
reset role;
select id as cls from classes \gset
set role authenticated;
select t_ok(t_allowed(take_attendance(:'cls', (select max(day) from school_days where day <= current_date and kind = 'instruction' and day = current_date), '[]')) or not is_school_day(current_date, (select id from records where key = 'NES')), 'The teacher takes roll in it');
select pg_temp.in_('b1', 'pat@alone.example');
reset role; select day as d1 from school_days where kind = 'instruction' and day < current_date order by day desc limit 1 \gset
set role authenticated;
select t_ok(pg_temp.loaded('attendance_history', '[{"student_id":"S-1","day":"' || :'d1' || '","code":"A"}]') = 'Committed', 'This year''s absences come over from the old system');
select t_ok(pg_temp.said('attendance_history', '[{"student_id":"S-1","day":"' || :'d1' || '","code":"A"}]') = 'Already on file' and pg_temp.loaded('attendance_history', '[{"student_id":"S-1","day":"' || current_date || '","code":"A"}]') ~ 'before today', 'once, and never for today');
select t_ok(pg_temp.loaded('past_credits', '[{"student_id":"S-1","school_year":"Last year","school":"Old School","course_title":"Art","grade":"90","credit":"0.5"}]') = 'Committed'
  and pg_temp.said('past_credits', '[{"student_id":"S-1","school_year":"Last year","school":"Old School","course_title":"Art","grade":"90","credit":"0.5"}]') = 'Already on file', 'and so do courses already finished, once');
reset role; select t_ok(not exists (select 1 from events where name = 'student.attendance.absent') and (select count(*) from transcript_entries) = 1, 'No family is written to about an old absence'); set role authenticated;
select t_ok(pg_temp.loaded('period_grades', '[{"student_id":"S-1","course_code":"MATH3","grading_period":"Second period","grade":"88"}]') ~ 'has not opened', 'A period that isn''t open takes no grades');
select t_ok(t_allowed(set_grading_period_status(id, 'Open')) , 'The principal opens ' || name) from grading_periods where seq = 1;
select t_ok(pg_temp.loaded('period_grades', '[{"student_id":"S-1","course_code":"READ3","grading_period":"First period","grade":"91","teacher_email":"tess@alone.example"}]') = 'Committed', 'and loads a grade from another gradebook');
select t_ok(pg_temp.said('period_grades', '[{"student_id":"S-1","course_code":"READ3","grading_period":"First period","grade":"91"}]') ~ 'Already on file', 'Loading it again changes nothing');
select t_ok(pg_temp.loaded('period_grades', '[{"student_id":"S-1","course_code":"READ3","grading_period":"First period","grade":"140"}]') ~ '0 to 120', 'A grade out of range is caught');
select pg_temp.in_('b2', 'tess@alone.example');
select grades_overview() as g \gset
select t_ok(not (:'g'::jsonb ->> 'gradebook')::boolean and jsonb_array_length(:'g'::jsonb -> 'to_enter') = 1 and jsonb_array_length(:'g'::jsonb #> '{to_enter,0,students}') = 1, 'The teacher sees the class, ready to type grades into');
select t_ok(t_allowed(enter_class_grades(:'cls', (:'g'::jsonb #>> '{open,id}')::uuid, jsonb_build_object(:'g'::jsonb #>> '{to_enter,0,students,0,id}', '84'))), 'and types one');
select t_ok(grades_overview() #>> '{to_enter,0,students,0,grade}' = '84.00', 'It is on the report card');
select t_ok(not t_allowed(enter_class_grades(:'cls', (:'g'::jsonb #>> '{open,id}')::uuid, jsonb_build_object(gen_random_uuid()::text, '84'))), 'A student who isn''t in the class is refused');
select t_ok(not t_allowed(enter_period_grade('S-1', 'READ3', (:'g'::jsonb #>> '{open,id}')::uuid, 50)), 'and a teacher can''t set another course''s grade');
select pg_temp.in_('b1', 'pat@alone.example');
select t_ok(t_allowed(set_grading_period_status(id, 'Closed')), 'The period closes and report cards go out') from grading_periods where seq = 1;
select t_ok(pg_temp.loaded('period_grades', '[{"student_id":"S-1","course_code":"MATH3","grading_period":"First period","grade":"95"}]') ~ 'with the reason', 'A posted grade is never replaced by a file');
reset role;
insert into org_stacks (org_id, stack_id) values (current_org(), 'learning');
set role authenticated;
select pg_temp.in_('a1', 'gina@alone.example');
select t_ok(not t_allowed(save_course('SCI3', 'Science')), 'When Teaching and Learning is turned on, the catalog goes back to it');
select pg_temp.in_('b2', 'tess@alone.example');
select t_ok(enter_class_grades(:'cls', (:'g'::jsonb #>> '{open,id}')::uuid, '{}') ->> 'reason' ~ 'gradebook', 'and grades come from the gradebook');
