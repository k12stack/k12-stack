-- Energy Stack, phase 2 (0164): the bill watch, the bill audit, document intake, review, and the payment request.
-- Run: core/tests/run.sh stacks/energy/tests/bills.test.sql
\set EVA '00000000-0000-0000-0000-0000000000e1'
\set MAX '00000000-0000-0000-0000-0000000000e2'
\set CLK '00000000-0000-0000-0000-0000000000e3'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'EVA'), (:'MAX'), (:'CLK');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'EVA', :'EVA', 'Eva Stone', 'Energy Manager', 3, 'eva@district.example'),
  (:'MAX', :'MAX', 'Max Reed', 'Energy Specialist', 2, 'max@district.example'),
  (:'CLK', :'CLK', 'Clara Kim', 'Energy Clerk', 1, 'clara@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('energy', 'Energy Management', 'department', 'supt', :'EVA');
insert into role_assignments (person_id, department_id, role) values (:'EVA', 'energy', 'Manager'), (:'MAX', 'energy', 'Specialist'), (:'CLK', 'energy', 'Clerk');
update authority_rules set department = 'energy' where action like 'energy.%' and role_min is not null;
update settings set value = '"America/Chicago"' where key = 'district_timezone';
-- "Today" is the district's date, the one the functions under test use. The database's own date is UTC and runs ahead of it from 6 pm to midnight Central.
select (now() at time zone _energy_tz())::date as today \gset

set role authenticated;
select set_config('request.jwt.claim.sub', :'EVA', false);
select t_ok(t_allowed(save_utility_provider('Gulf Coast Electric', '{electricity}', 'V-GCELEC')) and t_allowed(save_utility_provider('City Water', '{water}'))
        and t_allowed(save_energy_site('RBE', 'Main building', 80000))
        and t_allowed(save_utility_account('Gulf Coast Electric', 'E-1', 'electricity', null, null, 30, 'SUP')) and t_allowed(save_utility_account('Gulf Coast Electric', 'E-2', 'electricity', null, null, 30, 'SUP'))
        and t_allowed(save_utility_account('City Water', 'W-1', 'water')) and t_allowed(save_meter('E-1', 'M-A', 'kWh', '[{"site":"Main building","share":1}]', 'Main', 1, 60)), 'Setup');

-- a year of steady bills on E-1 (30,000 kWh, $3,000, 120 kW), ending 31 days ago
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok((select bool_and(t_allowed(enter_utility_bill('E-1', :'today'::date - 30 * n - 30, :'today'::date - 30 * n - 1, 3000, 30000, 120, 'INV-' || n))) from generate_series(1, 6) n), 'Six months of bills');
reset role;
select t_ok(not exists (select 1 from energy_exceptions), 'Steady bills raise nothing');
set role authenticated;

-- ===== the audit =====
select enter_utility_bill('E-1', :'today'::date - 30, :'today'::date - 1, 4200, 30500, 190, 'INV-0', null, true) as r \gset
select t_ok((:'r'::jsonb ->> 'findings')::int >= 3, 'A bill with a higher rate, a demand spike and an estimated reading is flagged as it is entered');
select (:'r'::jsonb ->> 'id') as b0 \gset
create function pg_temp.energy_command_center_as(p uuid) returns jsonb language plpgsql as $$ declare r jsonb; begin perform set_config('request.jwt.claim.sub', p::text, true); set local role authenticated; r := energy_command_center(); reset role; return r; end $$;
create temp table f as select kind, severity, est_monthly_cost, evidence from jsonb_to_recordset((select jsonb_agg(x) from jsonb_array_elements(energy_command_center() -> 'exceptions') x))
  as (kind text, severity text, est_monthly_cost numeric, evidence jsonb);
select t_ok((select array_agg(kind order by kind) from f) = '{bill_demand,bill_estimated,bill_rate}', 'Its findings: cost per unit, demand and an estimated reading');
select t_ok((select est_monthly_cost is null and evidence ->> 'note' like 'No dollar figure%' from f where kind = 'bill_demand'), 'The demand finding carries no dollar figure, because the tariff is not on file');
select t_ok((select est_monthly_cost between 1100 and 1200 from f where kind = 'bill_rate'), 'The rate finding is costed from this bill''s own use');
select t_ok((select b ->> 'status' = 'Flagged' and jsonb_array_length(b -> 'findings') = 3 from jsonb_array_elements(energy_bills_overview() -> 'bills') b where b ->> 'id' = :'b0'), 'The bill shows flagged, with its findings beside it');

-- lines: a late fee, and lines that do not add up
select t_ok(not t_allowed(set_bill_lines(:'b0', '[{"kind":"mystery","amount":5}]')), 'A line needs a known kind');
select t_ok((set_bill_lines(:'b0', '[{"kind":"energy","amount":3600},{"kind":"demand","amount":500},{"kind":"late_fee","description":"Late payment charge","amount":45}]') ->> 'findings')::int >= 2, 'Lines with a late fee that do not add up');
reset role;
select t_ok((select est_monthly_cost = 45 and evidence ->> 'cost_is' = 'the fee as billed, not an estimate' from energy_exceptions where kind = 'bill_late_fee'), 'The late fee is the billed fee, and says so');
select t_ok((select est_monthly_cost = 55 from energy_exceptions where kind = 'bill_math'), 'The lines are $55 short of the amount due');
set role authenticated;

-- duplicate, overlap and gap on E-2
select t_ok(t_allowed(enter_utility_bill('E-2', :'today'::date - 100, :'today'::date - 71, 900, 9000, null, 'A-1')) and t_allowed(enter_utility_bill('E-2', :'today'::date - 60, :'today'::date - 31, 900, 9000, null, 'A-2')), 'Two bills on a second account, ten days apart');
reset role;
select t_ok((select (evidence ->> 'days_not_covered')::int = 10 from energy_exceptions where kind = 'bill_gap'), 'The ten days no bill covers are reported');
set role authenticated;
select t_ok(t_allowed(enter_utility_bill('E-2', :'today'::date - 40, :'today'::date - 11, 910, 9100, null, 'A-2')), 'A third bill reuses an invoice number and overlaps the one before');
reset role;
select t_ok(exists (select 1 from energy_exceptions where kind = 'bill_duplicate' and est_monthly_cost = 910) and (select (evidence ->> 'days_billed_twice')::int = 10 from energy_exceptions where kind = 'bill_overlap'),
            'Possible duplicate (same invoice number) and ten days billed twice');
set role authenticated;

-- billed use against the district's own meter data
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(t_allowed(load_meter_readings('M-A', (select jsonb_agg(jsonb_build_object('at', h, 'value', 30)) from generate_series(((:'today'::date - 30)::timestamp at time zone 'America/Chicago'), ((:'today'::date)::timestamp at time zone 'America/Chicago') - interval '1 hour', interval '1 hour') h))), 'Hourly readings for the bill''s 30 days: 21,600 in all');
select set_config('request.jwt.claim.sub', :'MAX', false);
select run_energy_detectors() \g /dev/null
reset role;
select t_ok((select (evidence ->> 'metered')::numeric = 21600 and (evidence ->> 'billed')::numeric = 30500 from energy_exceptions where kind = 'bill_meter'), 'The bill says 30,500; the meter says 21,600');
set role authenticated;

-- ===== the watch: W-1's last bill ended 50 days ago on a 30-day cycle =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(t_allowed(enter_utility_bill('W-1', :'today'::date - 79, :'today'::date - 50, 400, 50000)), 'An old water bill');
select set_config('request.jwt.claim.sub', :'MAX', false);
select run_energy_detectors() \g /dev/null
select t_ok((select (x -> 'evidence' ->> 'days_late')::int = 10 from jsonb_array_elements(energy_command_center() -> 'exceptions') x where x ->> 'kind' = 'missing_bill'), 'The water bill is reported missing, ten days past its cycle and grace');
select t_ok((select (e ->> 'days_late')::int = 10 from jsonb_array_elements(energy_bills_overview() -> 'expected') e where e ->> 'account_number' = 'W-1')
        and (select (e ->> 'days_late')::int = 0 from jsonb_array_elements(energy_bills_overview() -> 'expected') e where e ->> 'account_number' = 'E-1'), 'The Bills screen shows when each account''s next bill is expected');
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(t_allowed(enter_utility_bill('W-1', :'today'::date - 49, :'today'::date - 20, 410, 51000)), 'The bill arrives');
select set_config('request.jwt.claim.sub', :'MAX', false);
select run_energy_detectors() \g /dev/null
reset role;
select t_ok((select status = 'Resolved' and note like 'Closed by the system%' from energy_exceptions where kind = 'missing_bill'), 'and the watch item closes itself, saying why');

-- ===== intake: a document, proposed fields, a person confirms =====
insert into documents (id, title, kind, sha256, storage_path) values ('d0000000-0000-0000-0000-0000000000d1', 'Water bill', 'utility_bill', repeat('ab', 32), 'x/ab.pdf'), ('d0000000-0000-0000-0000-0000000000d2', 'Flyer', 'utility_bill', repeat('cd', 32), 'x/cd.pdf');
set role authenticated;
select set_config('request.jwt.claim.sub', :'CLK', false);
select receive_bill_document('d0000000-0000-0000-0000-0000000000d1', 'water-dec.pdf') ->> 'id' as i1 \gset
select t_ok(not t_allowed(receive_bill_document('d0000000-0000-0000-0000-0000000000d1', 'water-dec-copy.pdf')), 'The same file a second time is refused');
select t_ok(t_allowed(propose_bill_fields(:'i1', '{"account_number":"W-1","amount":"415.10"}', 'agent')) and not t_allowed(propose_bill_fields(:'i1', '{}', 'robot')), 'Fields can be proposed by a person or the agent, and by nothing else');
reset role;
select t_ok((select count(*) from utility_bills b join utility_accounts a on a.id = b.account where a.account_no = 'W-1') = 2, 'A proposal is not a bill');
set role authenticated;
select t_ok(not t_allowed(confirm_bill_intake(:'i1', '{"account_number":"W-1","period_start":"not a date","period_end":"2026-01-01","amount":"415.10"}')), 'A date that can''t be read is refused');
select t_ok(not t_allowed(confirm_bill_intake(:'i1', '{"account_number":"W-9","amount":"415.10"}')), 'So is an account that is not on file');
select t_ok(t_allowed(confirm_bill_intake(:'i1', jsonb_build_object('account_number', 'W-1', 'period_start', :'today'::date - 19, 'period_end', :'today'::date - 1, 'amount', 415.10, 'usage', 50500,
        'lines', '[{"kind":"other","description":"Water","amount":415.10}]'::jsonb))), 'The Clerk confirms the fields and the bill is entered');
select t_ok((select (b ->> 'has_document')::boolean and jsonb_array_length(b -> 'lines') = 1 from jsonb_array_elements(energy_bills_overview() -> 'bills') b where b ->> 'account_number' = 'W-1' order by b ->> 'period_end' desc limit 1)
        and jsonb_array_length(energy_bills_overview() -> 'intake') = 0, 'It carries its document and its lines, and leaves the queue');
select receive_bill_document('d0000000-0000-0000-0000-0000000000d2', 'flyer.pdf') ->> 'id' as i2 \gset
select t_ok(not t_allowed(reject_bill_intake(:'i2', '')) and t_allowed(reject_bill_intake(:'i2', 'Marketing flyer, not a bill.')), 'A document that is not a bill is rejected with the reason');

-- ===== review and the payment request =====
select t_ok(not t_allowed(request_bill_payment(:'b0')), 'A Clerk cannot send a bill for payment');
select set_config('request.jwt.claim.sub', :'MAX', false);
select t_ok(not t_allowed(request_bill_payment(:'b0')) and request_bill_payment(:'b0') ->> 'reason' like 'This bill is flagged%', 'A flagged bill is not sent for payment');
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(review_utility_bill(:'b0', 'Looks fine to me.')), 'The Clerk who entered it cannot review it');
select set_config('request.jwt.claim.sub', :'MAX', false);
select t_ok(not t_allowed(review_utility_bill(:'b0', '')) and t_allowed(review_utility_bill(:'b0', 'Called the provider: new rate from Nov 1, fee waived on next bill.')), 'The Specialist reviews it, with what was checked');
reset role;
select t_ok(not exists (select 1 from energy_exceptions where bill = :'b0' and status = 'Open'), 'Its findings close with the review note');
set role authenticated;
select request_bill_payment(:'b0') as pay \gset
select t_ok(t_allowed(:'pay'::jsonb) and :'pay'::jsonb ->> 'requisition' like 'REQ-%', 'Now it goes to Business and Finance as a requisition');
select t_ok(not t_allowed(request_bill_payment(:'b0')), 'and cannot be sent twice');
select t_ok(request_bill_payment((select (b ->> 'id')::uuid from jsonb_array_elements(energy_bills_overview() -> 'bills') b where b ->> 'account_number' = 'W-1' limit 1)) ->> 'reason' like '%not linked to a vendor%',
            'A provider with no vendor in Business and Finance cannot be sent for payment');
reset role;
select t_ok((select r.status = 'Pending approval' and r.amount = 4200 and r.requested_by = :'MAX' and r.approved_by is null and r.department = 'energy' and r.title like 'Utility bill: Gulf Coast Electric, account E-1%'
               from requisitions r where r.id = :'pay'::jsonb ->> 'requisition'), 'The requisition waits for approval in Business and Finance, asked for by the Specialist; nothing is approved or paid');
select t_ok((select status = 'Payment requested' from utility_bills where id = :'b0') and exists (select 1 from events where name = 'energy.bill.payment_requested'), 'The bill says payment was requested, and the event is announced');
set role authenticated;
select t_ok(not t_allowed(set_bill_lines(:'b0', '[]')), 'A bill sent for payment can no longer be changed');
do $$ begin
  begin perform 1 from utility_bill_intake; raise exception 'FAIL - the browser read utility_bill_intake'; exception when insufficient_privilege then null; end;
  begin perform _energy_audit_bill(null); raise exception 'FAIL - the browser ran the audit directly'; exception when insufficient_privilege then null; end;
end $$;
reset role;
