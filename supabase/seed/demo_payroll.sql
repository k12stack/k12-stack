-- Demo district: Payroll (Wave 1, PY-01 to PY-11). Synthetic only; never run in a real district.
-- Run after demo_hiring.sql and demo_comms.sql. No bank or Social Security number appears here or anywhere in payroll
-- (decision 0003, G4): a deposit election is a bank name and four digits.
-- Shows: Payroll catching up from HR's events (who is paid, at what check amount, from which account), two pay groups,
-- a deduction code whose tax meaning is still unset, a deposit election, and a draft run whose blocking exceptions say
-- "Pause and confirm" because the IRS and TRS tables (P-01, P-03) are not supplied. Nothing can be approved or released
-- until they are, which is the point of the demo.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'db000000-0000-0000-0000-000000000001';
  mgr uuid := 'db000000-0000-0000-0000-000000000002';
  spec uuid := 'db000000-0000-0000-0000-000000000003';
  r text; someone uuid;
begin
  perform set_config('k12.org', t::text, true);
  insert into org_units (id, name, kind, reports_to, org_id)
    values ('payroll', 'Payroll', 'department', coalesce((select reports_to from org_units where org_id = t and id = 'accounts_payable'), 'cfo'), t)
    on conflict do nothing;
  insert into department_stacks (department_id, stack_id, org_id) values ('payroll', 'payroll', t) on conflict do nothing;
  insert into org_stacks (org_id, stack_id) values (t, 'payroll') on conflict do nothing;
  insert into people (id, full_name, title, level, email, demo, org_id) values
    (dir, 'Avery Brooks', 'Director of Payroll', 3, 'avery.brooks@demo.example', true, t),
    (mgr, 'Riley Chen', 'Payroll Manager', 2, 'riley.chen@demo.example', true, t),
    (spec, 'Sam Ortiz', 'Payroll Specialist', 2, 'sam.ortiz@demo.example', true, t)
  on conflict (id) do nothing;
  update org_units set head_person = dir where org_id = t and id = 'payroll';
  insert into role_assignments (person_id, department_id, role, org_id) values
    (dir, 'payroll', 'Director', t), (mgr, 'payroll', 'Manager', t), (spec, 'payroll', 'Specialist', t)
  on conflict (person_id, department_id) do nothing;
  update authority_rules set department = 'payroll' where org_id = t and action like 'payroll.%';

  if exists (select 1 from pay_groups where org_id = t) then return; end if;

  -- Payroll learns who it pays from HR's events, never from HR's tables
  perform _payroll_catch_up();

  insert into pay_groups (id, name, frequency, pay_type, org_id) values
    ('MONTHLY', 'Monthly salaried', 'monthly', 'Salaried', t), ('HOURLY', 'Hourly, every two weeks', 'biweekly', 'Hourly', t);
  update payroll_people set pay_group = case when pay_type = 'Hourly' then 'HOURLY' else 'MONTHLY' end where org_id = t;
  insert into deduction_codes (code, name, side, annual_limit, org_id) values ('DENTAL', 'Dental plan', 'employee', null, t);
  select person into someone from payroll_people where org_id = t and pay_group = 'MONTHLY' order by person limit 1;
  if someone is not null then
    insert into person_deductions (person, code, amount, starts, org_id) values (someone, 'DENTAL', 24.50, date '2026-09-01', t);
    insert into deposit_elections (person, effective, bank_name, last4, entered_by, org_id) values (someone, date '2026-09-01', 'Demo Community Bank', '4417', spec, t);
  end if;

  insert into pay_runs (pay_group, pay_date, drafted_by, org_id) values ('MONTHLY', (date_trunc('month', current_date) + interval '1 month - 1 day')::date, spec, t)
    returning id into r;
  perform _payroll_build(r);
end $seed$;
