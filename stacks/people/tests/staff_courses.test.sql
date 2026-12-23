-- fixture: none
-- Courses for staff (0409): HR writes one, a person takes it, the server marks it, and finishing counts for a required training.
\set HR  '00000000-0000-0000-0000-0000000000c1'
\set CLK '00000000-0000-0000-0000-0000000000c2'
\set EMP '00000000-0000-0000-0000-0000000000c3'
reset role;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select _enable_stacks(array['hr', 'employee'], null);
insert into auth.users (id) values (:'HR'), (:'CLK'), (:'EMP');
insert into people (id, auth_user_id, full_name, title, level) values (:'HR', :'HR', 'Hana Specialist', 'HR Specialist', 2), (:'CLK', :'CLK', 'Cole Clerk', 'HR Clerk', 1), (:'EMP', :'EMP', 'Emi Employee', 'Custodian', 1);
insert into org_units (id, name, kind) values ('human_resources', 'Human Resources', 'department') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'HR', 'human_resources', 'Specialist'), (:'CLK', 'human_resources', 'Clerk');
insert into training_requirements (id, title, audience, due_month, due_day, renews) values ('LADDER', 'Ladder safety', 'All staff', 10, 1, 'Yearly');
create function go(p uuid) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', p)::text, false) $$;
create function step(p jsonb, n int) returns uuid language sql as $$ select (p -> 'steps' -> (n - 1) ->> 'id')::uuid $$;
create function t_error(p text) returns text language plpgsql as $$ begin execute p; return null; exception when others then return sqlerrm; end $$;
grant execute on function go(uuid), step(jsonb, int), t_error(text) to authenticated;
set role authenticated;
\set BODY '{"title": "Ladders", "minutes": 5, "requirement": "LADDER", "pass_mark": 50, "steps": [{"kind": "read", "title": "Three points of contact", "body": "Two feet and a hand."}, {"kind": "check", "title": "How many points?", "choices": ["One", "Three"], "answer": 2, "why": "Two feet and a hand make three."}, {"kind": "check", "title": "Who holds it?", "choices": ["A partner", "Nobody"], "answer": 1}]}'

-- ===== Writing it =====
select go(:'EMP');
select t_ok(not t_allowed(save_staff_course(null, :'BODY')) and not t_allowed(staff_courses_overview()), 'An employee doesn''t write courses');
select go(:'CLK');
select t_ok(not t_allowed(save_staff_course(null, :'BODY')) and t_allowed(staff_courses_overview()), 'An HR clerk sees them and doesn''t write them');
select go(:'HR');
select t_ok(save_staff_course(null, :'BODY'::jsonb || '{"steps": [{"kind": "check", "title": "Q", "choices": ["A", "B"], "answer": 3}]}') ->> 'reason' = 'Question 1 needs its right answer marked.', 'A question needs its answer');
select t_ok(not t_allowed(save_staff_course(null, :'BODY'::jsonb || '{"steps": [{"kind": "read", "title": "P", "link": "javascript:alert(1)"}]}')), 'A link has to be a web address');
select save_staff_course(null, :'BODY') ->> 'id' as c \gset
select go(:'EMP');
select t_ok(my_staff_courses() -> 'courses' = '[]' and not t_allowed(start_staff_course(:'c')), 'A draft is nobody''s to take');
select go(:'HR'); select t_ok(t_allowed(set_staff_course_status(:'c', 'Open')), 'HR opens it');

-- ===== Taking it =====
select go(:'EMP');
select t_ok(my_staff_courses() -> 'courses' -> 0 @> '{"required": true, "status": "Not started", "steps": 3, "done": 0}', 'It is on the employee''s list, as required');
select start_staff_course(:'c') as t \gset
select t_ok(:'t' not like '%"answer"%' and :'t' not like '%make three%', 'The right answers stay on the server');
select t_ok(not t_allowed(do_course_step(:'c', step(:'t', 2))) and not t_allowed(do_course_step(:'c', step(:'t', 2), 9)), 'A question takes one of its choices');
select do_course_step(:'c', step(:'t', 2), 1) as r \gset
select t_ok(:'r'::jsonb -> 'steps' -> 1 @> '{"right": false, "answer": 2, "chose": 1}' and :'r' like '%make three%', 'Once answered, it says which was right and why');
select t_ok(do_course_step(:'c', step(:'t', 2), 2) -> 'steps' -> 1 ->> 'chose' = '1', 'and the first answer stands');
select do_course_step(:'c', step(:'t', 1)); select do_course_step(:'c', step(:'t', 3), 1) as r \gset
select t_ok(:'r'::jsonb @> '{"finished": true, "passed": true, "score": 50}', 'The last step finishes it, with a score');
reset role;
select t_ok((select count(*) || ' ' || max(source) from training_records where person = :'EMP' and requirement = 'LADDER') = '1 K12 Stack course', 'and it counts for the required training, once');
set role authenticated;
select t_ok(my_staff_courses() -> 'courses' -> 0 ->> 'status' = 'Finished' and not t_allowed(do_course_step(:'c', step(:'t', 1))), 'The list says so');

-- ===== Below the mark, and a correction while someone is partway =====
select go(:'CLK'); select start_staff_course(:'c') as t \gset
select do_course_step(:'c', step(:'t', 1)); select do_course_step(:'c', step(:'t', 2), 1);
select go(:'HR'); select staff_course_edit(:'c') as e \gset
select t_ok(t_allowed(save_staff_course(:'c', jsonb_set(:'e'::jsonb, '{steps,0,title}', '"Contact"'))), 'HR corrects a page while people are taking it');
select go(:'CLK');
select t_ok(staff_course(:'c') -> 'steps' -> 0 @> '{"title": "Contact", "done": true}', 'and they keep their place');
select t_ok(do_course_step(:'c', step(:'t', 3), 2) @> '{"finished": true, "passed": false, "score": 0}', 'Below the pass mark doesn''t count');
reset role; select t_ok(not exists (select 1 from training_records where person = :'CLK' and requirement = 'LADDER'), 'and leaves no record'); set role authenticated;
select t_ok(start_staff_course(:'c') -> 'steps' -> 1 ->> 'chose' is null, 'They can take it again from the start');
select t_ok((select string_agg(x ->> 'status', ', ' order by x ->> 'name') from jsonb_array_elements(staff_course_people(:'c') -> 'people') x) = 'Below the pass mark, Finished' or staff_course_people(:'c')::text like '%Taking it%', 'HR sees who finished and who hasn''t');
-- The only step they had left is taken out
select go(:'CLK'); select staff_course(:'c') as t \gset
select do_course_step(:'c', step(:'t', 1)); select do_course_step(:'c', step(:'t', 2), 2);
select go(:'HR'); select staff_course_edit(:'c') as e \gset
select save_staff_course(:'c', :'e'::jsonb #- '{steps,2}');
select go(:'CLK'); select t_ok(start_staff_course(:'c') @> '{"finished": true, "passed": true, "score": 100}', 'Someone whose last step was taken out can still finish');
select go(:'EMP'); select t_ok(not t_allowed(staff_course_people(:'c')) and t_error('select * from staff_course_steps') is not null, 'and nobody else does');
select go(:'HR'); select set_staff_course_status(:'c', 'Closed');
select go(:'EMP'); select t_ok(my_staff_courses() -> 'courses' = '[]', 'A closed course leaves the list');

-- ===== What a second reading found =====
select go(:'HR'); select set_staff_course_status(:'c', 'Open'); select staff_course_edit(:'c') as e \gset
select t_ok(t_allowed(save_staff_course(:'c', :'e')) and save_staff_course(:'c', :'e') ->> 'reason' like 'Someone changed this course%', 'A screen left open can''t write over what changed since');
select go(:'EMP'); select start_staff_course(:'c') as t \gset
select t_ok(my_staff_courses() -> 'courses' -> 0 ->> 'status' = 'Finished', 'Taking it again doesn''t make a finished training unfinished');
select do_course_step(:'c', step(:'t', 2), 1);
select go(:'HR'); select staff_course_edit(:'c') as e \gset
select save_staff_course(:'c', jsonb_set(:'e'::jsonb, '{steps,1,answer}', '1'));
select go(:'EMP'); select t_ok(do_course_step(:'c', step(:'t', 1)) @> '{"finished": true, "score": 100}', 'A corrected answer key counts for whoever had already answered');
select go(:'HR'); select t_ok(staff_course_people(:'c', 'emi') @> '{"total": 1}' and staff_course_people(:'c', 'nobody') @> '{"total": 0, "people": []}', 'HR finds one person by name');
