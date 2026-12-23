-- fixture: none
-- One student's schedule (0408): classes that fit together, placed all at once and on the teachers' rosters the same day.
\i stacks/student/tests/sis_fixture.sql
\set A 'f4000000-0000-0000-0000-0000000000a1'
\set B 'f4000000-0000-0000-0000-0000000000a2'
\set C 'f4000000-0000-0000-0000-0000000000a3'
\set D 'f4000000-0000-0000-0000-0000000000a4'
\set E 'f4000000-0000-0000-0000-0000000000a5'
insert into courses (id, code, title, subject, credit) values (:'A', 'WA', 'Algebra', 'Math', 1), (:'B', 'WB', 'Biology', 'Science', 1), (:'C', 'WC', 'Choir', 'Art', 1), (:'D', 'WD', 'Dance', 'Art', 1), (:'E', 'WE', 'Extra', 'Art', 1);
insert into schedule_sections (id, year, campus, course, section, period, teacher, seats, status) values
  ('f5000000-0000-0000-0000-000000000001', :'YEAR', :'RBE', :'A', '01', '1', :'TCH', 10, 'Published'), ('f5000000-0000-0000-0000-000000000002', :'YEAR', :'RBE', :'A', '02', '2', :'TCH', 2, 'Published'),
  ('f5000000-0000-0000-0000-000000000003', :'YEAR', :'RBE', :'B', '01', '1', :'TCH2', 10, 'Published'), ('f5000000-0000-0000-0000-000000000004', :'YEAR', :'RBE', :'C', '01', '3', null, 10, 'Draft'),
  ('f5000000-0000-0000-0000-000000000005', :'YEAR', :'RBE', :'D', '01', '3', :'TCH2', 1, 'Published'), ('f5000000-0000-0000-0000-000000000006', :'YEAR', :'OAK', :'E', '01', '4', :'TCH2', 5, 'Published');
create function go(p uuid) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', p)::text, false) $$;
create function periods(p jsonb) returns text language sql as $$ select string_agg((x ->> 'course') || ' ' || (x ->> 'period'), ', ' order by x ->> 'period') from jsonb_array_elements(p -> 'classes') x $$;
grant execute on function go(uuid), periods(jsonb) to authenticated;
set role authenticated;
select go(:'TCH');
select t_ok(not t_allowed(suggest_schedule(:'AVA', :'YEAR', array[:'A']::uuid[])) and not t_allowed(place_student(:'AVA', array['f5000000-0000-0000-0000-000000000001']::uuid[], 'x')), 'A teacher doesn''t place students');
select go(:'CNS');
select t_ok(not t_allowed(suggest_schedule(:'BEN', :'YEAR', array[:'E']::uuid[])), 'nor a counselor one at another campus');
select suggest_schedule(:'AVA', :'YEAR', array[:'A', :'B', :'C']::uuid[]) as s \gset
select t_ok(periods(:'s'::jsonb) = 'Biology 1, Algebra 2, Choir 3' and :'s'::jsonb -> 'left_out' = '[]', 'Biology only meets first period, so Algebra moves to second, though first has more room');
select suggest_schedule(:'AVA', :'YEAR', array[:'A', :'C', :'D', :'E']::uuid[]) as s \gset
select t_ok(jsonb_array_length(:'s'::jsonb -> 'classes') = 2 and :'s' like '%Meets at the same time as the other courses%' and :'s' like '%No section at this campus%', 'What doesn''t fit is left out, with the reason');
reset role; select t_ok(not exists (select 1 from schedule_seats), 'A suggestion saves nothing'); set role authenticated;
select t_ok(not t_allowed(place_student(:'AVA', array['f5000000-0000-0000-0000-000000000002']::uuid[], ' ')), 'Placing needs a reason');
select t_ok(place_student(:'AVA', array['f5000000-0000-0000-0000-000000000001', 'f5000000-0000-0000-0000-000000000003']::uuid[], 'New here') ->> 'reason' like '%already has a class that period. Nothing was changed.', 'Two classes in one period are refused');
select t_ok(not t_allowed(place_student(:'AVA', array['f5000000-0000-0000-0000-000000000006']::uuid[], 'New here')), 'and a class at another campus');
reset role; select t_ok(not exists (select 1 from schedule_seats) and not exists (select 1 from schedule_changes), 'with nothing half done'); set role authenticated;
select place_student(:'AVA', array['f5000000-0000-0000-0000-000000000002', 'f5000000-0000-0000-0000-000000000003', 'f5000000-0000-0000-0000-000000000004']::uuid[], 'New to the district') as p \gset
select t_ok(:'p'::jsonb @> '{"allowed": true, "classes": 3, "sent": 2, "waiting": 1}', 'Placed in three: two go to their teachers now, and the one still in draft waits for the schedule');
reset role;
select t_ok((select count(*) from class_enrollments e join classes c on c.id = e.class where e.student = :'AVA' and c.source_id like 'sis:f5000000%') = 2, 'The student is on both rosters');
select t_ok((select count(*) from schedule_changes where student = :'AVA' and reason = 'New to the district') = 3 and (select status from schedule_sections where id = 'f5000000-0000-0000-0000-000000000004') = 'Draft', 'and the reason is kept');
insert into schedule_seats (section, student) values ('f5000000-0000-0000-0000-000000000005', :'CAL');
set role authenticated;
select t_ok(suggest_schedule(:'AVA', :'YEAR', array[:'A', :'D']::uuid[]) -> 'left_out' @> '[{"why": "Already in this course"}, {"why": "Every section is full"}]', 'A course the student has, and one that is full, say so');
