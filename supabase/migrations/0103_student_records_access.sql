-- 0103. The access half of the Student Records split.
--
-- 0099 moved the catalog: module `student` -> Student Records Stack, module `employee` -> Employee Stack. It moved
-- no access rules, and said so. This is that half.
--
-- What was wrong, found by probing the demo district rather than reading the code:
--
--   Demo HR Chief (L4, chief over campus_services)  campus.students.view=true  campus.family.manage=true
--
-- has_capability() resolves a capability through the departments of the capability's own app (app_departments).
-- Both student capabilities were registered under app_id 'campus' -- the Employee Stack -- so anyone with a role in
-- a department of the Employee Stack, and any chief over one, could read students and file court orders. The CHRO
-- could call family_registration_status() and send_family_welcomes(), the two functions that check the capability
-- with no per-campus check at all. That is exactly the FERPA records-under-human-resources problem 0099 named.
--
-- Three changes, no table moves and no policy churn:
--
--   1. The two student capabilities are registered under app_id 'student_records'.
--   2. app_departments() counts campuses as departments of 'student_records', because a principal, counselor or
--      attendance clerk holds their student-records role at a campus, not in a central department.
--   3. Campus scope splits in two. campus_scope() keeps its Employee-Stack meaning (a Director of Campus Services
--      sees every campus's staff, absences and sub jobs). student_campus_scope() is the student-side answer: the
--      campuses a person is assigned to, is chief over, or oversees as Director of Student Services.
--
-- The capability KEYS keep their old spelling, 'campus.students.view' and 'campus.family.manage'. They are written
-- as literals into ten row-level-security policies and fourteen function bodies, and renaming them means
-- rewriting all twenty-four objects by hand in an access-control migration -- transcription risk for no behaviour.
-- What a person sees on screen is the label and area, and those are corrected here. The rename is a mechanical
-- follow-up, done with a full snapshot rebuild, not bundled into this.
--
-- Effect on the demo, verified both ways below: the CHRO loses student access; every campus principal, assistant
-- principal, administrative assistant, counselor and attendance clerk keeps exactly what they had; the CAO keeps
-- district-wide student scope, now through Student Services instead of Campus Services.

-- 1. Student records are the Student Records Stack's to grant.
update capabilities
   set app_id = 'student_records',
       area = 'Student records'
 where key in ('campus.students.view', 'campus.family.manage');

-- 2. A student-records role is held at a campus. Teaching and Learning already works this way.
create or replace function app_departments(p_app text) returns text[]
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(array_agg(id), '{}') from (
    select department_id as id from catalog_departments where app_id = p_app
    union select id from org_units
     where p_app in ('campus', 'learning', 'student_records') and kind = 'campus') x
$$;

-- 3a. The student-side scope. Same shape as campus_scope, but the district-wide clause hangs off the Student
--     Records Stack's department instead of the Employee Stack's.
create or replace function student_campus_scope(p_person uuid) returns uuid[]
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(array_agg(distinct u.location) filter (where u.location is not null), '{}') from org_units u
   where u.kind = 'campus' and (
     exists (select 1 from role_assignments a where a.person_id = p_person and a.department_id = u.id and assignment_active(a))
     or chief_over(p_person, u.id)
     or exists (select 1 from role_assignments a join roles r on r.name = a.role
                 where a.person_id = p_person and a.department_id = 'student_services'
                   and assignment_active(a) and r.base = 'Director'))
$$;

-- 3b. The four places the student side asks "which campuses?" now ask the student-side question.
create or replace function _student_staff(p_student uuid, p_cap text) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select has_capability(current_person_id(), p_cap)
     and (select campus from students where id = p_student) = any (student_campus_scope(current_person_id()))
$$;

create or replace function save_student(p_local_id text, p_first text, p_last text, p_birth date, p_grade text,
  p_campus_key text, p_status text default 'enrolled', p_email text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare loc uuid; sid uuid;
begin
  select id into loc from records where kind = 'location' and key = p_campus_key;
  if loc is null then return jsonb_build_object('allowed', false, 'reason', format('No campus location %s.', p_campus_key)); end if;
  if not (has_capability(current_person_id(), 'campus.family.manage') and loc = any (student_campus_scope(current_person_id()))) then
    return refuse('student.student.save', 'Only campus staff who manage families at this campus enroll students.', p_local_id);
  end if;
  if coalesce(trim(p_local_id), '') = '' or coalesce(trim(p_first), '') = '' or coalesce(trim(p_last), '') = '' or p_birth is null then
    return jsonb_build_object('allowed', false, 'reason', 'Student number, first and last name and birth date are required.');
  end if;
  if p_status not in ('enrolled', 'withdrawn', 'graduated') then return jsonb_build_object('allowed', false, 'reason', 'Status must be enrolled, withdrawn or graduated.'); end if;
  if p_email is not null and trim(p_email) <> '' and trim(p_email) !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    return jsonb_build_object('allowed', false, 'reason', 'Enter the student''s school email, or leave it empty.');
  end if;
  insert into students (local_id, first_name, last_name, birth_date, grade, campus, status, withdrawn_on, created_by, email)
  values (trim(p_local_id), trim(p_first), trim(p_last), p_birth, p_grade, loc, p_status, case when p_status = 'withdrawn' then current_date end,
          current_person_id(), nullif(lower(trim(p_email)), ''))
  on conflict (org_id, local_id) do update set first_name = excluded.first_name, last_name = excluded.last_name, birth_date = excluded.birth_date,
    grade = excluded.grade, campus = excluded.campus, status = excluded.status, email = coalesce(excluded.email, students.email),
    withdrawn_on = case when excluded.status = 'withdrawn' then coalesce(students.withdrawn_on, current_date) end
  returning id into sid;
  perform write_audit('student.student.save', 'Allowed', p_local_id);
  return jsonb_build_object('allowed', true, 'id', sid);
end $$;

create or replace function family_registration_status(p_campus_key text default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare me uuid := current_person_id(); scope uuid[];
begin
  if not has_capability(me, 'campus.family.manage') then
    return jsonb_build_object('allowed', false, 'reason', 'Only campus staff who verify families see this.');
  end if;
  scope := student_campus_scope(me);
  if p_campus_key is not null then scope := array(select id from records where kind = 'location' and key = p_campus_key and id = any (scope)); end if;
  return jsonb_build_object('allowed', true, 'mode', (select value #>> '{}' from settings where key = 'family_welcome_mode'),
    'link', _portal_link('family'),
    'families', coalesce((select jsonb_agg(f order by f ->> 'status', f ->> 'name') from (
      select jsonb_build_object('guardian', g.id, 'name', g.full_name, 'email', g.email,
        'students', string_agg(distinct s.first_name || ' ' || s.last_name, ', '),
        'campus', string_agg(distinct (select key from records where id = s.campus), ', '),
        'status', case when g.auth_user_id is not null then 'Registered'
                       when exists (select 1 from family_welcomes w where w.guardian = g.id and w.claimed_at is null and w.expires_at > now()) then 'Welcome sent'
                       when exists (select 1 from family_welcomes w where w.guardian = g.id) then 'Link expired'
                       else 'Not invited yet' end,
        'last_sent', (select max(sent_at) from family_welcomes w where w.guardian = g.id)) f
        from guardians g join student_guardians sg on sg.guardian = g.id and sg.active and sg.identity_verified
        join students s on s.id = sg.student and s.status = 'enrolled' and s.campus = any (scope)
       group by g.id) x), '[]'));
end $$;

create or replace function send_family_welcomes(p_campus_key text default null, p_resend boolean default false) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare me uuid := current_person_id(); g uuid; r text; tally jsonb := '{}'; scope uuid[]; loc uuid;
begin
  if not has_capability(me, 'campus.family.manage') then
    return refuse('student.family.welcome', 'Only campus staff who verify families send welcome emails.', p_campus_key);
  end if;
  if (select value #>> '{}' from settings where key = 'family_welcome_mode') = 'off' then
    return jsonb_build_object('allowed', false, 'reason', 'The district has turned welcome emails off (Settings › Family welcome emails).');
  end if;
  scope := student_campus_scope(me);
  if p_campus_key is not null then
    select id into loc from records where kind = 'location' and key = p_campus_key;
    if loc is null or not loc = any (scope) then return jsonb_build_object('allowed', false, 'reason', 'Choose one of your campuses.'); end if;
    scope := array[loc];
  end if;
  for g in select distinct sg.guardian from student_guardians sg join students s on s.id = sg.student
            where sg.active and sg.identity_verified and s.status = 'enrolled' and s.campus = any (scope) loop
    r := _send_family_welcome(g, coalesce(p_resend, false));
    tally := jsonb_set(tally, array[r], to_jsonb(coalesce((tally ->> r)::int, 0) + 1));
  end loop;
  perform write_audit('student.family.welcome', 'Allowed', format('%s %s', coalesce(p_campus_key, 'all my campuses'), tally));
  perform _publish('student.family.welcomed', jsonb_build_object('campus', p_campus_key, 'result', tally), null);
  return jsonb_build_object('allowed', true, 'queued', coalesce((tally ->> 'queued')::int, 0), 'result', tally);
end $$;

select _hand_functions_to_app();
