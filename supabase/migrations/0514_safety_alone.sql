-- 0514: Safety and Security by itself.
--
--   - a door or a piece of equipment that needed a repair could never be marked fixed, re-checked or closed: its report waited
--     for a work order in a stack that is off, which nobody could open;
--   - a new district's Doors screen opened on a list of missed weeks from before it had started here;
--   - campus facts, safety equipment and the drills already held this year had no sheet.
--
-- The one rule that must not bend: whoever fixed a problem is never the one who re-checks it. That stays as it is.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'safety alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

do $do$
begin
  -- No work order is opened for a stack that is off
  perform pg_temp.swap('facilities_on_safety_deficiency(bigint)', $x$begin
  select * into e from events where id = p_event;$x$, $x$begin
  if not _stack_on('facilities') then return; end if;
  select * into e from events where id = p_event;$x$);
  -- and one that was opened before does not hold the report: a person says it is fixed, and someone else re-checks it
  perform pg_temp.swap('ss_mark_fixed(uuid,text)', $x$  if d.status = 'Repair opened' then return$x$, $x$  if d.status = 'Repair opened' and not _stack_on('facilities') then d.status := 'Reported'; end if;
  if d.status = 'Repair opened' then return$x$);
  perform pg_temp.swap('ss_close_not_deficiency(uuid,text)', $x$  if d.status <> 'Reported' then return$x$, $x$  if d.status <> 'Reported' and not (d.status = 'Repair opened' and not _stack_on('facilities')) then return$x$);
end $do$;

-- ---------- the week a campus started here ----------
-- Weeks before it are the district's own paper, not a missed inspection
create function _ss_watch_from(p_campus uuid) returns date language sql stable security definer set search_path = public as $$
  select _ss_week(least(
    (select (u.created_at at time zone _tz())::date from org_units u where u.kind = 'campus' and u.location = p_campus order by u.created_at limit 1),
    (select min(day) from ss_inspections where campus = p_campus), (select min(week_start) from ss_week_notes where campus = p_campus)))
$$;
do $do$
begin
  perform pg_temp.swap('ss_door_weeks(uuid,integer)', $x$from generate_series(0, n - 1) g),$x$, $x$from generate_series(0, n - 1) g
                where (this - 7 * g)::date >= least(coalesce(_ss_watch_from(p_campus), this), this)), 'since', _ss_watch_from(p_campus),$x$);
  -- A drill is entered within 30 days. The one exception is a sheet of drills held this school year before the campus started
  -- here, loaded by someone who may set the stack up. Each says in its notes that it came from the district's own records
  perform pg_temp.swap('ss_log_drill(uuid,uuid,text,jsonb)', $x$  if day_ < _ss_today() - 30 then return$x$,
    $x$  if day_ < _ss_today() - 30 and not (p_id is null and coalesce(current_setting('k12.load', true), '') <> '' and _ss_can('safety.setup')
        and day_ < _ss_watch_from(camp) and day_ >= _ss_year_start(_ss_today())) then return$x$);
end $do$;

-- True for a safety person in a district with no campus on its org chart. The screens then say what to load, not that they are closed
create function ss_no_campus() returns boolean language sql stable security definer set search_path = public as $$
  select _ss_can('safety.view') and not exists (select 1 from org_units where kind = 'campus' and location is not null)
$$;

-- ---------- three sheets ----------
create function _ss_campus_named(p text) returns uuid language plpgsql stable set search_path = public as $$
declare v uuid := _find_place(p);
begin
  if v is null then raise exception 'Give the campus.'; end if;
  if not _ss_campus_ok(v) then raise exception '% is not on the org chart as a campus yet. Load it on Schools and buildings.', (select name from records where id = v); end if;
  return v;
end $$;
create function _load_safety_equipment(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare camp uuid := _ss_campus_named(_cell(r, 'campus')); k text; id_ uuid; lbl text := _cell(r, 'label'); st text;
begin
  select x into k from unnest(array['Silent panic alert', 'Radio', 'Key box', 'Breaching tool', 'Ballistic shield', 'Bleeding control station', 'AED', 'Opioid antagonist', '9-1-1 location data', 'Other']) x where lower(x) = lower(_cell(r, 'kind'));
  if k is null then k := 'Other'; lbl := coalesce(lbl, _cell(r, 'kind')); end if;      -- their word is kept as what it is
  st := (select x from unnest(array['In service', 'Out of service', 'Removed']) x where lower(x) = lower(coalesce(_cell(r, 'status'), 'In service')));
  if st is null then raise exception 'Status is In service, Out of service or Removed.'; end if;
  select id into id_ from ss_equipment e where e.campus = camp and case when _cell(r, 'tag') is not null then lower(e.tag) = lower(_cell(r, 'tag')) else e.tag is null and e.kind = k and lower(e.location) = lower(_cell(r, 'location')) end limit 1;
  perform _ok(ss_save_equipment(id_, camp, jsonb_build_object('kind', k, 'label', lbl, 'location', _cell(r, 'location'), 'tag', _cell(r, 'tag'), 'installed_on', _cell(r, 'installed_on')::date, 'expires_on', _cell(r, 'expires_on')::date,
    'test_days', _cell(r, 'test_days'), 'status', st)));
  return k || ' at ' || _cell(r, 'location');
end $$;
create function _load_drill(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare camp uuid := _ss_campus_named(_cell(r, 'campus')); d date := _cell(r, 'day')::date; k text; at_ text := _cell(r, 'started_at'); res jsonb;
begin
  select x into k from unnest(_ss_drill_kinds()) x where lower(x) = lower(regexp_replace(_cell(r, 'kind'), '\s+drill$', '', 'i'));
  if exists (select 1 from ss_drills where campus = camp and kind = k and status = 'Held' and day = d and (at_ is null or started_at is null or started_at = _ss_time(at_))) then
    return format('%s drill on %s is already on file', k, d); end if;
  res := _ok(ss_log_drill(null, camp, coalesce(k, _cell(r, 'kind')), jsonb_strip_nulls(jsonb_build_object('day', d, 'started_at', at_, 'minutes', _cell(r, 'minutes'), 'participants', _cell(r, 'participants'), 'announced', _cell(r, 'announced'),
    'notes', concat_ws(' ', _cell(r, 'notes'), 'Loaded from the district''s own records' || coalesce(', kept at ' || _cell(r, 'kept_at'), '') || '.')))));
  return format('%s drill on %s%s', k, d, case when (res ->> 'counted')::boolean then ', counted for its duty' else '' end);
end $$;
do $do$
begin
  perform pg_temp.swap('_ss_import_door(jsonb)', $x$  select l.id into camp from records l where l.kind = 'location' and lower(l.key) = lower(_cell(r, 'campus'));
  if camp is null or not _ss_campus_ok(camp) then raise exception 'There is no campus with the location key "%".', _cell(r, 'campus'); end if;$x$, $x$  camp := _ss_campus_named(_cell(r, 'campus'));$x$);
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  when 'mfa_rules' then$x$, $x$  when 'safety_campuses' then
    v := _ss_campus_named(_cell(r,'campus'));
    perform _ok(ss_save_campus_profile(v, jsonb_build_object('in_use', coalesce(_cell(r,'in_use'), 'yes'), 'near_rail', _cell(r,'railroad_within_1000_yards'), 'polling_place', _cell(r,'polling_place'),
      'fire_drills_per_semester', _cell(r,'fire_drills_each_semester'), 'fire_authority', _cell(r,'fire_authority'), 'note', _cell(r,'note'))));
    return 'Campus ' || _cell(r,'campus');
  when 'safety_equipment' then return _load_safety_equipment(r);
  when 'safety_drills' then return _load_drill(r);
  when 'mfa_rules' then$x$);
end $do$;

-- The sheets, as scripts/import_spec.py has them: safety_campuses safety_equipment safety_drills
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('safety_campuses', 'Campus safety facts', 'What the safety rules need to know about each campus. The year''s calendar is built from it. Load schools first.', 'Safety and Security (Manager and above)', '[{"name": "campus", "required": true, "type": "location key or name", "help": "", "example": "RBE"}, {"name": "railroad_within_1000_yards", "required": false, "type": "yes | no", "help": "Blank means not answered yet.", "example": "no"}, {"name": "polling_place", "required": false, "type": "yes | no", "help": "Blank means not answered yet.", "example": "yes"}, {"name": "fire_drills_each_semester", "required": false, "type": "number", "help": "Only when your fire authority set a number.", "example": ""}, {"name": "fire_authority", "required": false, "type": "text", "help": "Who set it. Required with a number.", "example": ""}, {"name": "in_use", "required": false, "type": "yes | no", "help": "Blank means yes.", "example": "yes"}, {"name": "note", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 114),
  ('safety_equipment', 'Safety equipment', 'Panic alerts, radios, AEDs and the rest, at each campus. The same tag at a campus is updated, not doubled.', 'Safety and Security (Specialist and above)', '[{"name": "campus", "required": true, "type": "location key or name", "help": "", "example": "RBE"}, {"name": "kind", "required": true, "type": "Silent panic alert | Radio | Key box | Breaching tool | Ballistic shield | Bleeding control station | AED | Opioid antagonist | 9-1-1 location data | Other", "help": "Any other word is kept as Other, with your word beside it.", "example": "AED"}, {"name": "location", "required": true, "type": "text", "help": "The room or area.", "example": "Front office"}, {"name": "tag", "required": false, "type": "text", "help": "The number on it.", "example": "AED-0412"}, {"name": "label", "required": false, "type": "text", "help": "What it is, for Other.", "example": ""}, {"name": "installed_on", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2025-08-01"}, {"name": "expires_on", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2027-08-01"}, {"name": "test_days", "required": false, "type": "number", "help": "Days between tests, 7 to 400. Blank uses the district''s setting.", "example": "30"}, {"name": "status", "required": false, "type": "In service | Out of service | Removed", "help": "Blank means In service.", "example": "In service"}]'::jsonb, 115),
  ('safety_drills', 'Drills held', 'Drills already held this school year. Counts and times only, never a student''s name. A drill held before the campus started here may be older than 30 days, and its notes say it came from your own records.', 'Safety and Security. Drills from before a campus started here: Manager and above', '[{"name": "campus", "required": true, "type": "location key or name", "help": "", "example": "RBE"}, {"name": "kind", "required": true, "type": "Secure | Lockdown | Evacuation | Shelter | Fire", "help": "", "example": "Fire"}, {"name": "day", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-09-14"}, {"name": "started_at", "required": false, "type": "time 09:30", "help": "", "example": "09:30"}, {"name": "minutes", "required": true, "type": "number", "help": "How long it took.", "example": "12"}, {"name": "participants", "required": false, "type": "number", "help": "", "example": "540"}, {"name": "announced", "required": false, "type": "yes | no", "help": "", "example": "no"}, {"name": "kept_at", "required": false, "type": "text", "help": "Where the paper record is kept.", "example": "Safety office, 2026 binder"}, {"name": "notes", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 116)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('safety', 'safety_campuses'), ('safety', 'safety_equipment'), ('safety', 'safety_drills') on conflict do nothing;
update import_kinds set in_pieces = true where kind in ('safety_campuses', 'safety_equipment', 'safety_drills');

select _hand_functions_to_app();
