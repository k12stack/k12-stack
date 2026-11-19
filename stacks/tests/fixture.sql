-- Shared synthetic data for stack tests, entered through the same functions the app uses.
-- People come from core/tests/seed.sql.
set role authenticated;

-- Purchasing (Pia, buyer) sets up vendors, contracts, items and locations
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000015', false);
select save_vendor('V-COASTAL', 'Coastal HVAC Supply', true, true, 'None on file');
select save_vendor('V-LONESTAR', 'Lone Star School Supply', true, true, 'Cooperative contract');
select save_vendor('V-GCPAPER', 'Gulf Coast Paper', true, true, 'Invitation for bids');
select save_vendor('V-OLDCO', 'Old Bayou Furniture', true, false, 'Invitation for bids');
select save_vendor('V-BAYOU', 'Bayou Legal Group', true, true, 'Professional services (Gov''t Code 2254)');
select save_vendor('V-GCELEC', 'Gulf Coast Electric', true, false, 'Utility (exempt purchase)', true);
select save_contract('K-2240', 'V-LONESTAR', 'Classroom and office supplies', 'Cooperative contract', 450000,
                     current_date - 1000, current_date + 70, 'MIN-2022-01-13 item 9', 402000);
select save_contract('K-2275', 'V-GCPAPER', 'Custodial paper and liners', 'Invitation for bids', 600000,
                     current_date - 900, current_date + 160, 'MIN-2024-04-11 item 11', 470000);
select save_contract('K-1990', 'V-OLDCO', 'Classroom furniture', 'Invitation for bids', 200000,
                     current_date - 2000, current_date - 30, 'MIN-2021-03-11 item 6', 150000);
select save_record('location', 'WH-MAIN', 'Central warehouse');
select save_record('location', 'RBE', 'Riverbend Elementary');
select save_record('item', 'P-FILTER', 'HVAC filter 20x25x2');
select save_record('item', 'P-MOTOR', 'Condenser fan motor, 1/2 hp');
select set_inventory('P-FILTER', 'WH-MAIN', 10, 4, 20, 12.50);
select set_inventory('P-MOTOR', 'WH-MAIN', 2, 1, 4, 1280);

-- Accounts Payable specialist adds account codes; the CFO sets budgets
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000014', false);
select save_record('account_code', 'SUP', '199-51-6319-00-999-7-99-000 Maintenance supplies');
select save_record('account_code', 'INST', '199-11-6399-00-101-7-11-000 Riverbend instructional supplies');
select save_record('account_code', 'T1', '211-11-6399-00-101-7-30-000 Title I, Riverbend');
select save_record('account_code', 'LEGAL', '199-41-6211-00-701-7-99-000 Legal services');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000003', false);
select set_budget('SUP', 150000);
select set_budget('INST', 1000);
select set_budget('T1', 20000, true);
select set_budget('LEGAL', 250000);

-- Facilities manager registers an asset
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000006', false);
select save_asset('RTU-3', 'RTU-3 rooftop unit (rooms 101-118)', 'RBE', 38500, current_date - 3000, 20);

reset role;
select t_ok((select count(*) from contract_terms) = 3 and (select count(*) from budget_lines) = 4
            and (select count(*) from inventory) = 2 and (select count(*) from asset_details) = 1, 'Fixture loaded');
