-- 0231 Transportation Stack, phase 5: scenarios (docs/work-orders/2026-12-12-transportation.md; design in
-- docs/design/transportation.md). Module `transportation`.
--
-- What this is: a whole proposed set of runs kept apart from what is in force. It starts as a copy, is edited and
-- compared, can be filled in by a built-in planner, is driven as a dry run, and is published a campus or a tier at
-- a time. A publish can be rolled back. Notices to families and drivers are drafts a person sends.
--
-- Rules of the stack, set here:
--   * A scenario is never published in one step (design rule 1). It is compared with what is in force: riders
--     moved, runs changed, added and closed, buses, miles and time. Drivers drive the changed runs and a person
--     writes down how it went. Then a Manager or above publishes one campus or one tier. What stood before each
--     publish is kept, and the publish can be rolled back with a written reason.
--   * The planner proposes and a person publishes (design rule 2). The built-in planner writes only into a draft.
--     It works from straight lines times the district's factor and a district speed. Its miles and times are
--     labelled estimates. They are not road miles or drive times, and a dry run is asked for before a publish.
--   * Nothing in force changes until a publish. Every table of phases 2 to 4 is left alone by every edit here.
--   * A publish changes the runs in force through the same history as any route edit (0229): each run whose stops
--     change gets a version named for the scenario. A rollback writes one too.
--   * A rider is never left without a seat. A stage that would leave a rider on a closed run, or at a stop their
--     run no longer makes, is not published. A rollback that would do the same is refused.
--   * A rider someone moved by hand after a publish is left where that person put them when the publish is rolled
--     back. The rollback counts them and says so.
--   * A scenario read shows how many board at each stop, never who (design rule 6). The event a publish sends
--     carries ids and counts. A notice to families names the campus and the day and no stop, time or child. A
--     notice to drivers lists stops, times and counts and no rider.
--   * The system sends no notice. A person copies a draft, sends it their own way, and marks it sent.
-- Not here: road miles and drive times (the routing worker, 0232); a publish dated ahead; scenario runs drawn on
-- the map; placing one rider by hand from the screen; overriding the dry run.

-- ------------------------------------------------------------------ authority
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('transportation.scenario.manage',  'Specialist', null::int, 'Transportation Specialist and above build scenarios, run the planner, record dry runs and draft notices'),
  ('transportation.scenario.publish', 'Manager', null, 'Transportation Manager and above publish a stage of a scenario and roll a publish back')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'transportation');

-- ------------------------------------------------------------------ settings
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options, min_value, max_value)
select o.id, v.key, v.value, v.basis, 'Transportation', v.label, v.description, 'number', 'department:transportation', null::jsonb, v.min_value, v.max_value
  from organizations o, (values
  ('transportation_estimate_speed_mph', '20'::jsonb,
   'A district choice. No law sets it. It only shapes an estimate.',
   'Speed for estimated stop times',
   'The built-in planner turns its estimated miles into minutes at this speed, in miles an hour, from 5 to 45. Stops, turns and traffic are why it is low. An estimated time is a starting point for a dry run, never a promise.',
   5::numeric, 45::numeric),
  ('transportation_bell_margin_minutes', '10'::jsonb,
   'A district choice. No law sets it.',
   'Minutes between the bus and the bell',
   'The built-in planner aims a morning run to reach the campus this many minutes before the morning bell, and an afternoon run to leave this many minutes after the afternoon bell. From 0 to 60.',
   0::numeric, 60::numeric)
  ) v(key, value, basis, label, description, min_value, max_value)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ tables
-- No id is kept inside jsonb (a sandbox copy renumbers ids through foreign keys and uuid lists).
create table tr_scenarios (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) >= 2), note text,
  planned_on date,                                                 -- the day the district plans it to start; said in notices
  state text not null default 'Draft' check (state in ('Draft', 'Dry run', 'Published in part', 'Published', 'Set aside')),
  based_at timestamptz not null default clock_timestamp(),         -- when it was copied from what was in force
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table tr_publications (
  id uuid primary key default gen_random_uuid(), scenario uuid not null references tr_scenarios(id) on delete cascade,
  campus uuid references records(id), tier uuid references tr_tiers(id),          -- the stage: a campus, a tier, or both
  effective_on date not null,
  runs int not null default 0, runs_changed int not null default 0, riders_moved int not null default 0, riders_skipped int not null default 0,
  published_by uuid references people(id), published_at timestamptz not null default clock_timestamp(),
  rolled_back_by uuid references people(id), rolled_back_at timestamptz, rollback_reason text,
  check ((rolled_back_at is null) = (rollback_reason is null))
);
create table tr_scenario_runs (
  id uuid primary key default gen_random_uuid(), scenario uuid not null references tr_scenarios(id) on delete cascade,
  source_run uuid references tr_runs(id),                          -- the run in force it stands for; null for a run the scenario adds
  made_run uuid references tr_runs(id),                            -- the run a publish created for an added run
  route uuid references tr_routes(id),                             -- may wait; a publish needs it
  name text not null check (length(trim(name)) >= 2),
  direction text not null check (direction in ('To school', 'From school')),
  tier uuid references tr_tiers(id), campus uuid not null references records(id),
  keep boolean not null default true,                              -- false: the scenario closes this run
  proposed_by text not null default 'A person' check (proposed_by in ('A person', 'Built-in estimate', 'Routing worker')),
  times_estimated boolean not null default false,                  -- its stop times were worked out, not entered by a person
  source_stops uuid[] not null default '{}', source_times text[] not null default '{}',   -- the run in force as it stood at the copy
  changed_at timestamptz,                                          -- when its stops or its bus last changed in the scenario; a dry run before this no longer counts
  published uuid references tr_publications(id) on delete set null
);
create table tr_scenario_stops (
  id uuid primary key default gen_random_uuid(), scenario_run uuid not null references tr_scenario_runs(id) on delete cascade,
  stop uuid not null references tr_stops(id), seq int not null check (seq >= 1), at time
);
-- Where a rider boards in the scenario. No line for a rider and a direction means: as in force.
create table tr_scenario_riders (
  id uuid primary key default gen_random_uuid(), scenario uuid not null references tr_scenarios(id) on delete cascade,
  rider uuid not null references tr_riders(id) on delete cascade,
  scenario_run uuid not null references tr_scenario_runs(id) on delete cascade, stop uuid not null references tr_stops(id),
  direction text not null check (direction in ('To school', 'From school')),
  source_run uuid references tr_runs(id), source_stop uuid references tr_stops(id)        -- where the rider was in force when the line was made
);
create table tr_dry_runs (
  id uuid primary key default gen_random_uuid(), scenario_run uuid not null references tr_scenario_runs(id) on delete cascade,
  driver uuid not null references tr_drivers(id), driven_on date not null,
  result text not null check (result in ('Works', 'Problem')), note text,
  recorded_by uuid references people(id), recorded_at timestamptz not null default clock_timestamp(),
  check (result = 'Works' or length(trim(coalesce(note, ''))) >= 5)
);
-- What stood before a publish, so it can be put back.
create table tr_publication_runs (
  id uuid primary key default gen_random_uuid(), publication uuid not null references tr_publications(id) on delete cascade,
  run uuid not null references tr_runs(id), scenario_run uuid references tr_scenario_runs(id) on delete set null,
  existed boolean not null,                                        -- false: the publish created the run
  name text, route uuid references tr_routes(id), tier uuid references tr_tiers(id), active boolean,
  stops uuid[] not null default '{}', times text[] not null default '{}'
);
create table tr_publication_assignments (
  id uuid primary key default gen_random_uuid(), publication uuid not null references tr_publications(id) on delete cascade,
  rider uuid not null references tr_riders(id) on delete cascade, direction text not null,
  old_assignment uuid references tr_assignments(id) on delete set null, new_assignment uuid references tr_assignments(id) on delete set null
);
create table tr_notices (
  id uuid primary key default gen_random_uuid(), scenario uuid not null references tr_scenarios(id) on delete cascade,
  audience text not null check (audience in ('Parents', 'Drivers')),
  campus uuid not null references records(id), route uuid references tr_routes(id),      -- a drivers' notice is for one route
  subject text not null check (length(trim(subject)) >= 3), body text not null check (length(trim(body)) >= 10),
  state text not null default 'Draft' check (state in ('Draft', 'Marked sent')), sent_how text,
  drafted_by uuid references people(id), drafted_at timestamptz not null default clock_timestamp(),
  marked_by uuid references people(id), marked_at timestamptz,
  check ((state = 'Marked sent') = (marked_at is not null))
);
select _org_table(t) from unnest(array['tr_scenarios', 'tr_publications', 'tr_scenario_runs', 'tr_scenario_stops', 'tr_scenario_riders', 'tr_dry_runs', 'tr_publication_runs', 'tr_publication_assignments', 'tr_notices']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['tr_scenarios', 'tr_publications', 'tr_scenario_runs', 'tr_scenario_stops', 'tr_scenario_riders', 'tr_dry_runs', 'tr_publication_runs', 'tr_publication_assignments', 'tr_notices']::regclass[]) t;
create unique index tr_scenarios_name on tr_scenarios (org_id, lower(name));
create unique index tr_scenario_stops_stop on tr_scenario_stops (scenario_run, stop);
create unique index tr_scenario_riders_one on tr_scenario_riders (scenario, rider, direction);
create index on tr_scenario_runs (scenario); create index on tr_scenario_runs (source_run); create index on tr_scenario_stops (scenario_run, seq);
create index on tr_scenario_riders (scenario_run); create index on tr_dry_runs (scenario_run, recorded_at desc);
create index on tr_publications (scenario); create index on tr_publication_runs (publication); create index on tr_publication_runs (run);
create index on tr_publication_assignments (publication); create index on tr_notices (scenario);
revoke select on tr_scenarios, tr_publications, tr_scenario_runs, tr_scenario_stops, tr_scenario_riders, tr_dry_runs, tr_publication_runs, tr_publication_assignments, tr_notices from authenticated;

alter table tr_assignments add column publication uuid references tr_publications(id) on delete set null;   -- the publish that made it, if one did

-- ------------------------------------------------------------------ helpers
create or replace function _tr_count(n bigint, one text, many text) returns text language sql immutable set search_path = public as $$
  select n || ' ' || case when n = 1 then one else many end
$$;
create or replace function _tr_scenario_open(p_state text) returns boolean language sql immutable set search_path = public as $$
  select p_state in ('Draft', 'Dry run', 'Published in part')
$$;
create or replace function _tr_scenario_closed(p_state text) returns text language sql immutable set search_path = public as $$
  select case p_state when 'Published' then 'This scenario is published. Roll a publish back to change it, or start a new scenario.'
                      when 'Set aside' then 'This scenario was set aside. Start a new one.' end
$$;
-- A run's stops in order, and the time at each (null where none), for a run in force and for a run of a scenario.
create or replace function _tr_live_stops(p_run uuid, out stops uuid[], out times text[]) language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(rs.stop order by rs.seq), '{}'), coalesce(array_agg(to_char(rs.at, 'HH24:MI') order by rs.seq), '{}') from tr_run_stops rs where rs.run = p_run
$$;
create or replace function _tr_scn_stops(p_run uuid, out stops uuid[], out times text[]) language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(ss.stop order by ss.seq), '{}'), coalesce(array_agg(to_char(ss.at, 'HH24:MI') order by ss.seq), '{}') from tr_scenario_stops ss where ss.scenario_run = p_run
$$;
-- Estimated miles along a run: straight lines from stop to stop and to or from the campus, times the district's
-- factor. Null when the run has no stop or a point is missing: nothing is guessed.
create or replace function _tr_path_miles(p_stops uuid[], p_campus uuid, p_direction text) returns numeric language plpgsql stable security definer set search_path = public as $$
declare cp record; la numeric[]; lo numeric[]; n int := coalesce(cardinality(p_stops), 0); m numeric := 0; i int;
begin
  if n = 0 then return null; end if;
  select * into cp from _tr_campus_point(p_campus);
  if cp.lat is null then return null; end if;
  select array_agg(t.lat order by u.o), array_agg(t.lng order by u.o) into la, lo from unnest(p_stops) with ordinality u(id, o) left join tr_stops t on t.id = u.id;
  if exists (select 1 from unnest(la) x where x is null) then return null; end if;
  for i in 1 .. n - 1 loop m := m + _tr_miles(la[i], lo[i], la[i + 1], lo[i + 1]); end loop;
  m := m + case when p_direction = 'To school' then _tr_miles(la[n], lo[n], cp.lat, cp.lng) else _tr_miles(cp.lat, cp.lng, la[1], lo[1]) end;
  return round(m * _tr_factor(), 2);
end $$;
create or replace function _tr_span_minutes(p_times text[]) returns int language sql immutable set search_path = public as $$
  select (extract(epoch from max(_tr_time(t)) - min(_tr_time(t))) / 60)::int from unnest(p_times) t where t is not null
$$;
-- How a run of a scenario stands beside what is in force now: Published, Closing, New, Changed or Same.
create or replace function _tr_scenario_kind(sr tr_scenario_runs) returns text language sql stable security definer set search_path = public as $$
  select case when sr.published is not null then 'Published' when not sr.keep then 'Closing' when sr.source_run is null then 'New'
              when exists (select 1 from tr_runs n where n.id = sr.source_run and (n.route is distinct from sr.route or n.name <> sr.name or n.tier is distinct from sr.tier or not n.active)) then 'Changed'
              when (select l.stops <> s.stops or l.times <> s.times from _tr_live_stops(sr.source_run) l, _tr_scn_stops(sr.id) s) then 'Changed'
              else 'Same' end
$$;
-- A driver drives a run before a publish when its stops, its times or its bus are not what is in force.
create or replace function _tr_needs_drive(sr tr_scenario_runs) returns boolean language sql stable security definer set search_path = public as $$
  select sr.keep and sr.published is null and (sr.source_run is null
         or exists (select 1 from tr_runs n where n.id = sr.source_run and n.route is distinct from sr.route)
         or (select l.stops <> s.stops or l.times <> s.times from _tr_live_stops(sr.source_run) l, _tr_scn_stops(sr.id) s))
$$;
create or replace function _tr_drive_state(sr tr_scenario_runs) returns text language sql stable security definer set search_path = public as $$
  select case when not _tr_needs_drive(sr) then 'Not needed'
              else coalesce((select case when d.recorded_at <= coalesce(sr.changed_at, '-infinity') then 'Driven before the last change' else d.result end
                               from tr_dry_runs d where d.scenario_run = sr.id order by d.recorded_at desc limit 1), 'Not driven') end
$$;
-- The runs of a scenario a publish of this stage would act on: not yet published, for the campus, the tier, or both.
create or replace function _tr_stage(p_scenario uuid, p_campus uuid, p_tier uuid) returns setof tr_scenario_runs language sql stable security definer set search_path = public as $$
  select sr.* from tr_scenario_runs sr where sr.scenario = p_scenario and sr.published is null
     and (p_campus is null or sr.campus = p_campus) and (p_tier is null or sr.tier = p_tier)
$$;
-- Riders the stage would move: their line in the scenario is not where they are in force now.
create or replace function _tr_stage_moved(p_scenario uuid, p_campus uuid, p_tier uuid) returns int language sql stable security definer set search_path = public as $$
  select count(*)::int from tr_scenario_riders l join _tr_stage(p_scenario, p_campus, p_tier) sr on sr.id = l.scenario_run and sr.keep
    left join tr_assignments x on x.rider = l.rider and x.direction = l.direction and x.ends_on is null
   where l.scenario = p_scenario and (x.id is null or x.run is distinct from coalesce(sr.source_run, sr.made_run) or x.stop <> l.stop)
$$;
-- Riders the stage would leave on a run it closes, or at a stop their run no longer makes, with no line in the
-- stage that moves them.
create or replace function _tr_stage_stranded(p_scenario uuid, p_campus uuid, p_tier uuid) returns int language sql stable security definer set search_path = public as $$
  select count(*)::int from tr_assignments x join _tr_stage(p_scenario, p_campus, p_tier) sr on sr.source_run = x.run
   where x.ends_on is null
     and (not sr.keep or not exists (select 1 from tr_scenario_stops ss where ss.scenario_run = sr.id and ss.stop = x.stop))
     and not exists (select 1 from tr_scenario_riders l join _tr_stage(p_scenario, p_campus, p_tier) t on t.id = l.scenario_run and t.keep
                      where l.scenario = p_scenario and l.rider = x.rider and l.direction = x.direction)
$$;
create or replace function _tr_jsonb_reverse(p jsonb) returns jsonb language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(v order by n desc), '[]') from jsonb_array_elements(p) with ordinality x(v, n)
$$;
create or replace function _tr_setting_num(p_key text, p_low numeric, p_high numeric, p_default numeric) returns numeric language sql stable security definer set search_path = public as $$
  select case when f between p_low and p_high then f else p_default end
    from (select case when jsonb_typeof(v) = 'number' then (v #>> '{}')::numeric end as f from (select _setting(p_key) as v) s) x
$$;

-- ------------------------------------------------------------------ writes: a scenario and its runs
create or replace function tr_create_scenario(p_name text, p_note text default null, p_planned_on date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); id_ uuid; nr int; nd int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('transportation.scenario.manage', 'Give the scenario a name.'); end if;
  if exists (select 1 from tr_scenarios where lower(name) = lower(trim(p_name))) then return refuse('transportation.scenario.manage', 'There is already a scenario with that name.'); end if;
  insert into tr_scenarios (name, note, planned_on, created_by) values (trim(p_name), nullif(trim(coalesce(p_note, '')), ''), p_planned_on, current_person_id()) returning id into id_;
  insert into tr_scenario_runs (scenario, source_run, route, name, direction, tier, campus, source_stops, source_times)
    select id_, n.id, n.route, n.name, n.direction, n.tier, n.campus, l.stops, l.times from tr_runs n, _tr_live_stops(n.id) l where n.active;
  get diagnostics nr = row_count;
  insert into tr_scenario_stops (scenario_run, stop, seq, at)
    select sr.id, rs.stop, rs.seq, rs.at from tr_scenario_runs sr join tr_run_stops rs on rs.run = sr.source_run where sr.scenario = id_;
  insert into tr_scenario_riders (scenario, rider, scenario_run, stop, direction, source_run, source_stop)
    select id_, x.rider, sr.id, x.stop, x.direction, x.run, x.stop from tr_assignments x join tr_scenario_runs sr on sr.scenario = id_ and sr.source_run = x.run where x.ends_on is null;
  get diagnostics nd = row_count;
  return a || jsonb_build_object('id', id_, 'runs', nr, 'riders', nd);
end $$;

-- Draft to Dry run and back, and either one to Set aside. Published states come from publishing, never by hand.
create or replace function tr_scenario_set_state(p_scenario uuid, p_state text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); s tr_scenarios;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from tr_scenarios where id = p_scenario for update;
  if not found then return refuse('transportation.scenario.manage', 'No such scenario.'); end if;
  if p_state in ('Published', 'Published in part') then return refuse('transportation.scenario.manage', 'A scenario becomes published by publishing a stage, not by hand.'); end if;
  if p_state is null or p_state not in ('Draft', 'Dry run', 'Set aside') then return refuse('transportation.scenario.manage', 'A scenario is a Draft, in its Dry run, or Set aside.'); end if;
  if s.state = 'Published in part' then return refuse('transportation.scenario.manage', 'Part of this scenario is in force. Publish the rest, or roll the publish back first.'); end if;
  if s.state in ('Published', 'Set aside') then return refuse('transportation.scenario.manage', _tr_scenario_closed(s.state)); end if;
  if p_state = 'Dry run' and not exists (select 1 from tr_scenario_runs where scenario = p_scenario and keep) then
    return refuse('transportation.scenario.manage', 'This scenario keeps no run, so there is nothing to drive.'); end if;
  update tr_scenarios set state = p_state where id = p_scenario;
  return a || jsonb_build_object('id', p_scenario, 'state', p_state);
end $$;

-- Adds a run to a scenario (p_id null) or changes one. p_keep false sets a run that is in force to close, and takes
-- a run the scenario added back out.
create or replace function tr_scenario_save_run(p_scenario uuid, p_id uuid, p_route uuid, p_name text, p_direction text, p_tier uuid default null, p_campus uuid default null, p_keep boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); s tr_scenarios; sr tr_scenario_runs; id_ uuid; keep_ boolean := coalesce(p_keep, true); h text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from tr_scenarios where id = p_scenario for update;
  if not found then return refuse('transportation.scenario.manage', 'No such scenario.'); end if;
  if not _tr_scenario_open(s.state) then return refuse('transportation.scenario.manage', _tr_scenario_closed(s.state)); end if;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('transportation.scenario.manage', 'Give the run a name.'); end if;
  if p_direction is null or p_direction not in ('To school', 'From school') then return refuse('transportation.scenario.manage', 'A run goes To school or From school.'); end if;
  if p_campus is null or not _tr_campus_ok(p_campus) then return refuse('transportation.scenario.manage', 'Choose the campus the run serves.'); end if;
  if p_tier is not null and not exists (select 1 from tr_tiers where id = p_tier and p_campus = any (campuses)) then
    return refuse('transportation.scenario.manage', 'Choose a tier that campus is in.'); end if;
  if p_route is not null and not exists (select 1 from tr_routes where id = p_route and active) then return refuse('transportation.scenario.manage', 'Choose a route that is in use.'); end if;
  if keep_ and exists (select 1 from tr_scenario_runs x where x.scenario = p_scenario and x.keep and x.id is distinct from p_id and lower(x.name) = lower(trim(p_name)) and x.route is not distinct from p_route) then
    return refuse('transportation.scenario.manage', 'This scenario already has a run with that name on that route.'); end if;
  if p_id is null then
    if not keep_ then return refuse('transportation.scenario.manage', 'A run is added to stay. To close a run, choose the one to close.'); end if;
    insert into tr_scenario_runs (scenario, route, name, direction, tier, campus, changed_at) values (p_scenario, p_route, trim(p_name), p_direction, p_tier, p_campus, clock_timestamp()) returning id into id_;
    return a || jsonb_build_object('id', id_);
  end if;
  select * into sr from tr_scenario_runs where id = p_id and scenario = p_scenario;
  if not found then return refuse('transportation.scenario.manage', 'No such run in this scenario.'); end if;
  if sr.published is not null then return refuse('transportation.scenario.manage', 'That run of the scenario is published. Roll the publish back to change it.'); end if;
  if sr.source_run is not null and (sr.direction <> p_direction or sr.campus <> p_campus) then
    return refuse('transportation.scenario.manage', 'A run that stands for one in force keeps its direction and its campus. Add a new run instead.'); end if;
  if exists (select 1 from tr_scenario_riders where scenario_run = p_id) then
    if sr.direction <> p_direction or sr.campus <> p_campus then return refuse('transportation.scenario.manage', 'Riders are on this run in the scenario. Move them before changing its campus or direction.'); end if;
    if not keep_ then return refuse('transportation.scenario.manage', 'Riders are on this run in the scenario. Move them before setting it to close.'); end if;
  end if;
  if not keep_ and sr.source_run is null then
    begin
      delete from tr_scenario_runs where id = p_id;
    exception when raise_exception then
      get stacked diagnostics h = pg_exception_hint;
      if h = 'legal_hold' then return refuse('transportation.scenario.manage', 'A legal hold covers this run of the scenario, so it cannot be taken out.'); end if;
      raise;
    end;
    return a || jsonb_build_object('id', p_id, 'removed', true);
  end if;
  update tr_scenario_runs set route = p_route, name = trim(p_name), direction = p_direction, tier = p_tier, campus = p_campus, keep = keep_,
         changed_at = case when route is distinct from p_route then clock_timestamp() else changed_at end where id = p_id;
  return a || jsonb_build_object('id', p_id);
end $$;

-- p_stops: [{"stop": id, "at": "07:05"}, ...] in the order the bus makes them. Replaces the run's stops in the scenario.
create or replace function tr_scenario_set_stops(p_run uuid, p_stops jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); sr tr_scenario_runs; s tr_scenarios; j jsonb := coalesce(p_stops, '[]'); left_ text; os uuid[]; ot text[]; ns uuid[]; nt text[]; h text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  -- the scenario first, as apply and publish take it, so none of them interleaves with this edit
  select * into s from tr_scenarios where id = (select scenario from tr_scenario_runs where id = p_run) for update;
  select * into sr from tr_scenario_runs where id = p_run for update;
  if not found then return refuse('transportation.scenario.manage', 'No such run in a scenario.'); end if;
  if not _tr_scenario_open(s.state) then return refuse('transportation.scenario.manage', _tr_scenario_closed(s.state)); end if;
  if sr.published is not null then return refuse('transportation.scenario.manage', 'That run of the scenario is published. Roll the publish back to change it.'); end if;
  if not sr.keep then return refuse('transportation.scenario.manage', 'This run closes in the scenario. Set it to stay before giving it stops.'); end if;
  if jsonb_typeof(j) <> 'array' then return refuse('transportation.scenario.manage', 'Send the stops as a list.'); end if;
  if exists (select 1 from jsonb_array_elements(j) x where not exists (select 1 from tr_stops t where t.id::text = x ->> 'stop' and t.active)) then
    return refuse('transportation.scenario.manage', 'A run stops only at stops that are on file and in use.'); end if;
  if (select count(*) <> count(distinct x ->> 'stop') from jsonb_array_elements(j) x) then return refuse('transportation.scenario.manage', 'A run makes each stop once.'); end if;
  if exists (select 1 from jsonb_array_elements(j) x where nullif(trim(x ->> 'at'), '') is not null and _tr_time(x ->> 'at') is null) then
    return refuse('transportation.scenario.manage', 'A stop time is a 24-hour time such as 07:05.'); end if;
  select t.name into left_ from tr_scenario_riders l join tr_stops t on t.id = l.stop
   where l.scenario_run = p_run and not exists (select 1 from jsonb_array_elements(j) y where y ->> 'stop' = l.stop::text) limit 1;
  if left_ is not null then return refuse('transportation.scenario.manage', format('Riders board at %s on this run in the scenario. Move them before taking the stop off.', left_)); end if;
  select stops, times into os, ot from _tr_scn_stops(p_run);
  select coalesce(array_agg((x.v ->> 'stop')::uuid order by x.n), '{}'), coalesce(array_agg(to_char(_tr_time(x.v ->> 'at'), 'HH24:MI') order by x.n), '{}') into ns, nt
    from jsonb_array_elements(j) with ordinality x(v, n);
  if os = ns and ot = nt then return a || jsonb_build_object('id', p_run, 'stops', jsonb_array_length(j), 'changed', false); end if;
  begin
    delete from tr_scenario_stops where scenario_run = p_run;
  exception when raise_exception then
    get stacked diagnostics h = pg_exception_hint;
    if h = 'legal_hold' then return refuse('transportation.scenario.manage', 'A legal hold covers this run of the scenario, so its stops cannot be changed.'); end if;
    raise;
  end;
  insert into tr_scenario_stops (scenario_run, stop, seq, at) select p_run, (x.v ->> 'stop')::uuid, x.n, _tr_time(x.v ->> 'at') from jsonb_array_elements(j) with ordinality x(v, n);
  update tr_scenario_runs set changed_at = clock_timestamp(), times_estimated = false where id = p_run;
  return a || jsonb_build_object('id', p_run, 'stops', jsonb_array_length(j), 'changed', true);
end $$;

-- Takes a stop off one run of a scenario and puts it last on another, with the riders who board there.
create or replace function tr_scenario_move_stop(p_from uuid, p_stop uuid, p_to uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); f tr_scenario_runs; t tr_scenario_runs; s tr_scenarios; seq_ int; nr int; nm text; h text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  -- the scenario first, then the runs as they stand under that lock
  select * into s from tr_scenarios where id = (select scenario from tr_scenario_runs where id = p_from) for update;
  select * into f from tr_scenario_runs where id = p_from;
  if not found then return refuse('transportation.scenario.manage', 'No such run in a scenario.'); end if;
  select * into t from tr_scenario_runs where id = p_to and scenario = f.scenario and id <> p_from;
  if not found then return refuse('transportation.scenario.manage', 'Choose another run of the same scenario.'); end if;
  if not _tr_scenario_open(s.state) then return refuse('transportation.scenario.manage', _tr_scenario_closed(s.state)); end if;
  if f.published is not null or t.published is not null then return refuse('transportation.scenario.manage', 'One of those runs is published. Roll the publish back to change it.'); end if;
  if not t.keep then return refuse('transportation.scenario.manage', 'The run the stop would move to closes in the scenario.'); end if;
  select ss.seq, x.name into seq_, nm from tr_scenario_stops ss join tr_stops x on x.id = ss.stop where ss.scenario_run = p_from and ss.stop = p_stop;
  if seq_ is null then return refuse('transportation.scenario.manage', 'That stop is not on that run in the scenario.'); end if;
  if exists (select 1 from tr_scenario_stops where scenario_run = p_to and stop = p_stop) then return refuse('transportation.scenario.manage', 'The other run already makes that stop.'); end if;
  select count(*) into nr from tr_scenario_riders where scenario_run = p_from and stop = p_stop;
  if nr > 0 and (f.campus <> t.campus or f.direction <> t.direction) then
    return refuse('transportation.scenario.manage', format('Riders board at %s. A stop with riders moves only to a run for the same campus and direction.', nm)); end if;
  begin
    delete from tr_scenario_stops where scenario_run = p_from and stop = p_stop;
  exception when raise_exception then
    get stacked diagnostics h = pg_exception_hint;
    if h = 'legal_hold' then return refuse('transportation.scenario.manage', 'A legal hold covers this run of the scenario, so its stops cannot be changed.'); end if;
    raise;
  end;
  update tr_scenario_stops set seq = seq - 1 where scenario_run = p_from and seq > seq_;
  insert into tr_scenario_stops (scenario_run, stop, seq) values (p_to, p_stop, (select coalesce(max(seq), 0) + 1 from tr_scenario_stops where scenario_run = p_to));
  update tr_scenario_riders set scenario_run = p_to where scenario_run = p_from and stop = p_stop;
  update tr_scenario_runs set changed_at = clock_timestamp() where id in (p_from, p_to);
  return a || jsonb_build_object('from', p_from, 'to', p_to, 'riders', nr);
end $$;

-- Where one rider boards in the scenario. A null run takes the rider's lines out: the rider stays as in force.
create or replace function tr_scenario_place_rider(p_scenario uuid, p_rider uuid, p_run uuid, p_stop uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); s tr_scenarios; r tr_riders; sr tr_scenario_runs; l tr_scenario_riders; n int; h text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from tr_scenarios where id = p_scenario for update;
  if not found then return refuse('transportation.scenario.manage', 'No such scenario.'); end if;
  if not _tr_scenario_open(s.state) then return refuse('transportation.scenario.manage', _tr_scenario_closed(s.state)); end if;
  select * into r from tr_riders where id = p_rider;
  if not found then return refuse('transportation.scenario.manage', 'No such rider.'); end if;
  if p_run is null then
    if exists (select 1 from tr_scenario_riders x join tr_scenario_runs y on y.id = x.scenario_run where x.scenario = p_scenario and x.rider = p_rider and y.published is not null) then
      return refuse('transportation.scenario.manage', 'That rider''s place in the scenario is published. Roll the publish back to change it.'); end if;
    begin
      delete from tr_scenario_riders where scenario = p_scenario and rider = p_rider;
      get diagnostics n = row_count;
    exception when raise_exception then
      get stacked diagnostics h = pg_exception_hint;
      if h = 'legal_hold' then return refuse('transportation.scenario.manage', 'A legal hold covers this rider''s place in the scenario, so it cannot be taken out.'); end if;
      raise;
    end;
    return a || jsonb_build_object('rider', p_rider, 'removed', n);
  end if;
  if not r.enrolled then return refuse('transportation.scenario.manage', 'Student Records no longer lists this rider as enrolled.'); end if;
  select * into sr from tr_scenario_runs where id = p_run and scenario = p_scenario;
  if not found then return refuse('transportation.scenario.manage', 'No such run in this scenario.'); end if;
  if sr.published is not null then return refuse('transportation.scenario.manage', 'That run of the scenario is published. Roll the publish back to change it.'); end if;
  if not sr.keep then return refuse('transportation.scenario.manage', 'That run closes in the scenario.'); end if;
  if r.campus is distinct from sr.campus then
    return refuse('transportation.scenario.manage', format('%s serves %s. This rider is enrolled at %s.', sr.name, _tr_campus_name(sr.campus), coalesce(_tr_campus_name(r.campus), 'no campus on record'))); end if;
  if not exists (select 1 from tr_scenario_stops where scenario_run = p_run and stop = p_stop) then return refuse('transportation.scenario.manage', 'Choose a stop this run makes in the scenario.'); end if;
  select * into l from tr_scenario_riders where scenario = p_scenario and rider = p_rider and direction = sr.direction;
  if found then
    if exists (select 1 from tr_scenario_runs y where y.id = l.scenario_run and y.published is not null) then
      return refuse('transportation.scenario.manage', 'That rider''s place in the scenario is published. Roll the publish back to change it.'); end if;
    update tr_scenario_riders set scenario_run = p_run, stop = p_stop where id = l.id;
  else
    insert into tr_scenario_riders (scenario, rider, scenario_run, stop, direction, source_run, source_stop)
      select p_scenario, p_rider, p_run, p_stop, sr.direction, x.run, x.stop
        from (select 1) one left join tr_assignments x on x.rider = p_rider and x.direction = sr.direction and x.ends_on is null;
  end if;
  return a || jsonb_build_object('rider', p_rider, 'run', p_run);
end $$;

-- ------------------------------------------------------------------ the built-in planner
-- Proposes runs for one campus and one direction inside a draft: which stops each run makes, in what order, and an
-- estimated time at each. It joins stops into runs by the savings method (Clarke and Wright): start with a run for
-- each stop, then keep joining the two runs whose joining saves the most distance, while the riders still fit the
-- smallest bus. Distances are straight lines. It moves riders only together with their stop, so nobody changes stop.
create or replace function tr_scenario_optimise(p_scenario uuid, p_campus uuid, p_direction text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); s tr_scenarios; cp record; q int; nruns int; missing text;
  ids uuid[]; dem int[]; la numeric[]; lo numeric[]; d0 numeric[]; n int; chain_of int[]; loads int[]; chains jsonb := '{}';
  p record; r record; ci int; cj int; ca jsonb; cb jsonb; i int; k int; m int; arr int[]; len int;
  f numeric := _tr_factor(); speed numeric := _tr_setting_num('transportation_estimate_speed_mph', 5, 45, 20); margin int := _tr_setting_num('transportation_bell_margin_minutes', 0, 60, 10)::int;
  bell time; t time; at_ time[]; used int := 0; emptied int := 0; before_stops int; total int; group_ids uuid[]; h text; timed boolean := false; untimed int := 0;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from tr_scenarios where id = p_scenario for update;
  if not found then return refuse('transportation.scenario.manage', 'No such scenario.'); end if;
  if s.state <> 'Draft' then return refuse('transportation.scenario.manage', 'The planner writes only into a draft. Put the scenario back to Draft, or start a new one.'); end if;
  if p_direction is null or p_direction not in ('To school', 'From school') then return refuse('transportation.scenario.manage', 'A run goes To school or From school.'); end if;
  if p_campus is null or not _tr_campus_ok(p_campus) then return refuse('transportation.scenario.manage', 'Choose the campus to plan for.'); end if;
  select * into cp from _tr_campus_point(p_campus);
  if cp.lat is null then
    return refuse('transportation.scenario.manage', format('The planner needs the point Transportation measures to at %s. Set it on the Distance screen first.', _tr_campus_name(p_campus))); end if;
  select array_agg(sr.id), count(*)::int, min(v.capacity), string_agg(sr.name, ', ' order by sr.name) filter (where v.id is null) into group_ids, nruns, q, missing
    from tr_scenario_runs sr left join tr_routes rt on rt.id = sr.route left join tr_vehicles v on v.id = rt.vehicle
   where sr.scenario = p_scenario and sr.campus = p_campus and sr.direction = p_direction and sr.keep;
  if coalesce(nruns, 0) = 0 then return refuse('transportation.scenario.manage', 'This scenario keeps no run for that campus and direction.'); end if;
  if missing is not null then return refuse('transportation.scenario.manage', format('Give every run a route with a bus first, or set it to close: %s.', missing)); end if;
  select array_agg(t2.id order by t2.name), array_agg(c.n order by t2.name), array_agg(t2.lat order by t2.name), array_agg(t2.lng order by t2.name) into ids, dem, la, lo
    from (select l.stop, count(*)::int as n from tr_scenario_riders l where l.scenario = p_scenario and l.scenario_run = any (group_ids) group by l.stop) c join tr_stops t2 on t2.id = c.stop;
  n := coalesce(cardinality(ids), 0);
  if n = 0 then return refuse('transportation.scenario.manage', 'No rider is on a run for that campus and direction in this scenario, so there is nothing to plan.'); end if;
  select x.name into missing from tr_stops x where x.id = any (ids) and (x.lat is null or x.lng is null) order by x.name limit 1;
  if missing is not null then return refuse('transportation.scenario.manage', format('%s has no point on the map, and the planner does not guess one. Place the stop first.', missing)); end if;
  if n > 150 then
    return refuse('transportation.scenario.manage', format('The built-in planner works with up to 150 stops for one campus and direction, and this has %s. More than that is for the routing worker.', n)); end if;
  select x.name into missing from tr_stops x join unnest(ids, dem) u(id, n) on u.id = x.id where u.n > q order by x.name limit 1;
  if missing is not null then
    return refuse('transportation.scenario.manage', format('More riders board at %s than the smallest bus on these runs seats (%s). Split the stop, or put bigger buses on these routes.', missing, q)); end if;

  for i in 1 .. n loop
    d0[i] := _tr_miles(cp.lat, cp.lng, la[i], lo[i]); chain_of[i] := i; loads[i] := dem[i]; chains := chains || jsonb_build_object(i::text, jsonb_build_array(i));
  end loop;
  for p in select x.i, y.i as j, d0[x.i] + d0[y.i] - _tr_miles(la[x.i], lo[x.i], la[y.i], lo[y.i]) as saved
             from generate_series(1, n) x(i), generate_series(1, n) y(i) where x.i < y.i order by 3 desc, 1, 2 loop
    exit when p.saved <= 0.0001;
    ci := chain_of[p.i]; cj := chain_of[p.j];
    continue when ci = cj or loads[ci] + loads[cj] > q;
    ca := chains -> ci::text; cb := chains -> cj::text;
    continue when not ((ca ->> 0)::int = p.i or (ca ->> -1)::int = p.i) or not ((cb ->> 0)::int = p.j or (cb ->> -1)::int = p.j);
    if (ca ->> -1)::int <> p.i then ca := _tr_jsonb_reverse(ca); end if;
    if (cb ->> 0)::int <> p.j then cb := _tr_jsonb_reverse(cb); end if;
    chains := (chains - cj::text) || jsonb_build_object(ci::text, ca || cb);
    loads[ci] := loads[ci] + loads[cj];
    for k in select (v #>> '{}')::int from jsonb_array_elements(cb) v loop chain_of[k] := ci; end loop;
  end loop;
  select count(*)::int into m from jsonb_object_keys(chains);
  if m > nruns then
    return refuse('transportation.scenario.manage', format('The riders need %s with the smallest bus seating %s, and this scenario keeps %s for %s going %s. Add a run, or put bigger buses on these routes.',
      _tr_count(m, 'run', 'runs'), q, nruns, _tr_campus_name(p_campus), lower(p_direction))); end if;

  select count(distinct ss.stop)::int into before_stops from tr_scenario_stops ss where ss.scenario_run = any (group_ids);
  select sum(x)::int into total from unnest(dem) x;
  begin
    delete from tr_scenario_stops where scenario_run = any (group_ids);
    -- the fullest run on the biggest bus
    for r in select g.id, g.tier, c.stops
               from (select sr.id, sr.tier, row_number() over (order by v.capacity desc, sr.name, sr.id) as rn
                       from tr_scenario_runs sr join tr_routes rt on rt.id = sr.route join tr_vehicles v on v.id = rt.vehicle where sr.id = any (group_ids)) g
               left join (select e.value as stops, row_number() over (order by loads[e.key::int] desc, (select max(d0[(x #>> '{}')::int]) from jsonb_array_elements(e.value) x) desc, e.key::int) as rn
                            from jsonb_each(chains) e) c on c.rn = g.rn
              order by g.rn loop
      if r.stops is null then
        update tr_scenario_runs set proposed_by = 'Built-in estimate', times_estimated = false, changed_at = clock_timestamp() where id = r.id;
        emptied := emptied + 1; continue;
      end if;
      select array_agg((x #>> '{}')::int order by o) into arr from jsonb_array_elements(r.stops) with ordinality y(x, o);
      len := cardinality(arr);
      -- a morning run starts at its far end and an afternoon run at its near end
      if (p_direction = 'To school' and d0[arr[1]] < d0[arr[len]]) or (p_direction = 'From school' and d0[arr[1]] > d0[arr[len]]) then
        select array_agg(x order by o desc) into arr from unnest(arr) with ordinality y(x, o);
      end if;
      select case when p_direction = 'To school' then tt.morning_bell else tt.afternoon_bell end into bell from tr_tiers tt where tt.id = r.tier;
      at_ := array_fill(null::time, array[len]);
      if bell is not null then
        timed := true;
        if p_direction = 'To school' then
          t := bell - make_interval(mins => margin) - make_interval(secs => (d0[arr[len]] * f / speed * 3600)::float8);
          at_[len] := date_trunc('minute', t);
          for i in reverse len - 1 .. 1 loop
            t := t - make_interval(secs => (_tr_miles(la[arr[i]], lo[arr[i]], la[arr[i + 1]], lo[arr[i + 1]]) * f / speed * 3600)::float8);
            at_[i] := date_trunc('minute', t);
          end loop;
        else
          t := bell + make_interval(mins => margin) + make_interval(secs => (d0[arr[1]] * f / speed * 3600)::float8);
          at_[1] := date_trunc('minute', t + interval '59 seconds');
          for i in 2 .. len loop
            t := t + make_interval(secs => (_tr_miles(la[arr[i - 1]], lo[arr[i - 1]], la[arr[i]], lo[arr[i]]) * f / speed * 3600)::float8);
            at_[i] := date_trunc('minute', t + interval '59 seconds');
          end loop;
        end if;
      else
        untimed := untimed + 1;
      end if;
      insert into tr_scenario_stops (scenario_run, stop, seq, at) select r.id, ids[u.x], u.o, at_[u.o] from unnest(arr) with ordinality u(x, o);
      update tr_scenario_riders l set scenario_run = r.id
       where l.scenario = p_scenario and l.scenario_run = any (group_ids) and l.stop in (select ids[x] from unnest(arr) x);
      update tr_scenario_runs set proposed_by = 'Built-in estimate', times_estimated = bell is not null, changed_at = clock_timestamp() where id = r.id;
      used := used + 1;
    end loop;
  exception when raise_exception then
    get stacked diagnostics h = pg_exception_hint;
    if h = 'legal_hold' then return refuse('transportation.scenario.manage', 'A legal hold covers a run of this scenario, so the planner cannot rewrite it.'); end if;
    raise;
  end;
  return a || jsonb_build_object('scenario', p_scenario, 'runs_used', used, 'runs_left_empty', emptied, 'stops', n, 'riders', total, 'stops_dropped', greatest(before_stops - n, 0), 'seats', q,
    'times', case when not timed then 'No bell time is on file for these runs'' tiers, so no stop times were worked out.'
                  when untimed > 0 then format('Stop times were worked out from the bell at %s miles an hour, except on %s with no bell time on file.', speed, _tr_count(untimed, 'run', 'runs'))
                  else format('Stop times were worked out from the bell at %s miles an hour.', speed) end,
    'label', 'Proposed by the built-in estimate: straight lines times the district''s factor. These are not road miles or drive times. A person reviews the proposal, drivers drive it, and a Manager or above publishes it.');
end $$;

-- ------------------------------------------------------------------ dry runs
create or replace function tr_record_dry_run(p_run uuid, p_driver uuid, p_driven_on date, p_result text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); sr tr_scenario_runs; s tr_scenarios; id_ uuid; tz text := coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into sr from tr_scenario_runs where id = p_run;
  if not found then return refuse('transportation.scenario.manage', 'No such run in a scenario.'); end if;
  select * into s from tr_scenarios where id = sr.scenario;
  if s.state not in ('Dry run', 'Published in part') then return refuse('transportation.scenario.manage', 'Start the scenario''s dry run first.'); end if;
  if sr.published is not null or not sr.keep then return refuse('transportation.scenario.manage', 'A dry run is for a run the scenario keeps and has not published yet.'); end if;
  if not exists (select 1 from tr_drivers where id = p_driver) then return refuse('transportation.scenario.manage', 'Choose the driver who drove it, from the drivers on file.'); end if;
  if p_driven_on is null or p_driven_on > _tr_today() then return refuse('transportation.scenario.manage', 'Give the day it was driven. A day that has not come yet is not a dry run.'); end if;
  if sr.changed_at is not null and p_driven_on < (sr.changed_at at time zone tz)::date then
    return refuse('transportation.scenario.manage', 'This run changed in the scenario after that day. A dry run counts when it is driven after the last change.'); end if;
  if p_result is null or p_result not in ('Works', 'Problem') then return refuse('transportation.scenario.manage', 'A dry run Works or finds a Problem.'); end if;
  if p_result = 'Problem' and length(trim(coalesce(p_note, ''))) < 5 then return refuse('transportation.scenario.manage', 'Say what the problem was.'); end if;
  insert into tr_dry_runs (scenario_run, driver, driven_on, result, note, recorded_by) values (p_run, p_driver, p_driven_on, p_result, nullif(trim(coalesce(p_note, '')), ''), current_person_id()) returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

-- ------------------------------------------------------------------ the check before a publish
-- A list of {name, ok, text}: ok false stops the publish, ok null is a warning a person reads.
create or replace function _tr_publish_checks(p_scenario uuid, p_campus uuid, p_tier uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare s tr_scenarios; c jsonb := '[]'; n int; txt text; n2 int;
begin
  select * into s from tr_scenarios where id = p_scenario;
  c := c || jsonb_build_object('name', 'Dry run started', 'ok', s.state in ('Dry run', 'Published in part'),
    'text', case s.state when 'Draft' then 'This scenario is still a draft. Start its dry run, so drivers drive the changed runs before anything is published.'
                         when 'Published' then 'This scenario is already published in full.' when 'Set aside' then 'This scenario was set aside.'
                         else 'The scenario is in its dry run.' end);
  select count(*) into n from _tr_stage(p_scenario, p_campus, p_tier);
  c := c || jsonb_build_object('name', 'Something to publish', 'ok', n > 0,
    'text', case when n > 0 then _tr_count(n, 'run of the scenario is', 'runs of the scenario are') || ' in this stage.'
                 when exists (select 1 from tr_scenario_runs sr where sr.scenario = p_scenario and (p_campus is null or sr.campus = p_campus) and (p_tier is null or sr.tier = p_tier)) then 'Everything in this stage is already published.'
                 else 'No run of this scenario is in this stage.' end);
  select string_agg(sr.name, ', ' order by sr.name) into txt from _tr_stage(p_scenario, p_campus, p_tier) sr where sr.keep and not exists (select 1 from tr_routes rt where rt.id = sr.route and rt.active);
  c := c || jsonb_build_object('name', 'A bus for every run', 'ok', txt is null,
    'text', case when txt is null then 'Every run in this stage is on a route.' else 'No route in use, so no bus: ' || txt || '.' end);
  select string_agg(format('%s (%s for %s)', sr.name, _tr_count(k.n, 'rider', 'riders'), _tr_count(v.capacity, 'seat', 'seats')), ', ' order by sr.name) into txt
    from _tr_stage(p_scenario, p_campus, p_tier) sr join tr_routes rt on rt.id = sr.route join tr_vehicles v on v.id = rt.vehicle,
         lateral (select count(*) as n from tr_scenario_riders l where l.scenario_run = sr.id) k where sr.keep and k.n > v.capacity;
  c := c || jsonb_build_object('name', 'Seats', 'ok', case when txt is null then true end,
    'text', case when txt is null then 'No run in this stage carries more riders than its bus seats.' else 'More riders than seats: ' || txt || '. A person reads what the law says about this on the run.' end);
  select string_agg(sr.name || case _tr_drive_state(sr) when 'Problem' then ' was driven and the driver found a problem' else ' has not been driven since it last changed' end, '. ' order by sr.name) into txt
    from _tr_stage(p_scenario, p_campus, p_tier) sr where _tr_drive_state(sr) not in ('Not needed', 'Works');
  select count(*) into n from _tr_stage(p_scenario, p_campus, p_tier) sr where _tr_needs_drive(sr);
  c := c || jsonb_build_object('name', 'Dry runs', 'ok', txt is null,
    'text', case when txt is not null then txt || '.' when n = 0 then 'No run in this stage changes its stops, its times or its bus, so none needs driving.'
                 else 'Every changed run in this stage was driven after its last change, and it works.' end);
  n := _tr_stage_stranded(p_scenario, p_campus, p_tier);
  c := c || jsonb_build_object('name', 'No rider left without a seat', 'ok', n = 0,
    'text', case when n = 0 then 'Every rider on a run this stage changes or closes still has a run and a stop.'
                 else _tr_count(n, 'rider', 'riders') || ' would be left on a run this stage closes, or at a stop their run no longer makes. Place them in the scenario, or publish the stage that moves them first.' end);
  select string_agg(sr.name, ', ' order by sr.name) into txt from _tr_stage(p_scenario, p_campus, p_tier) sr, _tr_live_stops(sr.source_run) l, _tr_scn_stops(sr.id) x
   where sr.source_run is not null and (l.stops <> sr.source_stops or l.times <> sr.source_times) and (l.stops <> x.stops or l.times <> x.times);
  select count(*) into n2 from tr_scenario_riders l join _tr_stage(p_scenario, p_campus, p_tier) sr on sr.id = l.scenario_run and sr.keep
    left join tr_assignments x on x.rider = l.rider and x.direction = l.direction and x.ends_on is null
   where l.scenario = p_scenario and (x.run is distinct from l.source_run or x.stop is distinct from l.source_stop)
     and (x.id is null or x.run is distinct from coalesce(sr.source_run, sr.made_run) or x.stop <> l.stop);
  c := c || jsonb_build_object('name', 'Changed in force since the copy', 'ok', case when txt is null and n2 = 0 then true end,
    'text', case when txt is null and n2 = 0 then 'Nothing this stage replaces was changed in force after the scenario was copied.'
                 else concat_ws(' ', 'Publishing replaces changes made in force after the scenario was copied.', 'Stops or times changed on: ' || txt || '.',
                        case when n2 > 0 then _tr_count(n2, 'rider was', 'riders were') || ' moved in force since then.' end) end);
  select string_agg(sr.name, ', ' order by sr.name) into txt from _tr_stage(p_scenario, p_campus, p_tier) sr where sr.keep and sr.times_estimated;
  c := c || jsonb_build_object('name', 'Estimated times', 'ok', case when txt is null then true end,
    'text', case when txt is null then 'No stop time in this stage is an estimate.' else 'The stop times are the planner''s estimate, not times a person set: ' || txt || '. The dry run is where they are checked.' end);
  select string_agg(sr.name, ', ' order by sr.name) into txt from _tr_stage(p_scenario, p_campus, p_tier) sr where sr.keep and not exists (select 1 from tr_scenario_stops ss where ss.scenario_run = sr.id);
  c := c || jsonb_build_object('name', 'Empty runs', 'ok', case when txt is null then true end,
    'text', case when txt is null then 'Every run this stage keeps makes at least one stop.' else 'No stops: ' || txt || '. Set the run to close, or give it stops.' end);
  select string_agg(_tr_count(k.n, 'notice', 'notices') || ' to ' || k.audience, ' and ' order by k.audience) into txt
    from (select x.audience, count(*) as n from tr_notices x where x.scenario = p_scenario and x.state = 'Draft' and (p_campus is null or x.campus = p_campus) group by x.audience) k;
  select count(*) into n from tr_notices x where x.scenario = p_scenario and (p_campus is null or x.campus = p_campus);
  c := c || jsonb_build_object('name', 'Notices', 'ok', case when n > 0 and txt is null then true end,
    'text', case when n = 0 then 'No notice is drafted for this stage. The system sends nothing: a person tells families and drivers.'
                 when txt is null then 'Every notice drafted for this stage is marked sent.'
                 else 'Drafted and not marked sent: ' || txt || '. The system sends nothing: a person sends them.' end);
  return c;
end $$;

create or replace function tr_publish_check(p_scenario uuid, p_campus uuid default null, p_tier uuid default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c jsonb;
begin
  if not _tr_can('transportation.view') then return null; end if;
  if not exists (select 1 from tr_scenarios where id = p_scenario) then return jsonb_build_object('allowed', false, 'reason', 'No such scenario.'); end if;
  if p_campus is null and p_tier is null then return jsonb_build_object('allowed', false, 'reason', 'A stage is a campus, a tier, or both. Choose one.'); end if;
  c := _tr_publish_checks(p_scenario, p_campus, p_tier);
  return jsonb_build_object('allowed', true, 'checks', c,
    'can_publish', _tr_can('transportation.scenario.publish') and not exists (select 1 from jsonb_array_elements(c) x where x ->> 'ok' = 'false'),
    'your_role_publishes', _tr_can('transportation.scenario.publish'),
    'stage', jsonb_build_object('campus', p_campus, 'campus_name', _tr_campus_name(p_campus), 'tier', p_tier, 'tier_name', (select name from tr_tiers where id = p_tier),
               'runs', (select count(*) from _tr_stage(p_scenario, p_campus, p_tier)),
               'riders_moved', _tr_stage_moved(p_scenario, p_campus, p_tier),
               'takes_effect', 'The day it is published.'));
end $$;

-- ------------------------------------------------------------------ publish and roll back
create or replace function tr_publish(p_scenario uuid, p_campus uuid default null, p_tier uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.publish', 'transportation'); s tr_scenarios; c jsonb; why text; pub uuid; ids uuid[]; today date := _tr_today();
  sr tr_scenario_runs; live uuid; bs uuid[]; bt text[]; as_ uuid[]; at_ text[]; l record; r tr_riders; x tr_assignments; had boolean; na uuid;
  n_changed int := 0; moved int := 0; skipped int := 0; bad int; st text; ev bigint; h text; msg text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from tr_scenarios where id = p_scenario for update;
  if not found then return refuse('transportation.scenario.publish', 'No such scenario.'); end if;
  if p_campus is null and p_tier is null then return refuse('transportation.scenario.publish', 'A scenario is published a campus or a tier at a time. Choose the stage.'); end if;
  c := _tr_publish_checks(p_scenario, p_campus, p_tier);
  select e.v ->> 'text' into why from jsonb_array_elements(c) with ordinality e(v, o) where e.v ->> 'ok' = 'false' order by e.o limit 1;
  if why is not null then return refuse('transportation.scenario.publish', 'Not published. ' || why); end if;
  select array_agg(g.id) into ids from _tr_stage(p_scenario, p_campus, p_tier) g;
  begin
    insert into tr_publications (org_id, scenario, campus, tier, effective_on, published_by) values (s.org_id, p_scenario, p_campus, p_tier, today, current_person_id()) returning id into pub;
    for sr in select * from tr_scenario_runs where id = any (ids) order by keep, name loop
      live := coalesce(sr.source_run, sr.made_run);
      if live is null then
        insert into tr_runs (org_id, route, name, direction, tier, campus, active, created_by) values (s.org_id, sr.route, sr.name, sr.direction, sr.tier, sr.campus, true, current_person_id()) returning id into live;
        update tr_scenario_runs set made_run = live where id = sr.id;
        insert into tr_publication_runs (org_id, publication, run, scenario_run, existed) values (s.org_id, pub, live, sr.id, false);
        bs := '{}'; bt := '{}';
      else
        select stops, times into bs, bt from _tr_live_stops(live);
        insert into tr_publication_runs (org_id, publication, run, scenario_run, existed, name, route, tier, active, stops, times)
          select s.org_id, pub, n.id, sr.id, true, n.name, n.route, n.tier, n.active, bs, bt from tr_runs n where n.id = live;
        if sr.keep then update tr_runs set route = sr.route, name = sr.name, tier = sr.tier, active = true where id = live;
        else update tr_runs set active = false where id = live; end if;
      end if;
      if sr.keep then
        select stops, times into as_, at_ from _tr_scn_stops(sr.id);
        if bs <> as_ or bt <> at_ then
          delete from tr_run_stops where run = live;
          insert into tr_run_stops (org_id, run, stop, seq, at) select s.org_id, live, ss.stop, row_number() over (order by ss.seq), ss.at from tr_scenario_stops ss where ss.scenario_run = sr.id;
          insert into tr_versions (org_id, run, label, before_stops, after_stops, before_times, after_times, person) values (s.org_id, live, 'Published scenario ' || s.name, bs, as_, bt, at_, current_person_id());
          n_changed := n_changed + 1;
        end if;
      end if;
    end loop;
    -- riders move with the stage their new run is in
    for l in select ln.rider, ln.stop, ln.direction, g.campus, coalesce(g.source_run, g.made_run) as target
               from tr_scenario_riders ln join tr_scenario_runs g on g.id = ln.scenario_run where ln.scenario = p_scenario and g.id = any (ids) and g.keep loop
      select * into r from tr_riders where id = l.rider;
      if not r.enrolled or r.campus is distinct from l.campus then skipped := skipped + 1; continue; end if;
      select * into x from tr_assignments where rider = l.rider and direction = l.direction and ends_on is null;
      had := found;
      continue when had and x.run = l.target and x.stop = l.stop;
      if had then update tr_assignments set ends_on = greatest(starts_on, today - 1), end_reason = 'Scenario published' where id = x.id; end if;
      insert into tr_assignments (org_id, rider, run, stop, direction, starts_on, assigned_by, publication) values (s.org_id, l.rider, l.target, l.stop, l.direction, today, current_person_id(), pub) returning id into na;
      insert into tr_publication_assignments (org_id, publication, rider, direction, old_assignment, new_assignment) values (s.org_id, pub, l.rider, l.direction, case when had then x.id end, na);
      moved := moved + 1;
    end loop;
    -- whatever the card said, nothing is committed that leaves a rider on a closed run or at a stop the run does not make
    select count(*) into bad from tr_assignments y join tr_publication_runs pr on pr.publication = pub and pr.run = y.run join tr_runs n on n.id = y.run
     where y.ends_on is null and (not n.active or not exists (select 1 from tr_run_stops rs where rs.run = y.run and rs.stop = y.stop));
    if bad > 0 then
      raise exception using message = _tr_count(bad, 'rider', 'riders') || ' would be left on a run this stage closes, or at a stop their run no longer makes. Place them in the scenario, or publish the stage that moves them first.', hint = 'tr_refuse';
    end if;
    update tr_scenario_runs set published = pub where id = any (ids);
    st := case when exists (select 1 from tr_scenario_runs where scenario = p_scenario and published is null) then 'Published in part' else 'Published' end;
    update tr_scenarios set state = st where id = p_scenario;
    update tr_publications set runs = cardinality(ids), runs_changed = n_changed, riders_moved = moved, riders_skipped = skipped where id = pub;
    -- ids and counts only: never a stop, a home or a name (design rule 6)
    ev := _publish('transportation.scenario.published', jsonb_build_object('scenario', p_scenario, 'publication', pub, 'campus', p_campus, 'tier', p_tier,
            'runs', cardinality(ids), 'riders_moved', moved, 'effective_on', today), null);
  exception
    when unique_violation then
      return refuse('transportation.scenario.publish', 'Not published. Two runs on one route would end up with the same name. Rename one in the scenario and publish again.');
    when raise_exception then
      get stacked diagnostics h = pg_exception_hint, msg = message_text;
      if h = 'legal_hold' then return refuse('transportation.scenario.publish', 'Not published. A legal hold covers a run this stage changes.'); end if;
      if h = 'tr_refuse' then return refuse('transportation.scenario.publish', 'Not published. ' || msg); end if;
      raise;
  end;
  return a || jsonb_build_object('id', pub, 'state', st, 'runs', cardinality(ids), 'runs_changed', n_changed, 'riders_moved', moved, 'riders_skipped', skipped, 'effective_on', today, 'event', ev);
end $$;

create or replace function tr_roll_back(p_publication uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.publish', 'transportation'); p tr_publications; s tr_scenarios; today date := _tr_today();
  pa tr_publication_assignments; pr tr_publication_runs; x tr_assignments; o tr_assignments; bs uuid[]; bt text[];
  returned int := 0; left_ int := 0; unseated int := 0; bad int; st text; ev bigint; h text; msg text; note text; restored uuid[] := '{}'; nid uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_reason, ''))) < 10 then return refuse('transportation.scenario.publish', 'Say why the publish is rolled back, in a sentence.'); end if;
  select * into p from tr_publications where id = p_publication for update;
  if not found then return refuse('transportation.scenario.publish', 'No such publish.'); end if;
  if p.rolled_back_at is not null then return refuse('transportation.scenario.publish', 'That publish was already rolled back.'); end if;
  select * into s from tr_scenarios where id = p.scenario for update;
  if exists (select 1 from tr_publication_runs mine join tr_publication_runs theirs on theirs.run = mine.run join tr_publications q on q.id = theirs.publication
              where mine.publication = p.id and q.id <> p.id and q.rolled_back_at is null and q.published_at > p.published_at) then
    return refuse('transportation.scenario.publish', 'A later publish changed some of the same runs. Roll that one back first.'); end if;
  begin
    for pa in select * from tr_publication_assignments where publication = p.id loop
      select * into x from tr_assignments where id = pa.new_assignment;
      -- moved again by a person, or gone from the rolls, since the publish: left as it is
      if not found or x.ends_on is not null then left_ := left_ + 1; continue; end if;
      update tr_assignments set ends_on = greatest(starts_on, today - 1), end_reason = 'Rolled back' where id = x.id;
      select * into o from tr_assignments where id = pa.old_assignment;
      if found then
        insert into tr_assignments (org_id, rider, run, stop, direction, starts_on, assigned_by) values (p.org_id, o.rider, o.run, o.stop, o.direction, today, current_person_id())
          returning id into nid;
        restored := restored || nid; returned := returned + 1;
      else
        unseated := unseated + 1;                                  -- the rider had no run before the publish and has none again
      end if;
    end loop;
    for pr in select * from tr_publication_runs where publication = p.id loop
      if not pr.existed then update tr_runs set active = false where id = pr.run; continue; end if;
      update tr_runs set name = pr.name, route = pr.route, tier = pr.tier, active = pr.active where id = pr.run;
      select stops, times into bs, bt from _tr_live_stops(pr.run);
      if bs <> pr.stops or bt <> pr.times then
        delete from tr_run_stops where run = pr.run;
        insert into tr_run_stops (org_id, run, stop, seq, at) select p.org_id, pr.run, u.s, u.o, _tr_time(u.t) from unnest(pr.stops, pr.times) with ordinality u(s, t, o);
        insert into tr_versions (org_id, run, label, before_stops, after_stops, before_times, after_times, person) values (p.org_id, pr.run, 'Rolled back scenario ' || s.name, bs, pr.stops, bt, pr.times, current_person_id());
      end if;
    end loop;
    -- every rider on a run this publish changed, and every rider it puts back (whose old run may be another stage's,
    -- or edited in force since), must end on a run in use that makes their stop
    select count(*) into bad from tr_assignments y join tr_runs n on n.id = y.run
     where y.ends_on is null and (y.id = any (restored) or y.run in (select q.run from tr_publication_runs q where q.publication = p.id))
       and (not n.active or not exists (select 1 from tr_run_stops rs where rs.run = y.run and rs.stop = y.stop));
    if bad > 0 then
      raise exception using message = _tr_count(bad, 'rider was', 'riders were') || ' would be left on a run that is not in use, or at a stop their run no longer makes. Move them first.', hint = 'tr_refuse';
    end if;
    update tr_scenario_runs set published = null where published = p.id;
    update tr_publications set rolled_back_by = current_person_id(), rolled_back_at = clock_timestamp(), rollback_reason = trim(p_reason) where id = p.id;
    st := case when exists (select 1 from tr_publications q where q.scenario = p.scenario and q.id <> p.id and q.rolled_back_at is null) then 'Published in part' else 'Dry run' end;
    update tr_scenarios set state = st where id = p.scenario;
    ev := _publish('transportation.scenario.rolled_back', jsonb_build_object('scenario', p.scenario, 'publication', p.id, 'riders_returned', returned, 'left_as_is', left_), null);
  exception
    when unique_violation then
      return refuse('transportation.scenario.publish', 'Not rolled back. A run on the same route now has the name one of these runs had before. Rename it and roll back again.');
    when raise_exception then
      get stacked diagnostics h = pg_exception_hint, msg = message_text;
      if h = 'legal_hold' then return refuse('transportation.scenario.publish', 'Not rolled back. A legal hold covers a run this publish changed.'); end if;
      if h = 'tr_refuse' then return refuse('transportation.scenario.publish', 'Not rolled back. ' || msg); end if;
      raise;
  end;
  note := concat_ws(' ', case when left_ > 0 then _tr_count(left_, 'rider was', 'riders were') || ' moved by hand, or left the rolls, after the publish and stayed as they are.' end,
                         case when unseated > 0 then _tr_count(unseated, 'rider', 'riders') || ' had no run before the publish and have none again.' end);
  return a || jsonb_build_object('id', p.id, 'state', st, 'riders_returned', returned, 'left_as_is', left_, 'without_a_run', unseated, 'note', nullif(note, ''), 'event', ev);
end $$;

-- ------------------------------------------------------------------ notices: drafts a person sends
create or replace function tr_draft_notices(p_scenario uuid, p_campus uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); s tr_scenarios; cname text := _tr_campus_name(p_campus); day_ text; n int := 0; rt record; body_ text; h text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from tr_scenarios where id = p_scenario for update;
  if not found then return refuse('transportation.scenario.manage', 'No such scenario.'); end if;
  if not _tr_scenario_open(s.state) then return refuse('transportation.scenario.manage', _tr_scenario_closed(s.state)); end if;
  if p_campus is null or not _tr_campus_ok(p_campus) then return refuse('transportation.scenario.manage', 'Choose the campus the notices are about.'); end if;
  if not exists (select 1 from tr_scenario_runs sr where sr.scenario = p_scenario and sr.campus = p_campus and _tr_scenario_kind(sr) in ('New', 'Changed', 'Closing'))
     and _tr_stage_moved(p_scenario, p_campus, null) = 0 then
    return refuse('transportation.scenario.manage', format('Nothing in this scenario changes for %s, so there is nothing to tell anyone.', cname)); end if;
  day_ := case when s.planned_on is not null then 'on ' || to_char(s.planned_on, 'FMMonth FMDD, YYYY') else 'soon' end;
  begin
    delete from tr_notices where scenario = p_scenario and campus = p_campus and state = 'Draft';
  exception when raise_exception then
    get stacked diagnostics h = pg_exception_hint;
    if h = 'legal_hold' then return refuse('transportation.scenario.manage', 'A legal hold covers a drafted notice, so the drafts cannot be replaced.'); end if;
    raise;
  end;
  -- families: the campus and the day. No stop, no time, no child.
  if not exists (select 1 from tr_notices where scenario = p_scenario and campus = p_campus and audience = 'Parents') then
    insert into tr_notices (scenario, audience, campus, subject, body, drafted_by) values (p_scenario, 'Parents', p_campus, 'Bus changes at ' || cname,
      format(E'Dear families,\n\nBus routes for %s are planned to change %s. Your child''s bus stop or pick-up time may be different.\n\nThe Transportation office will tell each family its own child''s stop and time. This notice lists none of them.\n\nTransportation', cname, day_),
      current_person_id());
    n := n + 1;
  end if;
  -- drivers: one notice a route, with the stops, the times and how many board. No rider.
  for rt in select r.id, r.name from tr_routes r
             where exists (select 1 from tr_scenario_runs sr where sr.scenario = p_scenario and sr.campus = p_campus and sr.route = r.id and sr.published is null and _tr_scenario_kind(sr) in ('New', 'Changed', 'Closing'))
               and not exists (select 1 from tr_notices x where x.scenario = p_scenario and x.campus = p_campus and x.audience = 'Drivers' and x.route = r.id)
             order by length(r.name), r.name loop
    select string_agg(format('%s (%s) %s', sr.name, lower(sr.direction), case k.kind when 'Closing' then 'closes.' when 'New' then 'is new. Its stops in order:' else 'changes. Its stops in order:' end)
             || case when k.kind = 'Closing' then '' else coalesce(E'\n' || (select string_agg(format('  %s  %s, %s', coalesce(to_char(ss.at, 'HH24:MI'), 'no time'), t.name,
                       _tr_count((select count(*) from tr_scenario_riders l where l.scenario_run = sr.id and l.stop = ss.stop), 'rider', 'riders')), E'\n' order by ss.seq)
                       from tr_scenario_stops ss join tr_stops t on t.id = ss.stop where ss.scenario_run = sr.id), E'\n  no stops yet') end, E'\n\n' order by sr.direction desc, sr.name) into body_
      from tr_scenario_runs sr, lateral (select _tr_scenario_kind(sr) as kind) k
     where sr.scenario = p_scenario and sr.campus = p_campus and sr.route = rt.id and sr.published is null and k.kind in ('New', 'Changed', 'Closing');
    insert into tr_notices (scenario, audience, campus, route, subject, body, drafted_by) values (p_scenario, 'Drivers', p_campus, rt.id, format('%s: changes for %s', rt.name, cname),
      format(E'%s: runs for %s are planned to change %s.\n\n%s\n\nTransportation', rt.name, cname, day_, body_), current_person_id());
    n := n + 1;
  end loop;
  return a || jsonb_build_object('scenario', p_scenario, 'drafted', n);
end $$;

create or replace function tr_save_notice(p_id uuid, p_subject text, p_body text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); x tr_notices;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into x from tr_notices where id = p_id for update;
  if not found then return refuse('transportation.scenario.manage', 'No such notice.'); end if;
  if x.state <> 'Draft' then return refuse('transportation.scenario.manage', 'This notice is marked sent, so it is not edited. Draft a new one if something else needs saying.'); end if;
  if length(trim(coalesce(p_subject, ''))) < 3 or length(trim(coalesce(p_body, ''))) < 10 then return refuse('transportation.scenario.manage', 'A notice has a subject and something to say.'); end if;
  update tr_notices set subject = trim(p_subject), body = trim(p_body), drafted_by = current_person_id(), drafted_at = clock_timestamp() where id = p_id;
  return a || jsonb_build_object('id', p_id);
end $$;

-- The system sent nothing. A person sent it and says here how.
create or replace function tr_mark_notice_sent(p_id uuid, p_how text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); x tr_notices;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into x from tr_notices where id = p_id for update;
  if not found then return refuse('transportation.scenario.manage', 'No such notice.'); end if;
  if x.state <> 'Draft' then return refuse('transportation.scenario.manage', 'This notice is already marked sent.'); end if;
  if length(trim(coalesce(p_how, ''))) < 3 then return refuse('transportation.scenario.manage', 'Say how it was sent and by whom, for example emailed by the campus office.'); end if;
  update tr_notices set state = 'Marked sent', sent_how = trim(p_how), marked_by = current_person_id(), marked_at = clock_timestamp() where id = p_id;
  return a || jsonb_build_object('id', p_id);
end $$;

-- ------------------------------------------------------------------ reads
create or replace function tr_scenarios() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _tr_can('transportation.scenario.manage'), 'can_publish', _tr_can('transportation.scenario.publish'),
    'sample', exists (select 1 from tr_scenarios where sample),
    'scenarios', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'note', s.note, 'state', s.state, 'planned_on', s.planned_on,
                    'created_by', _tr_person(s.created_by), 'created_at', s.created_at,
                    'runs', (select count(*) from tr_scenario_runs sr where sr.scenario = s.id and sr.keep),
                    'published_runs', (select count(*) from tr_scenario_runs sr where sr.scenario = s.id and sr.published is not null))
                  order by (s.state in ('Set aside', 'Published')), s.created_at desc), '[]') from tr_scenarios s))
   where _tr_can('transportation.view')
$$;

-- One scenario: its runs with their stops and how many board at each. Never who boards where.
create or replace function tr_scenario(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _tr_can('transportation.scenario.manage'), 'can_publish', _tr_can('transportation.scenario.publish'),
    'id', s.id, 'name', s.name, 'note', s.note, 'state', s.state, 'open', _tr_scenario_open(s.state), 'planned_on', s.planned_on, 'copied_at', s.based_at,
    'created_by', _tr_person(s.created_by),
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', sr.id, 'name', sr.name, 'direction', sr.direction, 'campus', sr.campus, 'campus_name', _tr_campus_name(sr.campus),
                'tier', sr.tier, 'tier_name', (select name from tr_tiers where id = sr.tier), 'route', sr.route, 'route_name', rt.name, 'vehicle_number', v.number, 'seats', v.capacity,
                'driver_name', (select p.full_name from tr_drivers d join people p on p.id = d.person where d.id = rt.driver),
                'keep', sr.keep, 'kind', k.kind, 'changed', k.kind = 'Changed', 'published', sr.published is not null, 'proposed_by', sr.proposed_by, 'times_estimated', sr.times_estimated,
                'riders', n.riders, 'over', v.capacity is not null and n.riders > v.capacity,
                'drive', _tr_drive_state(sr),
                'dry_run', (select jsonb_build_object('result', d.result, 'driven_on', d.driven_on, 'note', d.note, 'recorded_by', _tr_person(d.recorded_by),
                              'driver_name', (select p.full_name from tr_drivers x join people p on p.id = x.person where x.id = d.driver))
                              from tr_dry_runs d where d.scenario_run = sr.id order by d.recorded_at desc limit 1),
                'stops', (select coalesce(jsonb_agg(jsonb_build_object('stop', ss.stop, 'name', t.name, 'at', to_char(ss.at, 'HH24:MI'),
                            'riders', (select count(*) from tr_scenario_riders l where l.scenario_run = sr.id and l.stop = ss.stop)) order by ss.seq), '[]')
                            from tr_scenario_stops ss join tr_stops t on t.id = ss.stop where ss.scenario_run = sr.id))
              order by _tr_campus_name(sr.campus), (sr.direction = 'To school') desc, sr.name), '[]')
               from tr_scenario_runs sr left join tr_routes rt on rt.id = sr.route left join tr_vehicles v on v.id = rt.vehicle,
                    lateral (select _tr_scenario_kind(sr) as kind) k, lateral (select count(*)::int as riders from tr_scenario_riders l where l.scenario_run = sr.id) n
              where sr.scenario = s.id),
    'publishes', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'campus_name', _tr_campus_name(p.campus), 'tier_name', (select name from tr_tiers where id = p.tier),
                    'published_by', _tr_person(p.published_by), 'published_at', p.published_at, 'effective_on', p.effective_on, 'runs', p.runs, 'riders_moved', p.riders_moved,
                    'rolled_back', p.rolled_back_at is not null, 'rolled_back_by', _tr_person(p.rolled_back_by), 'rolled_back_at', p.rolled_back_at, 'rollback_reason', p.rollback_reason) order by p.published_at desc), '[]')
                    from tr_publications p where p.scenario = s.id),
    'notices', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'audience', x.audience, 'campus', x.campus, 'campus_name', _tr_campus_name(x.campus), 'route_name', (select name from tr_routes where id = x.route),
                    'subject', x.subject, 'body', x.body, 'state', x.state, 'sent_how', x.sent_how, 'marked_by', _tr_person(x.marked_by), 'marked_at', x.marked_at)
                  order by _tr_campus_name(x.campus), x.audience desc, x.drafted_at), '[]') from tr_notices x where x.scenario = s.id),
    'notices_note', 'The system sends nothing. A person copies a notice, sends it their own way, and marks it sent here. The notice to families names no stop, time or child: the office tells each family its own.',
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.name), '[]') from records c where c.kind = 'location' and _tr_campus_ok(c.id)),
    'tiers', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'campuses', t.campuses) order by t.morning_bell nulls last, t.name), '[]') from tr_tiers t),
    'routes', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'name', r.name, 'label', r.name || coalesce(', bus ' || v.number || ', ' || v.capacity || ' seats', ', no bus')) order by length(r.name), r.name), '[]')
                 from tr_routes r left join tr_vehicles v on v.id = r.vehicle where r.active),
    'stops', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'placed', t.lat is not null) order by t.name), '[]') from tr_stops t where t.active),
    'drivers', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', p.full_name) order by p.full_name), '[]') from tr_drivers d join people p on p.id = d.person where d.status = 'Active'))
    from tr_scenarios s where s.id = p_id and _tr_can('transportation.view')
$$;

-- A scenario beside what is in force now.
create or replace function tr_scenario_compare(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with live as (select n.id, n.campus, n.direction, rt.vehicle, l.stops, l.times from tr_runs n join tr_routes rt on rt.id = n.route, _tr_live_stops(n.id) l where n.active),
       scn as (select sr.id, sr.campus, sr.direction, sr.route, rt.vehicle, x.stops, x.times, _tr_scenario_kind(sr) as kind, sr.published
                 from tr_scenario_runs sr left join tr_routes rt on rt.id = sr.route, _tr_scn_stops(sr.id) x where sr.scenario = p_id and sr.keep),
       kinds as (select sr.campus, _tr_scenario_kind(sr) as kind from tr_scenario_runs sr where sr.scenario = p_id)
  select jsonb_build_object('allowed', true, 'id', s.id, 'name', s.name, 'state', s.state,
    'in_force', (select jsonb_build_object('runs', count(*), 'buses', count(distinct vehicle), 'riders', (select count(*) from tr_assignments x join tr_runs n on n.id = x.run where x.ends_on is null and n.active),
                   'miles', sum(m.miles), 'miles_known_for', count(m.miles), 'longest_minutes', max(_tr_span_minutes(times)))
                   from live, lateral (select _tr_path_miles(stops, campus, direction) as miles) m),
    'scenario', (select jsonb_build_object('runs', count(*), 'buses', count(distinct vehicle), 'routes', count(distinct route), 'riders', (select count(*) from tr_scenario_riders l where l.scenario = p_id),
                   'miles', sum(m.miles), 'miles_known_for', count(m.miles), 'longest_minutes', max(_tr_span_minutes(times)))
                   from scn, lateral (select _tr_path_miles(stops, campus, direction) as miles) m),
    'riders_moved', _tr_stage_moved(p_id, null, null),
    'riders_without_seat', _tr_stage_stranded(p_id, null, null),
    'runs_new', (select count(*) from kinds where kind = 'New'), 'runs_changed', (select count(*) from kinds where kind = 'Changed'),
    'runs_closed', (select count(*) from kinds where kind = 'Closing'), 'runs_published', (select count(*) from kinds where kind = 'Published'),
    'miles_note', 'Miles are a built-in estimate: straight lines from stop to stop and to the campus, times the district''s factor. They are not road miles. A run is counted only when every one of its points is on file.',
    'minutes_note', 'Minutes run from the first stop to the last stop of a run, read from the stop times on file. The ride between the campus and the nearest stop is not counted.',
    'stages', (select coalesce(jsonb_agg(jsonb_build_object('campus', c.campus, 'campus_name', _tr_campus_name(c.campus),
                 'runs', (select count(*) from kinds k where k.campus = c.campus and k.kind <> 'Published'),
                 'runs_new', (select count(*) from kinds k where k.campus = c.campus and k.kind = 'New'), 'runs_changed', (select count(*) from kinds k where k.campus = c.campus and k.kind = 'Changed'),
                 'runs_closed', (select count(*) from kinds k where k.campus = c.campus and k.kind = 'Closing'), 'runs_published', (select count(*) from kinds k where k.campus = c.campus and k.kind = 'Published'),
                 'riders_moved', _tr_stage_moved(p_id, c.campus, null), 'riders_without_seat', _tr_stage_stranded(p_id, c.campus, null)) order by _tr_campus_name(c.campus)), '[]')
                 from (select distinct campus from kinds) c))
    from tr_scenarios s where s.id = p_id and _tr_can('transportation.view')
$$;

revoke all on function _tr_count(bigint, text, text), _tr_scenario_open(text), _tr_scenario_closed(text), _tr_live_stops(uuid), _tr_scn_stops(uuid), _tr_path_miles(uuid[], uuid, text), _tr_span_minutes(text[]),
  _tr_scenario_kind(tr_scenario_runs), _tr_needs_drive(tr_scenario_runs), _tr_drive_state(tr_scenario_runs), _tr_stage(uuid, uuid, uuid), _tr_stage_moved(uuid, uuid, uuid), _tr_stage_stranded(uuid, uuid, uuid),
  _tr_jsonb_reverse(jsonb), _tr_setting_num(text, numeric, numeric, numeric), _tr_publish_checks(uuid, uuid, uuid) from public, anon, authenticated;

select _hand_functions_to_app();
