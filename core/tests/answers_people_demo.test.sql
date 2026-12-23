-- Siri answers for the people stacks, on the demo district: Campus (who is out today, open sub jobs), Human Resources
-- (credentials expiring), Teaching and Learning (grading alerts, progress notices) and Student Records (attendance
-- today). Each answer is offered only to the people who open its records on that stack's own screen, answers through
-- my_answers() and answer_step() as the app does, and the student answers carry counts only: no student's name or id.
-- Run: core/tests/run.sh core/tests/answers_people_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_cleanliness.sql
\i supabase/seed/demo_safety.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('pa' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('pa' || key)::uuid, key from demo_personas where person is not null;
create function pa_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('pa' || p_persona)::uuid::text, false) $$;

-- Two absences today, so "who is out" has someone to name: a Riverbend teacher on sick leave who needs a sub (the
-- sub job posts itself), and someone who reports to the Director of Technology on family and medical leave, not yet
-- approved. Neither leave type may be said. "Today" is the district's day, as the answer reads it, so the test
-- also passes in the evening, when the server's date is already tomorrow.
insert into absences (person, leave_type, starts, ends, workdays, calendar_days, status, needs_sub)
  values ('d1000000-0000-0000-0000-000000000004', 'LSL', (now() at time zone _tz())::date, (now() at time zone _tz())::date, 1, 1, 'Approved', true);
insert into absences (person, leave_type, starts, ends, workdays, calendar_days, status, needs_sub)
  select p.id, 'FML', (now() at time zone _tz())::date, (now() at time zone _tz())::date + 3, 1, 4, 'Requested', false
    from people p, demo_personas d where d.key = 'it_director' and p.id = 'd0000000-0000-0000-0000-000000000016' and hr_reports_to(p.id, d.person);

-- What each persona is offered, and each answer, read once through my_answers() and answer_step() as the app reads them
create table pa_answers (persona text, key text, offered boolean, ans jsonb);
grant select, insert on pa_answers to authenticated;
create function pa_keep(p_persona text) returns int language plpgsql as $$
declare m jsonb; k text;
begin
  perform pa_as(p_persona);
  m := my_answers();
  foreach k in array array['employee.out_today', 'employee.sub_jobs', 'people.credentials_expiring',
                           'learning.grading_alerts', 'learning.progress_notices', 'student.attendance_today'] loop
    insert into pa_answers values (p_persona, k, exists (select 1 from jsonb_array_elements(m -> 'items') i where i ->> 'key' = k),
                                   answer_step(k, 'answer', '{"facts":{}}'));
  end loop;
  return 6;
end $$;
create function pa_offered(p_persona text, p_key text) returns boolean language sql as $$
  select offered from pa_answers where persona = p_persona and key = p_key $$;
create function pa_say(p_persona text, p_key text) returns text language sql as $$
  select ans -> 'answer' ->> 'say' from pa_answers where persona = p_persona and key = p_key $$;
create function pa_ans(p_persona text, p_key text) returns jsonb language sql as $$
  select ans -> 'answer' from pa_answers where persona = p_persona and key = p_key $$;
-- Refused: not offered, and answer_step gives no answer
create function pa_refused(p_persona text, p_key text) returns boolean language sql as $$
  select not offered and not coalesce((ans ->> 'allowed')::boolean, false)
         and (ans -> 'answer' is null or ans -> 'answer' = 'null'::jsonb)
    from pa_answers where persona = p_persona and key = p_key $$;
-- No student of the district is named or numbered anywhere in an answer: full name either way round, the local id,
-- the record id, and a last name on its own wherever no staff member shares it. Reads students as the test owner.
create function pa_no_student(p_ans jsonb) returns boolean language sql security definer set search_path = public as $$
  select p_ans is not null and not exists (
    select 1 from students s
     where position(lower(s.first_name || ' ' || s.last_name) in lower(p_ans::text)) > 0
        or position(lower(s.last_name || ', ' || s.first_name) in lower(p_ans::text)) > 0
        or position(lower(s.local_id) in lower(p_ans::text)) > 0
        or position(s.id::text in p_ans::text) > 0
        or (p_ans::text ~* ('\m' || s.last_name || '\M')
            and not exists (select 1 from people p where p.full_name ~* ('\m' || s.last_name || '\M'))))
$$;
grant execute on function pa_no_student(jsonb) to authenticated;
-- One answer read as the API reads it: allowed, with something to say
create function pa_ro_ok(p_key text) returns boolean language sql as $$
  select coalesce((a ->> 'allowed')::boolean, false) and coalesce(a -> 'answer' ->> 'say', '') <> ''
    from (select answer_step(p_key, 'answer', '{"facts":{}}') as a) x $$;
select t_ok((select count(*) from students) >= 20, 'The demo district has students to check against');

set role authenticated;
select pa_keep(k) from unnest(array['campus_principal', 'campus_teacher', 'campus_sub', 'it_director', 'hr_specialist', 'hr_employee',
  'hr_hiring_manager', 'hr_clerk', 'learning_teacher', 'learning_principal', 'student_records_office', 'student_records_counsel',
  'hr_hourly', 'wo_director']) k;

-- ===== Campus: who is out today =====
select t_ok(pa_offered('campus_principal', 'employee.out_today'), 'A principal is offered "who is out today"');
select t_ok(pa_say('campus_principal', 'employee.out_today') like '%Riverbend Elementary%Jordan Patel%',
            'and hears their campus staff by name: ' || pa_say('campus_principal', 'employee.out_today'));
select t_ok(pa_say('campus_principal', 'employee.out_today') like '%1 still needs a sub%'
            and pa_ans('campus_principal', 'employee.out_today') -> 'rows' -> 0 ->> 'value' = 'Sub job open', 'and whether the sub is found');
select t_ok(pa_ans('campus_principal', 'employee.out_today')::text !~* 'sick|leave' and pa_ans('campus_principal', 'employee.out_today') ->> 'link' = '#/campus/absences',
            'but never the leave type, and the card opens Absences');
select t_ok(not pa_offered('it_director', 'employee.out_today'),
            'A department head is not offered it: no screen shows a director their team''s absences yet');
select t_ok(pa_refused('campus_teacher', 'employee.out_today'), 'A teacher is not offered it and gets no answer');
select t_ok(pa_refused('hr_clerk', 'employee.out_today'), 'nor is an HR clerk');

-- ===== Campus: open sub jobs =====
select t_ok(pa_offered('campus_principal', 'employee.sub_jobs') and pa_say('campus_principal', 'employee.sub_jobs') ~ '^\d+ sub jobs? (is|are) open from today',
            'A principal hears the open sub jobs on their fill board: ' || pa_say('campus_principal', 'employee.sub_jobs'));
select t_ok(pa_ans('campus_principal', 'employee.sub_jobs')::text !~ '\$' and pa_ans('campus_principal', 'employee.sub_jobs') ->> 'link' = '#/campus/subs',
            'with no pay, and the card opens Subs');
select t_ok(pa_offered('campus_sub', 'employee.sub_jobs') and pa_say('campus_sub', 'employee.sub_jobs') like '%open for you%'
            and pa_ans('campus_sub', 'employee.sub_jobs') ->> 'link' = '#/campus/sub-jobs',
            'A substitute hears the jobs offered to them: ' || pa_say('campus_sub', 'employee.sub_jobs'));
select t_ok(pa_refused('campus_sub', 'employee.out_today'), 'but not who is out');
select t_ok(pa_refused('campus_teacher', 'employee.sub_jobs'), 'A teacher is not offered the sub jobs');

-- ===== Human Resources: credentials expiring =====
select t_ok(pa_offered('hr_specialist', 'people.credentials_expiring')
            and pa_say('hr_specialist', 'people.credentials_expiring') ~ '^(No staff credential|\d+ staff credentials? expires?) ',
            'HR staff hear the credentials expiring in 60 days: ' || pa_say('hr_specialist', 'people.credentials_expiring'));
select pa_as('hr_specialist');
select t_ok((pa_ans('hr_specialist', 'people.credentials_expiring') ->> 'count')::int
            = (select count(*) from employee_credentials c join people p on p.id = c.person where p.active and c.expires between current_date and current_date + 60),
            'and the count is what HR''s own read of the table gives');
select t_ok(pa_ans('hr_specialist', 'people.credentials_expiring') ->> 'link' = '#/hr/credentials', 'The card opens Credentials');
select t_ok(pa_refused('hr_employee', 'people.credentials_expiring'), 'A teacher is not offered it');
select t_ok(pa_refused('hr_hiring_manager', 'people.credentials_expiring'), 'nor is a supervisor, whose HR screen is My HR only');

-- ===== Teaching and Learning: grading alerts =====
select t_ok(pa_offered('learning_teacher', 'learning.grading_alerts') and pa_say('learning_teacher', 'learning.grading_alerts') like '%grading window%',
            'A teacher hears their grading alerts: ' || pa_say('learning_teacher', 'learning.grading_alerts'));
select t_ok(pa_ans('learning_teacher', 'learning.grading_alerts') -> 'rows' -> 0 ->> 'label' like '%Grade 3%', 'counted per class section');
select t_ok(pa_no_student(pa_ans('learning_teacher', 'learning.grading_alerts')), 'and no student is named');
select t_ok(pa_offered('learning_principal', 'learning.grading_alerts') and pa_say('learning_principal', 'learning.grading_alerts') like '%teacher%',
            'A principal hears grading by teacher: ' || pa_say('learning_principal', 'learning.grading_alerts'));
select t_ok(pa_no_student(pa_ans('learning_principal', 'learning.grading_alerts')), 'and no student is named');
select t_ok(pa_refused('hr_clerk', 'learning.grading_alerts') and pa_refused('wo_director', 'learning.grading_alerts'), 'Office staff outside a campus are not offered it');

-- ===== Teaching and Learning: progress notices =====
select t_ok(pa_offered('learning_teacher', 'learning.progress_notices') and pa_say('learning_teacher', 'learning.progress_notices') like '%progress notice%',
            'A teacher hears the progress notices due: ' || pa_say('learning_teacher', 'learning.progress_notices'));
select t_ok(pa_no_student(pa_ans('learning_teacher', 'learning.progress_notices')),
            'with counts only, though the student who needs one is on the teacher''s own screen');
select t_ok(pa_offered('learning_principal', 'learning.progress_notices') and pa_no_student(pa_ans('learning_principal', 'learning.progress_notices'))
            and pa_ans('learning_principal', 'learning.progress_notices') ->> 'link' = '#/learning/notice-tracker',
            'A principal hears them per section at their campus, no student named: ' || pa_say('learning_principal', 'learning.progress_notices'));
select t_ok(pa_refused('hr_clerk', 'learning.progress_notices'), 'Someone with no class and no campus is not offered it');

-- ===== Student Records: attendance today =====
select t_ok(pa_offered('student_records_office', 'student.attendance_today') and pa_say('student_records_office', 'student.attendance_today') like '%attendance%Riverbend Elementary%',
            'The campus office hears attendance at their campus: ' || pa_say('student_records_office', 'student.attendance_today'));
select t_ok(pa_no_student(pa_ans('student_records_office', 'student.attendance_today')), 'counts only: no student is named');
select t_ok(jsonb_array_length(pa_ans('student_records_office', 'student.attendance_today') -> 'rows') between 1 and 8
            and pa_ans('student_records_office', 'student.attendance_today') -> 'rows' -> 0 ->> 'label' = 'Riverbend Elementary', 'one row per campus');
select t_ok(pa_offered('campus_teacher', 'student.attendance_today') and pa_no_student(pa_ans('campus_teacher', 'student.attendance_today'))
            and pa_say('campus_teacher', 'student.attendance_today') !~ '\d+(\.\d)?%',
            'A teacher hears only their own rolls, no campus rate: ' || pa_say('campus_teacher', 'student.attendance_today'));
select t_ok(pa_refused('hr_hourly', 'student.attendance_today') and pa_refused('hr_specialist', 'student.attendance_today'),
            'Staff with no class and no attendance role are not offered it');
select t_ok(pa_refused('student_records_counsel', 'student.attendance_today'), 'nor is General Counsel, who does not open the Attendance screen');

-- ===== Every answer runs in a read-only transaction, as the API runs them =====
select pa_as('campus_principal');
begin read only;
select t_ok(pa_ro_ok('employee.out_today'), 'Who is out today answers in a read-only transaction');
select t_ok(pa_ro_ok('employee.sub_jobs'), 'Open sub jobs answers in a read-only transaction');
select t_ok(pa_ro_ok('learning.grading_alerts'), 'Grading alerts answers in a read-only transaction');
select t_ok(pa_ro_ok('learning.progress_notices'), 'Progress notices answers in a read-only transaction');
select t_ok(pa_ro_ok('student.attendance_today'), 'Attendance today answers in a read-only transaction');
commit;
select pa_as('hr_specialist');
begin read only;
select t_ok(pa_ro_ok('people.credentials_expiring'), 'Credentials expiring answers in a read-only transaction');
commit;
select pa_as('campus_sub');
begin read only;
select t_ok(pa_ro_ok('employee.sub_jobs'), 'and so does a substitute''s sub jobs');
commit;
select pa_as('learning_teacher');
begin read only;
select t_ok(pa_ro_ok('learning.grading_alerts') and pa_ro_ok('learning.progress_notices') and pa_ro_ok('student.attendance_today'),
            'and a teacher''s grading, notices and rolls');
commit;
