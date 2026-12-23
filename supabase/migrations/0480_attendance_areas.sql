-- 0480: Attendance areas, in Student Records (the gap plan of 2026-12-22, merge 4c).
--
-- The map of which campus serves which streets, and what would change if a line moved. Students are counted in small blocks, each
-- a point with how many students of a level live around it: loaded from the district's own file, or worked out here from the home
-- points Transportation keeps. A student's home never leaves the server, no block's count is shown, and a group smaller than
-- ten is said as "Fewer than 10". A what-if moves no one: a map becomes the current one only when a person records that the
-- Board adopted it, and even then K12 Stack changes no student's campus.

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
  ('sis.areas.adopt', 'student_records', 'Enrollment', 'Record an adopted attendance map', 'Record that the Board adopted an attendance map. It becomes the current map. No student''s campus changes.', false, 23) on conflict (key) do nothing;
insert into sis_role_defaults (base, capability) select b, 'sis.areas.adopt' from unnest(array['Assistant Director', 'Director']) b on conflict do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);
create sequence amap_seq start 100;

create table attendance_maps (
  id text not null default 'AM-' || nextval('amap_seq'), name text not null, first_fall int not null, status text not null default 'What if' check (status in ('Current', 'What if', 'Past', 'Put away')), based_on text, note text, created_by uuid references people(id) deferrable, created_at timestamptz not null default now(), adopted_on date, adopted_by uuid references people(id) deferrable, check (status not in ('Current', 'Past') or adopted_on is not null)
);
select _org_table('attendance_maps');
alter table attendance_maps add primary key (org_id, id);
create unique index attendance_maps_one_current on attendance_maps (org_id) where status = 'Current';
create table attendance_areas (
  id uuid primary key default gen_random_uuid(), map text not null, level text not null check (level in ('Elementary', 'Middle', 'High')), campus uuid not null references records(id) deferrable, shape jsonb not null, sort int not null default 0, saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
select _org_table('attendance_areas');
alter table attendance_areas add foreign key (org_id, map) references attendance_maps(org_id, id) on delete cascade deferrable;
create index on attendance_areas (org_id, map);
create table planning_blocks (
  block text not null, level text not null check (level in ('Elementary', 'Middle', 'High')), lat numeric(9,6) not null check (lat between -90 and 90), lng numeric(9,6) not null check (lng between -180 and 180), students int not null check (students >= 0), later int check (later >= 0), source text not null check (source in ('Loaded', 'Homes on file')), saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
select _org_table('planning_blocks');
alter table planning_blocks add primary key (org_id, block, level);
create table campus_room (campus uuid not null references records(id) deferrable, students int not null check (students > 0), said text not null, saved_at timestamptz not null default now());
select _org_table('campus_room');
alter table campus_room add primary key (org_id, campus);
select _legal_hold_guard_on(t) from unnest(array['attendance_maps', 'attendance_areas', 'campus_room']::regclass[]) t;
-- Browsers read all of this through the screen's own function, as the enrollment outlook does. planning_blocks has no policy at all: a block can stand for one home, so only the counts below come out
do $$ declare t text; begin
  foreach t in array array['attendance_maps', 'attendance_areas', 'campus_room'] loop
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
    execute format('grant select on %I to authenticated', t);
  end loop;
end $$;

-- how many students a campus holds is Project Management's figure (0470); this keeps what it said
create function student_on_campus_capacity(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  insert into campus_room (campus, students, said) values ((e.payload ->> 'campus')::uuid, (e.payload ->> 'students')::int, 'Project Management') on conflict (org_id, campus) do update set students = excluded.students, said = excluded.said, saved_at = now();
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values ('student', 'capital.campus_capacity.saved', 'Keep how many students each campus holds, for attendance areas', 'student_on_campus_capacity');

-- ---------------------------------------------------------------- what Transportation answers, on the server only
create function transportation_home_blocks() returns table (lat numeric, lng numeric, student uuid) language sql stable security definer set search_path = public as $$
  select home_lat, home_lng, student from tr_riders where org_id = current_org() and home_lat is not null $$;
create function transportation_campus_points() returns table (campus uuid, lat numeric, lng numeric) language sql stable security definer set search_path = public as $$ select p.campus, p.lat, p.lng from tr_campus_points p where p.org_id = current_org() $$;
create function transportation_estimated_miles(a numeric, b numeric, c numeric, d numeric) returns numeric language sql stable security definer set search_path = public as $$ select _tr_miles(a, b, c, d) * _tr_factor() $$;
revoke execute on function transportation_home_blocks(), transportation_campus_points(), transportation_estimated_miles(numeric, numeric, numeric, numeric), student_on_campus_capacity(bigint) from public, anon, authenticated;

-- ---------------------------------------------------------------- the steps
create function _aa_gate(p_action text, p_map text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare m attendance_maps;
begin
  if not has_capability(current_person_id(), 'sis.outlook.manage') then return refuse(p_action, 'Attendance areas are planned by the student records office.', p_map); end if;
  if p_map is null then return jsonb_build_object('allowed', true); end if;
  select * into m from attendance_maps where org_id = current_org() and id = p_map;
  if m.id is null then return jsonb_build_object('allowed', false, 'reason', 'That map is no longer there.'); end if;
  if m.status <> 'What if' then return jsonb_build_object('allowed', false, 'reason', 'The current map does not change by hand. Copy it to a what-if and work on that.'); end if;
  return jsonb_build_object('allowed', true);
end $$;
create function _aa_poly(p_shape jsonb) returns polygon language sql immutable set search_path = public as $$
  select ('(' || string_agg(format('(%s,%s)', c.p ->> 1, c.p ->> 0), ',' order by c.o) || ')')::polygon from jsonb_array_elements(p_shape) with ordinality c(p, o) $$;
create function _aa_shape_ok(p jsonb) returns text language plpgsql immutable set search_path = public as $$
declare n int; bad int;
begin
  if p is null or jsonb_typeof(p) <> 'array' then return 'Draw the area, or type its corners.'; end if;
  n := jsonb_array_length(p);
  if n < 3 then return 'An area needs at least three corners.'; end if;
  if n > 4000 then return 'That area has more than 4,000 corners. Ask for a simpler line.'; end if;
  select count(*) into bad from jsonb_array_elements(p) c where jsonb_typeof(c) <> 'array' or jsonb_array_length(c) < 2 or jsonb_typeof(c -> 0) <> 'number' or jsonb_typeof(c -> 1) <> 'number';
  if bad > 0 then return 'Each corner is a latitude and a longitude.'; end if;
  select count(*) into bad from jsonb_array_elements(p) c where abs((c ->> 0)::numeric) > 90 or abs((c ->> 1)::numeric) > 180;
  if bad > 0 then return 'Each corner is a latitude, up to 90, and a longitude, up to 180.'; end if;
  return null;
end $$;
create function start_attendance_map(p_name text, p_first_fall int, p_from text default null, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _aa_gate('student.attendance_area.save'); v text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Name the map, like Move two streets to Oak Park.'); end if;
  if p_first_fall is null or p_first_fall not between extract(year from current_date)::int - 1 and extract(year from current_date)::int + 10 then return jsonb_build_object('allowed', false, 'reason', 'Enter the fall it would start.'); end if;
  if p_from is not null and not exists (select 1 from attendance_maps where org_id = current_org() and id = p_from) then return jsonb_build_object('allowed', false, 'reason', 'That map is no longer there.'); end if;
  insert into attendance_maps (name, first_fall, based_on, note, created_by) values (trim(p_name), p_first_fall, p_from, nullif(trim(p_note), ''), current_person_id()) returning id into v;
  if p_from is not null then insert into attendance_areas (map, level, campus, shape, sort, saved_by) select v, level, campus, shape, sort, current_person_id() from attendance_areas where org_id = current_org() and map = p_from; end if;
  return a || jsonb_build_object('id', v);
end $$;
create function save_attendance_area(p_map text, p_campus uuid, p_level text, p_shape jsonb default null, p_corners text default null, p_id uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _aa_gate('student.attendance_area.save', p_map); s jsonb := p_shape; bad text; v uuid := p_id; ln text; f text[]; n int := 0;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_level is null or p_level not in ('Elementary', 'Middle', 'High') then return jsonb_build_object('allowed', false, 'reason', 'Choose the level.'); end if;
  if not exists (select 1 from records where id = p_campus and org_id = current_org() and kind = 'location') then return jsonb_build_object('allowed', false, 'reason', 'Choose the campus the area is for.'); end if;
  if s is null and nullif(trim(p_corners), '') is not null then
    s := '[]';
    foreach ln in array string_to_array(replace(p_corners, E'\r', ''), E'\n') loop
      if trim(ln) = '' then continue; end if;
      n := n + 1; f := regexp_split_to_array(trim(ln), '[\s,;]+');
      if cardinality(f) <> 2 or f[1] !~ '^-?\d+(\.\d+)?$' or f[2] !~ '^-?\d+(\.\d+)?$' then return jsonb_build_object('allowed', false, 'reason', format('Line %s is not a point. Write a latitude and a longitude, like 29.6012, -95.6205.', n)); end if;
      s := s || jsonb_build_array(jsonb_build_array(f[1]::numeric, f[2]::numeric));
    end loop;
  end if;
  if s is null and v is not null then select shape into s from attendance_areas where org_id = current_org() and id = v; end if;
  bad := _aa_shape_ok(s);
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad); end if;
  if v is null then insert into attendance_areas (map, level, campus, shape, sort, saved_by) values (p_map, p_level, p_campus, s, (select coalesce(max(sort), 0) + 1 from attendance_areas where org_id = current_org() and map = p_map), current_person_id()) returning id into v;
  else update attendance_areas set campus = p_campus, level = p_level, shape = s, saved_by = current_person_id(), saved_at = now() where org_id = current_org() and map = p_map and id = v; if not found then return jsonb_build_object('allowed', false, 'reason', 'That area is no longer on the map.'); end if; end if;
  return a || jsonb_build_object('id', v);
end $$;
create function remove_attendance_area(p_map text, p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _aa_gate('student.attendance_area.save', p_map);
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  delete from attendance_areas where org_id = current_org() and map = p_map and id = p_id;
  return a;
end $$;
-- Areas from the file a map office exports: GeoJSON or KML, in latitude and longitude. A campus is matched by its code or name.
create function _aa_read(p_text text) returns jsonb language plpgsql immutable set search_path = public as $$
declare g jsonb; f jsonb; ring jsonb; x xml; r record; got jsonb := '[]'; holes int := 0;
begin
  if p_text ~ '^\s*\ufeff?\s*\{' then
    g := ltrim(p_text, E'\ufeff')::jsonb;
    if g ->> 'type' = 'Feature' then g := jsonb_build_object('features', jsonb_build_array(g)); end if;
    for f in select e from jsonb_array_elements(coalesce(g -> 'features', '[]')) e loop
      for ring in select p from jsonb_array_elements(case f #>> '{geometry,type}' when 'Polygon' then jsonb_build_array(f #> '{geometry,coordinates}') when 'MultiPolygon' then f #> '{geometry,coordinates}' else '[]' end) p loop
        holes := holes + jsonb_array_length(ring) - 1;
        got := got || jsonb_build_array(jsonb_build_object('names', (select coalesce(jsonb_agg(value), '[]') from jsonb_each_text(coalesce(f -> 'properties', '{}'))), 'ring', (select jsonb_agg(jsonb_build_array(c.p -> 1, c.p -> 0) order by c.o) from jsonb_array_elements(ring -> 0) with ordinality c(p, o))));
      end loop;
    end loop;
  else
    x := regexp_replace(regexp_replace(ltrim(p_text, E'\ufeff \n\r\t'), '^<\?xml[^>]*\?>', ''), '<kml[^>]*>', '<kml>')::xml;
    for r in select t.nm, t.body from xmltable('//Placemark' passing x columns nm text path 'name', body xml path '.') t loop
      holes := holes + coalesce(cardinality(xpath('//innerBoundaryIs', r.body)), 0);
      got := got || coalesce((select jsonb_agg(jsonb_build_object('names', jsonb_build_array(r.nm), 'ring', (select jsonb_agg(jsonb_build_array(split_part(w, ',', 2)::numeric, split_part(w, ',', 1)::numeric) order by o) from regexp_split_to_table(trim(c::text), '\s+') with ordinality z(w, o)))) from unnest(xpath('//outerBoundaryIs//coordinates/text()', r.body)) c), '[]');
    end loop;
  end if;
  return jsonb_build_object('areas', got, 'holes', holes);
end $$;
create function load_attendance_areas(p_map text, p_level text, p_text text, p_file text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _aa_gate('student.attendance_area.save', p_map); g jsonb; e jsonb; v uuid; n int := 0; k int := 0; miss text[] := '{}'; holes int; bad text; nm text; ids uuid[] := '{}'; rings jsonb := '[]';
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_level is null or p_level not in ('Elementary', 'Middle', 'High') then return jsonb_build_object('allowed', false, 'reason', 'Choose the level these areas are for.'); end if;
  if coalesce(length(p_text), 0) < 20 then return jsonb_build_object('allowed', false, 'reason', 'That file is empty.'); end if;
  if length(p_text) > 12000000 then return jsonb_build_object('allowed', false, 'reason', 'That file is larger than 12 MB. Ask for simpler lines.'); end if;
  if p_text !~ '^\s*\ufeff?\s*(\{|<)' then return jsonb_build_object('allowed', false, 'reason', 'K12 Stack reads GeoJSON and KML. Ask the map office to export one of those, in latitude and longitude.'); end if;
  begin g := _aa_read(p_text); exception when others then return jsonb_build_object('allowed', false, 'reason', 'K12 Stack could not read that file. Ask the map office to export it again as GeoJSON, in latitude and longitude.'); end;
  holes := (g ->> 'holes')::int;
  if jsonb_array_length(g -> 'areas') = 0 then return jsonb_build_object('allowed', false, 'reason', 'No areas were found in that file.'); end if;
  for e in select x from jsonb_array_elements(g -> 'areas') x loop
    bad := _aa_shape_ok(e -> 'ring');
    if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad || ' The file may be in another map system: ask for latitude and longitude (WGS 84).'); end if;
    select l.id into v from records l where l.org_id = current_org() and l.kind = 'location' and exists (select 1 from jsonb_array_elements_text(e -> 'names') z where lower(trim(z)) in (lower(l.key), lower(l.name))) order by l.key limit 1;
    if v is null then nm := coalesce(e -> 'names' ->> 0, 'an area with no name'); if not nm = any (miss) then miss := miss || nm; end if;
    else ids := ids || v; rings := rings || jsonb_build_array(e -> 'ring'); n := n + 1; end if;
  end loop;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', format('None of the areas names a campus K12 Stack knows. The first is called %s. Use the campus code or its full name.', miss[1])); end if;
  delete from attendance_areas where org_id = current_org() and map = p_map and level = p_level;
  for k in 1 .. n loop insert into attendance_areas (map, level, campus, shape, sort, saved_by) values (p_map, p_level, ids[k], rings -> (k - 1), k, current_person_id()); end loop;
  return a || jsonb_build_object('areas', n, 'say', concat_ws(' ', _n_words(n, 'area', 'areas') || ' loaded.', case when cardinality(miss) > 0 then 'Not matched to a campus: ' || array_to_string(miss[1:4], ', ') || '.' end, case when holes > 0 then _n_words(holes, 'hole', 'holes') || ' inside areas left out: draw the area inside on its own.' end));
end $$;
create function put_away_attendance_map(p_id text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _aa_gate('student.attendance_area.save', p_id);
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update attendance_maps set status = 'Put away' where org_id = current_org() and id = p_id;
  return a;
end $$;
create function adopt_attendance_map(p_id text, p_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare m attendance_maps;
begin
  if not has_capability(current_person_id(), 'sis.areas.adopt') then return refuse('student.attendance_area.adopt', 'The director of student records records an adopted map.', p_id); end if;
  select * into m from attendance_maps where org_id = current_org() and id = p_id;
  if m.id is null or m.status <> 'What if' then return jsonb_build_object('allowed', false, 'reason', 'Only a what-if can become the current map.'); end if;
  if p_on is null or p_on > _gov_today() then return jsonb_build_object('allowed', false, 'reason', 'Enter the day the Board adopted it.'); end if;
  if not exists (select 1 from attendance_areas where org_id = current_org() and map = p_id) then return jsonb_build_object('allowed', false, 'reason', 'This map has no areas yet.'); end if;
  update attendance_maps set status = 'Past' where org_id = current_org() and status = 'Current';
  update attendance_maps set status = 'Current', adopted_on = p_on, adopted_by = current_person_id() where org_id = current_org() and id = p_id;
  perform _publish('student.attendance_map.adopted', jsonb_build_object('map', p_id, 'first_fall', m.first_fall), null);
  return jsonb_build_object('allowed', true);
end $$;
create function _aa_level(g text) returns text language sql immutable set search_path = public as $$ select case when upper(g) in ('EE', 'PK', 'K', 'KG', '1', '2', '3', '4', '5', '01', '02', '03', '04', '05') then 'Elementary' when g in ('6', '7', '8', '06', '07', '08') then 'Middle' when g in ('9', '10', '11', '12', '09') then 'High' end $$;
-- Homes on file become blocks about half a mile across: the block keeps its middle and how many, never who.
create function count_homes_into_blocks() returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _aa_gate('student.attendance_area.save'); n int; k int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if exists (select 1 from planning_blocks where org_id = current_org() and source = 'Loaded') then return jsonb_build_object('allowed', false, 'reason', 'Your own file of blocks is in use. It is not replaced by the homes on file.'); end if;
  delete from planning_blocks where org_id = current_org() and source = 'Homes on file';
  insert into planning_blocks (block, level, lat, lng, students, source, saved_by) select format('%s,%s', la, lo), lv, la, lo, count(*), 'Homes on file', current_person_id()
    from (select round(h.lat / 0.008) * 0.008 la, round(h.lng / 0.008) * 0.008 lo, _aa_level(s.grade) lv from transportation_home_blocks() h join students s on s.id = h.student and s.org_id = current_org() and s.status = 'enrolled') z where lv is not null group by la, lo, lv;
  get diagnostics n = row_count;
  select coalesce(sum(students), 0) into k from planning_blocks where org_id = current_org();
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'Transportation has no home points on file yet. Load a file of blocks from Import instead.'); end if;
  return a || jsonb_build_object('say', format('%s counted in %s.', _n_words(k, 'student', 'students'), _n_words(n, 'block', 'blocks')));
end $$;
create function student_planning_block_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _aa_gate('student.attendance_area.save'); lv text := initcap(trim(_cell(p_args, 'level')));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if lv is null or lv not in ('Elementary', 'Middle', 'High') then return jsonb_build_object('allowed', false, 'reason', 'Level is Elementary, Middle or High.'); end if;
  if not coalesce(_tr_point_ok(_cell(p_args, 'lat')::numeric, _cell(p_args, 'lng')::numeric), false) or _cell(p_args, 'lat') is null then return jsonb_build_object('allowed', false, 'reason', 'Each block needs a latitude and a longitude.'); end if;
  if _cell(p_args, 'students') is null or _cell(p_args, 'students')::int < 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter how many students, zero or more.'); end if;
  delete from planning_blocks where org_id = current_org() and source = 'Homes on file';
  insert into planning_blocks (block, level, lat, lng, students, later, source, saved_by) values (_cell(p_args, 'block'), lv, _cell(p_args, 'lat')::numeric, _cell(p_args, 'lng')::numeric, _cell(p_args, 'students')::int, _cell(p_args, 'later')::int, 'Loaded', current_person_id())
    on conflict (org_id, block, level) do update set lat = excluded.lat, lng = excluded.lng, students = excluded.students, later = excluded.later, source = excluded.source, saved_by = excluded.saved_by, saved_at = now();
  return a || jsonb_build_object('said', _cell(p_args, 'block'));
end $$;

-- ---------------------------------------------------------------- the counts
-- To the nearest ten, everywhere a count is shown: with exact figures a small group is what is left when the others are taken away,
-- and one block is the difference between two lines drawn a street apart
create function _aa_near(n numeric) returns numeric language sql immutable set search_path = public as $$ select round(n / 10) * 10 $$;
create function _aa_few(n numeric) returns text language sql immutable set search_path = public as $$ select case when n is null or n = 0 then '0' when n < 10 then 'Fewer than 10' else _sc_int(_aa_near(n)) end $$;
-- the campus each block falls to on a map: the first area of its level it is inside
create function _aa_block_campus(p_map text) returns table (block text, level text, lat numeric, lng numeric, students int, later int, campus uuid) language sql stable security definer set search_path = public as $$
  with a as materialized (select z.level, z.campus, z.sort, z.id, _aa_poly(z.shape) p from attendance_areas z where z.org_id = current_org() and z.map = p_map)
  select b.block, b.level, b.lat, b.lng, b.students, b.later, (select a.campus from a where a.level = b.level and a.p @> point(b.lng, b.lat) order by a.sort, a.id limit 1) from planning_blocks b where b.org_id = current_org() $$;
create function student_attendance_areas_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare may boolean := has_capability(current_person_id(), 'sis.outlook.manage'); adopt boolean := has_capability(current_person_id(), 'sis.areas.adopt'); m attendance_maps; cur text; lv text := p_args ->> 'q'; opts jsonb; locs jsonb; acts jsonb := '[]'; blocks int; later boolean; mv jsonb; r jsonb; af jsonb;
begin
  if not _eo_may() then return null; end if;
  if lv is null or lv not in ('Elementary', 'Middle', 'High') then lv := null; end if;
  select id into cur from attendance_maps where org_id = current_org() and status = 'Current';
  select * into m from attendance_maps where org_id = current_org() and status <> 'Put away' and case when p_args ->> 'ref' is null then true else id = split_part(p_args ->> 'ref', ':', 1) end order by status = 'Current' desc, created_at desc limit 1;
  lv := coalesce(lv, nullif(split_part(coalesce(p_args ->> 'ref', ''), ':', 2), ''), (select level from attendance_areas where org_id = current_org() and map = m.id group by level order by array_position(array['Elementary', 'Middle', 'High'], level) limit 1), 'Elementary');
  select count(*), bool_or(pb.later is not null) into blocks, later from planning_blocks pb where pb.org_id = current_org();
  select jsonb_agg(jsonb_build_object('value', id, 'label', name) order by name) into locs from records where org_id = current_org() and kind = 'location';
  select jsonb_agg(jsonb_build_object('value', z.id || ':' || l.x, 'label', z.name || case when z.status = 'Current' then ', current' when z.status = 'Past' then ', past' else ', what if' end || ': ' || lower(l.x)) order by z.status = 'Current' desc, z.created_at desc, l.o) into opts from attendance_maps z cross join (values ('Elementary', 1), ('Middle', 2), ('High', 3)) l(x, o) where z.org_id = current_org() and z.status <> 'Put away';
  af := jsonb_build_array(_gc_f('p_campus', 'Campus', 'choice', true, null, jsonb_build_object('options', locs)), _gc_f('p_level', 'Level', 'choice', true, lv, jsonb_build_object('options', _gc_words(array['Elementary', 'Middle', 'High']))));
  if may then
    acts := jsonb_build_array(_gc_a('start', case when m.id is null then 'Start a map' else 'Try a what-if' end, 'start_attendance_map', jsonb_build_object('p_from', m.id), jsonb_build_array(_gc_f('p_name', 'Name', 'text', true), _gc_f('p_first_fall', 'The fall it would start', 'number', true, (extract(year from current_date)::int + 1)::text, '{"as":"int"}'), _gc_f('p_note', 'What it tries', 'long')), jsonb_build_object('style', 'primary', 'done', case when m.id is null then 'Started. Draw an area or load your areas from a file.' else 'Copied. Choose it above and move a line.' end)));
    if m.status = 'What if' then
      acts := acts || jsonb_build_array(_gc_a('load', 'Load areas from a file', 'load_attendance_areas', jsonb_build_object('p_map', m.id), jsonb_build_array(_gc_f('p_level', 'Level', 'choice', true, lv, jsonb_build_object('options', _gc_words(array['Elementary', 'Middle', 'High'])))), '{"kind":"textfile","accept":".geojson,.json,.kml","file_label":"GeoJSON or KML file","intro":"From the map office, in latitude and longitude. An area is matched to a campus by its code or name, and takes the place of the areas of that level on this map.","done":"{say}"}'),
        _gc_a('type', 'Type an area''s corners', 'save_attendance_area', jsonb_build_object('p_map', m.id), af || jsonb_build_array(_gc_f('p_corners', 'Corners', 'long', true, null, '{"help":"One to a line, latitude then longitude, going around the edge."}')), '{"done":"Added."}'), _gc_a('away', 'Put this map away', 'put_away_attendance_map', jsonb_build_object('p_id', m.id), '[]', '{"confirm":"Put this what-if away?","done":"Put away.","style":"destructive"}'));
      if adopt then acts := acts || jsonb_build_array(_gc_a('adopt', 'The Board adopted this map', 'adopt_attendance_map', jsonb_build_object('p_id', m.id), jsonb_build_array(_gc_f('p_on', 'Day', 'date', true)), '{"confirm":"Make this the current map? The one before it is kept as past. No student''s campus changes.","done":"This is the current map."}')); end if;
    end if;
    acts := acts || jsonb_build_array(_gc_a('homes', 'Count the homes on file', 'count_homes_into_blocks', '{}', '[]', '{"confirm":"Count the home points Transportation keeps into blocks about half a mile across? Only the counts are kept here.","done":"{say}"}'));
  end if;
  if m.id is null then return jsonb_build_object('intro', 'Which campus serves which streets, and what would change if a line moved.', 'empty', 'There is no map yet. Start one, then draw the areas or load them from a file.', 'tiles', '[]'::jsonb, 'sections', '[]'::jsonb, 'actions', acts); end if;
  select case when count(*) = 0 then null else jsonb_agg(jsonb_build_object('from', f.name, 'to', t.name, 'n', z.n) order by z.n desc) end into mv from (select a.campus fc, b.campus tc, sum(a.students) n from _aa_block_campus(cur) a join _aa_block_campus(m.id) b using (block, level) where a.level = lv and m.id <> cur and a.campus is distinct from b.campus and a.students > 0 group by 1, 2) z left join records f on f.id = z.fc left join records t on t.id = z.tc;
  r := (with c as (select b.campus, sum(b.students) n, sum(coalesce(b.later, b.students)) l, sum(b.students) filter (where p.campus is not null and transportation_estimated_miles(b.lat, b.lng, p.lat, p.lng) >= 2) far, bool_or(p.campus is not null) pt from _aa_block_campus(m.id) b left join transportation_campus_points() p on p.campus = b.campus where b.level = lv group by b.campus),
      o as (select campus, sum(students) n from _aa_block_campus(cur) where level = lv group by campus), zz as (select distinct campus from attendance_areas where org_id = current_org() and map = m.id and level = lv)
    select jsonb_build_object('rows', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.campus, 'title', l.name, 'value', _aa_few(c.n), 'detail', concat_ws(' · ', case when k.students is not null then format('Holds %s', _sc_int(k.students)) else 'Room not entered' end, case when later then _aa_few(c.l) || ' expected later' end, case when c.pt then _aa_few(c.far) || ' live two miles or more away' end),
          'status', case when k.students is not null and coalesce(c.n, 0) >= 10 then _sc_pct(100.0 * _aa_near(c.n) / k.students, 0) || ' full' end, 'tone', case when c.n > k.students then 'bad' when c.n > k.students * 0.92 then 'warn' when k.students is not null then 'ok' end, 'facts', jsonb_build_array(jsonb_build_array('On the current map', case when m.id <> cur then _aa_few(o.n) end), jsonb_build_array('Expected later, of room', case when later and k.students is not null and c.l >= 10 then _sc_pct(100.0 * _aa_near(c.l) / k.students, 0) end)))) order by 1.0 * coalesce(c.n, 0) / nullif(k.students, 0) desc nulls last, l.name)
          from zz z join records l on l.id = z.campus left join c on c.campus = z.campus left join o on o.campus = z.campus left join campus_room k on k.org_id = current_org() and k.campus = z.campus),
      'none', (select n from c where campus is null), 'all', (select sum(n) from c), 'over', (select count(*) from c join campus_room k on k.org_id = current_org() and k.campus = c.campus where c.n > k.students), 'far', (select sum(far) from c), 'pts', (select bool_or(pt) from c)));
  return jsonb_strip_nulls(jsonb_build_object('note', case when blocks = 0 then 'No students are counted on the map yet. Count the homes on file, or load a file of blocks from Import.' when m.status = 'What if' then 'This is a what-if. It moves no student.' end,
      'map', jsonb_build_object('key', m.id || lv, 'areas', (select coalesce(jsonb_agg(jsonb_build_object('id', z.id, 'name', l.name, 'shape', z.shape, 'color', (dense_rank_.d - 1) % 5) order by z.sort), '[]') from attendance_areas z join records l on l.id = z.campus join (select campus, dense_rank() over (order by campus) d from (select distinct campus from attendance_areas where org_id = current_org() and map = m.id and level = lv) q) dense_rank_ on dense_rank_.campus = z.campus where z.org_id = current_org() and z.map = m.id and z.level = lv),
        'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', p.campus, 'name', l.name, 'lat', p.lat, 'lng', p.lng)), '[]') from transportation_campus_points() p join records l on l.id = p.campus where p.campus in (select campus from attendance_areas where org_id = current_org() and map = m.id and level = lv)), 'tiles', jsonb_build_object('file', nullif(_setting('transportation_map_file') #>> '{}', '')),
        'draw', case when may and m.status = 'What if' then _gc_a('draw', 'Draw an area', 'save_attendance_area', jsonb_build_object('p_map', m.id), af, '{"done":"Added."}') end))) || jsonb_build_object(
    'intro', concat_ws(' ', format('%s, from fall %s.', m.name, m.first_fall), case when m.status = 'Current' then 'Adopted ' || _gc_day(m.adopted_on) || '.' when m.status = 'Past' then 'A past map, adopted ' || _gc_day(m.adopted_on) || '.' end, m.note), 'pick', jsonb_build_object('label', 'Map', 'ref', m.id || ':' || lv, 'options', opts), 'actions', acts,
    'tiles', case when blocks = 0 then '[]'::jsonb else jsonb_build_array(_gc_tile(lv || ' students on the map', _aa_few((r ->> 'all')::bigint)), _gc_tile('In no area', _aa_few((r ->> 'none')::bigint), case when coalesce((r ->> 'none')::int, 0) > 0 then 'bad' else 'ok' end), _gc_tile('Campuses over their room', r ->> 'over', case when (r ->> 'over')::int > 0 then 'bad' else 'ok' end),
        case when m.id <> cur and cur is not null then _gc_tile('Would change campus', _aa_few((select sum((e ->> 'n')::bigint) from jsonb_array_elements(coalesce(mv, '[]')) e)), null, 'Beside the current map') else _gc_tile('Two miles or more away', case when (r ->> 'pts')::boolean then _aa_few((r ->> 'far')::bigint) else 'Not known' end, null, 'An estimate, not a bus decision') end) end,
    'sections', jsonb_build_array(_gc_sec('Campuses', r -> 'rows', 'No ' || lower(lv) || ' areas on this map yet.', '{"footer":"Students are counted where they live, not where they go now. Transfers and programs are not in these counts. Counts are to the nearest ten."}'))
      || case when m.id <> cur and cur is not null then jsonb_build_array(_gc_sec('Who would change campus', (select jsonb_agg(_gc_row(jsonb_build_object('id', o::text, 'title', coalesce(e ->> 'from', 'No area') || ' to ' || coalesce(e ->> 'to', 'no area'), 'value', _aa_few((e ->> 'n')::bigint))) order by o) from jsonb_array_elements(coalesce(mv, '[]')) with ordinality z(e, o)), 'No one, at this level.', '{"footer":"Students living where a line moved, beside the current map."}')) else '[]'::jsonb end
      || case when lv <> 'High' then jsonb_build_array(_gc_sec('Where they go next', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.a::text || q.b::text, 'title', la.name || ' to ' || coalesce(lb.name, 'no area'), 'value', case when q.n >= 10 then _sc_pct(100.0 * _aa_near(q.n) / _aa_near(q.t), 0) end, 'detail', case when q.n < 10 then 'Fewer than 10 students' else _aa_few(q.n) || ' students' end, 'tone', case when 100.0 * q.n / q.t between 0.1 and 15 then 'warn' end, 'status', case when 100.0 * q.n / q.t between 0.1 and 15 then 'A small group splits off' end)) order by la.name, q.n desc)
          from (select e.campus a, n.campus b, sum(e.students) n, sum(sum(e.students)) over (partition by e.campus) t from _aa_block_campus(m.id) e left join lateral (select z.campus from attendance_areas z where z.org_id = current_org() and z.map = m.id and z.level = case lv when 'Elementary' then 'Middle' else 'High' end and _aa_poly(z.shape) @> point(e.lng, e.lat) order by z.sort, z.id limit 1) n on true where e.level = lv and e.campus is not null and e.students > 0 group by 1, 2) q join records la on la.id = q.a left join records lb on lb.id = q.b where q.t >= 10), 'Draw the next level''s areas to see this.')) else '[]'::jsonb end
      || jsonb_build_array(_gc_sec('Areas on this map', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', l.name, 'detail', concat_ws(' · ', z.level, _n_words(jsonb_array_length(z.shape), 'corner', 'corners')), 'actions', case when may and m.status = 'What if' then jsonb_build_array(_gc_a('edit', 'Change it', 'save_attendance_area', jsonb_build_object('p_map', m.id, 'p_id', z.id), jsonb_build_array(_gc_f('p_campus', 'Campus', 'choice', true, z.campus::text, jsonb_build_object('options', locs)), _gc_f('p_level', 'Level', 'choice', true, z.level, jsonb_build_object('options', _gc_words(array['Elementary', 'Middle', 'High']))),
            _gc_f('p_corners', 'Corners', 'long', false, case when jsonb_array_length(z.shape) <= 60 then (select string_agg((c.p ->> 0) || ', ' || (c.p ->> 1), E'\n' order by c.o) from jsonb_array_elements(z.shape) with ordinality c(p, o)) end, '{"help":"One to a line, latitude then longitude. Blank keeps the line as it is."}')), '{"done":"Saved."}'),
            _gc_a('drop', 'Take it off', 'remove_attendance_area', jsonb_build_object('p_map', m.id, 'p_id', z.id), '[]', '{"confirm":"Take this area off the map?","done":"Taken off.","style":"destructive"}')) end)) order by z.level, l.name) from attendance_areas z join records l on l.id = z.campus where z.org_id = current_org() and z.map = m.id and z.level = lv), 'None yet.')));
end $$;
select _register_provider('screen', 'student.attendance_areas', 'student', 'student_attendance_areas_screen(jsonb)', 'student_records/Attendance areas');
select _register_provider('import_row', 'student.planning_blocks', 'student', 'student_planning_block_row(jsonb)', 'planning_blocks');

insert into app_menu_screens (stack, screen, needs) values
  ('student_records', 'Attendance areas', array['cap:sis.outlook.manage']::text[]);
select _register_app_screen('student_records', 'Attendance areas', 'Student Records', 'Attendance areas', 'map', '_app_menu_may(text,text)', 37);
insert into app_stack_imports (stack, kind) values ('student_records', 'planning_blocks') on conflict do nothing;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('planning_blocks', 'Where students live, by block', 'Counts of students by small block, for attendance areas. One row for each block and level: the block''s middle and how many students live around it. No names. Loading this takes the place of the homes counted from Transportation.', 'Student Records (Specialist and above)', '[{"name": "block", "required": true, "type": "text", "help": "Your own number for the block.", "example": "B-014"}, {"name": "lat", "required": true, "type": "number", "help": "", "example": "30.9712"}, {"name": "lng", "required": true, "type": "number", "help": "", "example": "-97.0184"}, {"name": "level", "required": true, "type": "Elementary | Middle | High", "help": "", "example": "Elementary"}, {"name": "students", "required": true, "type": "number", "help": "Living there now.", "example": "34"}, {"name": "later", "required": false, "type": "number", "help": "Expected in about five years, with the homes being built.", "example": "52"}]'::jsonb, 100)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;
select _hand_functions_to_app();
