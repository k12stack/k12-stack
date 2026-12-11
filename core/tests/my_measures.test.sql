-- The App, phase 3 (0205): my measures.
-- Run: core/tests/run.sh core/tests/my_measures.test.sql
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set CARL '00000000-0000-0000-0000-000000000007'
\set TESS '00000000-0000-0000-0000-000000000013'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into org_stacks (org_id, stack_id) values ('a0000000-0000-0000-0000-000000000001', 'facilities'), ('a0000000-0000-0000-0000-000000000001', 'people')
  on conflict do nothing;
create function t_shown(m jsonb) returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'id' order by x ->> 'id'), '{}') from jsonb_array_elements(m -> 'items') x where (x ->> 'shown')::boolean $$;
create function t_val(m jsonb, p_id text) returns text language sql as $$
  select x ->> 'value' from jsonb_array_elements(m -> 'items') x where x ->> 'id' = p_id $$;

select t_ok((select value_type = 'number' and owner = 'architect' and max_value = 12 from settings where key = 'app_measures_start'),
            'How many suggested measures show first is a registered district setting');

-- ===== The numbers are the stack's own, and each opens its records =====
insert into work_orders (id, title, priority, status) values ('WO-M1', 'Room 204 is too cold', 'High', 'Open'), ('WO-M2', 'Replace a ceiling tile', 'Low', 'Open');
insert into work_orders (id, title, priority, status, assigned_to, completed_at) values ('WO-M3', 'Leak in the gym', 'High', 'Completed', :'CARL', now());
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(my_measures()), 'A Maintenance Manager can read his measures');
select t_ok(t_val(my_measures(), 'facilities.work:open') = (select count(*)::text from work_orders where status <> 'Completed'), 'Open work orders is the count of work orders not completed');
select t_ok(t_val(my_measures(), 'facilities.work:unassigned') = (select count(*)::text from work_orders where status = 'Open' and assigned_to is null), 'Waiting to be assigned counts open work orders nobody has');
select t_ok(not exists (select 1 from jsonb_array_elements(my_measures() -> 'items') x where coalesce(x ->> 'link', '') !~ '^#/[a-z_]+/'), 'Every number carries a link to the records behind it');
select t_ok(not exists (select 1 from jsonb_array_elements(my_measures() -> 'items') x where x ->> 'stack' = 'people'), 'He is not HR staff, so no Human Resource measure is offered to him');

-- ===== Before a person chooses, the district's number of suggested measures shows =====
select t_ok(cardinality(t_shown(my_measures())) = 4 and not (my_measures() ->> 'chosen')::boolean, 'Four suggested measures show before he chooses (the default setting)');
reset role;
update settings set value = '2' where key = 'app_measures_start';
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(cardinality(t_shown(my_measures())) = 2, 'The district sets it to two, and two show');

-- ===== His own choice is kept, and only measures he can see can be chosen =====
select t_ok(t_allowed(save_my_measures(array['facilities.work:past', 'facilities.work:open', 'facilities.work:unassigned'])), 'He chooses three');
select t_ok(t_shown(my_measures()) = array['facilities.work:open', 'facilities.work:past', 'facilities.work:unassigned'] and (my_measures() ->> 'chosen')::boolean, 'and those three show, whatever the starting number is');
select t_ok(not t_allowed(save_my_measures(array['people.hr:leave_waiting'])), 'A measure he cannot see cannot be chosen');
select t_ok(not t_allowed(save_my_measures(array['facilities.work:nothing'])), 'Nor one that does not exist');
select t_ok(not t_allowed(save_my_measures((select array_agg('facilities.work:open'::text) from generate_series(1, 13)))), 'Nor more than twelve');
select t_ok(t_allowed(save_my_measures('{}')) and cardinality(t_shown(my_measures())) = 0, 'An empty choice shows none');

-- ===== Someone outside the department is offered nothing from it; one person''s choice is not another''s =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(jsonb_array_length(my_measures() -> 'items') = 0, 'The Accounts Payable manager is offered no Work Order measure');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(cardinality(t_shown(my_measures())) = 2 and not (my_measures() ->> 'chosen')::boolean, 'The Director still sees the starting set: the manager''s choice was his own');
reset role;

-- ===== Human Resource's measures are offered to HR staff, with HR's own screens behind them =====
insert into org_units (id, name, kind, reports_to) select 'human_resources', 'Human Resources', 'department', 'supt' where not exists (select 1 from org_units where id = 'human_resources');
delete from role_assignments where person_id = '00000000-0000-0000-0000-000000000014';
insert into role_assignments (person_id, department_id, role) values ('00000000-0000-0000-0000-000000000014', 'human_resources', 'Specialist');
select _hr_ensure_leave_types();
insert into absences (person, leave_type, starts, ends, workdays, calendar_days)
values (:'CARL', (select id from leave_types where balance order by sort limit 1), current_date + 7, current_date + 7, 1, 1);
set role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000014', false);
select t_ok(t_val(my_measures(), 'people.hr:leave_waiting') = '1', 'An HR Specialist sees the leave requests waiting for a decision');
select t_ok((select x ->> 'link' from jsonb_array_elements(my_measures() -> 'items') x where x ->> 'id' = 'people.hr:credentials') = '#/hr/credentials', 'and credentials, linked to HR''s Credentials screen');
reset role;

-- ===== A stack that is turned off contributes nothing =====
delete from org_stacks where org_id = 'a0000000-0000-0000-0000-000000000001' and stack_id = 'facilities';
set role authenticated;
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(jsonb_array_length(my_measures() -> 'items') = 0, 'With the Work Order Stack off, its measures are not offered');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', false);
select t_ok(not t_allowed(my_measures()) and not t_allowed(save_my_measures('{}')), 'The System Architect reads no records and has no measures');
reset role;

-- ===== The providers and the table cannot be reached from a browser =====
select t_ok(not has_function_privilege('authenticated', 'facilities_measures(jsonb)', 'execute')
        and not has_function_privilege('authenticated', 'people_measures(jsonb)', 'execute')
        and not has_function_privilege('anon', 'my_measures()', 'execute'), 'Only my_measures() and save_my_measures() are callable, and only when signed in');
select t_ok((select count(*) from person_measures) > 0, 'Choices were saved');
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select count(*) from person_measures) = 0, 'and a browser cannot read the table, not even a person''s own row: only the functions answer');
reset role;
