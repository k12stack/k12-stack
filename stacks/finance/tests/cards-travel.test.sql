-- BF-15 Purchasing cards and travel (0133). MONEY. The district's DEE(LOCAL) is not supplied: rates are its settings.
-- Run: core/tests/run.sh stacks/finance/tests/cards-travel.test.sql
--
-- Tom: Maintenance clerk, reports to Mike. Tess: AP Manager, a cardholder. Ray: AP Specialist. Pia: buyer.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set CFO  '00000000-0000-0000-0000-000000000003'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;

-- Accounts in two funds, the bank as a vendor, and the operating account that pays the general fund.
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('199-11-6399.00-999', 'Instructional supplies', '199', '11', '6399', '999', '11', '00')), 'A general fund supplies account');
select t_ok(t_allowed(save_account_code('199-13-6411.00-999', 'Staff travel', '199', '13', '6411', '999', '11', '00')), 'a general fund travel account');
select t_ok(t_allowed(save_account_code('211-11-6399.00-999', 'Title I supplies', '211', '11', '6399', '999', '11', '00')), 'and a Title I account');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(t_allowed(save_vendor('V-GCBANK', 'Gulf Coast State Bank (card)', true, true, 'Card issuer', false)), 'The card bank is a vendor');
reset role;
select control_account('cash', '199') is not null as cash;
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(save_bank_account('OPER', 'Operating account', 'Gulf Coast State Bank', 'Operating', '4417', array['199-1110'])), 'The operating account holds the general fund''s cash');

-- ===== Travel, reimbursed through a payment run =====
reset role;
insert into hr_employees (person, hire_date, created_by) values (:'TOM', current_date - 400, :'CFO');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select request_travel('TASBO maintenance conference', 'Austin', current_date - 10, current_date - 8, 600, '199-13-6411.00-999') ->> 'id' as trip \gset
select t_ok(:'trip' like 'TR-%', 'Tom asks to travel');
select t_ok(not t_allowed(decide_travel(:'trip', true)), 'Tom cannot approve his own trip');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(decide_travel(:'trip', true)), 'His supervisor approves it');
select set_config('request.jwt.claim.sub', :'TOM', false);
select start_expense_report(:'trip') ->> 'id' as er \gset
reset role;
update settings set value = 'null' where key = 'travel_mileage_rate';   -- every district starts at $0.75 (0232); emptied here
set role authenticated;
select t_ok((add_expense_line(:'er', 'Mileage', current_date - 10, 330, null, 'Round trip to Austin') ->> 'reason') like '%has not set its mileage rate%',
  'Mileage cannot be claimed until the district sets its rate');
reset role;
update settings set value = '0.5' where key = 'travel_mileage_rate';
set role authenticated;
select t_ok((add_expense_line(:'er', 'Mileage', current_date - 10, 330, null, 'Round trip to Austin') ->> 'amount')::numeric = 165, 'With the district''s rate, miles become dollars');
select t_ok(t_allowed(add_expense_line(:'er', 'Registration', current_date - 9, null, 250, 'Conference fee')), 'Other costs are entered as spent');
select t_ok(t_allowed(submit_expense_report(:'er')), 'Tom submits the report');
select t_ok(not t_allowed(decide_expense_report(:'er', true)), 'Tom cannot approve his own report');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select decide_expense_report(:'er', true) as d \gset
select t_ok(t_allowed(:'d'::jsonb) and (:'d'::jsonb ->> 'total')::numeric = 415, 'His supervisor approves it: $415 to reimburse');
select :'d'::jsonb ->> 'invoice' as reimb \gset
-- Read as the test itself: this person does not read invoices (0217, need-to-know reads).
reset role;
select t_ok((select status from invoices where id = :'reimb') = 'Ready to pay', 'and it waits for a payment run');
set role authenticated;

select set_config('request.jwt.claim.sub', :'RAY', false);
select create_payment_run() ->> 'id' as run \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(release_payment_run(:'run')), 'Whoever created the employee record cannot release the reimbursement');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(release_payment_run(:'run')), 'Someone else in Accounts Payable releases it');
select t_ok((select status from invoices where id = :'reimb') = 'Paid', 'Tom is paid');

-- ===== A card statement =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(issue_purchasing_card('PC-1', :'TESS', '4417-1111', 'V-GCBANK')), 'Only the last four digits are kept');
select t_ok(t_allowed(issue_purchasing_card('PC-1', :'TESS', '1111', 'V-GCBANK', 5000)), 'Accounts Payable issues a card to Tess');
select import_card_statement('PC-1', current_date - 3, '[
  {"posted_on": "2026-11-03", "merchant": "Office Depot", "amount": 120.50, "description": "Toner"},
  {"posted_on": "2026-11-05", "merchant": "Office Depot", "amount": -20.50, "description": "Return"},
  {"posted_on": "2026-11-07", "merchant": "Lakeshore Learning", "amount": 300.00, "description": "Reading kits"}]') ->> 'id' as cs \gset
select t_ok(:'cs' like 'CS-%', 'The statement is imported from the bank''s file');
select t_ok(not t_allowed(import_card_statement('PC-1', current_date - 3, '[{"posted_on": "2026-11-03", "merchant": "x", "amount": 1}]')), 'once');

select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(code_card_line(:'cs', 1, '199-11-6399.00-999', 'Toner for the office')), 'Only the holder or Accounts Payable codes it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((code_card_line(:'cs', 1, '199-11-6399.00-999', 'Toner for the office') ->> 'reason') like 'There is no receipt%', 'A line needs its receipt');
select t_ok(t_allowed(file_document('Receipt, Office Depot', 'receipt', repeat('a', 64), null, jsonb_build_array(jsonb_build_object('kind', 'card_line', 'id', :'cs' || '-1')))), 'The receipt is filed on the line');
select t_ok((code_card_line(:'cs', 1, '199-11-6399.00-999', 'Toner for the office') ->> 'receipt')::boolean, 'and the line is coded with it');
select t_ok(t_allowed(code_card_line(:'cs', 2, '199-11-6399.00-999', 'Returned toner', 'Refund slip lost')), 'Without a receipt, the holder says why');
select t_ok(not t_allowed(approve_card_statement(:'cs')), 'Not every line is coded yet');
select t_ok(t_allowed(code_card_line(:'cs', 3, '211-11-6399.00-999', 'Title I reading kits', 'Online order; invoice emailed to AP')), 'The last line goes to Title I');
select t_ok(not t_allowed(approve_card_statement(:'cs')), 'The cardholder cannot approve her own statement');
select set_config('request.jwt.claim.sub', :'CFO', false);
select approve_card_statement(:'cs') as ap \gset
select t_ok(t_allowed(:'ap'::jsonb) and (:'ap'::jsonb ->> 'invoices')::int = 2 and (:'ap'::jsonb ->> 'total')::numeric = 400, 'Someone else approves it: one invoice to the bank per account, $400 in all');
select t_ok((select sum(amount) from invoices where vendor = t_rec('vendor', 'V-GCBANK')) = 400, 'The refund nets against the purchase on the same account');

-- ===== Postings balance per fund =====
reset role;
select t_ok(not exists (
  select 1 from journal_lines l join journal_entries e on e.id = l.entry
   where e.source in (select id from invoices where vendor = t_rec('vendor', 'V-GCBANK') or id = :'reimb')
   group by l.entry, l.fund having sum(l.debit) <> sum(l.credit)), 'Every posting from cards and travel balances in each fund');
select t_ok((select count(distinct l.fund) from journal_lines l join journal_entries e on e.id = l.entry
              where e.source in (select id from invoices where vendor = t_rec('vendor', 'V-GCBANK'))) = 2, 'and the card statement posted to both funds');
select t_ok(exists (select 1 from journal_entries where source = :'reimb' and status = 'Posted'), 'The reimbursement is in the books');
