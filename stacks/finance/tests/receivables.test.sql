-- BF-22 Receivables and billing (0134). No source needed.
-- Run: core/tests/run.sh stacks/finance/tests/receivables.test.sql
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('199-00-1240.00-999', 'Due from others', '199', '00', '1240', '999', '99', '00')), 'A receivable account');
select t_ok(t_allowed(save_account_code('199-00-5749.00-001', 'Local revenue - other', '199', '00', '5749', '001', '99', '00')), 'and a revenue account');

-- ===== Billing =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(bill_receivable('City of Sugar Land', 'Shared fuel, October', 1200, current_date + 30, '199-00-1240.00-999', '199-00-5749.00-001')), 'A clerk cannot bill');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((bill_receivable('City', 'x', 10, current_date, '199-00-5749.00-001', '199-00-5749.00-001') ->> 'reason') like 'The receivable account is not an asset%', 'The receivable account is a 1xxx account');
select bill_receivable('City of Sugar Land', 'Shared fuel, October', 1200, current_date + 30, '199-00-1240.00-999', '199-00-5749.00-001') ->> 'id' as ar1 \gset
select t_ok(:'ar1' like 'AR-%', 'Finance bills an outside party');
reset role;
select t_ok((select sum(debit) - sum(credit) from journal_lines l join journal_entries e on e.id = l.entry where e.source = :'ar1' and e.status = 'Posted') = 0
        and (select count(*) from journal_lines l join journal_entries e on e.id = l.entry where e.source = :'ar1') = 2, 'Billing posts receivable and revenue, balanced');
set role authenticated;

-- ===== A receipt clears it =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select save_receipt(current_date, 'City of Sugar Land', 'Check', 1200, '199-00-1240.00-999', 'Fuel, October', '4471') ->> 'id' as rc \gset
select save_receipt(current_date, 'Someone', 'Cash', 50, '199-00-5749.00-001', 'Other') ->> 'id' as rc2 \gset
select t_ok(not t_allowed(apply_receipt_to_receivable(:'ar1', :'rc2')), 'A receipt coded elsewhere cannot clear it');
select t_ok(t_allowed(apply_receipt_to_receivable(:'ar1', :'rc')), 'The receipt coded to the receivable account clears it');
select t_ok((select status from receivables where id = :'ar1') = 'Paid' and receivable_balance(:'ar1') = 0, 'and it is paid');

-- ===== Facility Rental charges arrive as events, once =====
reset role;
update settings set value = '"199-00-5749.00-001"' where key = 'rental_revenue_account';
select _publish('rentals.charge.billed', jsonb_build_object('reservation', 'RES-T1', 'customer', 'Sugar Land Youth Soccer', 'amount', 450,
  'event_name', 'Spring tournament', 'due', current_date + 14, 'approved_by', :'TESS'), null);
select _publish('rentals.charge.billed', jsonb_build_object('reservation', 'RES-T1', 'customer', 'Sugar Land Youth Soccer', 'amount', 450,
  'event_name', 'Spring tournament', 'due', current_date + 14, 'approved_by', :'TESS'), null);
select t_ok((select count(*) from receivables where source = 'facility_rental' and source_ref = 'RES-T1') = 1, 'A rental charge event creates one receivable and never two');
select id as ar2 from receivables where source_ref = 'RES-T1' \gset
select t_ok((select journal_entry from receivables where id = :'ar2') is null, 'It is tracked, not posted: rental money is booked when it is paid');
select _publish('rentals.payment.received', jsonb_build_object('reservation', 'RES-T1', 'amount', 100), null);
select t_ok((select reported_paid from receivables where id = :'ar2') = 100 and receivable_balance(:'ar2') = 350,
  'A payment Facility Rental records reduces the balance');
set role authenticated;

-- ===== Write-off: not by the person who billed it =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select bill_receivable('Former vendor', 'Overpayment to recover', 300, current_date - 120, '199-00-1240.00-999', '199-00-5749.00-001') ->> 'id' as ar3 \gset
reset role;
update role_assignments set role = 'Manager' where person_id = :'RAY' and department_id = dept_for('accounts_payable');
set role authenticated;
select t_ok((write_off_receivable(:'ar3', 'Board policy CFB(LOCAL): uncollectible after 90 days') ->> 'reason') ilike '%own%', 'Write-off by the person who billed it is refused');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(write_off_receivable(:'ar3', '  ')), 'A write-off needs its basis');
select t_ok(t_allowed(write_off_receivable(:'ar3', 'Board policy CFB(LOCAL): uncollectible after 90 days')), 'Someone else writes it off, with the basis');
select t_ok((select status from receivables where id = :'ar3') = 'Written off', 'and it is closed');
select t_ok((select count(*) from receivables_aging() where receivable = :'ar2') = 1 and not exists (select 1 from receivables_aging() where receivable = :'ar3'),
  'Aging lists what is still open');

-- ===== A cancelled rental cancels its unpaid receivable =====
reset role;
select _publish('rentals.reservation.cancelled', jsonb_build_object('reservation', 'RES-T1', 'was', 'Approved'), null);
select t_ok((select status from receivables where id = :'ar2') = 'Open', 'A cancelled reservation that took money stays open for finance to settle');
select _publish('rentals.charge.billed', jsonb_build_object('reservation', 'RES-T2', 'customer', 'Chess club', 'amount', 80, 'due', current_date), null);
select _publish('rentals.reservation.cancelled', jsonb_build_object('reservation', 'RES-T2', 'was', 'Approved'), null);
select t_ok((select status from receivables where source_ref = 'RES-T2') = 'Cancelled', 'An unpaid one is cancelled with the reservation');
select _publish('rentals.charge.billed', jsonb_build_object('reservation', 'RES-T3', 'customer', 'Band boosters', 'amount', 200, 'due', current_date), null);
select _publish('rentals.payment.received', jsonb_build_object('reservation', 'RES-T3', 'amount', 200), null);
select t_ok((select status from receivables where source_ref = 'RES-T3') = 'Paid', 'A rental paid in full is paid');
