-- Help desk and devices, repaired (0786), on the demo district: an open ticket is found however many came after it, by any word in it, its
-- replies or its fix; a tag already on file isn't replaced; a device is changed, moved, retired and put back, and the audit log says so.
-- Run: core/tests/run.sh stacks/technology/tests/tickets_devices_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('td' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('td' || key)::uuid, key from demo_personas where person is not null;
create function td_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('td' || p)::uuid::text, false) $$;
create function td_who(p text) returns uuid language sql security definer as $$ select person from demo_personas where key = p $$;
create function td_one(p text) returns text language plpgsql security definer as $$ declare v text; begin execute p into v; return v; end $$;
create function td_has(p jsonb, p_id text) returns boolean language sql as $$ select exists (select 1 from jsonb_array_elements(p -> 'rows') x where x ->> 'id' = p_id) $$;
-- An old ticket still open, then 1,200 newer ones, most of them resolved
insert into it_tickets (id, org_id, title, detail, category, priority, status, location, requester, requester_person, created_at, due_at, resolution)
  values ('IT-OLD', 'a0000000-0000-0000-0000-000000000001', 'Gym speaker hums', 'Only on rainy days', 'Device', 'Low', 'Waiting on parts',
          (select id from records where kind = 'location' and key = 'RBE' limit 1), 'Demo Teacher', td_who('campus_teacher'), now() - interval '300 days', now() - interval '297 days', null),
         ('IT-FIX', 'a0000000-0000-0000-0000-000000000001', 'Printer again', '100% jam', 'Printing', 'Low', 'Resolved', null, 'Demo Teacher', null, now() - interval '299 days', now(), 'Swapped the fuser');
insert into it_ticket_replies (ticket, person, from_it, body, org_id) values ('IT-OLD', td_who('campus_teacher'), false, 'It crackled at the assembly', 'a0000000-0000-0000-0000-000000000001');
insert into it_tickets (id, org_id, title, category, priority, status, requester, created_at, due_at)
  select 'IT-N' || g, 'a0000000-0000-0000-0000-000000000001', 'Newer ticket ' || g, 'Device', 'Medium', case when g % 4 = 0 then 'New' else 'Resolved' end, 'Demo', now() - make_interval(mins => g), now() + interval '1 day' from generate_series(1, 1200) g;
set role authenticated;

-- ===== Tickets =====
select td_as('it_director');
select t_ok(td_has(it_tickets_page('Open'), 'IT-OLD') and (it_tickets_page('Open') ->> 'total')::int > 300, 'The open list starts with what is due first, so an old open ticket is on its first page');
select t_ok((it_tickets_page('Open') ->> 'total')::int = td_one('select count(*) from it_tickets where status not in (''Resolved'', ''Closed'')')::int, 'and it counts every open one, as the Overview does');
select t_ok(jsonb_array_length(it_tickets_page('All', null, null, 50, 0) -> 'rows') = 50 and it_tickets_page('All', null, null, 50, 0) -> 'rows' -> 0 ->> 'id' <> it_tickets_page('All', null, null, 50, 50) -> 'rows' -> 0 ->> 'id', 'Lists come a page at a time');
select t_ok(td_has(it_tickets_page('Open', null, 'rainy'), 'IT-OLD') and td_has(it_tickets_page('Open', null, 'CRACKLED'), 'IT-OLD') and td_has(it_tickets_page('All', null, 'fuser'), 'IT-FIX'), 'Search reads the details, the replies and the fix');
select t_ok((it_tickets_page('All', null, '100% jam') ->> 'total')::int = 1 and (it_tickets_page('All', null, '%_%') ->> 'total')::int = 0, 'and a percent sign is a percent sign');
select t_ok(td_has(it_tickets_page('Past due'), 'IT-OLD') and not td_has(it_tickets_page('Past due'), 'IT-FIX') and td_has(it_tickets_page('Resolved', null, 'printer again'), 'IT-FIX'), 'Past due and Resolved hold what they say');
select td_as('campus_teacher');
select t_ok(td_has(it_tickets_page('Open'), 'IT-OLD') and not td_has(it_tickets_page('All', null, 'Newer ticket 4'), 'IT-N4'), 'A teacher finds the one they sent, and nobody else''s');

-- ===== Devices =====
select td_as('it_director');
select t_ok(t_allowed(save_device('CB-TD-1', 'Chromebook', 'Chromebook', 'RBE', 'Model A', 'SN-1', 'Cart 1', '2026-08-01', '2029-08-01', 250, 280, 5)), 'A device is added');
select t_ok(not t_allowed(save_device('cb-td-1', 'Another', 'Laptop', 'FHS', null, null, null, '2026-09-01')) and save_device('CB-TD-1', 'Another', 'Laptop', 'FHS') ->> 'reason' like 'CB-TD-1 is already on file: Chromebook, in service. Open it%',
  'A tag on file is refused, and says what it belongs to');
select t_ok(it_device('CB-TD-1') ->> 'serial' = 'SN-1' and it_device('CB-TD-1') ->> 'name' = 'Chromebook' and (it_device('cb-td-1') ->> 'may_change')::boolean, 'and nothing on it changed');
select t_ok(t_allowed(change_device('CB-TD-1', '{"location": "FHS", "assigned": "Room 12", "cost": "255.50", "serial": "SN-1"}')), 'It can be changed');
select t_ok(it_device('CB-TD-1') ->> 'location' = 'FHS' and it_device('CB-TD-1') ->> 'model' = 'Model A' and (it_device('CB-TD-1') ->> 'cost')::numeric = 255.5,
  'It is moved, and what was left out stays');
select t_ok(td_one($$select detail from audit_log where action = 'technology.device.change' order by at desc, id desc limit 1$$) like '%assigned: Room 12, was Cart 1%location: FHS, was RBE%', 'The audit log says what changed, from what');
select t_ok((change_device('CB-TD-1', '{"location": "FHS"}') ->> 'changed')::int = 0 and not t_allowed(change_device('CB-TD-1', '{"location": "NOWHERE"}')) and not t_allowed(change_device('CB-TD-1', '{"purchased": "soon"}'))
  and not t_allowed(change_device('CB-TD-1', '{"owner": "x"}')) and not t_allowed(change_device('CB-TD-1', '{"name": " "}')), 'A place, date or field that doesn''t exist is refused');
select t_ok(not t_allowed(change_device('CB-TD-1', '{"status": "Retired"}')) and t_allowed(change_device('CB-TD-1', '{"status": "Retired"}', 'Screen broken')), 'Retiring asks why');
select t_ok(it_device('CB-TD-1') ->> 'retired_why' = 'Screen broken', 'and keeps it');
select t_ok((equipment_search('CB-TD-1') ->> 'total')::int = 0 and (it_find_devices('CB-TD-1') ->> 'total')::int = 0 and (it_find_devices('CB-TD-1', 'Retired') ->> 'total')::int = 1, 'It leaves Equipment, and is found among the retired');
select t_ok(t_allowed(change_device('CB-TD-1', '{"status": "In service"}')), 'It is put back');
select t_ok(it_device('CB-TD-1') ->> 'retired_why' is null and (it_find_devices('sn-1') ->> 'total')::int >= 1, 'and the reason goes');
select t_ok(t_allowed(save_device('CB-TD-2', 'No date', 'Laptop', 'RBE')), 'One with no purchase date is added');
select t_ok((it_find_devices('CB-TD-2', 'No purchase date') ->> 'total')::int = 1, 'and has a list of its own');
reset role;
insert into checkouts (student, campus, device, out_on) select s.id, (select id from records where kind = 'location' and key = 'FHS' limit 1), (select id from records where kind = 'device' and key = 'CB-TD-1'), current_date from students s limit 1;
set role authenticated;
select t_ok(change_device('CB-TD-1', '{"status": "Retired"}', 'Old') ->> 'reason' like '%checked out to a student%', 'One a student has is taken back first');
select t_ok(import_rows('devices', '[{"asset_tag": "CB-TD-1", "name": "Chromebook", "location_key": "FHS", "assigned_to": "Cart 9"}]'::jsonb, true, 'td') is not null, 'The Devices sheet loads again');
select t_ok(it_device('CB-TD-1') ->> 'assigned' = 'Cart 9' and it_device('CB-TD-1') ->> 'serial' = 'SN-1',
  'and brings a tag on file up to date; its blank cells erase nothing');
select td_as('campus_teacher');
select t_ok(not t_allowed(change_device('CB-TD-1', '{"name": "Mine"}')) and not t_allowed(it_device('CB-TD-1')) and not t_allowed(it_find_devices('CB')), 'A teacher changes no device, and doesn''t browse them');
select t_ok(t_allowed(create_it_ticket('Cracked screen', null, 'Device', 'Medium', 'RBE', '104', 'CB-TD-1')), 'but names one on a ticket by its tag');
