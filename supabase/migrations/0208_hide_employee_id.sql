-- 0208 The employee ID is not part of the staff directory (owner decision, 2026-12-11: "Hide the employee ID").
--
-- 0207 left the staff directory (people: name, title, work email) readable by every employee, and employee_id rode
-- along with it. An employee ID is what a kiosk punch and a payroll record are keyed by, so it is now read by Human
-- Resources, Payroll, the superintendent, and the person it belongs to. Nobody else.
--
-- Row-level security cannot hide one column, so the browser's grant on people becomes a column list without
-- employee_id. A column added to people later is hidden until a migration grants it: decide, then grant.
--
--   * employee_id_of(person)   the ID, or null when the caller may not see it
--   * employee_ids()           every ID the caller may see, for a screen that lists people
--
-- The seven Human Resource views that showed the ID beside a name ask employee_id_of() instead of the column, so they
-- keep working for the people who could already open them and show nothing extra to anyone else.

create or replace function employee_id_of(p_person uuid) returns text
language sql stable security definer set search_path = public as $$
  select p.employee_id from people p
   where p.id = p_person
     and (p.id = current_person_id() or hr_staff() or payroll_staff() or app_staff('hr'))
$$;

create or replace function employee_ids() returns table (person uuid, employee_id text)
language sql stable security definer set search_path = public as $$
  select p.id, p.employee_id from people p
   where p.employee_id is not null
     and (p.id = current_person_id() or hr_staff() or payroll_staff() or app_staff('hr'))
$$;

revoke all on function employee_id_of(uuid), employee_ids() from public, anon;
grant execute on function employee_id_of(uuid), employee_ids() to authenticated;

-- The views: absence_status, credential_status, er_case_status, hr_roster, leave_balances, punch_log, timesheet_status.
-- Each selects "p.employee_id" from people p. The first mention is the output column and keeps its name; a later one
-- (leave_balances groups by it) is the same expression without the name.
do $$
declare v record; def text; first int;
begin
  for v in select c.oid, c.relname from pg_class c
            where c.relkind = 'v' and c.relnamespace = 'public'::regnamespace
              and c.relname in ('absence_status', 'credential_status', 'er_case_status', 'hr_roster', 'leave_balances', 'punch_log', 'timesheet_status')
  loop
    def := pg_get_viewdef(v.oid);
    first := position('p.employee_id' in def);
    if first = 0 then raise exception 'View % no longer selects p.employee_id; review 0208', v.relname; end if;
    def := substr(def, 1, first - 1) || 'employee_id_of(p.id) AS employee_id'
        || replace(substr(def, first + length('p.employee_id')), 'p.employee_id', 'employee_id_of(p.id)');
    execute format('create or replace view %I with (security_invoker = true) as %s', v.relname, def);
  end loop;
  if exists (select 1 from pg_class c where c.relkind = 'v' and c.relnamespace = 'public'::regnamespace
              and pg_get_viewdef(c.oid) ~ '\mp\.employee_id\M') then
    raise exception 'A view still selects people.employee_id directly; add it to 0208';
  end if;
end $$;

revoke select on people from authenticated;
grant select (id, auth_user_id, full_name, title, level, active, created_at, email, demo, org_id, template_id) on people to authenticated;

select _hand_functions_to_app();
