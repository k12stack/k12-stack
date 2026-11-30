-- Teaching and Learning Stack, phase 4: the curriculum library and HB 1605 (88th Leg., R.S., 2023). docs/design/lms.md.
--
-- Three tiers: Personal (a teacher's own, private unless the teacher shares it), Campus Shared (approved by a campus
-- leader) and District Approved (approved by Curriculum and Instruction). Any visible item can be forked; the fork
-- keeps its lineage. No one approves their own item. Approval seals a hash of the content.
--
-- Law (verified against the enrolled text of HB 1605 and TEA guidance; see docs/design/lms.md):
--   TEC §21.4045 (applies from 2024-25): a district may enter a supplemental agreement with a teacher for initial lesson
--     design or instructional material selection (a); it may not require a foundation curriculum teacher to use planning
--     time (§21.404) to create or select materials to initially cover the TEKS unless the teacher has signed one (b);
--     a teacher may still choose to; extra noninstructional duties must be listed in the agreement (c).
--   TEC §26.006(b), (b-1), (f): parents may review teaching materials in person and, where applicable, through a parent
--     portal, from at least 30 days before the school year to at least 30 days after it; tests not yet given and graded
--     assignments are excluded; the district may set reasonable in-person hours.
--   TEC §26.0061: the board sets a process for a parent to request a §31.0252 review for a subject and grade the student
--     is enrolled in; one parent is enough; the board grants or denies (initially or on appeal); a petition by parents
--     of at least 25 percent of a campus's students requires a review unless it is from parents of less than half and a
--     majority of the board denies it; a review for the same subject, grade and campus isn't required more than once a
--     school year.
--   TEC §31.0252: local review of classroom materials in foundation courses, by TEA standards, done by an education
--     service center or approved provider. This records the request, the board's decision and the outcome.
--   TEC §31.154(c): a teacher can't be required to submit materials the teacher developed to a parent portal. Personal
--     items are never shown to parents unless the teacher chooses to.
--   TEC §31.1011: the district certifies every year to the SBOE and the commissioner that students have materials
--     covering all TEKS (except PE). TEA's process (TAA letters, 2025 and 2026) has the district discuss its responses
--     with the board in an open, public-noticed meeting, recommended by May 1 (TEA guidance, not statute).
-- Retention of library items, reviews and agreements: no series found in the knowledge base.
-- UNVERIFIED — LEGAL REVIEW REQUIRED. Nothing here computes a destruction date.

-- ===========================================================================
-- 1. Who can approve, and district choices
-- ===========================================================================
insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
 ('learning.library.approve', 'learning', 'Curriculum', 'Approve library materials',
  'Approve materials for Campus Shared (at this person''s campuses) or, with Manage courses and standards, District Approved. Never their own.', false, 45)
on conflict (key) do nothing;

create or replace function _learning_setup(p_org uuid) returns void language plpgsql security definer set search_path to 'public' as $$
begin
  perform set_config('k12.org', p_org::text, true);
  insert into role_capabilities (org_id, base, capability)
  select p_org, x.base, x.cap from (values
    ('Teacher', 'learning.class.teach'),
    ('Principal', 'learning.campus.view'), ('Principal', 'learning.schedule.manage'), ('Principal', 'learning.library.approve'),
    ('Assistant Principal', 'learning.campus.view'), ('Assistant Principal', 'learning.schedule.manage'), ('Assistant Principal', 'learning.library.approve'),
    ('Administrative Assistant', 'learning.schedule.manage'), ('Counselor', 'learning.campus.view'),
    ('Director', 'learning.content.manage'), ('Director', 'learning.schedule.manage'), ('Director', 'learning.campus.view'), ('Director', 'learning.library.approve'),
    ('Assistant Director', 'learning.content.manage'), ('Assistant Director', 'learning.library.approve'),
    ('Manager', 'learning.content.manage'), ('Specialist', 'learning.content.manage')) x(base, cap)
  on conflict do nothing;
end $$;
do $$ declare o uuid; begin
  for o in select id from organizations loop perform _learning_setup(o); end loop;
  perform set_config('k12.org', '', true);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value, options)
select o.id, s.k, s.v, s.b, 'Teaching and Learning', s.l, s.d, s.t, 'department:curriculum_instruction', s.mn, s.mx, null::jsonb
  from organizations o, (values
  ('lms_materials_days_before', '30'::jsonb, 'TEC §26.006(b): access begins at least 30 days before the school year. The district may allow longer, never shorter.',
   'Parent access to teaching materials: days before the school year', 'Parents see the materials for their student''s classes from this many days before the first day.', 'number', 30::numeric, 365::numeric),
  ('lms_materials_days_after', '30', 'TEC §26.006(b): access ends at least 30 days after the school year. The district may allow longer, never shorter.',
   'Parent access to teaching materials: days after the school year', 'Parents keep seeing them this many days after the last day.', 'number', 30, 365),
  ('lms_materials_review_hours', '"During regular office hours, by appointment with the campus office"', 'TEC §26.006(b-1): the district may set reasonable hours for in-person review.',
   'Hours for reviewing materials in person', 'Shown to parents next to the materials list.', 'text', null, null)
  ) s(k, v, b, l, d, t, mn, mx)
on conflict do nothing;

-- ===========================================================================
-- 2. The library
-- ===========================================================================
create table curriculum_items (
  id             uuid primary key default gen_random_uuid(),
  title          text not null,
  kind           text not null default 'lesson' check (kind in ('unit', 'lesson', 'activity', 'assessment', 'resource', 'scope_and_sequence')),
  tier           text not null default 'personal' check (tier in ('personal', 'campus', 'district')),
  status         text not null default 'active' check (status in ('active', 'pending', 'returned', 'retired')),
  requested_tier text check (requested_tier in ('campus', 'district')),
  owner          uuid not null references people(id),
  campus         uuid references records(id),          -- the campus for Campus Shared
  course         uuid references courses(id),
  subject        text,
  grade_levels   text[] not null default '{}',
  summary        text,
  body           text,
  links          jsonb not null default '[]',          -- [{label, url}]: files stay where they live (M365, Google, the district's drive)
  standards      uuid[] not null default '{}',
  source         text not null default 'teacher_developed'
                 check (source in ('teacher_developed', 'district_developed', 'adopted', 'open_education_resource', 'state_developed')),
  sboe_approved  boolean not null default false,       -- on the SBOE's IMRA list, as the district records it from TEA's list (TEC §31.022)
  unit_order     int,                                   -- order of use in the course, for families (as §31.154(b) asks of publisher portals)
  parent_visible boolean not null default true,         -- personal items start hidden: §31.154(c)
  forked_from    uuid references curriculum_items(id),
  root           uuid references curriculum_items(id),  -- the original this line descends from
  approved_by    uuid references people(id),
  approved_at    timestamptz,
  approved_sha256 text check (approved_sha256 is null or approved_sha256 ~ '^[0-9a-f]{64}$'),
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);
select _org_table('curriculum_items');
select _legal_hold_guard_on('curriculum_items');
create index curriculum_items_course on curriculum_items (org_id, course);
create index curriculum_items_root on curriculum_items (org_id, root);

-- Every step an item takes, never edited
create table curriculum_reviews (
  id         uuid primary key default gen_random_uuid(),
  item       uuid not null references curriculum_items(id),
  action     text not null check (action in ('created', 'submitted', 'approved', 'returned', 'retired', 'forked', 'edited')),
  from_tier  text,
  to_tier    text,
  note       text,
  content_sha256 text,
  by_person  uuid references people(id),
  at         timestamptz not null default now()
);
select _org_table('curriculum_reviews');
create or replace function _curriculum_reviews_locked() returns trigger language plpgsql as $$
begin raise exception 'The library''s history can''t be changed.' using errcode = 'insufficient_privilege'; end $$;
create trigger curriculum_reviews_locked before update or delete on curriculum_reviews for each row execute function _curriculum_reviews_locked();

alter table assignments add column if not exists source_item uuid references curriculum_items(id);

-- ===========================================================================
-- 3. TEC §21.4045: supplemental agreements and requests to develop materials
-- ===========================================================================
create table supplemental_agreements (
  id           uuid primary key default gen_random_uuid(),
  teacher      uuid not null references people(id),
  scope        text[] not null check (scope <@ array['initial_lesson_design', 'material_selection'] and cardinality(scope) > 0),
  courses      text[] not null default '{}',     -- course numbers it covers; empty: any
  description  text not null,
  extra_duties text,                              -- §21.4045(c): listed when the teacher carries more noninstructional duties
  compensation text,
  starts_on    date not null,
  ends_on      date not null check (ends_on >= starts_on),
  status       text not null default 'offered' check (status in ('offered', 'active', 'declined', 'ended')),
  offered_by   uuid not null references people(id),
  offered_at   timestamptz not null default now(),
  accepted_at  timestamptz,
  accepted_record jsonb,                          -- the teacher's typed name and the terms they saw
  ended_by     uuid references people(id),
  ended_at     timestamptz
);
select _org_table('supplemental_agreements');
select _legal_hold_guard_on('supplemental_agreements');

create table development_requests (
  id           uuid primary key default gen_random_uuid(),
  teacher      uuid not null references people(id),
  course       uuid references courses(id),
  title        text not null,
  note         text,
  due_on       date,
  agreement    uuid references supplemental_agreements(id),
  status       text not null default 'open' check (status in ('open', 'done', 'cancelled')),
  item         uuid references curriculum_items(id),
  requested_by uuid not null references people(id),
  requested_at timestamptz not null default now(),
  done_at      timestamptz
);
select _org_table('development_requests');
select _legal_hold_guard_on('development_requests');

-- ===========================================================================
-- 4. TEC §26.0061 / §31.0252: review requests and their outcomes; §31.1011 certification
-- ===========================================================================
create table material_review_requests (
  id            uuid primary key default gen_random_uuid(),
  request_no    int not null,
  source        text not null check (source in ('parent', 'petition')),
  student       uuid references students(id),
  guardian      uuid references guardians(id),
  campus        uuid not null references records(id),
  subject       text not null,
  grade         text not null,
  school_year   uuid references academic_sessions(id),
  reason        text,
  petition_percent numeric(5,2) check (petition_percent is null or petition_percent between 0 and 100),
  status        text not null default 'received' check (status in ('received', 'granted', 'denied', 'completed')),
  required      boolean not null default false,   -- a petition the board must act on under §26.0061(c)
  board_meeting date,
  decision_note text,
  decided_by    uuid references people(id),       -- the staff member recording the board's action
  decided_at    timestamptz,
  reviewer      text,                              -- the education service center or approved provider (§31.0252(d))
  outcome       text,
  outcome_sha256 text check (outcome_sha256 is null or outcome_sha256 ~ '^[0-9a-f]{64}$'),
  completed_at  timestamptz,
  created_at    timestamptz not null default now()
);
select _org_table('material_review_requests');
select _legal_hold_guard_on('material_review_requests');
create unique index material_review_requests_no on material_review_requests (org_id, request_no);

create table materials_certifications (
  id            uuid primary key default gen_random_uuid(),
  school_year   uuid not null references academic_sessions(id),
  subject       text not null,
  grade_band    text not null,
  covers_all    boolean not null,
  materials     jsonb not null default '[]',      -- the materials and coverage the district certified, as shown at the time
  board_meeting date,
  document_sha256 text check (document_sha256 is null or document_sha256 ~ '^[0-9a-f]{64}$'),
  note          text,
  certified_by  uuid not null references people(id),
  certified_at  timestamptz not null default now()
);
select _org_table('materials_certifications');
select _legal_hold_guard_on('materials_certifications');

-- ===========================================================================
-- 5. Helpers
-- ===========================================================================
create or replace function _item_sha(i curriculum_items) returns text language sql immutable as $$
  select encode(sha256(convert_to(concat_ws(chr(31), i.title, i.kind, i.summary, i.body, i.links::text, i.standards::text, i.source), 'UTF8')), 'hex')
$$;
create or replace function _library_staff() returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and (has_capability(current_person_id(), 'learning.class.teach') or has_capability(current_person_id(), 'learning.content.manage')
      or has_capability(current_person_id(), 'learning.campus.view') or has_capability(current_person_id(), 'learning.library.approve'))
$$;
create or replace function _can_approve(i curriculum_items, p_tier text) returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and i.owner <> current_person_id() and has_capability(current_person_id(), 'learning.library.approve')
     and case p_tier when 'district' then has_capability(current_person_id(), 'learning.content.manage')
                     when 'campus' then i.campus = any (campus_scope(current_person_id())) else false end
$$;
create or replace function _library_sees(i curriculum_items) returns boolean language sql stable security definer set search_path = public as $$
  select i.owner = current_person_id()
      or (i.status = 'active' and i.tier = 'district' and _library_staff())
      or (i.status = 'active' and i.tier = 'campus' and _library_staff()
          and (i.campus = any (campus_scope(current_person_id())) or has_capability(current_person_id(), 'learning.content.manage')))
      or (i.status = 'pending' and _can_approve(i, i.requested_tier))
$$;
create or replace function _item_json(i curriculum_items) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', i.id, 'title', i.title, 'kind', i.kind, 'tier', i.tier, 'status', i.status, 'requested_tier', i.requested_tier,
    'owner', (select full_name from people where id = i.owner), 'mine', i.owner = current_person_id(),
    'campus', (select name from records where id = i.campus), 'course', (select code from courses where id = i.course),
    'course_title', (select title from courses where id = i.course), 'subject', i.subject, 'grades', i.grade_levels,
    'summary', i.summary, 'body', i.body, 'links', i.links, 'source', i.source, 'sboe_approved', i.sboe_approved, 'unit_order', i.unit_order,
    'parent_visible', i.parent_visible, 'teks', (select coalesce(jsonb_agg(s.code order by s.code), '[]') from standards s where s.id = any (i.standards)),
    'forked_from', i.forked_from, 'root', i.root, 'forks', (select count(*) from curriculum_items f where f.forked_from = i.id),
    'approved_by', (select full_name from people where id = i.approved_by), 'approved_at', i.approved_at, 'sealed', i.approved_sha256,
    'updated_at', i.updated_at,
    'can_approve', i.status = 'pending' and _can_approve(i, i.requested_tier))
$$;
create or replace function _library_log(p_item uuid, p_action text, p_from text, p_to text, p_note text, p_sha text default null) returns void
language sql security definer set search_path = public as $$
  insert into curriculum_reviews (item, action, from_tier, to_tier, note, content_sha256, by_person) values (p_item, p_action, p_from, p_to, p_note, p_sha, current_person_id())
$$;
create or replace function _std_ids(p_codes text[]) returns uuid[] language sql stable security definer set search_path = public as $$
  select coalesce(array(select id from standards where active and code = any (coalesce(p_codes, '{}')) order by code), '{}')
$$;
-- A course's standards: those the district loaded for its subject and grades, or for its title
create or replace function _course_standards(p_course uuid) returns setof standards language sql stable security definer set search_path = public as $$
  select s.* from standards s join courses c on c.id = p_course
   where s.active and ((s.subject = c.subject and s.grade = any (c.grade_levels)) or s.course_title = c.title)
$$;
create or replace function _current_school_year() returns academic_sessions language sql stable security definer set search_path = public as $$
  select * from academic_sessions where kind = 'school_year'
   order by (current_date between starts_on and ends_on) desc, abs(current_date - starts_on) limit 1
$$;
create or replace function _next_review_no() returns int language sql set search_path = public as $$
  select coalesce(max(request_no), 0) + 1 from material_review_requests
$$;

-- ===========================================================================
-- 6. Writing, forking, submitting and approving
-- ===========================================================================
create or replace function save_curriculum_item(p_id uuid default null, p_title text default null, p_kind text default 'lesson', p_course_code text default null,
  p_subject text default null, p_grades text[] default null, p_summary text default null, p_body text default null, p_links jsonb default null,
  p_teks text[] default null, p_source text default null, p_sboe_approved boolean default null, p_unit_order int default null, p_parent_visible boolean default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); i curriculum_items; crs courses;
begin
  if not (has_capability(me, 'learning.class.teach') or has_capability(me, 'learning.content.manage')) then
    return refuse('learning.library.save', 'Teachers and Curriculum and Instruction write library materials.', p_title);
  end if;
  if p_course_code is not null then
    select * into crs from courses where code = p_course_code;
    if crs.id is null then return jsonb_build_object('allowed', false, 'reason', 'No course ' || p_course_code || '.'); end if;
  end if;
  if p_links is not null and (jsonb_typeof(p_links) <> 'array' or exists (select 1 from jsonb_array_elements(p_links) l where coalesce(l ->> 'url', '') !~* '^https://')) then
    return jsonb_build_object('allowed', false, 'reason', 'Links must start with https://.');
  end if;
  if p_id is null then
    if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give it a title.'); end if;
    insert into curriculum_items (title, kind, owner, course, subject, grade_levels, summary, body, links, standards, source, sboe_approved, unit_order, parent_visible)
    values (trim(p_title), coalesce(p_kind, 'lesson'), me, crs.id, coalesce(p_subject, crs.subject), coalesce(p_grades, crs.grade_levels, '{}'), p_summary, p_body,
      coalesce(p_links, '[]'), _std_ids(p_teks), coalesce(p_source, case when has_capability(me, 'learning.content.manage') then 'district_developed' else 'teacher_developed' end),
      coalesce(p_sboe_approved, false), p_unit_order, coalesce(p_parent_visible, false))
    returning * into i;
    update curriculum_items set root = id where id = i.id;
    perform _library_log(i.id, 'created', null, 'personal', null);
  else
    select * into i from curriculum_items where id = p_id;
    if i.id is null or i.owner <> me then return refuse('learning.library.save', 'Only the author edits their own materials. Fork it to make your own copy.', p_id::text); end if;
    if i.tier <> 'personal' or i.status = 'pending' then
      return jsonb_build_object('allowed', false, 'reason', 'Shared and pending materials are sealed. Fork it to change it.');
    end if;
    update curriculum_items set title = coalesce(nullif(trim(p_title), ''), title), kind = coalesce(p_kind, kind), course = coalesce(crs.id, course),
      subject = coalesce(p_subject, subject), grade_levels = coalesce(p_grades, grade_levels), summary = coalesce(p_summary, summary), body = coalesce(p_body, body),
      links = coalesce(p_links, links), standards = case when p_teks is null then standards else _std_ids(p_teks) end, source = coalesce(p_source, source),
      sboe_approved = coalesce(p_sboe_approved, sboe_approved), unit_order = coalesce(p_unit_order, unit_order),
      parent_visible = coalesce(p_parent_visible, parent_visible), status = case when status = 'returned' then 'active' else status end, updated_at = now()
     where id = p_id returning * into i;
    perform _library_log(i.id, 'edited', 'personal', 'personal', null);
  end if;
  perform write_audit('learning.library.save', 'Allowed', i.id::text);
  return jsonb_build_object('allowed', true, 'id', i.id);
end $$;

create or replace function fork_curriculum_item(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); i curriculum_items; nid uuid;
begin
  select * into i from curriculum_items where id = p_id;
  if i.id is null or not _library_sees(i) or not (has_capability(me, 'learning.class.teach') or has_capability(me, 'learning.content.manage')) then
    return refuse('learning.library.fork', 'You can fork materials you can see in the library.', p_id::text);
  end if;
  insert into curriculum_items (title, kind, owner, course, subject, grade_levels, summary, body, links, standards, source, sboe_approved, unit_order,
    parent_visible, forked_from, root)
  values (i.title, i.kind, me, i.course, i.subject, i.grade_levels, i.summary, i.body, i.links, i.standards,
    i.source, i.sboe_approved, i.unit_order, false, i.id, coalesce(i.root, i.id))
  returning id into nid;
  perform _library_log(nid, 'forked', i.tier, 'personal', 'Forked from ' || i.title);
  perform write_audit('learning.library.fork', 'Allowed', p_id::text || ' -> ' || nid::text);
  return jsonb_build_object('allowed', true, 'id', nid);
end $$;

create or replace function submit_curriculum_item(p_id uuid, p_tier text, p_campus_key text default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); i curriculum_items; camp uuid;
begin
  select * into i from curriculum_items where id = p_id;
  if i.id is null or i.owner <> me then return refuse('learning.library.submit', 'Only the author submits their materials.', p_id::text); end if;
  if p_tier not in ('campus', 'district') then return jsonb_build_object('allowed', false, 'reason', 'Submit to campus or district.'); end if;
  if i.status = 'pending' then return jsonb_build_object('allowed', false, 'reason', 'It is already waiting for approval.'); end if;
  if i.tier = 'district' or (i.tier = 'campus' and p_tier = 'campus') then
    return jsonb_build_object('allowed', false, 'reason', 'It is already shared there.');
  end if;
  if p_tier = 'campus' then
    camp := coalesce((select id from records where kind = 'location' and key = p_campus_key and id = any (campus_scope(me))), (campus_scope(me))[1]);
    if camp is null then return jsonb_build_object('allowed', false, 'reason', 'Campus Shared needs a campus you work at.'); end if;
  else camp := i.campus; end if;
  update curriculum_items set status = 'pending', requested_tier = p_tier, campus = coalesce(camp, campus), updated_at = now() where id = p_id returning * into i;
  perform _library_log(p_id, 'submitted', i.tier, p_tier, p_note, _item_sha(i));
  perform _publish('learning.material.submitted', jsonb_build_object('item', p_id, 'tier', p_tier), null);
  perform write_audit('learning.library.submit', 'Allowed', p_id::text || ' ' || p_tier);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function decide_curriculum_item(p_id uuid, p_decision text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); i curriculum_items; was text; h text;
begin
  select * into i from curriculum_items where id = p_id;
  if i.id is null or i.status <> 'pending' then return jsonb_build_object('allowed', false, 'reason', 'Nothing is waiting for approval here.'); end if;
  if i.owner = me then return refuse('learning.library.decide', 'No one approves their own work.', p_id::text); end if;
  if not _can_approve(i, i.requested_tier) then
    return refuse('learning.library.decide', case i.requested_tier when 'district' then 'Curriculum and Instruction approves District Approved materials.'
      else 'A campus leader at this campus approves Campus Shared materials.' end, p_id::text);
  end if;
  if p_decision not in ('approve', 'return') then return jsonb_build_object('allowed', false, 'reason', 'Approve or return it.'); end if;
  if p_decision = 'return' and coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Tell the author what to change.'); end if;
  was := i.tier; h := _item_sha(i);
  if p_decision = 'approve' then
    update curriculum_items set tier = requested_tier, status = 'active', requested_tier = null, approved_by = me, approved_at = now(), approved_sha256 = h,
      parent_visible = true, updated_at = now() where id = p_id returning * into i;
    perform _library_log(p_id, 'approved', was, i.tier, p_note, h);
    perform _publish('learning.material.approved', jsonb_build_object('item', p_id, 'tier', i.tier, 'sha256', h), null);
  else
    update curriculum_items set status = case when tier = 'personal' then 'returned' else 'active' end, requested_tier = null, updated_at = now()
     where id = p_id returning * into i;
    perform _library_log(p_id, 'returned', was, was, p_note, h);
    perform _publish('learning.material.returned', jsonb_build_object('item', p_id), null);
  end if;
  perform write_audit('learning.library.decide', 'Allowed', p_id::text || ' ' || p_decision);
  return jsonb_build_object('allowed', true, 'tier', i.tier, 'sealed', case when p_decision = 'approve' then h end);
end $$;

create or replace function retire_curriculum_item(p_id uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); i curriculum_items;
begin
  select * into i from curriculum_items where id = p_id;
  if i.id is null or not ((i.tier = 'personal' and i.owner = me) or (i.tier <> 'personal' and i.owner <> me and _can_approve(i, i.tier))
                          or (i.tier <> 'personal' and i.owner = me and has_capability(me, 'learning.content.manage'))) then
    return refuse('learning.library.retire', 'The author retires personal materials; the approver''s office retires shared ones.', p_id::text);
  end if;
  update curriculum_items set status = 'retired', updated_at = now() where id = p_id;
  perform _library_log(p_id, 'retired', i.tier, i.tier, p_note);
  perform write_audit('learning.library.retire', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true);
end $$;

-- Use a library item in a class: a draft assignment the teacher finishes, linked back to its source
create or replace function use_curriculum_item(p_item uuid, p_class uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare i curriculum_items; aid uuid;
begin
  select * into i from curriculum_items where id = p_item;
  if i.id is null or not _library_sees(i) or i.status = 'retired' then return refuse('learning.library.use', 'That material isn''t in your library.', p_item::text); end if;
  if not _teaches(p_class) then return refuse('learning.library.use', 'Only the class''s teachers post its assignments.', p_class::text); end if;
  insert into assignments (class, title, instructions, standards, status, created_by, source_item)
  values (p_class, i.title, concat_ws(E'\n\n', i.summary, i.body), i.standards, 'draft', current_person_id(), i.id) returning id into aid;
  perform write_audit('learning.library.use', 'Allowed', p_item::text || ' -> ' || aid::text);
  return jsonb_build_object('allowed', true, 'assignment', aid);
end $$;

-- ===========================================================================
-- 7. TEC §21.4045
-- ===========================================================================
create or replace function offer_supplemental_agreement(p_teacher_email text, p_scope text[], p_description text, p_starts date, p_ends date,
  p_courses text[] default '{}', p_extra_duties text default null, p_compensation text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t people; aid uuid;
begin
  if not (has_capability(me, 'learning.content.manage') or has_capability(me, 'learning.library.approve')) then
    return refuse('learning.agreement.offer', 'Curriculum and Instruction or a campus leader offers supplemental agreements.', p_teacher_email);
  end if;
  select * into t from people where lower(email) = lower(trim(p_teacher_email)) and active;
  if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'No staff member with that email.'); end if;
  if t.id = me then return refuse('learning.agreement.offer', 'No one offers an agreement to themselves.', p_teacher_email); end if;
  if coalesce(trim(p_description), '') = '' or p_starts is null or p_ends is null or p_ends < p_starts then
    return jsonb_build_object('allowed', false, 'reason', 'An agreement needs the work, a start and an end.');
  end if;
  if p_scope is null or not (p_scope <@ array['initial_lesson_design', 'material_selection']) or cardinality(p_scope) = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'Choose initial lesson design, material selection or both (TEC §21.4045(a)).');
  end if;
  insert into supplemental_agreements (teacher, scope, courses, description, extra_duties, compensation, starts_on, ends_on, offered_by)
  values (t.id, p_scope, coalesce(p_courses, '{}'), trim(p_description), nullif(trim(p_extra_duties), ''), p_compensation, p_starts, p_ends, me) returning id into aid;
  perform _publish('learning.agreement.offered', jsonb_build_object('agreement', aid, 'teacher', t.id), null);
  perform write_audit('learning.agreement.offer', 'Allowed', aid::text);
  return jsonb_build_object('allowed', true, 'id', aid);
end $$;

create or replace function respond_supplemental_agreement(p_id uuid, p_accept boolean, p_typed_name text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a supplemental_agreements;
begin
  select * into a from supplemental_agreements where id = p_id;
  if a.id is null or a.teacher <> current_person_id() then return refuse('learning.agreement.respond', 'Only the teacher signs their own agreement.', p_id::text); end if;
  if a.status <> 'offered' then return jsonb_build_object('allowed', false, 'reason', 'This agreement isn''t waiting for you.'); end if;
  if p_accept and coalesce(trim(p_typed_name), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Type your name to sign.'); end if;
  update supplemental_agreements set status = case when p_accept then 'active' else 'declined' end, accepted_at = case when p_accept then now() end,
    accepted_record = case when p_accept then jsonb_build_object('typed_name', trim(p_typed_name), 'at', now(), 'scope', scope, 'description', description,
      'extra_duties', extra_duties, 'compensation', compensation, 'starts_on', starts_on, 'ends_on', ends_on) end
   where id = p_id;
  perform _publish('learning.agreement.' || case when p_accept then 'accepted' else 'declined' end, jsonb_build_object('agreement', p_id), null);
  perform write_audit('learning.agreement.respond', 'Allowed', p_id::text || case when p_accept then ' accepted' else ' declined' end);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function end_supplemental_agreement(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a supplemental_agreements; me uuid := current_person_id();
begin
  select * into a from supplemental_agreements where id = p_id;
  if a.id is null or not (a.teacher = me or a.offered_by = me or has_capability(me, 'learning.content.manage')) then
    return refuse('learning.agreement.end', 'The teacher or the office that offered it ends an agreement.', p_id::text);
  end if;
  update supplemental_agreements set status = 'ended', ended_by = me, ended_at = now() where id = p_id and status in ('offered', 'active');
  perform write_audit('learning.agreement.end', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true);
end $$;

-- Asking a teacher to create or select materials. For a foundation course this needs the teacher's signed agreement.
create or replace function request_material_development(p_teacher_email text, p_title text, p_course_code text default null, p_due date default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t people; crs courses; agr uuid; rid uuid;
begin
  if not (has_capability(me, 'learning.content.manage') or has_capability(me, 'learning.library.approve')) then
    return refuse('learning.development.request', 'Curriculum and Instruction or a campus leader asks for materials.', p_teacher_email);
  end if;
  select * into t from people where lower(email) = lower(trim(p_teacher_email)) and active;
  if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'No staff member with that email.'); end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say what is needed.'); end if;
  if p_course_code is not null then select * into crs from courses where code = p_course_code; end if;
  if crs.foundation then
    select id into agr from supplemental_agreements
     where teacher = t.id and status = 'active' and current_date between starts_on and ends_on
       and (cardinality(courses) = 0 or crs.code = any (courses)) order by ends_on desc limit 1;
    if agr is null then
      return refuse('learning.development.request',
        format('%s teaches a foundation course. TEC §21.4045(b): a teacher can''t be required to use planning time to create or select materials that initially cover the TEKS without a signed supplemental agreement. Offer one first, or use District Approved materials. Teachers may still choose to share their own work.', t.full_name),
        p_teacher_email);
    end if;
  end if;
  insert into development_requests (teacher, course, title, note, due_on, agreement, requested_by)
  values (t.id, crs.id, trim(p_title), p_note, p_due, agr, me) returning id into rid;
  perform _publish('learning.development.requested', jsonb_build_object('request', rid, 'teacher', t.id, 'agreement', agr), null);
  perform write_audit('learning.development.request', 'Allowed', rid::text);
  return jsonb_build_object('allowed', true, 'id', rid, 'agreement', agr);
end $$;

create or replace function finish_development_request(p_id uuid, p_item uuid default null, p_cancel boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r development_requests; me uuid := current_person_id();
begin
  select * into r from development_requests where id = p_id;
  if r.id is null or not ((r.teacher = me and not p_cancel) or (r.requested_by = me and p_cancel)) then
    return refuse('learning.development.finish', 'The teacher completes the request; whoever asked can cancel it.', p_id::text);
  end if;
  if p_item is not null and not exists (select 1 from curriculum_items where id = p_item and owner = me) then
    return jsonb_build_object('allowed', false, 'reason', 'Attach one of your own library items.');
  end if;
  update development_requests set status = case when p_cancel then 'cancelled' else 'done' end, item = p_item, done_at = now() where id = p_id and status = 'open';
  perform write_audit('learning.development.finish', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 8. TEC §26.0061 / §31.0252: review requests
-- ===========================================================================
create or replace function request_material_review(p_student uuid, p_subject text, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_guardian_id(); st students; yr academic_sessions; rid int; prior int;
begin
  if me is null or not exists (select 1 from student_guardians where student = p_student and guardian = me and active and identity_verified) then
    return jsonb_build_object('allowed', false, 'reason', 'A verified parent of the student can request a review (TEC §26.0061(a)).');
  end if;
  select * into st from students where id = p_student;
  if not exists (select 1 from class_enrollments e join classes c on c.id = e.class join courses co on co.id = c.course
                  where e.student = p_student and c.status = 'active' and (e.ends_on is null or e.ends_on >= current_date) and co.subject = p_subject) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose a subject your student is taking (TEC §26.0061(a)).');
  end if;
  yr := _current_school_year();
  rid := _next_review_no();
  insert into material_review_requests (request_no, source, student, guardian, campus, subject, grade, school_year, reason)
  values (rid, 'parent', p_student, me, st.campus, p_subject, coalesce(st.grade, ''), yr.id, nullif(trim(p_reason), ''));
  select count(*) into prior from material_review_requests where campus = st.campus and subject = p_subject and grade = coalesce(st.grade, '')
     and school_year is not distinct from yr.id and status in ('granted', 'completed');
  perform _publish('learning.material.review_requested', jsonb_build_object('request_no', rid, 'subject', p_subject, 'grade', st.grade), null);
  perform write_audit('learning.material.review_request', 'Allowed', rid::text);
  return jsonb_build_object('allowed', true, 'request_no', rid, 'reviewed_this_year', prior > 0);
end $$;

-- A petition (§26.0061(c)): at least 25 percent of a campus's parents requires a review, unless the petition is from
-- less than half and a majority of the board denies it.
create or replace function record_review_petition(p_campus_key text, p_subject text, p_grade text, p_percent numeric, p_board_denied boolean default false,
  p_board_meeting date default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); camp uuid; req boolean; rid int; st text;
begin
  if not has_capability(me, 'learning.content.manage') then return refuse('learning.material.petition', 'Curriculum and Instruction records petitions and board actions.', p_campus_key); end if;
  select id into camp from records where kind = 'location' and key = p_campus_key;
  if camp is null then return jsonb_build_object('allowed', false, 'reason', 'No campus ' || p_campus_key || '.'); end if;
  if p_percent is null or p_percent < 0 or p_percent > 100 then return jsonb_build_object('allowed', false, 'reason', 'Give the share of the campus''s students, 0 to 100.'); end if;
  if p_board_denied and p_percent >= 50 then
    return jsonb_build_object('allowed', false, 'reason', 'A petition from parents of at least half the campus''s students can''t be denied (TEC §26.0061(c)).');
  end if;
  if p_board_denied and p_board_meeting is null then return jsonb_build_object('allowed', false, 'reason', 'Give the date of the board''s vote.'); end if;
  req := p_percent >= 25;
  st := case when p_board_denied then 'denied' when req then 'granted' else 'received' end;
  rid := _next_review_no();
  insert into material_review_requests (request_no, source, campus, subject, grade, school_year, petition_percent, required, status, board_meeting, decision_note,
    decided_by, decided_at, reason)
  values (rid, 'petition', camp, p_subject, p_grade, (_current_school_year()).id, p_percent, req and not p_board_denied, st, p_board_meeting,
    case when st = 'granted' then 'Required by TEC §26.0061(c): petition from parents of at least 25 percent of the campus''s students.'
         when st = 'denied' then 'Denied by a majority of the board (TEC §26.0061(c)).' end || coalesce(' ' || p_note, ''),
    case when st <> 'received' then me end, case when st <> 'received' then now() end, p_note);
  perform _publish('learning.material.review_requested', jsonb_build_object('request_no', rid, 'petition', true, 'required', req and not p_board_denied), null);
  perform write_audit('learning.material.petition', 'Allowed', rid::text);
  return jsonb_build_object('allowed', true, 'request_no', rid, 'status', st, 'required', req and not p_board_denied);
end $$;

create or replace function decide_material_review(p_id uuid, p_status text, p_board_meeting date default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r material_review_requests; prior int;
begin
  if not has_capability(me, 'learning.content.manage') then return refuse('learning.material.review_decide', 'Curriculum and Instruction records the board''s decision.', p_id::text); end if;
  select * into r from material_review_requests where id = p_id;
  if r.id is null or r.status <> 'received' then return jsonb_build_object('allowed', false, 'reason', 'This request isn''t waiting for a decision.'); end if;
  if p_status not in ('granted', 'denied') then return jsonb_build_object('allowed', false, 'reason', 'Granted or denied.'); end if;
  if p_status = 'denied' and r.required then return jsonb_build_object('allowed', false, 'reason', 'This petition requires a review (TEC §26.0061(c)).'); end if;
  if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Record the board''s reason.'); end if;
  select count(*) into prior from material_review_requests where id <> p_id and campus = r.campus and subject = r.subject and grade = r.grade
     and school_year is not distinct from r.school_year and status in ('granted', 'completed');
  update material_review_requests set status = p_status, board_meeting = p_board_meeting, decision_note = trim(p_note), decided_by = me, decided_at = now() where id = p_id;
  perform _publish('learning.material.review_decided', jsonb_build_object('request_no', r.request_no, 'status', p_status), null);
  perform write_audit('learning.material.review_decide', 'Allowed', p_id::text || ' ' || p_status);
  return jsonb_build_object('allowed', true, 'reviewed_this_year', prior > 0);
end $$;

create or replace function complete_material_review(p_id uuid, p_reviewer text, p_outcome text, p_document_sha256 text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r material_review_requests;
begin
  if not has_capability(me, 'learning.content.manage') then return refuse('learning.material.review_complete', 'Curriculum and Instruction records review results.', p_id::text); end if;
  select * into r from material_review_requests where id = p_id;
  if r.id is null or r.status <> 'granted' then return jsonb_build_object('allowed', false, 'reason', 'Only a granted review can be completed.'); end if;
  if coalesce(trim(p_reviewer), '') = '' or coalesce(trim(p_outcome), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Name the reviewer (an education service center or approved provider, TEC §31.0252(d)) and the result.');
  end if;
  update material_review_requests set status = 'completed', reviewer = trim(p_reviewer), outcome = trim(p_outcome), outcome_sha256 = p_document_sha256, completed_at = now() where id = p_id;
  perform _publish('learning.material.review_completed', jsonb_build_object('request_no', r.request_no), null);
  perform write_audit('learning.material.review_complete', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 9. TEC §31.1011: TEKS coverage and the annual certification
-- ===========================================================================
create or replace function materials_coverage() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); yr academic_sessions := _current_school_year();
begin
  if not (has_capability(me, 'learning.content.manage') or has_capability(me, 'learning.library.approve')) then
    return jsonb_build_object('allowed', false, 'reason', 'Curriculum and Instruction and campus leaders see TEKS coverage.');
  end if;
  return jsonb_build_object('allowed', true, 'school_year', yr.name,
    'basis', 'TEC §31.1011: each year the district certifies to the SBOE and the commissioner that students have materials covering all TEKS (except physical education). Coverage here counts District Approved materials tagged to each standard.',
    'courses', coalesce((select jsonb_agg(x order by x ->> 'subject', x ->> 'course') from (
      select jsonb_build_object('course', c.code, 'title', c.title, 'subject', c.subject, 'grades', c.grade_levels, 'foundation', c.foundation,
        'standards', (select count(*) from _course_standards(c.id)),
        'covered', (select count(*) from _course_standards(c.id) s where exists (select 1 from curriculum_items i where i.tier = 'district' and i.status = 'active' and s.id = any (i.standards))),
        'missing', (select coalesce(jsonb_agg(jsonb_build_object('code', s.code, 'statement', s.statement) order by s.code), '[]') from _course_standards(c.id) s
                     where not exists (select 1 from curriculum_items i where i.tier = 'district' and i.status = 'active' and s.id = any (i.standards))),
        'materials', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'title', i.title, 'source', i.source, 'sboe_approved', i.sboe_approved) order by i.unit_order nulls last, i.title), '[]')
                       from curriculum_items i where i.course = c.id and i.tier = 'district' and i.status = 'active')) x
        from courses c where exists (select 1 from _course_standards(c.id))) z), '[]'),
    'certifications', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'year', s.name, 'subject', m.subject, 'grade_band', m.grade_band, 'covers_all', m.covers_all,
        'board_meeting', m.board_meeting, 'by', p.full_name, 'at', m.certified_at, 'sealed', m.document_sha256) order by m.certified_at desc)
       from materials_certifications m join academic_sessions s on s.id = m.school_year join people p on p.id = m.certified_by), '[]'));
end $$;

create or replace function record_materials_certification(p_subject text, p_grade_band text, p_covers_all boolean, p_board_meeting date default null,
  p_document_sha256 text default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); yr academic_sessions := _current_school_year(); cid uuid; snap jsonb;
begin
  if not has_capability(me, 'learning.content.manage') then return refuse('learning.materials.certify', 'Curriculum and Instruction records the certification.', p_subject); end if;
  if yr.id is null then return jsonb_build_object('allowed', false, 'reason', 'Set up the school year first.'); end if;
  if coalesce(trim(p_subject), '') = '' or coalesce(trim(p_grade_band), '') = '' or p_covers_all is null then
    return jsonb_build_object('allowed', false, 'reason', 'Give the subject, the grade band and whether every TEKS is covered.');
  end if;
  snap := (select coalesce(jsonb_agg(x), '[]') from jsonb_array_elements(materials_coverage() -> 'courses') x where x ->> 'subject' = p_subject);
  insert into materials_certifications (school_year, subject, grade_band, covers_all, materials, board_meeting, document_sha256, note, certified_by)
  values (yr.id, trim(p_subject), trim(p_grade_band), p_covers_all, snap, p_board_meeting, p_document_sha256, p_note, me) returning id into cid;
  perform _publish('learning.materials.certified', jsonb_build_object('certification', cid, 'subject', p_subject, 'covers_all', p_covers_all), null);
  perform write_audit('learning.materials.certify', 'Allowed', cid::text);
  return jsonb_build_object('allowed', true, 'id', cid);
end $$;

-- ===========================================================================
-- 10. Reading: the staff library, one item, reviews, and the family view
-- ===========================================================================
create or replace function curriculum_library(p_q text default null, p_tier text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); q text := nullif(trim(lower(p_q)), '');
begin
  if not _library_staff() then return jsonb_build_object('allowed', false, 'reason', 'The library is for teachers and campus and curriculum staff.'); end if;
  return jsonb_build_object('allowed', true,
    'can_write', has_capability(me, 'learning.class.teach') or has_capability(me, 'learning.content.manage'),
    'can_manage', has_capability(me, 'learning.content.manage'),
    'can_approve', has_capability(me, 'learning.library.approve'),
    'items', coalesce((select jsonb_agg(_item_json(i) order by case i.tier when 'district' then 0 when 'campus' then 1 else 2 end, c.code nulls last, i.unit_order nulls last, i.title)
       from curriculum_items i left join courses c on c.id = i.course
      where _library_sees(i) and i.status <> 'retired' and i.status <> 'pending'
        and (p_tier is null or i.tier = p_tier)
        and (q is null or lower(concat_ws(' ', i.title, i.summary, i.body, i.subject, c.code, c.title)) like '%' || q || '%'
             or exists (select 1 from standards s where s.id = any (i.standards) and lower(s.code) like '%' || q || '%'))), '[]'),
    'mine_pending', coalesce((select jsonb_agg(_item_json(i) order by i.updated_at desc) from curriculum_items i where i.owner = me and i.status in ('pending', 'returned')), '[]'),
    'to_approve', coalesce((select jsonb_agg(_item_json(i) order by i.updated_at) from curriculum_items i where i.status = 'pending' and _can_approve(i, i.requested_tier)), '[]'),
    'my_classes', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.period nulls last) from classes c where c.status = 'active' and _teaches(c.id)), '[]'),
    'requests', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'title', r.title, 'course', (select code from courses where id = r.course), 'due_on', r.due_on, 'note', r.note,
         'status', r.status, 'teacher', (select full_name from people where id = r.teacher), 'mine', r.teacher = me,
         'by', (select full_name from people where id = r.requested_by), 'under_agreement', r.agreement is not null) order by r.requested_at desc)
       from development_requests r where (r.teacher = me or r.requested_by = me) and r.requested_at > now() - interval '365 days'), '[]'),
    'agreements', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'teacher', (select full_name from people where id = a.teacher), 'mine', a.teacher = me,
         'scope', a.scope, 'courses', a.courses, 'description', a.description, 'extra_duties', a.extra_duties, 'compensation', a.compensation,
         'starts_on', a.starts_on, 'ends_on', a.ends_on, 'status', a.status, 'offered_by', (select full_name from people where id = a.offered_by)) order by a.offered_at desc)
       from supplemental_agreements a where (a.teacher = me or a.offered_by = me or has_capability(me, 'learning.content.manage')) and a.ends_on > current_date - 365), '[]'));
end $$;

create or replace function curriculum_item(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare i curriculum_items;
begin
  select * into i from curriculum_items where id = p_id;
  if i.id is null or not _library_sees(i) then return jsonb_build_object('allowed', false, 'reason', 'That material isn''t in your library.'); end if;
  return jsonb_build_object('allowed', true, 'item', _item_json(i),
    'lineage', (with recursive up as (select x.id, x.forked_from, x.title, x.tier, x.owner, 0 as depth from curriculum_items x where x.id = i.forked_from
                 union all select x.id, x.forked_from, x.title, x.tier, x.owner, up.depth + 1 from curriculum_items x join up on x.id = up.forked_from where up.depth < 20)
                select coalesce(jsonb_agg(jsonb_build_object('id', up.id, 'title', up.title, 'tier', up.tier, 'owner', (select full_name from people where id = up.owner)) order by up.depth), '[]') from up),
    'forks', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'title', f.title, 'tier', f.tier, 'owner', (select full_name from people where id = f.owner))), '[]')
                from curriculum_items f where f.forked_from = i.id and _library_sees(f)),
    'forks_total', (select count(*) from curriculum_items f where f.forked_from = i.id),
    'history', (select coalesce(jsonb_agg(jsonb_build_object('action', h.action, 'from', h.from_tier, 'to', h.to_tier, 'note', h.note, 'sha256', h.content_sha256,
                  'by', (select full_name from people where id = h.by_person), 'at', h.at) order by h.at), '[]') from curriculum_reviews h where h.item = i.id),
    'sealed_matches', case when i.approved_sha256 is null then null else i.approved_sha256 = _item_sha(i) end);
end $$;

create or replace function material_reviews() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not (has_capability(me, 'learning.content.manage') or has_capability(me, 'learning.library.approve')) then
    return jsonb_build_object('allowed', false, 'reason', 'Curriculum and Instruction and campus leaders see review requests.');
  end if;
  return jsonb_build_object('allowed', true, 'can_decide', has_capability(me, 'learning.content.manage'),
    'basis', 'TEC §26.0061: one parent may ask; the board grants or denies. A petition from parents of at least 25 percent of a campus''s students requires a review unless it is from fewer than half and a majority of the board denies it. A review of the same subject, grade and campus isn''t required more than once a school year. Reviews follow TEC §31.0252.',
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', name) order by name), '[]') from records where kind = 'location'
                  and id in (select campus from classes) and (has_capability(me, 'learning.content.manage') or id = any (campus_scope(me)))),
    'requests', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'no', r.request_no, 'source', r.source, 'campus', (select name from records where id = r.campus),
         'subject', r.subject, 'grade', r.grade, 'year', (select name from academic_sessions where id = r.school_year), 'reason', r.reason,
         'parent', (select full_name from guardians where id = r.guardian), 'percent', r.petition_percent, 'required', r.required, 'status', r.status,
         'board_meeting', r.board_meeting, 'decision', r.decision_note, 'decided_by', (select full_name from people where id = r.decided_by),
         'reviewer', r.reviewer, 'outcome', r.outcome, 'created_at', r.created_at,
         'reviewed_this_year', exists (select 1 from material_review_requests p where p.id <> r.id and p.campus = r.campus and p.subject = r.subject and p.grade = r.grade
                                        and p.school_year is not distinct from r.school_year and p.status in ('granted', 'completed'))) order by r.created_at desc)
       from material_review_requests r where has_capability(me, 'learning.content.manage') or r.campus = any (campus_scope(me))), '[]'));
end $$;

-- TEC §26.006: what a parent may review for their student's classes. Never tests or graded work; a teacher's own
-- materials only when the teacher shared them (§31.154(c)).
create or replace function family_materials(p_student uuid, p_q text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_guardian_id(); st students; yr academic_sessions; opens date; closes date; q text := nullif(trim(lower(p_q)), '');
begin
  if me is null or not exists (select 1 from _notice_parents(p_student) p where p.guardian = me) then
    return jsonb_build_object('allowed', false, 'reason', 'Parents and guardians of the student can review teaching materials (TEC §26.006).');
  end if;
  select * into st from students where id = p_student;
  yr := _current_school_year();
  opens := yr.starts_on - coalesce((select (value #>> '{}')::int from settings where key = 'lms_materials_days_before'), 30);
  closes := yr.ends_on + coalesce((select (value #>> '{}')::int from settings where key = 'lms_materials_days_after'), 30);
  insert into disclosure_log (student, guardian, area, basis) values (p_student, me, 'materials', 'TEC §26.006');
  return jsonb_build_object('allowed', true, 'open', yr.id is not null and current_date between opens and closes, 'opens', opens, 'closes', closes,
    'hours', (select value #>> '{}' from settings where key = 'lms_materials_review_hours'),
    'basis', 'TEC §26.006: you may review your student''s teaching materials, in person and here. Tests not yet given and graded work aren''t included.',
    'subjects', (select coalesce(jsonb_agg(distinct co.subject), '[]') from class_enrollments e join classes c on c.id = e.class join courses co on co.id = c.course
                  where e.student = p_student and c.status = 'active' and (e.ends_on is null or e.ends_on >= current_date) and co.subject is not null),
    'classes', case when yr.id is null or current_date not between opens and closes then '[]'::jsonb else coalesce((select jsonb_agg(jsonb_build_object('class', c.name, 'course', co.title,
         'materials', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'title', i.title, 'kind', i.kind, 'summary', i.summary, 'body', i.body, 'links', i.links,
              'source', i.source, 'sboe_approved', i.sboe_approved, 'unit_order', i.unit_order,
              'teks', (select coalesce(jsonb_agg(s.code order by s.code), '[]') from standards s where s.id = any (i.standards)))
              order by i.unit_order nulls last, i.title), '[]')
            from curriculum_items i
           where i.course = c.course and i.status = 'active' and i.kind <> 'assessment' and i.parent_visible
             and (i.tier = 'district' or (i.tier = 'campus' and i.campus = c.campus)
                  or (i.tier = 'personal' and exists (select 1 from class_staff cs where cs.class = c.id and cs.person = i.owner and cs.role = 'teacher')))
             and (q is null or lower(concat_ws(' ', i.title, i.summary, i.body)) like '%' || q || '%')))
         order by c.period nulls last)
       from class_enrollments e join classes c on c.id = e.class join courses co on co.id = c.course
      where e.student = p_student and c.status = 'active' and (e.ends_on is null or e.ends_on >= current_date)), '[]') end,
    'my_requests', coalesce((select jsonb_agg(jsonb_build_object('no', r.request_no, 'subject', r.subject, 'status', r.status, 'decision', r.decision_note,
         'outcome', r.outcome, 'created_at', r.created_at) order by r.created_at desc) from material_review_requests r where r.guardian = me and r.student = p_student), '[]'));
end $$;

-- ===========================================================================
-- 11. Reading the tables directly, bulk loading, grants
-- ===========================================================================
-- Read policies run as the signed-in user, who can't call has_capability directly; this is the policy-safe check.
create or replace function _i_can(p_cap text) returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and has_capability(current_person_id(), p_cap)
$$;
create or replace function _i_serve(p_campus uuid) returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and p_campus = any (campus_scope(current_person_id()))
$$;
-- Fixes 0078: the eligibility policy called has_capability directly
drop policy if exists eligibility_read on eligibility_reviews;
create policy eligibility_read on eligibility_reviews for select to authenticated using (
  _i_can('learning.campus.view') and _i_serve((select campus from students where id = student)));

create policy curriculum_items_read on curriculum_items for select to authenticated using (_library_sees(curriculum_items));
create policy curriculum_reviews_read on curriculum_reviews for select to authenticated using (
  exists (select 1 from curriculum_items i where i.id = item and _library_sees(i)));
create policy agreements_read on supplemental_agreements for select to authenticated using (
  teacher = current_person_id() or offered_by = current_person_id() or _i_can('learning.content.manage'));
create policy development_read on development_requests for select to authenticated using (
  teacher = current_person_id() or requested_by = current_person_id() or _i_can('learning.content.manage'));
create policy review_requests_read on material_review_requests for select to authenticated using (
  _i_can('learning.content.manage') or (_i_can('learning.library.approve') and _i_serve(campus)));
create policy certifications_read on materials_certifications for select to authenticated using (
  _i_can('learning.content.manage') or _i_can('learning.library.approve'));
revoke insert, update, delete, truncate on curriculum_items, curriculum_reviews, supplemental_agreements, development_requests, material_review_requests,
  materials_certifications from authenticated, anon;
grant select on curriculum_items, curriculum_reviews, supplemental_agreements, development_requests, material_review_requests, materials_certifications to authenticated;

-- Bulk loading District Approved materials: a district's adopted and SBOE-approved materials arrive in bulk, approved by
-- the person running the import's office afterward like any other submission.
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''library_items''' in d) = 0 then
    d := replace(d, $x$when 'courses' then$x$, $x$when 'library_items' then
      perform _ok(save_curriculum_item(null, _cell(r,'title'), coalesce(_cell(r,'kind'), 'unit'), _cell(r,'course_code'), null, null, _cell(r,'summary'), null,
        case when _cell(r,'link') is null then null else jsonb_build_array(jsonb_build_object('label', coalesce(_cell(r,'link_label'), 'Open'), 'url', _cell(r,'link'))) end,
        string_to_array(replace(coalesce(_cell(r,'teks'), ''), ' ', ''), ','), coalesce(_cell(r,'source'), 'adopted'),
        case when nullif(trim(r ->> 'sboe_approved'), '') is null then null else _yes(r,'sboe_approved') end, _cell(r,'unit_order')::int, true));
    when 'courses' then$x$);
    execute d;
  end if;
end $$;

-- Generated from scripts/import_spec.py (scripts/build_templates.py)
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('library_items', 'Curriculum library', 'Adopted, SBOE-approved and district-made materials for the library. Each row becomes the importer''s own item; submit it for District Approved, and someone else approves it.', 'Curriculum and Instruction', '[{"name": "title", "required": true, "type": "text", "help": "", "example": "Unit 3: Proportional relationships"}, {"name": "course_code", "required": false, "type": "text", "help": "The district''s course number.", "example": "MATH7"}, {"name": "kind", "required": false, "type": "unit | lesson | activity | assessment | resource | scope_and_sequence", "help": "Defaults to unit. Assessments are never shown to parents (TEC 26.006(b)).", "example": "unit"}, {"name": "summary", "required": false, "type": "text", "help": "", "example": "Ratios, rates and proportional relationships."}, {"name": "teks", "required": false, "type": "comma-separated", "help": "Standard codes already loaded.", "example": "7.4(A),7.4(D)"}, {"name": "source", "required": false, "type": "adopted | district_developed | open_education_resource | state_developed | teacher_developed", "help": "Defaults to adopted.", "example": "adopted"}, {"name": "sboe_approved", "required": false, "type": "yes | no", "help": "On the SBOE''s IMRA list (TEC 31.022), as TEA publishes it.", "example": "yes"}, {"name": "unit_order", "required": false, "type": "number", "help": "Order of use in the course.", "example": "3"}, {"name": "link", "required": false, "type": "https URL", "help": "Where the material lives.", "example": "https://materials.example/unit3"}, {"name": "link_label", "required": false, "type": "text", "help": "", "example": "Teacher guide"}]'::jsonb, 34)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

revoke all on function _item_sha(curriculum_items), _library_log(uuid, text, text, text, text, text), _std_ids(text[]), _course_standards(uuid),
  _current_school_year(), _next_review_no(), _item_json(curriculum_items) from public, anon, authenticated;
revoke all on function _library_staff(), _can_approve(curriculum_items, text), _library_sees(curriculum_items), _i_can(text), _i_serve(uuid) from public, anon;
grant execute on function _library_staff(), _can_approve(curriculum_items, text), _library_sees(curriculum_items), _i_can(text), _i_serve(uuid) to authenticated;   -- the read policies call them
revoke all on function save_curriculum_item(uuid, text, text, text, text, text[], text, text, jsonb, text[], text, boolean, int, boolean), fork_curriculum_item(uuid),
  submit_curriculum_item(uuid, text, text, text), decide_curriculum_item(uuid, text, text), retire_curriculum_item(uuid, text), use_curriculum_item(uuid, uuid),
  offer_supplemental_agreement(text, text[], text, date, date, text[], text, text), respond_supplemental_agreement(uuid, boolean, text), end_supplemental_agreement(uuid),
  request_material_development(text, text, text, date, text), finish_development_request(uuid, uuid, boolean),
  request_material_review(uuid, text, text), record_review_petition(text, text, text, numeric, boolean, date, text), decide_material_review(uuid, text, date, text),
  complete_material_review(uuid, text, text, text), materials_coverage(), record_materials_certification(text, text, boolean, date, text, text),
  curriculum_library(text, text), curriculum_item(uuid), material_reviews(), family_materials(uuid, text) from public, anon;
grant execute on function save_curriculum_item(uuid, text, text, text, text, text[], text, text, jsonb, text[], text, boolean, int, boolean), fork_curriculum_item(uuid),
  submit_curriculum_item(uuid, text, text, text), decide_curriculum_item(uuid, text, text), retire_curriculum_item(uuid, text), use_curriculum_item(uuid, uuid),
  offer_supplemental_agreement(text, text[], text, date, date, text[], text, text), respond_supplemental_agreement(uuid, boolean, text), end_supplemental_agreement(uuid),
  request_material_development(text, text, text, date, text), finish_development_request(uuid, uuid, boolean),
  request_material_review(uuid, text, text), record_review_petition(text, text, text, numeric, boolean, date, text), decide_material_review(uuid, text, date, text),
  complete_material_review(uuid, text, text, text), materials_coverage(), record_materials_certification(text, text, boolean, date, text, text),
  curriculum_library(text, text), curriculum_item(uuid), material_reviews(), family_materials(uuid, text) to authenticated;

select _hand_functions_to_app();
