-- fixture: none  (written against core/tests/seed.sql alone; moved from core/tests in work order task 5)
-- Teaching and Learning, phase 1 (0076): catalog, schedule, assignments, submissions, grades, gradebook, families.
\set ARCH '00000000-0000-0000-0000-000000000001'
\set SUPT '00000000-0000-0000-0000-000000000002'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PRIN '00000000-0000-0000-0000-000000000020'
\set TCH  '00000000-0000-0000-0000-000000000023'
\set TCH2 '00000000-0000-0000-0000-000000000024'
\set OTHER '00000000-0000-0000-0000-000000000022'
\set CNI  '00000000-0000-0000-0000-000000000025'
\set SA   '50000000-0000-0000-0000-00000000000a'
\set SB   '50000000-0000-0000-0000-00000000000b'
\set GA   'e0000000-0000-0000-0000-000000000001'
\set GMA  'e0000000-0000-0000-0000-000000000003'
\set AVA  'f0000000-0000-0000-0000-000000000001'
\set BO   'f0000000-0000-0000-0000-000000000002'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select slug as dslug from organizations where id = 'a0000000-0000-0000-0000-000000000001' \gset

insert into auth.users (id) values (:'PRIN'), (:'TCH'), (:'TCH2'), (:'OTHER'), (:'CNI'), (:'SA'), (:'SB'), (:'GA'), (:'GMA');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'pat@d.example'), (:'TCH', :'TCH', 'Terry Teacher', 'Teacher', 2, 'terry@d.example'),
  (:'TCH2', :'TCH2', 'Tina Other', 'Teacher', 2, 'tina@d.example'), (:'OTHER', :'OTHER', 'Olu Other', 'Principal', 3, 'olu@d.example'),
  (:'CNI', :'CNI', 'Cam Curriculum', 'Director of Curriculum and Instruction', 3, 'cam@d.example');
insert into records (id, kind, key, name) values
  ('c0000000-0000-0000-0000-000000000001', 'location', 'RBE', 'Riverbend Elementary'),
  ('c0000000-0000-0000-0000-000000000002', 'location', 'LMS', 'Lakeview Middle');
insert into org_units (id, name, kind, reports_to, head_person, location) values
  ('campus_rbe', 'Riverbend Elementary', 'campus', 'supt', :'PRIN', 'c0000000-0000-0000-0000-000000000001'),
  ('campus_lms', 'Lakeview Middle', 'campus', 'supt', :'OTHER', 'c0000000-0000-0000-0000-000000000002');
insert into org_units (id, name, kind, reports_to) values ('curriculum_instruction', 'Curriculum and Instruction', 'department', 'supt')
  on conflict do nothing;
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'PRIN', 'campus_rbe', 'Principal', :'SUPT'), (:'TCH', 'campus_rbe', 'Teacher', :'PRIN'), (:'TCH2', 'campus_rbe', 'Teacher', :'PRIN'),
  (:'OTHER', 'campus_lms', 'Principal', :'SUPT'), (:'CNI', 'curriculum_instruction', 'Director', :'SUPT');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, auth_user_id) values
  (:'AVA', 'S-1001', 'Ava', 'Sample', current_date - interval '14 years', '3', 'c0000000-0000-0000-0000-000000000001', :'SA'),
  (:'BO', 'S-1002', 'Bo', 'Sample', current_date - interval '14 years', '3', 'c0000000-0000-0000-0000-000000000001', :'SB');
insert into guardians (id, auth_user_id, full_name, email) values (:'GA', :'GA', 'Parent A', 'a@example.org'), (:'GMA', :'GMA', 'Grandma', 'gma@example.org');
insert into student_guardians (student, guardian, relationship, identity_verified, is_primary) values (:'AVA', :'GA', 'parent', true, true);
insert into family_access_grants (student, guardian, scopes, granted_by) values (:'AVA', :'GMA', '{attendance}', :'GA');

grant select on storage.objects to authenticated;   -- as on Supabase; the policies decide which rows
set role authenticated;
-- ===== The catalog =====
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(save_course('MATH3', 'Math, Grade 3')), 'Teachers don''t edit the course catalog');
select set_config('request.jwt.claim.sub', :'CNI', false);
select t_ok(t_allowed(save_course('MATH3', 'Math, Grade 3', 'Mathematics', '{3}')), 'Curriculum and Instruction adds a course');
select t_ok(t_allowed(save_standard('Test', 'T3.1', 'Test standard one (synthetic)', 'Mathematics', '3')), 'and standards');
select t_ok(t_allowed(save_standard('Test', 'T3.2', 'Test standard two (synthetic)', 'Mathematics', '3')), 'more than one');
select t_ok(not t_allowed(save_standard('Test', 'T3.3', '')), 'A standard needs its statement');
select t_ok(t_allowed(save_session('2026-27', 'school_year', current_date - 100, current_date + 150)), 'and the school year');
select id as s1 from standards where code = 'T3.1' \gset
select id as s2 from standards where code = 'T3.2' \gset

-- ===== The schedule =====
select set_config('request.jwt.claim.sub', :'OTHER', false);
select t_ok(not t_allowed(save_class('MATH3', 'RBE', '2026-27', '01', '1', 'terry@d.example')), 'Another campus''s principal can''t build this campus''s classes');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select save_class('MATH3', 'RBE', '2026-27', '01', '1', 'terry@d.example') ->> 'id' as cls \gset
select t_ok(:'cls' is not null, 'The principal builds a class with its teacher');
select t_ok((select count(*) from grading_categories where class = :'cls') = 2, 'It starts with the usual categories');
reset role;
select t_ok(exists (select 1 from record_classifications where table_name = 'classes' and record_id = :'cls' and series_number = 'SD3325-02'),
  'Its gradebook is a grade book record (Schedule SD3325-02)');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(enroll_student(:'cls', 'S-1001')), 'Teachers don''t change rosters');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(t_allowed(enroll_student(:'cls', 'S-1001')) and t_allowed(enroll_student(:'cls', 'S-1002')), 'The principal enrolls two students');

-- ===== Assignments =====
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(save_assignment(:'cls', 'Worksheet')), 'A teacher who doesn''t teach the class can''t post to it');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(save_assignment(:'cls', 'Worksheet', null, 'Homework')), 'Categories come from the class');
select t_ok(not t_allowed(save_assignment(:'cls', 'Worksheet', null, null, 10, null, null, array[gen_random_uuid()])), 'Standards come from the district''s list');
select save_assignment(:'cls', 'Worksheet', 'Do 1-10', 'Daily work', 20, null, current_date + 3, array[:'s1', :'s2']::uuid[]) as w \gset
select (:'w'::jsonb ->> 'id') as a1 \gset
select t_ok(((:'w'::jsonb ->> 'due_at')::timestamptz at time zone 'America/Chicago')::time = '16:00', 'A due date alone gets the district''s default due time (4:00 pm)');
select set_config('request.jwt.claim.sub', :'SA', false);
select t_ok((select count(*) from assignments) = 0, 'Students don''t see drafts');
select t_ok(not t_allowed(save_draft(:'a1', 'x')), 'or work on them');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(t_allowed(publish_assignment(:'a1')), 'The teacher publishes it');

-- ===== The student's side =====
select set_config('request.jwt.claim.sub', :'SA', false);
select t_ok((select count(*) from assignments) = 1, 'Now Ava sees it');
select t_ok(jsonb_array_length(my_todo() -> 'todo') = 1, 'It is on her to-do list');
select t_ok(t_allowed(save_draft(:'a1', 'Started...')), 'She saves a draft');
select t_ok((select state from submissions where assignment = :'a1') = 'draft', 'which stays a draft');
select t_ok(not t_allowed(submit_work(:'a1', '', '[]')), 'Turning in nothing is refused') ;
select t_ok(not t_allowed(submit_work(:'a1', null, '[{"name": "a.pdf", "sha256": "nothash"}]')), 'A file that didn''t finish uploading is refused');
select (learning_file_path('work.pdf', repeat('b', 64), 2048, :'a1') ->> 'path') as wp \gset
select t_ok(not t_allowed(add_learning_file(:'wp', 'work.pdf', 2048)), 'A file counts only once it is stored');
reset role;
insert into storage.objects (bucket_id, name) values ('learning-files', :'wp');
set role authenticated;
select add_learning_file(:'wp', 'work.pdf', 2048) -> 'file' ->> 'id' as wf \gset
select submit_work(:'a1', 'My answers', jsonb_build_array(jsonb_build_object('id', :'wf'))) as sub \gset
select t_ok((:'sub'::jsonb ->> 'allowed')::boolean and length(:'sub'::jsonb ->> 'receipt') = 12 and (:'sub'::jsonb -> 'files' ->> 0) = 'work.pdf',
  'She turns it in and gets a receipt naming the file');
select t_ok(not (:'sub'::jsonb ->> 'late')::boolean, 'It isn''t late');
select t_ok(jsonb_array_length(my_todo() -> 'done') = 1 and jsonb_array_length(my_todo() -> 'todo') = 0, 'It moves from to-do to done');
select t_ok(t_allowed(unsubmit_work(:'a1')) and t_allowed(submit_work(:'a1', 'My answers, fixed')), 'She can take it back and turn it in again before grading');
select t_ok((select attempt from submissions where assignment = :'a1') = 2, 'Each attempt is counted');
select set_config('request.jwt.claim.sub', :'SB', false);
select t_ok((select count(*) from submissions) = 0, 'Bo can''t see Ava''s work');

-- Missing, late and overrides
select set_config('request.jwt.claim.sub', :'TCH', false);
select save_assignment(:'cls', 'Quiz', null, 'Assessments', 50, now() - interval '2 days', null, array[:'s1']::uuid[], true) ->> 'id' as a2 \gset
select t_ok((class_gradebook(:'cls') -> 'students' -> 0 -> 'work' -> :'a2' ->> 'state') = 'missing', 'Work past due with nothing turned in shows as missing');
select t_ok((class_gradebook(:'cls') -> 'students' -> 0 ->> 'missing')::int = 1, 'and is counted');
select t_ok(not t_allowed(set_override(:'a2', gen_random_uuid(), now() + interval '1 day')), 'Overrides are only for students in the class');
select t_ok(t_allowed(set_override(:'a2', :'BO', now() + interval '1 day')), 'The teacher gives Bo more time');
select t_ok((class_gradebook(:'cls') -> 'students' -> 1 -> 'work' -> :'a2' ->> 'state') = 'not_started', 'Bo''s work is no longer missing');
reset role;
select t_ok(not exists (select 1 from information_schema.columns where table_name = 'assignment_overrides' and column_name in ('reason', 'plan', 'note')),
  'An override stores no reason or plan detail');
set role authenticated;
select set_config('request.jwt.claim.sub', :'SA', false);
select t_ok((submit_work(:'a2', 'Late answers') ->> 'late')::boolean, 'Ava''s late work is marked late');
select set_config('request.jwt.claim.sub', :'TCH', false);
select save_assignment(:'cls', 'Strict', null, 'Daily work', 10, now() - interval '1 day', null, '{}', true) ->> 'id' as a3 \gset
reset role;
update assignments set late_allowed = false where id = :'a3';
set role authenticated;
select set_config('request.jwt.claim.sub', :'SA', false);
select t_ok(not t_allowed(submit_work(:'a3', 'x')), 'An assignment that takes no late work refuses it after the due date');

-- ===== Grading =====
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(grade_work(:'a1', :'AVA', 18)), 'Only the class''s teachers grade');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(grade_work(:'a1', :'AVA', 99)), 'A score must fit the points');
select t_ok(not t_allowed(grade_work(:'a1', :'AVA', 18, null, jsonb_build_object(gen_random_uuid(), 3))), 'Mastery goes only on the assignment''s standards');
select t_ok(not t_allowed(grade_work(:'a1', :'AVA', 18, null, jsonb_build_object(:'s1', 9))), 'Mastery levels stay on the scale');
select t_ok(t_allowed(grade_work(:'a1', :'AVA', 18, 'Nice work', jsonb_build_object(:'s1', 2, :'s2', 3))), 'Terry grades Ava''s worksheet with mastery evidence');
select t_ok(t_allowed(grade_work(:'a2', :'AVA', 40, null, jsonb_build_object(:'s1', 4))), 'and her quiz');
select t_ok((select state from submissions where assignment = :'a1' and student = :'AVA') = 'returned', 'Grading returns the work');
select t_ok((class_gradebook(:'cls') -> 'students' -> 0 ->> 'average')::numeric = 84.0, 'Her average weighs the categories (daily work 90% at 40, quizzes 80% at 60)');
select t_ok((select l ->> 'level' from jsonb_array_elements(class_gradebook(:'cls') -> 'students' -> 0 -> 'mastery') l where l ->> 'code' = 'T3.1') = '2',
  'Mastery uses the most recent evidence (by due date) by default');
reset role;
update settings set value = '"mean"' where key = 'lms_mastery_method';
set role authenticated;
select t_ok((select (l ->> 'level')::numeric from jsonb_array_elements(class_gradebook(:'cls') -> 'students' -> 0 -> 'mastery') l where l ->> 'code' = 'T3.1') = 3,
  'or the mean, when the district chooses');
reset role;
update settings set value = '"most_recent"' where key = 'lms_mastery_method';
set role authenticated;
select t_ok(t_allowed(grade_work(:'a1', :'AVA', 19, 'Nice work, regraded', jsonb_build_object(:'s1', 2, :'s2', 3))), 'A regrade');
select t_ok((select count(*) from grade_history where assignment = :'a1' and student = :'AVA') = 2, 'keeps every change');
reset role;
do $$ begin
  begin
    update grade_history set new_score = 0;
    raise exception 'FAIL - grade history was changed';
  exception when raise_exception then
    if sqlerrm like '%never changed%' then raise notice 'ok - Grade history can''t be changed'; else raise; end if;
  end;
end $$;
update settings set value = 'true' where key = 'lms_missing_as_zero';
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok((class_gradebook(:'cls') -> 'students' -> 0 ->> 'average')::numeric < 82, 'When the district counts missing work as zero, Ava''s missing strict assignment lowers her average');
reset role;
update settings set value = 'false' where key = 'lms_missing_as_zero';

-- ===== Release and families =====
update settings set value = '"manual"' where key = 'lms_grade_release';
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH', false);
select save_assignment(:'cls', 'Test', null, 'Assessments', 100, now() - interval '1 hour', null, '{}', true) ->> 'id' as a4 \gset
select grade_work(:'a4', :'AVA', 65);
select set_config('request.jwt.claim.sub', :'SA', false);
select t_ok((select count(*) from grades where assignment = :'a4') = 0, 'Held grades aren''t visible to the student');
select t_ok((select w ->> 'state' from jsonb_array_elements(my_todo() -> 'done') w where w ->> 'assignment' = :'a4') is null
          or (select w ->> 'score' from jsonb_array_elements(my_todo() -> 'done') w where w ->> 'assignment' = :'a4') is null, 'and show no score');
select set_config('request.jwt.claim.sub', :'GA', false);
select family_grades(:'AVA') as fg \gset
select t_ok((:'fg'::jsonb ->> 'allowed')::boolean, 'Parent A sees Ava''s grades');
select t_ok((select w ->> 'score' from jsonb_array_elements(:'fg'::jsonb -> 'classes' -> 0 -> 'work') w where w ->> 'assignment' = :'a4') is null,
  'but not the held test score');
select t_ok((:'fg'::jsonb -> 'classes' -> 0 ->> 'updated') is not null, 'with when the teacher last updated grades');
select t_ok((select w ->> 'state' from jsonb_array_elements(:'fg'::jsonb -> 'classes' -> 0 -> 'work') w where w ->> 'assignment' = :'a3') = 'missing',
  'Missing work is shown as missing');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok((release_grades(:'a4') ->> 'released')::int = 1, 'The teacher releases the test');
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok((select w ->> 'score' from jsonb_array_elements(family_grades(:'AVA') -> 'classes' -> 0 -> 'work') w where w ->> 'assignment' = :'a4') = '65.00',
  'Now Parent A sees it');
reset role;
select t_ok((select count(*) from disclosure_log where student = :'AVA' and area = 'grades') >= 2, 'Every family view of grades is logged');
update settings set value = '"on_grade"' where key = 'lms_grade_release';
set role authenticated;
select set_config('request.jwt.claim.sub', :'GMA', false);
select t_ok(not t_allowed(family_grades(:'AVA')), 'Grandma, invited for attendance only, doesn''t see grades');

-- ===== Who sees what =====
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok((class_gradebook(:'cls') ->> 'viewer') = 'campus', 'The principal can look in on the gradebook');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'learning.gradebook.view' and detail like '%walkthrough%'), 'and the look is logged');
set role authenticated;
select set_config('request.jwt.claim.sub', :'OTHER', false);
select t_ok(not t_allowed(class_gradebook(:'cls')) and (select count(*) from classes) = 0, 'Another campus''s principal sees nothing');
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(class_gradebook(:'cls')) and (select count(*) from grades) = 0, 'Another teacher sees nothing');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok((select count(*) from grades) = 0 and (select count(*) from submissions) = 0, 'The System Architect reads no grades or work');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from classes) = 0, 'Other staff see no classes');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok((my_classes() -> 'teaching' -> 0 ->> 'students')::int = 2, 'My classes shows Terry''s class and roster size');
-- 0097: the teacher portal's front door. It reports plainly whether the sign-in is a teacher here, so nobody is
-- shown an empty page when their email is simply not the one the district has.
select t_ok((teacher_home() ->> 'registered')::boolean, 'A teacher opens the teacher portal');
select t_ok((teacher_home() -> 'classes' -> 0 ->> 'students')::int = 2, 'and sees their class with its roster size');
select t_ok(teacher_home() ? 'to_grade', 'and how much work is waiting to be graded');
select t_ok((teacher_home() ->> 'app') like '%/#/learning/gradebook', 'and is sent to the gradebook to do the marking, not a second copy of it');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not (teacher_home() ->> 'registered')::boolean, 'Staff who teach nothing are told why, not shown an empty portal');
select t_ok((teacher_home() ->> 'reason') like '%not set up to teach%', 'with the reason in plain words');
select set_config('request.jwt.claim.sub', :'TCH', false);
do $$ begin
  begin
    insert into grades (assignment, student, score) values ((select id from assignments limit 1), 'f0000000-0000-0000-0000-000000000001', 100);
    raise exception 'FAIL - a teacher wrote a grade directly';
  exception when insufficient_privilege then raise notice 'ok - Grades are written only through the server functions';
  end;
end $$;

-- ===== Bulk loading =====
select set_config('request.jwt.claim.sub', :'CNI', false);
select t_ok((import_rows('courses', '[{"course_code":"READ3","title":"Reading, Grade 3","grade_levels":"3"}]', true) ->> 'errors')::int = 0, 'Courses load from a file');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok((import_rows('classes', '[{"course_code":"READ3","campus_key":"RBE","term":"2026-27","section":"02","teacher_email":"tina@d.example"}]', true) ->> 'errors')::int = 0,
  'and classes');
select t_ok((import_rows('enrollments', '[{"student_id":"S-1001","course_code":"READ3","campus_key":"RBE","term":"2026-27","section":"02"}]', true) ->> 'errors')::int = 0,
  'and rosters');
reset role;
select t_ok((select count(*) from class_enrollments) = 3, 'The roster from the file is in place');

-- =====================================================================
-- Phase 2 (0077): Texas TEKS, fair grades, grading on time, the student portal
-- =====================================================================
set role authenticated;
select set_config('request.jwt.claim.sub', :'CNI', false);
select t_ok(t_allowed(save_standard('TEKS', '3.4(A)', 'Test text (synthetic)', 'Mathematics', '3', null, null, '§111.0', '(4)', '(A)', null, 'student_expectation', 'readiness', 'Grade 3')),
  'A TEKS student expectation loads with its 19 TAC section, knowledge and skills number, letter and STAAR designation');
select t_ok(not t_allowed(save_standard('TEKS', '3.4(B)', 'x', null, null, null, null, null, null, null, null, null, 'tested')), 'STAAR designation is readiness or supporting');
select t_ok((select staar_designation from standards where code = '3.4(A)') = 'readiness', 'The designation is kept');

-- Paper work the teacher hasn't graded never counts and never shows as missing
select set_config('request.jwt.claim.sub', :'TCH', false);
select (class_gradebook(:'cls') -> 'students' -> 0 ->> 'average') as avg_before \gset
select save_assignment(:'cls', 'Paper practice', null, 'Daily work', 20, now() - interval '10 days', null, '{}', true, null, null, 'in_class') ->> 'id' as pp \gset
select (class_gradebook(:'cls') -> 'students' -> 0) as ava_row \gset
select t_ok((:'ava_row'::jsonb -> 'work' -> :'pp' ->> 'state') = 'not_graded', 'Paper work past its due date is "not graded yet", not missing');
select t_ok((:'ava_row'::jsonb ->> 'average') = :'avg_before', 'and her average doesn''t move');
reset role;
update settings set value = 'true' where key = 'lms_missing_as_zero';
set role authenticated;
select t_ok((class_gradebook(:'cls') -> 'students' -> 0 -> 'work' -> :'pp' ->> 'state') = 'not_graded'
        and (select count(*) from grades where assignment = :'pp') = 0,
  'Even when the district counts missing work as zero, ungraded paper work is never a zero');
reset role;
update settings set value = 'false' where key = 'lms_missing_as_zero';
set role authenticated;
select t_ok((class_gradebook(:'cls') -> 'students' -> 0 -> 'work' -> :'pp' ->> 'overdue')::boolean, 'Ten days past due with no grade is overdue for grading');
select t_ok((class_gradebook(:'cls') -> 'assignments' -> -1 ->> 'overdue')::boolean or exists (
  select 1 from jsonb_array_elements(class_gradebook(:'cls') -> 'assignments') x where x ->> 'id' = :'pp' and (x ->> 'overdue')::boolean),
  'and the assignment is flagged in the gradebook');

-- High alerts for the teacher and the principal
select my_grading_alerts() as al \gset
select t_ok(exists (select 1 from jsonb_array_elements(:'al'::jsonb -> 'items') i where i ->> 'assignment' = :'pp' and i ->> 'severity' = 'high'
                     and (i ->> 'students')::int = 2), 'Terry gets a high alert naming the assignment and the two students waiting');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select campus_grading_timeliness() as ct \gset
select t_ok((select (t ->> 'overdue_items')::int from jsonb_array_elements(:'ct'::jsonb -> 'teachers') t where t ->> 'teacher' = 'Terry Teacher') >= 1,
  'The principal sees Terry''s overdue grading');
select t_ok((select jsonb_array_length(t -> 'items') from jsonb_array_elements(:'ct'::jsonb -> 'teachers') t where t ->> 'teacher' = 'Terry Teacher')
          = (select (t ->> 'overdue_items')::int from jsonb_array_elements(:'ct'::jsonb -> 'teachers') t where t ->> 'teacher' = 'Terry Teacher'),
  'and each count opens the assignments behind it');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(campus_grading_timeliness()), 'Teachers don''t see the campus timeliness view');
-- Families see "waiting for a grade", never a zero
select set_config('request.jwt.claim.sub', :'GA', false);
select (select w from jsonb_array_elements(family_grades(:'AVA') -> 'classes' -> 0 -> 'work') w where w ->> 'assignment' = :'pp') as fw \gset
select t_ok((:'fw'::jsonb ->> 'state') = 'not_graded' and (:'fw'::jsonb ->> 'score') is null and (:'fw'::jsonb ->> 'grading_overdue')::boolean
        and (:'fw'::jsonb ->> 'days_waiting')::int >= 10, 'Parent A sees the paper work as waiting for a grade for 10 days, with no score');
-- The daily reminder
reset role;
select t_ok(learning_sweep() >= 1, 'The daily sweep reminds teachers with overdue grading');
select t_ok(learning_sweep() = 0, 'only once a day');
select t_ok(exists (select 1 from email_outbox where kind = 'grading_reminder' and to_email = 'terry@d.example' and body like '%Paper practice%'),
  'by email, naming the work');
-- Grading clears the alert; the teacher can also mark work missing
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH', false);
select grade_work(:'pp', :'AVA', 15);
select t_ok(not t_allowed(grade_work(:'pp', :'BO', 10, null, '{}', false, true)), 'Missing and a score can''t both be set');
select t_ok(t_allowed(grade_work(:'pp', :'BO', null, null, '{}', false, true)), 'The teacher marks Bo''s paper work missing');
select t_ok((class_gradebook(:'cls') -> 'students' -> 1 -> 'work' -> :'pp' ->> 'state') = 'missing', 'It shows as missing');
select t_ok(not exists (select 1 from jsonb_array_elements(my_grading_alerts() -> 'items') i where i ->> 'assignment' = :'pp'), 'and the alert clears');

-- The student portal
reset role;
update students set email = 'ava@students.example', auth_user_id = null where id = :'AVA';
insert into auth.users (id) values ('50000000-0000-0000-0000-0000000000aa');
set role authenticated;
select set_config('request.jwt.claim.sub', '50000000-0000-0000-0000-0000000000aa', false);
select set_config('request.jwt.claims', jsonb_build_object('sub', '50000000-0000-0000-0000-0000000000aa', 'email', 'someone@else.example')::text, false);
select t_ok((link_student_account(:'dslug') ->> 'linked') = 'false', 'A sign-in with an address that isn''t a student''s links nothing');
select set_config('request.jwt.claims', jsonb_build_object('sub', '50000000-0000-0000-0000-0000000000aa', 'email', 'Ava@Students.example')::text, false);
select t_ok((link_student_account(:'dslug') ->> 'linked') = 'true', 'Ava signs in with her school email and is linked');
select student_home() as sh \gset
select t_ok((:'sh'::jsonb ->> 'name') = 'Ava' and jsonb_array_length(:'sh'::jsonb -> 'classes') = 2, 'Her student home shows her classes');
select t_ok((:'sh'::jsonb -> 'classes' -> 0 ->> 'average') is not null, 'with her averages');
select set_config('request.jwt.claims', '', false);
