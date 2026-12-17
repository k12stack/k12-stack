-- Demo seed tests: it loads twice cleanly, its workflows ran through the real rules, and each stack's demo roles can do
-- their job and only their job.
\i supabase/seed/demo.sql
\i supabase/seed/demo.sql
select t_ok((select count(*) from demo_personas) = 39 and (select count(*) from people where demo) = 20, 'The demo seed loads, and loads again without duplicates (' || (select count(*) from demo_personas) || ' logins, ' || (select count(*) from people where demo) || ' demo people)');
-- The superintendent's reading login (0224) is listed under every stack, including the ones whose own roles come from
-- the later seed files; superintendent_reads_demo checks the whole demo for one opening role per stack.
select t_ok((select count(distinct stack) from demo_personas where key not like 'supt\_%') = 6 and (select count(*) from demo_personas where is_default) = 6
  and not exists (select 1 from demo_personas where key like 'supt\_%' and is_default), 'Every stack has demo roles and exactly one it opens as');
select t_ok(not exists (select 1 from demo_personas where label ~* 'CFO|COO|Chief Financial|Chief Operations'), 'Demo logins are named for stacks, not job titles');
select t_ok((select count(*) from auth.users where id = 'd0000000-0000-0000-0000-0000000000ff') = 0, 'The seeding session is removed');

-- The workflows ran through the server functions
select t_ok((select count(*) from requisitions where title like '%(demo)') = 10, 'Requisitions were submitted, and one waits to be coded (UX-01)');
select t_ok(exists (select 1 from requisitions where status = 'Stopped: over contract limit'), 'One requisition was stopped by the contract check');
select t_ok((select count(*) from purchase_orders) >= 4 and (select count(*) from purchase_orders where status in ('Received','Closed')) = 3, 'POs were issued, received, and closed when paid');
select t_ok((select count(*) from invoices where status = 'Match exception') = 1 and (select count(*) from invoices where status = 'Possible duplicate') = 1
  and (select count(*) from invoices where status = 'Paid' and category is distinct from 'Construction pay application') = 2, 'Invoices hit the three-way match, the duplicate check and a released payment run');
select t_ok((select count(*) from ledger where kind = 'expense') >= 2, 'Paying posted expenses to the ledger');
select t_ok((select count(*) from work_orders where kind = 'Event setup') >= 1, 'Approving rentals sent setup work to Maintenance');
select t_ok(exists (select 1 from work_orders where kind = 'Inspection follow-up'), 'A failed inspection opened follow-up work');
select t_ok((select count(*) from work_order_sla where sla = 'Breached') >= 1, 'Some work is past its deadline');
select t_ok((select count(*) from reservations where status = 'Approved') >= 5 and (select count(*) from rental_payments) >= 1, 'Bookings were approved and paid');
select t_ok((select committed from program_summary where funding_source = 'DEMO-A') > 28000000, 'Projects have commitments');

insert into auth.users (id, is_anonymous) values ('00000000-0000-0000-0000-0000000000f1', true);
set role authenticated;
select set_config('request.jwt.claim.sub', '', false);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","is_anonymous":true}', false);

select start_demo('core');
select t_ok(whoami() -> 'person' ->> 'name' = 'Demo System Architect' and whoami() ->> 'district' = 'Demo ISD (synthetic)' and whoami() ->> 'stack' = 'core', 'Core: the demo System Architect');
select t_ok(t_allowed(save_org_unit('grounds', 'Grounds', 'department', 'coo')), 'Core adds a department');
select t_ok(t_allowed(assign_department_to_chief('grounds', 'cfo')), 'Core assigns a department to a chief');
select t_ok(not t_allowed(authorize('procurement.po.approve', 'purchasing', 10)), 'Core approves nothing');

select start_demo('bo_finance_chief');
select t_ok(whoami() ->> 'stack' = 'business_office' and whoami() ->> 'role_label' = 'Finance chief', 'Business Office: the finance chief role');
select t_ok(t_allowed(set_setting('ap_second_approval', '30000')), 'The finance chief changes finance settings');
select t_ok((select count(*) from budget_status) >= 6, 'Business Office sees the budget');

select start_demo('bo_ap_clerk');
select t_ok(not t_allowed(approve_invoice((select id from invoices where status = 'Needs second approval' limit 1))), 'The AP clerk can''t approve invoices');

select start_demo('wo_director');
select t_ok((select count(*) from work_orders) >= 14 and (select count(*) from campus_health where key in ('RBE','LMS','FHS','CCE','OPM','PGE')) = 6, 'Work Order: work orders and campus health');
select t_ok((select count(*) from asset_status) = 12, 'Work Order: assets');

select start_demo('pur_manager');
select t_ok((select count(*) from contract_status) >= 6 and (select count(*) from vendor_status) >= 8, 'Purchasing: contracts and vendors');

select start_demo('pm_director');
select t_ok((select count(*) from capital_projects) = 4, 'Projects: the bond program');

select start_demo('fr_director');
select t_ok((select count(*) from venues) >= 6, 'Rentals: venues');

select start_demo('fr_renter');
select t_ok(whoami() -> 'renter_org' ->> 'name' = 'Demo Soccer Club (synthetic)' and whoami() ->> 'stack' = 'facility_rentals', 'Renter: the demo club, inside the Facility Rental Stack');
select t_ok(((request_reservation((select v.id from venues v where v.name = 'Main gym' limit 1), 'Demo practice', date_trunc('day', now()) + interval '40 days 10 hours',
             date_trunc('day', now()) + interval '40 days 12 hours', 25)) -> 'dates' -> 0 ->> 'created')::boolean, 'Renter requests the gym');
select t_ok((select count(*) from work_orders) = 0 and (select count(*) from invoices) = 0, 'Renter sees no district work or money');
select end_demo();

-- Project Management phase 2 demo (Part 3), in the demo district itself (the visits above ran in a sandbox)
reset role;
select t_ok((select count(*) from construction_contracts where org_id = 'a0000000-0000-0000-0000-000000000001') = 2 and (select count(*) from change_orders where status = 'Approved' and org_id = 'a0000000-0000-0000-0000-000000000001') = 3, 'Part 3: contracts and approved change orders');
select t_ok((select count(*) from pay_apps where status = 'Paid' and org_id = 'a0000000-0000-0000-0000-000000000001') = 3 and exists (select 1 from invoices where category = 'Construction pay application' and status = 'Ready for approval' and org_id = 'a0000000-0000-0000-0000-000000000001'),
            'Part 3: pay applications were paid through AP, and one waits in AP');
select t_ok((select spent from project_cost_summary where project = 'CP-DEMO1' and cost_code = '02-100') = (select sum(amount_due) from pay_apps p join construction_contracts c on c.id = p.cc where c.project = 'CP-DEMO1' and p.status = 'Paid'),
            'Part 3: construction spending equals what was paid on pay applications');
select t_ok((public_bond_dashboard()) ->> 'enabled' = 'true', 'The demo publishes the public bond dashboard');
-- Human Resource Stack (Part 4)
select t_ok((select count(*) from hr_employees where org_id = 'a0000000-0000-0000-0000-000000000001') = 22
  and (select count(*) from employee_credentials where org_id = 'a0000000-0000-0000-0000-000000000001') >= 38
  and (select count(*) from work_calendars where org_id = 'a0000000-0000-0000-0000-000000000001') = 3, 'Part 4: calendars, employees and credentials');
select t_ok(exists (select 1 from credential_alerts where org_id = 'a0000000-0000-0000-0000-000000000001' and stage = 'Expired')
  and exists (select 1 from tasks where org_id = 'a0000000-0000-0000-0000-000000000001' and title like '%has expired%'), 'Part 4: the sweep raised expired credentials and made tasks');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","is_anonymous":true}', false);
select start_demo('hr_director');
select t_ok(whoami() ->> 'stack' = 'hr' and (select count(*) from credential_status) >= 38, 'HR: the director sees every credential');
select t_ok(exists (select 1 from credential_status where status = 'Expired') and exists (select 1 from credential_status where status = 'Critical')
  and exists (select 1 from credential_status where status = 'Expiring'), 'HR: some credentials are expiring, some critical, some expired');
select t_ok(exists (select 1 from pay_rates where status = 'Pending') and exists (select 1 from position_status where missing_credential)
  and exists (select 1 from position_status where status = 'Vacant'), 'HR: a pay rate waits, a position lacks its certificate, one is vacant');
select start_demo('hr_clerk');
select t_ok(not t_allowed(approve_pay_rate((select id from pay_rates where status = 'Pending' limit 1))), 'HR: the clerk can''t approve pay');
select start_demo('hr_employee');
select t_ok((select count(distinct person) from credential_status) = 1 and (select count(*) from pay_rates) = 1, 'HR: an employee sees only their own records');
select t_ok((pay_explainer(null)) -> 'lines' ->> 2 like 'You started on%', 'HR: the mid-year hire reads how their pay was figured');
select t_ok(exists (select 1 from jsonb_array_elements((my_hr()) -> 'onboarding') i where i ->> 'owner' = 'employee' and not (i ->> 'done')::boolean),
  'HR: My HR shows the employee their own onboarding items');
select start_demo('hr_hourly');
select t_ok(((my_time()) ->> 'tracked')::boolean and ((my_time()) ->> 'has_pin')::boolean, 'HR: the hourly aide has a time card and a kiosk PIN');
select start_demo('hr_director');
select t_ok((kiosk_punch((select id from time_clocks where name like 'Riverbend%' limit 1), 'DEMO-KIOSK', 'DEMO-0019', '2580')) ->> 'allowed' = 'true',
  'HR: the demo kiosk clocks the aide in with her ID and PIN');
select t_ok(exists (select 1 from timesheet_status where status = 'Approved') and (select count(*) from time_clocks) = 2, 'HR: earlier weeks are approved; two kiosks are registered');
select t_ok((select count(*) from er_case_status) = 11 and (select count(*) from er_case_status where kind = 'Investigation') = 3, 'HR: the director sees every employee relations case');
select start_demo('hr_specialist');
select t_ok(exists (select 1 from er_case_status where kind = 'Investigation' and status = 'Investigating'), 'HR: the specialist works the investigation assigned to them');
select start_demo('hr_hourly');
select t_ok((select count(*) from jsonb_array_elements((my_relations()) -> 'cases') c where c ->> 'kind' = 'Discipline' and c ->> 'acknowledged_at' is null) = 1
  and not exists (select 1 from er_cases where kind = 'Investigation'), 'HR: the aide has a notice to acknowledge and sees no investigations');
select end_demo();
reset role;
