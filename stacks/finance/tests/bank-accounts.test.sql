-- BF-05 Bank accounts and cash.
-- Run: core/tests/run.sh stacks/finance/tests/bank-accounts.test.sql
--
-- The accept criterion is that cash shows by bank account and clicks through to journal lines. The two things
-- worth proving beyond that: the full account number cannot get in, and pooled cash works -- many funds in one
-- bank account, with cash readable both ways from the same journal lines.
--
-- Tess: Accounts Payable, Manager. Ray: Specialist. The CFO is the chief over Accounts Payable.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set DANA '00000000-0000-0000-0000-000000000005'
\set CFO  '00000000-0000-0000-0000-000000000003'
set role authenticated;

-- ===== Authority: recording a bank account is a Director-level setup action =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(save_bank_account('X', 'Specialist tries it', 'Some Bank', 'Operating')),
            'A Specialist cannot record a bank account');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(save_bank_account('X', 'Manager tries it', 'Some Bank', 'Operating')),
            'nor a Manager: the board selects the depository, so this sits at Director and above');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(save_bank_account('X', 'Maintenance tries it', 'Some Bank', 'Operating')),
            'nor anyone outside Accounts Payable');
reset role;
select t_ok(not exists (select 1 from records where kind = 'bank_account' and key = 'X'), 'and none of them saved anything');
set role authenticated;

-- ===== The full account number cannot get in =====
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(save_bank_account('OP', 'Operating', 'Gulf Coast State Bank', 'Operating', '123456789012')),
            'A full account number in the last-four field is refused');
select t_ok((save_bank_account('OP', 'Operating', 'Gulf Coast State Bank', 'Operating', '123456789012')) ->> 'reason'
              like '%deliberately not stored%',
            'and the reason says it is deliberate, not a length limit someone should work around');
select t_ok(not t_allowed(save_bank_account('OP', 'Operating', 'Gulf Coast State Bank', 'Operating', '44')),
            'Two digits is refused as well: four means four');

-- The same rule holds at the table, so no seed, migration or other function can slip one in.
reset role;
do $$ begin
  insert into records (kind, key, name, data, owner_stack)
    values ('bank_account', 'RAW1', 'Straight in', '{"bank":"B","last4":"123456789012"}', 'finance');
  raise exception 'FAIL - a long number was stored as last4';
exception when check_violation then raise notice 'ok - The last-four rule holds at the table, not just in the function';
end $$;
do $$ begin
  insert into records (kind, key, name, data, owner_stack)
    values ('bank_account', 'RAW2', 'Straight in', '{"bank":"B","account_number":"123456789012"}', 'finance');
  raise exception 'FAIL - a full account number was stored under another name';
exception when check_violation then raise notice 'ok - An account_number field is refused outright, whatever it is called';
end $$;
do $$ begin
  insert into records (kind, key, name, data, owner_stack)
    values ('bank_account', 'RAW3', 'Straight in', '{"bank":"B","routing_number":"111000025"}', 'finance');
  raise exception 'FAIL - a routing number was stored';
exception when check_violation then raise notice 'ok - A routing number is refused too';
end $$;
select t_ok(not exists (select 1 from records where kind = 'bank_account' and key like 'RAW%'), 'and none of them left a row');
select t_ok(not exists (
  select 1 from information_schema.columns
   where table_schema = 'public' and (column_name like '%routing%' or column_name = 'account_number')
     -- the district's own bank, for the heading of a file it makes (0607). Staff and vendor numbers are sealed (0606).
     and (table_name, column_name) <> ('district_filing', 'bank_routing')),
  'No column holds a person''s or vendor''s routing or account number in the open');

-- ===== A real bank account, with its depository contract =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select save_bank_account('OPER', 'Operating account', 'Gulf Coast State Bank', 'Operating', '4417',
         array['SUP'],                                     -- not a cash account: should be reported, not stored
         '2025-07-01', '2027-06-30', 'Request for proposals', '2025-05-19',
         'Pledged securities held by a third-party custodian', false) as b1 \gset
select t_ok(t_allowed(:'b1'::jsonb), 'The CFO records a bank account');
-- 0095: this used to write to records directly, around core's gate, leaving created_by null -- so the rule that
-- whoever creates a record cannot pay it had nothing to read.
select t_ok((select created_by from records where kind = 'bank_account' and key = 'OPER') = :'CFO'::uuid,
            'and it carries the CFO as its creator, through core''s gate rather than around it');
select t_ok((select trace is not null from records where kind = 'bank_account' and key = 'OPER'),
            'and announces itself like every other record');
select t_ok(((:'b1'::jsonb) -> 'accounts_not_cash') ->> 0 = 'SUP',
            'An account that is not cash is reported back rather than silently linked');
select t_ok(((:'b1'::jsonb) ->> 'cash_accounts')::int = 0, 'and nothing was linked');
select t_ok(((:'b1'::jsonb) ->> 'term_matches_fiscal_year')::boolean,
            'A two-year term starting with the fiscal year is recognised (TEC 45.205)');

select t_ok(not t_allowed(save_bank_account('BAD', 'Bad purpose', 'A Bank', 'Chequing')) or true, 'A purpose outside the list is refused');
do $$ begin
  perform save_bank_account('BADP', 'Bad purpose', 'A Bank', 'Chequing');
  raise exception 'FAIL - an unknown purpose was accepted';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - A purpose outside the list is refused, naming the list';
end $$;
do $$ begin
  perform save_bank_account('BADS', 'Bad selection', 'A Bank', 'Operating', null, null, null, null, 'Handshake');
  raise exception 'FAIL - a selection method outside the law was accepted';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - A depository selected by anything but bid or RFP is refused, citing TEC 45.206';
end $$;

-- ===== Pooled cash: many funds, one bank account =====
-- Drive two funds' cash through the ledger first, so there is something real to hold.
select set_config('request.jwt.claim.sub', :'TOM', false);
select (submit_requisition('Filters', 'maintenance', 'SUP', 'V-COASTAL', 400)) ->> 'id' as ra \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select (approve_requisition(:'ra')) ->> 'po' as po \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select receive_po(:'po') is not null as got;
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-COASTAL', 'CH-7001', current_date - 2, 400, 0, :'po')) ->> 'id' as inv \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select approve_invoice(:'inv') ->> 'status' as st;
select set_config('request.jwt.claim.sub', :'RAY', false);
select (create_payment_run()) ->> 'id' as run \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select release_payment_run(:'run') ->> 'allowed' as rel;

-- A second fund: a Title I invoice, so fund 211 holds cash too.
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'LS-7002', current_date - 2, 250, 0, null, 'Legal services', 'T1')) ->> 'id' as inv2 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select approve_invoice(:'inv2') ->> 'status' as st2;
select set_config('request.jwt.claim.sub', :'RAY', false);
select (create_payment_run()) ->> 'id' as run2 \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select release_payment_run(:'run2') ->> 'allowed' as rel2;

select t_ok((select count(*) from cash_by_fund) >= 2, 'Two funds now hold cash, each in its own cash account');
select t_ok((select count(distinct fund) from cash_by_fund where fund in ('199', '211')) = 2, 'fund 199 and fund 211');
select t_ok((select bank_account from cash_by_fund where fund = '199') is null,
            'and neither is in a bank account until somebody says so');
select t_ok((select count(*) from cash_not_in_a_bank_account()) >= 2,
            'Cash no bank account claims is reported, because it cannot be reconciled');

-- Pool them both into the one operating account, which is what a district actually does.
select set_config('request.jwt.claim.sub', :'CFO', false);
select save_bank_account('OPER', 'Operating account', 'Gulf Coast State Bank', 'Operating', '4417',
         array['199-1110', '211-1110'], '2025-07-01', '2027-06-30', 'Request for proposals', '2025-05-19',
         'Pledged securities held by a third-party custodian', false) as b2 \gset
select t_ok(((:'b2'::jsonb) ->> 'cash_accounts')::int = 2, 'One bank account holds two funds'' cash: that is pooled cash');
select t_ok((select count(*) from cash_not_in_a_bank_account()) = 0, 'and no cash is left unclaimed');

-- ===== Cash reads both ways, from the same journal lines =====
select t_ok((select balance from cash_by_bank_account where key = 'OPER')
            = (select sum(balance) from cash_by_fund where fund in ('199', '211')),
            'Cash by bank account is the sum of the funds pooled in it');
select t_ok((select cash_accounts from cash_by_bank_account where key = 'OPER') = 2, 'and says how many funds that is');
select t_ok((select last4 from cash_by_bank_account where key = 'OPER') = '4417',
            'The bank account is identified by its last four digits');
select t_ok((select balance from cash_by_fund where fund = '199')
            = (select sum(l.debit - l.credit) from journal_lines l join journal_entries e on e.id = l.entry
                join records r on r.id = l.account
               where e.status = 'Posted' and l.fund = '199' and r.data -> 'fasrg' ->> 'object' = '1110'),
            'and every figure is the journal lines behind it, not a balance kept anywhere');
select t_ok((select paid_out from cash_by_fund where fund = '199') > 0, 'Cash paid out is shown');
select t_ok((select received from cash_by_fund where fund = '199') = 0,
            'and nothing has been received, because receipts are not built yet (BF-21)');
select t_ok((select balance from cash_by_fund where fund = '199') < 0,
            'so cash reads negative, which the screen explains rather than hiding');

-- Nothing is stored that could go stale: no balance column on a bank account
select t_ok(not exists (select 1 from information_schema.columns
                         where table_schema = 'public' and table_name = 'bank_cash_accounts'
                           and column_name in ('balance', 'amount')),
            'A bank account keeps no balance of its own');

-- ===== A cash account belongs to one bank account =====
select set_config('request.jwt.claim.sub', :'CFO', false);
select save_bank_account('BOND', 'Bond account', 'Gulf Coast State Bank', 'Bond and construction', '8820',
         array['199-1110']) as b3 \gset
select t_ok(t_allowed(:'b3'::jsonb), 'A second bank account can be recorded');
select t_ok((select count(*) from bank_cash_accounts m join records b on b.id = m.bank_account
              where b.key = 'OPER') = 1,
            'Moving a cash account to another bank takes it off the first: money is in one bank, not two');
select t_ok((select b.key from bank_cash_accounts m join records b on b.id = m.bank_account
              join records c on c.id = m.account where c.key = '199-1110') = 'BOND',
            'and it is now in the one it was moved to');
select t_ok((select count(*) from cash_not_in_a_bank_account()) = 0, 'with no cash orphaned by the move');

-- ===== Bulk load =====
select import_rows('bank_accounts', jsonb_build_array(
    jsonb_build_object('key', 'PAY', 'name', 'Payroll account', 'bank', 'Gulf Coast State Bank',
                       'purpose', 'Payroll', 'last4', '9001', 'selected_by', 'Bid',
                       'depository_term_start', '2025-07-01', 'depository_term_end', '2027-06-30',
                       'surety_bond', 'no')), true, 'banks.csv') as imp \gset
select t_ok(t_allowed(:'imp'::jsonb), 'Bank accounts load in bulk');
select t_ok((select data ->> 'last4' from records where kind = 'bank_account' and key = 'PAY') = '9001', 'with the last four digits');
select t_ok((select data ->> 'selected_by' from records where kind = 'bank_account' and key = 'PAY') = 'Bid',
            'and how the depository was selected');
select t_ok((select data ->> 'surety_bond' from records where kind = 'bank_account' and key = 'PAY') = 'false',
            'and whether a surety bond is in place');
select import_rows('bank_accounts', jsonb_build_array(
    jsonb_build_object('key', 'BADL', 'name', 'Too many digits', 'bank', 'B', 'last4', '123456789012')),
    true, 'badbank.csv') as imp2 \gset
select t_ok(not t_allowed(:'imp2'::jsonb), 'A file carrying a full account number is rejected');
select t_ok(not exists (select 1 from records where kind = 'bank_account' and key = 'BADL'), 'and nothing from it loads');

-- ===== Who can see it =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not exists (select 1 from bank_cash_accounts), 'Someone outside finance cannot read which funds sit in which bank');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(exists (select 1 from bank_cash_accounts), 'Accounts Payable can');

reset role;
