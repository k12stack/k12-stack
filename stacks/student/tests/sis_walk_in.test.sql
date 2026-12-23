-- fixture: none
-- One student's schedule (0408): classes that fit together, placed all at once and on the teachers' rosters the same day.
\i stacks/student/tests/sis_fixture.sql
\set A 'f4000000-0000-0000-0000-0000000000a1'
\set B 'f4000000-0000-0000-0000-0000000000a2'
\set C 'f4000000-0000-0000-0000-0000000000a3'
\set D 'f4000000-0000-0000-0000-0000000000a4'
\set E 'f4000000-0000-0000-0000-0000000000a5'
insert into courses (id, code, title, subject, credit) values (:'A', 'WA', 'Algebra', 'Math', 1), (:'B', 'WB', 'Biology', 'Science', 1), (:'C', 'WC', 'Choir', 'Art', 1), (:'D', 'WD', 'Dance', 'Art', 1), (:'E', 'WE', 'Extra', 'Art', 1);
insert into schedule_sections (id, year, campus, course, section, period, teacher, seats, status) values
  ('f5000000-0000-0000-0000-000000000001', :'YEAR', :'RBE', :'A', '01', '1', :'TCH', 10, 'Published'), ('f5000000-0000-0000-0000-000000000002', :'YEAR', :'RBE', :'A', '02', '2', :'TCH', 2, 'Published'),
  ('f5000000-0000-0000-0000-000000000003', :'YEAR', :'RBE', :'B', '01', '1', :'TCH2', 10, 'Published'), ('f5000000-0000-0000-0000-000000000004', :'YEAR', :'RBE', :'C', '01', '3', null, 10, 'Draft'),
  ('f5000000-0000-0000-0000-000000000005', :'YEAR', :'RBE', :'D', '01', '3', :'TCH2', 1, 'Published'), ('f5000000-0000-0000-0000-000000000006', :'YEAR', :'OAK', :'E', '01', '4', :'TCH2', 5, 'Published');
create function go(p uuid) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', p)::text, false) $$;
create function periods(p jsonb) returns text language sql as $$ select string_agg((x ->> 'course') || ' ' || (x ->> 'period'), ', ' order by x ->> 'period') from jsonb_array_elements(p -> 'classes') x $$;
grant execute on function go(uuid), periods(jsonb) to authenticated;
set role authenticated;
select go(:'TCH');
select t_ok(not t_allowed(suggest_schedule(:'AVA', :'YEAR', array[:'A']::uuid[])) and not t_allowed(place_student(:'AVA', array['f5000000-0000-0000-0000-000000000001']::uuid[], 'x')), 'A teacher doesn''t place students');
select go(:'CNS');
select t_ok(not t_allowed(suggest_schedule(:'BEN', :'YEAR', array[:'E']::uuid[])), 'nor a counselor one at another campus');
select suggest_schedule(:'AVA', :'YEAR', array[:'A', :'B', :'C']::uuid[]) as s \gset
select t_ok(periods(:'s'::jsonb) = 'Biology 1, Algebra 2, Choir 3' and :'s'::jsonb -> 'left_out' = '[]', 'Biology only meets first period, so Algebra moves to second, though first has more room');
select suggest_schedule(:'AVA', :'YEAR', array[:'A', :'C', :'D', :'E']::uuid[]) as s \gset
select t_ok(jsonb_array_length(:'s'::jsonb -> 'classes') = 2 and :'s' like '%Meets at the same time as the other courses%' and :'s' like '%No section at this campus%', 'What doesn''t fit is left out, with the reason');
reset role; select t_ok(not exists (select 1 from schedule_seats), 'A suggestion saves nothing'); set role authenticated;
select t_ok(not t_allowed(place_student(:'AVA', array['f5000000-0000-0000-0000-000000000002']::uuid[], ' ')), 'Placing needs a reason');
select t_ok(place_student(:'AVA', array['f5000000-0000-0000-0000-000000000001', 'f5000000-0000-0000-0000-000000000003']::uuid[], 'New here') ->> 'reason' like '%already has a class that period. Nothing was changed.', 'Two classes in one period are refused');
select t_ok(not t_allowed(place_student(:'AVA', array['f5000000-0000-0000-0000-000000000006']::uuid[], 'New here')), 'and a class at another campus');
reset role; select t_ok(not exists (select 1 from schedule_seats) and not exists (select 1 from schedule_changes), 'with nothing half done'); set role authenticated;
select place_student(:'AVA', array['f5000000-0000-0000-0000-000000000002', 'f5000000-0000-0000-0000-000000000003', 'f5000000-0000-0000-0000-000000000004']::uuid[], 'New to the district') as p \gset
select t_ok(:'p'::jsonb @> '{"allowed": true, "classes": 3, "sent": 2, "waiting": 1}', 'Placed in three: two go to their teachers now, and the one still in draft waits for the schedule');
reset role;
select t_ok((select count(*) from class_enrollments e join classes c on c.id = e.class where e.student = :'AVA' and c.source_id like 'sis:f5000000%') = 2, 'The student is on both rosters');
select t_ok((select count(*) from schedule_changes where student = :'AVA' and reason = 'New to the district') = 3 and (select status from schedule_sections where id = 'f5000000-0000-0000-0000-000000000004') = 'Draft', 'and the reason is kept');
insert into schedule_seats (section, student) values ('f5000000-0000-0000-0000-000000000005', :'CAL');
set role authenticated;
select t_ok(suggest_schedule(:'AVA', :'YEAR', array[:'A', :'D']::uuid[]) -> 'left_out' @> '[{"why": "Already in this course"}, {"why": "Every section is full"}]', 'A course the student has, and one that is full, say so');

-- ===== The master schedule and requests from a sheet =====
reset role;
create function load1(p_kind text, p_row jsonb) returns text language sql as $$ select (import_rows(p_kind, jsonb_build_array(p_row), true) -> 'results' -> 0) ->> 'message' $$; grant execute on function load1(text, jsonb) to authenticated;
update people set email = 'tch2@example.test' where id = :'TCH2';
set role authenticated;
\set R '{"school_year": "This year", "campus_key": "RBE", "course_code": "WE", "section": "01", "period": "6", "teacher_email": "TCH2@example.test", "room": "Lab", "seats": "12"}'
select load1('schedule_sections', :'R'), load1('schedule_sections', :'R'::jsonb || '{"seats": "14"}');
select t_ok((select count(*) || ' ' || max(x ->> 'seats') from jsonb_array_elements(schedule_overview(:'YEAR') -> 'sections') x where x ->> 'period' = '6') = '1 14', 'A section comes in from a sheet, and the same row again changes it');
select t_ok(load1('schedule_sections', :'R'::jsonb || '{"course_code": "WD", "section": "09"}') like '%already has a section that period%' and load1('schedule_sections', :'R'::jsonb || '{"section": "02", "term": "Winter"}') like '%no term named Winter%', 'A double booking and a term nobody made are refused');
select load1('course_requests', '{"student_number": "S-1001", "course_code": "WE", "priority": "2"}'), load1('course_requests', '{"student_number": "S-1001", "course_code": "WD", "alternate": "Yes"}');
select t_ok((select count(*) from jsonb_array_elements(student_schedule(:'AVA') -> 'requests')) = 2 and load1('course_requests', '{"student_number": "S-2001", "course_code": "WE"}') like '%aren''t part of your role%', 'Requests come in the same way, for one''s own students');

-- ===== What a second reading found =====
select load1('schedule_sections', '{"school_year": "This year", "campus_key": "RBE", "course_code": "WE", "section": "01", "period": "6", "seats": "9"}');
reset role;
select t_ok((select room = 'Lab' and teacher = :'TCH2' and seats = 9 from schedule_sections where period = '6' and course = :'E'), 'A blank cell in the sheet keeps the teacher and room that were there');
-- Algebra meets eight times in first period with plenty of room and once in second: second is still found
insert into schedule_sections (year, campus, course, section, period, teacher, seats, status) select :'YEAR', :'RBE', :'A', 'x' || n, '1', null, 30, 'Published' from generate_series(1, 8) n;
insert into school_terms (id, year, seq, name, starts_on, ends_on) select 'f6000000-0000-0000-0000-000000000001', id, 1, 'Over', starts_on, current_date - 1 from school_years where id = :'YEAR';
insert into schedule_sections (id, year, campus, course, section, period, teacher, seats, status, term) values ('f5000000-0000-0000-0000-000000000011', :'YEAR', :'RBE', :'E', '09', '5', :'TCH', 30, 'Published', 'f6000000-0000-0000-0000-000000000001');
set role authenticated;
select t_ok(periods(suggest_schedule(:'CAL', :'YEAR', array[:'A', :'B']::uuid[])) = 'Biology 1, Algebra 2', 'A crowd of sections in one period doesn''t hide the one that fits');
select t_ok(periods(suggest_schedule(:'CAL', :'YEAR', array[:'E']::uuid[])) = 'Extra 6' and place_student(:'CAL', array['f5000000-0000-0000-0000-000000000011']::uuid[], 'x') ->> 'reason' like '%its term is over%', 'A class whose term is over isn''t offered, or taken');
select t_ok(suggest_schedule(:'AVA', :'YEAR', array[:'A']::uuid[]) -> 'left_out' @> '[{"why": "Already in this course"}]' and place_student(:'AVA', array[(select (x ->> 'id')::uuid from jsonb_array_elements(schedule_overview(:'YEAR') -> 'sections') x where x ->> 'period' = '1' and x ->> 'section' = 'x1')], 'x') ->> 'reason' like '%already in this course%', 'A student isn''t put in the same course twice');
select t_ok(student_schedule(:'AVA') -> 'requests' -> 0 ->> 'year_id' = :'YEAR', 'A request says which year it is for');

-- Taken off a roster by the teacher's side: the seat ends, and the next schedule to go out leaves the student off
reset role;
select id as cls from classes where source_id = 'sis:f5000000-0000-0000-0000-000000000003' \gset
create function on_roster(p uuid, s text) returns boolean language sql security definer as $$ select exists (select 1 from class_enrollments e join classes c on c.id = e.class where e.student = p and c.source_id = 'sis:' || s and coalesce(e.ends_on, 'infinity') > current_date) $$;
select set_config('request.jwt.claims', '', false);
update schedule_seats set ends_on = null where student = :'AVA';
update class_enrollments set ends_on = current_date where class = :'cls' and student = :'AVA';
select _publish('learning.enrollment.ended', jsonb_build_object('class_source', 'sis:f5000000-0000-0000-0000-000000000003', 'student', :'AVA', 'on', current_date), null);
select _send_sections(:'YEAR', :'RBE', array['f5000000-0000-0000-0000-000000000003']::uuid[]);
select t_ok(not on_roster(:'AVA', 'f5000000-0000-0000-0000-000000000003'), 'A student taken off a roster stays off when the schedule goes out again');

-- Leaving a campus ends every seat there, and the student can be scheduled at the next one
select t_ok(on_roster(:'AVA', 'f5000000-0000-0000-0000-000000000002'), 'Ava is still in Algebra');
select _leave_classes(:'AVA', :'RBE', current_date - 1);
select t_ok(not on_roster(:'AVA', 'f5000000-0000-0000-0000-000000000002') and not exists (select 1 from schedule_seats where student = :'AVA' and ends_on is null), 'Leaving the campus ends the seats there and takes the student off the teachers'' rosters');
