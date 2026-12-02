-- BF-07 Trial balance and fund statements (0110).
-- Run: core/tests/run.sh stacks/finance/tests/statements.test.sql
--
-- Tom: Maintenance, Clerk. Tess: Accounts Payable, Manager. Ray: Accounts Payable, Specialist.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
select date_trunc('month', current_date)::date as thism \gset
select (date_trunc('month', current_date) - interval '1 month')::date as lastm \gset
select (date_trunc('month', current_date) - interval '1 day')::date as lastm_end \gset

set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
reset role;
select control_account('cash', '199') as cash \gset
select control_account('ap', '199') as ap \gset
set role authenticated;
select t_ok(t_allowed(save_account_code('199-00-5749.00-001', 'Local revenue - other', '199', '00', '5749', '001', '99', '00')),
  'A local revenue account exists in the general fund');

-- Ray writes, Tess posts. p: post an entry Ray drafted and return its id.
create function pg_temp.entry(p_date date, p_what text, p_lines jsonb) returns text language plpgsql as $$
declare r jsonb; begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000014', false);
  r := create_journal_entry(p_date, p_what, p_lines);
  if not (r ->> 'allowed')::boolean then raise exception 'draft refused: %', r ->> 'reason'; end if;
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000013', false);
  r := post_journal_entry(r ->> 'id');
  if not (r ->> 'allowed')::boolean then raise exception 'post refused: %', r ->> 'reason'; end if;
  return r ->> 'id';
end $$;
create function pg_temp.l(p_account text, p_debit numeric, p_credit numeric) returns jsonb language sql as $$
  select jsonb_build_object('account', p_account, 'debit', p_debit, 'credit', p_credit) $$;

select pg_temp.entry(:'lastm'::date + 2, 'Money received last month', jsonb_build_array(pg_temp.l('199-1110', 1000, 0), pg_temp.l('199-00-5749.00-001', 0, 1000))) as e_rev \gset
select pg_temp.entry(:'lastm'::date + 3, 'Supplies paid for last month', jsonb_build_array(pg_temp.l('SUP', 300, 0), pg_temp.l('199-1110', 0, 300))) as e_sup \gset
select pg_temp.entry(:'thism'::date, 'Legal bill owed this month', jsonb_build_array(pg_temp.l('LEGAL', 50, 0), pg_temp.l('199-2110', 0, 50))) as e_legal \gset
select set_config('request.jwt.claim.sub', :'RAY', false);
select create_journal_entry(:'thism'::date, 'A draft nobody posted', jsonb_build_array(pg_temp.l('SUP', 999, 0), pg_temp.l('199-1110', 0, 999))) ->> 'id' as e_draft \gset

-- ===== The trial balance as of a date =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((select sum(debit) = sum(credit) and sum(debit) = 1350 from trial_balance_as_of(current_date)),
  'Debits equal credits in the trial balance, and a draft is not in it');
select t_ok((select sum(debit) from trial_balance_as_of(:'lastm_end'::date)) = 1300,
  'As of the end of last month it holds only what was dated by then');
select t_ok((select debit - credit from trial_balance_as_of(current_date, '199') where account_key = '199-1110') = 700,
  'Cash is what came in less what went out');
select t_ok((select count(*) from trial_balance_as_of(current_date, '211')) = 0, 'A fund with no entries has no rows');

-- ===== Balance sheet =====
select t_ok((select sum(amount) filter (where section = 'asset') = sum(amount) filter (where section <> 'asset')
               from fund_balance_sheet('199', current_date)),
  'Assets equal liabilities plus fund balance');
select t_ok((select amount from fund_balance_sheet('199', current_date) where section = 'liability' and account_key = '199-2110') = 50,
  'A payable shows as a positive liability');
select t_ok((select amount from fund_balance_sheet('199', current_date) where section = 'fund_balance' and account_key is null) = 650,
  'Revenue over expenditure that no year-end close has moved yet is shown on its own line, so the sheet balances');
select t_ok((select account_name from fund_balance_sheet('199', current_date) where section = 'fund_balance' and account_key is null) like '%not yet closed%',
  'and the line says it is not yet closed');

-- ===== Revenues, expenditures and changes in fund balance =====
select t_ok((select amount from fund_operating_statement('199', '2000-01-01', current_date) where section = 'net_change')
          = (select amount from fund_balance_sheet('199', current_date) where section = 'fund_balance' and account_key is null),
  'The net change since the start equals the balance sheet''s not-yet-closed line');
select t_ok((select amount from fund_operating_statement('199', :'lastm'::date, :'lastm_end'::date) where section = 'net_change') = 700,
  'Last month on its own: 1,000 in and 300 out');
select t_ok((select count(*) from fund_operating_statement('199', :'thism'::date, current_date) where account_key = 'SUP') = 0
        and (select amount from fund_operating_statement('199', :'thism'::date, current_date) where account_key = 'LEGAL') = 50,
  'A statement goes by each entry''s own date: last month''s supplies are not in this month, this month''s legal bill is');
select t_ok((select sum(amount) filter (where section = 'revenue') from fund_operating_statement('199', '2000-01-01', current_date))
          = (select sum(credit - debit) from trial_balance_as_of(current_date, '199') where class = 'revenue'),
  'Revenue on the statement equals revenue in the trial balance');
select t_ok((select sum(amount) filter (where section = 'expenditure') from fund_operating_statement('199', '2000-01-01', current_date))
          = (select sum(debit - credit) from trial_balance_as_of(current_date, '199') where class = 'expenditure'),
  'Expenditure on the statement equals expenditure in the trial balance');

-- ===== A reversal leaves both entries in, and everything still ties =====
select t_ok(t_allowed(reverse_journal_entry(:'e_sup', 'Paid from the wrong account')), 'The supplies entry is reversed');
select t_ok((select sum(debit) = sum(credit) from trial_balance_as_of(current_date)), 'Debits still equal credits');
select t_ok((select sum(amount) filter (where section = 'asset') = sum(amount) filter (where section <> 'asset')
               from fund_balance_sheet('199', current_date)), 'The balance sheet still balances');
select t_ok((select amount from fund_operating_statement('199', '2000-01-01', current_date) where section = 'net_change') = 950,
  'and the net change no longer counts the reversed spending');
select t_ok((select amount from fund_operating_statement('199', :'lastm'::date, :'lastm_end'::date) where section = 'net_change') = 700,
  'Last month''s statement is unchanged, because the reversal is dated today and the original stays where it was');
select t_ok((select count(*) from statement_lines('199', 'SUP', '2000-01-01', current_date)) = 2,
  'Both the original and its reversal are in the lines behind the number');

-- ===== Budget to actual =====
select pg_temp.entry(current_date, 'Supplies paid for today', jsonb_build_array(pg_temp.l('SUP', 200, 0), pg_temp.l('199-1110', 0, 200))) as e_sup2 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((select actual from budget_to_actual(fiscal_year(), current_date) where fund = '199' and function_code = '51') = 200,
  'Actual for a function is the expenditure posted to it in the journal');
select t_ok((select budget from budget_to_actual(fiscal_year(), current_date) where fund = '199' and function_code = '51')
          = (select sum(b.amount) from budget_lines b join records r on r.id = b.account
              where b.fiscal_year = fiscal_year() and r.data -> 'fasrg' ->> 'fund' = '199' and r.data -> 'fasrg' ->> 'function' = '51'),
  'Budget for a function is the budget of its accounts');
select t_ok((select bool_and(remaining = budget - encumbered - actual) from budget_to_actual(fiscal_year(), current_date)),
  'Remaining is budget less what is encumbered and spent');
select t_ok((select count(*) from budget_to_actual(fiscal_year(), current_date) where function_code = '00') = 0,
  'Accounts that are not a cost are not in budget to actual');

-- ===== Who can read it =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from trial_balance_as_of(current_date)) = 0
        and (select count(*) from fund_balance_sheet('199', current_date) where account_key is not null) = 0
        and (select count(*) from statement_lines('199', 'SUP', '2000-01-01', current_date)) = 0,
  'Someone outside finance sees no accounts and no lines');
reset role;
