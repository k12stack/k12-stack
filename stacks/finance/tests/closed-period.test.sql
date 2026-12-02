-- BF-03 Refuse posting into a closed period.
-- Run: core/tests/run.sh stacks/finance/tests/closed-period.test.sql
--
-- The accept criterion is the first block: close a month, try to post into it, refused; reopen, allowed.
-- The rest is the part the work order does not spell out and that matters more -- what happens to a posting
-- that comes from an event, which has already happened and cannot be refused without losing it.
--
-- Tess: Accounts Payable, Manager. Ray: Accounts Payable, Specialist. Tom: Maintenance, Clerk.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set DANA '00000000-0000-0000-0000-000000000005'
\set CFO  '00000000-0000-0000-0000-000000000003'

-- Last month, which has ended and so can be closed.
select to_char(date_trunc('month', current_date) - interval '1 month', 'YYYY-MM-DD') as lastm \gset
select to_char(date_trunc('month', current_date), 'YYYY-MM-DD') as thism \gset

set role authenticated;

-- ===== Before anything is closed =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not period_is_closed(:'lastm'::date), 'A month nobody has closed is not closed');
select t_ok(period_closed_reason(:'lastm'::date) is null, 'and there is nothing to say about it');
select t_ok((period_status(:'lastm'::date) ->> 'status') = 'Open', 'Its status reads as open');
select t_ok(first_open_month(:'lastm'::date) = :'lastm'::date, 'The first open month from it is itself');

-- A draft dated into last month, written before the close
select create_journal_entry(:'lastm'::date, 'Reclassify last month',
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 75),
                    jsonb_build_object('account', 'LEGAL', 'credit', 75))) as e_pre \gset
select ((:'e_pre'::jsonb) ->> 'id') as je_pre \gset
select t_ok(((:'e_pre'::jsonb) ->> 'period_closed') is null, 'A draft in an open month says nothing about the period');

-- ===== Close the month =====
-- Closing a month is finance.period.close, which is Director and above. The CFO is the chief over Accounts
-- Payable, so the close and the reopen go through them; posting stays with the Manager.
-- This district lets a month close with a draft still in it, which is its choice to make (0111,
-- settings.month_close_blockers): what this file tests is what happens to that draft afterwards.
reset role;
update settings set value = '["funds_out_of_balance", "bank_accounts_unreconciled"]' where key = 'month_close_blockers';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select close_period(:'lastm'::date, 'Closed by the test') as closed \gset
select t_ok(t_allowed(:'closed'::jsonb), 'The month closes');
select t_ok(period_is_closed(:'lastm'::date), 'and now reads as closed');
select t_ok((period_status(:'lastm'::date) ->> 'closed_by_name') is not null, 'The status names whoever closed it');
select t_ok(period_closed_reason(:'lastm'::date) like '%is closed. Reopen the month first.%',
            'The refusal sentence says to reopen the month first');
select t_ok(period_closed_reason(:'lastm'::date) like '%closed it on%',
            'and names who closed it and when, so a person knows who to ask');
select t_ok(not period_is_closed(:'thism'::date), 'Closing last month does not close this one');

-- ===== The accept criterion: a person cannot post into it =====
select t_ok(not t_allowed(post_journal_entry(:'je_pre')), 'The draft dated into the closed month will not post');
select t_ok((post_journal_entry(:'je_pre')) ->> 'reason' like '%Reopen the month first%', 'and it says why');
select t_ok((select status from journal_entries where id = :'je_pre') = 'Draft', 'It is still a draft');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'finance.journal.post' and outcome = 'Denied'
                      and detail like '%' || :'je_pre' || '%'),
            'The refusal is in the audit log against that entry');
set role authenticated;

-- A new draft dated into the closed month can still be written, and says so up front
select set_config('request.jwt.claim.sub', :'RAY', false);
select create_journal_entry(:'lastm'::date, 'Written against a closed month on purpose',
  jsonb_build_array(jsonb_build_object('account', 'SUP', 'debit', 10),
                    jsonb_build_object('account', 'LEGAL', 'credit', 10))) as e_shut \gset
select t_ok(t_allowed(:'e_shut'::jsonb), 'A draft can still be prepared for a closed month');
select t_ok(((:'e_shut'::jsonb) ->> 'period_closed') like '%Reopen the month first%',
            'but the answer says the month is closed, rather than letting someone find out at posting');

-- ===== Reopen, and it posts =====
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(reopen_period(:'lastm'::date, 'The test needs it open again')), 'The month reopens');
select t_ok(not period_is_closed(:'lastm'::date), 'and is no longer closed');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(post_journal_entry(:'je_pre')), 'Now the entry posts');
select t_ok((select status from journal_entries where id = :'je_pre') = 'Posted', 'and it is posted');

-- ===== A reversal belongs to the month you are in =====
select set_config('request.jwt.claim.sub', :'CFO', false);
select close_period(:'lastm'::date, 'Closed again') ->> 'allowed' as reclosed;
select t_ok(period_is_closed(:'lastm'::date), 'The month is closed again, with a posted entry inside it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select reverse_journal_entry(:'je_pre', 'Coded wrongly, found after the close') as rev \gset
select t_ok(t_allowed(:'rev'::jsonb),
            'An entry posted in a month since closed can still be reversed: the correction belongs to this month');
select ((:'rev'::jsonb) ->> 'id') as je_rev \gset
select t_ok((select period from journal_entries where id = :'je_rev') = :'thism'::date,
            'and the reversal is dated into the open month, not the closed one');
select t_ok((select period from journal_entries where id = :'je_pre') = :'lastm'::date,
            'while the original keeps the month it was posted in');

-- ===== An event is redated, never refused =====
-- An invoice dated inside the closed month, approved now. The money is owed either way.
select set_config('request.jwt.claim.sub', :'TOM', false);
select (submit_requisition('Belts and filters', 'maintenance', 'SUP', 'V-COASTAL', 980)) ->> 'id' as ra \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select (approve_requisition(:'ra')) ->> 'po' as po \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select receive_po(:'po') is not null as got;
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-COASTAL', 'CH-6001', (:'lastm'::date + 5), 980, 0, :'po')) ->> 'id' as inv \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select approve_invoice(:'inv') ->> 'status' as st;

select (select id from journal_entries where source = :'inv') as je_auto \gset
select t_ok(:'je_auto' <> '', 'Approving an invoice dated in a closed month still posts an entry');
select t_ok((select status from journal_entries where id = :'je_auto') = 'Posted',
            'and it is posted, not dropped: the event happened, so it belongs in the books');
select t_ok((select period from journal_entries where id = :'je_auto') = :'thism'::date,
            'It lands in the earliest open month');
select t_ok((select description from journal_entries where id = :'je_auto') like '%was already closed%',
            'and says on its face that it was redated, and out of which month');
select t_ok((select description from journal_entries where id = :'je_auto') like '%' || to_char(:'lastm'::date, 'FMMonth YYYY') || '%',
            'naming the closed month it came from');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'finance.journal.auto' and outcome = 'Allowed'
                      and detail like '%already closed%'),
            'The redating is in the audit log too');
set role authenticated;
select t_ok(not exists (select 1 from trial_balance_check() where difference <> 0),
            'The trial balance still balances in every fund after a redated entry');

-- ===== The budget subledger is checked as well =====
-- A ledger row is dated by when it is written, so closing the month in progress stops new ones.
select set_config('request.jwt.claim.sub', :'CFO', false);
select close_period(:'thism'::date, 'Closing the month in progress, which a district would not normally do') ->> 'allowed' as this_closed;
select t_ok(not period_is_closed(:'thism'::date),
            'A month that has not ended yet cannot be closed at all, so the subledger is safe by default');

-- Force it, the way only the table owner could, to prove the guard is at the table and not in a function
reset role;
insert into fiscal_periods (fiscal_year, month_start, status, closed_by, note)
  values (fiscal_year(:'thism'::date), :'thism'::date, 'Closed', null, 'forced by the test')
  on conflict (org_id, month_start) do update set status = 'Closed';
do $$ begin
  insert into ledger (account, fiscal_year, kind, amount, source)
    values ((select id from records where kind = 'account_code' and key = 'SUP'), fiscal_year(current_date), 'expense', 5, 'test');
  raise exception 'FAIL - a budget ledger row was written into a closed month';
exception when check_violation then
  raise notice 'ok - The budget ledger refuses a row in a closed month, at the table';
end $$;
select t_ok((select count(*) from ledger where source = 'test') = 0, 'and nothing was written');

-- With this month closed too, an event has nowhere honest to go: it waits as a draft rather than guessing
set role authenticated;
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'LS-6100', (:'lastm'::date + 6), 120, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as inv2 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select approve_invoice(:'inv2') ->> 'status' as st2;
select (select id from journal_entries where source = :'inv2') as je_wait \gset
select t_ok(:'je_wait' <> '', 'When every month is closed the entry is still written');
select t_ok((select status from journal_entries where id = :'je_wait') = 'Draft',
            'but it waits as a draft instead of being posted into a closed month');
select t_ok((select description from journal_entries where id = :'je_wait') like '%Waiting:%',
            'and says it is waiting, and what to do about it');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'finance.journal.auto' and outcome = 'Denied'
                      and detail like '%held as a draft%'),
            'The audit log says it was held and why');

-- Clean the forced close back off so the rest of the checks read a normal district
delete from fiscal_periods where month_start = :'thism'::date and note = 'forced by the test';
select t_ok(not period_is_closed(:'thism'::date), 'The forced close is removed again');

-- ===== The checklist tells the truth about a month =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select period_checklist(:'lastm'::date) as c \gset
select t_ok(((:'c'::jsonb) ->> 'closed')::boolean, 'The checklist says the month is closed');
select t_ok(((:'c'::jsonb) ? 'ended'), 'and keeps the key close_period depends on');
select t_ok(((:'c'::jsonb) ? 'draft_runs') and ((:'c'::jsonb) ? 'expense_total') and ((:'c'::jsonb) ? 'pos_not_received'),
            'with every key the General ledger screen reads');
select t_ok(((:'c'::jsonb) ? 'journal_drafts'), 'It now also counts journal entries left as drafts');
select t_ok(((:'c'::jsonb) ? 'funds_out_of_balance'), 'and funds that do not balance');
select t_ok(((:'c'::jsonb) ->> 'journal_drafts')::int >= 2,
            'and it counts the drafts sitting in that month: the one prepared for it, and the one that had nowhere to go');
select t_ok((period_checklist((:'lastm'::date - interval '1 month')::date) ->> 'journal_drafts')::int = 0,
            'while a month with no drafts in it counts none');

reset role;
