-- Phase 9, switching over (0141): UX-09 guided setup, MG-01 import from the current system, MG-02 parallel run,
-- MG-03 cut-over checklist.
-- Run: core/tests/run.sh stacks/finance/tests/switching-over.test.sql
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
-- The general fund's control accounts, by their keys (opened first: a statement does not see rows it inserts).
select control_account('cash', '199'), control_account('fund_balance', '199'), control_account('ap', '199');
select (select key from records where id = control_account('cash', '199')) as cash,
       (select key from records where id = control_account('fund_balance', '199')) as fb,
       (select key from records where id = control_account('ap', '199')) as ap \gset
select date_trunc('month', current_date)::date as m0 \gset

-- ===== UX-09 the setup checklist =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(finance_setup_checklist()), 'Only finance staff see the setup checklist');
select set_config('request.jwt.claim.sub', :'RAY', false);
select finance_setup_checklist() as sc \gset
select t_ok(not (:'sc'::jsonb ->> 'complete')::boolean and (:'sc'::jsonb ->> 'total')::int = 8, 'Eight steps, and a new district is not done');
select t_ok((select (x ->> 'done')::boolean from jsonb_array_elements(:'sc'::jsonb -> 'steps') x where x ->> 'key' = 'accounts'), 'The chart of accounts step reads what is already loaded');
select t_ok((select not (x ->> 'done')::boolean and x ->> 'unlocks' like 'Investments%' from jsonb_array_elements(:'sc'::jsonb -> 'steps') x where x ->> 'key' = 'investment_policy'),
  'Until the district''s own investment policy is loaded, the step is open and says it unlocks investments');
select t_ok((select (x ->> 'done')::boolean from jsonb_array_elements(:'sc'::jsonb -> 'steps') x where x ->> 'key' = 'approvers'), 'Two people and a manager in Accounts Payable count as approvers named');
select t_ok(not exists (select 1 from jsonb_array_elements(:'sc'::jsonb -> 'steps') x where coalesce(x ->> 'unlocks', '') = ''), 'Every step says what it unlocks');

-- ===== MG-01 open purchase orders =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(import_open_po('P-0001', 'V-COASTAL', 'SUP', 'maintenance', 1250)), 'A clerk does not bring orders over');
select set_config('request.jwt.claim.sub', :'RAY', false);
select budget_available(t_rec('account_code', 'SUP')) as avail0 \gset
select import_open_po('P-0001', 'V-COASTAL', 'SUP', 'maintenance', 1250, current_date - 40) as po \gset
select t_ok(t_allowed(:'po'::jsonb) and (select status from purchase_orders where id = :'po'::jsonb ->> 'id') = 'Issued', 'An open order is issued here');
select t_ok(budget_available(t_rec('account_code', 'SUP')) = :avail0 - 1250, 'and its open amount is encumbered this year');
select t_ok(not t_allowed(import_open_po('P-0001', 'V-COASTAL', 'SUP', 'maintenance', 1250)), 'The same order is never brought over twice');
select t_ok(not t_allowed(import_open_po('P-0002', 'V-NOBODY', 'SUP', 'maintenance', 10)), 'An unknown vendor is refused');

-- ===== MG-01 open invoices: on hold, posted nothing, confirmed by a second person =====
select (select count(*) from journal_lines) as jl0 \gset
select import_open_invoice('V-COASTAL', 'OLD-501', current_date - 20, 840, 'SUP', 'P-0001') as inv \gset
select t_ok((select status from invoices where id = :'inv'::jsonb ->> 'id') = 'On hold', 'A carried-over invoice arrives on hold');
select t_ok((select count(*) from journal_lines) = :jl0, 'and posts nothing, since its liability is in the opening balance');
select t_ok(not t_allowed(import_open_invoice('V-COASTAL', 'OLD-501', current_date - 20, 840, 'SUP')), 'The same invoice is not brought over twice');
select t_ok(not t_allowed(confirm_carried_invoice(:'inv'::jsonb ->> 'id')), 'A specialist cannot confirm it for payment (wrong role)');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(confirm_carried_invoice(:'inv'::jsonb ->> 'id')), 'A manager who did not import it confirms it');
select t_ok((select status from invoices where id = :'inv'::jsonb ->> 'id') = 'Ready to pay' and (select count(*) from journal_lines) = :jl0, 'It is ready to pay and still posted nothing');
select import_open_invoice('V-LONESTAR', 'OLD-777', current_date - 5, 300, 'LEGAL') as inv2 \gset
select t_ok(not t_allowed(confirm_carried_invoice(:'inv2'::jsonb ->> 'id')), 'No one confirms an invoice they imported themselves');

-- ===== MG-01 opening balances: the import preview, one entry per fund, a second person posts =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select import_rows('opening_balances', jsonb_build_array(
  jsonb_build_object('as_of', :'m0', 'account_key', :'cash', 'debit', '250000'),
  jsonb_build_object('as_of', :'m0', 'account_key', 'NO-SUCH', 'credit', '5'),
  jsonb_build_object('as_of', :'m0', 'account_key', :'fb', 'credit', '249160')), false, 'opening.csv') as prev \gset
select t_ok(not (:'prev'::jsonb ->> 'allowed')::boolean and (:'prev'::jsonb ->> 'errors')::int = 1, 'The preview names the one row that will not load');
select t_ok((select r ->> 'message' from jsonb_array_elements(:'prev'::jsonb -> 'results') r where (r ->> 'row')::int = 2) like '%no account NO-SUCH%', 'and says why');
select t_ok(not exists (select 1 from opening_balances), 'Nothing loads from a check run');

-- Out of balance by 840 on purpose: the open invoice's liability is missing.
select import_rows('opening_balances', jsonb_build_array(
  jsonb_build_object('as_of', :'m0', 'account_key', :'cash', 'debit', '250000'),
  jsonb_build_object('as_of', :'m0', 'account_key', :'fb', 'credit', '249160')), true, 'opening.csv') as imp \gset
select t_ok((:'imp'::jsonb ->> 'allowed')::boolean and (:'imp'::jsonb -> 'results' -> 1 ->> 'message') like '%out by 840%', 'The lines load, and the running total says the fund is out by 840');
select set_config('request.jwt.claim.sub', :'TESS', false);
select post_opening_balance('199') as p1 \gset
select t_ok(not t_allowed(:'p1'::jsonb) and (:'p1'::jsonb ->> 'reason') like 'Fund 199 is out of balance%', 'An opening balance that does not balance per fund is refused');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(add_opening_balance_line(:'m0', :'ap', null, 840, 'Open invoices')), 'The missing liability is added');
select t_ok(not t_allowed(add_opening_balance_line(:'m0' ::date + 1, :'ap', null, 1)), 'A fund''s lines all carry the same date');
select t_ok(not t_allowed(post_opening_balance('199')), 'The person who loaded it cannot post it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(post_opening_balance('199')), 'A second person posts the balanced fund');
select t_ok((select source from journal_entries where id = (select entry from opening_balances where fund = '199')) = 'opening_balance', 'as one entry with source opening_balance');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(add_opening_balance_line(:'m0', :'cash', 1, null)), 'A posted opening balance takes no more lines');

-- Opening cash in the bank reconciliation: the starting book balance, never a deposit in transit.
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(save_bank_account('OPER', 'Operating account', 'Gulf Coast State Bank', 'Operating', '4417', array[:'cash'])), 'The operating account holds the general fund''s cash');
select set_config('request.jwt.claim.sub', :'RAY', false);
select import_bank_statement('OPER', current_date, 250000, jsonb_build_array(jsonb_build_object('amount', -10, 'description', 'Service fee'))) ->> 'id' as st \gset
select reconciliation_state(:'st') as rs \gset
select t_ok((:'rs'::jsonb ->> 'book_balance')::numeric = 250000, 'Opening cash is the book balance in the bank reconciliation');
select t_ok((:'rs'::jsonb ->> 'deposits_in_transit')::numeric = 0, 'and is not a deposit in transit');

-- ===== MG-01 history summaries =====
select t_ok(t_allowed(save_history_summary(fiscal_year() - 1, 'SUP', 150000, 142310.55)), 'Last year''s budget and actual are kept');
select t_ok(not t_allowed(save_history_summary(fiscal_year(), 'SUP', 1, 1)), 'History is for years before this one');

-- ===== MG-02 parallel run =====
reset role;
create temp table _ours as select account_key, ours from parallel_run_diff(current_date);
grant select on _ours to authenticated;
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((select count(*) from parallel_run_diff(current_date)) > 0, 'Before the old trial balance is loaded, every account with a balance differs');
select count(*) from _ours o, lateral (select load_old_trial_balance_line(current_date, o.account_key, o.ours)) x;
select t_ok((select count(*) from parallel_run_diff(current_date)) = 0, 'An identical trial balance shows no differences');
select t_ok(t_allowed(load_old_trial_balance_line(current_date, :'cash', 249000)), 'One account in the old system is changed');
select parallel_run_diff(current_date) as d1 \gset
select t_ok((select count(*) from parallel_run_diff(current_date)) = 1, 'and exactly one difference shows');
select t_ok((select difference = 1000 and entries is not null from parallel_run_diff(current_date)), 'with the amount and the entries behind it');

-- ===== MG-03 cut-over checklist =====
select (:'m0'::date + interval '1 month')::date as cut \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(start_cutover(:'cut')), 'Someone outside finance does not start a cut-over');
select set_config('request.jwt.claim.sub', :'RAY', false);
select start_cutover(:'cut') ->> 'id' as plan \gset
select t_ok((select count(*) from cutover_steps where plan = :'plan') = 4, 'The checklist has four dated steps');
select t_ok(not t_allowed(complete_cutover_step(:'plan', 2)), 'Steps go in order');
select t_ok(not t_allowed(complete_cutover_step(:'plan', 1)), 'The freeze needs a note saying how and when');
select t_ok(t_allowed(complete_cutover_step(:'plan', 1, 'Old system read-only from 5 pm the day before')), 'Freeze');
select t_ok(t_allowed(complete_cutover_step(:'plan', 2)), 'Final import: every opening balance is posted');
select t_ok(not t_allowed(complete_cutover_step(:'plan', 3)), 'The tie-out is refused while the parallel run shows a difference');
select t_ok(t_allowed(load_old_trial_balance_line(current_date, :'cash', 250000)), 'The difference is cleared');
select t_ok(t_allowed(complete_cutover_step(:'plan', 3)), 'Tie-out');
select t_ok(not t_allowed(sign_cutover(:'plan')), 'A specialist does not sign off');
select set_config('request.jwt.claim.sub', :'CFO', false);
select sign_cutover(:'plan') as sg \gset
select t_ok(t_allowed(:'sg'::jsonb) and (select status from cutover_plans where id = :'plan') = 'Signed', 'The chief over finance signs off');
select t_ok((select encode(sha256(convert_to(snapshot::text, 'UTF8')), 'hex') = sha256 and document is not null from cutover_plans where id = :'plan'),
  'and the checklist is archived and hashed');

-- With the opening balances in, the setup checklist marks that step done.
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((select (x ->> 'done')::boolean from jsonb_array_elements(finance_setup_checklist() -> 'steps') x where x ->> 'key' = 'opening_balances'), 'The setup checklist sees the opening balances');

-- A bill brought over is in the run's total, and the run can be released (0605)
select id as inv_paid, amount as inv_amount from invoices where status = 'Ready to pay' and note like 'Carried over%' limit 1 \gset
select create_payment_run() ->> 'id' as crun \gset
select t_ok((select run = :'crun' and pay_amount = :inv_amount from invoices where id = :'inv_paid') and (select total >= :inv_amount from payment_runs where id = :'crun'), 'A bill brought over is counted in the payment run');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(release_payment_run(:'crun')), 'and the chief releases it');
select t_ok((select status = 'Paid' from invoices where id = :'inv_paid')
  and (select sum(amount) = :inv_amount from ledger where source = :'inv_paid' and kind = 'expense'), 'It is paid and in the ledger at what the bill says');
reset role;
