-- Uploads from the phone (0250), on the demo district: a project manager uploads a pay application and is told who
-- certifies it; anyone on staff uploads an invoice, is walked to the purchase order it belongs to, and Accounts
-- Payable enters it from its own list; a quote opens the requisition process with its vendor and travels with it.
-- Run: core/tests/run.sh core/tests/phone_uploads_demo.test.sql
\i supabase/seed/demo.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('pu' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('pu' || key)::uuid, key from demo_personas where person is not null;
create function pu_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('pu' || p_persona)::uuid::text, false) $$;
create function pu_todo(p_source text) returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'key' order by x ->> 'key'), '{}') from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = p_source $$;
create function pu_name(p_persona text) returns text language sql as $$
  select p.full_name from demo_personas d join people p on p.id = d.person where d.key = p_persona $$;
-- As on Supabase, signed-in people can read storage.objects (0125's policies decide which rows).
grant select on storage.objects to authenticated;
-- A file the phone stored: its sha256 and the object at document_upload_path.
create function pu_file(p_seed text, p_ext text default 'pdf') returns jsonb language sql as $$
  select jsonb_build_object('sha256', encode(sha256(p_seed::bytea), 'hex'), 'ext', p_ext) $$;
create function pu_store(p_seed text, p_ext text default 'pdf') returns void language sql security definer as $$
  insert into storage.objects (bucket_id, name) values ('district-documents',
    'a0000000-0000-0000-0000-000000000001/' || encode(sha256(p_seed::bytea), 'hex') || '.' || p_ext) $$;
grant execute on function pu_store(text, text) to authenticated;
create function pu_doc(p_seed text) returns documents language sql security definer as $$
  select * from documents where sha256 = encode(sha256(p_seed::bytea), 'hex') $$;
grant execute on function pu_doc(text) to authenticated;
select (select c.id from construction_contracts c where c.kind = 'Professional services' and c.project = 'CP-DEMO2' limit 1) as ae \gset
set role authenticated;

-- ===== Pay application =====
select pu_as('pm_manager');
select t_ok((select s -> 'decide' ->> 'source' from jsonb_array_elements(answer_step('capital.contractor_pay', 'answer', '{"facts":{}}') -> 'answer' -> 'steps') s
              where (s ->> 'mine')::boolean limit 1) = 'capital.pay_app_entry',
  'The project manager''s own step (enter the pay application) now opens the upload screen');
select pay_app_form(:'ae') as form \gset
select t_ok((:'form'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'form'::jsonb -> 'lines') = 5 and :'form'::jsonb ->> 'open' is null,
  'The form gives the schedule of values, line by line');
select t_ok((select bool_and(x ? 'billed' and x ? 'left' and x ? 'scheduled') from jsonb_array_elements(:'form'::jsonb -> 'lines') x),
  'Each line says what it has billed and what is left');
select t_ok((:'form'::jsonb ->> 'number')::int = (select max(number) + 1 from pay_apps where cc = :'ae'), 'and the number the new application gets');
select (select x ->> 'id' from jsonb_array_elements(:'form'::jsonb -> 'lines') x where (x ->> 'left')::numeric >= 1000 limit 1) as line1 \gset

select t_ok(submit_pay_app_upload(:'ae', (date_trunc('month', current_date) - interval '1 day')::date,
              jsonb_build_array(jsonb_build_object('sov_line', :'line1'::bigint, 'this_period', 1000)), pu_file('pa-missing')) ->> 'reason'
            = 'The file did not finish uploading. Try again.', 'A file that never reached storage stops the entry');
select t_ok(not exists (select 1 from pay_apps where cc = :'ae' and status = 'Submitted'), 'and nothing is entered');
select pu_store('pa-1');
select submit_pay_app_upload(:'ae', (date_trunc('month', current_date) - interval '1 day')::date,
         jsonb_build_array(jsonb_build_object('sov_line', :'line1'::bigint, 'this_period', 1000)), pu_file('pa-1')) as sent \gset
select t_ok((:'sent'::jsonb ->> 'allowed')::boolean and (:'sent'::jsonb ->> 'amount_due')::numeric = 1000, 'The pay application is entered from the phone');
select t_ok(:'sent'::jsonb -> 'step' ->> 'step' like 'A construction manager certifies pay application #%'
        and :'sent'::jsonb -> 'step' ->> 'who' <> '' and not (:'sent'::jsonb -> 'step') ? 'ids',
  'and the reply says who certifies it next');
select t_ok(:'sent'::jsonb ->> 'say' like 'Pay application PA-% is in, for $1,000.00. A construction manager certifies % Waiting on %.', 'in a sentence Siri can say');
select t_ok((pu_doc('pa-1')).links @> jsonb_build_array(jsonb_build_object('kind', 'pay_app', 'id', :'sent'::jsonb ->> 'id'))
        and (pu_doc('pa-1')).storage_path like 'a0000000-0000-0000-0000-000000000001/%.pdf', 'The uploaded file is filed with the pay application');
select t_ok(pay_app_form(:'ae') ->> 'open' like 'Pay application % is still open.%', 'The next form says the open one comes first');

select pu_as('bo_ap_manager');
select t_ok(pay_app_form(:'ae') ->> 'reason' = 'Only Construction staff enter pay applications.', 'Only Construction staff enter pay applications');
select t_ok(not t_allowed(submit_pay_app_upload(:'ae', current_date, '[]', null)), 'from the phone too');

-- ===== Invoice: walked to the purchase order =====
select pu_as('pm_director');
select invoice_upload_form('COASTAL HVAC SUPPLY, INC.', null, 'CH-90001', 41000) as f \gset
select t_ok(:'f'::jsonb ->> 'vendor_key' = 'V-COASTAL', 'The vendor read off the invoice is found by its name');
select t_ok(:'f'::jsonb ->> 'best' = 'PO-2304' and (select x ->> 'fit' from jsonb_array_elements(:'f'::jsonb -> 'orders') x where x ->> 'id' = 'PO-2304') = 'matches',
  'and the open order the amount fits is put first');
select t_ok((select x ->> 'note' from jsonb_array_elements(:'f'::jsonb -> 'orders') x where x ->> 'id' = 'PO-2304') like 'Not received yet, so it waits on receiving.%',
  'Each order says whether it was received and what is left on it');
select t_ok(not (:'f'::jsonb ->> 'may_enter')::boolean and :'f'::jsonb ->> 'next' like 'Accounts Payable enters it: ' || pu_name('bo_ap_clerk') || '%',
  'Someone outside Accounts Payable is told Accounts Payable enters it, and who');
select t_ok(invoice_upload_form(E'INVOICE\nRemit to\nBrightline Electrical\n4410 Main St', null, null, null) ->> 'vendor_key' = 'V-BRIGHT',
  'The phone may send the top lines of the page; the line with the vendor''s name finds it');
select t_ok(invoice_upload_form(null, 'PO 2304', null, null) ->> 'vendor_key' = 'V-COASTAL', 'An order number on the invoice finds the vendor');
-- Two of the demo's invoices carry this number, the original and its possible duplicate; the form may name either (docs/backlog.md)
select t_ok(invoice_upload_form('Coastal HVAC', null, 'CH88213', 2500) ->> 'duplicate' ~ '^Coastal HVAC Supply \(demo\) already has an invoice with this number \(AP-710[04]\)\.',
  'An invoice number already entered is caught before it is sent');
select t_ok(jsonb_array_length(invoice_upload_form('Nobody Plumbing', null, null, 10) -> 'vendors') = 0, 'A vendor not in K12 Stack is not guessed');
select t_ok(upload_invoice('V-BRIGHT', 'B-1', current_date, 100, 0, 'PO-2304', null) ->> 'reason' like 'That purchase order is with a different vendor.%',
  'An order with another vendor is refused');
select t_ok(upload_invoice('V-COASTAL', 'CH-90001', current_date, 41000, 0, 'PO-2304', pu_file('inv-missing')) ->> 'reason' = 'The file did not finish uploading. Try again.',
  'A file that never arrived stops the invoice too');
select pu_store('inv-1');
select upload_invoice('V-COASTAL', 'CH-90001', current_date, 41000, 0, 'PO-2304', pu_file('inv-1')) as sent \gset
select t_ok(:'sent'::jsonb ->> 'id' like 'IN-%' and :'sent'::jsonb ->> 'status' = 'Sent to Accounts Payable', 'It goes to the Accounts Payable inbox');
select t_ok(:'sent'::jsonb ->> 'next' like 'Waiting on ' || pu_name('bo_ap_clerk') || '% to enter it against PO-2304. It is on their K12 Stack list.',
  'and the reply says who it is waiting on');
select t_ok(not exists (select 1 from invoices where invoice_no = 'CH-90001'), 'Nothing is entered as an invoice by someone outside Accounts Payable');
select t_ok(pu_todo('finance.invoice_inbox') = '{}', 'The sender does not get it on their own list');
select t_ok(invoice_upload_form('Coastal HVAC', null, null, 1) -> 'orders' @> '[{"id": "PO-2304", "invoiced": 41000}]',
  'An invoice waiting in the inbox counts against its order');
select pu_store('inv-2');
select upload_invoice('V-COASTAL', 'CH-90003', current_date, 120, 0, 'PO-2301', pu_file('inv-2')) as sent2 \gset
reset role;
select t_ok((select count(*) from notifications n join demo_personas d on d.person = n.person
              where d.key = 'bo_ap_manager' and n.topic = 'finance.invoice_inbox') = 2, 'Accounts Payable is told');
select t_ok(_push_words('finance.invoice_inbox') ->> 'body' = 'An invoice was sent to Accounts Payable'
        and position('$' in coalesce((select string_agg(body, '') from push_outbox where topic = 'finance.invoice_inbox'), '')) = 0,
  'and a phone shows only the kind of ask, never the vendor or the amount');
select t_ok(exists (select 1 from audit_log where action = 'finance.invoice.send'), 'Sending one is audited');
set role authenticated;

select pu_as('bo_ap_manager');
select t_ok(pu_todo('finance.invoice_inbox') = array['Enter:' || (:'sent'::jsonb ->> 'id'), 'Enter:' || (:'sent2'::jsonb ->> 'id')],
  'Accounts Payable has each one on its list');
select my_work_review('finance.invoice_inbox', 'Enter:' || (:'sent'::jsonb ->> 'id')) as card \gset
select t_ok((:'card'::jsonb ->> 'allowed')::boolean and :'card'::jsonb -> 'review' -> 'facts' -> 2 = '["Order", "PO-2304"]',
  'Its card shows the order it was matched to');
select t_ok(exists (select 1 from jsonb_array_elements(:'card'::jsonb -> 'review' -> 'rec' -> 'reasons') x
                     where x ->> 'name' = 'Received' and x ->> 'text' like 'The order is not marked received yet%'),
  'and checks whether it was received');
select enter_inbox_invoice(:'sent'::jsonb ->> 'id') as entered \gset
select t_ok((:'entered'::jsonb ->> 'allowed')::boolean and :'entered'::jsonb ->> 'status' = 'Waiting on receiving'
        and :'entered'::jsonb ->> 'next' like 'It waits until PO-2304 is marked received.%',
  'Enter runs Accounts Payable''s own entry, with the three-way match, and says what comes next');
select t_ok((select entered_by from invoices where id = :'entered'::jsonb ->> 'id') = (select person from demo_personas where key = 'bo_ap_manager'),
  'The invoice is entered by Accounts Payable, not by whoever sent it');
select t_ok((pu_doc('inv-1')).links @> jsonb_build_array(jsonb_build_object('kind', 'invoice', 'id', :'entered'::jsonb ->> 'id')),
  'The uploaded invoice is filed with the entered invoice');
select t_ok(enter_inbox_invoice(:'sent'::jsonb ->> 'id') ->> 'reason' like '% was already entered.%', 'It cannot be entered twice');
select t_ok(not t_allowed(return_inbox_invoice(:'sent2'::jsonb ->> 'id', ' ')), 'Sending one back needs a reason');
select t_ok(t_allowed(return_inbox_invoice(:'sent2'::jsonb ->> 'id', 'Wrong order: this is for the chiller job.')), 'Accounts Payable can send one back');
select t_ok(pu_todo('finance.invoice_inbox') = '{}', 'and the list is clear');

select pu_as('pm_director');
select t_ok(not t_allowed(return_inbox_invoice(:'sent2'::jsonb ->> 'id', 'x')), 'Only Accounts Payable decides on the inbox');
select t_ok(not t_allowed(enter_inbox_invoice(:'sent2'::jsonb ->> 'id')), 'or enters from it');
reset role;
select t_ok((select count(*) from notifications n join demo_personas d on d.person = n.person
              where d.key = 'pm_director' and n.topic = 'finance.invoice_inbox_answer') = 2, 'The sender hears when it is entered or sent back');
set role authenticated;

select pu_as('bo_ap_clerk');
select pu_store('inv-3');
select upload_invoice('V-COASTAL', 'CH-90004', current_date, 5120, 0, 'PO-2301', pu_file('inv-3')) as direct \gset
select t_ok(:'direct'::jsonb ->> 'id' like 'AP-%' and :'direct'::jsonb ->> 'next' is not null,
  'Accounts Payable staff who upload one enter it straight away, and are told what comes next');
select t_ok((pu_doc('inv-3')).links @> jsonb_build_array(jsonb_build_object('kind', 'invoice', 'id', :'direct'::jsonb ->> 'id'),
                                                         jsonb_build_object('kind', 'purchase_order', 'id', 'PO-2301')),
  'and the file is filed with the invoice and its order');

-- ===== Quote: builds the requisition =====
select pu_as('pm_director');
select t_ok(quote_upload_form('LONE STAR SCHOOL SUPPLY LLC', 480) ->> 'vendor_key' = 'V-LONESTAR', 'The quote''s vendor is found by its name');
select t_ok(quote_upload_form('Nobody Inc', 10) ->> 'next' like 'Nobody Inc is not a vendor in K12 Stack yet.%', 'A vendor not in K12 Stack goes to Purchasing first');
select pu_store('quote-1');
select t_ok(process_step('procurement.requisition', 'preview',
              jsonb_build_object('facts', jsonb_build_object('title', 'Classroom chairs', 'amount', 480, 'vendor_key', 'V-LONESTAR', 'account_key', 'SUP',
                                                             'quote', pu_file('quote-1') || '{"extra": "dropped"}'))) -> 'answer' -> 'facts' -> 'quote' = pu_file('quote-1'),
  'The quote travels with the requisition''s facts, and nothing else rides along');
select t_ok(process_step('procurement.requisition', 'preview',
              jsonb_build_object('facts', jsonb_build_object('title', 'Chairs', 'quote', '{"sha256": "not-a-hash", "ext": "exe"}'))) -> 'answer' -> 'facts' -> 'quote' is null,
  'A quote that is not a stored file is dropped');
select process_step('procurement.requisition', 'submit',
         jsonb_build_object('facts', jsonb_build_object('title', 'Classroom chairs', 'amount', 480, 'vendor_key', 'V-LONESTAR', 'account_key', 'SUP',
                                                        'quote', pu_file('quote-1')))) as req \gset
select t_ok(:'req'::jsonb ->> 'id' like 'REQ-%', 'The requisition is sent with the stack''s own checks');
select t_ok((pu_doc('quote-1')).links @> jsonb_build_array(jsonb_build_object('kind', 'requisition', 'id', :'req'::jsonb ->> 'id')),
  'and the quote is filed with it');
select t_ok(case when :'req'::jsonb ->> 'status' = 'Pending approval' then :'req'::jsonb ->> 'next' like 'Waiting on % to approve it. Approving it issues the purchase order.'
                 else :'req'::jsonb ->> 'next' is null end,
  'When it passes the checks, the reply says who approves it');
