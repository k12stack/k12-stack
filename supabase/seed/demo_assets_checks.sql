-- Demo district: depreciation, one asset list, and checks nobody cashed (0369, 0370). Synthetic only; never run in a real
-- district. Run after demo_business_screens.sql, demo_it_network.sql, demo_payroll.sql and demo_leaving.sql.
--   Asset classes with MADE-UP lives, salvage values and account codes. They are not the State's, GASB's or anyone's policy.
--   Seven assets on the register: two are Maintenance's equipment, two are Technology's devices, three only Finance has.
--   Lists that don't agree: a laptop cart with the same serial number on two lists, a generator counted at another campus,
--   and a disposed server Technology still has in service. The last one was disposed of before this demo starts, so no ticket.
--   Four old vendor checks and one payroll check, with what was done about each.
--   A request for a full copy of the district's records, waiting for the superintendent. Nothing can be made: no backup key.
-- Only adds rows, and fills two settings the district has left empty. Safe to run again.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  chief uuid := 'd0000000-0000-0000-0000-000000000002'; apm uuid := 'd0000000-0000-0000-0000-000000000004'; clerk uuid := 'd0000000-0000-0000-0000-00000000000a';
  iris uuid := 'e5000000-0000-0000-0000-000000000003';
  today date; ops uuid; bank uuid; exp_ uuid; acc uuid; x record; rid uuid; r text;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'old_check_steps') then return; end if;
  if not exists (select 1 from people where org_id = t and id = chief) then raise notice 'Load demo.sql first; skipping assets and old checks.'; return; end if;
  today := _access_today();

  -- ---------------------------------------------------------------- classes, all made up
  insert into records (org_id, kind, key, name, data, owner_stack) values
    (t, 'account_code', 'DEP-EXP', '199-51-6498.00-999 Depreciation (demo, made-up code)', '{"fasrg": {"org": "999", "pic": "99", "sub": "00", "fund": "199", "object": "6498", "function": "51"}}', 'finance'),
    (t, 'account_code', 'DEP-ACC', '199-00-1598.00-999 Accumulated depreciation (demo, made-up code)', '{"fasrg": {"org": "999", "pic": "99", "sub": "00", "fund": "199", "object": "1598", "function": "00"}}', 'finance')
  on conflict (org_id, kind, key) do nothing;
  select id into exp_ from records where org_id = t and kind = 'account_code' and key = 'DEP-EXP';
  select id into acc from records where org_id = t and kind = 'account_code' and key = 'DEP-ACC';
  insert into asset_classes (org_id, code, name, life_years, salvage_percent, expense_account, accumulated_account, basis, saved_by) values
    (t, 'HVAC', 'Heating and cooling (demo)', 18, 5, exp_, acc, 'Made up for the demo. Not a State or GASB life.', chief),
    (t, 'TECH', 'Servers and devices (demo)', 5, 0, exp_, acc, 'Made up for the demo. Not a State or GASB life.', chief),
    (t, 'KITCHEN', 'Kitchen equipment (demo)', 11, 10, exp_, acc, 'Made up for the demo. Not a State or GASB life.', chief),
    (t, 'LAND', 'Land (demo)', null, 0, null, null, 'Made up for the demo: not depreciated.', chief)
  on conflict do nothing;

  -- ---------------------------------------------------------------- the register
  update capital_assets c set class = 'HVAC', in_service_on = c.acquired_on from records k where c.org_id = t and k.id = c.asset and k.key = 'CH-1' and c.class is null;
  for x in select * from (values
      ('asset', 'AHU-2', 'FA-DEMO-0003', 64000, date '2019-01-05', 'HVAC'), ('device', 'CB-RBE-0412', 'FA-DEMO-0004', 289, date '2023-05-16', 'TECH')) v(kind, key, tag, cost, got, class) loop
    select id into rid from records where org_id = t and kind = x.kind and key = x.key;
    continue when rid is null;
    insert into capital_assets (org_id, asset, tag, cost, acquired_on, in_service_on, class, status, confirmed_by, confirmed_at, note)
      values (t, rid, x.tag, x.cost, x.got, x.got, x.class, 'Active', clerk, x.got + time '15:00', 'Made up for the demo.') on conflict do nothing;
  end loop;
  -- Three that only Finance's list has as its own record
  for x in select * from (values
      ('FA-DEMO-0005', 'Walk-in freezer (demo)', 18500, date '2022-08-01', 'KITCHEN', 'WF-2291', 'RBE', null::date),
      ('FA-DEMO-0006', 'Core switch, spare (demo)', 42000, date '2024-02-12', null, 'CX84-96607', null, null),
      ('FA-DEMO-0007', 'Old firewall (demo)', 28000, date '2019-03-20', 'TECH', 'OLD-FW-1', null, date '2026-05-18')) v(tag, name, cost, got, class, serial, place, gone) loop
    insert into records (org_id, kind, key, name, owner_stack) values (t, 'asset', x.tag, x.name, 'finance') on conflict (org_id, kind, key) do nothing;
    select id into rid from records where org_id = t and kind = 'asset' and key = x.tag;
    insert into asset_details (org_id, asset, location, cost, acquired, source, serial) values (t, rid, (select id from records where org_id = t and kind = 'location' and key = x.place), x.cost, x.got, 'Demo', x.serial) on conflict do nothing;
    insert into capital_assets (org_id, asset, tag, cost, acquired_on, in_service_on, class, status, confirmed_by, confirmed_at, disposed_on, disposal_method, disposal_board_action, disposed_by, note)
      values (t, rid, x.tag, x.cost, x.got, case when x.class is not null then x.got end, x.class, case when x.gone is null then 'Active' else 'Disposed' end, clerk, x.got + time '15:00',
              x.gone, case when x.gone is not null then 'Recycled' end, case when x.gone is not null then 'Board action of May 18, 2026 (demo)' end, case when x.gone is not null then apm end, 'Made up for the demo.') on conflict do nothing;
  end loop;
  -- The disposed firewall is one Technology still has
  insert into capital_asset_links (org_id, asset, list, ref, note, linked_by)
    select t, c.asset, 'Technology', e.ref, 'Same serial number on the old invoice (demo)', clerk from capital_assets c, it_equipment e where c.org_id = t and c.tag = 'FA-DEMO-0007' and e.tag = 'DC-FW-2'
  on conflict do nothing;
  -- The air handler was counted at another campus than Maintenance has
  insert into capital_asset_counts (org_id, id, asset, fiscal_year, found, location, note, counted_by, counted_at)
    select t, 'AC-DEMO-1', c.asset, fiscal_year(), true, (select id from records where org_id = t and kind = 'location' and key = 'LMS'), 'Tag read on site (demo)', clerk, now() - interval '20 days'
      from capital_assets c where c.org_id = t and c.tag = 'FA-DEMO-0003' on conflict do nothing;

  -- ---------------------------------------------------------------- checks nobody cashed
  update settings set value = '90', set_at = now() where org_id = t and key = 'old_check_days' and value = 'null'::jsonb;
  select id into bank from records where org_id = t and kind = 'bank_account' order by key limit 1;
  select id into ops from records where org_id = t and kind = 'account_code' and key = 'SUP';
  insert into payment_runs (org_id, id, run_date, status, total, created_by, released_by, released_at)
    values (t, 'RUN-DEMO-OLD', today - 400, 'Released', 0, clerk, apm, now() - interval '400 days') on conflict do nothing;
  for x in select * from (values (1, 'V-LONESTAR', 412.60, 398, 'Issued', null), (2, 'V-COASTAL', 1180.00, 221, 'Issued', null), (3, 'V-BRIGHT', 96.25, 137, 'Issued', null), (4, 'V-LONESTAR', 640.00, 305, 'Voided', 'The check was lost in the mail (demo)')) v(n, vendor, amount, days, status, why) loop
    select id into rid from records where org_id = t and kind = 'vendor' and key = x.vendor;
    if rid is null then select id into rid from (select id, row_number() over (order by key) rn from records where org_id = t and kind = 'vendor') z where rn = x.n; end if;
    insert into invoices (org_id, id, vendor, invoice_no, invoice_date, received, amount, account, category, status, note, entered_by, approved_by, run)
      values (t, 'AP-DEMO-OLD' || x.n, rid, 'OLD-' || (4400 + x.n), today - x.days - 20, today - x.days - 18, x.amount, ops, 'Supplies', case when x.status = 'Voided' then 'Ready to pay' else 'Paid' end, 'Made up for the demo.', clerk, apm, case when x.status = 'Issued' then 'RUN-DEMO-OLD' end) on conflict do nothing;
    insert into payments (org_id, id, invoice, run, vendor, method, amount, bank_account, number, paid_on, status, void_reason, voided_by, voided_at)
      values (t, 'PMT-DEMO-OLD' || x.n, 'AP-DEMO-OLD' || x.n, 'RUN-DEMO-OLD', rid, 'check', x.amount, bank, 910400 + x.n, today - x.days, x.status, x.why, case when x.status = 'Voided' then chief end, case when x.status = 'Voided' then now() - interval '40 days' end) on conflict do nothing;
  end loop;
  -- One payroll check, to a teacher who moved away in the summer
  if exists (select 1 from people where id = iris) then
    select g.id into r from pay_groups g where g.org_id = t order by g.id limit 1;
    insert into pay_runs (org_id, id, pay_group, pay_date, status, drafted_by, approved_by, released_by, released_at, gross, net)
      select t, 'PR-DEMO-OLD', r, today - 150, 'Released', d.a, d.b, d.b, now() - interval '150 days', 318.40, 291.17
        from (select (select person from demo_personas where key = 'pay_specialist') a, (select person from demo_personas where key = 'pay_director') b) d where r is not null on conflict do nothing;
    insert into paychecks (org_id, id, run, person, gross, net, method, number, pay_date) select t, 'PC-DEMO-OLD', 'PR-DEMO-OLD', iris, 318.40, 291.17, 'check', 910501, today - 150 where r is not null on conflict do nothing;
  end if;
  insert into old_check_steps (org_id, kind, check_id, step, note, done_on, by_, at)
    select t, v.kind, v.id, v.step, v.note, today - v.ago, clerk, now() - make_interval(days => v.ago) from (values
      ('Vendor', 'PMT-DEMO-OLD1', 'Called', 'Left a message at the front desk (demo)', 60), ('Vendor', 'PMT-DEMO-OLD1', 'Letter sent', 'To the address on the W-9 (demo)', 45),
      ('Vendor', 'PMT-DEMO-OLD2', 'Called', 'Their bookkeeper is looking for it (demo)', 12)) v(kind, id, step, note, ago)
     where exists (select 1 from payments where id = v.id) and not exists (select 1 from old_check_steps s where s.org_id = t and s.check_id = v.id and s.step = v.step);

  -- ---------------------------------------------------------------- a full copy, asked for and waiting
  if not exists (select 1 from district_copies where org_id = t) and exists (select 1 from demo_personas where key = 'it_chief') then
    insert into district_copies (org_id, reason, going_to, receiver, requested_by, requested_at, contents, row_count)
      select t, 'The yearly check that the district could move its records if it had to (demo).', 'The district''s own server, encrypted (demo)', d.person, 'd0000000-0000-0000-0000-000000000001', now() - interval '1 day', c.j,
             (select sum((e ->> 'rows')::bigint) from jsonb_array_elements(c.j) e) from demo_personas d, (select _copy_contents() j) c where d.key = 'it_chief';
  end if;
end $seed$;
