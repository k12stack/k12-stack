-- 0269 Safety and Security Stack, phase 9: the evidence binder, the reports and the public verification sheet
-- (docs/work-orders/2026-12-17-safety.md; design in docs/design/safety.md, "Reports and audit evidence").
--
-- What this is:
--   * A binder index (ss_evidence): each line points to paper filed once, in Core's documents or where the district
--     keeps it. The paper is never copied here. A line is removed with a reason and stays on record.
--   * Nine reports, built from what the stack already holds: the dated duties on the calendar (each with its proof),
--     doors, drills, plans, audits and findings, people, equipment, events and incidents. Each says what evidence is on
--     file, what is missing and what is due. None says the district meets the law.
--   * The public verification sheet: only the facts Educ. Code 37.108(c-2) lets the public verify, as read for the
--     design. The list was not copied word for word (0260, conf.public); until counsel answers question C3 the sheet
--     says so.
--
-- Rules of this phase:
--   * No report holds threat content. The threat process log is not read here at all: a report may say how many
--     threat teams a campus has and how many members are trained, and nothing about any assessment.
--   * A report of security confidential records carries the stamp and a watermark with who made it and when.
--   * A trustee sees nothing here; a board report reaches the board through Board and Governance's packet, as counsel
--     advises. Each report a superintendent opens is written to the access log, as every other read is.
--   * Amounts for the safety allotment come from Finance. Finance does not send them to this stack yet, so that report
--     shows the certification and says the amounts are not here.
--   * Not in this build, from the design's phase 9: the native phone screens, the offline door inspection and Siri.
--     The phone app is not part of this build.

-- ------------------------------------------------------------------ authority
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('safety.evidence.manage', 'Clerk', null::int, 'Safety and Security staff keep the evidence binder index. A principal or assistant principal does the same for their own campus')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'safety' where action like 'safety.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'safety');

-- ------------------------------------------------------------------ the binder index
create table ss_evidence (
  id uuid primary key default gen_random_uuid(),
  campus uuid references records(id),                               -- null: the district's
  topic text not null check (topic in ('Plans, committee and audit', 'Buildings, doors and equipment', 'Drills, exercises and events', 'Threat assessment',
                                       'State monitoring', 'People, training and money', 'Confidentiality and public access')),
  requirement text references ss_requirements(code),                -- the duty it answers, when it answers one
  title text not null check (length(trim(title)) between 3 and 200), -- what the paper is: "Board minutes, March 12, item 9"
  dated_on date not null,                                           -- the day on the paper
  document uuid references documents(id),                           -- the paper, filed once in Core
  held_at text check (length(held_at) <= 300),                      -- or where it is kept. Never the paper's text
  confidential boolean not null default true,                       -- follows the paper (counsel question C3)
  note text check (length(note) <= 500),
  removed_by uuid references people(id), removed_at timestamptz, removed_reason text,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check (document is not null or length(trim(coalesce(held_at, ''))) >= 3),
  check ((removed_at is null) = (removed_by is null)),
  check (removed_at is null or length(trim(coalesce(removed_reason, ''))) >= 5)
);
select _org_table('ss_evidence');
select _legal_hold_guard_on('ss_evidence');
create index on ss_evidence (campus, topic);
revoke select on ss_evidence from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _ss_campus_actions() returns text[] language sql immutable set search_path = public as $$
  select array['safety.view', 'safety.calendar.complete', 'safety.door.manage', 'safety.inspection.record', 'safety.deficiency.work', 'safety.drill.record',
               'safety.plan.manage', 'safety.finding.work', 'safety.equipment.manage', 'safety.equipment.test', 'safety.team.manage',
               'safety.event.manage', 'safety.incident.record', 'safety.notice.send', 'safety.evidence.manage']
$$;
create or replace function _ss_topics() returns text[] language sql immutable set search_path = public as $$
  select array['Plans, committee and audit', 'Buildings, doors and equipment', 'Drills, exercises and events', 'Threat assessment',
               'State monitoring', 'People, training and money', 'Confidentiality and public access']
$$;
-- The reports, in the design's order, with who each is for and whether it is campus by campus.
create or replace function _ss_reports() returns jsonb language sql immutable set search_path = public as $$
  select jsonb_build_array(
    jsonb_build_object('kind', 'Vulnerability assessment binder', 'for', 'TEA monitors', 'campus', true, 'lead', true,
      'about', 'The evidence on file for each duty, by topic, for one campus and the district.'),
    jsonb_build_object('kind', 'Intruder audit response packet', 'for', 'Superintendent, TEA', 'campus', true, 'lead', false,
      'about', 'Each finding from an intruder detection audit or vulnerability assessment: the corrective action, the fix date and the re-check.'),
    jsonb_build_object('kind', 'Three-year audit workbook', 'for', 'Audit team, board', 'campus', false, 'lead', false,
      'about', 'Evidence gathered and gaps, for each site, across the audit cycle.'),
    jsonb_build_object('kind', 'Annual requirements certification', 'for', 'Superintendent', 'campus', false, 'lead', false,
      'about', 'Each item of 19 TAC 103.1215 with the evidence for it this year.'),
    jsonb_build_object('kind', 'Board safety report', 'for', 'Board, in closed session where allowed', 'campus', false, 'lead', false,
      'about', 'A count by campus: duties late, open findings, door weeks missed, drills held, equipment due, and exceptions due.'),
    jsonb_build_object('kind', 'Committee packet', 'for', 'Safety and security committee', 'campus', false, 'lead', false,
      'about', 'Door results, drill status, findings and the follow-up still open from drills.'),
    jsonb_build_object('kind', 'Public verification sheet', 'for', 'Any requester', 'campus', false, 'lead', false,
      'about', 'Only the facts Educ. Code 37.108(c-2) lets the public verify. Nothing else is released from here.'),
    jsonb_build_object('kind', 'Safety allotment report', 'for', 'CFO, board', 'campus', false, 'lead', false,
      'about', 'The certification that the allotment was spent as the law allows. Amounts come from Finance.'),
    jsonb_build_object('kind', 'Drill log', 'for', 'Fire marshal, auditors', 'campus', true, 'lead', true,
      'about', 'Every drill held, by type, campus and date.'))
$$;
create or replace function _ss_year_of(p_label text) returns daterange language sql stable security definer set search_path = public as $$
  select daterange(_ss_year_start(make_date(left(p_label, 4)::int, 12, 31)), _ss_year_start(make_date(left(p_label, 4)::int + 1, 12, 31)), '[)')
$$;
-- A dated duty as a line of evidence. State: On file, Not applicable, Late, Due, Not yet due.
create or replace function _ss_evidence_line(i ss_calendar_items) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('item', i.id, 'requirement', i.requirement, 'title', i.title, 'campus_name', coalesce(_ss_campus_name(i.campus), 'District'),
    'period', i.period, 'due_on', i.due_on, 'done_on', i.done_on, 'evidence', i.evidence, 'note', case when i.status = 'Not applicable' then i.note end,
    'state', case when i.status = 'Done' then 'On file' when i.status = 'Not applicable' then 'Not applicable' when i.due_on < _ss_today() then 'Late'
                  when i.starts_on <= _ss_today() then 'Due' else 'Not yet due' end,
    'cite', r.cite, 'source', s.citation, 'read_on', s.read_on, 'confirm', r.confirm)
    from ss_requirements r join ss_sources s on s.id = r.source where r.code = i.requirement
$$;
create or replace function _ss_evidence_row(e ss_evidence) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', e.id, 'campus', e.campus, 'campus_name', coalesce(_ss_campus_name(e.campus), 'District'), 'topic', e.topic,
    'requirement', e.requirement, 'requirement_label', (select r.label from ss_requirements r where r.code = e.requirement),
    'title', e.title, 'dated_on', e.dated_on, 'document', e.document, 'document_title', (select d.title from documents d where d.id = e.document),
    'held_at', e.held_at, 'confidential', e.confidential, 'note', e.note, 'filed_by', _ss_person(e.created_by), 'filed_on', e.created_at::date,
    'removed_on', e.removed_at::date, 'removed_by', _ss_person(e.removed_by), 'removed_reason', e.removed_reason)
$$;
-- Counts of a list of lines by state.
create or replace function _ss_tally(p_lines jsonb) returns jsonb language sql immutable set search_path = public as $$
  select jsonb_build_object('on_file', count(*) filter (where l ->> 'state' = 'On file'), 'late', count(*) filter (where l ->> 'state' = 'Late'),
    'due', count(*) filter (where l ->> 'state' = 'Due'), 'not_yet_due', count(*) filter (where l ->> 'state' = 'Not yet due'),
    'not_applicable', count(*) filter (where l ->> 'state' = 'Not applicable'))
    from jsonb_array_elements(coalesce(p_lines, '[]')) l
$$;
-- Every report says this, in place of a verdict.
create or replace function _ss_report_says() returns text language sql immutable set search_path = public as $$
  select 'This report shows what evidence is on file, what is missing and what is due. It does not say whether the district meets the law. '
      || 'Each requirement names its source and the day it was read; one marked to confirm was not read word for word.'
$$;
-- A report draws on audits, findings, door registers and plans, so it carries their stamp while any of them is flagged.
create or replace function _ss_report_stamp() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(_ss_stamp('Audits'), _ss_stamp('Findings'), _ss_stamp('Door registers'), _ss_stamp('Plans'), _ss_stamp('Site plans'))
$$;
create or replace function _ss_watermark(p_kind text) returns text language sql stable security definer set search_path = public as $$
  select 'Security confidential. ' || p_kind || ', made for ' || coalesce(_ss_person(current_person_id()), 'the district') || ' on '
      || to_char(now() at time zone 'America/Chicago', 'FMMonth FMDD, YYYY "at" FMHH12:MI AM') || '. Do not copy or release.'
$$;

-- ------------------------------------------------------------------ the parts a report is built from
-- The duties of one year (and the audit cycle) for a campus and the district, as lines, grouped by topic.
create or replace function _ss_sec_duties(p_campus uuid, p_year text, p_codes text[] default null) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('topic', t.topic, 'lines', t.lines, 'tally', _ss_tally(t.lines))
           order by array_position(_ss_topics(), t.topic)), '[]')
    from (select r.topic, jsonb_agg(_ss_evidence_line(i) order by r.sort, coalesce(_ss_campus_name(i.campus), ''), i.due_on, i.seq) as lines
            from ss_calendar_items i join ss_requirements r on r.code = i.requirement
           where (i.year = p_year or (i.period = 'Cycle' and _ss_year_of(p_year) && daterange(i.starts_on, i.due_on, '[]')))
             and (i.campus is null or i.campus = p_campus)
             and (p_codes is null or i.requirement = any (p_codes))
           group by r.topic) t
$$;
-- Weekly door inspections in a year, to today: weeks inspected and weeks with none.
create or replace function _ss_sec_door_weeks(p_campus uuid, p_year text) returns jsonb language sql stable security definer set search_path = public as $$
  with w as (select gs::date as week from generate_series(_ss_week(lower(_ss_year_of(p_year))), least(_ss_week(_ss_today()) - 7, upper(_ss_year_of(p_year)) - 1), interval '7 days') gs),
       s as (select w.week, _ss_week_state(p_campus, w.week) ->> 'state' as state from w)
  select jsonb_build_object('weeks', count(*), 'inspected', count(*) filter (where state = 'Inspected'),
    'missed', count(*) filter (where state = 'No inspection recorded'), 'outside_hours', count(*) filter (where state = 'Not during school hours'),
    'noted', (select count(*) from ss_week_notes n where n.campus = p_campus and n.week_start in (select week from s where state <> 'Inspected')),
    'open_deficiencies', (select count(*) from ss_deficiencies d where d.campus = p_campus and d.status in ('Reported', 'Repair opened')),
    'awaiting_recheck', (select count(*) from ss_deficiencies d where d.campus = p_campus and d.status = 'Fixed, awaiting re-check'),
    'closed_in_year', (select count(*) from ss_deficiencies d where d.campus = p_campus and d.status = 'Closed' and d.rechecked_at::date <@ _ss_year_of(p_year)))
    from s
$$;
create or replace function _ss_sec_drills(p_campus uuid, p_year text) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('kind', k.kind,
      'asked', (select count(*) from ss_calendar_items i where i.campus = p_campus and i.year = p_year and i.requirement = 'drill.' || lower(k.kind) and i.status <> 'Not applicable'),
      'on_file', (select count(*) from ss_calendar_items i where i.campus = p_campus and i.year = p_year and i.requirement = 'drill.' || lower(k.kind) and i.status = 'Done'),
      'late', (select count(*) from ss_calendar_items i where i.campus = p_campus and i.year = p_year and i.requirement = 'drill.' || lower(k.kind) and i.status = 'Open' and i.due_on < _ss_today()),
      'held', (select count(*) from ss_drills d where d.campus = p_campus and d.kind = k.kind and d.status = 'Held' and d.day <@ _ss_year_of(p_year)))
    order by array_position(_ss_drill_kinds(), k.kind)), '[]')
    from (select unnest(_ss_drill_kinds()) as kind) k
$$;
-- A finding for a report: what was found, the steps, the owner, the deadline and the proof. Never a person's name in the summary.
create or replace function _ss_sec_finding(f ss_findings) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', f.id, 'campus_name', coalesce(_ss_campus_name(f.campus), 'District'), 'audit_kind', (select x.kind from ss_audits x where x.id = f.audit),
    'area', f.area, 'summary', f.summary, 'found_on', f.found_on, 'due_on', f.due_on, 'owner_name', _ss_person(f.owner),
    'state', case when f.status = 'Closed' then 'Closed' when f.due_on < _ss_today() then 'Late' else 'Open' end,
    'open_steps', _ss_finding_open_steps(f),
    'steps', jsonb_build_object('board_item', f.board_item_on, 'doors_fixed', f.doors_fixed_on, 'staff_trained', f.staff_trained_on, 'plan_sent', f.plan_sent_on,
      'committee_reviewed', f.committee_reviewed_on),
    'door', _ss_door_label(f.door), 'deficiency_status', (select d.status from ss_deficiencies d where d.id = f.deficiency),
    'rechecked_on', (select d.rechecked_at::date from ss_deficiencies d where d.id = f.deficiency and d.status = 'Closed'),
    'actions', coalesce((select jsonb_agg(jsonb_build_object('what', x.what, 'owner', _ss_person(x.owner), 'due_on', x.due_on, 'done_on', x.done_on)
        order by x.done_on nulls first, x.due_on nulls last) from ss_actions x where x.finding = f.id), '[]'),
    'closed_on', f.closed_on, 'proof', f.proof)
$$;
revoke all on function _ss_topics(), _ss_reports(), _ss_year_of(text), _ss_evidence_line(ss_calendar_items), _ss_evidence_row(ss_evidence), _ss_tally(jsonb),
  _ss_report_says(), _ss_report_stamp(), _ss_watermark(text), _ss_sec_duties(uuid, text, text[]), _ss_sec_door_weeks(uuid, text), _ss_sec_drills(uuid, text), _ss_sec_finding(ss_findings)
  from public, anon, authenticated;

-- ------------------------------------------------------------------ the binder index: writes
-- p_fields: topic, requirement, title, dated_on, document, held_at, confidential, note. Saving replaces every field.
create or replace function ss_file_evidence(p_id uuid, p_campus uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); x ss_evidence; a jsonb; camp uuid := p_campus; id_ uuid; doc uuid := _ss_uuid(f ->> 'document');
        req text := nullif(trim(f ->> 'requirement'), ''); tp text := nullif(trim(f ->> 'topic'), ''); d date := _ss_date(f ->> 'dated_on');
begin
  if p_id is not null then
    select * into x from ss_evidence where id = p_id;
    if x.id is null or x.removed_at is not null then return refuse('safety.evidence.manage', 'No such line in the binder.'); end if;
    camp := x.campus;
  end if;
  if camp is not null and not _ss_campus_ok(camp) then return refuse('safety.evidence.manage', 'No such campus.'); end if;
  a := case when camp is null then authorize('safety.evidence.manage', 'safety') else _ss_allow('safety.evidence.manage', camp) end;
  if not (a ->> 'allowed')::boolean then return a; end if;
  if req is not null then
    if not exists (select 1 from ss_requirements r where r.code = req) then return refuse('safety.evidence.manage', 'Choose a duty from the list, or none.'); end if;
    tp := coalesce(tp, (select r.topic from ss_requirements r where r.code = req));
  end if;
  if tp is null or not (tp = any (_ss_topics())) then return refuse('safety.evidence.manage', 'Choose the topic it belongs to.'); end if;
  if length(trim(coalesce(f ->> 'title', ''))) not between 3 and 200 then return refuse('safety.evidence.manage', 'Say what the paper is, in a line.'); end if;
  if d is null or d > _ss_today() then return refuse('safety.evidence.manage', 'Give the day on the paper. It cannot be after today.'); end if;
  if doc is not null and not exists (select 1 from documents dd where dd.id = doc) then return refuse('safety.evidence.manage', 'No such document in the district''s files.'); end if;
  if doc is null and length(trim(coalesce(f ->> 'held_at', ''))) < 3 then return refuse('safety.evidence.manage', 'Choose the filed document, or say where the paper is kept.'); end if;
  if length(coalesce(f ->> 'held_at', '')) > 300 or length(coalesce(f ->> 'note', '')) > 500 then return refuse('safety.evidence.manage', 'Shorten where it is kept or the note.'); end if;
  if p_id is null then
    insert into ss_evidence (campus, topic, requirement, title, dated_on, document, held_at, confidential, note, created_by)
      values (camp, tp, req, trim(f ->> 'title'), d, doc, nullif(trim(f ->> 'held_at'), ''), coalesce(_ss_bool(f ->> 'confidential'), true), nullif(trim(f ->> 'note'), ''),
              current_person_id()) returning id into id_;
  else
    update ss_evidence set topic = tp, requirement = req, title = trim(f ->> 'title'), dated_on = d, document = doc, held_at = nullif(trim(f ->> 'held_at'), ''),
           confidential = coalesce(_ss_bool(f ->> 'confidential'), true), note = nullif(trim(f ->> 'note'), '') where id = p_id returning id into id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- A line is never deleted; it is taken out of the binder with a reason, and stays on record.
create or replace function ss_remove_evidence(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare x ss_evidence; a jsonb;
begin
  select * into x from ss_evidence where id = p_id;
  if x.id is null or x.removed_at is not null then return refuse('safety.evidence.manage', 'No such line in the binder.'); end if;
  a := case when x.campus is null then authorize('safety.evidence.manage', 'safety') else _ss_allow('safety.evidence.manage', x.campus) end;
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('safety.evidence.manage', 'Say why it comes out of the binder.'); end if;
  update ss_evidence set removed_by = current_person_id(), removed_at = now(), removed_reason = trim(p_reason) where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- ------------------------------------------------------------------ reads
-- The binder index for one campus (and the district's own lines), or the district's alone. p_show: 'Filed' (default), 'Removed'.
create or replace function ss_evidence(p_campus uuid default null, p_show text default 'Filed') returns jsonb language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses(); dept boolean := _ss_can('safety.view');
begin
  if cardinality(mine) = 0 then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  if p_campus is null and not dept then return null; end if;
  perform _ss_note_read('Evidence binder', p_campus);
  return jsonb_build_object('today', _ss_today(), 'campus', p_campus, 'campus_name', coalesce(_ss_campus_name(p_campus), 'District'),
    'stamp', _ss_report_stamp(), 'topics', to_jsonb(_ss_topics()),
    'can_file', case when p_campus is null then _ss_can('safety.evidence.manage') else _ss_can('safety.evidence.manage') or _ss_campus_lead(p_campus) end,
    'duties', coalesce((select jsonb_agg(jsonb_build_object('code', r.code, 'label', r.label, 'topic', r.topic) order by r.sort) from ss_requirements r), '[]'),
    'lines', coalesce((select jsonb_agg(_ss_evidence_row(e) order by array_position(_ss_topics(), e.topic), e.dated_on desc)
       from ss_evidence e where (e.campus = p_campus or e.campus is null) and (case when coalesce(p_show, 'Filed') = 'Removed' then e.removed_at is not null else e.removed_at is null end)), '[]'));
end $$;

-- The list of reports the person may make.
create or replace function ss_report_list() returns jsonb language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses(); dept boolean := _ss_can('safety.view');
begin
  if cardinality(mine) = 0 then return null; end if;
  return jsonb_build_object('today', _ss_today(), 'year', _ss_year_label(_ss_year_start(_ss_today())),
    'years', coalesce((select jsonb_agg(distinct i.year order by i.year desc) from ss_calendar_items i where i.period <> 'Cycle'), '[]'),
    'campuses', coalesce((select jsonb_agg(jsonb_build_object('campus', c, 'name', _ss_campus_name(c)) order by _ss_campus_name(c)) from unnest(mine) c), '[]'),
    'reports', coalesce((select jsonb_agg(r) from jsonb_array_elements(_ss_reports()) r where dept or (r ->> 'lead')::boolean), '[]'),
    'says', _ss_report_says());
end $$;

-- One report. p_kind is a report's name from the list; p_campus is for a report made campus by campus; p_year is the
-- school year ('2026-27'), this year when empty. A report the person may not make returns null.
create or replace function ss_report(p_kind text, p_campus uuid default null, p_year text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses(); dept boolean := _ss_can('safety.view');
        yl text := coalesce(nullif(trim(p_year), ''), _ss_year_label(_ss_year_start(_ss_today()))); yr daterange;
        r jsonb := (select x from jsonb_array_elements(_ss_reports()) x where x ->> 'kind' = p_kind);
        body jsonb; confidential boolean := true; cy record; c uuid;
begin
  if r is null or cardinality(mine) = 0 then return null; end if;
  if yl !~ '^\d{4}-\d{2}$' then return null; end if;
  yr := _ss_year_of(yl);
  if not dept then
    if not (r ->> 'lead')::boolean or p_campus is null or not (p_campus = any (mine)) then return null; end if;
  end if;
  if p_campus is not null and not (r ->> 'campus')::boolean then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  perform _ss_note_read('Report: ' || p_kind, p_campus);
  select * into cy from _ss_cycle(lower(yr));

  if p_kind = 'Vulnerability assessment binder' then
    if p_campus is null then return null; end if;
    body := jsonb_build_object(
      'duties', _ss_sec_duties(p_campus, yl),
      'doors', _ss_sec_door_weeks(p_campus, yl),
      'drills', _ss_sec_drills(p_campus, yl),
      'plans', jsonb_build_object(
        'district_plan', (select jsonb_build_object('title', p.title, 'version', p.version, 'adopted_on', p.adopted_on,
            'last_review', (select max(v.reviewed_on) from ss_plan_reviews v where v.plan = p.id))
            from ss_plans p where p.kind = 'District plan' and p.status = 'Adopted' order by p.adopted_on desc limit 1),
        'campus_plan', (select jsonb_build_object('title', p.title, 'version', p.version, 'adopted_on', p.adopted_on,
            'last_review', (select max(v.reviewed_on) from ss_plan_reviews v where v.plan = p.id))
            from ss_plans p where p.kind = 'Campus plan' and p.campus = p_campus and p.status = 'Adopted' order by p.adopted_on desc limit 1),
        'site_plan', (select jsonb_build_object('drawn_on', s.drawn_on, 'true_north', s.true_north, 'door_numbers', s.door_numbers, 'in_main_office', s.in_main_office,
            'agencies', (select count(distinct x.agency) from ss_plan_shares x where x.site_plan = s.id))
            from ss_site_plans s where s.campus = p_campus and s.replaced_on is null order by s.drawn_on desc limit 1)),
      'findings', coalesce((select jsonb_agg(_ss_sec_finding(f) order by f.status, f.due_on) from ss_findings f where f.campus = p_campus and (f.status = 'Open' or f.closed_on <@ yr)), '[]'),
      'equipment', (select jsonb_build_object('in_service', count(*) filter (where e.status = 'In service'),
          'test_due', count(*) filter (where e.status = 'In service' and _ss_equipment_state(e) not in ('Ready', 'Expires soon')))
          from ss_equipment e where e.campus = p_campus),
      'team', (select jsonb_build_object('members', count(*), 'trained', count(*) filter (where m.trained_on is not null))
          from ss_team_members m join ss_teams t on t.id = m.team where t.campus = p_campus and m.left_on is null),
      'evidence', coalesce((select jsonb_agg(_ss_evidence_row(e) order by array_position(_ss_topics(), e.topic), e.dated_on desc)
          from ss_evidence e where (e.campus = p_campus or e.campus is null) and e.removed_at is null), '[]'));

  elsif p_kind = 'Intruder audit response packet' then
    body := jsonb_build_object('findings', coalesce((select jsonb_agg(_ss_sec_finding(f) order by f.status, f.due_on, f.found_on)
        from ss_findings f where f.state_finding and (p_campus is null or f.campus = p_campus) and (f.status = 'Open' or f.closed_on <@ yr)), '[]'),
      'audits', coalesce((select jsonb_agg(jsonb_build_object('kind', x.kind, 'campus_name', coalesce(_ss_campus_name(x.campus), 'District'), 'notice_on', x.notice_on,
          'report_on', x.report_on, 'findings', (select count(*) from ss_findings f where f.audit = x.id)) order by coalesce(x.report_on, x.started_on) desc)
        from ss_audits x where _ss_state_kind(x.kind) and (p_campus is null or x.campus = p_campus or x.campus is null)
          and coalesce(x.report_on, x.started_on, x.notice_on, x.created_at::date) <@ yr), '[]'),
      'finding_days', coalesce(setting_num('safety_finding_days'), 60)::int);

  elsif p_kind = 'Three-year audit workbook' then
    body := jsonb_build_object('cycle', jsonb_build_object('starts_on', cy.starts_on, 'ends_on', cy.ends_on),
      'audit', (select jsonb_build_object('started_on', x.started_on, 'finished_on', x.finished_on, 'report_on', x.report_on,
          'board_reported_on', x.board_reported_on, 'center_reported_on', x.center_reported_on, 'kept_at', x.kept_at)
          from ss_audits x where x.kind = 'District safety and security audit' and coalesce(x.started_on, x.created_at::date) between cy.starts_on and cy.ends_on
          order by coalesce(x.started_on, x.created_at::date) desc limit 1),
      'sites', coalesce((select jsonb_agg(jsonb_build_object('campus_name', coalesce(_ss_campus_name(s.campus), 'District'), 'tally', s.tally)
          order by _ss_campus_name(s.campus) nulls first)
          from (select i.campus, _ss_tally(jsonb_agg(_ss_evidence_line(i))) as tally from ss_calendar_items i
                 where i.starts_on <= cy.ends_on and i.due_on >= cy.starts_on group by i.campus) s), '[]'),
      'gaps', coalesce((select jsonb_agg(_ss_evidence_line(i) order by i.due_on, _ss_campus_name(i.campus) nulls first)
          from ss_calendar_items i where i.starts_on <= cy.ends_on and i.due_on >= cy.starts_on and i.status = 'Open' and i.due_on < _ss_today()), '[]'),
      'rule', _ss_rule('audit.cycle'));

  elsif p_kind = 'Annual requirements certification' then
    body := jsonb_build_object('certification', (select jsonb_build_object('year', x.year, 'certified_on', x.certified_on, 'certified_by', x.certified_by,
          'allotment_used_as_allowed', x.allotment_used_as_allowed, 'kept_at', x.kept_at) from ss_certifications x where x.year = yl),
      'items', coalesce((select jsonb_agg(jsonb_build_object('rule', _ss_rule(q.code),
          'tally', _ss_tally((select jsonb_agg(_ss_evidence_line(i)) from ss_calendar_items i where i.requirement = q.code and (i.year = yl or (i.period = 'Cycle' and yr && daterange(i.starts_on, i.due_on, '[]'))))))
          order by q.sort) from ss_requirements q where q.source = 'tac-103.1215'), '[]'),
      'door_weeks', coalesce((select jsonb_agg(jsonb_build_object('campus_name', _ss_campus_name(u.location), 'doors', _ss_sec_door_weeks(u.location, yl)) order by u.name)
          from org_units u where u.kind = 'campus' and u.location is not null), '[]'));

  elsif p_kind = 'Board safety report' then
    body := jsonb_build_object('campuses', coalesce((select jsonb_agg(jsonb_build_object('campus_name', _ss_campus_name(u.location),
          'duties', _ss_tally((select jsonb_agg(_ss_evidence_line(i)) from ss_calendar_items i where i.campus = u.location and i.year = yl)),
          'findings_open', (select count(*) from ss_findings f where f.campus = u.location and f.status = 'Open'),
          'findings_late', (select count(*) from ss_findings f where f.campus = u.location and f.status = 'Open' and f.due_on < _ss_today()),
          'door_weeks_missed', (_ss_sec_door_weeks(u.location, yl) ->> 'missed')::int,
          'drills_held', (select count(*) from ss_drills d where d.campus = u.location and d.status = 'Held' and d.day <@ yr),
          'equipment_due', (select count(*) from ss_equipment e where e.campus = u.location and e.status = 'In service' and _ss_equipment_state(e) not in ('Ready', 'Expires soon')),
          'coverage', (select c.how from ss_coverage c where c.campus = u.location and c.year = yl))
          order by u.name) from org_units u where u.kind = 'campus' and u.location is not null), '[]'),
      'district', _ss_tally((select jsonb_agg(_ss_evidence_line(i)) from ss_calendar_items i where i.campus is null and (i.year = yl or (i.period = 'Cycle' and yr && daterange(i.starts_on, i.due_on, '[]'))))),
      'exceptions_due', coalesce((select jsonb_agg(jsonb_build_object('campus_name', _ss_campus_name(c.campus), 'board_claimed_on', c.board_claimed_on) order by _ss_campus_name(c.campus))
          from ss_coverage c where c.year = yl and c.how = 'Good cause exception'), '[]'),
      'closed_session', 'Findings and door results are security confidential. Present them in closed session where counsel advises; this report gives counts only.');

  elsif p_kind = 'Committee packet' then
    body := jsonb_build_object('campuses', coalesce((select jsonb_agg(jsonb_build_object('campus_name', _ss_campus_name(u.location),
          'doors', _ss_sec_door_weeks(u.location, yl), 'drills', _ss_sec_drills(u.location, yl)) order by u.name)
          from org_units u where u.kind = 'campus' and u.location is not null), '[]'),
      'findings', coalesce((select jsonb_agg(_ss_sec_finding(f) order by f.due_on) from ss_findings f where f.status = 'Open'), '[]'),
      'followups', coalesce((select jsonb_agg(jsonb_build_object('campus_name', _ss_campus_name(d.campus), 'drill', d.kind, 'day', d.day, 'kind', v.kind, 'issue', v.issue)
          order by d.day) from ss_drill_reviews v join ss_drills d on d.id = v.drill where v.done_on is null), '[]'),
      'meetings', coalesce((select jsonb_agg(jsonb_build_object('term', m.term, 'meets_on', m.meets_on, 'status', m.status, 'minutes_approved_on', m.minutes_approved_on)
          order by m.meets_on) from ss_meetings m where m.year = yl), '[]'));

  elsif p_kind = 'Public verification sheet' then
    confidential := false;
    body := ss_public_sheet(yl);

  elsif p_kind = 'Safety allotment report' then
    body := jsonb_build_object('certification', (select jsonb_build_object('certified_on', x.certified_on, 'certified_by', x.certified_by,
          'allotment_used_as_allowed', x.allotment_used_as_allowed) from ss_certifications x where x.year = yl),
      'amounts', null,
      'amounts_note', 'Spending by allowed use comes from Finance. Finance does not send those amounts to this stack yet, so none are shown here.',
      'rule', _ss_rule('money.allotment'));

  elsif p_kind = 'Drill log' then
    body := jsonb_build_object('drills', coalesce((select jsonb_agg(jsonb_build_object('campus_name', _ss_campus_name(d.campus), 'kind', d.kind, 'day', d.day,
          'started_at', d.started_at, 'minutes', d.minutes, 'announced', d.announced, 'participants', d.participants,
          'accommodations_reviewed', d.accommodations_reviewed, 'led_by', _ss_person(d.led_by)) order by d.day, _ss_campus_name(d.campus), d.kind)
          from ss_drills d where d.status = 'Held' and d.day <@ yr and (p_campus is null or d.campus = p_campus)
            and (dept or d.campus = any (mine))), '[]'),
      'rules', jsonb_build_array(_ss_rule('drill.secure'), _ss_rule('drill.lockdown'), _ss_rule('drill.evacuation'), _ss_rule('drill.shelter'), _ss_rule('drill.fire')));
  end if;

  return jsonb_build_object('kind', p_kind, 'for', r ->> 'for', 'about', r ->> 'about', 'year', yl, 'campus', p_campus,
    'campus_name', case when p_campus is not null then _ss_campus_name(p_campus) end, 'made_at', now(), 'made_by', _ss_person(current_person_id()),
    'says', _ss_report_says(),
    'stamp', case when confidential then coalesce(_ss_report_stamp(), jsonb_build_object('label', 'Internal', 'says', 'For district use. Not for release.')) end,
    'watermark', case when confidential and _ss_report_stamp() is not null then _ss_watermark(p_kind) end,
    'body', body);
end $$;

-- ------------------------------------------------------------------ the public verification sheet
-- Only the facts Educ. Code 37.108(c-2) lists, as read for the design (0260, conf.public): no door, no finding, no
-- site plan, no name. Each answer says what record it comes from. Not stamped security confidential: this is what may
-- be released. Until counsel answers question C3, the sheet says the list was not copied word for word.
create or replace function ss_public_sheet(p_year text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare yl text := coalesce(nullif(trim(p_year), ''), _ss_year_label(_ss_year_start(_ss_today()))); yr daterange;
        dp ss_plans; last_review date; reviews jsonb; cy record; au ss_audits; trn ss_training_counts; pr ss_plan_requests; rail_campuses int; items jsonb;
begin
  if not _ss_can('safety.view') then return null; end if;
  if yl !~ '^\d{4}-\d{2}$' then return null; end if;
  yr := _ss_year_of(yl);
  select * into dp from ss_plans where kind = 'District plan' and status = 'Adopted' order by adopted_on desc limit 1;
  select max(v.reviewed_on), coalesce(jsonb_agg(v.reviewed_on order by v.reviewed_on desc) filter (where v.reviewed_on > _ss_today() - 366), '[]')
    into last_review, reviews from ss_plan_reviews v where v.plan = dp.id;
  select * into cy from _ss_cycle(_ss_today());
  select * into au from ss_audits x where x.kind = 'District safety and security audit' and x.finished_on is not null order by x.finished_on desc limit 1;
  select * into trn from ss_training_counts t where t.year = yl order by t.as_of desc limit 1;
  select * into pr from ss_plan_requests r order by r.received_on desc limit 1;
  select count(*) into rail_campuses from ss_campus_profile p where p.near_rail and coalesce(p.in_use, true);
  perform _ss_note_read('Public verification sheet');

  items := jsonb_build_array(
    jsonb_build_object('n', 1, 'asks', 'The district has a multihazard emergency operations plan, and the agencies it works with on it.',
      'answer', case when dp.id is null then 'No adopted district plan is on record here.' else 'Yes. Adopted ' || to_char(dp.adopted_on, 'FMMonth FMDD, YYYY') || '.' end,
      'detail', (select case when count(*) = 0 then 'No agency is on record as having received a site plan.' else 'Agencies the district shares its plans with: '
                  || string_agg(distinct x.agency, ', ') || '.' end from ss_plan_shares x),
      'from', 'Plans'),
    jsonb_build_object('n', 2, 'asks', 'The plan was reviewed within the last 12 months, and the days it was reviewed.',
      'answer', case when last_review is null then 'No review is on record.' when last_review > _ss_today() - 366 then 'Yes.' else 'No. The last review on record was ' || to_char(last_review, 'FMMonth FMDD, YYYY') || '.' end,
      'detail', case when jsonb_array_length(coalesce(reviews, '[]')) > 0 then 'Reviewed on ' ||
                  (select string_agg(to_char(x::text::date, 'FMMonth FMDD, YYYY'), ', ') from jsonb_array_elements_text(reviews) x) || '.' end,
      'from', 'Plans'),
    jsonb_build_object('n', 3, 'asks', 'The plan addresses the phases of emergency management.',
      'answer', case when dp.id is null then 'No adopted district plan is on record here.' when (dp.covers ->> 'phases')::boolean then 'Yes.'
                     when dp.covers ? 'phases' then 'The plan on record does not say it covers them.' else 'Not answered on the plan''s record.' end,
      'from', 'Plans'),
    jsonb_build_object('n', 4, 'asks', 'Employees have been trained to respond to an emergency: the kinds of training, how many were trained and who trained them.',
      'answer', case when trn.id is null then 'No training count is on record for ' || yl || '.'
                     else format('%s of %s employees who regularly work with students, as of %s.', trn.trained, trn.in_scope, to_char(trn.as_of, 'FMMonth FMDD, YYYY')) end,
      'detail', 'The count kept here is the mental health training count. The kinds of emergency training and who gave them are not kept in this stack; the district answers those from its training records.',
      'from', 'People and coverage'),
    jsonb_build_object('n', 5, 'asks', 'Each campus has held the required drills and exercises, and how often.',
      'answer', (select format('%s drills held across %s campuses in %s.', count(*), count(distinct d.campus), yl) from ss_drills d where d.status = 'Held' and d.day <@ yr),
      'detail', (select string_agg(k.kind || ': ' || k.n, '; ' order by array_position(_ss_drill_kinds(), k.kind)) || '.'
                   from (select d.kind, count(*) n from ss_drills d where d.status = 'Held' and d.day <@ yr group by d.kind) k),
      'from', 'Drills'),
    jsonb_build_object('n', 6, 'asks', 'Where required, the district has a plan for a train derailment.',
      'answer', case when rail_campuses = 0 then 'No campus is on record as within 1,000 yards of a railroad track.'
                     when dp.id is not null and (dp.covers ->> 'rail')::boolean then 'Yes.' else 'The plan on record does not say it covers this.' end,
      'from', 'Campuses and plans'),
    jsonb_build_object('n', 7, 'asks', 'The plan was sent to the Texas School Safety Center when the Center asked for it.',
      'answer', case when pr.id is null then 'The Center''s request is not on record here.' when pr.sent_on is not null then 'Yes. Sent ' || to_char(pr.sent_on, 'FMMonth FMDD, YYYY') || '.'
                     else 'Not yet sent.' end,
      'from', 'Plans'),
    jsonb_build_object('n', 8, 'asks', 'The district has corrected what the Center found in its review of the plan.',
      'answer', case when pr.id is null or pr.findings_on is null then 'No review by the Center is on record here.' when coalesce(pr.findings, 0) = 0 then 'The Center found nothing to correct.'
                     when pr.fixed_on is not null then 'Yes. Corrected ' || to_char(pr.fixed_on, 'FMMonth FMDD, YYYY') || '.' else 'Not yet corrected.' end,
      'from', 'Plans'),
    jsonb_build_object('n', 9, 'asks', 'The district completed its safety and security audit, when, whether it was reported, and whether the board''s recommendations were addressed.',
      'answer', case when au.id is null then 'No finished audit is on record here.' else 'Finished ' || to_char(au.finished_on, 'FMMonth FMDD, YYYY') || '.' end,
      'detail', case when au.id is not null then concat_ws(' ',
                  case when au.board_reported_on is not null then 'Reported to the board ' || to_char(au.board_reported_on, 'FMMonth FMDD, YYYY') || '.' else 'Not yet reported to the board.' end,
                  case when au.center_reported_on is not null then 'Reported to the Texas School Safety Center ' || to_char(au.center_reported_on, 'FMMonth FMDD, YYYY') || '.' else 'Not yet reported to the Center.' end,
                  'Whether the board''s recommendations were addressed is not kept in this stack.') end,
      'from', 'Audits'));

  return jsonb_build_object('year', yl, 'made_at', now(), 'items', items,
    'says', 'These are the facts the public may verify about the district''s emergency operations plan. Nothing else in the Safety and Security records is released from here. '
         || 'Send any other request to the district''s ' || lower(coalesce(_setting('safety_public_request_route') #>> '{}', 'Records officer')) || '.',
    'counsel', case when _ss_counsel_ok('C3') then null else 'Counsel has not confirmed that this is the full list, or its wording (question C3). The list was not copied word for word from the subsection.' end,
    'rule', _ss_rule('conf.public'));
end $$;

select _hand_functions_to_app();
