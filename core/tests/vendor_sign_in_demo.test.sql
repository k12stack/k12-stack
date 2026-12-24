-- A vendor's own sign-in on the demo district (0619): off until the district turns it on, one vendor and nothing else, an invoice that waits
-- in the inbox with every check it has always had, and a bank account that is never typed here.
\i supabase/seed/demo.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('vs' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('vs' || key)::uuid, key from demo_personas where person is not null;
insert into auth.users (id, email, email_confirmed_at) values (md5('v1')::uuid, 'ana@firstvendor.example', now()), (md5('v2')::uuid, 'someone.else@another.example', now());
create function vs_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('vs' || p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5('vs' || p)::uuid, 'role', 'authenticated')::text, false), set_config('k12.org', '', false); select null::void $$;
create function vs_ven(p text) returns void language sql security definer as $$ select set_config('request.jwt.claim.sub', md5(p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5(p)::uuid, 'role', 'authenticated', 'email', (select email from auth.users where id = md5(p)::uuid))::text, false), set_config('k12.org', '', false); select null::void $$;
create function vs_look(p text) returns text language plpgsql security definer set search_path = public as $$ declare r text; begin perform set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', true); execute 'select (' || p || ')::text' into r; return r; end $$;
grant execute on function vs_as(text), vs_ven(text), vs_look(text) to authenticated;
select vendor as v1, (select key from records where id = vendor) as k1 from purchase_orders where org_id = 'a0000000-0000-0000-0000-000000000001' and status = 'Issued' group by 1 order by count(*) desc, 1 limit 1 \gset
select id as v2, key as k2 from records where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'vendor' and id <> :'v1' order by key limit 1 \gset
select id as po from purchase_orders where vendor = :'v1' and status = 'Issued' order by id limit 1 \gset
select slug as d from organizations where id = 'a0000000-0000-0000-0000-000000000001' \gset
grant select, insert on storage.objects to authenticated;   -- as on Supabase; the policies decide which rows
\set sha 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
set role authenticated;

select vs_as('bo_ap_manager');
select t_ok(not t_allowed(invite_vendor_person(:'k1', 'Ana Vendor', 'ana@firstvendor.example')) and shared_screen('business_office', 'Vendor sign-ins')::text ~ 'Vendor sign-in is off', 'It is off until the district turns it on');
reset role;
update settings set value = 'true' where key = 'vendor_portal' and org_id = 'a0000000-0000-0000-0000-000000000001';
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(not _vendor_open(), 'and with no terms it stays shut');
update settings set value = to_jsonb('Test terms only. This sign-in is for you alone, for your own orders.'::text) where key = 'vendor_terms' and org_id = 'a0000000-0000-0000-0000-000000000001';
set role authenticated;
select vs_as('pur_requester');
select t_ok(not t_allowed(invite_vendor_person(:'k1', 'Ana Vendor', 'ana@firstvendor.example')), 'Someone outside Finance does not invite one');
select vs_as('bo_ap_manager');
select t_ok(not t_allowed(invite_vendor_person(:'k1', 'Ana Vendor', 'not an address')) and not t_allowed(invite_vendor_person('NOPE', 'Ana Vendor', 'ana@firstvendor.example')), 'It takes a real address and a vendor on file');
select t_ok(t_allowed(invite_vendor_person(:'k1', 'Ana Vendor', 'Ana@FirstVendor.example')) and not t_allowed(invite_vendor_person(:'k1', 'Ana Again', 'ana@firstvendor.example')), 'Accounts Payable invites one person, once');
select t_ok(vs_look('select count(*) from email_outbox where kind = ''vendor_invite'' and to_email = ''ana@firstvendor.example''') = '1', 'and the email waits to go');

-- ===== only that vendor =====
select vs_ven('v2');
select t_ok((link_vendor_account(:'d') ->> 'linked')::boolean is false and (vendor_home(:'d') ->> 'vendor')::boolean is false and not t_allowed(vendor_screen(:'d', :'v1')), 'Someone who was not invited sees nothing, and is not told why');
select vs_ven('v1');
select t_ok((link_vendor_account(:'d') ->> 'linked')::boolean and (vendor_home(:'d') ->> 'terms_due')::boolean and not t_allowed(vendor_screen(:'d', :'v1')), 'Ana signs in, and sees the terms before anything else');
select t_ok(t_allowed(accept_vendor_terms(:'d')) and not (vendor_home(:'d') ->> 'terms_due')::boolean, 'She accepts them');
select t_ok(vendor_screen(:'d', :'v1')::text ~ :'po' and not t_allowed(vendor_screen(:'d', :'v2')), 'She sees her own orders and no other vendor''s');
select t_ok(vendor_screen(:'d', :'v1', 'Invoices and payments') ->> 'title' = 'Invoices and payments' and vendor_screen(:'d', :'v1', 'Your details')::text ~ 'On file', 'Invoices, payments and what is on file');
select t_ok((select count(*) from purchase_orders) = 0 and (select count(*) from invoices) = 0 and (select count(*) from vendor_people) = 0, 'Her account reads no table');

-- ===== an invoice =====
select t_ok(not t_allowed(vendor_send_invoice(:'d', :'v1', 'A-1', current_date, 50, :'po')), 'An invoice comes with its paper');
select t_ok(vendor_send_invoice(:'d', :'v1', 'A-1', current_date, 50, :'po', 0, :'sha', 'pdf') ->> 'reason' ~ 'did not arrive', 'A file that was never asked for is not taken');
select vendor_upload_path(:'d', :'v1', :'sha', 'pdf') as path \gset
select t_ok(:'path' ~ :'sha' and vendor_upload_path(:'d', :'v1', :'sha', 'exe') is null and vendor_upload_path(:'d', :'v2', :'sha', 'pdf') is null, 'A file goes in her own folder, for her own vendor, and only a paper or a photo');
select t_ok(vendor_file_ok(:'path', true) and not vendor_file_ok(replace(:'path', :'sha', repeat('b', 64)), true), 'Storage lets that one file in and no other');
select t_ok(vendor_send_invoice(:'d', :'v1', 'A-1', current_date, 50, :'po', 0, :'sha', 'pdf') ->> 'reason' ~ 'did not finish', 'and a file that never landed is not taken either');
insert into storage.objects (bucket_id, name) values ('district-documents', :'path');
select t_ok(not t_allowed(vendor_send_invoice(:'d', :'v1', 'A-1', current_date, 50, 'PO-NOT-MINE', 0, :'sha', 'pdf')) and not t_allowed(vendor_send_invoice(:'d', :'v1', 'A-1', current_date, 0, :'po', 0, :'sha', 'pdf')) and not t_allowed(vendor_send_invoice(:'d', :'v1', 'A-1', current_date + 30, 50, :'po', 0, :'sha', 'pdf')), 'Her own order, a real amount, and a real day');
select t_ok(t_allowed(vendor_send_invoice(:'d', :'v1', 'A-1', current_date, 50, :'po', 0, :'sha', 'pdf')) and vendor_send_invoice(:'d', :'v1', ' a-1 ', current_date, 50, :'po', 0, :'sha', 'pdf') ->> 'reason' ~ 'already', 'It is sent, once');
select t_ok(vendor_screen(:'d', :'v1', 'Invoices and payments')::text ~ 'With Accounts Payable', 'and she sees where it is');
select t_ok(vs_look('select count(*) from invoices where invoice_no = ''A-1''') = '0', 'It is not an invoice until someone enters it');
select vs_ven('v2');
select t_ok(not vendor_file_ok(:'path', false), 'No one else opens her file');
select vs_as('bo_ap_manager');
select vs_look('select id from invoice_inbox where invoice_no = ''A-1''') as ix \gset
select t_ok(my_work()::text ~ 'Ana Vendor at the vendor', 'Accounts Payable has it to enter, and sees it came from the vendor');
select t_ok(not t_allowed(return_inbox_invoice(:'ix', '')) and t_allowed(enter_inbox_invoice(:'ix')), 'and enters it, with the checks it has always had');
select vs_ven('v1');
select t_ok(not vendor_screen(:'d', :'v1', 'Invoices and payments')::text ~ 'With Accounts Payable' and vendor_screen(:'d', :'v1', 'Invoices and payments')::text ~ 'Invoice A-1', 'Now it is on her list of invoices');
select vendor_upload_path(:'d', :'v1', repeat('c', 64), 'pdf') as p2 \gset
insert into storage.objects (bucket_id, name) values ('district-documents', :'p2');
select t_allowed(vendor_send_invoice(:'d', :'v1', 'A-2', current_date, 75, null, 0, repeat('c', 64), 'pdf')) as a2;
select vs_as('bo_ap_manager');
select t_ok(t_allowed(return_inbox_invoice(vs_look('select id from invoice_inbox where invoice_no = ''A-2'''), 'Which school was this for?')), 'One goes back with a reason');
select vs_ven('v1');
select t_ok(vendor_screen(:'d', :'v1', 'Invoices and payments')::text ~ 'Which school was this for', 'that she reads');

-- ===== a change to what is on file =====
select t_ok(vendor_ask(:'d', :'v1', 'Bank account', 'New account 123456789 please') ->> 'reason' ~ 'Leave account' and t_allowed(vendor_ask(:'d', :'v1', 'Bank account', 'We changed banks. Please call us.')), 'An account number is never typed here');
select vs_as('bo_ap_manager');
select t_ok(shared_screen('business_office', 'Vendor sign-ins', null, null, true)::text ~ 'Call the number you already have', 'Accounts Payable is told to call first');
select vs_look('select id from vendor_requests limit 1') as rq \gset
select t_ok(not t_allowed(settle_vendor_request(:'rq', true)) and not t_allowed(settle_vendor_request(:'rq', true, 'Changed to 123456789')) and t_allowed(settle_vendor_request(:'rq', true, 'Called Ana at the number on the 2025 contract.')) and not t_allowed(settle_vendor_request(:'rq', false, 'Again')), 'and says who was called, once');

-- ===== a second vendor, and what staff write to each other =====
select vs_as('bo_ap_manager');
select t_allowed(invite_vendor_person(:'k2', 'Ana Vendor', 'ana@firstvendor.example')) as second;
select vs_ven('v1');
select t_ok((link_vendor_account(:'d') ->> 'linked')::boolean and (vendor_home(:'d') ->> 'terms_due')::boolean and jsonb_array_length(vendor_home(:'d') -> 'vendors') = 2, 'Invited for a second vendor, she sees both and reads the terms again');
select t_ok(t_allowed(accept_vendor_terms(:'d')) and t_allowed(vendor_screen(:'d', :'v2')) and not (link_vendor_account(:'d') ->> 'linked')::boolean, 'and opens it');
select t_ok(vendor_ask(:'d', :'v1', 'Contact or address', 'routing 111000025 account 123456789012') ->> 'reason' ~ 'Leave account' and t_allowed(vendor_ask(:'d', :'v1', 'Contact or address', 'New address: 12 Bay Road, Demo, TX 77001-2345. Call 555-010-0144.')), 'A long number is left out of every kind of request, and an address goes through');
reset role;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into invoice_inbox (vendor, invoice_no, invoice_date, amount, sent_by, status, reason, decided_at) values (:'v1', 'EMP-1', current_date, 5, (select id from people where org_id = 'a0000000-0000-0000-0000-000000000001' and level between 1 and 5 limit 1), 'Sent back', 'Private words between staff', now());
set role authenticated;
select vs_ven('v1');
select t_ok(vendor_screen(:'d', :'v1', 'Invoices and payments')::text !~ 'Private words', 'What staff wrote to each other stays with them');

-- ===== it ends =====
select vs_as('bo_ap_manager');
select t_ok(t_allowed(end_vendor_access(vs_look(format('select id from vendor_people where vendor = %L', :'v1'))::uuid)) and t_allowed(end_vendor_access(vs_look(format('select id from vendor_people where vendor = %L', :'v2'))::uuid)), 'Access ends');
select vs_ven('v1');
select t_ok((vendor_home(:'d') ->> 'vendor')::boolean is false and not t_allowed(vendor_screen(:'d', :'v1')) and not vendor_file_ok(:'path', false), 'at once, files and all');
