-- BF-14 Cooperative contracts, blanket orders and change orders (0132). Law: Tex. Educ. Code § 44.031(a)(4), § 44.0411.
-- Run: core/tests/run.sh stacks/procurement/tests/blankets-change-orders.test.sql
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set CFO  '00000000-0000-0000-0000-000000000003'
set role authenticated;

-- ===== Cooperative contracts =====
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not t_allowed(save_cooperative_contract('K-BB1', 'V-COASTAL', 'HVAC parts', '  ', 'BB 123-45', 80000, current_date, current_date + 365, 'MIN item 3')),
  'A cooperative contract needs the cooperative');
select t_ok(t_allowed(save_cooperative_contract('K-BB1', 'V-COASTAL', 'HVAC parts', 'BuyBoard', 'BB 123-45', 80000, current_date, current_date + 365, 'MIN item 3')),
  'With no district checklist, it is recorded with its cooperative, number, term and board action');
select t_ok((select method from contract_terms where contract = t_rec('contract', 'K-BB1')) = 'Cooperative contract'
        and (select coop_contract_no from cooperative_contracts where contract = t_rec('contract', 'K-BB1')) = 'BB 123-45', 'and it is a contract like any other');
reset role;
update settings set value = '["Cooperative award letter on file", "Vendor price sheet on file"]' where key = 'cooperative_documentation';
set role authenticated;
select t_ok((save_cooperative_contract('K-BB2', 'V-LONESTAR', 'Paper', 'BuyBoard', 'BB 777', 5000, current_date, current_date + 365, 'MIN item 4',
  '["Cooperative award letter on file"]') ->> 'reason') like '%Vendor price sheet on file%', 'With the district''s checklist set, a missing item is named');
select t_ok(t_allowed(save_cooperative_contract('K-BB2', 'V-LONESTAR', 'Paper', 'BuyBoard', 'BB 777', 5000, current_date, current_date + 365, 'MIN item 4',
  '["Cooperative award letter on file", "Vendor price sheet on file"]')), 'and with every item confirmed it is saved');

-- An order to work with: a maintenance purchase under the new cooperative contract.
select set_config('request.jwt.claim.sub', :'TOM', false);
select submit_requisition('HVAC parts for the year', 'maintenance', 'SUP', 'V-COASTAL', 12000) ->> 'id' as req \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select approve_requisition(:'req') ->> 'po' as po \gset
select t_ok(:'po' like 'PO-%', 'An order is issued under the cooperative contract');

-- ===== Blanket orders =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(release_against_blanket(:'po', 100, 'Belts')), 'A plain order takes no releases');
select t_ok(not t_allowed(make_blanket_po(:'po', current_date + 180)), 'Only purchasing makes a blanket');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(t_allowed(make_blanket_po(:'po', current_date + 180)), 'Purchasing makes it a blanket');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(release_against_blanket(:'po', 7000, 'Compressor parts')), 'Maintenance releases against it');
select t_ok((release_against_blanket(:'po', 5001, 'Filters') ->> 'reason') like 'Only $5,000.00 is left%', 'Releases cannot exceed the blanket');
select t_ok(t_allowed(release_against_blanket(:'po', 5000, 'Filters')), 'up to exactly what is left');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(release_against_blanket(:'po', 1, 'x')), 'Someone outside the department and purchasing cannot release');

-- ===== Change orders =====
reset role;
select coalesce(sum(case kind when 'encumbrance' then amount when 'liquidation' then -amount end), 0) as enc0 from ledger where source = :'po' \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not t_allowed(change_po_amount(:'po', 15000, 'More parts')), 'A specialist cannot approve a change order');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(change_po_amount(:'po', 15000, '  ')), 'A change order needs a reason');
select t_ok(not t_allowed(change_po_amount(:'po', 15000, 'More parts', current_date + 1)), 'and is not dated in the future');
select t_ok(t_allowed(change_po_amount(:'po', 15000, 'Two more compressors')), 'The purchasing manager raises the order');
reset role;
select t_ok((select coalesce(sum(case kind when 'encumbrance' then amount when 'liquidation' then -amount end), 0) from ledger where source = :'po') = :enc0 + 3000,
  'The encumbrance moves by exactly the difference');
set role authenticated;
select t_ok((select amount from purchase_orders where id = :'po') = 15000, 'and the order is 15,000');
select t_ok((change_po_amount(:'po', 11000, 'Fewer parts') ->> 'reason') like '$12,000.00 has already been released%', 'It cannot go below what was released');
select t_ok(t_allowed(change_po_amount(:'po', 13000, 'One compressor dropped')), 'A decrease is a change order too');
reset role;
select t_ok((select coalesce(sum(case kind when 'encumbrance' then amount when 'liquidation' then -amount end), 0) from ledger where source = :'po') = :enc0 + 1000,
  'and releases exactly the difference');
select t_ok(blanket_left(:'po') = 1000, 'The blanket has the change in it');
set role authenticated;
reset role;
update budget_lines set amount = amount - budget_available(account, fiscal_year) + 500 where account = t_rec('account_code', 'SUP') and fiscal_year = fiscal_year();
set role authenticated;
select t_ok((change_po_amount(:'po', 14000, 'Needs more than is left') ->> 'reason') like '%Tex. Educ. Code § 44.0411(b)%', 'An increase needs money that is available (§ 44.0411(b))');

-- ===== A closed month is respected =====
reset role;
insert into fiscal_periods (fiscal_year, month_start, status, closed_by, note)
  values (fiscal_year((date_trunc('month', current_date) - interval '1 month')::date), (date_trunc('month', current_date) - interval '1 month')::date, 'Closed', :'CFO', 'Test');
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok((change_po_amount(:'po', 13500, 'Backdated', (date_trunc('month', current_date) - interval '1 month')::date + 3) ->> 'reason') like 'The change is dated in a closed month.%',
  'A change order dated in a closed month is refused');
select t_ok((select amount from purchase_orders where id = :'po') = 13000, 'and nothing changed');
reset role;
