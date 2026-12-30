-- The payroll logins in the demo district, and every step a Payroll Manager takes, walked the way a visitor does it:
-- in a private sandbox, switching between the three logins, because no one approves their own work.
-- Run: core/tests/run.sh stacks/payroll/tests/payroll_demo.test.sql
--
-- The demo runs on the official rates migration 0257 loads for every district. The amounts themselves are tested in
-- payroll.test.sql; what is tested here is that the steps work and that each rule about who may take them holds.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\set TPL 'a0000000-0000-0000-0000-000000000001'
\set VIS '00000000-0000-0000-0000-0000000000f7'
\set RILEY 'db000000-0000-0000-0000-000000000002'
insert into auth.users (id, is_anonymous) values (:'VIS', true);

-- ===== What the demo district holds before anyone opens it =====
select set_config('k12.org', :'TPL', false);
select t_ok((select count(*) from demo_personas where stack = 'business_office' and key in ('pay_manager', 'pay_specialist', 'pay_director') and not is_default) = 3
            and (select count(*) from demo_personas where stack = 'business_office' and is_default) = 1,
            'Business and Finance has the three payroll logins, and still opens as one role');
select t_ok(not exists (select 1 from tax_tables t left join payroll_rate_sources s on s.id = t.source_id where s.status is distinct from 'published')
            and not exists (select 1 from trs_rates t left join payroll_rate_sources s on s.id = t.source_id where s.status is distinct from 'published'),
            'The demo reads the same official rates as any district, each with its published source');
select id as tpl_run from pay_runs where pay_group = 'SALARIED' order by drafted_at, id limit 1 \gset
select t_ok((select status from pay_runs where id = :'tpl_run') = 'Submitted' and not exists (select 1 from pay_run_exceptions where run = :'tpl_run' and blocking),
            'The Specialist''s salaried run is submitted with nothing blocking it');
select t_ok(not exists (select 1 from pay_run_lines where run = :'tpl_run' and code in ('FIT', 'MED', 'TRS', 'TRS_ER')
                        and explanation not like '%IRS-%' and explanation not like '%TRS-%'),
            'Every tax and TRS line names the publication it came from');
select t_ok((select count(*) from pay_adjustments where status = 'Pending') = 1, 'One adjustment waits for the Manager');
select t_ok((select sum(l.amount) from pay_run_lines l where l.run = :'tpl_run' and l.code = 'REG') = (select sum(round(p.check_amount, 2)) from payroll_people p where p.pay_group = 'SALARIED' and p.status = 'Active' and p.first_check <= (select pay_date from pay_runs where id = :'tpl_run'))
            and not exists (select 1 from payroll_people p join pay_groups g on g.id = p.pay_group where p.pay_type = 'Salaried' and p.pay_schedule is distinct from g.frequency),
            'The salaried group is paid as often as Human Resources divided each salary, so a year of checks is the whole salary');
select set_config('k12.org', '', false);
-- Loading the demo again changes nothing
select count(*) as n_lines from pay_run_lines \gset
select count(*) as n_rates from tax_tables \gset
\i supabase/seed/demo_payroll.sql
select t_ok((select count(*) from pay_run_lines) = :n_lines and (select count(*) from tax_tables) = :n_rates and (select count(*) from pay_adjustments) = 1
            and (select count(*) from pay_runs) = 1 and (select count(*) from demo_personas where key like 'pay\_%') = 3,
            'Loading the demo a second time adds and changes nothing in payroll');

-- A demo loaded before 0324 paid this group once a month: loading it again moves it over
begin;
update pay_groups set id = 'MONTHLY', name = 'Monthly salaried', frequency = 'monthly' where id = 'SALARIED';
update payroll_people set pay_group = 'MONTHLY' where pay_group = 'SALARIED';
update pay_runs set pay_group = 'MONTHLY' where pay_group = 'SALARIED';
\i supabase/seed/demo_payroll.sql
select t_ok(not exists (select 1 from pay_groups where id = 'MONTHLY') and (select frequency from pay_groups where id = 'SALARIED') = 'semimonthly'
            and (select status from pay_runs where id = :'tpl_run') = 'Submitted' and not exists (select 1 from pay_run_exceptions where kind = 'pay_schedule'),
            'A demo loaded before that is moved to the right schedule the next time it is loaded');
rollback;

-- ===== The Payroll Manager: approve, release, approve an adjustment =====
set role authenticated;
select set_config('request.jwt.claim.sub', '', false);
select set_config('request.jwt.claims', json_build_object('sub', :'VIS', 'is_anonymous', true)::text, false);
select start_demo('pay_manager') as s \gset
select t_ok((:'s'::jsonb ->> 'allowed')::boolean and current_org() <> :'TPL' and current_person_id() = (select id from people where full_name = 'Riley Chen'),
            'The Payroll Manager login opens a private sandbox as Riley Chen');
select t_ok(payroll_staff() and payroll_manager() and (whoami() ->> 'stack') = 'business_office', 'She is a Manager in Payroll, in Business and Finance');
select t_ok((select count(*) from payroll_rate_sources) >= 10 and (payroll_overview() ->> 'tax_loaded')::boolean
            and (payroll_overview() ->> 'trs_loaded')::boolean, 'A sandbox reads the official rates and their sources');
-- A sandbox is a copy with its own run numbers
select id as run1 from pay_runs where pay_group = 'SALARIED' order by drafted_at, id limit 1 \gset
select t_ok((select status from pay_runs where id = :'run1') = 'Submitted', 'Her sandbox has the submitted run');
select t_ok(t_allowed(approve_pay_run(:'run1')), 'She approves the run the Specialist drafted');
select release_pay_run(:'run1') as rel \gset
select t_ok(t_allowed(:'rel'::jsonb) and (:'rel'::jsonb ->> 'paychecks')::int = (select count(distinct person) from pay_run_lines where run = :'run1')
            and (select entry from pay_runs where id = :'run1') is not null, 'She releases it: a paycheck for each person, and the entry posts');
select id as pc1, person as pc1_person from paychecks where run = :'run1' order by id limit 1 \gset
select t_ok(not t_allowed(void_paycheck(:'pc1', 'Wrong amount')), 'She cannot void a paycheck she released herself');
select id as adj1 from pay_adjustments where status = 'Pending' \gset
select t_ok(t_allowed(approve_pay_adjustment(:'adj1')), 'She approves the adjustment the Specialist entered');
select t_ok((select status from pay_adjustments where id = :'adj1') = 'Approved', 'It is approved and waits for the next run');
select t_ok(jsonb_array_length(payroll_period_totals((select pay_date from pay_runs where id = :'run1'), (select pay_date from pay_runs where id = :'run1')) -> 'totals') > 0,
            'The totals worksheet shows what was released');

-- ===== The Director is the second person: void what the Manager released, and draft the reissue =====
select start_demo('pay_director') as s \gset
select t_ok(not (:'s'::jsonb ->> 'new_sandbox')::boolean and (select status from pay_runs where id = :'run1') = 'Released',
            'Switching logins keeps the sandbox and its released run');
select t_ok(not t_allowed(void_paycheck(:'pc1', '  ')), 'A void needs its reason');
select t_ok(t_allowed(void_paycheck(:'pc1', 'Printed with the wrong address')), 'The Director voids a paycheck the Manager released');
select t_ok((select status = 'Voided' and void_reason = 'Printed with the wrong address' from paychecks where id = :'pc1'), 'It is voided, with its reason on the record');
select reissue_paycheck(:'pc1') ->> 'id' as run2 \gset
select t_ok((select kind = 'off_cycle' and only_person = :'pc1_person' and status = 'Draft' from pay_runs where id = :'run2')
            and (select reissued_as from paychecks where id = :'pc1') = :'run2', 'She drafts a run for that person alone to pay it again');
select t_ok(t_allowed(submit_pay_run(:'run2')) and not t_allowed(approve_pay_run(:'run2')), 'She submits it and cannot approve her own run');

-- ===== Back as the Manager: void the other way round, and finish the reissue =====
select start_demo('pay_manager');
select t_ok(t_allowed(approve_pay_run(:'run2')) and t_allowed(release_pay_run(:'run2')), 'The Manager approves and releases the reissue');
select t_ok((select count(*) from paychecks where person = :'pc1_person' and status = 'Issued') = 1, 'That person has one paycheck in hand again');
select id as pc2 from paychecks where run = :'run2' \gset
select start_demo('pay_director');
select t_ok(t_allowed(void_paycheck(:'pc2', 'Testing a second void')), 'The Director can void that one too');
select start_demo('pay_manager');
select t_ok(not t_allowed(void_paycheck(:'pc2', 'Again')), 'A voided paycheck is not voided twice');

-- ===== The Specialist: the hourly group, which the demo leaves with something to fix =====
select start_demo('pay_specialist');
select t_ok(payroll_staff() and not payroll_manager() and (select count(*) from withholding_orders) = 0, 'The Specialist is Payroll staff, not a Manager');
select draft_pay_run('HOURLY', (current_date + 14)) as d \gset
select :'d'::jsonb ->> 'id' as run3 \gset
select t_ok(t_allowed(:'d'::jsonb) and exists (select 1 from pay_run_exceptions where run = :'run3' and kind = 'trs_unknown' and blocking),
            'An hourly draft is blocked: nobody has said whether its people are TRS members');
select t_ok((select bool_and(t_allowed(set_trs_membership(person, false))) from payroll_people where pay_group = 'HOURLY'), 'The Specialist records it for each of them');
select person as hourly1 from payroll_people where pay_group = 'HOURLY' and status = 'Active' order by person limit 1 \gset
select t_ok(t_allowed(save_person_deduction(:'hourly1', 'DENTAL', 12.00, null, current_date)), 'A deduction is added for one of them');
select t_ok(t_allowed(enter_election_for(:'hourly1', 'deposit', current_date, '{"bank_name": "Demo Community Bank", "last4": "0042"}')),
            'A deposit election from a paper form: the bank and four digits');
select add_pay_adjustment(:'hourly1', 40.00, 'Uniform allowance') ->> 'id' as adj2 \gset
select t_ok(:'adj2' <> '' and not t_allowed(approve_pay_adjustment(:'adj2')), 'The Specialist enters an adjustment and cannot approve it');
select t_ok(t_allowed(draft_pay_run('HOURLY', (current_date + 14))), 'The Specialist rebuilds the draft');
select t_ok(not exists (select 1 from pay_run_exceptions where run = :'run3' and blocking), 'Nothing blocks it now');
select t_ok(t_allowed(submit_pay_run(:'run3')) and not t_allowed(approve_pay_run(:'run3')) , 'The Specialist submits it and cannot approve it');
select start_demo('pay_manager');
select t_ok(t_allowed(approve_pay_adjustment(:'adj2')), 'The Manager approves the second adjustment');
select t_ok(t_allowed(approve_pay_run(:'run3')) and t_allowed(release_pay_run(:'run3')), 'The Manager approves and releases the hourly run');

-- ===== A withholding order is taken from the check and never stops a run (0861) =====
select t_ok(t_allowed(record_withholding_order(:'hourly1', 'Child support', 100, null, 'State disbursement unit', current_date)), 'An order is recorded');
select start_demo('pay_specialist');
select draft_pay_run('HOURLY', (current_date + 28)) ->> 'id' as run4 \gset
select t_ok(not exists (select 1 from pay_run_exceptions where run = :'run4' and person = :'hourly1' and kind like 'order%' and blocking)
            and exists (select 1 from pay_run_lines where run = :'run4' and person = :'hourly1' and code = 'SUPPORT' and explanation is not null), 'The next run takes it, says how it was worked out, and nothing about it stops the run');
select t_ok(exists (select 1 from pay_run_lines where run = :'run4' and person = :'hourly1' and code = 'ADJ'), 'The approved adjustment is in the next run drafted');

reset role;
select t_ok((select sum(_order_taken(o.id)) from withholding_orders o where o.org_id = current_org() and o.case_no = 'DEMO-0117') = 250, 'The sample support order knows what the released run took for it, in the visitor''s own copy');
-- ===== The shared demo district is untouched =====
reset role;
select set_config('request.jwt.claims', '', false);
select set_config('k12.org', :'TPL', false);
select t_ok((select status from pay_runs where org_id = :'TPL' and id = :'tpl_run') = 'Submitted' and (select count(*) from paychecks where org_id = :'TPL') = 0
            and (select count(*) from pay_runs where org_id = :'TPL') = 1 and (select count(*) from pay_adjustments where org_id = :'TPL' and status = 'Pending') = 1,
            'Nothing a visitor did reached the shared demo district');
