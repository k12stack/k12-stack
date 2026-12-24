-- Pay that is approved early, pay earned and not yet paid, and figures that tie (0603). People and pay are made up.
-- fixture: shared (accounts INST, fund 199, and T1, fund 211)
\set CORA '00000000-0000-0000-0000-000000000003'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set PAD  '00000000-0000-0000-0000-0000000000e3'
\set SALLY '00000000-0000-0000-0000-0000000000e4'
\set HANK  '00000000-0000-0000-0000-0000000000e5'
\set W1   '00000000-0000-0000-0000-0000000000f1'
\set W2   '00000000-0000-0000-0000-0000000000f2'
\set W3   '00000000-0000-0000-0000-0000000000f3'
\set W4   '00000000-0000-0000-0000-0000000000f4'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'PAD'), (:'SALLY'), (:'HANK');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'),
  (:'PAD', :'PAD', 'Pia Dunn', 'Director of Payroll', 3, 'P-3'),
  (:'SALLY', :'SALLY', 'Sally Hart', 'Counselor', 1, 'E-1'), (:'HANK', :'HANK', 'Hank Cruz', 'Aide', 1, 'E-2');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist'), (:'PAD', 'payroll', 'Director');
update authority_rules set department = 'payroll' where action like 'payroll.%';
update earning_codes set federal_taxable = true, trs_creditable = true;
update settings set value = '"not_participating"' where key = 'payroll_social_security';
update settings set value = 'true' where key = 'payroll_release_enabled';
select t_rec('account_code', 'INST') as inst, t_rec('account_code', 'T1') as t1 \gset

create or replace function pg_temp.week(ts uuid, who uuid, wk date, lines jsonb) returns bigint language sql as $$
  select _publish('people.timesheet.approved', jsonb_build_object('timesheet', ts, 'person', who, 'week_start', wk, 'week_end', wk + 6, 'lines', lines), null) $$;
create or replace function pg_temp.line(acct uuid, reg numeric, rate numeric, ot numeric default 0, otr numeric default null, ttl text default 'Regular work', cd text default 'REG', prem boolean default false, beyond boolean default false)
returns jsonb language sql as $$ select jsonb_build_object('account', acct, 'regular_hours', reg, 'regular_rate', rate, 'overtime_hours', ot, 'overtime_rate', coalesce(otr, rate * 1.5), 'title', ttl, 'code', cd, 'premium', prem, 'beyond_salary', beyond) $$;
select _publish('people.employee.hired', jsonb_build_object('person', :'SALLY', 'employee_id', 'E-1', 'starts', '2026-08-01', 'pay_type', 'Salaried', 'account', :'inst'), null);
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'SALLY', 'employee_id', 'E-1', 'pay_type', 'Salaried', 'check_amount', 5000, 'checks', 12, 'last_check', 5000, 'daily_rate', 270, 'first_check', '2026-09-30', 'effective', '2026-09-01', 'contract_amount', 60000, 'calendar', '10MO', 'school_year', '2026-2027', 'account', :'inst'), null);
select _publish('people.employee.hired', jsonb_build_object('person', :'HANK', 'employee_id', 'E-2', 'starts', '2026-08-01', 'pay_type', 'Hourly', 'account', :'inst'), null);
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'HANK', 'employee_id', 'E-2', 'pay_type', 'Hourly', 'hourly_rate', 20, 'first_check', '2026-09-30', 'account', :'inst'), null);
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select save_pay_group('MONTHLY', 'Monthly', 'monthly', 'Salaried');
select assign_pay_group(p, 'MONTHLY') from unnest(array[:'SALLY', :'HANK']::uuid[]) p;
select set_trs_membership(p, true) from unnest(array[:'SALLY', :'HANK']::uuid[]) p;
reset role;


create or replace function pg_temp.who(p uuid) returns void language plpgsql as $$ begin perform set_config('request.jwt.claim.sub', p::text, false); end $$;
create or replace function pg_temp.pay(d date, p1 uuid, p2 uuid) returns text language plpgsql as $$
declare r text; x jsonb;
begin
  perform pg_temp.who(p1); r := draft_pay_run('MONTHLY', d) ->> 'id'; x := submit_pay_run(r);
  perform pg_temp.who(p2); x := approve_pay_run(r); x := release_pay_run(r);
  if not (x ->> 'allowed')::boolean then raise exception 'not released: %', x; end if;
  return r;
end $$;

-- 100 working days from September 1; the contract pays 12 checks of $5,000
select _publish('people.calendar.saved', jsonb_build_object('code', '10MO', 'school_year', '2026-2027', 'contract_days', 100,
  'workdays', (select jsonb_agg(d::date) from generate_series(date '2026-09-01', date '2026-12-09', interval '1 day') d)), null);
select t_ok((select cardinality(days) = 100 from payroll_calendars where code = '10MO'), 'Payroll keeps the days HR''s calendar works');
set role authenticated;
select pg_temp.pay('2026-09-30', :'PAT', :'PAM') as r1 \gset
select pg_temp.pay('2026-10-31', :'PAT', :'PAM') as r2 \gset
reset role;

-- ===== A raise approved early =====
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'SALLY', 'employee_id', 'E-1', 'pay_type', 'Salaried', 'effective', current_date + 40, 'check_amount', 5500, 'checks', 12, 'last_check', 5500, 'daily_rate', 300,
  'contract_amount', 66000, 'calendar', '10MO', 'school_year', '2027-2028', 'first_check', current_date + 60, 'account', :'inst'), null);
select t_ok((select check_amount = 5000 and school_year = '2026-2027' from payroll_people where person = :'SALLY'), 'Next year''s pay does not replace this year''s before it starts');
set role authenticated;
select pg_temp.who(:'PAT');
select draft_pay_run('MONTHLY', current_date + 30) ->> 'id' as early \gset
select t_ok((select amount = 5000 from pay_run_lines where run = :'early' and person = :'SALLY' and code = 'REG'), 'Until then the pay in effect goes on, and nobody is left out');
select draft_pay_run('MONTHLY', current_date + 60) ->> 'id' as late \gset
select t_ok((select amount = 5500 from pay_run_lines where run = :'late' and person = :'SALLY' and code = 'REG'), 'The first run on or after its first payday uses the new pay');
select t_ok((select check_amount = 5000 from payroll_people where person = :'SALLY'), 'Drafting changes nobody''s pay');
select pg_temp.pay((current_date + 60)::date, :'PAT', :'PAM') as r3 \gset
reset role;
select t_ok((select check_amount = 5500 and trace is not null from payroll_people where person = :'SALLY') and not exists (select 1 from payroll_next_pay), 'Once it is paid, it is their pay');
-- put this year's back for the rest of the file
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'SALLY', 'employee_id', 'E-1', 'pay_type', 'Salaried', 'check_amount', 5000, 'checks', 12, 'last_check', 5000, 'daily_rate', 600, 'effective', '2026-09-01',
  'contract_amount', 60000, 'calendar', '10MO', 'school_year', '2026-2027', 'first_check', '2026-09-30', 'account', :'inst'), null);

-- ===== Earned and not yet paid =====
set role authenticated;
select pg_temp.who(:'PAT');
select summer_pay_owed('2026-10-31') as s \gset
-- 61 of 100 days is $36,600; two checks paid $10,000
select t_ok((:'s'::jsonb ->> 'pay')::numeric = 26600 and (:'s'::jsonb ->> 'people')::int = 1 and :'s'::jsonb -> 'staff' -> 0 ->> 'name' = 'Sally Hart', '61 of 100 days are worked, so $26,600.00 is earned and not yet paid');
select t_ok((:'s'::jsonb ->> 'share')::numeric > 26600 * 0.0145 and (:'s'::jsonb ->> 'share')::numeric < 26600 * 0.2, 'The district''s share is estimated at the rate on the last check');
select t_ok(not t_allowed(draft_summer_pay('2026-10-31')), 'Payroll does not write in the ledger');
select pg_temp.who(:'CORA');
select draft_summer_pay('2026-10-31') as e \gset
select t_ok(t_allowed(:'e'::jsonb) and (:'e'::jsonb ->> 'balanced')::boolean, 'Finance drafts the entry, and the one that takes it back');
select t_ok((select sum(l.debit) = 26600 + (:'s'::jsonb ->> 'share')::numeric from journal_lines l where l.entry = :'e'::jsonb ->> 'id'), 'It charges the pay and the district''s share');
select t_ok((select count(*) = 0 from (select account, sum(debit - credit) from journal_lines where entry in (:'e'::jsonb ->> 'id', :'e'::jsonb ->> 'back') group by 1 having sum(debit - credit) <> 0) x)
        and (select entry_date = '2026-11-01' from journal_entries where id = :'e'::jsonb ->> 'back'), 'The next day''s entry takes back exactly that');
select t_ok((select count(*) = 2 and bool_and(status = 'Draft') from journal_entries where id in (:'e'::jsonb ->> 'id', :'e'::jsonb ->> 'back')), 'Both wait for someone else to post them');
select t_ok(not t_allowed(draft_summer_pay('2026-10-31')), 'It is not drafted twice');
select pg_temp.who('00000000-0000-0000-0000-000000000013');
select t_ok((summer_pay_owed('2026-10-31') -> 'staff') = '[]' and jsonb_array_length(summer_pay_owed('2026-10-31') -> 'accounts') = 1, 'Finance sees the accounts, not who is owed');

-- ===== Figures that tie =====
select pg_temp.who(:'PAT');
select payroll_check_figures('2026-09-01', '2026-10-31') as f \gset
select t_ok((select bool_and((x ->> 'difference')::numeric = 0) and count(*) = 5 from jsonb_array_elements(:'f'::jsonb -> 'ties') x) and (:'f'::jsonb -> 'ties' -> 0 ->> 'payroll')::numeric > 10000, 'Checks, what is owed and the books agree');
select t_ok((select (x ->> 'wage')::numeric = 10000 and (x ->> 'tax')::numeric = (x ->> 'expected')::numeric from jsonb_array_elements(:'f'::jsonb -> 'federal') x where x ->> 'name' like 'Medicare%'), 'Medicare wages and tax agree with the rate');
select t_ok((w2_check(2026, 'sally') -> 'people' -> 0 ->> 'wages')::numeric = 10000 - (w2_check(2026) -> 'sums' ->> 'trs')::numeric and (w2_check(2026) -> 'people' -> 0 ->> 'med_wages')::numeric = 10000,
  'TRS comes out of the wages for income tax, not the wages for Medicare');
select id as ck from paychecks where run = :'r2' and person = :'SALLY' \gset
select pg_temp.who(:'PAD');
select t_ok(t_allowed(void_paycheck(:'ck', 'Made out to the wrong name')), 'A check is voided');
select pg_temp.who(:'PAT');
select t_ok((select bool_and((x ->> 'difference')::numeric = 0) from jsonb_array_elements(payroll_check_figures('2026-09-01', '2026-10-31') -> 'ties') x) and (w2_check(2026) -> 'sums' ->> 'gross')::numeric = 5000, 'They still agree after a void, and the voided check is out');
select pg_temp.who(:'SALLY');
select t_ok(not t_allowed(summer_pay_owed('2026-10-31')) and not t_allowed(payroll_check_figures('2026-09-01', '2026-10-31')) and not t_allowed(w2_check(2026)), 'Someone outside Payroll and Finance sees none of it');
