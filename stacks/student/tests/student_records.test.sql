-- fixture: none  (written against core/tests/seed.sql alone; moved from core/tests in work order task 5)
-- Student records belong to the Student Records Stack, and the Employee Stack can't reach them (0099, 0103).
--
-- 0099 split the catalog; 0103 split the access. The failure this guards against is the one 0103 found in the demo
-- district: the two student capabilities were registered under the Employee Stack's app, so a CHRO -- or anyone
-- with a role in Campus Services -- could read students and file court orders.
\set SUPT '00000000-0000-0000-0000-000000000002'
\set PRIN '00000000-0000-0000-0000-000000000020'
\set EMPD '00000000-0000-0000-0000-000000000031'
\set STUD '00000000-0000-0000-0000-000000000032'
\set CHRO '00000000-0000-0000-0000-000000000033'
\set AVA  'f0000000-0000-0000-0000-000000000001'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

-- Structure first: the two offices and the two departments, each under its own stack.
select t_ok((select count(*) from catalog_departments where app_id = 'student_records') = 1,
  'The Student Records Stack has exactly one central department');
select t_ok((select stack_id from catalog_departments where app_id = 'student_records') = 'student',
  'Its department belongs to the `student` module');
select t_ok((select stack_id from catalog_departments where app_id = 'campus') = 'employee',
  'The Employee Stack''s department belongs to the `employee` module');
select t_ok(not exists (select 1 from catalog_departments a join catalog_departments b
                          on b.department_id = a.department_id and b.app_id <> a.app_id),
  'No department belongs to two stacks');

-- Every capability that reads or writes a student record is the Student Records Stack's to grant.
select t_ok((select count(*) from capabilities
              where key in ('campus.students.view', 'campus.family.manage') and app_id = 'student_records') = 2,
  'Seeing students and managing families are Student Records capabilities, not Employee Stack ones');
select t_ok(not exists (select 1 from capabilities where app_id = 'campus' and area = 'Student records'),
  'The Employee Stack holds no student-records capability');

-- Three people: a principal at a campus, a Director of Campus Services, a Director of Student Services.
insert into auth.users (id) values (:'PRIN'), (:'EMPD'), (:'STUD'), (:'CHRO');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3),
  (:'EMPD', :'EMPD', 'Dee Employee', 'Director', 3),
  (:'STUD', :'STUD', 'Sal Student', 'Director', 3),
  (:'CHRO', :'CHRO', 'Hal People', 'Chief Human Resources Officer', 4);
insert into records (id, kind, key, name) values
  ('c0000000-0000-0000-0000-000000000001', 'location', 'RBE', 'Riverbend Elementary');
insert into org_units (id, name, kind, reports_to, head_person, location) values
  ('campus_rbe', 'Riverbend Elementary', 'campus', 'supt', :'PRIN', 'c0000000-0000-0000-0000-000000000001');
-- The fixture turns on no stack, so stand up the two departments the split is about, each under its own chief.
insert into org_units (id, name, kind, reports_to, head_person) values
  ('campus_services', 'Campus Services', 'department', 'chro', :'EMPD'),
  ('student_services', 'Student Services', 'department', 'cao', :'STUD');
insert into department_stacks values ('campus_services', 'employee'), ('student_services', 'student');
update org_units set head_person = :'CHRO' where id = 'chro';
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'PRIN', 'campus_rbe', 'Principal', :'SUPT'),
  (:'EMPD', 'campus_services', 'Director', :'SUPT'),
  (:'STUD', 'student_services', 'Director', :'SUPT');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values
  (:'AVA', 'S-1001', 'Ava', 'Sample', current_date - interval '10 years', '4', 'c0000000-0000-0000-0000-000000000001');

-- The access answer, which is what 0103 changed.
select t_ok(has_capability(:'PRIN', 'campus.students.view') and has_capability(:'PRIN', 'campus.family.manage'),
  'A campus principal still sees students and manages families');
select t_ok(_student_staff(:'AVA', 'campus.family.manage') is not null, '_student_staff answers for a real student');

select t_ok(has_capability(:'EMPD', 'campus.absence.approve') and has_capability(:'EMPD', 'campus.staff.view'),
  'A Director of Campus Services still approves absences and sees campus staff');
select t_ok(not has_capability(:'EMPD', 'campus.students.view'),
  'A Director of Campus Services can''t see students');
select t_ok(not has_capability(:'EMPD', 'campus.family.manage'),
  'A Director of Campus Services can''t verify parents or file court orders');

select t_ok(has_capability(:'STUD', 'campus.students.view') and has_capability(:'STUD', 'campus.family.manage'),
  'A Director of Student Services sees students and manages families');
select t_ok(:'AVA'::uuid is not null and 'c0000000-0000-0000-0000-000000000001'::uuid = any (student_campus_scope(:'STUD')),
  'A Director of Student Services covers every campus for student records');
select t_ok(not ('c0000000-0000-0000-0000-000000000001'::uuid = any (student_campus_scope(:'EMPD'))),
  'A Director of Campus Services has no student scope at any campus');
select t_ok('c0000000-0000-0000-0000-000000000001'::uuid = any (campus_scope(:'EMPD')),
  'A Director of Campus Services keeps district-wide scope for the employee side');

-- The office over the Employee Stack is not an office over student records.
select t_ok(has_capability(:'CHRO', 'campus.team.manage'),
  'The chief over Campus Services administers the campus team''s access');
select t_ok(not has_capability(:'CHRO', 'campus.students.view'),
  'The chief over Campus Services can''t see students (FERPA records are not employee records)');
select t_ok(not has_capability(:'CHRO', 'campus.family.manage'),
  'The chief over Campus Services can''t verify parents or file court orders');

-- The two functions that check the capability with no per-campus check at all -- the actual leak 0103 closed.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CHRO')::text, false);
select t_ok(not t_allowed(family_registration_status()), 'The CHRO can''t list which families have registered');
select t_ok(not t_allowed(send_family_welcomes()), 'The CHRO can''t send welcome emails to every family');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false);
select t_ok(t_allowed(family_registration_status()), 'The Director of Student Services lists family registration');
reset role;
