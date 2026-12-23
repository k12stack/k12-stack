-- Demo district: devices, books and materials checked out to students (0378). Synthetic only; never run in a real district.
-- Run after demo.sql, demo_it.sql, demo_campus.sql, demo_students.sql, demo_learning.sql and demo_sis.sql.
--   Riverbend Elementary has 14 more Chromebooks, a math book with a tag on every copy, and calculators kept by count.
--   Grade 3 has Chromebooks out, two past their date. One student left the district and still has a Chromebook and a book.
--   A charger is recorded as lost gear with a price, one book is lost, and a count of devices waits for a second person.
-- It only adds rows, and each only once.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; dir uuid := 'd0000000-0000-0000-0000-000000000014'; fld uuid := 'd0000000-0000-0000-0000-000000000016'; chief uuid := 'd0000000-0000-0000-0000-000000000019';
  office uuid := 'd2000000-0000-0000-0000-000000000003'; att uuid := 'd2000000-0000-0000-0000-000000000004'; gone uuid := 'd5200000-0000-0000-0000-000000000378';
  rbe uuid; fhs uuid; today date; math uuid; read_ uuid; calc uuid; bio uuid; charger uuid; screen uuid; c uuid; k uuid; x record;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_proc where proname = 'check_out') or not exists (select 1 from people where org_id = t and id = office) or not exists (select 1 from students where org_id = t and id = 'd5000000-0000-0000-0000-000000000001')
     or not exists (select 1 from records where org_id = t and kind = 'device' and key = 'CB-RBE-0412') then
    raise notice 'Load demo.sql, demo_it.sql, demo_campus.sql, demo_students.sql and demo_sis.sql first; skipping check-out.'; return;
  end if;
  if exists (select 1 from material_titles where org_id = t) then return; end if;   -- loaded already
  today := _access_today();
  select id into rbe from records where org_id = t and kind = 'location' and key = 'RBE'; select id into fhs from records where org_id = t and kind = 'location' and key = 'FHS';
  insert into checkout_campuses (person, campus, named_by, org_id) values (fld, rbe, dir, t), (fld, fhs, dir, t), (dir, rbe, chief, t) on conflict do nothing;

  insert into records (org_id, kind, key, name, data, owner_stack, created_by)
    select t, 'device', 'CB-RBE-05' || lpad(n::text, 2, '0'), 'Chromebook 05' || lpad(n::text, 2, '0'), jsonb_build_object('category', 'Chromebook', 'location', 'RBE', 'model', 'Dell Chromebook 3110', 'serial', 'DEMO05' || lpad(n::text, 2, '0'), 'assigned', 'Grade 3 cart',
      'purchased', today - 400, 'warranty_ends', today + 330, 'cost', 289, 'replacement_cost', 310, 'life_years', 4, 'status', 'In service'), 'technology', dir from generate_series(1, 14) n on conflict do nothing;
  insert into material_titles (code, name, kind, numbered, created_by, org_id) values ('BK-0301', 'Grade 3 mathematics, student book (demo)', 'Book', true, dir, t) returning id into math;
  insert into material_titles (code, name, kind, numbered, created_by, org_id) values ('BK-0302', 'Grade 3 reader, volume 1 (demo)', 'Book', false, dir, t) returning id into read_;
  insert into material_titles (code, name, kind, numbered, created_by, org_id) values ('MT-CALC', 'Classroom calculator (demo)', 'Material', false, dir, t) returning id into calc;
  insert into material_titles (code, name, kind, numbered, created_by, org_id) values ('BK-0901', 'Biology, student book (demo)', 'Book', true, dir, t) returning id into bio;
  insert into material_stock (title, campus, qty, set_by, org_id) values (read_, rbe, 30, office, t), (calc, rbe, 24, office, t), (calc, fhs, 60, dir, t);
  insert into material_copies (title, campus, tag, added_by, org_id) select math, rbe, 'BK-0301-' || lpad(n::text, 4, '0'), office, t from generate_series(1, 16) n;
  insert into material_copies (title, campus, tag, added_by, org_id) select bio, fhs, 'BK-0901-' || lpad(n::text, 4, '0'), dir, t from generate_series(1, 14) n;
  insert into checkout_prices (label, amount, set_by, org_id) values ('Charger', 30, dir, t) returning id into charger;
  insert into checkout_prices (label, amount, set_by, org_id) values ('Screen, Chromebook', 65, dir, t) returning id into screen;
  insert into checkout_prices (label, amount, set_by, org_id) values ('Chromebook, not returned', 289, dir, t);
  insert into checkout_prices (label, title, amount, set_by, org_id) values ('Book, not returned', math, 42.50, dir, t);

  -- Grade 3: a Chromebook and a math book each for the first nine students
  for x in select s.id, row_number() over (order by s.last_name, s.first_name) n from students s where s.org_id = t and s.campus = rbe and s.grade = '3' and s.status = 'enrolled' order by s.last_name, s.first_name limit 9 loop
    insert into checkouts (student, campus, device, accessories, condition_out, out_on, out_by, due_on, org_id)
      select x.id, rbe, r.id, array['Charger', 'Case'], 'Good', today - 90, office, case when x.n <= 2 then today - 6 else today + 150 end, t from records r where r.org_id = t and r.kind = 'device' and r.key = 'CB-RBE-05' || lpad(x.n::text, 2, '0');
    insert into checkouts (student, campus, copy, condition_out, out_on, out_by, due_on, org_id) select x.id, rbe, m.id, 'Good', today - 88, office, today + 150, t from material_copies m where m.org_id = t and m.tag = 'BK-0301-' || lpad(x.n::text, 4, '0');
  end loop;
  -- Mia Rivera has a reader too, so the family portal shows more than one kind
  insert into checkouts (student, campus, title, qty, out_on, out_by, org_id) values ('d5000000-0000-0000-0000-000000000001', rbe, read_, 1, today - 20, office, t);
  -- A screen recorded as damaged, and a book recorded as lost
  select id into c from checkouts where org_id = t and closed_on is null and device = (select id from records where org_id = t and kind = 'device' and key = 'CB-RBE-0503');
  insert into checkout_losses (checkout, student, campus, kind, price, label, amount, recorded_by, org_id) select c, student, rbe, 'Damaged', screen, 'Screen, Chromebook', 65, office, t from checkouts where id = c;
  select id into c from checkouts where org_id = t and closed_on is null and copy = (select id from material_copies where org_id = t and tag = 'BK-0301-0004');
  update checkouts set closed_on = today - 3, closed_by = office, closed_as = 'Lost' where id = c; update material_copies set status = 'Lost' where org_id = t and tag = 'BK-0301-0004';
  insert into checkout_losses (checkout, student, campus, kind, price, label, amount, recorded_by, org_id) select c, student, rbe, 'Lost', (select id from checkout_prices where org_id = t and label = 'Book, not returned'), 'Book, not returned', 42.50, office, t from checkouts where id = c;

  -- Someone left the district on Monday with two items
  insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, status, withdrawn_on, created_by, org_id) values (gone, 'DEMO-S0378', 'Theo', 'Marsh', (today - interval '8 years 4 months')::date, '3', rbe, 'withdrawn', today - 2, office, t) on conflict do nothing;
  insert into checkouts (student, campus, device, accessories, out_on, out_by, due_on, org_id) select gone, rbe, r.id, array['Charger'], today - 90, office, today + 150, t from records r where r.org_id = t and r.kind = 'device' and r.key = 'CB-RBE-0510';
  insert into checkouts (student, campus, copy, out_on, out_by, due_on, org_id) select gone, rbe, m.id, today - 88, office, today + 150, t from material_copies m where m.org_id = t and m.tag = 'BK-0301-0010';
  insert into checkout_returns (student, campus, left_on, org_id) values (gone, rbe, today - 2, t);

  -- The campus office is counting devices. Three tags stand out; Technology or a campus leader closes it.
  insert into checkout_counts (campus, kind, started_by, started_at, org_id) values (rbe, 'Devices', att, now() - interval '1 day', t) returning id into k;
  insert into checkout_count_lines (count_id, code, device, name, by_person, org_id)
    select k, r.key, r.id, r.name, att, t from records r where r.org_id = t and r.kind = 'device' and r.key in ('CB-RBE-0412', 'CB-RBE-0418', 'CB-RBE-0511', 'CB-RBE-0512', 'CB-RBE-0513', 'CB-RBE-0509', 'CB-LMS-1107', 'PJ-RBE-104', 'SW-RBE-MDF', 'AP-RBE-LIB');
  insert into checkout_count_lines (count_id, code, by_person, org_id) values (k, 'OLD-CART-07', att, t);
end $seed$;
