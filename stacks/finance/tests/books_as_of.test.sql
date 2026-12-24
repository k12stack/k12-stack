-- Last month's statement is signed while this month's checks are being written (0722).
-- Run: core/tests/run.sh stacks/finance/tests/books_as_of.test.sql
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
update settings set value = 'false' where key = 'one_payment_per_vendor';
set role authenticated;
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'LS-8101', current_date - 6, 500, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as i1 \gset
select (enter_invoice('V-COASTAL', 'CM-8102', current_date - 6, 900, 0, null, 'Utilities', 'SUP')) ->> 'id' as i2 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(approve_invoice(:'i1')), 'One bill is approved');
select set_config('request.jwt.claim.sub', :'RAY', false);
select (create_payment_run()) ->> 'id' as run1 \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(release_payment_run(:'run1')), 'and paid');
select set_config('request.jwt.claim.sub', :'TESS', false);
select approve_invoice(:'i2') ->> 'status' as a2;
select set_config('request.jwt.claim.sub', :'RAY', false);
select (create_payment_run()) ->> 'id' as run2 \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(release_payment_run(:'run2')), 'A second bill is paid');
select t_ok(t_allowed(save_bank_account('OPER', 'Operating account', 'Gulf Coast State Bank', 'Operating', '4417', array['199-1110'])), 'from the same account');
-- The first check was written before the statement's last day, the second after it
reset role;
set session_replication_role = replica;
update journal_entries e set entry_date = current_date - 5 from payments p where p.entry = e.id and p.run = :'run1';
set session_replication_role = origin;
select t_ok((select count(distinct entry_date) from journal_entries e join payments p on p.entry = e.id) = 2, 'The two checks have two dates');
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select (import_bank_statement('OPER', current_date - 2, -500, jsonb_build_array(jsonb_build_object('posted_date', current_date - 4, 'description', 'CHECK LONE STAR LEGAL', 'amount', -500)), 0, 'last-month.csv')) ->> 'id' as bs \gset
select t_ok((select bool_and(balance = -1400) from cash_by_bank_account where key = 'OPER'), 'The account holds both checks today');
select t_ok((reconciliation_state(:'bs') ->> 'book_balance')::numeric = -500, 'but on the statement''s last day the books held only the first');
select t_ok((reconciliation_state(:'bs') ->> 'difference')::numeric = 0 and (reconciliation_state(:'bs') ->> 'outstanding_check_count')::int = 0, 'so they agree with the bank');

-- The board report counts cash to the end of its own month
select t_ok((select (x ->> 'balance')::numeric from jsonb_array_elements(board_financial_report(current_date) -> 'cash') x) = -1400
        and (select (x ->> 'balance')::numeric from jsonb_array_elements(board_financial_report((current_date - interval '2 months')::date) -> 'cash') x) = 0,
            'The board report for an earlier month leaves out what was paid since');
select t_ok(audit_working_papers(current_date) ->> 'note' like 'There is no state data feed%', 'The working papers say who prepared them once');

-- ===== Totals under a list =====
reset role;
update payments set status = 'Voided', void_reason = 'test', voided_at = now() where run = :'run2';
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((select r ->> 'total' = '2' and (r -> 'sums' ->> 'amount')::numeric = 500 from run_report('{"source":"payments","columns":["number","amount","status"],"sums":true}') r), 'A voided check is listed and not in the total');
select t_ok((select jsonb_typeof(r -> 'sums' -> 'amount') = 'null' from run_report('{"source":"payments","columns":["amount"],"sums":true,"filters":[{"k":"status","op":"is","v":"Voided"}]}') r), 'and voided checks alone have none');
reset role;
insert into ledger (account, fiscal_year, kind, amount, source) select id, fiscal_year(), k, 100, 'test' from records, unnest(array['encumbrance', 'expense']) k where kind = 'account_code' and key = 'SUP';
set role authenticated;
select t_ok((select jsonb_typeof(r -> 'sums' -> 'amount') = 'null' and (r ->> 'total')::int > 1 from run_report('{"source":"ledger","columns":["kind","amount"],"sums":true}') r), 'Encumbrances and spending are not added together');
select t_ok((select (r -> 'sums' ->> 'amount')::numeric >= 100 from run_report('{"source":"ledger","columns":["kind","amount"],"sums":true,"filters":[{"k":"kind","op":"is","v":"encumbrance"}]}') r), 'One kind by itself has its total');
reset role;
