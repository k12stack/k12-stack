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
-- Something has to have been spent before it can be refunded. 0105 refuses a refund larger than the spending,
-- so the fixture pays PO-2300 first, which is what the refund below is a refund OF.
reset role;
insert into ledger (account, fiscal_year, kind, amount, source)
  select id, fiscal_year(), 'expense', 980.00, 'PO-2300'
    from records where kind = 'account_code' and key = '199-36-6399.00-001';
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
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
select t_ok((sign_reconciliation(:'st')) ->> 'reason' like '%banked money on it%',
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
select t_ok((record_deposit(:'dep3')) ->> 'reason' like 'The deposit has no receipts in it.%', 'An empty deposit is refused');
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

-- =====================================================================================================
-- The three controls the CFO asked for on 0104's judgment calls (0105).
-- =====================================================================================================

-- ===== 1. A refund of an expenditure restores the budget, or it is refused =====
-- Without this the campus that got a refund still had the money counted as spent: the journal credited the
-- account and nothing touched `ledger`, which is what budget_available() reads.
reset role;
-- The previous block switched the posting rules off to prove that turning posting off is a data change. Turn
-- them back on: everything below is about what posting does.
update posting_rules set active = true where event = 'finance.deposit.recorded';
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('199-11-6399.00-002', 'Supplies - instruction', '199', '11', '6399', '002', '99', '00')),
            'An instructional supplies account exists');
select (select id from records where kind = 'account_code' and key = '199-11-6399.00-002') as supp \gset
reset role;
insert into budget_lines (account, fiscal_year, amount) values (:'supp'::uuid, fiscal_year(), 5000.00)
  on conflict do nothing;
insert into ledger (account, fiscal_year, kind, amount, source) values (:'supp'::uuid, fiscal_year(), 'expense', 400.00, 'TEST-SPEND');
set role authenticated;
select t_ok(budget_available(:'supp'::uuid) = 4600.00, '400.00 of a 5,000.00 budget has been spent');

select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(save_receipt(current_date, 'Coastal Hardware', 'Check', 900.00, '199-11-6399.00-002', 'Refund bigger than the spending')),
            'A refund larger than what was spent is refused: it would leave a negative expenditure');
select t_ok((save_receipt(current_date, 'Coastal Hardware', 'Check', 900.00, '199-11-6399.00-002', 'Too big')) ->> 'reason'
              like '%negative expenditure%',
            'and the refusal says what is wrong and offers coding the rest to revenue');
select (save_receipt(current_date, 'Coastal Hardware', 'Check', 150.00, '199-11-6399.00-002', 'Refund of an overcharge')) as rf \gset
select t_ok(t_allowed(:'rf'::jsonb), 'A refund within what was spent is written');
select t_ok(((:'rf'::jsonb) -> 'effect' ->> 'left_after')::numeric = 250.00,
            'and the answer says what the account will show as spent afterwards');
select t_ok((:'rf'::jsonb) ->> 'note' like '%restores 150.00 to the budget%',
            'and promises the budget will be restored, in money rather than in jargon');
select (:'rf'::jsonb) ->> 'id' as rfid \gset
select t_ok(budget_available(:'supp'::uuid) = 4600.00, 'Writing the receipt alone changes no budget: a receipt is not a deposit');

select (open_deposit('OPER', current_date, 'SLIP-REFUND')) ->> 'id' as dep5 \gset
select t_ok(t_allowed(add_to_deposit(:'rfid', :'dep5')), 'The refund goes into a deposit');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(record_deposit(:'dep5')), 'and the manager banks it');
select t_ok(budget_available(:'supp'::uuid) = 4750.00,
            'Now the budget is restored: the campus can spend the refunded 150.00 again');
select t_ok((select ledger_entry is not null from receipts where id = :'rfid'),
            'and the receipt points at the ledger row that restored it, so the number clicks through');
select t_ok((select amount from ledger where id = (select ledger_entry from receipts where id = :'rfid')) = -150.00,
            'which is a negative expense for the current year, not a new kind of row');
select t_ok((select count(*) from journal_lines l join journal_entries e on e.id = l.entry
              where e.source = :'dep5') = 2, 'The journal entry is unchanged: two lines, cash in and the account credited');

-- Re-checked at the moment it posts, not only when the receipt was written.
select set_config('request.jwt.claim.sub', :'ANA', false);
select (save_receipt(current_date, 'Coastal Hardware', 'Check', 200.00, '199-11-6399.00-002', 'Second refund')) ->> 'id' as rf2 \gset
select (open_deposit('OPER', current_date, 'SLIP-SECOND')) ->> 'id' as dep6 \gset
select t_ok(t_allowed(add_to_deposit(:'rf2', :'dep6')), 'A second refund of 200.00 is written while 250.00 is still spent');
reset role;
insert into ledger (account, fiscal_year, kind, amount, source) values (:'supp'::uuid, fiscal_year(), 'expense', -200.00, 'TEST-OTHER');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((record_deposit(:'dep6')) ->> 'reason' like '%negative expenditure%',
            'but once something else has refunded that account, posting it is refused at the moment it posts');

-- A refund dated in another fiscal year is flagged, never refused: the right treatment is unverified.
select set_config('request.jwt.claim.sub', :'ANA', false);
select (save_receipt(current_date - 400, 'Coastal Hardware', 'Check', 50.00, '199-11-6399.00-002', 'Last year''s refund')) as rfy \gset
select t_ok(t_allowed(:'rfy'::jsonb), 'A refund from another fiscal year is allowed');
select t_ok((:'rfy'::jsonb) ->> 'confirm' like '%pause and confirm it with your auditor%',
            'and says to pause and confirm, because restoring a closed year''s budget is not right');
select t_ok((:'rfy'::jsonb) ->> 'confirm' like '%usually recorded as revenue%',
            'naming the usual treatment without claiming a citation for it');

-- ===== Clearing accounts are aged rather than left to be found at year end =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('199-00-4310.00-001', 'Cash clearing', '199', '00', '4310', '001', '99', '00')),
            'A clearing account exists');
select set_config('request.jwt.claim.sub', :'ANA', false);
select (save_receipt(current_date - 20, 'Unidentified wire', 'Wire', 2000.00, '199-00-4310.00-001', 'Wire with no sender detail yet')) as clr \gset
select t_ok((:'clr'::jsonb) ->> 'note' like '%should not stay%', 'Coding to it says the money should not stay there');
select t_ok((select count(*) from clearing_receipts()) = 1, 'and it is listed as parked in a clearing account');
select t_ok((select days_held from clearing_receipts()) = 20, 'with how long it has been parked');

-- ===== 2. The closed month still refuses, and now says how much it is holding up =====
select t_ok((select count(*) from stranded_deposits()) = 1,
            'The deposit the closed month refused is counted as stranded');
select t_ok((select amount from stranded_deposits()) = 300.00, 'with the money it is holding out of the ledger');
select t_ok((select period_reason from stranded_deposits()) is not null, 'and why that month is closed');
select t_ok((select id from stranded_deposits()) = :'dep2', 'which is the deposit record_deposit refused earlier');

-- ===== 3. Whoever wrote the receipt cannot reconcile either =====
-- This is the control that matters most: the person who wrote the receipt is the only one who knows what was
-- actually collected. Ana wrote every receipt on the statement below, and she is a clerk, so the rank already
-- stops her -- but Tess is a manager who both wrote receipts and may reconcile, which is the real hole.
select set_config('request.jwt.claim.sub', :'TESS', false);
select (save_receipt(current_date, 'Lakeview PTO', 'Check', 400.00, '199-00-5749.00-001', 'A receipt the manager wrote herself')) ->> 'id' as mrc \gset
select (open_deposit('OPER', current_date, 'SLIP-MGR')) ->> 'id' as dep7 \gset
select t_ok(t_allowed(add_to_deposit(:'mrc', :'dep7')), 'The manager writes a receipt and puts it in a deposit');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(record_deposit(:'dep7')), 'and somebody else banks it, so she never recorded the deposit');
select set_config('request.jwt.claim.sub', :'RAY', false);
-- A statement the bank would actually send: every cash movement it has not shown yet, and a closing balance
-- that therefore ties to the books. Built from the data rather than hand-typed, so the separation check below is
-- reached instead of the difference check stopping first.
select coalesce((select sum(c.balance) from cash_by_fund c join bank_cash_accounts m on m.account = c.account
                  where m.bank_account = (select id from records where kind = 'bank_account' and key = 'OPER')), 0) as book \gset
select coalesce((select jsonb_agg(jsonb_build_object('posted_date', c.entry_date, 'description', 'ITEM',
                                                     'reference', c.source, 'amount', c.amount))
                 from bank_cash_movements c
                 where c.bank_account = (select id from records where kind = 'bank_account' and key = 'OPER')
                   and c.matched_line is null), '[]'::jsonb) as lines2 \gset
select (import_bank_statement('OPER', current_date + 1, :'book'::numeric, :'lines2'::jsonb)) as imp2 \gset
select t_ok(t_allowed(:'imp2'::jsonb), 'A statement carrying every movement the bank had not shown yet is imported');
select (select id from bank_statements order by imported_at desc limit 1) as st2 \gset
select t_ok((reconciliation_state(:'st2')) ->> 'unmatched' = '0', 'Every line on it matched itself');
select t_ok((reconciliation_state(:'st2')) ->> 'difference' = '0.00',
            'and the bank and the books agree, so nothing but the separation rule can refuse a signature');
select t_ok((reconciliation_state(:'st2')) -> 'received_by' @> to_jsonb(array[:'TESS'])::jsonb,
            'The reconciliation knows who wrote the receipts, not only who banked them');
select t_ok((select recorded_by from deposits where id = :'dep7') = :'CFO'::uuid,
            'The deposit her receipt is in was banked by someone else, so only the receipt-writer check catches her on it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((sign_reconciliation(:'st2')) ->> 'reason' like '%wrote receipts that this statement covers%',
            'She is refused, and the refusal names writing the receipt rather than banking the money');
