-- Demo district: Payroll (Wave 1, PY-01 to PY-11). Synthetic only; never run in a real district.
-- Run after demo_hiring.sql and demo_comms.sql. No bank or Social Security number appears here or anywhere in payroll
-- (decision 0003, G4): a deposit election is a bank name and four digits.
-- Shows: Payroll catching up from HR's events (who is paid, at what check amount, from which account), two pay groups,
-- a deduction code, a deposit election, and a monthly run the Specialist drafted and submitted, waiting for the Payroll
-- Manager to approve and release it.
-- Tax and TRS rates are not seeded here: migration 0257 loads the official ones for every district alike (IRS Pub 15-T
-- and Pub 15, SSA, TRS of Texas), each with its source in payroll_rate_sources. What the demo answers for itself is the
-- district's own setup: what each code counts toward, that it does not take part in Social Security, and that the
-- salaried group's people are TRS members. The hourly group is left with one thing to fix (nobody has said whether its
-- people are TRS members), so a draft there still shows a run that is blocked.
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

  -- The demo logins come before the early return below. demo.sql clears every login it does not list each time the
  -- demo is loaded, so a login added only on the first load would be gone after the second. Three logins, because no
  -- one approves their own work: whoever drafts a run cannot approve or release it, and whoever released a paycheck
  -- cannot void it.
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('pay_manager', 'Business and Finance Stack',
     'Approves and releases pay runs others drafted, approves one-time adjustments, and voids a paycheck someone else released.', mgr, 30, 'business_office', 'Payroll Manager', false),
    ('pay_specialist', 'Business and Finance Stack',
     'Drafts and submits pay runs, enters adjustments, deductions and deposit elections. Someone else approves.', spec, 31, 'business_office', 'Payroll Specialist', false),
    ('pay_director', 'Business and Finance Stack',
     'Everything the Payroll Manager does. Use it as the second person: void a paycheck the Manager released.', dir, 32, 'business_office', 'Director of Payroll', false)
  on conflict (key) do nothing;

  if not exists (select 1 from pay_groups where org_id = t) then
    -- Payroll learns who it pays from HR's events, never from HR's tables
    perform _payroll_catch_up();

    insert into pay_groups (id, name, frequency, pay_type, org_id) values
      ('SALARIED', 'Salaried, twice a month', 'semimonthly', 'Salaried', t), ('HOURLY', 'Hourly, every two weeks', 'biweekly', 'Hourly', t);
    update payroll_people set pay_group = case when pay_type = 'Hourly' then 'HOURLY' else 'SALARIED' end where org_id = t;
    insert into deduction_codes (code, name, side, annual_limit, org_id) values ('DENTAL', 'Dental plan', 'employee', null, t);
    select person into someone from payroll_people where org_id = t and pay_group = 'SALARIED' order by person limit 1;
    if someone is not null then
      insert into person_deductions (person, code, amount, starts, org_id) values (someone, 'DENTAL', 24.50, date '2026-09-01', t);
      insert into deposit_elections (person, effective, bank_name, last4, entered_by, org_id) values (someone, date '2026-09-01', 'Demo Community Bank', '4417', spec, t);
    end if;

    insert into pay_runs (pay_group, pay_date, drafted_by, org_id) values ('SALARIED', (date_trunc('month', current_date) + interval '1 month - 1 day')::date, spec, t);
  end if;

  -- Until 0324 the demo paid its salaried staff once a month while HR's calendars divide a salary into 24 checks, which
  -- paid half the year's pay. A demo loaded before then is moved to the schedule HR set, and its waiting run is built again.
  if exists (select 1 from pay_groups where org_id = t and id = 'MONTHLY') then
    insert into pay_groups (id, name, frequency, pay_type, org_id) values ('SALARIED', 'Salaried, twice a month', 'semimonthly', 'Salaried', t) on conflict (org_id, id) do nothing;
    update payroll_people set pay_group = 'SALARIED' where org_id = t and pay_group = 'MONTHLY';
    update pay_runs set pay_group = 'SALARIED', status = 'Draft', approved_by = null, approved_at = null where org_id = t and pay_group = 'MONTHLY' and status <> 'Released';
    delete from pay_groups g where org_id = t and id = 'MONTHLY' and not exists (select 1 from pay_runs r where r.org_id = t and r.pay_group = 'MONTHLY');
  end if;

  -- ---------------------------------------------------------------- the district's answers and a run waiting for the Manager
  -- Everything from here runs on every load and changes only what is still unset.
  -- What each code counts toward, and whether the district takes part in Social Security: the demo district's own
  -- answers. A real district answers these for itself (PY-03); they are its setup, not published rates.
  update earning_codes set federal_taxable = coalesce(federal_taxable, true), trs_creditable = coalesce(trs_creditable, true) where org_id = t;
  update deduction_codes set reduces_federal = coalesce(reduces_federal, false), reduces_medicare = coalesce(reduces_medicare, reduces_federal, false), reduces_trs = coalesce(reduces_trs, false),
    order_counts = coalesce(order_counts, case when code in ('DENTAL', 'HEALTH', 'VISION') then 'health' else 'no' end) where org_id = t;
  update settings set value = '"not_participating"' where org_id = t and key = 'payroll_social_security' and value = '"unknown"';
  -- The salaried group's people are marked TRS members. The hourly group's are left unknown on purpose.
  update payroll_people set trs_eligible = true where org_id = t and pay_group = 'SALARIED' and trs_eligible is null;

  -- Two W-4s and one child support order, all made up, so the first run shows what each does to a check (0860, 0861)
  if not exists (select 1 from tax_elections where org_id = t) and not exists (select 1 from withholding_orders where org_id = t) then
    insert into tax_elections (person, effective, form, how, signed_on, entered_by, org_id)
      select z.person, date_trunc('month', current_date)::date, case z.n when 3 then '{"form_year": "2026", "filing_status": "married_jointly", "step3_amount": 4400}'::jsonb else '{"form_year": "2026", "filing_status": "head_of_household", "step4c_extra": 25}'::jsonb end, 'paper', date_trunc('month', current_date)::date, spec, t
        from (select person, row_number() over (order by person) as n from payroll_people where org_id = t and pay_group = 'SALARIED' and status = 'Active') z where z.n in (3, 4);
    insert into withholding_orders (person, kind, amount, medical, payee, case_no, issued_on, received_on, starts, entered_by, org_id)
      select z.person, 'support', 210, 40, 'Texas Child Support Disbursement Unit (demo)', 'DEMO-0117', date_trunc('month', current_date)::date - 20, date_trunc('month', current_date)::date - 12, date_trunc('month', current_date)::date, mgr, t
        from (select person, row_number() over (order by person) as n from payroll_people where org_id = t and pay_group = 'SALARIED' and status = 'Active') z where z.n = 5;
  end if;

  -- The Specialist's draft is built again on the official rates and submitted, so the Manager has a run to
  -- approve and release. Only that first run, and only while nothing blocks it.
  select id into r from pay_runs where org_id = t and pay_group = 'SALARIED' and drafted_by = spec order by drafted_at, id limit 1;
  if r is not null and (select status from pay_runs where id = r) = 'Draft' then
    perform _payroll_build(r);
    if not exists (select 1 from pay_run_exceptions where org_id = t and run = r and blocking) then
      update pay_runs set status = 'Submitted' where id = r;
    end if;
  end if;
  -- One adjustment the Specialist entered, waiting for the Manager. Once approved it is paid in the next run drafted.
  if not exists (select 1 from pay_adjustments where org_id = t) then
    select person into someone from payroll_people where org_id = t and pay_group = 'SALARIED' and status = 'Active' order by person offset 1 limit 1;
    if someone is not null then
      insert into pay_adjustments (person, code, amount, note, entered_by, org_id)
        values (someone, 'ADJ', 150.00, 'Stipend for covering a duty, missed on the last check', spec, t);
    end if;
  end if;
end $seed$;
