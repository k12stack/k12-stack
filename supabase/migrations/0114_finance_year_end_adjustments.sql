-- 0114 BF-20 (second part): the adjusting period, the year-end accrual, and open purchase orders.
--
-- 0113 closes a year. Three things happen between the last month's close and that: the auditor's adjustments go
-- in, goods that arrived before year end without an invoice are counted as that year's spending, and purchase
-- orders still open are carried into the new year or let go.
--
-- Read from the owner's copy of TEA FASRG Version 20, Module 1 FAR Appendices
-- (docs/knowledge-base/business-finance-sources/FASRG-20/SOURCE.md):
--   C.2.2, page 249 (read 2026-12-02)  Outstanding Encumbrances at Year-End: the example closes outstanding
--                                      encumbrances at year end and records them again at the beginning of the
--                                      next fiscal year, where the orders are valid and are to be re-encumbered.
--   A.4.2 (read 2026-11-30, in 0091)   object 2210 is accrued expenditures.
-- The guide has not been read for any rule about an adjusting period, so none is claimed: it is how this stack
-- lets audit entries into a year whose months are closed, and nothing more.

-- ---------------------------------------------------------------- 1. the adjusting period

alter table journal_entries add column if not exists adjusting boolean not null default false;
comment on column journal_entries.adjusting is 'Dated the fiscal year''s last day and allowed into its closed last month while that year''s adjusting period is open (0114).';

alter table fiscal_years drop constraint if exists fiscal_years_status_check;
alter table fiscal_years add constraint fiscal_years_status_check check (status in ('Adjusting', 'Closed', 'Reopened'));
alter table fiscal_years alter column closed_at drop not null, alter column closed_at drop default;
alter table fiscal_years add column if not exists adjusting_opened_by uuid references people(id),
                         add column if not exists adjusting_opened_at timestamptz;

create or replace function open_adjusting_period(p_fiscal_year int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c jsonb := year_end_checklist(p_fiscal_year);
begin
  a := authorize('finance.year.close', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if (c ->> 'closed')::boolean then
    return refuse('finance.year.close', format('Fiscal year %s is closed. Reopen it first if it needs an adjustment.', p_fiscal_year), p_fiscal_year::text);
  end if;
  if not (c ->> 'ended')::boolean then
    return refuse('finance.year.close', format('Fiscal year %s has not ended yet.', p_fiscal_year), p_fiscal_year::text);
  end if;
  if jsonb_array_length(c -> 'months_open') > 0 then
    return refuse('finance.year.close', format('The adjusting period opens after every month of the year is closed. %s still open.',
             case when jsonb_array_length(c -> 'months_open') = 1 then (c -> 'months_open' ->> 0) || ' is'
                  else jsonb_array_length(c -> 'months_open') || ' months are' end), p_fiscal_year::text);
  end if;
  insert into fiscal_years (fiscal_year, status, adjusting_opened_by, adjusting_opened_at)
    values (p_fiscal_year, 'Adjusting', current_person_id(), now())
  on conflict (org_id, fiscal_year) do update set status = 'Adjusting', adjusting_opened_by = excluded.adjusting_opened_by,
    adjusting_opened_at = excluded.adjusting_opened_at;
  perform write_audit('finance.year.adjusting', 'Allowed', format('Adjusting period opened for fiscal year %s', p_fiscal_year));
  return a || jsonb_build_object('status', 'Adjusting', 'fiscal_year', p_fiscal_year);
end $$;

-- An adjusting entry is an ordinary draft with one difference: it is dated the year's last day and may be posted
-- into that closed month. Who may write it and who may post it are unchanged.
create or replace function create_adjusting_entry(p_fiscal_year int, p_description text, p_lines jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  if not exists (select 1 from fiscal_years y where y.fiscal_year = p_fiscal_year and y.status = 'Adjusting') then
    return refuse('finance.journal.enter', format('The adjusting period for fiscal year %s is not open. It opens on the Year end screen once every month is closed, and ends when the year is closed.', p_fiscal_year), p_fiscal_year::text);
  end if;
  r := create_journal_entry(fiscal_year_start(p_fiscal_year + 1) - 1, p_description, p_lines, 'adjusting:' || p_fiscal_year);
  if (r ->> 'allowed')::boolean then
    update journal_entries set adjusting = true where id = r ->> 'id';
  end if;
  return r || jsonb_build_object('adjusting', true);
end $$;

do $$ declare d text; begin
  d := pg_get_functiondef('post_journal_entry(text)'::regprocedure);
  if position('e.adjusting' in d) = 0 then
    d := replace(d, $x$  shut := period_closed_reason(e.entry_date);
  if shut is not null then return refuse('finance.journal.post', shut, p_entry); end if;$x$,
$x$  -- 0114: an adjusting entry goes into the year's closed last month while that year's adjusting period is open.
  if e.adjusting then
    if not exists (select 1 from fiscal_years y where y.fiscal_year = fiscal_year(e.entry_date) and y.status = 'Adjusting') then
      return refuse('finance.journal.post', format('The adjusting period for fiscal year %s is not open, so this adjusting entry cannot be posted.', fiscal_year(e.entry_date)), p_entry);
    end if;
  else
    shut := period_closed_reason(e.entry_date);
    if shut is not null then return refuse('finance.journal.post', shut, p_entry); end if;
  end if;$x$);
    if position('e.adjusting' in d) = 0 then raise exception '0114 could not find the closed-month check in post_journal_entry'; end if;
    execute d;
  end if;
end $$;

-- ---------------------------------------------------------------- 2. goods received, not invoiced

-- An order counts when it was received on or before the year's last day and no invoice for it had reached the
-- journal by then. Each is accrued once.
create or replace function _received_not_invoiced(p_fiscal_year int)
returns table (po text, account uuid, account_key text, vendor text, amount numeric, received date)
language sql stable security definer set search_path = public as $$
  with z as (select fiscal_year_start(p_fiscal_year) as a, (fiscal_year_start(p_fiscal_year + 1) - 1) as d)
  select o.id, o.account, r.key, v.name, o.amount, o.received_at::date
    from purchase_orders o join records r on r.id = o.account left join records v on v.id = o.vendor, z
   where o.status = 'Received' and o.received_at::date between z.a and z.d
     and not exists (select 1 from invoices i join journal_entries e on e.source = i.id
                      where i.po = o.id and journal_in_books(e.status) and e.entry_date <= z.d)
     and not exists (select 1 from journal_entries e where e.source = 'year_end_accrual:' || p_fiscal_year || ':' || o.id and journal_in_books(e.status))
   order by o.id
$$;
revoke all on function _received_not_invoiced(int) from public, anon, authenticated;

create or replace function accrue_received_not_invoiced(p_fiscal_year int, p_dry_run boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; z date := fiscal_year_start(p_fiscal_year + 1) - 1; n0 date := fiscal_year_start(p_fiscal_year + 1);
        back date; o record; je text; f text; acc uuid; made int := 0; list jsonb; total numeric;
begin
  if not finance_staff() then
    return refuse('finance.year.close', 'Only finance staff can see the year-end accrual.', p_fiscal_year::text);
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('po', x.po, 'account_key', x.account_key, 'vendor', x.vendor, 'amount', x.amount, 'received', x.received) order by x.po), '[]'::jsonb),
         coalesce(sum(x.amount), 0) into list, total from _received_not_invoiced(p_fiscal_year) x;
  if p_dry_run then
    return jsonb_build_object('allowed', true, 'dry_run', true, 'orders', list, 'total', total);
  end if;

  a := authorize('finance.year.close', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from fiscal_years y where y.fiscal_year = p_fiscal_year and y.status = 'Adjusting') then
    return refuse('finance.year.close', format('Open the adjusting period for fiscal year %s first. The accrual is dated the year''s last day, in a month that is closed.', p_fiscal_year), p_fiscal_year::text);
  end if;
  back := first_open_month(n0);
  if back is null then
    return refuse('finance.year.close', format('Every month since %s is closed, so the accrual would have nowhere to reverse. Reopen a month in the new year first.', to_char(n0, 'FMMonth YYYY')), p_fiscal_year::text);
  end if;
  back := greatest(n0, back);

  for o in select * from _received_not_invoiced(p_fiscal_year) loop
    select data -> 'fasrg' ->> 'fund' into f from records where id = o.account;
    acc := control_account('accrual', f);
    -- the old year: the expenditure, and what is owed for it
    insert into journal_entries (entry_date, period, source, description, created_by, adjusting)
      values (z, date_trunc('month', z)::date, 'year_end_accrual:' || p_fiscal_year || ':' || o.po,
              format('Received, not invoiced at year end: %s%s', o.po, coalesce(' from ' || o.vendor, '')), null, true)
      returning id into je;
    insert into journal_lines (entry, account, fund, debit, credit, memo) values
      (je, o.account, f, o.amount, 0, 'Received, not invoiced'), (je, acc, f, 0, o.amount, 'Received, not invoiced');
    update journal_entries set status = 'Posted', posted_by = current_person_id(), posted_at = now() where id = je;
    -- the new year: taken back out, so the invoice counts once when it is approved
    insert into journal_entries (entry_date, period, source, description, created_by)
      values (back, date_trunc('month', back)::date, 'year_end_accrual_reversal:' || p_fiscal_year || ':' || o.po,
              format('Reverses the year-end accrual for %s. Its invoice is this year''s payment, not this year''s spending.', o.po), null)
      returning id into je;
    insert into journal_lines (entry, account, fund, debit, credit, memo) values
      (je, acc, f, o.amount, 0, 'Accrual reversed'), (je, o.account, f, 0, o.amount, 'Accrual reversed');
    update journal_entries set status = 'Posted', posted_by = current_person_id(), posted_at = now() where id = je;
    made := made + 1;
  end loop;
  perform write_audit('finance.year.accrual', 'Allowed', format('Fiscal year %s: %s received-not-invoiced %s accrued, %s', p_fiscal_year, made,
                      case when made = 1 then 'order' else 'orders' end, to_char(total, 'FM$999,999,999,990.00')));
  return a || jsonb_build_object('accrued', made, 'total', case when made = 0 then 0 else total end, 'reverses_on', back);
end $$;

-- ---------------------------------------------------------------- 3. purchase orders still open at year end

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options)
select o.id, 'year_end_open_po', '"reencumber"'::jsonb,
       'TEA FASRG Version 20, Module 1 FAR Appendices, C.2.2 Outstanding Encumbrances at Year-End (page 249; read 2026-12-02): the guide''s example closes outstanding encumbrances at year end and records them again at the beginning of the next fiscal year, where the orders are valid and are to be re-encumbered. Letting them lapse instead is a district choice.',
       'Finance', 'Purchase orders still open at year end',
       'reencumber carries each open order''s encumbrance into the new year''s budget. lapse releases it; the order stays open and unfunded until purchasing cancels it or it is funded again.',
       'text', 'cfo', '["reencumber", "lapse"]'::jsonb
  from organizations o
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'year_end_open_po');

create or replace function _open_orders_at_year_end(p_fiscal_year int)
returns table (po text, account uuid, account_key text, vendor text, status text, open_amount numeric)
language sql stable security definer set search_path = public as $$
  select o.id, o.account, r.key, v.name, o.status, e.open
    from purchase_orders o
    join (select l.source, sum(case l.kind when 'encumbrance' then l.amount when 'liquidation' then -l.amount else 0 end) as open
            from ledger l where l.fiscal_year = p_fiscal_year and l.kind in ('encumbrance', 'liquidation') group by l.source) e on e.source = o.id
    join records r on r.id = o.account left join records v on v.id = o.vendor
   where o.status in ('Issued', 'Received') and e.open > 0
   order by o.id
$$;
revoke all on function _open_orders_at_year_end(int) from public, anon, authenticated;

create or replace function roll_open_purchase_orders(p_fiscal_year int, p_dry_run boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; rule text := coalesce(_setting('year_end_open_po') #>> '{}', 'reencumber'); o record; n int := 0;
        list jsonb; total numeric; shut text;
begin
  if not finance_staff() then
    return refuse('finance.year.close', 'Only finance staff can see open purchase orders at year end.', p_fiscal_year::text);
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('po', x.po, 'account_key', x.account_key, 'vendor', x.vendor, 'status', x.status, 'amount', x.open_amount) order by x.po), '[]'::jsonb),
         coalesce(sum(x.open_amount), 0) into list, total from _open_orders_at_year_end(p_fiscal_year) x;
  if p_dry_run then
    return jsonb_build_object('allowed', true, 'dry_run', true, 'rule', rule, 'orders', list, 'total', total);
  end if;

  a := authorize('finance.year.close', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if rule not in ('reencumber', 'lapse') then
    return refuse('finance.year.close', format('The setting for open purchase orders at year end is "%s". It has to be reencumber or lapse.', rule), p_fiscal_year::text);
  end if;
  if fiscal_year_start(p_fiscal_year + 1) > current_date then
    return refuse('finance.year.close', format('Fiscal year %s has not ended yet, so its open orders are not carried anywhere.', p_fiscal_year), p_fiscal_year::text);
  end if;
  shut := period_closed_reason(current_date);
  if shut is not null then return refuse('finance.year.close', shut, p_fiscal_year::text); end if;

  for o in select * from _open_orders_at_year_end(p_fiscal_year) loop
    insert into ledger (account, fiscal_year, kind, amount, source) values (o.account, p_fiscal_year, 'liquidation', o.open_amount, o.po);
    if rule = 'reencumber' then
      insert into ledger (account, fiscal_year, kind, amount, source) values (o.account, p_fiscal_year + 1, 'encumbrance', o.open_amount, o.po);
    end if;
    n := n + 1;
  end loop;
  perform write_audit('finance.year.open_orders', 'Allowed', format('Fiscal year %s: %s open %s %s, %s', p_fiscal_year, n,
                      case when n = 1 then 'order' else 'orders' end, case rule when 'reencumber' then 'carried into ' || (p_fiscal_year + 1) else 'lapsed' end,
                      to_char(case when n = 0 then 0 else total end, 'FM$999,999,999,990.00')));
  return a || jsonb_build_object('carried', case rule when 'reencumber' then n else 0 end, 'lapsed', case rule when 'lapse' then n else 0 end,
                                 'rule', rule, 'total', case when n = 0 then 0 else total end);
end $$;

-- ---------------------------------------------------------------- 4. the checklist and the close know about all three

do $$ declare d text; begin
  d := pg_get_functiondef('year_end_checklist(int)'::regprocedure);
  if position('adjusting_open' in d) = 0 then
    d := replace(d, $x$    'next_year_closed',$x$, $x$    'adjusting_open', exists (select 1 from fiscal_years f where f.fiscal_year = p_fiscal_year and f.status = 'Adjusting'),
    'received_not_invoiced', (select count(*) from _received_not_invoiced(p_fiscal_year)),
    'received_not_invoiced_total', coalesce((select sum(x.amount) from _received_not_invoiced(p_fiscal_year) x), 0),
    'open_orders_to_carry', (select count(*) from _open_orders_at_year_end(p_fiscal_year)),
    'open_orders_total', coalesce((select sum(x.open_amount) from _open_orders_at_year_end(p_fiscal_year) x), 0),
    'open_orders_rule', coalesce(_setting('year_end_open_po') #>> '{}', 'reencumber'),
    'next_year_closed',$x$);
    if position('adjusting_open' in d) = 0 then raise exception '0114 could not extend year_end_checklist'; end if;
    execute d;
  end if;

  d := pg_get_functiondef('close_fiscal_year(int, boolean, text)'::regprocedure);
  if position('prepared an adjusting entry' in d) = 0 then
    d := replace(d, $x$  -- One entry per fund, dated the year's last day.$x$,
$x$  -- No one closes a year they prepared an adjustment for (0114).
  if exists (select 1 from journal_entries e where e.adjusting and e.created_by = current_person_id()
              and e.entry_date = z and journal_in_books(e.status)) then
    return refuse('finance.year.close', format('You prepared an adjusting entry for fiscal year %s, so someone else closes it. No one approves their own work.', p_fiscal_year), p_fiscal_year::text);
  end if;

  -- One entry per fund, dated the year's last day.$x$);
    d := replace(d, $x$insert into fiscal_years (fiscal_year, status, closed_by, note, entries, to_fund_balance)
    values (p_fiscal_year, 'Closed', current_person_id(), p_note, made, total)$x$,
$x$insert into fiscal_years (fiscal_year, status, closed_by, closed_at, note, entries, to_fund_balance)
    values (p_fiscal_year, 'Closed', current_person_id(), now(), p_note, made, total)$x$);
    if position('prepared an adjusting entry' in d) = 0 or position('closed_by, closed_at, note' in d) = 0 then
      raise exception '0114 could not extend close_fiscal_year';
    end if;
    execute d;
  end if;
end $$;

select _hand_functions_to_app();
