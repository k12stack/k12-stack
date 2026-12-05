-- 0168 Board and Governance Stack, phase 2: what the Board did, the minutes, and what it asked for
-- (docs/work-orders/2026-12-05-governance.md).
--
-- A person records each motion, who moved and seconded it, how each trustee voted and what the presiding officer
-- declared. Draft minutes are assembled from that record and nothing else. Directives are tracked until they are done.
--
--   * Nothing here creates a motion, a second, a vote or an outcome. Software assembles; a person records.
--   * The outcome of a motion is what the presiding officer declared, entered by a person. The tally is shown beside it.
--     What majority a given action needs is a legal question this system does not answer.
--   * Draft minutes say DRAFT until the Board approves them by a motion at a later meeting, recorded by a person.
--   * Minutes state the subject of each deliberation and each vote or action (Tex. Gov't Code §551.021): they cannot go
--     to review while an open-session item has no outcome recorded.
--   * A closed section appears in minutes as the fact that it was held and the section named. No motion can be recorded
--     on an item in a closed section (§551.102), and nothing discussed there is written here.

insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, null, x.n, o.id from organizations o, (values
  ('governance.record',          'Specialist', 'Board Services: record attendance, motions, votes and outcomes, and prepare draft minutes'),
  ('governance.minutes.review',  'Manager', 'Board Services Manager and above review draft minutes and record the Board''s approval of them')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
update authority_rules set department = 'board_services' where action in ('governance.record', 'governance.minutes.review') and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'board_services');

create table board_members (
  id uuid primary key default gen_random_uuid(),
  person uuid references people(id), name text not null, office text not null default 'Trustee' check (office in ('President', 'Vice President', 'Secretary', 'Trustee')),
  seat text, term_ends date, active boolean not null default true, sample boolean not null default false
);
create table meeting_attendance (
  id uuid primary key default gen_random_uuid(),
  meeting uuid not null references board_meetings(id) on delete cascade, member uuid not null references board_members(id), present boolean not null
);
create table board_motions (
  id uuid primary key default gen_random_uuid(),
  meeting uuid not null references board_meetings(id), item uuid references agenda_items(id),
  motion text not null, moved_by uuid not null references board_members(id), seconded_by uuid references board_members(id),
  outcome text not null check (outcome in ('Carried', 'Failed', 'Tabled', 'Withdrawn')),
  note text, sample boolean not null default false, recorded_by uuid references people(id), recorded_at timestamptz not null default now(),
  -- an entry made in error is struck, with the reason, and stays on the record; nothing is deleted
  struck_at timestamptz, struck_by uuid references people(id), struck_reason text
);
create table board_votes (
  id uuid primary key default gen_random_uuid(),
  motion uuid not null references board_motions(id) on delete cascade, member uuid not null references board_members(id),
  vote text not null check (vote in ('Aye', 'No', 'Abstain', 'Recused', 'Absent'))
);
create table board_directives (
  id uuid primary key default gen_random_uuid(),
  meeting uuid not null references board_meetings(id), item uuid references agenda_items(id), motion uuid references board_motions(id),
  description text not null, department text, responsible uuid references people(id), due_on date, report_meeting uuid references board_meetings(id),
  status text not null default 'Open' check (status in ('Open', 'In progress', 'Reported back', 'Done', 'Dropped')),
  note text, evidence uuid references documents(id), closed_by uuid references people(id), closed_at timestamptz,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table meeting_minutes (
  id uuid primary key default gen_random_uuid(),
  meeting uuid not null references board_meetings(id), body text not null, edited boolean not null default false,
  status text not null default 'Draft' check (status in ('Draft', 'In review', 'Approved')),
  drafted_by uuid references people(id), drafted_at timestamptz not null default now(), reviewed_by uuid references people(id), reviewed_at timestamptz,
  approved_by_motion uuid references board_motions(id), approved_at timestamptz
);
alter table agenda_items add column outcome text check (outcome in ('Discussed', 'Presented', 'Not reached', 'Tabled')), add column outcome_note text;
select _org_table(t) from unnest(array['board_members', 'meeting_attendance', 'board_motions', 'board_votes', 'board_directives', 'meeting_minutes']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['board_motions', 'board_votes', 'board_directives', 'meeting_minutes', 'meeting_attendance']::regclass[]) t;
create unique index meeting_attendance_one on meeting_attendance (org_id, meeting, member);
create unique index board_votes_one on board_votes (org_id, motion, member);
create unique index meeting_minutes_one on meeting_minutes (org_id, meeting);
create unique index board_members_name on board_members (org_id, lower(name));
create index on board_directives (status, due_on); create index on board_motions (meeting);
revoke select on board_members, meeting_attendance, board_motions, board_votes, board_directives, meeting_minutes from authenticated;

-- ------------------------------------------------------------------ the Board
create or replace function save_board_member(p_name text, p_office text default 'Trustee', p_seat text default null, p_term_ends date default null, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.setup', 'board_services'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_name), '') = '' or p_office not in ('President', 'Vice President', 'Secretary', 'Trustee') then return refuse('governance.setup', 'A trustee needs a name and an office: President, Vice President, Secretary or Trustee.'); end if;
  insert into board_members (name, office, seat, term_ends, active) values (trim(p_name), p_office, nullif(trim(p_seat), ''), p_term_ends, coalesce(p_active, true))
  on conflict (org_id, lower(name)) do update set office = excluded.office, seat = coalesce(excluded.seat, board_members.seat), term_ends = coalesce(excluded.term_ends, board_members.term_ends), active = excluded.active
  returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

-- The meeting took place. p_present: the trustees who were there.
create or replace function hold_meeting(p_meeting uuid, p_present uuid[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.record', 'board_services'); m board_meetings;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into m from board_meetings where id = p_meeting;
  if not found then return refuse('governance.record', 'No such meeting.'); end if;
  if m.status not in ('Posted', 'Held') then return refuse('governance.record', 'Only a meeting whose agenda was published can be recorded as held.'); end if;
  if m.meeting_date > current_date then return refuse('governance.record', 'That meeting has not happened yet.'); end if;
  if exists (select 1 from meeting_minutes where meeting = p_meeting and status = 'Approved') then return refuse('governance.record', 'The minutes are approved. The record is closed.'); end if;
  if exists (select 1 from unnest(coalesce(p_present, '{}')) x where not exists (select 1 from board_members b where b.id = x and b.active)) then return refuse('governance.record', 'One of those is not a current trustee.'); end if;
  insert into meeting_attendance (meeting, member, present) select p_meeting, b.id, b.id = any(coalesce(p_present, '{}')) from board_members b where b.active
  on conflict (org_id, meeting, member) do update set present = excluded.present;
  update board_meetings set status = 'Held' where id = p_meeting;
  return a || jsonb_build_object('present', coalesce(array_length(p_present, 1), 0));
end $$;

-- A motion as it was made, and how each trustee voted. p_votes: [{"member": "<id>", "vote": "Aye"}].
-- Trustees recorded absent are entered as Absent; every trustee present must have a vote recorded.
create or replace function record_motion(p_meeting uuid, p_item uuid, p_motion text, p_moved_by uuid, p_seconded_by uuid, p_votes jsonb, p_outcome text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.record', 'board_services'); id_ uuid; i agenda_items; ayes int; noes int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if (select status from board_meetings where id = p_meeting) is distinct from 'Held' then return refuse('governance.record', 'Record who was present first.'); end if;
  if exists (select 1 from meeting_minutes where meeting = p_meeting and status = 'Approved') then return refuse('governance.record', 'The minutes are approved. The record is closed.'); end if;
  if length(coalesce(trim(p_motion), '')) < 8 then return refuse('governance.record', 'Enter the motion as it was made.'); end if;
  if p_outcome not in ('Carried', 'Failed', 'Tabled', 'Withdrawn') then return refuse('governance.record', 'Enter the outcome the presiding officer declared: carried, failed, tabled or withdrawn.'); end if;
  if p_item is not null then
    select * into i from agenda_items where id = p_item and meeting = p_meeting;
    if not found then return refuse('governance.record', 'That item is not on this meeting''s agenda.'); end if;
    if exists (select 1 from agenda_sections s where s.id = i.section and s.kind = 'closed') then
      return refuse('governance.record', 'No motion is recorded on an item in a closed section. A final action, decision or vote is made in open meeting (Tex. Gov''t Code §551.102).'); end if;
  end if;
  if not exists (select 1 from meeting_attendance where meeting = p_meeting and member = p_moved_by and present)
     or (p_seconded_by is not null and not exists (select 1 from meeting_attendance where meeting = p_meeting and member = p_seconded_by and present)) then
    return refuse('governance.record', 'The trustee who moved or seconded is not recorded as present.'); end if;
  if p_seconded_by = p_moved_by then return refuse('governance.record', 'A trustee does not second their own motion.'); end if;
  if exists (select 1 from jsonb_array_elements(coalesce(p_votes, '[]')) v where coalesce(v ->> 'vote', '') not in ('Aye', 'No', 'Abstain', 'Recused')
               or not exists (select 1 from meeting_attendance t where t.meeting = p_meeting and t.member = (v ->> 'member')::uuid and t.present)) then
    return refuse('governance.record', 'A vote is Aye, No, Abstain or Recused, and only a trustee recorded as present can cast one.'); end if;
  if p_outcome in ('Carried', 'Failed') and exists (select 1 from meeting_attendance t where t.meeting = p_meeting and t.present
        and not exists (select 1 from jsonb_array_elements(coalesce(p_votes, '[]')) v where (v ->> 'member')::uuid = t.member)) then
    return refuse('governance.record', 'Record how each trustee present voted. Nothing is filled in for a trustee whose vote was not entered.'); end if;
  insert into board_motions (meeting, item, motion, moved_by, seconded_by, outcome, note, recorded_by) values (p_meeting, p_item, trim(p_motion), p_moved_by, p_seconded_by, p_outcome, nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  insert into board_votes (motion, member, vote) select id_, (v ->> 'member')::uuid, v ->> 'vote' from jsonb_array_elements(coalesce(p_votes, '[]')) v;
  insert into board_votes (motion, member, vote) select id_, t.member, 'Absent' from meeting_attendance t where t.meeting = p_meeting and not t.present;
  select count(*) filter (where vote = 'Aye'), count(*) filter (where vote = 'No') into ayes, noes from board_votes where motion = id_;
  -- the Board acted on something another stack sent: tell that stack, which follows through
  if p_outcome = 'Carried' and i.source_ref is not null then
    perform _publish('governance.item.approved', jsonb_build_object('item', i.id, 'source', i.source_kind, 'ref', i.source_ref, 'meeting', p_meeting, 'motion', id_, 'amount', i.amount,
      'board_action', format('Board action of %s', to_char((select meeting_date from board_meetings where id = p_meeting), 'FMMonth FMDD, YYYY'))), i.source_event);
  end if;
  perform _publish('governance.motion.recorded', jsonb_build_object('motion', id_, 'meeting', p_meeting, 'item', p_item, 'outcome', p_outcome), null);
  return a || jsonb_build_object('id', id_, 'ayes', ayes, 'noes', noes,
    'check', case when (p_outcome = 'Carried' and ayes <= noes) or (p_outcome = 'Failed' and ayes > noes) then format('Recorded as %s with %s aye and %s no. Check the outcome against the vote; what majority this action needs is for the presiding officer and counsel.', lower(p_outcome), ayes, noes) end);
exception when invalid_text_representation then
  return jsonb_build_object('allowed', false, 'reason', 'One of the votes names someone who is not a trustee.');
end $$;

-- A motion entered wrongly is struck with the reason, before the minutes are approved. It stays on the record, out of
-- the minutes and the tallies. Nothing is deleted.
create or replace function strike_motion(p_motion uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.record', 'board_services'); m board_motions;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into m from board_motions where id = p_motion;
  if not found then return refuse('governance.record', 'No such motion.'); end if;
  if length(coalesce(trim(p_reason), '')) < 10 then return refuse('governance.record', 'Say what was wrong with the entry.'); end if;
  if exists (select 1 from meeting_minutes where meeting = m.meeting and status = 'Approved') then return refuse('governance.record', 'The minutes are approved. The record is closed.'); end if;
  if m.struck_at is not null then return refuse('governance.record', 'That entry is already struck.'); end if;
  update board_motions set struck_at = now(), struck_by = current_person_id(), struck_reason = trim(p_reason) where id = p_motion;
  perform write_audit('governance.motion.strike', 'Allowed', format('%s: %s', left(m.motion, 80), trim(p_reason)));
  return a;
end $$;

-- What happened to an item that was not voted on.
create or replace function note_item_outcome(p_item uuid, p_outcome text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.record', 'board_services'); i agenda_items;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into i from agenda_items where id = p_item;
  if not found or (select status from board_meetings where id = i.meeting) is distinct from 'Held' then return refuse('governance.record', 'That item is not on a meeting that has been held.'); end if;
  if exists (select 1 from meeting_minutes where meeting = i.meeting and status = 'Approved') then return refuse('governance.record', 'The minutes are approved. The record is closed.'); end if;
  if p_outcome not in ('Discussed', 'Presented', 'Not reached', 'Tabled') then return refuse('governance.record', 'An item was discussed, presented, tabled or not reached.'); end if;
  update agenda_items set outcome = p_outcome, outcome_note = nullif(trim(p_note), '') where id = p_item;
  return a;
end $$;

-- ------------------------------------------------------------------ minutes, assembled from the record
create or replace function _gov_minutes_text(p_meeting uuid) returns text language sql stable security definer set search_path = public as $$
  with m as (select * from board_meetings where id = p_meeting),
       nm as (select b.id, b.name from board_members b)
  select format(E'Minutes of the %s meeting of the Board of Trustees\n%s%s\n%s\n\n', lower(m.kind), to_char(m.meeting_date, 'FMDay, FMMonth FMDD, YYYY'), coalesce(' at ' || to_char(m.starts_at, 'FMHH12:MI AM'), ''), coalesce(m.place, ''))
    || 'Present: ' || coalesce((select string_agg(b.name, ', ' order by b.name) from meeting_attendance t join board_members b on b.id = t.member where t.meeting = m.id and t.present), 'not recorded') || E'\n'
    || 'Absent: ' || coalesce((select string_agg(b.name, ', ' order by b.name) from meeting_attendance t join board_members b on b.id = t.member where t.meeting = m.id and not t.present), 'none') || E'\n\n'
    || coalesce((select string_agg(format(E'%s. %s\n%s', s.rn, s.title,
        case when s.kind = 'closed' then format('   The Board convened in closed session%s. No action was taken in closed session.', coalesce(' under Tex. Gov''t Code §' || s.closed_under, ''))
        else coalesce((select string_agg(format(E'   %s\n%s', i.title,
               coalesce((select string_agg(format(E'      Motion: %s\n      Moved by %s%s.\n      %s. Aye: %s. No: %s.%s%s%s', mo.motion, (select name from nm where id = mo.moved_by),
                           coalesce('; seconded by ' || (select name from nm where id = mo.seconded_by), '; no second recorded'), 'The motion ' || lower(mo.outcome),
                           coalesce((select string_agg(n.name, ', ' order by n.name) from board_votes v join nm n on n.id = v.member where v.motion = mo.id and v.vote = 'Aye'), 'none'),
                           coalesce((select string_agg(n.name, ', ' order by n.name) from board_votes v join nm n on n.id = v.member where v.motion = mo.id and v.vote = 'No'), 'none'),
                           coalesce(' Abstained: ' || (select string_agg(n.name, ', ' order by n.name) from board_votes v join nm n on n.id = v.member where v.motion = mo.id and v.vote = 'Abstain') || '.', ''),
                           coalesce(' Recused: ' || (select string_agg(n.name, ', ' order by n.name) from board_votes v join nm n on n.id = v.member where v.motion = mo.id and v.vote = 'Recused') || '.', ''),
                           coalesce(E'\n      ' || mo.note, '')), E'\n' order by mo.recorded_at) from board_motions mo where mo.item = i.id and mo.struck_at is null),
                        case when i.outcome is not null then format('      %s.%s', i.outcome, coalesce(' ' || i.outcome_note, '')) else '      [No outcome recorded]' end)), E'\n' order by i.position, i.created_at)
               from agenda_items i where i.section = s.id and i.status <> 'Withdrawn'), '   No items.') end), E'\n' order by s.rn)
        from (select s.*, row_number() over (order by s.position, s.title) rn from agenda_sections s where s.meeting = m.id) s), '')
    || coalesce(E'\n\nOther motions\n' || (select string_agg(format('   %s Moved by %s. The motion %s.', mo.motion, (select name from nm where id = mo.moved_by), lower(mo.outcome)), E'\n' order by mo.recorded_at) from board_motions mo where mo.meeting = m.id and mo.item is null and mo.struck_at is null), '')
    from m
$$;
revoke all on function _gov_minutes_text(uuid) from public, anon, authenticated;

create or replace function draft_minutes(p_meeting uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.record', 'board_services'); mm meeting_minutes;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if (select status from board_meetings where id = p_meeting) is distinct from 'Held' then return refuse('governance.record', 'Minutes are drafted after the meeting is recorded as held.'); end if;
  select * into mm from meeting_minutes where meeting = p_meeting;
  if mm.status in ('In review', 'Approved') then return refuse('governance.record', format('These minutes are %s. Send them back to draft to rebuild them.', lower(mm.status))); end if;
  insert into meeting_minutes (meeting, body, drafted_by) values (p_meeting, _gov_minutes_text(p_meeting), current_person_id())
  on conflict (org_id, meeting) do update set body = excluded.body, edited = false, drafted_by = excluded.drafted_by, drafted_at = now();
  return a || jsonb_build_object('note', 'Assembled from the motions, votes and outcomes on record. Nothing was added.');
end $$;

create or replace function edit_minutes(p_meeting uuid, p_body text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.record', 'board_services');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(coalesce(trim(p_body), '')) < 20 then return refuse('governance.record', 'The minutes can''t be empty.'); end if;
  update meeting_minutes set body = p_body, edited = true where meeting = p_meeting and status = 'Draft';
  if not found then return refuse('governance.record', 'Only draft minutes can be edited.'); end if;
  return a;
end $$;

-- Draft to review, review back to draft. To review: every open-session item has an outcome on record (551.021).
create or replace function set_minutes_status(p_meeting uuid, p_status text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; mm meeting_minutes; missing text;
begin
  select * into mm from meeting_minutes where meeting = p_meeting;
  if not found then return refuse('governance.record', 'Draft the minutes first.'); end if;
  if p_status = 'In review' and mm.status = 'Draft' then
    a := authorize('governance.record', 'board_services'); if not (a ->> 'allowed')::boolean then return a; end if;
    select string_agg('"' || i.title || '"', ', ') into missing from agenda_items i join agenda_sections s on s.id = i.section
     where i.meeting = p_meeting and i.status <> 'Withdrawn' and s.kind not in ('closed', 'opening', 'closing', 'public comment') and i.outcome is null and not exists (select 1 from board_motions mo where mo.item = i.id and mo.struck_at is null);
    if missing is not null then return refuse('governance.record', format('Minutes must state each subject and each vote, decision or other action (Tex. Gov''t Code §551.021). No outcome is recorded for: %s.', missing)); end if;
    if not exists (select 1 from meeting_attendance where meeting = p_meeting) then return refuse('governance.record', 'Record who was present.'); end if;
    update meeting_minutes set status = 'In review' where id = mm.id;
  elsif p_status = 'Draft' and mm.status = 'In review' then
    a := authorize('governance.minutes.review', 'board_services'); if not (a ->> 'allowed')::boolean then return a; end if;
    update meeting_minutes set status = 'Draft' where id = mm.id;
  else return refuse('governance.record', 'Minutes go from draft to review, and from review back to draft.'); end if;
  return a;
end $$;

-- The Board approved these minutes: a carried motion at a later meeting, recorded by a person. Only then are they official.
create or replace function record_minutes_approval(p_meeting uuid, p_motion uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare mm meeting_minutes; a jsonb; mo board_motions;
begin
  select * into mm from meeting_minutes where meeting = p_meeting;
  if not found then return refuse('governance.minutes.review', 'There are no minutes for that meeting.'); end if;
  a := authorize('governance.minutes.review', 'board_services', null, array[mm.drafted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if mm.status <> 'In review' then return refuse('governance.minutes.review', 'Minutes are approved from review.'); end if;
  select * into mo from board_motions where id = p_motion;
  if not found or mo.struck_at is not null or mo.outcome <> 'Carried' or (select meeting_date from board_meetings where id = mo.meeting) <= (select meeting_date from board_meetings where id = p_meeting) then
    return refuse('governance.minutes.review', 'Minutes become official when the Board approves them: pick the carried motion, at a later meeting, that approved them.'); end if;
  update meeting_minutes set status = 'Approved', reviewed_by = current_person_id(), reviewed_at = now(), approved_by_motion = p_motion, approved_at = now() where id = mm.id;
  perform _publish('governance.minutes.approved', jsonb_build_object('meeting', p_meeting, 'motion', p_motion), null);
  return a;
end $$;

-- ------------------------------------------------------------------ directives
create or replace function save_directive(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.item.prepare', 'board_services'); f jsonb := coalesce(p_fields, '{}'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if f ? 'status' and f ->> 'status' not in ('Open', 'In progress', 'Reported back', 'Done', 'Dropped') then return refuse('governance.item.prepare', 'That is not a status.'); end if;
  if f ->> 'status' in ('Done', 'Dropped') and length(coalesce(trim(f ->> 'note'), '')) < 5 then return refuse('governance.item.prepare', 'Say how it was completed, or why it was dropped.'); end if;
  if p_id is null then
    if length(coalesce(trim(f ->> 'description'), '')) < 8 or nullif(f ->> 'meeting', '') is null then return refuse('governance.item.prepare', 'A directive needs what the Board asked for and the meeting it came from.'); end if;
    if (select status from board_meetings where id = (f ->> 'meeting')::uuid) is distinct from 'Held' then return refuse('governance.item.prepare', 'A directive comes from a meeting that has been held.'); end if;
    insert into board_directives (meeting, item, motion, description, created_by) values ((f ->> 'meeting')::uuid, nullif(f ->> 'item', '')::uuid, nullif(f ->> 'motion', '')::uuid, trim(f ->> 'description'), current_person_id()) returning id into id_;
  else
    id_ := p_id; if not exists (select 1 from board_directives where id = id_) then return refuse('governance.item.prepare', 'No such directive.'); end if;
  end if;
  update board_directives set
    description = coalesce(nullif(trim(f ->> 'description'), ''), description),
    department = case when f ? 'department' then nullif(trim(f ->> 'department'), '') else department end,
    responsible = case when f ? 'responsible' then nullif(f ->> 'responsible', '')::uuid else responsible end,
    due_on = case when f ? 'due_on' then nullif(f ->> 'due_on', '')::date else due_on end,
    report_meeting = case when f ? 'report_meeting' then nullif(f ->> 'report_meeting', '')::uuid else report_meeting end,
    note = case when f ? 'note' then nullif(trim(f ->> 'note'), '') else note end, status = coalesce(f ->> 'status', status),
    closed_by = case when f ->> 'status' in ('Done', 'Dropped') then current_person_id() else closed_by end, closed_at = case when f ->> 'status' in ('Done', 'Dropped') then now() else closed_at end
  where id = id_;
  return a || jsonb_build_object('id', id_);
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
  return jsonb_build_object('allowed', false, 'reason', 'One of the dates or ids can''t be read.');
end $$;

-- ------------------------------------------------------------------ what the screens read
create or replace function governance_meeting_record(p_meeting uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  with m as (select * from board_meetings where id = coalesce(p_meeting, (select id from board_meetings where status in ('Held', 'Posted') and meeting_date <= current_date order by meeting_date desc limit 1)))
  select jsonb_build_object('allowed', true, 'can_record', _gov_can('governance.record'), 'can_review', _gov_can('governance.minutes.review'), 'can_prepare', _gov_can('governance.item.prepare'), 'can_setup', _gov_can('governance.setup'),
    'meetings', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'kind', b.kind, 'date', b.meeting_date, 'status', b.status) order by b.meeting_date desc), '[]') from board_meetings b where b.status in ('Posted', 'Held') and b.meeting_date <= current_date),
    'members', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name, 'office', b.office, 'seat', b.seat, 'term_ends', b.term_ends, 'sample', b.sample) order by (b.office = 'Trustee'), b.name), '[]') from board_members b where b.active),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', full_name || coalesce(', ' || title, '')) order by full_name), '[]') from people where active and level between 1 and 5),
    'meeting', (select jsonb_build_object('id', m.id, 'kind', m.kind, 'date', m.meeting_date, 'status', m.status, 'sample', m.sample,
        'present', (select coalesce(jsonb_agg(t.member), '[]') from meeting_attendance t where t.meeting = m.id and t.present), 'attendance_recorded', exists (select 1 from meeting_attendance t where t.meeting = m.id),
        'sections', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'kind', s.kind, 'title', s.title, 'closed_under', s.closed_under,
            'items', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'title', i.title, 'action_type', i.action_type, 'recommendation', i.recommendation, 'outcome', i.outcome, 'outcome_note', i.outcome_note, 'source_ref', i.source_ref,
                'motions', (select coalesce(jsonb_agg(jsonb_build_object('id', mo.id, 'motion', mo.motion, 'outcome', mo.outcome, 'moved_by', (select name from board_members where id = mo.moved_by),
                    'seconded_by', (select name from board_members where id = mo.seconded_by), 'ayes', (select count(*) from board_votes v where v.motion = mo.id and v.vote = 'Aye'),
                    'noes', (select count(*) from board_votes v where v.motion = mo.id and v.vote = 'No'), 'sample', mo.sample) order by mo.recorded_at), '[]') from board_motions mo where mo.item = i.id and mo.struck_at is null)) order by i.position, i.created_at), '[]')
                from agenda_items i where i.section = s.id and i.status <> 'Withdrawn')) order by s.position, s.title), '[]') from agenda_sections s where s.meeting = m.id),
        'minutes', (select jsonb_build_object('status', x.status, 'body', x.body, 'edited', x.edited, 'drafted_at', x.drafted_at, 'approved_at', x.approved_at, 'mine', x.drafted_by = current_person_id()) from meeting_minutes x where x.meeting = m.id),
        'later_motions', (select coalesce(jsonb_agg(jsonb_build_object('value', mo.id, 'label', to_char(b.meeting_date, 'FMMon FMDD') || ': ' || left(mo.motion, 70)) order by b.meeting_date), '[]')
            from board_motions mo join board_meetings b on b.id = mo.meeting where mo.outcome = 'Carried' and mo.struck_at is null and b.meeting_date > m.meeting_date),
        'directives', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'description', d.description, 'status', d.status, 'due_on', d.due_on, 'responsible', (select full_name from people where id = d.responsible)) order by d.created_at), '[]')
            from board_directives d where d.meeting = m.id)) from m))
   where _gov_can('governance.view')
$$;

create or replace function governance_directives() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_prepare', _gov_can('governance.item.prepare'),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', full_name || coalesce(', ' || title, '')) order by full_name), '[]') from people where active and level between 1 and 5),
    'meetings', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'date', b.meeting_date, 'kind', b.kind, 'status', b.status) order by b.meeting_date desc), '[]') from board_meetings b where b.status <> 'Cancelled'),
    'directives', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'description', d.description, 'department', d.department, 'responsible_id', d.responsible, 'responsible', (select full_name from people where id = d.responsible),
        'due_on', d.due_on, 'days', d.due_on - current_date, 'status', d.status, 'note', d.note, 'meeting', d.meeting, 'meeting_date', mt.meeting_date, 'item', (select title from agenda_items where id = d.item),
        'report_meeting', d.report_meeting, 'report_date', (select meeting_date from board_meetings where id = d.report_meeting), 'sample', d.sample,
        'age_days', current_date - mt.meeting_date) order by (d.status in ('Done', 'Dropped')), d.due_on nulls last, mt.meeting_date), '[]')
        from board_directives d join board_meetings mt on mt.id = d.meeting where d.status not in ('Done', 'Dropped') or d.closed_at > now() - interval '90 days'),
    'decisions', (select coalesce(jsonb_agg(x order by (x ->> 'date') desc), '[]') from (select jsonb_build_object('motion', mo.motion, 'outcome', mo.outcome, 'date', b.meeting_date, 'meeting', b.id, 'item', (select title from agenda_items where id = mo.item),
        'ayes', (select count(*) from board_votes v where v.motion = mo.id and v.vote = 'Aye'), 'noes', (select count(*) from board_votes v where v.motion = mo.id and v.vote = 'No'), 'sample', mo.sample) x
        from board_motions mo join board_meetings b on b.id = mo.meeting where mo.struck_at is null order by b.meeting_date desc limit 200) q))
   where _gov_can('governance.view')
$$;

-- the command center counts directives and puts the late, the unowned and the unreported on the attention list
do $$
declare d text := pg_get_functiondef('governance_command_center()'::regprocedure); n int := length(d);
begin
  d := replace(d, $x$        union all select jsonb_build_object('rank', 6, 'kind', 'Due soon',$x$,
    $x$        union all select jsonb_build_object('rank', 2, 'kind', 'Directive', 'title', left(dv.description, 110) || case when dv.due_on < current_date then ' was due ' || to_char(dv.due_on, 'FMMonth FMDD') else ' has no owner' end,
                 'why', format('The Board asked for this on %s.%s', to_char((select meeting_date from board_meetings where id = dv.meeting), 'FMMonth FMDD'), coalesce(' Owner: ' || (select full_name from people where id = dv.responsible) || '.', '')), 'link', 'directives')
          from board_directives dv where dv.status in ('Open', 'In progress') and (dv.due_on < current_date or dv.responsible is null)
        union all select jsonb_build_object('rank', 4, 'kind', 'Minutes', 'title', format('Minutes of the %s meeting are %s', to_char(b.meeting_date, 'FMMonth FMDD'), coalesce(lower(mm.status), 'not drafted')),
                 'why', 'Minutes are a draft until the Board approves them.', 'link', 'meetings?m=' || b.id)
          from board_meetings b left join meeting_minutes mm on mm.meeting = b.id where b.status = 'Held' and b.meeting_date > current_date - 120 and coalesce(mm.status, '') <> 'Approved'
        union all select jsonb_build_object('rank', 6, 'kind', 'Due soon',$x$);
  d := replace(d, $x$    'requirements', (select jsonb_build_object('verified',$x$,
    $x$    'directives', (select jsonb_build_object('open', count(*) filter (where status in ('Open', 'In progress')), 'overdue', count(*) filter (where status in ('Open', 'In progress') and due_on < current_date),
                     'no_owner', count(*) filter (where status in ('Open', 'In progress') and responsible is null), 'to_report', count(*) filter (where status = 'Reported back')) from board_directives),
    'requirements', (select jsonb_build_object('verified',$x$);
  if length(d) < n + 500 then raise exception 'governance_command_center did not take the directives'; end if;
  execute d;
end $$;

do $$
declare d text := pg_get_functiondef('_import_row'::regproc);
begin
  if position('when ''board_members''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'board_members' then
      perform _ok(save_board_member(_cell(r,'name'), coalesce(_cell(r,'office'), 'Trustee'), _cell(r,'seat'), _cell(r,'term_ends')::date));
      return 'Trustee ' || _cell(r,'name');
    when 'student_families' then$x$);
    if position('when ''board_members''' in d) = 0 then raise exception '_import_row did not take the trustees kind'; end if;
    execute d;
  end if;
end $$;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('board_members', 'Board of Trustees', 'The trustees, for recording attendance and votes. This does not give anyone a sign-in.', 'Board Services (Manager and above)', '[{"name": "name", "required": true, "type": "text", "help": "", "example": "Ana Ruiz"}, {"name": "office", "required": false, "type": "President | Vice President | Secretary | Trustee", "help": "Default Trustee.", "example": "President"}, {"name": "seat", "required": false, "type": "text", "help": "Position or single-member district.", "example": "Position 3"}, {"name": "term_ends", "required": false, "type": "date", "help": "", "example": "2028-05-31"}]'::jsonb, 72)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;

grant execute on function save_board_member(text, text, text, date, boolean), hold_meeting(uuid, uuid[]), record_motion(uuid, uuid, text, uuid, uuid, jsonb, text, text), strike_motion(uuid, text),
  note_item_outcome(uuid, text, text), draft_minutes(uuid), edit_minutes(uuid, text), set_minutes_status(uuid, text), record_minutes_approval(uuid, uuid), save_directive(uuid, jsonb),
  governance_meeting_record(uuid), governance_directives() to authenticated;
select _hand_functions_to_app();
