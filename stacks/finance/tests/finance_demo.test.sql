-- Business and Finance on the demo district: the month the demo walks through (work order 2026-12-01, Task 0.3).
-- Runs through the same sandbox and persona a visitor uses, so it also proves the sandbox copy carries the story.
\i supabase/seed/demo.sql
\set V '00000000-0000-0000-0000-0000000000f3'
insert into auth.users (id, is_anonymous) values (:'V', true);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f3","is_anonymous":true}', false);

select start_demo('bo_ap_manager') as s \gset
select t_ok(t_allowed(:'s'::jsonb), 'The accounts payable manager opens the Business and Finance Stack in a private sandbox');

-- 1. Cash
select t_ok((select balance from cash_by_fund where fund = '199') > 0,
  'The general fund holds cash: more has been banked than paid out');
select t_ok((select balance from cash_by_fund where fund = '616') > 0,
  'The capital projects fund holds cash: the bond sale is recorded, and the builders were paid from it');
select t_ok((select data -> 'fasrg' ->> 'object' from records where kind = 'account_code' and key = 'BONDP') = '7911'
        and (select data -> 'fasrg' ->> 'object' from records where kind = 'account_code' and key = 'RENT') = '5743'
        and (select data -> 'fasrg' ->> 'object' from records where kind = 'account_code' and key = 'GIFTS') = '5744',
  'Bond proceeds, rent and gifts carry the state''s object codes (FASRG Version 20, A.4.5 and A.4.7)');
select t_ok((select count(*) from cash_not_in_a_bank_account()) = 0, 'Every cash account is in a bank account, so all of it can be reconciled');
select t_ok((select count(*) from trial_balance_check() where difference <> 0) = 0, 'Every fund balances');
select t_ok((select count(*) from deposits where status = 'Recorded') = 3, 'Three deposits have gone to the bank');
select t_ok((select count(*) from undeposited_receipts()) = 3, 'and three receipts are still in the drawer');

-- 2. The statement: three things for a person, nothing else
select id as st, bank_account as acct from bank_statements limit 1 \gset
select reconciliation_state(:'st') as rs \gset
select t_ok((:'rs'::jsonb ->> 'lines')::int = 5 and (:'rs'::jsonb ->> 'matched')::int = 3,
  'Three of the five lines on the bank statement matched themselves');
select t_ok((:'rs'::jsonb ->> 'unmatched')::int = 2, 'Two lines need a person: the bank fee and the payment the bank took twice');
select t_ok((select count(*) from bank_lines where matched_entry is null and note like '%taken it twice%') = 1,
  'The payment taken twice says why it is unmatched');
select t_ok((:'rs'::jsonb ->> 'outstanding_check_count')::int = 1 and (:'rs'::jsonb ->> 'deposits_in_transit_count')::int = 0,
  'One payment has not reached the bank yet, and the ledger works that out');
select t_ok((:'rs'::jsonb ->> 'difference')::numeric = (select sum(amount) from bank_lines where statement = :'st' and matched_entry is null),
  'The difference between the bank and the books is exactly the two unmatched lines');
select t_ok((:'rs'::jsonb ->> 'signed')::boolean is false and not t_allowed(sign_reconciliation(:'st')),
  'The reconciliation is not signed, and cannot be while lines are unaccounted for');

reset role;
