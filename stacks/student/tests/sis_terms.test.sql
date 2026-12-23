-- fixture: none
-- Semesters and rooms (0406): two half-year classes in one period, one class to a room, and a class that ends with its term.
\i stacks/student/tests/sis_fixture.sql
create function go(p uuid) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', p)::text, false) $$;
grant execute on function go(uuid) to authenticated;
\set ECO 'f4000000-0000-0000-0000-000000000012'
\set GOV 'f4000000-0000-0000-0000-000000000013'
\set PEX 'f4000000-0000-0000-0000-000000000014'
insert into courses (id, code, title, subject, credit) values (:'ECO', 'ECO', 'Economics', 'Social Studies', 0.5), (:'GOV', 'GOV', 'Government', 'Social Studies', 0.5), (:'PEX', 'PE', 'Physical Education', 'PE', 1);
set role authenticated;
select go(:'PRIN');
select t_ok(not t_allowed(save_school_term(:'YEAR', 'Fall', current_date - 100, current_date + 30)), 'A principal doesn''t set up terms');
select go(:'STUD');
select save_school_term(:'YEAR', 'Fall', current_date - 100, current_date + 30) ->> 'id' as fall \gset
select save_school_term(:'YEAR', 'Spring', current_date + 31, current_date + 200) ->> 'id' as spring \gset
select save_school_term(:'YEAR', 'Summer', current_date + 210, current_date + 240) ->> 'id' as summer \gset
select t_ok(not t_allowed(save_school_term(:'YEAR', 'fall', current_date, current_date + 9)) and not t_allowed(save_school_term(:'YEAR', 'Early', current_date - 200, current_date)) and not t_allowed(save_school_term(:'YEAR', 'Back', current_date, current_date - 1)), 'A term has its own name and days in the year');
select go(:'CNS');
select t_ok(t_allowed(save_schedule_section(:'YEAR', :'RBE', :'ECO', '01', '1', :'TCH', 'R1', 5, null, :'fall')) and t_allowed(save_schedule_section(:'YEAR', :'RBE', :'GOV', '01', '1', :'TCH', 'R1', 5, null, :'spring')), 'One teacher and one room take a fall class and a spring class in the same period');
select save_schedule_section(:'YEAR', :'RBE', :'PEX', '01', '1', :'TCH', 'R9', 5) as a \gset
select save_schedule_section(:'YEAR', :'RBE', :'PEX', '01', '1', :'TCH2', 'r1', 5) as b \gset
select t_ok(:'a'::jsonb ->> 'reason' like 'That teacher already%' and :'b'::jsonb ->> 'reason' = 'r1 already has Economics that period.', 'A class that runs all year clashes with both');
select t_ok(t_allowed(save_schedule_section(:'YEAR', :'RBE', :'PEX', '01', '2', :'TCH2', 'Gym', 5)) and t_allowed(save_schedule_section(:'YEAR', :'RBE', :'PEX', '02', '2', :'TCH', 'gym', 5)), 'A shared room holds two');
select t_ok(t_allowed(save_schedule_section(:'YEAR', :'RBE', :'PEX', '03', '1', :'TCH', 'R1', 5, null, :'summer')), 'and summer clashes with nothing in the year');
select t_ok(not t_allowed(save_schedule_section(:'YEAR', :'RBE', :'PEX', '04', '3', null, null, 5, null, gen_random_uuid())), 'A term from somewhere else isn''t taken');

-- The scheduler and a seat
select save_course_request(:'AVA', :'ECO', 1), save_course_request(:'AVA', :'GOV', 2), save_course_request(:'AVA', :'PEX', 3);
select t_ok((run_scheduler(:'YEAR', :'RBE') ->> 'unfilled')::int = 0, 'Ava gets both half-year classes in period 1, and PE');
select schedule_overview(:'YEAR') as o \gset
select t_ok(jsonb_array_length(:'o'::jsonb -> 'terms') = 3 and :'o'::jsonb -> 'terms' -> 0 ->> 'name' = 'Fall' and :'o'::jsonb -> 'clashes' = '[]', 'The screen has the terms in order, and no clash');
select id as ecosec from (select (x ->> 'id')::uuid id from jsonb_array_elements(:'o'::jsonb -> 'sections') x where x ->> 'course' = 'Economics') q \gset
select t_ok(save_schedule_section(:'YEAR', :'RBE', :'ECO', '01', '1', null, null, 5, :'ecosec') ->> 'reason' like '%double-book%', 'Making it a full-year class would double-book her');
select save_schedule_section(:'YEAR', :'RBE', :'PEX', '02', '2', :'TCH', 'Gym', 5);
select t_ok(t_allowed(publish_schedule(:'YEAR', :'RBE')), 'It is published');
reset role;
select t_ok((select count(*) from academic_sessions where kind = 'semester' and parent is not null) = 3, 'The classroom gets a session for each term, inside the year');
select t_ok((select e.ends_on from class_enrollments e join classes c on c.id = e.class where c.name = 'Economics - P1, Fall') = current_date + 30
  and (select e.starts_on from class_enrollments e join classes c on c.id = e.class where c.name = 'Government - P1, Spring') = current_date + 31, 'She leaves the fall class on its last day, and starts the spring one on its first');
select t_ok((select count(*) from class_enrollments e join classes c on c.id = e.class where c.name like 'Physical%' and e.student = :'AVA' and e.ends_on is null) = 1, 'and a full-year class has no end');

-- Moving a term's dates sends them out again
set role authenticated;
select go(:'STUD');
select t_ok(not t_allowed(remove_school_term(:'fall')), 'A term in use isn''t removed');
select save_school_term(:'YEAR', 'Fall semester', current_date - 100, current_date + 20, :'fall');
select go(:'CNS');
select t_ok((publish_schedule(:'YEAR', :'RBE') ->> 'sections')::int = 1, 'Its sections go out with the next publish');
reset role;
select t_ok((select e.ends_on from class_enrollments e join classes c on c.id = e.class where c.name like 'Economics%') = current_date + 20, 'with the new last day');
update schedule_sections set term = null where course = :'GOV'; set role authenticated;
select t_ok((select string_agg(c ->> 'kind', ' ' order by c ->> 'kind') from jsonb_array_elements(schedule_overview(:'YEAR') -> 'clashes') c) = 'room student teacher', 'A clash already in the schedule is shown: the room, the teacher and the students in both');
