-- fixture: none
-- Who is falling behind (0684): the reasons and only in words, who may see whom, the log, the day class work was last opened, and what
-- a student and a family see.
\i stacks/learning/tests/classroom_setup.sql
reset role;
select set_config('k12.sis_key', 'synthetic-test-key-0123456789abcdef', false);
create function pg_temp.set_to(p_key text, p_value jsonb) returns void language sql security definer as $$ update settings set value = p_value where key = p_key $$;
create function pg_temp.sees(p_ref text default null) returns jsonb language sql as $$ select shared_screen('learning', 'Falling behind', p_ref) $$;
create function pg_temp.logged() returns bigint language sql security definer as $$ select count(*) from audit_log where action = 'learning.behind.view' $$;
create function pg_temp.kept() returns bigint language sql security definer as $$ select count(*) from class_last_opened $$;
-- The class's average as the gradebook has it, beside the one worked out for the whole list
create function pg_temp.apart(p_class uuid) returns bigint language sql security definer as $$ select count(*) from _behind_rows(array[p_class], true) b where b.average is distinct from _class_average(b.class, b.student, false) $$;
create function pg_temp.sweep() returns int language sql security definer as $$ select _last_opened_sweep() $$;
create function pg_temp.reasons(p_class uuid, p_student uuid) returns text language sql security definer as $$ select array_to_string(reasons, '; ') from _behind_rows(array[p_class], true) where student = p_student $$;
insert into guardians (id, full_name, email) values ('e0000000-0000-0000-0000-000000000009', 'Not Verified', 'n@example.org');
insert into student_guardians (student, guardian, relationship, identity_verified) values (:'AVA', 'e0000000-0000-0000-0000-000000000009', 'parent', false);
-- Both have been in the class for ten weeks
update class_enrollments set starts_on = current_date - 70 where class = :'cls';
update class_staff set starts_on = current_date - 70 where class = :'cls';
set role authenticated;

-- ===== Nobody on the list yet =====
select t_ok(t_allowed(pg_temp.sees()) and pg_temp.sees()::text ~ 'No one on the list' and pg_temp.sees()::text !~ 'Ava', 'With nothing graded and nothing due, no one is on the list');
select t_ok(pg_temp.sees(:'cls')::text ~ 'Sample, Ava' and pg_temp.sees(:'cls')::text ~ 'No reason right now', 'The whole class is there when it is opened');

-- ===== Missing, late, low and falling =====
select save_assignment(:'cls', 'Old one', 'x', 'Daily work', 10, null, current_date - 60, '{}', true) ->> 'id' as o1 \gset
select save_assignment(:'cls', 'Old two', 'x', 'Daily work', 10, null, current_date - 50, '{}', true) ->> 'id' as o2 \gset
select save_assignment(:'cls', 'New one', 'x', 'Daily work', 10, null, current_date - 9, '{}', true) ->> 'id' as n1 \gset
select save_assignment(:'cls', 'New two', 'x', 'Daily work', 10, null, current_date - 5, '{}', true) ->> 'id' as n2 \gset
select save_assignment(:'cls', 'New three', 'x', 'Daily work', 10, null, current_date - 3, '{}', true) ->> 'id' as n3 \gset
select grade_work(x, :'BO', 9) from unnest(array[:'o1', :'o2', :'n1', :'n2', :'n3']::uuid[]) x;
select grade_work(:'o1', :'AVA', 9), grade_work(:'o2', :'AVA', 10);
select t_ok(pg_temp.reasons(:'cls', :'AVA') like '3 pieces of work missing since %' and pg_temp.reasons(:'cls', :'BO') = '', 'Three pieces are missing for Ava, and nothing for Bo');
select who(:'SA');
select t_ok(t_allowed(submit_work(:'n1', 'late words')) and t_allowed(submit_work(:'n2', 'late words')), 'Ava turns in two of them, late');
select who(:'TCH');
select t_ok(pg_temp.reasons(:'cls', :'AVA') like '1 piece of work missing and 2 turned in late since %', 'and the reason says so');
select grade_work(:'n1', :'AVA', 5), grade_work(:'n2', :'AVA', 6);
select t_ok(pg_temp.reasons(:'cls', :'AVA') ~ 'Recent scores average 55, down from 95' and pg_temp.reasons(:'cls', :'AVA') !~ 'Average', 'Her recent scores are lower than before, and her average is still 75');
select t_ok(pg_temp.apart(:'cls') = 0, 'The average is the gradebook''s');
reset role; select pg_temp.set_to('lms_missing_as_zero', 'true'); set role authenticated;
select set_drop_lowest((select (k ->> 'id')::uuid from jsonb_array_elements(class_gradebook(:'cls') -> 'categories') k where k ->> 'name' = 'Daily work'), 1);
select t_ok(pg_temp.apart(:'cls') = 0 and pg_temp.reasons(:'cls', :'AVA') !~ 'Average \d', 'also when missing work counts as zero and the lowest score is left out');
select set_drop_lowest((select (k ->> 'id')::uuid from jsonb_array_elements(class_gradebook(:'cls') -> 'categories') k where k ->> 'name' = 'Daily work'), 0);
select t_ok(pg_temp.apart(:'cls') = 0 and pg_temp.reasons(:'cls', :'AVA') ~ 'Average 60, below 70', 'and when nothing is left out, which brings it below the district''s line');
reset role; select pg_temp.set_to('lms_missing_as_zero', 'false'); set role authenticated;
select t_ok(t_allowed(grade_work(:'n3', :'AVA', null, null, '{}', true)) and pg_temp.reasons(:'cls', :'AVA') ~ '^2 pieces of work turned in late', 'Excused work is not a reason');
reset role; select pg_temp.set_to('lms_behind_missing', '3'), pg_temp.set_to('lms_behind_drop', '0'); set role authenticated;
select t_ok(pg_temp.reasons(:'cls', :'AVA') = '' and pg_temp.sees()::text ~ '3 or more pieces' and pg_temp.sees()::text !~ 'points lower', 'The district''s own numbers decide, and the screen says what they are');
reset role; select pg_temp.set_to('lms_behind_missing', '2'), pg_temp.set_to('lms_behind_drop', '10');
-- Someone who joined last week owes nothing from before
update class_enrollments set starts_on = current_date - 1 where class = :'cls' and student = :'AVA';
select t_ok(pg_temp.reasons(:'cls', :'AVA') !~ 'late|missing', 'Work due before a student joined the class is not held against them');
update class_enrollments set starts_on = current_date - 70 where class = :'cls' and student = :'AVA';

-- ===== Days absent =====
insert into attendance_codes (code, label, kind, excused) values ('A', 'Absent', 'absent', false), ('T', 'Tardy', 'tardy', false) on conflict do nothing;
-- Three days of this month up to today, or as many as there are
insert into attendance_rolls (class, day, taken_by) values (:'cls', current_date, :'TCH') on conflict do nothing;
insert into attendance (student, day, class, code) select :'AVA', d::date, :'cls', 'A' from generate_series(date_trunc('month', _access_today()), _access_today(), '1 day') d limit 3;
insert into attendance (student, day, class, code) select :'BO', d::date, :'cls', 'T' from generate_series(date_trunc('month', _access_today()), _access_today(), '1 day') d limit 3;
insert into attendance (student, day, class, code) values (:'BO', (date_trunc('month', _access_today()) - interval '2 days')::date, :'cls', 'A');
select count(*) as away from attendance where student = :'AVA' and class = :'cls' \gset
select pg_temp.set_to('lms_behind_absent', to_jsonb(:away));
set role authenticated;
select t_ok(pg_temp.reasons(:'cls', :'AVA') ~ (:away || ' days? absent this month') and pg_temp.reasons(:'cls', :'BO') = '', 'Days absent this month are a reason; being late to class, and last month, are not');

-- ===== When anyone last reached the family =====
select t_ok(pg_temp.sees(:'cls' || ':' || :'AVA')::text ~ 'Nothing on record', 'No one has reached Ava''s family yet');
select t_ok((select a -> 'fields' -> 0 -> 'options' from jsonb_array_elements(pg_temp.sees(:'cls' || ':' || :'AVA') -> 'actions') a where a ->> 'id' = 'write') = jsonb_build_array(jsonb_build_object('value', :'AVA' || ':' || :'GA', 'label', 'Parent A')),
  'Her teacher can write to the parent the school has checked, and to no one else');
select t_ok(t_allowed(write_to_a_family(:'AVA' || ':' || :'GA', 'Can we talk about how math is going?', 'm1')), 'and does');
select t_ok(pg_temp.sees(:'cls' || ':' || :'AVA')::text ~ 'By a message' and pg_temp.sees(:'cls')::text ~ ', a message', 'Then the day and the way are on the screen');
select t_ok(pg_temp.sees(:'cls' || ':' || :'AVA')::text !~ 'how math is going', 'and never the words');

-- ===== No score, no color, no rank, no prediction =====
select pg_temp.sees()::text || pg_temp.sees(:'cls')::text || pg_temp.sees(:'cls' || ':' || :'AVA')::text as every \gset
select t_ok(:'every' !~ '"tone"' and :'every' !~* 'risk|rank|likely|at-risk|predict[^i]' and :'every' ~ 'not a prediction', 'Nothing is colored, ranked, scored or predicted');
select t_ok(pg_temp.sees(:'cls') -> 'sections' -> 0 -> 'rows' -> 0 ->> 'title' = 'Sample, Ava' and pg_temp.sees(:'cls') -> 'sections' -> 1 -> 'rows' -> 0 ->> 'title' = 'Sample, Bo', 'The one with reasons comes first');
select t_ok(pg_temp.sees(:'cls' || ':' || :'AVA')::text ~ ('"screen": "Grade work"') and pg_temp.sees(:'cls' || ':' || :'AVA')::text ~ (:'n1' || '/' || :'AVA'), 'A late piece opens on the grading desk');

-- ===== Who may see it =====
select who(:'TCH2');
select t_ok(pg_temp.sees(:'cls')::text !~ 'Ava' and pg_temp.sees(:'cls' || ':' || :'AVA')::text !~ 'Ava' and pg_temp.sees()::text !~ 'Ava', 'Another teacher sees nothing of this class, whatever is asked for');
select pg_temp.logged() as before \gset
select who(:'PRIN');
select t_ok(pg_temp.sees()::text !~ 'Ava' and pg_temp.sees()::text ~ '1 of 2', 'The principal sees counts first, with no names');
select t_ok(pg_temp.sees(:'cls')::text ~ 'Sample, Ava' and pg_temp.sees(:'cls')::text ~ 'It is logged', 'then the names, once a class is opened');
select t_ok(pg_temp.sees(:'cls' || ':' || :'AVA')::text !~ 'write_to_a_family|Grade work', 'and can''t write as the teacher or grade');
select t_ok(pg_temp.logged() >= :before + 4, 'Every one of those looks is logged');
select who(:'OTHER');
select t_ok(pg_temp.sees(:'cls')::text !~ 'Ava' and pg_temp.sees('c0000000-0000-0000-0000-000000000001')::text !~ '1 of 2|Ava', 'A principal of another campus sees neither the names nor the counts');
select who(:'SUPT');
select t_ok(pg_temp.sees()::text !~ '1 of 2' and pg_temp.sees()::text ~ 'notice first', 'The superintendent opens the student records notice first');
select t_ok(t_allowed(acknowledge_record_notice('student')) and pg_temp.sees('c0000000-0000-0000-0000-000000000001')::text ~ '1 of 2', 'and then sees the counts');
reset role;
insert into auth.users (id) values ('00000000-0000-0000-0000-000000000031');
insert into people (id, auth_user_id, full_name, title, level, email) values ('00000000-0000-0000-0000-000000000031', '00000000-0000-0000-0000-000000000031', 'Cory Counselor', 'Counselor', 2, 'cory@d.example');
insert into role_assignments (person_id, department_id, role, supervisor) values ('00000000-0000-0000-0000-000000000031', 'campus_rbe', 'Counselor', :'PRIN');
set role authenticated;
select who('00000000-0000-0000-0000-000000000031');
select t_ok(pg_temp.sees(:'cls')::text ~ 'Sample, Ava' and (pg_temp.sees(:'cls')::text || pg_temp.sees(:'cls' || ':' || :'AVA')::text) !~* 'absent', 'A counselor sees their campus as they already may, and nothing about attendance');
select t_ok(not exists (select 1 from information_schema.role_table_grants where table_name = 'class_last_opened' and grantee in ('anon', 'authenticated')), 'No one reads the table itself');
select who(:'SA'); select t_ok(not t_allowed(pg_temp.sees(:'cls')), 'A student can''t open it');
select who(:'GA'); select t_ok(not t_allowed(pg_temp.sees(:'cls')), 'nor a parent');

-- ===== What a student and a family see =====
select t_ok(family_screen(:'AVA', 'Grades') ->> 'intro' !~ 'missing', 'Nothing is missing for Ava now, so nothing is said');
select who(:'TCH');
select save_assignment(:'cls', 'New four', 'x', 'Daily work', 10, null, current_date - 2, '{}', true), save_assignment(:'cls', 'New five', 'x', 'Daily work', 10, null, current_date - 2, '{}', true);
select who(:'GA');
select t_ok(family_screen(:'AVA', 'Grades') ->> 'intro' ~ '2 pieces of work are missing\.' and family_screen(:'AVA', 'Class', :'cls') ->> 'intro' ~ '2 pieces of work are missing\.', 'A family reads it as a plain line');
select t_ok((family_screen(:'AVA', 'Grades')::text || family_screen(:'AVA', 'Class', :'cls')::text || family_grades(:'AVA')::text) !~* 'falling behind|reason|risk|down from', 'and nothing about a list');
select who(:'SA');
select t_ok(student_screen('Classes') ->> 'intro' ~ '2 pieces of work are missing\.' and student_screen('Class', :'cls')::text !~* 'falling behind', 'So does the student');

-- ===== The day class work was last opened: off until a district says so =====
select t_ok(t_allowed(class_page(:'cls')) and t_allowed(my_work_detail(:'n1')), 'Ava opens her class and her work');
select t_ok(pg_temp.kept() = 0 and class_page(:'cls') ->> 'opened_said' is null, 'Nothing is kept, and nothing is said, while it is off');
select who(:'TCH'); select t_ok(pg_temp.sees(:'cls')::text !~ 'Last opened', 'and the teacher has no such column');
reset role; select pg_temp.set_to('lms_last_opened', 'true'); update settings set set_at = now() - interval '40 days' where key = 'lms_last_opened'; set role authenticated;
select t_ok(t_allowed(class_page(:'cls')), 'A teacher opening the page'); select t_ok(pg_temp.kept() = 0, 'is not a student opening it');
select who(:'GA'); select family_class_page(:'AVA', :'cls'), family_work_detail(:'AVA', :'n1'); select t_ok(pg_temp.kept() = 0, 'nor is a parent');
select who(:'SA'); select class_page(:'cls'); select my_work_detail(:'n1'); select class_page(:'cls');
select t_ok(pg_temp.kept() = 1, 'A student opening it three ways is one day');
reset role;
select t_ok((select last_day = _access_today() from class_last_opened) and (select count(*) from information_schema.columns where table_name = 'class_last_opened') = 5, 'which is all that is kept: the district, the class, the student and the day');
set role authenticated;
select t_ok(class_page(:'cls') ->> 'opened_said' ~ 'keeps the last day' and student_screen('Class', :'cls') ->> 'note' ~ 'never keeps what was opened' and student_home() ->> 'opened_said' ~ 'each class', 'The student is told, with the day');
select who(:'GA');
select t_ok(family_class_page(:'AVA', :'cls') ->> 'opened_said' ~ 'keeps the last day' and family_screen(:'AVA', 'Grades') ->> 'note' ~ 'deleted when the term ends' and family_grades(:'AVA') ->> 'opened_said' is not null, 'and so is the family');
select who(:'TCH');
select t_ok(pg_temp.reasons(:'cls', :'BO') ~ 'Has not opened class work here since', 'Bo has not opened it since it was turned on, in a class that does');
reset role; update class_last_opened set last_day = _access_today() - 60; set role authenticated;
select t_ok(pg_temp.reasons(:'cls', :'AVA') !~ 'opened' and pg_temp.reasons(:'cls', :'BO') !~ 'opened', 'When nobody opens a class here, it says nothing about one student');
-- The term ends, or the district turns it off
select t_ok(pg_temp.sweep() = 0 and pg_temp.kept() = 1, 'The day stays while the term runs');
reset role; update academic_sessions set ends_on = _access_today() - 1 where name = '2026-27'; set role authenticated;
select t_ok(pg_temp.sweep() = 1, 'and is deleted'); select t_ok(pg_temp.kept() = 0, 'once the term is over');
reset role; update academic_sessions set ends_on = _access_today() + 100 where name = '2026-27'; insert into class_last_opened (class, student, last_day) values (:'cls', :'AVA', _access_today()); select pg_temp.set_to('lms_last_opened', 'false');
select learning_sweep(); select t_ok(pg_temp.kept() = 0, 'The school-morning sweep does the same after it is turned off');

-- The job itself, which nobody signed in runs and which picks no district first
reset role; insert into class_last_opened (class, student, last_day) values (:'cls', :'AVA', _access_today());
select set_config('k12.org', '', false), who(null); select learning_sweep_all() is not null as x \gset
select set_config('k12.org', :'ORG', false); select t_ok((select count(*) from class_last_opened) = 0, 'and the job that goes through every district reaches this one');
