-- 0268 Safety and Security Stack, phase 8: extracurricular events, incidents, notices and reunification
-- (docs/work-orders/2026-12-17-safety.md; design in docs/design/safety.md).
--
-- What this is:
--   * An event plan for each large extracurricular event (19 TAC 103.1217, from September 23, 2026, as TEA's letter
--     describes it): over 250 expected, a written security and medical plan, emergency equipment ready and a named
--     incident commander; over 1,000, one uniformed peace officer for each 1,000. The stack works out the count.
--   * An incident log, the reports and notices each incident calls for, and the after-action review. An event the
--     state lists for Sentinel (a firearm found, a bomb or terroristic threat) calls for a Sentinel event report and a
--     report to local law enforcement (103.1213(e)(3)(D)).
--   * Parent and staff notices drafted from templates. The stack drafts and a named person sends, outside the stack,
--     and records that they did (counsel question C8: every draft says counsel has not approved its template until the
--     district records that it has). A drafted notice goes out as an event, ids only, for Communications.
--   * Reunification: where it happens, and the release of each student to an authorized adult (design decision S5).
--     Student names and the adults allowed to pick up come only through Student Records' share for this stack, which
--     the district turns on there. The roster opens only by a named grant (0261). No offline copy is made: the phone
--     app is not part of this build.
--
-- Rules of this phase:
--   * This is not an alerting tool. Nothing here sends an alert, a lockdown notice or a message to anyone outside.
--   * Records made by a district police department or a school resource officer stay with that unit (counsel
--     question C5). The incident log is the district's own: what happened in a line, the reports and who made them.
--   * An incident names no student. A reunification row holds the student's id and the adult's name, and opens only
--     to the grant holder.

-- ------------------------------------------------------------------ authority
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('safety.event.manage',      'Specialist', null::int, 'Safety and Security Specialist and above keep extracurricular event plans. A principal or assistant principal does the same for their own campus'),
  ('safety.incident.record',   'Clerk', null, 'Safety and Security staff log an incident, its reports and its after-action review, and start a reunification. A principal or assistant principal does the same for their own campus'),
  ('safety.notice.send',       'Manager', null, 'Safety and Security Manager and above record that a parent or staff notice was sent. A principal or assistant principal does the same for their own campus'),
  ('safety.notice.templates',  'Manager', null, 'Safety and Security Manager and above keep the notice templates counsel reviews')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'safety' where action like 'safety.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'safety');

-- ------------------------------------------------------------------ tables
create table ss_event_plans (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),                     -- the campus whose event it is
  title text not null check (length(trim(title)) between 3 and 120),
  event_on date not null,
  venue text check (length(venue) <= 200),
  expected int not null check (expected between 1 and 200000),
  plan_kept_at text check (length(plan_kept_at) <= 300),           -- where the written security and medical plan is kept
  equipment_ready boolean not null default false,                  -- emergency equipment checked for this event
  officers int not null default 0 check (officers between 0 and 500),   -- uniformed peace officers assigned, how many
  commander uuid references people(id),                            -- the incident commander
  status text not null default 'Planned' check (status in ('Planned', 'Held', 'Cancelled')),
  attended int check (attended between 0 and 200000),
  note text check (length(note) <= 500),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz
);
create table ss_incidents (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  occurred_at timestamptz not null,
  kind text not null check (kind in ('Firearm found', 'Bomb threat', 'Terroristic threat', 'Lockdown', 'Secure', 'Evacuation', 'Shelter', 'Fire',
                                      'Medical emergency', 'Severe weather', 'Other')),
  what text not null check (length(trim(what)) between 5 and 300),  -- in a line, naming no student
  event_plan uuid references ss_event_plans(id),
  after_action_on date, after_action_kept_at text check (length(after_action_kept_at) <= 300),
  closed_on date,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check ((after_action_on is null) = (after_action_kept_at is null))
);
create table ss_notice_templates (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('Parent notice', 'Staff notice')),
  title text not null check (length(trim(title)) between 3 and 150),
  body text not null check (length(trim(body)) between 20 and 4000),   -- {campus}, {day} and {what} are filled in
  updated_by uuid references people(id), updated_at timestamptz
);
create table ss_notices (
  id uuid primary key default gen_random_uuid(),
  incident uuid not null references ss_incidents(id),
  kind text not null check (kind in ('Law enforcement report', 'Sentinel event report', 'Parent notice', 'Staff notice', 'Superintendent told', 'Board told', 'Other')),
  required boolean not null default false,                         -- the rule asks for it; it cannot be removed
  title text check (length(title) <= 150), body text check (length(body) <= 4000),   -- a draft, for parent and staff notices
  event bigint,
  done_at timestamptz, done_by uuid references people(id),
  how text check (length(how) <= 200),                             -- how it was made or sent, in a line
  note text check (length(note) <= 300),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check ((done_at is null) = (done_by is null))
);
create table ss_reunifications (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  incident uuid references ss_incidents(id),                       -- null: a practice
  site text not null check (length(trim(site)) between 2 and 200),
  lead uuid references people(id),
  started_at timestamptz not null, ended_at timestamptz,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check (ended_at is null or ended_at >= started_at)
);
create table ss_reunification_rows (                               -- student restricted: opens by named grant only
  id uuid primary key default gen_random_uuid(),
  reunification uuid not null references ss_reunifications(id),
  student uuid not null references students(id),
  released_to text not null check (length(trim(released_to)) between 2 and 100),
  id_checked boolean not null,
  released_at timestamptz not null default now(),
  released_by uuid not null references people(id)
);
select _org_table(t) from unnest(array['ss_event_plans', 'ss_incidents', 'ss_notice_templates', 'ss_notices', 'ss_reunifications', 'ss_reunification_rows']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['ss_event_plans', 'ss_incidents', 'ss_notice_templates', 'ss_notices', 'ss_reunifications', 'ss_reunification_rows']::regclass[]) t;
create unique index ss_notice_templates_kind on ss_notice_templates (org_id, kind);
create unique index ss_reunification_rows_one on ss_reunification_rows (reunification, student);
create index on ss_event_plans (campus, event_on); create index on ss_incidents (campus, occurred_at); create index on ss_notices (incident);
revoke select on ss_event_plans, ss_incidents, ss_notice_templates, ss_notices, ss_reunifications, ss_reunification_rows from authenticated;

-- The starting templates. Plain, short and marked for counsel's review; a district rewrites them. They are kept here rather than
-- copied into each district, so a district made after this migration has them too; a district's own row replaces one.
create or replace function _ss_default_template(p_kind text) returns ss_notice_templates language sql stable set search_path = public as $$
  select null::uuid, t.kind, t.title, t.body, null::uuid, null::timestamptz, null::uuid from (values
  ('Parent notice', 'Safety update from {campus}',
   'Dear families,' || chr(10) || chr(10) || 'On {day}, {campus} responded to a safety matter: {what}. Students and staff followed the school''s safety procedures. '
   || 'Everyone is accounted for and the school day continues as planned unless you hear otherwise from us.' || chr(10) || chr(10)
   || 'We will share more when we can. If you have questions, please call the front office.'),
  ('Staff notice', 'Safety update for {campus} staff',
   'Team,' || chr(10) || chr(10) || 'On {day}, {campus} responded to a safety matter: {what}. Please follow your campus administrator''s directions. '
   || 'Do not share details with families or the media; the district will send the family notice.')) t(kind, title, body)
  where t.kind = p_kind
$$;
-- The district's template for a kind, or the starting one.
create or replace function _ss_template(p_kind text) returns ss_notice_templates language sql stable security definer set search_path = public as $$
  select coalesce((select t from ss_notice_templates t where t.kind = p_kind), _ss_default_template(p_kind))
$$;

-- Student Records' share for reunification: names and the adults allowed to pick each student up, for one campus.
-- Off until the district turns it on in Student Records. No program, health or disability detail.
create or replace function _share_safety_reunification(p_args jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('student', s.id, 'name', s.first_name || ' ' || s.last_name, 'grade', s.grade, 'campus', s.campus,
           'pickup_adults', (select coalesce(jsonb_agg(g.full_name order by g.full_name), '[]') from student_guardians sg join guardians g on g.id = sg.guardian
                              where sg.student = s.id and sg.active and sg.pickup)) order by s.last_name, s.first_name), '[]')
    from students s where s.status = 'enrolled' and s.campus = (p_args ->> 'campus')::uuid
$$;
revoke all on function _share_safety_reunification(jsonb) from public, anon, authenticated;
insert into sis_shares (key, consumer, label, fields, classes, fn, default_on) values
  ('safety.reunification', 'safety', 'Reunification roster', '{name,grade,campus,pickup adults}', '{directory,restricted}', '_share_safety_reunification', false)
on conflict (key) do nothing;

-- ------------------------------------------------------------------ helpers
create or replace function _ss_campus_actions() returns text[] language sql immutable set search_path = public as $$
  select array['safety.view', 'safety.calendar.complete', 'safety.door.manage', 'safety.inspection.record', 'safety.deficiency.work', 'safety.drill.record',
               'safety.plan.manage', 'safety.finding.work', 'safety.equipment.manage', 'safety.equipment.test', 'safety.team.manage',
               'safety.event.manage', 'safety.incident.record', 'safety.notice.send']
$$;
-- Officers the rule asks for: one for each 1,000 at an event of more than 1,000. A part of a thousand counts as one
-- more (the rule's text was not read; confirm against 19 TAC 103.1217).
create or replace function _ss_officers_needed(p_expected int) returns int language sql immutable set search_path = public as $$
  select case when p_expected > 1000 then ceil(p_expected / 1000.0)::int else 0 end
$$;
create or replace function _ss_event_problems(e ss_event_plans) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x order by n), '[]') from (values
    (1, case when e.expected > 250 and e.plan_kept_at is null then 'No written security and medical plan' end),
    (2, case when e.expected > 250 and e.commander is null then 'No incident commander named' end),
    (3, case when e.expected > 250 and not e.equipment_ready then 'Emergency equipment not confirmed' end),
    (4, case when e.officers < _ss_officers_needed(e.expected) then format('%s of %s uniformed officers assigned', e.officers, _ss_officers_needed(e.expected)) end),
    (5, case when e.status = 'Held' and coalesce(e.attended, 0) > 250 and e.expected <= 250 then 'More than 250 came without a plan' end)) p(n, x)
   where x is not null and e.status <> 'Cancelled'
$$;
create or replace function _ss_event(e ss_event_plans) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', e.id, 'campus', e.campus, 'campus_name', _ss_campus_name(e.campus), 'title', e.title, 'event_on', e.event_on, 'venue', e.venue,
    'expected', e.expected, 'plan_needed', e.expected > 250, 'plan_kept_at', e.plan_kept_at, 'equipment_ready', e.equipment_ready,
    'officers', e.officers, 'officers_needed', _ss_officers_needed(e.expected), 'commander', e.commander, 'commander_name', _ss_person(e.commander),
    'status', e.status, 'attended', e.attended, 'note', e.note, 'problems', _ss_event_problems(e),
    'state', case when e.status <> 'Planned' then e.status when jsonb_array_length(_ss_event_problems(e)) > 0 then 'Needs work'
                  when e.expected <= 250 then 'No plan required' else 'Ready' end)
$$;
-- The reports an incident calls for, from what was read.
create or replace function _ss_required_notices(p_kind text) returns text[] language sql immutable set search_path = public as $$
  select case when p_kind in ('Firearm found', 'Bomb threat', 'Terroristic threat') then array['Law enforcement report', 'Sentinel event report'] else '{}'::text[] end
$$;
create or replace function _ss_notice(n ss_notices) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', n.id, 'kind', n.kind, 'required', n.required, 'title', n.title, 'body', n.body, 'drafted', n.body is not null,
    'done_at', n.done_at, 'done_by', _ss_person(n.done_by), 'how', n.how, 'note', n.note,
    'counsel', case when n.kind in ('Parent notice', 'Staff notice') and not coalesce((_setting('safety_notice_templates_approved') #>> '{}')::boolean, false)
                    then 'Counsel has not approved this template (question C8). Read it before it goes.' end,
    'rule', case n.kind when 'Sentinel event report' then _ss_rule('sentinel.events') when 'Law enforcement report' then _ss_rule('sentinel.events') end)
$$;
create or replace function _ss_incident(i ss_incidents) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', i.id, 'campus', i.campus, 'campus_name', _ss_campus_name(i.campus), 'occurred_at', i.occurred_at, 'kind', i.kind, 'what', i.what,
    'event_plan', i.event_plan, 'event_title', (select e.title from ss_event_plans e where e.id = i.event_plan),
    'after_action_on', i.after_action_on, 'after_action_kept_at', i.after_action_kept_at, 'closed_on', i.closed_on,
    'state', case when i.closed_on is not null then 'Closed' when exists (select 1 from ss_notices n where n.incident = i.id and n.required and n.done_at is null) then 'Reports due'
                  when i.after_action_on is null then 'After-action review due' else 'Ready to close' end,
    'notices', coalesce((select jsonb_agg(_ss_notice(n) order by n.required desc, n.created_at) from ss_notices n where n.incident = i.id), '[]'),
    'reunifications', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'site', r.site, 'started_at', r.started_at, 'ended_at', r.ended_at) order by r.started_at)
                                  from ss_reunifications r where r.incident = i.id), '[]'))
$$;
create or replace function _ss_fill(p_text text, i ss_incidents) returns text language sql stable security definer set search_path = public as $$
  select replace(replace(replace(p_text, '{campus}', coalesce(_ss_campus_name(i.campus), 'the campus')),
           '{day}', to_char(i.occurred_at at time zone 'America/Chicago', 'FMMonth FMDD')), '{what}', lower(i.kind))
$$;
revoke all on function _ss_officers_needed(int), _ss_event_problems(ss_event_plans), _ss_event(ss_event_plans), _ss_required_notices(text),
  _ss_notice(ss_notices), _ss_incident(ss_incidents), _ss_fill(text, ss_incidents) from public, anon, authenticated;

-- ------------------------------------------------------------------ events
-- p_fields: title, event_on, venue, expected, plan_kept_at, equipment_ready, officers, commander, status, attended, note.
create or replace function ss_save_event(p_id uuid, p_campus uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); x ss_event_plans; camp uuid := p_campus; a jsonb; id_ uuid; d date := _ss_date(f ->> 'event_on');
        n int := _ss_int(f ->> 'expected'); off int := coalesce(_ss_int(f ->> 'officers'), 0); cmd uuid := _ss_uuid(f ->> 'commander');
        st text := coalesce(nullif(trim(f ->> 'status'), ''), 'Planned'); att int := _ss_int(f ->> 'attended');
begin
  if p_id is not null then
    select * into x from ss_event_plans where id = p_id;
    if x.id is null then return refuse('safety.event.manage', 'No such event.'); end if;
    camp := x.campus;
  end if;
  if camp is null or not _ss_campus_ok(camp) then return refuse('safety.event.manage', 'No such campus.'); end if;
  a := _ss_allow('safety.event.manage', camp);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(f ->> 'title', ''))) < 3 then return refuse('safety.event.manage', 'Name the event.'); end if;
  if d is null then return refuse('safety.event.manage', 'Give the day of the event.'); end if;
  if n is null or n < 1 then return refuse('safety.event.manage', 'Give how many people are expected.'); end if;
  if off < 0 or off > 500 then return refuse('safety.event.manage', 'Give how many officers are assigned, from 0 to 500.'); end if;
  if cmd is not null and not exists (select 1 from people where id = cmd and active) then return refuse('safety.event.manage', 'No such person for incident commander.'); end if;
  if st not in ('Planned', 'Held', 'Cancelled') then return refuse('safety.event.manage', 'Choose Planned, Held or Cancelled.'); end if;
  if st = 'Held' and d > _ss_today() then return refuse('safety.event.manage', 'An event is marked held once its day has come.'); end if;
  if att is not null and st <> 'Held' then return refuse('safety.event.manage', 'Record attendance once the event is held.'); end if;
  if p_id is null then
    insert into ss_event_plans (campus, title, event_on, venue, expected, plan_kept_at, equipment_ready, officers, commander, status, attended, note, created_by)
      values (camp, trim(f ->> 'title'), d, nullif(trim(f ->> 'venue'), ''), n, nullif(trim(f ->> 'plan_kept_at'), ''), coalesce(_ss_bool(f ->> 'equipment_ready'), false),
              off, cmd, st, att, nullif(trim(f ->> 'note'), ''), current_person_id()) returning id into id_;
  else
    update ss_event_plans set title = trim(f ->> 'title'), event_on = d, venue = nullif(trim(f ->> 'venue'), ''), expected = n, plan_kept_at = nullif(trim(f ->> 'plan_kept_at'), ''),
           equipment_ready = coalesce(_ss_bool(f ->> 'equipment_ready'), false), officers = off, commander = cmd, status = st, attended = att,
           note = nullif(trim(f ->> 'note'), ''), updated_by = current_person_id(), updated_at = now() where id = p_id returning id into id_;
  end if;
  select * into x from ss_event_plans where id = id_;
  return jsonb_build_object('allowed', true, 'id', id_, 'officers_needed', _ss_officers_needed(n), 'problems', _ss_event_problems(x));
end $$;

-- Events for the campuses the person may open. p_show: 'Coming' (default), 'Past', 'All'.
create or replace function ss_events(p_campus uuid default null, p_show text default 'Coming') returns jsonb
language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses();
begin
  if cardinality(mine) = 0 then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  perform _ss_note_read('Events', p_campus);
  return jsonb_build_object('today', _ss_today(), 'show', coalesce(p_show, 'Coming'), 'stamp', _ss_stamp('Events'), 'rule', _ss_rule('event.plan'),
    'can_manage', _ss_can('safety.event.manage') or exists (select 1 from unnest(mine) c where _ss_campus_lead(c)),
    'events', coalesce((select jsonb_agg(_ss_event(e) order by case when coalesce(p_show, 'Coming') = 'Past' then null else e.event_on end, e.event_on desc, e.title)
       from ss_event_plans e where e.campus = any (mine) and (p_campus is null or e.campus = p_campus)
        and case coalesce(p_show, 'Coming') when 'Coming' then e.event_on >= _ss_today() and e.status = 'Planned' when 'Past' then e.event_on < _ss_today() or e.status <> 'Planned' else true end), '[]'));
end $$;

-- ------------------------------------------------------------------ incidents and notices
create or replace function ss_log_incident(p_campus uuid, p_occurred_at timestamptz, p_kind text, p_what text, p_event_plan uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ uuid; k text;
begin
  if p_campus is null or not _ss_campus_ok(p_campus) then return refuse('safety.incident.record', 'No such campus.'); end if;
  a := _ss_allow('safety.incident.record', p_campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_occurred_at is null or p_occurred_at > now() + interval '5 minutes' then return refuse('safety.incident.record', 'Give when it happened.'); end if;
  if p_kind is null or p_kind not in ('Firearm found', 'Bomb threat', 'Terroristic threat', 'Lockdown', 'Secure', 'Evacuation', 'Shelter', 'Fire',
                                      'Medical emergency', 'Severe weather', 'Other') then return refuse('safety.incident.record', 'Choose what kind of incident it was.'); end if;
  if length(trim(coalesce(p_what, ''))) < 5 or length(p_what) > 300 then return refuse('safety.incident.record', 'Say what happened in a line, up to 300 characters, naming no student.'); end if;
  if p_event_plan is not null and not exists (select 1 from ss_event_plans e where e.id = p_event_plan and e.campus = p_campus) then
    return refuse('safety.incident.record', 'No such event at this campus.'); end if;
  insert into ss_incidents (campus, occurred_at, kind, what, event_plan, created_by) values (p_campus, p_occurred_at, p_kind, trim(p_what), p_event_plan, current_person_id())
    returning id into id_;
  foreach k in array _ss_required_notices(p_kind) loop
    insert into ss_notices (incident, kind, required, created_by) values (id_, k, true, current_person_id());
  end loop;
  return jsonb_build_object('allowed', true, 'id', id_, 'required', to_jsonb(_ss_required_notices(p_kind)));
end $$;

-- Adds a report or notice to an incident. A parent or staff notice is drafted from the district's template and
-- goes out as an event, ids only, for Communications. Nothing is sent from here.
create or replace function ss_add_notice(p_incident uuid, p_kind text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i ss_incidents; a jsonb; t ss_notice_templates; id_ uuid; ev bigint;
begin
  select * into i from ss_incidents where id = p_incident;
  if i.id is null or not _ss_sees(i.campus) then return refuse('safety.incident.record', 'No such incident.'); end if;
  a := _ss_allow('safety.incident.record', i.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if i.closed_on is not null then return refuse('safety.incident.record', 'This incident is closed.'); end if;
  if p_kind is null or p_kind not in ('Law enforcement report', 'Sentinel event report', 'Parent notice', 'Staff notice', 'Superintendent told', 'Board told', 'Other') then
    return refuse('safety.incident.record', 'Choose the report or notice.'); end if;
  if p_kind = 'Other' and length(trim(coalesce(p_note, ''))) < 5 then return refuse('safety.incident.record', 'Say what the report or notice is.'); end if;
  if p_kind <> 'Other' and exists (select 1 from ss_notices n where n.incident = p_incident and n.kind = p_kind and n.done_at is null) then
    return refuse('safety.incident.record', 'That one is already on the list and not yet done.'); end if;
  if p_kind in ('Parent notice', 'Staff notice') then
    t := _ss_template(p_kind);
  end if;
  insert into ss_notices (incident, kind, title, body, note, created_by)
    values (p_incident, p_kind, _ss_fill(t.title, i), _ss_fill(t.body, i), nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  if p_kind in ('Parent notice', 'Staff notice') then
    ev := _publish('safety.incident.notice_due', jsonb_build_object('notice', id_, 'incident', p_incident, 'campus', i.campus,
            'audience', case p_kind when 'Parent notice' then 'Parents' else 'Staff' end), null);
    update ss_notices set event = ev where id = id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_, 'drafted', t.body is not null);
end $$;

-- Edits a notice's draft before it goes.
create or replace function ss_edit_notice(p_id uuid, p_title text, p_body text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare n ss_notices; i ss_incidents; a jsonb;
begin
  select * into n from ss_notices where id = p_id;
  select * into i from ss_incidents where id = n.incident;
  if n.id is null or not _ss_sees(i.campus) then return refuse('safety.incident.record', 'No such notice.'); end if;
  a := _ss_allow('safety.incident.record', i.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if n.kind not in ('Parent notice', 'Staff notice') then return refuse('safety.incident.record', 'Only a parent or staff notice has a draft.'); end if;
  if n.done_at is not null then return refuse('safety.incident.record', 'This notice was already sent.'); end if;
  if length(trim(coalesce(p_title, ''))) < 3 or length(trim(coalesce(p_body, ''))) < 20 then return refuse('safety.incident.record', 'Give a title and the notice itself.'); end if;
  update ss_notices set title = left(trim(p_title), 150), body = left(trim(p_body), 4000) where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- Records that a person made the report or sent the notice, and how. The stack sends nothing itself.
create or replace function ss_mark_notice_done(p_id uuid, p_done_at timestamptz, p_how text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare n ss_notices; i ss_incidents; a jsonb; act text;
begin
  select * into n from ss_notices where id = p_id;
  select * into i from ss_incidents where id = n.incident;
  act := case when n.kind in ('Parent notice', 'Staff notice') then 'safety.notice.send' else 'safety.incident.record' end;
  if n.id is null or not _ss_sees(i.campus) then return refuse(coalesce(act, 'safety.incident.record'), 'No such notice.'); end if;
  a := _ss_allow(act, i.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if n.done_at is not null then return refuse(act, 'This is already recorded as done.'); end if;
  if p_done_at is null or p_done_at > now() + interval '5 minutes' or p_done_at < i.occurred_at - interval '1 day' then
    return refuse(act, 'Give when it was done, after the incident.'); end if;
  if length(trim(coalesce(p_how, ''))) < 3 then return refuse(act, 'Say how it was made or sent: by phone, the district''s message system, in Sentinel.'); end if;
  update ss_notices set done_at = p_done_at, done_by = current_person_id(), how = left(trim(p_how), 200) where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- p_fields: after_action_on, after_action_kept_at, closed_on. Closing needs every required report and the review.
create or replace function ss_update_incident(p_id uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i ss_incidents; a jsonb; f jsonb := coalesce(p_fields, '{}'); aa date; cl date;
begin
  select * into i from ss_incidents where id = p_id;
  if i.id is null or not _ss_sees(i.campus) then return refuse('safety.incident.record', 'No such incident.'); end if;
  a := _ss_allow('safety.incident.record', i.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if i.closed_on is not null then return refuse('safety.incident.record', 'This incident is closed.'); end if;
  aa := coalesce(_ss_date(f ->> 'after_action_on'), i.after_action_on); cl := _ss_date(f ->> 'closed_on');
  if f ? 'after_action_on' then
    if aa is null or aa > _ss_today() or aa < (i.occurred_at at time zone 'America/Chicago')::date then
      return refuse('safety.incident.record', 'Give the day of the after-action review, on or after the incident.'); end if;
    if length(trim(coalesce(f ->> 'after_action_kept_at', ''))) < 3 then return refuse('safety.incident.record', 'Say where the after-action review is kept.'); end if;
    update ss_incidents set after_action_on = aa, after_action_kept_at = left(trim(f ->> 'after_action_kept_at'), 300) where id = p_id;
  end if;
  if f ? 'closed_on' then
    if cl is null or cl > _ss_today() then return refuse('safety.incident.record', 'Give the day it closed.'); end if;
    if exists (select 1 from ss_notices n where n.incident = p_id and n.required and n.done_at is null) then
      return refuse('safety.incident.record', 'A required report is not yet recorded as made.'); end if;
    if aa is null then return refuse('safety.incident.record', 'Record the after-action review first.'); end if;
    if exists (select 1 from ss_reunifications r where r.incident = p_id and r.ended_at is null) then
      return refuse('safety.incident.record', 'A reunification for this incident is still open.'); end if;
    update ss_incidents set closed_on = cl where id = p_id;
  end if;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- Incidents for the campuses the person may open. p_show: 'Open' (default), 'Closed', 'All'.
create or replace function ss_incidents(p_campus uuid default null, p_show text default 'Open') returns jsonb
language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses();
begin
  if cardinality(mine) = 0 then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  perform _ss_note_read('Incidents', p_campus);
  return jsonb_build_object('today', _ss_today(), 'show', coalesce(p_show, 'Open'), 'stamp', _ss_stamp('Incidents'),
    'says', 'This is not an alerting tool. Alerts and lockdown notices go through the district''s panic alert system. Name no student here.',
    'police', case when _ss_counsel_ok('C5') then null else 'Counsel has not confirmed whether police records belong here (question C5). Records a district police department or school resource officer makes stay with that unit.' end,
    'can', jsonb_build_object('record', _ss_can('safety.incident.record') or exists (select 1 from unnest(mine) c where _ss_campus_lead(c)),
                              'send', _ss_can('safety.notice.send') or exists (select 1 from unnest(mine) c where _ss_campus_lead(c)),
                              'templates', _ss_can('safety.notice.templates')),
    'kinds', jsonb_build_array('Firearm found', 'Bomb threat', 'Terroristic threat', 'Lockdown', 'Secure', 'Evacuation', 'Shelter', 'Fire', 'Medical emergency', 'Severe weather', 'Other'),
    'notice_kinds', jsonb_build_array('Law enforcement report', 'Sentinel event report', 'Parent notice', 'Staff notice', 'Superintendent told', 'Board told', 'Other'),
    'rule', _ss_rule('sentinel.events'),
    'templates_approved', coalesce((_setting('safety_notice_templates_approved') #>> '{}')::boolean, false),
    'incidents', coalesce((select jsonb_agg(_ss_incident(i) order by i.occurred_at desc) from ss_incidents i
       where i.campus = any (mine) and (p_campus is null or i.campus = p_campus)
         and case coalesce(p_show, 'Open') when 'Open' then i.closed_on is null when 'Closed' then i.closed_on is not null else true end), '[]'),
    'reunifications', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'campus', r.campus, 'campus_name', _ss_campus_name(r.campus), 'site', r.site,
          'incident', r.incident, 'practice', r.incident is null, 'lead', _ss_person(r.lead), 'started_at', r.started_at, 'ended_at', r.ended_at,
          'can_open_roster', _ss_has_grant('Reunification roster', r.campus)) order by r.started_at desc)
       from ss_reunifications r where r.campus = any (mine) and (p_campus is null or r.campus = p_campus)
        and (coalesce(p_show, 'Open') = 'All' or (coalesce(p_show, 'Open') = 'Open') = (r.ended_at is null))), '[]'));
end $$;

-- The notice templates, for the people who keep them.
create or replace function ss_notice_templates() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _ss_can('safety.view') then return null; end if;
  return jsonb_build_object('can_edit', _ss_can('safety.notice.templates'),
    'approved', coalesce((_setting('safety_notice_templates_approved') #>> '{}')::boolean, false),
    'says', 'Use {campus}, {day} and {what}; they are filled in when a notice is drafted. Counsel reviews these (question C8).',
    'templates', (select jsonb_agg(jsonb_build_object('id', t.id, 'kind', t.kind, 'title', t.title, 'body', t.body, 'updated_by', _ss_person(t.updated_by), 'updated_at', t.updated_at)
       order by t.kind) from unnest(array['Parent notice', 'Staff notice']) k, lateral _ss_template(k) t));
end $$;
create or replace function ss_save_notice_template(p_kind text, p_title text, p_body text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.notice.templates', 'safety');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind is null or p_kind not in ('Parent notice', 'Staff notice') then return refuse('safety.notice.templates', 'Choose the parent or staff template.'); end if;
  if length(trim(coalesce(p_title, ''))) < 3 or length(trim(coalesce(p_body, ''))) < 20 or length(p_body) > 4000 then
    return refuse('safety.notice.templates', 'Give a title and the notice, up to 4,000 characters.'); end if;
  insert into ss_notice_templates (kind, title, body, updated_by, updated_at) values (p_kind, trim(p_title), trim(p_body), current_person_id(), now())
  on conflict (org_id, kind) do update set title = excluded.title, body = excluded.body, updated_by = excluded.updated_by, updated_at = excluded.updated_at;
  return jsonb_build_object('allowed', true, 'kind', p_kind);
end $$;

-- ------------------------------------------------------------------ reunification
create or replace function ss_start_reunification(p_campus uuid, p_site text, p_incident uuid default null, p_started_at timestamptz default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ uuid;
begin
  if p_campus is null or not _ss_campus_ok(p_campus) then return refuse('safety.incident.record', 'No such campus.'); end if;
  a := _ss_allow('safety.incident.record', p_campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_site, ''))) < 2 then return refuse('safety.incident.record', 'Say where the reunification is.'); end if;
  if p_incident is not null and not exists (select 1 from ss_incidents i where i.id = p_incident and i.campus = p_campus and i.closed_on is null) then
    return refuse('safety.incident.record', 'No such open incident at this campus.'); end if;
  insert into ss_reunifications (campus, incident, site, lead, started_at, created_by)
    values (p_campus, p_incident, left(trim(p_site), 200), current_person_id(), coalesce(p_started_at, now()), current_person_id()) returning id into id_;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
create or replace function ss_end_reunification(p_id uuid, p_ended_at timestamptz default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r ss_reunifications; a jsonb;
begin
  select * into r from ss_reunifications where id = p_id;
  if r.id is null or not _ss_sees(r.campus) then return refuse('safety.incident.record', 'No such reunification.'); end if;
  a := _ss_allow('safety.incident.record', r.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.ended_at is not null then return refuse('safety.incident.record', 'This reunification has ended.'); end if;
  if coalesce(p_ended_at, now()) < r.started_at then return refuse('safety.incident.record', 'It cannot end before it started.'); end if;
  update ss_reunifications set ended_at = coalesce(p_ended_at, now()) where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- The roster: each student of the campus from Student Records' share, and who released them to whom. Only for a
-- person holding the reunification grant for the campus, or the superintendent after the student-record notice.
create or replace function ss_reunification(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r ss_reunifications; sh jsonb; open_ boolean;
begin
  select * into r from ss_reunifications where id = p_id;
  if r.id is null or not (_ss_sees(r.campus) or _ss_has_grant('Reunification roster', r.campus)) then return null; end if;
  open_ := _ss_has_grant('Reunification roster', r.campus) or _ss_threat_superintendent();
  if not open_ then
    return jsonb_build_object('id', r.id, 'campus_name', _ss_campus_name(r.campus), 'site', r.site, 'started_at', r.started_at, 'ended_at', r.ended_at,
      'released', (select count(*) from ss_reunification_rows x where x.reunification = r.id), 'roster', null,
      'says', 'The roster opens only to a person holding the reunification grant for this campus, given by name.');
  end if;
  insert into ss_access_log (person, what, campus, record, reason) values (current_person_id(), 'Reunification roster', r.campus, r.id,
    case when _ss_has_grant('Reunification roster', r.campus) then 'Named grant' else 'Superintendent' end);
  sh := student_share('safety.reunification', jsonb_build_object('campus', r.campus));
  return jsonb_build_object('id', r.id, 'campus', r.campus, 'campus_name', _ss_campus_name(r.campus), 'site', r.site, 'started_at', r.started_at, 'ended_at', r.ended_at,
    'can_release', _ss_has_grant('Reunification roster', r.campus) and r.ended_at is null,
    'share_on', coalesce((sh ->> 'allowed')::boolean, false), 'share_says', case when not coalesce((sh ->> 'allowed')::boolean, false) then sh ->> 'reason' end,
    'released', (select count(*) from ss_reunification_rows x where x.reunification = r.id),
    'roster', case when coalesce((sh ->> 'allowed')::boolean, false) then coalesce((select jsonb_agg(s || jsonb_build_object(
        'released_to', x.released_to, 'id_checked', x.id_checked, 'released_at', x.released_at, 'released_by', _ss_person(x.released_by))
        order by x.released_at nulls first, s ->> 'name')
      from jsonb_array_elements(sh -> 'rows') s left join ss_reunification_rows x on x.reunification = r.id and x.student = (s ->> 'student')::uuid), '[]') end);
end $$;

-- Records that a student was released to an adult. The adult's identification is checked; an adult not on the
-- student's pickup list is refused unless the person says why.
create or replace function ss_release_student(p_id uuid, p_student uuid, p_released_to text, p_id_checked boolean, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r ss_reunifications; sh jsonb; row_ jsonb; id_ uuid;
begin
  select * into r from ss_reunifications where id = p_id;
  if r.id is null or not _ss_has_grant('Reunification roster', r.campus) then
    perform write_audit('safety.reunification.release', 'Denied', 'no named grant to the reunification roster');
    return jsonb_build_object('allowed', false, 'reason', 'This needs a grant to the reunification roster for the campus, given by name.');
  end if;
  perform write_audit('safety.reunification.release', 'Allowed', 'named grant to the reunification roster');
  if r.ended_at is not null then return refuse('safety.reunification.release', 'This reunification has ended.'); end if;
  if not coalesce(p_id_checked, false) then return refuse('safety.reunification.release', 'Check the adult''s identification before releasing the student.'); end if;
  if length(trim(coalesce(p_released_to, ''))) < 2 then return refuse('safety.reunification.release', 'Give the name of the adult the student went with.'); end if;
  sh := student_share('safety.reunification', jsonb_build_object('campus', r.campus));
  if not coalesce((sh ->> 'allowed')::boolean, false) then return refuse('safety.reunification.release', coalesce(sh ->> 'reason', 'The roster share is off.')); end if;
  select s into row_ from jsonb_array_elements(sh -> 'rows') s where (s ->> 'student')::uuid = p_student;
  if row_ is null then return refuse('safety.reunification.release', 'That student is not on this campus''s roster.'); end if;
  if exists (select 1 from ss_reunification_rows x where x.reunification = p_id and x.student = p_student) then
    return refuse('safety.reunification.release', 'This student was already released.'); end if;
  if not exists (select 1 from jsonb_array_elements_text(row_ -> 'pickup_adults') g where lower(g) = lower(trim(p_released_to)))
     and length(trim(coalesce(p_reason, ''))) < 10 then
    return refuse('safety.reunification.release', 'That adult is not on the student''s pickup list. Say why the release is allowed, or choose an adult from the list.'); end if;
  insert into ss_reunification_rows (reunification, student, released_to, id_checked, released_by)
    values (p_id, p_student, left(trim(p_released_to), 100), true, current_person_id()) returning id into id_;
  if nullif(trim(p_reason), '') is not null then
    perform write_audit('safety.reunification.release', 'Allowed', 'released to an adult not on the pickup list: ' || left(trim(p_reason), 200));
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- ------------------------------------------------------------------ Today
create or replace function _ss_today_events(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'coming', count(*) filter (where e.event_on between _ss_today() and _ss_today() + 30 and e.status = 'Planned'),
    'need_work', count(*) filter (where e.event_on between _ss_today() and _ss_today() + 30 and e.status = 'Planned' and jsonb_array_length(_ss_event_problems(e)) > 0),
    'next', (select _ss_event(n) from ss_event_plans n where n.campus = p_campus and n.status = 'Planned' and n.event_on >= _ss_today() order by n.event_on limit 1))
    from ss_event_plans e where e.campus = p_campus
$$;
create or replace function _ss_today_incidents(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('open', (select count(*) from ss_incidents i where i.campus = p_campus and i.closed_on is null),
    'reports_due', (select count(*) from ss_notices n join ss_incidents i on i.id = n.incident where i.campus = p_campus and n.done_at is null and i.closed_on is null),
    'reunifying', exists (select 1 from ss_reunifications r where r.campus = p_campus and r.ended_at is null))
$$;
revoke all on function _ss_today_events(uuid), _ss_today_incidents(uuid) from public, anon, authenticated;
create or replace function _ss_today_more(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('doors', _ss_today_doors(p_campus), 'drills', _ss_today_drills(p_campus), 'plans', _ss_today_plans(p_campus),
    'findings', _ss_today_findings(p_campus), 'equipment', _ss_today_equipment(p_campus), 'team', _ss_today_team(p_campus),
    'events', _ss_today_events(p_campus), 'incidents', _ss_today_incidents(p_campus)) || _ss_today_threat(p_campus)
$$;

select _hand_functions_to_app();
