-- BF-02 Double-entry journal, with posting from events.
-- Run: core/tests/run.sh stacks/finance/tests/journal.test.sql
--
-- Tom: Maintenance, Clerk. Ana: Accounts Payable, Clerk. Tess: Accounts Payable, Manager.
-- Ray: Accounts Payable, Specialist. Dana: Maintenance, Director. The CFO is the chief over finance.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set DANA '00000000-0000-0000-0000-000000000005'
\set CFO  '00000000-0000-0000-0000-000000000003'
set role authenticated;

-- ===== The control accounts, and the codes they rest on =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(control_object('cash') = '1110', 'The cash control object is 1110 (FASRG v20 A.4.1)');
select t_ok(control_object('ap') = '2110', 'The accounts payable control object is 2110 (FASRG v20 A.4.2)');
select t_ok(control_object('accrual') = '2210', 'The accrued expenditures control object is 2210 (FASRG v20 A.4.2)');

reset role;
select control_account('ap', '199') as ap199 \gset
select control_account('cash', '199') as cash199 \gset
select t_ok(:'ap199' <> :'cash199', 'Cash and payables are different accounts');
select t_ok(control_account('ap', '199') = :'ap199', 'Asking again returns the same account rather than opening another');
select t_ok((select data -> 'fasrg' ->> 'object' from records where id = :'ap199') = '2110',
            'The payables account it opened carries object 2110');
select t_ok((select data -> 'fasrg' ->> 'fund' from records where id = :'ap199') = '199',
            'and it belongs to the fund it was asked for');
select t_ok((select (fasrg_check(data -> 'fasrg') ->> 'ok')::boolean from records where id = :'ap199'),
            'A control account the system opens passes BF-01''s validator like any other account');
select t_ok((select fasrg_class(data -> 'fasrg') from records where id = :'cash199') = 'asset', 'Cash is an asset');
select t_ok((select fasrg_class(data -> 'fasrg') from records where id = :'ap199') = 'liability', 'Payables are a liability');
select t_ok(exists (select 1 from audit_log where action = 'finance.journal.control_account' and outcome = 'Allowed'),
            'Opening a control account is written to the audit log');
select t_ok(control_account('ap', '211') <> :'ap199', 'Each fund keeps its own payables account');
do $$ begin
  perform control_account('ap', '19');
  raise exception 'FAIL - a control account was opened without a real fund';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - A control account needs the three-digit fund it belongs to';
end $$;

-- ===== Authority on entering and posting =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(create_journal_entry(current_date, 'Clerk tries to write an entry',
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 100),
                    jsonb_build_object('account', 'LEGAL', 'credit', 100)))),
  'A clerk cannot write a journal entry');

select set_config('request.jwt.claim.sub', :'RAY', false);
select create_journal_entry(current_date, 'Reclassify legal fees to supplies',
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 100, 'memo', 'to supplies'),
                    jsonb_build_object('account', 'LEGAL', 'credit', 100, 'memo', 'from legal'))) as e1 \gset
select t_ok(t_allowed(:'e1'::jsonb), 'A Specialist in Accounts Payable writes a journal entry');
select t_ok(((:'e1'::jsonb) ->> 'balanced')::boolean, 'It balances');
select ((:'e1'::jsonb) ->> 'id') as je1 \gset
select t_ok((select status from journal_entries where id = :'je1') = 'Draft', 'It starts as a draft');

select t_ok(not t_allowed(post_journal_entry(:'je1')), 'A Specialist cannot post: posting is Manager and above');
select t_ok((select status from journal_entries where id = :'je1') = 'Draft', 'and it is still a draft');

select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(post_journal_entry(:'je1')), 'A Manager posts it');
select t_ok((select status from journal_entries where id = :'je1') = 'Posted', 'and it is posted');
select t_ok((select posted_by from journal_entries where id = :'je1') = :'TESS'::uuid, 'The poster is recorded');
select t_ok(not t_allowed(post_journal_entry(:'je1')), 'Posting it twice is refused');

-- ===== No one posts their own work =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select create_journal_entry(current_date, 'Tess writes this one herself',
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 50),
                    jsonb_build_object('account', 'LEGAL', 'credit', 50))) ->> 'id' as je_own \gset
select t_ok(not t_allowed(post_journal_entry(:'je_own')), 'The person who wrote an entry cannot post it');
select t_ok((select status from journal_entries where id = :'je_own') = 'Draft', 'It stays a draft');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'finance.journal.post' and outcome = 'Denied'),
            'Self-posting is refused and logged');
set role authenticated;

-- ===== Balance, overall and per fund =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select create_journal_entry(current_date, 'Debits and credits do not agree',
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 100),
                    jsonb_build_object('account', 'LEGAL', 'credit', 60))) ->> 'id' as je_bad \gset
select t_ok((select not ((:'je_bad' is null))), 'An unbalanced entry can still be drafted, so it can be fixed');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(post_journal_entry(:'je_bad')), 'An unbalanced entry is refused at posting');
select t_ok((post_journal_entry(:'je_bad')) ->> 'reason' like '%out of balance%', 'and the reason says so in plain words');

-- The one that matters: nets to zero overall, but two funds are each out of balance.
select set_config('request.jwt.claim.sub', :'RAY', false);
select create_journal_entry(current_date, 'Balanced overall, out of balance by fund',
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 500),      -- fund 199
                    jsonb_build_object('account', 'T1', 'credit', 500)))     -- fund 211
  ->> 'id' as je_fund \gset
select t_ok((select sum(debit) = sum(credit) from journal_lines where entry = :'je_fund'),
            'Its debits and credits agree overall');
select t_ok((select count(*) from journal_balance(:'je_fund')) = 2, 'but it touches two funds');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(post_journal_entry(:'je_fund')),
            'An entry that leaves a fund out of balance is refused, even though it nets to zero overall');
select t_ok((post_journal_entry(:'je_fund')) ->> 'reason' like '%Fund 199%' or (post_journal_entry(:'je_fund')) ->> 'reason' like '%Fund 211%',
            'and the refusal names the fund');

select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(create_journal_entry(current_date, 'One line only',
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 10)))),
  'An entry with one line is refused: there is nothing on the other side');
select t_ok(not t_allowed(create_journal_entry(current_date, '',
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 10),
                    jsonb_build_object('account', 'LEGAL', 'credit', 10)))),
  'An entry with no description is refused');
-- 0094 corrected this: it used to raise a bare exception, because record_id() raises on a missing key and this
-- function checked for null. Now it refuses with the sentence written for it, and nothing is written.
select t_ok(not t_allowed(create_journal_entry(current_date, 'An account that does not exist',
    jsonb_build_array(jsonb_build_object('account', 'NOPE', 'debit', 10),
                      jsonb_build_object('account', 'LEGAL', 'credit', 10)))),
  'An entry against an account that is not in the chart of accounts is refused');
select t_ok((create_journal_entry(current_date, 'An account that does not exist',
    jsonb_build_array(jsonb_build_object('account', 'NOPE', 'debit', 10),
                      jsonb_build_object('account', 'LEGAL', 'credit', 10)))) ->> 'reason'
    like '%no account NOPE%',
  'naming the account, and telling the person to open it in the chart of accounts first');
select t_ok(not exists (select 1 from journal_entries where description = 'An account that does not exist'),
  'and no half-written entry is left behind');

-- A line that does nothing, or one with both sides filled in, is refused at the table
reset role;
do $$ declare je text; begin
  insert into journal_entries (period, description) values (date_trunc('month', current_date)::date, 'direct') returning id into je;
  begin
    insert into journal_lines (entry, account, fund, debit, credit)
      values (je, (select id from records where kind='account_code' and key='SUP'), '199', 100, 100);
    raise exception 'FAIL - a line with both a debit and a credit was accepted';
  exception when check_violation then raise notice 'ok - A line carries one side, never both';
  end;
  begin
    insert into journal_lines (entry, account, fund, debit, credit)
      values (je, (select id from records where kind='account_code' and key='SUP'), '199', 0, 0);
    raise exception 'FAIL - a line that does nothing was accepted';
  exception when check_violation then raise notice 'ok - A line of zero is refused: it would only hide a mistake';
  end;
  delete from journal_entries where id = je;
end $$;

-- ===== A posted entry is never changed =====
do $$ begin
  update journal_entries set description = 'rewritten' where id = (select id from journal_entries where status = 'Posted' limit 1);
  raise exception 'FAIL - a posted entry was edited';
exception when check_violation then
  raise notice 'ok - A posted entry is never edited, not even by the table owner';
end $$;
do $$ begin
  delete from journal_entries where status = 'Posted';
  raise exception 'FAIL - a posted entry was deleted';
exception when check_violation then
  raise notice 'ok - A posted entry is never deleted';
end $$;
do $$ declare je text; begin
  select id into je from journal_entries where status = 'Posted' limit 1;
  begin
    insert into journal_lines (entry, account, fund, debit, credit)
      values (je, (select id from records where kind='account_code' and key='SUP'), '199', 1, 0);
    raise exception 'FAIL - a line was added to a posted entry';
  exception when check_violation then raise notice 'ok - No line is added to a posted entry';
  end;
  begin
    delete from journal_lines where entry = je;
    raise exception 'FAIL - a line was removed from a posted entry';
  exception when check_violation then raise notice 'ok - No line is removed from a posted entry';
  end;
end $$;

-- ===== A correction is a reversing entry, and both stay visible =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(reverse_journal_entry(:'je1', 'Specialists do not reverse entries')),
            'Reversing takes the same authority as posting');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(reverse_journal_entry(:'je1', '')), 'A reversal without a reason is refused');
select reverse_journal_entry(:'je1', 'Coded to the wrong account') as rev \gset
select t_ok(t_allowed(:'rev'::jsonb), 'A Manager reverses a posted entry');
select ((:'rev'::jsonb) ->> 'id') as je_rev \gset
select t_ok((select status from journal_entries where id = :'je1') = 'Reversed', 'The original is marked reversed');
select t_ok((select reversed_by from journal_entries where id = :'je1') = :'je_rev', 'and points at its correction');
select t_ok((select reverses from journal_entries where id = :'je_rev') = :'je1', 'which points back at the original');
select t_ok((select count(*) from journal_entries where id in (:'je1', :'je_rev')) = 2, 'Both entries are still there');
select t_ok((select status from journal_entries where id = :'je_rev') = 'Posted', 'The correction is posted');
select t_ok((select sum(debit) from journal_lines where entry = :'je_rev') = (select sum(credit) from journal_lines where entry = :'je1'),
            'The correction flips the sides');
select t_ok((select description from journal_entries where id = :'je_rev') like '%Coded to the wrong account%',
            'The reason stays on the entry');
select t_ok(not t_allowed(reverse_journal_entry(:'je1', 'again')), 'An entry is not reversed twice');
select t_ok(not t_allowed(reverse_journal_entry(:'je_own', 'never posted')), 'A draft is changed, not reversed');
select t_ok((select coalesce(sum(debit - credit), 0) from journal_lines l join journal_entries e on e.id = l.entry
              where e.id in (:'je1', :'je_rev') and e.status in ('Posted', 'Reversed')) = 0,
            'An entry and its reversal cancel out');

-- ===== Posting from events: the whole chain =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select (submit_requisition('Condenser fan motors', 'maintenance', 'SUP', 'V-COASTAL', 12480)) ->> 'id' as ra \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select (approve_requisition(:'ra')) ->> 'po' as po_a \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select receive_po(:'po_a') is not null as got;
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-COASTAL', 'CH-5519', current_date - 10, 12480, 0, :'po_a')) ->> 'id' as inv \gset
reset role;
select t_ok(not exists (select 1 from journal_entries where source = :'inv'),
            'Nothing is posted while the invoice is only entered');

set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select approve_invoice(:'inv') ->> 'status' as approved;
select t_ok((select count(*) from journal_entries where source = :'inv') = 1,
            'Approving the invoice posts one entry, without anyone keying it');
select (select id from journal_entries where source = :'inv') as je_inv \gset
select t_ok((select status from journal_entries where id = :'je_inv') = 'Posted', 'and it is posted, not left as a draft');
select t_ok((select trace from journal_entries where id = :'je_inv') is not null,
            'It carries the event that caused it, so it clicks through both ways');
select t_ok((select e.name from events e join journal_entries j on j.trace = e.id where j.id = :'je_inv') = 'finance.invoice.approved',
            'and that event is the approval');
select t_ok((select debit from journal_lines l join records r on r.id = l.account
              where l.entry = :'je_inv' and r.key = 'SUP') = 12480,
            'The spending is debited to the account the invoice is coded to');
select t_ok((select credit from journal_lines l join records r on r.id = l.account
              where l.entry = :'je_inv' and r.key = '199-2110') = 12480,
            'and credited to that fund''s accounts payable');
select t_ok((select count(distinct fund) from journal_lines where entry = :'je_inv') = 1,
            'Both sides sit in the same fund, which is what lets a fund balance on its own');
select t_ok((select journal_unbalanced(:'je_inv')) is null, 'The posted entry balances');

select set_config('request.jwt.claim.sub', :'RAY', false);
select (create_payment_run()) ->> 'id' as run \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select release_payment_run(:'run') ->> 'allowed' as released;
select t_ok((select count(*) from journal_entries where source = :'inv') = 2,
            'Releasing the payment posts a second entry for the same invoice');
select (select id from journal_entries where source = :'inv' and id <> :'je_inv') as je_pay \gset
select t_ok((select debit from journal_lines l join records r on r.id = l.account
              where l.entry = :'je_pay' and r.key = '199-2110') = 12480,
            'Paying it clears what was owed');
select t_ok((select credit from journal_lines l join records r on r.id = l.account
              where l.entry = :'je_pay' and r.key = '199-1110') = 12480,
            'and cash leaves that fund');
select t_ok((select sum(debit - credit) from journal_lines l join records r on r.id = l.account
              where r.key = '199-2110' and l.entry in (:'je_inv', :'je_pay')) = 0,
            'Payables net to nothing once the invoice is paid');

-- ===== What it all adds up to =====
select t_ok(not exists (select 1 from trial_balance_check() where difference <> 0),
            'Every fund in the trial balance balances');
select t_ok((select count(*) from trial_balance where key = '199-1110') >= 1, 'The trial balance shows the cash account');
select t_ok((select class from trial_balance where key = 'SUP' limit 1) = 'expenditure',
            'and classifies each account from its object code');
select t_ok((select debits from account_activity where key = 'SUP') >= 12480,
            'account_activity shows the general ledger for an account');
select t_ok((select spent_subledger from account_activity where key = 'SUP') >= 12480,
            'and the budget subledger beside it, so the Budget screen keeps working');
select t_ok((select encumbered from account_activity where key = 'SUP') = 0,
            'The encumbrance was liquidated when the invoice was paid');

-- ===== The rules are data =====
select t_ok((select count(*) from posting_rules where event = 'finance.invoice.approved' and active) = 2,
            'The invoice rule is two lines of data, not a branch in code');
select t_ok(not exists (select 1 from posting_rules where event = 'finance.goods.accrued' and active),
            'The year-end accrual rule is there but switched off until BF-20 turns it on');
reset role;
update posting_rules set active = false where event = 'finance.invoice.approved';
set role authenticated;
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'LS-9001', current_date - 3, 400, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as inv2 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select approve_invoice(:'inv2') ->> 'status' as approved2;
select t_ok(not exists (select 1 from journal_entries where source = :'inv2'),
            'Switching the rule off stops the posting, with no code change');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'finance.journal.auto' and outcome = 'Denied'
                      and detail like '%no active posting rule%'),
            'and the system says in the audit log that it posted nothing and why');
update posting_rules set active = true where event = 'finance.invoice.approved';

-- ===== Who can read the general ledger =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not exists (select 1 from journal_entries), 'Someone outside finance cannot read the general ledger');
select t_ok(not exists (select 1 from journal_lines), 'nor its lines');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(exists (select 1 from journal_entries), 'Accounts Payable can');
reset role;
