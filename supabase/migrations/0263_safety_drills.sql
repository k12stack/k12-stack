-- 0263 Safety and Security Stack, phase 3: drills and exercises (docs/work-orders/2026-12-17-safety.md).
--
-- What this is: each campus's drills for the year against what the rule asks each semester, a day proposed for
-- each one that the principal confirms, a log of the drill that takes a minute, what went wrong and what became
-- of it, and the facts of an active threat exercise where a district chooses to hold one.
--
-- Rules of this phase:
--   * What is asked comes from the calendar (0261), which comes from what was read (0260). Logging a drill closes
--     the calendar item it answers. A drill outside any window is logged and closes nothing.
--   * A drill record holds counts and times. It never names a student. An accommodation is a count, never a
--     person (counsel question C7); the details stay in the special education system.
--   * What went wrong is written as a follow-up. A building problem becomes a deficiency and goes to Work Order
--     the same way a failed door does (0262). Anything else stays open here until someone says what was done.
--   * An active threat exercise is optional. The stack records the facts and shows what the rule asks beside
--     them. It does not decide whether an exercise was properly held.
--   * A drill is entered within 30 days of the day it was held.

-- ------------------------------------------------------------------ authority
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('safety.drill.record',    'Clerk', null::int, 'Safety and Security staff plan and log drills. A principal or assistant principal does the same for their own campus'),
  ('safety.exercise.manage', 'Manager', null, 'Safety and Security Manager and above record an active threat exercise')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'safety' where action like 'safety.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'safety');

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('safety.drill_planned', 'safety', 'You are leading a drill', false, '{inapp}', 'You are leading a drill at {campus}',
   'A {kind} drill at {campus} is planned for {day}, and you are named to lead it.', '#/safety/drills')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ tables
create table ss_drills (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  kind text not null check (kind in ('Secure', 'Lockdown', 'Evacuation', 'Shelter', 'Fire')),
  status text not null default 'Planned' check (status in ('Planned', 'Held', 'Cancelled')),
  planned_on date,
  day date,                                                        -- the day it was held
  started_at time, minutes int check (minutes between 0 and 600),
  announced boolean,                                               -- were staff and students told beforehand
  participants int check (participants between 0 and 20000),       -- a count
  led_by uuid references people(id),
  notes text check (length(notes) <= 1000),                        -- what happened. Never a student's name
  accommodations_reviewed boolean,                                 -- were students' safety accommodations reviewed for this drill
  accommodations_count int check (accommodations_count between 0 and 5000),   -- how many were planned for. Never whose
  cancelled_reason text,
  logged_by uuid references people(id), logged_at timestamptz,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check ((status = 'Held') = (day is not null)),
  check (status <> 'Planned' or planned_on is not null),
  check (status <> 'Cancelled' or length(trim(coalesce(cancelled_reason, ''))) >= 5)
);
create table ss_drill_reviews (                                    -- what went wrong at a drill, one line each
  id uuid primary key default gen_random_uuid(),
  drill uuid not null references ss_drills(id) on delete cascade,
  kind text not null check (kind in ('Building', 'Training', 'Procedure', 'Communication', 'Other')),
  issue text not null check (length(trim(issue)) between 5 and 300),
  deficiency uuid references ss_deficiencies(id),                  -- a building problem, sent on as a deficiency
  done_on date, done_by uuid references people(id), done_note text,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check ((done_on is null) = (done_by is null))
);
create table ss_exercises (                                        -- an active threat exercise (optional)
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  planned_on date not null,
  notice_sent_on date, notice_how text check (length(notice_how) <= 300),
  opt_in boolean,                                                  -- did people choose to take part
  announced boolean,                                               -- was it announced as an exercise as it began: no surprise
  held_on date,
  review_done_on date,                                             -- the after-action review
  data_sent_on date,                                               -- sent to the Texas School Safety Center
  cancelled_on date,
  note text check (length(note) <= 1000),
  updated_by uuid references people(id), updated_at timestamptz,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['ss_drills', 'ss_drill_reviews', 'ss_exercises']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['ss_drills', 'ss_drill_reviews', 'ss_exercises']::regclass[]) t;
create index on ss_drills (campus, kind, status); create index on ss_drill_reviews (drill); create index on ss_exercises (campus, planned_on);
revoke select on ss_drills, ss_drill_reviews, ss_exercises from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _ss_time(t text) returns time language plpgsql immutable set search_path = public as $$
begin
  if t ~ '^\s*\d{1,2}:\d{2}(:\d{2})?\s*$' then return trim(t)::time; end if;
  return null;
exception when others then return null;
end $$;
create or replace function _ss_drill_kinds() returns text[] language sql immutable set search_path = public as $$
  select array['Secure', 'Lockdown', 'Evacuation', 'Shelter', 'Fire']
$$;
-- A Tuesday, Wednesday or Thursday near the given share of the way through a window. Null when the window has gone.
create or replace function _ss_propose(p_from date, p_to date, p_slot int, p_slots int) returns date language plpgsql immutable set search_path = public as $$
declare d date;
begin
  if p_from is null or p_to is null or p_from > p_to then return null; end if;
  d := p_from + (((p_to - p_from) * p_slot) / (p_slots + 1));
  while extract(isodow from d) not in (2, 3, 4) loop d := d + 1; end loop;
  if d > p_to then
    d := p_to;
    while extract(isodow from d) not in (2, 3, 4) and d > p_from loop d := d - 1; end loop;
  end if;
  return d;
end $$;
revoke all on function _ss_time(text), _ss_drill_kinds(), _ss_propose(date, date, int, int) from public, anon, authenticated;

-- ------------------------------------------------------------------ planning
-- Put a drill on a day. The principal confirms the proposed day or picks another.
create or replace function ss_plan_drill(p_id uuid, p_campus uuid, p_kind text, p_day date, p_led_by uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d ss_drills; camp uuid := p_campus; a jsonb; id_ uuid;
begin
  if p_id is not null then
    select * into d from ss_drills where id = p_id;
    if d.id is null then return refuse('safety.drill.record', 'No such drill.'); end if;
    camp := d.campus;
  end if;
  if camp is null or not _ss_campus_ok(camp) then return refuse('safety.drill.record', 'Choose a campus.'); end if;
  a := _ss_allow('safety.drill.record', camp);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null and d.status <> 'Planned' then return refuse('safety.drill.record', 'This drill is ' || lower(d.status) || '.', p_id::text); end if;
  if coalesce(p_kind, d.kind) is null or not (coalesce(p_kind, d.kind) = any (_ss_drill_kinds())) then
    return refuse('safety.drill.record', 'A drill is Secure, Lockdown, Evacuation, Shelter or Fire.'); end if;
  if p_day is null or p_day < _ss_today() or p_day > _ss_today() + 400 then return refuse('safety.drill.record', 'Choose a day from today on.'); end if;
  if p_led_by is not null and not exists (select 1 from people p where p.id = p_led_by and p.active and p.level between 1 and 5) then
    return refuse('safety.drill.record', 'The person leading it must be an active member of staff.'); end if;
  if p_id is null then
    insert into ss_drills (campus, kind, status, planned_on, led_by, created_by) values (camp, p_kind, 'Planned', p_day, p_led_by, current_person_id()) returning id into id_;
  else
    update ss_drills set kind = coalesce(p_kind, kind), planned_on = p_day, led_by = p_led_by where id = p_id returning id into id_;
  end if;
  if p_led_by is not null and p_led_by is distinct from current_person_id() and p_led_by is distinct from d.led_by then
    perform notify(p_led_by, 'safety.drill_planned', jsonb_build_object('campus', _ss_campus_name(camp), 'kind', lower(coalesce(p_kind, d.kind)),
      'day', to_char(p_day, 'FMDay, FMMonth FMDD')), null);
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

create or replace function ss_cancel_drill(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d ss_drills; a jsonb;
begin
  select * into d from ss_drills where id = p_id;
  if d.id is null then return refuse('safety.drill.record', 'No such drill.'); end if;
  a := _ss_allow('safety.drill.record', d.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if d.status <> 'Planned' then return refuse('safety.drill.record', 'Only a planned drill is cancelled. This one is ' || lower(d.status) || '.', p_id::text); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('safety.drill.record', 'Say why, in a few words.'); end if;
  update ss_drills set status = 'Cancelled', cancelled_reason = trim(p_reason) where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- ------------------------------------------------------------------ the log
-- Log a drill that was held: a planned one (p_id), or one that was not planned (p_campus and p_kind).
-- p_fields: day, started_at ('09:40'), minutes, announced, participants, led_by, notes, accommodations_reviewed,
--   accommodations_count, issues [{kind, issue, item, where}]. An issue of kind Building becomes a deficiency.
create or replace function ss_log_drill(p_id uuid, p_campus uuid, p_kind text, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); d ss_drills; camp uuid := p_campus; kind_ text := p_kind; a jsonb; id_ uuid; act text := 'safety.drill.record';
        day_ date := _ss_date(p_fields ->> 'day'); mins int := _ss_int(p_fields ->> 'minutes'); ppl int := _ss_int(p_fields ->> 'participants');
        lead_ uuid := _ss_uuid(p_fields ->> 'led_by'); acc boolean := _ss_bool(p_fields ->> 'accommodations_reviewed'); accn int := _ss_int(p_fields ->> 'accommodations_count');
        x jsonb; def uuid; tick uuid; nissue int := 0; issues jsonb := coalesce(p_fields -> 'issues', '[]');
begin
  if p_id is not null then
    select * into d from ss_drills where id = p_id;
    if d.id is null then return refuse(act, 'No such drill.'); end if;
    camp := d.campus; kind_ := d.kind;
  end if;
  if camp is null or not _ss_campus_ok(camp) then return refuse(act, 'Choose a campus.'); end if;
  a := _ss_allow(act, camp);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null and d.status <> 'Planned' then return refuse(act, 'This drill is ' || lower(d.status) || '.', p_id::text); end if;
  if kind_ is null or not (kind_ = any (_ss_drill_kinds())) then return refuse(act, 'A drill is Secure, Lockdown, Evacuation, Shelter or Fire.'); end if;
  if day_ is null or day_ > _ss_today() then return refuse(act, 'Give the day the drill was held. It cannot be in the future.'); end if;
  if day_ < _ss_today() - 30 then return refuse(act, 'A drill is entered within 30 days of the day it was held.'); end if;
  if mins is null or mins not between 0 and 600 then return refuse(act, 'Give how long it took, in minutes.'); end if;
  if ppl is not null and ppl not between 0 and 20000 then return refuse(act, 'Give the number taking part as a count.'); end if;
  if accn is not null and accn not between 0 and 5000 then return refuse(act, 'Give the accommodations planned for as a count.'); end if;
  if lead_ is not null and not exists (select 1 from people p where p.id = lead_ and p.active and p.level between 1 and 5) then
    return refuse(act, 'The person who led it must be an active member of staff.'); end if;
  if length(coalesce(p_fields ->> 'notes', '')) > 1000 then return refuse(act, 'Keep the notes to 1,000 characters. Do not name a student.'); end if;
  if jsonb_typeof(issues) <> 'array' or jsonb_array_length(issues) > 12 then return refuse(act, 'List up to 12 things that went wrong.'); end if;
  if exists (select 1 from jsonb_array_elements(issues) i where coalesce(i ->> 'kind', '') not in ('Building', 'Training', 'Procedure', 'Communication', 'Other')
                or length(trim(coalesce(i ->> 'issue', ''))) not between 5 and 300
                or (i ->> 'kind' = 'Building' and length(trim(coalesce(i ->> 'item', ''))) not between 3 and 60)) then
    return refuse(act, 'Each thing that went wrong needs a kind and a line saying what. A building problem also needs what it is, in a few words.'); end if;

  if p_id is null then
    insert into ss_drills (campus, kind, status, day, created_by) values (camp, kind_, 'Held', day_, me) returning id into id_;
  else id_ := p_id; end if;
  update ss_drills set status = 'Held', day = day_, started_at = _ss_time(p_fields ->> 'started_at'), minutes = mins, announced = _ss_bool(p_fields ->> 'announced'),
         participants = ppl, led_by = coalesce(lead_, led_by), notes = nullif(trim(p_fields ->> 'notes'), ''), accommodations_reviewed = acc,
         accommodations_count = case when coalesce(_setting('safety_drill_accommodations') #>> '{}', 'Counts only') = 'Counts only' then accn end,
         logged_by = me, logged_at = now()
   where id = id_;
  for x in select * from jsonb_array_elements(issues) loop
    nissue := nissue + 1; def := null;
    if x ->> 'kind' = 'Building' then
      def := _ss_open_deficiency(camp, null, initcap(left(trim(x ->> 'item'), 1)) || substr(left(trim(x ->> 'item'), 60), 2), 'Drill', null, 'Does not work', x ->> 'issue', x ->> 'where');
    end if;
    insert into ss_drill_reviews (drill, kind, issue, deficiency, created_by) values (id_, x ->> 'kind', trim(x ->> 'issue'), def, me);
  end loop;
  tick := _ss_tick('drill.' || lower(kind_), camp, day_, 'Drill', id_,
            format('%s drill held %s, %s minutes%s.', kind_, to_char(day_, 'FMMonth FMDD, YYYY'), mins, case when ppl is not null then ', ' || ppl || ' taking part' else '' end));
  perform write_audit(act, 'Allowed', id_::text);
  return jsonb_build_object('allowed', true, 'id', id_, 'issues', nissue, 'closed_item', tick,
    'counted', tick is not null);
end $$;

-- A drill logged in error is taken back by the department, with the reason. Its calendar item opens again.
create or replace function ss_void_drill(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d ss_drills; a jsonb;
begin
  select * into d from ss_drills where id = p_id;
  if d.id is null then return refuse('safety.calendar.manage', 'No such drill.'); end if;
  a := authorize('safety.calendar.manage', 'safety');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if d.status <> 'Held' then return refuse('safety.calendar.manage', 'Only a logged drill is taken back.', p_id::text); end if;
  if length(trim(coalesce(p_reason, ''))) < 10 then return refuse('safety.calendar.manage', 'Say why the drill is taken back.'); end if;
  perform _ss_untick('Drill', p_id);
  update ss_drills set status = 'Cancelled', day = null, cancelled_reason = 'Taken back: ' || trim(p_reason) where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- Say what was done about something that went wrong.
create or replace function ss_close_followup(p_id uuid, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r ss_drill_reviews; camp uuid; a jsonb;
begin
  select * into r from ss_drill_reviews where id = p_id;
  if r.id is null then return refuse('safety.drill.record', 'No such follow-up.'); end if;
  select campus into camp from ss_drills where id = r.drill;
  a := _ss_allow('safety.drill.record', camp);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.deficiency is not null then return refuse('safety.drill.record', 'This one is a deficiency report. It closes through its repair and re-check.', p_id::text); end if;
  if r.done_on is not null then return refuse('safety.drill.record', 'This follow-up is already closed.', p_id::text); end if;
  if length(trim(coalesce(p_note, ''))) < 10 then return refuse('safety.drill.record', 'Say what was done.'); end if;
  update ss_drill_reviews set done_on = _ss_today(), done_by = current_person_id(), done_note = trim(p_note) where id = p_id;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- ------------------------------------------------------------------ active threat exercises
-- p_fields: planned_on, notice_sent_on, notice_how, opt_in, announced, held_on, review_done_on, data_sent_on, cancelled_on, note.
-- Saving replaces every field. The facts are recorded as given; ss_exercises() shows what the rule asks beside them.
create or replace function ss_save_exercise(p_id uuid, p_campus uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e ss_exercises; camp uuid := p_campus; a jsonb; id_ uuid; plan date := _ss_date(p_fields ->> 'planned_on');
begin
  if p_id is not null then
    select * into e from ss_exercises where id = p_id;
    if e.id is null then return refuse('safety.exercise.manage', 'No such exercise.'); end if;
    camp := e.campus;
  end if;
  if camp is null or not _ss_campus_ok(camp) then return refuse('safety.exercise.manage', 'Choose a campus.'); end if;
  a := authorize('safety.exercise.manage', 'safety');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if plan is null then return refuse('safety.exercise.manage', 'Give the day the exercise is planned for.'); end if;
  if exists (select 1 from unnest(array['notice_sent_on', 'held_on', 'review_done_on', 'data_sent_on', 'cancelled_on']) k
              where nullif(trim(p_fields ->> k), '') is not null and (_ss_date(p_fields ->> k) is null or _ss_date(p_fields ->> k) > _ss_today())) then
    return refuse('safety.exercise.manage', 'A day something was done is a real day, today or earlier.'); end if;
  if length(coalesce(p_fields ->> 'notice_how', '')) > 300 or length(coalesce(p_fields ->> 'note', '')) > 1000 then
    return refuse('safety.exercise.manage', 'Keep the notes short. Do not name a student.'); end if;
  if p_id is null then
    insert into ss_exercises (campus, planned_on, created_by) values (camp, plan, current_person_id()) returning id into id_;
  else id_ := p_id; end if;
  update ss_exercises set planned_on = plan, notice_sent_on = _ss_date(p_fields ->> 'notice_sent_on'), notice_how = nullif(trim(p_fields ->> 'notice_how'), ''),
         opt_in = _ss_bool(p_fields ->> 'opt_in'), announced = _ss_bool(p_fields ->> 'announced'), held_on = _ss_date(p_fields ->> 'held_on'),
         review_done_on = _ss_date(p_fields ->> 'review_done_on'), data_sent_on = _ss_date(p_fields ->> 'data_sent_on'), cancelled_on = _ss_date(p_fields ->> 'cancelled_on'),
         note = nullif(trim(p_fields ->> 'note'), ''), updated_by = current_person_id(), updated_at = now()
   where id = id_;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- What the rule asks of an exercise, beside what the record shows. Each line is yes, no or not recorded.
create or replace function _ss_exercise(e ss_exercises) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', e.id, 'campus', e.campus, 'campus_name', _ss_campus_name(e.campus), 'planned_on', e.planned_on, 'notice_sent_on', e.notice_sent_on,
    'notice_how', e.notice_how, 'opt_in', e.opt_in, 'announced', e.announced, 'held_on', e.held_on, 'review_done_on', e.review_done_on, 'data_sent_on', e.data_sent_on,
    'cancelled_on', e.cancelled_on, 'note', e.note,
    'state', case when e.cancelled_on is not null then 'Cancelled' when e.held_on is null then 'Planned'
                  when e.review_done_on is null or e.data_sent_on is null then 'Held, steps open' else 'Held, steps recorded' end,
    'checks', jsonb_build_array(
      jsonb_build_object('asks', 'Notice two weeks before', 'shows', case when e.notice_sent_on is null then 'Not recorded'
          else format('Sent %s days before', coalesce(e.held_on, e.planned_on) - e.notice_sent_on) end,
        'ok', case when e.notice_sent_on is not null then coalesce(e.held_on, e.planned_on) - e.notice_sent_on >= 14 end),
      jsonb_build_object('asks', 'People chose to take part', 'shows', case e.opt_in when true then 'Yes' when false then 'No' else 'Not recorded' end, 'ok', e.opt_in),
      jsonb_build_object('asks', 'Announced as an exercise: no surprise', 'shows', case e.announced when true then 'Yes' when false then 'No' else 'Not recorded' end, 'ok', e.announced),
      jsonb_build_object('asks', 'After-action review', 'shows', coalesce('Done ' || to_char(e.review_done_on, 'FMMonth FMDD, YYYY'), case when e.held_on is null then 'After the exercise' else 'Not recorded' end),
        'ok', case when e.held_on is not null then e.review_done_on is not null end),
      jsonb_build_object('asks', 'Data sent to the Texas School Safety Center', 'shows', coalesce('Sent ' || to_char(e.data_sent_on, 'FMMonth FMDD, YYYY'), case when e.held_on is null then 'After the exercise' else 'Not recorded' end),
        'ok', case when e.held_on is not null then e.data_sent_on is not null end)))
$$;
revoke all on function _ss_exercise(ss_exercises) from public, anon, authenticated;

create or replace function ss_exercises(p_campus uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses();
begin
  if cardinality(mine) = 0 then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  perform _ss_note_read('Exercises', p_campus);
  return jsonb_build_object('rule', _ss_rule('exercise.active'), 'can', jsonb_build_object('manage', _ss_can('safety.exercise.manage')),
    'notices', case when coalesce((_setting('safety_notice_templates_approved') #>> '{}')::boolean, false) then null
                    else 'Counsel has not approved the notice wording (question C8). The stack sends no notice: it records the day the district sent its own.' end,
    'exercises', coalesce((select jsonb_agg(_ss_exercise(e) order by e.planned_on desc) from ss_exercises e
        where e.campus = any (mine) and (p_campus is null or e.campus = p_campus)), '[]'));
end $$;

-- ------------------------------------------------------------------ reads
create or replace function _ss_drill(d ss_drills) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', d.id, 'campus', d.campus, 'campus_name', _ss_campus_name(d.campus), 'kind', d.kind, 'status', d.status, 'planned_on', d.planned_on,
    'day', d.day, 'started_at', to_char(d.started_at, 'HH24:MI'), 'minutes', d.minutes, 'announced', d.announced, 'participants', d.participants,
    'led_by', d.led_by, 'led_by_name', _ss_person(d.led_by), 'notes', d.notes, 'accommodations_reviewed', d.accommodations_reviewed, 'accommodations_count', d.accommodations_count,
    'cancelled_reason', d.cancelled_reason, 'logged_by', _ss_person(d.logged_by), 'logged_on', d.logged_at::date,
    'counted_for', (select i.title from ss_calendar_items i where i.source_kind = 'Drill' and i.source_id = d.id limit 1),
    'late', d.status = 'Planned' and d.planned_on < _ss_today(),
    'followups', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'kind', r.kind, 'issue', r.issue, 'report', r.deficiency,
          'report_status', (select f.status from ss_deficiencies f where f.id = r.deficiency),
          'open', case when r.deficiency is not null then (select f.status not in ('Closed', 'Not a deficiency') from ss_deficiencies f where f.id = r.deficiency) else r.done_on is null end,
          'done_on', r.done_on, 'done_by', _ss_person(r.done_by), 'done_note', r.done_note) order by r.created_at, r.id)
        from ss_drill_reviews r where r.drill = d.id), '[]'))
$$;
-- What the year asks of one campus, kind by kind, from the calendar: asked, held, and a day proposed for each still open.
create or replace function _ss_drill_asks(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with items as (
    select i.id, i.title, i.period, i.seq, i.starts_on, i.due_on, i.status, i.done_on, initcap(split_part(i.requirement, '.', 2)) as kind,
           _ss_item(i) ->> 'state' as state,
           (row_number() over (partition by i.period order by i.due_on, i.requirement, i.seq))::int as slot,
           (count(*) over (partition by i.period))::int as slots
      from ss_calendar_items i
     where i.campus = p_campus and i.year = _ss_year_label(_ss_year_start(_ss_today())) and i.requirement like 'drill.%'
       and i.requirement <> 'drill.accommodations' and i.status <> 'Not applicable')
  select coalesce(jsonb_agg(jsonb_build_object('kind', k.kind, 'rule', _ss_rule('drill.' || lower(k.kind)),
      'asked', (select count(*) from items i where i.kind = k.kind),
      'held', (select count(*) from items i where i.kind = k.kind and i.status = 'Done'),
      'overdue', (select count(*) from items i where i.kind = k.kind and i.status = 'Open' and i.due_on < _ss_today()),
      'items', coalesce((select jsonb_agg(jsonb_build_object('item', i.id, 'title', i.title, 'period', i.period, 'starts_on', i.starts_on, 'due_on', i.due_on,
            'status', i.status, 'done_on', i.done_on, 'state', i.state,
            'planned', (select jsonb_build_object('id', d.id, 'day', d.planned_on) from ss_drills d where d.campus = p_campus and d.kind = k.kind and d.status = 'Planned'
                          and d.planned_on between i.starts_on and i.due_on order by d.planned_on limit 1),
            'proposed', case when i.status = 'Open' then _ss_propose(greatest(i.starts_on, _ss_today() + 7), i.due_on - 14, i.slot, i.slots) end)
          order by i.due_on, i.seq) from items i where i.kind = k.kind), '[]'))
    order by array_position(_ss_drill_kinds(), k.kind)), '[]')
    from (select unnest(_ss_drill_kinds()) as kind) k
$$;
revoke all on function _ss_drill(ss_drills), _ss_drill_asks(uuid) from public, anon, authenticated;

-- One campus's drills for the year: what is asked, what is planned and held, and what is still open from them.
create or replace function ss_drills(p_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if p_campus is null or not _ss_sees(p_campus) then return null; end if;
  perform _ss_note_read('Drills', p_campus);
  return jsonb_build_object('campus', p_campus, 'name', _ss_campus_name(p_campus), 'year', _ss_year_label(_ss_year_start(_ss_today())), 'term', _ss_term(_ss_today()),
    'can', jsonb_build_object('record', _ss_can('safety.drill.record') or _ss_campus_lead(p_campus), 'take_back', _ss_can('safety.calendar.manage')),
    'kinds', to_jsonb(_ss_drill_kinds()), 'followup_kinds', jsonb_build_array('Building', 'Training', 'Procedure', 'Communication', 'Other'),
    'calendar_built', exists (select 1 from ss_calendar_items i where i.campus = p_campus and i.year = _ss_year_label(_ss_year_start(_ss_today())) and i.requirement like 'drill.%'),
    'asks', _ss_drill_asks(p_campus),
    'accommodations', jsonb_build_object('rule', _ss_rule('drill.accommodations'), 'records', coalesce(_setting('safety_drill_accommodations') #>> '{}', 'Counts only'),
      'counsel', case when _ss_counsel_ok('C7') then null else 'Counsel has not confirmed what may be recorded (question C7). This is the default: a count, never a name.' end),
    'retention', (select jsonb_agg(jsonb_build_object('what', r.what, 'period', r.period, 'series', r.series_number, 'basis', r.basis) order by r.sort) from ss_retention r where r.record in ('fire_drill', 'drill')),
    'drills', coalesce((select jsonb_agg(_ss_drill(d) order by coalesce(d.day, d.planned_on) desc, d.created_at desc) from ss_drills d
        where d.campus = p_campus and (coalesce(d.day, d.planned_on) >= _ss_year_start(_ss_today()) or d.status = 'Planned')), '[]'));
end $$;

-- ------------------------------------------------------------------ Today
create or replace function _ss_today_drills(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'overdue', (select count(*) from ss_calendar_items i where i.campus = p_campus and i.requirement like 'drill.%' and i.requirement <> 'drill.accommodations' and i.status = 'Open' and i.due_on < _ss_today()),
    'due_soon', (select count(*) from ss_calendar_items i where i.campus = p_campus and i.requirement like 'drill.%' and i.requirement <> 'drill.accommodations' and i.status = 'Open'
                   and i.due_on between _ss_today() and _ss_today() + 30),
    'next', (select jsonb_build_object('id', d.id, 'kind', d.kind, 'day', d.planned_on, 'led_by', _ss_person(d.led_by)) from ss_drills d
              where d.campus = p_campus and d.status = 'Planned' and d.planned_on >= _ss_today() order by d.planned_on limit 1),
    'to_log', (select count(*) from ss_drills d where d.campus = p_campus and d.status = 'Planned' and d.planned_on < _ss_today()),
    'followups', (select count(*) from ss_drill_reviews r join ss_drills d on d.id = r.drill where d.campus = p_campus and r.deficiency is null and r.done_on is null))
$$;
revoke all on function _ss_today_drills(uuid) from public, anon, authenticated;
create or replace function _ss_today_more(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('doors', _ss_today_doors(p_campus), 'drills', _ss_today_drills(p_campus))
$$;

select _hand_functions_to_app();
