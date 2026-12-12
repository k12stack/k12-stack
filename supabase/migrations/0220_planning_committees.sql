-- 0220 Planning and Funding Stack, phase 4a: district-level and campus-level committees
-- (docs/work-orders/2026-12-11-planning-funding.md; sources in docs/knowledge-base/planning-funding/, section S1).
--
-- What the law says, as read at the source on 2026-12-11 (Educ. Code 11.251(b) to (e), 11.252(e), 11.253(e), (g)):
--   * Each district has a district-level committee and each campus a campus-level committee. They include
--     professional staff, parents, business representatives and community members (11.251(b)).
--   * At least two-thirds of the elected professional staff representatives are classroom teachers; the rest include
--     both campus-level and district-level professional staff (11.251(e)).
--   * If practicable, at least one professional staff representative has the primary responsibility of educating
--     students with disabilities (11.251(b), (e)).
--   * A parent who is a district employee is not a parent representative; a parent is not a community-member
--     representative; a community member lives in the district and is at least 18 (11.251(c)). A business
--     representative need not live in the district or have the business there (11.251(b)).
--   * Each committee holds at least one public meeting a year, after the district's performance report or the
--     campus's rating arrives from the agency, to discuss performance and the performance objectives
--     (11.252(e), 11.253(g)).
--   * The campus-level committee approves the parts of the campus plan that address campus staff development needs
--     (11.253(e)).
--
-- Rules of this phase:
--   * The checks are a reading aid. Each says what the roster or the meetings show and which subsection it comes
--     from. No screen says a committee is compliant, and no check blocks anything: how members are nominated, elected
--     and selected is the board's policy (11.251(e)), which this system has not read.
--   * A member who is not staff is a name and a seat. No address, phone or email of a parent or community member is
--     kept here.
--   * A member is ended, never deleted. A meeting that was held is not edited; its minutes are added once.
--   * No number of regular meetings is set: the board's procedure sets it (11.251(b)).

insert into authority_rules (action, role_min, level_min, note, org_id, department)
select 'planning.committee.manage', 'Specialist', null, 'Planning and Accountability Specialist and above keep any committee''s roster and meetings', o.id,
       (select u.id from org_units u where u.org_id = o.id and u.id = 'improvement_planning')
  from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'planning.committee.manage');

create table pf_committees (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('District', 'Campus')),
  unit text,                                   -- the campus (an org unit id); null for the district-level committee
  school_year text not null check (school_year ~ '^[0-9]{4}-[0-9]{2}$'),
  name text not null check (length(trim(name)) >= 3),
  report_received_on date,                     -- the day the performance report (district) or rating (campus) arrived from the agency
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check ((kind = 'District') = (unit is null))
);
create table pf_committee_members (
  id uuid primary key default gen_random_uuid(), committee uuid not null references pf_committees(id),
  person uuid references people(id),           -- a staff member; null for a parent, community member or business representative
  member_name text not null check (length(trim(member_name)) >= 2),
  seat text not null check (seat in ('Classroom teacher', 'Campus professional staff', 'District professional staff', 'Parent', 'Community member', 'Business representative', 'Other')),
  elected boolean not null default false,            -- professional staff: elected by professional staff (11.251(e))
  special_education boolean not null default false,  -- primary responsibility is educating students with disabilities
  district_employee boolean not null default false,  -- a parent who works for the district (11.251(c)(2))
  also_parent boolean not null default false,        -- a community-member seat held by a parent of an enrolled student (11.251(c)(3))
  lives_in_district boolean, adult boolean,          -- community members: lives in the district, at least 18 (11.251(c)(4)); null means not recorded
  starts_on date not null default current_date, ended_on date, note text,
  added_by uuid references people(id), created_at timestamptz not null default now()
);
create table pf_meetings (
  id uuid primary key default gen_random_uuid(), committee uuid not null references pf_committees(id),
  held_on date not null, starts_at time, place text,
  kind text not null default 'Regular' check (kind in ('Regular', 'Public meeting on performance')),
  agenda text, minutes text, status text not null default 'Planned' check (status in ('Planned', 'Held', 'Cancelled')),
  public_notice text,                          -- how the public was told, in the district's words
  recorded_by uuid references people(id), recorded_at timestamptz,
  created_by uuid references people(id), created_at timestamptz not null default now()
);
create table pf_meeting_attendance (
  meeting uuid not null references pf_meetings(id), member uuid not null references pf_committee_members(id),
  present boolean not null, primary key (meeting, member)
);
create table pf_committee_actions (
  id uuid primary key default gen_random_uuid(), meeting uuid not null references pf_meetings(id),
  plan uuid references pf_plans(id),
  kind text not null check (kind in ('Approved the staff development portions of the plan', 'Reviewed the plan', 'Recommendation', 'Other')),
  detail text, recorded_by uuid references people(id), created_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['pf_committees', 'pf_committee_members', 'pf_meetings', 'pf_meeting_attendance', 'pf_committee_actions']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['pf_committees', 'pf_committee_members', 'pf_meetings', 'pf_meeting_attendance', 'pf_committee_actions']::regclass[]) t;
create unique index pf_committees_one on pf_committees (org_id, kind, coalesce(unit, ''), school_year);
create index on pf_committee_members (committee); create index on pf_meetings (committee, held_on); create index on pf_committee_actions (meeting); create index on pf_committee_actions (plan);
revoke select on pf_committees, pf_committee_members, pf_meetings, pf_meeting_attendance, pf_committee_actions from authenticated;

-- ------------------------------------------------------------------ who may see and keep a committee
create or replace function _pf_committee_keeps(p_committee uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from pf_committees c where c.id = p_committee and (_pf_can('planning.committee.manage') or _pf_leads(c.unit)))
$$;
-- A committee's roster and meetings are read by the office and chiefs, whoever leads the campus, and its staff members.
create or replace function _pf_committee_sees(p_committee uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from pf_committees c where c.id = p_committee and (
    _pf_can('planning.view') or _pf_leads(c.unit)
    or exists (select 1 from pf_committee_members m where m.committee = c.id and m.person = current_person_id() and m.ended_on is null)))
$$;
revoke all on function _pf_committee_keeps(uuid), _pf_committee_sees(uuid) from public, anon, authenticated;

-- What the roster and the meetings show, set beside the subsection each point comes from. ok: true is "the record
-- shows it", false is "the record shows otherwise", null is "a person has to look". Nothing here blocks anything.
create or replace function _pf_committee_checks(p_committee uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with c as (select * from pf_committees where id = p_committee),
  m as (select * from pf_committee_members where committee = p_committee and ended_on is null),
  n as (select
      count(*) filter (where seat in ('Classroom teacher', 'Campus professional staff', 'District professional staff')) staff,
      count(*) filter (where seat in ('Classroom teacher', 'Campus professional staff', 'District professional staff') and elected) elected,
      count(*) filter (where seat = 'Classroom teacher' and elected) teachers,
      count(*) filter (where seat = 'Campus professional staff') campus_staff,
      count(*) filter (where seat = 'District professional staff') district_staff,
      count(*) filter (where seat = 'Parent') parents,
      count(*) filter (where seat = 'Parent' and district_employee) parent_employees,
      count(*) filter (where seat = 'Community member') community,
      count(*) filter (where seat = 'Community member' and also_parent) community_parents,
      count(*) filter (where seat = 'Community member' and (lives_in_district is not true or adult is not true)) community_unconfirmed,
      count(*) filter (where seat = 'Community member' and (lives_in_district is false or adult is false)) community_no,
      count(*) filter (where seat = 'Business representative') business,
      count(*) filter (where special_education and seat in ('Classroom teacher', 'Campus professional staff', 'District professional staff')) sped
    from m),
  mt as (select count(*) filter (where status = 'Held') held,
                count(*) filter (where status = 'Held' and kind = 'Public meeting on performance') pub,
                count(*) filter (where status = 'Held' and kind = 'Public meeting on performance' and (select report_received_on from c) is not null and held_on >= (select report_received_on from c)) pub_after,
                max(held_on) filter (where status = 'Held' and kind = 'Public meeting on performance') pub_on
           from pf_meetings where committee = p_committee)
  select jsonb_build_array(
    jsonb_build_object('name', 'Who is on it', 'ok', n.staff > 0 and n.parents > 0 and n.community > 0 and n.business > 0,
      'text', format('%s professional staff, %s parent%s, %s community member%s, %s business representative%s. Educ. Code 11.251(b) names all four.',
                     n.staff, n.parents, case when n.parents = 1 then '' else 's' end, n.community, case when n.community = 1 then '' else 's' end, n.business, case when n.business = 1 then '' else 's' end),
      'fix', case when not (n.staff > 0 and n.parents > 0 and n.community > 0 and n.business > 0) then 'Add a member for each kind of seat that shows 0.' end),
    jsonb_build_object('name', 'Classroom teachers', 'ok', case when n.elected = 0 then null else n.teachers * 3 >= n.elected * 2 end,
      'text', case when n.elected = 0 then 'No professional staff member is marked as elected. Educ. Code 11.251(e): at least two-thirds of the elected professional staff representatives are classroom teachers.'
                   else format('%s of the %s elected professional staff representatives are classroom teachers. Educ. Code 11.251(e) asks for at least two-thirds.', n.teachers, n.elected) end,
      'fix', case when n.elected = 0 then 'Mark who was elected under the board''s procedure.' when n.teachers * 3 < n.elected * 2 then 'The board''s election procedure decides how this is corrected.' end),
    jsonb_build_object('name', 'Campus and district staff', 'ok', case when n.elected = 0 then null else n.campus_staff > 0 and n.district_staff > 0 end,
      'text', format('%s campus-level and %s district-level professional staff other than classroom teachers. Educ. Code 11.251(e): the rest of the staff representatives include both.', n.campus_staff, n.district_staff),
      'fix', case when n.elected > 0 and not (n.campus_staff > 0 and n.district_staff > 0) then 'Pause and confirm with board policy how the remaining staff seats are filled.' end),
    jsonb_build_object('name', 'Special education', 'ok', case when n.sped > 0 then true else null end,
      'text', case when n.sped > 0 then format('%s staff representative%s with the primary responsibility of educating students with disabilities.', n.sped, case when n.sped = 1 then ' is' else 's are' end)
                   else 'No staff representative is marked as having the primary responsibility of educating students with disabilities. Educ. Code 11.251(b) and (e) ask for at least one if practicable.' end,
      'fix', case when n.sped = 0 then 'If it is practicable, add one. If it is not, the district decides and keeps its reason.' end),
    jsonb_build_object('name', 'Parent seats', 'ok', n.parent_employees = 0,
      'text', case when n.parent_employees = 0 then 'No parent representative is recorded as a district employee.'
                   else format('%s parent seat%s held by a district employee. Educ. Code 11.251(c)(2): a parent who is a district employee is not a parent representative.', n.parent_employees, case when n.parent_employees = 1 then ' is' else 's are' end) end,
      'fix', case when n.parent_employees > 0 then 'Move the person to a staff seat or end the seat, as board policy provides.' end),
    jsonb_build_object('name', 'Community seats', 'ok', case when n.community_parents > 0 or n.community_no > 0 then false when n.community_unconfirmed > 0 then null else true end,
      'text', case when n.community_parents > 0 then format('%s community seat%s held by a parent. Educ. Code 11.251(c)(3): a parent is not a community-member representative.', n.community_parents, case when n.community_parents = 1 then ' is' else 's are' end)
                   when n.community_no > 0 then format('%s community member%s recorded as living outside the district or under 18. Educ. Code 11.251(c)(4).', n.community_no, case when n.community_no = 1 then ' is' else 's are' end)
                   when n.community_unconfirmed > 0 then format('%s community member%s not recorded as living in the district and at least 18. Educ. Code 11.251(c)(4) requires both.', n.community_unconfirmed, case when n.community_unconfirmed = 1 then ' is' else 's are' end)
                   else 'Every community member is recorded as living in the district and at least 18.' end,
      'fix', case when n.community_parents > 0 or n.community_no > 0 then 'Move the person to the right seat or end the seat, as board policy provides.' when n.community_unconfirmed > 0 then 'Confirm residence and age and record them.' end),
    jsonb_build_object('name', 'Public meeting on performance', 'ok', case when mt.pub_after > 0 then true when mt.pub > 0 then null else null end,
      'text', case when mt.pub_after > 0 then format('Held on %s, after the %s arrived on %s. Educ. Code %s.', to_char(mt.pub_on, 'FMMonth FMDD, YYYY'), case when c.kind = 'District' then 'district performance report' else 'campus rating' end,
                                                    to_char(c.report_received_on, 'FMMonth FMDD, YYYY'), case when c.kind = 'District' then '11.252(e)' else '11.253(g)' end)
                   when mt.pub > 0 then format('A public meeting was held on %s, but the day the %s arrived from the agency is not recorded, or is later. Educ. Code %s holds the meeting after it arrives.',
                                               to_char(mt.pub_on, 'FMMonth FMDD, YYYY'), case when c.kind = 'District' then 'performance report' else 'campus rating' end, case when c.kind = 'District' then '11.252(e)' else '11.253(g)' end)
                   else format('No public meeting on performance is recorded as held this year. Educ. Code %s: at least one a year, after the %s arrives from the agency.',
                               case when c.kind = 'District' then '11.252(e)' else '11.253(g)' end, case when c.kind = 'District' then 'district performance report' else 'campus rating' end) end,
      'fix', case when mt.pub_after = 0 then 'Record the day the report or rating arrived, then hold and record the public meeting.' end),
    jsonb_build_object('name', 'Regular meetings', 'ok', case when mt.held > 0 then true else null end,
      'text', format('%s meeting%s recorded as held this year. Educ. Code 11.251(b): the board sets a procedure for the committees to meet regularly. No law sets a number.', mt.held, case when mt.held = 1 then '' else 's' end),
      'fix', case when mt.held = 0 then 'Record meetings as they are held.' end))
  from c, n, mt
$$;
revoke all on function _pf_committee_checks(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ writes
create or replace function pf_save_committee(p_id uuid, p_kind text, p_unit text, p_school_year text, p_name text default null, p_report_received_on date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); id_ uuid; u org_units;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then
    if not _pf_committee_keeps(p_id) then return refuse('planning.plan.contribute', 'Planning and Accountability, or whoever leads the campus, keeps its committee.'); end if;
    update pf_committees set name = coalesce(nullif(trim(p_name), ''), name), report_received_on = p_report_received_on where id = p_id;
    return a || jsonb_build_object('id', p_id);
  end if;
  if p_kind not in ('District', 'Campus') then return refuse('planning.plan.contribute', 'A committee is district-level or campus-level.'); end if;
  if coalesce(p_school_year, '') !~ '^[0-9]{4}-[0-9]{2}$' then return refuse('planning.plan.contribute', 'Write the school year like 2026-27.'); end if;
  if p_kind = 'District' then
    p_unit := null;
    if not _pf_can('planning.committee.manage') then return refuse('planning.plan.contribute', 'The district-level committee is kept by Planning and Accountability.'); end if;
  else
    select * into u from org_units where id = p_unit and kind = 'campus';
    if not found then return refuse('planning.plan.contribute', 'Choose a campus.'); end if;
    if not (_pf_can('planning.committee.manage') or _pf_leads(p_unit)) then return refuse('planning.plan.contribute', 'You can set up the committee only for the campus you lead.'); end if;
  end if;
  if exists (select 1 from pf_committees where kind = p_kind and unit is not distinct from p_unit and school_year = p_school_year) then
    return refuse('planning.plan.contribute', 'That committee already exists for ' || p_school_year || '. Open it.'); end if;
  insert into pf_committees (kind, unit, school_year, name, report_received_on, created_by)
    values (p_kind, p_unit, p_school_year, coalesce(nullif(trim(p_name), ''), case when p_kind = 'District' then 'District-level committee' else u.name || ' campus-level committee' end), p_report_received_on, current_person_id())
    returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function pf_save_committee_member(p_committee uuid, p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); f jsonb := coalesce(p_fields, '{}'); id_ uuid; per uuid := nullif(f ->> 'person', '')::uuid; nm text; seat_ text := f ->> 'seat';
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then select committee into p_committee from pf_committee_members where id = p_id; end if;
  if not _pf_committee_keeps(p_committee) then return refuse('planning.plan.contribute', 'Planning and Accountability, or whoever leads the campus, keeps its committee.'); end if;
  if seat_ is null or seat_ not in ('Classroom teacher', 'Campus professional staff', 'District professional staff', 'Parent', 'Community member', 'Business representative', 'Other') then
    return refuse('planning.plan.contribute', 'Choose the seat from the list.'); end if;
  if per is not null and not exists (select 1 from people where id = per and active) then return refuse('planning.plan.contribute', 'Choose a current staff member.'); end if;
  nm := coalesce((select full_name from people where id = per), nullif(trim(f ->> 'member_name'), ''));
  if nm is null then return refuse('planning.plan.contribute', 'Give the member''s name, or choose a staff member.'); end if;
  if seat_ in ('Classroom teacher', 'Campus professional staff', 'District professional staff') and per is null then
    return refuse('planning.plan.contribute', 'A professional staff seat is held by a staff member. Choose the person.'); end if;
  if p_id is null then
    insert into pf_committee_members (committee, person, member_name, seat, elected, special_education, district_employee, also_parent, lives_in_district, adult, starts_on, note, added_by)
      values (p_committee, per, nm, seat_, coalesce((f ->> 'elected')::boolean, false), coalesce((f ->> 'special_education')::boolean, false),
              coalesce((f ->> 'district_employee')::boolean, per is not null and seat_ = 'Parent'), coalesce((f ->> 'also_parent')::boolean, false),
              (f ->> 'lives_in_district')::boolean, (f ->> 'adult')::boolean, coalesce(nullif(f ->> 'starts_on', '')::date, _pf_today()), nullif(trim(f ->> 'note'), ''), current_person_id())
      returning id into id_;
  else
    update pf_committee_members set person = per, member_name = nm, seat = seat_, elected = coalesce((f ->> 'elected')::boolean, elected),
           special_education = coalesce((f ->> 'special_education')::boolean, special_education), district_employee = coalesce((f ->> 'district_employee')::boolean, district_employee),
           also_parent = coalesce((f ->> 'also_parent')::boolean, also_parent), lives_in_district = case when f ? 'lives_in_district' then (f ->> 'lives_in_district')::boolean else lives_in_district end,
           adult = case when f ? 'adult' then (f ->> 'adult')::boolean else adult end, note = nullif(trim(f ->> 'note'), '')
     where id = p_id and ended_on is null returning id into id_;
    if id_ is null then return refuse('planning.plan.contribute', 'A seat that has ended is not edited.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
exception when invalid_text_representation or invalid_datetime_format then return refuse('planning.plan.contribute', 'One of the answers is not a yes or no, or a date.');
end $$;

create or replace function pf_end_committee_member(p_id uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); c uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select committee into c from pf_committee_members where id = p_id;
  if c is null or not _pf_committee_keeps(c) then return refuse('planning.plan.contribute', 'Planning and Accountability, or whoever leads the campus, keeps its committee.'); end if;
  update pf_committee_members set ended_on = _pf_today(), note = coalesce(nullif(trim(p_note), ''), note) where id = p_id and ended_on is null;
  if not found then return refuse('planning.plan.contribute', 'That seat has already ended.'); end if;
  return a || jsonb_build_object('id', p_id);
end $$;

create or replace function pf_save_meeting(p_committee uuid, p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); f jsonb := coalesce(p_fields, '{}'); id_ uuid; st text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then select committee, status into p_committee, st from pf_meetings where id = p_id; end if;
  if not _pf_committee_keeps(p_committee) then return refuse('planning.plan.contribute', 'Planning and Accountability, or whoever leads the campus, keeps its committee.'); end if;
  if st = 'Held' then return refuse('planning.plan.contribute', 'A meeting that was held is not edited.'); end if;
  if nullif(f ->> 'held_on', '') is null then return refuse('planning.plan.contribute', 'Give the meeting''s date.'); end if;
  if coalesce(f ->> 'kind', 'Regular') not in ('Regular', 'Public meeting on performance') then return refuse('planning.plan.contribute', 'Choose the kind of meeting from the list.'); end if;
  if p_id is null then
    insert into pf_meetings (committee, held_on, starts_at, place, kind, agenda, public_notice, created_by)
      values (p_committee, (f ->> 'held_on')::date, nullif(f ->> 'starts_at', '')::time, nullif(trim(f ->> 'place'), ''), coalesce(f ->> 'kind', 'Regular'),
              nullif(trim(f ->> 'agenda'), ''), nullif(trim(f ->> 'public_notice'), ''), current_person_id()) returning id into id_;
  else
    update pf_meetings set held_on = (f ->> 'held_on')::date, starts_at = nullif(f ->> 'starts_at', '')::time, place = nullif(trim(f ->> 'place'), ''), kind = coalesce(f ->> 'kind', kind),
           agenda = nullif(trim(f ->> 'agenda'), ''), public_notice = nullif(trim(f ->> 'public_notice'), ''),
           status = case when coalesce((f ->> 'cancelled')::boolean, false) then 'Cancelled' else 'Planned' end where id = p_id returning id into id_;
  end if;
  return a || jsonb_build_object('id', id_);
exception when invalid_datetime_format or datetime_field_overflow or invalid_text_representation then return refuse('planning.plan.contribute', 'The date and time are a date and a time.');
end $$;

-- Recording a meeting as held: who was there, the minutes, and what the committee did. Written once.
create or replace function pf_record_meeting(p_id uuid, p_minutes text, p_present uuid[], p_actions jsonb default '[]') returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); mt pf_meetings; c pf_committees; x jsonb; pl uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into mt from pf_meetings where id = p_id;
  if not found or not _pf_committee_keeps(mt.committee) then return refuse('planning.plan.contribute', 'Planning and Accountability, or whoever leads the campus, keeps its committee.'); end if;
  select * into c from pf_committees where id = mt.committee;
  if mt.status <> 'Planned' then return refuse('planning.plan.contribute', case when mt.status = 'Held' then 'This meeting is already recorded. Its record is not edited.' else 'This meeting was cancelled.' end); end if;
  if mt.held_on > _pf_today() then return refuse('planning.plan.contribute', 'A meeting is recorded on or after the day it is held.'); end if;
  if length(trim(coalesce(p_minutes, ''))) < 10 then return refuse('planning.plan.contribute', 'Write the minutes, or a summary of them.'); end if;
  if exists (select 1 from unnest(coalesce(p_present, '{}')) p where not exists (select 1 from pf_committee_members m where m.id = p and m.committee = mt.committee)) then
    return refuse('planning.plan.contribute', 'Someone marked present is not on this committee.'); end if;
  for x in select * from jsonb_array_elements(coalesce(p_actions, '[]')) loop
    pl := nullif(x ->> 'plan', '')::uuid;
    if x ->> 'kind' not in ('Approved the staff development portions of the plan', 'Reviewed the plan', 'Recommendation', 'Other') then return refuse('planning.plan.contribute', 'Choose each action from the list.'); end if;
    if pl is not null and not exists (select 1 from pf_plans p where p.id = pl and p.school_year = c.school_year and p.unit is not distinct from c.unit
                                       and p.kind = case when c.kind = 'District' then 'District' else 'Campus' end) then
      return refuse('planning.plan.contribute', 'A committee acts on its own plan for the same school year.'); end if;
    if x ->> 'kind' = 'Approved the staff development portions of the plan' and c.kind <> 'Campus' then
      return refuse('planning.plan.contribute', 'Educ. Code 11.253(e) gives that approval to the campus-level committee.'); end if;
  end loop;
  insert into pf_meeting_attendance (meeting, member, present)
    select p_id, m.id, m.id = any (coalesce(p_present, '{}')) from pf_committee_members m
     where m.committee = mt.committee and (m.ended_on is null or m.ended_on >= mt.held_on) and (m.starts_on <= mt.held_on or m.id = any (coalesce(p_present, '{}')));
  insert into pf_committee_actions (meeting, plan, kind, detail, recorded_by)
    select p_id, nullif(y ->> 'plan', '')::uuid, y ->> 'kind', nullif(trim(y ->> 'detail'), ''), current_person_id() from jsonb_array_elements(coalesce(p_actions, '[]')) y;
  update pf_meetings set status = 'Held', minutes = trim(p_minutes), recorded_by = current_person_id(), recorded_at = now() where id = p_id;
  perform _publish('planning.committee.met', jsonb_build_object('meeting', p_id, 'committee', mt.committee, 'kind', mt.kind, 'held_on', mt.held_on), null);
  return a || jsonb_build_object('id', p_id, 'status', 'Held');
end $$;

-- ------------------------------------------------------------------ reads
create or replace function pf_committees_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'office', _pf_can('planning.committee.manage'),
    'this_year', to_char(_pf_today() - interval '7 months', 'YYYY') || '-' || to_char(_pf_today() + interval '5 months', 'YY'),
    'sample', exists (select 1 from pf_committees c where c.sample and _pf_committee_sees(c.id)),
    'units', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'campus' and (_pf_can('planning.committee.manage') or _pf_leads(u.id))),
    'committees', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'kind', c.kind, 'unit_name', _pf_unit_name(c.unit), 'school_year', c.school_year, 'name', c.name, 'sample', c.sample,
        'members', (select count(*) from pf_committee_members m where m.committee = c.id and m.ended_on is null),
        'held', (select count(*) from pf_meetings t where t.committee = c.id and t.status = 'Held'),
        'next', (select min(held_on) from pf_meetings t where t.committee = c.id and t.status = 'Planned' and t.held_on >= _pf_today()),
        'to_look_at', (select count(*) from jsonb_array_elements(_pf_committee_checks(c.id)) k where k ->> 'ok' is distinct from 'true'))
        order by c.school_year desc, (c.kind = 'District') desc, _pf_unit_name(c.unit)), '[]')
      from pf_committees c where _pf_committee_sees(c.id)))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

create or replace function pf_committee(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'id', c.id, 'kind', c.kind, 'unit', c.unit, 'unit_name', _pf_unit_name(c.unit), 'school_year', c.school_year, 'name', c.name, 'sample', c.sample,
    'report_received_on', c.report_received_on, 'can_keep', _pf_committee_keeps(c.id), 'today', _pf_today(),
    'checks', _pf_committee_checks(c.id),
    'members', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'person', m.person, 'name', m.member_name, 'seat', m.seat, 'elected', m.elected, 'special_education', m.special_education,
        'district_employee', m.district_employee, 'also_parent', m.also_parent, 'lives_in_district', m.lives_in_district, 'adult', m.adult, 'starts_on', m.starts_on, 'ended_on', m.ended_on, 'note', m.note)
        order by (m.ended_on is not null), array_position(array['Classroom teacher', 'Campus professional staff', 'District professional staff', 'Parent', 'Community member', 'Business representative', 'Other'], m.seat), m.member_name), '[]')
      from pf_committee_members m where m.committee = c.id),
    'meetings', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'held_on', t.held_on, 'starts_at', t.starts_at, 'place', t.place, 'kind', t.kind, 'status', t.status, 'agenda', t.agenda, 'minutes', t.minutes,
        'public_notice', t.public_notice, 'recorded_by', _pf_person(t.recorded_by), 'recorded_at', t.recorded_at,
        'present', (select count(*) from pf_meeting_attendance x where x.meeting = t.id and x.present), 'expected', (select count(*) from pf_meeting_attendance x where x.meeting = t.id),
        'actions', (select coalesce(jsonb_agg(jsonb_build_object('kind', k.kind, 'detail', k.detail, 'plan', k.plan, 'plan_title', (select title from pf_plans where id = k.plan)) order by k.created_at), '[]') from pf_committee_actions k where k.meeting = t.id))
        order by t.held_on desc), '[]') from pf_meetings t where t.committee = c.id),
    'plans', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'title', p.title, 'version', p.version, 'status', p.status) order by p.version desc), '[]')
                from pf_plans p where p.school_year = c.school_year and p.unit is not distinct from c.unit and p.kind = case when c.kind = 'District' then 'District' else 'Campus' end and p.status <> 'Superseded' and _pf_can_see(p.id)),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', full_name, 'title', title) order by full_name), '[]') from people where active and level between 1 and 5 and _pf_committee_keeps(c.id)))
  from pf_committees c where c.id = p_id and _pf_committee_sees(c.id)
$$;

-- What a plan's page shows of its committee: what the committee did about this plan.
create or replace function pf_plan_committee(p_plan uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'committee', (select jsonb_build_object('id', c.id, 'name', c.name) from pf_committees c
                   where c.school_year = p.school_year and c.unit is not distinct from p.unit and c.kind = case when p.kind = 'District' then 'District' else 'Campus' end and _pf_committee_sees(c.id)),
    'actions', (select coalesce(jsonb_agg(jsonb_build_object('kind', k.kind, 'detail', k.detail, 'held_on', t.held_on, 'meeting_kind', t.kind) order by t.held_on), '[]')
                  from pf_committee_actions k join pf_meetings t on t.id = k.meeting where k.plan = p.id or k.plan in (select v.id from pf_plans v where v.id = p.revises)))
  from pf_plans p where p.id = p_plan and _pf_can_see(p.id) and p.kind <> 'Department'
$$;

select _hand_functions_to_app();
