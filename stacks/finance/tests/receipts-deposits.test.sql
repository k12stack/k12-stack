-- BF-21 Receipts and deposits: money coming in.
-- Run: core/tests/run.sh stacks/finance/tests/receipts-deposits.test.sql
--
-- The accept criterion: three receipts across two funds, including a refund of an expenditure, go to the bank as
-- one deposit, post as one balanced journal entry, show up as a deposit in transit without anyone entering them
-- twice, and match the bank's single credit. And whoever banked the money cannot sign the reconciliation.
--
-- Ana: Accounts Payable, Clerk. Tess: Manager. Ray: Specialist. Tom: Purchasing, so outside this department.
-- The CFO is the chief over Accounts Payable.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
set role authenticated;

-- ===== The accounts the money can be coded to =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('199-00-5749.00-001', 'Local revenue - other', '199', '00', '5749', '001', '99', '00')),
            'A local revenue account exists in the general fund');
select t_ok(t_allowed(save_account_code('240-00-5751.00-001', 'Food service sales', '240', '00', '5751', '001', '99', '00')),
            'and a food service sales account in fund 240');
select t_ok(t_allowed(save_account_code('199-36-6399.00-001', 'Supplies - co-curricular', '199', '36', '6399', '001', '99', '00')),
            'and the expenditure account a refund will come back to');
select control_account('cash', '199') as cash199 \gset
select control_account('cash', '240') as cash240 \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(save_bank_account('OPER', 'Operating account', 'Gulf Coast State Bank', 'Operating', '4417',
              array['199-1110', '240-1110'])),
            'One operating account holds both funds'' cash, which is how a district pools cash (BF-05)');

-- ===== What a receipt may be coded to =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok((receipt_account_check(:'cash199'::uuid)) ->> 'allowed' = 'false',
            'A receipt cannot be coded to cash: a receipt already debits cash');
select t_ok((save_receipt(current_date, 'Someone', 'Cash', 10, '199-1110', 'Cash to cash')) ->> 'reason'
              like '%already debits cash%',
            'and the refusal says why rather than naming a rule number');
select t_ok(not t_allowed(save_receipt(current_date, 'Someone', 'Cash', 10, '199-00-5749.00-999', 'No such account')),
            'An account code that does not exist is refused, with where to open it');
select t_ok(not t_allowed(save_receipt(current_date + 1, 'Someone', 'Cash', 10, '199-00-5749.00-001', 'Tomorrow')),
            'A receipt cannot be dated in the future');
select t_ok(not t_allowed(save_receipt(current_date, 'Someone', 'Cash', -10, '199-00-5749.00-001', 'Negative')),
            'A negative receipt is a payment going out, not a receipt');
select t_ok(not t_allowed(save_receipt(current_date, '', 'Cash', 10, '199-00-5749.00-001', 'No payer')),
            'A receipt says who the money came from');

-- ===== Three receipts, two funds, one of them a refund of an expenditure =====
select (save_receipt(current_date - 2, 'Riverbend Booster Club', 'Check', 1250.00, '199-00-5749.00-001',
          'Gate receipts, October 18 game', '1043')) as r1 \gset
select (save_receipt(current_date - 2, 'Cafeteria till', 'Cash', 842.35, '240-00-5751.00-001',
          'Lunch sales, week of October 14')) as r2 \gset
select (save_receipt(current_date - 1, 'Coastal Hardware', 'Check', 120.00, '199-36-6399.00-001',
          'Refund of an overcharge on PO-2300', '88431')) as r3 \gset
select t_ok(t_allowed(:'r1'::jsonb) and t_allowed(:'r2'::jsonb) and t_allowed(:'r3'::jsonb), 'A clerk writes three receipts');
select t_ok((:'r1'::jsonb) ->> 'class' = 'revenue', 'Gate money is revenue');
select t_ok((:'r3'::jsonb) ->> 'class' = 'expenditure'
              and (:'r3'::jsonb) ->> 'note' like '%reduces an expenditure%',
            'A vendor refund is named as reducing an expenditure, not called revenue');
select (:'r1'::jsonb) ->> 'id' as rc1 \gset
select (:'r2'::jsonb) ->> 'id' as rc2 \gset
select (:'r3'::jsonb) ->> 'id' as rc3 \gset

-- ===== Money in a drawer is visible before it is banked =====
select t_ok((select count(*) from undeposited_receipts()) = 3, 'All three are listed as not yet banked');
select t_ok((select sum(amount) from undeposited_receipts()) = 2212.35, 'and the total is what was collected');
select t_ok((select count(*) from journal_lines) = 0, 'Nothing has reached the ledger yet: a receipt is not a deposit');

-- ===== The trip to the bank =====
select (open_deposit('OPER', current_date, 'SLIP-9901')) ->> 'id' as dep \gset
select t_ok(:'dep' is not null, 'A clerk opens a deposit');
select t_ok(t_allowed(add_to_deposit(:'rc1', :'dep')) and t_allowed(add_to_deposit(:'rc2', :'dep'))
            and t_allowed(add_to_deposit(:'rc3', :'dep')), 'and puts all three receipts in it');
select t_ok((deposit_state(:'dep')) ->> 'total' = '2212.35', 'The deposit totals what the three receipts say');
select t_ok((deposit_state(:'dep')) -> 'funds_not_in_this_bank_account' = '[]'::jsonb,
            'Both funds'' cash accounts are held by this bank account, so it can be reconciled');
select t_ok(not t_allowed(record_deposit(:'dep')), 'A clerk cannot record the deposit: that posts to the ledger');

-- ===== Recording it posts one entry for the whole deposit =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select (record_deposit(:'dep')) as rec \gset
select t_ok(t_allowed(:'rec'::jsonb), 'A manager records that the money reached the bank');
select (select entry from deposits where id = :'dep') as je \gset
select t_ok(:'je' is not null and :'je' <> '', 'and it posted a journal entry');
select t_ok((select status from journal_entries where id = :'je') = 'Posted', 'which is posted, not left a draft');
select t_ok((select count(*) from journal_lines where entry = :'je') = 6,
            'Six lines: cash in and the coded account credited, for each of the three receipts');
select t_ok(journal_unbalanced(:'je') is null, 'The entry balances, and balances inside each fund on its own (0091)');
select t_ok((select sum(debit) from journal_lines l join records r on r.id = l.account
              where l.entry = :'je' and r.data -> 'fasrg' ->> 'object' = control_object('cash')) = 2212.35,
            'Cash is debited by the whole deposit');
select t_ok((select sum(credit) from journal_lines where entry = :'je' and fund = '240') = 842.35,
            'and the food service fund is credited only its own share');
select t_ok((select count(distinct fund) from journal_lines where entry = :'je') = 2, 'Two funds in one deposit');

-- ===== A recorded deposit is settled =====
select t_ok(not t_allowed(add_to_deposit(:'rc1', :'dep')), 'Nothing more goes into a deposit that has been banked');
select t_ok(not t_allowed(remove_from_deposit(:'rc1')), 'and nothing comes out of it');
select t_ok(not t_allowed(void_receipt(:'rc1', 'Changed my mind')), 'A banked receipt is not voided; it is reversed');
do $$ begin
  update receipts set amount = 1 where id = (select id from receipts order by id limit 1);
  raise exception 'FAIL - a receipt in a recorded deposit was changed';
exception when insufficient_privilege then null; end $$;
select t_ok(true, 'The table itself refuses to change a receipt that has posted');
select t_ok((select count(*) from undeposited_receipts()) = 0, 'Nothing is waiting to be banked any more');

-- ===== It reconciles against the bank's single credit, with no second entry =====
select t_ok((select count(*) from deposits_in_transit((select id from records where kind = 'bank_account' and key = 'OPER'), current_date)) = 1,
            'The deposit shows as one deposit in transit until the bank shows it');
select set_config('request.jwt.claim.sub', :'RAY', false);
select (import_bank_statement('OPER', current_date, 2212.35,
          jsonb_build_array(jsonb_build_object('posted_date', current_date, 'description', 'Deposit',
                                               'reference', :'dep', 'amount', 2212.35)))) as imp \gset
select t_ok((:'imp'::jsonb) ->> 'matched' = '1', 'The bank''s one credit matches the deposit automatically');
select t_ok((select count(*) from deposits_in_transit((select id from records where kind = 'bank_account' and key = 'OPER'), current_date)) = 0,
            'and it is no longer in transit');

-- ===== Whoever banked the money does not reconcile it =====
select (select id from bank_statements order by imported_at desc limit 1) as st \gset
select t_ok((reconciliation_state(:'st')) -> 'deposited_by' @> to_jsonb(array[:'TESS'])::jsonb,
            'The reconciliation knows who banked the money');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((sign_reconciliation(:'st')) ->> 'reason' like '%banked money on this statement%',
            'and refuses her signature on it, naming banking rather than payments');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(sign_reconciliation(:'st')), 'Someone who did not bank it signs it');
select t_ok((select deposited_by @> array[:'TESS'::uuid] from reconciliations where statement = :'st'),
            'and the signed reconciliation records who banked it, so an auditor can see the separation held');

-- ===== Voiding before the bank, which is what a receipt book is for =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select (save_receipt(current_date, 'Walk-in', 'Cash', 25.00, '199-00-5749.00-001', 'Lost library book')) ->> 'id' as rc4 \gset
select t_ok(not t_allowed(void_receipt(:'rc4', 'Wrong amount')), 'A clerk does not void a receipt; a specialist corrects entries');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(void_receipt(:'rc4', '')), 'Voiding says why');
select t_ok(t_allowed(void_receipt(:'rc4', 'Written for the wrong amount; replaced')), 'A specialist voids it with a reason');
select t_ok((select voided_at is not null and void_reason is not null from receipts where id = :'rc4'),
            'The receipt number stays on file, voided and with its reason: that is the point of a numbered receipt');
select t_ok((select count(*) from undeposited_receipts()) = 0, 'and a voided receipt is not money waiting to be banked');

-- ===== A closed month is refused here, not redated (the inverse of BF-03's automatic case) =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select (save_receipt(current_date - 40, 'Booster Club', 'Check', 300.00, '199-00-5749.00-001', 'Old gate money')) ->> 'id' as rc5 \gset
select (open_deposit('OPER', current_date - 40, 'SLIP-OLD')) ->> 'id' as dep2 \gset
select t_ok(t_allowed(add_to_deposit(:'rc5', :'dep2')), 'An old receipt goes into a backdated deposit');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(record_deposit(:'dep2')), 'Someone outside Accounts Payable cannot record a deposit');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(close_period(date_trunc('month', current_date - 40)::date)), 'The district closes that month');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((record_deposit(:'dep2')) ->> 'reason' like 'Reopen the month first%',
            'and the deposit into it is refused with BF-03''s sentence, not quietly redated into an open month');
select t_ok((select entry is null and status = 'Draft' from deposits where id = :'dep2'),
            'Nothing posted, so the closed month''s trial balance is untouched');

-- ===== An empty deposit, and one the bank account cannot hold =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select (open_deposit('OPER', current_date, 'SLIP-EMPTY')) ->> 'id' as dep3 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((record_deposit(:'dep3')) ->> 'reason' = 'The deposit has no receipts in it.', 'An empty deposit is refused');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('211-00-5929.00-001', 'Federal revenue', '211', '00', '5929', '001', '99', '00')),
            'A fund the operating account does not hold gets an account');
select set_config('request.jwt.claim.sub', :'ANA', false);
select (save_receipt(current_date, 'TEA', 'ACH', 5000.00, '211-00-5929.00-001', 'Title I draw')) ->> 'id' as rc6 \gset
select t_ok(t_allowed(add_to_deposit(:'rc6', :'dep3')), 'and a receipt coded to it goes into the deposit');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((record_deposit(:'dep3')) ->> 'reason' like '%could not be reconciled%',
            'Recording it is refused: cash would land in a fund this bank account cannot see');

-- ===== Turning the posting off is a data change (BF-02's principle) =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select (save_receipt(current_date, 'Booster Club', 'Check', 75.00, '199-00-5749.00-001', 'Programme sales')) ->> 'id' as rc7 \gset
select (open_deposit('OPER', current_date, 'SLIP-OFF')) ->> 'id' as dep4 \gset
select add_to_deposit(:'rc7', :'dep4') ->> 'allowed' as _a \gset
reset role;
update posting_rules set active = false where event = 'finance.deposit.recorded';
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(record_deposit(:'dep4')), 'With the rules off the deposit is still recorded');
select t_ok((select entry is null from deposits where id = :'dep4'), 'and nothing posts, because the rule is data and it is off');
reset role;
