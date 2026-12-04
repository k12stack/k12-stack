-- 0142 Wave 1, task 0.3 (docs/work-orders/2026-12-03-money-and-people-loop.md): the payroll module and its department.
--
-- Payroll is a module (`payroll`) inside the Business and Finance Stack, with a department of its own, "Payroll",
-- so its approvals and separation of duties are its own and not Accounts Payable's. HR sets pay and never pays;
-- payroll pays and never sets (stacks/people/README.md). Nothing here pays anyone: PY-01 to PY-11 build it.
-- The Communications Stack's module and department already exist (0015); it stays coming_soon until CM-06.

insert into stacks (id, name) values ('payroll', 'Payroll') on conflict (id) do nothing;

insert into catalog_departments (department_id, app_id, department_name, stack_id, sort)
  values ('payroll', 'business_office', 'Payroll', 'payroll', 3)
  on conflict (department_id) do nothing;

-- Every district that already has the Business and Finance Stack on gets the module and the department, under
-- whichever office Accounts Payable reports to (the CFO by default; never resolved by a hardcoded chief id).
do $$
declare o record; parent text;
begin
  for o in select distinct org_id from org_stacks where stack_id = 'finance' loop
    insert into org_stacks (org_id, stack_id) values (o.org_id, 'payroll') on conflict do nothing;
    select reports_to into parent from org_units where org_id = o.org_id and id = 'accounts_payable';
    if parent is null then continue; end if;
    insert into org_units (org_id, id, name, kind, reports_to)
      values (o.org_id, 'payroll', 'Payroll', 'department', parent) on conflict (org_id, id) do nothing;
    insert into department_stacks (org_id, department_id, stack_id)
      values (o.org_id, 'payroll', 'payroll') on conflict do nothing;
  end loop;
end $$;

-- dept_for('payroll') names the department that does payroll work, as it does for purchasing and AP.
update settings set value = value || '{"payroll": "payroll"}'::jsonb
 where key = 'departments' and not (value ? 'payroll');

select _hand_functions_to_app();
