-- 0017 Human Resource Stack: faster read policies.
-- The 0016 policies called hr_can_see() for every row, and it looked up the signed-in person, their level and their
-- HR roles each time. On the demo project (many sandboxes) that made position_status time out. Same rules, but the
-- per-person checks now run once per query (as initplans) and the supervisor-chain walk runs last, only when needed.

alter function hr_reports_to(uuid, uuid) cost 1000;

-- HR roles, the CHRO and the Superintendent see every record; everyone else sees their own and their team's.
drop policy if exists hr_read on hr_employees;
drop policy if exists hr_read on position_assignments;
drop policy if exists hr_read on employee_credentials;
drop policy if exists hr_read on credential_alerts;
drop policy if exists hr_read on background_checks;
drop policy if exists hr_read on onboarding_items;
drop policy if exists pay_read on pay_rates;

create policy hr_read on hr_employees for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
create policy hr_read on position_assignments for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
create policy hr_read on employee_credentials for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
create policy hr_read on background_checks for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
create policy hr_read on onboarding_items for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
-- An alert is visible when its credential is (that table's own policy decides)
create policy hr_read on credential_alerts for select to authenticated
  using ((select hr_staff()) or exists (select 1 from employee_credentials c where c.id = credential));
-- Pay: HR and the person only
create policy pay_read on pay_rates for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()));

-- The System Architect holds no HR role and is no one's supervisor, so it still reads no HR records.
select _hand_functions_to_app();
