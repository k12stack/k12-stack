-- Wave 1, PY-01 to PY-11 (0149): payroll learns from HR's events, drafts, approves, releases, posts and files stubs.
-- Run: core/tests/run.sh stacks/payroll/tests/payroll.test.sql
--
-- The tax and TRS rates are the official ones migration 0257 loads (IRS Pub 15-T and Pub 15, SSA, TRS of Texas), each
-- with its source in payroll_rate_sources. The expected amounts here were worked by hand from those publications.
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
select t_ok((enter_election_for(:'E1', 'w4', '2026-09-01', '{"form_year": 2026, "filing_status": "single", "signed_on": "2026-09-01"}') ->> 'reason') like '%off in every real district until counsel%',
            'In a real district a paper W-4 waits for counsel and saves nothing (w4.test.sql has the rest)');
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

-- ===== PY-04 the draft, before the district has answered its questions =====
select draft_pay_run('MONTHLY', '2026-09-30') ->> 'id' as run1 \gset
select t_ok((select gross from pay_runs where id = :'run1') = 5760, 'Gross: Eva 5,000 less a 100 dock; Eli 40 hours at 20 and 2 at 30 (not the held week)');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run1' and kind = 'hours_held'), 'The held week is listed for review');
select t_ok((select count(*) from pay_run_lines where run = :'run1' and explanation = '') = 0, 'Every line explains itself');
select t_ok(not exists (select 1 from pay_run_exceptions where run = :'run1' and kind in ('tax_unverified', 'trs_unverified')),
            'The official federal and TRS rates are loaded, so neither is missing');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run1' and kind = 'fica_unverified' and blocking), 'Social Security: the district has not said');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run1' and kind = 'code_unset' and message like 'Code REG%'), 'An unset code is named');
select t_ok((draft_pay_run('MONTHLY', '2026-09-30') ->> 'id') = :'run1' and (select gross from pay_runs where id = :'run1') = 5760,
            'Drafting again rebuilds the same run to the same answer');
select t_ok(t_allowed(submit_pay_run(:'run1')), 'The drafter submits it');
select set_config('request.jwt.claim.sub', :'PAM', false);
select t_ok(not t_allowed(approve_pay_run(:'run1')), 'It cannot be approved while anything blocks it');

-- ===== The official rates 0257 loads, each tied to its publisher =====
reset role;
select t_ok((select count(*) from payroll_rate_sources where status = 'published') >= 9
            and not exists (select 1 from payroll_rate_sources where status = 'published'
                            and (url is null or confirmed_by is null or effective_from is null or checked is null)),
            'Every published rate names its publisher, document, address, dates, second source and the day it was checked');
select t_ok(not exists (select 1 from tax_tables t left join payroll_rate_sources s on s.id = t.source_id where s.status is distinct from 'published')
            and not exists (select 1 from trs_rates t left join payroll_rate_sources s on s.id = t.source_id where s.status is distinct from 'published'),
            'Every tax and TRS row points to a published source');
select t_ok((select count(*) from tax_tables where kind = 'federal_withholding') = 12, 'Pub 15-T annual tables: 3 filing statuses, standard and Step 2 checkbox, 2026 and 2027');
select t_ok(not exists (
  select 1 from tax_tables t,
         lateral (select r, lag(r) over (order by o) as p from jsonb_array_elements(t.rows) with ordinality x(r, o)) y
   where t.kind = 'federal_withholding' and y.p is not null
     and ((y.r ->> 'over')::numeric <= (y.p ->> 'over')::numeric
          or abs((y.p ->> 'base')::numeric + (y.p ->> 'rate')::numeric * ((y.r ->> 'over')::numeric - (y.p ->> 'over')::numeric) - (y.r ->> 'base')::numeric) > 1)),
  'Each bracket starts where the one before it ends, within a dollar (a typing check on the copied tables)');
select t_ok((select (rows ->> 'ss_wage_base')::numeric from tax_tables where kind = 'fica' and tax_year = 2026) = 184500
            and (select (rows ->> 'ss_wage_base')::numeric from tax_tables where kind = 'fica' and tax_year = 2027) = 192300,
            'Social Security wage base: 184,500 for 2026 and 192,300 for 2027');
select t_ok((select member_rate = 0.0825 and employer_rate = 0.02 and member_care_rate = 0.0065 and employer_care_rate = 0.0075
               from trs_rates where school_year = '2026-27'), 'TRS 2026-27: member 8.25%, district 2%, TRS-Care 0.65% and 0.75%');
select t_ok(exists (select 1 from payroll_rate_sources where kind = 'trs' and covers = '2027-28' and status = 'not_published')
            and not exists (select 1 from trs_rates where school_year = '2027-28')
            and _payroll_rate_gap('trs', '2027-28') like '%has not published it yet%',
            'TRS 2027-28 is marked not published, has no rate, and says so');
select t_ok(exists (select 1 from payroll_rate_sources where kind = 'state_income_tax' and status = 'published'), 'Texas has no personal income tax, with its source');
do $$ begin
  begin
    insert into payroll_rate_sources (id, kind, covers, status, publisher, document, url, checked) values ('X-TEST', 'trs', '2030-31', 'published', 'x', 'x', 'https://example.org', current_date);
    raise exception 'FAIL - a published rate was saved with no effective date or second source';
  exception when check_violation then raise notice 'ok - A published rate needs its effective date and second source';
  end;
end $$;
select t_ok((calc_federal_withholding(4495.75, 2026, 'monthly', '{"filing_status": "single"}') ->> 'amount')::numeric = 357.82,
            'Single, monthly, 4,495.75: (53,949 - 8,600) in the 19,900 row = 1,240 + 12% = 4,293.88 a year, 357.82 a month');
select t_ok((calc_federal_withholding(3000, 2026, 'biweekly', '{"filing_status": "married_jointly", "step3_amount": 2200}') ->> 'amount')::numeric = 107.69,
            'Married jointly, biweekly, 3,000, 2,200 of credits: 5,000 a year less 2,200, over 26 = 107.69');
select t_ok((calc_federal_withholding(3000, 2026, 'biweekly', '{"form_year": 2018, "filing_status": "married", "allowances": 2}') ->> 'amount')::numeric = 212.15,
            'A 2019 W-4, married, 2 allowances: 4,300 each, married-jointly table = 212.15');
select t_ok((calc_federal_withholding(3000, 2026, 'biweekly', '{"filing_status": "single", "step2_checkbox": true}') ->> 'schedule') = 'checkbox',
            'The Step 2 box uses the checkbox table');
select t_ok((calc_federal_withholding(3000, 2026, 'biweekly', '{"filing_status": "married"}') ? 'error'), 'A W-4 it cannot read says so');
select t_ok(calc_federal_withholding(3000, 2029, 'biweekly', null) is null, 'A year with no tables gives nothing, never a guess');
select t_ok((calc_fica(1000, 184000, 2026, true) ->> 'ss')::numeric = 31.00 and (calc_fica(1000, 184000, 2026, true) ->> 'medicare')::numeric = 14.50,
            'Social Security stops at the 184,500 wage base: 6.2% of the last 500');
select t_ok((calc_fica(1000, 199500, 2026, false) ->> 'addl')::numeric = 4.50 and (calc_fica(1000, 199500, 2026, false) ->> 'ss')::numeric = 0,
            'Additional Medicare: 0.9% of wages past 200,000; no Social Security where the district does not take part');
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select t_ok((payroll_overview() ->> 'tax_loaded')::boolean and (payroll_overview() ->> 'trs_loaded')::boolean
            and (select count(*) from payroll_rate_sources) >= 10,
            'Payroll staff read the rates and their sources (these fail once the loaded years run out, on purpose)');
reset role;

-- ===== With the official rates, the codes answered and TRS membership recorded =====
update earning_codes set federal_taxable = true, trs_creditable = true;
update settings set value = '"not_participating"' where key = 'payroll_social_security';
update pay_runs set status = 'Draft' where id = :'run1';
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select t_ok(t_allowed(set_trs_membership(:'E1', true)) and t_allowed(set_trs_membership(:'E2', true)), 'Payroll records TRS membership');
select draft_pay_run('MONTHLY', '2026-09-30') ->> 'id' as again \gset
select t_ok(:'again' = :'run1', 'Same run');
select t_ok(not exists (select 1 from pay_run_exceptions where run = :'run1' and blocking), 'Nothing blocks');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run1' and kind = 'no_w4' and not blocking and person = :'E2'),
            'Eli has no W-4: withheld as single with no entries, and listed for review');
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run1' and kind = 'trs_not_figured' and not blocking), 'What TRS is not figured here is listed');
select t_ok((select amount from pay_run_lines where run = :'run1' and person = :'E1' and code = 'TRS') = 404.25
        and (select amount from pay_run_lines where run = :'run1' and person = :'E1' and code = 'TRS_CARE') = 31.85
        and (select amount from pay_run_lines where run = :'run1' and person = :'E1' and code = 'TRS_ER') = 98.00
        and (select amount from pay_run_lines where run = :'run1' and person = :'E1' and code = 'TRS_CARE_ER') = 36.75,
            'Eva''s TRS: 8.25% and 0.65% of 4,900; the district 2% and 0.75%');
select t_ok((select amount from pay_run_lines where run = :'run1' and person = :'E1' and code = 'FIT') = 357.82,
            'Federal withholding on 4,900 less her pre-tax TRS (4,495.75), from Pub 15-T 2026');
select t_ok((select amount from pay_run_lines where run = :'run1' and person = :'E1' and code = 'MED') = 71.05
        and (select amount from pay_run_lines where run = :'run1' and person = :'E1' and code = 'MED_ER') = 71.05,
            'Medicare 1.45% on the full 4,900: TRS does not lower it');
select t_ok(coalesce((select amount from pay_run_lines where run = :'run1' and person = :'E2' and code = 'FIT'), 0) = 0,
            'Eli''s 860 is under the 8,600 a year that is never withheld on');
select t_ok(not exists (select 1 from pay_run_lines where run = :'run1' and code in ('SS', 'SS_ER')), 'No Social Security when the district does not take part');
select t_ok((select count(*) from pay_run_lines where run = :'run1' and kind in ('tax', 'employer') and explanation not like '%(%') = 0,
            'Every tax and TRS line names its source');
select t_ok((select net from pay_runs where id = :'run1') = 5760 - (357.82 + 71.05 + 404.25 + 31.85) - (12.47 + 70.95 + 5.59), 'Net is gross less taxes and TRS');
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
select t_ok((set_payroll_release(true) ->> 'reason') like 'Real pay is not open to any district yet%', 'and not even the chief while counsel has not confirmed the rules (0876)');
reset role;
create or replace function _real_numbers_open() returns boolean language sql immutable as $$ select true $$;   -- as a migration would, after counsel
set role authenticated;
select t_ok(t_allowed(set_payroll_release(true)), 'and then they are on');
reset role;
create or replace function _real_numbers_open() returns boolean language sql immutable as $$ select false $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAD', false);
select t_ok(t_allowed(release_pay_run(:'run1')), 'The run is released');
select t_ok((select count(*) from paychecks where run = :'run1') = 2 and (select bool_and(number is not null) from paychecks where run = :'run1'),
            'Two numbered paychecks');
reset role;
select t_ok((select status from journal_entries where id = (select entry from pay_runs where id = :'run1')) = 'Posted', 'Finance posted one entry');
select t_ok(journal_unbalanced((select entry from pay_runs where id = :'run1')) is null, 'and it balances');
select t_ok((select sum(debit) from journal_lines where entry = (select entry from pay_runs where id = :'run1')) = 5760 + (98 + 17.20) + (36.75 + 6.45) + (71.05 + 12.47),
            'Pay and the district''s TRS, TRS-Care and Medicare shares are the expense');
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

-- ===== PY-07 an order on file, in a real district: kept, not taken, and never a stop (0861; withholding_orders.test.sql has the rest) =====
select t_ok(t_allowed(record_withholding_order(:'E1', 'child_support', 200, null, 'State disbursement unit', '2026-10-01')), 'An order is recorded');
select draft_pay_run('MONTHLY', '2026-10-31') ->> 'id' as run2c \gset
select t_ok(exists (select 1 from pay_run_exceptions where run = :'run2c' and kind = 'order_not_taken' and not blocking and message like '%until counsel%'), 'and the run says it is not taken yet, without stopping');
select t_ok(not exists (select 1 from pay_run_lines where run = :'run2c' and code = 'SUPPORT'), 'It is not deducted');

-- ===== PY-10 totals worksheet =====
select t_ok((payroll_period_totals('2026-09-01', '2026-09-30') ->> 'label') like '%This is not a filing%', 'The totals say they are not a filing (the files came in 0607, 0608 and 0615)');
select t_ok((select sum((x ->> 'amount')::numeric) from jsonb_array_elements(payroll_period_totals('2026-09-01', '2026-09-30') -> 'totals') x
             where x ->> 'kind' = 'earning') = 5000 - 100, 'and leave out the voided check');
reset role;
