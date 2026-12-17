-- Wave 1, PY-01 to PY-11 (0149): payroll learns from HR's events, drafts, approves, releases, posts and files stubs.
-- Run: core/tests/run.sh stacks/payroll/tests/payroll.test.sql
--
-- The tax and TRS rows loaded part-way through are TEST FIXTURES with round numbers, not law. No real rate is in
-- this file or in the migration (P-01 and P-03 are not supplied).
\set CORA '00000000-0000-0000-0000-000000000003'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set PAD  '00000000-0000-0000-0000-0000000000e3'
\set E1   '00000000-0000-0000-0000-0000000000e4'
\set E2   '00000000-0000-0000-0000-0000000000e5'
\set A1   '00000000-0000-0000-0000-0000000000f1'
\set A2   '00000000-0000-0000-0000-0000000000f2'
\set T1   '00000000-0000-0000-0000-0000000000f3'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update organizations set kind = 'district' where id = current_org();

-- ===== Payroll: a Manager, a Specialist and a Director; two employees =====
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'PAD'), (:'E1'), (:'E2');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'),
  (:'PAD', :'PAD', 'Pia Dunn', 'Director of Payroll', 3, 'P-3'),
  (:'E1', :'E1', 'Eva Salas', 'Teacher', 1, 'E-1'), (:'E2', :'E2', 'Eli Hart', 'Custodian', 1, 'E-2');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values
  (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist'), (:'PAD', 'payroll', 'Director');
update authority_rules set department = 'payroll' where action like 'payroll.%';

-- ===== PY-01 HR's events, and only HR's events =====
select t_ok(not exists (select 1 from pg_proc where (proname like 'payroll\_%' or proname like '\_payroll%' or proname in ('draft_pay_run', 'release_pay_run'))
                        and (prosrc ~ '\m(pay_rates|positions|hr_employees|timesheets|absences)\M')),
            'Payroll''s functions never read HR''s tables');
select set_config('request.jwt.claim.sub', :'PAM', false);   -- Pam hires Eva (an HR action she should not have; it tests the release rule)
select _publish('people.employee.hired', jsonb_build_object('person', :'E1', 'employee_id', 'E-1', 'starts', '2026-08-01', 'pay_type', 'Salaried',
                'account', t_rec('account_code', 'INST')), null);
select set_config('request.jwt.claim.sub', :'CORA', false);
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'E1', 'employee_id', 'E-1', 'pay_type', 'Salaried', 'check_amount', 5000,
                'checks', 12, 'last_check', 5000.04, 'daily_rate', 270.27, 'first_check', '2026-09-30', 'account', t_rec('account_code', 'INST')), null);
select _publish('people.employee.hired', jsonb_build_object('person', :'E2', 'employee_id', 'E-2', 'starts', '2026-08-01', 'pay_type', 'Hourly',
                'account', t_rec('account_code', 'INST')), null);
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'E2', 'employee_id', 'E-2', 'pay_type', 'Hourly', 'hourly_rate', 20,
                'first_check', '2026-09-30', 'account', t_rec('account_code', 'INST')), null);
select _publish('people.timesheet.approved', jsonb_build_object('timesheet', :'T1', 'person', :'E2', 'week_start', '2026-09-14', 'week_end', '2026-09-20',
                'regular_hours', 40, 'overtime_hours', 2, 'regular_rate', 20, 'overtime_rate', 30), null);
select _publish('people.absence.approved', jsonb_build_object('absence', :'A1', 'person', :'E1', 'unpaid_days', 1, 'daily_rate', 100, 'dock_amount', 100), null);
select _publish('people.absence.approved', jsonb_build_object('absence', :'A2', 'person', :'E1', 'unpaid_days', 1, 'daily_rate', 100, 'dock_amount', 100), null);
select _publish('people.absence.cancelled', jsonb_build_object('absence', :'A2', 'person', :'E1', 'dock_amount_reversed', 100), null);
select t_ok(not exists (select 1 from event_inbox where stack = 'payroll' and status = 'Failed'), 'Every HR event reached payroll without a failure');
select t_ok((select check_amount = 5000 and checks = 12 and hired_by = :'PAM' and trace is not null from payroll_people where person = :'E1'),
            'Eva: the check amount, the number of checks, who hired her, and the event that set it');
select t_ok((select regular_hours = 40 and overtime_hours = 2 from pay_hours where timesheet = :'T1'), 'Eli''s approved hours are waiting');
select t_ok((select status from pay_docks where source = :'A2') = 'Reversed', 'A cancelled absence gives the dock back');
select _publish('people.timesheet.approved', jsonb_build_object('timesheet', '00000000-0000-0000-0000-0000000000f4', 'person', :'E2', 'week_start', '2026-09-21',
                'week_end', '2026-09-27', 'regular_hours', 10, 'overtime_hours', 0, 'regular_rate', 20, 'overtime_rate', 30), null);
select _publish('people.timesheet.reopened', jsonb_build_object('timesheet', '00000000-0000-0000-0000-0000000000f4', 'person', :'E2'), null);
select t_ok((select status from pay_hours where timesheet = '00000000-0000-0000-0000-0000000000f4') = 'Held', 'A reopened week''s hours are held');
select t_ok(not exists (select 1 from subscriptions where stack = 'finance' and purpose like 'Payroll:%' and handler is null),
            'Finance no longer holds payroll''s placeholder subscriptions');
select t_ok((select handler from subscriptions where stack = 'finance' and pattern = 'people.pay_rate.approved') = 'finance_on_pay_rate_approved',
            'Finance keeps its position-budget handler');

-- ===== Who can read payroll =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from payroll_people) = 0, 'Someone outside Payroll reads nothing of it');
select t_ok(not t_allowed(save_pay_group('MONTHLY', 'Monthly', 'monthly')), 'and sets nothing up');

-- ===== PY-02 and PY-03 setup =====
select set_config('request.jwt.claim.sub', :'PAT', false);
select t_ok((select count(*) from payroll_people) = 2, 'Payroll staff read it');
select t_ok(t_allowed(save_pay_group('MONTHLY', 'Monthly', 'monthly')), 'A Specialist saves a pay group');
select t_ok(t_allowed(assign_pay_group(:'E1', 'MONTHLY')) and t_allowed(assign_pay_group(:'E2', 'MONTHLY')), 'and puts people in it');
select t_ok(t_allowed(enter_election_for(:'E1', 'deposit', '2026-09-01', '{"bank_name": "Test Bank", "account": "000123456789"}')),
            'A deposit election from a paper form');
select t_ok((select last4 from deposit_elections where person = :'E1') = '6789', 'keeps the last four digits only');
select t_ok(not t_allowed(enter_election_for(:'E1', 'deposit', '2026-09-01', '{"account": "6789"}')), 'and needs the bank''s name');
select t_ok((enter_election_for(:'E1', 'w4', '2026-09-01', '{"filing_status": "single"}') ->> 'reason') like '%Pause and confirm%',
            'A paper W-4 waits for P-01 and saves nothing');
reset role;
select set_config('request.jwt.claim.sub', :'E1', false);
select _publish('employee.withholding.submitted', jsonb_build_object('person', :'E1', 'effective', '2026-09-01',
                'form', jsonb_build_object('filing_status', 'single', 'ssn', '000-00-0000')), null);
select _publish('employee.deposit.submitted', jsonb_build_object('person', :'E1', 'effective', '2026-10-01', 'bank_name', 'Second Bank', 'account', '555544443333'), null);
select t_ok((select not (form ? 'ssn') and form ->> 'filing_status' = 'single' from tax_elections where person = :'E1'),
            'An employee''s own W-4 arrives by event, without any Social Security number');
select t_ok((select last4 from deposit_elections where person = :'E1' and bank_name = 'Second Bank') = '3333', 'and a deposit, last four only');
select t_ok(not exists (select 1 from information_schema.columns where table_name in ('deposit_elections', 'tax_elections', 'payroll_people', 'paychecks')
                         and column_name ~ '(ssn|social|routing|account_number)'), 'No payroll table has a column for a full number');
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select t_ok(not t_allowed(enter_election_for(:'PAT', 'deposit', '2026-09-01', '{"bank_name": "Mine", "account": "1111"}')), 'Payroll staff never enter their own');

-- ===== PY-04 the draft, with nothing from the source files loaded =====
select draft_pay_run('MONTHLY', '2026-09-30') ->> 'id' as run1 \gset
select t_ok((select gross from pay_runs where id = :'run1') = 5760, 'Gross: Eva 5,000 less a 100 dock; Eli 40 hours at 20 and 2 at 30 (not the held week)');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run1' and kind = 'hours_held'), 'The held week is listed for review');
select t_ok((select count(*) from pay_run_lines where run = :'run1' and explanation = '') = 0, 'Every line explains itself');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run1' and kind = 'tax_unverified' and blocking and message like '%Pause and confirm%'),
            'Federal withholding: Pause and confirm');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run1' and kind = 'trs_unverified' and blocking), 'TRS: Pause and confirm');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run1' and kind = 'fica_unverified' and blocking), 'Social Security: the district has not said');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run1' and kind = 'code_unset' and message like 'Code REG%'), 'An unset code is named');
select t_ok((draft_pay_run('MONTHLY', '2026-09-30') ->> 'id') = :'run1' and (select gross from pay_runs where id = :'run1') = 5760,
            'Drafting again rebuilds the same run to the same answer');
select t_ok(t_allowed(submit_pay_run(:'run1')), 'The drafter submits it');
select set_config('request.jwt.claim.sub', :'PAM', false);
select t_ok(not t_allowed(approve_pay_run(:'run1')) and (approve_pay_run(:'run1') ->> 'reason') like '%Pause and confirm%',
            'It cannot be approved while anything says Pause and confirm');

-- ===== A demo's practice rates never reach a real district (0254) =====
reset role;
insert into tax_tables (tax_year, kind, frequency, rows, source_id, source_ref, verified, sample) values
  (2026, 'federal_withholding', 'monthly', '[{"over": 0, "base": 0, "rate": 0.10}]', 'DEMO', 'made-up practice figures, not law', null, true),
  (2026, 'fica', 'any', '{"ss_rate": 0.05, "ss_wage_base": 1000000, "medicare_rate": 0.01}', 'DEMO', 'made-up practice figures, not law', null, true);
insert into trs_rates (school_year, member_rate, employer_rate, source_id, source_ref, verified, sample) values ('2026-27', 0.08, 0.02, 'DEMO', 'made-up practice figures, not law', null, true);
do $$ begin
  begin
    insert into trs_rates (school_year, member_rate, employer_rate, source_id, source_ref, verified) values ('2030-31', 0.08, 0.02, 'P-03', 'no date', null);
    raise exception 'FAIL - a real rate was saved with no verified date';
  exception when check_violation then raise notice 'ok - A real rate needs its verified date; only a practice row goes without';
  end;
end $$;
update pay_runs set status = 'Draft' where id = :'run1';
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select t_ok(not practice_district() and (select count(*) from tax_tables) = 0 and (select count(*) from trs_rates) = 0
            and not (payroll_overview() ->> 'tax_loaded')::boolean and not (payroll_overview() ->> 'trs_loaded')::boolean
            and calc_federal_withholding(5000, 2026, 'monthly') is null,
            'A real district reads no practice rate, on a screen or in a calculation');
select t_ok(t_allowed(draft_pay_run('MONTHLY', date '2026-09-30')), 'The drafter builds the run again');
select t_ok((select count(*) from pay_run_exceptions where run = :'run1' and kind in ('tax_unverified', 'fica_unverified', 'trs_unverified') and blocking) = 3
            and not exists (select 1 from pay_run_lines where run = :'run1' and kind in ('tax', 'employer')),
            'Its run still says Pause and confirm, and no tax or TRS line is figured from a practice rate');
reset role;
update organizations set kind = 'demo' where id = current_org();
set role authenticated;
select t_ok(practice_district() and (select count(*) from tax_tables where sample) = 2 and (select count(*) from trs_rates where sample) = 1,
            'The same rows are read where the district is a demo');
reset role;
update organizations set kind = 'district' where id = current_org();
delete from tax_tables where sample;
delete from trs_rates where sample;
update pay_runs set status = 'Submitted' where id = :'run1';

-- ===== Test fixtures stand in for P-01 and P-03 =====
insert into tax_tables (tax_year, kind, frequency, rows, source_id, source_ref, verified) values
  (2026, 'federal_withholding', 'monthly', '[{"over": 0, "base": 0, "rate": 0.10}]', 'TEST', 'fixture, not law', current_date),
  (2026, 'fica', 'any', '{"ss_rate": 0.06, "ss_wage_base": 1000000, "medicare_rate": 0.01}', 'TEST', 'fixture, not law', current_date);
insert into trs_rates (school_year, member_rate, employer_rate, source_id, source_ref, verified) values ('2026-27', 0.08, 0.02, 'TEST', 'fixture, not law', current_date);
update earning_codes set federal_taxable = true, trs_creditable = true;
update settings set value = '"not_participating"' where key = 'payroll_social_security';
update pay_runs set status = 'Draft' where id = :'run1';
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select t_ok(t_allowed(set_trs_membership(:'E1', true)) and t_allowed(set_trs_membership(:'E2', true)), 'Payroll records TRS membership');
select draft_pay_run('MONTHLY', '2026-09-30') ->> 'id' as again \gset
select t_ok(:'again' = :'run1', 'Same run');
select t_ok(not exists (select 1 from pay_run_exceptions where run = :'run1' and blocking), 'With the tables loaded, nothing blocks');
select t_ok((select amount from pay_run_lines where run = :'run1' and person = :'E1' and code = 'FIT') = 490.00, 'Federal: 10% of 4,900 from the loaded table');
select t_ok((select amount from pay_run_lines where run = :'run1' and person = :'E1' and code = 'MED') = 49.00, 'Medicare at the loaded rate');
select t_ok(not exists (select 1 from pay_run_lines where run = :'run1' and code = 'SS'), 'No Social Security when the district does not take part');
select t_ok((select amount from pay_run_lines where run = :'run1' and person = :'E1' and code = 'TRS') = 392.00
        and (select amount from pay_run_lines where run = :'run1' and person = :'E1' and code = 'TRS_ER') = 98.00, 'TRS member and district shares');
select t_ok((select net from pay_runs where id = :'run1') = 5760 - (490 + 49 + 392) - (86 + 8.60 + 68.80), 'Net is gross less taxes and TRS');
select t_ok(t_allowed(submit_pay_run(:'run1')), 'Submitted');
select t_ok(not t_allowed(approve_pay_run(:'run1')), 'The drafter cannot approve it');
select set_config('request.jwt.claim.sub', :'PAM', false);
select t_ok(t_allowed(approve_pay_run(:'run1')), 'A Manager approves it');

-- ===== PY-08 release: MONEY =====
select set_config('request.jwt.claim.sub', :'PAT', false);
select t_ok(not t_allowed(release_pay_run(:'run1')), 'The drafter cannot release it (and is not a Manager)');
select set_config('request.jwt.claim.sub', :'PAM', false);
select t_ok(not t_allowed(release_pay_run(:'run1')), 'Whoever hired someone cannot release the first run that pays them');
select set_config('request.jwt.claim.sub', :'PAD', false);
select t_ok((release_pay_run(:'run1') ->> 'reason') like '%not turned on%', 'In a real district, releases are off (decision 0003, G1)');
select t_ok(not t_allowed(set_payroll_release(true)), 'and cannot be turned on before the cut-over is signed');

-- ===== PY-11 the parallel run and the cut-over =====
select set_config('request.jwt.claim.sub', :'PAT', false);
select t_ok(jsonb_array_length(compare_pay_run(:'run1') -> 'differences') > 0, 'With no old register loaded, every line is a difference');
select count(*) from (select load_payroll_register_line('2026-09-30', p.employee_id, l.code, sum(l.amount))
                        from pay_run_lines l join payroll_people p on p.person = l.person where l.run = :'run1' group by p.employee_id, l.code) x;
select t_ok(jsonb_array_length(compare_pay_run(:'run1') -> 'differences') = 0, 'The old system''s register matches line for line');
select set_config('request.jwt.claim.sub', :'PAD', false);
select t_ok(not t_allowed(sign_payroll_cutover(:'run1')), 'The Director of Payroll does not sign the cut-over');
select set_config('request.jwt.claim.sub', :'CORA', false);
select t_ok(t_allowed(sign_payroll_cutover(:'run1')), 'The chief over Payroll signs it');
reset role;
select t_ok((select value from settings where key = 'payroll_release_enabled') = 'false', 'Signing does not turn releases on by itself');
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAD', false);
select t_ok(not t_allowed(set_payroll_release(true)), 'Only the chief over Payroll turns releases on');
select set_config('request.jwt.claim.sub', :'CORA', false);
select t_ok(t_allowed(set_payroll_release(true)), 'and then they are on');
select set_config('request.jwt.claim.sub', :'PAD', false);
select t_ok(t_allowed(release_pay_run(:'run1')), 'The run is released');
select t_ok((select count(*) from paychecks where run = :'run1') = 2 and (select bool_and(number is not null) from paychecks where run = :'run1'),
            'Two numbered paychecks');
reset role;
select t_ok((select status from journal_entries where id = (select entry from pay_runs where id = :'run1')) = 'Posted', 'Finance posted one entry');
select t_ok(journal_unbalanced((select entry from pay_runs where id = :'run1')) is null, 'and it balances');
select t_ok((select sum(debit) from journal_lines where entry = (select entry from pay_runs where id = :'run1')) = 5760 + (98 + 17.20) + (49 + 8.60),
            'Pay and the district''s TRS and Medicare shares are the expense');
select t_ok((select sum(credit) from journal_lines where entry = (select entry from pay_runs where id = :'run1') and account = control_account('cash', '199'))
            = (select net from pay_runs where id = :'run1'), 'Net pay comes out of cash');
select t_ok((select count(*) from payroll_liabilities where run = :'run1') > 0, 'What was withheld is owed');
select t_ok(exists (select 1 from pay_stubs where person = :'E1' and source = 'K12 Stack' and net > 0), 'Eva''s stub is filed in the Employee Stack');
select t_ok(exists (select 1 from notifications where person = :'E1' and topic = 'payroll.pay_stub'), 'and she is told');
select t_ok((select paid_run from pay_docks where source = :'A1') = :'run1' and (select paid_run from pay_hours where timesheet = :'T1') = :'run1',
            'The dock and the hours are marked paid');

-- ===== Void =====
set role authenticated;
select id as pc2 from paychecks where run = :'run1' and person = :'E2' \gset
select set_config('request.jwt.claim.sub', :'PAD', false);
select t_ok(not t_allowed(void_paycheck(:'pc2', 'Wrong hours')), 'Whoever released a run cannot void its checks');
select set_config('request.jwt.claim.sub', :'PAM', false);
select t_ok(not t_allowed(void_paycheck(:'pc2', '')), 'A void needs a reason');
select t_ok(t_allowed(void_paycheck(:'pc2', 'Wrong hours')), 'A Manager voids it');
reset role;
select t_ok(exists (select 1 from journal_entries where description like 'Paycheck ' || :'pc2' || ' voided%' and status = 'Posted'), 'Finance reverses it');
select t_ok((select ytd ->> 'void' from pay_stubs where external_id = :'pc2') = 'true', 'The stub is marked void, not deleted');
select t_ok(not exists (select 1 from payroll_liabilities where paycheck = :'pc2' and status = 'Open'), 'Its withholdings are no longer owed');
select t_ok((select paid_run from pay_hours where timesheet = :'T1') is null, 'and its hours are owed again');
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select reissue_paycheck(:'pc2', '2026-10-05') ->> 'id' as re \gset
select t_ok((select kind = 'off_cycle' and only_person = :'E2' from pay_runs where id = :'re'), 'A reissue is an off-cycle run for that person alone');
select t_ok((select gross from pay_runs where id = :'re') = 860, 'paying the same hours');
select t_ok(not t_allowed(reissue_paycheck(:'pc2')), 'A check is reissued once');
reset role;

-- ===== The next run =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('MONTHLY', '2026-10-31') ->> 'id' as run2 \gset
select t_ok((select count(*) from pay_run_lines where run = :'run2' and code = 'DOCK') = 0, 'A dock is taken once');

select t_ok((select inputs ->> 'check_no' from pay_run_lines where run = :'run2' and person = :'E1' and code = 'REG') = '2', 'Eva''s second check of twelve');

-- ===== A deduction stops at its yearly limit, counting what the old system already took =====
select t_ok(t_allowed(save_deduction_code('ANNU', 'Annuity', 'employee', 300)), 'A deduction with a yearly limit');
select t_ok(t_allowed(save_person_deduction(:'E1', 'ANNU', 100, null, '2026-09-01')), 'Eva has it');
select t_ok(t_allowed(load_payroll_ytd('E-1', 2026, 'ANNU', 250)), 'The old system already took 250 this year');
select draft_pay_run('MONTHLY', '2026-10-31') ->> 'id' as run2l \gset
select t_ok((select amount from pay_run_lines where run = :'run2l' and person = :'E1' and code = 'ANNU') = 50, 'Only 50 is left under the limit');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run2l' and kind = 'code_unset' and message like 'Code ANNU%' and blocking),
            'and the code''s unset tax meaning blocks the run, naming it');

-- ===== Adjustments =====
select add_pay_adjustment(:'E1', 150, 'Stipend for September') ->> 'id' as adj \gset
select t_ok(not t_allowed(approve_pay_adjustment(:'adj')), 'Whoever entered an adjustment cannot approve it');
select set_config('request.jwt.claim.sub', :'PAM', false);
select t_ok(t_allowed(approve_pay_adjustment(:'adj')), 'A Manager approves it');
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('MONTHLY', '2026-10-31') ->> 'id' as run2b \gset
select t_ok(exists (select 1 from pay_run_lines where run = :'run2b' and code = 'ADJ' and amount = 150), 'It lands in the next draft');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run2b' and kind = 'code_unset' and message like 'Code ADJ%') is false, 'ADJ''s flags were set');

-- ===== PY-07 an order on file stops the run =====
select t_ok(t_allowed(record_withholding_order(:'E1', 'child_support', 200, null, 'State disbursement unit', '2026-10-01')), 'An order is recorded');
select draft_pay_run('MONTHLY', '2026-10-31') ->> 'id' as run2c \gset
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run2c' and kind = 'order_on_file' and blocking), 'and blocks the run: Pause and confirm');
select t_ok(not exists (select 1 from pay_run_lines where run = :'run2c' and code ilike '%child%'), 'It is not deducted');

-- ===== PY-10 totals worksheet =====
select t_ok((payroll_period_totals('2026-09-01', '2026-09-30') ->> 'label') like '%UNVERIFIED — LEGAL REVIEW REQUIRED%', 'The totals are labelled unverified');
select t_ok((select sum((x ->> 'amount')::numeric) from jsonb_array_elements(payroll_period_totals('2026-09-01', '2026-09-30') -> 'totals') x
             where x ->> 'kind' = 'earning') = 5000 - 100, 'and leave out the voided check');
reset role;
