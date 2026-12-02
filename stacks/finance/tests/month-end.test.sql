-- BF-08 (first part) Month-end close: what has to be true before a month can close (0111).
-- Run: core/tests/run.sh stacks/finance/tests/month-end.test.sql
--
-- Tess: Accounts Payable, Manager. Ray: Accounts Payable, Specialist. The CFO is the chief over finance.
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
select (date_trunc('month', current_date) - interval '1 month')::date as lastm \gset
select (date_trunc('month', current_date) - interval '1 day')::date as lastm_end \gset

set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
reset role;
select control_account('cash', '199') as cash \gset
set role authenticated;
select t_ok(t_allowed(save_account_code('199-00-5749.00-001', 'Local revenue - other', '199', '00', '5749', '001', '99', '00')),
  'A local revenue account exists');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(save_bank_account('OPER', 'Operating account', 'Gulf Coast State Bank', 'Operating', '4417', array['199-1110'])),
  'The operating account holds the general fund''s cash');
select t_ok(t_allowed(save_bank_account('PAYR', 'Payroll account', 'Gulf Coast State Bank', 'Payroll', '5520', array[]::text[])),
  'A second bank account exists and nothing has moved through it');

-- ===== The original keys still mean what they meant =====
select period_checklist(:'lastm'::date) as c0 \gset
select t_ok((:'c0'::jsonb) ?& array['month', 'ended', 'closed', 'draft_runs', 'ready_unpaid', 'invoices_open', 'transfers_waiting',
    'pos_not_received', 'ledger_entries', 'expense_total', 'journal_drafts', 'funds_out_of_balance'],
  'Every key the checklist had before is still there');
select t_ok((:'c0'::jsonb ->> 'bank_accounts_unreconciled')::int = 0 and (select count(*) from period_blockers(:'lastm'::date)) = 0,
  'With no cash moved, no bank account needs reconciling and nothing blocks the close');
select t_ok((:'c0'::jsonb ->> 'payables_out_of_tie')::numeric = 0 and (:'c0'::jsonb ->> 'encumbrance_out_of_tie')::numeric = 0,
  'Payables and encumbrances agree with their subledgers');

-- ===== Cash moved last month and nobody has reconciled it =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select create_journal_entry(:'lastm'::date + 4, 'Money received last month',
  jsonb_build_array(jsonb_build_object('account', '199-1110', 'debit', 500), jsonb_build_object('account', '199-00-5749.00-001', 'credit', 500))) ->> 'id' as je \gset
select t_ok((period_checklist(:'lastm'::date) ->> 'journal_drafts')::int = 1, 'A draft entry is counted');
select t_ok((select sentence from period_blockers(:'lastm'::date) where key = 'journal_drafts') like '%1 journal entry%still a draft%',
  'and it blocks the close, in a sentence that says how many');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(close_period(:'lastm'::date, 'try')), 'The month cannot close with a draft in it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(post_journal_entry(:'je')), 'The entry is posted');

select t_ok((period_checklist(:'lastm'::date) ->> 'bank_accounts_unreconciled')::int = 1,
  'One bank account had cash move in the month with no signed reconciliation');
select t_ok((select count(*) from period_blockers(:'lastm'::date) where key = 'bank_accounts_unreconciled') = 1
        and (select sentence from period_blockers(:'lastm'::date) where key = 'bank_accounts_unreconciled') like '%Operating account%4417%',
  'The blocker names the account, and the account nothing moved through is not one');
select set_config('request.jwt.claim.sub', :'CFO', false);
select close_period(:'lastm'::date, 'try') as refused \gset
select t_ok(not t_allowed(:'refused'::jsonb) and (:'refused'::jsonb ->> 'reason') like '%Operating account%4417%',
  'The month cannot close, and the reason names the bank account');

-- ===== A statement that stops short of month end does not count; one that covers it, signed, does =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select import_bank_statement('OPER', :'lastm_end'::date, 500, jsonb_build_array(
    jsonb_build_object('posted_date', :'lastm'::date + 5, 'description', 'DEPOSIT', 'amount', 500)), 0, 'last-month.csv') ->> 'id' as bs \gset
select t_ok((period_checklist(:'lastm'::date) ->> 'bank_accounts_unreconciled')::int = 1, 'An imported statement that nobody signed still blocks');
select set_config('request.jwt.claim.sub', :'TESS', false);
select match_bank_lines(:'bs');
select t_ok(t_allowed(sign_reconciliation(:'bs')), 'The reconciliation through month end is signed');
select t_ok((period_checklist(:'lastm'::date) ->> 'bank_accounts_unreconciled')::int = 0 and (select count(*) from period_blockers(:'lastm'::date)) = 0,
  'and nothing blocks the close any more');

-- ===== Which steps block is the district's choice, and changing it is on the record =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select create_journal_entry(:'lastm'::date + 6, 'Another draft', jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 10), jsonb_build_object('account', 'LEGAL', 'credit', 10))) ->> 'id' as je2 \gset
reset role;
update settings set value = '["funds_out_of_balance", "bank_accounts_unreconciled"]' where key = 'month_close_blockers';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok((select count(*) from period_blockers(:'lastm'::date)) = 0 and (period_checklist(:'lastm'::date) ->> 'journal_drafts')::int = 1,
  'A step the district took off its list is still counted and no longer blocks');
select close_period(:'lastm'::date, 'Closed by the test') as closed \gset
select t_ok(t_allowed(:'closed'::jsonb), 'The month closes');
select t_ok((select carried ->> 'bank_accounts_unreconciled' from fiscal_periods where month_start = :'lastm'::date) = '0'
        and (select carried ->> 'journal_drafts' from fiscal_periods where month_start = :'lastm'::date) = '1',
  'What the checklist said at closing is stored with the month, including the draft that was let through');
select t_ok(not t_allowed(reopen_period(:'lastm'::date, '')), 'Reopening still needs a reason');
select t_ok(t_allowed(reopen_period(:'lastm'::date, 'Found a missing entry')), 'and with one, the month reopens');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'finance.period.close' and outcome = 'Denied'), 'The refused close is in the audit log');
