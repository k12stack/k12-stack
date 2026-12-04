-- fixture: none
-- SIS phase 1 (0153): school years, enrollment history, registration and records requests.
\i stacks/student/tests/sis_fixture.sql
\set NEXT 'f2000000-0000-0000-0000-000000000002'
insert into registration_requirements (id, key, label, required, applies_to) values
  ('f3000000-0000-0000-0000-000000000001', 'residency', 'Proof of residency', true, 'all'), ('f3000000-0000-0000-0000-000000000002', 'birth', 'Birth certificate', true, 'new');

set role authenticated;
-- The school year and its calendar belong to Student Services.
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok(not t_allowed(save_school_year('Next year', current_date + 240, current_date + 520)), 'A principal can''t set up the school year');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false);
select t_ok(t_allowed(save_school_year('Next year', current_date + 240, current_date + 520)), 'The Director of Student Services can');
select t_ok((build_school_calendar((select id from school_years where name = 'Next year')) ->> 'added')::int between 195 and 205, 'Building the calendar adds every weekday');
select t_ok(t_allowed(set_school_day(:'YEAR', (select min(day) from school_days where day > current_date), 'holiday', null, 'District holiday')), 'A day can be marked a holiday');
select t_ok(not is_school_day((select min(day) from school_days where day > current_date and kind = 'holiday')), 'and it is no longer a school day');

-- Enroll, withdraw and transfer keep a history and keep the student record in step.
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select t_ok(not t_allowed(enroll_in_school(:'AVA', :'RBE', '4')), 'A student can''t be enrolled twice at once');
select t_ok(not t_allowed(withdraw_student(:'BEN', current_date, null, 'Moved')), 'The office can''t withdraw a student at another campus');
select t_ok(t_allowed(withdraw_student(:'CAL', current_date, null, 'Moved out of the district')), 'It can withdraw its own');
select t_ok(not t_allowed(transfer_student(:'AVA', :'OAK', current_date)), 'A transfer needs someone who covers both campuses');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false);
select t_ok(t_allowed(transfer_student(:'AVA', :'OAK', current_date)), 'Student Services transfers a student');
reset role;
select t_ok((select status = 'withdrawn' and withdrawn_on = current_date from students where id = :'CAL'), 'A withdrawal updates the student record');
select t_ok((select count(*) from enrollments where student = :'AVA') = 2 and (select campus from students where id = :'AVA') = :'OAK'
  and (select exited_on from enrollments where student = :'AVA' and campus = :'RBE') = current_date - 1, 'A transfer ends one enrollment and starts the next, with no gap or overlap');
select t_ok((select count(*) from events where name = 'student.enrollment.started') = 1 and (select count(*) from events where name = 'student.enrollment.ended') = 1, 'Other stacks hear about it as events');

-- Registration: staff-entered needs a second person; documents gate approval unless the district allows a note.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select start_registration(jsonb_build_object('first_name', 'Dee', 'last_name', 'New', 'birth_date', '2017-09-01', 'grade', '3', 'campus', :'RBE',
  'adult_name', 'Nia New', 'adult_email', 'nia@example.org', 'adult_phone', '512-555-0199', 'address', '9 Oak Ln')) ->> 'id' as reg \gset
select t_ok(:'reg' is not null, 'The campus office starts a registration');
select t_ok(not t_allowed(start_registration(jsonb_build_object('first_name', 'X', 'last_name', 'Y', 'birth_date', '2017-01-01', 'campus', :'OAK'))), 'Not at another campus');
select t_ok(not t_allowed(decide_registration(:'reg', true)), 'A draft can''t be approved');
select t_ok(t_allowed(submit_registration(:'reg')), 'It is sent in');
select t_ok(not t_allowed(decide_registration(:'reg', true, 'ok')), 'Whoever entered it can''t approve it');
select t_ok((enrollment_overview() #>> '{registrations,0,adult_phone}') = '•••• 0199' and (enrollment_overview() #>> '{registrations,0,born}') = '2017', 'The queue shows masked contact details');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok(reveal_student_field('registrations', 'adult_phone', :'reg', 'Calling about a missing document') ->> 'value' = '512-555-0199', 'A reveal works on a registration, with a reason');
select t_ok(not t_allowed(decide_registration(:'reg', true)), 'Required documents are missing, so approval needs a note');
select t_ok(t_allowed(check_registration_document(:'reg', 'f3000000-0000-0000-0000-000000000001', 'Verified')), 'A document is checked in');
select t_ok(t_allowed(decide_registration(:'reg', true, 'Birth certificate coming from the previous state')), 'With a note the principal approves it');
reset role;
select t_ok((select count(*) from students where first_name = 'Dee' and status = 'enrolled' and local_id ~ '^S\d+$') = 1, 'Approval creates the student with a new number');
select t_ok(exists (select 1 from enrollments e join students s on s.id = e.student where s.first_name = 'Dee' and e.exited_on is null), 'and enrolls them');
select t_ok(exists (select 1 from student_guardians sg join guardians g on g.id = sg.guardian where g.email = 'nia@example.org' and not sg.identity_verified and sg.is_primary),
  'The adult is on file, primary, with identity not yet verified');
update settings set value = 'false' where key = 'sis_enroll_with_missing_documents';

-- A parent: online registration is off until the district opens it; then theirs alone.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'MOMU')::text, false);
select t_ok(not t_allowed(start_registration(jsonb_build_object('first_name', 'Kit', 'last_name', 'Sample', 'birth_date', '2019-02-02', 'campus', :'RBE'))), 'Online registration is closed by default');
reset role; update settings set value = 'true' where key = 'sis_registration_open'; set role authenticated;
select start_registration(jsonb_build_object('first_name', 'Kit', 'last_name', 'Sample', 'birth_date', '2019-02-02', 'grade', 'K', 'campus', :'RBE')) ->> 'id' as kit \gset
select t_ok(:'kit' is not null and (my_registrations() #>> '{registrations,0,student}') = 'Kit Sample', 'Opened, a parent registers a sibling and sees it in the portal');
select t_ok(t_allowed(submit_registration(:'kit')), 'and sends it in');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select t_ok(not t_allowed(decide_registration(:'kit', true, 'note')), 'With the setting off, missing documents block approval even with a note');
select t_ok(not t_allowed(decide_registration(:'kit', false)), 'A denial needs a reason');

-- Re-registration: a draft per enrolled student with a primary adult; the parent confirms the details.
select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false);
select t_ok((open_reregistration((select id from school_years where name = 'Next year')) ->> 'drafts')::int = 2, 'Re-registration drafts one per enrolled student with a primary adult');
select t_ok((open_reregistration((select id from school_years where name = 'Next year')) ->> 'drafts')::int = 0, 'Opening it again adds nothing');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'MOMU')::text, false);
select id as rereg from (select (x ->> 'id')::uuid id from jsonb_array_elements(my_registrations() -> 'registrations') x where x ->> 'kind' = 'returning') q \gset
select t_ok(t_allowed(update_registration(:'rereg', jsonb_build_object('adult_phone', '512-555-0777'))) and t_allowed(submit_registration(:'rereg')), 'The parent corrects the phone and confirms');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRN2')::text, false);
select t_ok(t_allowed(check_registration_document(:'rereg', 'f3000000-0000-0000-0000-000000000001', 'Received')) and t_allowed(decide_registration(:'rereg', true)), 'The campus approves it');
reset role;
select t_ok((select phone from guardians where id = :'MOM') = '512-555-0777', 'and the adult''s record takes the confirmed phone');

-- Records requests carry a due date in working days.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select t_ok(not t_allowed(open_records_request(:'BEN', 'outgoing', 'Elsewhere ISD')), 'Not for a student at another campus');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRN2')::text, false);
select t_ok(t_allowed(open_records_request(:'BEN', 'outgoing', 'Elsewhere ISD', date '2026-11-02')), 'A records request is logged');
reset role;
select t_ok((select due_on from records_requests) = date '2026-11-16', 'Due ten working days later (the district''s setting)');
set role authenticated;
select t_ok(t_allowed(complete_records_request((select (x ->> 'id')::uuid from jsonb_array_elements(enrollment_overview() -> 'requests') x limit 1))), 'and marked sent');
reset role;
select t_ok((select count(*) from sensitive_access_log where field = 'records_request' and student = :'BEN') = 1, 'Sending records is in the student''s access log');
select t_ok(not has_table_privilege('authenticated', 'registrations', 'select') and not has_table_privilege('authenticated', 'enrollments', 'select'), 'Browsers read enrollment through functions only');

-- Bulk loading (0159): the same functions, so the same role checks.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false);
select import_rows('attendance_codes', '[{"code":"A","label":"Absent","kind":"absent","excused":"no"},{"code":"E","label":"Excused","kind":"absent","excused":"yes"}]', true) as imp \gset
select t_ok((:'imp'::jsonb ->> 'errors')::int = 0, 'Attendance codes load in bulk');
select import_rows('school_calendar', jsonb_build_array(jsonb_build_object('school_year', 'This year', 'day', (current_date + 30)::text, 'kind', 'closure', 'note', 'Bad weather')), true) as imp \gset
select t_ok((:'imp'::jsonb ->> 'errors')::int = 0, 'Calendar days load in bulk');
select import_rows('discipline_codes', '[{"kind":"action","code":"ISS","label":"In-school suspension","removal":"yes"}]', true) as imp \gset
select import_rows('graduation_requirements', '[{"plan":"District plan","subject":"Math","credits":"4"}]', true) as imp2 \gset
select t_ok((:'imp'::jsonb ->> 'errors')::int = 0 and (:'imp2'::jsonb ->> 'errors')::int = 0, 'Discipline codes and graduation requirements load in bulk');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select import_rows('enrollment_codes', '[{"kind":"exit","code":"X9","label":"Other"}]', true) as imp \gset
select t_ok((:'imp'::jsonb ->> 'errors')::int = 1, 'The campus office can''t load district code lists');
reset role;
select t_ok((select excused from attendance_codes where code = 'E') and (select removal from discipline_codes where code = 'ISS')
  and (select kind from school_days where day = current_date + 30 and note = 'Bad weather') = 'closure', 'and the rows landed as written');
