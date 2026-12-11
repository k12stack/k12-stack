-- The App, phase 1 (0208): my work.
-- Run: core/tests/run.sh core/tests/my_work.test.sql
\set OWEN '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set CARL '00000000-0000-0000-0000-000000000007'
\set TESS '00000000-0000-0000-0000-000000000013'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into org_stacks (org_id, stack_id) values ('a0000000-0000-0000-0000-000000000001', 'facilities'), ('a0000000-0000-0000-0000-000000000001', 'people')
  on conflict do nothing;

-- A todo provider has the promised shape, and a wrong one cannot be registered
select t_ok((select count(*) from core_providers where kind = 'todo') >= 2, 'Work Order and Human Resource each registered a todo provider');
create function t_bad_todo(p_args jsonb) returns table (key text, title text) language sql security definer as $$ select 'a', 'b' $$;
do $$ begin
  perform _register_provider('todo', 'core.bad', 'core', 't_bad_todo(jsonb)', 'Bad');
  perform t_ok(false, 'A todo provider with the wrong columns cannot be registered');
exception when others then perform t_ok(sqlerrm like 'Provider core.bad%must be%', 'A todo provider with the wrong columns cannot be registered'); end $$;

-- ===== Work Order: an open, unassigned work order waits on a manager, not on a clerk or another department =====
insert into work_orders (id, title, priority, status) values ('WO-T1', 'Room 204 is too cold', 'Medium', 'Open');
insert into work_orders (id, title, priority, status, assigned_to) values ('WO-T2', 'Leak in the gym', 'High', 'Dispatched', :'CARL');
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(my_work()), 'A manager can read their work');
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'WO-T1' and x ->> 'source' = 'facilities.assign'
                      and x ->> 'link' = '#/work_orders/work-orders'), 'The Maintenance Manager sees the unassigned work order, with a link into the Work Order Stack');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'WO-T2'), 'A work order someone already has is not waiting on him');
select t_ok((my_work() ->> 'count')::int = jsonb_array_length(my_work() -> 'items'), 'The count is the number of rows');
select set_config('request.jwt.claim.sub', :'OWEN', false);
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'WO-T1'), 'The chief over Maintenance sees it too');
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'WO-T1'), 'A clerk cannot assign, so it is not on his list');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'WO-T1'), 'Nor on the Accounts Payable manager''s');

-- ===== The list never closes an ask: it empties when the stack's own function does the work =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(update_work_order('WO-T1', null, :'CARL')), 'The manager assigns it in the Work Order Stack');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'WO-T1'), 'and it has left his list');
reset role;

-- ===== Human Resource: a leave request waits on the employee's supervisor and on no one else =====
select _hr_ensure_leave_types();
insert into positions (id, code, title, status) values ('0b000000-0000-0000-0000-000000000001', 'MGR-1', 'Maintenance Manager', 'Filled');
insert into positions (id, code, title, status, reports_to) values ('0b000000-0000-0000-0000-000000000002', 'CLK-1', 'Maintenance Clerk', 'Filled', '0b000000-0000-0000-0000-000000000001');
insert into position_assignments (position, person, starts) values ('0b000000-0000-0000-0000-000000000001', :'MIKE', current_date - 400),
                                                                   ('0b000000-0000-0000-0000-000000000002', :'CARL', current_date - 400);
insert into absences (id, person, leave_type, starts, ends, workdays, calendar_days)
values ('0c000000-0000-0000-0000-000000000001', :'CARL', (select id from leave_types where balance order by sort limit 1), current_date + 7, current_date + 8, 2, 2);
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'people.absences'
                      and x ->> 'title' = 'Decide Carl Ames''s leave request' and x ->> 'link' = '#/campus/absences'), 'His supervisor sees the leave request');
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'people.absences'), 'No one is shown their own request to decide');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'people.absences'), 'Someone who is not his supervisor does not see it');
reset role;

-- ===== A stack that is turned off contributes nothing =====
delete from org_stacks where org_id = 'a0000000-0000-0000-0000-000000000001' and stack_id = 'people';
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'people.absences'), 'With Human Resource off, its asks are not listed');
reset role;

-- ===== Core's own tasks are on the list, and the System Architect has no list =====
do $$ declare t uuid; begin
  insert into tasks (kind, title, details, due) values ('other', 'Send the gym key log', 'For the facilities audit.', current_date + 3) returning id into t;
  insert into task_assignments (task_id, assignee) values (t, '00000000-0000-0000-0000-000000000006');
end $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'core.tasks' and x ->> 'title' = 'Send the gym key log'), 'A task assigned to him is on the list');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', false);
select t_ok(not t_allowed(my_work()), 'The System Architect reads no records and has no list');
reset role;

-- ===== The providers cannot be called from a browser =====
select t_ok(not has_function_privilege('authenticated', 'facilities_assign_todo(jsonb)', 'execute')
        and not has_function_privilege('authenticated', 'people_absence_todo(jsonb)', 'execute')
        and not has_function_privilege('anon', 'my_work()', 'execute'), 'Only my_work() is callable, and only when signed in');
