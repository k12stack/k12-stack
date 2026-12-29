-- A court order reaches the lists that say who may pick a child up (0780): the reunification roster (safety) and a bus rider's
-- record (transportation), and no reason typed at a release table gets past a reviewed denial.
-- Run: core/tests/run.sh core/tests/court_order_pickup.test.sql
\i stacks/student/tests/sis_fixture.sql
update student_guardians set pickup = true where student = :'AVA' and guardian = :'MOM';
\set P '_share_safety_reunification(jsonb_build_object(''campus'', :''RBE''))'
\set R '(select r from jsonb_array_elements(:P) r where r ->> ''student'' = :''AVA'')'
\set B '_share_transport_riders(jsonb_build_object(''students'', jsonb_build_array(:''AVA''))) -> 0'
\set mom :MOM
\set momname 'Maria Sample'
select t_ok(:R -> 'pickup_adults' ? :'momname' and :B -> 'pickup_adults' ? :'momname' and jsonb_array_length(:R -> 'pickup_not_allowed') = 0,
            'With no order, the adult the campus ticked is on both lists');
create function pg_temp.an_order(p_status text, p_perm text, p_effect text, p_from date default null, p_to date default null) returns void language plpgsql as $$
begin
  delete from court_order_effects; delete from court_orders;
  insert into court_orders (order_no, student, document_sha256, uploaded_by, review_status, effective_date, expiration_date)
    select 1, sg.student, repeat('a', 64), (select id from people limit 1), p_status, p_from, p_to from student_guardians sg
     where sg.student = current_setting('t.ava')::uuid and sg.pickup and sg.active limit 1;
  insert into court_order_effects (court_order, guardian, permission, effect) select o.id, current_setting('t.mom')::uuid, p_perm, p_effect from court_orders o;
end $$;
-- (the settings the two helpers read)
select set_config('t.ava', :'AVA', false), set_config('t.mom', :'mom', false) \g /dev/null
create function pg_temp.lands(p_list text) returns boolean language sql as $$
  select _pickup_lists(current_setting('t.ava')::uuid, current_date) -> p_list ? (select full_name from guardians where id = current_setting('t.mom')::uuid)
$$;
select pg_temp.an_order('reviewed', 'authorized_pickup', 'deny', current_date - 5);
select t_ok(not (:R -> 'pickup_adults' ? :'momname') and :R -> 'pickup_not_allowed' ? :'momname', 'A reviewed denial takes the adult off the reunification list and names them as not allowed');
select t_ok(not (:B -> 'pickup_adults' ? :'momname') and :B -> 'pickup_not_allowed' ? :'momname', 'and off the bus rider''s record');
select t_ok((select pickup from student_guardians where student = :'AVA' and guardian = :'mom'), 'The box the campus ticked is unchanged: the order is read, nothing is rewritten');
update student_guardians set pickup = false where student = :'AVA' and guardian = :'mom';
select t_ok(pg_temp.lands('pickup_not_allowed'), 'An adult an order bars is named even with the box unticked');
update student_guardians set pickup = true where student = :'AVA' and guardian = :'mom';
select pg_temp.an_order('uploaded', 'authorized_pickup', 'deny');
select t_ok(pg_temp.lands('pickup_ask_first') and not pg_temp.lands('pickup_adults') and not pg_temp.lands('pickup_not_allowed'), 'An order nobody has reviewed says ask first');
select pg_temp.an_order('reviewed', 'physical_possession', 'limit');
select t_ok(pg_temp.lands('pickup_ask_first'), 'So does a limit');
select pg_temp.an_order('reviewed', 'authorized_pickup', 'deny', current_date + 3);
select t_ok(pg_temp.lands('pickup_ask_first'), 'and a denial that starts on a later day');
select pg_temp.an_order('reviewed', 'contact_restrictions', 'deny');
select t_ok(pg_temp.lands('pickup_not_allowed'), 'No contact means no pickup');
select pg_temp.an_order('reviewed', 'authorized_pickup', 'deny', null, current_date - 1);
select t_ok(pg_temp.lands('pickup_adults'), 'An order that has ended holds no one');
select pg_temp.an_order('superseded', 'authorized_pickup', 'deny');
select t_ok(pg_temp.lands('pickup_adults'), 'nor does one a later order replaced');
select pg_temp.an_order('reviewed', 'view_education_records', 'deny');
select t_ok(pg_temp.lands('pickup_adults'), 'nor one about something else');
select t_ok(not has_function_privilege('authenticated', '_pickup_lists(uuid,date)', 'execute') and not has_function_privilege('authenticated', '_pickup_hold(uuid,uuid,date)', 'execute'),
            'No screen can ask these directly');
