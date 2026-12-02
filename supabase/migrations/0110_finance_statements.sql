-- 0110 BF-07: trial balance as of a date, and the fund statements.
--
-- Three statements for a governmental fund, each read from posted journal lines and nothing else, so every number
-- on them is the sum of lines a person can open:
--   fund_balance_sheet          assets, liabilities, fund balance
--   fund_operating_statement    revenues, expenditures and the change in fund balance
--   budget_to_actual            budget, encumbered and actual by function
--
-- The titles are plain words. The state's exhibit names and numbers (TEA FASRG Version 20, Module 1 FAR
-- Appendices) were not read for this migration -- the file is not in docs/knowledge-base/business-finance-sources/
-- -- so no exhibit letter or number is claimed anywhere: UNVERIFIED -- LEGAL REVIEW REQUIRED.
--
-- No table is added. Every function runs as the person asking, so the journal's own row-level security decides
-- who sees a number: finance staff, inside their own district.

-- ---------------------------------------------------------------- 1. a reversed entry still counts
--
-- A fault in 0091, found writing this migration's test. reverse_journal_entry marks the original 'Reversed' and
-- posts a mirror entry. Every view that adds the ledger up counted status = 'Posted' only, so after a reversal
-- the original dropped out and the mirror stayed: an entry of +100 read as -100 instead of nothing. Debits still
-- equalled credits, which is why no check caught it. Both entries happened and both count; that is what leaves
-- nothing. Draft is the only status that is not in the books.
create or replace function journal_in_books(p_status text) returns boolean
language sql immutable set search_path = public, pg_temp as $$ select p_status in ('Posted', 'Reversed') $$;

create or replace view trial_balance with (security_invoker = true) as
 SELECT l.fund,
    r.id AS account,
    r.key,
    r.name,
    fasrg_class(r.data -> 'fasrg'::text) AS class,
    e.period,
    sum(l.debit) AS debits,
    sum(l.credit) AS credits,
    sum(l.debit) - sum(l.credit) AS balance
   FROM journal_lines l
     JOIN journal_entries e ON e.id = l.entry
     JOIN records r ON r.id = l.account
  WHERE journal_in_books(e.status)
  GROUP BY l.fund, r.id, r.key, r.name, r.data, e.period;

create or replace view account_activity with (security_invoker = true) as
 SELECT id AS account,
    key,
    name,
    (data -> 'fasrg'::text) ->> 'fund'::text AS fund,
    fasrg_class(data -> 'fasrg'::text) AS class,
    COALESCE(( SELECT sum(
                CASE b.kind
                    WHEN 'encumbrance'::text THEN b.amount
                    WHEN 'liquidation'::text THEN - b.amount
                    ELSE 0::numeric
                END) AS sum
           FROM ledger b
          WHERE b.account = r.id), 0::numeric) AS encumbered,
    COALESCE(( SELECT sum(b.amount) AS sum
           FROM ledger b
          WHERE b.account = r.id AND b.kind = 'expense'::text), 0::numeric) AS spent_subledger,
    COALESCE(( SELECT sum(l.debit) AS sum
           FROM journal_lines l
             JOIN journal_entries e ON e.id = l.entry
          WHERE l.account = r.id AND journal_in_books(e.status)), 0::numeric) AS debits,
    COALESCE(( SELECT sum(l.credit) AS sum
           FROM journal_lines l
             JOIN journal_entries e ON e.id = l.entry
          WHERE l.account = r.id AND journal_in_books(e.status)), 0::numeric) AS credits
   FROM records r
  WHERE kind = 'account_code'::text;

create or replace view cash_by_fund with (security_invoker = true) as
 SELECT l.fund,
    ( SELECT f.name
           FROM fasrg_funds f
          WHERE f.edition = fasrg_edition() AND l.fund::integer >= f.low AND l.fund::integer <= f.high
          ORDER BY (f.high - f.low)
         LIMIT 1) AS fund_name,
    r.id AS account,
    r.key AS account_key,
    sum(l.debit) - sum(l.credit) AS balance,
    sum(l.debit) AS received,
    sum(l.credit) AS paid_out,
    ( SELECT b.bank_account
           FROM bank_cash_accounts b
          WHERE b.account = r.id) AS bank_account
   FROM journal_lines l
     JOIN journal_entries e ON e.id = l.entry
     JOIN records r ON r.id = l.account
  WHERE journal_in_books(e.status) AND r.kind = 'account_code'::text AND ((r.data -> 'fasrg'::text) ->> 'object'::text) = control_object('cash'::text)
  GROUP BY l.fund, r.id, r.key;

create or replace view bank_cash_movements with (security_invoker = true) as
 SELECT m.bank_account,
    e.id AS entry,
    e.entry_date,
    e.description,
    e.source,
    e.status,
    sum(l.debit) - sum(l.credit) AS amount,
    ( SELECT bl.id
           FROM bank_lines bl
          WHERE bl.matched_entry = e.id
         LIMIT 1) AS matched_line,
    ( SELECT pr.released_by
           FROM events ev
             JOIN payment_runs pr ON pr.id = (ev.payload ->> 'run'::text)
          WHERE ev.id = e.trace) AS released_by,
    ( SELECT dp.recorded_by
           FROM events ev
             JOIN deposits dp ON dp.id = (ev.payload ->> 'deposit'::text)
          WHERE ev.id = e.trace) AS deposited_by
   FROM journal_lines l
     JOIN journal_entries e ON e.id = l.entry
     JOIN bank_cash_accounts m ON m.account = l.account
  WHERE journal_in_books(e.status)
  GROUP BY m.bank_account, e.id, e.entry_date, e.description, e.source, e.status, e.trace;

create or replace function trial_balance_check(p_period date default null)
returns table (fund text, debits numeric, credits numeric, difference numeric)
language sql stable set search_path = public, pg_temp as $$
  select l.fund, sum(l.debit), sum(l.credit), sum(l.debit) - sum(l.credit)
    from journal_lines l join journal_entries e on e.id = l.entry
   where journal_in_books(e.status) and (p_period is null or e.period = p_period)
   group by l.fund order by l.fund
$$;

-- ---------------------------------------------------------------- 2. the trial balance as of a date

-- By the entry's own date, not the month it was meant for: an entry BF-03 moved into a later month because the
-- earlier one was closed belongs to the later month's statements, which is the point of having moved it.
create or replace function trial_balance_as_of(p_as_of date, p_fund text default null)
returns table (fund text, account_key text, account_name text, class text, debit numeric, credit numeric)
language sql stable set search_path = public, pg_temp as $$
  select l.fund, r.key, r.name, fasrg_class(r.data -> 'fasrg'), sum(l.debit), sum(l.credit)
    from journal_lines l
    join journal_entries e on e.id = l.entry
    join records r on r.id = l.account
   where journal_in_books(e.status) and e.entry_date <= p_as_of and (p_fund is null or l.fund = p_fund)
   group by l.fund, r.key, r.name, r.data
   order by l.fund, r.key
$$;

-- ---------------------------------------------------------------- 3. balance sheet

-- Every amount is shown the way a reader expects it: an asset is positive when the fund holds it, a liability
-- is positive when the fund owes it. Clearing accounts (4xxx) sit on the liability side until someone sorts them.
--
-- The last row is what makes the sheet balance before a year has been closed: revenue and other resources less
-- expenditure and other uses, which BF-20's year-end close moves into a fund balance account. It has no account
-- because it is not one yet, and it says so.
create or replace function fund_balance_sheet(p_fund text, p_as_of date)
returns table (section text, account_key text, account_name text, amount numeric)
language sql stable set search_path = public, pg_temp as $$
  with t as (select * from trial_balance_as_of(p_as_of, p_fund)),
       rows as (
    select t.class as section, t.account_key, t.account_name,
           case when t.class = 'asset' then t.debit - t.credit else t.credit - t.debit end as amount,
           array_position(array['asset', 'liability', 'clearing', 'fund_balance'], t.class) as o
      from t where t.class in ('asset', 'liability', 'clearing', 'fund_balance')
    union all
    select 'fund_balance', null, 'Revenue over (under) expenditure, not yet closed to fund balance',
           coalesce(sum(case when t.class in ('revenue', 'other_source') then t.credit - t.debit
                             when t.class in ('expenditure', 'other_use') then -(t.debit - t.credit) end), 0), 5
      from t having count(*) filter (where t.class in ('revenue', 'other_source', 'expenditure', 'other_use')) > 0)
  select r.section, r.account_key, r.account_name, r.amount from rows r order by r.o, r.account_key
$$;

-- ---------------------------------------------------------------- 4. revenues, expenditures and the change

create or replace function fund_operating_statement(p_fund text, p_from date, p_to date)
returns table (section text, account_key text, account_name text, amount numeric)
language sql stable set search_path = public, pg_temp as $$
  with t as (
    select r.key, r.name, fasrg_class(r.data -> 'fasrg') as class, sum(l.debit) as debit, sum(l.credit) as credit
      from journal_lines l
      join journal_entries e on e.id = l.entry
      join records r on r.id = l.account
     where journal_in_books(e.status) and l.fund = p_fund and e.entry_date between p_from and p_to
     group by r.key, r.name, r.data),
       rows as (
    select t.class as section, t.key as account_key, t.name as account_name,
           case when t.class in ('revenue', 'other_source') then t.credit - t.debit else t.debit - t.credit end as amount,
           array_position(array['revenue', 'expenditure', 'other_source', 'other_use'], t.class) as o
      from t where t.class in ('revenue', 'expenditure', 'other_source', 'other_use')
    union all
    select 'net_change', null, 'Net change in fund balance',
           coalesce(sum(case when t.class in ('revenue', 'other_source') then t.credit - t.debit else -(t.debit - t.credit) end), 0), 5
      from t where t.class in ('revenue', 'expenditure', 'other_source', 'other_use') having count(*) > 0)
  select r.section, r.account_key, r.account_name, r.amount from rows r
   where r.section = 'net_change' or r.amount <> 0 order by r.o, r.account_key
$$;

-- ---------------------------------------------------------------- 5. budget to actual, by function

-- Budget and encumbrance come from the budget subledger, where they have always lived. Actual comes from the
-- journal, so it agrees with the statement above. An account that is not a cost (function 00) is not budgeted
-- by function and is left out.
-- The first day of a fiscal year, the inverse of fiscal_year(date): fiscal year 2027 with a July start begins
-- 1 July 2026. Reads the district's own start month, as fiscal_year() does.
create or replace function fiscal_year_start(p_fiscal_year int) returns date
language sql stable security definer set search_path = public as $$
  select make_date(p_fiscal_year - 1, coalesce(setting_num('fiscal_year_start_month'), 7)::int, 1)
$$;

create or replace function budget_to_actual(p_fiscal_year int, p_through date)
returns table (fund text, function_code text, budget numeric, encumbered numeric, actual numeric, remaining numeric)
language sql stable set search_path = public, pg_temp as $$
  with fy as (select fiscal_year_start(p_fiscal_year) as a),
       acct as (select r.id, r.data -> 'fasrg' ->> 'fund' as fund, r.data -> 'fasrg' ->> 'function' as fn
                  from records r
                 where r.kind = 'account_code' and fasrg_class(r.data -> 'fasrg') = 'expenditure'
                   and r.data -> 'fasrg' ->> 'function' <> '00'),
       b as (select a.fund, a.fn, sum(l.amount) as v from budget_lines l join acct a on a.id = l.account
              where l.fiscal_year = p_fiscal_year group by 1, 2),
       n as (select a.fund, a.fn, sum(case l.kind when 'encumbrance' then l.amount when 'liquidation' then -l.amount else 0 end) as v
               from ledger l join acct a on a.id = l.account
              where l.fiscal_year = p_fiscal_year and l.created_at::date <= p_through group by 1, 2),
       x as (select a.fund, a.fn, sum(l.debit - l.credit) as v
               from journal_lines l join journal_entries e on e.id = l.entry join acct a on a.id = l.account, fy
              where journal_in_books(e.status) and e.entry_date >= fy.a and e.entry_date < fy.a + interval '1 year'
                and e.entry_date <= p_through group by 1, 2),
       k as (select fund, fn from b union select fund, fn from n union select fund, fn from x)
  select k.fund, k.fn, coalesce(b.v, 0), coalesce(n.v, 0), coalesce(x.v, 0),
         coalesce(b.v, 0) - coalesce(n.v, 0) - coalesce(x.v, 0)
    from k left join b using (fund, fn) left join n using (fund, fn) left join x using (fund, fn)
   order by k.fund, k.fn
$$;

-- ---------------------------------------------------------------- 6. the lines behind any number

-- p_account_key may be a function code prefixed with 'fn:' so budget to actual clicks through too.
create or replace function statement_lines(p_fund text, p_account_key text, p_from date, p_to date)
returns table (entry text, entry_date date, description text, status text, account_key text, debit numeric, credit numeric, memo text)
language sql stable set search_path = public, pg_temp as $$
  select e.id, e.entry_date, e.description, e.status, r.key, l.debit, l.credit, l.memo
    from journal_lines l
    join journal_entries e on e.id = l.entry
    join records r on r.id = l.account
   where journal_in_books(e.status) and l.fund = p_fund and e.entry_date between p_from and p_to
     and (r.key = p_account_key
          or (p_account_key like 'fn:%' and r.data -> 'fasrg' ->> 'function' = substr(p_account_key, 4)
              and fasrg_class(r.data -> 'fasrg') = 'expenditure'))
   order by e.entry_date, e.id, l.id
$$;

select _hand_functions_to_app();
