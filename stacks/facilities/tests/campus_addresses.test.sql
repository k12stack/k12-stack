-- Campus addresses (0233): a Facilities manager sets them, everyone on staff sees them, and work orders carry them.
-- Run: core/tests/run.sh stacks/facilities/tests/campus_addresses.test.sql
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAUL '00000000-0000-0000-0000-000000000010'
set role authenticated;

select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(my_campuses()) and jsonb_array_length(my_campuses() -> 'items') > 0, 'Staff see the campuses');
select t_ok((select bool_and(not (c ->> 'may_edit')::boolean) from jsonb_array_elements(my_campuses() -> 'items') c),
            'A technician may change no address');
select t_ok(not t_allowed(set_campus_address('RBE', '100 Test Lane, Sugar Land, TX 77479')), 'and a technician can''t set one');

select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select (c ->> 'may_edit')::boolean from jsonb_array_elements(my_campuses() -> 'items') c where c ->> 'key' = 'RBE'),
            'A Facilities manager may change a campus''s address');
select t_ok((set_campus_address('RBE', '  100   Test Lane,  Sugar Land, TX 77479 ') ->> 'address') = '100 Test Lane, Sugar Land, TX 77479',
            'The address is saved, with its spaces tidied');
select t_ok(not t_allowed(set_campus_address('RBE', repeat('x', 201))), 'An address over 200 characters is refused');
select t_ok(not t_allowed(set_campus_address('NOPE', '1 Main St')), 'A campus that doesn''t exist is refused');
select (create_work_order('Flickering light', 'Hallway by the office', 'RBE', null, 'Low', null, 'Web form', :'TOM')) ->> 'id' as wo \gset

select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((work_order_card(:'wo') -> 'campus' ->> 'address') = '100 Test Lane, Sugar Land, TX 77479', 'The work order carries its campus''s address');
select t_ok((select c ->> 'address' from jsonb_array_elements(my_campuses() -> 'items') c where c ->> 'key' = 'RBE') = '100 Test Lane, Sugar Land, TX 77479',
            'and so does the campus list');

select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(t_allowed(my_campuses()), 'Staff outside Facilities see the campuses too');
select t_ok(not t_allowed(set_campus_address('RBE', '')), 'but can''t change an address');

select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(set_campus_address('RBE', '')), 'An empty address is allowed');
select t_ok((work_order_card(:'wo') -> 'campus' ->> 'address') is null, 'and clears the address');

reset role;
select t_ok(exists (select 1 from audit_log where action = 'facilities.campus.address' and outcome = 'Allowed'), 'Each change is audited');
select t_ok(exists (select 1 from audit_log where action = 'facilities.campus.address' and outcome = 'Denied'), 'and so is each refusal');
