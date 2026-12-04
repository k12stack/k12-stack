-- fixture: none
-- SIS phase 4 (0156): grading periods, grades posted from the classroom by event, report cards, final grades, the transcript.
\i stacks/student/tests/sis_fixture.sql
\set P1 'f5000000-0000-0000-0000-000000000001'
\set P2 'f5000000-0000-0000-0000-000000000002'
insert into grading_periods (id, year, seq, name, starts_on, ends_on, status) values (:'P1', :'YEAR', 1, 'First nine weeks', current_date - 100, current_date - 40, 'Upcoming'),
  (:'P2', :'YEAR', 2, 'Second nine weeks', current_date - 39, current_date + 20, 'Upcoming');
insert into attendance_codes (code, label, kind) values ('A', 'Absent', 'absent');
insert into attendance (student, day, class, code, source) values (:'AVA', current_date - 60, null, 'A', 'office');

set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(not t_allowed(post_class_grades(:'CLS', :'P1')), 'A teacher can''t post to a period that isn''t open');
select t_ok(not t_allowed(set_grading_period_status(:'P1', 'Open')), 'or open one');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok(t_allowed(set_grading_period_status(:'P1', 'Open')), 'The counselor opens the period for posting');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH2')::text, false);
select t_ok(not t_allowed(post_class_grades(:'CLS', :'P1')), 'A teacher can''t post another teacher''s class');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok((post_class_grades(:'CLS', :'P1', jsonb_build_object(:'AVA', 'A pleasure to teach')) ->> 'posted')::int = 2, 'The teacher posts the class');
select t_ok(jsonb_array_length(grades_overview() -> 'my_classes') = 1 and jsonb_array_length(grades_overview() -> 'failing') = 0, 'The teacher''s screen lists their classes and no campus data');
reset role;
select t_ok((select count(*) from posted_grades where period = :'P1') = 2 and (select comment from posted_grades where student = :'AVA') = 'A pleasure to teach',
  'Student Records recorded the posted grades from the event');
-- the gradebook's own averages (the classroom's arithmetic is tested there); here the event carries them
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select _publish('learning.grades.posted', jsonb_build_object('class', :'CLS', 'class_name', 'Math 4 - P2', 'course', :'CRS', 'period', :'P1', 'teacher', 'Tia Teacher', 'posted_by', :'TCH',
  'grades', jsonb_build_array(jsonb_build_object('student', :'AVA', 'grade', 91.4), jsonb_build_object('student', :'CAL', 'grade', 64))), null);
select t_ok((select grade from posted_grades where student = :'AVA' and period = :'P1') = 91 and (select comment from posted_grades where student = :'AVA') = 'A pleasure to teach',
  'Posting again updates the grade and keeps the comment');

-- A grade change: reasoned, by someone else, in the trail.
select id as calgrade from posted_grades where student = :'CAL' and period = :'P1' \gset
set role authenticated;
select t_ok(not t_allowed(change_posted_grade(:'calgrade', 70, 'Regraded test')), 'A teacher can''t change a posted grade');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok((grades_overview() #>> '{failing,0,student}') = 'Other, Cal', 'The counselor sees who is below passing');
select t_ok(not t_allowed(change_posted_grade((grades_overview() #>> '{failing,0,id}')::uuid, 70, '')), 'A grade change needs a reason');
select t_ok(t_allowed(change_posted_grade((grades_overview() #>> '{failing,0,id}')::uuid, 70, 'Teacher regraded the unit test; form on file')), 'With one it goes through');
select t_ok((grades_overview() #>> '{changes,0,old}')::numeric = 64 and (grades_overview() #>> '{changes,0,new}')::numeric = 70, 'and the trail shows old and new');

-- Report cards: families see them only once the period is closed.
select set_config('request.jwt.claims', jsonb_build_object('sub', :'MOMU')::text, false);
select t_ok(jsonb_array_length(family_report_cards(:'AVA') -> 'cards') = 0, 'An open period is not yet a report card');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok(t_allowed(set_grading_period_status(:'P1', 'Closed')), 'The period is closed');
select t_ok((report_card(:'AVA', :'P1') #>> '{grades,0,grade}')::numeric = 91 and (report_card(:'AVA', :'P1') ->> 'absences')::int = 1, 'The report card carries grades and the period''s absences');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'MOMU')::text, false);
select t_ok((family_report_cards(:'AVA') #>> '{cards,0,grades,0,grade}')::numeric = 91, 'The parent sees it in the portal');
select t_ok(not t_allowed(family_report_cards(:'CAL')), 'and nothing for another child');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(not t_allowed(post_class_grades(:'CLS', :'P1')), 'A closed period takes no more posting');

-- Final grades and credit, transfer credit, the transcript.
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok(not t_allowed(finalize_year_grades(:'YEAR', :'RBE')), 'The year can''t be finalized with a period still open');
reset role;
insert into posted_grades (student, period, course, course_title, grade) values (:'AVA', :'P2', :'CRS', 'Math 4', 95), (:'CAL', :'P2', :'CRS', 'Math 4', 60);
update grading_periods set status = 'Closed';
set role authenticated;
select t_ok((finalize_year_grades(:'YEAR', :'RBE') ->> 'entries')::int = 2, 'Finalizing writes one final grade per student and course');
select t_ok((finalize_year_grades(:'YEAR', :'RBE') ->> 'entries')::int = 2, 'Finalizing again updates, never duplicates');
select t_ok((student_transcript(:'AVA') #>> '{gpa,average}')::numeric = 93 and (student_transcript(:'AVA') #>> '{gpa,credits_earned}')::numeric = 1, 'Ava: 93 and one credit');
select t_ok((student_transcript(:'CAL') #>> '{gpa,credits_earned}')::numeric = 0, 'Cal averaged 65: no credit');
select t_ok(t_allowed(add_transfer_credit(:'AVA', 'Last year', 'Elsewhere ISD', 'Science 3', 'Science', 88, 1)), 'Transfer credit is entered');
select t_ok((student_transcript(:'AVA') #>> '{gpa,average}')::numeric = 90.5 and jsonb_array_length(student_transcript(:'AVA') -> 'years') = 2, 'and counts in the record');
select t_ok(student_transcript(:'AVA') -> 'rank' = 'null', 'Rank is not calculated until the district turns it on');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'STUD')::text, false);
select t_ok(t_allowed(save_graduation_requirement('District plan', 'Math', 4)) and t_allowed(save_graduation_requirement('District plan', 'Science', 4)), 'Student Services enters a graduation plan');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok(t_allowed(set_student_grad_plan(:'AVA', 'District plan')), 'The counselor puts a student on it');
select t_ok((select (x ->> 'earned')::numeric from jsonb_array_elements(student_transcript(:'AVA') #> '{plan,subjects}') x where x ->> 'subject' = 'Math') = 1, 'Progress counts earned credit by subject');
select t_ok(not t_allowed(issue_transcript(:'AVA', '', '')), 'An official copy needs a purpose and a destination');
select t_ok(t_allowed(issue_transcript(:'AVA', 'College application', 'State University admissions')), 'With them it is issued');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRN2')::text, false);
select t_ok(student_transcript(:'AVA') is null and not t_allowed(issue_transcript(:'AVA', 'Curious about it', 'Me')), 'Another campus can''t read or issue it');
reset role;
select t_ok((select count(*) from sensitive_access_log where student = :'AVA' and field = 'transcript') = 1, 'Issuing a transcript is in the student''s access log');
update settings set value = 'true' where key = 'sis_rank_enabled';
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok((_transcript(:'AVA') #>> '{rank,rank}')::int = 1, 'Turned on, rank is calculated within the campus and grade');
