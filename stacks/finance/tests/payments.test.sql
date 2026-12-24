-- BF-09 Payment methods, payment numbers, remittance and voids (0116).
-- Run: core/tests/run.sh stacks/finance/tests/payments.test.sql
--
-- Tom: Maintenance, Clerk. Ana: Accounts Payable, Clerk. Tess: Accounts Payable, Manager.
-- Ray: Accounts Payable, Specialist. Dana approves requisitions. The CFO is the chief over finance.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set DANA '00000000-0000-0000-0000-000000000005'
\set CFO  '00000000-0000-0000-0000-000000000003'
select (date_trunc('month', current_date) - interval '1 month')::date as lastm \gset
set role authenticated;

-- One order, received, invoiced, approved and paid; and a second invoice with no order. Both from the general fund.
create function pg_temp.pay(p_vendor text, p_no text, p_amount numeric, p_po text default null) returns text language plpgsql as $$
declare inv text; run text; r jsonb; begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000012', false);
  inv := (enter_invoice(p_vendor, p_no, current_date - 2, p_amount, 0, p_po, case when p_po is null then 'Legal services' end, case when p_po is null then 'LEGAL' end)) ->> 'id';
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000013', false);
  r := approve_invoice(inv);
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000014', false);
  run := (create_payment_run()) ->> 'id';
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000003', false);
  r := release_payment_run(run);
  if not (r ->> 'allowed')::boolean then raise exception 'release refused: %', r ->> 'reason'; end if;
  return inv;
end $$;

select set_config('request.jwt.claim.sub', :'RAY', false);
reset role;
select control_account('cash', '199') is not null as cash;
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(save_bank_account('OPER', 'Operating account', 'Gulf Coast State Bank', 'Operating', '4417', array['199-1110'])),
  'The operating account holds the general fund''s cash');

-- ===== A vendor's payment method =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(set_vendor_payment_method('V-COASTAL', 'ach', 'ap@coastal.example')), 'Someone outside Accounts Payable cannot change how a vendor is paid');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(set_vendor_payment_method('V-COASTAL', 'wire', null)), 'A method other than check, ACH or card is refused');
select t_ok(t_allowed(set_vendor_payment_method('V-COASTAL', 'ach', 'ap@coastal.example')), 'A Specialist sets Coastal to ACH, with an address for remittance');
-- An ACH vendor needs bank details a second person verified (0118): Pia in Purchasing enters them, Paul verifies.
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000015', false);
select t_ok(t_allowed(enter_vendor_bank_details('V-COASTAL', 'Gulf Coast State Bank', 'checking', '7731', null)), 'Purchasing enters Coastal''s bank details');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000010', false);
select t_ok(t_allowed(verify_vendor_bank_details('V-COASTAL', 'Called the number on file')), 'and someone else verifies them');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((select payment_method from vendor_profiles vp join records v on v.id = vp.vendor where v.key = 'V-LONESTAR') is distinct from 'ach',
  'A vendor nobody has set is paid by check');

-- ===== Release numbers each payment =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select (submit_requisition('Filters', 'maintenance', 'SUP', 'V-COASTAL', 400)) ->> 'id' as ra \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select (approve_requisition(:'ra')) ->> 'po' as po \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select receive_po(:'po') is not null as got;
select pg_temp.pay('V-COASTAL', 'CH-9001', 400, :'po') as inv1 \gset
select pg_temp.pay('V-LONESTAR', 'LS-9002', 250) as inv2 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select id as p1, number as n1, method as m1, entry as e1 from payments where invoice = :'inv1' \gset
select id as p2, number as n2, method as m2 from payments where invoice = :'inv2' \gset
select t_ok(:'m1' = 'ach' and :'m2' = 'check', 'Each payment carries its vendor''s method: ACH for Coastal, check for Lone Star');
select t_ok(:n2::bigint = :n1::bigint + 1 and (select bank_account from payments where id = :'p1') = (select id from records where kind = 'bank_account' and key = 'OPER'),
  'Payments from one bank account are numbered in order, and know which account they came from');
select t_ok((select source from journal_entries where id = :'e1') = :'inv1', 'A payment points at the journal entry that paid it');

-- ===== Remittance =====
select t_ok((remittance_for(:'p1')) ->> 'invoice_no' = 'CH-9001' and ((remittance_for(:'p1')) ->> 'amount')::numeric = 400
        and (remittance_for(:'p1')) ->> 'number' = :'n1', 'The remittance advice says which invoice, how much and the payment number');
reset role;
select t_ok(not exists (select 1 from email_outbox where kind = 'remittance'), 'Nothing is emailed while the district has remittance email off');
update settings set value = 'true' where key = 'remittance_email';
set role authenticated;
select pg_temp.pay('V-COASTAL', 'CH-9003', 75) as inv3 \gset
reset role;
select t_ok((select count(*) from email_outbox where kind = 'remittance' and to_email = 'ap@coastal.example' and subject like '%CH-9003%') = 1,
  'With it on, the vendor with an address gets one remittance email');
select t_ok((select count(*) from email_outbox where kind = 'remittance') = 1, 'and a vendor with no address gets none');
set role authenticated;

-- ===== Voiding =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(void_payment(:'p2', 'Check lost in the mail')), 'A Specialist cannot void a payment');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(void_payment(:'p2', 'Check lost in the mail')), 'Whoever released the payment cannot void it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(void_payment(:'p2', ' ')), 'A void needs a reason');
select (select count(*) from journal_entries) as je0 \gset
select void_payment(:'p2', 'Check lost in the mail') as v2 \gset
select t_ok(t_allowed(:'v2'::jsonb), 'A Manager who did not release it voids it');
select t_ok((select status from payments where id = :'p2') = 'Voided' and (select void_reason from payments where id = :'p2') = 'Check lost in the mail',
  'The payment is voided, with the reason');
select t_ok((select status from invoices where id = :'inv2') = 'Ready to pay' and (select run from invoices where id = :'inv2') is null,
  'The invoice is ready to pay again');
select t_ok((select count(*) from journal_entries) = :je0 + 1
        and (select sum(debit) - sum(credit) from journal_lines l join journal_entries e on e.id = l.entry
              join records r on r.id = l.account where e.source in (:'inv2', :'p2') and r.data -> 'fasrg' ->> 'object' = '1110') = 0,
  'One reversing entry puts the cash back: the payment and its void net to nothing');
select t_ok((select status from journal_entries where id = (select entry from payments where id = :'p2')) = 'Reversed', 'The payment''s entry is marked reversed');
select t_ok(not t_allowed(void_payment(:'p2', 'again')), 'A voided payment cannot be voided again');
select t_ok(exists (select 1 from events where name = 'finance.payment.voided' and payload ->> 'payment' = :'p2'), 'The void is announced');

-- ===== Voiding the payment that closed an order reopens it =====
select void_payment(:'p1', 'Vendor returned the ACH') as v1 \gset
select t_ok(t_allowed(:'v1'::jsonb) and (select status from purchase_orders where id = :'po') = 'Received', 'The order the payment closed is open again');
select t_ok((select sum(case kind when 'encumbrance' then amount when 'liquidation' then -amount end) from ledger where source = :'po') = 400,
  'and its 400 is encumbered again');

-- ===== Reissue, and numbers are never reused =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(reissue_payment(:'p2')) and (select status from invoices where id = :'inv2') = 'Ready to pay', 'Reissuing waits for the next run when there is no draft run');
select (create_payment_run()) ->> 'id' as run9 \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(release_payment_run(:'run9')), 'The next run pays it again');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((select count(*) from payments where invoice = :'inv2') = 2 and (select max(number) from payments where invoice = :'inv2') > :n2::bigint,
  'The reissue gets a new number; the voided number stays on the voided payment');
select t_ok((select count(*) from payments) = (select count(distinct (coalesce(bank_account::text, ''), number)) from payments), 'No number is used twice within a bank account');

-- ===== A payment the bank has cleared =====
select id as p3, entry as e3 from payments where invoice = :'inv3' \gset
select set_config('request.jwt.claim.sub', :'RAY', false);
select import_bank_statement('OPER', current_date, -75, jsonb_build_array(
    jsonb_build_object('posted_date', current_date, 'description', 'ACH DEBIT COASTAL', 'reference', :'inv3', 'amount', -75)), 0, 'stmt.csv') ->> 'id' as bs \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select match_bank_lines(:'bs');
select t_ok((select matched_entry from bank_lines where statement = :'bs') = :'e3', 'The bank line matched the payment');
select void_payment(:'p3', 'Duplicate') as v3 \gset
select t_ok(t_allowed(:'v3'::jsonb) and (select matched_entry from bank_lines where statement = :'bs') is null,
  'Voiding a payment matched on a statement nobody has signed unmatches the line');
select pg_temp.pay('V-COASTAL', 'CH-9004', 60) as inv4 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select id as p4, entry as e4 from payments where invoice = :'inv4' \gset
select t_ok((select sum(amount) from payments where entry = :'e4') > 60, 'The next payment to Coastal also covers its bills whose payments were voided, on one ACH (0605)');
reset role;
delete from bank_lines where statement = :'bs'; delete from bank_statements where id = :'bs';
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select import_bank_statement('OPER', current_date, (select sum(balance) from cash_by_fund where fund = '199'), jsonb_build_array(
    jsonb_build_object('posted_date', current_date, 'description', 'ACH DEBIT COASTAL', 'reference', :'inv4', 'amount', -(select sum(amount) from payments where entry = :'e4'))), 0, 'stmt2.csv') ->> 'id' as bs2 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select match_bank_lines(:'bs2');
reset role;
insert into reconciliations (statement, bank_account, statement_balance, outstanding_checks, deposits_in_transit, adjusted_balance, book_balance, difference, signed_by)
  select :'bs2', bank_account, 0, 0, 0, 0, 0, 0, (select id from people where auth_user_id = :'RAY') from bank_statements where id = :'bs2';
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select void_payment(:'p4', 'Wrong vendor') as v4 \gset
select t_ok(not t_allowed(:'v4'::jsonb) and (:'v4'::jsonb ->> 'reason') like '%reconcil%' and (:'v4'::jsonb ->> 'reason') like '%correcting entry%',
  'A payment cleared on a signed reconciliation cannot be voided; the reason says to record a correcting entry instead');
select t_ok((select status from payments where id = :'p4') = 'Issued', 'and it is left as it was');

-- ===== A void in a closed month lands in the first open month =====
select pg_temp.pay('V-LONESTAR', 'LS-9005', 30) as inv5 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select id as p5, entry as e5 from payments where invoice = :'inv5' \gset
reset role;
alter table journal_entries disable trigger journal_entries_posted_guard;
update journal_entries set entry_date = :'lastm'::date + 3, period = :'lastm'::date where id = :'e5';
alter table journal_entries enable trigger journal_entries_posted_guard;
update settings set value = '["funds_out_of_balance"]' where key = 'month_close_blockers';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(close_period(:'lastm'::date, 'test')), 'Last month, which holds the payment, is closed');
select set_config('request.jwt.claim.sub', :'TESS', false);
select void_payment(:'p5', 'Wrong vendor') as v5 \gset
select t_ok(t_allowed(:'v5'::jsonb), 'A payment from a closed month can still be voided');
select t_ok((select e.entry_date >= date_trunc('month', current_date)::date and e.description like '%Wrong vendor%'
               from journal_entries e where e.id = (select void_entry from payments where id = :'p5')),
  'The reversal is dated in the first open month and carries the reason');

-- ===== Who can see payments =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from payments) = 0, 'Someone outside finance sees no payments');
reset role;
