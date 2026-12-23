-- 0353: screens answer at the size of a large district (2026-12-22).
--
-- Tried with a made-up district of 60 campuses, 40,000 students, 52,000 adults and 5,000 staff, many screens did not
-- answer inside the 8 second limit. The main cause was not the data. Three facts were worked out again for every row:
--   which district this is                         current_org()          about 0.5 ms
--   who is signed in, second sign-in step included  current_person_id()    about 7 ms
--   what they may do, and at which campuses         has_capability(), student_campus_scope()   10 to 600 ms
-- A list that asks per student asked 40,000 times.
--
-- Now each fact is worked out once per request and remembered only while nothing it rests on has changed. A
-- remembered answer is used only when all of these still match:
--   the same statement (one request from the website or the app is one statement)
--   the same signed-in account and claims, the same district, and the same "reading only" state
--   no row has changed in any table the answer rests on (a trigger on each table counts changes)
-- So a function that ends someone's role and then asks again gets the new answer. Nothing carries over to the next
-- request. core/tests/fast_facts_demo.test.sql checks that every table the facts read has the trigger.
--
-- 0295 had the same idea, open only inside three calls. Those three keep theirs. Its setting names came from the
-- person's id, so a long-lived connection would have kept one for every person it ever served. Both now share a fixed
-- number of slots.

-- ------------------------------------------------------------------ what a remembered answer is tied to
create or replace function _who_changed() returns trigger
language plpgsql set search_path = public as $$
begin
  perform set_config('k12.who_v', (coalesce(nullif(current_setting('k12.who_v', true), ''), '0')::bigint + 1)::text, true);
  return null;
end $$;

do $$ declare t text; begin
  foreach t in array array['account_hats', 'capabilities', 'catalog_departments', 'demo_personas', 'demo_sessions', 'guardians',
    'mfa_people', 'org_members', 'org_mfa', 'org_sign_in', 'org_units', 'organizations', 'people', 'person_capabilities',
    'position_assignments', 'positions', 'record_notice_acks', 'rental_orgs', 'renter_accounts', 'role_assignments', 'role_capabilities', 'roles', 'settings',
    'staff_departures', 'staff_pauses', 'students', 'user_org'] loop
    execute format('drop trigger if exists a_who_changed on %I', t);
    execute format('create trigger a_who_changed after insert or update or delete or truncate on %I for each statement execute function _who_changed()', t);
    execute format('alter table %I enable always trigger a_who_changed', t);
  end loop;
end $$;

create or replace function _who_token() returns text
language sql stable set search_path = public as $$
  select concat_ws('/', statement_timestamp(), current_setting('k12.who_v', true), current_setting('k12.org', true),
                   current_setting('transaction_read_only', true), current_setting('k12.reading', true),
                   current_setting('request.jwt.claims', true), current_setting('request.jwt.claim.sub', true)) || '|'
$$;

-- The district and the person each have their own slot. Facts about a person and a thing share 128 more: two that meet
-- in one slot only cost a second look, since the slot holds the whole key.
create or replace function _fact_slot(p_key text) returns text
language sql immutable set search_path = public as $$
  select 'k12.fact_' || case when position('/' in p_key) = 0 then p_key else (hashtext(p_key) & 127)::text end
$$;

create or replace function _fact_get(p_key text) returns text
language plpgsql stable set search_path = public as $$
declare k text := _who_token() || p_key || '|'; v text := current_setting(_fact_slot(p_key), true);
begin
  -- While a demo copy is being thrown away, who and where change row by row inside one statement
  if coalesce(current_setting('k12.purging', true), '') <> '' then return null; end if;
  if v is null or left(v, length(k)) <> k then return null; end if;
  return substr(v, length(k) + 1);
end $$;

-- An answer of nothing is remembered as ~, so it isn't worked out again.
create or replace function _fact_put(p_key text, p_value text) returns void
language plpgsql stable set search_path = public as $$
begin
  perform set_config(_fact_slot(p_key), _who_token() || p_key || '|' || coalesce(p_value, '~'), true);
end $$;

create or replace function _call_memo_get(p_key text) returns text
language plpgsql stable security definer set search_path = public as $$
declare tok text := coalesce(current_setting('k12.call_memo', true), ''); v text; k text;
begin
  if tok = '' then return null; end if;
  k := tok || '|' || p_key || '|';
  v := current_setting('k12.call_memo_' || (hashtext(p_key) & 127), true);
  if v is null or left(v, length(k)) <> k then return null; end if;
  return substr(v, length(k) + 1);
end $$;

create or replace function _call_memo_put(p_key text, p_value text) returns void
language plpgsql stable security definer set search_path = public as $$
declare tok text := coalesce(current_setting('k12.call_memo', true), '');
begin
  if tok <> '' then
    perform set_config('k12.call_memo_' || (hashtext(p_key) & 127), tok || '|' || p_key || '|' || coalesce(p_value, '~'), true);
  end if;
end $$;

-- ------------------------------------------------------------------ which district, and who
create or replace function current_org() returns uuid
language plpgsql stable security definer set search_path = public as $$
declare v text := nullif(current_setting('k12.org', true), ''); r uuid;
begin
  if v is not null then return v::uuid; end if;
  v := _fact_get('org');
  if v is not null then return nullif(v, '~')::uuid; end if;
  r := coalesce(
      nullif(current_setting('k12.org', true), '')::uuid,
      (select u.org_id from user_org u
        where u.auth_user_id = auth.uid()
          and (exists (select 1 from org_members m where m.org_id = u.org_id and m.auth_user_id = u.auth_user_id)
               or exists (select 1 from people p where p.org_id = u.org_id and p.auth_user_id = u.auth_user_id and p.active))),
      (select s.org_id from demo_sessions s where s.auth_user_id = auth.uid() and s.org_id is not null),
      (select p.org_id from people p where p.auth_user_id = auth.uid() and p.active order by p.created_at limit 1),
      (select m.org_id from org_members m where m.auth_user_id = auth.uid() order by m.created_at limit 1),
      (select ra.org_id from renter_accounts ra where ra.auth_user_id = auth.uid() and ra.active limit 1),
      (select p.org_id from demo_sessions s join demo_personas d on d.key = s.persona join people p on p.id = d.person
        where s.auth_user_id = auth.uid()),
      (select o.org_id from demo_sessions s join demo_personas d on d.key = s.persona join rental_orgs o on o.id = d.renter_org
        where s.auth_user_id = auth.uid()),
      (select g.org_id from guardians g where g.auth_user_id = auth.uid() order by g.created_at limit 1),
      (select st.org_id from students st where st.auth_user_id = auth.uid() limit 1)
    );
  perform _fact_put('org', r::text);
  return r;
end $$;

create or replace function current_person_id() returns uuid
language plpgsql stable security definer set search_path = public as $$
declare v text := _fact_get('person'); r uuid;
begin
  if v is not null then return nullif(v, '~')::uuid; end if;
  r := _current_person_id_now();
  perform _fact_put('person', r::text);
  return r;
end $$;

-- ------------------------------------------------------------------ what they may do, and where
-- Each body is the function's own, moved unchanged to _<name>_now.

create or replace function _reads_all_now(p_class text) returns boolean
language sql stable security definer set search_path = public as $$
  select reading_only()
     and exists (select 1 from people p where p.id = current_person_id() and p.active and p.level = 5)
     and (p_class is null or record_notice_ok(p_class))
$$;

create or replace function reads_all(p_class text default NULL::text) returns boolean
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare k text := 'reads/' || coalesce(p_class, ''); v text := _fact_get(k); r boolean;
begin
  if v is not null then return nullif(v, '~')::boolean; end if;
  r := _reads_all_now(p_class);
  perform _fact_put(k, r::text);
  return r;
end $$;

create or replace function _has_capability_now(p_person uuid, p_cap text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare app text; eff text; cls text;
begin
  select app_id, record_class into app, cls from capabilities where key = p_cap;
  if app is null or p_person is null then return false; end if;
  if not exists (select 1 from people where id = p_person and active and level between 1 and 5) then return false; end if;
  select effect into eff from person_capabilities
   where person_id = p_person and capability = p_cap and (ends is null or ends >= current_date);
  if eff = 'deny' then return false; end if;
  if eff = 'grant' then return true; end if;
  if p_person = current_person_id() and reads_all(cls) then return true; end if;
  return exists (select 1 from role_assignments a join roles r on r.name = a.role
                   join role_capabilities rc on rc.base in (r.base, r.name) and rc.capability = p_cap
                  where a.person_id = p_person and assignment_active(a) and a.department_id = any (app_departments(app)))
      or exists (select 1 from unnest(app_departments(app)) d(id)
                  where chief_over(p_person, d.id)
                    and exists (select 1 from role_capabilities rc where rc.base = 'Director' and rc.capability = p_cap));
end $$;

create or replace function has_capability(p_person uuid, p_cap text) returns boolean
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare k text := 'cap/' || coalesce(p_person::text, '') || '/' || coalesce(p_cap, ''); v text := _fact_get(k); r boolean;
begin
  if v is not null then return nullif(v, '~')::boolean; end if;
  r := _has_capability_now(p_person, p_cap);
  perform _fact_put(k, r::text);
  return r;
end $$;

create or replace function _chief_over_now(p_person uuid, p_dept text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from org_units d join org_units c on c.id = d.reports_to
                 where (p_dept is null or d.id = p_dept) and d.kind in ('department', 'campus')
                   and c.kind = 'chief' and c.head_person = p_person)
$$;

create or replace function chief_over(p_person uuid, p_dept text default NULL::text) returns boolean
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare k text := 'chief/' || coalesce(p_person::text, '') || '/' || coalesce(p_dept, '*'); v text := _fact_get(k); r boolean;
begin
  if v is not null then return nullif(v, '~')::boolean; end if;
  r := _chief_over_now(p_person, p_dept);
  perform _fact_put(k, r::text);
  return r;
end $$;

create or replace function _person_rank_now(p_person uuid, p_dept text) returns integer
language sql stable security definer set search_path = public as $$
  select coalesce(max(role_rank(r.base)), 0)
  from role_assignments a join roles r on r.name = a.role
  where a.person_id = p_person and (p_dept is null or a.department_id = p_dept) and assignment_active(a)
$$;

create or replace function person_rank(p_person uuid, p_dept text default NULL::text) returns integer
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare k text := 'rank/' || coalesce(p_person::text, '') || '/' || coalesce(p_dept, ''); v text := _fact_get(k); r integer;
begin
  if v is not null then return nullif(v, '~')::integer; end if;
  r := _person_rank_now(p_person, p_dept);
  perform _fact_put(k, r::text);
  return r;
end $$;

create or replace function _hr_staff_now(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    person_rank(coalesce(p_person, current_person_id()), 'human_resources') >= 1
    or chief_over(coalesce(p_person, current_person_id()), 'human_resources')
    or (select level from people where id = coalesce(p_person, current_person_id()) and active) = 5, false)
$$;

create or replace function hr_staff(p_person uuid default NULL::uuid) returns boolean
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare k text := 'hr/' || coalesce(p_person::text, ''); v text := _fact_get(k); r boolean;
begin
  if v is not null then return nullif(v, '~')::boolean; end if;
  r := _hr_staff_now(p_person);
  perform _fact_put(k, r::text);
  return r;
end $$;

create or replace function _campus_scope_now(p_person uuid) returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct u.location) filter (where u.location is not null), '{}') from org_units u
   where u.kind = 'campus' and (
     exists (select 1 from role_assignments a where a.person_id = p_person and a.department_id = u.id and assignment_active(a))
     or chief_over(p_person, u.id)
     or exists (select 1 from role_assignments a join roles r on r.name = a.role where a.person_id = p_person and a.department_id = 'campus_services'
                 and assignment_active(a) and r.base = 'Director')
     or (p_person = current_person_id() and reads_all()))
$$;

create or replace function campus_scope(p_person uuid) returns uuid[]
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare k text := 'campuses/' || coalesce(p_person::text, ''); v text := _fact_get(k); r uuid[];
begin
  if v is not null then return nullif(v, '~')::uuid[]; end if;
  r := _campus_scope_now(p_person);
  perform _fact_put(k, r::text);
  return r;
end $$;

create or replace function _student_campus_scope_now(p_person uuid) returns uuid[]
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(array_agg(distinct u.location) filter (where u.location is not null), '{}') from org_units u
   where u.kind = 'campus' and (
     exists (select 1 from role_assignments a where a.person_id = p_person and a.department_id = u.id and assignment_active(a))
     or chief_over(p_person, u.id)
     or exists (select 1 from role_assignments a join roles r on r.name = a.role
                 where a.person_id = p_person and a.department_id = 'student_services'
                   and assignment_active(a) and r.base = 'Director')
     or (p_person = current_person_id() and reads_all('student')))
$$;

create or replace function student_campus_scope(p_person uuid) returns uuid[]
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare k text := 'student_campuses/' || coalesce(p_person::text, ''); v text := _fact_get(k); r uuid[];
begin
  if v is not null then return nullif(v, '~')::uuid[]; end if;
  r := _student_campus_scope_now(p_person);
  perform _fact_put(k, r::text);
  return r;
end $$;

-- ------------------------------------------------------------------ people under a manager, and who may approve
-- Both asked about every employee in the district, one at a time.

-- Everyone who answers to the signed-in person: down their positions, and down the supervisors on their roles. The
-- same two chains hr_reports_to() climbs for one person, walked from the top.
create or replace function _hr8_reports() returns uuid[]
language sql stable security definer set search_path = public as $$
  with recursive me as (select current_person_id() id),
  by_position(pid, depth) as (
    select me.id, 0 from me where me.id is not null
    union
    select x.person, d.depth + 1 from by_position d
      cross join lateral (select distinct a.person from position_assignments b
                            join positions p on p.reports_to = b.position
                            join position_assignments a on a.position = p.id
                           where b.person = d.pid) x
     where d.depth < 15 and hr_supervisor(x.person) = d.pid),
  by_role(pid, depth) as (
    select me.id, 0 from me where me.id is not null
    union
    select a.person_id, d.depth + 1 from by_role d join role_assignments a on a.supervisor = d.pid
     where assignment_active(a) and d.depth < 20)
  select coalesce(array_agg(p.id), '{}') from people p, me
   where p.id <> me.id and p.id in (select pid from by_position union select pid from by_role)
$$;

-- check_authority() still decides. It is asked only about people an approver rule or a delegation could reach.
create or replace function _who_may(p_action text, p_dept text, p_amount numeric default null, p_creators uuid[] default '{}')
returns table (id uuid, full_name text, title text)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, p.title from (
    select x.id, x.full_name, x.title, x.level from people x
     where x.active and x.org_id = current_org() and x.level between 1 and 5 and x.id in (
       select r.person_id from authority_rules r where r.action = p_action and r.person_id is not null
       union select y.id from people y where y.level >= (select min(r.level_min) from authority_rules r where r.action = p_action)
       union select d.to_person from delegations d where current_date between d.starts and d.ends and (d.action is null or d.action = p_action)
       union select c.head_person from org_units c where c.kind = 'chief'
       union select a.person_id from role_assignments a where p_dept is null or a.department_id = p_dept)
    offset 0) p  -- offset 0: narrow first, then ask
   where check_authority(p.id, p_action, p_dept, p_amount, coalesce(p_creators, '{}')) is null
   order by p.level, p.full_name
$$;

-- Seeing someone's Human Resources record climbed both chains again for each record. When the question is whether they
-- answer to the signed-in person, the list above settles it. Any other pair still climbs.
create or replace function _hr_reports_to_now(p_person uuid, p_boss uuid) returns boolean
language sql stable security definer set search_path = public as $$
  with recursive up(pid, depth) as (
    select hr_supervisor(p_person), 1
    union all
    select hr_supervisor(up.pid), up.depth + 1 from up where up.pid is not null and up.depth < 15
  )
  select p_boss is not null and (exists (select 1 from up where pid = p_boss) or reports_to(p_person, p_boss))
$$;
create or replace function hr_reports_to(p_person uuid, p_boss uuid) returns boolean
language plpgsql stable security definer cost 1000 set search_path = public as $$
declare v text; mine uuid[];
begin
  if p_boss is null then return false; end if;
  if p_person is null or p_person = p_boss or p_boss is distinct from current_person_id() then return _hr_reports_to_now(p_person, p_boss); end if;
  v := _fact_get('reports');
  if v is null then
    mine := _hr8_reports();
    perform _fact_put('reports', mine::text);
  else
    mine := v::uuid[];
  end if;
  return p_person = any (mine);
end $$;

-- Whether the signed-in person works in any of these stacks' departments.
create or replace function _app_staff_now(p_apps text[]) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from people p
     where p.id = current_person_id() and p.active and p.level between 1 and 5
       and (p.level = 5 or exists (
             select 1 from unnest(p_apps) a(app) cross join lateral unnest(app_departments(a.app)) d(id)
              where person_rank(p.id, d.id) >= 1 or chief_over(p.id, d.id))))
$$;
create or replace function app_staff(variadic p_apps text[]) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare k text := 'staff/' || coalesce(array_to_string(p_apps, ','), ''); v text := _fact_get(k); r boolean;
begin
  if v is not null then return nullif(v, '~')::boolean; end if;
  r := _app_staff_now(p_apps);
  perform _fact_put(k, r::text);
  return r;
end $$;

-- Screens that open by working out who is asking and at which campuses, then list. The planner folded that first step
-- into the list and worked it out once per student. Naming it as a step of its own changes only when it runs.
do $$ declare f record; def text; begin
  for f in select p.oid from pg_proc p where p.pronamespace = 'public'::regnamespace and p.prosrc like '%with me as (select%' loop
    def := replace(pg_get_functiondef(f.oid), E'\r', '');
    execute replace(def, 'with me as (select', 'with me as materialized (select');
  end loop;
end $$;

create or replace function student_roster(p_campus uuid default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'local_id', s.local_id, 'first_name', s.first_name, 'last_name', s.last_name,
           'grade', s.grade, 'campus', s.campus, 'status', s.status, 'born', sis_mask(s.birth_date::text, 'year'),
           'adults', (select coalesce(jsonb_agg(jsonb_build_object('guardian', g.id, 'name', g.full_name, 'is_primary', sg.is_primary,
                               'identity_verified', sg.identity_verified, 'pickup', sg.pickup,
                               'email', sis_mask(g.email, 'initial'), 'phone', sis_mask(g.phone, 'last4')) order by sg.is_primary desc, g.full_name), '[]')
                        from student_guardians sg join guardians g on g.id = sg.guardian where sg.student = s.id and sg.active))
           order by s.last_name, s.first_name), '[]')
    from students s
   where (select has_capability(current_person_id(), 'campus.students.view')) and s.campus in (select unnest(student_campus_scope(current_person_id())))
     and (p_campus is null or s.campus = p_campus)
$$;

create or replace function employee_ids() returns table (person uuid, employee_id text)
language sql stable security definer set search_path = public as $$
  select p.id, p.employee_id from people p
   where p.employee_id is not null
     and (p.id = current_person_id() or (select hr_staff() or payroll_staff() or app_staff('hr')))
$$;

-- ------------------------------------------------------------------ ways in to the large tables
create index if not exists people_auth_user_idx on people (auth_user_id);
create index if not exists role_assignments_supervisor_idx on role_assignments (supervisor) where supervisor is not null;
create index if not exists position_assignments_person_idx on position_assignments (person);
create index if not exists position_assignments_position_idx on position_assignments (position);
create index if not exists positions_reports_to_idx on positions (reports_to);
create index if not exists students_campus_idx on students (campus);
create index if not exists enrollments_campus_idx on enrollments (campus) where exited_on is null;
create index if not exists student_guardians_student_idx on student_guardians (student);
create index if not exists student_guardians_guardian_idx on student_guardians (guardian);
create index if not exists classes_campus_idx on classes (campus);
create index if not exists class_staff_person_idx on class_staff (person);
create index if not exists class_enrollments_student_idx on class_enrollments (student);
create index if not exists attendance_student_idx on attendance (student, day);
create index if not exists attendance_class_idx on attendance (class);

-- The database compiled its larger queries before running them. For these screens the compiling took 1 to 2 seconds
-- and the running a fraction of one, so it no longer does.
do $$ begin
  execute format('alter database %I set jit = off', current_database());
exception when insufficient_privilege then
  raise notice 'jit is unchanged: this role may not set it for the database';
end $$;

select _hand_functions_to_app();
