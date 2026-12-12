-- Finance stack tests (AP queue, three-way match, approvals, payment runs).
-- Run: core/tests/run.sh stacks/finance/tests/finance.test.sql
\set CFO  '00000000-0000-0000-0000-000000000003'
\set COO  '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set PIA  '00000000-0000-0000-0000-000000000015'
set role authenticated;

-- Purchases to invoice against (Tom requests, Dana approves)
select set_config('request.jwt.claim.sub', :'TOM', false);
select (submit_requisition('Condenser fan motors', 'maintenance', 'SUP', 'V-COASTAL', 12480)) ->> 'id' as ra \gset
select (submit_requisition('Notebooks and markers', 'maintenance', 'SUP', 'V-LONESTAR', 4446)) ->> 'id' as rb \gset
select (submit_requisition('Paper towels', 'maintenance', 'SUP', 'V-GCPAPER', 1000)) ->> 'id' as rc \gset
select (submit_requisition('Spring supplies', 'maintenance', 'SUP', 'V-LONESTAR', 30000)) ->> 'id' as rd \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select (approve_requisition(:'ra')) ->> 'po' as po_a \gset
select (approve_requisition(:'rb')) ->> 'po' as po_b \gset
select (approve_requisition(:'rc')) ->> 'po' as po_c \gset
select (approve_requisition(:'rd')) ->> 'po' as po_d \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select receive_po(:'po_b'); select receive_po(:'po_c'); select receive_po(:'po_d');

-- ----- Entering and matching -----
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(enter_invoice('V-COASTAL', 'CH-5519', current_date - 10, 12480, 0, :'po_a')), 'Only Accounts Payable enters invoices');

select set_config('request.jwt.claim.sub', :'ANA', false);
select enter_invoice('V-COASTAL', 'CH-5519', current_date - 10, 12480, 0, :'po_a') as i \gset
select (:'i'::jsonb ->> 'id') as inv_a \gset
select t_ok((:'i'::jsonb ->> 'status') = 'Waiting on receiving', 'An invoice waits until the order is received');
select t_ok((enter_invoice('V-COASTAL', 'CH5519-A', current_date - 9, 12000, 0, :'po_a')) ->> 'status' = 'Possible duplicate', 'An invoice number that differs only by letters or dashes is flagged');
select t_ok(not t_allowed(enter_invoice('V-COASTAL', 'X-1', current_date, 10, 0, :'po_b')), 'An invoice can''t point at another vendor''s PO');

select set_config('request.jwt.claim.sub', :'TOM', false);
select receive_po(:'po_a');
-- Read as the test itself: this person does not read invoices (0217, need-to-know reads).
reset role;
select t_ok((select status from invoices where id = :'inv_a') = 'Ready for approval', 'Receiving the order re-runs the match automatically');
set role authenticated;
select t_ok(exists (select 1 from events where name = 'finance.invoice.matched' and payload ->> 'invoice' = :'inv_a'), 'A matched invoice is announced');

select set_config('request.jwt.claim.sub', :'ANA', false);
select enter_invoice('V-LONESTAR', '88231', current_date - 17, 4812.60, 366.60, :'po_b') as i \gset
select (:'i'::jsonb ->> 'id') as inv_b \gset
select t_ok((:'i'::jsonb ->> 'status') = 'Match exception' and (:'i'::jsonb ->> 'note') like '%Tax Code 151.309%', 'Sales tax on an invoice is an exception: the district is exempt');
select enter_invoice('V-GCPAPER', 'GCP-1120', current_date - 8, 1100, 0, :'po_c') as i \gset
select (:'i'::jsonb ->> 'id') as inv_c \gset
select t_ok((:'i'::jsonb ->> 'status') = 'Match exception' and (:'i'::jsonb ->> 'note') like '%$100.00 over%', 'More than $50 or 2% over the PO is an exception');
select enter_invoice('V-LONESTAR', 'LS-4410', current_date - 3, 30000, 0, :'po_d') as i \gset
select (:'i'::jsonb ->> 'id') as inv_d \gset
select t_ok((:'i'::jsonb ->> 'status') = 'Ready for approval', 'A clean three-way match is ready for approval');

-- Non-PO invoices
select t_ok(not t_allowed(enter_invoice('V-OLDCO', 'F-77', current_date, 900, 0, null, 'Furniture', 'SUP')), 'Furniture without a PO is refused (CH(LOCAL))');
select enter_invoice('V-BAYOU', 'BLG-3301', current_date - 14, 6750) as i \gset
select (:'i'::jsonb ->> 'id') as inv_e \gset
select t_ok((:'i'::jsonb ->> 'status') = 'Needs coding', 'A non-PO invoice needs coding first');
select t_ok((code_invoice(:'inv_e', 'Legal services', 'LEGAL')) ->> 'status' = 'Ready for approval', 'Coded as legal services, it is ready for approval');

-- ----- Resolving exceptions -----
select t_ok(not t_allowed(resolve_invoice(:'inv_b', 'pay_po_price')), 'A clerk can''t clear a match exception');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(resolve_invoice(:'inv_b', 'pay_po_price')), 'The AP manager pays at the PO price');
select t_ok((select pay_amount from invoices where id = :'inv_b') = 4446, 'The payment drops the tax');
select t_ok(t_allowed(resolve_invoice(:'inv_c', 'hold', 'Asked vendor for a corrected invoice')), 'The manager can hold an invoice');

-- ----- Approvals -----
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(approve_invoice(:'inv_a')), 'The clerk who entered an invoice can''t approve it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((approve_invoice(:'inv_a')) ->> 'status' = 'Ready to pay', 'Manager approves; under $25,000 it is ready to pay');
select t_ok((approve_invoice(:'inv_b')) ->> 'status' = 'Ready to pay', 'The PO-price invoice is approved');
select t_ok((approve_invoice(:'inv_e')) ->> 'status' = 'Ready to pay', 'The legal invoice is approved');
select t_ok((approve_invoice(:'inv_d')) ->> 'status' = 'Needs second approval', '$25,000 or more needs a second approval');
select t_ok(not t_allowed(approve_invoice(:'inv_d')), 'The same person can''t give the second approval');
select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok((approve_invoice(:'inv_d')) ->> 'status' = 'Ready to pay', 'A chief gives the second approval');

-- ----- Payment run -----
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(create_payment_run()), 'A clerk can''t build a payment run');
select set_config('request.jwt.claim.sub', :'RAY', false);
select create_payment_run() as run \gset
select t_ok((:'run'::jsonb ->> 'invoices')::int = 4, 'The run picks up every invoice ready to pay');
select (:'run'::jsonb ->> 'id') as run_id \gset
select t_ok((select total from payment_runs where id = :'run_id') = 12480 + 4446 + 6750 + 30000, 'The run total adds up');
select t_ok(not t_allowed(release_payment_run(:'run_id')), 'Whoever built the run can''t release it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(release_payment_run(:'run_id')), 'Whoever approved invoices in the run can''t release it');
reset role;
insert into authority_rules (action, person_id, note) values ('finance.payment.release', :'PIA', 'test: named approver');
set role authenticated;
select set_config('request.jwt.claim.sub', :'PIA', false);
select release_payment_run(:'run_id') as rel \gset
select t_ok(not t_allowed(:'rel'::jsonb) and (:'rel'::jsonb ->> 'reason') like '%creates a vendor%', 'Whoever created a vendor in the run can''t pay it');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(release_payment_run(:'run_id')), 'The CFO releases the run');
select t_ok((select count(*) from invoices where run = :'run_id' and status = 'Paid') = 4, 'Every invoice in the run is paid');
select t_ok(not t_allowed(release_payment_run(:'run_id')), 'A run can''t be released twice');

-- ----- The ledger stays consistent -----
select t_ok((select sum(amount) from ledger where kind = 'liquidation') = 12480 + 4446 + 30000, 'Paid POs release their encumbrance');
select t_ok((select count(*) from purchase_orders where status = 'Closed') = 3, 'Paid POs close');
select t_ok(budget_available(t_rec('account_code','SUP')) = 150000 - (12480 + 4446 + 30000) - 1000, 'Supplies budget: paid amounts spent, the held order still reserved');
select t_ok(budget_available(t_rec('account_code','LEGAL')) = 250000 - 6750, 'The legal invoice is charged to its account');
select t_ok(exists (select 1 from events where name = 'finance.payment.released'), 'The release is announced');

-- ----- Releasing a hold (0086) -----
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(release_invoice_hold(:'inv_c')), 'A clerk can''t release a hold');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(release_invoice_hold(:'inv_c', 'Vendor sent the corrected invoice')), 'The AP manager releases a held invoice');
select t_ok((select status from invoices where id = :'inv_c') <> 'On hold', 'It goes back through the match');
select t_ok(not t_allowed(release_invoice_hold(:'inv_c')), 'An invoice that isn''t on hold can''t be released');

-- ----- Budget transfers (0086) -----
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(request_budget_transfer('SUP', 'SUP', 100, 'x')), 'A transfer needs two different accounts');
select t_ok(not t_allowed(request_budget_transfer('SUP', 'LEGAL', 99999999, 'Too much')), 'A transfer can''t take more than is available');
select (request_budget_transfer('SUP', 'LEGAL', 5000, 'Outside counsel on the roofing claim')) ->> 'id' as bt \gset
select t_ok(:'bt' like 'BT-%', 'Staff ask for a budget transfer with a reason');
select budget_available(t_rec('account_code','SUP')) as sup_before, budget_available(t_rec('account_code','LEGAL')) as legal_before \gset
select t_ok(not t_allowed(decide_budget_transfer(:'bt', true)), 'The person who asked can''t approve it');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(decide_budget_transfer(:'bt', false, '')), 'Denying a transfer needs a reason');
select t_ok(t_allowed(decide_budget_transfer(:'bt', true, 'Approved')), 'The budget office approves it');
select t_ok(budget_available(t_rec('account_code','SUP')) = :sup_before - 5000 and budget_available(t_rec('account_code','LEGAL')) = :legal_before + 5000, 'The money moves from one account to the other');
select t_ok(not t_allowed(decide_budget_transfer(:'bt', true)), 'A transfer is decided once');

-- ----- Month-end close (0086) -----
select date_trunc('month', current_date - interval '1 month')::date as last_month \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(close_period(:'last_month')), 'A manager can''t close the month');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(close_period(current_date)), 'A month that hasn''t ended can''t be closed');
select t_ok(t_allowed(close_period(:'last_month', 'November close')), 'The budget office closes last month');
select t_ok((select status = 'Closed' and carried ? 'invoices_open' from fiscal_periods where month_start = :'last_month'), 'The close records what was still open');
select t_ok(not t_allowed(close_period(:'last_month')), 'A closed month can''t be closed again');
select t_ok(not t_allowed(reopen_period(:'last_month', ' ')), 'Reopening needs a reason');
select t_ok(t_allowed(reopen_period(:'last_month', 'Late invoice from the electric utility')), 'The budget office reopens it with a reason');
