-- Year end for an order made of lines (0379): two accounts, part received, part of that billed in the old year. The accrual
-- and the carry-over post each account's own amount, and running them again posts nothing.
-- Run: core/tests/run.sh stacks/finance/tests/year-end-order-lines.test.sql
\set RAY  '00000000-0000-0000-0000-000000000014'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set CFO  '00000000-0000-0000-0000-000000000003'
select set_config('request.jwt.claim.sub', :'RAY', false);
select fiscal_year() - 1 as fy \gset
select (fiscal_year_start(:fy + 1) - 1) as y1 \gset
select id as sup from records where kind = 'account_code' and key = 'SUP' \gset
select id as legal from records where kind = 'account_code' and key = 'LEGAL' \gset
select id as vend from records where kind = 'vendor' and key = 'V-COASTAL' \gset
-- 10 at $100 from SUP and 10 at $20 split $50 and $150. All of line 1 and half of line 2 came before the year ended; $400 of line 1 was billed.
insert into purchase_orders (id, department, account, vendor, amount, status, issued_at, lined) values ('PO-YL1', 'maintenance', :'sup', :'vend', 1200, 'Issued', :'y1'::date - 40, true);
insert into requisition_lines (po, line_no, description, qty, unit, unit_cost, amount, received_qty) values ('PO-YL1', 1, 'Motor', 10, 'each', 100, 1000, 10), ('PO-YL1', 2, 'Cleaner', 10, 'case', 20, 200, 5);
insert into requisition_line_accounts (line, account, amount) select id, :'sup'::uuid, 1000 from requisition_lines where po = 'PO-YL1' and line_no = 1
  union all select id, :'sup'::uuid, 50 from requisition_lines where po = 'PO-YL1' and line_no = 2 union all select id, :'legal'::uuid, 150 from requisition_lines where po = 'PO-YL1' and line_no = 2;
insert into po_deliveries (po, lines, complete, received_by, received_at) values
  ('PO-YL1', '[{"line_no": 1, "qty": 10}, {"line_no": 2, "qty": 5}]', false, :'TOM', (:'y1'::date - 10)::timestamptz + interval '12 hours');
insert into ledger (account, fiscal_year, kind, amount, source) values (:'sup', :fy, 'encumbrance', 1050, 'PO-YL1'), (:'legal', :fy, 'encumbrance', 150, 'PO-YL1');
insert into invoices (id, vendor, invoice_no, invoice_date, amount, po, account, status, pay_amount) values ('AP-YL1', :'vend', 'YL-1', :'y1'::date - 5, 400, 'PO-YL1', :'sup', 'Ready to pay', 400);
insert into invoice_accounts (invoice, account, amount) values ('AP-YL1', :'sup', 400);
select t_ok(_post_parts_from_rules('finance.invoice.approved', null, 'AP-YL1', 'Year end bill', _invoice_parts_json('AP-YL1'), :'y1'::date - 5) is not null, 'The bill is in the old year''s books');

select t_ok((select jsonb_agg(jsonb_build_array(account_key, amount) order by account_key) from _received_not_invoiced(:fy) where po = 'PO-YL1') = '[["LEGAL", 75.00], ["SUP", 625.00]]',
  'What came in and was not billed is $625 in one account and $75 in the other');
select t_ok((select jsonb_agg(jsonb_build_array(account_key, open_amount) order by account_key) from _open_orders_at_year_end(:fy) where po = 'PO-YL1') = '[["LEGAL", 150.00], ["SUP", 1050.00]]',
  'and what is set aside is listed in both');
set role authenticated;
select t_ok((year_end_checklist(:fy) ->> 'received_not_invoiced')::int = 1 and (year_end_checklist(:fy) ->> 'open_orders_to_carry')::int = 1 and (year_end_checklist(:fy) ->> 'received_not_invoiced_total')::numeric = 700,
  'The checklist counts one order, not two');
do $$ declare m date; r jsonb; begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000003', false);
  for m in select generate_series(fiscal_year_start(fiscal_year() - 1), fiscal_year_start(fiscal_year() - 1) + interval '11 months', interval '1 month')::date loop
    r := close_period(m, 'test'); if not (r ->> 'allowed')::boolean then raise exception 'close % refused: %', m, r ->> 'reason'; end if;
  end loop; end $$;
select t_ok(t_allowed(open_adjusting_period(:fy)), 'The adjusting period opens');
select accrue_received_not_invoiced(:fy, false) as a1 \gset
select t_ok((:'a1'::jsonb ->> 'accrued')::int = 1 and (:'a1'::jsonb ->> 'total')::numeric = 700, 'One order is accrued, for $700');
reset role;
select t_ok((select sum(l.debit) from journal_entries e join journal_lines l on l.entry = e.id where e.source = 'year_end_accrual:' || :fy || ':PO-YL1' and e.status = 'Posted' and l.account = :'sup') = 625
  and (select sum(l.debit) from journal_entries e join journal_lines l on l.entry = e.id where e.source = 'year_end_accrual:' || :fy || ':PO-YL1' and l.account = :'legal') = 75, 'each account charged its own part');
select t_ok((select sum(l.credit) from journal_entries e join journal_lines l on l.entry = e.id where e.source = 'year_end_accrual_reversal:' || :fy || ':PO-YL1' and l.account in (:'sup', :'legal')) = 700, 'and taken back out in the new year');
set role authenticated;
select t_ok((accrue_received_not_invoiced(:fy, false) ->> 'accrued')::int = 0, 'Running it again accrues nothing');
select roll_open_purchase_orders(:fy, false) as r1 \gset
select t_ok((:'r1'::jsonb ->> 'carried')::int = 1 and (:'r1'::jsonb ->> 'total')::numeric = 1200, 'One order is carried, all $1,200 of it');
reset role;
select t_ok((select sum(case kind when 'encumbrance' then amount else -amount end) from ledger where source = 'PO-YL1' and fiscal_year = :fy) = 0
  and (select jsonb_agg(amount order by amount) from ledger where source = 'PO-YL1' and fiscal_year = :fy + 1 and kind = 'encumbrance') = '[150.00, 1050.00]', 'The old year is clear, and the new year has each account''s part');
select t_ok((select count(*) from trial_balance_check() where difference <> 0) = 0, 'Every fund balances');
