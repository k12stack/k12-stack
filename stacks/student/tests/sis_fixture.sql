-- Shared setup for the SIS tests (included with \i; not a test itself). Two campuses, the staff around them,
-- two students and a parent, a school year with a calendar, and an encryption key for this session.
\set SUPT '00000000-0000-0000-0000-000000000002'
\set PRIN '00000000-0000-0000-0000-000000000020'
\set AP   '00000000-0000-0000-0000-000000000021'
\set TCH  '00000000-0000-0000-0000-000000000022'
\set SEC  '00000000-0000-0000-0000-000000000023'
\set CNS  '00000000-0000-0000-0000-000000000024'
\set TCH2 '00000000-0000-0000-0000-000000000025'
\set STUD '00000000-0000-0000-0000-000000000032'
\set PRN2 '00000000-0000-0000-0000-000000000034'
\set AVA  'f0000000-0000-0000-0000-000000000001'
\set BEN  'f0000000-0000-0000-0000-000000000002'
\set CAL  'f0000000-0000-0000-0000-000000000003'
\set MOM  'f1000000-0000-0000-0000-000000000001'
\set MOMU 'f1100000-0000-0000-0000-000000000001'
\set RBE  'c0000000-0000-0000-0000-000000000001'
\set OAK  'c0000000-0000-0000-0000-000000000002'
\set YEAR 'f2000000-0000-0000-0000-000000000001'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select set_config('k12.sis_key', 'test-key-test-key-test-key-test-key-0001', false);
insert into auth.users (id) values (:'PRIN'), (:'AP'), (:'TCH'), (:'SEC'), (:'CNS'), (:'TCH2'), (:'STUD'), (:'PRN2'), (:'MOMU');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3), (:'AP', :'AP', 'Ana Assistant', 'Assistant Principal', 2),
  (:'TCH', :'TCH', 'Tia Teacher', 'Teacher', 1), (:'SEC', :'SEC', 'Sam Secretary', 'Administrative Assistant', 1),
  (:'CNS', :'CNS', 'Cora Counselor', 'Counselor', 1), (:'TCH2', :'TCH2', 'Theo Teacher', 'Teacher', 1),
  (:'STUD', :'STUD', 'Sal Student', 'Director', 3), (:'PRN2', :'PRN2', 'Otis Oak', 'Principal', 3);
insert into records (id, kind, key, name) values (:'RBE', 'location', 'RBE', 'Riverbend Elementary'), (:'OAK', 'location', 'OAK', 'Oak Middle');
insert into org_units (id, name, kind, reports_to, head_person, location) values
  ('campus_rbe', 'Riverbend Elementary', 'campus', 'supt', :'PRIN', :'RBE'), ('campus_oak', 'Oak Middle', 'campus', 'supt', :'PRN2', :'OAK');
insert into org_units (id, name, kind, reports_to, head_person) values ('student_services', 'Student Services', 'department', 'cao', :'STUD');
insert into department_stacks values ('student_services', 'student');
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'PRIN', 'campus_rbe', 'Principal', :'SUPT'), (:'AP', 'campus_rbe', 'Assistant Principal', :'PRIN'), (:'TCH', 'campus_rbe', 'Teacher', :'PRIN'),
  (:'SEC', 'campus_rbe', 'Administrative Assistant', :'PRIN'), (:'CNS', 'campus_rbe', 'Counselor', :'PRIN'), (:'TCH2', 'campus_rbe', 'Teacher', :'PRIN'),
  (:'STUD', 'student_services', 'Director', :'SUPT'), (:'PRN2', 'campus_oak', 'Principal', :'SUPT');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values
  (:'AVA', 'S-1001', 'Ava', 'Sample', '2016-03-09', '4', :'RBE'), (:'BEN', 'S-2001', 'Ben', 'Sample', '2013-05-02', '7', :'OAK'),
  (:'CAL', 'S-1002', 'Cal', 'Other', '2016-07-01', '4', :'RBE');
insert into guardians (id, auth_user_id, full_name, email, phone, address) values (:'MOM', :'MOMU', 'Maria Sample', 'maria@example.org', '512-555-0142', '12 Elm St');
insert into student_guardians (student, guardian, relationship, is_primary, identity_verified) values (:'AVA', :'MOM', 'parent', true, true);
insert into school_years (id, name, starts_on, ends_on, status) values (:'YEAR', 'This year', current_date - 100, current_date + 200, 'Current');
insert into school_days (year, day) select :'YEAR', d::date from generate_series(current_date - 100, current_date + 200, interval '1 day') d where extract(isodow from d) < 6;
insert into enrollments (student, year, campus, grade, entered_on) values (:'AVA', :'YEAR', :'RBE', '4', current_date - 100), (:'BEN', :'YEAR', :'OAK', '7', current_date - 100),
  (:'CAL', :'YEAR', :'RBE', '4', current_date - 100);
-- act as a staff member / a parent
\set as_person 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'
-- one class at Riverbend (period 2, taught by Tia) with Ava and Cal in it, and one at Oak
\set CRS  'f4000000-0000-0000-0000-000000000001'
\set SESS 'f4100000-0000-0000-0000-000000000001'
\set CLS  'f4200000-0000-0000-0000-000000000001'
\set CLS2 'f4200000-0000-0000-0000-000000000002'
insert into courses (id, code, title, subject, credit) values (:'CRS', 'MATH4', 'Math 4', 'Math', 1);
insert into academic_sessions (id, name, kind, starts_on, ends_on) values (:'SESS', 'This year', 'school_year', current_date - 100, current_date + 200);
insert into classes (id, course, campus, session, section, period, name) values (:'CLS', :'CRS', :'RBE', :'SESS', '01', '2', 'Math 4 - P2'), (:'CLS2', :'CRS', :'OAK', :'SESS', '02', '2', 'Math 7 - P2');
insert into class_staff (class, person, role, starts_on) values (:'CLS', :'TCH', 'teacher', current_date - 100);
insert into class_enrollments (class, student, starts_on) values (:'CLS', :'AVA', current_date - 100), (:'CLS', :'CAL', current_date - 100), (:'CLS2', :'BEN', current_date - 100);
