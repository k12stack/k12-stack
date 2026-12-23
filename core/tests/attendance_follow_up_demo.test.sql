-- Attendance follow-up and discipline limits in the demo district (0366, 0367): the campus office, a principal and Student
-- Services each find their part, a kindergarten student can't be sent home for 60 days, and loading the file twice adds nothing.
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_attendance_follow_up.sql
create temp table af_before as select (select count(*) from student_limits) l, (select count(*) from attendance) a, (select count(*) from attendance_steps) s, (select count(*) from discipline_requests) r, (select count(*) from discipline_due) d;
\i supabase/seed/demo_attendance_follow_up.sql
select t_ok((select (l, a, s, r, d) = ((select count(*) from student_limits), (select count(*) from attendance), (select count(*) from attendance_steps), (select count(*) from discipline_requests), (select count(*) from discipline_due)) and l = 9 and r = 1 and d = 1 from af_before), 'Loading the file twice adds nothing');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('af' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('af' || key)::uuid, key from demo_personas where person is not null;
create function af_as(p_persona text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('af' || p_persona)::uuid::text, false) $$;
grant execute on function af_as(text) to authenticated;
select t_ok((select bool_and(basis like 'Made up for the demo%' and source = 'District policy') from student_limits), 'Every number in the demo says it is made up, and none is called law');
set role authenticated;

select af_as('campus_attendance');
create temp table af_list as select x ->> 'name' as name, x from jsonb_array_elements(attendance_follow_up() -> 'list') x;
select t_ok((select x ->> 'next' = 'Notice' and not (x ->> 'started')::boolean from af_list where name = 'Walsh, Silas'), 'Silas reached a count and nobody has started');
select t_ok((select x ->> 'next' = 'Notice' and x #>> '{done,0,kind}' = 'Call' from af_list where name = 'Morales, Opal'), 'Opal has a call and her letter is next');
select t_ok((select x ->> 'next' = 'Look at attendance again' and jsonb_array_length(x -> 'done') = 3 from af_list where name = 'Meyer, Abel'), 'Abel has a call, a letter and a plan, and a day to look again');
select t_ok(not exists (select 1 from af_list where x ->> 'campus' not like 'Riverbend%'), 'and the office sees its own campus only');
select t_ok(attendance_follow_up() ->> 'can_approve' = 'false' and attendance_letter((attendance_follow_up() #>> '{letters,0,id}')::uuid) ->> 'can_approve' = 'false', 'The clerk can''t approve');
select t_ok(not t_allowed(email_attendance_letter((attendance_follow_up() #>> '{letters,0,id}')::uuid)), 'No email goes to a parent in the demo either: the switch is off');

select af_as('campus_principal');
select t_ok(attendance_letter((attendance_follow_up() #>> '{letters,0,id}')::uuid) ->> 'body' like '%Dear Finn Morales,%Opal Morales, grade 3%', 'The principal reads the letter');
select t_ok(t_allowed(decide_attendance_letter((attendance_follow_up() #>> '{letters,0,id}')::uuid, 'Approved')), 'and approves it');
select t_ok(jsonb_array_length(attendance_packet((attendance_follow_up() #>> '{packets,0,id}')::uuid) #> '{content,steps}') = 3, 'The referral file has the three steps');
select t_ok(discipline_limits() #>> '{waiting,0,can_decide}' = 'false' and discipline_limits() #>> '{due,0,label}' = 'Conference with the parent', 'The principal sees a removal waiting for Student Services and a conference due');
create temp table af_kid as select x ->> 'student' as id from jsonb_array_elements(incident_detail('dc000000-0000-0000-0000-000000000001') -> 'students') x where x ->> 'role' = 'involved' and x ->> 'grade' = 'K' limit 1;
select t_ok(assign_discipline_action('dc000000-0000-0000-0000-000000000001', (select id::uuid from af_kid), 'A04', current_date, 60) ->> 'reason' like '%no more than 5 days for one incident%', 'A 60 day suspension in kindergarten is refused with the reason');

select af_as('student_records_director');
select t_ok(t_allowed(decide_discipline_request((discipline_limits() #>> '{waiting,0,id}')::uuid, 'Refused', 'Use the lunch plan first (demo).')), 'Student Services answers');
select af_as('campus_teacher');
select t_ok(not t_allowed(attendance_follow_up()) and not t_allowed(discipline_limits()), 'A teacher sees neither');
select af_as('campus_counselor');
select t_ok(not t_allowed(attendance_follow_up_student('d5100000-0000-0000-0000-000000000083')), 'and a counselor opens no student''s follow-up unless the district gives that role');
