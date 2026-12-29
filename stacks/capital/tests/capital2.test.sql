-- Capital Projects phase 2: construction contracts, retainage, schedules of values, change orders, pay applications
-- through Accounts Payable, retainage release and final acceptance, RFIs, submittals, board report, public dashboard.
-- Run: core/tests/run.sh stacks/capital/tests/capital2.test.sql
\set AVA  '00000000-0000-0000-0000-000000000001'
\set SAM  '00000000-0000-0000-0000-000000000002'
\set CFO  '00000000-0000-0000-0000-000000000003'
\set OWEN '00000000-0000-0000-0000-000000000004'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set CARA '00000000-0000-0000-0000-000000000018'
\set DAN  '00000000-0000-0000-0000-000000000019'
set role authenticated;

-- ===== Setup: accounts, vendors, contracts, a program, a project with a budget =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select save_record('account_code', 'BOND-A', '616-81-6629.00-999 bond, Proposition A',
  '{"fasrg":{"fund":"616","function":"81","object":"6629","sub":"00","org":"999","pic":"99"}}');
select set_config('request.jwt.claim.sub', :'CFO', false);
select set_budget('BOND-A', 50000000);
select set_config('request.jwt.claim.sub', :'PIA', false);
select save_vendor('V-BUILDCO', 'Gulf Coast Builders (synthetic)', true, true, 'Construction manager at risk');
select save_vendor('V-SITE', 'Brazos Sitework (synthetic)', true, true, 'Competitive sealed proposals');
select save_contract('K-CMAR-1', 'V-BUILDCO', 'CMAR GMP', 'Construction manager at risk', 30000000, current_date - 30, current_date + 700, 'MIN-2026-10-12 item 9');
select save_contract('K-SITE-2', 'V-SITE', 'Site utilities', 'Competitive sealed proposals', 1200000, current_date - 30, current_date + 400, 'MIN-2026-10-12 item 10');
select set_config('request.jwt.claim.sub', :'DAN', false);
select save_capital_program('2023-BOND', '2023 Bond (synthetic)', 'Bond', 'Order calling the election, MIN-2023-02-13 item 4', '2023-05-06');
select save_funding_source('2023-A', '2023-BOND', 'Proposition A', 'Bond proposition', 100000000, 'Schools and renovations', 'BOND-A');
select (save_capital_project('2023-BOND', 'Riverbend Elementary renovation', 'RBE', 'Construction manager at risk', :'CARA', current_date, current_date + 600)) ->> 'id' as cp \gset
select set_project_budget(:'cp', '02-100', '2023-A', 30000000, 'GMP budget');
select set_project_budget(:'cp', '02-200', '2023-A', 1000000, 'Site utilities');
select set_project_budget(:'cp', '09-100', '2023-A', 1000000, 'Owner contingency');

-- ===== Contracts and retainage (Gov't Code 2252.032) =====
select t_ok((register_construction_contract(:'cp', 'K-CMAR-1', 'Construction', 28000000, 10, '02-100', '2023-A')) ->> 'reason' like '%may not exceed 5%%',
            'Retainage over 5 percent is refused on a contract of $5 million or more');
select (register_construction_contract(:'cp', 'K-CMAR-1', 'Construction', 28000000, 5, '02-100', '2023-A')) ->> 'id' as cc \gset
select t_ok((select committed from project_cost_summary where project = :'cp' and cost_code = '02-100') = 28000000, 'Registering the contract commits it to its project line');
select t_ok((register_construction_contract(:'cp', 'K-SITE-2', 'Construction', 900000, 12, '02-200', '2023-A')) ->> 'allowed' = 'false', 'Retainage can''t exceed 10 percent');
select (register_construction_contract(:'cp', 'K-SITE-2', 'Construction', 900000, 10, '02-200', '2023-A')) ->> 'id' as cc2 \gset

-- ===== Schedule of values =====
select set_config('request.jwt.claim.sub', :'CARA', false);
select t_ok((save_schedule_of_values(:'cc', '[{"description":"General conditions","value":3000000},{"description":"Structure","value":20000000}]')) ->> 'reason' like 'The lines add up to $23,000,000.00%', 'Schedule of values must equal the contract');
select t_ok(t_allowed(save_schedule_of_values(:'cc', '[{"description":"General conditions","value":3000000},{"description":"Structure","value":20000000},{"description":"MEP","value":5000000}]')), 'The PM saves the schedule of values');
select save_schedule_of_values(:'cc2', '[{"description":"Utilities","value":900000}]');

-- ===== Change orders: the 25 percent rule (Tex. Educ. Code 44.0411(d)) =====
select t_ok((submit_change_order(:'cc', 'Add a wing', 'Owner request', 7500000)) ->> 'reason' like 'Change orders on a contract of $1 million or more may not raise it more than 25%',
            'A change order past 25 percent of a $1 million+ contract is refused');
select (submit_change_order(:'cc', 'Unsuitable soils', 'Unforeseen condition', 300000, 10)) ->> 'id' as co1 \gset
select t_ok((select status from change_orders where id = :'co1') = 'Pending approval', 'A change order within the project budget waits for administrative approval');
select t_ok(not t_allowed(approve_change_order(:'co1')), 'The person who entered a change order can''t approve it');
select set_config('request.jwt.claim.sub', :'DAN', false);
select t_ok(t_allowed(approve_change_order(:'co1')), 'The director (Superintendent''s designee) approves it');
select t_ok((select committed from project_cost_summary where project = :'cp' and cost_code = '02-100') = 28300000
        and exists (select 1 from sov_lines where cc = :'cc' and change_order = :'co1' and scheduled_value = 300000), 'An approved change order is committed and added to the schedule of values');

-- Uses contingency: the line has $1.7M free; the project has more
select set_config('request.jwt.claim.sub', :'CARA', false);
select (submit_change_order(:'cc', 'Roof structure upgrade', 'Design error or omission', 2500000)) ->> 'id' as co2 \gset
select set_config('request.jwt.claim.sub', :'DAN', false);
select approve_change_order(:'co2');
select t_ok((select amount from project_budget where project = :'cp' and cost_code = '09-100') = 200000
        and exists (select 1 from budget_changes where reason = 'To cover ' || :'co2' and delta = -800000), 'Approval moves money from contingency to cover the line, as a recorded budget adjustment');

-- Raises the project budget: Board first (CV(LOCAL))
select set_config('request.jwt.claim.sub', :'CARA', false);
select submit_change_order(:'cc', 'Add classrooms', 'Owner request', 3000000) as r \gset
select t_ok((:'r'::jsonb ->> 'status') = 'Needs board approval', 'A change order that would raise the project budget is flagged for the Board');
select set_config('request.jwt.claim.sub', :'DAN', false);
select t_ok((approve_change_order(:'r'::jsonb ->> 'id')) ->> 'reason' like 'This raises the project budget%Record the Board''s action%', 'It can''t be approved without the Board''s action');
select t_ok(t_allowed(approve_change_order(:'r'::jsonb ->> 'id', 'MIN-2026-12-14 item 7')), 'With the Board''s action recorded it is approved');
select t_ok(exists (select 1 from budget_changes where kind = 'Amendment' and reason like '%MIN-2026-12-14 item 7%'), 'The project budget increase is recorded as a Board amendment');

select set_config('request.jwt.claim.sub', :'CARA', false);
select (submit_change_order(:'cc', 'Delete canopy', 'Value engineering', -100000)) ->> 'id' as co4 \gset
select set_config('request.jwt.claim.sub', :'DAN', false);
select approve_change_order(:'co4');
select t_ok((select revised_amount from construction_contract_status where id = :'cc') = 28000000 + 300000 + 2500000 + 3000000 - 100000, 'Deducts lower the contract');
select t_ok((select change_pct from construction_contract_status where id = :'cc') = 20.4, 'The screens show how much of the 25 percent is used, counted as the limit counts it: a deduct gives room back (0783)');

-- Days and no money (0783): it is approved, and nothing about the money moves
select set_config('request.jwt.claim.sub', :'CARA', false);
select t_ok(not t_allowed(submit_change_order(:'cc', 'Nothing at all', 'Owner request', 0, 0)), 'A change order changes the price, the days, or both');
select (submit_change_order(:'cc', 'Rain days', 'Unforeseen condition', 0, 12)) as d1 \gset
select t_ok(t_allowed(:'d1'::jsonb) and :'d1'::jsonb ->> 'status' = 'Pending approval', 'Twelve rain days and no money go in');
create temp table before_ as select (select committed from project_cost_summary where project = :'cp' and cost_code = '02-100') c, (select count(*) from sov_lines where cc = :'cc') l, (select revised_amount from construction_contract_status where id = :'cc') r;
select set_config('request.jwt.claim.sub', :'DAN', false);
select t_ok(t_allowed(approve_change_order(:'d1'::jsonb ->> 'id')), 'The director approves them');
select t_ok((select status = 'Approved' and days = 12 from change_orders where id = :'d1'::jsonb ->> 'id'), 'and they stand on the contract');
select t_ok((select c = (select committed from project_cost_summary where project = :'cp' and cost_code = '02-100') and l = (select count(*) from sov_lines where cc = :'cc') and r = (select revised_amount from construction_contract_status where id = :'cc') from before_),
  'No commitment, no line to bill against, and the same price');

-- A contract under $1 million that change orders push past $1 million: later change orders limited to 25% of the original
select set_config('request.jwt.claim.sub', :'CARA', false);
select (submit_change_order(:'cc2', 'Extra storm line', 'Unforeseen condition', 150000)) ->> 'id' as s1 \gset
select set_config('request.jwt.claim.sub', :'DAN', false);
select t_ok((select not cap_applies from construction_contract_status where id = :'cc2'), 'Under $1 million, no limit applies yet');
select t_ok(t_allowed(approve_change_order(:'s1', 'MIN-2026-12-14 item 8')), 'A change order that grows the project needs the Board''s action');
select t_ok((select cap_applies and change_pct = 0 from construction_contract_status where id = :'cc2'), 'The one that crosses $1 million starts the limit and does not use it (0783)');
select set_config('request.jwt.claim.sub', :'CARA', false);
select (submit_change_order(:'cc2', 'Fire line', 'Code or regulatory', 200000)) ->> 'id' as s2 \gset
select set_config('request.jwt.claim.sub', :'DAN', false);
select t_ok(t_allowed(approve_change_order(:'s2', 'MIN-2026-12-14 item 9')), 'After crossing $1 million, change orders up to 25 percent of the original are allowed');
select t_ok((select change_pct = 22.2 from construction_contract_status where id = :'cc2'), 'and the tag counts only what came after: 200,000 of 900,000');
select set_config('request.jwt.claim.sub', :'CARA', false);
select t_ok((submit_change_order(:'cc2', 'More', 'Owner request', 30000)) ->> 'reason' like 'This contract has reached $1 million%', 'Past that, they are refused');

-- ===== Pay applications =====
select (select id from sov_lines where cc = :'cc' and line_no = 1) as l1, (select id from sov_lines where cc = :'cc' and line_no = 2) as l2 \gset
select t_ok((submit_pay_app(:'cc', current_date, format('[{"sov_line":%s,"this_period":3500000}]', :l1)::jsonb)) ->> 'reason' like 'Line 1 (General conditions) would bill%', 'A line can''t bill past its scheduled value');
select submit_pay_app(:'cc', current_date - 5, format('[{"sov_line":%s,"this_period":500000},{"sov_line":%s,"this_period":1500000,"stored":100000}]', :l1, :l2)::jsonb) as pa \gset
select t_ok((:'pa'::jsonb ->> 'retainage_to_date')::numeric = 100000 and (:'pa'::jsonb ->> 'amount_due')::numeric = 1900000, 'Retainage is held at the contract rate on work and stored materials; an approved deduct is credited');
select t_ok(not t_allowed(certify_pay_app(:'pa'::jsonb ->> 'id')), 'The person who entered a pay application can''t certify it');
select set_config('request.jwt.claim.sub', :'DAN', false);
select t_ok(t_allowed(certify_pay_app(:'pa'::jsonb ->> 'id')), 'Another Construction manager certifies it');
select t_ok(not t_allowed(approve_pay_app(:'pa'::jsonb ->> 'id')), 'The certifier can''t also approve it');
select set_config('request.jwt.claim.sub', :'OWEN', false);
select approve_pay_app(:'pa'::jsonb ->> 'id') as ap \gset
select t_ok((select status = 'Ready for approval' and amount = 1900000 and category = 'Construction pay application' from invoices where id = :'ap'::jsonb ->> 'invoice'),
            'Approval sends it to Accounts Payable as an invoice');
select t_ok((select due_on from pay_apps where id = :'pa'::jsonb ->> 'id') = current_date + 30, 'The prompt-payment due date is set (Gov''t Code 2251.021)');

-- AP pays it like any invoice; spending posts by cost code
select set_config('request.jwt.claim.sub', :'TESS', false);
select approve_invoice(:'ap'::jsonb ->> 'invoice');
select set_config('request.jwt.claim.sub', :'SAM', false);
select approve_invoice(:'ap'::jsonb ->> 'invoice');
select set_config('request.jwt.claim.sub', :'RAY', false);
select (create_payment_run()) ->> 'id' as run \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(release_payment_run(:'run')), 'The payment run is released');
select t_ok((select spent from project_cost_summary where project = :'cp' and cost_code = '02-100') = 1900000
        and (select status from pay_apps where id = :'pa'::jsonb ->> 'id') = 'Paid', 'Paying it posts the spending to the project and marks the pay application paid');

select set_config('request.jwt.claim.sub', :'CARA', false);
select submit_pay_app(:'cc', current_date, format('[{"sov_line":%s,"this_period":1000000}]', :l2)::jsonb) as pa2 \gset
select t_ok((:'pa2'::jsonb ->> 'amount_due')::numeric = 855000, 'The next pay application bills only the new work, less retainage');
select t_ok((submit_pay_app(:'cc', current_date, format('[{"sov_line":%s,"this_period":1}]', :l2)::jsonb)) ->> 'reason' = 'Finish the open pay application first.', 'One open pay application at a time');
select set_config('request.jwt.claim.sub', :'DAN', false);
select t_ok(t_allowed(return_pay_app(:'pa2'::jsonb ->> 'id', 'Stored materials need an invoice')), 'A pay application can be returned to fix');

-- ===== Retainage release and final acceptance =====
select t_ok((release_retainage(:'cc', 50000)) ->> 'reason' like 'Release retainage at substantial completion%', 'Retainage isn''t released while work is under way');
select t_ok(t_allowed(mark_substantial_completion(:'cc', current_date)), 'The director records substantial completion');
select t_ok((release_retainage(:'cc', 200000)) ->> 'reason' = 'Retainage held is $100,000.00.', 'You can release only what is held');
select t_ok(t_allowed(release_retainage(:'cc', 50000, 'Partial release at substantial completion')), 'Part of the retainage is released');
select t_ok(retainage_held(:'cc') = 50000, 'Retainage held drops by the release');
select t_ok((accept_final(:'cc')) ->> 'retainage_held' = '50000.00', 'Final acceptance reports retainage still held');
select t_ok((submit_change_order(:'cc', 'Late add', 'Owner request', 1000)) ->> 'reason' like 'The work has been accepted%', 'An accepted contract takes no more change orders');

-- ===== RFIs and submittals =====
select set_config('request.jwt.claim.sub', :'CARA', false);
select (save_rfi(:'cp', 'Footing depth at grid C4', 'Soil report shows clay at 6 ft; confirm footing depth.', current_date + 5, 'Engineer', :'cc', true, false)) ->> 'id' as rfi \gset
select t_ok(t_allowed(answer_rfi(:'rfi', 'Extend to 8 ft per S-201 rev 2.')), 'An RFI is logged and answered');
select t_ok((select status = 'Answered' and ball_in_court = 'Contractor' from rfis where id = :'rfi'), 'Answering puts the ball back with the contractor');
select (save_submittal(:'cp', '08 71 00', 'Door hardware', null, :'cc')) ->> 'id' as sub \gset
select review_submittal(:'sub', 'Revise and resubmit', 'Wrong finish');
select t_ok(t_allowed(review_submittal(:'sub', 'Submitted')), 'The contractor resubmits');
select t_ok((select revision from submittals where id = :'sub') = 1, 'A resubmittal is the next revision');

-- ===== Files on a question, a submittal and a pay application (0783) =====
select file_document('Footing sketch', 'project_file', repeat('a', 64), 'a0000000-0000-0000-0000-000000000001/' || repeat('a', 64) || '.pdf') ->> 'id' as doc \gset
select t_ok(t_allowed(add_project_file('question', :'rfi', :'doc', 'Sketch from the site')), 'Staff add a file to a question');
select t_ok(t_allowed(add_project_file('submittal', :'sub', :'doc')), 'and to a submittal');
select id as pa1 from pay_apps where cc = :'cc' limit 1 \gset
select t_ok(t_allowed(add_project_file('pay_app', :'pa1', :'doc')), 'and to a pay application');
select t_ok((project_paper_files() ->> 'may_add')::boolean and project_paper_files() -> 'files' -> ('question:' || :'rfi') -> 0 ->> 'title' = 'Sketch from the site'
        and project_paper_files() -> 'files' ? ('submittal:' || :'sub') and project_paper_files() -> 'files' ? ('pay_app:' || :'pa1'), 'The website reads all three');
select t_ok((select jsonb_array_length(r -> 'files') = 1 from jsonb_array_elements(capital_app_rfis() -> 'rfis') r where r ->> 'id' = :'rfi')
        and (select r -> 'files' -> 0 ->> 'path' like '%.pdf' from jsonb_array_elements(capital_app_rfis() -> 'submittals') r where r ->> 'id' = :'sub')
        and (select jsonb_array_length(r -> 'files') = 1 from jsonb_array_elements(capital_app_pay_apps() -> 'pay_apps') r where r ->> 'id' = :'pa1'), 'and so does the phone');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not t_allowed(save_rfi(:'cp', 'x', 'y')), 'Only Construction staff log RFIs');
select t_ok(not t_allowed(add_project_file('question', :'rfi', :'doc')), 'or add files to them');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(not t_allowed(project_paper_files()), 'A trustee does not read them');

-- ===== Board report (CV(LOCAL): monthly) =====
select set_config('request.jwt.claim.sub', :'DAN', false);
select t_ok((select count(*) from board_report_items where item = 'Change order') = 7 and exists (select 1 from board_report_items where item = 'Budget increase (Board)'),
            'The board report lists approved change orders and budget adjustments');

-- ===== Public bond dashboard =====
select t_ok((public_bond_dashboard()) ->> 'enabled' = 'false', 'The public dashboard is off until the district turns it on');
select set_config('request.jwt.claim.sub', :'AVA', false);
select set_setting('public_bond_dashboard', 'true');
set role anon;
select set_config('request.jwt.claim.sub', '', false);
select t_ok((public_bond_dashboard()) -> 'projects' -> 0 ->> 'id' = :'cp', 'Anyone can open the public dashboard once it is on');
select t_ok(not ((public_bond_dashboard())::text ~* 'Cara|Dan|Ruiz|@'), 'The public dashboard has no staff names or emails');
reset role;
set role authenticated;
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok((select count(*) from change_orders) = 0 and (select count(*) from pay_apps) = 0, 'Trustees don''t read construction records directly');
