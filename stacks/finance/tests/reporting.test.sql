-- BF-31 working papers and BF-33 board report and public page (0140).
-- Run: core/tests/run.sh stacks/finance/tests/reporting.test.sql
\set RAY  '00000000-0000-0000-0000-000000000014'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TOM  '00000000-0000-0000-0000-000000000011'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select slug as dslug from organizations where id = 'a0000000-0000-0000-0000-000000000001' \gset

-- Two payments this month: one to a vendor, one reimbursing an employee. Both carry a bank account and a check number.
select _employee_payee(:'TOM') as emp \gset
insert into payments (invoice, run, vendor, method, amount, bank_account, number, paid_on, status)
values ('INV-T1', 'RUN-T1', t_rec('vendor', 'V-COASTAL'), 'check', 18250, t_rec('vendor', 'V-COASTAL'), '100231', current_date, 'Issued'),
       ('INV-T2', 'RUN-T1', :'emp'::uuid, 'check', 415, t_rec('vendor', 'V-COASTAL'), '100232', current_date, 'Issued');

-- ===== BF-31 working papers =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(audit_working_papers(current_date)), 'Only finance prepares the working papers');
select set_config('request.jwt.claim.sub', :'RAY', false);
select audit_working_papers(current_date) as wp \gset
select t_ok(t_allowed(:'wp'::jsonb) and (:'wp'::jsonb -> 'trial_balance' ->> 'balanced')::boolean, 'The trial balance is in the papers, and balances');
select t_ok((:'wp'::jsonb -> 'trial_balance' ->> 'debits')::numeric = (select coalesce(sum(debit), 0) from trial_balance_as_of(current_date, null)), 'tied to the ledger');
select t_ok(:'wp'::jsonb ? 'bank_reconciliations' and :'wp'::jsonb ? 'payables' and :'wp'::jsonb ? 'receivables' and :'wp'::jsonb ? 'capital_assets',
  'Bank reconciliations, payables, receivables and the capital asset roll-forward are there');
select t_ok((:'wp'::jsonb ->> 'note') like '%no state data feed file%', 'and it says there is no data feed file');

-- ===== BF-33 the board report =====
select t_ok(jsonb_array_length(board_financial_report(current_date) -> 'payments') = 0, 'With no reporting amount set, no payments are listed');
reset role;
update settings set value = '1000' where key = 'board_report_payment_amount';
set role authenticated;
select t_ok((board_financial_report(current_date) -> 'payments' -> 0 ->> 'amount')::numeric = 18250, 'Payments at or above the district''s amount are listed');
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(save_board_financial_report(current_date)), 'A clerk does not save the report');
select set_config('request.jwt.claim.sub', :'RAY', false);
select save_board_financial_report(current_date) as br \gset
select t_ok((select encode(sha256(convert_to(snapshot::text, 'UTF8')), 'hex') from board_financial_reports where id = :'br'::jsonb ->> 'id') = :'br'::jsonb ->> 'sha256',
  'The saved report is hashed and filed');

-- ===== BF-33 the public page =====
set role anon;
select t_ok(not (public_finance(:'dslug') ->> 'open')::boolean and not (public_finance(:'dslug') ? 'register') and not (public_finance(:'dslug') ? 'budget'),
  'With the setting off, the public page shows nothing');
reset role;
update settings set value = 'true' where key = 'public_finance_page';
set role anon;
select public_finance(:'dslug') as pf \gset
select t_ok((:'pf'::jsonb ->> 'open')::boolean and jsonb_array_length(:'pf'::jsonb -> 'register') = 1, 'With it on, the register shows the vendor payment');
select t_ok((:'pf'::jsonb -> 'register' -> 0 ->> 'payee') = 'Vendor', 'without the vendor''s name until the district chooses to show names');
select t_ok(not exists (select 1 from jsonb_array_elements(:'pf'::jsonb -> 'register') r where (r ->> 'amount')::numeric = 415), 'The employee reimbursement never appears');
select t_ok(:'pf'::text !~ '100231|100232|bank_account|tax|routing|last4' and :'pf'::text !~ 'Tom', 'No bank detail, check number, tax id or employee name appears');
reset role;
update settings set value = 'true' where key = 'public_register_vendor_names';
set role anon;
select t_ok((public_finance(:'dslug') -> 'register' -> 0 ->> 'payee') = 'Coastal HVAC Supply', 'With names on, the vendor is named');
reset role;
set role authenticated;
select t_ok((select p ->> 'open' from jsonb_array_elements(district_portals(:'dslug') -> 'portals') p where p ->> 'key' = 'finance')::boolean, 'and the portal directory lists the page');
reset role;
