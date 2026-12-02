-- 0111 BF-08 (first part): what has to be true before a month can close.
--
-- 0086 gave the month a close and 0092 made a closed month mean something. What was missing is the other half:
-- nothing stopped a month closing with cash that had moved and never been checked against the bank, or with an
-- entry still sitting as a draft. This migration adds those checks and lets them stop the close.
--
-- No state rule about month-end steps has been verified, so nothing here is presented as law. Which checks stop
-- a close is the district's own procedure, held as a setting, and every check is counted whether or not it stops
-- anything.
--
-- Recurring journal entries, the other half of BF-08, are a separate migration.

-- ---------------------------------------------------------------- 1. the district's list

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options)
select o.id, 'month_close_blockers', '["journal_drafts", "funds_out_of_balance", "bank_accounts_unreconciled"]'::jsonb,
       'District procedure. No state rule about month-end steps has been verified, so none is claimed.',
       'Finance', 'What must be clear before a month can close',
       'Each item on this list stops a month closing until it is clear. An item left off is still counted on the close screen and stored with the month, so anyone can see what was let through.',
       'list', 'cfo',
       '["journal_drafts", "funds_out_of_balance", "bank_accounts_unreconciled", "payables_out_of_tie", "encumbrance_out_of_tie"]'::jsonb
  from organizations o
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'month_close_blockers');

-- ---------------------------------------------------------------- 2. bank accounts nobody has reconciled

-- A bank account needs reconciling for a month when cash moved through it in that month, by the ledger. It is
-- reconciled when a reconciliation has been signed on a statement dated the month's last day or later. A bank
-- account nothing moved through is never on this list: it would block every close for ever.
create or replace function bank_accounts_unreconciled(p_month date)
returns table (bank_account uuid, key text, name text, last4 text, through date)
language sql stable security definer set search_path = public as $$
  with m as (select date_trunc('month', p_month)::date a, (date_trunc('month', p_month) + interval '1 month - 1 day')::date z)
  select b.id, b.key, b.name, b.data ->> 'last4', m.z
    from records b, m
   where b.kind = 'bank_account' and b.org_id = current_org()
     and exists (select 1 from journal_lines l
                   join journal_entries e on e.id = l.entry
                   join bank_cash_accounts c on c.account = l.account
                  where c.bank_account = b.id and journal_in_books(e.status) and e.entry_date between m.a and m.z)
     and not exists (select 1 from reconciliations r join bank_statements s on s.id = r.statement
                      where s.bank_account = b.id and s.statement_date >= m.z)
   order by b.name
$$;
revoke all on function bank_accounts_unreconciled(date) from public, anon;

-- ---------------------------------------------------------------- 3. the checklist, with three more facts

-- Every key 0086 and 0092 defined keeps its name and its meaning: close_period stores the checklist as the
-- month's `carried` record, and the screens read them by name.
--
-- The two tie-outs compare a control total in the books with the documents behind it, as things stand now:
--   payables      the accounts payable control accounts, against invoices approved and not yet paid
--   encumbrance   open encumbrance in the budget ledger, against purchase orders issued or received and not closed
-- Each is the difference in dollars, so nothing reads as a bare yes or no.
create or replace function period_checklist(p_month date)
returns jsonb language sql stable security definer set search_path = public as $$
  with m as (select date_trunc('month', p_month)::date a, (date_trunc('month', p_month) + interval '1 month')::date b)
  select jsonb_build_object(
    'month', (select a from m),
    'ended', (select b from m) <= current_date,
    'closed', exists (select 1 from fiscal_periods p, m where p.month_start = m.a and p.status = 'Closed'),
    'draft_runs', (select count(*) from payment_runs r, m where r.status = 'Draft' and r.run_date >= m.a and r.run_date < m.b),
    'ready_unpaid', (select count(*) from invoices i, m where i.status = 'Ready to pay' and i.received >= m.a and i.received < m.b),
    'invoices_open', (select count(*) from invoices i, m where i.status not in ('Paid', 'Ready to pay') and i.received >= m.a and i.received < m.b),
    'transfers_waiting', (select count(*) from budget_transfers t, m where t.status = 'Requested' and t.created_at >= m.a and t.created_at < m.b),
    'pos_not_received', (select count(*) from purchase_orders o, m where o.status = 'Issued' and o.issued_at >= m.a and o.issued_at < m.b),
    'ledger_entries', (select count(*) from ledger l, m where l.created_at >= m.a and l.created_at < m.b),
    'expense_total', (select coalesce(sum(amount), 0) from ledger l, m where l.kind = 'expense' and l.created_at >= m.a and l.created_at < m.b),
    'journal_drafts', (select count(*) from journal_entries e, m where e.period = m.a and e.status = 'Draft'),
    'funds_out_of_balance', (select count(*) from trial_balance_check((select a from m)) where difference <> 0),
    'bank_accounts_unreconciled', (select count(*) from bank_accounts_unreconciled((select a from m))),
    'payables_out_of_tie',
      coalesce((select sum(l.credit - l.debit) from journal_lines l join journal_entries e on e.id = l.entry
                  join records r on r.id = l.account
                 where journal_in_books(e.status) and r.data -> 'fasrg' ->> 'object' = control_object('ap')), 0)
      - coalesce((select sum(i.amount) from invoices i where i.status = 'Ready to pay'), 0),
    'encumbrance_out_of_tie',
      coalesce((select sum(case l.kind when 'encumbrance' then l.amount when 'liquidation' then -l.amount else 0 end) from ledger l), 0)
      - coalesce((select sum(o.amount) from purchase_orders o where o.status in ('Issued', 'Received')), 0))
$$;

-- ---------------------------------------------------------------- 4. what is stopping this month

-- One row per thing in the way, in the district's own order, each a sentence a person can act on and the screen
-- it is fixed on. A bank account gets a row of its own, because "one account" is not something anyone can fix.
create or replace function period_blockers(p_month date)
returns table (key text, count numeric, sentence text, link text)
language sql stable security definer set search_path = public as $$
  with m as (select date_trunc('month', p_month)::date a),
       c as (select period_checklist(p_month) j),
       want as (select k.value #>> '{}' as key, k.ordinality as o
                  from jsonb_array_elements(coalesce(_setting('month_close_blockers'),
                         '["journal_drafts", "funds_out_of_balance", "bank_accounts_unreconciled"]'::jsonb)) with ordinality k),
       found as (
    select 'journal_drafts' as key, (c.j ->> 'journal_drafts')::numeric as n,
           format('%s journal %s for %s still a draft. Post or change %s first: a draft is not in the trial balance.',
                  c.j ->> 'journal_drafts', case when (c.j ->> 'journal_drafts')::int = 1 then 'entry is' else 'entries are' end,
                  to_char(m.a, 'FMMonth YYYY'), case when (c.j ->> 'journal_drafts')::int = 1 then 'it' else 'them' end) as sentence,
           'journal' as link from c, m where (c.j ->> 'journal_drafts')::int > 0
    union all
    select 'funds_out_of_balance', (c.j ->> 'funds_out_of_balance')::numeric,
           format('%s %s not balance for %s. Find the entry on the Journal screen.', c.j ->> 'funds_out_of_balance',
                  case when (c.j ->> 'funds_out_of_balance')::int = 1 then 'fund does' else 'funds do' end, to_char(m.a, 'FMMonth YYYY')),
           'journal' from c, m where (c.j ->> 'funds_out_of_balance')::int > 0
    union all
    select 'bank_accounts_unreconciled', 1,
           format('%s%s is not reconciled through %s. Cash moved through it that month, and no reconciliation covering the month end has been signed.',
                  b.name, case when b.last4 is null then '' else ' ending ' || b.last4 end, to_char(b.through, 'FMDD FMMonth YYYY')),
           'bank-reconciliation' from bank_accounts_unreconciled(p_month) b
    union all
    select 'payables_out_of_tie', (c.j ->> 'payables_out_of_tie')::numeric,
           format('Accounts payable in the ledger differs from the invoices approved and not yet paid by %s.',
                  to_char((c.j ->> 'payables_out_of_tie')::numeric, 'FM$999,999,999,990.00')),
           'accounts-payable' from c where (c.j ->> 'payables_out_of_tie')::numeric <> 0
    union all
    select 'encumbrance_out_of_tie', (c.j ->> 'encumbrance_out_of_tie')::numeric,
           format('Open encumbrances in the budget ledger differ from the open purchase orders by %s.',
                  to_char((c.j ->> 'encumbrance_out_of_tie')::numeric, 'FM$999,999,999,990.00')),
           'purchase-orders' from c where (c.j ->> 'encumbrance_out_of_tie')::numeric <> 0)
  select f.key, f.n, f.sentence, f.link from found f join want w on w.key = f.key order by w.o, f.sentence
$$;
revoke all on function period_blockers(date) from public, anon;

-- ---------------------------------------------------------------- 5. the close refuses while anything is in the way

create or replace function close_period(p_month date, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare c jsonb := period_checklist(p_month); a jsonb; m date := date_trunc('month', p_month)::date; first text; n int;
begin
  a := authorize('finance.period.close', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not (c ->> 'ended')::boolean then return jsonb_build_object('allowed', false, 'reason', 'That month has not ended yet.'); end if;
  if (c ->> 'closed')::boolean then return jsonb_build_object('allowed', false, 'reason', 'That month is already closed.'); end if;
  if (c ->> 'draft_runs')::int > 0 or (c ->> 'transfers_waiting')::int > 0 then
    return refuse('finance.period.close', 'Release or cancel the draft payment runs and decide the waiting budget transfers first.', m::text);
  end if;
  select count(*), min(b.sentence) filter (where b.rn = 1) into n, first
    from (select sentence, row_number() over () as rn from period_blockers(p_month)) b;
  if n > 0 then
    return refuse('finance.period.close',
      first || case when n > 1 then format(' %s more %s in the way; the close screen lists them.', n - 1, case when n = 2 then 'thing is' else 'things are' end) else '' end,
      m::text);
  end if;
  insert into fiscal_periods (fiscal_year, month_start, status, closed_by, note, carried)
    values (fiscal_year(m), m, 'Closed', current_person_id(), p_note, c - 'month' - 'ended' - 'closed')
  on conflict (org_id, month_start) do update set status = 'Closed', closed_by = excluded.closed_by, closed_at = now(), note = excluded.note, carried = excluded.carried;
  perform write_audit('finance.period.close', 'Allowed', concat_ws('; ', to_char(m, 'Mon YYYY'), p_note));
  return a || jsonb_build_object('status', 'Closed');
end $$;

select _hand_functions_to_app();
