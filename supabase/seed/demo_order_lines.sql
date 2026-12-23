-- Demo district: orders made of lines (0379). Synthetic only; never run in a real district. Run after demo.sql.
--   One order with three lines, one split between two accounts: part came in, two came back, one bill matches and one
--   waits because a price is higher than the order's.
--   One order that came in whole and is not billed yet.
--   One request waiting for approval that is under a limit by itself and past it with the others, so the approver sees the list.
--   One request with a line that has no account yet.
-- Everything goes through the same functions the app uses, as the demo's own people. Only adds rows. Safe to run again.
do $seed$
declare
  uid constant uuid := 'd0000000-0000-0000-0000-0000000000fd'; t constant uuid := 'a0000000-0000-0000-0000-000000000001';
  r jsonb; a text; b text; pa text; pb text; l bigint[];
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'requisition_line_accounts') then return; end if;
  if not exists (select 1 from people where org_id = t and id = 'd0000000-0000-0000-0000-000000000009') then raise notice 'Load demo.sql first; skipping order lines.'; return; end if;
  if exists (select 1 from requisitions where org_id = t and title = 'Pumps and closet supplies, winter break (demo)') then return; end if;

  create or replace function pg_temp.did(j jsonb, what text) returns jsonb language plpgsql as $f$ begin
    if j is null or j ->> 'allowed' = 'false' then raise exception 'Demo order lines: % refused (%)', what, coalesce(j ->> 'reason', j ->> 'note', 'no result'); end if; return j; end $f$;
  create or replace function pg_temp.be(p text) returns void language sql as $f$ update demo_sessions set persona = p where auth_user_id = 'd0000000-0000-0000-0000-0000000000fd' $f$;
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'wo_tech') on conflict (auth_user_id) do update set persona = 'wo_tech';

  a := pg_temp.did(submit_requisition_lines('Pumps and closet supplies, winter break (demo)', 'maintenance', 'V-CLEANCO',
    '[{"description":"Circulating pump, 1/6 hp","qty":"4","unit":"each","unit_price":"385","account":"HVACP","deliver_to":"LMS"},
      {"description":"Floor finish, 5 gallon","qty":"20","unit":"pail","unit_price":"62.50","split":[{"account":"CUST","amount":"1000"},{"account":"SUP","amount":"250"}],"deliver_to":"FHS"},
      {"description":"Mop heads, 24 oz","qty":"12","unit":"box","unit_price":"41.25","account":"CUST","deliver_to":"FHS"}]'), 'request 1') ->> 'id';
  b := pg_temp.did(submit_requisition_lines('Entry mats for four campuses (demo)', 'maintenance', 'V-CLEANCO',
    '[{"description":"Entry mat, 4 x 10 ft","qty":"16","unit":"each","unit_price":"145","account":"CUST"}]'), 'request 2') ->> 'id';
  perform pg_temp.be('wo_director');
  pa := pg_temp.did(approve_requisition(a), 'approve 1') ->> 'po';
  pb := pg_temp.did(approve_requisition(b), 'approve 2') ->> 'po';
  perform pg_temp.be('wo_tech');
  select array_agg(id order by line_no) into l from requisition_lines where requisition = a;
  perform pg_temp.did(record_delivery(pa, jsonb_build_array(jsonb_build_object('line', l[1], 'qty', '4'), jsonb_build_object('line', l[2], 'qty', '12')), null, 'Eight pails are on the next truck'), 'delivery 1');
  perform pg_temp.did(record_return(pa, jsonb_build_array(jsonb_build_object('line', l[1], 'qty', '2')), 'Two pumps came with cracked housings'), 'return 1');
  perform pg_temp.did(receive_po(pb, 'All sixteen, checked at the warehouse'), 'delivery 2');
  perform pg_temp.be('bo_ap_clerk');
  perform pg_temp.did(enter_invoice_lines('V-CLEANCO', 'BJ-3301', current_date - 1, 0, pa, jsonb_build_array(jsonb_build_object('line', l[2], 'qty', '12', 'unit_price', '62.50'))), 'invoice 1');
  perform pg_temp.did(enter_invoice_lines('V-CLEANCO', 'BJ-3302', current_date, 0, pa, jsonb_build_array(jsonb_build_object('line', l[1], 'qty', '2', 'unit_price', '425'))), 'invoice 2');

  perform pg_temp.be('wo_tech');
  perform pg_temp.did(submit_requisition_lines('Floor machines for three campuses (demo)', 'maintenance', 'V-CLEANCO',
    '[{"description":"Walk-behind floor scrubber","qty":"3","unit":"each","unit_price":"7100","account":"CUST"},{"description":"Scrub brush, 20 inch","qty":"6","unit":"each","unit_price":"94","account":"CUST"}]'), 'request 3');
  perform pg_temp.did(submit_requisition_lines('Shop vacuum and filters (demo)', 'maintenance', 'V-LONESTAR',
    '[{"description":"Shop vacuum, 16 gallon","qty":"2","unit":"each","unit_price":"189"},{"description":"Vacuum filter","qty":"10","unit":"each","unit_price":"14.50","account":"SUP"}]'), 'request 4');

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);
end $seed$;
