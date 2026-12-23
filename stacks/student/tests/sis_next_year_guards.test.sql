-- fixture: none
-- Moving to the next year when things happen around it (0404): a student already registered for the new year, one who
-- leaves after the plan is made, who may approve, the deputy's view, and ways round the plan.
\i stacks/student/tests/sis_fixture.sql
\set NEXT 'f2000000-0000-0000-0000-000000000009'
\set AD   '00000000-0000-0000-0000-000000000039'
insert into auth.users (id) values (:'AD');
insert into people (id, auth_user_id, full_name, title, level) values (:'AD', :'AD', 'Avery Deputy', 'Assistant Director', 3);
insert into role_assignments (person_id, department_id, role, supervisor) values (:'AD', 'student_services', 'Assistant Director', :'STUD');
insert into school_years (id, name, starts_on, ends_on) values (:'NEXT', 'Next year', current_date + 260, current_date + 540);
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values
  ('f0000000-0000-0000-0000-000000000011', 'S-3001', 'Dee', 'Senior', '2009-01-01', '12', :'OAK'), ('f0000000-0000-0000-0000-000000000012', 'S-3002', 'Kit', 'Kinder', '2021-05-01', 'K', :'RBE'),
  ('f0000000-0000-0000-0000-000000000013', 'S-3003', 'Eli', 'Fifth', '2015-01-01', '5', :'RBE');
insert into enrollments (student, year, campus, grade, entered_on) select id, :'YEAR', campus, grade, current_date - 100 from students where local_id in ('S-3001', 'S-3003');
insert into enrollments (student, year, campus, grade, entered_on) values ('f0000000-0000-0000-0000-000000000012', :'NEXT', :'RBE', 'K', current_date + 260);
create function go(p uuid) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', p)::text, false) $$;
create function mv(p_name text) returns text language sql security definer as $$ select action || ' ' || coalesce(to_grade, '-') || ' ' || coalesce((select key from records where id = to_campus), '-') from year_moves m join students s on s.id = m.student where s.first_name = p_name $$;
grant execute on function go(uuid), mv(text) to authenticated;
set role authenticated;

-- ===== Who approves =====
select go(:'STUD');
select t_ok((plan_next_year(:'NEXT') ->> 'students')::int = 5 and mv('Kit') is null, 'A kindergartner registered for the new year isn''t moved up a grade before the first day');
select go(:'AD');
select t_ok(jsonb_array_length(next_year_overview() -> 'totals') = 2 and jsonb_array_length(next_year_overview(null, null, 'all') -> 'students') = 5, 'The deputy who approves the plan sees every campus in it');
select t_ok(t_allowed(set_campus_feeder(:'NEXT', :'RBE', '9', :'OAK')) and approve_next_year(:'NEXT') ->> 'reason' like 'You made or changed this plan%', 'Changing the plan and approving it takes two people');
select t_ok((next_year_overview() -> 'plan' ->> 'mine')::boolean, 'and the screen says so');
select go(:'STUD');
select t_ok(not t_allowed(approve_next_year(:'NEXT')), 'Nor does the one who made it approve it');
select t_ok(t_allowed(set_next_year(:'NEXT', 'f0000000-0000-0000-0000-000000000013', 'next')) and mv('Eli') = 'next 6 -' and next_year_overview() -> 'plan' -> 'problems' -> 0 ->> 'what' like '%no campus%', 'A grade the campus doesn''t teach waits for a campus, by hand too');
select set_next_year(:'NEXT', 'f0000000-0000-0000-0000-000000000013', 'next', :'OAK');
select plan_next_year(:'NEXT');
select go(:'AD'); select t_ok(t_allowed(approve_next_year(:'NEXT')), 'After a refresh, the deputy approves what the director made');

-- ===== Someone leaves between approval and the start =====
select go(:'STUD');
select t_ok(t_allowed(withdraw_student(:'CAL', current_date, null, 'Moved')) and t_allowed(withdraw_student('f0000000-0000-0000-0000-000000000011', current_date, null, 'Moved')), 'Two students leave after the plan is approved');
select t_ok(not t_allowed(set_school_year_status(:'YEAR', 'Closed')) and not t_allowed(set_school_year_status(:'NEXT', 'Current')), 'Closing this year first is no way round the plan');
reset role;
update school_years set ends_on = current_date - 1 where id = :'YEAR'; update school_years set starts_on = current_date + 30 where id = :'NEXT';
set role authenticated;
select t_ok((start_next_year(:'NEXT') -> 'counts' ->> 'students')::int = 3, 'The year still starts, without them');
reset role;
select t_ok((select string_agg(status, ' ' order by status) from students where local_id in ('S-1002', 'S-3001')) = 'withdrawn withdrawn' and not exists (select 1 from enrollments e join students s on s.id = e.student where s.status = 'withdrawn' and e.exited_on is null), 'They stay withdrawn');
select t_ok((select s.grade || ' ' || count(e.id) from students s join enrollments e on e.student = s.id where s.first_name = 'Kit' group by s.grade) = 'K 1', 'and the kindergartner is still in kindergarten');
set role authenticated;
select t_ok(t_allowed(undo_next_year(:'NEXT')), 'It can be undone, though someone was registered for the new year before it started');
reset role;
select t_ok((select string_agg(status, ' ' order by status) from students where local_id in ('S-1002', 'S-3001')) = 'withdrawn withdrawn' and (select count(*) from enrollments where year = :'NEXT') = 1, 'An undo brings back nobody who had left, and keeps the registration');
select t_ok(exists (select 1 from audit_log where action = 'sis.year.feeder'), 'Where a grade goes is in the log');
