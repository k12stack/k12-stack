-- 0560: who may message families and staff: their own campus or department (owner's decisions, 2026-12-22).
--
-- The owner's words: "Limit to their campus or department." (families), then "Limit staff too" (staff).
--
-- What was allowed. Since 0147 (kept by 0302), a Manager or above in any department, or any chief, could draft and send
-- a message to the families of any campus, and to the staff of any campus; a class's families and one student's family
-- were open to anyone at level 2 or above (Teaching and Learning only checked that a class's sender worked at that
-- campus). Anyone with the draft authority could also count any campus's families and any staff audience.
-- (A department's staff was already its own Managers' and its chief's, and all staff Communications' only.)
--
-- FAMILIES. Who may now, in plain roles:
--   - Communications' own staff (a role in the Communications department, or the chief over it): every family, as
--     before. (Sending still needs a Manager or above there, as before: a Specialist drafts.)
--   - A principal or assistant principal (Manager rank or above at a campus), the chief over a campus, and the Director
--     of Campus Services (who serves every campus): the families of their own campus or campuses, and a class there.
--   - Transportation's Managers and above, and the chief over Transportation: the families of bus riders (every rider,
--     or one route's), a new audience kind (guardians_riders), and one rider's family.
--   - Student Services' Managers and above, and the chief over Student Services: one student's family, for a student
--     with an open special program case (special education, 504, emergent bilingual, gifted). A case manager or a
--     member of the case's team: that student's family.
--   - The teacher (or co-teacher) of a class: that class's families, and one student's family for a student in it.
--   - A chief: the union of the campuses and departments they are over.
--   - Every other department (Maintenance, Construction, Facility Rentals, Finance, Purchasing, Payroll, Human
--     Resources, Technology, Energy, Curriculum and Instruction, Federal Programs, Planning, Safety, Board Services,
--     Public Information, Educator Effectiveness): no family audience of its own. They ask Communications.
--   - The Superintendent reads everything but sends no family message from this stack, as before (0302); the count of
--     a family audience is now theirs only where they could send to it.
--
-- STAFF. Who may now, in plain roles:
--   - Communications' own staff, and the chief over Communications: all staff, any department's, any campus's, as
--     before (sending needs a Manager or above there, as before).
--   - A department's Managers and above: that department's staff (and the staff of any department under it), as before.
--   - A principal or assistant principal: their own campus's staff. The Director of Campus Services: every campus's.
--     (Before, any Manager or above anywhere, or any chief, could message any campus's staff. That is what changes.)
--   - A chief: the staff of the departments and campuses they are over.
--   - Human Resources: a Manager or above in Human Resources, or the chief over it, messages all staff, any campus's
--     or any department's (the owner's "Let HR reach all staff", 2026-12-23), so benefits and other HR notices reach
--     everyone. It is a row in the district's approver list (Communications: send to all staff, for the Human Resources
--     department), so a district can take it away there. Families stay as they are for HR: none of its own.
--   - Everyone else, the Superintendent included: no staff audience of their own (as before: none could send one).
--     Payroll, Technology, Safety and the other departments message their own staff; for all staff, or another
--     campus's or department's, they ask Communications (all staff was already Communications' only).
--   - A message to more people than the approval size still waits for Communications to approve it, HR's included.
--   - No program sends staff messages through this stack by itself: other stacks' notices (pay, absences, to-dos) go
--     through the app's own notices, which this does not touch.
--
-- Emergency alerts (the named senders) are unchanged: a named sender counts any audience before sending an alert.
-- A campus's staff is now found by the campus's key (RBE), the way the forms offer it, as well as by its org unit
-- (campus_rbe); by key it used to find nobody.
-- The same rules are checked when a message is drafted, sent or scheduled, approved, counted, and again when a
-- scheduled message's time comes (a message no Communications person approved goes back to a draft if its drafter may
-- no longer reach those people). Each refusal says, in two plain sentences, "You can message families of your own
-- campus or department. Ask the Communications department to send to other families." or "You can message staff of
-- your own campus or department. Ask the Communications department to send to other staff.", and is in the audit log.
-- The website's and the phone's New message forms offer only the audiences the person may reach, from one server
-- function (comm_audience_choices), so nobody meets the refusal by surprise.
-- Each function below is its latest definition (0147, 0148, 0301 or 0302, with 0534's and 0547's changes) with only the
-- access check (and the new audience kind) added; signatures, grants and owners are unchanged. Written as 0303 and
-- renumbered to run after 0534 (communications on its own) and 0547 (phone setup screens), which change the same
-- functions: their changes are carried here, so nothing of theirs is lost on a database that already has them.

-- ------------------------------------------------------------------ Human Resources may send to all staff
-- The approver rule 0147 made for Communications, for the Human Resources department too, in each district that has
-- one (the demo adds it with its departments, demo_comms.sql). A new district copies it with its Human Resources
-- department (0014). check_authority reads both rows; each names its own department.
insert into authority_rules (action, role_min, level_min, note, department, org_id)
select 'communications.message.district', 'Manager', null, 'Human Resources: Manager and above send to all staff', 'human_resources', o.id
  from organizations o
 where exists (select 1 from org_units u where u.org_id = o.id and u.id = 'human_resources')
   and not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'communications.message.district' and r.department = 'human_resources');

-- ------------------------------------------------------------------ the new audience kind: bus riders' families
alter table comm_audiences drop constraint comm_audiences_kind_check;
alter table comm_audiences add constraint comm_audiences_kind_check
  check (kind in ('staff_all', 'staff_department', 'staff_campus', 'guardians_campus', 'guardians_class', 'guardians_student', 'guardians_riders'));

-- Transportation: the students with a bus assignment today ({"route": "<route id>"} for one route's), the ids only.
-- Their families come from Student Records, with parent rights applied, like every family audience.
create or replace function transportation_riders_audience(p_args jsonb) returns table (person uuid, channel_hints jsonb)
language sql stable security definer set search_path = public as $$
  select distinct r.student, jsonb_build_object('kind', 'student')
    from tr_riders r
    join tr_assignments a on a.rider = r.id and a.starts_on <= current_date and (a.ends_on is null or a.ends_on >= current_date)
    join tr_runs x on x.id = a.run
   where r.enrolled
     and (nullif(p_args ->> 'route', '') is null or x.route::text = p_args ->> 'route')
$$;
revoke all on function transportation_riders_audience(jsonb) from public, anon, authenticated;

-- ------------------------------------------------------------------ who serves which families
-- The refusal, the same words everywhere.
create or replace function _comm_family_no() returns text language sql immutable set search_path = public as $$
  select 'You can message families of your own campus or department. Ask the Communications department to send to other families.'::text
$$;

-- Communications' own staff, for any person (0302's _comm_editor is the signed-in person's).
create or replace function _comm_person_editor(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people p
                  where p.id = p_person and p.active and p.level between 1 and 5
                    and exists (select 1 from unnest(app_departments('communications')) d(id)
                                 where person_rank(p.id, d.id) >= 1 or chief_over(p.id, d.id)))
$$;

-- Human Resources' leaders, for any person: whoever the approver list lets send to all staff for Human Resources
-- (a Manager or above there, or the chief over it, delegations included). They reach every staff audience.
create or replace function _comm_person_hr(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select p_person is not null and exists (select 1 from people p where p.id = p_person and p.active and p.level between 1 and 5)
     and exists (select 1 from org_units u where u.id = 'human_resources' and u.org_id = current_org())
     and check_authority(p_person, 'communications.message.district', 'human_resources') is null
$$;

-- A department's leaders: a Manager or above there, or the chief over it.
create or replace function _comm_serves(p_person uuid, p_department text) returns boolean
language sql stable security definer set search_path = public as $$
  select person_rank(p_person, p_department) >= role_rank('Manager') or chief_over(p_person, p_department)
$$;

-- The campuses whose families a person leads: the campus scope (0061, 0224), kept to its leaders: a Manager rank or
-- above at the campus (a principal or assistant principal), the chief over it, or the Director of Campus Services.
-- (Not the Superintendent's read-everything access: that is for reading.)
create or replace function _comm_family_campuses(p_person uuid) returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct u.location), '{}') from org_units u
   where u.kind = 'campus' and u.location is not null and u.location = any (campus_scope(p_person))
     and (person_rank(p_person, u.id) >= role_rank('Manager') or chief_over(p_person, u.id)
          or exists (select 1 from role_assignments a join roles r on r.name = a.role
                      where a.person_id = p_person and a.department_id = 'campus_services' and assignment_active(a) and r.base = 'Director'))
$$;

-- Whether a person may reach these families. True for a staff audience (those keep their own rule).
create or replace function _comm_family_reach(p_person uuid, p_kind text, p_ref text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare camps uuid[]; id_ uuid;
begin
  if p_kind is null or p_kind not in ('guardians_campus', 'guardians_class', 'guardians_student', 'guardians_riders') then return true; end if;
  if p_person is null or not exists (select 1 from people where id = p_person and active and level between 1 and 5) then return false; end if;
  if _comm_person_editor(p_person) then return true; end if;
  if p_kind = 'guardians_riders' then return _comm_serves(p_person, 'transportation'); end if;
  camps := _comm_family_campuses(p_person);
  if p_kind = 'guardians_campus' then
    return exists (select 1 from records r where r.kind = 'location' and r.key = p_ref and r.id = any (camps));
  end if;
  if coalesce(p_ref, '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then return false; end if;
  id_ := p_ref::uuid;
  if p_kind = 'guardians_class' then
    return exists (select 1 from classes c where c.id = id_ and c.status = 'active'
                     and (c.campus = any (camps)
                          or exists (select 1 from class_staff st where st.class = c.id and st.person = p_person and st.role in ('teacher', 'co_teacher')
                                       and st.starts_on <= current_date and (st.ends_on is null or st.ends_on >= current_date))));
  end if;
  -- One student's family
  return exists (select 1 from students s where s.id = id_ and (
      s.campus = any (camps)
      or exists (select 1 from class_enrollments e join classes c on c.id = e.class and c.status = 'active'
                   join class_staff st on st.class = e.class and st.person = p_person and st.role in ('teacher', 'co_teacher')
                                      and st.starts_on <= current_date and (st.ends_on is null or st.ends_on >= current_date)
                  where e.student = s.id and (e.ends_on is null or e.ends_on >= current_date))
      or (_comm_serves(p_person, 'transportation')
          and exists (select 1 from tr_riders r join tr_assignments a on a.rider = r.id
                       where r.student = s.id and r.enrolled and a.starts_on <= current_date and (a.ends_on is null or a.ends_on >= current_date)))
      or exists (select 1 from program_cases pc where pc.student = s.id and pc.status not in ('Not eligible', 'Exited', 'Closed')
                   and (_comm_serves(p_person, 'student_services') or pc.case_manager = p_person
                        or exists (select 1 from program_team t where t."case" = pc.id and t.person = p_person)))));
end $$;
revoke all on function _comm_family_no(), _comm_person_editor(uuid), _comm_serves(uuid, text), _comm_family_campuses(uuid),
  _comm_family_reach(uuid, text, text) from public, anon, authenticated;

-- ------------------------------------------------------------------ who serves which staff (the owner's "Limit staff too")
create or replace function _comm_staff_no() returns text language sql immutable set search_path = public as $$
  select 'You can message staff of your own campus or department. Ask the Communications department to send to other staff.'::text
$$;

-- The org unit a staff audience means: a department's (or a campus unit's) id as given; a campus by its key (RBE), the
-- way the forms offer it, or by its org unit id (campus_rbe). Null when there is no such unit.
create or replace function _comm_staff_unit(p_kind text, p_ref text) returns text
language sql stable security definer set search_path = public as $$
  select case p_kind
    when 'staff_department' then (select u.id from org_units u where u.id = p_ref and u.kind in ('department', 'campus'))
    when 'staff_campus' then coalesce((select u.id from org_units u where u.id = p_ref and u.kind = 'campus'),
                                      (select u.id from org_units u join records r on r.id = u.location
                                        where u.kind = 'campus' and r.kind = 'location' and r.key = p_ref order by u.id limit 1)) end
$$;

-- A unit and the departments or campuses above it (a sub-department's line up to its department), nearest first.
create or replace function _comm_unit_line(p_unit text) returns text[]
language sql stable security definer set search_path = public as $$
  with recursive l(org, id, up, depth) as (
    select u.org_id, u.id, u.reports_to, 0 from org_units u where u.id = p_unit and u.org_id = current_org() and u.kind in ('department', 'campus')
    union all
    select u.org_id, u.id, u.reports_to, l.depth + 1 from org_units u join l on u.org_id = l.org and u.id = l.up
     where l.depth < 20 and u.kind in ('department', 'campus'))
  select array_agg(id order by depth) from l
$$;

-- The department a staff message is authorized against (the same rule as 0147): for a department's staff, the nearest
-- unit in its line the person may send for, else Communications; for all staff, Communications; for a campus, none.
-- Human Resources' leaders (not Communications' own) send for Human Resources where Communications would be named.
create or replace function _comm_staff_dept(p_person uuid, p_kind text, p_ref text) returns text
language sql stable security definer set search_path = public as $$
  select case when p_kind = 'staff_department'
                then coalesce((select l.id from unnest(_comm_unit_line(p_ref)) with ordinality l(id, n)
                                where check_authority(p_person, _comm_scope_action(p_kind), l.id) is null order by l.n limit 1),
                              case when not _comm_person_editor(p_person) and _comm_person_hr(p_person) then 'human_resources' else 'communications' end)
              when p_kind = 'staff_all'
                then case when not _comm_person_editor(p_person) and _comm_person_hr(p_person) then 'human_resources' else 'communications' end end
$$;

-- Whether a person may reach these staff. True for a family audience (those keep their own rule).
--   Communications' own staff and Human Resources' leaders: every staff audience. All staff: otherwise only who may
--   send for Communications.
--   A department's or campus's staff: a Manager or above there or in a unit above it, the chief over it (the district's
--   own approver rule, check_authority, delegations included), or, for a campus, the Director of Campus Services.
create or replace function _comm_staff_reach(p_person uuid, p_kind text, p_ref text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare u text; act text := _comm_scope_action(p_kind);
begin
  if p_kind is null or p_kind not in ('staff_all', 'staff_department', 'staff_campus') then return true; end if;
  if p_person is null or not exists (select 1 from people where id = p_person and active and level between 1 and 5) then return false; end if;
  if _comm_person_editor(p_person) or _comm_person_hr(p_person) then return true; end if;
  if p_kind = 'staff_all' then return check_authority(p_person, act, 'communications') is null; end if;
  u := _comm_staff_unit(p_kind, p_ref);
  if u is null then return false; end if;
  if exists (select 1 from unnest(_comm_unit_line(u)) l(id) where check_authority(p_person, act, l.id) is null) then return true; end if;
  return exists (select 1 from org_units x where x.id = u and x.kind = 'campus' and x.location = any (_comm_family_campuses(p_person)));
end $$;

-- A person the district names to send emergency alerts (Communications settings): they count any audience before an
-- alert, as before. (Alerts themselves keep their own rule, 0147.)
create or replace function _comm_alert_sender() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people p, jsonb_array_elements_text(coalesce(_setting('comm_alert_senders'), '[]')) x
                  where p.id = current_person_id() and p.active and lower(p.email) = lower(x))
$$;
revoke all on function _comm_person_hr(uuid), _comm_staff_no(), _comm_staff_unit(text, text), _comm_unit_line(text), _comm_staff_dept(uuid, text, text),
  _comm_staff_reach(uuid, text, text), _comm_alert_sender() from public, anon, authenticated;

-- ------------------------------------------------------------------ _comm_scope_action (0147): bus riders as a campus
create or replace function _comm_scope_action(p_kind text) returns text language sql immutable set search_path = public as $$
  select case when p_kind in ('staff_all') then 'communications.message.district'
              when p_kind in ('staff_department', 'staff_campus', 'guardians_campus', 'guardians_riders') then 'communications.message.campus'
              else 'communications.message.class' end
$$;

-- ------------------------------------------------------------------ _comm_recipients (0147): and bus riders; a campus's staff by key
create or replace function _comm_recipients(p_kind text, p_ref text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare studs jsonb; raw jsonb; wrong text := _comm_ref_problem(p_kind, p_ref);
begin
  if wrong is not null then raise exception '%', wrong; end if;
  case p_kind
    when 'staff_all' then raw := call_provider('audience', 'core.staff', '{"scope":"all"}');
    when 'staff_department' then raw := call_provider('audience', 'core.staff', jsonb_build_object('scope', 'department', 'id', p_ref));
    when 'staff_campus' then raw := call_provider('audience', 'core.staff', jsonb_build_object('scope', 'campus', 'id', coalesce(_comm_staff_unit(p_kind, p_ref), p_ref)));
    when 'guardians_campus' then raw := call_provider('audience', 'student.guardians', jsonb_build_object('campus', _comm_campus(trim(p_ref))));
    when 'guardians_student' then raw := call_provider('audience', 'student.guardians', jsonb_build_object('students', (select jsonb_agg(id) from students where id::text = lower(trim(p_ref)) or local_id = trim(p_ref))));
    when 'guardians_class' then
      if not exists (select 1 from core_providers where kind = 'audience' and key = 'learning.class_students') then
        raise exception 'Teaching and Learning is not supplying class lists here.';
      end if;
      studs := (select coalesce(jsonb_agg(x -> 'person'), '[]') from jsonb_array_elements(call_provider('audience', 'learning.class_students', jsonb_build_object('class', p_ref))) x);
      raw := call_provider('audience', 'student.guardians', jsonb_build_object('students', studs));
    when 'guardians_riders' then
      if not exists (select 1 from core_providers where kind = 'audience' and key = 'transportation.riders') then
        raise exception 'Transportation is not supplying bus riders here.';
      end if;
      studs := (select coalesce(jsonb_agg(x -> 'person'), '[]') from jsonb_array_elements(call_provider('audience', 'transportation.riders', jsonb_build_object('route', p_ref))) x);
      raw := call_provider('audience', 'student.guardians', jsonb_build_object('students', studs));
    else raise exception 'Unknown audience %', p_kind;
  end case;
  return (select coalesce(jsonb_agg(jsonb_build_object('person', x -> 'person', 'kind', coalesce(x -> 'channel_hints' ->> 'kind', 'staff'),
            'email', x -> 'channel_hints' ->> 'email', 'language', coalesce(x -> 'channel_hints' ->> 'language', 'en'),
            'name', x -> 'channel_hints' ->> 'name')), '[]') from jsonb_array_elements(raw) x);
end $$;

-- ------------------------------------------------------------------ Teaching and Learning's class list (0147)
-- As before, for the class's own staff or someone with the campus; now also for Communications' staff and the
-- campus's leaders above it (the chief, the Director of Campus Services), who may message the class's families, and
-- for the five-minute send of a scheduled message, which runs with no one signed in and was checked when it was
-- scheduled. Without this, a class message Communications approved, or one sent at its scheduled time, reached nobody.
create or replace function learning_class_students_audience(p_args jsonb) returns table (person uuid, channel_hints jsonb)
language sql stable security definer set search_path = public as $$
  select e.student, jsonb_build_object('kind', 'student')
    from class_enrollments e join classes c on c.id = e.class
   where c.id = (p_args ->> 'class')::uuid
     and (e.ends_on is null or e.ends_on >= current_date)
     and (exists (select 1 from class_staff st where st.class = c.id and st.person = current_person_id()
                   and (st.ends_on is null or st.ends_on >= current_date))
          or exists (select 1 from role_assignments a join org_units u on u.id = a.department_id
                      join records r on r.id = u.location
                      where a.person_id = current_person_id() and u.kind = 'campus' and r.id = c.campus and assignment_active(a))
          or c.campus = any (campus_scope(current_person_id()))
          or _comm_editor()
          or current_person_id() is null)
$$;
revoke all on function learning_class_students_audience(jsonb) from public, anon, authenticated;

-- ------------------------------------------------------------------ _comm_reach (0302): and the family and staff rules
-- Whether the signed-in person may send to an audience: null if they may, or the reason they may not. A Manager or
-- chief refused a staff audience (another campus's, another department's, all staff) gets the staff sentence.
create or replace function _comm_reach(p_kind text, p_ref text) returns text
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); act text := _comm_scope_action(p_kind); why text;
begin
  if me is null then return 'You are not signed in.'; end if;
  if p_kind is null or p_kind not in ('staff_all', 'staff_department', 'staff_campus', 'guardians_campus', 'guardians_class', 'guardians_student', 'guardians_riders') then
    return 'Pick who it goes to.';
  end if;
  why := check_authority(me, act, _comm_staff_dept(me, p_kind, p_ref));
  if p_kind in ('staff_all', 'staff_department', 'staff_campus') then
    if why is null and not _comm_staff_reach(me, p_kind, p_ref) then return _comm_staff_no(); end if;
    if why is not null and check_authority(me, 'communications.message.campus') is null then return _comm_staff_no(); end if;
    return why;
  end if;
  if why is not null then return why; end if;
  if not _comm_family_reach(me, p_kind, p_ref) then return _comm_family_no(); end if;
  return null;
end $$;
revoke all on function _comm_reach(text, text) from public, anon, authenticated;

-- ------------------------------------------------------------------ preview_audience (0302): families and staff you may reach
-- The count is for who may send to the audience; a named emergency alert sender counts any audience before an alert.
create or replace function preview_audience(p_kind text, p_ref text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r jsonb;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _comm_alert_sender() then
    if not _comm_family_reach(current_person_id(), p_kind, p_ref) then
      return refuse('communications.message.reach', _comm_family_no(), concat_ws('; ', 'count', p_kind, p_ref));
    end if;
    if not _comm_staff_reach(current_person_id(), p_kind, p_ref) then
      return refuse('communications.message.reach', _comm_staff_no(), concat_ws('; ', 'count', p_kind, p_ref));
    end if;
  end if;
  begin r := _comm_recipients(p_kind, p_ref);
  exception when others then return jsonb_build_object('allowed', false, 'reason', sqlerrm); end;
  if not _comm_editor() then
    return jsonb_build_object('allowed', true, 'count', jsonb_array_length(r), 'names', false,
      'note', 'Only the number of people is shown. Who they are is for the Communications department.');
  end if;
  return jsonb_build_object('allowed', true, 'count', jsonb_array_length(r),
    'recipients', (select coalesce(jsonb_agg(jsonb_build_object('name', x ->> 'name', 'kind', x ->> 'kind', 'language', x ->> 'language')), '[]')
                     from (select x from jsonb_array_elements(r) x limit 500) y(x)));
end $$;

-- ------------------------------------------------------------------ draft_message (0302): the family and staff refusals' words
create or replace function draft_message(p_title text, p_body text, p_audience text, p_ref text default null,
                                         p_channels text[] default '{inapp,email}', p_language text default 'en')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ text; why text;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _comm_editor() then
    why := _comm_reach(p_audience, p_ref);
    if why is not null then
      return refuse('communications.message.draft', case when why in (_comm_family_no(), _comm_staff_no()) then why
                      else 'You can draft a message only to people you may send it to, and this audience is not one of them. Pick your own department''s staff, or ask the Communications department to write it.' end,
                    concat_ws('; ', p_audience, p_ref, why));
    end if;
  end if;
  if coalesce(trim(p_title), '') = '' or coalesce(trim(p_body), '') = '' then
    return refuse('communications.message.draft', 'A message needs a title and what it says.');
  end if;
  if 'sms' = any (p_channels) then
    return refuse('communications.message.draft', 'Texts: Pause and confirm. The law on school texts and the district''s directory information policy (C-01) have not been supplied, so messages go by email and in the app only. UNVERIFIED — LEGAL REVIEW REQUIRED.');
  end if;
  insert into comm_messages (title, body, language, audience, ref, channels, drafted_by)
    values (trim(p_title), _mask_numbers(trim(p_body)), coalesce(p_language, 'en'), p_audience, p_ref, coalesce(p_channels, '{inapp,email}'), current_person_id())
    returning id into id_;
  insert into comm_message_versions (message, language, title, body, drafted_by, approved_by, approved_at)
    values (id_, coalesce(p_language, 'en'), trim(p_title), _mask_numbers(trim(p_body)), current_person_id(), current_person_id(), now());
  perform write_audit('communications.message.draft', 'Allowed', id_);
  return a || jsonb_build_object('id', id_);
end $$;

-- ------------------------------------------------------------------ submit_message (0147): sent or scheduled, families and staff
create or replace function submit_message(p_message text, p_send_at timestamptz default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; m comm_messages; cnt int; over int := coalesce((_setting('comm_approval_over') #>> '{}')::int, 25); sent int;
begin
  select * into m from comm_messages where id = p_message for update;
  if not found or m.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', 'Only a draft can be sent.'); end if;
  if m.drafted_by <> current_person_id() then return jsonb_build_object('allowed', false, 'reason', 'Only whoever drafted it sends it for approval.'); end if;
  -- Staff: only those of the sender's own campus or department (0560), now or at a later time.
  if m.audience in ('staff_all', 'staff_department', 'staff_campus') and _comm_reach(m.audience, m.ref) = _comm_staff_no() then
    return refuse('communications.message.reach', _comm_staff_no(), concat_ws('; ', p_message, m.audience, m.ref, case when p_send_at is not null then 'scheduled' end));
  end if;
  -- A department's own Managers message its staff (and a department under it); Communications can message anyone's.
  a := authorize(_comm_scope_action(m.audience), _comm_staff_dept(current_person_id(), m.audience, m.ref));
  if not (a ->> 'allowed')::boolean then return a; end if;
  -- Families: only those of the sender's own campus or department (0560), now or at a later time.
  if not _comm_family_reach(current_person_id(), m.audience, m.ref) then
    return refuse('communications.message.reach', _comm_family_no(), concat_ws('; ', p_message, m.audience, m.ref, case when p_send_at is not null then 'scheduled' end));
  end if;
  begin cnt := jsonb_array_length(_comm_recipients(m.audience, m.ref));
  exception when others then return refuse('communications.message.send', sqlerrm, p_message); end;
  if cnt = 0 then return refuse('communications.message.send', case when m.audience like 'guardians%' and not exists (select 1 from student_guardians where active) then 'Nobody is in this audience. No family is on file yet: load Students, then Parents and guardians.'
         else 'Nobody is in this audience. Check it before sending.' end, p_message); end if;
  update comm_messages set recipients = cnt, send_at = p_send_at where id = p_message;
  if cnt > over then
    update comm_messages set status = 'Awaiting approval' where id = p_message;
    perform write_audit('communications.message.submit', 'Allowed', format('%s to %s people waits for approval (over %s)', p_message, cnt, over));
    return a || jsonb_build_object('id', p_message, 'status', 'Awaiting approval', 'recipients', cnt);
  end if;
  if p_send_at is not null and p_send_at > now() then
    update comm_messages set status = 'Scheduled' where id = p_message;
    return a || jsonb_build_object('id', p_message, 'status', 'Scheduled', 'recipients', cnt);
  end if;
  sent := _send_message(p_message);
  perform write_audit('communications.message.send', 'Allowed', format('%s sent to %s', p_message, sent));
  return a || jsonb_build_object('id', p_message, 'status', 'Sent', 'recipients', sent);
end $$;

-- ------------------------------------------------------------------ approve_message (0147): the approver's reach too
-- The approver is Communications (a Manager or above there, or the chief over it), who reach every family and all
-- staff; someone acting for them by a delegation reaches only the families and staff they could message themselves.
create or replace function approve_message(p_message text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; m comm_messages; sent int;
begin
  select * into m from comm_messages where id = p_message for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such message.'); end if;
  a := authorize('communications.message.approve', 'communications', null, array[m.drafted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if m.status <> 'Awaiting approval' then return refuse('communications.message.approve', 'This message is not waiting for approval.', p_message); end if;
  if not _comm_family_reach(current_person_id(), m.audience, m.ref) then
    return refuse('communications.message.reach', _comm_family_no(), concat_ws('; ', p_message, m.audience, m.ref, 'approve'));
  end if;
  if not _comm_staff_reach(current_person_id(), m.audience, m.ref) then
    return refuse('communications.message.reach', _comm_staff_no(), concat_ws('; ', p_message, m.audience, m.ref, 'approve'));
  end if;
  update comm_messages set approved_by = current_person_id(), approved_at = now(),
    status = case when send_at is not null and send_at > now() then 'Scheduled' else status end where id = p_message;
  if m.send_at is not null and m.send_at > now() then
    return a || jsonb_build_object('id', p_message, 'status', 'Scheduled');
  end if;
  sent := _send_message(p_message);
  perform write_audit('communications.message.approve', 'Allowed', format('%s approved and sent to %s', p_message, sent));
  return a || jsonb_build_object('id', p_message, 'status', 'Sent', 'recipients', sent);
end $$;

-- ------------------------------------------------------------------ comm_send_due (0147): checked again at its time, families and staff
-- A scheduled family or staff message no Communications person approved goes back to a draft, unsent, if its drafter
-- may no longer reach those people (they moved campus, say, or it was scheduled before 0560). Its Send then says why.
create or replace function comm_send_due() returns int language plpgsql security definer set search_path = public as $$
declare o uuid; m text; n int := 0; who uuid; kind_ text; ref_ text; ok_ boolean;
begin
  for o, m, who, kind_, ref_, ok_ in select org_id, id, drafted_by, audience, ref, approved_by is not null from comm_messages where status = 'Scheduled' and send_at <= now() loop
    perform set_config('k12.org', o::text, true);
    if not ok_ and not _comm_family_reach(who, kind_, ref_) then
      update comm_messages set status = 'Draft' where id = m;
      perform write_audit('communications.message.reach', 'Denied', concat_ws('; ', _comm_family_no(), m, kind_, ref_, 'held back at its send time'));
      continue;
    end if;
    if not ok_ and not _comm_staff_reach(who, kind_, ref_) then
      update comm_messages set status = 'Draft' where id = m;
      perform write_audit('communications.message.reach', 'Denied', concat_ws('; ', _comm_staff_no(), m, kind_, ref_, 'held back at its send time'));
      continue;
    end if;
    n := n + _send_message(m);
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;
revoke all on function comm_send_due() from public, anon, authenticated;

-- ------------------------------------------------------------------ save_comm_audience (0302): and bus riders
create or replace function save_comm_audience(p_name text, p_kind text, p_ref text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ uuid;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _comm_editor() then
    return refuse('communications.audience.save', 'Saved audiences belong to the Communications department. Ask them to save or change this one.', p_name);
  end if;
  if coalesce(trim(p_name), '') = '' or p_kind not in ('staff_all', 'staff_department', 'staff_campus', 'guardians_campus', 'guardians_class', 'guardians_student', 'guardians_riders') then
    return refuse('communications.audience.save', 'An audience needs a name and a kind: staff_all, staff_department, staff_campus, guardians_campus, guardians_class, guardians_student or guardians_riders.');
  end if;
  if p_kind not in ('staff_all', 'guardians_riders') and coalesce(trim(p_ref), '') = '' then
    return refuse('communications.audience.save', 'Say which department, campus, class or student it is for.');
  end if;
  if _comm_ref_problem(p_kind, p_ref) is not null then return refuse('communications.audience.save', _comm_ref_problem(p_kind, p_ref), p_name); end if;
  select id into id_ from comm_audiences where lower(name) = lower(trim(p_name));
  if id_ is null then
    insert into comm_audiences (name, kind, ref, saved_by) values (trim(p_name), p_kind, nullif(trim(p_ref), ''), current_person_id()) returning id into id_;
  else
    update comm_audiences set kind = p_kind, ref = nullif(trim(p_ref), ''), saved_by = current_person_id(), saved_at = now() where id = id_;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;
update import_kinds set columns = replace(columns::text, 'guardians_class | guardians_student"', 'guardians_class | guardians_student | guardians_riders"')::jsonb
 where kind = 'comm_audiences';

-- ------------------------------------------------------------------ the audiences a person may reach (website, phone)
-- What the New message form offers: the kinds this person may draft to, the departments, campuses, routes and classes
-- for each, and the kinds whose "which" is typed (a student's id; a class's id for Communications, who reach them all).
-- Communications' staff get everything they may draft to, as before; everyone else exactly what _comm_reach allows.
create or replace function _comm_choices() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); ed boolean; kinds jsonb := '[]'; lists jsonb := '{}'; typed jsonb := '{}'; l jsonb; k jsonb; n int;
begin
  if me is null or check_authority(me, 'communications.message.draft') is not null then
    return jsonb_build_object('everyone', false, 'kinds', '[]'::jsonb, 'lists', '{}'::jsonb, 'typed', '{}'::jsonb);
  end if;
  ed := _comm_editor();
  lists := jsonb_build_object(
    'staff_department', (select coalesce(jsonb_agg(jsonb_build_object('value', u.id, 'label', u.name) order by u.name collate "C"), '[]')
                           from org_units u where u.kind = 'department' and (ed or _comm_reach('staff_department', u.id) is null)),
    'staff_campus', (select coalesce(jsonb_agg(jsonb_build_object('value', r.key, 'label', u.name) order by u.name collate "C"), '[]')
                       from org_units u join records r on r.id = u.location
                      where u.kind = 'campus' and (ed or _comm_reach('staff_campus', r.key) is null)),
    'guardians_campus', (select coalesce(jsonb_agg(jsonb_build_object('value', r.key, 'label', u.name) order by u.name collate "C"), '[]')
                           from org_units u join records r on r.id = u.location
                          where u.kind = 'campus' and (ed or _comm_reach('guardians_campus', r.key) is null)),
    'guardians_riders', case when ed or _comm_reach('guardians_riders', null) is null
                          then (select coalesce(jsonb_agg(jsonb_build_object('value', ro.id, 'label', ro.name) order by ro.name collate "C"), '[]')
                                  from tr_routes ro where ro.active) end,
    'guardians_class', case when not ed then
                         (select coalesce(jsonb_agg(jsonb_build_object('value', c.id, 'label', c.name || coalesce(' (' || r.key || ')', '')) order by c.name collate "C", r.key collate "C"), '[]')
                            from (select c.* from classes c where c.status = 'active'
                                     and (c.campus = any (_comm_family_campuses(me))
                                          or exists (select 1 from class_staff st where st.class = c.id and st.person = me and st.role in ('teacher', 'co_teacher')
                                                       and st.starts_on <= current_date and (st.ends_on is null or st.ends_on >= current_date)))
                                   limit 500) c
                            left join records r on r.id = c.campus
                           where _comm_reach('guardians_class', c.id::text) is null) end);
  if ed then
    typed := jsonb_build_object('guardians_class', 'Type the class''s id, from Teaching and Learning.',
                                'guardians_student', 'Type the student''s id, from Student Records.');
  elsif check_authority(me, 'communications.message.class') is null
        and (cardinality(_comm_family_campuses(me)) > 0 or _comm_serves(me, 'transportation') or _comm_serves(me, 'student_services')
             or exists (select 1 from class_staff st where st.person = me and st.role in ('teacher', 'co_teacher')
                          and st.starts_on <= current_date and (st.ends_on is null or st.ends_on >= current_date))
             or exists (select 1 from program_cases pc where pc.status not in ('Not eligible', 'Exited', 'Closed')
                          and (pc.case_manager = me or exists (select 1 from program_team t where t."case" = pc.id and t.person = me)))) then
    typed := jsonb_build_object('guardians_student', 'Type the student''s id, from Student Records. It must be a student of your campus, your class or your department''s.');
  end if;
  for k in select x from jsonb_array_elements(_gc_kinds_here()) x loop
    l := lists -> (k ->> 'value');
    n := case when jsonb_typeof(l) = 'array' then jsonb_array_length(l) else 0 end;
    if (k ->> 'value') = 'staff_all' then
      if ed or _comm_reach('staff_all', null) is null then kinds := kinds || jsonb_build_array(k); end if;
    elsif (k ->> 'value') = 'guardians_riders' then
      if l is not null and l <> 'null'::jsonb then kinds := kinds || jsonb_build_array(k); end if;
    elsif typed ? (k ->> 'value') or n > 0 then
      kinds := kinds || jsonb_build_array(k);
    end if;
  end loop;
  return jsonb_build_object('everyone', ed, 'kinds', kinds,
    'lists', (select coalesce(jsonb_object_agg(key, value), '{}') from jsonb_each(lists) where case when jsonb_typeof(value) = 'array' then jsonb_array_length(value) > 0 else false end),
    'typed', typed);
end $$;
revoke all on function _comm_choices() from public, anon, authenticated;

-- The website's New message form reads it here; the phone's form is built from it on the server (_gc_compose_action).
create or replace function comm_audience_choices() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to write a message.'); end if;
  return jsonb_build_object('allowed', true) || _comm_choices();
end $$;
revoke all on function comm_audience_choices() from public, anon;
grant execute on function comm_audience_choices() to authenticated;

-- ------------------------------------------------------------------ the phone's words for audiences (0301)
create or replace function _gc_kinds() returns jsonb
language sql immutable set search_path = public as $$
  select '[{"value": "staff_all", "label": "All staff"}, {"value": "staff_department", "label": "A department''s staff"},
           {"value": "staff_campus", "label": "A campus''s staff"}, {"value": "guardians_campus", "label": "A campus''s families"},
           {"value": "guardians_class", "label": "A class''s families"}, {"value": "guardians_student", "label": "One student''s family"},
           {"value": "guardians_riders", "label": "Bus riders'' families"}]'::jsonb
$$;

-- Who a message goes to, in the website's words (app/pages/comms.js). A route by its name.
create or replace function _gc_audience(p_kind text, p_ref text) returns text
language sql stable set search_path = public as $$
  select case p_kind when 'staff_all' then 'All staff' when 'staff_department' then 'A department''s staff'
                     when 'staff_campus' then 'A campus''s staff' when 'guardians_campus' then 'A campus''s families'
                     when 'guardians_class' then 'A class''s families' when 'guardians_student' then 'One student''s family'
                     when 'guardians_riders' then 'Bus riders'' families'
                     else coalesce(p_kind, '') end
      || coalesce(' (' || nullif(case when p_kind = 'guardians_riders' then coalesce((select ro.name from tr_routes ro where ro.id::text = p_ref), p_ref) else p_ref end, '') || ')', '')
$$;
revoke all on function _gc_kinds(), _gc_audience(text, text) from public, anon, authenticated;

-- The website's New message form (comms.js compose): who it goes to, from the audiences this person may reach, then
-- which one (a choice for each kind, or typed where it is a class's or student's id); or a saved audience.
create or replace function _gc_compose_action() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := _comm_choices(); f jsonb := '[]'; k jsonb; v text; l jsonb; first_ text;
begin
  first_ := case when c -> 'kinds' @> '[{"value": "staff_department"}]' then 'staff_department' else c -> 'kinds' -> 0 ->> 'value' end;
  f := jsonb_build_array(
    _gc_f('title', 'Title', 'text', true, null, '{"arg": "p_title"}'),
    _gc_f('body', 'What it says', 'long', true, null, '{"arg": "p_body"}'),
    _gc_f('kind', 'Who it goes to', 'choice', true, first_, jsonb_strip_nulls(jsonb_build_object('arg', 'p_audience', 'options', c -> 'kinds',
          'help', case when jsonb_array_length(c -> 'kinds') = 0 then 'There is no one you may message from here. Ask the Communications department.'
                       when not (c ->> 'everyone')::boolean and not (c -> 'kinds' @> '[{"value": "guardians_campus"}]') and not (c -> 'kinds' @> '[{"value": "guardians_riders"}]')
                         then 'Families and staff are messaged by their own campus or department, or by Communications.' end))));
  for k in select x from jsonb_array_elements(c -> 'kinds') x loop
    v := k ->> 'value';
    l := c -> 'lists' -> v;
    if l is not null then
      f := f || jsonb_build_array(_gc_f('to_' || v,
        case v when 'staff_department' then 'Which department' when 'guardians_riders' then 'Which route' when 'guardians_class' then 'Which class' else 'Which campus' end,
        'choice', v <> 'guardians_riders', case when v <> 'guardians_riders' then l -> 0 ->> 'value' end,
        jsonb_strip_nulls(jsonb_build_object('arg', 'p_ref', 'blank', 'omit', 'options', l, 'when', jsonb_build_object('field', 'kind', 'is', v),
          'none', case when v = 'guardians_riders' then 'Every route' end))));
    elsif c -> 'typed' ? v then
      f := f || jsonb_build_array(_gc_f('to_' || v, case v when 'guardians_class' then 'Which class (its id)' else 'Which student (their id)' end,
        'text', true, null, jsonb_build_object('arg', 'p_ref', 'blank', 'omit', 'help', c -> 'typed' ->> v, 'when', jsonb_build_object('field', 'kind', 'is', v))));
    end if;
  end loop;
  f := f || jsonb_build_array(_gc_f('saved', 'Or a saved audience', 'choice', false, null, jsonb_build_object('arg', 'p_audience,p_ref', 'as', 'pair', 'blank', 'omit', 'none', 'Choose above instead',
          'help', 'A saved audience takes the place of the answers above.',
          'options', (select coalesce(jsonb_agg(jsonb_build_object('value', a.kind || '|' || coalesce(a.ref, ''), 'label', a.name) order by a.name), '[]')
                        from comm_audiences a where _gc_comm_staff()))));
  return _gc_a('compose', 'New message', 'draft_message', '{}', f,
    '{"title": "New message", "submit": "Save the draft", "style": "primary", "done": "Draft saved. Send it from Messages.",
      "intro": "Messages go by email and in the app. Texts: Pause and confirm (the texting rules, C-01, are not supplied). Saving keeps it as a draft: nothing is sent until you send it from Messages."}'::jsonb);
end $$;
revoke all on function _gc_compose_action() from public, anon, authenticated;

create or replace function _gc_c_compose() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('title', 'Compose', 'intro', 'Write the message, pick who it goes to, then send it from Messages.' || _gc_families_say(),
    'actions', jsonb_build_array(_gc_compose_action()),
    'sections', jsonb_build_array(_gc_sec('Audiences', (select jsonb_agg(_gc_row(jsonb_build_object('id', k ->> 'value', 'title', k ->> 'label', 'detail', k ->> 'value',
        'status', case when k ->> 'value' like 'staff%' then 'Core (staff)' when k ->> 'value' = 'guardians_class' then 'Teaching and Learning, then Student Records'
                       when k ->> 'value' = 'guardians_riders' then 'Transportation, then Student Records' else 'Student Records' end)) order by n)
      from jsonb_array_elements(_gc_kinds_here()) with ordinality y(k, n)), 'No audience kinds.',
      '{"footer": "Where the people in each audience come from. Families and staff: your own campus or department; Communications sends to everyone."}')))
$$;
revoke all on function _gc_c_compose() from public, anon, authenticated;

-- ------------------------------------------------------------------ Siri and the ask bar: the new kind's words (0276)
do $$
declare d text := pg_get_functiondef('communications_today_answer(jsonb)'::regprocedure);
begin
  if position('guardians_riders' in d) = 0 then
    d := replace(d, $x$when 'guardians_student' then 'One student''s family' else audience end$x$,
                    $x$when 'guardians_student' then 'One student''s family' when 'guardians_riders' then 'Bus riders'' families' else audience end$x$);
    if position('guardians_riders' in d) = 0 then raise exception 'communications_today_answer did not take the bus riders'' words'; end if;
    execute d;
  end if;
end $$;

select _hand_functions_to_app();
-- After the hand-off, so its owner is k12_app like the function it checks (as 0147 did): Transportation's provider.
select _register_provider('audience', 'transportation.riders', 'transportation', 'transportation_riders_audience(jsonb)',
  'Bus riders: the students with a bus assignment today, or one route''s (for messages to their families)');
select _hand_functions_to_app();
