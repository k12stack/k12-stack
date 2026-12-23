-- 0550: students and families on the app, each through their own view (docs/work-orders/2026-12-23-families-and-students.md).
--
-- The server already keeps a parent to their own verified children (0073) and a student to their own record (0156). What was
-- missing: the phone had no way to know that a sign-in belongs to a parent or a student, and the demo had nobody to try it as.
--   - whoami() says which views a sign-in has: staff, family, student. One person can have more than one (a teacher who is a parent).
--   - The demo gets logins for a parent and a student. They work only in the demo district or a visitor's private copy of it.
--   - A student younger than the district's age (13 unless it changes it) has no account of their own; their parent's view shows
--     their work. What the law asks before a younger child signs in: UNVERIFIED — LEGAL REVIEW REQUIRED.

alter table demo_personas add column guardian_email text, add column student_local_id text;
alter table demo_personas drop constraint demo_personas_check;
alter table demo_personas add constraint demo_personas_one_subject check (num_nonnulls(person, renter_org, guardian_email, student_local_id) = 1);
comment on column demo_personas.guardian_email is 'A demo parent, by the email in the demo data, so it is found in a visitor''s own copy without looking in another district.';

insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('student_account_min_age', '13', 'District choice. UNVERIFIED — LEGAL REVIEW REQUIRED before it is lowered.', 'Parent portal',
   'Youngest age at which a student may have their own sign-in', 'number', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

create function _demo_family_ok() returns boolean language sql stable security definer set search_path to 'public' as $$
  select demo_mode() and exists (select 1 from organizations where id = current_org() and kind in ('demo', 'sandbox'))
$$;

create function _student_old_enough(p_birth date) returns boolean language sql stable security definer set search_path to 'public' as $$
  select coalesce(_age_on(p_birth) >= coalesce((select (value #>> '{}')::numeric from settings where key = 'student_account_min_age'), 13), false)
$$;

create or replace function current_guardian_id() returns uuid language sql stable security definer set search_path to 'public' as $$
  select coalesce(
    (select id from guardians where auth_user_id = auth.uid()),
    (select g.id from demo_sessions s join demo_personas d on d.key = s.persona join guardians g on lower(g.email) = lower(d.guardian_email)
      where s.auth_user_id = auth.uid() and s.org_id = current_org() and g.org_id = s.org_id and _demo_family_ok() limit 1))
$$;

create or replace function current_student_id() returns uuid language sql stable security definer set search_path to 'public' as $$
  select x.id from students x
   where x.id = coalesce(
      (select id from students where auth_user_id = auth.uid()),
      (select t.id from demo_sessions s join demo_personas d on d.key = s.persona join students t on t.local_id = d.student_local_id
        where s.auth_user_id = auth.uid() and s.org_id = current_org() and t.org_id = s.org_id and _demo_family_ok() limit 1))
     and _student_old_enough(x.birth_date)
$$;

create or replace function link_student_account(p_district text) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare o record; s students; em text := lower(coalesce(auth.jwt() ->> 'email', ''));
begin
  if auth.uid() is null or em = '' or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your school account.');
  end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such district.'); end if;
  perform set_config('k12.org', o.id::text, true);
  if exists (select 1 from students where auth_user_id = auth.uid()) then
    return jsonb_build_object('allowed', true, 'linked', current_student_id() is not null);
  end if;
  select * into s from students where lower(email) = em and auth_user_id is null and status = 'enrolled';
  if s.id is null then return jsonb_build_object('allowed', true, 'linked', false); end if;
  if not _student_old_enough(s.birth_date) then
    perform write_audit('learning.student.register', 'Denied', format('student %s is younger than the district''s age for a sign-in', s.local_id));
    return jsonb_build_object('allowed', true, 'linked', false, 'too_young', true,
      'reason', 'Your school doesn''t open student sign-ins at your age. Your parent or guardian can see your classes and grades with theirs.');
  end if;
  update students set auth_user_id = auth.uid() where id = s.id;
  perform write_audit('learning.student.register', 'Allowed', format('student %s', s.local_id));
  return jsonb_build_object('allowed', true, 'linked', true);
end $$;

-- ================================================================== the demo's parent and student
create or replace function _demo_persona_title() returns trigger language plpgsql set search_path to 'public' as $$
begin
  new.person_title := case when new.person is not null then (select p.title from people p where p.id = new.person)
                           when new.guardian_email is not null or new.student_local_id is not null then new.role_label end;
  return new;
end $$;

create or replace function demo_people() returns jsonb language sql stable set search_path to 'public' as $$
  with pick as (
    select distinct on (coalesce(d.person::text, d.guardian_email, d.student_local_id)) d.key, d.label, d.description, d.sort,
           coalesce(nullif(d.person_title, ''), nullif(d.role_label, ''), d.label) as name,
           case when d.guardian_email is not null then 'family' when d.student_local_id is not null then 'student' end as lens
      from demo_personas d
     where d.renter_org is null and coalesce(d.stack, '') <> 'core'
     order by coalesce(d.person::text, d.guardian_email, d.student_local_id), (d.role_label = d.person_title) desc, d.is_default desc, d.sort, d.key),
  rows as (
    select k.*, min(k.sort) over (partition by k.label) as area_sort from pick k)
  select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('key', key, 'name', name, 'title', description, 'area', label, 'lens', lens))
           order by area_sort, label, sort, key), '[]')
    from rows
$$;

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0550: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- A visitor may start as the demo's parent or student. The demo district is the only place such a login points to.
select pg_temp.swap('start_demo(text)',
  $a$   where g.status = 'Active'
     and g.id = coalesce((select org_id from people where id = d.person), (select org_id from rental_orgs where id = d.renter_org));$a$,
  $a$   where g.status = 'Active'
     and g.id = coalesce((select org_id from people where id = d.person), (select org_id from rental_orgs where id = d.renter_org),
       (select x.org_id from guardians x join organizations y on y.id = x.org_id where y.kind = 'demo' and y.status = 'Active' and lower(x.email) = lower(d.guardian_email) order by y.created_at limit 1),
       (select x.org_id from students x join organizations y on y.id = x.org_id where y.kind = 'demo' and y.status = 'Active' and x.local_id = d.student_local_id order by y.created_at limit 1));$a$);
select pg_temp.swap('start_demo(text)',
  $a$     and not exists (select 1 from people where org_id = o and template_id = d.person) then o := null; end if;$a$,
  $a$     and not exists (select 1 from people where org_id = o and template_id = d.person) then o := null; end if;
  if o is not null and tpl.kind = 'demo' and ((d.guardian_email is not null and not exists (select 1 from guardians where org_id = o and lower(email) = lower(d.guardian_email)))
     or (d.student_local_id is not null and not exists (select 1 from students where org_id = o and local_id = d.student_local_id))) then o := null; end if;$a$);

-- ================================================================== who is asking
-- The views a sign-in has, in the order the app opens them. The names are the person's own; a parent sees their own name and nothing
-- about a child here.
create function _my_lenses() returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare r jsonb := '[]'; g guardians; s students;
begin
  if current_person_id() is not null then r := r || jsonb_build_object('kind', 'staff'); end if;
  select * into g from guardians where id = current_guardian_id();
  if g.id is not null then r := r || jsonb_build_object('kind', 'family', 'name', g.full_name); end if;
  select * into s from students where id = current_student_id();
  if s.id is not null then r := r || jsonb_build_object('kind', 'student', 'name', s.first_name, 'grade', s.grade); end if;
  return r;
end $$;
select pg_temp.swap('whoami()', $a$    'demo_mode', demo_mode(),$a$, $a$    'lenses', _my_lenses(),
    'demo_mode', demo_mode(),$a$);

select _hand_functions_to_app();
