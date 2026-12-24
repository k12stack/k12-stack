-- Demo district: vendors who sign in, agreed prices, and a cart (0619 and 0620).
-- Every firm, person, price and number is made up. Synthetic only; never run in a real district. Run after demo_business_screens.sql.
--   * Vendor sign-in is open on sample terms. One person at the HVAC supplier has signed in, sent an invoice and asked for a change to a bank
--     account; one at the janitorial supplier has not signed in yet.
--   * Two price lists, one with a price about to end. A technician has two things in a cart.
--   * One vendor's own site set up and off: the demo never leaves for another website.
-- Safe to run again: it stops when it has already run.
create or replace function pg_temp.vn_act(p_persona text) returns void language sql as $$ update demo_sessions set persona = p_persona where auth_user_id = 'd0000000-0000-0000-0000-0000000000fa' $$;
create or replace function pg_temp.vn_ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ->> 'allowed') = 'false' then raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result'); end if;
  return j;
end $$;
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; uid constant uuid := 'd0000000-0000-0000-0000-0000000000fa'; today date; x record; k vendor_people; coastal uuid; d uuid; iid text; y date;
begin
  perform set_config('k12.org', t::text, true);
  if (select kind from organizations where id = t) is distinct from 'demo' or not exists (select 1 from pg_tables where tablename = 'vendor_prices') then return; end if;
  if exists (select 1 from vendor_prices where org_id = t) then raise notice 'Vendors demo already loaded; skipping.'; return; end if;
  select id into coastal from records where org_id = t and kind = 'vendor' and key = 'V-COASTAL';
  if coastal is null then raise notice 'Load demo_business_screens.sql first; skipping vendors.'; return; end if;
  today := _gov_today(); y := make_date(extract(year from today)::int + case when extract(month from today) >= 7 then 1 else 0 end, 6, 30);
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona, org_id) values (uid, 'pur_manager', t) on conflict (auth_user_id) do update set persona = excluded.persona, org_id = excluded.org_id;

  -- ---------- Agreed prices ----------
  for x in select * from (values
    ('V-LONESTAR', 'PPR-8511', 'Copy paper, white, letter size, case of 10', 38.50, 'case', 'Classroom supplies', y), ('V-LONESTAR', 'PPR-8511-BL', 'Copy paper, blue, letter size, ream', 5.85, 'ream', 'Classroom supplies', y),
    ('V-LONESTAR', 'MRK-DE12', 'Dry erase markers, assorted, box of 12', 9.25, 'box', 'Classroom supplies', y), ('V-LONESTAR', 'PCL-144', 'Pencils, number 2, box of 144', 11.40, 'box', 'Classroom supplies', y),
    ('V-LONESTAR', 'CRY-24C', 'Crayons, 24 colors, classroom pack', 42.00, 'pack', 'Classroom supplies', y), ('V-LONESTAR', 'GLU-30', 'Glue sticks, pack of 30', 8.75, 'pack', 'Classroom supplies', y),
    ('V-LONESTAR', 'CHT-2734', 'Chart paper, 27 by 34 inches, pad of 50', 14.10, 'pad', 'Classroom supplies', today + 21), ('V-LONESTAR', 'FLD-LTR', 'File folders, letter size, box of 100', 10.60, 'box', 'Classroom supplies', y),
    ('V-CLEANCO', 'TWL-MF', 'Paper towels, multifold, case', 24.90, 'case', 'Custodial supplies', y), ('V-CLEANCO', 'LNR-55', 'Trash can liners, 55 gallon, case of 100', 31.75, 'case', 'Custodial supplies', y),
    ('V-CLEANCO', 'SOP-FM', 'Hand soap, foaming, case of 6', 47.20, 'case', 'Custodial supplies', y), ('V-CLEANCO', 'FLR-NT', 'Floor cleaner, neutral, 5 gallon', 36.00, 'pail', 'Custodial supplies', y),
    ('V-COASTAL', 'FLT-2025', 'Air filter, 20 by 25 by 2, MERV 13', 9.80, 'each', 'HVAC parts', y), ('V-COASTAL', 'FLT-1620', 'Air filter, 16 by 20 by 2, MERV 13', 8.45, 'each', 'HVAC parts', y),
    ('V-COASTAL', 'BLT-A48', 'Drive belt, A48', 12.30, 'each', 'HVAC parts', y), ('V-COASTAL', 'CAP-455', 'Run capacitor, 45 and 5 microfarad', 21.60, 'each', 'HVAC parts', y)) v(ven, no, what, price, unit, cat, good) loop
    continue when not exists (select 1 from records where org_id = t and kind = 'vendor' and key = x.ven);
    perform pg_temp.vn_ok(save_vendor_price(x.ven, x.no, x.what, x.price, x.unit, x.cat, 'Sample bid 26-' || case x.ven when 'V-LONESTAR' then '011' when 'V-CLEANCO' then '014' else '019' end, x.good), 'price ' || x.no);
  end loop;
  perform pg_temp.vn_ok(save_vendor_site('V-LONESTAR', 'https://shop.lonestarschool.example/connected', 'DEMO-DISTRICT', 'DEMO-VENDOR', 'NetworkID'), 'site');
  perform pg_temp.vn_act('pur_requester');
  perform pg_temp.vn_ok(add_to_cart((select id from vendor_prices where org_id = t and item_no = 'FLT-2025'), 24), 'cart');
  if exists (select 1 from vendor_prices where org_id = t and item_no = 'LNR-55') then perform pg_temp.vn_ok(add_to_cart((select id from vendor_prices where org_id = t and item_no = 'LNR-55'), 2), 'cart'); end if;

  -- ---------- Vendors who sign in ----------
  update settings set value = 'true' where org_id = t and key = 'vendor_portal';
  update settings set value = to_jsonb('Sample terms, for the demo only. A real district writes its own with its attorney. This sign-in is for you alone. Send only your own firm''s invoices. The district keeps what you send with its records, and will call you at the number it already has before it changes where you are paid.'::text) where org_id = t and key = 'vendor_terms';
  perform pg_temp.vn_act('bo_ap_manager');
  perform pg_temp.vn_ok(invite_vendor_person('V-COASTAL', 'Renata Solis (demo)', 'renata.solis@coastalhvac.example'), 'invite');
  if exists (select 1 from records where org_id = t and kind = 'vendor' and key = 'V-CLEANCO') then perform pg_temp.vn_ok(invite_vendor_person('V-CLEANCO', 'Theo Marsh (demo)', 'theo.marsh@bayoujanitorial.example'), 'invite'); end if;
  update vendor_people set invited_at = now() - interval '40 days', first_in = now() - interval '35 days', last_in = now() - interval '1 day', terms_at = now() - interval '35 days', terms_hash = _vendor_hash() where org_id = t and email like 'renata%' returning * into k;
  delete from email_outbox where org_id = t and kind = 'vendor_invite';   -- made-up addresses
  insert into vendor_requests (vendor, person, kind, words, sent_at) values (coastal, k.id, 'Bank account', 'We changed banks this month. Please call our office before the next payment.', now() - interval '1 day');
  insert into vendor_requests (vendor, person, kind, words, sent_at, answer, done, settled_by, settled_at) values (coastal, k.id, 'A question', 'Which address do you want on our invoices?', now() - interval '20 days', 'The one at the top of each order.', true, (select person from demo_personas where key = 'bo_ap_manager'), now() - interval '19 days');
  insert into invoice_inbox (vendor, invoice_no, invoice_date, amount, tax, po, sent_by_vendor, sent_at) values (coastal, 'CH-20418', today - 1, 1140.00, 0, (select id from purchase_orders where org_id = t and vendor = coastal and status = 'Issued' and amount >= 1140 order by id limit 1), k.id, now() - interval '20 hours') returning id into iid;
  insert into documents (title, kind, sha256, storage_path, links) values ('Coastal HVAC Supply invoice CH-20418 (demo)', 'invoice', encode(sha256(convert_to('demo vendor invoice CH-20418', 'UTF8')), 'hex'), 'sample/sample-invoice.pdf', jsonb_build_array(jsonb_build_object('kind', 'invoice_inbox', 'id', iid))) returning id into d;
  update invoice_inbox set document = d where org_id = t and id = iid;
  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
end $seed$;
