-- The App, phase 5 (0211): the assistant's walk-throughs. Each process is its stack's own steps and checks.
-- Run: core/tests/run.sh stacks/tests/processes.test.sql
\set DANA '00000000-0000-0000-0000-000000000005'
\set CARL '00000000-0000-0000-0000-000000000007'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
reset role;
insert into org_stacks (org_id, stack_id) values ('a0000000-0000-0000-0000-000000000001', 'facilities'), ('a0000000-0000-0000-0000-000000000001', 'people'),
  ('a0000000-0000-0000-0000-000000000001', 'procurement') on conflict do nothing;
create function t_step(p_key text, p_op text, p_args jsonb) returns jsonb language sql as $$ select process_step(p_key, p_op, p_args) $$;
create function t_chk(r jsonb, p_name text) returns jsonb language sql as $$
  select x from jsonb_array_elements(r -> 'answer' -> 'review' -> 'rec' -> 'reasons') x where x ->> 'name' = p_name $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);

-- ===== What a person can ask for =====
select t_ok((select count(*) from jsonb_array_elements(my_processes() -> 'items') x
              where x ->> 'key' in ('facilities.request', 'procurement.requisition', 'people.absence')) = 3, 'A Maintenance Clerk can report a problem, request a purchase and ask for time off');
select t_ok(not exists (select 1 from jsonb_array_elements(my_processes() -> 'items') x
                         where jsonb_array_length(x -> 'facts') = 0 or jsonb_array_length(x -> 'say') = 0 or x ? 'can'), 'Each says what it needs and how a person might ask for it');
select t_ok(not t_allowed(t_step('facilities.request', 'delete', '{}')) and not t_allowed(t_step('nope.thing', 'preview', '{}')), 'Only known steps of a process the person can start');

-- ===== "It's cold in here": the walk-through asks only for what is missing =====
select t_ok(t_step('facilities.request', 'preview', '{"facts":{"title":"Room is too cold","category":"HVAC"}}') -> 'answer' -> 'missing' = '["location_key","room"]'::jsonb,
            'With the problem known, the campus and the room are still needed');
select t_ok(exists (select 1 from jsonb_array_elements(t_step('facilities.request', 'choices', '{"fact":"location_key"}') -> 'answer') x where x ->> 'value' = 'RBE'),
            'The campus list is the district''s own locations');
select t_ok(t_step('facilities.request', 'preview', '{"facts":{"title":"Room is too cold","category":"HVAC","location_key":"RBE","room":"204"}}') -> 'answer' -> 'review' -> 'rec' ->> 'tone' = 'ok'
        and (select count(*) from work_orders where title = 'Room is too cold') = 0, 'With everything known the checks pass, and a preview writes nothing');
select t_step('facilities.request', 'submit', '{"said":"it''s cold in here","facts":{"title":"Room is too cold","category":"HVAC","location_key":"RBE","room":"204"}}') ->> 'id' as wo \gset
select t_ok((select w.title = 'Room is too cold' and w.status = 'Open' and r.key = 'RBE' and w.created_by = :'CARL'
               from work_orders w join records r on r.id = w.location where w.id = :'wo'), 'A yes opens the work order through the Work Order Stack''s own intake');
select t_ok((select count(*) from wo_drafts where work_order = :'wo' and transcript = 'it''s cold in here' and status = 'Confirmed') = 1, 'and keeps what the person said with it');
select t_ok(t_chk(t_step('facilities.request', 'preview', '{"facts":{"title":"Still cold","category":"HVAC","location_key":"RBE","room":"204"}}'), 'Already reported') -> 'ok' = 'null'::jsonb,
            'Asking again warns that one is already open there');

-- ===== "I need to order a computer": the check card is requisition_checks =====
select t_ok(t_step('procurement.requisition', 'preview', '{"facts":{"title":"Laptop"}}') -> 'answer' -> 'missing' = '["amount","vendor_key","account_key"]'::jsonb,
            'A purchase needs an amount, a vendor and an account');
select t_ok(t_step('procurement.requisition', 'preview', '{"facts":{"title":"Copy paper","amount":"900","vendor_key":"V-GCPAPER","account_key":"SUP"}}') -> 'answer' -> 'review' -> 'rec' ->> 'tone' = 'ok'
        and t_chk(t_step('procurement.requisition', 'preview', '{"facts":{"title":"Copy paper","amount":"900","vendor_key":"V-GCPAPER","account_key":"SUP"}}'), 'Contract') ->> 'text' like 'Under contract%',
            'Under a contract with room and budget, all three checks pass');
select t_ok(t_chk(t_step('procurement.requisition', 'preview', '{"facts":{"title":"Desks","amount":"500","vendor_key":"V-OLDCO","account_key":"SUP"}}'), 'Contract') ->> 'ok' = 'false'
        and t_chk(t_step('procurement.requisition', 'preview', '{"facts":{"title":"Desks","amount":"500","vendor_key":"V-OLDCO","account_key":"SUP"}}'), 'Budget available') ->> 'text' = 'Not run. The request already stopped.',
            'An expired contract stops it, and the later checks are not run');
select t_ok(t_chk(t_step('procurement.requisition', 'preview', '{"facts":{"title":"Paper","amount":"5000","vendor_key":"V-GCPAPER","account_key":"INST"}}'), 'Budget available') ->> 'ok' = 'false'
        and t_chk(t_step('procurement.requisition', 'preview', '{"facts":{"title":"Paper","amount":"5000","vendor_key":"V-GCPAPER","account_key":"INST"}}'), 'Budget available') ->> 'fix' is not null,
            'Over budget stops it and says how to correct it');
select t_ok((select count(*) from requisitions where title in ('Copy paper', 'Desks', 'Paper')) = 0, 'None of those previews created a requisition');
select t_step('procurement.requisition', 'submit', '{"facts":{"title":"Copy paper","amount":"900","vendor_key":"V-GCPAPER","account_key":"SUP"}}') as sub \gset
select t_ok((:'sub'::jsonb ->> 'allowed')::boolean and (select status = 'Pending approval' and requested_by = :'CARL' and department = 'maintenance' from requisitions where id = :'sub'::jsonb ->> 'id'),
            'A yes submits it through submit_requisition, for the person''s own department');

-- ===== Time off: HR''s own leave plan =====
reset role;
insert into positions (id, code, title, status) values ('0b000000-0000-0000-0000-000000000002', 'CLK-1', 'Maintenance Clerk', 'Filled');
insert into position_assignments (position, person, starts) values ('0b000000-0000-0000-0000-000000000002', :'CARL', current_date - 400);
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(jsonb_array_length(t_step('people.absence', 'choices', '{"fact":"leave_type"}') -> 'answer') > 2, 'The leave list is the district''s own leave types');
select t_ok(t_step('people.absence', 'preview', '{"facts":{"leave_type":"nope"}}') -> 'answer' -> 'missing' = '["starts","leave_type"]'::jsonb, 'Time off needs a day and a kind of leave');
select t_ok(jsonb_array_length(t_step('people.absence', 'preview', jsonb_build_object('facts', jsonb_build_object('leave_type', (select id from leave_types where balance order by sort limit 1), 'starts', current_date + 7))) -> 'answer' -> 'review' -> 'rec' -> 'reasons') = 3,
            'With both, it runs the dates, the leave rules and the leave available');
select t_ok((select count(*) from absences where person = :'CARL') = 0, 'and a preview requests nothing');

-- ===== The stack''s own authority still decides =====
reset role;
delete from role_assignments where person_id = :'CARL';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_processes() -> 'items') x where x ->> 'key' = 'procurement.requisition'), 'Without a department role, requesting a purchase is not offered');
select t_ok(not t_allowed(t_step('procurement.requisition', 'submit', '{"facts":{"title":"Copy paper","amount":"900","vendor_key":"V-GCPAPER","account_key":"SUP"}}')), 'and cannot be submitted');
reset role;
select t_ok(not has_function_privilege('authenticated', 'facilities_request_process(jsonb)', 'execute')
        and not has_function_privilege('authenticated', 'procurement_requisition_process(jsonb)', 'execute')
        and not has_function_privilege('authenticated', 'people_absence_process(jsonb)', 'execute')
        and not has_function_privilege('anon', 'process_step(text, text, jsonb)', 'execute'), 'Only my_processes() and process_step() are callable, and only when signed in');
