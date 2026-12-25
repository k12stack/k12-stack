-- Demo district: work orders for a whole district (0360) and the asbestos and pest registers (0361), so each new screen has
-- something to show. Synthetic only; never run in a real district. Run after demo.sql, demo_campus.sql and demo_cleanliness.sql.
--   The teacher's emergency, with the updates and the messages; one of theirs that is done and can still be reopened.
--   Hours at made-up trade rates, a vendor's work with an invoice Finance approved, and one vendor job still out.
--   A truck and a campus stockroom, what moved to them, and a count that waits for a second person.
--   Asbestos at two schools (one check overdue), who is trained, a pest treatment planned and one done, and the notices.
-- Only adds rows. Safe to run again: each part looks for its own first.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; u uuid := 'd0000000-0000-0000-0000-0000000000b6';
  boss uuid := 'd0000000-0000-0000-0000-000000000006'; tech uuid := 'd0000000-0000-0000-0000-000000000009'; teacher uuid := 'd0000000-0000-0000-0000-000000000012';
  today date; a text; b text; c text; r jsonb; ap uuid; j uuid;
begin
  perform set_config('k12.org', t::text, true);
  if to_regclass('work_order_labor') is null or to_regclass('pest_treatments') is null then return; end if;
  if not exists (select 1 from people where org_id = t and id = teacher) or not exists (select 1 from records where org_id = t and kind = 'item' and key = 'P-FILTER') then
    raise notice 'Load demo.sql and demo_campus.sql first; skipping work orders.'; return; end if;
  today := (now() at time zone _tz())::date;
  if exists (select 1 from work_orders where org_id = t and client_ref = 'demo-wo-gas') then return; end if;
  insert into auth.users (id, is_anonymous) values (u, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  perform set_config('request.jwt.claim.sub', u::text, true);
  create function pg_temp.wo_as(p text) returns void language sql as $f$
    insert into demo_sessions (auth_user_id, persona, org_id) values ('d0000000-0000-0000-0000-0000000000b6', p, 'a0000000-0000-0000-0000-000000000001')
      on conflict (auth_user_id) do update set persona = excluded.persona $f$;
  create function pg_temp.good(p jsonb, p_what text) returns jsonb language plpgsql as $f$
    begin if not coalesce((p ->> 'allowed')::boolean, false) then raise exception 'Demo work orders, %: %', p_what, coalesce(p ->> 'reason', p::text); end if; return p; end $f$;
  -- made-up rates, only where the demo has none
  update settings set value = '38' where org_id = t and key = 'wo_labor_rate' and value = 'null'::jsonb;
  update settings set value = '{"HVAC": 46, "Electrical": 48, "Plumbing": 47}' where org_id = t and key = 'wo_trade_rates' and value = '{}'::jsonb;

  perform pg_temp.wo_as('campus_teacher');
  a := pg_temp.good(create_work_order('Smell of gas by the kitchen door', 'Stronger near the outside door.', 'RBE', null, 'Emergency', 'Demo Teacher', 'Web form', null, 'Plumbing', 'Kitchen', 'demo-wo-gas'), 'gas') ->> 'id';
  b := pg_temp.good(create_work_order('Ceiling fan rattles', null, 'RBE', null, 'Low', 'Demo Teacher', 'Web form', null, 'Electrical', 'Room 118', 'demo-wo-fan'), 'fan') ->> 'id';
  perform pg_temp.wo_as('wo_director');
  c := pg_temp.good(create_work_order('Replace the hallway light panel', 'Breakers trip when the hall lights are on.', 'LMS', null, 'High', 'Front office', 'Phone', null, 'Electrical', 'Hall C', 'demo-wo-panel'), 'panel') ->> 'id';
  update work_orders set created_at = now() - interval '5 days', due_at = now() - interval '2 days' where id in (b, c);
  update work_orders set created_at = now() - interval '3 hours', due_at = now() + interval '5 hours' where id = a;
  perform pg_temp.good(set_person_trade(tech, 'HVAC'), 'trade');
  perform pg_temp.good(update_work_order(a, null, tech), 'assign'); perform pg_temp.good(update_work_order(b, null, tech), 'assign');
  perform pg_temp.wo_as('wo_tech');
  perform pg_temp.good(update_work_order(a, 'In progress'), 'start');
  perform pg_temp.good(log_work_order_labor(a, 75, today, null, 'Shut the valve and tested'), 'hours');
  perform pg_temp.good(plan_work_order(a, null, 'A part'), 'part');
  perform pg_temp.good(reply_work_order(a, 'The gas is shut off at the valve and the room is safe. A new regulator is on its way.'), 'reply');
  perform pg_temp.good(update_work_order(b, 'In progress'), 'start');
  perform pg_temp.good(log_work_order_labor(b, 40, today - 1), 'hours');
  perform pg_temp.good(update_work_order(b, 'Completed', null, 'Tightened the mount and balanced the blades.'), 'done');
  perform pg_temp.wo_as('campus_teacher');
  perform pg_temp.good(reply_work_order(a, 'Thank you. The kitchen staff are using the cafeteria for now.'), 'answer');

  -- a vendor's work under a contract, and one done under an order whose invoice Finance approved
  perform pg_temp.wo_as('wo_director');
  if exists (select 1 from contract_terms ct join records k on k.id = ct.contract where k.org_id = t and k.key = 'K-ELEC-3' and today between ct.starts and ct.ends) then
    perform pg_temp.good(send_work_to_vendor(c, null, 'K-ELEC-3', 'Replace the light panel in Hall C and label the breakers.'), 'vendor'); end if;
  insert into work_order_vendor_jobs (work_order, vendor, po, what, status, sent_by, sent_at, closed_by, closed_at)
    select w.id, p.vendor, p.id, 'Find and fix the cause of the flickering lights.', 'Done', boss, w.created_at, boss, coalesce(w.completed_at, now())
      from purchase_orders p, lateral (select * from work_orders where org_id = t and category = 'Electrical' and id not in (b, c) order by status = 'Completed' desc, id limit 1) w where p.org_id = t and p.id = (select x.id from purchase_orders x join requisitions q on q.id = x.requisition where q.org_id = t and q.title = 'LED tube retrofit, Founders gym (demo)') returning id into j;
  if j is not null then
    insert into work_order_vendor_invoices (invoice, invoice_no, vendor, po, amount, approved_at, job) select i.id, i.invoice_no, i.vendor, i.po, coalesce(i.pay_amount, i.amount), i.created_at, j from invoices i where i.org_id = t and i.invoice_no = 'BL-1043' on conflict (invoice) do nothing; end if;

  -- a truck, a stockroom, what moved, and a count that waits
  perform pg_temp.good(save_stock_place('TRUCK-7', 'Truck 7', 'Truck', null, tech), 'truck');
  perform pg_temp.good(save_stock_place('RBE-STOCK', 'Riverbend stockroom', 'Stockroom', 'RBE'), 'stockroom');
  perform pg_temp.wo_as('wo_tech');
  perform pg_temp.good(move_parts('WH-MAIN', 'TRUCK-7', '[{"item": "P-FILTER", "qty": 12}, {"item": "P-CAP", "qty": 2}, {"item": "P-BELT", "qty": 3}]', 'Stock the truck'), 'move');
  perform pg_temp.good(move_parts('WH-MAIN', 'RBE-STOCK', '[{"item": "P-FILTER", "qty": 8}]', 'For the fall filter change'), 'move');
  perform pg_temp.good(record_stock_count('TRUCK-7', '[{"item": "P-FILTER", "counted": 11}, {"item": "P-CAP", "counted": 2}, {"item": "P-BELT", "counted": 3}]', 'Friday count. One filter short.'), 'count');

  -- asbestos at two schools
  perform pg_temp.wo_as('wo_director');
  perform pg_temp.good(save_asbestos_plan('CCE', today - 700, 'Front office, red binder', 'Demo Maintenance Director'), 'plan');
  perform pg_temp.good(save_asbestos_plan('OPM', today - 300, 'Front office, red binder', 'Demo Maintenance Director'), 'plan');
  perform pg_temp.good(save_asbestos_place(null, 'CCE', '{"area": "Boiler room", "material": "Pipe insulation", "amount": "40 feet", "crumbles": "true", "condition": "Good", "labeled": "true"}'), 'place');
  perform pg_temp.good(save_asbestos_place(null, 'CCE', '{"area": "Hall B", "material": "Floor tile, 9 inch", "assumed": "true", "condition": "Good"}'), 'place');
  perform pg_temp.good(save_asbestos_place(null, 'CCE', jsonb_build_object('area', 'Old kitchen', 'material', 'Duct wrap', 'condition', 'Good', 'status', 'Removed', 'changed_on', today - 500)), 'place');
  perform pg_temp.good(save_asbestos_place(null, 'OPM', '{"area": "Mechanical room", "material": "Pipe fittings", "crumbles": "true", "condition": "Damaged", "labeled": "true"}'), 'place');
  perform pg_temp.good(record_asbestos_check('CCE', 'Six-month check', today - 200, 'Demo HVAC Technician', null, false, null), 'check');
  perform pg_temp.good(record_asbestos_check('OPM', 'Six-month check', today - 60, 'Demo HVAC Technician', null, false, null), 'check');
  perform pg_temp.good(save_building_person(null, jsonb_build_object('role', 'Awareness training', 'person', tech, 'hours', 2, 'done_on', today - 250)), 'person');
  perform pg_temp.good(save_building_person(null, jsonb_build_object('role', 'Accredited inspector', 'name', 'Morgan Ibarra (synthetic)', 'company', 'Bluebonnet Environmental (demo)', 'number', 'DEMO-AI-22', 'good_until', today + 200)), 'person');
  perform pg_temp.good(save_building_person(null, jsonb_build_object('role', 'IPM coordinator', 'person', boss, 'since', today - 400, 'done_on', today - 320)), 'person');
  ap := (pg_temp.good(save_building_person(null, jsonb_build_object('role', 'Licensed applicator', 'name', 'Pat Reyes (synthetic)', 'company', 'Gulf Pest Control (demo)', 'number', 'DEMO-PA-07', 'good_until', today + 150)), 'person') ->> 'id')::uuid;
  perform pg_temp.good(plan_pest_treatment('RBE', jsonb_build_object('area', 'Kitchen storeroom', 'indoors', true, 'pest', 'Ants', 'why', 'Traps and sealing the door sweep did not stop them.', 'method', 'Pesticide', 'product', 'Ant gel bait (demo)', 'class', 'Green', 'applicator', ap,
    'planned_for', (today + 5 + time '17:00') at time zone _tz(), 'keep_out_until', (today + 5 + time '21:00') at time zone _tz())), 'treatment');
  insert into pest_treatments (campus, area, indoors, pest, why, method, product, class, applicator, planned_for, sign_given_at, keep_out_until, status, done_at, amount_used, planned_by, planned_at, closed_by)
    select id, 'Gym lobby', true, 'Roaches', 'Seen on two sticky traps.', 'Pesticide', 'Crack and crevice gel (demo)', 'Green', ap, (today - 20 + time '17:30') at time zone _tz(), (today - 24 + time '10:00') at time zone _tz(), (today - 20 + time '21:30') at time zone _tz(), 'Done', (today - 20 + time '17:50') at time zone _tz(), '1.5 oz', boss, now() - interval '26 days', tech
      from records where org_id = t and kind = 'location' and key = 'FHS';
  perform pg_temp.good(record_building_notice('Asbestos', 'Yearly notice', null, 'Parent, teacher and employee organizations', 'Letter and the district''s web page', today - 30), 'notice');
  perform pg_temp.good(record_building_notice('Asbestos', 'Told a short-term worker', 'CCE', 'Phone company crew (demo)', 'Shown the register before work', today - 12), 'notice');
  delete from demo_sessions where auth_user_id = u;
  drop function pg_temp.wo_as(text); drop function pg_temp.good(jsonb, text);
end $seed$;
select set_config('request.jwt.claims', '', false), set_config('request.jwt.claim.sub', '', false);
