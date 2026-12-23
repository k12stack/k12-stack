-- The Student Records screens on the phone (migration 0294), on the demo district. Who gets each screen in the phone's
-- Areas list follows the website's menu (0281); every screen a person gets has the website's own reader answering
-- them, and a screen the reader refuses is not on their list; restricted fields arrive masked and a reveal asks why
-- and is logged; highly restricted records and a special-program case open only to the people named for them; the
-- district's record notice comes first; and the changes the phone sends, in the shapes the phone builds them, go
-- through the website's own functions. No reader was added for the phone: it calls what the website calls.
-- Fixture: the demo seeds through demo_sis.sql.
-- Run from the repo root, on a database with 0294 and core/tests/helpers.sql:
--   psql -X -q -t -A -v ON_ERROR_STOP=1 -d $db -f core/tests/student_records_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('sr9' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('sr9' || key)::uuid, key from demo_personas where person is not null;
create function sr9_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('sr9' || p_persona)::uuid::text, false) $$;
-- The person's Student Records screens, by their website menu name, without the shared ones (0278).
create function sr9_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by s ->> 'screen' collate "C"), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
   where s ->> 'stack' = 'student_records' and s ->> 'screen' not in ('Signatures', 'Settings', 'Import', 'Parent portal') $$;
-- What the district holds, counted as the test's owner (nobody signed in reads these tables whole).
create function sr9_count(p_what text) returns bigint language plpgsql security definer as $$
declare n bigint;
begin
  execute format('select count(*) from %s', p_what) into n;
  return n;
end $$;
grant execute on function sr9_as(text), sr9_screens(), sr9_count(text) to authenticated;

-- Fixtures read as the owner: the teacher's class and a school day it met on, a guardian's real phone, a case.
create temp table sr9_fix as
  select (select c.id from classes c join class_staff cs on cs.class = c.id and cs.role = 'teacher'
            where cs.person = 'd0000000-0000-0000-0000-000000000012' and c.status = 'active'
              and exists (select 1 from class_enrollments e where e.class = c.id and (e.ends_on is null or e.ends_on >= current_date))
            order by c.name limit 1) as class_id,
         (select array_agg(phone) from guardians where phone is not null) as phones,
         (select id from program_cases order by opened_on limit 1) as case_id,
         (select id from registrations where status = 'Submitted' and created_by is null limit 1) as registration,
         (select id from discipline_incidents order by occurred_at limit 1) as incident,
         (select code from discipline_codes where kind = 'behavior' order by code limit 1) as behavior,
         (select code from attendance_codes where kind = 'absent' order by excused, code limit 1) as absent;
alter table sr9_fix add column school_day date, add column student uuid, add column campus uuid;
update sr9_fix set campus = (select campus from classes where id = class_id);
update sr9_fix set school_day = (select d::date from generate_series(current_date, current_date - 30, interval '-1 day') d
                                   where is_school_day(d::date, campus) order by d desc limit 1);
update sr9_fix set student = (select e.student from class_enrollments e where e.class = class_id
                                and e.starts_on <= school_day and (e.ends_on is null or e.ends_on >= school_day) limit 1);
grant select on sr9_fix to authenticated;
-- The district lets teachers take roll up to 30 days back (Settings › Attendance), so the test does not hang on today
-- being a school day.
update settings set value = to_jsonb(30) where key = 'sis_attendance_teacher_days_back';

create temp table sr9_all (screen text);
insert into sr9_all values ('Students'), ('Families'), ('Enrollment'), ('Next year'), ('Compare'), ('Attendance'), ('Scheduling'), ('Report cards'),
  ('Discipline'), ('Special programs'), ('Data protection'), ('Transfers'), ('Athletics'), ('Check-out'), ('Enrollment outlook'), ('Attendance areas'), ('School events'), ('Fees and lunch');
grant select on sr9_all to authenticated;

-- ===================================================================== The screens
select t_ok((select count(*) from app_screens where stack = 'student_records' and area = 'Student Records' and sort < 900
              and may = '_app_menu_may(text,text)'::regprocedure) = 18,
            'Eighteen Student Records screens are registered in the Student Records area, following the website''s menu');
select t_ok((select array_agg(screen order by sort) from app_screens where stack = 'student_records' and sort < 900)
              = array['Students', 'Families', 'Enrollment', 'Next year', 'Transfers', 'Enrollment outlook', 'Attendance areas', 'Attendance', 'Scheduling', 'Report cards', 'Discipline',
                      'Special programs', 'Athletics', 'School events', 'Check-out', 'Compare', 'Fees and lunch', 'Data protection'],
            'in the website''s menu order, with Settings and Import after them');
select t_ok((select count(*) from app_menu_screens m join sr9_all a on a.screen = m.screen where m.stack = 'student_records') = 18,
            'and each has the website menu''s row, so the phone shows it to the same people');
select t_ok(not exists (select 1 from pg_proc where pronamespace = 'public'::regnamespace
                          and (proname like 'sr\_app\_%' or proname like '\_sr\_%' or proname like 'public\_%student%')),
            'No reader was added for the phone, and nothing named public_');
select t_ok((select bool_and(exists (select 1 from pg_proc p where p.proname = f and p.pronamespace = 'public'::regnamespace
                                        and p.prosecdef and has_function_privilege('authenticated', p.oid, 'execute')))
               from unnest(array['student_roster', 'reveal_student_field', 'family_registration_status', 'enrollment_overview',
                 'attendance_overview', 'attendance_roll', 'schedule_overview', 'grades_overview', 'student_transcript',
                 'discipline_overview', 'incident_detail', 'restraint_detail', 'programs_overview', 'program_case_detail',
                 'my_accommodations', 'sis_protection_overview', 'record_notice', 'acknowledge_record_notice',
                 'start_registration', 'submit_registration', 'check_registration_document', 'decide_registration',
                 'withdraw_student', 'transfer_student', 'open_records_request', 'complete_records_request', 'save_school_year',
                 'build_school_calendar', 'set_school_day', 'set_school_year_status', 'open_reregistration',
                 'save_registration_requirement', 'save_enrollment_code', 'backfill_enrollments', 'take_attendance',
                 'correct_attendance', 'decide_absence_note', 'save_attendance_code', 'run_scheduler', 'publish_schedule',
                 'save_schedule_section', 'save_course_request', 'change_schedule', 'post_class_grades',
                 'set_grading_period_status', 'save_grading_period', 'finalize_year_grades', 'change_posted_grade',
                 'save_graduation_requirement', 'set_student_grad_plan', 'add_transfer_credit', 'report_incident',
                 'record_discipline_notice', 'close_incident', 'log_restraint', 'record_restraint_notice', 'save_discipline_code',
                 'refer_student', 'add_program_event', 'set_case_team', 'save_plan', 'add_plan_item', 'finalize_plan',
                 'record_goal_progress', 'save_program_deadline_rule', 'open_sis_access_review', 'confirm_sis_access', 'next_year_overview', 'plan_next_year',
                 'set_campus_feeder', 'set_next_year', 'approve_next_year', 'rehearse_next_year', 'start_next_year', 'undo_next_year',
                 'registration_matches', 'same_students', 'mark_students_differ', 'save_school_term', 'remove_school_term',
                 'comparison_history', 'compare_students', 'finish_comparison', 'student_schedule', 'suggest_schedule', 'place_student']) f),
            'Every function the phone calls is the website''s own, checks the caller itself, and is open to signed-in people');
select t_ok((select class_id is not null and school_day is not null and student is not null and case_id is not null
                and registration is not null and incident is not null and absent is not null from sr9_fix),
            'The demo has a class the teacher takes roll for, a school day it met, a program case and a registration to decide');
set role authenticated;

-- ===================================================================== A principal
select sr9_as('student_records_principal');
select t_ok(sr9_screens() = (select array_agg(screen order by screen collate "C") from sr9_all where screen not in ('Compare', 'Enrollment outlook', 'Attendance areas')), 'A principal gets all fifteen screens about their students, not the district''s enrollment planning');
select t_ok((record_notice('student') ->> 'needs_ack')::boolean, 'and the district''s record notice comes first');
select t_ok((acknowledge_record_notice('student') ->> 'allowed')::boolean, 'which the principal acknowledges');
select t_ok(not (record_notice('student') ->> 'needs_ack')::boolean, 'and then it stays out of the way');
create temp table sr9_roster as select student_roster() r;
select t_ok((select jsonb_array_length(r) between 1 and sr9_count('students') - 1 from sr9_roster),
            'Students lists the principal''s own campus, not the district');
select t_ok((select bool_and(x ->> 'born' ~ '^\d{4}$') from sr9_roster, jsonb_array_elements(r) x),
            'with each date of birth masked to the year');
select t_ok((select bool_and(a ->> 'phone' is null or not (a ->> 'phone' = any (f.phones)))
               from sr9_roster, jsonb_array_elements(r) x, jsonb_array_elements(x -> 'adults') a, sr9_fix f),
            'and no adult''s phone whole');
select t_ok(not (reveal_student_field('students', 'birth_date', (select (r -> 0 ->> 'id')::uuid from sr9_roster), '') ->> 'allowed')::boolean,
            'A reveal without a reason is refused');
select t_ok((reveal_student_field('students', 'birth_date', (select (r -> 0 ->> 'id')::uuid from sr9_roster), 'Field trip form') ->> 'value')
              ~ '^\d{4}-\d{2}-\d{2}$',
            'and with one shows the value');
select t_ok(not (reveal_student_field('program_cases', 'referral_reason_enc', (select case_id from sr9_fix), 'Curious') ->> 'allowed')::boolean,
            'A highly restricted field never opens by a reveal');
select t_ok((enrollment_overview() ->> 'allowed')::boolean and (attendance_overview() ->> 'allowed')::boolean
              and (schedule_overview() ->> 'allowed')::boolean and (grades_overview() ->> 'allowed')::boolean
              and (discipline_overview() ->> 'can_manage')::boolean and (programs_overview() ->> 'sees_cases')::boolean
              and (family_registration_status() ->> 'allowed')::boolean and (sis_protection_overview() ->> 'allowed')::boolean,
            'and every other reader answers the principal, as on the website');
select t_ok((program_case_detail((select case_id from sr9_fix)) ->> 'allowed')::boolean, 'A case at the campus opens to the principal');
select t_ok(jsonb_array_length(discipline_overview() -> 'incidents') >= 1
              and (incident_detail((discipline_overview() -> 'incidents' -> 0 ->> 'id')::uuid) ->> 'allowed')::boolean,
            'and so does an incident, decrypted');

-- ===================================================================== The campus office
select sr9_as('student_records_office');
select t_ok(sr9_screens() = array['Attendance', 'Check-out', 'Data protection', 'Discipline', 'Enrollment', 'Families', 'Fees and lunch', 'Next year', 'School events', 'Students', 'Transfers'],
            'The campus office gets Students, Families, Enrollment, Next year, Transfers, Attendance, Discipline, School events, Check-out, Fees and lunch, and Data protection');
select t_ok(schedule_overview() is null and grades_overview() is null and programs_overview() is null,
            'and the readers of the other three refuse them, as the menu does');
select t_ok(not (discipline_overview() ->> 'can_manage')::boolean
              and not (incident_detail((select incident from sr9_fix)) ->> 'allowed')::boolean,
            'The office files referrals but does not read an incident');
select t_ok((decide_registration((select registration from sr9_fix), true, 'Proof of residence to follow.') ->> 'status') = 'Approved',
            'A registration is decided with the phone''s arguments, through the website''s decide_registration');
select t_ok(not (decide_registration((select registration from sr9_fix), true, null) ->> 'allowed')::boolean,
            'and once decided it can''t be decided again');

-- ===================================================================== A teacher
select sr9_as('learning_teacher');
select t_ok(sr9_screens() = array['Attendance', 'Discipline', 'Report cards', 'Special programs'],
            'A teacher gets Attendance, Report cards, Discipline and Special programs, and no other student record');
select t_ok(jsonb_array_length(student_roster()) = 0 and not (family_registration_status() ->> 'allowed')::boolean
              and enrollment_overview() is null and sis_protection_overview() is null,
            'and the other readers give the teacher nothing');
select t_ok((select (take_attendance(f.class_id, f.school_day, jsonb_build_array(jsonb_build_object('student', f.student, 'code', f.absent))) ->> 'allowed')::boolean
               from sr9_fix f),
            'A roll is taken with the phone''s marks, through the website''s take_attendance');
select t_ok((select x ->> 'code' = f.absent from sr9_fix f, jsonb_array_elements(attendance_roll(f.class_id, f.school_day) -> 'students') x
              where (x ->> 'id')::uuid = f.student),
            'and the roll shows the mark');
select t_ok((select (report_incident(f.campus, now() - interval '1 hour', f.behavior,
                                     'Pushed another student in line at lunch.', jsonb_build_array(jsonb_build_object('student', f.student, 'role', 'involved')), null)
                     ->> 'allowed')::boolean from sr9_fix f),
            'A referral is filed with the phone''s list of students');
select t_ok(not (discipline_overview() ->> 'can_manage')::boolean and jsonb_array_length(discipline_overview() -> 'incidents') = 0
              and jsonb_array_length(discipline_overview() -> 'mine') >= 1,
            'and the teacher sees its status, not the incident');
select t_ok((select (refer_student(f.student, 'section_504', 'Squints at the board and asks to move closer.') ->> 'allowed')::boolean from sr9_fix f),
            'A teacher refers a student through the website''s refer_student');
select t_ok(not (programs_overview() ->> 'sees_cases')::boolean and jsonb_array_length(programs_overview() -> 'cases') = 0
              and not (program_case_detail((select case_id from sr9_fix)) ->> 'allowed')::boolean,
            'and never sees a case unless put on it');

-- ===================================================================== Student Services
select sr9_as('student_records_director');
select t_ok((sis_protection_overview() ->> 'manager')::boolean and jsonb_array_length(sis_protection_overview() -> 'log') >= 1,
            'The Director of Student Services reads the access log, with the reveals in it');
select t_ok((open_sis_access_review(null) ->> 'allowed')::boolean or (sis_protection_overview() -> 'review') is not null,
            'and an access review is open to confirm on the phone');

-- ===================================================================== Outsiders, the superintendent and nobody
select sr9_as('wo_director');
select t_ok(sr9_screens() = '{}', 'The Director of Maintenance gets no Student Records screen');
select t_ok(jsonb_array_length(student_roster()) = 0 and enrollment_overview() is null and discipline_overview() is null,
            'and the readers give them nothing');
select sr9_as('supt_student_records');
select t_ok(sr9_screens() = (select array_agg(screen order by screen collate "C") from sr9_all), 'The superintendent, who reads everything, gets every screen');
select t_ok((record_notice('student') ->> 'needs_ack')::boolean and enrollment_overview() is null,
            'but nothing opens before the record notice, as on the website');
select set_config('request.jwt.claim.sub', '', false);
select t_ok(jsonb_array_length(student_roster()) = 0 and enrollment_overview() is null and jsonb_array_length(my_app_areas()) = 0,
            'Nobody signed in reads anything');
reset role;
