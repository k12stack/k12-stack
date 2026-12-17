-- 0267 Safety and Security Stack, phase 7: threat assessment teams and the process log
-- (docs/work-orders/2026-12-17-safety.md; design in docs/design/safety.md).
--
-- What this is: a team for each campus (Educ. Code 37.115(c)) with each member's training and FERPA designation,
-- and a process log that shows each step the law requires of an assessment happened and on what day. The case itself
-- is worked and kept in the Texas Education Agency's Sentinel system (19 TAC 103.1213). This stack holds no case.
--
-- Rules of this phase:
--   * The process log holds dates, yes-or-no answers, one outcome category and the Sentinel reference. It has no
--     column for a student's name, a student id or a narrative, and the Sentinel reference is letters, digits and
--     dashes only (design decision S2: track the process only).
--   * The log opens only to a person holding a named grant to the threat process log for that campus (0261), and to
--     the superintendent after acknowledging the student-record notice (0224). Holding a role in the department, or
--     being the principal, is not a grant. Every read is written down, whoever reads.
--   * A person without the grant cannot learn whether an assessment exists. The read returns nothing at all, Today
--     carries no count, and every refusal reads the same whether or not the entry exists.
--   * Nothing about an assessment goes into a notification, an event, a search, an export or an outside model.
--     Missed steps show only on the Today of a person who may open the log.
--   * Counsel question C1 is open. The default treats the log as an education record kept with the student record's
--     retention (37.115(j-1): until the student turns 24) and limited to the campus team. Nothing is deleted.
--   * How many days a step may wait before it shows as late is the district's practice, a setting, not a rule. A
--     serious risk is late the moment it is recorded without the day the superintendent was told (37.115(h)).

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('safety.team.manage', 'Specialist', null::int, 'Safety and Security Specialist and above keep each campus''s threat assessment team: who serves, their training and designation. A principal or assistant principal does the same for their own campus. This does not open the process log')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'safety' where action like 'safety.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'safety');

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'safety_threat_step_days', '5', 'The district''s own practice. Educ. Code 37.115 says what must happen, not in how many days, except that a serious risk is reported to the superintendent at once.',
  'Safety and Security', 'Days before a threat assessment step shows as late', 'How many days after an entry is opened a required step may stay open before it shows as late on the team''s Today.',
  'number', 'department:safety', 1, 30 from organizations o
on conflict (org_id, key) do nothing;

-- ------------------------------------------------------------------ tables
create table ss_teams (                                            -- one per campus
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  board_action_on date,                                            -- the day the board set the team up
  kept_at text check (length(kept_at) <= 300),                     -- where the board's action is kept
  note text check (length(note) <= 500),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz
);
create table ss_team_members (
  id uuid primary key default gen_random_uuid(),
  team uuid not null references ss_teams(id),
  person uuid not null references people(id),                      -- a staff member, never a student
  role text not null check (role in ('Chair', 'Administrator', 'Counselor', 'Teacher', 'Special education', 'Law enforcement', 'Mental health professional', 'Other')),
  designation text not null default 'District employee' check (designation in ('District employee', 'Outside member serving as a school official')),
  trained_on date,                                                 -- Texas School Safety Center or service center training
  trained_by text check (trained_by in ('Texas School Safety Center', 'Education service center')),
  joined_on date not null, left_on date,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check ((trained_on is null) = (trained_by is null)), check (left_on is null or left_on >= joined_on)
);
create table ss_bta_log (                                          -- process only: no name, no student id, no narrative
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  opened_on date not null,                                         -- the day the team took the referral
  sentinel_ref text check (sentinel_ref ~ '^[A-Za-z0-9-]{1,40}$'), -- the case's reference in Sentinel, nothing else
  parent_notified_on date,                                         -- 37.115(f-1): told before the assessment
  parent_invited_on date,                                          -- invited to take part
  assessed_on date,
  special_education boolean,                                       -- null: not yet known
  sped_member_on date,                                             -- a member who knows the disability joined
  referred_on date, consent_on date,                               -- a mental health referral, and the consent before it
  outcome text check (outcome in ('Not a serious risk', 'Serious risk')),
  outcome_on date,
  superintendent_told_on date,                                     -- 37.115(h): at once, for a serious risk
  threat_to_campus boolean, staff_told_on date,                    -- teaching staff told, as soon as safe and practicable
  findings_shared_on date,                                         -- 37.115(f-2): findings given to the parent
  sentinel_on date,                                                -- conducted and reported in Sentinel (103.1213)
  closed_on date,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz,
  check ((outcome is null) = (outcome_on is null))
);
select _org_table(t) from unnest(array['ss_teams', 'ss_team_members', 'ss_bta_log']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['ss_teams', 'ss_team_members', 'ss_bta_log']::regclass[]) t;
create unique index ss_teams_campus on ss_teams (org_id, campus);
create unique index ss_team_members_current on ss_team_members (team, person) where left_on is null;
create index on ss_bta_log (campus, closed_on);
revoke select on ss_teams, ss_team_members, ss_bta_log from authenticated;
comment on table ss_bta_log is 'A threat assessment''s process steps and their days. No student, no narrative: the case is in Sentinel. Opens only by a named grant (0261).';

-- ------------------------------------------------------------------ helpers
create or replace function _ss_campus_actions() returns text[] language sql immutable set search_path = public as $$
  select array['safety.view', 'safety.calendar.complete', 'safety.door.manage', 'safety.inspection.record', 'safety.deficiency.work', 'safety.drill.record',
               'safety.plan.manage', 'safety.finding.work', 'safety.equipment.manage', 'safety.equipment.test', 'safety.team.manage']
$$;
-- The superintendent reads the log as an education record: level 5, with the student-record notice acknowledged.
create or replace function _ss_threat_superintendent() returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from people p where p.id = current_person_id() and p.active and p.level = 5) and record_notice_ok('student')
$$;
-- May the person open this campus's log? Only by a grant made by name, or as the superintendent, reading.
create or replace function _ss_threat_open(p_campus uuid) returns boolean language sql stable security definer set search_path = public as $$
  select p_campus is not null and (_ss_has_grant('Threat process log', p_campus) or _ss_threat_superintendent())
$$;
-- A write to the log: the named grant for the campus, and nothing else. The same words whether the entry exists or not.
create or replace function _ss_threat_allow(p_action text, p_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if p_campus is not null and _ss_has_grant('Threat process log', p_campus) then
    perform write_audit(p_action, 'Allowed', 'named grant to the threat process log');
    return jsonb_build_object('allowed', true, 'reason', null);
  end if;
  perform write_audit(p_action, 'Denied', 'no named grant to the threat process log');
  return jsonb_build_object('allowed', false, 'reason', 'This needs a grant to the threat process log for the campus, given by name. Ask the Safety and Security Director.');
end $$;
-- Every read of the log is written down, the grant holder's as much as the superintendent's.
create or replace function _ss_threat_read(p_campus uuid) returns void language sql security definer set search_path = public as $$
  insert into ss_access_log (person, what, campus, reason) values (current_person_id(), 'Threat process log', p_campus,
    case when _ss_has_grant('Threat process log', p_campus) then 'Named grant' else 'Superintendent' end)
$$;

-- The steps of one entry, each with whether the law asks for it here, its day and its state.
create or replace function _ss_threat_steps(b ss_bta_log) returns jsonb language sql stable security definer set search_path = public as $$
  with s(n, step, label, rule, needed, done_on, late_when) as (values
    (1, 'parent_notified_on', 'Parent told before the assessment', 'threat.parent', true, b.parent_notified_on,
        b.parent_notified_on > b.assessed_on or (b.parent_notified_on is null and b.assessed_on is not null)),
    (2, 'parent_invited_on', 'Parent invited to take part', 'threat.parent', true, b.parent_invited_on, false),
    (3, 'assessed_on', 'Assessment held', 'threat.sentinel', true, b.assessed_on, false),
    (4, 'sped_member_on', 'A member who knows the student''s disability joined', 'threat.sped', coalesce(b.special_education, false), b.sped_member_on,
        b.sped_member_on > b.assessed_on),
    (5, 'consent_on', 'Consent before the mental health referral', 'threat.parent', b.referred_on is not null, b.consent_on,
        b.consent_on > b.referred_on or (b.consent_on is null and b.referred_on is not null)),
    (6, 'superintendent_told_on', 'Superintendent told of the serious risk', 'threat.serious', b.outcome = 'Serious risk', b.superintendent_told_on,
        (b.outcome = 'Serious risk' and b.superintendent_told_on is null) or b.superintendent_told_on > b.outcome_on),
    (7, 'staff_told_on', 'Teaching staff told of the threat to the campus', 'threat.staff', coalesce(b.threat_to_campus, false), b.staff_told_on, false),
    (8, 'findings_shared_on', 'Findings given to the parent', 'threat.parent', b.outcome is not null, b.findings_shared_on, false),
    (9, 'sentinel_on', 'Conducted and reported in Sentinel', 'threat.sentinel', true, b.sentinel_on, false))
  select jsonb_agg(jsonb_build_object('step', s.step, 'label', s.label, 'rule', s.rule, 'needed', s.needed, 'done_on', s.done_on,
    'state', case when not s.needed then 'Not needed'
                  when coalesce(s.late_when, false) then 'Late'
                  when s.done_on is not null then 'Done'
                  when b.closed_on is null and b.opened_on + coalesce(setting_num('safety_threat_step_days'), 5)::int < _ss_today() then 'Late'
                  else 'Open' end) order by s.n)
    from s
$$;
create or replace function _ss_threat_entry(b ss_bta_log) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', b.id, 'campus', b.campus, 'campus_name', _ss_campus_name(b.campus), 'opened_on', b.opened_on, 'sentinel_ref', b.sentinel_ref,
    'special_education', b.special_education, 'referred_on', b.referred_on, 'outcome', b.outcome, 'outcome_on', b.outcome_on,
    'threat_to_campus', b.threat_to_campus, 'closed_on', b.closed_on, 'steps', _ss_threat_steps(b),
    'late', (select count(*) from jsonb_array_elements(_ss_threat_steps(b)) x where x ->> 'state' = 'Late'),
    'open_steps', (select count(*) from jsonb_array_elements(_ss_threat_steps(b)) x where x ->> 'state' in ('Open', 'Late')))
$$;
revoke all on function _ss_threat_superintendent(), _ss_threat_open(uuid), _ss_threat_allow(text, uuid), _ss_threat_read(uuid),
  _ss_threat_steps(ss_bta_log), _ss_threat_entry(ss_bta_log) from public, anon, authenticated;

-- ------------------------------------------------------------------ the team
-- p_fields: board_action_on, kept_at, note.
create or replace function ss_save_team(p_campus uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; f jsonb := coalesce(p_fields, '{}'); id_ uuid; bd date := _ss_date(f ->> 'board_action_on');
begin
  if p_campus is null or not _ss_campus_ok(p_campus) then return refuse('safety.team.manage', 'No such campus.'); end if;
  a := _ss_allow('safety.team.manage', p_campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if nullif(f ->> 'board_action_on', '') is not null and bd is null then return refuse('safety.team.manage', 'Give the board''s day as a date.'); end if;
  if bd > _ss_today() then return refuse('safety.team.manage', 'Record the board''s day once it has come.'); end if;
  insert into ss_teams (campus, board_action_on, kept_at, note, created_by)
  values (p_campus, bd, nullif(trim(f ->> 'kept_at'), ''), nullif(trim(f ->> 'note'), ''), current_person_id())
  on conflict (org_id, campus) do update set board_action_on = excluded.board_action_on, kept_at = excluded.kept_at, note = excluded.note,
    updated_by = current_person_id(), updated_at = now()
  returning id into id_;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- p_fields: person, role, designation, trained_on, trained_by, joined_on. A member is added to the campus's team,
-- which is made if there is none yet. Saving an existing member replaces their role, designation and training.
create or replace function ss_save_team_member(p_id uuid, p_campus uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; f jsonb := coalesce(p_fields, '{}'); m ss_team_members; camp uuid := p_campus; t uuid; who uuid := _ss_uuid(f ->> 'person');
        r text := nullif(trim(f ->> 'role'), ''); dsg text := coalesce(nullif(trim(f ->> 'designation'), ''), 'District employee');
        tr date := _ss_date(f ->> 'trained_on'); tb text := nullif(trim(f ->> 'trained_by'), ''); jn date := coalesce(_ss_date(f ->> 'joined_on'), _ss_today()); id_ uuid;
begin
  if p_id is not null then
    select * into m from ss_team_members where id = p_id;
    if m.id is null then return refuse('safety.team.manage', 'No such member.'); end if;
    select campus into camp from ss_teams where id = m.team;
    who := m.person;
  end if;
  if camp is null or not _ss_campus_ok(camp) then return refuse('safety.team.manage', 'No such campus.'); end if;
  a := _ss_allow('safety.team.manage', camp);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if who is null or not exists (select 1 from people where id = who and active and level between 1 and 5) then return refuse('safety.team.manage', 'Choose a staff member.'); end if;
  if r is null or r not in ('Chair', 'Administrator', 'Counselor', 'Teacher', 'Special education', 'Law enforcement', 'Mental health professional', 'Other') then
    return refuse('safety.team.manage', 'Choose the member''s part on the team.'); end if;
  if dsg not in ('District employee', 'Outside member serving as a school official') then return refuse('safety.team.manage', 'Choose how the member serves.'); end if;
  if (tr is null) <> (tb is null) then return refuse('safety.team.manage', 'Give both the day the training was finished and who gave it, or neither.'); end if;
  if tb is not null and tb not in ('Texas School Safety Center', 'Education service center') then
    return refuse('safety.team.manage', 'The law asks for training from the Texas School Safety Center or an education service center.'); end if;
  if tr > _ss_today() then return refuse('safety.team.manage', 'Record the training once it is finished.'); end if;
  if p_id is null then
    insert into ss_teams (campus, created_by) values (camp, current_person_id()) on conflict (org_id, campus) do nothing;
    select id into t from ss_teams where campus = camp;
    if exists (select 1 from ss_team_members where team = t and person = who and left_on is null) then
      return refuse('safety.team.manage', 'This person already serves on the team.'); end if;
    insert into ss_team_members (team, person, role, designation, trained_on, trained_by, joined_on, created_by)
      values (t, who, r, dsg, tr, tb, jn, current_person_id()) returning id into id_;
  else
    if m.left_on is not null then return refuse('safety.team.manage', 'This person has left the team. Add them again.'); end if;
    update ss_team_members set role = r, designation = dsg, trained_on = tr, trained_by = tb where id = p_id returning id into id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

create or replace function ss_end_team_member(p_id uuid, p_left_on date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; m ss_team_members; camp uuid;
begin
  select * into m from ss_team_members where id = p_id;
  select campus into camp from ss_teams where id = m.team;
  if m.id is null or camp is null then return refuse('safety.team.manage', 'No such member.'); end if;
  a := _ss_allow('safety.team.manage', camp);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if m.left_on is not null then return refuse('safety.team.manage', 'This person has already left the team.'); end if;
  if p_left_on is null or p_left_on > _ss_today() or p_left_on < m.joined_on then return refuse('safety.team.manage', 'Give the day they left, on or after the day they joined.'); end if;
  update ss_team_members set left_on = p_left_on where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- Each campus's team, who serves and their training. Never anything about an assessment: whether the person may
-- open the log is told, and nothing else.
create or replace function ss_teams(p_campus uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses(); dept boolean := _ss_can('safety.view'); mgr boolean := _ss_can('safety.grant.manage');
begin
  -- a team member who holds a grant sees their own campus's team, even without a role in the department
  mine := mine || coalesce((select array_agg(distinct g.campus) from ss_grants g where g.person = current_person_id() and g.kind = 'Threat process log'
                              and g.revoked_at is null and g.ends_on >= _ss_today() and g.campus is not null and not (g.campus = any (mine))), '{}');
  if cardinality(mine) = 0 then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  perform _ss_note_read('Threat teams', p_campus);
  return jsonb_build_object('today', _ss_today(), 'whole_district', dept,
    'rules', jsonb_build_array(_ss_rule('threat.team'), _ss_rule('threat.sped'), _ss_rule('threat.sentinel'), _ss_rule('threat.record')),
    'counsel', case when _ss_counsel_ok('C1') then null else 'Counsel has not confirmed how the process log is treated (question C1). The default treats it as an education record, kept as the student record is kept, and open only to the campus team by name.' end,
    'roles', jsonb_build_array('Chair', 'Administrator', 'Counselor', 'Teacher', 'Special education', 'Law enforcement', 'Mental health professional', 'Other'),
    'designations', jsonb_build_array('District employee', 'Outside member serving as a school official'),
    'trainers', jsonb_build_array('Texas School Safety Center', 'Education service center'),
    'teams', coalesce((select jsonb_agg(jsonb_build_object('campus', u.location, 'campus_name', _ss_campus_name(u.location), 'team', t.id,
        'board_action_on', t.board_action_on, 'kept_at', t.kept_at, 'note', t.note,
        'can_manage', _ss_can('safety.team.manage') or _ss_campus_lead(u.location),
        'can_open_log', _ss_threat_open(u.location),
        'members', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'person', m.person, 'name', _ss_person(m.person), 'role', m.role,
              'designation', m.designation, 'trained_on', m.trained_on, 'trained_by', m.trained_by, 'joined_on', m.joined_on,
              'holds_grant', case when mgr then exists (select 1 from ss_grants g where g.person = m.person and g.kind = 'Threat process log'
                                                         and g.campus = u.location and g.revoked_at is null and g.ends_on >= _ss_today()) end)
            order by (m.role <> 'Chair'), _ss_person(m.person)) from ss_team_members m where m.team = t.id and m.left_on is null), '[]'),
        'untrained', (select count(*) from ss_team_members m where m.team = t.id and m.left_on is null and m.trained_on is null),
        'has_chair', exists (select 1 from ss_team_members m where m.team = t.id and m.left_on is null and m.role = 'Chair'))
      order by _ss_campus_name(u.location))
      from org_units u left join ss_teams t on t.campus = u.location
     where u.kind = 'campus' and u.location = any (mine) and (p_campus is null or u.location = p_campus)), '[]'));
end $$;

-- ------------------------------------------------------------------ the process log
-- Opens an entry. Only the campus team, by named grant.
create or replace function ss_open_threat_entry(p_campus uuid, p_opened_on date, p_sentinel_ref text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := _ss_threat_allow('safety.threat.record', p_campus); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_opened_on is null or p_opened_on > _ss_today() then return refuse('safety.threat.record', 'Give the day the team took the referral.'); end if;
  if nullif(trim(p_sentinel_ref), '') is not null and trim(p_sentinel_ref) !~ '^[A-Za-z0-9-]{1,40}$' then
    return refuse('safety.threat.record', 'The Sentinel reference is letters, digits and dashes only, as Sentinel shows it. Nothing else about the case goes here.'); end if;
  insert into ss_bta_log (campus, opened_on, sentinel_ref, created_by) values (p_campus, p_opened_on, nullif(trim(p_sentinel_ref), ''), current_person_id()) returning id into id_;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- Records one step. p_step is a column of the log; p_value is a day (as 2026-12-17), yes or no, or the outcome.
-- An empty value takes the step back while the entry is open.
create or replace function ss_threat_step(p_id uuid, p_step text, p_value text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare b ss_bta_log; a jsonb; v text := nullif(trim(p_value), ''); d date := _ss_date(p_value); yn boolean := _ss_bool(p_value);
begin
  select * into b from ss_bta_log where id = p_id;
  a := _ss_threat_allow('safety.threat.record', b.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if b.closed_on is not null then return refuse('safety.threat.record', 'This entry is closed.'); end if;
  if p_step in ('parent_notified_on', 'parent_invited_on', 'assessed_on', 'sped_member_on', 'referred_on', 'consent_on',
                'superintendent_told_on', 'staff_told_on', 'findings_shared_on', 'sentinel_on') then
    if v is not null and d is null then return refuse('safety.threat.record', 'Give the day as a date.'); end if;
    if d > _ss_today() then return refuse('safety.threat.record', 'Record a step once it has happened.'); end if;
    if d < b.opened_on - 30 then return refuse('safety.threat.record', 'That day is long before the entry was opened. Check it.'); end if;
    execute format('update ss_bta_log set %I = $1, updated_by = $2, updated_at = now() where id = $3', p_step) using d, current_person_id(), p_id;
  elsif p_step in ('special_education', 'threat_to_campus') then
    if v is not null and yn is null then return refuse('safety.threat.record', 'Answer yes or no.'); end if;
    execute format('update ss_bta_log set %I = $1, updated_by = $2, updated_at = now() where id = $3', p_step) using yn, current_person_id(), p_id;
  elsif p_step = 'outcome' then
    if v is not null and v not in ('Not a serious risk', 'Serious risk') then return refuse('safety.threat.record', 'Choose the outcome category.'); end if;
    update ss_bta_log set outcome = v, outcome_on = case when v is null then null else coalesce(outcome_on, _ss_today()) end,
           updated_by = current_person_id(), updated_at = now() where id = p_id;
  elsif p_step = 'sentinel_ref' then
    if v is not null and v !~ '^[A-Za-z0-9-]{1,40}$' then
      return refuse('safety.threat.record', 'The Sentinel reference is letters, digits and dashes only, as Sentinel shows it. Nothing else about the case goes here.'); end if;
    update ss_bta_log set sentinel_ref = v, updated_by = current_person_id(), updated_at = now() where id = p_id;
  else
    return refuse('safety.threat.record', 'No such step.');
  end if;
  select * into b from ss_bta_log where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id, 'entry', _ss_threat_entry(b));
end $$;

-- Closes an entry once every step the law asks for here has its day.
create or replace function ss_close_threat_entry(p_id uuid, p_closed_on date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare b ss_bta_log; a jsonb; missing text;
begin
  select * into b from ss_bta_log where id = p_id;
  a := _ss_threat_allow('safety.threat.record', b.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if b.closed_on is not null then return refuse('safety.threat.record', 'This entry is already closed.'); end if;
  if p_closed_on is null or p_closed_on > _ss_today() or p_closed_on < b.opened_on then return refuse('safety.threat.record', 'Give the day it closed, on or after the day it opened.'); end if;
  if b.outcome is null then return refuse('safety.threat.record', 'Record the outcome category first.'); end if;
  select string_agg(lower(x ->> 'label'), '; ') into missing from jsonb_array_elements(_ss_threat_steps(b)) x where (x ->> 'needed')::boolean and x ->> 'done_on' is null;
  if missing is not null then return refuse('safety.threat.record', 'These steps have no day yet: ' || missing || '.'); end if;
  update ss_bta_log set closed_on = p_closed_on, updated_by = current_person_id(), updated_at = now() where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- The log for one campus. Nothing at all for anyone without the grant: not an empty list, not a count.
create or replace function ss_threat_log(p_campus uuid, p_show text default 'Open') returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if p_campus is null then return null; end if;
  if not _ss_threat_open(p_campus) then
    if exists (select 1 from people p where p.id = current_person_id() and p.active and p.level = 5) then
      return jsonb_build_object('needs_notice', 'student', 'says', 'Acknowledge the student-record notice first. The process log is treated as an education record.');
    end if;
    return null;
  end if;
  perform _ss_threat_read(p_campus);
  return jsonb_build_object('today', _ss_today(), 'campus', p_campus, 'campus_name', _ss_campus_name(p_campus), 'show', coalesce(p_show, 'Open'),
    'can_record', _ss_has_grant('Threat process log', p_campus),
    'step_days', coalesce(setting_num('safety_threat_step_days'), 5)::int,
    'says', 'The case is in Sentinel. This log holds the days each required step happened, and nothing about the student or the threat.',
    'counsel', case when _ss_counsel_ok('C1') then null else 'Counsel has not confirmed how this log is treated (question C1). It is kept as an education record and nothing is deleted.' end,
    'rules', jsonb_build_array(_ss_rule('threat.parent'), _ss_rule('threat.serious'), _ss_rule('threat.staff'), _ss_rule('threat.sped'), _ss_rule('threat.sentinel'), _ss_rule('threat.record')),
    'entries', coalesce((select jsonb_agg(_ss_threat_entry(b) order by b.closed_on nulls first, b.opened_on desc) from ss_bta_log b
       where b.campus = p_campus and case coalesce(p_show, 'Open') when 'Open' then b.closed_on is null when 'Closed' then b.closed_on is not null else true end), '[]'));
end $$;

-- ------------------------------------------------------------------ Today
create or replace function _ss_today_team(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('has_team', exists (select 1 from ss_team_members m join ss_teams t on t.id = m.team where t.campus = p_campus and m.left_on is null),
    'members', (select count(*) from ss_team_members m join ss_teams t on t.id = m.team where t.campus = p_campus and m.left_on is null),
    'untrained', (select count(*) from ss_team_members m join ss_teams t on t.id = m.team where t.campus = p_campus and m.left_on is null and m.trained_on is null))
$$;
-- Only for a person who may open the log. Everyone else's Today has no such key.
create or replace function _ss_today_threat(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select case when _ss_threat_open(p_campus) then jsonb_build_object('threat', jsonb_build_object(
    'open', (select count(*) from ss_bta_log b where b.campus = p_campus and b.closed_on is null),
    'late', (select count(*) from ss_bta_log b where b.campus = p_campus and b.closed_on is null
               and exists (select 1 from jsonb_array_elements(_ss_threat_steps(b)) x where x ->> 'state' = 'Late')))) else '{}'::jsonb end
$$;
revoke all on function _ss_today_team(uuid), _ss_today_threat(uuid) from public, anon, authenticated;
create or replace function _ss_today_more(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('doors', _ss_today_doors(p_campus), 'drills', _ss_today_drills(p_campus), 'plans', _ss_today_plans(p_campus),
    'findings', _ss_today_findings(p_campus), 'equipment', _ss_today_equipment(p_campus), 'team', _ss_today_team(p_campus)) || _ss_today_threat(p_campus)
$$;
create or replace function _ss_today_district_more() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('plans', _ss_today_district_plans(), 'findings', _ss_today_findings(null),
    'certified_this_year', exists (select 1 from ss_certifications c where c.year = _ss_year_label(_ss_year_start(_ss_today()))),
    'people', _ss_today_people(),
    'teams', jsonb_build_object(
      'without_team', (select count(*) from org_units u where u.kind = 'campus' and _ss_campus_ok(u.location)
                          and not exists (select 1 from ss_team_members m join ss_teams t on t.id = m.team where t.campus = u.location and m.left_on is null)),
      'untrained', (select count(*) from ss_team_members m where m.left_on is null and m.trained_on is null)))
$$;

select _hand_functions_to_app();
