-- Campus and Student Services stack, owned by a new Chief Academic Officer (approved by the owner, Nov 2026).
-- Each campus is an org unit with its own role ladder: Principal > Assistant Principal > Counselor, Administrative
-- Assistant, Attendance Clerk, Teacher, Instructional Aide. Substitutes hold the Substitute role in Campus Services.

-- 1. The chief and the stack
insert into chief_catalog (id, title, short, sort) values ('cao', 'Chief Academic Officer', 'CAO', 7) on conflict (id) do nothing;
insert into stack_catalog (app_id, name, chief, status, sort)
  values ('campus', 'Campus and Student Services Stack', 'cao', 'live', 25) on conflict (app_id) do nothing;
insert into catalog_departments (department_id, app_id, department_name, stack_id, sort)
  values ('campus_services', 'campus', 'Campus Services', 'student', 1) on conflict (department_id) do nothing;
update stacks set name = 'Campus and Student Services' where id = 'student';

-- 2. Campuses are org units, tied to their location record
alter table org_units drop constraint if exists org_units_kind_check;
alter table org_units add constraint org_units_kind_check check (kind = any (array['board', 'superintendent', 'chief', 'department', 'campus']));
alter table org_units add column if not exists location uuid;

-- 3. The campus role ladder
alter table roles drop constraint if exists roles_base_check;
alter table roles add constraint roles_base_check check (base = any (array['Clerk', 'Specialist', 'Manager', 'Assistant Director', 'Director',
  'Principal', 'Assistant Principal', 'Counselor', 'Administrative Assistant', 'Attendance Clerk', 'Teacher', 'Instructional Aide', 'Substitute']));

create or replace function role_rank(p_base text) returns integer language sql immutable set search_path to 'public', 'pg_temp' as $$
  select case p_base when 'Clerk' then 1 when 'Specialist' then 2 when 'Manager' then 3 when 'Assistant Director' then 4 when 'Director' then 5
    when 'Substitute' then 1 when 'Instructional Aide' then 1 when 'Teacher' then 1 when 'Attendance Clerk' then 1
    when 'Administrative Assistant' then 2 when 'Counselor' then 2 when 'Assistant Principal' then 4 when 'Principal' then 5 else 0 end
$$;

-- Departments that count for a stack's permissions: its catalog departments, plus every campus for the Campus stack
create or replace function app_departments(p_app text) returns text[] language sql stable security definer set search_path to 'public' as $$
  select coalesce(array_agg(id), '{}') from (
    select department_id as id from catalog_departments where app_id = p_app
    union select id from org_units where p_app = 'campus' and kind = 'campus') x
$$;

-- A chief is over the departments and campuses that report to them
create or replace function chief_over(p_person uuid, p_dept text default null) returns boolean language sql stable security definer set search_path to 'public' as $$
  select exists (select 1 from org_units d join org_units c on c.id = d.reports_to
                 where (p_dept is null or d.id = p_dept) and d.kind in ('department', 'campus')
                   and c.kind = 'chief' and c.head_person = p_person)
$$;

-- 4. Permissions in the Campus stack, and two new ones in HR
insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
 ('campus.staff.view', 'campus', 'My campus', 'See the campus staff', 'The staff list for the campuses this person serves, with who is out today.', false, 10),
 ('campus.absence.view', 'campus', 'Absences', 'See who is out', 'Staff absences and sub coverage for the campus.', false, 20),
 ('campus.absence.enter', 'campus', 'Absences', 'Enter absences for staff', 'Enter an absence for someone who calls in. It goes through the same rules and approvals.', false, 21),
 ('campus.absence.approve', 'campus', 'Absences', 'Approve staff absences', 'Approve or deny absence requests from campus staff. No one approves their own.', true, 22),
 ('campus.sub.fill', 'campus', 'Substitutes', 'Fill sub jobs', 'See open sub jobs, post jobs for vacancies, and assign a sub after calling them.', false, 30),
 ('campus.sub.contact', 'campus', 'Substitutes', 'See sub phone numbers', 'Phone numbers and email of eligible substitutes, so the office can call to fill a job.', true, 31),
 ('campus.team.manage', 'campus', 'Team', 'Manage the campus team''s access', 'Allow or block single permissions for people on the campus.', true, 40),
 ('hr.sub.manage', 'hr', 'Substitutes', 'Manage the substitute pool', 'Add substitutes, set the jobs they can take, block a sub from a campus, and see every sub job in the district.', true, 10),
 ('hr.absence.settings', 'hr', 'Substitutes', 'Set absence and sub rules', 'Favorites window, quiet hours, cancellation cutoff and sub pay rates.', true, 11)
on conflict (key) do nothing;

-- 5. One-time setup per organization: roles and default permissions
create or replace function _campus_setup(p_org uuid) returns void language plpgsql security definer set search_path to 'public' as $$
declare b text;
begin
  perform set_config('k12.org', p_org::text, true);
  foreach b in array array['Principal', 'Assistant Principal', 'Counselor', 'Administrative Assistant', 'Attendance Clerk', 'Teacher', 'Instructional Aide', 'Substitute'] loop
    insert into roles (org_id, name, base, approval_limit, is_base) values (p_org, b, b, case b when 'Principal' then 5000 when 'Assistant Principal' then 1000 else 0 end, true)
      on conflict (org_id, name) do nothing;
  end loop;
  insert into role_capabilities (org_id, base, capability)
  select p_org, x.base, x.cap from (values
    ('Principal', 'campus.staff.view'), ('Principal', 'campus.absence.view'), ('Principal', 'campus.absence.enter'), ('Principal', 'campus.absence.approve'),
    ('Principal', 'campus.sub.fill'), ('Principal', 'campus.sub.contact'), ('Principal', 'campus.team.manage'),
    ('Assistant Principal', 'campus.staff.view'), ('Assistant Principal', 'campus.absence.view'), ('Assistant Principal', 'campus.absence.enter'),
    ('Assistant Principal', 'campus.absence.approve'), ('Assistant Principal', 'campus.sub.fill'), ('Assistant Principal', 'campus.sub.contact'),
    ('Administrative Assistant', 'campus.staff.view'), ('Administrative Assistant', 'campus.absence.view'), ('Administrative Assistant', 'campus.absence.enter'),
    ('Administrative Assistant', 'campus.sub.fill'), ('Administrative Assistant', 'campus.sub.contact'),
    ('Attendance Clerk', 'campus.staff.view'), ('Attendance Clerk', 'campus.absence.view'),
    ('Counselor', 'campus.staff.view'), ('Teacher', 'campus.staff.view'), ('Instructional Aide', 'campus.staff.view'),
    ('Director', 'campus.staff.view'), ('Director', 'campus.absence.view'), ('Director', 'campus.absence.enter'), ('Director', 'campus.absence.approve'),
    ('Director', 'campus.sub.fill'), ('Director', 'campus.sub.contact'), ('Director', 'campus.team.manage'),
    ('Specialist', 'hr.sub.manage'), ('Manager', 'hr.sub.manage'), ('Assistant Director', 'hr.sub.manage'), ('Director', 'hr.sub.manage'),
    ('Director', 'hr.absence.settings')) x(base, cap)
  on conflict do nothing;
end $$;

do $$ declare o uuid; begin
  for o in select id from organizations loop perform _campus_setup(o); end loop;
  perform set_config('k12.org', '', true);
end $$;

-- New organizations that turn the stack on get the same setup
-- Only for an organization that already has its own people (Core › Stacks or sign-up). A demo sandbox gets its stacks
-- listed before the copy runs, when it has no people yet, and the copy brings the roles.
create or replace function _campus_on_stack() returns trigger language plpgsql security definer set search_path to 'public' as $$
begin
  if new.stack_id = 'student' and coalesce(current_setting('k12.cloning', true), '') <> 'on'
     and exists (select 1 from people where org_id = new.org_id) then
    perform _campus_setup(new.org_id);
  end if;
  return new;
end $$;
drop trigger if exists campus_on_stack on org_stacks;
create trigger campus_on_stack after insert on org_stacks for each row execute function _campus_on_stack();

-- 6. Who a person is at a campus
create or replace function campus_of(p_person uuid) returns uuid language sql stable security definer set search_path to 'public' as $$
  select p.campus from position_assignments a join positions p on p.id = a.position
   where a.person = p_person and a.starts <= current_date + 60 and (a.ends is null or a.ends >= current_date) and p.campus is not null
   order by a.starts desc limit 1
$$;
-- The campus locations a person serves: campuses where they hold a campus role, or every campus for the chief over them
create or replace function campus_scope(p_person uuid) returns uuid[] language sql stable security definer set search_path to 'public' as $$
  select coalesce(array_agg(distinct u.location) filter (where u.location is not null), '{}') from org_units u
   where u.kind = 'campus' and (
     exists (select 1 from role_assignments a where a.person_id = p_person and a.department_id = u.id and assignment_active(a))
     or chief_over(p_person, u.id)
     or exists (select 1 from role_assignments a join roles r on r.name = a.role where a.person_id = p_person and a.department_id = 'campus_services'
                 and assignment_active(a) and r.base = 'Director'))
$$;
-- My campus roles, e.g. {Principal}
create or replace function campus_roles(p_person uuid) returns text[] language sql stable security definer set search_path to 'public' as $$
  select coalesce(array_agg(distinct r.base), '{}') from role_assignments a join roles r on r.name = a.role
    left join org_units u on u.id = a.department_id
   where a.person_id = p_person and assignment_active(a) and (u.kind = 'campus' or a.department_id = 'campus_services')
$$;
-- May I act on this person with a campus permission?
create or replace function campus_may(p_cap text, p_target uuid) returns boolean language sql stable security definer set search_path to 'public' as $$
  select has_capability(current_person_id(), p_cap) and campus_of(p_target) = any (campus_scope(current_person_id()))
$$;

select _hand_functions_to_app();
