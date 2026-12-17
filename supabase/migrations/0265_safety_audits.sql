-- 0265 Safety and Security Stack, phase 5: audits, state findings and the yearly certification (docs/work-orders/2026-12-17-safety.md).
--
-- What this is: the district's own three-year safety and security audit, the state's intruder detection audits and
-- vulnerability assessments, and any other review; each finding with its owner, its deadline and the proof that
-- closes it; the corrective actions under a finding; and the yearly certification that the district meets the
-- facility and operating standards.
--
-- Rules of this phase:
--   * A finding from the state (an intruder detection audit or a vulnerability assessment) has 60 calendar days and
--     the steps TEA's report lists: a board agenda, door defects fixed, staff and substitutes trained in person, an
--     improvement plan sent to the agency, and a review at the next committee meeting. The 60 days and the steps are
--     from the agency's report, as guidance: the finding letter the district receives is what to go by.
--   * A finding closes only when each step it needs has a day and the proof is written down. A finding about a door
--     opens a deficiency (0262), and closes only after that deficiency has been re-checked and closed.
--   * A state finding asks Board and Governance for an agenda item by an event that carries ids only. The item's
--     title names the campus and nothing found there.
--   * Audits and findings are security confidential by default (counsel question C3). A campus lead sees and works
--     their own campus's findings, never the audit report.
--   * Nothing here says the district meets the law. The certification records what the district certified, on what
--     day, and where the signed copy is.

-- ------------------------------------------------------------------ authority
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('safety.audit.manage',  'Specialist', null::int, 'Safety and Security Specialist and above record audits, assessments, findings and the yearly certification'),
  ('safety.finding.work',  'Specialist', null, 'Safety and Security Specialist and above work a finding''s steps and corrective actions and close it with its proof. A principal or assistant principal does the same for their own campus''s findings')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'safety' where action like 'safety.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'safety');

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'safety_finding_days', '60', 'From TEA''s report on 2024-2025 monitoring, as guidance. The finding letter the district receives sets the deadline that counts.',
  'Safety and Security', 'Days to correct a state finding', 'How many calendar days after a state finding its steps are due. Change it only when a finding letter gives another number.',
  'number', 'department:safety', 10, 365 from organizations o
on conflict (org_id, key) do nothing;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('safety.finding_opened', 'safety', 'A finding was recorded at your campus', false, '{inapp}', 'A finding at {campus}',
   'A finding was recorded at {campus}. Its steps are due by {due}. Open Safety and Security to see what it asks.', '#/safety/audits')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ tables
create table ss_audits (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('District safety and security audit', 'Intruder detection audit', 'District vulnerability assessment', 'Other review')),
  title text check (length(title) <= 200),
  campus uuid references records(id),                               -- null: district-wide
  notice_on date,                                                    -- an intruder detection audit: the day the superintendent was told
  started_on date, finished_on date,
  report_on date,                                                    -- the day the report came, or was finished
  board_reported_on date, center_reported_on date,                   -- the district audit is reported to the board and to the Center
  kept_at text check (length(kept_at) <= 300),                       -- where the report is kept. Never its text
  note text check (length(note) <= 1000),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz
);
create table ss_findings (
  id uuid primary key default gen_random_uuid(),
  audit uuid not null references ss_audits(id),
  campus uuid references records(id),
  area text not null check (area in ('Access control', 'Doors', 'Communication', 'Training', 'Plans', 'Drills', 'Equipment', 'Other')),
  summary text not null check (length(trim(summary)) between 10 and 500),   -- what was found, in a line. Never a person's name
  found_on date not null, due_on date not null,
  state_finding boolean not null default false,                      -- from an intruder detection audit or a vulnerability assessment
  owner uuid references people(id),
  door uuid references ss_doors(id), deficiency uuid references ss_deficiencies(id),
  board_item_on date, doors_fixed_on date, staff_trained_on date, plan_sent_on date, committee_reviewed_on date,
  event bigint,
  status text not null default 'Open' check (status in ('Open', 'Closed')),
  proof text check (length(proof) <= 1000),
  closed_by uuid references people(id), closed_on date,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz,
  check (status <> 'Closed' or (closed_on is not null and length(trim(coalesce(proof, ''))) >= 10))
);
create table ss_actions (                                           -- corrective actions under a finding
  id uuid primary key default gen_random_uuid(),
  finding uuid not null references ss_findings(id),
  what text not null check (length(trim(what)) between 5 and 300),
  owner uuid references people(id), due_on date,
  done_on date, done_by uuid references people(id), note text check (length(note) <= 500),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table ss_certifications (                                    -- the yearly certification (19 TAC 103.1215)
  id uuid primary key default gen_random_uuid(),
  year text not null,
  certified_on date not null,
  certified_by text not null check (length(trim(certified_by)) between 3 and 200),   -- who signed it, by title
  allotment_used_as_allowed boolean,                                 -- the audit certifies the allotment was spent only as the law allows
  kept_at text check (length(kept_at) <= 300),
  note text check (length(note) <= 1000),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['ss_audits', 'ss_findings', 'ss_actions', 'ss_certifications']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['ss_audits', 'ss_findings', 'ss_actions', 'ss_certifications']::regclass[]) t;
create index on ss_audits (kind, report_on); create index on ss_findings (campus, status, due_on); create index on ss_findings (deficiency); create index on ss_actions (finding);
create unique index ss_certifications_year on ss_certifications (org_id, year);
revoke select on ss_audits, ss_findings, ss_actions, ss_certifications from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _ss_campus_actions() returns text[] language sql immutable set search_path = public as $$
  select array['safety.view', 'safety.calendar.complete', 'safety.door.manage', 'safety.inspection.record', 'safety.deficiency.work', 'safety.drill.record',
               'safety.plan.manage', 'safety.finding.work']
$$;
create or replace function _ss_state_kind(p_kind text) returns boolean language sql immutable set search_path = public as $$
  select p_kind in ('Intruder detection audit', 'District vulnerability assessment')
$$;
-- The steps a finding still needs, in the order TEA's report gives them. A district finding needs only its proof.
create or replace function _ss_finding_open_steps(f ss_findings) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(s.step order by s.n), '[]') from (values
      (1, 'Put it on a board agenda', f.state_finding and f.board_item_on is null),
      (2, 'Fix the door defects', f.state_finding and f.area = 'Doors' and f.doors_fixed_on is null),
      (3, 'Train staff and substitutes in person', f.state_finding and f.staff_trained_on is null),
      (4, 'Send the agency an improvement plan', f.state_finding and f.plan_sent_on is null),
      (5, 'Review it at the next committee meeting', f.state_finding and f.committee_reviewed_on is null),
      (6, 'Re-check the door and close its report', f.deficiency is not null and coalesce((select d.status from ss_deficiencies d where d.id = f.deficiency), '') not in ('Closed', 'Not a deficiency')),
      (7, 'Finish the corrective actions', exists (select 1 from ss_actions a where a.finding = f.id and a.done_on is null))) s(n, step, open)
   where s.open
$$;
create or replace function _ss_sees_finding(f ss_findings) returns boolean language sql stable security definer set search_path = public as $$
  select _ss_can('safety.view') or (f.campus is not null and _ss_campus_lead(f.campus))
$$;
revoke all on function _ss_state_kind(text), _ss_finding_open_steps(ss_findings), _ss_sees_finding(ss_findings) from public, anon, authenticated;

-- ------------------------------------------------------------------ audits
-- p_fields: kind, title, campus, notice_on, started_on, finished_on, report_on, board_reported_on, center_reported_on, kept_at, note.
create or replace function ss_save_audit(p_id uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.audit.manage', 'safety'); f jsonb := coalesce(p_fields, '{}'); x ss_audits; id_ uuid; k text := nullif(trim(f ->> 'kind'), '');
        camp uuid := _ss_uuid(f ->> 'campus'); br date := _ss_date(f ->> 'board_reported_on'); cr date := _ss_date(f ->> 'center_reported_on'); item uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then
    select * into x from ss_audits where id = p_id;
    if x.id is null then return refuse('safety.audit.manage', 'No such audit.'); end if;
    k := x.kind;
  end if;
  if k is null or k not in ('District safety and security audit', 'Intruder detection audit', 'District vulnerability assessment', 'Other review') then
    return refuse('safety.audit.manage', 'Choose what kind of audit or assessment it is.'); end if;
  if camp is not null and not _ss_campus_ok(camp) then return refuse('safety.audit.manage', 'No such campus.'); end if;
  if greatest(_ss_date(f ->> 'notice_on'), _ss_date(f ->> 'started_on'), _ss_date(f ->> 'finished_on'), _ss_date(f ->> 'report_on'), br, cr) > _ss_today() then
    return refuse('safety.audit.manage', 'Record a day once it has come.'); end if;
  if length(coalesce(f ->> 'kept_at', '')) > 300 then return refuse('safety.audit.manage', 'Say where the report is kept in 300 characters or fewer. Do not paste it.'); end if;
  if p_id is null then
    insert into ss_audits (kind, title, campus, notice_on, started_on, finished_on, report_on, board_reported_on, center_reported_on, kept_at, note, created_by)
      values (k, nullif(trim(f ->> 'title'), ''), camp, _ss_date(f ->> 'notice_on'), _ss_date(f ->> 'started_on'), _ss_date(f ->> 'finished_on'), _ss_date(f ->> 'report_on'),
              br, cr, nullif(trim(f ->> 'kept_at'), ''), nullif(trim(f ->> 'note'), ''), current_person_id()) returning id into id_;
  else
    update ss_audits set title = nullif(trim(f ->> 'title'), ''), campus = camp, notice_on = _ss_date(f ->> 'notice_on'), started_on = _ss_date(f ->> 'started_on'),
           finished_on = _ss_date(f ->> 'finished_on'), report_on = _ss_date(f ->> 'report_on'), board_reported_on = br, center_reported_on = cr,
           kept_at = nullif(trim(f ->> 'kept_at'), ''), note = nullif(trim(f ->> 'note'), ''), updated_by = current_person_id(), updated_at = now()
     where id = p_id returning id into id_;
  end if;
  -- The district's audit answers its three-year duty once it is reported to the board and to the Center.
  if k = 'District safety and security audit' then
    perform _ss_untick('District audit', id_);
    if br is not null and cr is not null then
      item := _ss_tick('audit.cycle', null, greatest(br, cr), 'District audit', id_, format('Audit reported to the board on %s and to the Center on %s',
        to_char(br, 'FMMonth FMDD, YYYY'), to_char(cr, 'FMMonth FMDD, YYYY')));
    end if;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_, 'counted', item is not null);
end $$;

-- ------------------------------------------------------------------ findings
-- Asks Board and Governance for an agenda item. Ids only.
create or replace function _ss_send_finding(p_id uuid) returns bigint language plpgsql security definer set search_path = public as $$
declare f ss_findings; ev bigint;
begin
  select * into f from ss_findings where id = p_id;
  ev := _publish('safety.finding.board_item_due', jsonb_build_object('finding', f.id, 'campus', f.campus, 'due_on', f.due_on), null);
  update ss_findings set event = ev where id = p_id;
  return ev;
end $$;
revoke all on function _ss_send_finding(uuid) from public, anon, authenticated;

-- p_fields: campus, area, summary, found_on, due_on, owner, door, problem (for a door finding).
create or replace function ss_add_finding(p_audit uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.audit.manage', 'safety'); f jsonb := coalesce(p_fields, '{}'); x ss_audits; id_ uuid; camp uuid := _ss_uuid(f ->> 'campus');
        found date := _ss_date(f ->> 'found_on'); due date := _ss_date(f ->> 'due_on'); area_ text := nullif(trim(f ->> 'area'), ''); st boolean;
        door_ uuid := _ss_uuid(f ->> 'door'); prob text := coalesce(nullif(trim(f ->> 'problem'), ''), 'Other'); def uuid; own uuid := _ss_uuid(f ->> 'owner');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into x from ss_audits where id = p_audit;
  if x.id is null then return refuse('safety.audit.manage', 'No such audit.'); end if;
  camp := coalesce(camp, x.campus);
  if camp is not null and not _ss_campus_ok(camp) then return refuse('safety.audit.manage', 'No such campus.'); end if;
  if area_ is null or area_ not in ('Access control', 'Doors', 'Communication', 'Training', 'Plans', 'Drills', 'Equipment', 'Other') then
    return refuse('safety.audit.manage', 'Choose what the finding is about.'); end if;
  if length(trim(coalesce(f ->> 'summary', ''))) < 10 then return refuse('safety.audit.manage', 'Say what was found in a sentence. Do not name anyone.'); end if;
  if length(f ->> 'summary') > 500 then return refuse('safety.audit.manage', 'Keep what was found to 500 characters.'); end if;
  if found is null or found > _ss_today() then return refuse('safety.audit.manage', 'Give the day of the finding.'); end if;
  st := _ss_state_kind(x.kind);
  due := coalesce(due, found + case when st then coalesce(setting_num('safety_finding_days'), 60)::int else 90 end);
  if due < found then return refuse('safety.audit.manage', 'A finding is due after the day it was found.'); end if;
  if door_ is not null and (camp is null or not exists (select 1 from ss_doors d where d.id = door_ and d.campus = camp)) then
    return refuse('safety.audit.manage', 'Choose a door on that campus''s register.'); end if;
  if own is not null and not exists (select 1 from people p where p.id = own and p.active) then return refuse('safety.audit.manage', 'No such person.'); end if;
  insert into ss_findings (audit, campus, area, summary, found_on, due_on, state_finding, owner, door, created_by)
    values (p_audit, camp, area_, trim(f ->> 'summary'), found, due, st, coalesce(own, _ss_campus_head(camp)), door_, current_person_id()) returning id into id_;
  -- A door the audit found wrong is a deficiency like any other, and is repaired and re-checked the same way.
  if door_ is not null then
    if prob not in ('Unlocked', 'Does not latch', 'Does not close', 'Propped open', 'Number missing', 'Lock or hardware broken', 'Other') then prob := 'Other'; end if;
    def := _ss_open_deficiency(camp, door_, null, 'Audit finding', null, prob, trim(f ->> 'summary'), null);
    update ss_findings set deficiency = def where id = id_;
  end if;
  if st then perform _ss_send_finding(id_); end if;
  if camp is not null and _ss_campus_head(camp) is not null and _ss_campus_head(camp) is distinct from current_person_id() then
    perform notify(_ss_campus_head(camp), 'safety.finding_opened', jsonb_build_object('campus', _ss_campus_name(camp), 'due', to_char(due, 'FMMonth FMDD')), null);
  end if;
  return jsonb_build_object('allowed', true, 'id', id_, 'due_on', due, 'deficiency', def);
end $$;

-- Record a step's day. p_step: board_item, doors_fixed, staff_trained, plan_sent, committee_reviewed. p_on null takes it back.
create or replace function ss_finding_step(p_id uuid, p_step text, p_on date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f ss_findings; a jsonb;
begin
  select * into f from ss_findings where id = p_id;
  if f.id is null or not _ss_sees_finding(f) then return refuse('safety.finding.work', 'No such finding.'); end if;
  a := _ss_allow('safety.finding.work', f.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if f.status = 'Closed' then return refuse('safety.finding.work', 'This finding is closed.', p_id::text); end if;
  if p_step is null or p_step not in ('board_item', 'doors_fixed', 'staff_trained', 'plan_sent', 'committee_reviewed') then
    return refuse('safety.finding.work', 'Choose the step.'); end if;
  if p_on > _ss_today() or p_on < f.found_on then return refuse('safety.finding.work', 'Give the day it was done: on or after the finding, and not ahead.'); end if;
  execute format('update ss_findings set %I = $1, updated_by = $2, updated_at = now() where id = $3', p_step || '_on') using p_on, current_person_id(), p_id;
  return jsonb_build_object('allowed', true, 'id', p_id, 'open_steps', (select _ss_finding_open_steps(x) from ss_findings x where x.id = p_id));
end $$;

-- A corrective action under a finding. p_done: mark it done with a note.
create or replace function ss_save_action(p_id uuid, p_finding uuid, p_what text, p_owner uuid default null, p_due_on date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f ss_findings; a jsonb; id_ uuid;
begin
  select * into f from ss_findings where id = coalesce(p_finding, (select finding from ss_actions where id = p_id));
  if f.id is null or not _ss_sees_finding(f) then return refuse('safety.finding.work', 'No such finding.'); end if;
  a := _ss_allow('safety.finding.work', f.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if f.status = 'Closed' then return refuse('safety.finding.work', 'This finding is closed.'); end if;
  if length(trim(coalesce(p_what, ''))) < 5 then return refuse('safety.finding.work', 'Say what will be done.'); end if;
  if p_id is null then
    insert into ss_actions (finding, what, owner, due_on, created_by) values (f.id, trim(p_what), p_owner, p_due_on, current_person_id()) returning id into id_;
  else
    update ss_actions set what = trim(p_what), owner = p_owner, due_on = p_due_on where id = p_id and done_on is null returning id into id_;
    if id_ is null then return refuse('safety.finding.work', 'This action is done.'); end if;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
create or replace function ss_finish_action(p_id uuid, p_on date, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare x ss_actions; f ss_findings; a jsonb;
begin
  select * into x from ss_actions where id = p_id;
  select * into f from ss_findings where id = x.finding;
  if x.id is null or not _ss_sees_finding(f) then return refuse('safety.finding.work', 'No such action.'); end if;
  a := _ss_allow('safety.finding.work', f.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if x.done_on is not null then return refuse('safety.finding.work', 'This action is done.'); end if;
  if p_on is null or p_on > _ss_today() then return refuse('safety.finding.work', 'Give the day it was done.'); end if;
  if length(trim(coalesce(p_note, ''))) < 5 then return refuse('safety.finding.work', 'Say what was done.'); end if;
  update ss_actions set done_on = p_on, done_by = current_person_id(), note = trim(p_note) where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- Close a finding with its proof, once nothing it needs is still open.
create or replace function ss_close_finding(p_id uuid, p_proof text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f ss_findings; a jsonb; open_ jsonb;
begin
  select * into f from ss_findings where id = p_id;
  if f.id is null or not _ss_sees_finding(f) then return refuse('safety.finding.work', 'No such finding.'); end if;
  a := _ss_allow('safety.finding.work', f.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if f.status = 'Closed' then return refuse('safety.finding.work', 'This finding is closed.', p_id::text); end if;
  open_ := _ss_finding_open_steps(f);
  if jsonb_array_length(open_) > 0 then
    return refuse('safety.finding.work', 'Still to do before it closes: ' || (select string_agg(lower(s), '; ') from jsonb_array_elements_text(open_) s) || '.', p_id::text); end if;
  if length(trim(coalesce(p_proof, ''))) < 10 then return refuse('safety.finding.work', 'Say what proves it was corrected and where that record is kept.'); end if;
  update ss_findings set status = 'Closed', proof = trim(p_proof), closed_by = current_person_id(), closed_on = _ss_today(), updated_by = current_person_id(), updated_at = now() where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- ------------------------------------------------------------------ the yearly certification
create or replace function ss_certify(p_on date, p_certified_by text, p_allotment boolean, p_kept_at text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.audit.manage', 'safety'); id_ uuid; yr text; item uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_on is null or p_on > _ss_today() then return refuse('safety.audit.manage', 'Give the day it was certified.'); end if;
  if length(trim(coalesce(p_certified_by, ''))) < 3 then return refuse('safety.audit.manage', 'Say who signed it, by title.'); end if;
  if length(trim(coalesce(p_kept_at, ''))) < 3 then return refuse('safety.audit.manage', 'Say where the signed certification is kept. The rule asks the district to keep it.'); end if;
  yr := _ss_year_label(_ss_year_start(p_on));
  if exists (select 1 from ss_certifications where year = yr) then return refuse('safety.audit.manage', 'The ' || yr || ' certification is on record.'); end if;
  insert into ss_certifications (year, certified_on, certified_by, allotment_used_as_allowed, kept_at, note, created_by)
    values (yr, p_on, trim(p_certified_by), p_allotment, trim(p_kept_at), nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  item := _ss_tick('cert.annual', null, p_on, 'Certification', id_, format('Certified on %s by %s', to_char(p_on, 'FMMonth FMDD, YYYY'), trim(p_certified_by)));
  return jsonb_build_object('allowed', true, 'id', id_, 'counted', item is not null);
end $$;

-- ------------------------------------------------------------------ Board and Governance
-- A state finding asks for a board agenda item. The title names the campus; what was found stays in Safety.
create or replace function governance_on_safety_finding(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb;
begin
  select payload into e from events where id = p_event;
  perform _gov_propose(p_event, 'safety_finding', e ->> 'finding',
    'School safety: corrective action plan for a state finding' || coalesce(' at ' || _ss_campus_name((e ->> 'campus')::uuid), ''), 'information', 'Safety and Security', null,
    format('Safety and Security recorded a finding from a state audit or assessment. TEA''s guidance asks that it be on a board agenda within 60 days; its steps are due by %s.',
      to_char((e ->> 'due_on')::date, 'FMMonth FMDD, YYYY')),
    'Receive the corrective action plan. The finding itself is security confidential and is presented as the district''s counsel advises.');
end $$;
revoke all on function governance_on_safety_finding(bigint) from public, anon, authenticated;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('governance', 'safety.finding.board_item_due', 'Propose a board item for a state finding on school safety', 'governance_on_safety_finding')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- ------------------------------------------------------------------ reads
create or replace function _ss_finding(f ss_findings) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', f.id, 'audit', f.audit, 'audit_kind', (select x.kind from ss_audits x where x.id = f.audit),
    'campus', f.campus, 'campus_name', coalesce(_ss_campus_name(f.campus), 'District'), 'area', f.area, 'summary', f.summary, 'found_on', f.found_on, 'due_on', f.due_on,
    'state_finding', f.state_finding, 'owner', f.owner, 'owner_name', _ss_person(f.owner), 'door', _ss_door_label(f.door), 'deficiency', f.deficiency,
    'deficiency_status', (select d.status from ss_deficiencies d where d.id = f.deficiency),
    'steps', jsonb_build_object('board_item', f.board_item_on, 'doors_fixed', f.doors_fixed_on, 'staff_trained', f.staff_trained_on, 'plan_sent', f.plan_sent_on,
      'committee_reviewed', f.committee_reviewed_on),
    'open_steps', _ss_finding_open_steps(f), 'status', f.status, 'proof', f.proof, 'closed_by', _ss_person(f.closed_by), 'closed_on', f.closed_on,
    'late', f.status = 'Open' and f.due_on < _ss_today(), 'days_left', case when f.status = 'Open' then f.due_on - _ss_today() end,
    'board_item', (select jsonb_build_object('status', i.status, 'title', i.title) from agenda_items i where i.source_kind = 'safety_finding' and i.source_ref = f.id::text limit 1),
    'actions', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'what', x.what, 'owner', _ss_person(x.owner), 'due_on', x.due_on, 'done_on', x.done_on,
        'done_by', _ss_person(x.done_by), 'note', x.note) order by x.done_on nulls first, x.due_on nulls last, x.created_at) from ss_actions x where x.finding = f.id), '[]'))
$$;
revoke all on function _ss_finding(ss_findings) from public, anon, authenticated;

-- Audits and their findings, for the department.
create or replace function ss_audits() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _ss_can('safety.view') then return null; end if;
  perform _ss_note_read('Audits and findings');
  return jsonb_build_object('today', _ss_today(), 'stamp', _ss_stamp('Audits'), 'can', jsonb_build_object('manage', _ss_can('safety.audit.manage'), 'work', _ss_can('safety.finding.work')),
    'cycle', (select jsonb_build_object('starts_on', c.starts_on, 'ends_on', c.ends_on) from _ss_cycle(_ss_today()) c),
    'finding_days', coalesce(setting_num('safety_finding_days'), 60)::int,
    'rules', jsonb_build_array(_ss_rule('audit.cycle'), _ss_rule('monitor.ida'), _ss_rule('monitor.dva'), _ss_rule('monitor.corrective'), _ss_rule('cert.annual'), _ss_rule('money.allotment')),
    'kinds', jsonb_build_array('District safety and security audit', 'Intruder detection audit', 'District vulnerability assessment', 'Other review'),
    'areas', jsonb_build_array('Access control', 'Doors', 'Communication', 'Training', 'Plans', 'Drills', 'Equipment', 'Other'),
    'certifications', coalesce((select jsonb_agg(jsonb_build_object('year', c.year, 'certified_on', c.certified_on, 'certified_by', c.certified_by,
        'allotment_used_as_allowed', c.allotment_used_as_allowed, 'kept_at', c.kept_at, 'note', c.note) order by c.year desc) from ss_certifications c), '[]'),
    'certified_this_year', exists (select 1 from ss_certifications c where c.year = _ss_year_label(_ss_year_start(_ss_today()))),
    'audits', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'title', x.title, 'campus', x.campus, 'campus_name', coalesce(_ss_campus_name(x.campus), 'District'),
          'notice_on', x.notice_on, 'started_on', x.started_on, 'finished_on', x.finished_on, 'report_on', x.report_on, 'board_reported_on', x.board_reported_on,
          'center_reported_on', x.center_reported_on, 'kept_at', x.kept_at, 'note', x.note, 'state', _ss_state_kind(x.kind),
          'findings', coalesce((select jsonb_agg(_ss_finding(f) order by f.status, f.due_on) from ss_findings f where f.audit = x.id), '[]'))
        order by coalesce(x.report_on, x.started_on, x.created_at::date) desc) from ss_audits x), '[]'));
end $$;

-- Findings the person may work. p_show: 'Open' (default), 'Closed', 'All'.
create or replace function ss_findings(p_campus uuid default null, p_show text default 'Open') returns jsonb language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses(); dept boolean := _ss_can('safety.view');
begin
  if cardinality(mine) = 0 then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  perform _ss_note_read('Findings', p_campus);
  return jsonb_build_object('today', _ss_today(), 'show', coalesce(p_show, 'Open'), 'stamp', _ss_stamp('Findings'),
    'can', jsonb_build_object('work', _ss_can('safety.finding.work') or not dept),
    'rule', _ss_rule('monitor.corrective'),
    'findings', coalesce((select jsonb_agg(_ss_finding(f) order by f.status, f.due_on) from ss_findings f
       where (f.campus = any (mine) or (dept and f.campus is null)) and (p_campus is null or f.campus = p_campus)
         and case coalesce(p_show, 'Open') when 'Open' then f.status = 'Open' when 'Closed' then f.status = 'Closed' else true end), '[]'));
end $$;

-- ------------------------------------------------------------------ Today
create or replace function _ss_today_findings(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('open', count(*) filter (where f.status = 'Open'), 'late', count(*) filter (where f.status = 'Open' and f.due_on < _ss_today()),
    'next_due', min(f.due_on) filter (where f.status = 'Open'))
    from ss_findings f where f.campus is not distinct from p_campus
$$;
revoke all on function _ss_today_findings(uuid) from public, anon, authenticated;
create or replace function _ss_today_more(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('doors', _ss_today_doors(p_campus), 'drills', _ss_today_drills(p_campus), 'plans', _ss_today_plans(p_campus), 'findings', _ss_today_findings(p_campus))
$$;
create or replace function _ss_today_district_more() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('plans', _ss_today_district_plans(), 'findings', _ss_today_findings(null),
    'certified_this_year', exists (select 1 from ss_certifications c where c.year = _ss_year_label(_ss_year_start(_ss_today()))))
$$;

select _hand_functions_to_app();
