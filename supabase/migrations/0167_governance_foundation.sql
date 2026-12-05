-- 0167 Board and Governance Stack, phase 1: requirements, calendar, meetings, agenda and the command center
-- (docs/work-orders/2026-12-05-governance.md). Module `governance`, department Board Services and Governance.
--
-- What this is: the district's governance obligations and Board business in one model. Other stacks announce events;
-- this one decides, by rule, whether an event may need the Board, and proposes an item. A person places it on a
-- meeting, a rule says what is missing, and a person publishes the agenda.
--
-- Rules of the stack, set here:
--   * A legal requirement is enforced only when its status is VERIFIED: read from a primary source, with the date read.
--     Everything else is listed, marked for legal review, and computes no deadline.
--   * Nothing publishes an agenda but a person with the authority to. No schedule, event or agent can.
--   * Readiness, thresholds and posting dates are computed by rules, each of which says why.
--   * A proposed item is on no agenda until a person puts it there. Not every event needs the Board.
--   * This is not legal advice and makes no legal determination. It flags; counsel decides.
-- Source for the Open Meetings rules: Tex. Gov't Code ch. 551 as published at statutes.capitol.texas.gov, read
-- 2026-12-05 (the site states it is current through the 89th Legislature, 2nd Called Session, 2025).

update stack_catalog set status = 'live' where app_id = 'governance';

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('governance.view',             'Clerk', null::int, 'Board Services: see the command center, calendar and agendas'),
  ('governance.view',             null, 4, 'Chiefs and the superintendent see the governance command center'),
  ('governance.item.prepare',     'Clerk', null, 'Board Services: draft and edit agenda items and obligations'),
  ('governance.agenda.build',     'Specialist', null, 'Board Services: plan meetings and place items on an agenda'),
  ('governance.item.legal_review','Manager', null, 'Board Services Manager and above record that legal review of an item is complete; a district names its counsel here'),
  ('governance.item.exec_review', null, 4, 'A chief or the superintendent records executive review of an item'),
  ('governance.agenda.publish',   'Manager', null, 'Board Services Manager and above publish an agenda. Never automatic.'),
  ('governance.setup',            'Manager', null, 'Board Services Manager and above set non-business days and governance settings')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'board_services' where action like 'governance.%' and action not like 'governance.hold%' and action not like 'governance.disposition%'
   and role_min is not null and department is null and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'board_services');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Governance', v.label, v.value_type, 'department:board_services'
  from organizations o, (values
  ('governance_exec_review_required', 'true'::jsonb, 'A district choice. No law sets it. When on, an item asking for Board approval is not ready until a chief or the superintendent has reviewed it.', 'Approval items need executive review before they are ready', 'boolean'),
  ('governance_prep_days', '10'::jsonb, 'A district choice. No law sets it. Items for a meeting are expected to be ready this many days before it.', 'Days before a meeting that items should be ready', 'number'),
  ('governance_default_place', '"Board room, central administration building"'::jsonb, 'The district''s usual meeting place. A notice must state the place of each meeting.', 'Usual place of Board meetings', 'text')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ the requirements register (global)
-- Universal data: what the law requires of a Texas school board, the same for every district, written only by
-- migrations. A district's own obligations, dates and choices are behind the wall (governance_obligations).
create table governance_requirements (
  key text primary key, jurisdiction text not null default 'US-TX', title text not null,
  kind text not null check (kind in ('legal requirement', 'recommended practice')),
  authority text,                                 -- the citation, only when read from the source
  status text not null check (status in ('VERIFIED', 'LEGAL REVIEW REQUIRED', 'UNVERIFIED')),
  requires text not null, applies_to text, responsible text, recurrence text not null check (recurrence in ('each meeting', 'after each meeting', 'yearly', 'on an event', 'once per term')),
  evidence text, source_url text, last_reviewed date, note text, sort int not null default 0,
  check (status <> 'VERIFIED' or (authority is not null and source_url is not null and last_reviewed is not null))
);
insert into governance_requirements (key, title, kind, authority, status, requires, applies_to, responsible, recurrence, evidence, source_url, last_reviewed, note, sort) values
  ('tx.oma.notice_content', 'Written notice of each meeting', 'legal requirement', 'Tex. Gov''t Code §551.041', 'VERIFIED',
   'Give written notice of the date, hour, place and subject of each meeting.', 'Every meeting of the Board', 'Board Services', 'each meeting', 'The posted notice',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.041', '2026-12-05', null, 1),
  ('tx.oma.notice_time', 'Notice posted three business days before', 'legal requirement', 'Tex. Gov''t Code §551.043', 'VERIFIED',
   'Post the notice in a place readily accessible to the public at all times for at least three business days before the scheduled date of the meeting.', 'Every meeting except an emergency meeting', 'Board Services', 'each meeting', 'When and where the notice was posted',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.043', '2026-12-05',
   'Subsection (a) was read. The rest of the section, on posting a proposed budget, was not read: LEGAL REVIEW REQUIRED before relying on it. How the three business days are counted, and whether a district holiday is a business day, is for the district''s counsel. K12 Stack counts Monday to Friday less the days the district enters, and asks for the notice to be up before the first of the three days begins.', 2),
  ('tx.oma.emergency', 'Emergency meeting notice', 'legal requirement', 'Tex. Gov''t Code §551.045', 'VERIFIED',
   'In an emergency or urgent public necessity, post the notice at least one hour before the meeting is convened.', 'An emergency meeting or emergency addition to an agenda', 'Board Services', 'on an event', 'The notice, with the emergency stated',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.045', '2026-12-05', 'Subsection (a) was read. What qualifies as an emergency, and what the notice must say about it, is for counsel.', 3),
  ('tx.oma.place_school', 'Posting place for a school district', 'legal requirement', 'Tex. Gov''t Code §551.051', 'VERIFIED',
   'Post notice of each meeting on a bulletin board at a place convenient to the public in the district''s central administrative office.', 'Every meeting', 'Board Services', 'each meeting', 'Who posted it and when',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.051', '2026-12-05', null, 4),
  ('tx.oma.website', 'Notice and agenda on the website', 'legal requirement', 'Tex. Gov''t Code §551.056', 'VERIFIED',
   'Certain governmental bodies that have a website must also post the notice and the agenda on it at the same time.', 'Bodies named in the section', 'Board Services', 'each meeting', 'When it was posted online',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.056', '2026-12-05', 'Subsections (a) and the opening of (b) were read. Which school districts the list in (b) covers was not read: confirm with counsel whether it applies to this district.', 5),
  ('tx.oma.minutes', 'Minutes or a recording of each open meeting', 'legal requirement', 'Tex. Gov''t Code §551.021', 'VERIFIED',
   'Prepare and keep minutes or make a recording of each open meeting. Minutes must state the subject of each deliberation and indicate each vote, order, decision or other action taken.', 'Every open meeting', 'Board Services', 'after each meeting', 'The minutes or the recording',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.021', '2026-12-05', null, 6),
  ('tx.oma.minutes_public', 'Minutes and recordings are public', 'legal requirement', 'Tex. Gov''t Code §551.022', 'VERIFIED',
   'Minutes and recordings of an open meeting are public records, available for inspection and copying on request.', 'Every open meeting', 'Board Services', 'after each meeting', null,
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.022', '2026-12-05', null, 7),
  ('tx.oma.close_procedure', 'Before a closed meeting', 'legal requirement', 'Tex. Gov''t Code §551.101', 'VERIFIED',
   'First convene in an open meeting for which notice was given. The presiding officer publicly announces that a closed meeting will be held and identifies the section or sections of the chapter under which it is held.', 'Every closed meeting', 'Presiding officer', 'on an event', 'The section named, in the record',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.101', '2026-12-05', 'Which section allows a given subject to be closed is a legal judgment. K12 Stack asks a person to name the section and does not choose one.', 8),
  ('tx.oma.final_action_open', 'Final action in open meeting', 'legal requirement', 'Tex. Gov''t Code §551.102', 'VERIFIED',
   'A final action, decision or vote on a matter deliberated in a closed meeting may only be made in an open meeting held in compliance with the notice provisions.', 'Matters deliberated in closed meeting', 'Board', 'on an event', 'The vote, recorded in the open meeting',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.102', '2026-12-05', null, 9),
  ('tx.oma.closed_record', 'Record of a closed meeting', 'legal requirement', 'Tex. Gov''t Code §551.103', 'VERIFIED',
   'Keep a certified agenda or make a recording of the proceedings of each closed meeting, except a private consultation with the attorney permitted under the chapter.', 'Every closed meeting', 'Presiding officer', 'on an event', 'The certified agenda or recording, sealed',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.103', '2026-12-05', 'Subsection (a) was read. What a certified agenda must contain was not read.', 10),
  ('tx.oma.closed_keep', 'Keep the closed-meeting record two years', 'legal requirement', 'Tex. Gov''t Code §551.104', 'VERIFIED',
   'Preserve the certified agenda or recording of a closed meeting for at least two years after the meeting, and while any action involving the meeting is pending.', 'Every closed meeting', 'Board Services', 'on an event', 'The sealed record and its kept-until date',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.104', '2026-12-05', 'Subsection (a) was read. Who may see the record, and when, was not read: treat it as restricted until counsel says otherwise.', 11),
  ('tx.oma.broadcast', 'Archived recording online', 'legal requirement', 'Tex. Gov''t Code §551.128', 'VERIFIED',
   'An elected school board of a district with a student enrollment of 10,000 or more makes an archived video and audio recording of its meetings available on the Internet not later than seven days after the recording was made, and keeps it online for not less than two years.', 'Districts with 10,000 or more students', 'Board Services', 'after each meeting', 'The link and the date it went online',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.128', '2026-12-05', 'The enrollment threshold, the seven days and the two years were read. Exactly which meetings must be recorded was not read: confirm before relying on it.', 12),
  ('tx.oma.training', 'Open meetings training for trustees', 'legal requirement', 'Tex. Gov''t Code §551.005', 'VERIFIED',
   'Each member completes a course of one to two hours on the chapter not later than the 90th day after taking the oath of office. The body keeps the record of completion available for public inspection.', 'Each trustee', 'Board Services', 'once per term', 'The certificate of completion',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.005', '2026-12-05', null, 13),
  ('tx.oma.public_testimony', 'Public comment on agenda items', 'legal requirement', 'Tex. Gov''t Code §551.007', 'VERIFIED',
   'Allow each member of the public who wishes to address the Board on an agenda item to do so before or during the Board''s consideration of the item. The Board may adopt reasonable rules, including time limits.', 'Every open meeting', 'Presiding officer', 'each meeting', 'The public comment section of the agenda',
   'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.551.htm#551.007', '2026-12-05', null, 14);
-- Known obligations whose sources have NOT been read. No citation, no period, no computed date: the district dates each itself.
insert into governance_requirements (key, title, kind, status, requires, responsible, recurrence, note, sort)
select 'tx.unread.' || k, t, 'legal requirement', 'LEGAL REVIEW REQUIRED', r, who, rec,
       'UNVERIFIED — LEGAL REVIEW REQUIRED. The governing law has not been read for K12 Stack. The district sets the date and confirms the requirement with counsel.', 100 + n
  from (values
    (1, 'budget_hearing', 'Public hearing on the budget and proposed tax rate', 'Hold the public meeting on the proposed budget and give the notice the law requires.', 'Finance', 'yearly'),
    (2, 'budget_adoption', 'Budget adoption', 'Adopt the budget for the fiscal year.', 'Finance', 'yearly'),
    (3, 'tax_rate', 'Tax rate adoption', 'Adopt the tax rate, with the notices and votes the law requires.', 'Finance', 'yearly'),
    (4, 'annual_audit', 'Annual financial audit presented to the Board', 'Present and act on the annual financial audit report.', 'Finance', 'yearly'),
    (5, 'investment_policy', 'Investment policy review', 'Review the investment policy and strategies and record the review.', 'Finance', 'yearly'),
    (6, 'investment_training', 'Investment officer designation and training', 'Designate investment officers and track their training.', 'Finance', 'yearly'),
    (7, 'supt_evaluation', 'Superintendent evaluation', 'Complete the superintendent''s evaluation.', 'Board', 'yearly'),
    (8, 'trustee_training', 'Trustee continuing education', 'Track each trustee''s required training and report it as required.', 'Board Services', 'yearly'),
    (9, 'improvement_plan', 'District improvement plan', 'Review and approve the district improvement plan.', 'Academics', 'yearly'),
    (10, 'conflict_disclosure', 'Conflict of interest disclosures', 'Collect and file the disclosures trustees and vendors must make.', 'Board Services', 'on an event'),
    (11, 'minutes_online', 'Posting approved minutes online', 'Post approved minutes online within the period the law sets.', 'Board Services', 'after each meeting'),
    (12, 'purchasing_approval', 'Board approval of purchases and contracts', 'Bring purchases and contracts to the Board as law and local policy require. The dollar threshold K12 Stack uses is the district''s own Board approval threshold setting.', 'Purchasing', 'on an event')
  ) v(n, k, t, r, who, rec);
alter table governance_requirements enable row level security;
create policy read_all on governance_requirements for select to authenticated using (true);
grant select on governance_requirements to authenticated;

-- ------------------------------------------------------------------ district tables
create table board_meetings (
  id uuid primary key default gen_random_uuid(),
  kind text not null default 'Regular' check (kind in ('Regular', 'Special', 'Workshop', 'Public hearing', 'Emergency')),
  meeting_date date not null, starts_at time, place text,
  status text not null default 'Planned' check (status in ('Planned', 'Posted', 'Held', 'Cancelled')),
  emergency_reason text, version int not null default 0,
  published_by uuid references people(id), published_at timestamptz,
  bulletin_posted_at timestamptz, bulletin_posted_by uuid references people(id),
  website_posted_at timestamptz, website_posted_by uuid references people(id),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table agenda_sections (
  id uuid primary key default gen_random_uuid(),
  meeting uuid not null references board_meetings(id) on delete cascade,
  kind text not null check (kind in ('opening', 'public comment', 'public hearing', 'consent', 'action', 'discussion', 'information', 'closed', 'closing')),
  title text not null, position int not null default 0,
  closed_under text                               -- the section or sections a person names for a closed section (551.101)
);
create table agenda_items (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  action_type text not null default 'approval' check (action_type in ('approval', 'consent', 'discussion', 'information', 'acknowledgment', 'closed')),
  department text, requested_by uuid references people(id),
  summary text, background text, recommendation text,
  amount numeric check (amount is null or amount >= 0), funding_source text, procurement_method text, policy_refs text,
  needs_legal_review boolean not null default false, legal_reviewed_by uuid references people(id), legal_reviewed_at timestamptz, legal_note text,
  exec_reviewed_by uuid references people(id), exec_reviewed_at timestamptz,
  meeting uuid references board_meetings(id), section uuid references agenda_sections(id) on delete set null, position int not null default 0,
  status text not null default 'Proposed' check (status in ('Proposed', 'In preparation', 'Ready', 'Withdrawn')),
  source_kind text, source_ref text, source_event bigint references events(id), basis text,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table agenda_item_documents (
  id uuid primary key default gen_random_uuid(),
  item uuid not null references agenda_items(id) on delete cascade, document uuid not null references documents(id), added_by uuid references people(id), added_at timestamptz not null default now()
);
-- What was published, as words: each version of an agenda is kept exactly as it read when a person published it.
create table agenda_versions (
  id uuid primary key default gen_random_uuid(),
  meeting uuid not null references board_meetings(id) on delete cascade, version int not null, body text not null, note text,
  published_by uuid references people(id), published_at timestamptz not null default now()
);
create table governance_obligations (
  id uuid primary key default gen_random_uuid(),
  requirement text references governance_requirements(key),
  title text not null, category text not null default 'Other',
  due_on date, responsible uuid references people(id), department text,
  target_meeting uuid references board_meetings(id), item uuid references agenda_items(id),
  status text not null default 'Planned' check (status in ('Planned', 'In preparation', 'Ready', 'Done', 'Not needed')),
  repeats_months int check (repeats_months between 1 and 60), note text, evidence uuid references documents(id),
  done_by uuid references people(id), done_at timestamptz,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table governance_non_business_days (id uuid primary key default gen_random_uuid(), day date not null, label text not null);
select _org_table(t) from unnest(array['board_meetings', 'agenda_sections', 'agenda_items', 'agenda_item_documents', 'agenda_versions', 'governance_obligations', 'governance_non_business_days']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['board_meetings', 'agenda_items', 'agenda_versions', 'governance_obligations']::regclass[]) t;
create unique index agenda_items_source on agenda_items (org_id, source_kind, source_ref) where source_ref is not null;
create unique index agenda_versions_one on agenda_versions (org_id, meeting, version);
create unique index agenda_item_documents_one on agenda_item_documents (org_id, item, document);
create unique index governance_non_business_days_one on governance_non_business_days (org_id, day);
create index on agenda_items (meeting); create index on governance_obligations (due_on);
revoke select on board_meetings, agenda_sections, agenda_items, agenda_item_documents, agenda_versions, governance_obligations, governance_non_business_days from authenticated;

-- ------------------------------------------------------------------ rules
create or replace function _gov_can(p_action text) returns boolean language sql stable security definer set search_path = public as $$
  select check_authority(current_person_id(), p_action, 'board_services') is null
$$;
create or replace function _gov_business_day(p_day date) returns boolean language sql stable security definer set search_path = public as $$
  select extract(isodow from p_day) < 6 and not exists (select 1 from governance_non_business_days where day = p_day)
$$;
-- The last day on which posting leaves the notice up for three full business days before the meeting date (551.043(a)).
-- For a Thursday meeting the three days are Monday, Tuesday and Wednesday, so this answers the Friday before.
create or replace function _gov_post_by(p_meeting_date date) returns date language plpgsql stable security definer set search_path = public as $$
declare d date := p_meeting_date; n int := 0;
begin
  while n < 3 loop d := d - 1; if _gov_business_day(d) then n := n + 1; end if; end loop;   -- d is now the first of the three business days
  loop d := d - 1; exit when _gov_business_day(d); end loop;                                  -- the business day before it
  return d;
end $$;

-- Is an item ready? Each check is a rule with a reason. No model is asked.
create or replace function _gov_readiness(p_item uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with i as (select * from agenda_items where id = p_item),
       act as (select action_type in ('approval', 'consent') a from i),
       checks as (
         select 1 n, 'The title says what the item is' ok, null::text miss from i where length(trim(title)) >= 8
         union all select 1, null, 'Give the item a title that says what it is' from i where length(trim(title)) < 8
         union all select 2, case when coalesce(trim(i.summary), '') <> '' then 'It has a summary' end, case when coalesce(trim(i.summary), '') = '' then 'Add a short summary' end from i
         union all select 3, case when coalesce(trim(i.recommendation), '') <> '' then 'The requested action is stated' end, case when coalesce(trim(i.recommendation), '') = '' then 'State the action the Board is asked to take' end from i, act where act.a
         union all select 4, case when coalesce(trim(i.funding_source), '') <> '' then 'The funding source is named' end, case when coalesce(trim(i.funding_source), '') = '' then 'Name the funding source' end from i where coalesce(i.amount, 0) > 0
         union all select 5, case when coalesce(trim(i.procurement_method), '') <> '' then 'The procurement method is documented' end, case when coalesce(trim(i.procurement_method), '') = '' then 'Document the procurement method' end from i, act where act.a and coalesce(i.amount, 0) > 0
         union all select 6, case when exists (select 1 from agenda_item_documents d where d.item = i.id) then 'Supporting documents are attached' end,
                             case when not exists (select 1 from agenda_item_documents d where d.item = i.id) then 'Attach the supporting documents' end from i, act where act.a
         union all select 7, case when i.legal_reviewed_at is not null then 'Legal review is recorded' end, case when i.legal_reviewed_at is null then 'Awaiting legal review' end from i where i.needs_legal_review
         union all select 8, case when i.exec_reviewed_at is not null then 'Executive review is recorded' end, case when i.exec_reviewed_at is null then 'Awaiting executive review' end from i, act
                           where act.a and coalesce((_setting('governance_exec_review_required') #>> '{}')::boolean, true)
         union all select 9, case when i.meeting is not null then 'It is assigned to a meeting' end, case when i.meeting is null then 'Assign it to a meeting' end from i
         union all select 10, case when coalesce(trim(i.department), '') <> '' then 'A department owns it' end, case when coalesce(trim(i.department), '') = '' then 'Name the department that owns it' end from i)
  select jsonb_build_object('score', case when count(*) = 0 then 0 else round(100.0 * count(ok) / count(*)) end, 'checks', count(*), 'passed', count(ok),
           'missing', coalesce(jsonb_agg(miss order by n) filter (where miss is not null), '[]'), 'met', coalesce(jsonb_agg(ok order by n) filter (where ok is not null), '[]')) from checks
$$;
revoke all on function _gov_business_day(date), _gov_post_by(date), _gov_readiness(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ meetings
create or replace function save_board_meeting(p_id uuid, p_kind text, p_date date, p_starts_at time default null, p_place text default null, p_emergency_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.agenda.build', 'board_services'); id_ uuid; m board_meetings;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_date is null or p_kind not in ('Regular', 'Special', 'Workshop', 'Public hearing', 'Emergency') then return refuse('governance.agenda.build', 'A meeting needs a date and a kind.'); end if;
  if p_kind = 'Emergency' and length(coalesce(trim(p_emergency_reason), '')) < 10 then return refuse('governance.agenda.build', 'An emergency meeting needs the emergency stated (Tex. Gov''t Code §551.045).'); end if;
  if p_id is null then
    insert into board_meetings (kind, meeting_date, starts_at, place, emergency_reason, created_by)
      values (p_kind, p_date, p_starts_at, coalesce(nullif(trim(p_place), ''), _setting('governance_default_place') #>> '{}'), nullif(trim(p_emergency_reason), ''), current_person_id()) returning id into id_;
    insert into agenda_sections (meeting, kind, title, position) values
      (id_, 'opening', 'Call to order', 1), (id_, 'public comment', 'Public comment', 2), (id_, 'consent', 'Consent agenda', 3), (id_, 'action', 'Action items', 4),
      (id_, 'discussion', 'Discussion items', 5), (id_, 'information', 'Information and reports', 6), (id_, 'closing', 'Adjournment', 9);
  else
    select * into m from board_meetings where id = p_id;
    if not found then return refuse('governance.agenda.build', 'No such meeting.'); end if;
    if m.status in ('Posted', 'Held') and (m.meeting_date <> p_date or m.starts_at is distinct from p_starts_at or m.place is distinct from nullif(trim(p_place), '')) then
      return refuse('governance.agenda.build', 'This meeting''s notice is posted. Changing the date, hour or place needs the agenda reopened and a new notice.'); end if;
    update board_meetings set kind = p_kind, meeting_date = p_date, starts_at = p_starts_at, place = nullif(trim(p_place), ''), emergency_reason = nullif(trim(p_emergency_reason), '') where id = p_id;
    id_ := p_id;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function save_agenda_section(p_meeting uuid, p_kind text, p_title text, p_closed_under text default null, p_id uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.agenda.build', 'board_services'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if (select status from board_meetings where id = p_meeting) is distinct from 'Planned' then return refuse('governance.agenda.build', 'Sections can change only while the agenda is being built.'); end if;
  if p_kind not in ('opening', 'public comment', 'public hearing', 'consent', 'action', 'discussion', 'information', 'closed', 'closing') or coalesce(trim(p_title), '') = '' then
    return refuse('governance.agenda.build', 'A section needs a kind and a title.'); end if;
  if p_id is null then
    insert into agenda_sections (meeting, kind, title, closed_under, position) values (p_meeting, p_kind, trim(p_title), nullif(trim(p_closed_under), ''),
      case when p_kind = 'closed' then 7 when p_kind = 'public hearing' then 2 else 6 end) returning id into id_;
  else
    update agenda_sections set title = trim(p_title), closed_under = nullif(trim(p_closed_under), '') where id = p_id and meeting = p_meeting returning id into id_;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

-- ------------------------------------------------------------------ agenda items
-- p_fields: title, action_type, department, summary, background, recommendation, amount, funding_source,
-- procurement_method, policy_refs, needs_legal_review. Only the keys sent are changed.
create or replace function save_agenda_item(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.item.prepare', 'board_services'); f jsonb := coalesce(p_fields, '{}'); id_ uuid; i agenda_items;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if f ? 'action_type' and f ->> 'action_type' not in ('approval', 'consent', 'discussion', 'information', 'acknowledgment', 'closed') then
    return refuse('governance.item.prepare', 'An item is for approval, consent, discussion, information, acknowledgment or closed session.'); end if;
  if p_id is null then
    if length(coalesce(trim(f ->> 'title'), '')) < 3 then return refuse('governance.item.prepare', 'An item needs a title.'); end if;
    insert into agenda_items (title, action_type, created_by, requested_by, status) values (trim(f ->> 'title'), coalesce(f ->> 'action_type', 'approval'), current_person_id(), current_person_id(), 'In preparation') returning id into id_;
  else
    select * into i from agenda_items where id = p_id;
    if not found then return refuse('governance.item.prepare', 'No such item.'); end if;
    if exists (select 1 from board_meetings m where m.id = i.meeting and m.status in ('Posted', 'Held')) then
      return refuse('governance.item.prepare', 'This item is on a posted agenda. Reopen the agenda to change it.'); end if;
    id_ := p_id;
  end if;
  update agenda_items set
    title = coalesce(nullif(trim(f ->> 'title'), ''), title), action_type = coalesce(f ->> 'action_type', action_type),
    department = case when f ? 'department' then nullif(trim(f ->> 'department'), '') else department end,
    summary = case when f ? 'summary' then nullif(trim(f ->> 'summary'), '') else summary end,
    background = case when f ? 'background' then nullif(trim(f ->> 'background'), '') else background end,
    recommendation = case when f ? 'recommendation' then nullif(trim(f ->> 'recommendation'), '') else recommendation end,
    amount = case when f ? 'amount' then nullif(f ->> 'amount', '')::numeric else amount end,
    funding_source = case when f ? 'funding_source' then nullif(trim(f ->> 'funding_source'), '') else funding_source end,
    procurement_method = case when f ? 'procurement_method' then nullif(trim(f ->> 'procurement_method'), '') else procurement_method end,
    policy_refs = case when f ? 'policy_refs' then nullif(trim(f ->> 'policy_refs'), '') else policy_refs end,
    needs_legal_review = case when f ? 'needs_legal_review' then (f ->> 'needs_legal_review')::boolean else needs_legal_review end,
    -- a change after review means the review was of something else
    legal_reviewed_at = case when legal_reviewed_at is not null and (f ? 'recommendation' or f ? 'amount' or f ? 'summary') then null else legal_reviewed_at end,
    legal_reviewed_by = case when legal_reviewed_at is not null and (f ? 'recommendation' or f ? 'amount' or f ? 'summary') then null else legal_reviewed_by end,
    exec_reviewed_at = case when exec_reviewed_at is not null and (f ? 'recommendation' or f ? 'amount') then null else exec_reviewed_at end,
    exec_reviewed_by = case when exec_reviewed_at is not null and (f ? 'recommendation' or f ? 'amount') then null else exec_reviewed_by end,
    status = case when status = 'Ready' then 'In preparation' when status = 'Proposed' then 'In preparation' else status end, updated_at = now()
  where id = id_;
  return a || jsonb_build_object('id', id_, 'readiness', _gov_readiness(id_));
exception when invalid_text_representation then
  return jsonb_build_object('allowed', false, 'reason', 'The amount must be a number.');
end $$;

create or replace function attach_item_document(p_item uuid, p_document uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.item.prepare', 'board_services');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from agenda_items where id = p_item) or not exists (select 1 from documents where id = p_document) then return refuse('governance.item.prepare', 'File the document first, then attach it to an item.'); end if;
  insert into agenda_item_documents (item, document, added_by) values (p_item, p_document, current_person_id()) on conflict do nothing;
  return a || jsonb_build_object('readiness', _gov_readiness(p_item));
end $$;

-- A person records that a review is complete. No one reviews an item they drafted.
create or replace function record_item_review(p_item uuid, p_kind text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare i agenda_items; a jsonb; act text := case p_kind when 'legal' then 'governance.item.legal_review' when 'executive' then 'governance.item.exec_review' end;
begin
  if act is null then return jsonb_build_object('allowed', false, 'reason', 'A review is legal or executive.'); end if;
  select * into i from agenda_items where id = p_item;
  if not found then return refuse(act, 'No such item.'); end if;
  a := authorize(act, 'board_services', null, array[i.created_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind = 'legal' then
    if length(coalesce(trim(p_note), '')) < 5 then return refuse(act, 'Say who reviewed it and what they concluded. K12 Stack records the review; it does not perform one.'); end if;
    update agenda_items set legal_reviewed_by = current_person_id(), legal_reviewed_at = now(), legal_note = trim(p_note), updated_at = now() where id = p_item;
  else
    update agenda_items set exec_reviewed_by = current_person_id(), exec_reviewed_at = now(), updated_at = now() where id = p_item;
  end if;
  return a || jsonb_build_object('readiness', _gov_readiness(p_item));
end $$;

create or replace function mark_item_ready(p_item uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.item.prepare', 'board_services'); r jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  r := _gov_readiness(p_item);
  if (r ->> 'score')::int < 100 then return refuse('governance.item.prepare', 'Not ready yet: ' || (select string_agg(x, '; ') from jsonb_array_elements_text(r -> 'missing') x) || '.'); end if;
  update agenda_items set status = 'Ready', updated_at = now() where id = p_item and status <> 'Withdrawn';
  return a;
end $$;

create or replace function withdraw_agenda_item(p_item uuid, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.agenda.build', 'board_services');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(coalesce(trim(p_note), '')) < 5 then return refuse('governance.agenda.build', 'Say why the item does not need the Board, or is withdrawn.'); end if;
  if exists (select 1 from agenda_items i join board_meetings m on m.id = i.meeting where i.id = p_item and m.status in ('Posted', 'Held')) then
    return refuse('governance.agenda.build', 'This item is on a posted agenda. Reopen the agenda first.'); end if;
  update agenda_items set status = 'Withdrawn', meeting = null, section = null, background = concat_ws(E'\n', background, 'Withdrawn: ' || trim(p_note)), updated_at = now() where id = p_item;
  if not found then return refuse('governance.agenda.build', 'No such item.'); end if;
  return a;
end $$;

-- Put an item on a meeting, in a section, at a place in the order. Null meeting takes it back off.
create or replace function place_agenda_item(p_item uuid, p_meeting uuid, p_section uuid default null, p_position int default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.agenda.build', 'board_services'); i agenda_items; sec agenda_sections; pos int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into i from agenda_items where id = p_item;
  if not found or i.status = 'Withdrawn' then return refuse('governance.agenda.build', 'No such item.'); end if;
  if exists (select 1 from board_meetings m where m.id in (i.meeting, p_meeting) and m.status in ('Posted', 'Held')) then
    return refuse('governance.agenda.build', 'That agenda is posted. Reopen it to change what is on it; a changed agenda needs a new notice.'); end if;
  if p_meeting is null then
    update agenda_items set meeting = null, section = null, position = 0, status = case when status = 'Ready' then 'In preparation' else status end, updated_at = now() where id = p_item;
    return a;
  end if;
  if p_section is not null then select * into sec from agenda_sections where id = p_section and meeting = p_meeting; end if;
  if sec.id is null then
    select * into sec from agenda_sections where meeting = p_meeting and kind = case i.action_type when 'approval' then 'action' when 'acknowledgment' then 'information' else i.action_type end order by position limit 1;
  end if;
  if sec.id is null then return refuse('governance.agenda.build', 'That meeting has no section for this kind of item. Add the section first.'); end if;
  -- an item asking for a vote cannot sit in a closed section: final action is taken in open meeting (551.102)
  if sec.kind = 'closed' and i.action_type in ('approval', 'consent') then
    return refuse('governance.agenda.build', 'An item asking for a vote can''t be placed in a closed section. A final action, decision or vote is made in open meeting (Tex. Gov''t Code §551.102).'); end if;
  pos := coalesce(p_position, (select coalesce(max(position), 0) + 1 from agenda_items where section = sec.id and id <> p_item));
  update agenda_items set position = position + 1 where section = sec.id and position >= pos and id <> p_item;
  update agenda_items set meeting = p_meeting, section = sec.id, position = pos, status = case when status = 'Proposed' then 'In preparation' else status end, updated_at = now() where id = p_item;
  return a || jsonb_build_object('section', sec.title, 'readiness', _gov_readiness(p_item));
end $$;

-- ------------------------------------------------------------------ publishing: a person, never a schedule
create or replace function _gov_agenda_text(p_meeting uuid) returns text language sql stable security definer set search_path = public as $$
  select format(E'%s meeting of the Board of Trustees\n%s%s\n%s\n\n', m.kind, to_char(m.meeting_date, 'FMDay, FMMonth FMDD, YYYY'), coalesce(' at ' || to_char(m.starts_at, 'FMHH12:MI AM'), ''), coalesce(m.place, ''))
      || coalesce((select string_agg(format(E'%s. %s%s\n%s', row_number, s.title, case when s.kind = 'closed' and s.closed_under is not null then ' (closed under ' || s.closed_under || ')' else '' end,
            coalesce((select string_agg(format('   %s. %s%s', chr(64 + (rn::int)), i.title, case when i.action_type in ('approval', 'consent') and i.recommendation is not null then E'\n      ' || i.recommendation else '' end), E'\n' order by rn)
                        from (select x.*, row_number() over (order by x.position, x.created_at) rn from agenda_items x where x.section = s.id and x.status <> 'Withdrawn') i), '')), E'\n' order by row_number)
          from (select s.*, row_number() over (order by s.position, s.title) from agenda_sections s where s.meeting = m.id) s), '')
    from board_meetings m where m.id = p_meeting
$$;
revoke all on function _gov_agenda_text(uuid) from public, anon, authenticated;

-- What stands between this agenda and publishing it. Each line is a rule with its source.
create or replace function _gov_publish_blockers(p_meeting uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with m as (select * from board_meetings where id = p_meeting),
       it as (select i.*, _gov_readiness(i.id) r from agenda_items i where i.meeting = p_meeting and i.status <> 'Withdrawn')
  select coalesce(jsonb_agg(b order by n) filter (where b is not null), '[]') from (
    select 1 n, 'The notice must state the date, hour and place of the meeting (Tex. Gov''t Code §551.041). Set the hour and the place.' b from m where starts_at is null or coalesce(trim(place), '') = ''
    union all select 2, 'The notice must state the subject of the meeting (Tex. Gov''t Code §551.041). The agenda has no items.' from m where not exists (select 1 from it)
    union all select 3, format('"%s" is not ready: %s.', it.title, (select string_agg(x, '; ') from jsonb_array_elements_text(it.r -> 'missing') x)) from it where (it.r ->> 'score')::int < 100
    union all select 4, format('Closed section "%s" does not name the section of chapter 551 it is held under. The presiding officer must identify it (Tex. Gov''t Code §551.101).', s.title)
                from agenda_sections s where s.meeting = p_meeting and s.kind = 'closed' and coalesce(trim(s.closed_under), '') = ''
    union all select 5, format('It is past %s, the last day that leaves the notice up for three business days before the meeting (Tex. Gov''t Code §551.043). Move the meeting, or ask counsel whether an emergency meeting applies.', to_char(_gov_post_by(m.meeting_date), 'FMDay, FMMonth FMDD'))
                from m where m.kind <> 'Emergency' and current_date > _gov_post_by(m.meeting_date)
    union all select 6, 'An open meeting''s agenda needs a public comment section: the public may address the Board on agenda items (Tex. Gov''t Code §551.007).'
                from m where not exists (select 1 from agenda_sections s where s.meeting = p_meeting and s.kind = 'public comment')) q
$$;
revoke all on function _gov_publish_blockers(uuid) from public, anon, authenticated;

create or replace function publish_agenda(p_meeting uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.agenda.publish', 'board_services'); m board_meetings; b jsonb; v int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into m from board_meetings where id = p_meeting;
  if not found then return refuse('governance.agenda.publish', 'No such meeting.'); end if;
  if m.status <> 'Planned' then return refuse('governance.agenda.publish', format('This agenda is already %s.', lower(m.status))); end if;
  b := _gov_publish_blockers(p_meeting);
  if jsonb_array_length(b) > 0 then
    perform write_audit('governance.agenda.publish', 'Denied', format('%s blocker(s) on the %s meeting', jsonb_array_length(b), m.meeting_date));
    return jsonb_build_object('allowed', false, 'reason', 'This agenda can''t be published yet.', 'blockers', b);
  end if;
  v := m.version + 1;
  insert into agenda_versions (meeting, version, body, note, published_by) values (p_meeting, v, _gov_agenda_text(p_meeting), nullif(trim(p_note), ''), current_person_id());
  update board_meetings set status = 'Posted', version = v, published_by = current_person_id(), published_at = now() where id = p_meeting;
  perform _publish('governance.agenda.published', jsonb_build_object('meeting', p_meeting, 'date', m.meeting_date, 'version', v), null);
  return a || jsonb_build_object('version', v, 'next', 'Post the notice on the bulletin board in the central administrative office, and on the website if required, then confirm each here.');
end $$;

-- Reopen a posted agenda to change it. The earlier version stays on the record, and the posting confirmations are cleared.
create or replace function reopen_agenda(p_meeting uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.agenda.publish', 'board_services');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(coalesce(trim(p_reason), '')) < 10 then return refuse('governance.agenda.publish', 'Say why the posted agenda is being changed.'); end if;
  update board_meetings set status = 'Planned', bulletin_posted_at = null, bulletin_posted_by = null, website_posted_at = null, website_posted_by = null where id = p_meeting and status = 'Posted';
  if not found then return refuse('governance.agenda.publish', 'Only a posted agenda can be reopened.'); end if;
  perform _publish('governance.agenda.reopened', jsonb_build_object('meeting', p_meeting, 'reason', trim(p_reason)), null);
  return a || jsonb_build_object('note', 'A changed agenda needs a new notice. The three business days are counted again from the new posting.');
end $$;

-- A person confirms the notice is physically up, or online. K12 Stack cannot see a bulletin board.
create or replace function confirm_posting(p_meeting uuid, p_where text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.agenda.build', 'board_services');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_where not in ('bulletin', 'website') then return refuse('governance.agenda.build', 'Confirm the bulletin board or the website.'); end if;
  if (select status from board_meetings where id = p_meeting) is distinct from 'Posted' then return refuse('governance.agenda.build', 'Publish the agenda first.'); end if;
  if p_where = 'bulletin' then update board_meetings set bulletin_posted_at = now(), bulletin_posted_by = current_person_id() where id = p_meeting;
  else update board_meetings set website_posted_at = now(), website_posted_by = current_person_id() where id = p_meeting; end if;
  return a;
end $$;

-- ------------------------------------------------------------------ obligations and the calendar
create or replace function save_obligation(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.item.prepare', 'board_services'); f jsonb := coalesce(p_fields, '{}'); id_ uuid; o governance_obligations; nxt uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if f ? 'status' and f ->> 'status' not in ('Planned', 'In preparation', 'Ready', 'Done', 'Not needed') then return refuse('governance.item.prepare', 'That is not a status.'); end if;
  if f ? 'requirement' and nullif(f ->> 'requirement', '') is not null and not exists (select 1 from governance_requirements where key = f ->> 'requirement') then return refuse('governance.item.prepare', 'No such requirement.'); end if;
  if p_id is null then
    if length(coalesce(trim(f ->> 'title'), '')) < 3 then return refuse('governance.item.prepare', 'An obligation needs a title.'); end if;
    insert into governance_obligations (title, created_by) values (trim(f ->> 'title'), current_person_id()) returning id into id_;
  else
    id_ := p_id;
    if not exists (select 1 from governance_obligations where id = id_) then return refuse('governance.item.prepare', 'No such obligation.'); end if;
  end if;
  update governance_obligations set
    title = coalesce(nullif(trim(f ->> 'title'), ''), title), category = coalesce(nullif(trim(f ->> 'category'), ''), category),
    requirement = case when f ? 'requirement' then nullif(f ->> 'requirement', '') else requirement end,
    due_on = case when f ? 'due_on' then nullif(f ->> 'due_on', '')::date else due_on end,
    responsible = case when f ? 'responsible' then nullif(f ->> 'responsible', '')::uuid else responsible end,
    department = case when f ? 'department' then nullif(trim(f ->> 'department'), '') else department end,
    target_meeting = case when f ? 'target_meeting' then nullif(f ->> 'target_meeting', '')::uuid else target_meeting end,
    repeats_months = case when f ? 'repeats_months' then nullif(f ->> 'repeats_months', '')::int else repeats_months end,
    note = case when f ? 'note' then nullif(trim(f ->> 'note'), '') else note end,
    status = coalesce(f ->> 'status', status),
    done_by = case when f ->> 'status' = 'Done' then current_person_id() else done_by end, done_at = case when f ->> 'status' = 'Done' then now() else done_at end
  where id = id_ returning * into o;
  -- a recurring obligation that is done plans its next occurrence, unowned work is never silently dropped
  if f ->> 'status' = 'Done' and o.repeats_months is not null and o.due_on is not null
     and not exists (select 1 from governance_obligations x where x.title = o.title and x.due_on = (o.due_on + make_interval(months => o.repeats_months))::date) then
    insert into governance_obligations (requirement, title, category, due_on, responsible, department, repeats_months, note, created_by)
      values (o.requirement, o.title, o.category, (o.due_on + make_interval(months => o.repeats_months))::date, o.responsible, o.department, o.repeats_months, o.note, current_person_id()) returning id into nxt;
  end if;
  return a || jsonb_build_object('id', id_, 'next', nxt);
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
  return jsonb_build_object('allowed', false, 'reason', 'One of the dates or ids can''t be read.');
end $$;

create or replace function save_non_business_day(p_day date, p_label text, p_remove boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.setup', 'board_services');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_remove then delete from governance_non_business_days where day = p_day; return a; end if;
  if p_day is null or coalesce(trim(p_label), '') = '' then return refuse('governance.setup', 'A day and what it is.'); end if;
  insert into governance_non_business_days (day, label) values (p_day, trim(p_label)) on conflict (org_id, day) do update set label = excluded.label;
  return a;
end $$;

-- ------------------------------------------------------------------ the pipeline: events from other stacks
-- Each handler reads only the event it was given. It decides by rule whether the Board may be needed, and if so
-- proposes one item, on no agenda, with the reason. A person decides what happens next.
create or replace function _gov_propose(p_event bigint, p_kind text, p_ref text, p_title text, p_action text, p_dept text, p_amount numeric, p_basis text, p_recommendation text) returns uuid
language plpgsql security definer set search_path = public as $$
declare id_ uuid;
begin
  insert into agenda_items (title, action_type, department, amount, recommendation, status, source_kind, source_ref, source_event, basis)
    values (p_title, p_action, p_dept, p_amount, p_recommendation, 'Proposed', p_kind, p_ref, p_event, p_basis)
  on conflict (org_id, source_kind, source_ref) where source_ref is not null do nothing returning id into id_;
  if id_ is not null then perform _publish('governance.item.proposed', jsonb_build_object('item', id_, 'source', p_kind, 'ref', p_ref), p_event); end if;
  return id_;
end $$;
revoke all on function _gov_propose(bigint, text, text, text, text, text, numeric, text, text) from public, anon, authenticated;

create or replace function governance_on_change_order(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb;
begin
  select payload into e from events where id = p_event;
  if e ->> 'status' <> 'Needs board approval' then return; end if;      -- Capital Projects decided this by its own rule; most change orders never reach the Board
  perform _gov_propose(p_event, 'change_order', e ->> 'change_order', format('Change order %s on project %s', e ->> 'change_order', e ->> 'project'), 'approval', 'Construction and Capital Projects',
    (e ->> 'amount')::numeric, 'Capital Projects marked this change order "Needs board approval": it raises the Board-approved project budget.', 'Approve the change order as presented.');
end $$;
create or replace function governance_on_solicitation_awarded(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb; thr numeric := board_threshold();
begin
  select payload into e from events where id = p_event;
  if thr is null or (e ->> 'amount')::numeric < thr then return; end if;
  perform _gov_propose(p_event, 'solicitation', e ->> 'solicitation', format('Contract award: solicitation %s to %s', e ->> 'solicitation', e ->> 'vendor'), 'approval', 'Purchasing', (e ->> 'amount')::numeric,
    format('The award is $%s, at or above the district''s Board approval threshold of $%s.', to_char((e ->> 'amount')::numeric, 'FM999,999,999,990'), to_char(thr, 'FM999,999,999,990')), 'Approve the award as recommended.');
end $$;
create or replace function governance_on_requisition(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb; thr numeric := board_threshold();
begin
  select payload into e from events where id = p_event;
  if thr is null or (e ->> 'amount')::numeric < thr then return; end if;
  perform _gov_propose(p_event, 'requisition', e ->> 'requisition', format('Purchase %s', e ->> 'requisition'), 'approval', 'Purchasing', (e ->> 'amount')::numeric,
    format('The purchase is $%s, at or above the district''s Board approval threshold of $%s.', to_char((e ->> 'amount')::numeric, 'FM999,999,999,990'), to_char(thr, 'FM999,999,999,990')), 'Approve the purchase as presented.');
end $$;
create or replace function governance_on_budget_amended(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb;
begin
  select payload into e from events where id = p_event;
  if e ->> 'board_action' is not null or not coalesce((_setting('amendment_needs_board') #>> '{}')::boolean, false) then return; end if;
  perform _gov_propose(p_event, 'budget_amendment', e ->> 'amendment', format('Budget amendment for %s', e ->> 'fiscal_year'), 'approval', 'Finance', null,
    'The district''s setting says budget amendments need a Board action, and this one was recorded without one.', 'Approve the budget amendment as presented.');
end $$;
revoke all on function governance_on_change_order(bigint), governance_on_solicitation_awarded(bigint), governance_on_requisition(bigint), governance_on_budget_amended(bigint) from public, anon, authenticated;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('governance', 'capital.change_order.submitted', 'Propose a Board item when a change order needs Board approval', 'governance_on_change_order'),
  ('governance', 'procurement.solicitation.awarded', 'Propose a Board item when an award is at or above the Board threshold', 'governance_on_solicitation_awarded'),
  ('governance', 'procurement.requisition.submitted', 'Propose a Board item when a purchase is at or above the Board threshold', 'governance_on_requisition'),
  ('governance', 'finance.budget.amended', 'Propose a Board item when an amendment needs a Board action and has none', 'governance_on_budget_amended')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- ------------------------------------------------------------------ what the screens read
create or replace function _gov_item_json(i agenda_items) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', i.id, 'title', i.title, 'action_type', i.action_type, 'department', i.department, 'summary', i.summary, 'background', i.background, 'recommendation', i.recommendation,
    'amount', i.amount, 'funding_source', i.funding_source, 'procurement_method', i.procurement_method, 'policy_refs', i.policy_refs, 'status', i.status,
    'needs_legal_review', i.needs_legal_review, 'legal_reviewed', i.legal_reviewed_at is not null, 'legal_note', i.legal_note, 'exec_reviewed', i.exec_reviewed_at is not null,
    'meeting', i.meeting, 'meeting_date', (select meeting_date from board_meetings where id = i.meeting), 'section', i.section, 'position', i.position,
    'source_kind', i.source_kind, 'source_ref', i.source_ref, 'basis', i.basis, 'sample', i.sample, 'mine', i.created_by = current_person_id(),
    'documents', (select coalesce(jsonb_agg(jsonb_build_object('title', d.title) order by x.added_at), '[]') from agenda_item_documents x join documents d on d.id = x.document where x.item = i.id),
    'readiness', _gov_readiness(i.id))
$$;
revoke all on function _gov_item_json(agenda_items) from public, anon, authenticated;

create or replace function governance_command_center() returns jsonb language sql stable security definer set search_path = public as $$
  with nxt as (select * from board_meetings where status in ('Planned', 'Posted') and meeting_date >= current_date order by meeting_date limit 1),
       items as (select i.*, _gov_readiness(i.id) r from agenda_items i where i.status <> 'Withdrawn'),
       mine as (select * from items where meeting = (select id from nxt)),
       ob as (select * from governance_obligations where status not in ('Done', 'Not needed')),
       prep as (select _gov_prep.d from (select coalesce((_setting('governance_prep_days') #>> '{}')::int, 10) d) _gov_prep)
  select jsonb_build_object('allowed', true, 'can_build', _gov_can('governance.agenda.build'), 'can_prepare', _gov_can('governance.item.prepare'),
    'sample', exists (select 1 from agenda_items where sample) or exists (select 1 from governance_obligations where sample),
    'next_meeting', (select jsonb_build_object('id', n.id, 'kind', n.kind, 'date', n.meeting_date, 'starts_at', n.starts_at, 'place', n.place, 'status', n.status, 'days_away', n.meeting_date - current_date,
        'post_by', _gov_post_by(n.meeting_date), 'days_to_post', _gov_post_by(n.meeting_date) - current_date, 'bulletin_posted', n.bulletin_posted_at is not null, 'website_posted', n.website_posted_at is not null,
        'items', (select count(*) from mine), 'ready', (select count(*) from mine where (r ->> 'score')::int = 100),
        'awaiting_documents', (select count(*) from mine where r -> 'missing' ? 'Attach the supporting documents'),
        'awaiting_legal', (select count(*) from mine where r -> 'missing' ? 'Awaiting legal review'),
        'awaiting_executive', (select count(*) from mine where r -> 'missing' ? 'Awaiting executive review'),
        'awaiting_finance', (select count(*) from mine where r -> 'missing' ? 'Name the funding source' or r -> 'missing' ? 'Document the procurement method'),
        'blockers', _gov_publish_blockers(n.id)) from nxt n),
    'meetings', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'kind', m.kind, 'date', m.meeting_date, 'status', m.status, 'items', (select count(*) from items i where i.meeting = m.id)) order by m.meeting_date), '[]')
                   from board_meetings m where m.meeting_date between current_date - 45 and current_date + 180 and m.status <> 'Cancelled'),
    'pipeline', (select coalesce(jsonb_agg(_gov_item_json(i.*::agenda_items) order by i.created_at desc), '[]') from agenda_items i where i.status = 'Proposed' and i.meeting is null),
    'obligations', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'title', o.title, 'category', o.category, 'due_on', o.due_on, 'days', o.due_on - current_date, 'status', o.status, 'department', o.department,
                      'responsible', (select full_name from people where id = o.responsible), 'target_meeting', (select meeting_date from board_meetings where id = o.target_meeting), 'sample', o.sample,
                      'requirement_status', (select status from governance_requirements where key = o.requirement), 'authority', (select authority from governance_requirements where key = o.requirement)) order by o.due_on nulls last), '[]')
                      from ob o where o.due_on is null or o.due_on <= current_date + 180),
    'windows', (select jsonb_build_object('overdue', count(*) filter (where due_on < current_date), 'd30', count(*) filter (where due_on between current_date and current_date + 30),
                  'd60', count(*) filter (where due_on between current_date + 31 and current_date + 60), 'd90', count(*) filter (where due_on between current_date + 61 and current_date + 90),
                  'd180', count(*) filter (where due_on between current_date + 91 and current_date + 180), 'undated', count(*) filter (where due_on is null)) from ob),
    -- the attention list: each line is a rule that fired, with the record it fired on. Nothing here is a score from a model.
    'attention', (select coalesce(jsonb_agg(x order by (x ->> 'rank')::int, x ->> 'title'), '[]') from (
        select jsonb_build_object('rank', 1, 'kind', 'Notice', 'title', format('The agenda for %s is not published, and %s is the last day to post it', to_char(n.meeting_date, 'FMMonth FMDD'), to_char(_gov_post_by(n.meeting_date), 'FMDay, FMMonth FMDD')),
                 'why', 'The notice must be up for three business days before the meeting (Tex. Gov''t Code §551.043).', 'link', 'agendas?m=' || n.id) x
          from nxt n where n.status = 'Planned' and n.kind <> 'Emergency' and _gov_post_by(n.meeting_date) - current_date <= 5
        union all select jsonb_build_object('rank', 2, 'kind', 'Overdue', 'title', o.title || ' was due ' || to_char(o.due_on, 'FMMonth FMDD'), 'why', coalesce('Owner: ' || (select full_name from people where id = o.responsible), 'No one owns it.'), 'link', 'calendar')
          from ob o where o.due_on < current_date
        union all select jsonb_build_object('rank', 3, 'kind', 'No owner', 'title', o.title || ' has no owner', 'why', case when o.due_on is null then 'It has no date either.' else 'Due ' || to_char(o.due_on, 'FMMonth FMDD') || '.' end, 'link', 'calendar')
          from ob o where o.responsible is null and (o.due_on is null or o.due_on >= current_date)
        union all select jsonb_build_object('rank', 4, 'kind', 'Not ready', 'title', i.title, 'why', (select string_agg(m, '; ') from jsonb_array_elements_text(i.r -> 'missing') m) || '.', 'link', 'agendas?m=' || i.meeting)
          from mine i, nxt n, prep where (i.r ->> 'score')::int < 100 and n.meeting_date - current_date <= prep.d + 7
        union all select jsonb_build_object('rank', 5, 'kind', 'Pipeline', 'title', format('%s proposed item%s on no agenda yet', count(*), case when count(*) = 1 then ' is' else 's are' end),
                 'why', 'Each was proposed by a rule from another stack''s event. Place each on a meeting, or say why it is not for the Board.', 'link', 'agendas')
          from items i where i.status = 'Proposed' and i.meeting is null having count(*) > 0
        union all select jsonb_build_object('rank', 6, 'kind', 'Due soon', 'title', o.title || ' is due ' || to_char(o.due_on, 'FMMonth FMDD'), 'why', 'Status: ' || lower(o.status) || '.', 'link', 'calendar')
          from ob o where o.due_on between current_date and current_date + 21 and o.status = 'Planned' and o.responsible is not null) q),
    'requirements', (select jsonb_build_object('verified', count(*) filter (where status = 'VERIFIED'), 'for_review', count(*) filter (where status <> 'VERIFIED')) from governance_requirements))
   where _gov_can('governance.view')
$$;

create or replace function governance_agendas(p_meeting uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  with m as (select * from board_meetings where id = coalesce(p_meeting, (select id from board_meetings where status in ('Planned', 'Posted') and meeting_date >= current_date order by meeting_date limit 1)))
  select jsonb_build_object('allowed', true, 'can_build', _gov_can('governance.agenda.build'), 'can_prepare', _gov_can('governance.item.prepare'), 'can_publish', _gov_can('governance.agenda.publish'),
    'can_legal', _gov_can('governance.item.legal_review'), 'can_exec', _gov_can('governance.item.exec_review'),
    'meetings', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'kind', b.kind, 'date', b.meeting_date, 'status', b.status) order by b.meeting_date desc), '[]') from board_meetings b where b.status <> 'Cancelled'),
    'meeting', (select jsonb_build_object('id', m.id, 'kind', m.kind, 'date', m.meeting_date, 'starts_at', m.starts_at, 'place', m.place, 'status', m.status, 'version', m.version, 'emergency_reason', m.emergency_reason,
        'post_by', _gov_post_by(m.meeting_date), 'days_to_post', _gov_post_by(m.meeting_date) - current_date, 'published_at', m.published_at, 'published_by', (select full_name from people where id = m.published_by),
        'bulletin_posted_at', m.bulletin_posted_at, 'website_posted_at', m.website_posted_at, 'sample', m.sample,
        'blockers', case when m.status = 'Planned' then _gov_publish_blockers(m.id) else '[]'::jsonb end, 'preview', _gov_agenda_text(m.id),
        'sections', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'kind', s.kind, 'title', s.title, 'closed_under', s.closed_under,
            'items', (select coalesce(jsonb_agg(_gov_item_json(i.*::agenda_items) order by i.position, i.created_at), '[]') from agenda_items i where i.section = s.id and i.status <> 'Withdrawn')) order by s.position, s.title), '[]')
            from agenda_sections s where s.meeting = m.id),
        'versions', (select coalesce(jsonb_agg(jsonb_build_object('version', v.version, 'published_at', v.published_at, 'by', (select full_name from people where id = v.published_by), 'note', v.note, 'body', v.body) order by v.version desc), '[]')
            from agenda_versions v where v.meeting = m.id)) from m),
    'unplaced', (select coalesce(jsonb_agg(_gov_item_json(i.*::agenda_items) order by (i.status = 'Proposed') desc, i.created_at desc), '[]') from agenda_items i where i.meeting is null and i.status <> 'Withdrawn'))
   where _gov_can('governance.view')
$$;

create or replace function governance_calendar() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_prepare', _gov_can('governance.item.prepare'), 'can_build', _gov_can('governance.agenda.build'), 'can_setup', _gov_can('governance.setup'),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', full_name || coalesce(', ' || title, '')) order by full_name), '[]') from people where active and level between 1 and 5),
    'meetings', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'kind', m.kind, 'date', m.meeting_date, 'status', m.status, 'post_by', _gov_post_by(m.meeting_date),
                    'items', (select count(*) from agenda_items i where i.meeting = m.id and i.status <> 'Withdrawn')) order by m.meeting_date), '[]') from board_meetings m where m.meeting_date >= current_date - 60 and m.status <> 'Cancelled'),
    'obligations', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'title', o.title, 'category', o.category, 'due_on', o.due_on, 'status', o.status, 'department', o.department, 'responsible_id', o.responsible,
                      'responsible', (select full_name from people where id = o.responsible), 'target_meeting', o.target_meeting, 'target_date', (select meeting_date from board_meetings where id = o.target_meeting),
                      'repeats_months', o.repeats_months, 'note', o.note, 'sample', o.sample, 'requirement', o.requirement,
                      'requirement_status', (select status from governance_requirements where key = o.requirement), 'authority', (select authority from governance_requirements where key = o.requirement)) order by o.due_on nulls last, o.title), '[]')
                      from governance_obligations o where o.status <> 'Not needed' and (o.status <> 'Done' or o.done_at > now() - interval '60 days')),
    'requirements', (select jsonb_agg(jsonb_build_object('key', key, 'title', title, 'kind', kind, 'authority', authority, 'status', status, 'requires', requires, 'applies_to', applies_to, 'responsible', responsible,
                       'recurrence', recurrence, 'evidence', evidence, 'source_url', source_url, 'last_reviewed', last_reviewed, 'note', note,
                       'adopted', exists (select 1 from governance_obligations o where o.requirement = r.key and o.status not in ('Done', 'Not needed'))) order by sort) from governance_requirements r),
    'non_business_days', (select coalesce(jsonb_agg(jsonb_build_object('day', day, 'label', label) order by day), '[]') from governance_non_business_days where day >= current_date - 30))
   where _gov_can('governance.view')
$$;

-- ------------------------------------------------------------------ bulk load (generated from scripts/import_spec.py)
do $$
declare d text := pg_get_functiondef('_import_row'::regproc);
begin
  if position('when ''board_meetings''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'board_meetings' then
      perform _ok(save_board_meeting(null, coalesce(_cell(r,'kind'), 'Regular'), _cell(r,'date')::date, _cell(r,'starts_at')::time, _cell(r,'place')));
      return 'Meeting ' || _cell(r,'date');
    when 'governance_obligations' then
      perform _ok(save_obligation(null, jsonb_strip_nulls(jsonb_build_object('title', _cell(r,'title'), 'category', _cell(r,'category'), 'due_on', _cell(r,'due_on'), 'department', _cell(r,'department'),
        'repeats_months', _cell(r,'repeats_months'), 'note', _cell(r,'note')))));
      return 'Obligation ' || _cell(r,'title');
    when 'student_families' then$x$);
    if position('when ''board_meetings''' in d) = 0 then raise exception '_import_row did not take the governance kinds'; end if;
    execute d;
  end if;
end $$;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('board_meetings', 'Board meeting schedule', 'The year''s Board meetings. Each one opens with the usual agenda sections; items are placed later. A meeting brought in this way is not published.', 'Board Services (Specialist and above)', '[{"name": "date", "required": true, "type": "date", "help": "", "example": "2027-01-21"}, {"name": "kind", "required": false, "type": "Regular | Special | Workshop | Public hearing", "help": "Default Regular.", "example": "Regular"}, {"name": "starts_at", "required": false, "type": "time", "help": "24-hour, HH:MM.", "example": "18:00"}, {"name": "place", "required": false, "type": "text", "help": "Blank uses the district''s usual place.", "example": ""}]'::jsonb, 70),
  ('governance_obligations', 'Governance calendar', 'What the district must bring to the Board and when: budget milestones, annual reports, reviews, renewals. The dates are the district''s own. Owners are assigned on the Calendar screen.', 'Board Services (Clerk and above)', '[{"name": "title", "required": true, "type": "text", "help": "", "example": "Annual financial audit presented to the Board"}, {"name": "category", "required": false, "type": "text", "help": "For example Finance and audit, Policy, Board training.", "example": "Finance and audit"}, {"name": "due_on", "required": false, "type": "date", "help": "", "example": "2027-01-21"}, {"name": "department", "required": false, "type": "text", "help": "", "example": "Finance"}, {"name": "repeats_months", "required": false, "type": "number", "help": "12 for a yearly obligation.", "example": "12"}, {"name": "note", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 71)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;

grant execute on function save_board_meeting(uuid, text, date, time, text, text), save_agenda_section(uuid, text, text, text, uuid), save_agenda_item(uuid, jsonb), attach_item_document(uuid, uuid),
  record_item_review(uuid, text, text), mark_item_ready(uuid), withdraw_agenda_item(uuid, text), place_agenda_item(uuid, uuid, uuid, int), publish_agenda(uuid, text), reopen_agenda(uuid, text),
  confirm_posting(uuid, text), save_obligation(uuid, jsonb), save_non_business_day(date, text, boolean), governance_command_center(), governance_agendas(uuid), governance_calendar(), _gov_can(text) to authenticated;
select _hand_functions_to_app();
