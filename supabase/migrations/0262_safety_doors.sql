-- 0262 Safety and Security Stack, phase 2: doors and inspections (docs/work-orders/2026-12-17-safety.md).
--
-- What this is: each campus's register of numbered doors, the weekly walk of every exterior door, the twice-yearly
-- check that doors, locks, fences, alerts, key boxes and radios work, and what happens to anything found wrong:
-- it is reported, repaired, and closed only after someone other than the person who fixed it has looked again.
--
-- Rules of this phase:
--   * The weekly inspection is counted from the inspections themselves. A week with none reads "No inspection
--     recorded". A reason can be written beside it; the week never reads as inspected.
--   * An inspection is entered within a few days of the walk (a setting). It cannot be back-filled later.
--   * A weekly inspection answers for every exterior door in use, and counts for its week only when it was done
--     during school hours, as the rule says.
--   * A door or lock that fails becomes a deficiency. One that needs a repair is published as an event; Work Order
--     opens the repair. The work order closing does not close the deficiency: a re-check by a second person does.
--   * The event carries ids only. The door register is stamped security confidential (counsel question C3).
--   * Any member of staff can report a door or lock that is not right. They never see the register.
--   * No student is named anywhere in this phase. Free text is asked for the door and the fault, nothing else.

-- ------------------------------------------------------------------ authority
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('safety.door.manage',       'Specialist', null::int, 'Safety and Security Specialist and above keep the door register and name who walks the weekly inspection. A principal or assistant principal does the same for their own campus'),
  ('safety.inspection.record', 'Clerk', null, 'Safety and Security staff record a door inspection. So does a principal or assistant principal on their own campus, and anyone they name to walk it'),
  ('safety.deficiency.report', null, 1, 'Any member of staff reports a door or lock that is not right'),
  ('safety.deficiency.work',   'Specialist', null, 'Safety and Security Specialist and above mark a deficiency fixed, re-check it and close it. A principal or assistant principal does the same for their own campus. No one re-checks their own fix')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'safety' where action like 'safety.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'safety');

-- ------------------------------------------------------------------ settings
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, x.k, x.v::jsonb, x.b, 'Safety and Security', x.l, x.d, 'number', 'department:safety', x.mn, x.mx from organizations o, (values
  ('safety_inspection_entry_days', '7', 'District''s own choice. The rule asks for the inspection each week and sets no day for writing it down.',
   'Days to enter a door inspection', 'How many days after the walk an inspection may still be entered. After that the week reads as having no inspection recorded.', 0, 30),
  ('safety_recheck_days', '5', 'District''s own choice. The rule says to fix what does not work promptly and sets no number of days.',
   'Days to re-check a repair', 'How many days after a fix the re-check is due before it shows as late.', 1, 60)) x(k, v, b, l, d, mn, mx)
on conflict (org_id, key) do nothing;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('safety.door_failed', 'safety', 'A door or lock problem was reported', false, '{inapp}', 'A door or lock problem at {campus}',
   '{count} reported at {campus}. Open Safety and Security to see what was found.', '#/safety/doors'),
  ('safety.recheck_due', 'safety', 'A repair is ready to re-check', false, '{inapp}', 'A repair at {campus} is ready to re-check',
   'A reported door or lock problem at {campus} was marked fixed. It closes after someone other than the person who fixed it has looked again.', '#/safety/doors')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ tables
create table ss_doors (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  number text not null check (length(trim(number)) between 1 and 20),   -- the number on the door
  kind text not null default 'Exterior' check (kind in ('Exterior', 'Exterior classroom', 'Portable', 'Interior classroom', 'Other')),
  location text,                                                   -- where it is, for someone walking: "North stair, by the gym"
  numbered_outside boolean, numbered_inside boolean,               -- null: not answered
  primary_entrance boolean not null default false,
  in_use boolean not null default true,
  note text,
  updated_by uuid references people(id), updated_at timestamptz,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table ss_campus_inspectors (                                -- who a campus names to walk the weekly inspection
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  person uuid not null references people(id),
  named_by uuid not null references people(id), named_at timestamptz not null default now(),
  ended_by uuid references people(id), ended_at timestamptz,
  sample boolean not null default false
);
create table ss_inspections (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  kind text not null check (kind in ('Weekly exterior doors', 'Twice-yearly maintenance check')),
  day date not null, week_start date not null,
  during_school_hours boolean,                                     -- weekly only. false: recorded, and does not count for the week
  inspector uuid not null references people(id),
  checked int not null default 0, failed int not null default 0,
  note text,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table ss_deficiencies (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  door uuid references ss_doors(id),                               -- null: not a door on the register, or the reporter could not say
  item text,                                                       -- what, when not a numbered door: "Window locks"
  source text not null check (source in ('Weekly inspection', 'Maintenance check', 'Staff report', 'Drill', 'Audit finding')),
  inspection uuid references ss_inspections(id),
  problem text not null check (problem in ('Unlocked', 'Does not latch', 'Does not close', 'Propped open', 'Number missing', 'Lock or hardware broken', 'Does not work', 'Other')),
  detail text check (length(detail) <= 500),                       -- the fault, in a line. Never a person's name
  where_text text check (length(where_text) <= 200),
  needs_repair boolean not null default true,                      -- false: a practice to correct, not hardware. No work order
  priority text not null default 'Medium' check (priority in ('Low', 'Medium', 'High', 'Emergency')),
  status text not null default 'Reported' check (status in ('Reported', 'Repair opened', 'Fixed, awaiting re-check', 'Closed', 'Not a deficiency')),
  attempt int not null default 1,                                  -- goes up each time a re-check fails
  event bigint, work_order text,                                   -- the event that asked for the repair, and Work Order's number for it
  reported_by uuid references people(id), reported_at timestamptz not null default now(),
  fixed_by uuid references people(id), fixed_at timestamptz, fix_note text,
  rechecked_by uuid references people(id), rechecked_at timestamptz, recheck_note text,
  closed_reason text,
  sample boolean not null default false,
  check (status <> 'Closed' or (rechecked_by is not null and rechecked_by is distinct from fixed_by)),
  check (status <> 'Not a deficiency' or length(trim(coalesce(closed_reason, ''))) >= 10)
);
create table ss_inspection_results (
  id uuid primary key default gen_random_uuid(),
  inspection uuid not null references ss_inspections(id) on delete cascade,
  door uuid references ss_doors(id), item text,
  ok boolean not null, problem text, note text check (length(note) <= 300),
  deficiency uuid references ss_deficiencies(id),
  check ((door is null) <> (item is null))
);
create table ss_deficiency_steps (
  id uuid primary key default gen_random_uuid(),
  deficiency uuid not null references ss_deficiencies(id) on delete cascade,
  at timestamptz not null default now(), person uuid references people(id),
  step text not null, note text
);
create table ss_week_notes (                                       -- why a week has no inspection. It still has none
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id), week_start date not null,
  reason text not null check (length(trim(reason)) >= 5),
  noted_by uuid not null references people(id), noted_at timestamptz not null default now(),
  sample boolean not null default false
);
select _org_table(t) from unnest(array['ss_doors', 'ss_campus_inspectors', 'ss_inspections', 'ss_deficiencies', 'ss_inspection_results', 'ss_deficiency_steps', 'ss_week_notes']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['ss_doors', 'ss_campus_inspectors', 'ss_inspections', 'ss_deficiencies', 'ss_inspection_results', 'ss_deficiency_steps', 'ss_week_notes']::regclass[]) t;
create unique index ss_doors_number on ss_doors (org_id, campus, lower(trim(number)));
create unique index ss_campus_inspectors_one on ss_campus_inspectors (org_id, campus, person) where ended_at is null;
create unique index ss_week_notes_one on ss_week_notes (org_id, campus, week_start);
create index on ss_inspections (campus, kind, week_start); create index on ss_inspection_results (inspection);
create index on ss_deficiencies (campus, status); create index on ss_deficiencies (work_order); create index on ss_deficiency_steps (deficiency, at);
revoke select on ss_doors, ss_campus_inspectors, ss_inspections, ss_deficiencies, ss_inspection_results, ss_deficiency_steps, ss_week_notes from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _ss_week(p_day date) returns date language sql immutable set search_path = public as $$
  select date_trunc('week', p_day)::date
$$;
-- The doors the weekly walk covers: every exterior door in use.
create or replace function _ss_sweep_door(d ss_doors) returns boolean language sql immutable set search_path = public as $$
  select d.in_use and d.kind in ('Exterior', 'Exterior classroom', 'Portable')
$$;
create or replace function _ss_problems() returns text[] language sql immutable set search_path = public as $$
  select array['Unlocked', 'Does not latch', 'Does not close', 'Propped open', 'Number missing', 'Lock or hardware broken', 'Other']
$$;
-- What the twice-yearly check answers for (19 TAC 103.1215(d)(3), as read in 0260).
create or replace function _ss_maintenance_items() returns text[] language sql immutable set search_path = public as $$
  select array['Exterior doors', 'Window locks', 'Fences and gates', 'Panic alerts', '9-1-1 location data', 'Key boxes', 'Radios']
$$;
-- A door left unlocked or propped open is a practice to correct. Everything else needs a repair.
create or replace function _ss_needs_repair(p_problem text) returns boolean language sql immutable set search_path = public as $$
  select p_problem not in ('Unlocked', 'Propped open')
$$;
create or replace function _ss_problem_priority(p_problem text) returns text language sql immutable set search_path = public as $$
  select case when p_problem in ('Does not latch', 'Does not close', 'Lock or hardware broken', 'Does not work') then 'High'
              when p_problem = 'Number missing' then 'Low' else 'Medium' end
$$;
-- The people a campus named to walk the weekly inspection may record it there (0261 asks through _ss_named).
create or replace function _ss_named(p_action text, p_campus uuid) returns boolean language sql stable security definer set search_path = public as $$
  select p_action = 'safety.inspection.record' and current_person_id() is not null
     and exists (select 1 from ss_campus_inspectors i where i.campus = p_campus and i.person = current_person_id() and i.ended_at is null)
     and exists (select 1 from people p where p.id = current_person_id() and p.active and p.level between 1 and 5)
$$;
-- May the person record an inspection at this campus? Asked by the screens; the write asks again and audits.
create or replace function _ss_may_inspect(p_campus uuid) returns boolean language sql stable security definer set search_path = public as $$
  select _ss_can('safety.inspection.record') or _ss_campus_lead(p_campus) or _ss_named('safety.inspection.record', p_campus)
$$;
create or replace function _ss_step(p_deficiency uuid, p_step text, p_note text default null) returns void language sql security definer set search_path = public as $$
  insert into ss_deficiency_steps (deficiency, person, step, note) values (p_deficiency, current_person_id(), p_step, nullif(trim(p_note), ''))
$$;
create or replace function _ss_door_label(p uuid) returns text language sql stable security definer set search_path = public as $$
  select 'Door ' || d.number from ss_doors d where d.id = p
$$;
revoke all on function _ss_week(date), _ss_sweep_door(ss_doors), _ss_problems(), _ss_maintenance_items(), _ss_needs_repair(text), _ss_problem_priority(text),
  _ss_may_inspect(uuid), _ss_step(uuid, text, text), _ss_door_label(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ the door register
-- p_fields: number, kind, location, numbered_outside, numbered_inside, primary_entrance, in_use, note. Saving replaces every field.
create or replace function ss_save_door(p_id uuid, p_campus uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); d ss_doors; camp uuid := p_campus; a jsonb; num text := nullif(trim(p_fields ->> 'number'), '');
        kind_ text := coalesce(nullif(trim(p_fields ->> 'kind'), ''), 'Exterior'); id_ uuid;
begin
  if p_id is not null then
    select * into d from ss_doors where id = p_id;
    if d.id is null then return refuse('safety.door.manage', 'No such door.'); end if;
    camp := d.campus;
  end if;
  if camp is null or not _ss_campus_ok(camp) then return refuse('safety.door.manage', 'Choose a campus.'); end if;
  a := _ss_allow('safety.door.manage', camp);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if num is null or length(num) > 20 then return refuse('safety.door.manage', 'Give the number on the door, in 20 characters or fewer.'); end if;
  if kind_ not in ('Exterior', 'Exterior classroom', 'Portable', 'Interior classroom', 'Other') then
    return refuse('safety.door.manage', 'A door is Exterior, Exterior classroom, Portable, Interior classroom or Other.'); end if;
  if exists (select 1 from ss_doors x where x.campus = camp and lower(trim(x.number)) = lower(num) and x.id is distinct from p_id) then
    return refuse('safety.door.manage', format('This campus already has a door numbered %s.', num)); end if;
  if p_id is null then
    insert into ss_doors (campus, number, kind, location, numbered_outside, numbered_inside, primary_entrance, in_use, note, created_by)
      values (camp, num, kind_, nullif(trim(p_fields ->> 'location'), ''), _ss_bool(p_fields ->> 'numbered_outside'), _ss_bool(p_fields ->> 'numbered_inside'),
              coalesce(_ss_bool(p_fields ->> 'primary_entrance'), false), coalesce(_ss_bool(p_fields ->> 'in_use'), true), nullif(trim(p_fields ->> 'note'), ''), me)
      returning id into id_;
  else
    update ss_doors set number = num, kind = kind_, location = nullif(trim(p_fields ->> 'location'), ''),
           numbered_outside = _ss_bool(p_fields ->> 'numbered_outside'), numbered_inside = _ss_bool(p_fields ->> 'numbered_inside'),
           primary_entrance = coalesce(_ss_bool(p_fields ->> 'primary_entrance'), false), in_use = coalesce(_ss_bool(p_fields ->> 'in_use'), true),
           note = nullif(trim(p_fields ->> 'note'), ''), updated_by = me, updated_at = now()
     where id = p_id returning id into id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- Name the people who walk this campus's weekly inspection. The list given replaces the list on file.
create or replace function ss_set_inspectors(p_campus uuid, p_people uuid[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a jsonb; ppl uuid[] := coalesce(p_people, '{}');
begin
  if p_campus is null or not _ss_campus_ok(p_campus) then return refuse('safety.door.manage', 'Choose a campus.'); end if;
  a := _ss_allow('safety.door.manage', p_campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if cardinality(ppl) > 20 then return refuse('safety.door.manage', 'Name 20 people or fewer.'); end if;
  if exists (select 1 from unnest(ppl) x where not exists (select 1 from people p where p.id = x and p.active and p.level between 1 and 5)) then
    return refuse('safety.door.manage', 'Each person named must be an active member of staff.'); end if;
  update ss_campus_inspectors set ended_at = now(), ended_by = me where campus = p_campus and ended_at is null and not (person = any (ppl));
  insert into ss_campus_inspectors (campus, person, named_by)
    select p_campus, x, me from (select distinct unnest(ppl) x) n
     where not exists (select 1 from ss_campus_inspectors i where i.campus = p_campus and i.person = n.x and i.ended_at is null);
  return jsonb_build_object('allowed', true, 'named', cardinality(ppl));
end $$;

-- ------------------------------------------------------------------ deficiencies
-- Asks Work Order for the repair. The event says which deficiency and nothing about it.
create or replace function _ss_send_deficiency(p_id uuid) returns bigint language plpgsql security definer set search_path = public as $$
declare d ss_deficiencies; ev bigint;
begin
  select * into d from ss_deficiencies where id = p_id;
  ev := _publish('safety.deficiency.reported', jsonb_build_object('deficiency', d.id, 'campus', d.campus, 'attempt', d.attempt), null);
  update ss_deficiencies set event = ev where id = p_id;
  return ev;
end $$;
-- Opens a deficiency, or adds to the one already open for the same door.
create or replace function _ss_open_deficiency(p_campus uuid, p_door uuid, p_item text, p_source text, p_inspection uuid, p_problem text,
  p_detail text, p_where text) returns uuid language plpgsql security definer set search_path = public as $$
declare id_ uuid; rep boolean := _ss_needs_repair(p_problem);
begin
  if p_door is not null then
    select id into id_ from ss_deficiencies where door = p_door and status not in ('Closed', 'Not a deficiency') order by reported_at limit 1;
  elsif p_item is not null and p_source = 'Maintenance check' then
    select id into id_ from ss_deficiencies where campus = p_campus and door is null and item = p_item and status not in ('Closed', 'Not a deficiency') order by reported_at limit 1;
  end if;
  if id_ is not null then
    perform _ss_step(id_, 'Seen again', concat_ws(': ', p_source, p_problem, nullif(trim(p_detail), '')));
    return id_;
  end if;
  insert into ss_deficiencies (campus, door, item, source, inspection, problem, detail, where_text, needs_repair, priority, reported_by)
    values (p_campus, p_door, p_item, p_source, p_inspection, p_problem, nullif(left(trim(p_detail), 500), ''), nullif(left(trim(p_where), 200), ''), rep,
            _ss_problem_priority(p_problem), current_person_id())
    returning id into id_;
  perform _ss_step(id_, 'Reported', p_source);
  if rep then perform _ss_send_deficiency(id_); end if;
  return id_;
end $$;
revoke all on function _ss_send_deficiency(uuid), _ss_open_deficiency(uuid, uuid, text, text, uuid, text, text, text) from public, anon, authenticated;

-- Work Order hears the report and opens the repair. The words on the work order are for the person fixing it.
create or replace function facilities_on_safety_deficiency(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; d ss_deficiencies; what text; cat text;
begin
  select * into e from events where id = p_event;
  select * into d from ss_deficiencies where id = (e.payload ->> 'deficiency')::uuid;
  if d.id is null then raise exception 'No such deficiency'; end if;
  what := coalesce(_ss_door_label(d.door), d.item, 'A door or lock');
  select c into cat from settings s, jsonb_array_elements_text(s.value) c where s.key = 'wo_categories' and c = 'Security' limit 1;
  perform _open_work_order(
    format('%s: %s, %s', _ss_campus_name(d.campus), lower(what), lower(d.problem)),
    concat_ws(' ', format('Reported by Safety and Security on %s (%s).', to_char(d.reported_at, 'FMMonth FMDD'), lower(d.source)),
      case when d.detail is not null then rtrim(d.detail, '.') || '.' end, case when d.where_text is not null then 'Where: ' || rtrim(d.where_text, '.') || '.' end,
      case when d.attempt > 1 then format('This is repair %s: the last one did not pass its re-check.', d.attempt) end,
      'The report closes after a re-check, not when this work order closes.'),
    d.campus, null, d.priority, 'Safety and Security', 'Inspection', null, 'Inspection follow-up', cat, null,
    'ss-deficiency:' || d.id || ':' || d.attempt, null, p_event, null);
end $$;
-- Safety hears that the repair was opened, and keeps Work Order's number for it.
create or replace function safety_on_work_order_opened(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; c events; id_ uuid;
begin
  select * into e from events where id = p_event;
  if e.caused_by is null then return; end if;
  select * into c from events where id = e.caused_by;
  if c.name is distinct from 'safety.deficiency.reported' then return; end if;
  update ss_deficiencies set work_order = e.payload ->> 'work_order', status = 'Repair opened'
   where id = (c.payload ->> 'deficiency')::uuid and status = 'Reported' returning id into id_;
  if id_ is not null then perform _ss_step(id_, 'Repair opened', 'Work order ' || (e.payload ->> 'work_order')); end if;
end $$;
-- And that the repair was finished. The deficiency now waits for its re-check.
create or replace function safety_on_work_order_completed(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; d ss_deficiencies;
begin
  select * into e from events where id = p_event;
  for d in update ss_deficiencies set status = 'Fixed, awaiting re-check', fixed_by = e.actor, fixed_at = now(), fix_note = 'Work order completed'
            where work_order = e.payload ->> 'work_order' and status = 'Repair opened' returning * loop
    perform _ss_step(d.id, 'Fixed, awaiting re-check', 'Work order ' || d.work_order || ' completed');
    if _ss_campus_head(d.campus) is not null then
      perform notify(_ss_campus_head(d.campus), 'safety.recheck_due', jsonb_build_object('campus', _ss_campus_name(d.campus)), p_event);
    end if;
  end loop;
end $$;
revoke all on function facilities_on_safety_deficiency(bigint), safety_on_work_order_opened(bigint), safety_on_work_order_completed(bigint) from public, anon, authenticated;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('facilities', 'safety.deficiency.reported', 'Open a repair for the door or lock', 'facilities_on_safety_deficiency'),
  ('safety', 'facilities.work_order.opened', 'Keep the work order''s number on the deficiency', 'safety_on_work_order_opened'),
  ('safety', 'facilities.work_order.completed', 'Move the deficiency to its re-check', 'safety_on_work_order_completed')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- Any member of staff reports a door or lock that is not right. They say where; they do not see the register.
create or replace function ss_report_deficiency(p_campus uuid, p_problem text, p_detail text, p_where text default null, p_door uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ uuid;
begin
  a := authorize('safety.deficiency.report', 'safety');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_campus is null or not _ss_campus_ok(p_campus) then return refuse('safety.deficiency.report', 'Choose a campus.'); end if;
  if p_problem is null or not (p_problem = any (_ss_problems())) then return refuse('safety.deficiency.report', 'Choose what is wrong from the list.'); end if;
  if length(trim(coalesce(p_detail, ''))) < 10 then return refuse('safety.deficiency.report', 'Say what is wrong in a sentence. Do not name anyone.'); end if;
  if length(p_detail) > 500 or length(coalesce(p_where, '')) > 200 then return refuse('safety.deficiency.report', 'Keep it short: 500 characters for what is wrong, 200 for where.'); end if;
  if p_door is not null and (not _ss_sees(p_campus) or not exists (select 1 from ss_doors d where d.id = p_door and d.campus = p_campus)) then
    return refuse('safety.deficiency.report', 'Say where the door is instead of choosing it.'); end if;
  if p_door is null and length(trim(coalesce(p_where, ''))) < 3 then return refuse('safety.deficiency.report', 'Say where it is.'); end if;
  id_ := _ss_open_deficiency(p_campus, p_door, null, 'Staff report', null, p_problem, p_detail, p_where);
  if _ss_campus_head(p_campus) is not null and _ss_campus_head(p_campus) is distinct from current_person_id() then
    perform notify(_ss_campus_head(p_campus), 'safety.door_failed', jsonb_build_object('campus', _ss_campus_name(p_campus), 'count', 'One problem was'), null);
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- Fixed without a work order: a door that was propped is shut, a lock was turned. Says what was done.
create or replace function ss_mark_fixed(p_id uuid, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d ss_deficiencies; a jsonb;
begin
  select * into d from ss_deficiencies where id = p_id;
  if d.id is null then return refuse('safety.deficiency.work', 'No such report.'); end if;
  a := _ss_allow('safety.deficiency.work', d.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if d.status = 'Repair opened' then return refuse('safety.deficiency.work', format('Work order %s is open for this. It moves to its re-check when that work order is completed.', d.work_order), p_id::text); end if;
  if d.status <> 'Reported' then return refuse('safety.deficiency.work', 'This report is ' || lower(d.status) || '.', p_id::text); end if;
  if length(trim(coalesce(p_note, ''))) < 10 then return refuse('safety.deficiency.work', 'Say what was done to fix it.'); end if;
  update ss_deficiencies set status = 'Fixed, awaiting re-check', fixed_by = current_person_id(), fixed_at = now(), fix_note = trim(p_note) where id = p_id;
  perform _ss_step(p_id, 'Fixed, awaiting re-check', p_note);
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- The second look. It passes and the report closes, or it fails and the repair is asked for again.
create or replace function ss_recheck_deficiency(p_id uuid, p_ok boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d ss_deficiencies; a jsonb;
begin
  select * into d from ss_deficiencies where id = p_id;
  if d.id is null then return refuse('safety.deficiency.work', 'No such report.'); end if;
  a := _ss_allow('safety.deficiency.work', d.campus, array[d.fixed_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if d.status <> 'Fixed, awaiting re-check' then
    return refuse('safety.deficiency.work', 'A re-check comes after the fix. This report is ' || lower(d.status) || '.', p_id::text); end if;
  if p_ok is null then return refuse('safety.deficiency.work', 'Say whether it passed.'); end if;
  if p_ok then
    update ss_deficiencies set status = 'Closed', rechecked_by = current_person_id(), rechecked_at = now(), recheck_note = nullif(trim(p_note), ''), closed_reason = 'Re-checked' where id = p_id;
    perform _ss_step(p_id, 'Closed after re-check', p_note);
    return jsonb_build_object('allowed', true, 'id', p_id, 'status', 'Closed');
  end if;
  if length(trim(coalesce(p_note, ''))) < 10 then return refuse('safety.deficiency.work', 'Say what is still wrong.'); end if;
  perform _ss_step(p_id, 'Re-check failed', p_note);
  update ss_deficiencies set status = 'Reported', attempt = attempt + 1, fixed_by = null, fixed_at = null, fix_note = null, work_order = null, event = null,
         recheck_note = trim(p_note) where id = p_id;
  if d.needs_repair then perform _ss_send_deficiency(p_id); end if;
  return jsonb_build_object('allowed', true, 'id', p_id, 'status', (select status from ss_deficiencies where id = p_id));
end $$;

-- Looked at and found to be nothing: closed with the reason. Only before a repair is opened.
create or replace function ss_close_not_deficiency(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d ss_deficiencies; a jsonb;
begin
  select * into d from ss_deficiencies where id = p_id;
  if d.id is null then return refuse('safety.deficiency.work', 'No such report.'); end if;
  a := _ss_allow('safety.deficiency.work', d.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if d.status <> 'Reported' then return refuse('safety.deficiency.work', 'This report is ' || lower(d.status) || '. It closes through its re-check.', p_id::text); end if;
  if length(trim(coalesce(p_reason, ''))) < 10 then return refuse('safety.deficiency.work', 'Say why this is not a deficiency.'); end if;
  update ss_deficiencies set status = 'Not a deficiency', closed_reason = trim(p_reason) where id = p_id;
  perform _ss_step(p_id, 'Closed: not a deficiency', p_reason);
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- Ask Work Order again: when the first ask was not answered, or when the work order was closed without the work.
create or replace function ss_resend_deficiency(p_id uuid, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d ss_deficiencies; a jsonb;
begin
  select * into d from ss_deficiencies where id = p_id;
  if d.id is null then return refuse('safety.deficiency.work', 'No such report.'); end if;
  a := _ss_allow('safety.deficiency.work', d.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if d.status not in ('Reported', 'Repair opened') then return refuse('safety.deficiency.work', 'This report is ' || lower(d.status) || '.', p_id::text); end if;
  if d.status = 'Repair opened' then
    if length(trim(coalesce(p_reason, ''))) < 10 then return refuse('safety.deficiency.work', 'Say why the open work order will not do the repair.'); end if;
    update ss_deficiencies set status = 'Reported', attempt = attempt + 1, work_order = null, event = null where id = p_id;
    perform _ss_step(p_id, 'Repair asked for again', p_reason);
  else
    perform _ss_step(p_id, 'Repair asked for again', p_reason);
  end if;
  update ss_deficiencies set needs_repair = true where id = p_id;
  perform _ss_send_deficiency(p_id);
  return jsonb_build_object('allowed', true, 'id', p_id, 'status', (select status from ss_deficiencies where id = p_id),
    'work_order', (select work_order from ss_deficiencies where id = p_id));
end $$;

-- ------------------------------------------------------------------ inspections
-- p_results, weekly: one for every exterior door in use, [{door, ok, problem, note}].
-- p_results, maintenance check: one for each thing the rule lists, [{item, ok, note}].
create or replace function ss_record_inspection(p_campus uuid, p_kind text, p_day date, p_during_school_hours boolean, p_results jsonb, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a jsonb; act text := 'safety.inspection.record'; today date := _ss_today(); ins uuid; x jsonb; did uuid; def uuid;
        nfail int := 0; n int := 0; weekly boolean := p_kind = 'Weekly exterior doors'; keep int := coalesce(setting_num('safety_inspection_entry_days'), 7)::int;
        defs uuid[] := '{}'; itm text;
begin
  if p_campus is null or not _ss_campus_ok(p_campus) then return refuse(act, 'Choose a campus.'); end if;
  a := _ss_allow(act, p_campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind is null or p_kind not in ('Weekly exterior doors', 'Twice-yearly maintenance check') then return refuse(act, 'Choose the weekly inspection or the maintenance check.'); end if;
  if p_day is null or p_day > today then return refuse(act, 'Give the day of the inspection. It cannot be in the future.'); end if;
  if jsonb_typeof(p_results) is distinct from 'array' or jsonb_array_length(p_results) = 0 then return refuse(act, 'Answer for each item.'); end if;
  if weekly then
    if p_day < today - keep then
      return refuse(act, format('An inspection is entered within %s days of the walk. That week stays as it is; a reason can be written beside it.', keep)); end if;
    if p_during_school_hours is null then return refuse(act, 'Say whether the walk was during school hours.'); end if;
    if not exists (select 1 from ss_doors d where d.campus = p_campus and _ss_sweep_door(d)) then
      return refuse(act, 'This campus has no exterior doors on its register yet. Add them first.'); end if;
    if exists (select 1 from ss_doors d where d.campus = p_campus and _ss_sweep_door(d)
                 and (select count(*) from jsonb_array_elements(p_results) r where r ->> 'door' = d.id::text) <> 1) then
      return refuse(act, 'Answer once for every exterior door in use. One or more is missing.'); end if;
    if exists (select 1 from jsonb_array_elements(p_results) r where not exists (select 1 from ss_doors d where d.campus = p_campus and _ss_sweep_door(d) and d.id::text = r ->> 'door')) then
      return refuse(act, 'One of the doors answered for is not an exterior door in use at this campus.'); end if;
    if exists (select 1 from jsonb_array_elements(p_results) r where _ss_bool(r ->> 'ok') is null
                  or (not _ss_bool(r ->> 'ok') and not (coalesce(r ->> 'problem', '') = any (_ss_problems())))) then
      return refuse(act, 'Say for each door whether it was closed, latched and locked, and what was wrong where it was not.'); end if;
  else
    if p_day < today - 30 then return refuse(act, 'A maintenance check is entered within 30 days of the day it was done.'); end if;
    if exists (select 1 from unnest(_ss_maintenance_items()) i where (select count(*) from jsonb_array_elements(p_results) r where r ->> 'item' = i) <> 1)
       or jsonb_array_length(p_results) <> cardinality(_ss_maintenance_items()) then
      return refuse(act, 'Answer once for each: ' || array_to_string(_ss_maintenance_items(), ', ') || '.'); end if;
    if exists (select 1 from jsonb_array_elements(p_results) r where _ss_bool(r ->> 'ok') is null
                  or (not _ss_bool(r ->> 'ok') and length(trim(coalesce(r ->> 'note', ''))) < 10)) then
      return refuse(act, 'Say for each whether it works, and what is wrong where it does not.'); end if;
  end if;
  if exists (select 1 from jsonb_array_elements(p_results) r where length(coalesce(r ->> 'note', '')) > 300) then return refuse(act, 'Keep each note to 300 characters.'); end if;

  insert into ss_inspections (campus, kind, day, week_start, during_school_hours, inspector, note, created_by)
    values (p_campus, p_kind, p_day, _ss_week(p_day), case when weekly then p_during_school_hours end, me, nullif(trim(p_note), ''), me) returning id into ins;
  for x in select * from jsonb_array_elements(p_results) loop
    n := n + 1; def := null; did := _ss_uuid(x ->> 'door'); itm := case when not weekly then x ->> 'item' end;
    if not _ss_bool(x ->> 'ok') then
      nfail := nfail + 1;
      def := _ss_open_deficiency(p_campus, did, itm, case when weekly then 'Weekly inspection' else 'Maintenance check' end, ins,
               case when weekly then x ->> 'problem' else 'Does not work' end, x ->> 'note', null);
      if not (def = any (defs)) then defs := defs || def; end if;
    end if;
    insert into ss_inspection_results (inspection, door, item, ok, problem, note, deficiency)
      values (ins, case when weekly then did end, itm, _ss_bool(x ->> 'ok'), case when not _ss_bool(x ->> 'ok') then case when weekly then x ->> 'problem' else 'Does not work' end end,
              nullif(trim(x ->> 'note'), ''), def);
  end loop;
  update ss_inspections set checked = n, failed = nfail where id = ins;
  if not weekly then
    perform _ss_tick('door.maintenance', p_campus, p_day, 'Inspection', ins, format('Maintenance check recorded for %s: %s of %s work.', to_char(p_day, 'FMMonth FMDD, YYYY'), n - nfail, n));
  end if;
  if nfail > 0 and _ss_campus_head(p_campus) is not null and _ss_campus_head(p_campus) is distinct from me then
    perform notify(_ss_campus_head(p_campus), 'safety.door_failed', jsonb_build_object('campus', _ss_campus_name(p_campus),
      'count', case when nfail = 1 then 'One problem was' else nfail || ' problems were' end), null);
  end if;
  perform write_audit(act, 'Allowed', ins::text);
  return jsonb_build_object('allowed', true, 'id', ins, 'checked', n, 'failed', nfail, 'deficiencies', to_jsonb(defs),
    'counts_for_week', weekly and p_during_school_hours);
end $$;

-- Write beside a week why it has no inspection (a break, a closure). The week still reads as not inspected.
create or replace function ss_note_week(p_campus uuid, p_week date, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; wk date := _ss_week(p_week);
begin
  if p_campus is null or not _ss_campus_ok(p_campus) or p_week is null then return refuse('safety.door.manage', 'Choose a campus and a week.'); end if;
  a := _ss_allow('safety.door.manage', p_campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if wk > _ss_week(_ss_today()) + 60 then return refuse('safety.door.manage', 'That week is too far ahead.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('safety.door.manage', 'Say why, in a few words.'); end if;
  insert into ss_week_notes (campus, week_start, reason, noted_by) values (p_campus, wk, trim(p_reason), current_person_id())
    on conflict (org_id, campus, week_start) do update set reason = excluded.reason, noted_by = excluded.noted_by, noted_at = now();
  return jsonb_build_object('allowed', true, 'week', wk);
end $$;

-- ------------------------------------------------------------------ reads
-- One week at one campus, as the record shows it.
create or replace function _ss_week_state(p_campus uuid, p_week date) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('week', p_week,
    'state', case when c.id is not null then 'Inspected'
                  when p_week = _ss_week(_ss_today()) and wn.id is null then 'Due this week'
                  when o.id is not null then 'Not during school hours'
                  else 'No inspection recorded' end,
    'day', coalesce(c.day, o.day), 'by', _ss_person(coalesce(c.inspector, o.inspector)), 'checked', coalesce(c.checked, o.checked), 'failed', coalesce(c.failed, o.failed),
    'inspection', coalesce(c.id, o.id), 'entered', coalesce(c.created_at, o.created_at)::date,
    'reason', wn.reason, 'noted_by', _ss_person(wn.noted_by), 'noted_on', wn.noted_at::date)
    from (select 1) one
    left join lateral (select * from ss_inspections i where i.campus = p_campus and i.kind = 'Weekly exterior doors' and i.week_start = p_week and i.during_school_hours order by i.day, i.created_at limit 1) c on true
    left join lateral (select * from ss_inspections i where i.campus = p_campus and i.kind = 'Weekly exterior doors' and i.week_start = p_week and not i.during_school_hours order by i.day, i.created_at limit 1) o on true
    left join ss_week_notes wn on wn.campus = p_campus and wn.week_start = p_week
$$;
create or replace function _ss_deficiency(d ss_deficiencies) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', d.id, 'campus', d.campus, 'campus_name', _ss_campus_name(d.campus), 'door', d.door, 'what', coalesce(_ss_door_label(d.door), d.item, 'A door or lock'),
    'source', d.source, 'problem', d.problem, 'detail', d.detail, 'where', coalesce(d.where_text, (select x.location from ss_doors x where x.id = d.door)),
    'needs_repair', d.needs_repair, 'priority', d.priority, 'status', d.status, 'attempt', d.attempt, 'work_order', d.work_order,
    'reported_by', _ss_person(d.reported_by), 'reported_on', d.reported_at::date, 'fixed_by', _ss_person(d.fixed_by), 'fixed_on', d.fixed_at::date, 'fix_note', d.fix_note,
    'rechecked_by', _ss_person(d.rechecked_by), 'rechecked_on', d.rechecked_at::date, 'recheck_note', d.recheck_note, 'closed_reason', d.closed_reason,
    'recheck_due', case when d.status = 'Fixed, awaiting re-check' then d.fixed_at::date + coalesce(setting_num('safety_recheck_days'), 5)::int end,
    'recheck_late', d.status = 'Fixed, awaiting re-check' and d.fixed_at::date + coalesce(setting_num('safety_recheck_days'), 5)::int < _ss_today(),
    'days_open', case when d.status in ('Closed', 'Not a deficiency') then null else _ss_today() - d.reported_at::date end,
    'mine_to_recheck', d.status = 'Fixed, awaiting re-check' and d.fixed_by is distinct from current_person_id(),
    'steps', coalesce((select jsonb_agg(jsonb_build_object('at', s.at, 'by', _ss_person(s.person), 'step', s.step, 'note', s.note) order by s.at, s.id) from ss_deficiency_steps s where s.deficiency = d.id), '[]'))
$$;
revoke all on function _ss_week_state(uuid, date), _ss_deficiency(ss_deficiencies) from public, anon, authenticated;

-- A campus's door register, for the people who may see it.
create or replace function ss_doors(p_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if p_campus is null or not _ss_sees(p_campus) then return null; end if;
  perform _ss_note_read('Door register', p_campus);
  return jsonb_build_object('campus', p_campus, 'name', _ss_campus_name(p_campus), 'stamp', _ss_stamp('Door registers'),
    'can', jsonb_build_object('manage', _ss_can('safety.door.manage') or _ss_campus_lead(p_campus), 'inspect', _ss_may_inspect(p_campus)),
    'kinds', jsonb_build_array('Exterior', 'Exterior classroom', 'Portable', 'Interior classroom', 'Other'),
    'rules', jsonb_build_array(_ss_rule('door.numbered'), _ss_rule('door.closed'), _ss_rule('door.weekly'), _ss_rule('door.maintenance')),
    'inspectors', coalesce((select jsonb_agg(jsonb_build_object('person', i.person, 'name', _ss_person(i.person), 'named_by', _ss_person(i.named_by), 'named_on', i.named_at::date) order by _ss_person(i.person))
        from ss_campus_inspectors i where i.campus = p_campus and i.ended_at is null), '[]'),
    'doors', coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'number', d.number, 'kind', d.kind, 'location', d.location, 'numbered_outside', d.numbered_outside,
          'numbered_inside', d.numbered_inside, 'primary_entrance', d.primary_entrance, 'in_use', d.in_use, 'note', d.note, 'weekly', _ss_sweep_door(d),
          'open_reports', (select count(*) from ss_deficiencies f where f.door = d.id and f.status not in ('Closed', 'Not a deficiency')),
          'last_checked', (select max(i.day) from ss_inspection_results r join ss_inspections i on i.id = r.inspection where r.door = d.id))
        order by length(d.number), d.number) from ss_doors d where d.campus = p_campus), '[]'));
end $$;

-- What the person walking needs. With no campus: the campuses where the person may record an inspection.
create or replace function ss_door_walk(p_campus uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if current_person_id() is null then return null; end if;
  if p_campus is null then
    return (select jsonb_agg(jsonb_build_object('campus', u.location, 'name', _ss_campus_name(u.location),
               'doors', (select count(*) from ss_doors d where d.campus = u.location and _ss_sweep_door(d)),
               'week', _ss_week_state(u.location, _ss_week(_ss_today())) -> 'state') order by _ss_campus_name(u.location))
              from org_units u where u.kind = 'campus' and u.location is not null and _ss_may_inspect(u.location)
               and coalesce((select p.in_use from ss_campus_profile p where p.campus = u.location), true));
  end if;
  if not _ss_may_inspect(p_campus) then return null; end if;
  perform _ss_note_read('Door inspection', p_campus);
  return jsonb_build_object('campus', p_campus, 'name', _ss_campus_name(p_campus), 'today', _ss_today(), 'week', _ss_week_state(p_campus, _ss_week(_ss_today())),
    'entry_days', coalesce(setting_num('safety_inspection_entry_days'), 7)::int, 'problems', to_jsonb(_ss_problems()), 'maintenance_items', to_jsonb(_ss_maintenance_items()),
    'rules', jsonb_build_array(_ss_rule('door.weekly'), _ss_rule('door.maintenance')), 'stamp', _ss_stamp('Door registers'),
    'doors', coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'number', d.number, 'kind', d.kind, 'location', d.location, 'primary_entrance', d.primary_entrance,
          'open_report', (select f.problem from ss_deficiencies f where f.door = d.id and f.status not in ('Closed', 'Not a deficiency') order by f.reported_at limit 1))
        order by length(d.number), d.number) from ss_doors d where d.campus = p_campus and _ss_sweep_door(d)), '[]'));
end $$;

-- The last weeks at a campus, newest first, and its maintenance checks this year.
create or replace function ss_door_weeks(p_campus uuid, p_weeks int default 12) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int := least(greatest(coalesce(p_weeks, 12), 1), 60); this date := _ss_week(_ss_today());
begin
  if p_campus is null or not _ss_sees(p_campus) then return null; end if;
  perform _ss_note_read('Door inspections', p_campus);
  return jsonb_build_object('campus', p_campus, 'name', _ss_campus_name(p_campus), 'rule', _ss_rule('door.weekly'),
    'can', jsonb_build_object('note', _ss_can('safety.door.manage') or _ss_campus_lead(p_campus), 'inspect', _ss_may_inspect(p_campus)),
    'weeks', (select jsonb_agg(_ss_week_state(p_campus, (this - 7 * g)::date) order by g) from generate_series(0, n - 1) g),
    'checks', coalesce((select jsonb_agg(jsonb_build_object('id', i.id, 'day', i.day, 'by', _ss_person(i.inspector), 'checked', i.checked, 'failed', i.failed) order by i.day desc)
        from ss_inspections i where i.campus = p_campus and i.kind = 'Twice-yearly maintenance check' and i.day >= _ss_year_start(_ss_today())), '[]'));
end $$;

-- One inspection, answer by answer.
create or replace function ss_inspection(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare i ss_inspections;
begin
  select * into i from ss_inspections where id = p_id;
  if i.id is null or not _ss_sees(i.campus) then return null; end if;
  perform _ss_note_read('Door inspection', i.campus, i.id);
  return jsonb_build_object('id', i.id, 'campus', i.campus, 'name', _ss_campus_name(i.campus), 'kind', i.kind, 'day', i.day, 'during_school_hours', i.during_school_hours,
    'by', _ss_person(i.inspector), 'entered', i.created_at, 'checked', i.checked, 'failed', i.failed, 'note', i.note, 'stamp', _ss_stamp('Door registers'),
    'results', coalesce((select jsonb_agg(jsonb_build_object('what', coalesce(_ss_door_label(r.door), r.item), 'ok', r.ok, 'problem', r.problem, 'note', r.note, 'report', r.deficiency)
        order by r.ok, coalesce(_ss_door_label(r.door), r.item)) from ss_inspection_results r where r.inspection = i.id), '[]'));
end $$;

-- Reports of something wrong. p_show: 'Open' (default), 'Closed', 'All'.
create or replace function ss_deficiencies(p_campus uuid default null, p_show text default 'Open') returns jsonb language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses();
begin
  if cardinality(mine) = 0 then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  perform _ss_note_read('Deficiency reports', p_campus);
  return jsonb_build_object('show', coalesce(p_show, 'Open'), 'stamp', _ss_stamp('Door registers'),
    'recheck_days', coalesce(setting_num('safety_recheck_days'), 5)::int,
    -- Whoever reaches here without the department's view is a campus lead, who works their own campus's reports.
    'can', jsonb_build_object('work', _ss_can('safety.deficiency.work') or not _ss_can('safety.view')),
    'reports', coalesce((select jsonb_agg(_ss_deficiency(d) order by (d.status = 'Fixed, awaiting re-check') desc, d.reported_at) from ss_deficiencies d
       where d.campus = any (mine) and (p_campus is null or d.campus = p_campus)
         and case coalesce(p_show, 'Open') when 'Open' then d.status not in ('Closed', 'Not a deficiency') when 'Closed' then d.status in ('Closed', 'Not a deficiency') else true end), '[]'));
end $$;

-- What any member of staff needs to report a door or lock: the campuses and the list of faults. Nothing from the register.
create or replace function ss_report_options() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if check_authority(current_person_id(), 'safety.deficiency.report', 'safety') is not null then return null; end if;
  return jsonb_build_object('problems', to_jsonb(_ss_problems()),
    'campuses', coalesce((select jsonb_agg(jsonb_build_object('campus', u.location, 'name', _ss_campus_name(u.location)) order by _ss_campus_name(u.location))
        from org_units u where u.kind = 'campus' and u.location is not null), '[]'));
end $$;

-- ------------------------------------------------------------------ Today
create or replace function _ss_today_doors(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'doors', (select count(*) from ss_doors d where d.campus = p_campus and _ss_sweep_door(d)),
    'not_numbered', (select count(*) from ss_doors d where d.campus = p_campus and _ss_sweep_door(d) and (d.numbered_outside is not true or d.numbered_inside is not true)),
    'week', _ss_week_state(p_campus, _ss_week(_ss_today())),
    'weeks_without', (select count(*) from generate_series(1, 12) g
        where (_ss_week_state(p_campus, (_ss_week(_ss_today()) - 7 * g)::date) ->> 'state') in ('No inspection recorded', 'Not during school hours')
          and (_ss_week(_ss_today()) - 7 * g)::date >= greatest(_ss_year_start(_ss_today()), (select min(i.week_start) from ss_inspections i where i.campus = p_campus))),
    'open_reports', (select count(*) from ss_deficiencies f where f.campus = p_campus and f.status in ('Reported', 'Repair opened')),
    'to_recheck', (select count(*) from ss_deficiencies f where f.campus = p_campus and f.status = 'Fixed, awaiting re-check'),
    'recheck_late', (select count(*) from ss_deficiencies f where f.campus = p_campus and f.status = 'Fixed, awaiting re-check'
        and f.fixed_at::date + coalesce(setting_num('safety_recheck_days'), 5)::int < _ss_today()))
$$;
revoke all on function _ss_today_doors(uuid) from public, anon, authenticated;
create or replace function _ss_today_more(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('doors', _ss_today_doors(p_campus))
$$;

-- ------------------------------------------------------------------ loading a door register
create or replace function _ss_import_door(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare camp uuid; id_ uuid;
begin
  select l.id into camp from records l where l.kind = 'location' and lower(l.key) = lower(_cell(r, 'campus'));
  if camp is null or not _ss_campus_ok(camp) then raise exception 'There is no campus with the location key "%".', _cell(r, 'campus'); end if;
  select d.id into id_ from ss_doors d where d.campus = camp and lower(trim(d.number)) = lower(trim(_cell(r, 'number')));
  perform _ok(ss_save_door(id_, camp, jsonb_build_object('number', _cell(r, 'number'), 'kind', coalesce(_cell(r, 'kind'), 'Exterior'), 'location', _cell(r, 'location'),
    'numbered_outside', _cell(r, 'numbered_outside'), 'numbered_inside', _cell(r, 'numbered_inside'), 'primary_entrance', _cell(r, 'primary_entrance'),
    'in_use', coalesce(_cell(r, 'in_use'), 'yes'), 'note', _cell(r, 'note'))));
  return 'Door ' || _cell(r, 'number');
end $$;
revoke all on function _ss_import_door(jsonb) from public, anon, authenticated;

do $$
declare d text;
begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''safety_doors''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'safety_doors' then
      return _ss_import_door(r);
    when 'student_families' then$x$);
    if position('when ''safety_doors''' in d) = 0 then raise exception '_import_row did not take the safety kinds'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('safety_doors', 'Door register', 'Each campus''s numbered doors. A row whose campus and number are already on file replaces that door''s details. Leave a yes-or-no column blank when the answer is not known: blank means not answered. The register is security confidential: keep the file as you would keep the register.', 'Safety and Security (Specialist and above)',
   '[{"name": "campus", "required": true, "type": "text", "help": "The campus''s location key.", "example": "RBE"},
     {"name": "number", "required": true, "type": "text", "help": "The number on the door.", "example": "14"},
     {"name": "kind", "required": false, "type": "text", "help": "Exterior, Exterior classroom, Portable, Interior classroom or Other. Blank means Exterior.", "example": "Exterior"},
     {"name": "location", "required": false, "type": "text", "help": "Where the door is, for someone walking the building.", "example": "North stair, by the gym"},
     {"name": "numbered_outside", "required": false, "type": "boolean", "help": "Is the number posted on the outside?", "example": "yes"},
     {"name": "numbered_inside", "required": false, "type": "boolean", "help": "Is the number posted on the inside?", "example": "yes"},
     {"name": "primary_entrance", "required": false, "type": "boolean", "help": "Is this a main entrance?", "example": "no"},
     {"name": "in_use", "required": false, "type": "boolean", "help": "Blank means yes.", "example": "yes"},
     {"name": "note", "required": false, "type": "text", "help": "Anything the inspector should know.", "example": "Card reader on the left"}]'::jsonb, 90)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
