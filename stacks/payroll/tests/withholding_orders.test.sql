-- Withholding orders: taken, limited, ranked and ended (0861). Run: core/tests/run.sh stacks/payroll/tests/withholding_orders.test.sql
-- Worked from the statutes' own limits, the Department of Labor's own examples and the IRS's Publication 1494 examples. Made-up people.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set PAD  '00000000-0000-0000-0000-0000000000e3'
\set E1   '00000000-0000-0000-0000-0000000000e4'
\set E2   '00000000-0000-0000-0000-0000000000e5'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update organizations set kind = 'demo' where id = current_org();
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'PAD'), (:'E1'), (:'E2');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'), (:'PAD', :'PAD', 'Pia Dunn', 'Director of Payroll', 3, 'P-3'),
  (:'E1', :'E1', 'Eva Salas', 'Teacher', 1, 'E-1'), (:'E2', :'E2', 'Eli Hart', 'Custodian', 1, 'E-2');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist'), (:'PAD', 'payroll', 'Director');
update authority_rules set department = 'payroll' where action like 'payroll.%';
insert into org_stacks (org_id, stack_id) values (current_org(), 'payroll') on conflict do nothing;
update earning_codes set federal_taxable = true, trs_creditable = true;
update settings set value = '"not_participating"' where key = 'payroll_social_security';
insert into pay_groups (id, name, frequency) values ('WK', 'Weekly', 'weekly'), ('BI', 'Every two weeks', 'biweekly'), ('SEMI', 'Twice a month', 'semimonthly');
insert into payroll_people (person, employee_id, pay_group, pay_type, check_amount, checks, first_check, account, trs_eligible)
  values (:'E1', 'E-1', 'BI', 'Salaried', 2400, 26, '2027-01-08', t_rec('account_code', 'INST'), true), (:'E2', 'E-2', 'WK', 'Salaried', 500, 52, '2027-01-08', t_rec('account_code', 'INST'), false);
-- so each case is a round number of take-home pay: exempt from income tax, and Medicare and TRS are the law's own
insert into tax_elections (person, effective, form, how, exempt_until) values (:'E1', '2027-01-01', '{"form_year": 2027, "exempt": true}', 'paper', '2028-02-15'), (:'E2', '2027-01-01', '{"form_year": 2027, "exempt": true}', 'paper', '2028-02-15');
insert into deduction_codes (code, name, side, reduces_federal, reduces_trs) values ('HEALTH', 'Health cover', 'employee', false, false), ('DUES', 'Union dues', 'employee', false, false), ('GYM', 'Gym', 'employee', false, false);
create function pg_temp.me(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', p, false) $$;
create function pg_temp.why(p jsonb) returns text language sql as $$ select p ->> 'reason' $$;
create function pg_temp.took(p_run text, p_person uuid, p_code text) returns numeric[] language sql security definer set search_path = public as $$ select coalesce(array_agg(amount order by inputs ->> 'case', amount desc), '{}') from pay_run_lines where run = p_run and person = p_person and code = p_code $$;
create function pg_temp.says(p_run text, p_person uuid, p_kind text) returns text language sql security definer set search_path = public as $$ select string_agg(case when blocking then 'STOP ' else '' end || message, ' | ') from pay_run_exceptions where run = p_run and person = p_person and kind = p_kind $$;
-- one check for one person, worked out as the run works it out; rolled into a table so each case is read by itself
create function pg_temp.run(p_person uuid, p_date date) returns text language plpgsql security definer set search_path = public as $$
declare g text := (select pay_group from payroll_people where person = p_person); r text;
begin
  delete from pay_run_lines where run in (select id from pay_runs where status = 'Draft'); delete from pay_run_exceptions; delete from pay_runs where status = 'Draft';
  insert into pay_runs (pay_group, pay_date, only_person) values (g, p_date, p_person) returning id into r;
  perform _payroll_build(r, null); return r;
end $$;
create function pg_temp.only(p_person uuid, variadic p jsonb[]) returns void language plpgsql security definer set search_path = public as $$
declare x jsonb;
begin
  delete from withholding_orders where person = p_person;
  foreach x in array p loop perform _ok(save_withholding_order(x || jsonb_build_object('person', p_person, 'starts', '2027-01-01'))); end loop;
end $$;

-- ===== the figures =====
select t_ok(_levy_exempt('2027-03-05', 'weekly', 'single', 3) = 633.66 and _levy_exempt('2027-03-05', 'biweekly', 'married_jointly', 2) = 1696.16, 'IRS Publication 1494 (2027), its own examples: $633.66 and $1,696.16');
select t_ok(_levy_exempt('2027-03-05', 'monthly', 'head_of_household', 0) = 2077.08 and _levy_exempt('2027-03-05', 'semimonthly', 'single', 0) = 691.67 and _levy_exempt('2027-03-05', 'weekly', null, 4) = 319.23, 'and its table; with no statement, married filing separately and no dependents');
select t_ok(_levy_exempt('2026-12-30', 'weekly', 'single', 3) = 615.38 and _levy_exempt('2026-12-30', 'biweekly', 'married_jointly', 2) = 1646.16 and _levy_exempt('2028-01-07', 'weekly', 'single', 0) is null, 'IRS Publication 1494 (2026): $615.38 and $1,646.16. A year not loaded gives nothing, never a guess');
select t_ok(_even_split(500, array[400, 100, 300]) = array[200.00, 100, 200.00]::numeric[] and _even_split(100, array[50, 50, 50]) = array[33.34, 33.33, 33.33]::numeric[] and _even_split(900, array[400, 100]) = array[400, 100]::numeric[] and _even_split(5, '{}') = '{}', 'Sharing evenly: a small need is met, the rest is shared, to the cent');
select t_ok(_order_due('SUPPORT', '2027-01-08') = '2027-01-12' and _order_due('SUPPORT', '2027-01-13') = '2027-01-15' and _order_due('LEVY', '2027-01-08') = '2027-01-08', 'Support is due by the second business day after payday; the rest with the pay');
select t_ok((select count(*) from payroll_order_limits l left join payroll_rate_sources s on s.id = l.source_id where s.status is distinct from 'published') = 0, 'Every limit names its source');

-- ===== who may =====
set role authenticated;
select pg_temp.me(:'TOM');
select t_ok(not t_allowed(save_withholding_order(jsonb_build_object('person', :'E1', 'kind', 'support', 'amount', 100, 'payee', 'State disbursement unit', 'starts', '2027-01-01'))) and not t_allowed(person_orders(:'E1')), 'Someone outside Payroll can''t enter or see one');
select pg_temp.me(:'PAT');
select t_ok(pg_temp.why(save_withholding_order(jsonb_build_object('person', :'E1', 'kind', 'support', 'percent', 0.2, 'payee', 'State disbursement unit', 'starts', '2027-01-01'))) like '%dollars for each check%', 'Support names dollars');
select t_ok(pg_temp.why(save_withholding_order(jsonb_build_object('person', :'E1', 'kind', 'student_loan', 'percent', 0.2, 'payee', 'Education Department', 'starts', '2027-01-01'))) like '%at most 15%%', 'A student loan order is at most 15%');
select t_ok(pg_temp.why(save_withholding_order(jsonb_build_object('person', :'E1', 'kind', 'levy', 'amount', 100, 'payee', 'United States Treasury', 'starts', '2027-01-01'))) like 'A levy takes everything over%', 'A levy has no amount');
select t_ok(pg_temp.why(save_withholding_order(jsonb_build_object('person', :'E1', 'kind', 'support', 'amount', 100, 'payee', 'State disbursement unit', 'case_no', '666-12-3456', 'starts', '2027-01-01'))) like '%Social Security number%', 'A Social Security number is not a case number');
select t_ok(not t_allowed(save_withholding_order(jsonb_build_object('person', :'PAT', 'kind', 'support', 'amount', 100, 'payee', 'State disbursement unit', 'starts', '2027-01-01'))), 'and no one enters their own');
select t_ok((person_orders(:'E1') ->> 'may_see')::boolean is false and person_orders(:'E1') -> 'orders' = 'null', 'A specialist sees how many there are, not what they say');

-- ===== support, and its limit =====
-- Eva: 2,400 less Medicare 34.80, TRS 198.00 and TRS-Care 15.60 = 2,151.60 disposable. Half is 1,075.80.
select pg_temp.only(:'E1', '{"kind":"support","amount":600,"medical":80,"arrears":70,"payee":"State disbursement unit","case_no":"A1"}');
select pg_temp.run(:'E1', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E1', 'SUPPORT') = '{750}' and pg_temp.says(:'r', :'E1', 'order_short') is null, 'Within the limit, the whole order is taken: 600 current, 80 medical and 70 past due');
reset role;
select t_ok((select explanation like '%$2,151.60%$1,075.80%158.009%Taken: $750.00%' and (inputs ->> 'due') = '2027-01-12' from pay_run_lines where run = :'r' and code = 'SUPPORT'), 'and the check says how it was worked out and when it is due');
select t_ok(not exists (select 1 from pay_run_exceptions where run = :'r' and blocking), 'Having an order never stops the run');
set role authenticated; select pg_temp.me(:'PAT');
select pg_temp.only(:'E1', '{"kind":"support","amount":700,"arrears":200,"payee":"State disbursement unit","case_no":"A1"}', '{"kind":"support","amount":300,"arrears":100,"payee":"State disbursement unit","case_no":"B2"}');
select pg_temp.run(:'E1', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E1', 'SUPPORT') = '{737.90,337.90}' and pg_temp.says(:'r', :'E1', 'order_short') like '%$1,300.00%$1,075.80%$224.20 is not taken%', 'Two orders over half: each one''s current support first (700 and 300), then the 75.80 left shared evenly on past due (158.207)');
select pg_temp.only(:'E1', '{"kind":"support","amount":1000,"payee":"State disbursement unit","case_no":"A1"}', '{"kind":"support","amount":400,"payee":"State disbursement unit","case_no":"B2"}');
select pg_temp.run(:'E1', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E1', 'SUPPORT') = '{675.80,400}', 'Current support alone over the limit: equal amounts until the smaller one is met, the rest to the other');

-- health cover comes off before the half is measured, and a code nobody has described stops the run only when it matters
reset role;
insert into person_deductions (person, code, amount, starts) values (:'E1', 'HEALTH', 151.60, '2027-01-01');
set role authenticated; select pg_temp.me(:'PAT');
select pg_temp.run(:'E1', '2027-01-08') as r \gset
select t_ok(pg_temp.says(:'r', :'E1', 'order_gap') like 'STOP The limit on their support order depends on HEALTH%', 'The limit turns on a code nobody has described: the run stops and names it');
reset role; update deduction_codes set order_counts = 'health' where code = 'HEALTH'; set role authenticated;
select pg_temp.run(:'E1', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E1', 'SUPPORT') = '{600,400}' and pg_temp.says(:'r', :'E1', 'order_gap') is null, 'Described as health cover: half of 2,000');

-- ===== support plus another order: the cap =====
-- Student loan behind support: 25% of 2,000 (after health cover) is 500, and support already took more, so nothing is left for it.
select pg_temp.only(:'E1', '{"kind":"support","amount":600,"payee":"State disbursement unit","case_no":"A1"}', '{"kind":"student_loan","payee":"Education Department","received_on":"2027-01-02"}');
select pg_temp.run(:'E1', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E1', 'SUPPORT') = '{600}' and pg_temp.took(:'r', :'E1', 'STULOAN') = '{}' and pg_temp.says(:'r', :'E1', 'order_short') like 'Student loan%asks for $300.00%leaves $0.00%', 'Support of 600 is past 25%, so a student loan order takes nothing (34 CFR 34.20)');
select pg_temp.only(:'E1', '{"kind":"support","amount":350,"payee":"State disbursement unit","case_no":"A1"}', '{"kind":"student_loan","payee":"Education Department","received_on":"2027-01-02"}');
select pg_temp.run(:'E1', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E1', 'STULOAN') = '{150}', 'Support of 350 leaves 150 of the 500');
select pg_temp.only(:'E1', '{"kind":"student_loan","payee":"Education Department","received_on":"2027-01-02"}');
select pg_temp.run(:'E1', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E1', 'STULOAN') = '{300}', 'Alone, 15% of 2,000');

-- DOL Fact Sheet 30: weekly disposable earnings of 370 with 140 of support leave nothing for a consumer debt; 233 leaves 15.50.
reset role;
create function pg_temp.pay(p_person uuid, p_net numeric) returns void language sql security definer set search_path = public as $$ update payroll_people set check_amount = round(p_net / (1 - 0.0145), 2) where person = p_person $$;
set role authenticated; select pg_temp.me(:'PAT');
select pg_temp.pay(:'E2', 370);
select pg_temp.only(:'E2', '{"kind":"support","amount":140,"payee":"State disbursement unit"}', '{"kind":"other","amount":200,"payee":"A creditor","received_on":"2027-01-02"}');
select pg_temp.run(:'E2', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E2', 'SUPPORT') = '{140}' and pg_temp.took(:'r', :'E2', 'ORDER') = '{}', 'Labor''s example: 370 a week, 140 of support, 25% is 92.50, so the other debt gets nothing');
select pg_temp.pay(:'E2', 233);
select pg_temp.only(:'E2', '{"kind":"other","amount":200,"payee":"A creditor","received_on":"2027-01-02"}');
select pg_temp.run(:'E2', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E2', 'ORDER') = '{15.50}', 'Labor''s example: 233 a week is 15.50 over 217.50');
select pg_temp.pay(:'E2', 368);
select pg_temp.run(:'E2', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E2', 'ORDER') = '{92}', 'Labor''s example: 25% of 368 is 92');

-- ===== a levy =====
select pg_temp.pay(:'E2', 900);
select pg_temp.only(:'E2', '{"kind":"levy","payee":"United States Treasury","received_on":"2027-01-02","levy_status":"single","levy_dependents":3}');
select pg_temp.run(:'E2', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E2', 'LEVY') = array[900 - 633.66]::numeric[], 'A levy leaves 633.66 a week, single with three dependents, and takes the rest');
select pg_temp.only(:'E2', '{"kind":"levy","payee":"United States Treasury","received_on":"2027-01-02"}');
select pg_temp.run(:'E2', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E2', 'LEVY') = array[900 - 319.23]::numeric[], 'No statement: it leaves 319.23');
select pg_temp.only(:'E2', '{"kind":"levy","payee":"United States Treasury","received_on":"2027-01-02"}', '{"kind":"support","amount":300,"payee":"State disbursement unit","issued_on":"2025-05-01"}');
select pg_temp.run(:'E2', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E2', 'SUPPORT') = '{300}' and pg_temp.took(:'r', :'E2', 'LEVY') = array[900 - 300 - 319.23]::numeric[], 'A support judgment from before the levy comes first');
select pg_temp.only(:'E2', '{"kind":"levy","payee":"United States Treasury","received_on":"2027-01-02"}', '{"kind":"support","amount":300,"payee":"State disbursement unit","issued_on":"2027-01-03"}');
select pg_temp.run(:'E2', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E2', 'LEVY') = array[900 - 319.23]::numeric[] and pg_temp.took(:'r', :'E2', 'SUPPORT') = '{300}', 'One from after it comes second, out of what the levy leaves');
select pg_temp.only(:'E2', '{"kind":"levy","payee":"United States Treasury"}', '{"kind":"support","amount":300,"payee":"State disbursement unit"}');
select pg_temp.run(:'E2', '2027-01-08') as r \gset
select t_ok(pg_temp.says(:'r', :'E2', 'order_gap') like 'STOP%add the date on the support order%', 'Without the dates that rank them, the run stops and asks for them');

-- ===== bankruptcy =====
select pg_temp.only(:'E2', '{"kind":"bankruptcy","amount":400,"payee":"Chapter 13 trustee"}', '{"kind":"support","amount":300,"payee":"State disbursement unit"}', '{"kind":"levy","payee":"United States Treasury","received_on":"2027-01-02"}');
reset role; update withholding_orders set issued_on = '2025-01-01' where person = :'E2' and kind = 'support'; set role authenticated;
select pg_temp.run(:'E2', '2027-01-08') as r \gset
select t_ok(pg_temp.took(:'r', :'E2', 'SUPPORT') = '{300}' and pg_temp.took(:'r', :'E2', 'BANKRUPT') = '{400}' and pg_temp.took(:'r', :'E2', 'LEVY') = '{}' and pg_temp.says(:'r', :'E2', 'order_stayed') like 'Tax levy%Ask the trustee%',
            'Support, then the chapter 13 order in full, past 25%; the levy waits, and the run says to ask');

-- ===== paid off, ended, and a voided check =====
reset role;
delete from withholding_orders; delete from person_deductions; update payroll_people set check_amount = 2400 where person = :'E1';
delete from payroll_people where person = :'E2';
set role authenticated; select pg_temp.me(:'PAT');
select save_withholding_order(jsonb_build_object('person', :'E1', 'kind', 'other', 'amount', 100, 'balance', 150, 'payee', 'A creditor', 'received_on', '2027-01-02', 'starts', '2027-01-01')) ->> 'id' as oid \gset
select draft_pay_run('BI', '2027-01-08') ->> 'id' as r1 \gset
select t_ok(t_allowed(submit_pay_run(:'r1')), 'A run with an order in it goes on its way');
select pg_temp.me(:'PAM'); select t_ok(t_allowed(approve_pay_run(:'r1')), 'is approved'); select pg_temp.me(:'PAD'); select t_ok(t_allowed(release_pay_run(:'r1')), 'and released');
reset role;
select t_ok((select payee = 'A creditor' and amount = 100 and status = 'Open' from payroll_liabilities where run = :'r1' and code = 'ORDER'), 'What was taken is owed to whoever the order names');
select t_ok((select deductions @> '[{"code": "ORDER", "name": "Other order"}]' from pay_stubs where person = :'E1' order by pay_date desc limit 1), 'and has a name on the stub, not a code');
set role authenticated; select pg_temp.me(:'PAT');
select draft_pay_run('BI', '2027-01-22') ->> 'id' as r2 \gset
select t_ok(pg_temp.took(:'r2', :'E1', 'ORDER') = '{50}' and pg_temp.says(:'r2', :'E1', 'order_last') like 'This check pays off%', 'The last check takes only what is left');
select submit_pay_run(:'r2'); select pg_temp.me(:'PAM'); select approve_pay_run(:'r2'); select pg_temp.me(:'PAD'); select t_ok(t_allowed(release_pay_run(:'r2')), 'Released');
select pg_temp.me(:'PAM');
select t_ok(person_orders(:'E1') #>> '{orders,0,end_reason}' = 'Paid in full' and (person_orders(:'E1') #>> '{orders,0,taken}')::numeric = 150, 'and the order ends by itself');
select t_ok(t_allowed(void_paycheck((select id from paychecks where run = :'r2' and person = :'E1'), 'Wrong account')), 'That check is voided');
select t_ok(person_orders(:'E1') #>> '{orders,0,ended_on}' is null and (person_orders(:'E1') #>> '{orders,0,taken}')::numeric = 100, 'so 50 is still owed and the order is open again');
select t_ok(pg_temp.why(end_withholding_order(:'oid', '')) like 'Say why%' and t_allowed(end_withholding_order(:'oid', 'The creditor sent a release dated Jan 25.')) and not t_allowed(end_withholding_order(:'oid', 'Once more')), 'Payroll ends it, with the reason, once');
select pg_temp.me(:'PAT');
select draft_pay_run('BI', '2027-02-05') ->> 'id' as r3 \gset
select t_ok(pg_temp.took(:'r3', :'E1', 'ORDER') = '{}', 'and later runs leave it alone');

-- ===== a real district =====
select pg_temp.only(:'E1', '{"kind":"support","amount":600,"payee":"State disbursement unit"}');
reset role; update organizations set kind = 'district' where id = current_org(); update settings set value = 'true' where key = 'payroll_order_rules'; set role authenticated;
select draft_pay_run('BI', '2027-02-05') ->> 'id' as r3 \gset
select t_ok(pg_temp.took(:'r3', :'E1', 'SUPPORT') = '{}' and pg_temp.says(:'r3', :'E1', 'order_not_taken') like 'Child support order on file is NOT taken%until counsel%', 'In a real district it is kept, not taken, and every check says so without stopping the run');
reset role;
