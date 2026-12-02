-- UX-06 Explain any number (0121): each explanation's inputs add up to the number, and the number is the one the
-- screen shows.
-- Run: core/tests/run.sh stacks/finance/tests/explain.test.sql
--
-- Pia: Purchasing, Specialist. Tom: Maintenance, Clerk. Ana: Accounts Payable, Clerk. Tess: Manager. Ray: Specialist.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
set role authenticated;

create function pg_temp.adds_up(e jsonb) returns boolean language sql as $$
  select e is not null and (select coalesce(sum((x ->> 'amount')::numeric), 0) from jsonb_array_elements(e -> 'inputs') x) = (e ->> 'value')::numeric
$$;

-- Something to explain: an invoice paid, a purchase order open, money received and not banked.
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'EX-1', current_date - 40, 300, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as i1 \gset
select (enter_invoice('V-LONESTAR', 'EX-2', current_date - 5, 125.50, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as i2 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(approve_invoice(:'i1')), 'An invoice is approved');
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'EX-3', current_date - 3, 77, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as i3 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(approve_invoice(:'i3')), 'and another');
select set_config('request.jwt.claim.sub', :'RAY', false);
select (create_payment_run()) ->> 'id' as run \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(release_payment_run(:'run')), 'Both are paid, so cash moves');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('199-00-5749.00-001', 'Local revenue - other', '199', '00', '5749', '001', '99', '00')), 'A revenue account exists');
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(t_allowed(save_receipt(current_date - 1, 'Riverbend Booster Club', 'Check', 1250.00, '199-00-5749.00-001', 'Gate receipts', '1043')), 'Money comes in');
select t_ok(t_allowed(save_receipt(current_date, 'Cafeteria till', 'Cash', 42.35, '199-00-5749.00-001', 'Lunch sales')), 'and more');

select set_config('request.jwt.claim.sub', :'TESS', false);

-- ===== Budget available =====
select explain_number('budget_available', 'LEGAL') as e \gset
select t_ok(pg_temp.adds_up(:'e'), 'Available: budget less spending and encumbrances adds up to the number');
select t_ok((:'e'::jsonb ->> 'value')::numeric = (select available from budget_status where key = 'LEGAL' and fiscal_year = fiscal_year()),
  'and it is the Available the Budget screen shows');
select t_ok((:'e'::jsonb ->> 'formula') like 'The budget, less%', 'with the formula in words');
select explain_number('budget_available', 'SUP') as e \gset
select t_ok(pg_temp.adds_up(:'e') and (:'e'::jsonb ->> 'value')::numeric = (select available from budget_status where key = 'SUP' and fiscal_year = fiscal_year()),
  'An account with open orders adds up too');
select t_ok(jsonb_array_length(:'e'::jsonb -> 'records') = (select count(*) from ledger l join records r on r.id = l.account where r.key = 'SUP' and l.fiscal_year = fiscal_year()),
  'and lists the ledger rows behind it');

-- ===== Encumbrance =====
select explain_number('encumbrance', 'SUP') as e \gset
select t_ok(pg_temp.adds_up(:'e') and (:'e'::jsonb ->> 'value')::numeric = (select encumbered from budget_status where key = 'SUP' and fiscal_year = fiscal_year()),
  'Encumbered: issued less released adds up to the Encumbered the Budget screen shows');

-- ===== Cash =====
select explain_number('cash', '199') as e \gset
select t_ok(pg_temp.adds_up(:'e') and (:'e'::jsonb ->> 'value')::numeric = (select balance from cash_by_fund where fund = '199'),
  'Cash: debits less credits adds up to the fund''s cash on the Overview');

-- ===== Payables aging =====
select explain_number('payables_aging', 'all') as a \gset
select explain_number('payables_aging', '0-30') as b0 \gset
select explain_number('payables_aging', '31-60') as b1 \gset
select explain_number('payables_aging', '61-90') as b2 \gset
select explain_number('payables_aging', 'over-90') as b3 \gset
select t_ok(pg_temp.adds_up(:'a') and pg_temp.adds_up(:'b0') and pg_temp.adds_up(:'b1'), 'Each aging bucket adds up from its invoices');
select t_ok((:'a'::jsonb ->> 'value')::numeric = (:'b0'::jsonb ->> 'value')::numeric + (:'b1'::jsonb ->> 'value')::numeric
          + (:'b2'::jsonb ->> 'value')::numeric + (:'b3'::jsonb ->> 'value')::numeric, 'and the buckets add up to all unpaid invoices');
select t_ok((:'a'::jsonb ->> 'value')::numeric = (select sum(coalesce(pay_amount, amount)) from invoices where status not in ('Paid', 'Voided', 'Rejected', 'Paid by card')),
  'which is every invoice not yet paid');
select t_ok(exists (select 1 from jsonb_array_elements(:'b0'::jsonb -> 'records') x where x ->> 'id' = :'i2'), 'The 5-day-old invoice is in 0 to 30');
select t_ok(not exists (select 1 from jsonb_array_elements(:'a'::jsonb -> 'records') x where x ->> 'id' = :'i1'), 'and the 40-day-old one, now paid, is in none');
select t_ok(explain_number('payables_aging', 'someday') is null, 'A bucket that does not exist explains nothing');

-- ===== Undeposited =====
select explain_number('undeposited') as e \gset
select t_ok(pg_temp.adds_up(:'e') and (:'e'::jsonb ->> 'value')::numeric = (select sum(amount) from undeposited_receipts()) and (:'e'::jsonb ->> 'value')::numeric = 1292.35,
  'Undeposited: the receipts not yet banked add up to the number on Receipts');

-- ===== It explains only what the person can see =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(coalesce((explain_number('cash', '199') ->> 'value')::numeric, 0) = 0 and coalesce((explain_number('undeposited') ->> 'value')::numeric, 0) = 0,
  'Someone outside finance sees no cash and no receipts through it');
reset role;
