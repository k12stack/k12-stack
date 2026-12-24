-- 0722: what opening every Business and Finance screen on the live demo turned up (docs/work-orders/2026-12-24-live-check.md).
-- Functions only: no table, no column, no row and no timed job. Checks: core/tests/live_check.test.sql, stacks/finance/tests/books_as_of.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0722: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ what a bank account held on a day, by the ledger
-- A reconciliation compared the bank on the statement's last day with the books as they stand now. Checks written the week
-- after counted against it, so last month could never be signed once this month had begun. The board report had the same fault.
create or replace function _bank_cash_on(p_bank_account uuid, p_through date) returns numeric language sql stable security definer set search_path = public as $$
  select coalesce(sum(l.debit - l.credit), 0)
    from bank_cash_accounts m join journal_lines l on l.account = m.account join journal_entries e on e.id = l.entry
   where m.bank_account = p_bank_account and journal_in_books(e.status) and e.entry_date <= p_through
$$;
do $do$ begin
  perform pg_temp.swap('_reconciliation_state_all(text)', $x$  select coalesce(sum(c.balance), 0) into book from cash_by_fund c
    join bank_cash_accounts m on m.account = c.account where m.bank_account = s.bank_account;$x$, $x$  book := _bank_cash_on(s.bank_account, s.statement_date);$x$);
  perform pg_temp.swap('board_financial_report(date)', $x$'balance', balance) order by key$x$, $x$'balance', _bank_cash_on(bank_account, m1)) order by key$x$);
  -- the screens already say who prepared them
  perform pg_temp.swap('audit_working_papers(date)', $x$'note', 'Prepared by client. There is$x$, $x$'note', 'There is$x$);

-- ------------------------------------------------------------------ totals under a list
-- A voided check is not money paid, and the budget ledger's encumbrances, spending and revenue don't add up to anything
-- together: that list has a total once it is narrowed to one kind.
  perform pg_temp.swap('run_report(jsonb,integer,integer)', $x$  tot := coalesce((select string_agg(format(', %L, sum(%I)', k, k), '')$x$,
    $x$  tot := coalesce((select string_agg(format(case src when 'payments' then ', %L, sum(%I) filter (where status <> ''Voided'')' when 'ledger' then ', %L, case when count(distinct kind) = 1 then sum(%I) end' else ', %L, sum(%I)' end, k, k), '')$x$);

-- ------------------------------------------------------------------ copying the demo district
-- A copy gives its bills, orders and runs new numbers. These columns name one by its number with no foreign key to say so, so
-- the copy went on naming the original's: no invoice number beside a payment, a check that couldn't be voided, no order open
-- at year end. A number is the same in no two tables (AP-7100, PO-2300), so it is looked up by itself.
  perform pg_temp.swap('_clone_org(uuid,uuid,interval)', $x$  -- Pass 2: copy each table$x$, $x$  create index on _clone_map (old);
  -- Pass 2: copy each table$x$);
  perform pg_temp.swap('_clone_org(uuid,uuid,interval)', $x$        elsif t.relname = 'grievances' and a.attname = 'source_ref' then$x$, $x$        elsif t.relname || '.' || a.attname = any (_clone_links()) then
          expr := format('coalesce((select m.new from _clone_map m where m.old = t.%I and t.%I ~ ''^[A-Z]+-'' limit 1), t.%I)', a.attname, a.attname, a.attname);
        elsif t.relname = 'grievances' and a.attname = 'source_ref' then$x$);
  -- and a month that is over was moved to one that isn't: 21 days after loading, November's cash became December's
  perform pg_temp.swap('_clone_org(uuid,uuid,interval)', $x$round(extract(epoch from p_shift) / 86400 / 30.4375)::int$x$, $x$floor(extract(epoch from p_shift) / 86400 / 30.4375)::int$x$);
end $do$;
create or replace function _clone_links() returns text[] language sql immutable set search_path = public as $$
  select array['bank_lines.reference', 'journal_entries.source', 'ledger.source', 'pay_docks.paid_run', 'pay_runs.entry', 'pay_stubs.external_id',
    'payments.entry', 'payments.invoice', 'payments.run', 'receivables.source_ref', 'rental_refunds.reservation', 'sig_envelopes.source_id',
    'sov_lines.change_order', 'ss_deficiencies.work_order']
$$;
revoke all on function _bank_cash_on(uuid, date), _clone_links() from public, anon, authenticated;
select _hand_functions_to_app();
