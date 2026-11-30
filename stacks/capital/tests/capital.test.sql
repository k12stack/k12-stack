-- Capital Projects tests (phase 1: programs, funding, projects, budgets, commitments, actuals).
-- Run: core/tests/run.sh stacks/capital/tests/capital.test.sql
\set CFO  '00000000-0000-0000-0000-000000000003'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set CARA '00000000-0000-0000-0000-000000000018'
\set DAN  '00000000-0000-0000-0000-000000000019'
set role authenticated;

-- Setup: a bond fund account with budget, and a board-approved CMAR contract
select set_config('request.jwt.claim.sub', :'RAY', false);
-- Real capital projects funds in the 600 group with function 81, facilities acquisition and construction.
-- They were "6xx-xx-66xx" placeholders, which BF-01's validator refuses. Fund numbers inside the group are the
-- district's own; these are synthetic.
select save_record('account_code', 'BOND-A', '616-81-6629.00-999 2023 bond, Proposition A',
  '{"fasrg":{"fund":"616","function":"81","object":"6629","sub":"00","org":"999","pic":"99"}}');
select save_record('account_code', 'BOND-B', '617-81-6629.00-999 2023 bond, Proposition B',
  '{"fasrg":{"fund":"617","function":"81","object":"6629","sub":"00","org":"999","pic":"99"}}');
select set_config('request.jwt.claim.sub', :'CFO', false);
select set_budget('BOND-A', 5000000);
select set_config('request.jwt.claim.sub', :'PIA', false);
select save_vendor('V-BUILDCO', 'Gulf Coast Builders (synthetic)', true, true, 'Construction manager at risk');
select save_contract('K-CMAR-1', 'V-BUILDCO', 'CMAR GMP, Riverbend renovation', 'Construction manager at risk', 30000000,
                     current_date - 30, current_date + 700, 'MIN-2026-10-12 item 9');

-- ===== Programs and funding =====
select set_config('request.jwt.claim.sub', :'CARA', false);
select t_ok(not t_allowed(save_capital_program('2023-BOND', '2023 Bond', 'Bond', 'MIN-2023-02-13 item 4')), 'Only a director sets up a program');
select set_config('request.jwt.claim.sub', :'DAN', false);
select t_ok(not t_allowed(save_capital_program('2023-BOND', '2023 Bond', 'Bond', '')), 'A program needs its board action');
select t_ok(t_allowed(save_capital_program('2023-BOND', '2023 Bond (synthetic)', 'Bond', 'Order calling the election, MIN-2023-02-13 item 4', '2023-05-06')), 'The director sets up the bond program');
select save_funding_source('2023-A', '2023-BOND', 'Proposition A: schools and renovations', 'Bond proposition', 100000000, 'New schools, renovations, land', 'BOND-A');
select save_funding_source('2023-B', '2023-BOND', 'Proposition B: technology', 'Bond proposition', 10000000, 'Technology equipment and infrastructure', 'BOND-B');
select t_ok(t_allowed(record_bond_sale('2024A', '2023-A', current_date - 200, 40000000)), 'A bond sale is recorded against its proposition');
select t_ok(not t_allowed(record_bond_sale('2024B', '2023-A', current_date - 100, 70000000)), 'Bonds sold can''t exceed the voter authorization');

-- ===== Projects =====
select set_config('request.jwt.claim.sub', :'CARA', false);
select t_ok(not t_allowed(save_capital_project('2023-BOND', 'Riverbend renovation', 'RBE', 'Handshake deal')), 'Delivery method must be one the law allows (Gov''t Code 2269)');
select (save_capital_project('2023-BOND', 'Riverbend Elementary renovation', 'RBE', 'Construction manager at risk', :'CARA', current_date, current_date + 600)) ->> 'id' as cp \gset
select t_ok(:'cp' like 'CP-%', 'The project manager creates the project');

-- ===== Budgets =====
select t_ok(not t_allowed(set_project_budget(:'cp', '02-100', '2023-A', 30000000, 'GMP')), 'Only a director sets budgets');
select set_config('request.jwt.claim.sub', :'DAN', false);
select set_project_budget(:'cp', '01-100', '2023-A', 2500000, 'A/E fee per contract');
select set_project_budget(:'cp', '02-100', '2023-A', 30000000, 'GMP budget');
select set_project_budget(:'cp', '09-100', '2023-A', 1000000, 'Owner contingency');
select set_project_budget(:'cp', '04-100', '2023-B', 800000, 'Security and network systems');
select t_ok((select count(*) from project_budget where project = :'cp') = 4, 'Budget lines are set by cost code and funding source');
select t_ok((set_project_budget(:'cp', '02-100', '2023-A', 120000000, 'Bigger')) ->> 'reason' like '%over its $100,000,000 authorization%', 'A proposition can''t be budgeted past what voters authorized');
select t_ok(not t_allowed(set_project_budget(:'cp', '02-100', '2023-A', 1, '')), 'Budget changes need a reason');

-- ===== Commitments from contracts =====
select t_ok(t_allowed(commit_contract_to_project('K-CMAR-1', :'cp', '02-100', '2023-A', 28000000, 'GMP 1')), 'The director commits the CMAR contract to the construction line');
select t_ok((commit_contract_to_project('K-CMAR-1', :'cp', '02-100', '2023-A', 3000000)) ->> 'reason' like 'Only $2,000,000.00 of the contract''s board-approved amount%', 'A contract can''t be allocated past its board-approved amount');
select t_ok((commit_contract_to_project('K-CMAR-1', :'cp', '04-100', '2023-B', 1000000)) ->> 'reason' like 'Only $800,000.00 is uncommitted%', 'A line can''t be committed past its budget');
select t_ok((commit_contract_to_project('K-1990', :'cp', '01-100', '2023-A', 1000)) ->> 'reason' = 'That contract has ended.', 'An ended contract can''t be committed');
select t_ok((set_project_budget(:'cp', '02-100', '2023-A', 20000000, 'Cut')) ->> 'reason' like '%below what is already committed%', 'A budget can''t drop below its commitments');

-- ===== Transfers =====
select set_config('request.jwt.claim.sub', :'CARA', false);
select t_ok(not t_allowed(transfer_project_budget(:'cp', '09-100', '02-100', '2023-A', 500000, '')), 'A transfer needs a reason');
select t_ok(t_allowed(transfer_project_budget(:'cp', '09-100', '02-100', '2023-A', 500000, 'Unforeseen asbestos abatement')), 'The PM moves contingency to construction');
select t_ok((select budget = 30500000 and uncommitted = 2500000 from project_cost_summary where project = :'cp' and cost_code = '02-100'), 'The construction line grows by the transfer');
select t_ok((select count(*) = 2 and sum(delta) = 0 and bool_and(pair is not null) from budget_changes where kind = 'Transfer'), 'A transfer is two paired entries that net to zero');
select t_ok((transfer_project_budget(:'cp', '09-100', '02-100', '2023-A', 900000, 'More')) ->> 'reason' like 'Only $500,000.00 is uncommitted%', 'A transfer can''t take more than is uncommitted');

-- ===== Purchases for a project line flow from Procurement =====
select t_ok((submit_capital_requisition(:'cp', '01-200', '2023-A', 'Soil borings', 'BOND-A', 'V-LONESTAR', 15000)) ->> 'reason' like 'Only $0.00 is uncommitted%', 'A purchase needs room on its project line');
select submit_capital_requisition(:'cp', '01-100', '2023-A', 'Survey and testing', 'BOND-A', 'V-LONESTAR', 20000) as rq \gset
select t_ok((:'rq'::jsonb ->> 'status') = 'Pending approval', 'A project purchase runs the normal requisition checks');
select set_config('request.jwt.claim.sub', :'DAN', false);
select (approve_requisition(:'rq'::jsonb ->> 'id')) ->> 'po' as po \gset
select t_ok((select amount = 20000 and cost_code = '01-100' from project_commitments where po = :'po'), 'Approving the PO commits it to the project line');
select t_ok((select string_agg(name, ' > ' order by depth desc) from event_trace((select trace from project_commitments where po = :'po'))) = 'procurement.requisition.submitted > procurement.po.released', 'The commitment traces to the requisition');

-- ===== Payment becomes an actual =====
select set_config('request.jwt.claim.sub', :'CARA', false);
select receive_po(:'po', 'Report received');
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'LS-9001', current_date, 20000, 0, :'po')) ->> 'id' as inv \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select approve_invoice(:'inv');
select set_config('request.jwt.claim.sub', :'RAY', false);
select (create_payment_run()) ->> 'id' as run \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select release_payment_run(:'run');
select t_ok((select spent from project_cost_summary where project = :'cp' and cost_code = '01-100') = 20000, 'The paid invoice shows as spent on the project line');

-- ===== Program view =====
select t_ok((select authorized = 100000000 and sold = 40000000 and budgeted = 33500000 and committed = 28020000 and spent = 20000
             from program_summary where funding_source = '2023-A'), 'The program view rolls up authorized, sold, budgeted, committed and spent');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok((select count(*) from capital_projects) = 0 and (select count(*) from program_summary) = 0, 'Trustees don''t read project records (their view comes in phase 4)');
