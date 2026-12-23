-- 0351: Give people roles at a campus (docs/work-orders/2026-12-22-campus-roles.md).
--
-- What was wrong: teachers, counselors, the front office and principals get their screens from a role at a campus, and
-- nothing a district can use gave one. Only the demo's seed file did.
--   - staff_department answered "No such department." for every campus, so Core, People, the staff file and the
--     principal's own "Add someone to the team" (website and iPhone app) could not staff a school;
--   - the org chart offered no campus, and nothing tied one to its place on Shared records;
--   - the staff file and Job titles took the five department roles only.
-- So a new district could load its staff and its students and still have no teacher who could open a class.
--
-- The rules now: a campus is staffed as a department is. The System Architect, the chief over it, or its principal gives
-- a role below their own, never to themselves. That is the rule departments had; no authority changes.
--   - a campus takes campus roles (Principal to Substitute) and Clerk or Specialist for office staff. A Manager, an
--     Assistant Director or a Director belongs to a department;
--   - a role can be ended, on this day, by whoever could give it;
--   - someone whose access has ended (0350) is given no role: they are hired again first;
--   - the first principal of a campus becomes its head, which is where approvals and safety work go.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'campus roles: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ campuses in the org chart
create function _campus_bases() returns text[] language sql immutable set search_path = public, pg_temp as $$
  select array['Principal', 'Assistant Principal', 'Counselor', 'Administrative Assistant', 'Attendance Clerk', 'Teacher', 'Instructional Aide', 'Substitute']
$$;

-- What a file or a form calls a unit: its id, or for a campus its key on Shared records (RBE) or its id without campus_
create function _unit_for(p_text text) returns text language sql stable security definer set search_path = public as $$
  select u.id from org_units u left join records l on l.id = u.location
   where u.id = lower(trim(p_text)) or (u.kind = 'campus' and (u.id = 'campus_' || lower(trim(p_text)) or lower(l.key) = lower(trim(p_text))))
   order by (u.id = lower(trim(p_text))) desc, u.id limit 1
$$;

drop function save_org_unit(text, text, text, text, text);
create function save_org_unit(p_id text, p_name text, p_kind text, p_reports_to text default null, p_head_email text default null, p_location_key text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; head uuid; loc uuid; was org_units; place text := nullif(trim(coalesce(p_location_key, '')), '');
begin
  a := authorize('system.org.save');
  if not (a ->> 'allowed')::boolean then return a; end if;
  -- Screens and rules know a campus by campus_ at the front of its id
  if p_kind = 'campus' and p_id !~ '^campus_' then p_id := 'campus_' || p_id; end if;
  if p_id !~ '^[a-z][a-z0-9_]{1,40}$' then return jsonb_build_object('allowed', false, 'reason', 'Ids use lowercase letters, digits and _.'); end if;
  select * into was from org_units where id = p_id;
  if was.id is not null and was.kind <> p_kind and (was.kind = 'campus' or p_kind = 'campus') then
    return jsonb_build_object('allowed', false, 'reason', format('%s is a %s. Add the campus with its own id.', was.name, was.kind));
  end if;
  if p_kind in ('department', 'campus') and not exists (select 1 from org_units where id = p_reports_to and kind in ('chief', 'superintendent')) then
    return jsonb_build_object('allowed', false, 'reason', case p_kind when 'campus' then 'A campus reports to a chief (or the superintendent).' else 'A department reports to a chief (or the superintendent).' end);
  end if;
  if p_kind = 'campus' then
    if place is null then loc := was.location; else select id into loc from records where kind = 'location' and lower(key) = lower(place); end if;
    if loc is null then
      return jsonb_build_object('allowed', false, 'reason', case when place is null then 'Choose the campus''s location. Its address, students and classes are kept there.'
        else format('No location %s on Shared records. Load the campuses there first.', place) end);
    end if;
    if exists (select 1 from org_units where kind = 'campus' and location = loc and id <> p_id) then
      return jsonb_build_object('allowed', false, 'reason', format('%s is already in the org chart as %s.', (select name from records where id = loc),
        (select name from org_units where kind = 'campus' and location = loc and id <> p_id limit 1)));
    end if;
  elsif place is not null then
    return jsonb_build_object('allowed', false, 'reason', 'Only a campus has a location here.');
  end if;
  if p_head_email is not null and p_head_email <> '' then
    select id into head from people where lower(email) = lower(p_head_email);
    if head is null then return jsonb_build_object('allowed', false, 'reason', 'No staff record for ' || p_head_email || '. Load people first.'); end if;
  end if;
  insert into org_units (id, name, kind, reports_to, head_person, location) values (p_id, p_name, p_kind, nullif(p_reports_to, ''), head, loc)
    on conflict (org_id, id) do update set name = excluded.name, kind = excluded.kind, reports_to = excluded.reports_to,
      head_person = coalesce(excluded.head_person, org_units.head_person), location = coalesce(excluded.location, org_units.location);
  return a || jsonb_build_object('id', p_id);
end $$;

-- A campus moves between chiefs on the same screen as a department
do $$ begin
  perform pg_temp.swap('save_role(text,text)', $x$if p_base not in ('Clerk','Specialist','Manager','Assistant Director','Director') then$x$,
    $x$if p_base not in ('Clerk','Specialist','Manager','Assistant Director','Director') and p_base <> all (_campus_bases()) then$x$);
  perform pg_temp.swap('save_role(text,text)', $x$'Base role must be Clerk, Specialist, Manager, Assistant Director or Director.'$x$,
    $x$'Base role must be Clerk, Specialist, Manager, Assistant Director or Director, or a campus role: ' || array_to_string(_campus_bases(), ', ') || '.'$x$);
  perform pg_temp.swap('save_role(text,text)', 'The five base roles can', 'The base roles can');
end $$;

do $$ begin
  perform pg_temp.swap('assign_department_to_chief(text,text)', $x$kind = 'department') then$x$, $x$kind in ('department', 'campus')) then$x$);
  perform pg_temp.swap('assign_department_to_chief(text,text)', 'No such department.', 'No such department or campus.');
end $$;

-- ------------------------------------------------------------------ giving and ending a role
-- Why this person may not staff this unit with this role, or null. The one rule for giving a role and ending it.
create function _staffing_problem(p_person uuid, p_unit text, p_rank int) returns text
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); u org_units; boss boolean; mine int; word text;
begin
  select * into u from org_units where id = p_unit;
  word := case u.kind when 'campus' then 'campus' else 'department' end;
  boss := current_level() = 6 or chief_over(me, p_unit);
  mine := person_rank(me, p_unit);
  if p_person = me then return 'You can''t assign yourself a role.'; end if;
  if not boss and mine < 5 then
    return case word when 'campus' then 'Only the campus''s principal, the chief over it or the System Architect staffs it.' else 'Only the department''s Director, its chief or the System Architect staffs it.' end;
  end if;
  if not boss and p_rank >= mine then return 'You can assign only roles below your own.'; end if;
  if (select level from people where id = p_person) = 6 then return format('The System Architect can''t hold a %s role.', word); end if;
  return null;
end $$;

create or replace function staff_department(p_person uuid, p_department text, p_role text, p_supervisor uuid default null, p_ends date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); unit text := _unit_for(p_department); u org_units; b text := (select base from roles where name = p_role); why text;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if b is null then return jsonb_build_object('allowed', false, 'reason', 'Unknown job title: ' || coalesce(p_role, '(none)')); end if;
  why := _staffing_problem(p_person, coalesce(unit, p_department), role_rank(b));
  if why is not null then return refuse('core.staff.assign', why, p_department); end if;
  select * into u from org_units where id = unit;
  if u.id is null or u.kind not in ('department', 'campus') then
    return jsonb_build_object('allowed', false, 'reason', 'No department or campus called ' || p_department || '.');
  end if;
  if not exists (select 1 from people where id = p_person) then return jsonb_build_object('allowed', false, 'reason', 'No such person.'); end if;
  if u.kind = 'campus' and b in ('Manager', 'Assistant Director', 'Director') then
    return refuse('core.staff.assign', format('%s is a department title. At a campus use a campus title, or Clerk or Specialist for office staff.', p_role), unit);
  end if;
  if _access_state(p_person) = 'ended' then
    return refuse('core.staff.assign', 'Their access ended when they left. Hire them again in Human Resource first.', unit);
  end if;
  insert into role_assignments (person_id, department_id, role, supervisor, ends, assigned_by)
    values (p_person, unit, p_role, p_supervisor, p_ends, me)
    on conflict (person_id, department_id) do update set role = excluded.role, supervisor = excluded.supervisor,
      ends = excluded.ends, assigned_by = excluded.assigned_by, starts = least(role_assignments.starts, current_date);
  if u.kind = 'campus' then perform _campus_head(unit, case when b = 'Principal' then p_person end); end if;
  perform write_audit('core.staff.assign', 'Allowed', format('%s %s %s', p_person, unit, p_role));
  perform _publish('core.staff.assigned', jsonb_build_object('person', p_person, 'department', unit, 'role', p_role), null);
  return jsonb_build_object('allowed', true, 'department', unit);
end $$;

-- A campus's head is one of its principals. A head someone named on the org chart stays while they still lead it.
create function _campus_head(p_unit text, p_new uuid) returns void language plpgsql security definer set search_path = public as $$
declare now_head uuid := (select head_person from org_units where id = p_unit); holds boolean;
begin
  holds := now_head is not null and _access_state(now_head) is distinct from 'ended'
    and exists (select 1 from role_assignments a join roles r on r.name = a.role where a.person_id = now_head and a.department_id = p_unit and assignment_active(a) and r.base = 'Principal');
  if holds then return; end if;
  -- Nobody leads it now: the new principal, or another who holds the role. A head with no role here was named by hand and stays.
  if now_head is not null and p_new is null and not exists (select 1 from role_assignments where person_id = now_head and department_id = p_unit) then return; end if;
  update org_units set head_person = coalesce(p_new, (select a.person_id from role_assignments a join roles r on r.name = a.role
     where a.department_id = p_unit and assignment_active(a) and r.base = 'Principal' and _access_state(a.person_id) is null order by a.starts, a.person_id limit 1))
   where id = p_unit;
end $$;

-- The System Architect's own path refuses someone who left, too
do $$ begin
  perform pg_temp.swap('assign_role(uuid,text,text,uuid,date)', $x$  insert into role_assignments (person_id$x$, $x$  if _access_state(p_person) = 'ended' then
    return refuse('system.role.assign', 'Their access ended when they left. Hire them again in Human Resource first.', p_department);
  end if;
  insert into role_assignments (person_id$x$);
end $$;

create function end_staff_role(p_person uuid, p_department text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); unit text := _unit_for(p_department); a role_assignments; why text; n int; u org_units;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  select * into u from org_units where id = unit;
  select * into a from role_assignments where person_id = p_person and department_id = unit;
  why := _staffing_problem(p_person, coalesce(unit, p_department), role_rank((select base from roles where name = a.role)));
  if why is not null then return refuse('core.staff.assign', replace(why, 'You can''t assign yourself a role.', 'You can''t end your own role.'), p_department); end if;
  if a.id is null or not assignment_active(a) then return jsonb_build_object('allowed', false, 'reason', 'They hold no role there.'); end if;
  update role_assignments set ends = current_date - 1, starts = least(starts, current_date - 1), assigned_by = me where id = a.id;
  if u.kind = 'campus' then perform _campus_head(unit, null); end if;
  -- Classes are the schedule's to change, so they are counted and said, not dropped in the middle of a term
  select count(*) into n from class_staff s join classes c on c.id = s.class
   where s.person = p_person and u.location is not null and c.campus = u.location and (s.ends_on is null or s.ends_on >= current_date);
  perform write_audit('core.staff.assign', 'Allowed', format('%s %s ended', p_person, unit));
  perform _publish('core.staff.ended', jsonb_build_object('person', p_person, 'department', unit, 'role', a.role), null);
  return jsonb_build_object('allowed', true, 'classes', n,
    'note', case when n > 0 then format('They are still on %s at %s. Change that in the schedule.', case n when 1 then '1 class' else n || ' classes' end, u.name) end);
end $$;

-- ------------------------------------------------------------------ the principal's team, on the website and the phone
do $$ begin
  perform pg_temp.swap('campus_app_access()', $x$where r.base in ('Teacher', 'Instructional Aide', 'Attendance Clerk', 'Administrative Assistant', 'Counselor',
                                  'Assistant Principal', 'Principal', 'Director'))$x$,
    $x$where (r.base = any (_campus_bases()) or r.base in ('Clerk', 'Specialist')) and r.base <> 'Substitute'
                   and (coalesce(current_level(), 0) = 6 or role_rank(r.base) < person_rank(me, dept)))$x$);
end $$;

-- ------------------------------------------------------------------ the files
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('org_units', 'Org chart', 'Board, superintendent, chiefs, departments and campuses, and who each reports to. Load the campuses on Shared records first, and this before people.', 'System Architect', '[{"name": "id", "required": true, "type": "text", "help": "Short id, letters, digits and _ only. Never changes. A campus''s id starts with campus_.", "example": "maintenance"}, {"name": "name", "required": true, "type": "text", "help": "Name people see.", "example": "Maintenance"}, {"name": "kind", "required": true, "type": "board | superintendent | chief | department | campus", "help": "What it is.", "example": "department"}, {"name": "reports_to", "required": false, "type": "org unit id", "help": "The unit above it. A department or a campus reports to a chief.", "example": "coo"}, {"name": "head_email", "required": false, "type": "email", "help": "The head''s email; that person must be loaded too (load people, then re-run).", "example": "dana.reyes@district.example"}, {"name": "location_key", "required": false, "type": "location key", "help": "For a campus: its key on Shared records.", "example": ""}]'::jsonb, 1),
  ('roles', 'Job titles', 'Job titles and the base role each works at. Base roles set what a title may do: Clerk enters, Specialist corrects, Manager+ approves within a limit, Director staffs. A campus title works at a campus role, such as Teacher or Counselor.', 'System Architect', '[{"name": "title", "required": true, "type": "text", "help": "Job title as people know it.", "example": "HVAC Supervisor"}, {"name": "base_role", "required": true, "type": "Clerk | Specialist | Manager | Assistant Director | Director | Principal | Assistant Principal | Counselor | Administrative Assistant | Attendance Clerk | Teacher | Instructional Aide | Substitute", "help": "The role it works at.", "example": "Manager"}]'::jsonb, 2),
  ('people', 'Staff and accounts', 'Staff, their level, and their role in a department or at a campus. Someone who works at two campuses gets a row for each. When someone signs in with this email, their account links automatically.', 'System Architect', '[{"name": "email", "required": true, "type": "email", "help": "District email. Unique.", "example": "dana.reyes@district.example"}, {"name": "full_name", "required": true, "type": "text", "help": "", "example": "Dana Reyes"}, {"name": "title", "required": false, "type": "text", "help": "Display title.", "example": "Director of Maintenance"}, {"name": "level", "required": true, "type": "0-6", "help": "0 trustee, 1-4 staff (4 = chief), 5 superintendent, 6 system architect.", "example": "3"}, {"name": "employee_id", "required": false, "type": "text", "help": "HR id, for matching to payroll.", "example": "E10442"}, {"name": "department", "required": false, "type": "org unit id or campus key", "help": "Department or campus for the role below. A campus can be given by its location key, such as RBE.", "example": "maintenance"}, {"name": "job_title", "required": false, "type": "job title", "help": "From the Job titles sheet, or a campus title such as Teacher. Required with department.", "example": "Director"}, {"name": "supervisor_email", "required": false, "type": "email", "help": "Who they report to. Load supervisors first or re-run.", "example": "owen.park@district.example"}, {"name": "role_ends", "required": false, "type": "date YYYY-MM-DD", "help": "For temporary assignments.", "example": ""}]'::jsonb, 3)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
do $$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$_cell(r,'reports_to'), _cell(r,'head_email')));$x$, $x$_cell(r,'reports_to'), _cell(r,'head_email'), _cell(r,'location_key')));$x$);
end $$;

grant execute on function save_org_unit(text, text, text, text, text, text), end_staff_role(uuid, text) to authenticated;
revoke all on function save_org_unit(text, text, text, text, text, text), end_staff_role(uuid, text) from public, anon;

select _hand_functions_to_app();
