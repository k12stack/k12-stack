-- Orders made of lines (0379), on the demo district, as its own people: who sees an order, what the approver, the dock and
-- Accounts Payable read, and that the demo's books still balance.
-- Run: core/tests/run.sh core/tests/order_lines_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_order_lines.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('ol' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('ol' || key)::uuid, key from demo_personas where person is not null;
create function ol_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('ol' || p)::uuid::text, false) $$;
create function ol_req(p text) returns text language sql security definer as $$ select id from requisitions where title = p || ' (demo)' $$;
create function ol_po(p text) returns text language sql security definer as $$ select id from purchase_orders where requisition = ol_req(p) $$;
grant execute on function ol_as(text), ol_req(text), ol_po(text) to authenticated;
select count(*) as seeded from requisitions \gset
\i supabase/seed/demo_order_lines.sql
select t_ok((select count(*) from requisitions) = :seeded, 'Loading the seed again adds nothing');
select t_ok(not exists (select 1 from event_inbox where status = 'Failed'), 'Every hand-off in the demo worked');
select t_ok(not exists (select 1 from purchase_orders p where p.lined and p.amount <> (select sum(l.amount) from _po_lines(p.id) l)), 'Every order''s amount is what its lines add up to');
select t_ok(not exists (select 1 from requisition_lines l join requisitions q on q.id = l.requisition where q.lined and q.status <> 'Needs coding' and l.amount <> (select sum(a.amount) from requisition_line_accounts a where a.line = l.id)),
  'and every line''s accounts add up to the line');
select t_ok(not exists (select 1 from purchase_orders p join lateral (select sum(o.amount) s from _po_open(p.id) o) z on true where p.lined and z.s <> p.amount), 'and nothing billed is paid yet, so all of it is still set aside');
set role authenticated;

select ol_as('wo_tech');
select t_ok((order_lines(ol_po('Pumps and closet supplies, winter break')) -> 'can' ->> 'receive')::boolean, 'Someone in the department may receive the order');
select t_ok(jsonb_array_length(order_lines(ol_po('Pumps and closet supplies, winter break')) -> 'deliveries') = 2, 'and sees the delivery and what went back');
select t_ok(exists (select 1 from jsonb_array_elements(delivery_form(null, null) -> 'orders') o where o ->> 'id' = ol_po('Pumps and closet supplies, winter break')), 'It is on the list of orders to receive');
select ol_as('wo_director');
select t_ok(not (order_lines(ol_po('Pumps and closet supplies, winter break')) -> 'can' ->> 'receive')::boolean, 'Whoever approved it may not receive it');
select t_ok((purchase_split_note(ol_req('Floor machines for three campuses')) ->> 'show')::boolean, 'The approver of the floor machines sees the other orders to that vendor');
select ol_as('campus_teacher');
select t_ok(not t_allowed(order_lines(ol_po('Pumps and closet supplies, winter break'))), 'A teacher does not see the order');
select t_ok(purchase_split_note(ol_req('Floor machines for three campuses')) ->> 'show' = 'false', 'or that list');
select t_ok(not t_allowed(record_return(ol_po('Pumps and closet supplies, winter break'), '[]', 'x')), 'and sends nothing back');
select ol_as('core');
select t_ok(not t_allowed(order_lines(ol_po('Pumps and closet supplies, winter break'))), 'nor does the System Architect');
select ol_as('supt_business_office');
select t_ok(t_allowed(order_lines(ol_po('Pumps and closet supplies, winter break'))), 'The superintendent reads it');
select t_ok(not t_allowed(record_delivery(ol_po('Pumps and closet supplies, winter break'), '[]')), 'and receives nothing');

select ol_as('bo_ap_manager');
select t_ok((select count(*) from invoices where note like 'Line 1, Circulating pump%billed at $425.00 each and the order says $385.00%' and status = 'Match exception') = 1, 'The higher price waits for a person, with the reason');
select t_ok((select count(*) from invoices where invoice_no = 'BJ-3301' and status = 'Ready for approval') = 1, 'and the bill for the part that came is ready');
select t_ok(jsonb_path_exists(business_app_screen('Purchase orders'), '$.sections[0].rows[*] ? (@.receive != null).lines[*].title ? (@ like_regex "Circulating pump")'), 'The phone''s Purchase orders screen has the lines');
select t_ok(jsonb_path_exists(business_app_screen('Requisitions'), '$.sections[0].rows[*].lines[*].title ? (@ like_regex "floor scrubber")'), 'and so does Requisitions');
select t_ok(jsonb_path_exists(requisition_coding_card(ol_req('Shop vacuum and filters')), '$.accounts[*] ? (@.key == "BOND-A" && @.status == "Stopped: another fund")')
  and jsonb_path_exists(requisition_coding_card(ol_req('Shop vacuum and filters')), '$.accounts[*] ? (@.key == "CUST" && @.goes_on == true)'), 'The coding card tries each account beside the line that already has one');
