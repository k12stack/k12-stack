-- Demo district: Payroll (Wave 1, PY-01 to PY-11). Synthetic only; never run in a real district.
-- Run after demo_hiring.sql and demo_comms.sql. No bank or Social Security number appears here or anywhere in payroll
-- (decision 0003, G4): a deposit election is a bank name and four digits.
-- Shows: Payroll catching up from HR's events (who is paid, at what check amount, from which account), two pay groups,
-- a deduction code, a deposit election, and a monthly run the Specialist drafted and submitted, waiting for the Payroll
-- Manager to approve and release it.
-- The IRS and TRS tables (P-01, P-03) are still not supplied. So that the Manager's steps can be tried, the demo loads
-- made-up practice rates (migration 0254): marked as samples, source 'DEMO', not law, and read only by a demo or a
-- sandbox. A real district reads none of them and still says "Pause and confirm". The hourly group is left with one
-- thing to fix (nobody has said whether its people are TRS members), so a draft there still shows a run that is blocked.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'db000000-0000-0000-0000-000000000001';
  mgr uuid := 'db000000-0000-0000-0000-000000000002';
  spec uuid := 'db000000-0000-0000-0000-000000000003';
  r text; someone uuid; y int;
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
      ('MONTHLY', 'Monthly salaried', 'monthly', 'Salaried', t), ('HOURLY', 'Hourly, every two weeks', 'biweekly', 'Hourly', t);
    update payroll_people set pay_group = case when pay_type = 'Hourly' then 'HOURLY' else 'MONTHLY' end where org_id = t;
    insert into deduction_codes (code, name, side, annual_limit, org_id) values ('DENTAL', 'Dental plan', 'employee', null, t);
    select person into someone from payroll_people where org_id = t and pay_group = 'MONTHLY' order by person limit 1;
    if someone is not null then
      insert into person_deductions (person, code, amount, starts, org_id) values (someone, 'DENTAL', 24.50, date '2026-09-01', t);
      insert into deposit_elections (person, effective, bank_name, last4, entered_by, org_id) values (someone, date '2026-09-01', 'Demo Community Bank', '4417', spec, t);
    end if;

    insert into pay_runs (pay_group, pay_date, drafted_by, org_id) values ('MONTHLY', (date_trunc('month', current_date) + interval '1 month - 1 day')::date, spec, t);
  end if;

  -- ---------------------------------------------------------------- practice rates and a run waiting for the Manager
  -- Everything from here runs on every load and changes only what is still unset, so a demo loaded before the
  -- practice rates existed gets them too.
  --
  -- MADE-UP PRACTICE FIGURES. NOT LAW. They are round numbers chosen so a run can be walked, and they are not taken
  -- from IRS Publication 15-T, Publication 15 or any TRS table. Marked `sample`, source 'DEMO', no verified date.
  -- Federal withholding here is nothing up to a floor, then 10 percent, then 15 percent, the same for every filing
  -- status. A real row for the same year is never replaced.
  for y in extract(year from current_date)::int - 1 .. extract(year from current_date)::int + 1 loop
    insert into tax_tables (tax_year, kind, frequency, filing_status, rows, source_id, source_ref, verified, sample) values
      (y, 'federal_withholding', 'monthly', 'any',
       '[{"over": 0, "base": 0, "rate": 0}, {"over": 1000, "base": 0, "rate": 0.10}, {"over": 4000, "base": 300, "rate": 0.15}]',
       'DEMO', 'made-up practice figures, not law', null, true),
      (y, 'federal_withholding', 'biweekly', 'any',
       '[{"over": 0, "base": 0, "rate": 0}, {"over": 500, "base": 0, "rate": 0.10}, {"over": 2000, "base": 150, "rate": 0.15}]',
       'DEMO', 'made-up practice figures, not law', null, true),
      (y, 'fica', 'any', 'any', '{"ss_rate": 0.05, "ss_wage_base": 1000000, "medicare_rate": 0.01}',
       'DEMO', 'made-up practice figures, not law', null, true)
    on conflict do nothing;
    insert into trs_rates (school_year, member_rate, employer_rate, source_id, source_ref, verified, sample) values
      ((y - 1) || '-' || right(y::text, 2), 0.08, 0.02, 'DEMO', 'made-up practice figures, not law', null, true),
      (y || '-' || right((y + 1)::text, 2), 0.08, 0.02, 'DEMO', 'made-up practice figures, not law', null, true)
    on conflict do nothing;
  end loop;
  -- What each code counts toward, and whether the district takes part in Social Security: practice answers for the
  -- demo district only. A real district's stay unset until P-01 and P-03 are supplied (PY-03).
  update earning_codes set federal_taxable = coalesce(federal_taxable, true), trs_creditable = coalesce(trs_creditable, true) where org_id = t;
  update deduction_codes set reduces_federal = coalesce(reduces_federal, false), reduces_trs = coalesce(reduces_trs, false) where org_id = t;
  update settings set value = '"not_participating"' where org_id = t and key = 'payroll_social_security' and value = '"unknown"';
  -- The salaried group's people are marked TRS members. The hourly group's are left unknown on purpose.
  update payroll_people set trs_eligible = true where org_id = t and pay_group = 'MONTHLY' and trs_eligible is null;

  -- The Specialist's monthly draft is built again on the practice rates and submitted, so the Manager has a run to
  -- approve and release. Only that first run, and only while nothing blocks it.
  select id into r from pay_runs where org_id = t and pay_group = 'MONTHLY' and drafted_by = spec order by drafted_at, id limit 1;
  if r is not null and (select status from pay_runs where id = r) = 'Draft' then
    perform _payroll_build(r);
    if not exists (select 1 from pay_run_exceptions where org_id = t and run = r and blocking) then
      update pay_runs set status = 'Submitted' where id = r;
    end if;
  end if;
  -- One adjustment the Specialist entered, waiting for the Manager. Once approved it is paid in the next run drafted.
  if not exists (select 1 from pay_adjustments where org_id = t) then
    select person into someone from payroll_people where org_id = t and pay_group = 'MONTHLY' and status = 'Active' order by person offset 1 limit 1;
    if someone is not null then
      insert into pay_adjustments (person, code, amount, note, entered_by, org_id)
        values (someone, 'ADJ', 150.00, 'Stipend for covering a duty, missed on the last check', spec, t);
    end if;
  end if;
end $seed$;
