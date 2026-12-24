-- 0601: the books of a big district (docs/work-orders/2026-12-23-erp-office-speed.md).
-- These answer exactly what they answered before. The first day of the fiscal year was worked out again for every journal
-- entry, and the kind of account again for every line; each is now worked out once.

create or replace function budget_to_actual(p_fiscal_year int, p_through date)
returns table(fund text, function_code text, budget numeric, encumbered numeric, actual numeric, remaining numeric)
language sql stable set search_path = public, pg_temp set enable_nestloop = off set jit = off as $$
  with fy as materialized (select fiscal_year_start(p_fiscal_year) as a, (fiscal_year_start(p_fiscal_year) + interval '1 year')::date as z),
       acct as materialized (select r.id, r.data -> 'fasrg' ->> 'fund' as fund, r.data -> 'fasrg' ->> 'function' as fn
                  from records r
                 where r.kind = 'account_code' and fasrg_class(r.data -> 'fasrg') = 'expenditure'
                   and r.data -> 'fasrg' ->> 'function' <> '00'),
       b as (select a.fund, a.fn, sum(l.amount) as v from budget_lines l join acct a on a.id = l.account
              where l.fiscal_year = p_fiscal_year group by 1, 2),
       n as (select a.fund, a.fn, sum(case l.kind when 'encumbrance' then l.amount when 'liquidation' then -l.amount else 0 end) as v
               from ledger l join acct a on a.id = l.account
              where l.fiscal_year = p_fiscal_year and l.created_at::date <= p_through group by 1, 2),
       -- journal_in_books() and journal_is_closing(), written out: a call per line is most of the time in a big ledger
       x as (select a.fund, a.fn, sum(l.debit - l.credit) as v
               from journal_lines l join journal_entries e on e.id = l.entry join acct a on a.id = l.account
              where e.status in ('Posted', 'Reversed') and coalesce(e.source, '') not like 'year_end_close:%'
                and e.entry_date >= (select fy.a from fy) and e.entry_date < (select fy.z from fy)
                and e.entry_date <= p_through group by 1, 2),
       k as (select fund, fn from b union select fund, fn from n union select fund, fn from x)
  select k.fund, k.fn, coalesce(b.v, 0), coalesce(n.v, 0), coalesce(x.v, 0),
         coalesce(b.v, 0) - coalesce(n.v, 0) - coalesce(x.v, 0)
    from k left join b using (fund, fn) left join n using (fund, fn) left join x using (fund, fn)
   order by k.fund, k.fn
$$;

create or replace function _year_end_lines(p_fiscal_year int)
returns table(fund text, account uuid, account_key text, account_name text, debit numeric, credit numeric, is_fund_balance boolean)
language sql stable security definer set search_path = public set enable_nestloop = off set jit = off as $$
  with z as materialized (select (fiscal_year_start(p_fiscal_year + 1) - 1) as d),
       acct as materialized (select r.id, r.key, r.name from records r where r.kind = 'account_code'
                and fasrg_class(r.data -> 'fasrg') in ('revenue', 'expenditure', 'other_source', 'other_use')),
       b as (select l.fund, l.account, r.key, r.name, sum(l.debit - l.credit) as net
               from journal_lines l
               join journal_entries e on e.id = l.entry
               join acct r on r.id = l.account
              where e.status in ('Posted', 'Reversed') and e.entry_date <= (select z.d from z)
              group by l.fund, l.account, r.key, r.name
             having sum(l.debit - l.credit) <> 0)
  select b.fund, b.account, b.key, b.name, greatest(-b.net, 0), greatest(b.net, 0), false from b
  union all
  select b.fund, null, b.fund || '-' || control_object('fund_balance'), 'Fund balance', greatest(sum(b.net), 0), greatest(-sum(b.net), 0), true
    from b group by b.fund
   order by 1, 7, 3
$$;

select _hand_functions_to_app();
