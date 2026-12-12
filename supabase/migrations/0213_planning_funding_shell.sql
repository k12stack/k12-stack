-- 0213 Planning and Funding Stack: the catalog row, its two modules and their departments
-- (docs/work-orders/2026-12-11-planning-funding.md, phase 0; decisions in docs/decisions/0009-planning-funding.md).
--
-- This registers the stack and nothing else. It is coming_soon: the setup wizard lists it and no district can turn it
-- on. No table, screen, rule or setting is here; they arrive with the phases of the work order.
--
-- Two modules, each with its own department, because their approvals are different people's:
--   planning          district, campus and department improvement plans and the needs assessment behind them
--   federal_programs  the compliance record for federal and state program funds: requirements, evidence, monitoring
--
-- The award, its budget and its draws stay where they are: Business and Finance keeps the grant's money (0137).
-- This stack never keeps a second copy of a grant or an account; it will hear about them through events.

insert into stacks (id, name) values ('planning', 'Improvement Planning'), ('federal_programs', 'Grants and Compliance')
  on conflict (id) do nothing;

insert into stack_catalog (app_id, name, default_chief, status, sort)
  values ('planning_funding', 'Planning and Funding Stack', 'cfo', 'coming_soon', 11)
  on conflict (app_id) do nothing;

insert into catalog_departments (department_id, app_id, department_name, stack_id, sort) values
  ('improvement_planning', 'planning_funding', 'Planning and Accountability', 'planning', 1),
  ('federal_programs',     'planning_funding', 'Federal Programs',            'federal_programs', 2)
  on conflict (department_id) do nothing;

select _hand_functions_to_app();
