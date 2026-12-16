-- Demo district data (synthetic). Load after supabase/seed/demo.sql; never run in a real district.
-- Applied to the dev project on 2026-11-28 as migration 20261128184342_it_stack_demo_seed.

do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  b timestamptz;
  fy int;
  dir uuid := 'd0000000-0000-0000-0000-000000000014';
  net uuid := 'd0000000-0000-0000-0000-000000000015';
  fld uuid := 'd0000000-0000-0000-0000-000000000016';
  pur uuid := 'd0000000-0000-0000-0000-000000000017';
  hdk uuid := 'd0000000-0000-0000-0000-000000000018';
  cto uuid := 'd0000000-0000-0000-0000-000000000019';
  pm uuid := 'd0000000-0000-0000-0000-000000000005';
  depot uuid; v_tech uuid; v_print uuid; c_tech uuid; a_tech uuid;
  r record; tid text; rid text; poid text; it uuid; dv uuid; loc uuid;
begin
  -- Once only: running the seed again leaves the IT data as it is
  if exists (select 1 from records where org_id = t and kind = 'location' and key = 'IT-DEPOT') then
    -- A demo loaded before campus addresses (0233) gets them on the next load. An address someone has set stays.
    update records set data = data || jsonb_build_object('address', x.a) from (values
      ('RBE', '1200 Riverbend Way, Sugar Land, TX 77479'), ('LMS', '4500 Lakeview Crossing, Sugar Land, TX 77479'),
      ('FHS', '2700 Founders Parkway, Sugar Land, TX 77479'), ('CCE', '830 Cypress Creek Trail, Missouri City, TX 77459'),
      ('OPM', '1515 Oak Park Drive, Stafford, TX 77477'), ('PGE', '6100 Pecan Grove Lane, Richmond, TX 77406'),
      ('WH-MAIN', '300 Warehouse Road, Sugar Land, TX 77478'), ('IT-DEPOT', '310 Warehouse Road, Sugar Land, TX 77478')) x(k, a)
     where records.org_id = t and records.kind = 'location' and records.key = x.k
       and nullif(btrim(coalesce(records.data ->> 'address', '')), '') is null;
    return;
  end if;
  perform set_config('k12.org', t::text, true);
  perform set_config('k12.cloning', 'on', true);
  select seeded_at - interval '3 days' into b from organizations where id = t;
  select max(fiscal_year) into fy from budget_lines where org_id = t;

  -- The IT stack is set live by migration 0106, not here: demo data never changes the catalog.

  -- people and the department
  insert into people (id, full_name, title, level, active, email, demo, org_id, employee_id) values
    (cto, 'Demo Technology Chief', 'Chief Technology Officer', 4, true, 'cto@demo.k12stack.org', true, t, 'DEMO-0025'),
    (dir, 'Demo IT Director', 'Director of Technology', 3, true, 'itdirector@demo.k12stack.org', true, t, 'DEMO-0020'),
    (net, 'Demo Network Technician', 'Network Technician', 2, true, 'network@demo.k12stack.org', true, t, 'DEMO-0021'),
    (fld, 'Demo Field Technician', 'Field Technician', 2, true, 'fieldtech@demo.k12stack.org', true, t, 'DEMO-0022'),
    (pur, 'Demo IT Purchaser', 'Technology Purchasing Specialist', 2, true, 'itbuyer@demo.k12stack.org', true, t, 'DEMO-0023'),
    (hdk, 'Demo Help Desk Clerk', 'Help Desk Clerk', 2, true, 'helpdesk@demo.k12stack.org', true, t, 'DEMO-0024')
  on conflict (id) do nothing;
  update org_units set head_person = cto where org_id = t and id = 'cto';
  insert into org_units (org_id, id, name, kind, reports_to, head_person) values (t, 'technology', 'Information Technology', 'department', 'cto', dir)
    on conflict (org_id, id) do update set head_person = excluded.head_person;
  insert into department_stacks (org_id, department_id, stack_id) values (t, 'technology', 'technology') on conflict do nothing;
  insert into org_stacks (org_id, stack_id) values (t, 'technology') on conflict do nothing;
  insert into role_assignments (org_id, person_id, department_id, role, supervisor) values
    (t, dir, 'technology', 'Director', cto),
    (t, net, 'technology', 'Specialist', dir),
    (t, fld, 'technology', 'Specialist', dir),
    (t, pur, 'technology', 'Specialist', dir),
    (t, hdk, 'technology', 'Clerk', dir)
  on conflict (person_id, department_id) do nothing;
  insert into authority_rules (org_id, action, role_min, department, note)
    select t, 'technology.requisition.approve', 'Director', 'technology', 'IT Director approves the department''s purchases before Finance'
    where not exists (select 1 from authority_rules where org_id = t and action = 'technology.requisition.approve');

  -- role defaults
  insert into role_capabilities (org_id, base, capability)
  select t, x.base, x.cap from (values
    ('Clerk','technology.ticket.view'), ('Clerk','technology.ticket.create'), ('Clerk','technology.ticket.assign'),
    ('Specialist','technology.ticket.view'), ('Specialist','technology.ticket.create'), ('Specialist','technology.ticket.work'), ('Specialist','technology.ticket.close'),
    ('Specialist','technology.supply.use'), ('Specialist','technology.purchase.receive'), ('Specialist','technology.requisition.submit'),
    ('Manager','technology.ticket.view'), ('Manager','technology.ticket.create'), ('Manager','technology.ticket.assign'), ('Manager','technology.ticket.work'),
    ('Manager','technology.ticket.close'), ('Manager','technology.supply.use'), ('Manager','technology.inventory.adjust'), ('Manager','technology.device.manage'),
    ('Manager','technology.purchase.receive'), ('Manager','technology.requisition.submit'), ('Manager','technology.location.view'), ('Manager','technology.reports.view'),
    ('Assistant Director','technology.ticket.view'), ('Assistant Director','technology.ticket.create'), ('Assistant Director','technology.ticket.assign'),
    ('Assistant Director','technology.ticket.work'), ('Assistant Director','technology.ticket.close'), ('Assistant Director','technology.supply.use'),
    ('Assistant Director','technology.inventory.adjust'), ('Assistant Director','technology.device.manage'), ('Assistant Director','technology.purchase.receive'),
    ('Assistant Director','technology.requisition.submit'), ('Assistant Director','technology.requisition.approve'), ('Assistant Director','technology.location.view'),
    ('Assistant Director','technology.reports.view'), ('Assistant Director','technology.team.manage')) x(base, cap)
  on conflict do nothing;
  insert into role_capabilities (org_id, base, capability) select t, 'Director', key from capabilities where app_id = 'technology' on conflict do nothing;
  insert into person_capabilities (org_id, person_id, capability, effect, reason, granted_by, granted_at)
    values (t, pur, 'technology.purchase.place', 'grant', 'Places the department''s orders with vendors.', dir, b - interval '60 days')
    on conflict do nothing;

  -- settings
  insert into settings (org_id, key, value, basis, category, label, value_type, owner) values
    (t, 'it_response_hours', '{"Critical":4,"High":8,"Medium":24,"Low":72}', 'District service levels for IT tickets, by priority.', 'Technology', 'IT response time by priority (hours)', 'object', 'department:technology'),
    (t, 'it_categories', '["Device","Network","Account and access","Software","Classroom AV","Printing"]', 'District practice.', 'Technology', 'IT ticket categories', 'list', 'department:technology'),
    (t, 'it_nearby_miles', '2', 'District practice: how far to look for other open tickets near a technician.', 'Technology', 'Nearby ticket radius (miles)', 'number', 'department:technology'),
    (t, 'it_labor_rate', '32', 'Used for job cost when a person has no approved hourly rate in HR.', 'Technology', 'Default IT labor rate ($ per hour)', 'number', 'department:technology')
  on conflict (org_id, key) do nothing;
  update settings set value = value || '{"technology":"technology"}' where org_id = t and key = 'departments';

  -- campus map points and street addresses (synthetic: made-up streets in the Houston area that no map lists; Maps goes
  -- to the point, the address labels it). The same addresses are in the once-only guard above: keep the two lists alike.
  update records set data = data || x.pt from (values
    ('RBE', '{"lat":29.6012,"lng":-95.6205,"address":"1200 Riverbend Way, Sugar Land, TX 77479"}'::jsonb),
    ('LMS', '{"lat":29.5885,"lng":-95.6460,"address":"4500 Lakeview Crossing, Sugar Land, TX 77479"}'),
    ('FHS', '{"lat":29.6197,"lng":-95.6336,"address":"2700 Founders Parkway, Sugar Land, TX 77479"}'),
    ('CCE', '{"lat":29.5701,"lng":-95.6022,"address":"830 Cypress Creek Trail, Missouri City, TX 77459"}'),
    ('OPM', '{"lat":29.6355,"lng":-95.6018,"address":"1515 Oak Park Drive, Stafford, TX 77477"}'),
    ('PGE', '{"lat":29.5559,"lng":-95.6512,"address":"6100 Pecan Grove Lane, Richmond, TX 77406"}'),
    ('WH-MAIN', '{"lat":29.6100,"lng":-95.6100,"address":"300 Warehouse Road, Sugar Land, TX 77478"}')) x(k, pt)
  where records.org_id = t and records.kind = 'location' and records.key = x.k;
  insert into records (org_id, kind, key, name, data, owner_stack) values
    (t, 'location', 'IT-DEPOT', 'Technology depot (demo)', '{"lat":29.6106,"lng":-95.6093,"address":"310 Warehouse Road, Sugar Land, TX 77478"}', 'technology') returning id into depot;

  -- vendors, contract, account, budget
  insert into records (org_id, kind, key, name, data, owner_stack) values (t, 'vendor', 'V-TECH', 'Lone Star Technology Supply (demo)', '{}', 'procurement') returning id into v_tech;
  insert into records (org_id, kind, key, name, data, owner_stack) values (t, 'vendor', 'V-PRINT', 'Gulf Coast Print Supply (demo)', '{}', 'procurement') returning id into v_print;
  insert into vendor_profiles (org_id, vendor, w9_on_file, ciq_on_file, basis, exempt) values
    (t, v_tech, true, true, 'DIR cooperative contract', false), (t, v_print, true, false, 'Quotes', false);
  insert into records (org_id, kind, key, name, data, owner_stack) values (t, 'contract', 'C-DIR-TECH', 'Technology accessories and peripherals (DIR) (demo)', '{}', 'procurement') returning id into c_tech;
  insert into contract_terms (org_id, contract, vendor, what, method, nte, spent_before, starts, ends, board_action) values
    (t, c_tech, v_tech, 'Technology accessories and peripherals', 'Cooperative contract (DIR)', 120000, 41500, (b - interval '300 days')::date, (b + interval '200 days')::date, 'MIN-DEMO item 14');
  insert into records (org_id, kind, key, name, data, owner_stack) values (t, 'account_code', 'TECH', '199-53-6399.00-999 Technology supplies (demo)',
      '{"fasrg":{"fund":"199","function":"53","object":"6399","sub":"00","org":"999","pic":"99"}}', 'finance') returning id into a_tech;
  insert into budget_lines (org_id, account, fiscal_year, amount, is_grant) values (t, a_tech, fy, 48000, false);
  insert into ledger (org_id, account, fiscal_year, kind, amount, source, created_at) values
    (t, a_tech, fy, 'expense', 6240, 'INV-TECH-1 (demo)', b - interval '120 days'),
    (t, a_tech, fy, 'expense', 4380, 'INV-TECH-2 (demo)', b - interval '80 days'),
    (t, a_tech, fy, 'expense', 3910, 'INV-TECH-3 (demo)', b - interval '45 days'),
    (t, a_tech, fy, 'expense', 2370, 'INV-TECH-4 (demo)', b - interval '18 days');

  -- IT supplies in the depot
  for r in select * from (values
    ('T-CAT6-7', 'Cat6 patch cable, 7 ft', 'V-TECH', 26, 25, 150, 4.25),
    ('T-CAT6-3', 'Cat6 patch cable, 3 ft', 'V-TECH', 176, 60, 200, 2.80),
    ('T-CB-CHG', 'Chromebook charger, USB-C 45W', 'V-TECH', 33, 20, 60, 18.50),
    ('T-CB-SCR', 'Chromebook screen, 11.6 in', 'V-TECH', 9, 8, 24, 46.00),
    ('T-CB-KB', 'Chromebook keyboard assembly', 'V-TECH', 13, 10, 30, 38.00),
    ('T-HDMI', 'HDMI cable, 10 ft', 'V-TECH', 40, 15, 60, 7.90),
    ('T-RJ45', 'RJ45 connectors, box of 100', 'V-TECH', 5, 4, 10, 21.00),
    ('T-SFP', 'SFP+ transceiver, 10G', 'V-TECH', 4, 4, 12, 54.00),
    ('T-AP', 'Wireless access point, spare', 'V-TECH', 3, 2, 4, 420.00),
    ('T-TONER', 'Toner, HP 58A', 'V-PRINT', 5, 6, 12, 89.00)) x(k, n, v, oh, rp, rq, uc) loop
    insert into records (org_id, kind, key, name, data, owner_stack)
      values (t, 'item', r.k, r.n, jsonb_build_object('department', 'technology', 'vendor', r.v, 'account', 'TECH', 'unit', 'each'), 'procurement') returning id into it;
    insert into inventory (org_id, item, location, on_hand, reorder_point, reorder_qty, unit_cost) values (t, it, depot, r.oh, r.rp, r.rq, r.uc);
  end loop;

  -- devices
  for r in select * from (values
    ('CB-RBE-0412', 'Chromebook, Grade 4 cart B #12', 'Chromebook', 'RBE', 'Dell Chromebook 3110', 'Grade 4 cart B', 3.6, -0.6, 289, 310, 4),
    ('CB-RBE-0418', 'Chromebook, Grade 4 cart B #18', 'Chromebook', 'RBE', 'Dell Chromebook 3110', 'Grade 4 cart B', 3.6, -0.6, 289, 310, 4),
    ('CB-LMS-1102', 'Chromebook, 7th grade 1:1', 'Chromebook', 'LMS', 'Lenovo 100e Gen 4', 'Student 1:1', 2.4, 0.6, 279, 300, 4),
    ('CB-LMS-1107', 'Chromebook, 7th grade 1:1', 'Chromebook', 'LMS', 'Lenovo 100e Gen 4', 'Student 1:1', 2.4, 0.6, 279, 300, 4),
    ('CB-FHS-2201', 'Chromebook, 10th grade 1:1', 'Chromebook', 'FHS', 'HP Chromebook 11 G9', 'Student 1:1', 1.4, 1.6, 299, 320, 4),
    ('CB-CCE-0305', 'Chromebook, Grade 3 cart A #5', 'Chromebook', 'CCE', 'Dell Chromebook 3100', 'Grade 3 cart A', 4.8, -1.8, 259, 310, 4),
    ('CB-OPM-1440', 'Chromebook, 8th grade 1:1', 'Chromebook', 'OPM', 'Lenovo 100e Gen 4', 'Student 1:1', 2.4, 0.6, 279, 300, 4),
    ('CB-PGE-0611', 'Chromebook, Grade 2 cart C #11', 'Chromebook', 'PGE', 'HP Chromebook 11 G9', 'Grade 2 cart C', 0.5, 2.5, 299, 320, 4),
    ('LT-FHS-T214', 'Teacher laptop, Room 214', 'Laptop', 'FHS', 'Lenovo ThinkPad T14', 'Room 214 teacher', 2.1, 0.9, 1050, 1100, 5),
    ('LT-CCE-T201', 'Teacher laptop, Room 201', 'Laptop', 'CCE', 'Dell Latitude 3420', 'Room 201 teacher', 5.3, -2.3, 880, 1100, 5),
    ('PJ-LMS-118', 'Projector, Room 118', 'Classroom AV', 'LMS', 'Epson PowerLite 118', 'Room 118', 6.2, -3.2, 900, 950, 7),
    ('PJ-RBE-104', 'Projector, Room 104', 'Classroom AV', 'RBE', 'Epson BrightLink 735', 'Room 104', 4.1, -1.1, 1400, 1500, 7),
    ('DOC-PGE-101', 'Document camera, Room 101', 'Classroom AV', 'PGE', 'IPEVO V4K', 'Room 101', 3.0, -1.0, 110, 120, 5),
    ('AP-RBE-LIB', 'Wireless access point, Library', 'Network', 'RBE', 'Aruba AP-515', 'Library', 3.2, 1.8, 650, 700, 6),
    ('AP-FHS-GYM', 'Wireless access point, Gym', 'Network', 'FHS', 'Aruba AP-515', 'Gym', 3.2, 1.8, 650, 700, 6),
    ('AP-CCE-CAF', 'Wireless access point, Cafeteria', 'Network', 'CCE', 'Aruba AP-305', 'Cafeteria', 6.5, -1.5, 520, 700, 6),
    ('SW-FHS-IDF2', 'Network switch, IDF 2', 'Network', 'FHS', 'Aruba 2930F 48G', 'IDF 2', 5.0, 0.0, 4200, 4600, 7),
    ('SW-RBE-MDF', 'Network switch, MDF', 'Network', 'RBE', 'Aruba 2930F 48G', 'MDF', 5.0, 0.0, 4200, 4600, 7),
    ('PR-OPM-OFF', 'Printer, front office', 'Printing', 'OPM', 'HP LaserJet M404', 'Front office', 4.4, -1.4, 420, 450, 5),
    ('PR-LMS-LIB', 'Printer, library', 'Printing', 'LMS', 'HP LaserJet M404', 'Library', 2.0, 1.0, 420, 450, 5)) x(k, n, cat, l, model, asg, age, wty, cost, rep, life) loop
    insert into records (org_id, kind, key, name, data, owner_stack) values (t, 'device', r.k, r.n,
      jsonb_build_object('category', r.cat, 'location', r.l, 'model', r.model, 'serial', 'SN' || upper(substr(md5(r.k), 1, 9)), 'assigned', r.asg,
        'purchased', (b - make_interval(days => (r.age * 365)::int))::date, 'warranty_ends', (b + make_interval(days => (r.wty * 365)::int))::date,
        'cost', r.cost, 'replacement_cost', r.rep, 'life_years', r.life, 'status', 'In service'), 'technology');
  end loop;

  -- tickets: open work, then history (which also drives the usage numbers in recommendations)
  for r in select * from (values
    ('Library wireless drops every few minutes', 'Teachers report Chromebooks losing Wi-Fi in the library during testing practice.', 'Network', 'High', 'New', 'RBE', 'Library', 'AP-RBE-LIB', 'Library media specialist', null::uuid, 5, null::int),
    ('Room 104 projector won''t power on', 'Power light blinks orange, then nothing.', 'Classroom AV', 'Medium', 'New', 'RBE', 'Room 104', 'PJ-RBE-104', 'Room 104 teacher', null, 20, null),
    ('Chromebook screen cracked', 'Dropped from desk. Student is using a loaner.', 'Device', 'Medium', 'New', 'RBE', 'Room 112', 'CB-RBE-0412', 'Ms. Alvarez, Grade 4', null, 26, null),
    ('Gym access point offline', 'Scoreboard and PA tablet can''t connect for tonight''s game.', 'Network', 'Critical', 'In progress', 'FHS', 'Gym', 'AP-FHS-GYM', 'Athletics office', net, 3, null),
    ('IDF 2 patching after rack cleanup', 'Replace frayed patch cables and relabel ports.', 'Network', 'Medium', 'In progress', 'FHS', 'IDF 2', 'SW-FHS-IDF2', 'IT Director', net, 28, null),
    ('Teacher laptop won''t charge', 'Charging light off with two different chargers.', 'Device', 'Medium', 'Assigned', 'FHS', 'Room 214', 'LT-FHS-T214', 'Room 214 teacher', fld, 30, null),
    ('Smartboard pen not calibrating', 'Replacement pen tip ordered.', 'Classroom AV', 'Low', 'Waiting on parts', 'LMS', 'Room 118', 'PJ-LMS-118', 'Room 118 teacher', fld, 70, null),
    ('Chromebook keyboard keys missing', 'Three keys pulled off.', 'Device', 'Low', 'New', 'LMS', 'Room 205', 'CB-LMS-1107', 'Grade 7 science', null, 40, null),
    ('Front office printer jamming', 'Jams on every second page; office is printing attendance letters.', 'Printing', 'Medium', 'In progress', 'OPM', 'Front office', 'PR-OPM-OFF', 'Front office manager', fld, 50, null),
    ('New teacher needs account access', 'Starts Monday. Needs email, SIS gradebook and copier code.', 'Account and access', 'High', 'Waiting on requester', 'CCE', 'Room 201', null, 'Principal, Cypress Creek', net, 12, null),
    ('Cafeteria Wi-Fi slow at lunch', 'Point-of-sale tablets time out during lunch rush.', 'Network', 'Medium', 'New', 'CCE', 'Cafeteria', 'AP-CCE-CAF', 'Cafeteria manager', null, 8, null),
    ('Chromebook won''t boot', 'Shows "Chrome OS is missing or damaged".', 'Device', 'Medium', 'New', 'CCE', 'Room 103', 'CB-CCE-0305', 'Grade 3 teacher', null, 15, null),
    ('Document camera flickers', 'Image flickers on the projector.', 'Classroom AV', 'Low', 'New', 'PGE', 'Room 101', 'DOC-PGE-101', 'Room 101 teacher', null, 60, null),
    ('Rebuild MDF patching', 'Re-patched the MDF after the switch refresh.', 'Network', 'Medium', 'Resolved', 'RBE', 'MDF', 'SW-RBE-MDF', 'IT Director', net, 480, 240),
    ('Computer lab cable replacement', 'Replaced damaged drops in Lab 2.', 'Network', 'Medium', 'Resolved', 'LMS', 'Lab 2', null, 'Lab teacher', fld, 840, 150),
    ('Classroom drops cut during painting', 'Replaced patch cables cut by painters.', 'Network', 'High', 'Resolved', 'OPM', 'Wing B', null, 'Assistant principal', fld, 1320, 120),
    ('IDF patch audit', 'Audited and replaced patching in IDF 1.', 'Network', 'Low', 'Resolved', 'FHS', 'IDF 1', null, 'IT Director', net, 1680, 180),
    ('Chromebook screen replacement', 'Replaced cracked screen.', 'Device', 'Medium', 'Resolved', 'CCE', 'Room 103', 'CB-CCE-0305', 'Grade 3 teacher', fld, 3600, 35),
    ('Chromebook keyboard replacement', 'Replaced keyboard after spill.', 'Device', 'Medium', 'Resolved', 'CCE', 'Room 103', 'CB-CCE-0305', 'Grade 3 teacher', fld, 1440, 40),
    ('Chromebook charger missing', 'Issued a new charger.', 'Device', 'Low', 'Resolved', 'RBE', 'Room 110', 'CB-RBE-0418', 'Grade 4 teacher', fld, 290, 15),
    ('Projector lamp warning', 'Reset lamp timer and cleaned the filter.', 'Classroom AV', 'Low', 'Resolved', 'LMS', 'Room 118', 'PJ-LMS-118', 'Room 118 teacher', fld, 600, 45)
    ) x(title, detail, cat, prio, st, l, room, dev, req, asg, hrs_ago, mins) loop
    loc := (select id from records where org_id = t and kind = 'location' and key = r.l);
    dv := (select id from records where org_id = t and kind = 'device' and key = r.dev);
    insert into it_tickets (org_id, title, detail, category, priority, status, location, room, device, requester, assigned_to, channel, created_by, created_at, due_at, resolved_at, resolution)
      values (t, r.title, r.detail, r.cat, r.prio, r.st, loc, r.room, dv, r.req, r.asg, 'Web form', hdk,
              b - make_interval(hours => r.hrs_ago),
              b - make_interval(hours => r.hrs_ago) + make_interval(hours => (('{"Critical":4,"High":8,"Medium":24,"Low":72}'::jsonb ->> r.prio)::int)),
              case when r.st = 'Resolved' then b - make_interval(hours => r.hrs_ago) + make_interval(hours => 6) end,
              case when r.st = 'Resolved' then r.detail end)
      returning id into tid;
    if r.mins is not null then
      insert into it_time_entries (org_id, ticket, person_id, started_at, ended_at, minutes, rate, note)
        values (t, tid, r.asg, b - make_interval(hours => r.hrs_ago) + interval '2 hours', b - make_interval(hours => r.hrs_ago) + interval '2 hours' + make_interval(mins => r.mins), r.mins, 32, null);
    end if;
    -- supplies on the history tickets
    if r.title in ('Rebuild MDF patching') then
      insert into it_ticket_supplies (org_id, ticket, item, location, qty, unit_cost, used_by, used_at) values
        (t, tid, (select id from records where org_id = t and key = 'T-CAT6-7'), depot, 30, 4.25, r.asg, b - make_interval(hours => r.hrs_ago - 3)),
        (t, tid, (select id from records where org_id = t and key = 'T-CAT6-3'), depot, 24, 2.80, r.asg, b - make_interval(hours => r.hrs_ago - 3));
    elsif r.title = 'Computer lab cable replacement' then
      insert into it_ticket_supplies (org_id, ticket, item, location, qty, unit_cost, used_by, used_at) values
        (t, tid, (select id from records where org_id = t and key = 'T-CAT6-7'), depot, 25, 4.25, r.asg, b - make_interval(hours => r.hrs_ago - 3)),
        (t, tid, (select id from records where org_id = t and key = 'T-RJ45'), depot, 1, 21.00, r.asg, b - make_interval(hours => r.hrs_ago - 3));
    elsif r.title in ('Classroom drops cut during painting', 'IDF patch audit') then
      insert into it_ticket_supplies (org_id, ticket, item, location, qty, unit_cost, used_by, used_at) values
        (t, tid, (select id from records where org_id = t and key = 'T-CAT6-7'), depot, 20, 4.25, r.asg, b - make_interval(hours => r.hrs_ago - 3));
    elsif r.title = 'Chromebook screen replacement' then
      insert into it_ticket_supplies (org_id, ticket, item, location, qty, unit_cost, used_by, used_at) values
        (t, tid, (select id from records where org_id = t and key = 'T-CB-SCR'), depot, 1, 46.00, r.asg, b - make_interval(hours => r.hrs_ago - 3));
    elsif r.title = 'Chromebook keyboard replacement' then
      insert into it_ticket_supplies (org_id, ticket, item, location, qty, unit_cost, used_by, used_at) values
        (t, tid, (select id from records where org_id = t and key = 'T-CB-KB'), depot, 1, 38.00, r.asg, b - make_interval(hours => r.hrs_ago - 3));
    elsif r.title = 'Chromebook charger missing' then
      insert into it_ticket_supplies (org_id, ticket, item, location, qty, unit_cost, used_by, used_at) values
        (t, tid, (select id from records where org_id = t and key = 'T-CB-CHG'), depot, 1, 18.50, r.asg, b - make_interval(hours => r.hrs_ago - 1));
    elsif r.title = 'IDF 2 patching after rack cleanup' then
      insert into it_time_entries (org_id, ticket, person_id, started_at, ended_at, minutes, rate, note)
        values (t, tid, net, b - interval '26 hours', b - interval '24 hours', 120, 32, 'Removed old cables, labeled ports 1-24');
    elsif r.title = 'Front office printer jamming' then
      insert into it_time_entries (org_id, ticket, person_id, started_at, ended_at, minutes, rate, note)
        values (t, tid, fld, b - interval '30 hours', b - interval '29 hours', 55, 32, 'Cleaned rollers; still jamming. Pickup roller needed.');
    end if;
  end loop;

  -- purchasing examples at each stage
  -- 1) awaiting the IT Director (low toner)
  insert into requisitions (org_id, title, department, account, vendor, amount, status, note, requested_by, source, created_at)
    values (t, 'Restock: Toner, HP 58A x12', 'technology', a_tech, v_print, 1068, 'Awaiting department approval',
            'Drafted automatically when stock fell to 5 (reorder point 6).', fld, 'Auto reorder', b - interval '20 hours') returning id into rid;
  insert into requisition_lines (org_id, requisition, item, location, qty, unit_cost)
    values (t, rid, (select id from records where org_id = t and key = 'T-TONER'), depot, 12, 89);
  -- 2) approved by the IT Director, waiting for Finance
  insert into requisitions (org_id, title, department, account, vendor, amount, status, contract, note, requested_by, source, created_at, dept_approved_by, dept_approved_at, dept_note)
    values (t, 'Restock: SFP+ transceiver, 10G x12', 'technology', a_tech, v_tech, 648, 'Pending approval', c_tech,
            'Under contract (Cooperative contract (DIR)), board-approved MIN-DEMO item 14.', net, 'Auto reorder', b - interval '30 hours', dir, b - interval '6 hours', 'Needed for the summer switch refresh.') returning id into rid;
  insert into requisition_lines (org_id, requisition, item, location, qty, unit_cost)
    values (t, rid, (select id from records where org_id = t and key = 'T-SFP'), depot, 12, 54);
  -- 3) purchase order issued, waiting for the IT purchaser to place it
  insert into requisitions (org_id, title, department, account, vendor, amount, status, contract, note, requested_by, approved_by, source, created_at, dept_approved_by, dept_approved_at)
    values (t, 'Restock: HDMI cable, 10 ft x60', 'technology', a_tech, v_tech, 474, 'PO issued', c_tech,
            'Under contract (Cooperative contract (DIR)), board-approved MIN-DEMO item 14.', fld, pm, 'Requested', b - interval '3 days', dir, b - interval '2 days') returning id into rid;
  insert into requisition_lines (org_id, requisition, item, location, qty, unit_cost)
    values (t, rid, (select id from records where org_id = t and key = 'T-HDMI'), depot, 60, 7.90);
  insert into purchase_orders (org_id, requisition, department, account, vendor, contract, amount, status, issued_by, issued_at)
    values (t, rid, 'technology', a_tech, v_tech, c_tech, 474, 'Issued', pm, b - interval '1 day') returning id into poid;
  insert into ledger (org_id, account, fiscal_year, kind, amount, source, created_at) values (t, a_tech, fy, 'encumbrance', 474, poid, b - interval '1 day');

  -- the network technician is sharing their location at Founders High
  insert into staff_locations (org_id, person_id, sharing, sharing_until, lat, lng, accuracy_m, source, updated_at)
    values (t, net, true, b + interval '30 days', 29.6203, -95.6329, 12, 'device', b - interval '10 minutes')
    on conflict (person_id) do nothing;

end
$seed$;

-- Demo logins for the IT stack (again on every run: demo.sql resets the list)
insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
  ('it_director', 'Information Technology Stack', 'Approves the department''s purchases, sees the team map and manages the team''s access.', 'd0000000-0000-0000-0000-000000000014', 70, 'technology', 'Director of Technology', true),
  ('it_tech', 'Information Technology Stack', 'Works tickets in the field: time, supplies, location sharing and nearby tickets.', 'd0000000-0000-0000-0000-000000000016', 71, 'technology', 'Field Technician', false),
  ('it_network', 'Information Technology Stack', 'Network work orders. Shares location while on campus.', 'd0000000-0000-0000-0000-000000000015', 72, 'technology', 'Network Technician', false),
  ('it_purchaser', 'Information Technology Stack', 'Has IT purchasing rights: places approved orders and receives deliveries.', 'd0000000-0000-0000-0000-000000000017', 73, 'technology', 'IT Purchaser', false),
  ('it_helpdesk', 'Information Technology Stack', 'Opens and dispatches tickets. Can''t work them or use supplies.', 'd0000000-0000-0000-0000-000000000018', 74, 'technology', 'Help Desk Clerk', false),
  ('it_finance', 'Information Technology Stack', 'Purchasing in the Business Office: checks the request against contracts and procurement law and issues the purchase order.', 'd0000000-0000-0000-0000-000000000005', 75, 'technology', 'Purchasing Manager (Finance)', false),
  ('it_chief', 'Information Technology Stack', 'Oversees the department.', 'd0000000-0000-0000-0000-000000000019', 76, 'technology', 'Technology chief', false)
  on conflict (key) do nothing;
