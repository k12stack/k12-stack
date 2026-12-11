-- 0207 Need-to-know reads (work order 2026-12-10, tasks 1 and 2; owner decision 2026-12-10: "Everyone should only
-- have access to what they need to see").
--
-- Until now 90 district tables carried a read rule that said only "staff, level 1 to 5": any employee's sign-in could
-- read every invoice, purchase order, work order, IT ticket, legal hold and role assignment in the district by asking
-- the database directly, whatever the screens showed. docs/security.md recorded that as the design ("Staff read
-- operational data"). This migration replaces it with the rule the rest of the database already follows for payroll,
-- the ledger and personnel files: a record is read by the staff of the stack that owns it, the departments named on
-- the record, the people named on the record, and the chief over them.
--
--   * app_staff('work_orders', ...)   holds a role in a department of one of these stacks, or is the chief over one,
--                                     or is the superintendent (as finance_staff() and hr_staff() already allow)
--   * dept_staff('maintenance')       the same for one department: the record names its own department
--   * module_staff('facilities')      the same for the stack that owns a database module (events are tagged by module)
--   * office_staff()                  holds a department role, Clerk to Director, in any stack department (campus roles and substitutes do not count)
--   * dept_head()                     holds a Director role in some department (a Director staffs the department)
--   * core_admin()                    the System Architect, a chief or the superintendent. The System Architect reads
--                                     structure only: every rule on a table of records also requires level 1 to 5
--   * sis_reader()                    Student Services staff, anyone who may view students, or core_admin()
--   * legal_staff()                   a legal role holder, Public Information or Board Services staff, or core_admin()
--
-- Nothing here grants a write: every write is still a server function. Server functions are unchanged, so a screen
-- that reads through one shows what it showed before. The rules are for reads that go straight to a table.
--
-- Nine tables stay readable by every employee, on purpose:
--   calendar_workdays: work calendar
--   credential_types: credential names on every employee's own record
--   import_kinds: the list of bulk-load templates
--   leave_types: leave types every employee picks from
--   notification_templates: wording of notices sent to every employee
--   pay_dates: paydays every employee sees
--   people: the staff directory: name, title and work email, which every screen uses to show who did what
--   role_capabilities: the role catalog (what each role may do), not who holds it
--   work_calendars: work calendar
--
-- people keeps its row rule, so employee_id is still readable by staff. Hiding it needs the seven views that select
-- it moved to server functions first; that is in docs/backlog.md.

create or replace function app_staff(variadic p_apps text[]) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from people p
     where p.id = current_person_id() and p.active and p.level between 1 and 5
       and (p.level = 5 or exists (
             select 1 from unnest(p_apps) a(app) cross join lateral unnest(app_departments(a.app)) d(id)
              where person_rank(p.id, d.id) >= 1 or chief_over(p.id, d.id))))
$$;

create or replace function dept_staff(p_dept text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from people p
     where p.id = current_person_id() and p.active and p.level between 1 and 5
       and (p.level = 5 or (p_dept is not null and (person_rank(p.id, p_dept) >= 1 or chief_over(p.id, p_dept)))))
$$;

create or replace function module_staff(p_module text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from people p
     where p.id = current_person_id() and p.active and p.level between 1 and 5
       and (p.level = 5 or exists (
             select 1 from department_stacks ds
              where ds.stack_id = p_module and (person_rank(p.id, ds.department_id) >= 1 or chief_over(p.id, ds.department_id)))))
$$;

create or replace function office_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from people p
     where p.id = current_person_id() and p.active and p.level between 1 and 5
       and (p.level = 5 or chief_over(p.id, null) or exists (
             select 1 from role_assignments a join roles r on r.name = a.role join department_stacks ds on ds.department_id = a.department_id
              where a.person_id = p.id and assignment_active(a)
                and r.base in ('Clerk', 'Specialist', 'Manager', 'Assistant Director', 'Director'))))
$$;

create or replace function dept_head() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(person_rank(current_person_id(), null) >= 5, false)
$$;

create or replace function core_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from people p
     where p.id = current_person_id() and p.active and (p.level in (5, 6) or chief_over(p.id, null)))
$$;

create or replace function legal_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select core_admin() or app_staff('public_information', 'governance')
      or exists (select 1 from legal_role_holders h where h.person_id = current_person_id() and h.ended_at is null)
$$;

create or replace function sis_reader() returns boolean
language sql stable security definer set search_path = public as $$
  select core_admin() or app_staff('student_records') or coalesce(has_capability(current_person_id(), 'campus.students.view'), false)
$$;

revoke all on function app_staff(text[]), dept_staff(text), module_staff(text), office_staff(), dept_head(), core_admin(), legal_staff(), sis_reader() from public, anon;
grant execute on function app_staff(text[]), dept_staff(text), module_staff(text), office_staff(), dept_head(), core_admin(), legal_staff(), sis_reader() to authenticated;

-- ai_vendors: System Architect, chiefs and Technology staff.
drop policy if exists ai_vendors_read on ai_vendors;
create policy ai_vendors_read on ai_vendors for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select core_admin()) or (select app_staff('technology'))));

-- alert_templates: Communications staff.
drop policy if exists comm_staff on alert_templates;
create policy comm_staff on alert_templates for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('communications')));

-- asset_details: Maintenance and Energy staff.
drop policy if exists asset_details_staff on asset_details;
create policy asset_details_staff on asset_details for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('work_orders', 'energy')));

-- authority_rules: The person a rule names, the department it covers, the System Architect and chiefs.
drop policy if exists authority_rules_read on authority_rules;
create policy authority_rules_read on authority_rules for select to authenticated using (
  (person_id = (select current_person_id()) or (select core_admin()) or (department is null and (select office_staff())) or (select dept_staff(department))));

-- bond_series: Construction and Business and Finance staff.
drop policy if exists bond_series_staff on bond_series;
create policy bond_series_staff on bond_series for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- budget_changes: Construction and Business and Finance staff.
drop policy if exists budget_changes_staff on budget_changes;
create policy budget_changes_staff on budget_changes for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- budget_lines: Business and Finance staff.
drop policy if exists budget_lines_staff on budget_lines;
create policy budget_lines_staff on budget_lines for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('business_office')));

-- campus_health_history: Maintenance and Energy staff.
drop policy if exists campus_health_history_staff on campus_health_history;
create policy campus_health_history_staff on campus_health_history for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('work_orders', 'energy')));

-- capital_programs: Construction and Business and Finance staff.
drop policy if exists capital_programs_staff on capital_programs;
create policy capital_programs_staff on capital_programs for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- capital_projects: Construction and Business and Finance staff.
drop policy if exists capital_projects_staff on capital_projects;
create policy capital_projects_staff on capital_projects for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- change_orders: Construction and Business and Finance staff.
drop policy if exists change_orders_staff on change_orders;
create policy change_orders_staff on change_orders for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- comm_audiences: Communications staff.
drop policy if exists comm_staff on comm_audiences;
create policy comm_staff on comm_audiences for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('communications')));

-- comm_deliveries: Communications staff, and the person a delivery went to.
drop policy if exists comm_staff on comm_deliveries;
create policy comm_staff on comm_deliveries for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('communications')) or recipient = (select current_person_id())));

-- comm_message_versions: Communications staff.
drop policy if exists comm_staff on comm_message_versions;
create policy comm_staff on comm_message_versions for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('communications')));

-- comm_messages: Communications staff.
drop policy if exists comm_staff on comm_messages;
create policy comm_staff on comm_messages for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('communications')));

-- construction_contracts: Construction and Business and Finance staff.
drop policy if exists construction_contracts_staff on construction_contracts;
create policy construction_contracts_staff on construction_contracts for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- contract_terms: Business and Finance and Construction staff.
drop policy if exists contract_terms_staff on contract_terms;
create policy contract_terms_staff on contract_terms for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('business_office', 'projects')));

-- cost_codes: Construction and Business and Finance staff.
drop policy if exists cost_codes_staff on cost_codes;
create policy cost_codes_staff on cost_codes for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- discipline_codes: Student Services, staff who may view students, the System Architect and chiefs.
drop policy if exists dc_read on discipline_codes;
create policy dc_read on discipline_codes for select to authenticated using (
  (select sis_reader()));

-- disposition_approvals: Legal and records staff and the approver.
drop policy if exists disposition_approvals_read on disposition_approvals;
create policy disposition_approvals_read on disposition_approvals for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select legal_staff()) or approver = (select current_person_id())));

-- disposition_items: Legal role holders, Public Information and Board Services staff, the System Architect and chiefs.
drop policy if exists disposition_items_read on disposition_items;
create policy disposition_items_read on disposition_items for select to authenticated using (
  (select current_level()) between 1 and 5 and (select legal_staff()));

-- disposition_log: Legal and records staff and whoever carried out the destruction.
drop policy if exists disposition_log_read on disposition_log;
create policy disposition_log_read on disposition_log for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select legal_staff()) or executed_by = (select current_person_id())));

-- disposition_requests: Legal and records staff and the requester.
drop policy if exists disposition_requests_read on disposition_requests;
create policy disposition_requests_read on disposition_requests for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select legal_staff()) or requested_by = (select current_person_id())));

-- documents: Whoever filed it, and the offices that reuse or disclose archived documents.
drop policy if exists documents_staff on documents;
create policy documents_staff on documents for select to authenticated using (
  (select current_level()) between 1 and 5 and (created_by = (select current_person_id()) or (select app_staff('business_office', 'projects', 'public_information', 'governance'))));

-- enrollment_codes: Student Services, staff who may view students, the System Architect and chiefs.
drop policy if exists ec_read on enrollment_codes;
create policy ec_read on enrollment_codes for select to authenticated using (
  (select sis_reader()));

-- event_inbox: The staff of the subscribing stack, chiefs, and whoever may read the event itself (so a person can trace where their own event went).
drop policy if exists inbox_staff on event_inbox;
create policy inbox_staff on event_inbox for select to authenticated using (
  (select current_level()) between 1 and 5 and (((select core_admin()) or (select module_staff(stack))) or exists (select 1 from events e where e.id = event_inbox.event_id)));

-- events: Whoever caused the event, the staff of the stack that published it, chiefs, and whoever may read the department, requisition or purchase order the event names.
drop policy if exists events_staff on events;
create policy events_staff on events for select to authenticated using (
  (select current_level()) between 1 and 5 and (actor = (select current_person_id()) or ((select core_admin()) or (select module_staff(stack)))
     or (select dept_staff(payload ->> 'department'))
     or exists (select 1 from requisitions q where q.id = events.payload ->> 'requisition')
     or exists (select 1 from purchase_orders o where o.id = events.payload ->> 'po')));

-- funding_sources: Construction and Business and Finance staff.
drop policy if exists funding_sources_staff on funding_sources;
create policy funding_sources_staff on funding_sources for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- hvac_schedule: Maintenance, Energy and Facility Rentals staff (a booking schedules the air conditioning).
drop policy if exists hvac_staff on hvac_schedule;
create policy hvac_staff on hvac_schedule for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('work_orders', 'energy', 'facility_rentals')));

-- inspection_points: Maintenance staff.
drop policy if exists inspection_points_staff on inspection_points;
create policy inspection_points_staff on inspection_points for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('work_orders')));

-- inspection_templates: Maintenance staff.
drop policy if exists inspection_templates_staff on inspection_templates;
create policy inspection_templates_staff on inspection_templates for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('work_orders')));

-- inspections: Maintenance staff.
drop policy if exists inspections_staff on inspections;
create policy inspections_staff on inspections for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('work_orders')));

-- inventory: The departments that stock and issue parts and supplies.
drop policy if exists inventory_staff on inventory;
create policy inventory_staff on inventory for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('business_office', 'work_orders', 'technology')));

-- invoices: Business and Finance and Construction staff.
drop policy if exists invoices_staff on invoices;
create policy invoices_staff on invoices for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('business_office', 'projects')));

-- it_replacement_plan_lines: Technology staff.
drop policy if exists it_replacement_plan_lines_staff on it_replacement_plan_lines;
create policy it_replacement_plan_lines_staff on it_replacement_plan_lines for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('technology')));

-- it_replacement_plans: Technology staff.
drop policy if exists it_replacement_plans_staff on it_replacement_plans;
create policy it_replacement_plans_staff on it_replacement_plans for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('technology')));

-- it_ticket_supplies: Technology staff.
drop policy if exists it_ticket_supplies_staff on it_ticket_supplies;
create policy it_ticket_supplies_staff on it_ticket_supplies for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('technology')));

-- it_tickets: Technology staff, the requester and the assignee.
drop policy if exists it_tickets_staff on it_tickets;
create policy it_tickets_staff on it_tickets for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('technology')) or requester_person = (select current_person_id()) or created_by = (select current_person_id()) or assigned_to = (select current_person_id())));

-- it_time_entries: Technology staff and the person whose time it is.
drop policy if exists it_time_entries_staff on it_time_entries;
create policy it_time_entries_staff on it_time_entries for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('technology')) or person_id = (select current_person_id())));

-- legal_config_approvals: Legal role holders, Public Information and Board Services staff, the System Architect and chiefs.
drop policy if exists legal_config_approvals_read on legal_config_approvals;
create policy legal_config_approvals_read on legal_config_approvals for select to authenticated using (
  (select current_level()) between 1 and 5 and (select legal_staff()));

-- legal_config_values: Legal role holders, Public Information and Board Services staff, the System Architect and chiefs.
drop policy if exists legal_config_values_read on legal_config_values;
create policy legal_config_values_read on legal_config_values for select to authenticated using (
  (select current_level()) between 1 and 5 and (select legal_staff()));

-- legal_config_versions: Legal role holders, Public Information and Board Services staff, the System Architect and chiefs.
drop policy if exists legal_config_versions_read on legal_config_versions;
create policy legal_config_versions_read on legal_config_versions for select to authenticated using (
  (select current_level()) between 1 and 5 and (select legal_staff()));

-- legal_holds: Legal and records staff, whoever placed the hold and the department it started in.
drop policy if exists legal_holds_read on legal_holds;
create policy legal_holds_read on legal_holds for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select legal_staff()) or placed_by = (select current_person_id()) or (select dept_staff(initiating_department))));

-- legal_role_holders: Legal and records staff and the holder.
drop policy if exists legal_role_holders_read on legal_role_holders;
create policy legal_role_holders_read on legal_role_holders for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select legal_staff()) or person_id = (select current_person_id())));

-- local_report_rules: The offices that file state reports, the System Architect and chiefs.
drop policy if exists report_staff on local_report_rules;
create policy report_staff on local_report_rules for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select core_admin()) or (select app_staff('student_records', 'hr', 'business_office', 'technology'))));

-- pay_app_lines: Construction and Business and Finance staff.
drop policy if exists pay_app_lines_staff on pay_app_lines;
create policy pay_app_lines_staff on pay_app_lines for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- pay_apps: Construction and Business and Finance staff.
drop policy if exists pay_apps_staff on pay_apps;
create policy pay_apps_staff on pay_apps for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- person_capabilities: The person, department heads who manage access, Human Resources, the System Architect and chiefs.
drop policy if exists person_capabilities_read on person_capabilities;
create policy person_capabilities_read on person_capabilities for select to authenticated using (
  (person_id = (select current_person_id()) or (select core_admin()) or (select app_staff('hr')) or (select dept_head())));

-- positions: Human Resources, Business and Finance and the position's own department.
drop policy if exists staff_read on positions;
create policy staff_read on positions for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('hr', 'business_office')) or (select dept_staff(department_id))));

-- program_deadline_rules: Student Services, staff who may view students, the System Architect and chiefs.
drop policy if exists pdr_read on program_deadline_rules;
create policy pdr_read on program_deadline_rules for select to authenticated using (
  (select sis_reader()));

-- project_actuals: Construction and Business and Finance staff.
drop policy if exists project_actuals_staff on project_actuals;
create policy project_actuals_staff on project_actuals for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- project_budget: Construction and Business and Finance staff.
drop policy if exists project_budget_staff on project_budget;
create policy project_budget_staff on project_budget for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- project_commitments: Construction and Business and Finance staff.
drop policy if exists project_commitments_staff on project_commitments;
create policy project_commitments_staff on project_commitments for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- purchase_orders: Business and Finance staff and the department that ordered.
drop policy if exists purchase_orders_staff on purchase_orders;
create policy purchase_orders_staff on purchase_orders for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('business_office')) or (select dept_staff(department))));

-- recommendations: Department staff (a recommendation is shown beside a department decision).
drop policy if exists recommendations_staff on recommendations;
create policy recommendations_staff on recommendations for select to authenticated using (
  (select current_level()) between 1 and 5 and (select office_staff()));

-- record_classifications: Legal and records staff and whoever classified the record.
drop policy if exists record_classifications_read on record_classifications;
create policy record_classifications_read on record_classifications for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select legal_staff()) or classified_by = (select current_person_id())));

-- record_lineage: Legal role holders, Public Information and Board Services staff, the System Architect and chiefs.
drop policy if exists record_lineage_read on record_lineage;
create policy record_lineage_read on record_lineage for select to authenticated using (
  (select current_level()) between 1 and 5 and (select legal_staff()));

-- records: By kind: places, account codes and catalog items for all staff; vendors and contracts for department staff; bank accounts for Business and Finance; devices for Technology and Business and Finance; assets for the departments that maintain, power, build or account for them.
drop policy if exists records_staff on records;
create policy records_staff on records for select to authenticated using (
  (select current_level()) between 1 and 5 and (kind in ('location', 'account_code', 'item')
     or (kind in ('vendor', 'contract') and (select office_staff()))
     or (kind = 'bank_account' and (select app_staff('business_office')))
     or (kind = 'device' and (select app_staff('technology', 'business_office')))
     or (kind = 'asset' and (select app_staff('work_orders', 'energy', 'projects', 'business_office')))
     or (kind not in ('location', 'account_code', 'item', 'vendor', 'contract', 'bank_account', 'device', 'asset') and (select office_staff()))));

-- rental_blackouts: Facility Rentals staff.
drop policy if exists blackouts_staff on rental_blackouts;
create policy blackouts_staff on rental_blackouts for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('facility_rentals')));

-- rental_orgs: Facility Rentals staff.
drop policy if exists orgs_staff on rental_orgs;
create policy orgs_staff on rental_orgs for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('facility_rentals')));

-- rental_payments: Facility Rentals and Business and Finance staff.
drop policy if exists payments_staff on rental_payments;
create policy payments_staff on rental_payments for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('facility_rentals', 'business_office')));

-- renter_accounts: Facility Rentals staff.
drop policy if exists renters_staff on renter_accounts;
create policy renters_staff on renter_accounts for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('facility_rentals')));

-- report_files: The offices that file state reports, the System Architect and chiefs.
drop policy if exists report_staff on report_files;
create policy report_staff on report_files for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select core_admin()) or (select app_staff('student_records', 'hr', 'business_office', 'technology'))));

-- report_findings: The offices that file state reports, the System Architect and chiefs.
drop policy if exists report_staff on report_findings;
create policy report_staff on report_findings for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select core_admin()) or (select app_staff('student_records', 'hr', 'business_office', 'technology'))));

-- report_run_rows: The offices that file state reports, the System Architect and chiefs.
drop policy if exists report_staff on report_run_rows;
create policy report_staff on report_run_rows for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select core_admin()) or (select app_staff('student_records', 'hr', 'business_office', 'technology'))));

-- report_runs: The offices that file state reports, the System Architect and chiefs.
drop policy if exists report_staff on report_runs;
create policy report_staff on report_runs for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select core_admin()) or (select app_staff('student_records', 'hr', 'business_office', 'technology'))));

-- report_signoffs: Reporting offices and the department that signs.
drop policy if exists report_staff on report_signoffs;
create policy report_staff on report_signoffs for select to authenticated using (
  (select current_level()) between 1 and 5 and (((select core_admin()) or (select app_staff('student_records', 'hr', 'business_office', 'technology'))) or (select dept_staff(department))));

-- requisition_lines: Whoever may read the requisition.
drop policy if exists requisition_lines_staff on requisition_lines;
create policy requisition_lines_staff on requisition_lines for select to authenticated using (
  (select current_level()) between 1 and 5 and exists (select 1 from requisitions q where q.id = requisition_lines.requisition));

-- requisitions: Business and Finance staff, the requester and the requesting department.
drop policy if exists requisitions_staff on requisitions;
create policy requisitions_staff on requisitions for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('business_office')) or requested_by = (select current_person_id()) or (select dept_staff(department))));

-- reservation_comments: Facility Rentals staff.
drop policy if exists comments_staff on reservation_comments;
create policy comments_staff on reservation_comments for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('facility_rentals')));

-- reservations: Facility Rentals staff and the employee who asked.
drop policy if exists reservations_staff on reservations;
create policy reservations_staff on reservations for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('facility_rentals')) or requested_by_staff = (select current_person_id())));

-- rfis: Construction and Business and Finance staff.
drop policy if exists rfis_staff on rfis;
create policy rfis_staff on rfis for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- role_assignments: The person, their department, Human Resources, the System Architect and chiefs.
drop policy if exists role_assignments_read on role_assignments;
create policy role_assignments_read on role_assignments for select to authenticated using (
  (person_id = (select current_person_id()) or (select core_admin()) or (select app_staff('hr')) or (select dept_staff(department_id))));

-- sis_share_settings: Student Services, staff who may view students, the System Architect and chiefs.
drop policy if exists sss_read on sis_share_settings;
create policy sss_read on sis_share_settings for select to authenticated using (
  (select sis_reader()));

-- sov_lines: Construction and Business and Finance staff.
drop policy if exists sov_lines_staff on sov_lines;
create policy sov_lines_staff on sov_lines for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- submittals: Construction and Business and Finance staff.
drop policy if exists submittals_staff on submittals;
create policy submittals_staff on submittals for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('projects', 'business_office')));

-- sync_conflicts: System Architect, chiefs and Technology staff.
drop policy if exists sync_conflicts_read on sync_conflicts;
create policy sync_conflicts_read on sync_conflicts for select to authenticated using (
  ((select core_admin()) or (select app_staff('technology'))));

-- sync_mappings: System Architect, chiefs and Technology staff.
drop policy if exists sync_mappings_read on sync_mappings;
create policy sync_mappings_read on sync_mappings for select to authenticated using (
  ((select core_admin()) or (select app_staff('technology'))));

-- vendor_profiles: Business and Finance and Construction staff.
drop policy if exists vendor_profiles_staff on vendor_profiles;
create policy vendor_profiles_staff on vendor_profiles for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('business_office', 'projects')));

-- work_order_parts: Maintenance staff.
drop policy if exists work_order_parts_staff on work_order_parts;
create policy work_order_parts_staff on work_order_parts for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('work_orders')));

-- work_orders: Maintenance staff, whoever entered it and whoever it is assigned to.
drop policy if exists work_orders_staff on work_orders;
create policy work_orders_staff on work_orders for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('work_orders')) or created_by = (select current_person_id()) or assigned_to = (select current_person_id())));

select _hand_functions_to_app();
