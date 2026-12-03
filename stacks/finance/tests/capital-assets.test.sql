-- BF-26 Capital assets (0138). FASRG and V-10 not supplied: the register only, no depreciation.
-- Run: core/tests/run.sh stacks/finance/tests/capital-assets.test.sql
\set DANA '00000000-0000-0000-0000-000000000005'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set TESS '00000000-0000-0000-0000-000000000013'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;

-- Without the district's threshold, nothing is proposed.
select set_config('request.jwt.claim.sub', :'TOM', false);
select submit_requisition('Floor scrubber', 'maintenance', 'SUP', 'V-COASTAL', 9500) ->> 'id' as r0 \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select approve_requisition(:'r0') ->> 'po' as po0 \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select receive_po(:'po0', 'Arrived') is not null;
select t_ok(not exists (select 1 from capital_assets), 'With no threshold set, a received order proposes nothing');

reset role;
update settings set value = '5000' where key = 'capital_asset_threshold';
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select submit_requisition('Ride-on mower', 'maintenance', 'SUP', 'V-COASTAL', 12000) ->> 'id' as r1 \gset
select submit_requisition('Mop heads', 'maintenance', 'SUP', 'V-COASTAL', 400) ->> 'id' as r2 \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select approve_requisition(:'r1') ->> 'po' as po1 \gset
select approve_requisition(:'r2') ->> 'po' as po2 \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select receive_po(:'po1', 'Arrived') is not null;
select receive_po(:'po2', 'Arrived') is not null;
reset role;
select t_ok((select count(*) from capital_assets where source_po = :'po1') = 1 and not exists (select 1 from capital_assets where source_po = :'po2'),
  'A received order over the threshold proposes one asset; one under it proposes none');
select _publish('procurement.goods.received', jsonb_build_object('po', :'po1', 'note', 'again'), null);
select t_ok((select count(*) from capital_assets where source_po = :'po1') = 1, 'and never two for the same order');
select t_ok((select r.kind from capital_assets c join records r on r.id = c.asset where c.source_po = :'po1') = 'asset'
        and exists (select 1 from asset_details d join capital_assets c on c.asset = d.asset where c.source_po = :'po1'), 'The asset is the shared asset record, not a copy');
select asset as a1 from capital_assets where source_po = :'po1' \gset
set role authenticated;

select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(confirm_capital_asset(:'a1', true, 'T-0001')), 'Only finance confirms an asset');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(confirm_capital_asset(:'a1', true, 'T-0001', 'RBE', :'TOM')), 'Finance tags it, places it and names a custodian');
select t_ok(not t_allowed(count_capital_asset('T-0001', false)), 'An asset not found needs a note');
select t_ok(t_allowed(count_capital_asset('T-0001', true, 'RBE')), 'The annual count finds it');

-- Disposal: with a board action, and not by the person who confirmed it.
select t_ok(not t_allowed(dispose_capital_asset(:'a1', current_date, 'Auction', 'MIN item 8')), 'A specialist cannot dispose of it');
reset role;
update role_assignments set role = 'Manager' where person_id = :'RAY' and department_id = dept_for('accounts_payable');
set role authenticated;
select t_ok((dispose_capital_asset(:'a1', current_date, 'Auction', 'MIN item 8') ->> 'reason') ilike '%own%', 'Whoever confirmed it cannot also dispose of it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(dispose_capital_asset(:'a1', current_date, 'Auction', '  ')), 'A disposal needs the board action');
select t_ok(t_allowed(dispose_capital_asset(:'a1', current_date, 'Auction', 'MIN item 8')), 'With the board action it is disposed');
reset role;
