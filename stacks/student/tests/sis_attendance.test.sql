-- fixture: none
-- SIS phase 2 (0154): roll by the teacher, the official daily record, corrections with a trail, absence notes, the watch list.
\i stacks/student/tests/sis_fixture.sql
-- a school day to work on: today, whatever the weekday
insert into school_days (year, day) select :'YEAR', current_date where not exists (select 1 from school_days where day = current_date);
insert into attendance_codes (code, label, kind, excused) values ('A', 'Absent', 'absent', false), ('E', 'Excused absence', 'absent', true), ('T', 'Tardy', 'tardy', false);
update settings set value = '"2"' where key = 'sis_attendance_official_period';
update settings set value = '"E"' where key = 'sis_attendance_excused_code';

set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH2')::text, false);
select t_ok(attendance_roll(:'CLS') is null, 'A teacher can''t open another teacher''s roll');
select t_ok(not t_allowed(take_attendance(:'CLS', current_date, '[]')), 'or take it');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(jsonb_array_length(attendance_roll(:'CLS') -> 'students') = 2, 'The teacher sees their own roster');
select t_ok(jsonb_array_length(attendance_overview() -> 'my_classes') = 1 and jsonb_array_length(attendance_overview() -> 'exceptions') = 0, 'The teacher''s screen lists their classes and no campus data');
select t_ok(not t_allowed(take_attendance(:'CLS', current_date, jsonb_build_array(jsonb_build_object('student', :'AVA', 'code', 'ZZ')))), 'A code must be in the district''s list');
select t_ok((take_attendance(:'CLS', current_date, jsonb_build_array(jsonb_build_object('student', :'AVA', 'code', 'A'))) ->> 'marked')::int = 1, 'The teacher takes roll: one absent, everyone else present');
select t_ok(not t_allowed(take_attendance(:'CLS', current_date - 30, '[]')), 'An old day is closed to teachers');
select t_ok(not t_allowed(take_attendance(:'CLS', current_date + 1, '[]')), 'Tomorrow can''t be taken');
select t_ok(not t_allowed(correct_attendance(:'AVA', current_date, 'E', 'Parent called')), 'A teacher can''t change the official record');
reset role;
select t_ok(_daily_code(:'AVA', current_date) = 'A' and _daily_code(:'CAL', current_date) is null, 'The official period''s mark is the day''s official record');
select t_ok((select count(*) from events where name = 'student.attendance.absent') = 1, 'An absence is announced as an event');
select t_ok((select count(*) from attendance_changes) = 0, 'First roll leaves no change trail');
set role authenticated;
select t_ok(t_allowed(take_attendance(:'CLS', current_date, jsonb_build_array(jsonb_build_object('student', :'AVA', 'code', 'T', 'minutes_late', 12)))), 'The teacher retakes roll: Ava came in late');
reset role;
select t_ok((select old_code = 'A' and new_code = 'T' and reason = 'Roll retaken' from attendance_changes), 'A retake is in the trail');

-- The office corrects with a reason; a campus elsewhere can't.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRN2')::text, false);
select t_ok(not t_allowed(correct_attendance(:'AVA', current_date, 'E', 'x')), 'Another campus can''t correct it');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select t_ok(not t_allowed(correct_attendance(:'AVA', current_date, 'E', '')), 'A correction needs a reason');
select t_ok(t_allowed(correct_attendance(:'CAL', current_date, 'A', 'Left sick at 9:10, nurse log')), 'The office enters a daily absence');
select t_ok((attendance_overview() #>> '{campuses,0,absent}')::int = 1 and (attendance_overview() #>> '{campuses,0,tardy}')::int = 1, 'The campus view counts one absent and one tardy');
reset role;
select t_ok(_daily_code(:'CAL', current_date) = 'A', 'The office''s entry is the official record over the period mark');

-- A parent's note, through the portal; accepted, it excuses the day.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'MOMU')::text, false);
select t_ok(not t_allowed(report_absence(:'CAL', current_date, current_date, 'Sick')), 'A parent can''t send a note for someone else''s child');
select t_ok(t_allowed(report_absence(:'AVA', current_date, current_date, 'Dentist appointment')), 'A verified parent sends a note');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select t_ok(jsonb_array_length(attendance_overview() -> 'notes') = 1, 'The office sees it waiting');
select t_ok(t_allowed(decide_absence_note((attendance_overview() #>> '{notes,0,id}')::uuid, true)), 'and accepts it');
reset role;
select t_ok(_daily_code(:'AVA', current_date) = 'E', 'The day is excused');
select t_ok((select count(*) from notifications where topic = 'student.absence_note') >= 1, 'The office was notified');
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'MOMU')::text, false);
select t_ok((family_attendance(:'AVA') #>> '{days,0,label}') = 'Excused absence', 'The parent sees the day in the portal');
select t_ok(not t_allowed(family_attendance(:'CAL')), 'and nothing for another child');
reset role;
select t_ok((select count(*) from disclosure_log where student = :'AVA' and area = 'attendance') = 1, 'The portal view is in the disclosure log');

-- Watch list: unexcused absences in the window.
insert into attendance (student, day, class, code, source) select :'CAL', d, null, 'A', 'office' from (select day d from school_days where day < current_date and day > current_date - 20 order by day desc limit 2) q;
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok((attendance_overview() #>> '{watch,0,name}') = 'Other, Cal' and jsonb_array_length(attendance_overview() -> 'watch') = 1, 'Three unexcused absences put a student on the watch list; excused ones don''t');
select t_ok((request_student_export('attendance', 'Attendance totals for the campus review', 'Printed') ->> 'status') = 'Ready', 'Attendance totals export with nothing restricted');
reset role;
select t_ok(not has_table_privilege('authenticated', 'attendance', 'select'), 'Browsers read attendance through functions only');
