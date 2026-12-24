-- 0761 Transportation Stack: real roads inside the district's own database (docs/work-orders/2026-12-24-transportation-real-roads.md).
-- Module `transportation`.
--
-- What this is: a road map a district loads (OpenStreetMap roads for its area, or any road file in the same shape),
-- the shortest way along those roads worked out here, and the distance from each campus landmark to each home by it.
--
-- Rules of the stack, set here:
--   * A home point never leaves (design rule 6). The roads come to the homes: the search runs in this database, so no
--     home point, address or name goes to a routing engine, a map company or any other service to be measured.
--   * The handbook asks for the shortest route that can be traveled on publicly maintained roads, from a landmark at
--     the campus to one at the residence (School Transportation Allotment Handbook, 6.1). So: private and service
--     roads are left out, a one-way road is driven one way, and the way is measured from the campus to the home.
--   * A road map has mistakes, and it knows no turn that is not allowed. So a distance close to two miles, a home far
--     from any road and a home no road reaches are set apart for a person to measure, and nothing here says a rider
--     qualifies: a person records the category, and a second person confirms it (design rules 4 and 5).
--   * Loading a map changes nothing. A person who manages routes puts it in use, and the one before it is taken out.
-- Not here: turns that are not allowed, traffic, and planning a whole tier on real roads (the routing worker, 0242).

-- ------------------------------------------------------------------ settings
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options, min_value, max_value)
select o.id, v.key, v.value, v.basis, 'Transportation', v.label, v.description, v.value_type, 'department:transportation', v.options, v.min_value, v.max_value
  from organizations o, (values
  ('transportation_close_miles', '0.1'::jsonb,
   'A district choice. No law sets it. The two-mile line is in Educ. Code 48.151(b)(1), as read.',
   'How close to two miles a person measures',
   'A distance on the road map within this many miles of two, on either side, is set apart for a person to measure by hand. From 0 to 0.5.',
   'number', null::jsonb, 0::numeric, 0.5::numeric)
  ) v(key, value, basis, label, description, value_type, options, min_value, max_value)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);
update settings set description = 'Built-in estimate is a straight line from the home point to the campus point, times the factor below. It is always labelled an estimate and never decides eligibility. Road distance comes from the road map on the Map screen, once one is in use.'
 where key = 'transportation_distance_provider';

-- ------------------------------------------------------------------ tables
create table tr_road_maps (
  id uuid primary key default gen_random_uuid(), source text not null check (length(trim(source)) between 3 and 120),   -- "OpenStreetMap"
  made_on date,                                                    -- the day the file says its roads were current
  credit text check (length(credit) <= 200),                       -- shown wherever the roads are, as the license asks
  state text not null default 'Loading' check (state in ('Loading', 'Ready', 'In use', 'Replaced')),
  segments int not null default 0, places int not null default 0, miles numeric(9,1),
  south numeric(9,6), west numeric(9,6), north numeric(9,6), east numeric(9,6),
  worker uuid references tr_workers(id) on delete set null, started_at timestamptz not null default now(), ready_at timestamptz,
  used_by uuid references people(id), used_at timestamptz, sample boolean not null default false
);
-- One stretch of road between two places where roads meet. `line` is latitude and longitude in millionths of a degree, one after the other.
create table tr_road_segments (
  map uuid not null references tr_road_maps(id) on delete cascade, n int not null check (n > 0), a int not null check (a > 0), b int not null check (b > 0),
  miles real not null check (miles >= 0), name text, street text, one_way boolean not null default false, open_to_all boolean not null default true,
  mph smallint not null default 30 check (mph between 3 and 90), line int[] not null, area box not null, primary key (map, n)
);
-- The same roads as the search reads them: for place p, the ways out are entries first[p] to first[p + 1] - 1.
create table tr_road_graph (
  map uuid primary key references tr_road_maps(id) on delete cascade, first int[] not null, too int[] not null, seg int[] not null,   -- seg is negative when the way runs from b to a
  miles real[] not null, minutes real[] not null, lat int[] not null, lng int[] not null
);
-- How far a rider's home is from the campus landmark by road. No point and no address: a changed home takes the line away.
create table tr_road_measures (
  rider uuid primary key references tr_riders(id) on delete cascade, map uuid not null references tr_road_maps(id) on delete cascade, campus uuid not null references records(id) on delete cascade,
  campus_lat numeric not null, campus_lng numeric not null, landmark text,
  miles numeric(6,2), campus_road text, campus_off_feet int, home_off_feet int,
  problem text, measured_by uuid references people(id), measured_at timestamptz not null default now(), sample boolean not null default false
);
select _org_table(t) from unnest(array['tr_road_maps', 'tr_road_segments', 'tr_road_graph', 'tr_road_measures']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['tr_road_maps', 'tr_road_measures']::regclass[]) t;
create unique index tr_road_maps_in_use on tr_road_maps (org_id) where state = 'In use';
create index on tr_road_maps (worker);
create index tr_road_segments_area on tr_road_segments using gist (area);
create index tr_road_segments_street on tr_road_segments (map, street) where street is not null;
create index on tr_road_measures (map);
create index on tr_road_measures (campus);
create index on tr_road_measures (measured_by);
create index on tr_road_maps (used_by);
revoke select on tr_road_maps, tr_road_segments, tr_road_graph, tr_road_measures from authenticated;

alter table tr_eligibility drop constraint tr_eligibility_measured_how_check;
alter table tr_eligibility add constraint tr_eligibility_measured_how_check
  check (measured_how in ('Not measured', 'Measured on a map by a person', 'Driven and read from the odometer', 'From a routing engine', 'Measured on the road map', 'Built-in estimate'));

create or replace function _tr_home_moved() returns trigger language plpgsql security definer set search_path = public as $$
begin
  delete from tr_road_measures where rider = new.id;
  return new;
end $$;
create trigger tr_home_moved after update of home_lat, home_lng, campus on tr_riders for each row
  when (old.home_lat is distinct from new.home_lat or old.home_lng is distinct from new.home_lng or old.campus is distinct from new.campus) execute function _tr_home_moved();

create or replace function _tr_road_map() returns uuid language sql stable security definer set search_path = public as $$ select id from tr_road_maps where state = 'In use' $$;

-- ------------------------------------------------------------------ street names
-- One spelling for a street, so "North Elm Street", "N. Elm St" and "N ELM ST" are the same street. Null when there is no name.
create or replace function _tr_street_key(p text) returns text language plpgsql immutable set search_path = public as $$
declare t text := trim(regexp_replace(regexp_replace(upper(coalesce(p, '')), '[.'']', '', 'g'), '[^A-Z0-9]+', ' ', 'g')); w text[]; i int; o text[] := '{}';
begin
  if t = '' then return null; end if;
  t := regexp_replace(t, '\m(FARM TO MARKET|FARM MARKET|F M)( ROAD| RD)?\M', 'FM', 'g');
  t := regexp_replace(t, '\mFM (ROAD|RD) ', 'FM ', 'g');
  t := regexp_replace(t, '\m(TEXAS STATE HIGHWAY|TEXAS HIGHWAY|STATE HIGHWAY|STATE HWY|TX HWY|HIGHWAY|HWY|SH|TX)( NO)? (?=\d)', 'HWY ', 'g');
  t := regexp_replace(t, '\m(COUNTY ROAD|COUNTY RD|CO RD|CR) (?=\d)', 'CR ', 'g');
  t := regexp_replace(t, '\m(INTERSTATE|IH|I) (?=\d)', 'IH ', 'g');
  t := regexp_replace(t, '\m(US HIGHWAY|US HWY|U S|US) (?=\d)', 'US ', 'g');
  w := string_to_array(t, ' ');
  for i in 1 .. cardinality(w) loop
    -- a word that is a street's whole name stays as it is: "North St" keeps North, "Court Rd" keeps Court
    o := o || case when i = 1 and i < cardinality(w) and w[i] in ('SAINT', 'MOUNT', 'AVE', 'FORT') then case w[i] when 'SAINT' then 'ST' when 'MOUNT' then 'MT' when 'FORT' then 'FT' else 'AVENUE' end
      when cardinality(w) > 1 and (i = 1 and cardinality(w) > 2 or i = cardinality(w)) then
      case w[i] when 'NORTH' then 'N' when 'SOUTH' then 'S' when 'EAST' then 'E' when 'WEST' then 'W' when 'NORTHEAST' then 'NE' when 'NORTHWEST' then 'NW' when 'SOUTHEAST' then 'SE' when 'SOUTHWEST' then 'SW'
        else case when i = cardinality(w) then _tr_street_type(w[i]) else w[i] end end
      when i = cardinality(w) - 1 and i > 1 and w[i + 1] in ('N', 'S', 'E', 'W', 'NORTH', 'SOUTH', 'EAST', 'WEST', 'NE', 'NW', 'SE', 'SW') then _tr_street_type(w[i])
      else coalesce(array_position(array['FIRST', 'SECOND', 'THIRD', 'FOURTH', 'FIFTH', 'SIXTH', 'SEVENTH', 'EIGHTH', 'NINTH', 'TENTH'], w[i])::text, regexp_replace(w[i], '^(\d+)(ST|ND|RD|TH)$', '\1')) end;
  end loop;
  return array_to_string(o, ' ');
end $$;
create or replace function _tr_street_type(p text) returns text language sql immutable set search_path = public as $$
  select case p when 'STREET' then 'ST' when 'STR' then 'ST' when 'ROAD' then 'RD' when 'DRIVE' then 'DR' when 'DRV' then 'DR' when 'LANE' then 'LN' when 'COURT' then 'CT' when 'CRT' then 'CT' when 'CIRCLE' then 'CIR' when 'CIRC' then 'CIR'
    when 'BOULEVARD' then 'BLVD' when 'BOUL' then 'BLVD' when 'AVENUE' then 'AVE' when 'AV' then 'AVE' when 'PARKWAY' then 'PKWY' when 'PKY' then 'PKWY' when 'PLACE' then 'PL' when 'TRAIL' then 'TRL' when 'TR' then 'TRL' when 'TERRACE' then 'TER'
    when 'COVE' then 'CV' when 'CROSSING' then 'XING' when 'POINT' then 'PT' when 'POINTE' then 'PT' when 'SQUARE' then 'SQ' when 'FREEWAY' then 'FWY' when 'EXPRESSWAY' then 'EXPY' when 'LOOP' then 'LOOP' when 'BEND' then 'BND' when 'CREEK' then 'CRK'
    when 'RIDGE' then 'RDG' when 'HOLLOW' then 'HOLW' when 'GLEN' then 'GLN' when 'VALLEY' then 'VLY' when 'MEADOWS' then 'MDWS' when 'MANOR' then 'MNR' when 'LANDING' then 'LNDG' when 'CANYON' then 'CYN' when 'HEIGHTS' then 'HTS' else p end
$$;
-- The street without its type and its trailing direction: "ELM" for "ELM ST N". Used only when the full name finds nothing.
create or replace function _tr_street_core(p_key text) returns text language sql immutable set search_path = public as $$
  select coalesce(nullif(regexp_replace(regexp_replace(p_key, ' (N|S|E|W|NE|NW|SE|SW)$', ''),
    ' (ST|RD|DR|LN|CT|CIR|BLVD|AVE|PKWY|PL|TRL|TER|CV|XING|PT|SQ|FWY|EXPY|LOOP|WAY|RUN|PATH|PASS|BND|CRK|RDG|HOLW|GLN|VLY|MDWS|MNR|LNDG|CYN|HTS)$', ''), ''), p_key)
$$;

-- ------------------------------------------------------------------ loading a road map (the worker's door)
-- Rows are [n, a, b, miles, name, one way 0 or 1, open to all 0 or 1, miles per hour, [lat, lng, lat, lng, ...] in millionths].
create or replace function tr_worker_roads(p_org uuid, p_worker uuid, p_step text, p_body jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m tr_road_maps; n_ int; bad text;
begin
  perform set_config('k12.org', p_org::text, true);
  update tr_workers set last_seen = now() where id = p_worker and org_id = p_org and revoked_at is null;
  if not found then return jsonb_build_object('error', 'Unknown or removed routing worker.'); end if;
  if p_step = 'start' then
    if length(trim(coalesce(p_body ->> 'source', ''))) not between 3 and 120 then return jsonb_build_object('error', 'Say where the roads come from.'); end if;
    delete from tr_road_maps where state in ('Loading', 'Ready') or (state = 'Replaced' and not exists (select 1 from tr_road_measures x where x.map = tr_road_maps.id));
    insert into tr_road_maps (source, made_on, credit, worker) values (trim(p_body ->> 'source'),
      case when p_body ->> 'made_on' ~ '^\d{4}-\d\d-\d\d$' then (p_body ->> 'made_on')::date end, left(nullif(trim(p_body ->> 'credit'), ''), 200), p_worker) returning * into m;
    return jsonb_build_object('map', m.id);
  end if;
  select * into m from tr_road_maps where id::text = p_body ->> 'map' and state = 'Loading' for update;
  if not found then return jsonb_build_object('error', 'That road map is not being loaded. Start again.'); end if;
  if p_step = 'rows' then
    if jsonb_typeof(p_body -> 'rows') is distinct from 'array' or jsonb_array_length(p_body -> 'rows') not between 1 and 5000 then return jsonb_build_object('error', 'Send 1 to 5000 roads at a time.'); end if;
    if (p_body #>> '{rows,-1,0}')::int > 200000 then                   -- a large county's roads and room to spare, about 60 MB: a whole state's never fill the database
      delete from tr_road_maps where id = m.id;
      return jsonb_build_object('error', 'That is more than 200,000 stretches of road. Cut the file to the district and a few miles around it.'); end if;
    n_ := _tr_road_rows(m.id, p_body -> 'rows');
    return jsonb_build_object('kept', n_);
  elsif p_step = 'finish' then
    bad := _tr_road_finish(m.id, (p_body ->> 'segments')::int);
    if bad is not null then return jsonb_build_object('error', bad); end if;
    return jsonb_build_object('ready', true, 'segments', (select segments from tr_road_maps where id = m.id));
  end if;
  return jsonb_build_object('error', 'Unknown step.');
end $$;
create or replace function _tr_road_rows(p_map uuid, p_rows jsonb) returns int language plpgsql security definer set search_path = public as $$
declare n_ int;
begin
  insert into tr_road_segments (map, n, a, b, miles, name, street, one_way, open_to_all, mph, line, area)
  select p_map, (r ->> 0)::int, (r ->> 1)::int, (r ->> 2)::int, (r ->> 3)::real, left(nullif(trim(r ->> 4), ''), 80), _tr_street_key(left(r ->> 4, 80)), (r ->> 5) = '1', (r ->> 6) = '1',
         greatest(5, least(85, (r ->> 7)::int)), l.line, box(point(l.w / 1e6, l.s / 1e6), point(l.e / 1e6, l.n / 1e6))
    from jsonb_array_elements(p_rows) r cross join lateral (
      select array_agg(v::int order by o) line, min(v::int) filter (where o % 2 = 1) s, max(v::int) filter (where o % 2 = 1) n, min(v::int) filter (where o % 2 = 0) w, max(v::int) filter (where o % 2 = 0) e
        from jsonb_array_elements_text(r -> 8) with ordinality t(v, o)) l
   where cardinality(l.line) between 4 and 4000 and cardinality(l.line) % 2 = 0 and l.s >= -90000000 and l.n <= 90000000 and l.w >= -180000000 and l.e <= 180000000
  on conflict (map, n) do nothing;
  get diagnostics n_ = row_count;
  return n_;
end $$;
-- Checks what came against what was sent and builds what the search reads. Null when all is well, or what is wrong, in words.
create or replace function _tr_road_finish(p_map uuid, p_expected int default null) returns text language plpgsql security definer set search_path = public as $$
declare had int; top int; places_ int;
begin
  select count(*), max(greatest(a, b)) into had, top from tr_road_segments where map = p_map;
  if had = 0 then return 'No roads were loaded.'; end if;
  if not exists (select 1 from tr_road_segments where map = p_map and open_to_all) then return 'No public road was loaded.'; end if;
  if p_expected is not null and p_expected <> had then return format('%s roads were sent and %s arrived. Start again.', p_expected, had); end if;
  if top > 2000000 then return 'The road file covers too large an area. Cut it to the district and the roads around it.'; end if;
  delete from tr_road_graph where map = p_map;
  insert into tr_road_graph (map, first, too, seg, miles, minutes, lat, lng)
  with way as materialized (
    select a as f, b as t, n as s, miles, mph from tr_road_segments where map = p_map and open_to_all            -- a private road is on the map and never on the way
    union all select b, a, -n, miles, mph from tr_road_segments where map = p_map and open_to_all and not one_way),
  out_ as (select array_agg(t order by f, s) too, array_agg(s order by f, s) seg, array_agg(way.miles order by f, s) miles, array_agg((way.miles / mph * 60)::real order by f, s) minutes from way),
  cnt as (select p, count(way.f)::int c from generate_series(1, top + 1) p left join way on way.f = p group by p),
  fst as (select array_agg(x order by p) first from (select p, (1 + coalesce(sum(c) over (order by p rows between unbounded preceding and 1 preceding), 0))::int x from cnt) q),
  pt as (select distinct on (p) p, la, lo from (select a p, line[1] la, line[2] lo from tr_road_segments where map = p_map
           union all select b, line[cardinality(line) - 1], line[cardinality(line)] from tr_road_segments where map = p_map) q order by p),
  pts as (select array_agg(pt.la order by g) lat, array_agg(pt.lo order by g) lng, count(pt.p)::int places from generate_series(1, top) g left join pt on pt.p = g)
  select p_map, fst.first, out_.too, out_.seg, out_.miles, out_.minutes, pts.lat, pts.lng from out_, fst, pts;
  select count(*) into places_ from (select a from tr_road_segments where map = p_map union select b from tr_road_segments where map = p_map) q;
  update tr_road_maps m set state = 'Ready', ready_at = now(), segments = had, places = places_, miles = x.miles, south = x.s, west = x.w, north = x.n, east = x.e
    from (select sum(miles)::numeric miles, min((area[1])[1])::numeric s, min((area[1])[0])::numeric w, max((area[0])[1])::numeric n, max((area[0])[0])::numeric e from tr_road_segments where map = p_map) x
   where m.id = p_map;
  return null;
end $$;

create or replace function tr_use_road_map(p_map uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); m tr_road_maps; out_n int; tot int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into m from tr_road_maps where id = p_map for update;
  if not found or m.state not in ('Ready', 'Replaced') then return refuse('transportation.route.manage', 'That road map is not ready to use.'); end if;
  select count(*), count(*) filter (where not (c.lat between m.south and m.north and c.lng between m.west and m.east)) into tot, out_n
    from org_units u cross join lateral _tr_campus_point(u.location) c where u.kind = 'campus' and u.location is not null and c.lat is not null;
  if tot > 0 and out_n = tot then return refuse('transportation.route.manage', 'None of the district''s campuses is on that road map. Check the area it was cut to.'); end if;
  update tr_road_maps set state = 'Replaced' where state = 'In use';
  update tr_road_maps set state = 'In use', used_by = current_person_id(), used_at = now() where id = p_map;
  perform write_audit('transportation.road_map.use', 'Allowed', format('map=%s; source=%s; roads=%s', p_map, m.source, m.segments));
  return a || jsonb_build_object('map', p_map, 'campuses_outside', out_n);
end $$;
create or replace function tr_remove_road_map(p_map uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); h text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from tr_road_maps where id = p_map) then return refuse('transportation.route.manage', 'No such road map.'); end if;
  begin
    delete from tr_road_maps where id = p_map;
  exception when raise_exception then
    get stacked diagnostics h = pg_exception_hint;
    if h = 'legal_hold' then return refuse('transportation.route.manage', 'A legal hold covers this road map or a distance measured on it.'); end if;
    raise;
  end;
  perform write_audit('transportation.road_map.remove', 'Allowed', format('map=%s', p_map));
  return a || jsonb_build_object('map', p_map);
end $$;

-- ------------------------------------------------------------------ the nearest road, and the way along the roads
-- The nearest road to a point: which stretch, how far along it from its first end, and how far off it the point is.
-- Looks among the 40 whose outlines are nearest, near enough to flat ground at this size.
create or replace function _tr_road_near(p_map uuid, p_lat numeric, p_lng numeric, p_public boolean default true, out seg int, out along float8, out off_miles float8)
language plpgsql stable security definer set search_path = public as $$
declare r record; y float8 := p_lat; x float8 := p_lng; ky constant float8 := 69.093; kx float8; i int; ax float8; ay float8; bx float8; by_ float8; l2 float8; t float8; d float8; run float8; leg float8; best float8 := 1e9; whole float8; at_ float8;
begin
  if p_lat is null or p_lng is null then return; end if;
  kx := ky * cos(radians(y));
  for r in select s.n, s.line, s.miles from tr_road_segments s where s.map = p_map and (s.open_to_all or not p_public) order by s.area <-> point(x, y) limit 40 loop
    run := 0; at_ := null;
    ay := (r.line[1] / 1e6 - y) * ky; ax := (r.line[2] / 1e6 - x) * kx;
    for i in 2 .. cardinality(r.line) / 2 loop
      by_ := (r.line[2 * i - 1] / 1e6 - y) * ky; bx := (r.line[2 * i] / 1e6 - x) * kx;
      l2 := (bx - ax) ^ 2 + (by_ - ay) ^ 2; leg := sqrt(l2);
      t := case when l2 = 0 then 0 else greatest(0, least(1, -(ax * (bx - ax) + ay * (by_ - ay)) / l2)) end;
      d := sqrt((ax + t * (bx - ax)) ^ 2 + (ay + t * (by_ - ay)) ^ 2);
      if d < best then best := d; seg := r.n; at_ := run + t * leg; end if;
      run := run + leg; ax := bx; ay := by_;
    end loop;
    if at_ is not null then along := case when run > 0 then at_ / run * r.miles else 0 end; end if;   -- as a share of the stretch's own length
  end loop;
  if seg is not null then off_miles := best; end if;
end $$;

-- The shortest way from one point on a road to every place within p_cap miles, in miles. Empty where none is found.
create or replace function _tr_road_reach(p_map uuid, p_seg int, p_along float8, p_cap float8) returns float8[] language plpgsql stable security definer set search_path = public as $$
declare g tr_road_graph; s tr_road_segments; dist float8[]; hk float8[]; hv int[]; n int := 0; u int; v int; d float8; nd float8; i int; c int; k float8; w int; e int;
  first_ int[]; too_ int[]; miles_ real[];
begin
  select * into g from tr_road_graph where map = p_map; select * into s from tr_road_segments where map = p_map and tr_road_segments.n = p_seg;
  if s.map is null or g.map is null then return null; end if;
  first_ := g.first; too_ := g.too; miles_ := g.miles;
  dist := array_fill(null::float8, array[cardinality(g.lat)]);
  dist[s.b] := greatest(0, s.miles - p_along); n := 1; hk[1] := dist[s.b]; hv[1] := s.b;
  if not s.one_way and (s.a <> s.b or p_along < dist[s.b]) then
    dist[s.a] := p_along; n := 2;
    if p_along < hk[1] then hk[2] := hk[1]; hv[2] := hv[1]; hk[1] := p_along; hv[1] := s.a; else hk[2] := p_along; hv[2] := s.a; end if;
  end if;
  while n > 0 loop
    u := hv[1]; d := hk[1];
    k := hk[n]; w := hv[n]; n := n - 1; i := 1;                       -- take the nearest off the heap
    loop
      c := 2 * i; exit when c > n;
      if c < n and hk[c + 1] < hk[c] then c := c + 1; end if;
      exit when k <= hk[c];
      hk[i] := hk[c]; hv[i] := hv[c]; i := c;
    end loop;
    if n > 0 then hk[i] := k; hv[i] := w; end if;
    exit when d > p_cap;
    continue when d > dist[u];
    for e in first_[u] .. first_[u + 1] - 1 loop
      v := too_[e]; nd := d + miles_[e];
      if dist[v] is null or nd < dist[v] then
        dist[v] := nd; n := n + 1; i := n;
        loop
          exit when i = 1; c := i / 2; exit when hk[c] <= nd;
          hk[i] := hk[c]; hv[i] := hv[c]; i := c;
        end loop;
        hk[i] := nd; hv[i] := v;
      end if;
    end loop;
  end loop;
  return dist;
end $$;

-- ------------------------------------------------------------------ measuring homes, a campus at a time
create or replace function _tr_measure(p_campus uuid, p_rider uuid default null, p_again boolean default false, p_seconds numeric default 5, out measured int, out left_ int, out problem text)
language plpgsql security definer set search_path = public as $$
declare m uuid := _tr_road_map(); cp record; c record; h record; pv record; r record; dist float8[]; s tr_road_segments; mi float8; x float8; t0 timestamptz := clock_timestamp(); cap constant float8 := 60; why text; road text;
begin
  measured := 0; left_ := 0;
  if m is null then problem := 'No road map is in use yet. One is loaded and put in use on the Map screen.'; return; end if;
  select * into cp from _tr_campus_point(p_campus);
  if cp.lat is null then problem := format('%s has no point to measure from: no landmark is set and its own record has none.', coalesce(_tr_campus_name(p_campus), 'The campus')); return; end if;
  select * into c from _tr_road_near(m, cp.lat, cp.lng);
  if c.seg is null or c.off_miles > 0.5 then problem := format('No public road on the map is within half a mile of the point %s is measured from. Check the landmark on the Map screen.', coalesce(_tr_campus_name(p_campus), 'the campus')); return; end if;
  select name into road from tr_road_segments where map = m and n = c.seg;
  for r in select k.id, k.home_lat, k.home_lng from tr_riders k left join tr_road_measures x on x.rider = k.id
            where k.campus = p_campus and k.enrolled and k.home_lat is not null and (p_rider is null or k.id = p_rider)
              and (p_again or x.rider is null or x.map <> m or x.campus_lat <> cp.lat or x.campus_lng <> cp.lng) order by k.id loop
    if clock_timestamp() > t0 + make_interval(secs => p_seconds::float8) then left_ := left_ + 1; continue; end if;
    if dist is null then dist := _tr_road_reach(m, c.seg, c.along, cap); end if;
    select * into h from _tr_road_near(m, r.home_lat, r.home_lng);
    mi := null; why := null;
    if h.seg is null or h.off_miles > 1 then why := 'The home point is more than a mile from any public road on the map.';
    else
      select * into s from tr_road_segments where map = m and n = h.seg;
      mi := dist[s.a] + h.along;
      if not s.one_way then x := dist[s.b] + s.miles - h.along; if mi is null or x < mi then mi := x; end if; end if;
      if h.seg = c.seg and (h.along >= c.along or not s.one_way) then x := abs(h.along - c.along); if mi is null or x < mi then mi := x; end if; end if;
      select * into pv from _tr_road_near(m, r.home_lat, r.home_lng, false);
      if mi is null then why := format('No way was found along public roads from the campus to the home within %s miles.', cap);
      elsif pv.seg <> h.seg and pv.off_miles < h.off_miles - 0.004 and not (select open_to_all from tr_road_segments where map = m and n = pv.seg) then why := 'The home is on a private road, and the distance runs to the public road nearest it.';
      elsif h.off_miles > 0.1 then why := format('The home point is %s feet from the nearest public road on the map.', to_char(round(h.off_miles * 5280), 'FM999,990')); end if;
    end if;
    insert into tr_road_measures as y (rider, map, campus, campus_lat, campus_lng, landmark, miles, campus_road, campus_off_feet, home_off_feet, problem, measured_by, measured_at)
      values (r.id, m, p_campus, cp.lat, cp.lng, cp.landmark, round(mi::numeric, 2), road, round(c.off_miles * 5280), case when h.off_miles < 1000 then round(h.off_miles * 5280) end, why, current_person_id(), now())
    on conflict (rider) do update set map = excluded.map, campus = excluded.campus, campus_lat = excluded.campus_lat, campus_lng = excluded.campus_lng, landmark = excluded.landmark, miles = excluded.miles,
      campus_road = excluded.campus_road, campus_off_feet = excluded.campus_off_feet, home_off_feet = excluded.home_off_feet, problem = excluded.problem, measured_by = excluded.measured_by, measured_at = excluded.measured_at, sample = false;
    measured := measured + 1;
  end loop;
end $$;

-- A measure as it stands today, with why it cannot carry a record, or null when it can.
create or replace function _tr_measure_now(p_rider uuid, out miles numeric, out why text, out close_ boolean, out x tr_road_measures) language plpgsql stable security definer set search_path = public as $$
declare cp record;
begin
  select * into x from tr_road_measures where rider = p_rider;
  if x.rider is null then why := 'This home has not been measured on the road map yet.'; return; end if;
  miles := x.miles;
  select * into cp from _tr_campus_point(x.campus);
  if x.map is distinct from _tr_road_map() then why := 'A newer road map is in use. Measure again.';
  elsif cp.lat is distinct from x.campus_lat or cp.lng is distinct from x.campus_lng then why := 'The campus landmark moved since. Measure again.';
  elsif x.problem is not null then why := x.problem || ' A person measures this one.';
  else
    close_ := abs(x.miles - 2) <= _tr_setting_num('transportation_close_miles', 0, 0.5, 0.1);
  end if;
end $$;

create or replace function tr_measure_homes(p_campus uuid, p_rider uuid default null, p_again boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.record', 'transportation'); r record;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_campus is null or not _tr_campus_ok(p_campus) then return refuse('transportation.eligibility.record', 'Choose a campus.'); end if;
  select * into r from _tr_measure(p_campus, p_rider, coalesce(p_again, false));
  if r.problem is not null then return refuse('transportation.eligibility.record', r.problem); end if;
  if r.measured > 0 then perform write_audit('transportation.homes.measure', 'Allowed', format('campus=%s; homes=%s', coalesce(_tr_campus_name(p_campus), p_campus::text), r.measured)); end if;
  return a || jsonb_build_object('measured', r.measured, 'left', r.left_);
end $$;

-- Records Two or more miles for every rider of a campus whose road distance says so and who has no category yet, or one
-- that still rests on an estimate. Close calls, problems and shorter distances are left for a person. Nothing is confirmed.
create or replace function tr_record_measured(p_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.record', 'transportation'); ids uuid[];
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select array_agg(r.id) into ids from tr_riders r cross join lateral _tr_measure_now(r.id) n left join tr_eligibility e on e.rider = r.id and e.current
   where r.campus = p_campus and r.enrolled and n.why is null and not n.close_ and n.miles >= 2
     and (e.id is null or (e.state = 'Pause and confirm' and e.category = 'Two or more miles' and e.measured_how in ('Built-in estimate', 'Not measured')));
  if ids is null then return refuse('transportation.eligibility.record', 'No rider of this campus is waiting for that category on a road distance.'); end if;
  update tr_eligibility set current = false where rider = any (ids) and current;
  insert into tr_eligibility (rider, category, distance_miles, measured_how, measure_detail, recorded_by)
    select x.rider, 'Two or more miles', x.miles, 'Measured on the road map', _tr_measure_detail(x), current_person_id() from tr_road_measures x where x.rider = any (ids);
  perform write_audit('transportation.eligibility.record_measured', 'Allowed', format('campus=%s; riders=%s', coalesce(_tr_campus_name(p_campus), p_campus::text), cardinality(ids)));
  return a || jsonb_build_object('recorded', cardinality(ids), 'state', 'Pause and confirm');
end $$;
-- What a record keeps of how it was measured. No point of the home's.
create or replace function _tr_measure_detail(x tr_road_measures) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('provider', 'road map', 'source', m.source, 'made_on', m.made_on, 'landmark', x.landmark, 'campus_road', x.campus_road, 'measured_at', x.measured_at) from tr_road_maps m where m.id = x.map
$$;
-- A second person confirms a campus's road distances of two or more miles at once. Never one they recorded themselves.
create or replace function tr_confirm_measured(p_campus uuid, p_basis text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.confirm', 'transportation'); n_ int; own int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select count(*) filter (where e.recorded_by is not distinct from current_person_id()) into own from tr_eligibility e join tr_riders r on r.id = e.rider
   where e.current and e.state = 'Pause and confirm' and e.category = 'Two or more miles' and e.measured_how = 'Measured on the road map' and r.campus = p_campus and r.enrolled;
  update tr_eligibility e set state = 'Confirmed', confirmed_by = current_person_id(), confirmed_at = now(), basis = nullif(trim(p_basis), '')
    from tr_riders r cross join lateral _tr_measure_now(r.id) n
   where r.id = e.rider and r.campus = p_campus and r.enrolled and e.current and e.state = 'Pause and confirm' and e.category = 'Two or more miles' and e.measured_how = 'Measured on the road map'
     and e.distance_miles >= 2 and n.why is null and n.miles = e.distance_miles and e.recorded_by is distinct from current_person_id() and current_person_id() is not null;
  get diagnostics n_ = row_count;
  if n_ = 0 then return refuse('transportation.eligibility.confirm', case when own > 0 then 'You recorded these, so another Manager or above confirms them.' else 'Nothing measured on the road map is waiting to be confirmed for this campus.' end); end if;
  perform write_audit('transportation.eligibility.confirm_measured', 'Allowed', format('campus=%s; riders=%s', coalesce(_tr_campus_name(p_campus), p_campus::text), n_));
  return a || jsonb_build_object('confirmed', n_, 'yours', own);
end $$;

-- ------------------------------------------------------------------ the check card and the record know the road map
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'transportation roads: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
do $do$ begin
  perform pg_temp.swap('tr_record_eligibility(uuid,text,numeric,text,text,uuid)', $x$ap text;$x$, $x$ap text; mn record;$x$);
  perform pg_temp.swap('tr_record_eligibility(uuid,text,numeric,text,text,uuid)', $x$if how not in ('Not measured', 'Measured on a map by a person', 'Driven and read from the odometer', 'Built-in estimate') then$x$,
    $x$if how not in ('Not measured', 'Measured on a map by a person', 'Driven and read from the odometer', 'Measured on the road map', 'Built-in estimate') then$x$);
  perform pg_temp.swap('tr_record_eligibility(uuid,text,numeric,text,text,uuid)', $x$on a map by a person, driven and read from the odometer, or the built-in estimate.$x$, $x$on a map by a person, driven and read from the odometer, on the road map, or the built-in estimate.$x$);
  perform pg_temp.swap('tr_record_eligibility(uuid,text,numeric,text,text,uuid)', $x$  if dist is not null and (dist < 0$x$, $x$  if how = 'Measured on the road map' then
    if p_distance is not null then return refuse('transportation.eligibility.record', 'The road map''s distance is worked out from the points on the map, not typed. Leave the distance empty.'); end if;
    select * into mn from _tr_measure_now(p_rider);
    if mn.why is not null then return refuse('transportation.eligibility.record', mn.why); end if;
    dist := mn.miles; detail := _tr_measure_detail(mn.x);
  end if;
  if dist is not null and (dist < 0$x$);
  perform pg_temp.swap('tr_confirm_eligibility(uuid,text)', $x$ap text;$x$, $x$ap text; mn record;$x$);
  perform pg_temp.swap('tr_confirm_eligibility(uuid,text)', $x$  if e.category = 'Two or more miles' then$x$, $x$  if e.measured_how = 'Measured on the road map' then
    select * into mn from _tr_measure_now(p_rider);
    if mn.why is not null or mn.miles is distinct from e.distance_miles then
      return refuse('transportation.eligibility.confirm', coalesce(mn.why, format('The road map now shows %s miles and the record %s.', _tr_fmt_miles(mn.miles), _tr_fmt_miles(e.distance_miles))) || ' Record it again before it is confirmed.'); end if;
  end if;
  if e.category = 'Two or more miles' then$x$);
  perform pg_temp.swap('tr_eligibility_check(uuid)', $x$em numeric; gap numeric;$x$, $x$em numeric; gap numeric; mn record;$x$);
  perform pg_temp.swap('tr_eligibility_check(uuid)', $x$  if not has_e then$x$, $x$  select * into mn from _tr_measure_now(p_rider);
  if _tr_road_map() is not null and r.home_lat is not null and cp.lat is not null then
    if mn.why is not null then
      chk := chk || jsonb_build_object('name', 'Road map', 'ok', null, 'text', mn.why, 'fix', case when (mn.x).problem is null then 'Measure this home on the road map.' else 'Measure it by hand and record how, or correct the home point.' end);
    elsif mn.close_ then
      chk := chk || jsonb_build_object('name', 'Road map', 'ok', null, 'text', format('The road map shows %s miles, which is close to two.', _tr_fmt_miles(mn.miles)), 'fix', 'Measure this one by hand and record how: a road map can be a little off.');
    elsif has_e and e.state = 'Confirmed' and ((e.category = 'Two or more miles' and mn.miles < 2) or (e.category in ('Hazardous area', 'Not eligible') and mn.miles >= 2)) then
      chk := chk || jsonb_build_object('name', 'Road map', 'ok', null, 'text', format('The road map shows %s miles, which does not fit the confirmed category.', _tr_fmt_miles(mn.miles)), 'fix', 'Look at the measurement again and record what is right.');
    else
      chk := chk || jsonb_build_object('name', 'Road map', 'ok', true, 'text', format('The road map shows %s miles along public roads, from %s.', _tr_fmt_miles(mn.miles), coalesce((mn.x).campus_road, 'the road at the campus')));
    end if;
  end if;

  if not has_e then$x$);
  perform pg_temp.swap('tr_eligibility_check(uuid)', $x$'estimate', est, 'estimate_note', note,$x$, $x$'estimate', est, 'estimate_note', note, 'campus', r.campus,
    'road', case when _tr_road_map() is not null then jsonb_build_object('miles', mn.miles, 'why_not', mn.why, 'close', mn.close_, 'campus_road', (mn.x).campus_road, 'campus_off_feet', (mn.x).campus_off_feet, 'home_off_feet', (mn.x).home_off_feet,
                   'measured_at', (mn.x).measured_at, 'can_measure', r.home_lat is not null and cp.lat is not null) end,$x$);
  perform pg_temp.swap('tr_eligibility_check(uuid)', $x$jsonb_build_array('Measured on a map by a person', 'Driven and read from the odometer', 'Built-in estimate')$x$,
    $x$(case when mn.why is null then '["Measured on the road map"]'::jsonb else '[]' end) || jsonb_build_array('Measured on a map by a person', 'Driven and read from the odometer', 'Built-in estimate')$x$);
  perform pg_temp.swap('tr_riders(uuid)', $x$'From a routing engine', 'Built-in estimate')$x$, $x$'From a routing engine', 'Measured on the road map', 'Built-in estimate')$x$);
end $do$;

revoke all on function _tr_street_key(text), _tr_street_type(text), _tr_street_core(text), _tr_home_moved(), _tr_road_map(), _tr_road_rows(uuid, jsonb), _tr_road_finish(uuid, int), _tr_road_near(uuid, numeric, numeric, boolean), _tr_road_reach(uuid, int, float8, float8),
  _tr_measure(uuid, uuid, boolean, numeric), _tr_measure_now(uuid), _tr_measure_detail(tr_road_measures) from public, anon, authenticated;
revoke all on function tr_worker_roads(uuid, uuid, text, jsonb) from public, anon, authenticated;
grant execute on function tr_worker_roads(uuid, uuid, text, jsonb) to service_role;

select _hand_functions_to_app();
