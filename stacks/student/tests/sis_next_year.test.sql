-- fixture: none
-- Moving every student to the next year (0404): the plan, campuses' corrections, a second person's approval, a rehearsal that
-- changes nothing, the start, and undo.
\i stacks/student/tests/sis_fixture.sql
\set NEXT 'f2000000-0000-0000-0000-000000000009'
\set AD   '00000000-0000-0000-0000-000000000039'
insert into auth.users (id) values (:'AD');
insert into people (id, auth_user_id, full_name, title, level) values (:'AD', :'AD', 'Avery Deputy', 'Assistant Director', 3);
insert into role_assignments (person_id, department_id, role, supervisor) values (:'AD', 'student_services', 'Assistant Director', :'STUD');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values
  ('f0000000-0000-0000-0000-000000000011', 'S-3001', 'Dee', 'Senior', '2009-01-01', '12', :'OAK'), ('f0000000-0000-0000-0000-000000000012', 'S-3002', 'Eli', 'Fifth', '2015-01-01', '5', :'RBE');
insert into enrollments (student, year, campus, grade, entered_on) select id, :'YEAR', campus, grade, current_date - 100 from students where local_id like 'S-300%';
insert into school_years (id, name, starts_on, ends_on) values (:'NEXT', 'Next year', current_date + 260, current_date + 540);
create function go(p uuid) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', p)::text, false) $$;
create function mv(p_name text) returns text language sql security definer as $$ select action || ' ' || coalesce(to_grade, '-') || ' ' || coalesce((select key from records where id = to_campus), '-') from year_moves m join students s on s.id = m.student where s.first_name = p_name $$;
create function t_error(p text) returns text language plpgsql as $$ begin execute p; return null; exception when others then return sqlerrm; end $$;
grant execute on function go(uuid), mv(text), t_error(text) to authenticated;
select t_ok(_next_grade('4') = '5' and _next_grade('9') = '10' and _next_grade('K') = '1' and _next_grade('PK') = 'K' and _next_grade('12') is null and _next_grade('U1') is null, 'The next grade, and none after the last');
begin; update students set grade = '04' where id = :'AVA'; select t_ok(_next_grade('09') = '10' and _next_grade('04') = '05' and _next_grade('KG') = '01', 'written the way the district writes its grades'); rollback;

set role authenticated;
-- ===== The plan =====
select go(:'PRIN');
select t_ok(not t_allowed(plan_next_year(:'NEXT')), 'A principal can''t start the district''s plan');
select go(:'STUD');
select t_ok(not t_allowed(plan_next_year(:'YEAR')) and not t_allowed(set_school_year_status(:'NEXT', 'Current')), 'Nor can the current year be planned into, or the new year made current with students still in the old one');
select t_ok((plan_next_year(:'NEXT') ->> 'students')::int = 5, 'Student Services makes the plan: every enrolled student is in it');
select t_ok(mv('Ava') = 'next 5 RBE' and mv('Dee') = 'finished - -' and mv('Eli') = 'next 6 -', 'A grade the campus teaches stays there, the last grade finishes, and a grade it doesn''t teach waits for a choice');
select next_year_overview() as o \gset
select t_ok(:'o'::jsonb -> 'plan' -> 'problems' -> 0 ->> 'count' = '1' and :'o'::jsonb -> 'paths' -> 0 ->> 'grade' = '6' and :'o'::jsonb -> 'paths' -> 0 ->> 'to' is null, 'The screen puts the open question first');
select t_ok((set_campus_feeder(:'NEXT', :'RBE', '6', :'OAK') ->> 'students')::int = 1 and mv('Eli') = 'next 6 OAK', 'Sixth grade from Riverbend goes to Oak');

-- ===== A campus corrects its own students =====
select go(:'SEC');
select t_ok(not t_allowed(set_next_year(:'NEXT', :'AVA', 'same_grade')), 'Keeping a student in a grade needs a reason');
select t_ok(t_allowed(set_next_year(:'NEXT', :'AVA', 'same_grade', null, 'Decided with the parent on May 4')) and mv('Ava') = 'same_grade 4 RBE', 'With one, the campus sets it');
select t_ok(t_allowed(set_next_year(:'NEXT', :'CAL', 'leaving', null, 'Moving to another district')), 'and marks a student who is leaving');
select t_ok(not t_allowed(set_next_year(:'NEXT', :'BEN', 'leaving', null, 'No')), 'but not another campus''s student');
select next_year_overview(null, null, 'all') as o \gset
select t_ok(jsonb_array_length(:'o'::jsonb -> 'students') = 3 and :'o'::text not like '%Decided with the parent%' and not (:'o'::jsonb ->> 'can_plan')::boolean, 'It sees its own students, and a reason only by asking for it');
select go(:'TCH');
select t_ok(next_year_overview() is null, 'A teacher doesn''t open the plan');

-- ===== Approval by someone else =====
select go(:'STUD');
select t_ok(not t_allowed(start_next_year(:'NEXT')) and not t_allowed(approve_next_year(:'NEXT')), 'Whoever made the plan can''t approve it, and nothing starts without approval');
select go(:'AD');
select t_ok(t_allowed(approve_next_year(:'NEXT')), 'Someone else approves it');
select go(:'SEC'); select set_next_year(:'NEXT', :'CAL', 'auto');
select t_ok(mv('Cal') = 'next 5 RBE' and next_year_overview() -> 'plan' ->> 'status' = 'Draft', 'A change after that puts the plan back to a draft');
select set_next_year(:'NEXT', :'CAL', 'leaving', null, 'Moving to another district');
select go(:'STUD');
select t_ok(not t_allowed(enroll_in_school(:'BEN', :'OAK', '7')) and t_allowed(transfer_student(:'BEN', :'RBE', current_date)), 'Then a student moves between campuses');
select go(:'AD');
select t_ok(approve_next_year(:'NEXT') ->> 'reason' like '1 enrolled students%Refresh%', 'and the plan can''t be approved until it is refreshed');
select go(:'STUD'); select plan_next_year(:'NEXT');
select t_ok(mv('Ava') = 'same_grade 4 RBE' and mv('Ben') = 'next 8 -', 'Refreshing keeps what was set by hand, and asks where an eighth grader at Riverbend goes');
select t_ok(t_allowed(set_next_year(:'NEXT', :'BEN', 'next', :'OAK')) and mv('Ben') = 'next 8 OAK', 'One student can be sent to a campus of their own');

-- ===== Rehearsal =====
select rehearse_next_year(:'NEXT') as r \gset
select t_ok(:'r'::jsonb -> 'counts' @> '{"students": 5, "next": 2, "same_grade": 1, "finished": 1, "leaving": 1, "check": {"rows": 3, "enrolled": 3}}', 'A rehearsal moves everyone and counts them');
select go(:'AD'); select approve_next_year(:'NEXT');
reset role;
select t_ok((select count(*) from enrollments where year = :'NEXT') = 0 and (select grade from students where id = :'BEN') = '7' and (select status from school_years where id = :'YEAR') = 'Current', 'and leaves nothing behind');
set role authenticated;
select t_ok(start_next_year(:'NEXT') ->> 'reason' like 'This year runs through%', 'The year can''t start before this one ends');

-- ===== The start =====
reset role;
update school_years set ends_on = current_date - 1 where id = :'YEAR'; update school_years set starts_on = current_date + 30 where id = :'NEXT';
insert into courses (id, code, title) values ('f4000000-0000-0000-0000-0000000000aa', 'NY1', 'Test course');
insert into academic_sessions (id, name, kind, starts_on, ends_on) values ('f4100000-0000-0000-0000-0000000000aa', 'Old', 'school_year', current_date - 200, current_date + 1);
insert into classes (id, course, campus, session, section, name) values ('f4200000-0000-0000-0000-0000000000aa', 'f4000000-0000-0000-0000-0000000000aa', :'RBE', 'f4100000-0000-0000-0000-0000000000aa', '77', 'Old class');
insert into class_enrollments (class, student, starts_on) values ('f4200000-0000-0000-0000-0000000000aa', :'AVA', current_date - 100);
set role authenticated;
select t_ok((start_next_year(:'NEXT') -> 'counts' ->> 'students')::int = 5, 'After the last day it starts');
reset role;
select t_ok((select grade || ' ' || status from students where id = :'BEN') = '8 enrolled' and (select status || ' ' || withdrawn_on from students where id = :'CAL') = 'withdrawn ' || (current_date - 1)
  and (select status from students where local_id = 'S-3001') = 'graduated' and (select campus from students where local_id = 'S-3002') = :'OAK', 'Every student is where the plan said');
select t_ok((select count(*) from enrollments where exited_on is null and year = :'NEXT' and entered_on = current_date + 30) = 3 and (select count(*) from enrollments where year = :'YEAR' and exited_on is null) = 0, 'with this year closed and a row in the next');
select t_ok((select string_agg(status, ' ' order by name desc) from school_years) = 'Closed Current', 'and the new year is current');
select t_ok((select status from classes where section = '77') = 'archived' and (select ends_on from class_enrollments where class = 'f4200000-0000-0000-0000-0000000000aa') = current_date + 1, 'Last year''s classes leave the teachers'' lists');
select t_ok((select count(*) from events where name = 'student.enrollment.ended' and payload ->> 'on' = (current_date - 1)::text) = 2 and (select count(*) from events where name = 'student.enrollment.started' and payload ->> 'on' = (current_date + 30)::text) = 2, 'Buses hear only about those who left or changed campus');
set role authenticated;

-- ===== Undo =====
select go(:'PRIN'); select t_ok(not t_allowed(undo_next_year(:'NEXT')), 'A principal can''t undo it');
select go(:'STUD');
select t_ok(t_allowed(undo_next_year(:'NEXT')), 'Student Services can, while nothing has happened in it');
reset role;
select t_ok((select grade || ' ' || status from students where id = :'CAL') = '4 enrolled' and (select count(*) from enrollments where exited_on is null and year = :'YEAR') = 5 and (select count(*) from enrollments where year = :'NEXT') = 0
  and (select status from classes where section = '77') = 'active' and (select status from school_years where id = :'YEAR') = 'Current', 'and everyone is back, classes too');
set role authenticated;
select go(:'AD'); select t_ok(t_allowed(approve_next_year(:'NEXT')) and t_allowed(start_next_year(:'NEXT')), 'It can start again');
select go(:'STUD'); select enroll_in_school(:'CAL', :'RBE', '5', current_date + 30);
select t_ok(undo_next_year(:'NEXT') ->> 'reason' like 'Students have been enrolled%', 'but not be undone once the new year is in use');
select t_ok(t_error('select * from year_moves') is not null, 'Nobody reads the plan from the table');
