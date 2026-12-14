-- 0229 Transportation Stack, phase 3: the map (docs/work-orders/2026-12-12-transportation.md; design in
-- docs/design/transportation.md). Module `transportation`.
--
-- What this is: stops and runs drawn on a map, a stop moved by dragging it, and every change to a stop or to the
-- stops of a run kept as a version a person can undo.
--
-- Rules of the stack, set here:
--   * Every route edit is a version with undo (design rule). A version says what the stop was and what it became,
--     or the order and times a run's stops had and have, who changed it and when. Undo puts the earlier state back
--     through the same checks as any edit, and the undo is itself a version, so it can be undone.
--   * A change can be undone only while the thing is still as that change left it. An older change is not undone
--     over a newer one: undo the newer one first.
--   * Undoing an added stop takes it out of use. Nothing is erased.
--   * The map carries no rider. A rider's home point and stop stay behind the logged reveal (0228). The history is
--     about stops and runs and holds nothing about a rider.
--   * A run is drawn as straight lines from stop to stop. The map says they are not the road and measure nothing.
--     Road paths, distance and time come with the routing provider in a later phase.
--   * The map background is a district setting. It starts as None: stops and runs on a plain background, and the
--     browser asks nothing of any outside service. District map file draws streets from one PMTiles file the
--     district keeps in its own storage (decision T1). A street map holds nothing about a student.
-- Not here: a route's or run's own fields (name, bus, driver, tier) as versions; measured distance; scenarios.

-- ------------------------------------------------------------------ settings
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options)
select o.id, v.key, v.value, v.basis, 'Transportation', v.label, v.description, 'text', 'department:transportation', v.options
  from organizations o, (values
  ('transportation_map_background', '"None"'::jsonb,
   'A district choice. No law sets it. Shown on the Transportation map screens.',
   'Map background',
   'None draws stops and runs on a plain background and asks nothing of any outside service. District map file draws streets from one map file the district keeps in its own storage.',
   '["None", "District map file"]'::jsonb),
  ('transportation_map_file', '""'::jsonb,
   'A district choice. No law sets it. The file is a street map and holds nothing about a student.',
   'Address of the district map file',
   'The https address of a PMTiles street map file in the district''s own storage, ending in .pmtiles, with no question mark and no # in it. A file on any other host is not read. Used only when the map background is District map file.',
   null::jsonb)
  ) v(key, value, basis, label, description, options)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ versions
-- No id is kept inside jsonb, so a sandbox copy renumbers every reference: stop and run are foreign keys, and the
-- stops of a run are a uuid list. Times travel beside them as text, one for each stop, in order.
create table tr_versions (
  id uuid primary key default gen_random_uuid(),
  stop uuid references tr_stops(id) on delete cascade, run uuid references tr_runs(id) on delete cascade,
  check ((stop is null) <> (run is null)),
  label text not null check (length(trim(label)) >= 3),
  before jsonb, after jsonb,                                          -- a stop: name, description, lat, lng, active. before is null for an added stop
  before_stops uuid[], after_stops uuid[], before_times text[], after_times text[],   -- a run: its stops in order, and the time at each
  person uuid references people(id), at timestamptz not null default clock_timestamp(),
  undoes uuid references tr_versions(id) on delete set null, undone_by uuid references tr_versions(id) on delete set null
);
select _org_table('tr_versions');
select _legal_hold_guard_on('tr_versions');
create index on tr_versions (org_id, at desc); create index on tr_versions (stop); create index on tr_versions (run);
revoke select on tr_versions from authenticated;

-- What the undo of a change is called. Undoing an undo reads as doing the change again, not as "Undid: Undid: ...".
create or replace function _tr_undo_label(p_label text) returns text language sql immutable set search_path = public as $$
  select case when p_label like 'Undid: %' then 'Redid: ' || substr(p_label, 8)
              when p_label like 'Redid: %' then 'Undid: ' || substr(p_label, 8)
              else 'Undid: ' || p_label end
$$;

-- A stop's version is written by the table itself, so the screen, the import and an undo all leave one.
create or replace function _tr_stop_versioned() returns trigger language plpgsql security definer set search_path = public as $$
declare was jsonb; is_ jsonb; lbl text; undo_ uuid := nullif(current_setting('k12.tr_undoing', true), '')::uuid; v uuid;
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  is_ := jsonb_build_object('name', new.name, 'description', new.description, 'lat', new.lat, 'lng', new.lng, 'active', new.active);
  if tg_op = 'UPDATE' then
    was := jsonb_build_object('name', old.name, 'description', old.description, 'lat', old.lat, 'lng', old.lng, 'active', old.active);
    if was = is_ then return new; end if;
    lbl := case
      when old.active and not new.active then 'Took ' || new.name || ' out of use'
      when not old.active and new.active then 'Put ' || new.name || ' back in use'
      when old.name = new.name and old.description is not distinct from new.description and old.lat is null and new.lat is not null then 'Placed ' || new.name || ' on the map'
      when old.name = new.name and old.description is not distinct from new.description and old.lat is not null and new.lat is null then 'Took ' || new.name || ' off the map'
      when old.name = new.name and old.description is not distinct from new.description then 'Moved ' || new.name
      when old.name <> new.name and (old.lat, old.lng) is not distinct from (new.lat, new.lng) then 'Renamed ' || old.name || ' to ' || new.name
      else 'Changed ' || new.name end;
  else
    lbl := 'Added ' || new.name;
  end if;
  if undo_ is not null then lbl := _tr_undo_label((select label from tr_versions where id = undo_)); end if;
  insert into tr_versions (org_id, stop, label, before, after, person, undoes) values (new.org_id, new.id, lbl, was, is_, current_person_id(), undo_) returning id into v;
  if undo_ is not null then update tr_versions set undone_by = v where id = undo_; end if;
  perform set_config('k12.tr_version', v::text, true);
  return new;
end $$;
create trigger tr_stop_versioned after insert or update on tr_stops for each row execute function _tr_stop_versioned();

-- ------------------------------------------------------------------ writes
create or replace function tr_move_stop(p_stop uuid, p_lat numeric, p_lng numeric) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_lat is null or p_lng is null or not _tr_point_ok(p_lat, p_lng) then
    return refuse('transportation.route.manage', 'A stop is moved to a point: a latitude from -90 to 90 and a longitude from -180 to 180.'); end if;
  perform set_config('k12.tr_version', '', true);
  update tr_stops set lat = p_lat, lng = p_lng where id = p_stop;
  if not found then return refuse('transportation.route.manage', 'No such stop.'); end if;
  return a || jsonb_build_object('id', p_stop, 'version', nullif(current_setting('k12.tr_version', true), ''));
end $$;

-- The checks and the write for a run's stops, for an edit and for an undo alike. The caller has the authority.
create or replace function _tr_apply_run_stops(p_run uuid, p_stops jsonb, p_undoes uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s jsonb := coalesce(p_stops, '[]'); left_ text; n tr_runs; bs uuid[]; bt text[]; as_ uuid[]; at_ text[]; v uuid; lbl text; h text;
begin
  select * into n from tr_runs where id = p_run for update;        -- one edit of a run's stops at a time
  if n.id is null then return refuse('transportation.route.manage', 'No such run.'); end if;
  if jsonb_typeof(s) <> 'array' then return refuse('transportation.route.manage', 'Send the stops as a list.'); end if;
  if exists (select 1 from jsonb_array_elements(s) x where not exists (select 1 from tr_stops t where t.id::text = x ->> 'stop' and t.active)) then
    return refuse('transportation.route.manage', 'A run stops only at stops that are on file and in use.'); end if;
  if (select count(*) <> count(distinct x ->> 'stop') from jsonb_array_elements(s) x) then return refuse('transportation.route.manage', 'A run makes each stop once.'); end if;
  if exists (select 1 from jsonb_array_elements(s) x where nullif(trim(x ->> 'at'), '') is not null and _tr_time(x ->> 'at') is null) then
    return refuse('transportation.route.manage', 'A stop time is a 24-hour time such as 07:05.'); end if;
  select t.name into left_ from tr_assignments x join tr_stops t on t.id = x.stop
   where x.run = p_run and x.ends_on is null and not exists (select 1 from jsonb_array_elements(s) y where y ->> 'stop' = x.stop::text) limit 1;
  if left_ is not null then return refuse('transportation.route.manage', format('Riders board at %s on this run. Move them before taking the stop off.', left_)); end if;

  select coalesce(array_agg(rs.stop order by rs.seq), '{}'), coalesce(array_agg(to_char(rs.at, 'HH24:MI') order by rs.seq), '{}') into bs, bt from tr_run_stops rs where rs.run = p_run;
  select coalesce(array_agg((x.v ->> 'stop')::uuid order by x.n), '{}'), coalesce(array_agg(to_char(_tr_time(x.v ->> 'at'), 'HH24:MI') order by x.n), '{}') into as_, at_
    from jsonb_array_elements(s) with ordinality x(v, n);
  if bs = as_ and bt = at_ then return jsonb_build_object('allowed', true, 'id', p_run, 'stops', jsonb_array_length(s), 'version', null); end if;
  begin
    delete from tr_run_stops where run = p_run;
  exception when raise_exception then
    get stacked diagnostics h = pg_exception_hint;
    if h = 'legal_hold' then return refuse('transportation.route.manage', 'A legal hold covers this run''s stops, so they cannot be changed.'); end if;
    raise;
  end;
  insert into tr_run_stops (run, stop, seq, at) select p_run, (x.v ->> 'stop')::uuid, x.n, _tr_time(x.v ->> 'at') from jsonb_array_elements(s) with ordinality x(v, n);
  lbl := case when p_undoes is not null then _tr_undo_label((select label from tr_versions where id = p_undoes)) else 'Changed the stops of ' || n.name end;
  insert into tr_versions (org_id, run, label, before_stops, after_stops, before_times, after_times, person, undoes)
    values (n.org_id, p_run, lbl, bs, as_, bt, at_, current_person_id(), p_undoes) returning id into v;
  if p_undoes is not null then update tr_versions set undone_by = v where id = p_undoes; end if;
  return jsonb_build_object('allowed', true, 'id', p_run, 'stops', jsonb_array_length(s), 'version', v);
end $$;

create or replace function tr_set_run_stops(p_run uuid, p_stops jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); r jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  r := _tr_apply_run_stops(p_run, p_stops);
  if not (r ->> 'allowed')::boolean then return r; end if;
  return a || r;
end $$;

-- Why a change cannot be undone now, or null when it can. tr_undo refuses with this sentence and the map offers Undo
-- only where this is null, so the screen never offers an undo that the server would refuse.
create or replace function _tr_undo_refusal(v tr_versions) returns text language plpgsql stable security definer set search_path = public as $$
declare s tr_stops; cs uuid[]; ct text[]; left_ text;
begin
  if v.undone_by is not null then return 'That change was already undone.'; end if;
  if v.stop is not null then
    select * into s from tr_stops where id = v.stop;
    if jsonb_build_object('name', s.name, 'description', s.description, 'lat', s.lat, 'lng', s.lng, 'active', s.active) <> v.after then
      return format('%s was changed again after this. Undo the later change first.', s.name); end if;
    if v.before is null and not s.active then return format('%s is already out of use, so there is nothing to undo.', s.name); end if;
    if (v.before is null or not (v.before ->> 'active')::boolean) and exists (select 1 from tr_assignments where stop = s.id and ends_on is null) then
      return 'Riders board at this stop. Move them first.'; end if;
    if v.before is null and exists (select 1 from tr_run_stops where stop = s.id) then return 'This stop is on a run. Take it off the run first.'; end if;
    if v.before is not null and exists (select 1 from tr_stops where lower(name) = lower(v.before ->> 'name') and id <> s.id) then
      return format('Another stop is now named %s. Rename one of them first.', v.before ->> 'name'); end if;
    return null;
  end if;
  select coalesce(array_agg(rs.stop order by rs.seq), '{}'), coalesce(array_agg(to_char(rs.at, 'HH24:MI') order by rs.seq), '{}') into cs, ct from tr_run_stops rs where rs.run = v.run;
  if cs is distinct from v.after_stops or ct is distinct from v.after_times then
    return format('The stops of %s were changed again after this. Undo the later change first.', (select name from tr_runs where id = v.run)); end if;
  if exists (select 1 from unnest(v.before_stops) x(s) where not exists (select 1 from tr_stops t where t.id = x.s and t.active)) then
    return 'A run stops only at stops that are on file and in use.'; end if;
  select t.name into left_ from tr_assignments x join tr_stops t on t.id = x.stop where x.run = v.run and x.ends_on is null and not (x.stop = any (v.before_stops)) limit 1;
  if left_ is not null then return format('Riders board at %s on this run. Move them before taking the stop off.', left_); end if;
  return null;
end $$;

create or replace function tr_undo(p_version uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); v tr_versions; why text; r jsonb; stops jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  -- The change and the thing it changed are held until this ends, so two people cannot undo past each other.
  select * into v from tr_versions where id = p_version for update;
  if v.id is null then return refuse('transportation.route.manage', 'No such change.'); end if;
  if v.stop is not null then perform 1 from tr_stops where id = v.stop for update; else perform 1 from tr_runs where id = v.run for update; end if;
  why := _tr_undo_refusal(v);
  if why is not null then return refuse('transportation.route.manage', why); end if;

  if v.stop is not null then
    perform set_config('k12.tr_version', '', true);
    perform set_config('k12.tr_undoing', v.id::text, true);
    if v.before is null then
      update tr_stops set active = false where id = v.stop;           -- an added stop goes out of use. Nothing is erased.
    else
      update tr_stops set name = v.before ->> 'name', description = v.before ->> 'description', lat = (v.before ->> 'lat')::numeric, lng = (v.before ->> 'lng')::numeric,
             active = (v.before ->> 'active')::boolean where id = v.stop;
    end if;
    perform set_config('k12.tr_undoing', '', true);
    return a || jsonb_build_object('id', v.stop, 'version', nullif(current_setting('k12.tr_version', true), ''));
  end if;

  select coalesce(jsonb_agg(jsonb_build_object('stop', x.s, 'at', v.before_times[x.n]) order by x.n), '[]') into stops from unnest(v.before_stops) with ordinality x(s, n);
  r := _tr_apply_run_stops(v.run, stops, v.id);
  if not (r ->> 'allowed')::boolean then return r; end if;
  return a || r;
end $$;

-- ------------------------------------------------------------------ reads
-- The shape of the address is checked here. That the file sits on this site or in the district's own project is
-- checked in the browser (app/maps.js, fileOk and own), because the database does not know the project's address.
-- A file anywhere else is never read, whatever this setting holds.
create or replace function _tr_tiles() returns jsonb language sql stable security definer set search_path = public as $$
  select case
    when coalesce(x.b, 'None') <> 'District map file' then jsonb_build_object('provider', 'None', 'file', null)
    when coalesce(x.f, '') = '' then jsonb_build_object('provider', x.b, 'file', null,
           'problem', 'The map background is set to District map file, and no map file address is set. Stops and runs are shown on a plain background.')
    when x.f !~ '^https://[^[:space:]"''<>?#]+\.pmtiles$' then jsonb_build_object('provider', x.b, 'file', null,
           'problem', 'The map file address has to be a plain https address that ends in .pmtiles, with no question mark and no # in it. Stops and runs are shown on a plain background.')
    else jsonb_build_object('provider', x.b, 'file', x.f) end
    from (select _setting('transportation_map_background') #>> '{}' as b, trim(_setting('transportation_map_file') #>> '{}') as f) x
$$;

-- What the map draws. No rider is here: not a home, not a name, not who boards where.
create or replace function tr_map() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_route', _tr_can('transportation.route.manage'),
    'tiles', _tr_tiles(),
    'sample', exists (select 1 from tr_stops where sample) or exists (select 1 from tr_depots where sample),
    'line_note', 'Lines run straight from stop to stop in the order the run makes them. They are not the road the bus takes, and they measure nothing.',
    'depots', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name, 'lat', d.lat, 'lng', d.lng) order by d.name), '[]') from tr_depots d where d.active and d.lat is not null),
    'stops', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'description', s.description, 'lat', s.lat, 'lng', s.lng,
                'boarding', (select count(*) from tr_assignments x where x.stop = s.id and x.ends_on is null),
                'runs', (select count(*) from tr_run_stops rs join tr_runs n on n.id = rs.run where rs.stop = s.id and n.active)) order by s.name), '[]') from tr_stops s where s.active),
    'stops_without_point', (select count(*) from tr_stops s where s.active and s.lat is null),
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'name', n.name, 'route', r.name, 'direction', n.direction, 'campus_name', _tr_campus_name(n.campus),
                'stops', k.stops, 'unplaced', k.unplaced, 'line', k.line) order by length(r.name), r.name, (n.direction = 'To school') desc, n.name), '[]')
               from tr_runs n join tr_routes r on r.id = n.route,
                    lateral (select count(*)::int as stops, (count(*) filter (where t.lat is null))::int as unplaced,
                                    coalesce(jsonb_agg(jsonb_build_array(t.lng, t.lat) order by rs.seq) filter (where t.lat is not null), '[]') as line
                               from tr_run_stops rs join tr_stops t on t.id = rs.stop where rs.run = n.id) k
              where n.active and r.active),
    'history', (select coalesce(jsonb_agg(h.j order by h.at desc), '[]')
                  from (select v.at, jsonb_build_object('id', v.id, 'label', v.label, 'at', v.at, 'by', _tr_person(v.person), 'what', case when v.stop is not null then 'stop' else 'run' end,
                                 'undone', v.undone_by is not null, 'can_undo', _tr_can('transportation.route.manage') and _tr_undo_refusal(v) is null) as j
                          from tr_versions v order by v.at desc limit 40) h))
   where _tr_can('transportation.view')
$$;

revoke all on function _tr_undo_label(text), _tr_undo_refusal(tr_versions), _tr_stop_versioned(), _tr_apply_run_stops(uuid, jsonb, uuid), _tr_tiles() from public, anon, authenticated;

select _hand_functions_to_app();
