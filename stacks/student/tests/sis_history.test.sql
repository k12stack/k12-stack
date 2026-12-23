-- fixture: none
-- Earlier years brought in, and the old system compared with this one (0407).
\i stacks/student/tests/sis_fixture.sql
create function go(p uuid) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', p)::text, false) $$;
create function load1(p_kind text, p_row jsonb) returns text language sql as $$ select (import_rows(p_kind, jsonb_build_array(p_row), true) -> 'results' -> 0) ->> 'message' $$;
grant execute on function go(uuid), load1(text, jsonb) to authenticated;
insert into school_years (id, name, starts_on, ends_on, status) values ('f2000000-0000-0000-0000-000000000099', 'Last year', current_date - 465, current_date - 180, 'Closed');
insert into courses (id, code, title, subject, credit) values ('f4000000-0000-0000-0000-0000000000c1', 'ALG1', 'Algebra I', 'Mathematics', 1);
insert into attendance_codes (code, label, kind) values ('UA', 'Unexcused', 'absent') on conflict do nothing;
set role authenticated;
select go(:'STUD');
\set E '{"student_number": "S-1001", "school_year": "Last year", "campus_key": "RBE", "grade": "3"}'
select load1('past_enrollments', :'E'::jsonb || jsonb_build_object('entered_on', current_date - 460, 'exited_on', current_date - 181));
select load1('past_enrollments', :'E'::jsonb || jsonb_build_object('entered_on', current_date - 460, 'exited_on', current_date - 190, 'exit_code', 'X'));
select t_ok(load1('past_enrollments', :'E'::jsonb || jsonb_build_object('entered_on', current_date - 300, 'exited_on', current_date - 200)) like '%overlap%', 'Two enrollments can''t cover the same days');
select t_ok(load1('past_enrollments', :'E'::jsonb || jsonb_build_object('school_year', 'This year', 'entered_on', current_date - 90, 'exited_on', current_date - 80)) like '%isn''t an earlier year%', 'The current year isn''t touched');
select t_ok(load1('past_enrollments', :'E'::jsonb || jsonb_build_object('student_number', 'NOPE', 'entered_on', current_date - 460, 'exited_on', current_date - 181)) like '%no student with number NOPE%', 'A number nobody has is said');
\set G '{"student_number": "S-1001", "school_year": "Last year", "course_code": "ALG1", "course_title": "Algebra I", "credit_attempted": "0.5", "credit_earned": "0.5"}'
select load1('past_grades', :'G'::jsonb || '{"term": "S1", "final_grade": "88"}'), load1('past_grades', :'G'::jsonb || '{"term": "S2", "final_grade": "92"}'), load1('past_grades', :'G'::jsonb || '{"term": "S2", "final_grade": "90"}'),
  load1('past_grades', '{"student_number": "S-1001", "school_year": "Last year", "course_title": "Pottery", "final_grade": "P", "credit_attempted": "1", "credit_earned": "1"}'),
  load1('past_grades', '{"student_number": "S-1001", "school_year": "Last year", "course_title": "Pottery", "final_grade": "P", "credit_attempted": "1", "credit_earned": "1"}'),
  load1('past_grades', '{"student_number": "S-1001", "school_year": "2020-21", "course_title": "Reading", "final_grade": "80", "credit_attempted": "1", "credit_earned": "1", "school": "Elsewhere ISD"}');
select t_ok(load1('past_grades', :'G'::jsonb || '{"credit_earned": "2"}') like '%can''t be more than%' and load1('past_grades', :'G'::jsonb || '{"school_year": "This year"}') like '%come from teachers%', 'Credit that can''t be, and this year''s grades, are refused');
select t_ok(load1('past_grades', :'G'::jsonb || '{"final_grade": "88"}') like '%already on file by term%' and load1('past_grades', :'G'::jsonb || '{"term": "S1", "final_grade": "88.555"}') like '%isn''t a grade%' and load1('past_grades', :'G'::jsonb || '{"school_year": "2025/2026"}') like '%no school year named%',
  'A whole-year row beside semester rows, a grade that can''t be read and a year nobody knows are refused');
select load1('past_grades', '{"student_number": "S-1002", "school_year": "Last year", "course_code": "NEW1", "course_title": "Robotics", "final_grade": "91%", "credit_attempted": "1", "credit_earned": "1"}');
reset role; insert into courses (code, title, subject, credit) values ('NEW1', 'Robotics I', 'Technology', 1); set role authenticated;
select load1('past_grades', '{"student_number": "S-1002", "school_year": "Last year", "course_code": "NEW1", "course_title": "Robotics", "final_grade": "91", "credit_attempted": "1", "credit_earned": "1"}');
reset role;
select t_ok((select count(*) || ' ' || max(e.grade) || ' ' || count(e.course) from transcript_entries e join students s on s.id = e.student where s.local_id = 'S-1002') = '1 91.00 1' , 'A file sent again after its course joins the catalogue replaces the row');
set role authenticated;
select load1('past_absences', jsonb_build_object('student_number', 'S-1001', 'day', current_date - 300, 'code', 'UA'));
select t_ok(load1('past_absences', jsonb_build_object('student_number', 'S-1001', 'day', current_date - 1, 'code', 'UA')) like '%current year%' and load1('past_absences', jsonb_build_object('student_number', 'S-1001', 'day', current_date - 301, 'code', 'ZZ')) like '%no attendance code%', 'Absences only from earlier years, with a code the district has');
reset role;
select t_ok((select count(*) || ' ' || max(exited_on - current_date) from enrollments where student = :'AVA' and year <> :'YEAR') = '1 -190', 'The same row again replaces the first');
select t_ok((select count(*) from transcript_entries where student = :'AVA') = 4 and (select sum(credit_earned) from transcript_entries where student = :'AVA') = 3, 'Two half-year credits, a pass mark and another school''s course are four entries');
select t_ok((_student_gpa(:'AVA') ->> 'average')::numeric = round((88 * 0.5 + 90 * 0.5 + 80) / 2, 2), 'The pass mark isn''t averaged');
select t_ok((_student_gpa(:'AVA') ->> 'credits_earned')::numeric = 3, 'but its credit counts');
select t_ok(_transcript(:'AVA')::text like '%"mark": "P"%' and _transcript(:'AVA')::text like '%"term": "S1"%', 'and the transcript shows both');
set role authenticated;
select go(:'PRIN');
select t_ok(load1('past_grades', :'G'::jsonb || '{"term": "S1", "final_grade": "100"}') like '%by Student Services%' and not t_allowed(compare_students('[{"student_number": "S-1001"}]')) and comparison_history() is null, 'A principal does none of this');

-- ===== Beside the old system =====
select go(:'STUD');
select compare_students(jsonb_build_array(
  '{"student_number": "S-1001", "first_name": "AVA", "last_name": "Sample", "birth_date": "2016-03-09", "grade": "04", "campus_key": "rbe", "status": "Active", "credits_earned": "3.00"}'::jsonb,
  '{"student_number": "S-2001", "first_name": "Ben", "last_name": "Sampel", "birth_date": "2013-05-20", "grade": "7", "campus_key": "OAK", "status": "", "credits_earned": ""}'::jsonb,
  '{"student_number": "S-7777", "first_name": "New", "last_name": "Kid"}'::jsonb)) as c \gset
select t_ok(:'c'::jsonb @> '{"checked": 3, "same": 1, "different": 1, "not_here": 1, "fields": {"Last name": 1, "Birth date": 1}}', 'The same facts written another way agree, and the ones that differ are counted by field');
select t_ok(:'c' like '%Sampel%' and :'c' not like '%2013%', 'A name that differs is shown both ways; a birth date is only named');
select finish_comparison(array['S-1001', 'S-2001', 'S-7777'], 'old-system.csv', :'c'::jsonb) as f \gset
select t_ok((:'f'::jsonb ->> 'not_there')::int = 1 and :'f'::jsonb -> 'lines' -> 0 ->> 'number' = 'S-1002', 'Then who is here and wasn''t in the file');
select t_ok(comparison_history() -> 'checks' -> 0 @> '{"rows": 3, "same": 1, "not_there": 1, "filename": "old-system.csv"}', 'and the check is kept, as counts');
