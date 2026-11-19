-- Facilities stack tests (work orders, parts, assets). Run: core/tests/run.sh stacks/facilities/tests/facilities.test.sql
\set MIKE '00000000-0000-0000-0000-000000000006'
\set CARL '00000000-0000-0000-0000-000000000007'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set PAUL '00000000-0000-0000-0000-000000000010'
set role authenticated;

-- ----- Work orders -----
select set_config('request.jwt.claim.sub', :'MIKE', false);
select create_work_order('Room too warm', 'Room 118 reading 83°F at 7:10 AM', 'RBE', 'RTU-3', 'High',
                         'Building automation alarm', 'Sensor', :'TOM') as w \gset
select (:'w'::jsonb ->> 'id') as wo \gset
select t_ok((select status from work_orders where id = :'wo') = 'Dispatched', 'Assigning a work order dispatches it');
select t_ok(exists (select 1 from events where name = 'facilities.work_order.opened'), 'A new work order is announced');

select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(not t_allowed(update_work_order(:'wo', 'In progress')), 'Only the assignee or a manager can move a work order');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(update_work_order(:'wo', null, :'CARL')), 'A technician can''t reassign their work order');
select t_ok(t_allowed(update_work_order(:'wo', 'In progress', null, 'On site')), 'The assignee starts work');

-- ----- Parts: Facilities issues, Procurement takes it out of stock -----
select issue_part(:'wo', 'P-FILTER', 'WH-MAIN', 7) as p \gset
select t_ok(t_allowed(:'p'::jsonb) and (:'p'::jsonb ->> 'inventory') = 'Handled', 'Issuing a part is handled by Procurement right away');
select t_ok((select on_hand from inventory where item = t_rec('item','P-FILTER')) = 3, 'Stock goes down');
select t_ok(exists (select 1 from events where name = 'procurement.stock.low'), 'Falling to the reorder point announces low stock');
select t_ok((select string_agg(name, ' > ' order by depth desc) from event_trace((select max(id) from events where name = 'procurement.stock.low'))) = 'facilities.part.issued > procurement.stock.low', 'Low stock traces back to the part issued');
select t_ok((select parts_cost from work_order_costs where work_order = :'wo') = 87.50, 'The work order carries the parts cost');
select t_ok(not t_allowed(issue_part(:'wo', 'P-FILTER', 'WH-MAIN', 5)), 'You can''t issue more than is on hand');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(issue_part(:'wo', 'P-MOTOR', 'WH-MAIN', 1)), 'Only Facilities staff issue parts to work orders');

-- A handler that fails leaves the event in place and marks the inbox Failed
select set_config('request.jwt.claim.sub', :'TOM', false);
select publish('facilities.part.issued', jsonb_build_object('item', t_rec('item','P-MOTOR'), 'location', t_rec('location','RBE'), 'qty', 1)) as bad \gset
select t_ok((select status from event_inbox where event_id = :bad and stack = 'procurement') = 'Failed', 'A failed handler is marked Failed, not lost');
select t_ok((select note from event_inbox where event_id = :bad and stack = 'procurement') like '%not stocked%', 'The failure says why');

-- ----- Completing -----
select t_ok(t_allowed(update_work_order(:'wo', 'Completed', null, 'Replaced filters; unit cooling')), 'The assignee completes the work order');
select t_ok((select completed_at is not null from work_orders where id = :'wo'), 'Completion is time-stamped');
select t_ok(exists (select 1 from events where name = 'facilities.work_order.completed'), 'Completion is announced');
select t_ok(not t_allowed(issue_part(:'wo', 'P-MOTOR', 'WH-MAIN', 1)), 'No parts on a completed work order');

select set_config('request.jwt.claim.sub', :'MIKE', false);
select (create_work_order('Gym lights flickering', 'East bank', 'RBE', null, 'Low')) ->> 'id' as wo2 \gset
select t_ok((select status from work_orders where id = :'wo2') = 'Open', 'An unassigned work order is Open');
select t_ok(t_allowed(update_work_order(:'wo2', null, :'TOM')), 'The manager assigns it');
select t_ok((select status from work_orders where id = :'wo2') = 'Dispatched', 'Assigning dispatches it');

-- ----- Assets -----
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(not t_allowed(save_asset('RTU-3', 'Renamed')), 'A clerk can''t change an asset someone else entered');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok((select count(*) from work_orders) = 0 and (select count(*) from asset_details) = 0, 'A trustee can''t see work orders or assets');
select t_ok(not t_allowed(create_work_order('x')), 'A trustee can''t open work orders');
