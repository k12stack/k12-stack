-- 0264 Safety and Security Stack, phase 4: plans, site plans and the committee (docs/work-orders/2026-12-17-safety.md).
--
-- What this is: the district's emergency operations plan and each campus's, with their annexes and what each covers;
-- the yearly review; a request from the Texas School Safety Center for the plan, counted to its 30 days; the floor
-- plans kept for first responders and each agency that received one; the security review of new, acquired or
-- renovated space before students use it; and the school safety and security committee: its seats, meetings,
-- notice and agenda.
--
-- Rules of this phase:
--   * The stack keeps the plan's record (version, adoption, review, what it covers, where the signed copy is), not
--     the plan's text. A district attaches nothing it would not hand a first responder.
--   * A plan, a site plan and a space review are security confidential by default (counsel question C3). A
--     restricted annex is shown, by title, only to Safety and Security Specialists and above and to a person named for
--     restricted annexes. A campus lead sees their own campus's plan and never the district's restricted annexes.
--   * A site plan's file is kept here only while the district's setting allows it (counsel question C6).
--   * Committee meetings are open meetings. Each agenda item is marked open or closed, and a closed item says on what
--     ground (counsel question C4). The stack posts no notice: it publishes that a meeting is scheduled.
--   * Holding a review or a meeting closes the open calendar duty it answers. Nothing reads as done without a record.

-- ------------------------------------------------------------------ authority
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('safety.plan.manage',      'Specialist', null::int, 'Safety and Security Specialist and above keep the emergency operations plans, site plans, space reviews and requests from the Texas School Safety Center. A principal or assistant principal does the same for their own campus'),
  ('safety.committee.manage', 'Manager', null, 'Safety and Security Manager and above keep the school safety and security committee''s seats, meetings and agenda')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'safety' where action like 'safety.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'safety');

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('safety.plan_request', 'safety', 'The Texas School Safety Center asked for the plan', false, '{inapp}', 'The Texas School Safety Center asked for the emergency operations plan',
   'A request was recorded on {received}. The plan is due to the Center by {due}. Open Safety and Security to see it.', '#/safety/plans')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ tables
create table ss_plans (
  id uuid primary key default gen_random_uuid(),
  campus uuid references records(id),                               -- null: the district's plan, or an annex to it
  kind text not null check (kind in ('District plan', 'Campus plan', 'Annex')),
  parent uuid references ss_plans(id),                              -- an annex: the plan it belongs to
  title text not null check (length(trim(title)) between 3 and 200),
  version text check (length(version) <= 40),
  status text not null default 'Draft' check (status in ('Draft', 'Adopted', 'Replaced')),
  adopted_on date, adopted_by text check (length(adopted_by) <= 200),   -- "Board, March 12 meeting, item 9"
  restricted boolean not null default false,                         -- an annex kept to the people named for it
  held_at text check (length(held_at) <= 300),                       -- where the signed copy is kept. Never the plan's text
  covers jsonb not null default '{}',                                -- each thing the rules ask a plan to cover: true, false, or not answered
  note text check (length(note) <= 1000),
  updated_by uuid references people(id), updated_at timestamptz,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check ((kind = 'Annex') = (parent is not null)),
  check (kind <> 'Campus plan' or campus is not null),
  check (kind <> 'District plan' or campus is null),
  check (status <> 'Adopted' or adopted_on is not null)
);
create table ss_plan_reviews (
  id uuid primary key default gen_random_uuid(),
  plan uuid not null references ss_plans(id),
  reviewed_on date not null,
  reviewed_by uuid not null references people(id),
  changes text not null check (length(trim(changes)) between 5 and 1000),   -- what changed, or "No changes"
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table ss_plan_requests (                                     -- the Center asks for the plan (Educ. Code 37.2071)
  id uuid primary key default gen_random_uuid(),
  received_on date not null,
  sent_on date,
  findings_on date, findings int check (findings >= 0),              -- what the Center found, as a count. The letter is kept where the district keeps it
  fixed_on date,
  note text check (length(note) <= 1000),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz,
  check (sent_on is null or sent_on >= received_on),
  check (findings_on is null or sent_on is not null),
  check (fixed_on is null or findings_on is not null)
);
create table ss_site_plans (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  drawn_on date not null,
  version text check (length(version) <= 40),
  true_north boolean, door_numbers boolean, in_main_office boolean,  -- what the rule asks of it. null: not answered
  file_ref text check (length(file_ref) <= 500),                     -- where the file is. Kept only while the district's setting allows it (C6)
  replaced_on date,
  note text check (length(note) <= 1000),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz
);
create table ss_plan_shares (                                       -- each agency that was sent a site plan
  id uuid primary key default gen_random_uuid(),
  site_plan uuid not null references ss_site_plans(id),
  agency text not null check (agency in ('9-1-1 district', 'Department of Public Safety', 'Emergency services district', 'Law enforcement', 'Fire department', 'Other first responders')),
  agency_name text check (length(agency_name) <= 200),
  sent_on date not null,
  walkthrough_offered_on date, walkthrough_on date,
  note text check (length(note) <= 500),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table ss_space_reviews (                                     -- new, acquired or renovated space, before students use it
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  space text not null check (length(trim(space)) between 3 and 200),
  kind text not null check (kind in ('New', 'Acquired', 'Substantially renovated')),
  occupancy_on date not null,                                        -- when students first use it
  reviewed_on date, reviewed_by text check (length(reviewed_by) <= 200),
  certified_on date,                                                 -- certified in Sentinel
  note text check (length(note) <= 1000),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz
);
create table ss_committee_seats (
  id uuid primary key default gen_random_uuid(),
  seat text not null check (seat in ('Board president', 'Second trustee', 'Superintendent', 'Classroom teacher', 'Law enforcement', 'Emergency management',
                                     'Parent', 'Special education administrator', 'Student', 'Community member', 'Other')),
  holder text not null check (length(trim(holder)) between 2 and 120),
  person uuid references people(id),
  starts_on date not null, ends_on date,
  note text check (length(note) <= 300),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table ss_meetings (
  id uuid primary key default gen_random_uuid(),
  year text not null, term text not null check (term in ('Fall', 'Spring', 'Summer')),
  meets_on date not null,
  status text not null default 'Scheduled' check (status in ('Scheduled', 'Held', 'Cancelled')),
  notice_posted_on date,
  held_on date, minutes_approved_on date,
  note text check (length(note) <= 1000),
  event bigint,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz,
  check (status <> 'Held' or held_on is not null)
);
create table ss_meeting_items (
  id uuid primary key default gen_random_uuid(),
  meeting uuid not null references ss_meetings(id) on delete cascade,
  sort int not null default 0,
  title text not null check (length(trim(title)) between 3 and 200),
  session text not null default 'Open' check (session in ('Open', 'Closed')),
  closed_basis text check (length(closed_basis) <= 200),             -- on what ground it is heard in closed session
  outcome text check (length(outcome) <= 500),
  check (session = 'Open' or length(trim(coalesce(closed_basis, ''))) >= 5)
);
select _org_table(t) from unnest(array['ss_plans', 'ss_plan_reviews', 'ss_plan_requests', 'ss_site_plans', 'ss_plan_shares', 'ss_space_reviews',
  'ss_committee_seats', 'ss_meetings', 'ss_meeting_items']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['ss_plans', 'ss_plan_reviews', 'ss_plan_requests', 'ss_site_plans', 'ss_plan_shares', 'ss_space_reviews',
  'ss_committee_seats', 'ss_meetings', 'ss_meeting_items']::regclass[]) t;
create index on ss_plans (campus, kind, status); create index on ss_plan_reviews (plan, reviewed_on); create index on ss_site_plans (campus, drawn_on);
create index on ss_plan_shares (site_plan); create index on ss_space_reviews (campus, occupancy_on); create index on ss_meetings (meets_on);
create index on ss_meeting_items (meeting, sort);
revoke select on ss_plans, ss_plan_reviews, ss_plan_requests, ss_site_plans, ss_plan_shares, ss_space_reviews, ss_committee_seats, ss_meetings, ss_meeting_items from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _ss_campus_actions() returns text[] language sql immutable set search_path = public as $$
  select array['safety.view', 'safety.calendar.complete', 'safety.door.manage', 'safety.inspection.record', 'safety.deficiency.work', 'safety.drill.record',
               'safety.plan.manage']
$$;
-- What the rules ask a plan to cover (Educ. Code 37.108(a) and (f), as read in 0260, and TEA's letter of July 17, 2025).
create or replace function _ss_plan_covers() returns jsonb language sql immutable set search_path = public as $$
  select jsonb_build_array(
    jsonb_build_object('key', 'chain_of_command', 'label', 'A chain of command', 'code', 'plan.eop'),
    jsonb_build_object('key', 'portables', 'label', 'Portable buildings', 'code', 'plan.eop'),
    jsonb_build_object('key', 'disabilities', 'label', 'People with disabilities', 'code', 'plan.eop'),
    jsonb_build_object('key', 'parent_notification', 'label', 'Notifying parents', 'code', 'plan.eop'),
    jsonb_build_object('key', 'psychological_safety', 'label', 'Psychological safety', 'code', 'plan.eop'),
    jsonb_build_object('key', 'substitutes', 'label', 'Access for substitutes', 'code', 'plan.eop'),
    jsonb_build_object('key', 'srp_terms', 'label', 'Standard response protocol terms', 'code', 'plan.eop_2025'),
    jsonb_build_object('key', 'phases', 'label', 'Prevention, mitigation, preparedness, response, reunification and recovery', 'code', 'plan.eop_2025'),
    jsonb_build_object('key', 'extracurricular', 'label', 'Extracurricular activities', 'code', 'plan.eop_2025'),
    jsonb_build_object('key', 'rail', 'label', 'A train derailment, for campuses near a railroad', 'code', 'plan.rail'),
    jsonb_build_object('key', 'polling', 'label', 'Campuses used as polling places', 'code', 'plan.polling'))
$$;
-- May the person open restricted annexes? Specialists and above in the department, and anyone named for them.
create or replace function _ss_sees_restricted() returns boolean language sql stable security definer set search_path = public as $$
  select _ss_can('safety.plan.manage') or _ss_has_grant('Restricted plan annexes')
$$;
-- May the person see this plan? The district's plans: the department. A campus's: the department and its leads.
create or replace function _ss_sees_plan(p ss_plans) returns boolean language sql stable security definer set search_path = public as $$
  select case when p.restricted then _ss_sees_restricted() or (p.campus is not null and _ss_has_grant('Restricted plan annexes', p.campus))
              when p.campus is null then _ss_can('safety.view')
              else _ss_sees(p.campus) end
$$;
create or replace function _ss_plan_campus(p uuid) returns uuid language sql stable security definer set search_path = public as $$
  select campus from ss_plans where id = p
$$;
-- The seats the rules ask for (Educ. Code 37.109(a-1) and TEA's letter of July 17, 2025). Not a full copy of the section.
create or replace function _ss_required_seats() returns text[] language sql immutable set search_path = public as $$
  select array['Board president', 'Second trustee', 'Superintendent', 'Classroom teacher', 'Law enforcement', 'Emergency management', 'Parent', 'Parent',
               'Special education administrator']
$$;
create or replace function _ss_request_state(r ss_plan_requests) returns text language sql stable security definer set search_path = public as $$
  select case when r.fixed_on is not null then 'Closed'
              when r.findings_on is not null and coalesce(r.findings, 0) = 0 then 'Closed'
              when r.findings_on is not null then 'Corrections due'
              when r.sent_on is not null then 'Sent, waiting on the Center'
              when r.received_on + 30 < _ss_today() then 'Late'
              else 'Due' end
$$;
create or replace function _ss_space_state(s ss_space_reviews) returns text language sql stable security definer set search_path = public as $$
  select case when s.reviewed_on is null and s.occupancy_on <= _ss_today() then 'In use without a review'
              when s.reviewed_on is null then 'Review due'
              when s.reviewed_on > s.occupancy_on then 'Reviewed after students moved in'
              when s.occupancy_on >= date '2026-08-01' and s.certified_on is null then 'Certification in Sentinel due'
              else 'Reviewed' end
$$;
revoke all on function _ss_plan_covers(), _ss_sees_restricted(), _ss_sees_plan(ss_plans), _ss_plan_campus(uuid), _ss_required_seats(),
  _ss_request_state(ss_plan_requests), _ss_space_state(ss_space_reviews) from public, anon, authenticated;

-- ------------------------------------------------------------------ plans
-- p_fields: kind, parent, title, version, status, adopted_on, adopted_by, restricted, held_at, covers {key: true|false|null}, note.
create or replace function ss_save_plan(p_id uuid, p_campus uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); f jsonb := coalesce(p_fields, '{}'); p ss_plans; par ss_plans; a jsonb; id_ uuid; camp uuid := p_campus;
        kind_ text := nullif(trim(f ->> 'kind'), ''); title_ text := nullif(trim(f ->> 'title'), ''); st text := coalesce(nullif(trim(f ->> 'status'), ''), 'Draft');
        adopted date := _ss_date(f ->> 'adopted_on'); restr boolean := coalesce(_ss_bool(f ->> 'restricted'), false); cov jsonb := '{}'; k text;
begin
  if p_id is not null then
    select * into p from ss_plans where id = p_id;
    if p.id is null then return refuse('safety.plan.manage', 'No such plan.'); end if;
    camp := p.campus; kind_ := p.kind;
  end if;
  if kind_ is null or kind_ not in ('District plan', 'Campus plan', 'Annex') then return refuse('safety.plan.manage', 'A plan is the district''s plan, a campus''s plan or an annex.'); end if;
  if kind_ = 'Annex' then
    select * into par from ss_plans where id = coalesce(p.parent, _ss_uuid(f ->> 'parent'));
    if par.id is null or par.kind = 'Annex' then return refuse('safety.plan.manage', 'Choose the plan this annex belongs to.'); end if;
    camp := par.campus;
  elsif kind_ = 'District plan' then camp := null;
  elsif camp is null or not _ss_campus_ok(camp) then return refuse('safety.plan.manage', 'Choose a campus.');
  end if;
  -- The district's plan and its annexes are the department's. A campus lead keeps their own campus's.
  a := case when camp is null then authorize('safety.plan.manage', 'safety') else _ss_allow('safety.plan.manage', camp) end;
  if not (a ->> 'allowed')::boolean then return a; end if;
  if restr and kind_ <> 'Annex' then return refuse('safety.plan.manage', 'Only an annex is restricted. The plan itself is security confidential already.'); end if;
  if restr and not _ss_sees_restricted() then return refuse('safety.plan.manage', 'A restricted annex is kept by Safety and Security Specialists and above.'); end if;
  if p.id is not null and p.restricted and not _ss_sees_restricted() then return refuse('safety.plan.manage', 'No such plan.'); end if;
  if title_ is null or length(title_) > 200 then return refuse('safety.plan.manage', 'Give the plan a title, in 200 characters or fewer.'); end if;
  if st not in ('Draft', 'Adopted', 'Replaced') then return refuse('safety.plan.manage', 'A plan is a draft, adopted or replaced.'); end if;
  if st = 'Adopted' and adopted is null then return refuse('safety.plan.manage', 'Give the day the plan was adopted.'); end if;
  if adopted > _ss_today() then return refuse('safety.plan.manage', 'A plan is adopted on a day that has come.'); end if;
  if length(coalesce(f ->> 'held_at', '')) > 300 then return refuse('safety.plan.manage', 'Say where the signed copy is in 300 characters or fewer. Do not paste the plan.'); end if;
  for k in select x ->> 'key' from jsonb_array_elements(_ss_plan_covers()) x loop
    if f -> 'covers' ? k then cov := cov || jsonb_build_object(k, _ss_bool(f -> 'covers' ->> k)); end if;
  end loop;
  if p_id is null then
    insert into ss_plans (campus, kind, parent, title, version, status, adopted_on, adopted_by, restricted, held_at, covers, note, created_by)
      values (camp, kind_, par.id, title_, nullif(trim(f ->> 'version'), ''), st, adopted, nullif(trim(f ->> 'adopted_by'), ''), restr,
              nullif(trim(f ->> 'held_at'), ''), cov, nullif(trim(f ->> 'note'), ''), me) returning id into id_;
  else
    update ss_plans set title = title_, version = nullif(trim(f ->> 'version'), ''), status = st, adopted_on = adopted, adopted_by = nullif(trim(f ->> 'adopted_by'), ''),
           restricted = restr, held_at = nullif(trim(f ->> 'held_at'), ''), covers = cov, note = nullif(trim(f ->> 'note'), ''), updated_by = me, updated_at = now()
     where id = p_id returning id into id_;
  end if;
  -- One adopted plan of a kind at a time: adopting a new one marks the last one replaced.
  if st = 'Adopted' and kind_ <> 'Annex' then
    update ss_plans set status = 'Replaced', updated_by = me, updated_at = now()
     where id <> id_ and kind = kind_ and campus is not distinct from camp and status = 'Adopted';
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- The yearly review. A review of the district's adopted plan closes this year's review duty.
create or replace function ss_review_plan(p_plan uuid, p_reviewed_on date, p_changes text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p ss_plans; a jsonb; id_ uuid; item uuid;
begin
  select * into p from ss_plans where id = p_plan;
  if p.id is null or not _ss_sees_plan(p) then return refuse('safety.plan.manage', 'No such plan.'); end if;
  a := case when p.campus is null then authorize('safety.plan.manage', 'safety') else _ss_allow('safety.plan.manage', p.campus) end;
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p.status <> 'Adopted' then return refuse('safety.plan.manage', 'Review the adopted plan. This one is ' || lower(p.status) || '.', p_plan::text); end if;
  if p_reviewed_on is null or p_reviewed_on > _ss_today() or p_reviewed_on < _ss_today() - 60 then
    return refuse('safety.plan.manage', 'Give the day of the review: today or in the last 60 days.'); end if;
  if length(trim(coalesce(p_changes, ''))) < 5 then return refuse('safety.plan.manage', 'Say what changed, or write "No changes".'); end if;
  insert into ss_plan_reviews (plan, reviewed_on, reviewed_by, changes, created_by) values (p_plan, p_reviewed_on, current_person_id(), trim(p_changes), current_person_id()) returning id into id_;
  if p.kind = 'District plan' then
    item := _ss_tick('plan.review', null, p_reviewed_on, 'Plan review', id_, format('Review of %s on %s', p.title, to_char(p_reviewed_on, 'FMMonth FMDD, YYYY')));
  end if;
  return jsonb_build_object('allowed', true, 'id', id_, 'counted', item is not null);
end $$;

-- A request from the Center, and what came of it. p_fields: received_on, sent_on, findings_on, findings, fixed_on, note.
create or replace function ss_save_plan_request(p_id uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.plan.manage', 'safety'); f jsonb := coalesce(p_fields, '{}'); id_ uuid; r ss_plan_requests;
        rec date := _ss_date(f ->> 'received_on'); sent date := _ss_date(f ->> 'sent_on'); fo date := _ss_date(f ->> 'findings_on'); fx date := _ss_date(f ->> 'fixed_on');
        n int := _ss_int(f ->> 'findings');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then
    select * into r from ss_plan_requests where id = p_id;
    if r.id is null then return refuse('safety.plan.manage', 'No such request.'); end if;
  end if;
  if rec is null or rec > _ss_today() then return refuse('safety.plan.manage', 'Give the day the request came.'); end if;
  if greatest(sent, fo, fx) > _ss_today() then return refuse('safety.plan.manage', 'Record a day once it has come.'); end if;
  if sent < rec then return refuse('safety.plan.manage', 'The plan is sent after the request comes.'); end if;
  if fo is not null and sent is null then return refuse('safety.plan.manage', 'Record the day the plan was sent before what the Center found.'); end if;
  if fx is not null and fo is null then return refuse('safety.plan.manage', 'Record what the Center found before the day it was corrected.'); end if;
  if n < 0 then return refuse('safety.plan.manage', 'Findings are a count.'); end if;
  if p_id is null then
    insert into ss_plan_requests (received_on, sent_on, findings_on, findings, fixed_on, note, created_by)
      values (rec, sent, fo, n, fx, nullif(trim(f ->> 'note'), ''), current_person_id()) returning id into id_;
    perform notify(u.head_person, 'safety.plan_request', jsonb_build_object('received', to_char(rec, 'FMMonth FMDD'), 'due', to_char(rec + 30, 'FMMonth FMDD')), null)
       from org_units u where u.id = 'safety' and u.head_person is not null and u.head_person is distinct from current_person_id();
  else
    update ss_plan_requests set received_on = rec, sent_on = sent, findings_on = fo, findings = n, fixed_on = fx, note = nullif(trim(f ->> 'note'), ''),
           updated_by = current_person_id(), updated_at = now() where id = p_id returning id into id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- ------------------------------------------------------------------ site plans and space reviews
-- p_fields: drawn_on, version, true_north, door_numbers, in_main_office, file_ref, replaced_on, note.
create or replace function ss_save_site_plan(p_id uuid, p_campus uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); s ss_site_plans; camp uuid := p_campus; a jsonb; id_ uuid; drawn date := _ss_date(f ->> 'drawn_on');
        fref text := nullif(trim(f ->> 'file_ref'), ''); keep boolean := coalesce((_setting('safety_site_plan_storage') #>> '{}')::boolean, true);
begin
  if p_id is not null then
    select * into s from ss_site_plans where id = p_id;
    if s.id is null then return refuse('safety.plan.manage', 'No such site plan.'); end if;
    camp := s.campus;
  end if;
  if camp is null or not _ss_campus_ok(camp) then return refuse('safety.plan.manage', 'Choose a campus.'); end if;
  a := _ss_allow('safety.plan.manage', camp);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if drawn is null or drawn > _ss_today() then return refuse('safety.plan.manage', 'Give the day the plan was drawn or last corrected.'); end if;
  if fref is not null and not keep then
    return refuse('safety.plan.manage', 'This district keeps site plans outside the stack. Say where the file is kept in the note instead, without a link.'); end if;
  if p_id is null then
    insert into ss_site_plans (campus, drawn_on, version, true_north, door_numbers, in_main_office, file_ref, note, created_by)
      values (camp, drawn, nullif(trim(f ->> 'version'), ''), _ss_bool(f ->> 'true_north'), _ss_bool(f ->> 'door_numbers'), _ss_bool(f ->> 'in_main_office'),
              fref, nullif(trim(f ->> 'note'), ''), current_person_id()) returning id into id_;
    update ss_site_plans set replaced_on = drawn where campus = camp and id <> id_ and replaced_on is null;
  else
    update ss_site_plans set drawn_on = drawn, version = nullif(trim(f ->> 'version'), ''), true_north = _ss_bool(f ->> 'true_north'), door_numbers = _ss_bool(f ->> 'door_numbers'),
           in_main_office = _ss_bool(f ->> 'in_main_office'), file_ref = fref, note = nullif(trim(f ->> 'note'), ''), updated_by = current_person_id(), updated_at = now()
     where id = p_id returning id into id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- An agency was sent the site plan. p_fields: agency, agency_name, sent_on, walkthrough_offered_on, walkthrough_on, note.
create or replace function ss_share_site_plan(p_site_plan uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); s ss_site_plans; a jsonb; id_ uuid; sent date := _ss_date(f ->> 'sent_on'); ag text := nullif(trim(f ->> 'agency'), '');
begin
  select * into s from ss_site_plans where id = p_site_plan;
  if s.id is null then return refuse('safety.plan.manage', 'No such site plan.'); end if;
  a := _ss_allow('safety.plan.manage', s.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if ag is null or ag not in ('9-1-1 district', 'Department of Public Safety', 'Emergency services district', 'Law enforcement', 'Fire department', 'Other first responders') then
    return refuse('safety.plan.manage', 'Choose the kind of agency from the list.'); end if;
  if sent is null or sent > _ss_today() or sent < s.drawn_on then return refuse('safety.plan.manage', 'Give the day it was sent: on or after the day the plan was drawn, and not ahead.'); end if;
  if _ss_date(f ->> 'walkthrough_on') > _ss_today() then return refuse('safety.plan.manage', 'Record a walk-through once it has happened.'); end if;
  insert into ss_plan_shares (site_plan, agency, agency_name, sent_on, walkthrough_offered_on, walkthrough_on, note, created_by)
    values (p_site_plan, ag, nullif(trim(f ->> 'agency_name'), ''), sent, _ss_date(f ->> 'walkthrough_offered_on'), _ss_date(f ->> 'walkthrough_on'),
            nullif(trim(f ->> 'note'), ''), current_person_id()) returning id into id_;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- p_fields: space, kind, occupancy_on, reviewed_on, reviewed_by, certified_on, note.
create or replace function ss_save_space_review(p_id uuid, p_campus uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); s ss_space_reviews; camp uuid := p_campus; a jsonb; id_ uuid; occ date := _ss_date(f ->> 'occupancy_on');
        rv date := _ss_date(f ->> 'reviewed_on'); cert date := _ss_date(f ->> 'certified_on'); k text := nullif(trim(f ->> 'kind'), '');
begin
  if p_id is not null then
    select * into s from ss_space_reviews where id = p_id;
    if s.id is null then return refuse('safety.plan.manage', 'No such review.'); end if;
    camp := s.campus;
  end if;
  if camp is null or not _ss_campus_ok(camp) then return refuse('safety.plan.manage', 'Choose a campus.'); end if;
  a := _ss_allow('safety.plan.manage', camp);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(f ->> 'space', ''))) < 3 then return refuse('safety.plan.manage', 'Say which space: "New wing, rooms 300 to 320".'); end if;
  if k is null or k not in ('New', 'Acquired', 'Substantially renovated') then return refuse('safety.plan.manage', 'The space is new, acquired or substantially renovated.'); end if;
  if occ is null then return refuse('safety.plan.manage', 'Give the day students first use it.'); end if;
  if greatest(rv, cert) > _ss_today() then return refuse('safety.plan.manage', 'Record a review or a certification once it has happened.'); end if;
  if cert is not null and rv is null then return refuse('safety.plan.manage', 'Record the review before its certification.'); end if;
  if p_id is null then
    insert into ss_space_reviews (campus, space, kind, occupancy_on, reviewed_on, reviewed_by, certified_on, note, created_by)
      values (camp, trim(f ->> 'space'), k, occ, rv, nullif(trim(f ->> 'reviewed_by'), ''), cert, nullif(trim(f ->> 'note'), ''), current_person_id()) returning id into id_;
  else
    update ss_space_reviews set space = trim(f ->> 'space'), kind = k, occupancy_on = occ, reviewed_on = rv, reviewed_by = nullif(trim(f ->> 'reviewed_by'), ''),
           certified_on = cert, note = nullif(trim(f ->> 'note'), ''), updated_by = current_person_id(), updated_at = now() where id = p_id returning id into id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_, 'state', (select _ss_space_state(x) from ss_space_reviews x where x.id = id_));
end $$;

-- ------------------------------------------------------------------ the committee
-- The list given replaces the seats on file that are still filled. p_seats: [{seat, holder, person, starts_on, note}].
create or replace function ss_set_committee(p_seats jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.committee.manage', 'safety'); x jsonb; n int := 0; today date := _ss_today();
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if jsonb_typeof(coalesce(p_seats, '[]')) <> 'array' or jsonb_array_length(coalesce(p_seats, '[]')) > 40 then return refuse('safety.committee.manage', 'Give 40 seats or fewer.'); end if;
  for x in select * from jsonb_array_elements(coalesce(p_seats, '[]')) loop
    if coalesce(x ->> 'seat', '') not in ('Board president', 'Second trustee', 'Superintendent', 'Classroom teacher', 'Law enforcement', 'Emergency management',
                                         'Parent', 'Special education administrator', 'Student', 'Community member', 'Other') then
      return refuse('safety.committee.manage', format('"%s" is not a seat on the list.', x ->> 'seat')); end if;
    if length(trim(coalesce(x ->> 'holder', ''))) < 2 then return refuse('safety.committee.manage', 'Name who holds each seat.'); end if;
  end loop;
  -- A seat whose holder is still named keeps its first day. One no longer named ends today.
  update ss_committee_seats s set ends_on = today
   where s.ends_on is null and not exists (select 1 from jsonb_array_elements(coalesce(p_seats, '[]')) j(v) where j.v ->> 'seat' = s.seat and trim(j.v ->> 'holder') = s.holder);
  for x in select * from jsonb_array_elements(coalesce(p_seats, '[]')) loop
    n := n + 1;
    if exists (select 1 from ss_committee_seats s where s.ends_on is null and s.seat = x ->> 'seat' and s.holder = trim(x ->> 'holder')) then
      update ss_committee_seats s set person = _ss_uuid(x ->> 'person'), note = nullif(trim(x ->> 'note'), '')
       where s.ends_on is null and s.seat = x ->> 'seat' and s.holder = trim(x ->> 'holder');
      continue;
    end if;
    insert into ss_committee_seats (seat, holder, person, starts_on, note, created_by)
      values (x ->> 'seat', trim(x ->> 'holder'), _ss_uuid(x ->> 'person'), coalesce(_ss_date(x ->> 'starts_on'), today), nullif(trim(x ->> 'note'), ''), current_person_id());
  end loop;
  return jsonb_build_object('allowed', true, 'seats', n);
end $$;

-- Schedule a meeting, or change it. p_fields: meets_on, notice_posted_on, note, items [{title, session, closed_basis}].
create or replace function ss_save_meeting(p_id uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.committee.manage', 'safety'); f jsonb := coalesce(p_fields, '{}'); m ss_meetings; id_ uuid; d date := _ss_date(f ->> 'meets_on');
        np date := _ss_date(f ->> 'notice_posted_on'); x jsonb; i int := 0; ev bigint;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then
    select * into m from ss_meetings where id = p_id;
    if m.id is null then return refuse('safety.committee.manage', 'No such meeting.'); end if;
    if m.status <> 'Scheduled' then return refuse('safety.committee.manage', 'This meeting is ' || lower(m.status) || '.', p_id::text); end if;
  end if;
  if d is null then return refuse('safety.committee.manage', 'Give the day of the meeting.'); end if;
  if np > _ss_today() then return refuse('safety.committee.manage', 'Record the notice once it is posted.'); end if;
  if np > d then return refuse('safety.committee.manage', 'Notice is posted before the meeting.'); end if;
  if f ? 'items' then
    for x in select * from jsonb_array_elements(coalesce(f -> 'items', '[]')) loop
      if length(trim(coalesce(x ->> 'title', ''))) < 3 then return refuse('safety.committee.manage', 'Give each agenda item a title.'); end if;
      if coalesce(x ->> 'session', 'Open') not in ('Open', 'Closed') then return refuse('safety.committee.manage', 'An item is heard in open or closed session.'); end if;
      if x ->> 'session' = 'Closed' and length(trim(coalesce(x ->> 'closed_basis', ''))) < 5 then
        return refuse('safety.committee.manage', format('Say on what ground "%s" is heard in closed session.', x ->> 'title')); end if;
    end loop;
  end if;
  if p_id is null then
    insert into ss_meetings (year, term, meets_on, notice_posted_on, note, created_by)
      values (_ss_year_label(_ss_year_start(d)), _ss_term(d), d, np, nullif(trim(f ->> 'note'), ''), current_person_id()) returning id into id_;
  else
    update ss_meetings set year = _ss_year_label(_ss_year_start(d)), term = _ss_term(d), meets_on = d, notice_posted_on = np, note = nullif(trim(f ->> 'note'), ''),
           updated_by = current_person_id(), updated_at = now() where id = p_id returning id into id_;
  end if;
  if f ? 'items' then
    delete from ss_meeting_items where meeting = id_;
    for x in select * from jsonb_array_elements(coalesce(f -> 'items', '[]')) loop
      i := i + 1;
      insert into ss_meeting_items (meeting, sort, title, session, closed_basis)
        values (id_, i, trim(x ->> 'title'), coalesce(x ->> 'session', 'Open'), case when x ->> 'session' = 'Closed' then trim(x ->> 'closed_basis') end);
    end loop;
  end if;
  -- Ids only. Whoever posts notice reads the meeting from here.
  if p_id is null or m.meets_on is distinct from d then
    ev := _publish('safety.meeting.scheduled', jsonb_build_object('meeting', id_, 'meets_on', d), null);
    update ss_meetings set event = ev where id = id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- The meeting was held, or did not happen. Held closes the term's meeting duty. p_outcomes: [{item, outcome}].
create or replace function ss_close_meeting(p_id uuid, p_held boolean, p_on date, p_note text default null, p_outcomes jsonb default '[]') returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.committee.manage', 'safety'); m ss_meetings; item uuid; x jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into m from ss_meetings where id = p_id;
  if m.id is null then return refuse('safety.committee.manage', 'No such meeting.'); end if;
  if m.status <> 'Scheduled' then return refuse('safety.committee.manage', 'This meeting is ' || lower(m.status) || '.', p_id::text); end if;
  if p_held is null then return refuse('safety.committee.manage', 'Say whether the meeting was held.'); end if;
  if not p_held then
    if length(trim(coalesce(p_note, ''))) < 5 then return refuse('safety.committee.manage', 'Say why the meeting did not happen.'); end if;
    update ss_meetings set status = 'Cancelled', note = trim(p_note), updated_by = current_person_id(), updated_at = now() where id = p_id;
    return jsonb_build_object('allowed', true, 'id', p_id, 'status', 'Cancelled');
  end if;
  if p_on is null or p_on > _ss_today() or p_on < m.meets_on - 30 then return refuse('safety.committee.manage', 'Give the day it was held. It has to have come.'); end if;
  update ss_meetings set status = 'Held', held_on = p_on, note = coalesce(nullif(trim(p_note), ''), note), updated_by = current_person_id(), updated_at = now() where id = p_id;
  for x in select * from jsonb_array_elements(coalesce(p_outcomes, '[]')) loop
    update ss_meeting_items set outcome = nullif(left(trim(x ->> 'outcome'), 500), '') where id = _ss_uuid(x ->> 'item') and meeting = p_id;
  end loop;
  item := _ss_tick('committee.meets', null, p_on, 'Committee meeting', p_id, format('Committee met on %s', to_char(p_on, 'FMMonth FMDD, YYYY')));
  return jsonb_build_object('allowed', true, 'id', p_id, 'status', 'Held', 'counted', item is not null);
end $$;

create or replace function ss_approve_minutes(p_id uuid, p_on date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.committee.manage', 'safety'); m ss_meetings;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into m from ss_meetings where id = p_id;
  if m.id is null or m.status <> 'Held' then return refuse('safety.committee.manage', 'Minutes are approved for a meeting that was held.'); end if;
  if p_on is null or p_on < m.held_on or p_on > _ss_today() then return refuse('safety.committee.manage', 'Give the day the minutes were approved.'); end if;
  update ss_meetings set minutes_approved_on = p_on, updated_by = current_person_id(), updated_at = now() where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- ------------------------------------------------------------------ reads
create or replace function _ss_plan(p ss_plans) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', p.id, 'campus', p.campus, 'campus_name', coalesce(_ss_campus_name(p.campus), 'District'), 'kind', p.kind, 'parent', p.parent,
    'title', p.title, 'version', p.version, 'status', p.status, 'adopted_on', p.adopted_on, 'adopted_by', p.adopted_by, 'restricted', p.restricted, 'held_at', p.held_at,
    'covers', p.covers, 'note', p.note,
    'missing', (select count(*) from jsonb_array_elements(_ss_plan_covers()) c where p.kind <> 'Annex' and (p.covers ->> (c ->> 'key')) is distinct from 'true'
                  and (c ->> 'key') not in ('rail', 'polling')),
    'last_review', (select jsonb_build_object('on', r.reviewed_on, 'by', _ss_person(r.reviewed_by), 'changes', r.changes) from ss_plan_reviews r where r.plan = p.id order by r.reviewed_on desc, r.created_at desc limit 1),
    'reviewed_this_year', exists (select 1 from ss_plan_reviews r where r.plan = p.id and r.reviewed_on >= _ss_year_start(_ss_today())),
    'reviews', coalesce((select jsonb_agg(jsonb_build_object('on', r.reviewed_on, 'by', _ss_person(r.reviewed_by), 'changes', r.changes) order by r.reviewed_on desc) from ss_plan_reviews r where r.plan = p.id), '[]'),
    'can', jsonb_build_object('manage', case when p.campus is null then _ss_can('safety.plan.manage') else _ss_can('safety.plan.manage') or _ss_campus_lead(p.campus) end))
$$;
revoke all on function _ss_plan(ss_plans) from public, anon, authenticated;

-- The plans the person may see: the district's, and each campus's. Restricted annexes appear only to the people who may open them.
create or replace function ss_plans(p_campus uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses(); dept boolean := _ss_can('safety.view');
begin
  if cardinality(mine) = 0 then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  perform _ss_note_read('Emergency operations plans', p_campus);
  return jsonb_build_object('today', _ss_today(), 'stamp', _ss_stamp('Plans'), 'covers', _ss_plan_covers(),
    'can', jsonb_build_object('district', _ss_can('safety.plan.manage'), 'restricted', _ss_sees_restricted(), 'requests', _ss_can('safety.plan.manage')),
    'rules', jsonb_build_array(_ss_rule('plan.eop'), _ss_rule('plan.eop_2025'), _ss_rule('plan.review'), _ss_rule('plan.rail'), _ss_rule('plan.polling'), _ss_rule('plan.txssc_request')),
    'near_rail', (select coalesce(jsonb_agg(_ss_campus_name(c.campus) order by _ss_campus_name(c.campus)), '[]') from ss_campus_profile c where c.near_rail and c.campus = any (mine)),
    'polling', (select coalesce(jsonb_agg(_ss_campus_name(c.campus) order by _ss_campus_name(c.campus)), '[]') from ss_campus_profile c where c.polling_place and c.campus = any (mine)),
    'plans', coalesce((select jsonb_agg(_ss_plan(p) || jsonb_build_object('annexes',
          coalesce((select jsonb_agg(_ss_plan(x) order by x.title) from ss_plans x where x.parent = p.id and x.status <> 'Replaced' and _ss_sees_plan(x)), '[]'),
          'restricted_hidden', (select count(*) from ss_plans x where x.parent = p.id and x.status <> 'Replaced' and not _ss_sees_plan(x)))
        order by p.campus nulls first, _ss_campus_name(p.campus), p.status, p.adopted_on desc nulls first)
      from ss_plans p where p.kind <> 'Annex' and _ss_sees_plan(p) and (p_campus is null or p.campus = p_campus)
        and (p.status <> 'Replaced' or p.adopted_on >= _ss_year_start(_ss_today()) - 365)), '[]'),
    'campuses_without_plan', case when p_campus is null then coalesce((select jsonb_agg(_ss_campus_name(m) order by _ss_campus_name(m)) from unnest(mine) m
        where not exists (select 1 from ss_plans p where p.campus = m and p.kind = 'Campus plan' and p.status = 'Adopted')
          and coalesce((select pr.in_use from ss_campus_profile pr where pr.campus = m), true)), '[]') end,
    'requests', case when dept then coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'received_on', r.received_on, 'due_on', r.received_on + 30,
          'sent_on', r.sent_on, 'findings_on', r.findings_on, 'findings', r.findings, 'fixed_on', r.fixed_on, 'note', r.note, 'state', _ss_request_state(r),
          'days_left', case when r.sent_on is null then r.received_on + 30 - _ss_today() end,
          'escalation', case when r.sent_on is null and _ss_today() >= (r.received_on + interval '3 months')::date then 'Three months have passed without the plan. The Center escalates at three months.'
                             when r.sent_on is null and _ss_today() >= (r.received_on + interval '1 month')::date then 'A month has passed without the plan. The Center escalates at one month.' end)
        order by r.received_on desc) from ss_plan_requests r), '[]') end);
end $$;

-- A campus's site plans, who received them, and its space reviews.
create or replace function ss_site_plans(p_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if p_campus is null or not _ss_sees(p_campus) then return null; end if;
  perform _ss_note_read('Site plans', p_campus);
  return jsonb_build_object('campus', p_campus, 'name', _ss_campus_name(p_campus), 'today', _ss_today(), 'stamp', _ss_stamp('Site plans'),
    'storage', coalesce((_setting('safety_site_plan_storage') #>> '{}')::boolean, true),
    'storage_counsel', case when _ss_counsel_ok('C6') then null else 'Counsel has not confirmed that site plans may be held in a hosted system (question C6). Storing them is on by default.' end,
    'can', jsonb_build_object('manage', _ss_can('safety.plan.manage') or _ss_campus_lead(p_campus)),
    'agencies', jsonb_build_array('9-1-1 district', 'Department of Public Safety', 'Emergency services district', 'Law enforcement', 'Fire department', 'Other first responders'),
    'rules', jsonb_build_array(_ss_rule('site.plan'), _ss_rule('site.review')),
    'plans', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'drawn_on', s.drawn_on, 'version', s.version, 'true_north', s.true_north, 'door_numbers', s.door_numbers,
          'in_main_office', s.in_main_office, 'file_ref', s.file_ref, 'replaced_on', s.replaced_on, 'note', s.note, 'current', s.replaced_on is null,
          'doors_on_register', (select count(*) from ss_doors d where d.campus = s.campus and d.in_use),
          'doors_changed_since', (select count(*) from ss_doors d where d.campus = s.campus and coalesce(d.updated_at, d.created_at)::date > s.drawn_on),
          'shares', coalesce((select jsonb_agg(jsonb_build_object('id', h.id, 'agency', h.agency, 'agency_name', h.agency_name, 'sent_on', h.sent_on,
              'walkthrough_offered_on', h.walkthrough_offered_on, 'walkthrough_on', h.walkthrough_on, 'note', h.note) order by h.sent_on desc) from ss_plan_shares h where h.site_plan = s.id), '[]'),
          'not_sent', (select coalesce(jsonb_agg(a order by a), '[]') from unnest(array['9-1-1 district', 'Department of Public Safety', 'Law enforcement', 'Fire department']) a
              where not exists (select 1 from ss_plan_shares h where h.site_plan = s.id and h.agency = a)))
        order by s.replaced_on nulls first, s.drawn_on desc) from ss_site_plans s where s.campus = p_campus), '[]'),
    'spaces', coalesce((select jsonb_agg(jsonb_build_object('id', v.id, 'space', v.space, 'kind', v.kind, 'occupancy_on', v.occupancy_on, 'reviewed_on', v.reviewed_on,
          'reviewed_by', v.reviewed_by, 'certified_on', v.certified_on, 'note', v.note, 'state', _ss_space_state(v), 'needs_certification', v.occupancy_on >= date '2026-08-01')
        order by v.occupancy_on desc) from ss_space_reviews v where v.campus = p_campus), '[]'));
end $$;

-- The committee: its seats against the rule's list, and its meetings this year and last.
create or replace function ss_committee() returns jsonb language plpgsql security definer set search_path = public as $$
declare mgr boolean := _ss_can('safety.committee.manage');
begin
  if not _ss_can('safety.view') then return null; end if;
  perform _ss_note_read('Safety and security committee');
  return jsonb_build_object('today', _ss_today(), 'can', jsonb_build_object('manage', mgr),
    'notice', _setting('safety_committee_notice') #>> '{}',
    'notice_counsel', case when _ss_counsel_ok('C4') then null else 'Counsel has not said which committee records are public or what may be heard in closed session (question C4). Each item is marked open or closed, and closed items stay out of the public packet.' end,
    'rules', jsonb_build_array(_ss_rule('committee.members'), _ss_rule('committee.sped'), _ss_rule('committee.meets'), _ss_rule('committee.notice')),
    'seat_kinds', jsonb_build_array('Board president', 'Second trustee', 'Superintendent', 'Classroom teacher', 'Law enforcement', 'Emergency management', 'Parent',
                                    'Special education administrator', 'Student', 'Community member', 'Other'),
    'seats', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'seat', s.seat, 'holder', s.holder, 'person', s.person, 'starts_on', s.starts_on, 'note', s.note)
        order by array_position(_ss_required_seats(), s.seat) nulls last, s.seat, s.holder) from ss_committee_seats s where s.ends_on is null), '[]'),
    'vacant', (select coalesce(jsonb_agg(r.seat order by r.n), '[]') from (
        select seat, n, row_number() over (partition by seat order by n) as k from unnest(_ss_required_seats()) with ordinality as q(seat, n)) r
       where r.k > (select count(*) from ss_committee_seats s where s.ends_on is null and s.seat = r.seat)),
    'meetings', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'year', m.year, 'term', m.term, 'meets_on', m.meets_on, 'status', m.status,
          'notice_posted_on', m.notice_posted_on, 'notice_days', m.meets_on - m.notice_posted_on, 'held_on', m.held_on, 'minutes_approved_on', m.minutes_approved_on, 'note', m.note,
          'no_notice', m.status = 'Scheduled' and m.notice_posted_on is null,
          'items', coalesce((select jsonb_agg(jsonb_build_object('id', i.id, 'title', i.title, 'session', i.session, 'closed_basis', i.closed_basis, 'outcome', i.outcome) order by i.sort)
              from ss_meeting_items i where i.meeting = m.id), '[]'))
        order by m.meets_on desc) from ss_meetings m where m.meets_on >= _ss_year_start(_ss_today()) - 365), '[]'),
    'terms', (select jsonb_agg(jsonb_build_object('term', p.period, 'starts_on', p.starts_on, 'ends_on', p.ends_on,
          'held', exists (select 1 from ss_meetings m where m.status = 'Held' and m.held_on between p.starts_on and p.ends_on),
          'scheduled', exists (select 1 from ss_meetings m where m.status = 'Scheduled' and m.meets_on between p.starts_on and p.ends_on)) order by p.starts_on)
        from _ss_periods(_ss_year_start(_ss_today())) p where p.period in ('Fall', 'Spring', 'Summer')));
end $$;

-- ------------------------------------------------------------------ Today
create or replace function _ss_today_plans(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'campus_plan', (select jsonb_build_object('title', p.title, 'adopted_on', p.adopted_on, 'reviewed_this_year', exists (select 1 from ss_plan_reviews r where r.plan = p.id and r.reviewed_on >= _ss_year_start(_ss_today())))
        from ss_plans p where p.campus = p_campus and p.kind = 'Campus plan' and p.status = 'Adopted' limit 1),
    'site_plan', (select jsonb_build_object('drawn_on', s.drawn_on, 'not_sent', 4 - (select count(distinct h.agency) from ss_plan_shares h where h.site_plan = s.id
                   and h.agency in ('9-1-1 district', 'Department of Public Safety', 'Law enforcement', 'Fire department')),
                   'doors_changed_since', (select count(*) from ss_doors d where d.campus = s.campus and coalesce(d.updated_at, d.created_at)::date > s.drawn_on))
        from ss_site_plans s where s.campus = p_campus and s.replaced_on is null order by s.drawn_on desc limit 1),
    'spaces_open', (select count(*) from ss_space_reviews v where v.campus = p_campus and _ss_space_state(v) <> 'Reviewed'))
$$;
create or replace function _ss_today_district_plans() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'district_plan', (select jsonb_build_object('title', p.title, 'adopted_on', p.adopted_on, 'reviewed_this_year', exists (select 1 from ss_plan_reviews r where r.plan = p.id and r.reviewed_on >= _ss_year_start(_ss_today())))
        from ss_plans p where p.kind = 'District plan' and p.status = 'Adopted' limit 1),
    'requests_open', (select count(*) from ss_plan_requests r where _ss_request_state(r) in ('Due', 'Late', 'Corrections due')),
    'request_due', (select min(r.received_on + 30) from ss_plan_requests r where r.sent_on is null),
    'next_meeting', (select jsonb_build_object('meets_on', m.meets_on, 'notice_posted_on', m.notice_posted_on) from ss_meetings m where m.status = 'Scheduled' and m.meets_on >= _ss_today() order by m.meets_on limit 1),
    'vacant_seats', (select count(*) from (select seat, row_number() over (partition by seat order by n) as k from unnest(_ss_required_seats()) with ordinality as q(seat, n)) r
        where r.k > (select count(*) from ss_committee_seats s where s.ends_on is null and s.seat = r.seat)))
$$;
revoke all on function _ss_today_plans(uuid), _ss_today_district_plans() from public, anon, authenticated;
create or replace function _ss_today_more(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('doors', _ss_today_doors(p_campus), 'drills', _ss_today_drills(p_campus), 'plans', _ss_today_plans(p_campus))
$$;
create or replace function _ss_today_district_more() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('plans', _ss_today_district_plans())
$$;

select _hand_functions_to_app();
