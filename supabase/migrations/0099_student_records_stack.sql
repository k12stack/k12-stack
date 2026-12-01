-- 0099. Student records become their own stack (owner decision, Nov 2026).
--
-- 0073 put ten tables of student records into the stack that is now the Employee Stack: students, guardians,
-- student_guardians, court_orders, court_order_effects, student_restricted_contacts, student_rights_reviews,
-- family_invitations, family_access_grants, disclosure_log. 0096 moved that stack to the CHRO, which left FERPA
-- records and custody orders under the human-resources office. They are academic records and belong with the
-- Chief Academic Officer by default, in a stack of their own.
--
-- NO TABLE MOVES. The ids were already right and only the binding was wrong: the module is literally called
-- `student`, and it was bound to the `campus` stack. So the module stays where it is and keeps its tables; the
-- Employee Stack gets a module of its own.
--
--   module `student`  -> Student Records Stack  (students, guardians, custody, consent, disclosure)
--   module `employee` -> Employee Stack         (my day, absences, sub jobs, campus staff and access)
--
-- Why its own stack rather than inside Teaching and Learning: a student record outlives any class and is read by
-- transportation, nutrition, safety and child find. Putting it inside the LMS would make every future stack reach
-- into the LMS for a student, which is the silo the first principle forbids. `student.*` events already exist as
-- their own namespace for exactly that reason.
--
-- This is a shell with real contents, not a placeholder: it holds what exists today (students and the family and
-- custody engine) and is where the SIS grows. What does not exist yet, named so nobody assumes it does: attendance,
-- discipline, fees, scheduling, immunisations, special programs, PEIMS and transcripts. The parent-rights engine
-- already defines areas for several of those (0073's grades, attendance, discipline, fees_view, fees_pay,
-- transportation, messages) and only grades has data behind it, in the LMS. The permission model came first.
--
-- Retention for the student tables is UNVERIFIED -- LEGAL REVIEW REQUIRED, except court_orders and
-- family_access_grants, which 0073's demo classifies through record_classifications. No series is invented here.

-- ---------------------------------------------------------------- 1. two modules where there was one

update stacks set name = 'Student Records' where id = 'student';
insert into stacks (id, name) values ('employee', 'Employee') on conflict (id) do nothing;

-- ---------------------------------------------------------------- 2. the catalog

insert into stack_catalog (app_id, name, default_chief, status, sort)
  values ('student_records', 'Student Records Stack', 'cao', 'live', 27)
  on conflict (app_id) do nothing;

-- The Employee Stack keeps Campus Services and takes the new `employee` module. Student Services is the office that
-- owns student records -- enrolment, family and custody, and the registrar work the SIS will grow into.
update catalog_departments set stack_id = 'employee' where department_id = 'campus_services';
insert into catalog_departments (department_id, app_id, department_name, stack_id, sort)
  values ('student_services', 'student_records', 'Student Services', 'student', 1)
  on conflict (department_id) do nothing;

-- ---------------------------------------------------------------- 3. districts that are already set up

-- Every org that has the Employee Stack on gets the `employee` module enabled, so nothing it already reads goes
-- dark, and a Student Services department under whichever office it has as CAO (the superintendent if it has none,
-- which is a visible state to fix rather than a failed migration).
do $$
declare o record; chief text;
begin
  for o in select distinct org_id from org_stacks where stack_id = 'student' loop
    insert into org_stacks (org_id, stack_id) values (o.org_id, 'employee') on conflict do nothing;
    -- campus_services now carries the employee module for this district too
    update department_stacks set stack_id = 'employee'
      where org_id = o.org_id and department_id = 'campus_services';

    -- Attach Student Services to whichever office this district actually has: its CAO, or the superintendent. An
    -- org with no chart yet (one created but never set up) gets no department here -- _enable_stacks builds it when
    -- the stack is turned on, which is the one path that knows where to hang it.
    select u.id into chief from org_units u
     where u.org_id = o.org_id and u.id in ('cao', 'supt') and u.kind in ('chief', 'superintendent')
     order by case u.id when 'cao' then 0 else 1 end limit 1;
    if chief is null then continue; end if;

    insert into org_units (org_id, id, name, kind, reports_to)
      values (o.org_id, 'student_services', 'Student Services', 'department', chief)
      on conflict (org_id, id) do nothing;
    insert into department_stacks (org_id, department_id, stack_id)
      values (o.org_id, 'student_services', 'student') on conflict do nothing;
  end loop;
end $$;

-- ---------------------------------------------------------------- 4. the family portal reads the right module

-- 0097 gated the family portal on `learning` or `student`. That stays exactly right and now reads as it should:
-- `student` is student records, not the Employee Stack. Rewritten only so the comment matches the meaning.
create or replace function _district_portals() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare b brand_kits; o organizations; jobs int;
begin
  select * into o from organizations where id = current_org();
  select * into b from brand_kits limit 1;
  select count(*) into jobs from job_postings jp where jp.visibility in ('External', 'Both') and _hire_live(jp);
  return jsonb_build_object('found', true, 'slug', o.slug, 'district', _district_display(), 'sample', o.kind <> 'district',
    'color', coalesce(b.primary_color, '#1F4E79'), 'accent', coalesce(b.accent_color, '#C8102E'), 'logo', b.logo, 'website', b.website,
    'city', b.city, 'state', coalesce(b.state, 'TX'), 'base', _portal_base(),
    'portals', jsonb_build_array(
      jsonb_build_object('key', 'student', 'name', 'Students', 'open', exists (select 1 from org_stacks where stack_id = 'learning'),
        'blurb', 'Your to-do list across every class, turning in work, and your grades. Sign in with your school account.'),
      jsonb_build_object('key', 'teacher', 'name', 'Teachers', 'open', exists (select 1 from org_stacks where stack_id = 'learning'),
        'blurb', 'Your classes and what is waiting to be graded. Sign in with your district email.'),
      -- the classroom or student records: grades come from the former, attendance and fees from the latter
      jsonb_build_object('key', 'family', 'name', 'Family portal',
        'open', exists (select 1 from org_stacks where stack_id in ('learning', 'student')),
        'blurb', 'Parents and guardians: your students'' grades and work, and family members you invite. Sign in with the email the campus has on file.'),
      jsonb_build_object('key', 'staff', 'name', 'Staff sign-in', 'open', true,
        'blurb', 'District employees: sign in with your district account.'),
      jsonb_build_object('key', 'jobs', 'name', 'Jobs', 'open', jobs > 0, 'count', jobs,
        'blurb', 'Open positions. One profile works for every district on K12 Stack.'),
      jsonb_build_object('key', 'rentals', 'name', 'Facility rentals', 'open', exists (select 1 from org_stacks where stack_id = 'rentals'),
        'blurb', 'Community groups: request a gym, field or room. The district confirms insurance and rates.'),
      jsonb_build_object('key', 'bond', 'name', 'Bond dashboard', 'open', o.public_slug_dashboard,
        'blurb', 'How bond money is being spent, project by project.')));
end $$;

select _hand_functions_to_app();
