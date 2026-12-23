-- Work Order by itself (0510): a district with no other stack brings its old work orders, counts its own parts and
-- closes a job. Run: core/tests/run.sh stacks/facilities/tests/work_orders_alone.test.sql
\i stacks/tests/alone.sql
set role authenticated;
select pg_temp.district('work_orders');

-- ----- The first win: report a leak, close it -----
select create_work_order('Leak under the sink', null, 'NES', null, 'High') ->> 'id' as wo \gset
select t_ok(pg_temp.no(update_work_order(:'wo', 'Completed')) like 'Add a note%', 'A job closes only with a note');
select t_ok(t_allowed(update_work_order(:'wo', 'Completed', null, 'Replaced the trap')), 'The Director closes it');

-- ----- Old work orders, in the words of other programs -----
select pg_temp.loaded('work_orders', '[
  {"old_number":"18204","title":"Room 118 too warm","opened_on":"2026-10-02 07:40","location":"northside elementary","status":"New","priority":"Urgent","category":"hvac","assigned_to":"Sam Poe"},
  {"old_number":"18205","title":"Paint the hall","opened_on":"10/05/2026","location":"NES","status":"Waiting for parts","priority":"Routine","category":"Painting","assigned_to":"Old Tech","due_on":"2026-10-20"},
  {"old_number":"17001","title":"Broken window","opened_on":"2025-03-01","location":"NES","status":"Closed","completed_on":"2025-03-04","what_was_done":"New glass","cost":"212.50","assigned_to":"Old Tech"},
  {"old_number":"17002","title":"Asked twice","opened_on":"2025-03-01","status":"Canceled"}]') as l \gset
select t_ok(:'l' = 'Committed', 'Open, waiting, finished and canceled work loads from one sheet: ' || :'l');
select t_ok((select status = 'Dispatched' and priority = 'Emergency' and category = 'HVAC' and assigned_to = pg_temp.person('sam@smalltown-isd.example') and created_at < now() - interval '30 days' and due_at > now()
               from work_orders where old_number = '18204'), 'Their words are read as ours, it keeps the day it was opened, and its deadline starts today');
select t_ok((select status = 'On hold' and priority = 'Medium' and category = 'General' and detail ~ 'Painting' and detail ~ 'Old Tech' and detail ~ 'Was due' and assigned_to is null from work_orders where old_number = '18205'), 'What does not fit is kept in the details');
select t_ok((select status = 'Completed' and note = 'New glass' and estimated_cost = 212.50 and completed_at::date between '2025-03-04' and '2025-03-05' from work_orders where old_number = '17001'), 'History keeps its day, its note and its cost');
select t_ok(not exists (select 1 from work_orders where old_number = '17002'), 'Canceled work is left out');
reset role;
select t_ok((select count(*) from events where org_id = (select id from organizations where slug = 'smalltown-isd') and name like 'facilities.work_order.%') = 2, 'Loading old work tells no one: only the job done here was announced');
set role authenticated;
select t_ok(pg_temp.said('work_orders', '[{"old_number":"18205","title":"Paint the hall","opened_on":"2026-10-05","status":"Complete","completed_on":"2026-12-20","what_was_done":"Painted"},{"old_number":"17001","title":"x","opened_on":"2025-03-01","status":"Open"}]')
             ~ '18205 closed as WO-.*17001 is already here', 'Loading again closes what has since been finished, and never reopens or doubles one');
select t_ok(pg_temp.loaded('work_orders', '[{"old_number":"1","title":"x","opened_on":"2026-10-05","location":"Southside"}]') = 'There is no school or building called "Southside". Load it on Schools and buildings first, or use its key.', 'An unknown school is named');
select t_ok(pg_temp.loaded('work_orders', '[{"old_number":"1","title":"x","opened_on":"2026-10-05","status":"Purple"}]') like 'Status "Purple" is not one we know%', 'and so is a status nobody can read');
select t_ok(pg_temp.loaded('work_orders', '[{"old_number":"1","title":"x","opened_on":"2026-10-05","status":"Closed"}]') like '%give the day it was completed%', 'Finished work needs its day');

-- ----- Parts, with no Purchasing -----
select t_ok(parts_desk() = '{"kept_by":"Maintenance","may":true}', 'Maintenance keeps the shelf');
select t_ok(pg_temp.loaded('inventory', '[{"item_key":"P-1","location_key":"NES","on_hand":"5","reorder_point":"4","unit_cost":"12.50"}]') = 'Part P-1 is not on the list yet. Give its name too.', 'A new part needs a name');
select t_ok(pg_temp.loaded('inventory', '[{"item_key":"P-1","item_name":"Filter","location_key":"Northside Elementary","on_hand":"5","reorder_point":"4","unit_cost":"12.50"}]') = 'Committed', 'With one, the count loads');
select t_ok(t_allowed(count_part('P-2', 'Belt', 'NES', 2)), 'A part is counted on the screen too');
select create_work_order('No heat', null, 'NES') ->> 'id' as wo \gset
select t_ok(pg_temp.no(issue_part(:'wo', 'P-1', null, 6)) = 'Only 5 on hand.' and pg_temp.no(issue_part(:'wo', 'P-1', null, -1)) is not null, 'No more than the shelf has, and never a negative number');
select issue_part(:'wo', 'P-1', 'WH-MAIN', 2) as p \gset
select t_ok((:'p'::jsonb ->> 'left')::numeric = 3 and (:'p'::jsonb ->> 'reorder')::boolean and (select on_hand from inventory where item = t_rec('item', 'P-1')) = 3, 'The part comes off the shelf once, with no Purchasing to hear of it');
select t_ok((select parts_cost from work_order_costs where work_order = :'wo') = 25, 'and its cost is on the job');

select t_ok(pg_temp.loaded('inspection_points', '[{"template":"Extinguisher","location_key":"NES","area":"B hall"}]') like 'That is not one of the checklists. Use one of: aed,%', 'A wrong checklist name lists the right ones');
select t_ok(pg_temp.loaded('inspection_points', '[{"template":"Fire extinguisher","location_key":"NES","area":"B hall"}]') = 'Committed', 'and a checklist''s name works as well as its id');

-- ----- Who may -----
select pg_temp.in_('sam@smalltown-isd.example');
select t_ok(t_allowed(count_part('P-2', null, 'NES', 3)), 'A Specialist counts parts');
select t_ok(pg_temp.loaded('work_orders', '[{"old_number":"2","title":"x","opened_on":"2026-10-05"}]') = 'Loading work orders is for a Maintenance Manager or above.', 'but does not load old work');
select t_ok((select count(*) from work_order_card(:'wo') c, jsonb_array_elements(c -> 'stock') s) = 2, 'The phone''s card lists what is on the shelf');
select pg_temp.in_('cal@smalltown-isd.example');
select t_ok(pg_temp.no(count_part('P-2', null, 'NES', 9)) is not null, 'A Clerk does not change the count');

-- ----- When Purchasing is turned on, the warehouse is theirs -----
reset role;
insert into org_stacks (org_id, stack_id) select id, 'procurement' from organizations where slug = 'smalltown-isd';
set role authenticated;
select pg_temp.in_('sam@smalltown-isd.example');
select t_ok(parts_desk() = '{"kept_by":"Purchasing","may":false}' and pg_temp.no(count_part('P-2', null, 'NES', 9)) is not null, 'Purchasing takes the counting back when it is turned on');
