-- The iPhone app does the work itself (0227): demo people once each, my work orders, one work order's card.
-- Run: core/tests/run.sh core/tests/app_native.test.sql
\set OWEN '00000000-0000-0000-0000-000000000004'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set CARL '00000000-0000-0000-0000-000000000007'
\set SAM  '00000000-0000-0000-0000-000000000008'
\set TESS '00000000-0000-0000-0000-000000000013'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into org_stacks (org_id, stack_id) values ('a0000000-0000-0000-0000-000000000001', 'facilities') on conflict do nothing;

insert into records (kind, key, name, data) values
  ('location', 'T-HS', 'Test High', '{"lat": 29.6197, "lng": -95.6336}'),
  ('location', 'WH-MAIN', 'Central warehouse', '{}'),
  ('asset', 'T-RTU', 'Rooftop unit 3', '{}'),
  ('item', 'T-BELT', 'V-belt A42', '{}'),
  ('item', 'T-NONE', 'Out of stock part', '{}');
insert into inventory (item, location, on_hand, unit_cost) values
  (t_rec('item', 'T-BELT'), t_rec('location', 'WH-MAIN'), 10, 9.75),
  (t_rec('item', 'T-NONE'), t_rec('location', 'WH-MAIN'), 0, 5);
insert into work_orders (id, title, detail, location, asset, room, priority, status, assigned_to, due_at) values
  ('WO-N1', 'Room too warm', 'Short cycling', t_rec('location', 'T-HS'), t_rec('asset', 'T-RTU'), 'Room 118', 'High', 'Dispatched', :'CARL', now() + interval '4 hours'),
  ('WO-N2', 'Door closer broken', null, null, null, null, 'Low', 'Open', null, now() + interval '3 days'),
  ('WO-N3', 'Old one', null, null, null, null, 'Low', 'Completed', :'CARL', now() - interval '30 days'),
  ('WO-N4', 'Someone else''s', null, null, null, null, 'Medium', 'Dispatched', :'SAM', now() + interval '1 day');
update work_orders set completed_at = now() - interval '30 days' where id = 'WO-N3';

-- ===== A technician sees his own work orders, with the campus's map point, and nothing waiting to assign =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_allowed(my_work_orders()), 'A technician can read his work orders');
select t_ok((select array_agg(x ->> 'id') from jsonb_array_elements(my_work_orders() -> 'mine') x) = array['WO-N1'],
            'His list has his open work order, not someone else''s and not one closed a month ago');
select t_ok((my_work_orders() -> 'mine' -> 0 -> 'campus' ->> 'lat')::numeric = 29.6197
            and (my_work_orders() -> 'mine' -> 0 -> 'campus' ->> 'name') = 'Test High', 'The campus comes with its map point, for directions');
select t_ok((my_work_orders() -> 'mine' -> 0 ->> 'may_update')::boolean and not (my_work_orders() -> 'mine' -> 0 ->> 'may_assign')::boolean,
            'He may update it but not reassign it');
select t_ok(not (my_work_orders() ->> 'may_assign')::boolean and jsonb_array_length(my_work_orders() -> 'waiting') = 0
            and jsonb_array_length(my_work_orders() -> 'team') = 0, 'A technician is not shown the work waiting for a manager');
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'facilities.mine' and x ->> 'key' = 'WO-N1'),
            'His work order is on "waiting on you"');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'facilities.mine' and x ->> 'key' in ('WO-N3', 'WO-N4')),
            'A closed one and someone else''s are not');

-- His card: the parts in stock he may issue, none that are out
select t_ok(t_allowed(work_order_card('WO-N1')), 'He can open the card');
select t_ok((work_order_card('WO-N1') -> 'asset' ->> 'name') = 'Rooftop unit 3' and (work_order_card('WO-N1') ->> 'room') = 'Room 118',
            'The card names the equipment and the room');
select t_ok((work_order_card('WO-N1') ->> 'may_issue_parts')::boolean
            and (select array_agg(x ->> 'item') from jsonb_array_elements(work_order_card('WO-N1') -> 'stock') x) = array['T-BELT'],
            'Facilities staff may issue parts, and only parts in stock are offered');
select t_ok(t_allowed(issue_part('WO-N1', 'T-BELT', 'WH-MAIN', 1)), 'He issues a belt with the stack''s own function');
select t_ok((work_order_card('WO-N1') -> 'parts' -> 0 ->> 'name') = 'V-belt A42', 'and the card shows it used');
select t_ok(not (work_order_card('WO-N4') ->> 'may_update')::boolean, 'He may read someone else''s work order but not change it');
select t_ok(not t_allowed(update_work_order('WO-N4', 'In progress')), 'and the stack''s own check agrees');
select t_ok(t_allowed(update_work_order('WO-N1', 'Completed', null, 'Replaced the belt')), 'He closes his own work order');
select t_ok(not (work_order_card('WO-N1') ->> 'may_update')::boolean and jsonb_array_length(work_order_card('WO-N1') -> 'stock') = 0,
            'A completed work order offers nothing more to change');
select t_ok((my_work_orders() -> 'mine' -> 0 ->> 'status') = 'Completed', 'One he just closed stays on his list for the week');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'facilities.mine'), 'and leaves "waiting on you"');
select t_ok(not t_allowed(work_order_card('WO-NONE')), 'A work order that does not exist is a plain refusal');

-- ===== A manager sees the work nobody has, and who can take it =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((my_work_orders() ->> 'may_assign')::boolean, 'A manager may assign');
select t_ok(exists (select 1 from jsonb_array_elements(my_work_orders() -> 'waiting') x where x ->> 'id' = 'WO-N2'), 'He sees the open work order nobody has');
select t_ok(exists (select 1 from jsonb_array_elements(my_work_orders() -> 'team') x where (x ->> 'id')::uuid = :'CARL'::uuid), 'and the Maintenance staff he can give it to');
select t_ok((work_order_card('WO-N2') ->> 'may_assign')::boolean and jsonb_array_length(work_order_card('WO-N2') -> 'team') > 0, 'The card lets him assign it');
select set_config('request.jwt.claim.sub', :'OWEN', false);
select t_ok((my_work_orders() ->> 'may_assign')::boolean, 'The chief over Maintenance may too');

-- ===== Someone outside Facilities reads a work order but changes nothing and issues nothing =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(jsonb_array_length(my_work_orders() -> 'mine') = 0 and jsonb_array_length(my_work_orders() -> 'waiting') = 0, 'The AP manager has no work orders');
select t_ok(not (work_order_card('WO-N2') ->> 'may_update')::boolean and not (work_order_card('WO-N2') ->> 'may_issue_parts')::boolean
            and jsonb_array_length(work_order_card('WO-N2') -> 'stock') = 0, 'and may change nothing on one');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', false);
select t_ok(not t_allowed(my_work_orders()) and not t_allowed(work_order_card('WO-N2')), 'The System Architect reads no records');
reset role;

-- ===== With the Work Order Stack off, the phone has no work order list =====
delete from org_stacks where org_id = 'a0000000-0000-0000-0000-000000000001' and stack_id = 'facilities';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(not t_allowed(my_work_orders()), 'A district without the Work Order Stack gets a plain no');
reset role;

-- ===== The demo list: each demo person once, only from the demo district, and only to a signed-in visitor =====
select t_ok(jsonb_array_length(demo_people()) = 0, 'With no demo district loaded, nobody is listed');
select t_ok(not has_function_privilege('anon', 'demo_people()', 'execute'), 'Someone with no session at all cannot list them');
select t_ok(not (select prosecdef from pg_proc where proname = 'demo_people'),
            'It reads the demo list as the visitor, so nothing crosses the org wall');
-- Each person once, named by their own job title, even when they have several logins
insert into demo_personas (key, label, description, person, sort, stack, role_label) values
  ('t_req', 'Business and Finance Stack', 'Requests purchases', :'MIKE', 1, 'business_office', 'Campus requester'),
  ('t_tech', 'Work Order Stack', 'Works orders', :'MIKE', 2, 'work_orders', (select title from people where id = :'MIKE')),
  ('t_core', 'Core Stack', 'Accounts', :'OWEN', 0, 'core', 'System Architect');
select t_ok((select person_title from demo_personas where key = 't_req') = (select title from people where id = :'MIKE'),
            'A login keeps its person''s job title beside it');
select t_ok(jsonb_array_length(demo_people()) = 1, 'A person with two logins is listed once, and the Core login is not listed');
select t_ok((demo_people() -> 0 ->> 'key') = 't_tech' and (demo_people() -> 0 ->> 'area') = 'Work Order Stack',
            'The login that matches their own title is the one used');
delete from demo_personas where key like 't\_%';
select t_ok(not has_function_privilege('authenticated', '_work_order_json(work_orders, uuid, boolean)', 'execute')
            and not has_function_privilege('authenticated', 'facilities_mine_todo(jsonb)', 'execute'), 'The helpers cannot be called from a browser');
