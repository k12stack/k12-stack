-- 0097. The LMS's three family-facing portals: Students, Teachers, Family.
--
-- Also resolves the second thing 0096 flagged. The family portal was gated on the `student` module alone, which
-- 0096 left reading as "the family portal opens because the *Employee* Stack is on" -- true, and nonsense. It now
-- opens when either the classroom (`learning`) or student records (`student`) is on, and it sits with the student
-- and teacher portals in the directory, so the three portals a family or a teacher uses read as one set.
--
-- Why either rather than just `learning`: the portal shows grades, which come from the classroom, but also
-- attendance, fees, discipline, transportation and messages, which come from the parent-rights engine in the
-- `student` module (0073). Gating it on `learning` alone would have closed the portal for a district that keeps
-- student records and has not turned the LMS on, taking away access it already had. An `or` opens it with the LMS
-- without taking anything from anyone.
--
-- The label stays "Family portal" rather than becoming "Parent portal". The portal is deliberately not
-- parents-only: a primary caregiver can invite a grandparent, sitter or tutor and choose what each may see
-- (0075's family_invitations and family_access_grants), which is the feature the demo shows with Rosa Rivera. The
-- link is easy to retitle if the district term should win.
--
-- The student portal already exists and is already gated on `learning` (0077). Teachers had no front door of their
-- own: a district could link Students and Families from its website but had to send teachers to the generic staff
-- sign-in. This adds a Teacher portal beside the student one, open on the same condition.
--
-- It is deliberately a front door, not a second gradebook. It shows a teacher their classes and what is waiting to
-- be graded, then hands off to the gradebook in the app. Grading, assignments and TEKS mastery stay in one place,
-- so there is nothing to keep in step.
--
-- Teachers need no linking call: link_staff_account (0008) is a trigger on auth.users that matches a verified
-- email to an active, non-demo staff record, so a teacher signing in with their district email already resolves
-- through current_person_id().

-- ---------------------------------------------------------------- 1. what a teacher sees at the door

-- Mirrors student_home's shape: `registered` says plainly whether this sign-in is a teacher at this district, so
-- the portal can tell someone their email is not the one the district has rather than showing an empty page.
create or replace function teacher_home() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); p people; cls jsonb;
begin
  if me is null then return jsonb_build_object('allowed', false, 'registered', false,
    'reason', 'This sign-in isn''t linked to a district staff account. Use your district email, or ask the campus office.'); end if;
  select * into p from people where id = me;
  if not has_capability(me, 'learning.class.teach') then
    return jsonb_build_object('allowed', false, 'registered', false, 'name', p.full_name,
      'reason', 'Your account is linked, but you are not set up to teach classes. Ask the campus office to add you to a class.');
  end if;
  cls := my_classes() -> 'teaching';
  return jsonb_build_object('allowed', true, 'registered', true, 'name', p.full_name,
    'classes', coalesce(cls, '[]'::jsonb),
    -- One number the teacher cares about at the door: how much work is sitting unmarked.
    'to_grade', (select coalesce(sum((c ->> 'to_grade')::int), 0) from jsonb_array_elements(coalesce(cls, '[]'::jsonb)) c),
    'app', _portal_base() || '/#/learning/gradebook');
end $$;

-- ---------------------------------------------------------------- 2. the directory gains it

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
