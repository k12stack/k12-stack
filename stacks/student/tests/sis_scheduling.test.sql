-- fixture: none
-- SIS phase 3 (0155): course requests, sections, the scheduler, the conflict report, changes, and publishing to the classroom by event.
\i stacks/student/tests/sis_fixture.sql
\set SCI 'f4000000-0000-0000-0000-000000000002'
\set ART 'f4000000-0000-0000-0000-000000000003'
\set MUS 'f4000000-0000-0000-0000-000000000004'
insert into courses (id, code, title, subject, credit) values (:'SCI', 'SCI4', 'Science 4', 'Science', 1), (:'ART', 'ART4', 'Art 4', 'Art', 1), (:'MUS', 'MUS4', 'Music 4', 'Music', 1);
insert into students (local_id, first_name, last_name, birth_date, grade, campus) select 'S-4' || lpad(g::text, 3, '0'), 'Kid' || g, 'Sched', '2016-01-01', '4', :'RBE' from generate_series(1, 4) g;

set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(schedule_overview() is null and not t_allowed(save_course_request(:'AVA', :'SCI')), 'A teacher doesn''t build the schedule');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok(not t_allowed(save_course_request(:'BEN', :'SCI')), 'A counselor can''t enter requests for another campus');
-- six students each ask for Science and Art; Ava also lists Music as an alternate
reset role;
insert into course_requests (student, year, course, priority) select s.id, :'YEAR', c, p from students s, (values (:'SCI'::uuid, 1), (:'ART'::uuid, 2)) v(c, p) where s.campus = :'RBE' and s.status = 'enrolled';
set role authenticated;
select t_ok(t_allowed(save_course_request(:'AVA', :'MUS', 3, true)), 'The counselor enters an alternate');
-- two Science sections of three seats in periods 1 and 2; one Art section of four seats in period 1; Music in period 3
select t_ok(t_allowed(save_schedule_section(:'YEAR', :'RBE', :'SCI', '01', '1', :'TCH', 'R1', 3)) and t_allowed(save_schedule_section(:'YEAR', :'RBE', :'SCI', '02', '2', :'TCH', 'R1', 3)), 'Two Science sections');
select t_ok(not t_allowed(save_schedule_section(:'YEAR', :'RBE', :'ART', '01', '1', :'TCH', 'R2', 4)), 'A teacher can''t be given two sections in one period');
select t_ok(t_allowed(save_schedule_section(:'YEAR', :'RBE', :'ART', '01', '1', :'TCH2', 'R2', 4)) and t_allowed(save_schedule_section(:'YEAR', :'RBE', :'MUS', '01', '3', null, 'R3', 5)), 'Art and Music sections');
select t_ok(not t_allowed(save_schedule_section(:'YEAR', :'OAK', :'ART', '01', '1', null, null, 4)), 'Not at another campus');
select t_ok((schedule_overview() #>> '{demand,0,requests}')::int = 6, 'The screen shows demand by course');
select run_scheduler(:'YEAR', :'RBE') as run \gset
reset role;
select t_ok((:'run'::jsonb ->> 'placed')::int + (:'run'::jsonb ->> 'unfilled')::int >= 12, 'The scheduler tried every request');
select t_ok((select count(*) from schedule_seats t join schedule_sections s on s.id = t.section where s.course = :'SCI') = 6, 'Everyone got Science');
select t_ok(not exists (select 1 from schedule_seats a join schedule_sections sa on sa.id = a.section join schedule_seats b on b.student = a.student and b.id <> a.id join schedule_sections sb on sb.id = b.section where sa.period = sb.period),
  'Nobody is double-booked in a period');
select t_ok(not exists (select 1 from schedule_sections s where (select count(*) from schedule_seats t where t.section = s.id) > s.seats), 'No section is over its seats');
select t_ok((select max(n) - min(n) from (select count(*) n from schedule_seats t join schedule_sections s on s.id = t.section where s.course = :'SCI' group by s.id) q) = 0, 'The two Science sections are balanced');
select t_ok((select count(*) from schedule_seats t join schedule_sections s on s.id = t.section where s.course = :'ART') = 3, 'Art fits only the three students free in period 1');
set role authenticated;
select t_ok(jsonb_array_length(schedule_overview() -> 'unfilled') = 3 and (schedule_overview() #>> '{unfilled,0,why}') = 'Every open section clashes with another class', 'The conflict report says who is unfilled and why');
select t_ok((run_scheduler(:'YEAR', :'RBE') ->> 'placed')::int <= 1, 'Running it again moves nobody who is seated');

-- Publishing needs a teacher of record everywhere, then the classroom builds from the event.
select t_ok(not t_allowed(publish_schedule(:'YEAR', :'RBE')), 'A section without a teacher blocks publishing');
select t_ok(t_allowed(save_schedule_section(:'YEAR', :'RBE', :'MUS', '01', '3', :'TCH2', 'R3', 5, (select (x ->> 'id')::uuid from jsonb_array_elements(schedule_overview() -> 'sections') x where x ->> 'course' = 'Music 4'))), 'Music gets a teacher');
select t_ok((publish_schedule(:'YEAR', :'RBE') ->> 'sections')::int = 4, 'The schedule is published');
select t_ok(not t_allowed(publish_schedule(:'YEAR', :'RBE')), 'Publishing again with no changes does nothing');
reset role;
select t_ok((select count(*) from classes where source_id like 'sis:%') = 4, 'Teaching and Learning built its classes from the event');
select t_ok((select count(*) from class_enrollments e join classes c on c.id = e.class where c.source_id like 'sis:%')
          = (select count(*) from schedule_seats), 'with the same rosters');
select t_ok((select count(*) from class_staff cs join classes c on c.id = cs.class where c.source_id like 'sis:%' and cs.role = 'teacher') = 4, 'and a teacher of record on each');

-- A change after publishing: reasoned, checked for clashes, and sent on the next publish.
select t.student as mover, t.section as fromsec from schedule_seats t join schedule_sections s on s.id = t.section where s.course = :'SCI' and s.period = '1' limit 1 \gset
select id as tosec from schedule_sections where course = :'SCI' and period = '2' \gset
set role authenticated;
select t_ok(not t_allowed(change_schedule(:'mover', :'fromsec', :'tosec', '')), 'A schedule change needs a reason');
select t_ok(not t_allowed(change_schedule(:'mover', :'fromsec', :'tosec', 'Wants the later class')), 'A full section refuses the move');
reset role;
select t_ok((select count(*) from schedule_seats where section = :'fromsec' and student = :'mover' and ends_on is null) = 1, 'and a refused move changes nothing');
update schedule_sections set seats = 4 where id = :'tosec';
set role authenticated;
select t_ok(t_allowed(change_schedule(:'mover', :'fromsec', :'tosec', 'Counselor: reading intervention is period 1')), 'With a seat open the change goes through');
select t_ok((schedule_overview() #>> '{changes,0,reason}') like 'Counselor%', 'and it is in the trail');
select t_ok((publish_schedule(:'YEAR', :'RBE') ->> 'sections')::int = 2, 'Only the two changed sections are published again');
reset role;
select t_ok((select ends_on is not null from class_enrollments e join classes c on c.id = e.class where c.source_id = 'sis:' || :'fromsec' and e.student = :'mover'), 'The classroom roster shows the student left the first class');
set role authenticated;
select t_ok(jsonb_array_length(student_schedule(:'mover') -> 'classes') >= 1, 'The office can read one student''s schedule');
reset role;
