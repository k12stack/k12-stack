-- Core Legal & Governance Engine, phase 5: parent and guardian rights.
-- Also the minimal shared student and guardian records the parent portal, LMS and SIS will all use (no silos:
-- no stack keeps its own copy of a student). Spec: docs/knowledge-base/legal-governance/11-parental-rights-and-portal-access.md
-- and docs/design/lms-family-access.md. Reference model: reference-model/engine.py parent_permissions (ParentPortal tests).
--
-- Legal requirements (VERIFIED in the knowledge base):
--   34 CFR §99.4 either parent has full rights unless a court order, statute or binding document specifically revokes them.
--   Tex. Fam. Code §153.073 conservator rights; §153.012 address redaction; §153.074, §153.132 possession and decisions.
--   Tex. Educ. Code §§26.002, 26.004, 26.008.
-- Not settled (kept as LEGAL REVIEW REQUIRED, never decided in code): conflict CF-001 (FERPA §99.4 vs. Educ. Code §26.002),
-- the 18th-birthday transfer and its exceptions (parents.age18_transfer), whether an invitation is sufficient written consent.

-- ===========================================================================
-- 1. Shared student and guardian records
-- ===========================================================================
create table students (
  id          uuid primary key default gen_random_uuid(),
  local_id    text not null,                          -- the district's student number
  first_name  text not null,
  last_name   text not null,
  birth_date  date not null,
  grade       text,
  campus      uuid references records(id),             -- a location record (kind = 'location')
  status      text not null default 'enrolled' check (status in ('enrolled', 'withdrawn', 'graduated')),
  withdrawn_on date,
  created_by  uuid references people(id),
  created_at  timestamptz not null default now()
);
select _org_table('students');
create unique index students_local_id on students (org_id, local_id);

-- People outside the staff who sign in to the parent portal: parents, guardians, and anyone a primary caregiver invites.
-- They are never rows in people (staff), so no staff permission can reach them.
create table guardians (
  id           uuid primary key default gen_random_uuid(),
  auth_user_id uuid unique references auth.users(id) on delete set null,
  full_name    text not null,
  email        text not null,
  phone        text,
  address      text,
  created_at   timestamptz not null default now()
);
select _org_table('guardians');
create unique index guardians_email on guardians (org_id, lower(email));

-- A legal parent, guardian or person acting as a parent, verified by the campus (34 CFR §99.3).
create table student_guardians (
  id                uuid primary key default gen_random_uuid(),
  student           uuid not null references students(id),
  guardian          uuid not null references guardians(id),
  relationship      text not null check (relationship in ('parent', 'legal_guardian', 'acting_as_parent')),
  identity_verified boolean not null default false,
  verified_by       uuid references people(id),
  verified_at       timestamptz,
  is_primary        boolean not null default false,  -- the one primary caregiver (owner's design)
  pickup            boolean not null default false,  -- designated by the campus
  emergency_contact boolean not null default false,  -- designated on enrollment
  address_confidential boolean not null default false, -- set from a reviewed order (Fam. Code §153.012)
  active            boolean not null default true,
  created_at        timestamptz not null default now()
);
select _org_table('student_guardians');
create unique index student_guardians_one on student_guardians (org_id, student, guardian);
create unique index student_guardians_primary on student_guardians (org_id, student) where is_primary and active;

-- Court orders: stored as documents, reviewed by a person, never interpreted by AI (schemas/court-order.schema.json).
create table court_orders (
  id              uuid primary key default gen_random_uuid(),
  order_no        int not null,
  student         uuid not null references students(id),
  document        uuid references documents(id),
  document_sha256 text not null check (document_sha256 ~ '^[0-9a-f]{64}$'),
  court           text,
  cause_number    text,
  review_status   text not null default 'uploaded'
                  check (review_status in ('uploaded', 'under_review', 'reviewed', 'ambiguous', 'superseded')),
  uploaded_by     uuid not null references people(id),
  uploaded_at     timestamptz not null default now(),
  reviewed_by     uuid references people(id),
  reviewed_at     timestamptz,
  review_note     text,
  effective_date  date,
  expiration_date date,
  address_redaction boolean not null default false,
  redact_address_of uuid[] not null default '{}',  -- guardians whose residence the order hides (Fam. Code §153.012)
  next_review_date date
);
select _org_table('court_orders');
create unique index court_orders_no on court_orders (org_id, order_no);

create table court_order_effects (
  id         uuid primary key default gen_random_uuid(),
  court_order uuid not null references court_orders(id),
  guardian   uuid not null references guardians(id),
  permission text not null references parent_permission_categories(id),
  effect     text not null check (effect in ('grant', 'deny', 'limit', 'no_change', 'unclear')),
  conditions text,
  order_reference text                               -- the paragraph of the order
);
select _org_table('court_order_effects');

-- Addresses a restricted person may never be invited from (protective or no-contact orders). Set by the campus.
create table student_restricted_contacts (
  id       uuid primary key default gen_random_uuid(),
  student  uuid not null references students(id),
  email    text not null,
  reason   text not null,
  set_by   uuid not null references people(id),
  set_at   timestamptz not null default now(),
  active   boolean not null default true
);
select _org_table('student_restricted_contacts');

-- Primary caregiver invitations. The invitation with its scopes is the parent's written consent to disclosure
-- (consent design: REQUIRES REVIEW). Consent records are classified SD3225-02c (Schedule SD; REQUIRES REVIEW in the KB).
create table family_invitations (
  id           uuid primary key default gen_random_uuid(),
  student      uuid not null references students(id),
  invited_by   uuid not null references guardians(id),
  email        text not null,
  relationship text not null,
  scopes       text[] not null,
  token_sha256 text not null unique,
  expires_at   timestamptz not null,
  status       text not null default 'pending' check (status in ('pending', 'accepted', 'revoked', 'expired')),
  accepted_by  uuid references guardians(id),
  accepted_at  timestamptz,
  created_at   timestamptz not null default now()
);
select _org_table('family_invitations');

create table family_access_grants (
  id           uuid primary key default gen_random_uuid(),
  student      uuid not null references students(id),
  guardian     uuid not null references guardians(id),
  scopes       text[] not null,
  granted_by   uuid not null references guardians(id),
  invitation   uuid references family_invitations(id),
  student_confirmed_at timestamptz,                 -- needed once the student is 18
  active       boolean not null default true,
  revoked_at   timestamptz,
  created_at   timestamptz not null default now()
);
select _org_table('family_access_grants');

-- Every view through the portal (Schedule SD3225-02a/b: records of access). No one changes or deletes it.
create table disclosure_log (
  id        uuid primary key default gen_random_uuid(),
  student   uuid not null references students(id),
  guardian  uuid not null references guardians(id),
  area      text not null,
  basis     text not null,                           -- 'parent rights' or 'invitation <id>'
  at        timestamptz not null default now()
);
select _org_table('disclosure_log');

-- The review that starts when a student turns 18 (34 CFR §99.3; Educ. Code §26.002; parents.age18_transfer).
create table student_rights_reviews (
  id          uuid primary key default gen_random_uuid(),
  student     uuid not null references students(id),
  reason      text not null default 'turned_18',
  opened_at   timestamptz not null default now(),
  status      text not null default 'open' check (status in ('open', 'resolved')),
  outcome     text check (outcome in ('student_controls', 'parent_access_continues')),
  basis       text,
  resolved_by uuid references people(id),
  resolved_at timestamptz
);
select _org_table('student_rights_reviews');
create unique index student_rights_reviews_one on student_rights_reviews (org_id, student, reason);

select _legal_hold_guard_on(t) from unnest(array['students', 'guardians', 'student_guardians', 'court_orders', 'court_order_effects',
  'student_restricted_contacts', 'family_invitations', 'family_access_grants', 'disclosure_log', 'student_rights_reviews']::regclass[]) t;

-- ===========================================================================
-- 2. Who is asking
-- ===========================================================================
-- A guardian's district: found from their guardian account, like a renter's (0014). Nothing else changes.
create or replace function current_org() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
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
    (select g.org_id from guardians g where g.auth_user_id = auth.uid() order by g.created_at limit 1)
  )
$$;

create or replace function current_guardian_id() returns uuid
language sql stable security definer set search_path = public as $$
  select id from guardians where auth_user_id = auth.uid()
$$;

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
 ('campus.students.view', 'campus', 'Students', 'See students and their families', 'Students enrolled at the campuses this person serves, with their verified parents and guardians.', true, 50),
 ('campus.family.manage', 'campus', 'Students', 'Verify parents and file court orders', 'Verify a parent''s identity, set the primary caregiver, designate pickup and emergency contacts, and file court orders for review.', true, 51)
on conflict (key) do nothing;

create or replace function _family_setup(p_org uuid) returns void language plpgsql security definer set search_path to 'public' as $$
begin
  perform set_config('k12.org', p_org::text, true);
  insert into role_capabilities (org_id, base, capability)
  select p_org, x.base, x.cap from (values
    ('Principal', 'campus.students.view'), ('Principal', 'campus.family.manage'),
    ('Assistant Principal', 'campus.students.view'), ('Assistant Principal', 'campus.family.manage'),
    ('Administrative Assistant', 'campus.students.view'), ('Administrative Assistant', 'campus.family.manage'),
    ('Counselor', 'campus.students.view'), ('Attendance Clerk', 'campus.students.view'),
    ('Director', 'campus.students.view'), ('Director', 'campus.family.manage')) x(base, cap)
  on conflict do nothing;
end $$;
do $$ declare o uuid; begin
  for o in select id from organizations loop perform _family_setup(o); end loop;
  perform set_config('k12.org', '', true);
end $$;
create or replace function _family_on_stack() returns trigger language plpgsql security definer set search_path to 'public' as $$
begin
  if new.stack_id = 'student' and coalesce(current_setting('k12.cloning', true), '') <> 'on'
     and exists (select 1 from people where org_id = new.org_id) then
    perform _family_setup(new.org_id);
  end if;
  return new;
end $$;
drop trigger if exists family_on_stack on org_stacks;
create trigger family_on_stack after insert on org_stacks for each row execute function _family_on_stack();

-- Campus staff act only on students at the campuses they serve
create or replace function _student_staff(p_student uuid, p_cap text) returns boolean
language sql stable security definer set search_path = public as $$
  select has_capability(current_person_id(), p_cap)
     and (select campus from students where id = p_student) = any (campus_scope(current_person_id()))
$$;

-- Court orders are reviewed by legal counsel or the privacy officer; when the district turns off
-- parents.order_review_required, campus staff with campus.family.manage may also review. Never the uploader.
create or replace function _may_review_orders(p_person uuid, p_student uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select _holds_legal_role(p_person, 'legal_counsel') or _holds_legal_role(p_person, 'privacy_officer')
      or (legal_value('parents.order_review_required') = 'false'::jsonb and _student_staff(p_student, 'campus.family.manage'))
$$;

create or replace function _age_on(p_birth date, p_day date default current_date) returns int
language sql immutable as $$ select extract(year from age(p_day, p_birth))::int $$;

-- ===========================================================================
-- 3. The permission matrix (14 independent categories; reference model DEFAULTS)
-- ===========================================================================
-- Defaults for a verified parent. A restriction in one category never spreads to another.
create or replace function _parent_default(p_category text, out state text, out basis text, out rule_ids text[])
language sql immutable as $$
  select d.state, d.basis, d.rule_ids from (values
    ('identity', 'allowed', 'Verified by the campus', array['R-US-FERPA-001']),
    ('conservatorship_status', 'LEGAL REVIEW REQUIRED', 'Recorded from the order', array['R-TX-FAM-003']),
    ('view_education_records', 'allowed', 'Either parent has full rights unless specifically revoked (34 CFR §99.4)', array['R-US-FERPA-002', 'R-TX-EDC-002']),
    ('view_discipline', 'allowed', 'Disciplinary records are written records a parent may access (Educ. Code §26.004)', array['R-TX-EDC-002']),
    ('receive_information', 'allowed', 'Full information and required notices (Educ. Code §26.008)', array['R-TX-EDC-003', 'R-TX-FAM-001']),
    ('educational_decisions', 'LEGAL REVIEW REQUIRED', 'Depends on conservatorship in the order (Fam. Code §153.132)', array['R-TX-FAM-003']),
    ('communicate_with_staff', 'allowed', 'Consult school officials (Fam. Code §153.073)', array['R-TX-FAM-001']),
    ('attend_events', 'allowed', 'Attend school activities (Fam. Code §153.073)', array['R-TX-FAM-001']),
    ('participate_activities', 'allowed', 'District procedure', array[]::text[]),
    ('physical_possession', 'LEGAL REVIEW REQUIRED', 'Set only from the order (Fam. Code §153.074)', array['R-TX-FAM-002']),
    ('authorized_pickup', 'denied', 'Only people the campus designates may pick up', array[]::text[]),
    ('contact_restrictions', 'allowed', 'No restriction recorded', array[]::text[]),
    ('emergency_contact', 'LEGAL REVIEW REQUIRED', 'Set from enrollment designation', array['R-TX-FAM-001']),
    ('update_contact_info', 'allowed', 'District procedure', array[]::text[])
  ) d(cat, state, basis, rule_ids) where d.cat = p_category
$$;

-- Computes one parent's permissions for one student. Read-only: it changes nothing.
create or replace function _parent_permissions(p_student uuid, p_guardian uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  sg student_guardians; st students; c record; o record; e record; d record;
  perms jsonb := '{}'; flags jsonb := '[]'; rev student_rights_reviews; prev jsonb;
begin
  select * into st from students where id = p_student;
  select * into sg from student_guardians where student = p_student and guardian = p_guardian and active;
  if st.id is null or sg.id is null or not sg.identity_verified then
    select jsonb_object_agg(id, jsonb_build_object('state', 'denied', 'access', false,
             'basis', case when sg.id is null then 'Not a parent or guardian of this student on file' else 'Identity not verified by the campus' end))
      into perms from parent_permission_categories;
    return jsonb_build_object('permissions', perms, 'flags', flags);
  end if;
  for c in select id from parent_permission_categories order by id loop
    select * into d from _parent_default(c.id);
    perms := perms || jsonb_build_object(c.id, jsonb_build_object('state', coalesce(d.state, 'LEGAL REVIEW REQUIRED'),
               'basis', coalesce(d.basis, 'No default in this baseline'), 'rule_ids', to_jsonb(coalesce(d.rule_ids, '{}')), 'order_id', null));
  end loop;
  if sg.pickup then
    perms := jsonb_set(perms, '{authorized_pickup}', jsonb_build_object('state', 'allowed', 'basis', 'Designated by the campus', 'rule_ids', '[]'::jsonb, 'order_id', null));
  end if;
  if sg.emergency_contact then
    perms := jsonb_set(perms, '{emergency_contact}', jsonb_build_object('state', 'allowed', 'basis', 'Designated on enrollment', 'rule_ids', '["R-TX-FAM-001"]'::jsonb, 'order_id', null));
  end if;

  for o in select * from court_orders where student = p_student and review_status <> 'superseded' order by uploaded_at loop
    if o.expiration_date is not null and o.expiration_date < current_date then
      flags := flags || to_jsonb(format('Order %s has expired; review it.', o.order_no));
      continue;
    end if;
    for e in select * from court_order_effects where court_order = o.id and guardian = p_guardian loop
      if o.review_status in ('uploaded', 'under_review', 'ambiguous') or e.effect = 'unclear' then
        -- Nothing changes automatically: current access is kept, and the category says it needs review.
        prev := perms -> e.permission;
        perms := jsonb_set(perms, array[e.permission], prev || jsonb_build_object('state', 'LEGAL REVIEW REQUIRED', 'kept_state', prev ->> 'state',
                   'basis', format('Order %s not yet reviewed or unclear; current access kept, nothing changed automatically', o.order_no), 'order_id', o.id));
      elsif o.effective_date is not null and o.effective_date > current_date then
        flags := flags || to_jsonb(format('Order %s takes effect on %s.', o.order_no, o.effective_date));
      elsif e.effect in ('deny', 'limit', 'grant') then
        perms := jsonb_set(perms, array[e.permission], jsonb_build_object(
                   'state', case e.effect when 'deny' then 'denied' when 'limit' then 'limited' else 'allowed' end,
                   'basis', format('Reviewed order %s', o.order_no), 'rule_ids', '["R-TX-FAM-001"]'::jsonb, 'order_id', o.id, 'conditions', e.conditions));
      end if;
      if e.permission in ('physical_possession', 'authorized_pickup') and e.effect = 'deny' then
        flags := flags || to_jsonb(format('CF-001: order %s limits %s. Education-record access is unchanged; counsel should confirm (34 CFR §99.4 vs. Tex. Educ. Code §26.002).',
                   o.order_no, e.permission));
      end if;
    end loop;
  end loop;

  if _age_on(st.birth_date) >= 18 then
    select * into rev from student_rights_reviews where student = p_student and reason = 'turned_18';
    for c in select unnest(array['view_education_records', 'view_discipline', 'receive_information', 'educational_decisions']) id loop
      if rev.status = 'resolved' and rev.outcome = 'parent_access_continues' and c.id <> 'educational_decisions' then
        perms := jsonb_set(perms, array[c.id], (perms -> c.id) || jsonb_build_object('basis', 'Student is 18; parent access continues: ' || rev.basis));
      else
        perms := jsonb_set(perms, array[c.id], (perms -> c.id) || jsonb_build_object('state', 'LEGAL REVIEW REQUIRED', 'kept_state', null,
                   'basis', 'Student is 18: rights belong to the student; exceptions need review (R-US-FERPA-003)'));
      end if;
    end loop;
  end if;

  -- access: what the portal does now. Allowed or limited; or a pending order review that kept an allowed state.
  for c in select key from jsonb_each(perms) loop
    perms := jsonb_set(perms, array[c.key, 'access'], to_jsonb(
      (perms -> c.key ->> 'state') in ('allowed', 'limited') or coalesce(perms -> c.key ->> 'kept_state', '') in ('allowed', 'limited')));
  end loop;
  return jsonb_build_object('permissions', perms, 'flags', flags);
end $$;

-- Callable by the parent for their own permissions, by campus staff for students they serve, and by order reviewers.
create or replace function parent_permissions(p_student uuid, p_guardian uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not (p_guardian = current_guardian_id() or _student_staff(p_student, 'campus.students.view')
          or _may_review_orders(current_person_id(), p_student)) then
    return jsonb_build_object('allowed', false, 'reason', 'You can see only your own permissions, or those of families at your campuses.');
  end if;
  return jsonb_build_object('allowed', true) || _parent_permissions(p_student, p_guardian);
end $$;

-- ===========================================================================
-- 4. Campus actions: verify parents, designations, primary caregiver
-- ===========================================================================
create or replace function verify_guardian(p_student uuid, p_guardian uuid, p_relationship text,
  p_pickup boolean default false, p_emergency boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); lid uuid;
begin
  if not _student_staff(p_student, 'campus.family.manage') then
    return refuse('student.guardian.verify', 'Only campus staff who verify families at this student''s campus can do this.', p_student::text);
  end if;
  if p_relationship not in ('parent', 'legal_guardian', 'acting_as_parent') then
    return jsonb_build_object('allowed', false, 'reason', 'Relationship must be parent, legal guardian or acting as a parent (34 CFR §99.3).');
  end if;
  insert into student_guardians (student, guardian, relationship, identity_verified, verified_by, verified_at, pickup, emergency_contact)
  values (p_student, p_guardian, p_relationship, true, me, now(), p_pickup, p_emergency)
  on conflict (org_id, student, guardian) do update set relationship = excluded.relationship, identity_verified = true,
    verified_by = me, verified_at = now(), pickup = excluded.pickup, emergency_contact = excluded.emergency_contact, active = true
  returning id into lid;
  perform write_audit('student.guardian.verify', 'Allowed', format('student %s guardian %s as %s', p_student, p_guardian, p_relationship));
  perform _publish('student.guardian.verified', jsonb_build_object('student', p_student, 'guardian', p_guardian), null);
  return jsonb_build_object('allowed', true, 'id', lid);
end $$;

-- The campus sets the primary caregiver; the caregiver can't promote themselves.
create or replace function set_primary_caregiver(p_student uuid, p_guardian uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _student_staff(p_student, 'campus.family.manage') then
    return refuse('student.primary.set', 'The campus sets the primary caregiver.', p_student::text);
  end if;
  if not exists (select 1 from student_guardians where student = p_student and guardian = p_guardian and active and identity_verified
                  and relationship in ('parent', 'legal_guardian')) then
    return jsonb_build_object('allowed', false, 'reason', 'The primary caregiver must be a verified parent or legal guardian.');
  end if;
  update student_guardians set is_primary = false where student = p_student and is_primary;
  update student_guardians set is_primary = true where student = p_student and guardian = p_guardian;
  perform write_audit('student.primary.set', 'Allowed', format('student %s primary %s', p_student, p_guardian));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function restrict_contact(p_student uuid, p_email text, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _student_staff(p_student, 'campus.family.manage') then
    return refuse('student.contact.restrict', 'Only campus staff who manage families at this campus can do this.', p_student::text);
  end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give the reason (the order or document).'); end if;
  insert into student_restricted_contacts (student, email, reason, set_by) values (p_student, lower(trim(p_email)), p_reason, current_person_id());
  -- Any invitation already accepted by that address ends now
  update family_access_grants g set active = false, revoked_at = now()
    from guardians x where x.id = g.guardian and g.student = p_student and g.active and lower(x.email) = lower(trim(p_email));
  perform write_audit('student.contact.restrict', 'Allowed', format('student %s', p_student));
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 5. Court orders: an upload changes nothing until a person reviews it
-- ===========================================================================
create or replace function upload_court_order(p_student uuid, p_document uuid, p_sha256 text, p_court text, p_cause text,
  p_effective date, p_expiration date, p_effects jsonb, p_redact_address_of uuid[] default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); oid uuid; n int; e jsonb;
begin
  if not _student_staff(p_student, 'campus.family.manage') then
    return refuse('student.court_order.upload', 'Only campus staff who manage families at this campus file court orders.', p_student::text);
  end if;
  if coalesce(p_sha256, '') !~ '^[0-9a-f]{64}$' then return jsonb_build_object('allowed', false, 'reason', 'Attach the order document (its SHA-256 hash).'); end if;
  if jsonb_typeof(coalesce(p_effects, '[]')) <> 'array' then return jsonb_build_object('allowed', false, 'reason', 'Effects must be a list.'); end if;
  for e in select * from jsonb_array_elements(coalesce(p_effects, '[]')) loop
    if not exists (select 1 from student_guardians where student = p_student and guardian = (e ->> 'guardian')::uuid) then
      return jsonb_build_object('allowed', false, 'reason', 'Each effect must name a parent or guardian of this student.');
    end if;
    if not exists (select 1 from parent_permission_categories where id = e ->> 'permission') then
      return jsonb_build_object('allowed', false, 'reason', format('%s isn''t a permission category.', e ->> 'permission'));
    end if;
  end loop;
  select coalesce(max(order_no), 0) + 1 into n from court_orders;
  insert into court_orders (order_no, student, document, document_sha256, court, cause_number, uploaded_by, effective_date, expiration_date,
    address_redaction, redact_address_of)
  values (n, p_student, p_document, p_sha256, p_court, p_cause, me, p_effective, p_expiration,
    cardinality(coalesce(p_redact_address_of, '{}')) > 0, coalesce(p_redact_address_of, '{}')) returning id into oid;
  insert into court_order_effects (court_order, guardian, permission, effect, conditions, order_reference)
  select oid, (x ->> 'guardian')::uuid, x ->> 'permission', coalesce(x ->> 'effect', 'unclear'), x ->> 'conditions', x ->> 'order_reference'
    from jsonb_array_elements(coalesce(p_effects, '[]')) x;
  -- Custody documents: Schedule SD3200-03 (VERIFIED; compound period, never turned into a date here)
  insert into record_classifications (table_name, record_id, series_number, trigger_dates, source, classified_by)
  values ('court_orders', oid::text, 'SD3200-03', '{}', 'default_map', me) on conflict do nothing;
  perform write_audit('student.court_order.upload', 'Allowed', format('order %s for student %s', n, p_student));
  perform _publish('student.court_order.uploaded', jsonb_build_object('order_id', oid, 'order_no', n, 'student', p_student), null);
  return jsonb_build_object('allowed', true, 'id', oid, 'order_no', n,
    'note', 'Filed. Nothing changes until the order is reviewed; affected permissions show LEGAL REVIEW REQUIRED.');
end $$;

-- A person reviews the order and confirms (or corrects) what it does, category by category.
create or replace function review_court_order(p_order uuid, p_status text, p_note text, p_effects jsonb default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); o court_orders;
begin
  select * into o from court_orders where id = p_order;
  if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such order.'); end if;
  if (select current_level()) = 6 then return refuse('student.court_order.review', 'The System Architect never reviews court orders.', p_order::text); end if;
  if not _may_review_orders(me, o.student) then
    return refuse('student.court_order.review', 'Court orders are reviewed by legal counsel or the privacy officer (parents.order_review_required).', p_order::text);
  end if;
  if o.uploaded_by = me then return refuse('student.court_order.review', 'The person who filed an order can''t review it.', p_order::text); end if;
  if p_status not in ('under_review', 'reviewed', 'ambiguous', 'superseded') then
    return jsonb_build_object('allowed', false, 'reason', 'Status must be under review, reviewed, ambiguous or superseded.');
  end if;
  if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Record what the review found.'); end if;
  if p_effects is not null then
    delete from court_order_effects where court_order = p_order;
    insert into court_order_effects (court_order, guardian, permission, effect, conditions, order_reference)
    select p_order, (x ->> 'guardian')::uuid, x ->> 'permission', coalesce(x ->> 'effect', 'unclear'), x ->> 'conditions', x ->> 'order_reference'
      from jsonb_array_elements(p_effects) x;
  end if;
  update court_orders set review_status = p_status, reviewed_by = me, reviewed_at = now(), review_note = p_note,
    next_review_date = case when expiration_date is not null
                            then expiration_date - coalesce((legal_value('parents.review_reminder_days') #>> '{}')::int, 30) end
   where id = p_order;
  -- Address redaction applies everywhere once the order is reviewed (Fam. Code §153.012)
  if p_status = 'reviewed' and o.address_redaction then
    update student_guardians set address_confidential = true where student = o.student and guardian = any (o.redact_address_of);
  end if;
  perform write_audit('student.court_order.review', 'Allowed', format('order %s %s', o.order_no, p_status));
  perform _publish('student.court_order.reviewed', jsonb_build_object('order_id', p_order, 'status', p_status, 'student', o.student), null);
  return jsonb_build_object('allowed', true);
end $$;

-- Orders expiring within the reminder window (parents.review_reminder_days), for the campus and reviewers
create or replace function court_orders_due_for_review() returns table (order_id uuid, order_no int, student uuid, expiration_date date, days_left int)
language sql stable security definer set search_path = public as $$
  select o.id, o.order_no, o.student, o.expiration_date, (o.expiration_date - current_date)
    from court_orders o
   where o.review_status <> 'superseded' and o.expiration_date is not null
     and o.expiration_date <= current_date + coalesce((legal_value('parents.review_reminder_days') #>> '{}')::int, 30)
     and (_student_staff(o.student, 'campus.family.manage') or _may_review_orders(current_person_id(), o.student))
   order by o.expiration_date
$$;

-- ===========================================================================
-- 6. The 18th birthday
-- ===========================================================================
create or replace function open_age18_reviews() returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  insert into student_rights_reviews (student, reason)
  select s.id, 'turned_18' from students s
   where s.status = 'enrolled' and _age_on(s.birth_date) >= 18
     and not exists (select 1 from student_rights_reviews r where r.student = s.id and r.reason = 'turned_18');
  get diagnostics n = row_count;
  if n > 0 then perform _publish('student.rights.transferred', jsonb_build_object('reviews_opened', n), null); end if;
  return n;
end $$;

create or replace function resolve_age18_review(p_review uuid, p_outcome text, p_basis text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r student_rights_reviews;
begin
  select * into r from student_rights_reviews where id = p_review;
  if r.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such review.'); end if;
  if not (_holds_legal_role(current_person_id(), 'legal_counsel') or _holds_legal_role(current_person_id(), 'privacy_officer')) then
    return refuse('student.rights.review', 'Legal counsel or the privacy officer resolves the 18th-birthday review (parents.age18_transfer).', p_review::text);
  end if;
  if p_outcome not in ('student_controls', 'parent_access_continues') then
    return jsonb_build_object('allowed', false, 'reason', 'Outcome must be student controls or parent access continues.');
  end if;
  if coalesce(trim(p_basis), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Cite the basis (e.g. the student''s written consent, or the dependency exception under district policy).');
  end if;
  update student_rights_reviews set status = 'resolved', outcome = p_outcome, basis = p_basis, resolved_by = current_person_id(), resolved_at = now()
   where id = p_review;
  perform write_audit('student.rights.review', 'Allowed', format('student %s %s', r.student, p_outcome));
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 7. Primary caregiver invitations (owner's design)
-- ===========================================================================
create or replace function _family_scopes() returns text[] language sql immutable as $$
  select array['grades', 'attendance', 'fees_view', 'fees_pay', 'discipline', 'messages', 'transportation']
$$;

create or replace function invite_family(p_student uuid, p_email text, p_relationship text, p_scopes text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_guardian_id(); tok text; days int; st students; iid uuid;
begin
  select * into st from students where id = p_student;
  if me is null or not exists (select 1 from student_guardians where student = p_student and guardian = me and is_primary and active and identity_verified) then
    perform write_audit('student.family.invite', 'Denied', format('guardian %s student %s: not the primary caregiver', me, p_student));
    return jsonb_build_object('allowed', false, 'reason', 'Only the student''s primary caregiver can invite family members.');
  end if;
  if legal_value('parents.invitations_enabled') = 'false'::jsonb then
    return jsonb_build_object('allowed', false, 'reason', 'The district has turned off family invitations.');
  end if;
  if _age_on(st.birth_date) >= 18 then
    return jsonb_build_object('allowed', false, 'reason', 'The student is 18. Family access now belongs to the student (34 CFR §99.3).');
  end if;
  if coalesce(trim(p_email), '') !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return jsonb_build_object('allowed', false, 'reason', 'Enter a valid email address.'); end if;
  if cardinality(coalesce(p_scopes, '{}')) = 0 or not (p_scopes <@ _family_scopes()) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose what they may see: ' || array_to_string(_family_scopes(), ', ') || '.');
  end if;
  if coalesce(trim(p_relationship), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say how they are related (grandparent, sitter, tutor…).'); end if;
  if exists (select 1 from student_restricted_contacts where student = p_student and active and email = lower(trim(p_email))) then
    -- The caregiver isn't told why; the campus is alerted.
    perform write_audit('student.family.invite', 'Denied', format('student %s: invitation to a restricted address', p_student));
    perform _publish('student.family.restricted_invite', jsonb_build_object('student', p_student), null);
    return jsonb_build_object('allowed', false, 'reason', 'This invitation can''t be sent. Please contact the campus office.');
  end if;
  days := coalesce((select (value #>> '{}')::int from settings where key = 'family_invitation_days'), 7);
  -- The link names the district (as public job pages do) and carries 244 random bits
  tok := current_org()::text || '.' || replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  insert into family_invitations (student, invited_by, email, relationship, scopes, token_sha256, expires_at)
  values (p_student, me, lower(trim(p_email)), p_relationship, p_scopes, encode(sha256(convert_to(tok, 'UTF8')), 'hex'), now() + make_interval(days => days))
  returning id into iid;
  perform write_audit('student.family.invite', 'Allowed', format('guardian %s student %s scopes %s', me, p_student, p_scopes));
  -- The link is shown once and emailed; only its hash is kept.
  return jsonb_build_object('allowed', true, 'id', iid, 'token', tok, 'expires_in_days', days);
end $$;

create or replace function accept_family_invitation(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare inv family_invitations; me uuid; my_email text; gid uuid;
begin
  if coalesce(p_token, '') !~ '^[0-9a-f-]{36}\.[0-9a-f]{64}$' then return jsonb_build_object('allowed', false, 'reason', 'This invitation link isn''t valid.'); end if;
  perform set_config('k12.org', split_part(p_token, '.', 1), true);
  me := (select id from guardians where auth_user_id = auth.uid());
  select * into inv from family_invitations where token_sha256 = encode(sha256(convert_to(coalesce(p_token, ''), 'UTF8')), 'hex');
  if inv.id is null or inv.status <> 'pending' then return jsonb_build_object('allowed', false, 'reason', 'This invitation link isn''t valid.'); end if;
  if inv.expires_at < now() then
    update family_invitations set status = 'expired' where id = inv.id;
    return jsonb_build_object('allowed', false, 'reason', 'This invitation has expired. Ask for a new one.');
  end if;
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in or create an account first.'); end if;
  my_email := lower(coalesce((select email from guardians where id = me), auth.jwt() ->> 'email', ''));
  if my_email <> inv.email then
    perform write_audit('student.family.accept', 'Denied', format('invitation %s: signed-in email differs', inv.id));
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with the email address the invitation was sent to.');
  end if;
  if exists (select 1 from student_restricted_contacts where student = inv.student and active and email = inv.email) then
    update family_invitations set status = 'revoked' where id = inv.id;
    return jsonb_build_object('allowed', false, 'reason', 'This invitation can''t be accepted. Please contact the campus office.');
  end if;
  if me is null then
    insert into guardians (auth_user_id, full_name, email) values (auth.uid(), coalesce(auth.jwt() ->> 'name', inv.email), inv.email) returning id into me;
  end if;
  update family_invitations set status = 'accepted', accepted_by = me, accepted_at = now() where id = inv.id;
  insert into family_access_grants (student, guardian, scopes, granted_by, invitation)
  values (inv.student, me, inv.scopes, inv.invited_by, inv.id) returning id into gid;
  -- The grant is the parent's written consent to disclosure: Schedule SD3225-02c (REQUIRES REVIEW in the KB)
  insert into record_classifications (table_name, record_id, series_number, trigger_dates, source)
  values ('family_access_grants', gid::text, 'SD3225-02c', '{}', 'default_map') on conflict do nothing;
  perform write_audit('student.family.accept', 'Allowed', format('guardian %s student %s', me, inv.student));
  return jsonb_build_object('allowed', true, 'grant', gid);
end $$;

create or replace function change_family_access(p_grant uuid, p_scopes text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare g family_access_grants;
begin
  select * into g from family_access_grants where id = p_grant and active;
  if g.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such active access.'); end if;
  if not exists (select 1 from student_guardians where student = g.student and guardian = current_guardian_id() and is_primary and active) then
    return jsonb_build_object('allowed', false, 'reason', 'Only the primary caregiver changes family access.');
  end if;
  if cardinality(coalesce(p_scopes, '{}')) = 0 then
    update family_access_grants set active = false, revoked_at = now() where id = p_grant;
    perform write_audit('student.family.remove', 'Allowed', format('grant %s', p_grant));
    return jsonb_build_object('allowed', true, 'removed', true);
  end if;
  if not (p_scopes <@ _family_scopes()) then return jsonb_build_object('allowed', false, 'reason', 'Unknown scope.'); end if;
  update family_access_grants set scopes = p_scopes where id = p_grant;
  perform write_audit('student.family.change', 'Allowed', format('grant %s scopes %s', p_grant, p_scopes));
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 8. The portal asks before it shows anything, and every view is logged
-- ===========================================================================
-- Portal areas and the parent category each needs
create or replace function _area_category(p_area text) returns text language sql immutable as $$
  select case p_area when 'grades' then 'view_education_records' when 'attendance' then 'view_education_records'
                     when 'discipline' then 'view_discipline' when 'fees' then 'receive_information'
                     when 'messages' then 'communicate_with_staff' when 'transportation' then 'receive_information' end
$$;

create or replace function portal_view(p_student uuid, p_area text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_guardian_id(); cat text := _area_category(p_area); p jsonb; g family_access_grants; st students;
begin
  if cat is null then return jsonb_build_object('allowed', false, 'reason', 'Unknown portal area.'); end if;
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to the parent portal.'); end if;
  select * into st from students where id = p_student;
  if exists (select 1 from student_guardians where student = p_student and guardian = me and active) then
    p := _parent_permissions(p_student, me) -> 'permissions' -> cat;
    if (p ->> 'access')::boolean then
      insert into disclosure_log (student, guardian, area, basis) values (p_student, me, p_area, 'parent rights');
      return jsonb_build_object('allowed', true, 'basis', p ->> 'basis', 'state', p ->> 'state');
    end if;
    perform write_audit('student.portal.view', 'Denied', format('guardian %s student %s %s', me, p_student, p_area));
    return jsonb_build_object('allowed', false, 'reason', p ->> 'basis');
  end if;
  select * into g from family_access_grants where student = p_student and guardian = me and active order by created_at desc limit 1;
  if g.id is not null and (p_area = any (g.scopes) or (p_area = 'fees' and g.scopes && array['fees_view', 'fees_pay'])) then
    if _age_on(st.birth_date) >= 18 and g.student_confirmed_at is null then
      return jsonb_build_object('allowed', false, 'reason', 'The student is 18 and hasn''t confirmed your access.');
    end if;
    if exists (select 1 from student_restricted_contacts c join guardians x on lower(x.email) = c.email
                where c.student = p_student and c.active and x.id = me) then
      return jsonb_build_object('allowed', false, 'reason', 'Please contact the campus office.');
    end if;
    insert into disclosure_log (student, guardian, area, basis) values (p_student, me, p_area, 'invitation ' || g.invitation);
    return jsonb_build_object('allowed', true, 'basis', 'Invited by the primary caregiver');
  end if;
  perform write_audit('student.portal.view', 'Denied', format('guardian %s student %s %s', me, p_student, p_area));
  return jsonb_build_object('allowed', false, 'reason', 'You don''t have access to this.');
end $$;

-- The family as the portal shows it. Addresses ordered confidential are hidden from everyone but the campus
-- (Fam. Code §153.012). Invitees never see other invitees or the caregiver's contact details.
create or replace function family_contacts(p_student uuid) returns table (guardian uuid, full_name text, relationship text,
  is_primary boolean, email text, phone text, address text)
language plpgsql stable security definer set search_path = public as $$
#variable_conflict use_column
declare me uuid := current_guardian_id(); staff boolean := _student_staff(p_student, 'campus.students.view');
begin
  if not staff and not exists (select 1 from student_guardians where student = p_student and guardian = me and active and identity_verified) then
    return;
  end if;
  return query
  select g.id, g.full_name, sg.relationship, sg.is_primary,
         case when staff or g.id = me then g.email end, case when staff or g.id = me then g.phone end,
         case when g.id = me or staff then g.address when sg.address_confidential then null else g.address end
    from student_guardians sg join guardians g on g.id = sg.guardian
   where sg.student = p_student and sg.active;
end $$;

-- ===========================================================================
-- 9. Who can read the tables directly (writes only through the functions above)
-- ===========================================================================
create policy students_read on students for select to authenticated using (
  _student_staff(id, 'campus.students.view')
  or exists (select 1 from student_guardians sg where sg.student = students.id and sg.guardian = current_guardian_id() and sg.active and sg.identity_verified)
  or exists (select 1 from family_access_grants g where g.student = students.id and g.guardian = current_guardian_id() and g.active));
create policy guardians_read on guardians for select to authenticated using (
  id = current_guardian_id()
  or exists (select 1 from student_guardians sg where sg.guardian = guardians.id and _student_staff(sg.student, 'campus.students.view')));
create policy student_guardians_read on student_guardians for select to authenticated using (
  guardian = current_guardian_id() or _student_staff(student, 'campus.students.view'));
create policy court_orders_read on court_orders for select to authenticated using (
  _student_staff(student, 'campus.family.manage') or _may_review_orders(current_person_id(), student));
create policy court_order_effects_read on court_order_effects for select to authenticated using (
  exists (select 1 from court_orders o where o.id = court_order
          and (_student_staff(o.student, 'campus.family.manage') or _may_review_orders(current_person_id(), o.student))));
create policy restricted_read on student_restricted_contacts for select to authenticated using (_student_staff(student, 'campus.family.manage'));
create policy invitations_read on family_invitations for select to authenticated using (
  invited_by = current_guardian_id() or _student_staff(student, 'campus.family.manage'));
create policy grants_read on family_access_grants for select to authenticated using (
  guardian = current_guardian_id() or granted_by = current_guardian_id() or _student_staff(student, 'campus.family.manage'));
create policy disclosure_read on disclosure_log for select to authenticated using (
  _student_staff(student, 'campus.family.manage')
  or exists (select 1 from student_guardians sg where sg.student = disclosure_log.student and sg.guardian = current_guardian_id() and sg.is_primary));
create policy rights_reviews_read on student_rights_reviews for select to authenticated using (
  _student_staff(student, 'campus.family.manage') or _may_review_orders(current_person_id(), student));

revoke insert, update, delete, truncate on students, guardians, student_guardians, court_orders, court_order_effects, student_restricted_contacts,
  family_invitations, family_access_grants, disclosure_log, student_rights_reviews from authenticated, anon;
grant select on students, guardians, student_guardians, court_orders, court_order_effects, student_restricted_contacts,
  family_invitations, family_access_grants, disclosure_log, student_rights_reviews to authenticated;

-- District setting: how long an invitation link lasts (owner's design default: 7 days)
insert into settings (org_id, key, value, basis, category, label, value_type, owner, min_value, max_value)
select o.id, 'family_invitation_days', '7', 'District practice (docs/design/lms-family-access.md). Invitation links are single-use and expire.',
       'Parent portal', 'Family invitation links expire after this many days', 'number', 'department:campus_services', 1, 30
  from organizations o
on conflict do nothing;

revoke all on function _student_staff(uuid, text), _may_review_orders(uuid, uuid), _parent_permissions(uuid, uuid),
  _family_setup(uuid), _family_on_stack() from public, anon, authenticated;
-- The read policies call these two yes/no checks
grant execute on function _student_staff(uuid, text), _may_review_orders(uuid, uuid) to authenticated;
revoke all on function parent_permissions(uuid, uuid), verify_guardian(uuid, uuid, text, boolean, boolean), set_primary_caregiver(uuid, uuid),
  restrict_contact(uuid, text, text), upload_court_order(uuid, uuid, text, text, text, date, date, jsonb, uuid[]),
  review_court_order(uuid, text, text, jsonb), court_orders_due_for_review(), open_age18_reviews(), resolve_age18_review(uuid, text, text),
  invite_family(uuid, text, text, text[]), accept_family_invitation(text), change_family_access(uuid, text[]),
  portal_view(uuid, text), family_contacts(uuid), current_guardian_id() from public, anon;
grant execute on function parent_permissions(uuid, uuid), verify_guardian(uuid, uuid, text, boolean, boolean), set_primary_caregiver(uuid, uuid),
  restrict_contact(uuid, text, text), upload_court_order(uuid, uuid, text, text, text, date, date, jsonb, uuid[]),
  review_court_order(uuid, text, text, jsonb), court_orders_due_for_review(), resolve_age18_review(uuid, text, text),
  invite_family(uuid, text, text, text[]), accept_family_invitation(text), change_family_access(uuid, text[]),
  portal_view(uuid, text), family_contacts(uuid), current_guardian_id() to authenticated;

-- ===========================================================================
-- 10. Bulk loading from the district's enrollment system (CLAUDE.md: anything a district sets up is bulk-loadable)
-- ===========================================================================
create or replace function save_student(p_local_id text, p_first text, p_last text, p_birth date, p_grade text, p_campus_key text,
  p_status text default 'enrolled') returns jsonb
language plpgsql security definer set search_path = public as $$
declare loc uuid; sid uuid;
begin
  select id into loc from records where kind = 'location' and key = p_campus_key;
  if loc is null then return jsonb_build_object('allowed', false, 'reason', format('No campus location %s.', p_campus_key)); end if;
  if not (has_capability(current_person_id(), 'campus.family.manage') and loc = any (campus_scope(current_person_id()))) then
    return refuse('student.student.save', 'Only campus staff who manage families at this campus enroll students.', p_local_id);
  end if;
  if coalesce(trim(p_local_id), '') = '' or coalesce(trim(p_first), '') = '' or coalesce(trim(p_last), '') = '' or p_birth is null then
    return jsonb_build_object('allowed', false, 'reason', 'Student number, first and last name and birth date are required.');
  end if;
  if p_status not in ('enrolled', 'withdrawn', 'graduated') then return jsonb_build_object('allowed', false, 'reason', 'Status must be enrolled, withdrawn or graduated.'); end if;
  insert into students (local_id, first_name, last_name, birth_date, grade, campus, status, withdrawn_on, created_by)
  values (trim(p_local_id), trim(p_first), trim(p_last), p_birth, p_grade, loc, p_status, case when p_status = 'withdrawn' then current_date end, current_person_id())
  on conflict (org_id, local_id) do update set first_name = excluded.first_name, last_name = excluded.last_name, birth_date = excluded.birth_date,
    grade = excluded.grade, campus = excluded.campus, status = excluded.status,
    withdrawn_on = case when excluded.status = 'withdrawn' then coalesce(students.withdrawn_on, current_date) end
  returning id into sid;
  perform write_audit('student.student.save', 'Allowed', p_local_id);
  return jsonb_build_object('allowed', true, 'id', sid);
end $$;

-- A parent or guardian the campus has verified in its enrollment system. Invitees are never loaded this way.
create or replace function save_student_family(p_student_local_id text, p_full_name text, p_email text, p_phone text, p_relationship text,
  p_primary boolean default false, p_pickup boolean default false, p_emergency boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare sid uuid; gid uuid; r jsonb;
begin
  select id into sid from students where local_id = p_student_local_id;
  if sid is null then return jsonb_build_object('allowed', false, 'reason', format('No student %s. Load students first.', p_student_local_id)); end if;
  if not _student_staff(sid, 'campus.family.manage') then
    return refuse('student.guardian.verify', 'Only campus staff who verify families at this student''s campus can do this.', p_student_local_id);
  end if;
  if coalesce(trim(p_email), '') !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return jsonb_build_object('allowed', false, 'reason', 'Enter a valid email address.'); end if;
  insert into guardians (full_name, email, phone) values (trim(p_full_name), lower(trim(p_email)), p_phone)
  on conflict (org_id, lower(email)) do update set full_name = excluded.full_name, phone = coalesce(excluded.phone, guardians.phone)
  returning id into gid;
  r := verify_guardian(sid, gid, p_relationship, coalesce(p_pickup, false), coalesce(p_emergency, false));
  if not (r ->> 'allowed')::boolean then return r; end if;
  if coalesce(p_primary, false) then r := set_primary_caregiver(sid, gid); if not (r ->> 'allowed')::boolean then return r; end if; end if;
  return jsonb_build_object('allowed', true, 'guardian', gid);
end $$;

do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('''students''' in d) = 0 then
    d := replace(d, $x$when 'leave_balances' then$x$, $x$when 'students' then
      perform _ok(save_student(_cell(r,'student_id'), _cell(r,'first_name'), _cell(r,'last_name'), _cell(r,'birth_date')::date,
        _cell(r,'grade'), _cell(r,'campus_key'), coalesce(_cell(r,'status'), 'enrolled')));
      return 'Saved student ' || _cell(r,'student_id');
    when 'student_families' then
      perform _ok(save_student_family(_cell(r,'student_id'), _cell(r,'full_name'), _cell(r,'email'), _cell(r,'phone'),
        coalesce(_cell(r,'relationship'), 'parent'), coalesce(_yes(r,'primary_caregiver'), false), coalesce(_yes(r,'pickup'), false),
        coalesce(_yes(r,'emergency_contact'), false)));
      return 'Verified ' || _cell(r,'email') || ' for ' || _cell(r,'student_id');
    when 'leave_balances' then$x$);
    execute d;
  end if;
end $$;

revoke all on function save_student(text, text, text, date, text, text, text),
  save_student_family(text, text, text, text, text, boolean, boolean, boolean) from public, anon;
grant execute on function save_student(text, text, text, date, text, text, text),
  save_student_family(text, text, text, text, text, boolean, boolean, boolean) to authenticated;

-- Generated from scripts/import_spec.py (scripts/build_templates.py)
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('students', 'Students', 'Students from the enrollment system, by campus. Loads again safely: the same student number updates in place.', 'Campus office (verifies families)', '[{"name": "student_id", "required": true, "type": "text", "help": "The district''s student number.", "example": "S-104422"}, {"name": "first_name", "required": true, "type": "text", "help": "", "example": "Mia"}, {"name": "last_name", "required": true, "type": "text", "help": "", "example": "Rivera"}, {"name": "birth_date", "required": true, "type": "date YYYY-MM-DD", "help": "Used for the 18th-birthday rights review (34 CFR 99.3).", "example": "2017-08-14"}, {"name": "grade", "required": false, "type": "text", "help": "", "example": "3"}, {"name": "campus_key", "required": true, "type": "location key", "help": "The campus, as on the Shared records sheet.", "example": "RBE"}, {"name": "status", "required": false, "type": "enrolled | withdrawn | graduated", "help": "", "example": "enrolled"}]'::jsonb, 27),
  ('student_families', 'Parents and guardians', 'Parents and legal guardians the campus has verified. Others (grandparents, sitters) are invited by the primary caregiver in the portal, never loaded here. Court orders are filed one by one for review.', 'Campus office (verifies families)', '[{"name": "student_id", "required": true, "type": "text", "help": "Load students first.", "example": "S-104422"}, {"name": "full_name", "required": true, "type": "text", "help": "", "example": "Maria Rivera"}, {"name": "email", "required": true, "type": "email", "help": "They sign in to the parent portal with it.", "example": "maria.rivera@example.org"}, {"name": "phone", "required": false, "type": "phone", "help": "", "example": "281-555-0101"}, {"name": "relationship", "required": true, "type": "parent | legal_guardian | acting_as_parent", "help": "34 CFR 99.3.", "example": "parent"}, {"name": "primary_caregiver", "required": false, "type": "yes | no", "help": "One per student. Controls family invitations.", "example": "yes"}, {"name": "pickup", "required": false, "type": "yes | no", "help": "Designated by the campus.", "example": "yes"}, {"name": "emergency_contact", "required": false, "type": "yes | no", "help": "From enrollment.", "example": "yes"}]'::jsonb, 28)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
