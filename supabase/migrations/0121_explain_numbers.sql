-- 0121 UX-06: explain any number.
--
-- explain_number(kind, key) answers "how was this calculated?" for five numbers the finance screens show:
--   budget_available  key: an account key       budget, less spending and open encumbrances, this fiscal year
--   encumbrance       key: an account key       encumbrances from purchase orders, less what was liquidated
--   cash              key: a fund code          posted debits to the fund's cash account, less credits
--   payables_aging    key: 0-30, 31-60, 61-90, over-90 or all    unpaid invoices by days since the invoice date
--   undeposited       key: ignored              receipts not yet in a banked deposit
--
-- It returns { kind, key, label, value, formula (in words), inputs: [{label, amount}], records: [{kind, id, label,
-- amount, date, link}] }. The inputs always add up to value; stacks/finance/tests/explain.test.sql checks that each
-- value is the same number the screen shows. It runs as the caller, so it explains only what the caller can already
-- see: row-level security decides, not this function.

create or replace function explain_number(p_kind text, p_key text default null)
returns jsonb language plpgsql stable set search_path = public as $$
declare acct records; fyr int := fiscal_year(); r jsonb; ins jsonb; recs jsonb; v numeric; lo int; hi int;
begin
  if p_kind in ('budget_available', 'encumbrance') then
    select * into acct from records where kind = 'account_code' and key = p_key;
    if not found then return null; end if;
    with l as (select kind, amount, source, created_at, id from ledger where account = acct.id and fiscal_year = fyr)
    select jsonb_build_object(
             'budget', coalesce((select amount from budget_lines where account = acct.id and fiscal_year = fyr), 0),
             'spent', coalesce((select sum(amount) from l where kind = 'expense'), 0),
             'encumbered', coalesce((select sum(amount) from l where kind = 'encumbrance'), 0),
             'liquidated', coalesce((select sum(amount) from l where kind = 'liquidation'), 0),
             'rows', coalesce((select jsonb_agg(jsonb_build_object('kind', kind, 'id', source, 'label', initcap(kind) || ' from ' || source,
                                 'amount', amount, 'date', created_at::date, 'link', 'general-ledger') order by created_at desc, id desc)
                               from (select * from l where p_kind = 'budget_available' or kind in ('encumbrance', 'liquidation')
                                      order by created_at desc, id desc limit 50) x), '[]'))
      into r;
    if p_kind = 'budget_available' then
      ins := jsonb_build_array(
        jsonb_build_object('label', format('Budget for fiscal year %s', fyr), 'amount', (r ->> 'budget')::numeric),
        jsonb_build_object('label', 'Less spending (invoices paid or approved)', 'amount', -(r ->> 'spent')::numeric),
        jsonb_build_object('label', 'Less encumbrances from purchase orders', 'amount', -(r ->> 'encumbered')::numeric),
        jsonb_build_object('label', 'Plus encumbrances released as orders were invoiced or closed', 'amount', (r ->> 'liquidated')::numeric));
      return jsonb_build_object('kind', p_kind, 'key', p_key, 'label', format('Available in %s', acct.name),
        'formula', 'The budget, less what has been spent, less what open purchase orders have set aside. An encumbrance is released when its order is invoiced or closed, so it is not counted twice.',
        'value', budget_available(acct.id), 'inputs', ins, 'records', r -> 'rows');
    else
      ins := jsonb_build_array(
        jsonb_build_object('label', 'Encumbered when purchase orders were issued', 'amount', (r ->> 'encumbered')::numeric),
        jsonb_build_object('label', 'Less released as orders were invoiced or closed', 'amount', -(r ->> 'liquidated')::numeric));
      return jsonb_build_object('kind', p_kind, 'key', p_key, 'label', format('Encumbered in %s', acct.name),
        'formula', 'What purchase orders have set aside from this budget account and not yet released. It is released when the order is invoiced or closed.',
        'value', (r ->> 'encumbered')::numeric - (r ->> 'liquidated')::numeric, 'inputs', ins, 'records', r -> 'rows');
    end if;

  elsif p_kind = 'cash' then
    select jsonb_build_object('acct', c.account_key, 'name', c.fund_name, 'received', c.received, 'paid', c.paid_out, 'balance', c.balance) into r
      from cash_by_fund c where c.fund = p_key;
    if r is null then return null; end if;
    select coalesce(jsonb_agg(jsonb_build_object('kind', 'journal', 'id', x.entry, 'label', x.description, 'amount', x.debit - x.credit,
                     'date', x.entry_date, 'link', 'journal') order by x.entry_date desc, x.entry desc), '[]') into recs
      from (select l.entry, e.description, e.entry_date, l.debit, l.credit
              from journal_lines l join journal_entries e on e.id = l.entry join records a on a.id = l.account
             where l.fund = p_key and a.key = r ->> 'acct' and journal_in_books(e.status)
             order by e.entry_date desc, l.entry desc limit 50) x;
    return jsonb_build_object('kind', p_kind, 'key', p_key, 'label', format('Cash in fund %s', p_key),
      'formula', format('Every posted debit to the fund''s cash account (%s), less every posted credit. Reversed entries count, with their reversals, so a mistake and its correction cancel out.', r ->> 'acct'),
      'value', (r ->> 'balance')::numeric,
      'inputs', jsonb_build_array(jsonb_build_object('label', 'Received (debits)', 'amount', (r ->> 'received')::numeric),
                                  jsonb_build_object('label', 'Less paid out (credits)', 'amount', -(r ->> 'paid')::numeric)),
      'records', recs);

  elsif p_kind = 'payables_aging' then
    select case coalesce(p_key, 'all') when '0-30' then 0 when '31-60' then 31 when '61-90' then 61 when 'over-90' then 91 when 'all' then 0 end,
           case coalesce(p_key, 'all') when '0-30' then 30 when '31-60' then 60 when '61-90' then 90 else 100000 end into lo, hi;
    if lo is null then return null; end if;
    select coalesce(jsonb_agg(jsonb_build_object('kind', 'invoice', 'id', i.id, 'label', format('%s %s, %s days', v.name, i.invoice_no, current_date - i.invoice_date),
                     'amount', coalesce(i.pay_amount, i.amount), 'date', i.invoice_date, 'link', 'accounts-payable') order by i.invoice_date, i.id), '[]'),
           coalesce(sum(coalesce(i.pay_amount, i.amount)), 0) into recs, v
      from invoices i join records v on v.id = i.vendor
     where i.status in ('Needs coding', 'Waiting on receiving', 'Match exception', 'Possible duplicate', 'Ready for approval',
                        'Needs second approval', 'On hold', 'Ready to pay')
       and current_date - i.invoice_date between lo and hi;
    return jsonb_build_object('kind', p_kind, 'key', coalesce(p_key, 'all'),
      'label', case coalesce(p_key, 'all') when 'all' then 'Unpaid invoices' when 'over-90' then 'Unpaid invoices over 90 days old' else format('Unpaid invoices %s days old', p_key) end,
      'formula', 'Every invoice entered and not yet paid, counted from the date on the invoice. The amount is what will be paid, after any credit or adjustment.',
      'value', v, 'inputs', (select coalesce(jsonb_agg(jsonb_build_object('label', x ->> 'label', 'amount', (x ->> 'amount')::numeric)), '[]') from jsonb_array_elements(recs) x),
      'records', recs);

  elsif p_kind = 'undeposited' then
    select coalesce(jsonb_agg(jsonb_build_object('kind', 'receipt', 'id', rc.id, 'label', format('%s, %s', rc.payer, rc.description),
                     'amount', rc.amount, 'date', rc.received_on, 'link', 'receipts') order by rc.received_on, rc.id), '[]'),
           coalesce(sum(rc.amount), 0) into recs, v
      from receipts rc
     where rc.voided_at is null
       and (rc.deposit is null or exists (select 1 from deposits d where d.id = rc.deposit and d.status = 'Draft'));
    return jsonb_build_object('kind', p_kind, 'key', null, 'label', 'Received and not yet banked',
      'formula', 'Every receipt not voided that is not in a deposit already banked. A receipt in a deposit still being put together counts, because the money has not gone to the bank yet.',
      'value', v, 'inputs', (select coalesce(jsonb_agg(jsonb_build_object('label', x ->> 'label', 'amount', (x ->> 'amount')::numeric)), '[]') from jsonb_array_elements(recs) x),
      'records', recs);
  end if;
  return null;
end $$;
grant execute on function explain_number(text, text) to authenticated;

select _hand_functions_to_app();
