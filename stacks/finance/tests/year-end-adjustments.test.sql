-- BF-20 (second part) The adjusting period, the year-end accrual, and open purchase orders (0114).
-- Run: core/tests/run.sh stacks/finance/tests/year-end-adjustments.test.sql
--
-- Tess: Accounts Payable, Manager. Ray: Accounts Payable, Specialist. The CFO is the chief over finance.
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select fiscal_year() - 1 as fy \gset
select fiscal_year_start(:fy) as y0 \gset
select (fiscal_year_start(:fy + 1) - 1) as y1 \gset
select fiscal_year_start(:fy + 1) as n0 \gset
reset role;
select control_account('cash', '199') as cash \gset
select id as sup from records where kind = 'account_code' and key = 'SUP' \gset
select id as legal from records where kind = 'account_code' and key = 'LEGAL' \gset
insert into records (kind, key, name, data, owner_stack) values ('vendor', 'V-YE', 'Year End Supply Co', '{}', 'procurement') returning id as vend \gset
-- Two orders from the year being closed: one still on its way, one received with no invoice yet.
insert into purchase_orders (id, department, account, vendor, amount, status, issued_at) values
  ('PO-YE1', 'maintenance', :'sup', :'vend', 1000, 'Issued', :'y1'::date - 20);
insert into purchase_orders (id, department, account, vendor, amount, status, issued_at, received_at) values
  ('PO-YE2', 'maintenance', :'legal', :'vend', 400, 'Received', :'y1'::date - 30, :'y1'::date - 5);
insert into ledger (account, fiscal_year, kind, amount, source) values (:'sup', :fy, 'encumbrance', 1000, 'PO-YE1'), (:'legal', :fy, 'encumbrance', 400, 'PO-YE2');
set role authenticated;

create function pg_temp.l(p_account text, p_debit numeric, p_credit numeric) returns jsonb language sql as $$
  select jsonb_build_object('account', p_account, 'debit', p_debit, 'credit', p_credit) $$;
create function pg_temp.close_months(p_fy int) returns int language plpgsql as $$
declare m date; n int := 0; r jsonb; begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000003', false);
  for m in select generate_series(fiscal_year_start(p_fy), fiscal_year_start(p_fy) + interval '11 months', interval '1 month')::date loop
    r := close_period(m, 'test');
    if not (r ->> 'allowed')::boolean then raise exception 'close % refused: %', m, r ->> 'reason'; end if;
    n := n + 1;
  end loop;
  return n;
end $$;

-- ===== Previews work at any time and post nothing =====
select (select count(*) from journal_entries) as je0 \gset
select (select count(*) from ledger) as lg0 \gset
select accrue_received_not_invoiced(:fy) as a0 \gset
select t_ok(t_allowed(:'a0'::jsonb) and ((:'a0'::jsonb) ->> 'dry_run')::boolean and jsonb_array_length((:'a0'::jsonb) -> 'orders') = 1
        and ((:'a0'::jsonb) ->> 'total')::numeric = 400, 'The accrual preview finds the one order received and not invoiced: 400');
select roll_open_purchase_orders(:fy) as r0 \gset
select t_ok(t_allowed(:'r0'::jsonb) and jsonb_array_length((:'r0'::jsonb) -> 'orders') = 2 and ((:'r0'::jsonb) ->> 'total')::numeric = 1400
        and (:'r0'::jsonb ->> 'rule') = 'reencumber', 'The purchase order preview finds both open orders, 1,400, and the district''s rule is to re-encumber');
select t_ok((select count(*) from journal_entries) = :je0 and (select count(*) from ledger) = :lg0, 'Neither preview posts anything');
select t_ok((year_end_checklist(:fy) ->> 'received_not_invoiced')::int = 1 and (year_end_checklist(:fy) ->> 'open_orders_to_carry')::int = 2,
  'The year-end checklist counts both');

-- ===== The adjusting period =====
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(open_adjusting_period(:fy)), 'The adjusting period cannot open while months of the year are still open');
select t_ok(not t_allowed(accrue_received_not_invoiced(:fy, false)), 'and the accrual cannot post without it');
select pg_temp.close_months(:fy);
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(open_adjusting_period(:fy)), 'A Manager cannot open the adjusting period');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(create_adjusting_entry(:fy, 'Too early', jsonb_build_array(pg_temp.l('SUP', 25, 0), pg_temp.l('LEGAL', 0, 25)))),
  'An adjusting entry cannot be written before the adjusting period is open');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(open_adjusting_period(:fy)), 'With every month closed, the chief opens the adjusting period');
select t_ok((select status from fiscal_years where fiscal_year = :fy) = 'Adjusting', 'The year is recorded as adjusting');
select t_ok((year_end_checklist(:fy) ->> 'adjusting_open')::boolean and not (year_end_checklist(:fy) ->> 'closed')::boolean, 'The checklist says it is open, and the year is not closed');

select set_config('request.jwt.claim.sub', :'RAY', false);
select create_adjusting_entry(:fy, 'Auditor reclass of legal fees', jsonb_build_array(pg_temp.l('SUP', 25, 0), pg_temp.l('LEGAL', 0, 25))) as adj \gset
select (:'adj'::jsonb) ->> 'id' as aje \gset
select t_ok(t_allowed(:'adj'::jsonb) and (select adjusting and entry_date = :'y1'::date and status = 'Draft' from journal_entries where id = :'aje'),
  'A Specialist drafts an adjusting entry, dated the year''s last day');
select t_ok(not t_allowed(post_journal_entry(:'aje')), 'Whoever wrote it cannot post it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(post_journal_entry(:'aje')), 'A Manager posts it into the closed last month, because the adjusting period is open');
select set_config('request.jwt.claim.sub', :'RAY', false);
select create_journal_entry(:'y1'::date, 'An ordinary entry in the closed month', jsonb_build_array(pg_temp.l('SUP', 5, 0), pg_temp.l('LEGAL', 0, 5))) ->> 'id' as oje \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(post_journal_entry(:'oje')), 'An ordinary entry still cannot be posted into the closed month');
reset role;
delete from journal_lines where entry = :'oje'; delete from journal_entries where id = :'oje';
set role authenticated;
select t_ok((select sum(amount) from fund_operating_statement('199', :'y0'::date, :'y1'::date) where account_key = 'SUP') = 25,
  'The adjustment is part of the year''s activity');

-- ===== The accrual =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(accrue_received_not_invoiced(:fy, false)), 'A Manager cannot post the year-end accrual');
select set_config('request.jwt.claim.sub', :'CFO', false);
select accrue_received_not_invoiced(:fy, false) as a1 \gset
select t_ok(t_allowed(:'a1'::jsonb) and ((:'a1'::jsonb) ->> 'accrued')::int = 1, 'The chief posts it: one order accrued');
select t_ok((select sum(l.debit) from journal_lines l join journal_entries e on e.id = l.entry
              where e.source = 'year_end_accrual:' || :fy || ':PO-YE2' and e.entry_date = :'y1'::date and l.account = :'legal') = 400
        and (select credit - debit from trial_balance_as_of(:'y1'::date, '199') where account_key = '199-2210') = 400,
  'The old year carries the 400 as an expenditure and as accrued expenditures (object 2210)');
select t_ok((select sum(l.credit) from journal_lines l join journal_entries e on e.id = l.entry
              where e.source = 'year_end_accrual_reversal:' || :fy || ':PO-YE2' and e.entry_date >= :'n0'::date and l.account = :'legal') = 400
        and coalesce((select credit - debit from trial_balance_as_of(current_date, '199') where account_key = '199-2210'), 0) = 0,
  'and it reverses in the new year, so the invoice lands once when it arrives');
select t_ok(((accrue_received_not_invoiced(:fy, false)) ->> 'accrued')::int = 0 and (year_end_checklist(:fy) ->> 'received_not_invoiced')::int = 0,
  'Running it again accrues nothing: each order is accrued once');

-- ===== Open purchase orders =====
select roll_open_purchase_orders(:fy, false) as r1 \gset
select t_ok(t_allowed(:'r1'::jsonb) and ((:'r1'::jsonb) ->> 'carried')::int = 2, 'Both open orders are carried into the new year');
select t_ok((select sum(case kind when 'encumbrance' then amount when 'liquidation' then -amount end) from ledger where fiscal_year = :fy and source in ('PO-YE1', 'PO-YE2')) = 0,
  'Nothing is left encumbered in the old year');
select t_ok((select sum(amount) from ledger where fiscal_year = :fy + 1 and kind = 'encumbrance' and source in ('PO-YE1', 'PO-YE2')) = 1400,
  'and 1,400 is encumbered in the new one');
select t_ok(((roll_open_purchase_orders(:fy, false)) ->> 'carried')::int = 0, 'Running it again carries nothing');

-- ===== Close, with the adjustments in =====
select t_ok(t_allowed(close_fiscal_year(:fy, false, 'After audit adjustments')), 'The year closes');
select t_ok((select status from fiscal_years where fiscal_year = :fy) = 'Closed', 'and is recorded as closed, not adjusting');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(create_adjusting_entry(:fy, 'Too late', jsonb_build_array(pg_temp.l('SUP', 2, 0), pg_temp.l('LEGAL', 0, 2)))),
  'Once the year is closed, no more adjusting entries');
select t_ok((select credit - debit from trial_balance_as_of(:'y1'::date, '199') where account_key = '199-3600') = -400,
  'Fund balance took the year''s result: the 400 accrued, with no revenue (the reclassification nets to nothing)');

-- ===== A district that lets encumbrances lapse =====
reset role;
update settings set value = '"lapse"' where key = 'year_end_open_po';
insert into purchase_orders (id, department, account, vendor, amount, status, issued_at) values ('PO-YE3', 'maintenance', :'sup', :'vend', 70, 'Issued', current_date);
insert into ledger (account, fiscal_year, kind, amount, source) values (:'sup', fiscal_year(), 'encumbrance', 70, 'PO-YE3');
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(roll_open_purchase_orders(fiscal_year(), false)), 'Open orders cannot be carried out of a year that has not ended');
select t_ok(((roll_open_purchase_orders(fiscal_year())) ->> 'rule') = 'lapse', 'The preview shows the district''s own rule');

-- ===== Whoever prepared an adjustment does not close the year =====
select t_ok(t_allowed(reopen_fiscal_year(:fy, 'One more audit adjustment')), 'The year is reopened for one more adjustment');
select t_ok(t_allowed(open_adjusting_period(:fy)), 'and its adjusting period opened again');
select set_config('request.jwt.claim.sub', :'RAY', false);
select create_adjusting_entry(:fy, 'An adjustment the chief prepared', jsonb_build_array(pg_temp.l('SUP', 1, 0), pg_temp.l('LEGAL', 0, 1))) ->> 'id' as aje2 \gset
reset role;
update journal_entries set created_by = (select id from people where auth_user_id = :'CFO') where id = :'aje2';
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(post_journal_entry(:'aje2')), 'An adjustment the chief prepared is posted by someone else');
select set_config('request.jwt.claim.sub', :'CFO', false);
select close_fiscal_year(:fy, false) as c0 \gset
select t_ok(not t_allowed(:'c0'::jsonb) and (:'c0'::jsonb ->> 'reason') like '%prepared%', 'The chief cannot close a year they prepared an adjusting entry for');
reset role;
