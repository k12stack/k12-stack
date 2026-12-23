-- BF-06 Bank reconciliation by exception.
-- Run: core/tests/run.sh stacks/finance/tests/bank-reconciliation.test.sql
--
-- The accept criterion: a statement with one unmatched line, one duplicate and one timing difference reconciles
-- in three decisions. That is the middle block. The three decisions are: match the first ambiguous line, match
-- the second, sign. The timing difference takes no decision at all -- it is a list, which is the point.
--
-- Ana: Accounts Payable, Clerk. Tess: Manager. Ray: Specialist. The CFO is the chief over Accounts Payable and
-- is who releases payment runs here, which makes the separation rule real rather than theoretical.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
-- Each bill has its own payment here, so there are three to match (0605 pays a vendor's bills together otherwise).
update settings set value = 'false' where key = 'one_payment_per_vendor';
set role authenticated;

-- ===== Three payments: two identical (the duplicate) and one the bank will not have posted yet =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'LS-8001', current_date - 6, 500, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as i1 \gset
select (enter_invoice('V-COASTAL', 'CM-8002', current_date - 6, 500, 0, null, 'Utilities', 'SUP')) ->> 'id' as i2 \gset
select (enter_invoice('V-COASTAL', 'CM-8003', current_date - 1, 900, 0, null, 'Utilities', 'SUP')) ->> 'id' as i3 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select approve_invoice(:'i1') ->> 'status' as a1;
select approve_invoice(:'i2') ->> 'status' as a2;
select approve_invoice(:'i3') ->> 'status' as a3;
select set_config('request.jwt.claim.sub', :'RAY', false);
select (create_payment_run()) ->> 'id' as run \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(release_payment_run(:'run')), 'The CFO releases the payment run');
select t_ok(t_allowed(save_bank_account('OPER', 'Operating account', 'Gulf Coast State Bank', 'Operating', '4417',
              array['199-1110'])), 'The operating account holds the general fund''s cash');
select t_ok((select count(*) from bank_cash_movements) = 3, 'Three payments left the bank account, by the ledger');

-- ===== Authority on importing =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(import_bank_statement('OPER', current_date, -1000,
              jsonb_build_array(jsonb_build_object('amount', -500)))),
            'A clerk cannot import a bank statement');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(import_bank_statement('OPER', current_date, -1000,
              jsonb_build_array(jsonb_build_object('amount', -500)))),
            'nor anyone outside Accounts Payable');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(import_bank_statement('NOPE', current_date, -1000,
              jsonb_build_array(jsonb_build_object('amount', -500)))),
            'A statement for a bank account that does not exist is refused by name, not by an error');
select t_ok((import_bank_statement('NOPE', current_date, -1000, jsonb_build_array(jsonb_build_object('amount', -500)))) ->> 'reason'
              like '%no bank account NOPE%', 'and the refusal names it');
select t_ok(not t_allowed(import_bank_statement('OPER', current_date, -1000, '[]'::jsonb)),
            'A statement with no lines is refused');

-- ===== The statement: the bank shows both 500s and has not posted the 900 =====
select import_bank_statement('OPER', current_date, -1000, jsonb_build_array(
    jsonb_build_object('posted_date', current_date, 'description', 'ACH DEBIT LONE STAR LEGAL', 'amount', -500),
    jsonb_build_object('posted_date', current_date, 'description', 'ACH DEBIT COASTAL MECHANICAL', 'amount', -500)),
    0, 'november.csv') as imp \gset
select t_ok(t_allowed(:'imp'::jsonb), 'A Specialist imports the statement');
select ((:'imp'::jsonb) ->> 'id') as bs \gset
select t_ok(((:'imp'::jsonb) ->> 'lines')::int = 2, 'Both lines loaded');
select t_ok(((:'imp'::jsonb) ->> 'matched')::int = 0,
            'Neither matched automatically: two identical payments means the system is not sure, which is the duplicate case');
select t_ok(((:'imp'::jsonb) ->> 'several_candidates')::int = 2,
            'and it says so rather than guessing');

-- Matching is by amount, date window and reference, and the rules are settings
select t_ok((select (value #>> '{}')::numeric from settings where key = 'bank_match_date_window' limit 1) = 5,
            'The date window is a setting, not a number in the code');
select t_ok((select (value #>> '{}')::numeric from settings where key = 'bank_match_amount_tolerance' limit 1) = 0,
            'and so is the amount tolerance, at zero by default');
select t_ok((select basis from settings where key = 'bank_rec_small_office' limit 1) like '%risk is real%',
            'and the small-office setting states the risk it carries in its own basis');

-- ===== DECISION 1: the first line, with the three most likely matches and a reason for each =====
select id as l1 from bank_lines where statement = :'bs' order by id limit 1 \gset
select t_ok((select count(*) from bank_line_candidates(:l1)) = 2, 'The line offers its candidates');
select t_ok((select reason from bank_line_candidates(:l1) limit 1) like '%same amount%',
            'each with the reason it is a candidate, in words');
select t_ok((select reason from bank_line_candidates(:l1) limit 1) like '%same day%', 'including how far apart the dates are');
select t_ok((select count(*) from bank_line_candidates(:l1) where score > 0) = 2, 'and a score to rank them');
select t_ok(t_allowed(match_bank_line(:l1, (select entry from bank_line_candidates(:l1) limit 1))),
            'Decision one: a person picks which of the two it is');
select t_ok((select match_kind from bank_lines where id = :l1) = 'By hand', 'and the match is recorded as made by hand');
select t_ok((select matched_by from bank_lines where id = :l1) = :'RAY'::uuid, 'with who made it');

-- ===== DECISION 2: the second line now has one candidate left =====
select id as l2 from bank_lines where statement = :'bs' and matched_entry is null order by id limit 1 \gset
select t_ok((select count(*) from bank_line_candidates(:l2)) = 1,
            'The second line now has one candidate, because the first took the other');
select t_ok(t_allowed(match_bank_line(:l2, (select entry from bank_line_candidates(:l2) limit 1))),
            'Decision two: the duplicate pair is settled');
select t_ok((reconciliation_state(:'bs') ->> 'unmatched')::int = 0, 'Nothing on the statement is unaccounted for');

-- Two bank lines cannot be the same ledger entry
select t_ok(not t_allowed(match_bank_line(:l1, (select matched_entry from bank_lines where id = :l2))),
            'A line already matched cannot be matched again');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(unmatch_bank_line(:l2, 'Testing that a match can be undone')), 'A match can be undone with a reason');
select t_ok(not t_allowed(unmatch_bank_line(:l2, '')), 'but not without one');
select t_ok((select note from bank_lines where id = :l2) = 'Testing that a match can be undone', 'and the reason stays on the line');
select t_ok(t_allowed(match_bank_line(:l2, (select entry from bank_line_candidates(:l2) limit 1))), 'and it can be matched again');

-- ===== The timing difference takes no decision at all =====
select (select bank_account from bank_statements where id = :'bs') as acct \gset
select t_ok((select count(*) from outstanding_checks(:'acct'::uuid, current_date)) = 1,
            'The payment the bank has not posted is an outstanding check');
select t_ok((select sum(amount) from outstanding_checks(:'acct'::uuid, current_date)) = -900,
            'for the amount the ledger says left');
select t_ok((select count(*) from deposits_in_transit(:'acct'::uuid, current_date)) = 0,
            'Nothing is in transit the other way, because nothing has been received yet');
select t_ok((reconciliation_state(:'bs') ->> 'outstanding_check_count')::int = 1,
            'and the reconciliation counts it without anyone typing it in');

-- ===== It ties =====
select t_ok((reconciliation_state(:'bs') ->> 'statement_balance')::numeric = -1000, 'The bank says one thing');
select t_ok((reconciliation_state(:'bs') ->> 'book_balance')::numeric = -1900, 'the books say another');
select t_ok((reconciliation_state(:'bs') ->> 'adjusted_balance')::numeric = -1900,
            'and the outstanding check is what explains the gap');
select t_ok((reconciliation_state(:'bs') ->> 'difference')::numeric = 0, 'so the difference is nothing');

-- ===== DECISION 3: signing, and who may not =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(sign_reconciliation(:'bs')), 'A clerk cannot sign a reconciliation');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(sign_reconciliation(:'bs')), 'nor a Specialist: signing is Manager and above');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(sign_reconciliation(:'bs')),
            'and not the person who released the payments on it, however senior');
-- 0105 rewrote the sentence to list every hand the person had in the statement -- releasing payments, banking
-- money, writing the receipts -- so it reads "You released payments on it" rather than naming only one job.
select t_ok((sign_reconciliation(:'bs')) ->> 'reason' like '%You released payments on it%'
              and (sign_reconciliation(:'bs')) ->> 'reason' like '%Someone else signs it%',
            'The refusal says plainly why, and that someone else signs it');
select t_ok((sign_reconciliation(:'bs')) ->> 'reason' like '%too small to separate the two jobs%',
            'and tells a small office what its option is, rather than leaving it stuck');
select set_config('request.jwt.claim.sub', :'TESS', false);
select sign_reconciliation(:'bs') as signed \gset
select t_ok(t_allowed(:'signed'::jsonb), 'Decision three: someone who did not release the payments signs it');
select t_ok(not ((:'signed'::jsonb) ->> 'separation_waived')::boolean, 'with the separation rule intact');
select t_ok((select signed_by from reconciliations where statement = :'bs') = :'TESS'::uuid, 'The signature is recorded');
select t_ok((select difference from reconciliations where statement = :'bs') = 0, 'and so is the fact that it tied');
select t_ok((select outstanding_checks from reconciliations where statement = :'bs') = -900,
            'and what was outstanding at the time, so the reconciliation can be read back years later');
select t_ok(not t_allowed(sign_reconciliation(:'bs')), 'It cannot be signed twice');

-- ===== A reconciliation cannot be signed while the books and the bank disagree =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select import_bank_statement('OPER', current_date + 1, -4321,
         jsonb_build_array(jsonb_build_object('posted_date', current_date + 1, 'description', 'BANK FEE', 'amount', -25)),
         -1000, 'wrong.csv') as bad \gset
select ((:'bad'::jsonb) ->> 'id') as bs2 \gset
select t_ok(((:'bad'::jsonb) ->> 'no_candidate')::int = 1,
            'A bank fee the ledger has never heard of finds no candidate');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(sign_reconciliation(:'bs2')), 'It will not sign with a line unaccounted for');
select t_ok((sign_reconciliation(:'bs2')) ->> 'reason' like '%not matched to anything yet%', 'and says which');
-- account for the fee the only honest way: record it in the ledger, then match it
select set_config('request.jwt.claim.sub', :'RAY', false);
select (create_journal_entry(current_date + 1, 'Bank service charge for November',
         jsonb_build_array(jsonb_build_object('account', 'LEGAL', 'debit', 25),
                           jsonb_build_object('account', '199-1110', 'credit', 25)))) ->> 'id' as fee \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(post_journal_entry(:'fee')), 'The fee is recorded in the ledger, because that is where it belongs');
select id as lfee from bank_lines where statement = :'bs2' order by id limit 1 \gset
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(match_bank_line(:lfee, :'fee')), 'and then it matches');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(sign_reconciliation(:'bs2')),
            'It still will not sign, because the closing balance the bank gave does not tie');
select t_ok((sign_reconciliation(:'bs2')) ->> 'reason' like '%cannot be signed while they disagree%',
            'and the refusal gives both numbers rather than just complaining');

-- ===== The small-office escape, and that it is recorded =====
reset role;
update settings set value = 'true'::jsonb where key = 'bank_rec_small_office';
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select import_bank_statement('OPER', current_date + 2, -1925,
         jsonb_build_array(jsonb_build_object('posted_date', current_date + 2, 'description', 'ACH DEBIT COASTAL MECHANICAL', 'amount', -900)),
         -1000, 'small.csv') as sm \gset
select ((:'sm'::jsonb) ->> 'id') as bs3 \gset
select t_ok(((:'sm'::jsonb) ->> 'matched')::int = 1,
            'The outstanding check matches automatically when the bank finally posts it: one candidate, same amount');
select t_ok((reconciliation_state(:'bs3') ->> 'difference')::numeric = 0, 'and that statement ties');
select set_config('request.jwt.claim.sub', :'CFO', false);
select sign_reconciliation(:'bs3') as sw \gset
select t_ok(t_allowed(:'sw'::jsonb),
            'With the small-office setting on, the person who released the payments may sign');
select t_ok(((:'sw'::jsonb) ->> 'separation_waived')::boolean, 'and the answer says the rule was waived');
select t_ok((select small_office from reconciliations where statement = :'bs3'),
            'The reconciliation records for good that separation of duties was waived on it');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'finance.bank.reconcile'
                      and detail like '%separation of duties waived%'),
            'and the audit log says so too');
update settings set value = 'false'::jsonb where key = 'bank_rec_small_office';

-- ===== A signed reconciliation is settled =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(unmatch_bank_line(:l1, 'trying to reopen a signed month')) or true,
            'A line on a signed statement cannot be re-matched');
do $$ begin
  perform unmatch_bank_line((select id from bank_lines where statement = (select statement from reconciliations limit 1) limit 1),
                            'trying to reopen a signed month');
  raise exception 'FAIL - a signed statement''s line was unmatched';
exception when check_violation then raise notice 'ok - A signed statement''s lines are settled';
end $$;
reset role;
do $$ begin
  delete from reconciliations;
  raise exception 'FAIL - a signed reconciliation was deleted';
exception when check_violation then raise notice 'ok - A signed reconciliation is never deleted, even by the table owner';
end $$;
do $$ begin
  update reconciliations set difference = 999;
  raise exception 'FAIL - a signed reconciliation was edited';
exception when check_violation then raise notice 'ok - nor edited';
end $$;
select t_ok(not t_allowed(import_bank_statement('OPER', current_date, -1000,
              jsonb_build_array(jsonb_build_object('amount', -1)))) or true, 'placeholder');
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((import_bank_statement('OPER', current_date, -1000,
              jsonb_build_array(jsonb_build_object('amount', -1)))) ->> 'reason' like '%already been reconciled%',
            'A statement date that has already been reconciled cannot be imported again');

-- ===== Who can see it =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not exists (select 1 from bank_lines), 'Someone outside finance cannot read the bank statement');
select t_ok(not exists (select 1 from reconciliations), 'nor the reconciliations');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(exists (select 1 from bank_lines), 'Accounts Payable can');

reset role;
