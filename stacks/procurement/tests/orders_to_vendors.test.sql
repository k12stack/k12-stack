-- Sending an order to its vendor (0805). Run: core/tests/run.sh stacks/procurement/tests/orders_to_vendors.test.sql
\set DANA '00000000-0000-0000-0000-000000000005'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set RITA '00000000-0000-0000-0000-000000000016'
create function ov_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', p, false), set_config('k12.org', '', false); select null::void $$;
create function ov_look(p text) returns text language plpgsql security definer set search_path = public as $$ declare r text; was text := current_setting('k12.org', true); begin perform set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', true); execute 'select (' || p || ')::text' into r; perform set_config('k12.org', coalesce(was, ''), true); return r; end $$;
-- The link in the newest email, as the vendor would copy it
create function ov_token() returns text language sql security definer set search_path = public as $$ select split_part(link, '/vendor/order/', 2) from email_outbox where kind = 'purchasing:order' order by created_at desc, id limit 1 $$;
grant execute on function ov_as(text), ov_look(text), ov_token() to anon, authenticated;
select t_ok((select kind = 'district' from organizations where id = 'a0000000-0000-0000-0000-000000000001'), 'The test district is a real one, so an email waits to go');
set role authenticated;
select ov_as(:'TOM');
select submit_requisition_lines('Shop fans', 'maintenance', 'V-COASTAL', '[{"description":"Fan, 24 inch","qty":"2","unit_price":"50","account":"SUP"},{"description":"Belt","qty":"10","unit_price":"4.25","account":"SUP"}]') ->> 'id' as rq \gset
select ov_as(:'DANA');
select approve_requisition(:'rq') ->> 'po' as po \gset
select t_ok(ov_look('select count(*) from po_sends') = '0' and ov_look('select count(*) from email_outbox where kind = ''purchasing:order''') = '0', 'Issuing an order sends nothing by itself: that is off until the district turns it on');

-- ===== who may, and to whom =====
select t_ok(not t_allowed(send_order_to_vendor(:'po', 'orders@coastal.example')), 'The department that asked doesn''t send it: Purchasing does');
select ov_as(:'PIA');
select t_ok(not t_allowed(send_order_to_vendor(:'po', 'not an address')) and not t_allowed(send_order_to_vendor('PO-0', 'orders@coastal.example')), 'It takes a real address and an order on the list');
reset role;
update people set email = 'carl@district.example' where id = '00000000-0000-0000-0000-000000000007';
set role authenticated;
select ov_as(:'PIA');
select t_ok(send_order_to_vendor(:'po', 'Carl@District.example') ->> 'reason' like 'That is a district employee%', 'never a district employee''s');
select t_ok(t_allowed(send_order_to_vendor(:'po', 'Orders@Coastal.example', 'Lee Tran')), 'Purchasing sends it');
select t_ok(ov_look(format('select count(*) = 1 and min(to_email) = ''orders@coastal.example'' and min(to_name) = ''Lee Tran'' and min(status) = ''Queued'' and min(subject) like ''Purchase order %s from %%'' and min(body) like ''Hello Lee,%%$142.50%%Put %s on the packing slip%%'' and min(link) like ''%%/vendor/order/%%'' from email_outbox where kind = ''purchasing:order''', :'po', :'po'))::boolean, 'One email to the vendor''s own address, with the order, its total and a private link');
select t_ok(ov_look('select count(*) from email_outbox where kind = ''purchasing:order'' and body ~* ''shop fans|SUP|fan, 24''') = '0', 'What was bought isn''t in the email itself');
select t_ok(ov_look('select sent_by = ''00000000-0000-0000-0000-000000000015'' and not automatic and to_email = ''orders@coastal.example'' and token_hash is not null from po_sends')::boolean, 'It is on record who sent it, and where');
select t_ok(send_order_to_vendor(:'po', 'orders@coastal.example') ->> 'reason' like 'One just went there%', 'A second press right away sends nothing');
select t_ok(order_sends(:'po') -> 'contact' ->> 'email' = 'orders@coastal.example' and order_sends(:'po') -> 'history' -> 0 ->> 'words' like 'Sent to orders@coastal.example on % by Pia Shah. Not opened yet' and (order_sends(:'po') ->> 'may')::boolean, 'The address is kept for next time, and the list says who sent it');
select t_ok((order_sends() -> 'sent' -> :'po' ->> 'ok')::boolean, 'and so does the list of open orders');
select ov_token() as tok \gset

-- ===== the vendor's page, with no sign-in =====
reset role;
set role anon;
select ov_as('');
select public_order_open(:'tok') as page \gset
select t_ok((:'page'::jsonb ->> 'allowed')::boolean and :'page'::jsonb ->> 'id' = :'po' and (:'page'::jsonb ->> 'amount')::numeric = 142.50 and :'page'::jsonb ->> 'state' = 'open' and jsonb_array_length(:'page'::jsonb -> 'lines') = 2
  and :'page'::jsonb -> 'lines' -> 0 ->> 'name' = 'Fan, 24 inch' and (:'page'::jsonb -> 'lines' -> 1 ->> 'amount')::numeric = 42.50, 'The link opens the order with its lines');
select t_ok((select array_agg(k order by k) from jsonb_object_keys(:'page'::jsonb) k) <@ array['allowed', 'amount', 'changed', 'contract', 'department', 'district', 'id', 'issued', 'issued_by', 'lines', 'state', 'title', 'until', 'vendor', 'vendor_key', 'works_until']
  and :'page' !~* '6319|account|tax_id|last4|bank', 'and only what a paper order shows: no account, bank or tax number');
select t_ok(not (public_order_open(left(:'tok', 60)) ->> 'allowed')::boolean and not (public_order_open('') ->> 'allowed')::boolean and not (public_order_open(null) ->> 'allowed')::boolean and not (public_order_open('a0000000-0000-0000-0000-000000000001.' || repeat('0', 64)) ->> 'allowed')::boolean, 'A guess or part of a link opens nothing');
select t_ok(not has_function_privilege('anon', 'send_order_to_vendor(text,text,text)', 'execute') and not has_function_privilege('anon', 'order_sends(text)', 'execute'), 'and a visitor can do nothing else');
reset role;
set role authenticated;
select ov_as(:'PIA');
select t_ok(order_sends(:'po') -> 'history' -> 0 ->> 'words' like '%Opened %', 'Purchasing sees that it was opened');

-- ===== sent again: a new link, and the old one ends =====
select t_ok(t_allowed(send_order_to_vendor(:'po', 'newdesk@coastal.example')), 'It can be sent again, to another address');
select t_ok(jsonb_array_length(order_sends(:'po') -> 'history') = 2, 'and both are kept');
select t_ok(public_order_open(:'tok') ->> 'reason' like 'The district sent this order again%', 'The old link ends');
select ov_token() as tok2 \gset
select t_ok((public_order_open(:'tok2') ->> 'allowed')::boolean, 'and the new one works');
select ov_as(:'PAUL');
select id as l1 from requisition_lines where requisition = :'rq' order by id limit 1 \gset
select t_ok(t_allowed(change_po_lines(:'po', format('[{"line":%s,"qty":2,"unit_price":55}]', :'l1')::jsonb, 'A dearer fan', current_date)), 'The order changes afterwards');
select t_ok(order_sends(:'po') -> 'history' -> 0 ->> 'words' like '%The order changed after that.' and (public_order_open(:'tok2') ->> 'amount')::numeric = 152.50 and public_order_open(:'tok2') ->> 'changed' is not null, 'Staff are told to look, and the vendor''s page shows the order as it stands');
select t_ok(business_app_screen('Purchase orders')::text like '%Sent to the vendor%Sent to newdesk@coastal.example%', 'The phone shows when it was sent');
select ov_as(:'RITA');
select t_ok(not t_allowed(order_sends(:'po')) and order_sends() -> 'sent' = '{}', 'Someone outside sees none of it');
reset role;
update po_sends set expires_at = now() - interval '1 day' where ended_at is null;
select t_ok(public_order_open(:'tok2') ->> 'reason' like 'This link has expired%', 'A link stops on its day');

-- ===== by itself, where the district turned it on =====
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update settings set value = 'true' where key = 'po_send_on_issue';
set role authenticated;
select ov_as(:'TOM');
select submit_requisition('Belts', 'maintenance', 'SUP', 'V-COASTAL', 300) ->> 'id' as rq2 \gset
select ov_as(:'DANA');
select approve_requisition(:'rq2') ->> 'po' as po2 \gset
select t_ok(ov_look(format('select count(*) = 1 and bool_and(automatic and sent_by is null and to_email = ''newdesk@coastal.example'') from po_sends where po = %L', :'po2'))::boolean, 'Turned on, an order goes to the vendor''s order contact when it is issued, once');
reset role;
update vendor_profiles set order_email = null, order_contact = null;
set role authenticated;
select ov_as(:'TOM');
select submit_requisition('Filters', 'maintenance', 'SUP', 'V-COASTAL', 200) ->> 'id' as rq3 \gset
select ov_as(:'DANA');
select approve_requisition(:'rq3') ->> 'po' as po3 \gset
select ov_as(:'PIA');
select t_ok(order_sends() -> 'sent' -> :'po3' ->> 'words' = 'Not sent: no order contact on file for this vendor.', 'With no order contact nothing goes, and Purchasing sees that');

-- ===== the daily limit, a cancelled order, and the demo =====
reset role;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into settings (key, value, category, label, value_type, owner, basis) values ('email_daily_limit', '1', 'Core', 'Emails a day', 'number', 'architect', 'Test') on conflict (org_id, key) do update set value = '1';
set role authenticated;
select ov_as(:'PIA');
select t_ok(send_order_to_vendor(:'po3', 'orders@coastal.example') ->> 'reason' like '%daily email limit%', 'Past the daily limit it says so');
select t_ok(order_sends(:'po3') -> 'history' -> 0 ->> 'words' like 'Not sent to orders@coastal.example%', 'and never claims it went');
reset role;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update settings set value = '300' where key = 'email_daily_limit';
update organizations set kind = 'demo' where id = 'a0000000-0000-0000-0000-000000000001';
set role authenticated;
select ov_as(:'PIA');
select send_order_to_vendor(:'po3', 'orders@coastal.example') as demo \gset
select t_ok(t_allowed(:'demo'::jsonb) and :'demo'::jsonb ->> 'demo_link' like '%/vendor/order/%' and ov_look('select status = ''Skipped'' from email_outbox where kind = ''purchasing:order'' order by created_at desc limit 1')::boolean, 'In a demo the email is stored as skipped, and the link is shown so the page can be seen');
select t_ok((public_order_open(split_part(:'demo'::jsonb ->> 'demo_link', '/vendor/order/', 2)) ->> 'allowed')::boolean, 'The demo link opens');
reset role;
update purchase_orders set status = 'Cancelled' where id = :'po3';
select t_ok(public_order_open(split_part(:'demo'::jsonb ->> 'demo_link', '/vendor/order/', 2)) ->> 'state' = 'cancelled', 'A cancelled order says so on the same link');
set role authenticated;
select ov_as(:'PIA');
select t_ok(send_order_to_vendor(:'po3', 'orders@coastal.example') ->> 'reason' like '%is cancelled%', 'and isn''t sent');
