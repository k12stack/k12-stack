-- 0763 Transportation Stack: the turn-by-turn description of a route (docs/work-orders/2026-12-24-transportation-real-roads.md).
-- Module `transportation`.
--
-- What this is: from a route's runs, stops, campuses and depot, the way a bus drives its day on the road map, written
-- turn by turn with the miles of each part and the miles so far.
--
-- What it follows (School Transportation Allotment Handbook, 5 and 6.3): a route has its own name, not the bus's
-- number; it begins and ends where the bus is parked; the path is written turn by turn; a part under a tenth of a mile
-- is not rounded up; a changed path or mileage is a new description, and the earlier one is kept.
--
-- Rules of the stack, set here:
--   * It is a proposal until a person says the bus drives it that way. The daily miles on the State worksheet change
--     only when a person who keeps the reports accepts the description, and says how it was checked.
--   * It names roads, stops, campuses and depots. Never a rider, how many board, or a home.
--   * A bus does not turn round in the road at a stop: it goes on the way it was facing, unless the road ends there.
--   * The road map knows one-way roads. It does not know every turn that is not allowed, a low bridge or a closed road.

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options, min_value, max_value)
select o.id, v.key, v.value, v.basis, 'Transportation', v.label, v.description, v.value_type, 'department:transportation', v.options, v.min_value, v.max_value
  from organizations o, (values
  ('transportation_depot_gap_minutes', '120'::jsonb,
   'A district choice. The handbook asks that a description begin and end where the bus is parked.',
   'How long between runs before a bus goes back to be parked',
   'When this many minutes or more pass between two runs, the turn-by-turn description takes the bus back to its depot and out again. From 30 to 600.',
   'number', null::jsonb, 30::numeric, 600::numeric)
  ) v(key, value, basis, label, description, value_type, options, min_value, max_value)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

create table tr_directions (
  id uuid primary key default gen_random_uuid(), route uuid not null references tr_routes(id) on delete cascade, version int not null check (version > 0),
  name text not null,                                              -- the description's own ID: the route's name and the version
  state text not null default 'Current' check (state in ('Current', 'Earlier')),
  miles numeric(7,3) not null, minutes numeric(7,1) not null, whole boolean not null,          -- whole: every part of the way was found
  legs jsonb not null, mark text not null, source text, credit text,
  built_by uuid references people(id), built_at timestamptz not null default now(), replaced_on date,
  checked_how text, checked_by uuid references people(id), checked_at timestamptz, sample boolean not null default false,
  unique (route, version), check ((checked_how is null) = (checked_at is null))
);
select _org_table('tr_directions');
select _legal_hold_guard_on('tr_directions');
create unique index tr_directions_current on tr_directions (route) where state = 'Current';
create index on tr_directions (built_by);
create index on tr_directions (checked_by);
revoke select on tr_directions from authenticated;

-- ------------------------------------------------------------------ a route's day, as places in order
create or replace function _tr_route_day(p_route uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare d record; r record; out_ jsonb := '[]'; prev time; prev_name text; n int := 0; gap int := _tr_setting_num('transportation_depot_gap_minutes', 30, 600, 120)::int; dep jsonb; missing text[] := '{}'; no_times int := 0;
begin
  select t.id, t.name, x.name as depot, x.lat, x.lng into d from tr_routes t left join tr_depots x on x.id = t.depot where t.id = p_route;
  if d.id is null then return null; end if;
  if d.lat is not null then dep := jsonb_build_object('kind', 'depot', 'name', d.depot, 'lat', d.lat, 'lng', d.lng); end if;
  if dep is not null then out_ := out_ || dep; end if;
  for r in select n_.id, n_.name, n_.direction, _tr_campus_name(n_.campus) campus, c.lat, c.lng, s.stops, s.first_at, s.last_at, s.unplaced, s.untimed
             from tr_runs n_ cross join lateral _tr_campus_point(n_.campus) c
             cross join lateral (select jsonb_agg(jsonb_build_object('kind', 'stop', 'name', t.name, 'lat', t.lat, 'lng', t.lng, 'at', to_char(rs.at, 'HH24:MI')) order by rs.seq) stops, min(rs.at) first_at, max(rs.at) last_at,
                                        array_agg(t.name order by rs.seq) filter (where t.lat is null) unplaced, count(*) filter (where rs.at is null) untimed from tr_run_stops rs join tr_stops t on t.id = rs.stop where rs.run = n_.id) s
            where n_.route = p_route and n_.active and s.stops is not null
            order by coalesce(s.first_at, case when n_.direction = 'To school' then time '06:00' else time '15:00' end), n_.name loop
    n := n + 1; no_times := no_times + case when r.untimed > 0 then 1 else 0 end;
    if prev is not null and r.first_at is not null and dep is not null and extract(epoch from r.first_at - prev) / 60 >= gap then out_ := out_ || dep; end if;
    missing := missing || coalesce(r.unplaced, '{}') || case when r.lat is null then array[r.campus] else '{}' end;
    out_ := out_ || case when r.direction = 'From school' then jsonb_build_array(jsonb_build_object('kind', 'campus', 'name', r.campus, 'lat', r.lat, 'lng', r.lng, 'run', r.id, 'run_name', r.name, 'direction', r.direction)) else '[]' end
      || (select jsonb_agg(x || jsonb_build_object('run', r.id, 'run_name', r.name, 'direction', r.direction) order by o) from jsonb_array_elements(r.stops) with ordinality t(x, o))
      || case when r.direction = 'To school' then jsonb_build_array(jsonb_build_object('kind', 'campus', 'name', r.campus, 'lat', r.lat, 'lng', r.lng, 'run', r.id, 'run_name', r.name, 'direction', r.direction)) else '[]' end;
    prev := coalesce(r.last_at, prev);
  end loop;
  if n > 0 and dep is not null then out_ := out_ || dep; end if;
  return jsonb_build_object('name', d.name, 'depot', d.depot, 'has_depot', dep is not null, 'runs', n, 'missing', to_jsonb(missing), 'untimed', no_times, 'places', out_);
end $$;
create or replace function _tr_day_mark(p_day jsonb) returns text language sql stable security definer set search_path = public as $$
  select md5((select coalesce(jsonb_agg(jsonb_build_array(x -> 'kind', x -> 'name', x -> 'lat', x -> 'lng', x -> 'run_name')), '[]') from jsonb_array_elements(p_day -> 'places') x)::text || (p_day ->> 'name') || coalesce(_tr_road_map()::text, ''))
$$;

-- ------------------------------------------------------------------ the quickest way through a list of places
-- Each leg's stretches in order: [n, forward 1 or back -1, share where it starts, share where it ends]. The loop keeps
-- the way the bus faces, so it does not turn round at a stop. A leg no way was found for has none.
create or replace function _tr_road_ways(p_map uuid, p_places jsonb) returns table (leg int, pieces jsonb, off_from float8, off_to float8) language plpgsql stable security definer set search_path = public as $$
declare g tr_road_graph; cnt int := jsonb_array_length(p_places); p jsonb; near_ record; i int; sg tr_road_segments; tg tr_road_segments; nseg int[] := '{}'; nshare float8[] := '{}'; noff float8[] := '{}';
  first_ int[]; too_ int[]; segs_ int[]; mins_ real[]; la_ int[]; lo_ int[]; big int; empty_f float8[]; empty_i int[];
  cost float8[]; via int[]; prev int[]; hk float8[]; hv int[]; hn int; u int; v int; c float8; nc float8; e int; x int; k float8; w int; j int; best float8; bestnode int; face int := 0; sm float8; tm float8; kx float8; ty float8; tx float8;
  s1 float8; s2 float8; path jsonb; try_ int; endface int;
begin
  select * into g from tr_road_graph where map = p_map;
  if g.map is null then return; end if;
  first_ := g.first; too_ := g.too; segs_ := g.seg; mins_ := g.minutes; la_ := g.lat; lo_ := g.lng; big := cardinality(la_);
  empty_f := array_fill(null::float8, array[big]); empty_i := array_fill(null::int, array[big]);
  for i in 0 .. cnt - 1 loop
    p := p_places -> i;
    select * into near_ from _tr_road_near(p_map, (p ->> 'lat')::numeric, (p ->> 'lng')::numeric);
    select * into sg from tr_road_segments t where t.map = p_map and t.n = near_.seg;
    nseg := nseg || near_.seg; noff := noff || near_.off_miles;
    nshare := nshare || case when sg.miles > 0 then greatest(0, least(1, near_.along / sg.miles)) else 0 end;
  end loop;
  for i in 1 .. cnt - 1 loop
    leg := i; off_from := noff[i]; off_to := noff[i + 1]; pieces := null; path := null;
    if (p_places -> (i - 1) ->> 'kind') <> 'stop' then face := 0; end if;                   -- a depot or a campus has room to turn
    if nseg[i] is null or nseg[i + 1] is null then return next; face := 0; continue; end if;
    select * into sg from tr_road_segments t where t.map = p_map and t.n = nseg[i]; select * into tg from tr_road_segments t where t.map = p_map and t.n = nseg[i + 1];
    s1 := nshare[i]; s2 := nshare[i + 1]; sm := sg.miles / sg.mph * 60; tm := tg.miles / tg.mph * 60;
    if sg.n = tg.n and abs(s1 - s2) * sg.miles < 0.001 then pieces := '[]'; return next; continue; end if;       -- the same place on the road
    if sg.n = tg.n and s2 > s1 and face >= 0 then pieces := jsonb_build_array(jsonb_build_array(sg.n, 1, s1, s2)); face := 1; return next; continue; end if;
    if sg.n = tg.n and s2 < s1 and face <= 0 and not sg.one_way then pieces := jsonb_build_array(jsonb_build_array(sg.n, -1, s1, s2)); face := -1; return next; continue; end if;
    ty := p_places -> i ->> 'lat'; tx := p_places -> i ->> 'lng'; kx := 69.093 * cos(radians(ty));
    for try_ in 1 .. 2 loop                                                                     -- first the way it faces, then any way
      cost := empty_f; via := empty_i; prev := empty_i; hn := 0; hk := '{}'; hv := '{}'; best := null; bestnode := null;
      for x in 1 .. 2 loop
        if x = 1 then continue when face = -1 and try_ = 1; u := sg.b; c := (1 - s1) * sm; w := sg.n;
        else continue when sg.one_way or (face = 1 and try_ = 1); u := sg.a; c := s1 * sm; w := -sg.n; end if;
        if cost[u] is null or c < cost[u] then
          cost[u] := c; via[u] := w; prev[u] := 0; k := c + sqrt(((la_[u] / 1e6 - ty) * 69.093) ^ 2 + ((lo_[u] / 1e6 - tx) * kx) ^ 2) * 0.8;
          hn := hn + 1; j := hn;
          loop exit when j = 1; e := j / 2; exit when hk[e] <= k; hk[j] := hk[e]; hv[j] := hv[e]; j := e; end loop;
          hk[j] := k; hv[j] := u;
        end if;
      end loop;
      while hn > 0 loop
        u := hv[1]; c := hk[1]; k := hk[hn]; w := hv[hn]; hn := hn - 1; j := 1;
        loop e := 2 * j; exit when e > hn; if e < hn and hk[e + 1] < hk[e] then e := e + 1; end if; exit when k <= hk[e]; hk[j] := hk[e]; hv[j] := hv[e]; j := e; end loop;
        if hn > 0 then hk[j] := k; hv[j] := w; end if;
        exit when best is not null and c >= best;
        if u = tg.a and (best is null or cost[u] + s2 * tm < best) and via[u] <> -tg.n then best := cost[u] + s2 * tm; bestnode := u; endface := 1; end if;
        if u = tg.b and not tg.one_way and (best is null or cost[u] + (1 - s2) * tm < best) and via[u] <> tg.n then best := cost[u] + (1 - s2) * tm; bestnode := u; endface := -1; end if;
        for e in first_[u] .. first_[u + 1] - 1 loop
          continue when segs_[e] = -via[u] and first_[u + 1] - first_[u] > 1;                    -- no turning round in the road, unless it ends here
          v := too_[e]; nc := cost[u] + mins_[e] + 0.05;                                        -- a few seconds at each corner
          if cost[v] is null or nc < cost[v] then
            cost[v] := nc; via[v] := segs_[e]; prev[v] := u;
            k := nc + sqrt(((la_[v] / 1e6 - ty) * 69.093) ^ 2 + ((lo_[v] / 1e6 - tx) * kx) ^ 2) * 0.8;            -- never more than the drive at 75 miles an hour
            hn := hn + 1; j := hn;
            loop exit when j = 1; x := j / 2; exit when hk[x] <= k; hk[j] := hk[x]; hv[j] := hv[x]; j := x; end loop;
            hk[j] := k; hv[j] := v;
          end if;
        end loop;
      end loop;
      exit when best is not null or face = 0;
    end loop;
    if best is not null then
      path := jsonb_build_array(jsonb_build_array(tg.n, endface, case when endface = 1 then 0 else 1 end, s2));
      u := bestnode;
      while prev[u] <> 0 loop
        path := jsonb_build_array(jsonb_build_array(abs(via[u]), sign(via[u])::int, case when via[u] > 0 then 0 else 1 end, case when via[u] > 0 then 1 else 0 end)) || path; u := prev[u];
      end loop;
      path := jsonb_build_array(jsonb_build_array(sg.n, sign(via[u])::int, s1, case when via[u] > 0 then 1 else 0 end)) || path;
      face := endface; pieces := path;
    else face := 0; end if;
    return next;
  end loop;
end $$;

create or replace function _tr_turn_word(p_from float8, p_to float8) returns text language sql immutable set search_path = public as $$
  select case when abs(t) < 25 then 'Continue' when abs(t) > 165 then 'Turn around' when abs(t) <= 60 then case when t > 0 then 'Bear right' else 'Bear left' end else case when t > 0 then 'Turn right' else 'Turn left' end end
    from (select ((p_to - p_from + 540)::numeric % 360 - 180)::float8 t) x
$$;
-- Miles as the handbook writes them: to the nearest tenth, and a part under a tenth is not rounded up.
create or replace function _tr_tenths(p numeric) returns text language sql immutable set search_path = public as $$ select case when p < 0.1 then 'under 0.1' else to_char(round(p, 1), 'FM9990.0') end $$;

-- ------------------------------------------------------------------ writing the description
create or replace function _tr_write_directions(p_map uuid, p_day jsonb, out legs jsonb, out miles numeric, out minutes numeric, out whole boolean) language plpgsql stable security definer set search_path = public as $$
declare pl jsonb := p_day -> 'places'; w record; pc record; steps jsonb; f jsonb; t jsonb; line int[]; g int[]; i int; k int; n int; mi numeric; legmi numeric; legmin numeric; seen text; nm text; inb float8; outb float8; word text; a int; b int; stepmi numeric; so_far numeric := 0;
  la1 float8; lo1 float8; tot float8; run float8; d float8; t0 float8; t1 float8; pts float8[]; q int;
begin
  legs := '[]'; miles := 0; minutes := 0; whole := true;
  for w in select * from _tr_road_ways(p_map, pl) order by leg loop
    f := pl -> (w.leg - 1); t := pl -> w.leg; steps := '[]'; line := '{}'; legmi := 0; legmin := 0; seen := null; inb := null; word := null; stepmi := 0;
    if w.pieces is null then
      whole := false;
    else
      for pc in select (x.v ->> 0)::int n, (x.v ->> 1)::int dir, (x.v ->> 2)::float8 s, (x.v ->> 3)::float8 e, x.o, sg.name, sg.miles, sg.mph, sg.line as l
                  from jsonb_array_elements(w.pieces) with ordinality x(v, o) join tr_road_segments sg on sg.map = p_map and sg.n = (x.v ->> 0)::int order by x.o loop
        mi := (abs(pc.e - pc.s) * pc.miles)::numeric; continue when mi < 0.0002;
        -- the piece's own points, cut to where it starts and ends, in the order driven
        k := cardinality(pc.l) / 2; tot := 0;
        for i in 2 .. k loop tot := tot + sqrt(((pc.l[2 * i - 1] - pc.l[2 * i - 3]) * 1.0) ^ 2 + ((pc.l[2 * i] - pc.l[2 * i - 2]) * cos(radians(pc.l[1] / 1e6))) ^ 2); end loop;
        t0 := least(pc.s, pc.e) * tot; t1 := greatest(pc.s, pc.e) * tot; run := 0; g := '{}';
        for i in 2 .. k loop
          d := sqrt(((pc.l[2 * i - 1] - pc.l[2 * i - 3]) * 1.0) ^ 2 + ((pc.l[2 * i] - pc.l[2 * i - 2]) * cos(radians(pc.l[1] / 1e6))) ^ 2);
          if d > 0 and run + d >= t0 and run <= t1 then
            if cardinality(g) = 0 then g := array[(pc.l[2 * i - 3] + greatest(0, t0 - run) / d * (pc.l[2 * i - 1] - pc.l[2 * i - 3]))::int, (pc.l[2 * i - 2] + greatest(0, t0 - run) / d * (pc.l[2 * i] - pc.l[2 * i - 2]))::int]; end if;
            g := g || array[(pc.l[2 * i - 3] + least(1, (t1 - run) / d) * (pc.l[2 * i - 1] - pc.l[2 * i - 3]))::int, (pc.l[2 * i - 2] + least(1, (t1 - run) / d) * (pc.l[2 * i] - pc.l[2 * i - 2]))::int];
          end if;
          run := run + d;
        end loop;
        n := cardinality(g) / 2; continue when n < 2;
        if pc.dir < 0 then g := (select array_agg(g[2 * (n - i2) + j] order by i2, j) from generate_series(1, n) i2, generate_series(1, 2) j); end if;
        nm := coalesce(pc.name, 'an unnamed road');
        outb := degrees(atan2((g[4] - g[2]) * cos(radians(g[1] / 1e6)), (g[3] - g[1]) * 1.0));
        word := case when inb is null then null else _tr_turn_word(inb, outb) end;
        if seen is null or nm is distinct from seen or word like 'Turn%' then
          if seen is not null then steps := jsonb_set(steps, array[(jsonb_array_length(steps) - 1)::text, 'miles'], to_jsonb(round(stepmi, 3))); end if;
          steps := steps || jsonb_build_array(jsonb_build_object('say', case when word is null then 'Go ' || (array['north', 'north-east', 'east', 'south-east', 'south', 'south-west', 'west', 'north-west'])[1 + (round(((outb + 360)::numeric % 360) / 45)::int % 8)] || ' on '
              when word = 'Turn around' then 'Turn around on ' when word = 'Continue' then 'Continue on ' when nm = seen then word || ' to stay on ' else word || ' on ' end || nm, 'miles', 0));
          seen := nm; stepmi := 0;
        end if;
        stepmi := stepmi + mi; legmi := legmi + mi; legmin := legmin + (mi / pc.mph * 60);
        inb := degrees(atan2((g[2 * n] - g[2 * n - 2]) * cos(radians(g[1] / 1e6)), (g[2 * n - 1] - g[2 * n - 3]) * 1.0));
        line := line || case when cardinality(line) > 0 then g[3:] else g end;
      end loop;
      if jsonb_array_length(steps) > 0 then steps := jsonb_set(steps, array[(jsonb_array_length(steps) - 1)::text, 'miles'], to_jsonb(round(stepmi, 3))); end if;
    end if;
    -- the miles so far, after each step
    select coalesce(jsonb_agg(x || jsonb_build_object('tenths', _tr_tenths((x ->> 'miles')::numeric), 'so_far', to_char(round(so_far + c, 1), 'FM9990.0')) order by o), '[]') into steps
      from (select x, o, sum((x ->> 'miles')::numeric) over (order by o) c from jsonb_array_elements(steps) with ordinality s(x, o)) q;
    so_far := so_far + legmi; miles := miles + legmi; minutes := minutes + legmin;
    legs := legs || jsonb_build_array(jsonb_build_object('from', f ->> 'name', 'from_kind', f ->> 'kind', 'to', t ->> 'name', 'to_kind', t ->> 'kind', 'at', t ->> 'at',
      'run', case when f ->> 'run' = t ->> 'run' then t ->> 'run_name' end, 'direction', case when f ->> 'run' = t ->> 'run' then t ->> 'direction' end,
      'miles', round(legmi, 3), 'minutes', round(legmin, 1), 'found', w.pieces is not null, 'steps', steps, 'line', to_jsonb(line),
      'note', case when w.pieces is null then 'No way was found on the road map for this part. A person writes it.' when w.off_to > 0.1 then format('%s is %s feet from the nearest public road on the map.', t ->> 'name', to_char(round(w.off_to * 5280), 'FM999,990')) end));
  end loop;
end $$;

create or replace function tr_write_directions(p_route uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); act text := 'transportation.route.manage'; m tr_road_maps; dy jsonb; w record; cur tr_directions; v int; id_ uuid; mk text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into m from tr_road_maps where state = 'In use';
  if not found then return refuse(act, 'No road map is in use yet. One is loaded and put in use on the Map screen.'); end if;
  perform 1 from tr_routes where id = p_route for update;
  if not found then return refuse(act, 'No such route.'); end if;
  dy := _tr_route_day(p_route);
  if (dy ->> 'runs')::int = 0 then return refuse(act, 'This route has no run with stops yet.'); end if;
  if jsonb_array_length(dy -> 'missing') > 0 then
    return refuse(act, format('No point is on file for %s. Give each a point first.', (select string_agg(distinct x, ', ') from jsonb_array_elements_text(dy -> 'missing') x))); end if;
  mk := _tr_day_mark(dy);
  select * into cur from tr_directions where route = p_route and state = 'Current';
  select * into w from _tr_write_directions(m.id, dy);
  if cur.id is not null and cur.legs = w.legs and cur.name like (dy ->> 'name') || ', description %' then
    update tr_directions set mark = mk where id = cur.id;
    return a || jsonb_build_object('id', cur.id, 'version', cur.version, 'changed', false, 'miles', round(cur.miles, 1)); end if;
  select coalesce(max(version), 0) + 1 into v from tr_directions where route = p_route;
  update tr_directions set state = 'Earlier', replaced_on = _tr_today() where id = cur.id;
  insert into tr_directions (route, version, name, miles, minutes, whole, legs, mark, source, credit, built_by)
    values (p_route, v, format('%s, description %s', dy ->> 'name', v), w.miles, w.minutes, w.whole, w.legs, mk, m.source || coalesce(', ' || to_char(m.made_on, 'FMMonth FMDD, YYYY'), ''), m.credit, current_person_id()) returning id into id_;
  return a || jsonb_build_object('id', id_, 'version', v, 'changed', true, 'miles', round(w.miles, 1), 'whole', w.whole);
end $$;

-- One description to read or print. p_id opens an earlier one.
create or replace function tr_directions(p_route uuid, p_id uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_write', _tr_can('transportation.route.manage'), 'can_check', _tr_can('transportation.report.manage'), 'route', r.id, 'route_name', r.name, 'has_map', _tr_road_map() is not null,
      'daily_miles', r.report_daily_miles, 'depot', dy.d -> 'depot', 'has_depot', dy.d -> 'has_depot', 'missing', dy.d -> 'missing', 'untimed', dy.d -> 'untimed',
      'description', (select jsonb_build_object('id', x.id, 'name', x.name, 'version', x.version, 'state', x.state, 'miles', to_char(round(x.miles, 1), 'FM9990.0'), 'minutes', round(x.minutes), 'whole', x.whole, 'legs', x.legs, 'source', x.source, 'credit', x.credit,
                         'built_by', _tr_person(x.built_by), 'built_at', x.built_at, 'replaced_on', x.replaced_on, 'checked_how', x.checked_how, 'checked_by', _tr_person(x.checked_by), 'checked_at', x.checked_at, 'sample', x.sample,
                         'fresh', x.state = 'Current' and x.mark = _tr_day_mark(dy.d))
                        from tr_directions x where x.route = r.id and case when p_id is null then x.state = 'Current' else x.id = p_id end),
      'versions', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name, 'version', x.version, 'state', x.state, 'miles', to_char(round(x.miles, 1), 'FM9990.0'), 'built_at', x.built_at, 'replaced_on', x.replaced_on) order by x.version desc), '[]') from tr_directions x where x.route = r.id),
      'note', 'Worked out on the district''s road map. It knows one-way roads. It does not know every turn that is not allowed, a low bridge, a closed road or today''s traffic. A person checks it before a bus drives it.',
      'rule', _tr_rule('guide.records'))
    from tr_routes r cross join lateral (select _tr_route_day(r.id) d) dy where r.id = p_route and _tr_can('transportation.view')
$$;
-- Every route in use, and where its description stands.
create or replace function tr_directions_list() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not _tr_can('transportation.view') then return null; end if;
  return jsonb_build_object('allowed', true, 'can_write', _tr_can('transportation.route.manage'), 'has_map', _tr_road_map() is not null, 'routes', (
    select coalesce(jsonb_agg(jsonb_build_object('route', r.id, 'name', r.name, 'description', x.name, 'miles', case when x.id is not null then to_char(round(x.miles, 1), 'FM9990.0') end, 'daily_miles', r.report_daily_miles, 'whole', x.whole,
        'state', case when x.id is null then 'None yet' when x.mark <> _tr_day_mark(_tr_route_day(r.id)) then 'Out of date' when x.checked_at is not null then 'Checked' else 'Waits to be checked' end) order by length(r.name), r.name), '[]')
      from tr_routes r left join tr_directions x on x.route = r.id and x.state = 'Current' where r.active));
end $$;
-- A person says the description is how the bus drives, and its miles become the route's daily miles on the State worksheet.
create or replace function tr_accept_directions(p_id uuid, p_how text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.report.manage', 'transportation'); act text := 'transportation.report.manage'; x tr_directions; s jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into x from tr_directions where id = p_id for update;
  if not found or x.state <> 'Current' then return refuse(act, 'Only the route''s current description is accepted.'); end if;
  if not x.whole then return refuse(act, 'A part of this description has no way on the road map, so its miles are not whole.'); end if;
  if x.mark <> _tr_day_mark(_tr_route_day(x.route)) then return refuse(act, 'The route changed since this was written. Write the description again first.'); end if;
  if length(trim(coalesce(p_how, ''))) < 5 then return refuse(act, 'Say how it was checked, for example: driven on December 3 and read from the odometer.'); end if;
  s := tr_set_route_report(x.route, (select report_service from tr_routes where id = x.route), round(x.miles, 1));
  if not (s ->> 'allowed')::boolean then return s; end if;
  update tr_directions set checked_how = left(trim(p_how), 300), checked_by = current_person_id(), checked_at = now() where id = p_id;
  return a || jsonb_build_object('id', p_id, 'daily_miles', round(x.miles, 1));
end $$;

-- ------------------------------------------------------------------ how it is kept (0248)
insert into tr_retention_map (record, table_name, series_number, auto, what, note, sort) values
  ('directions', 'tr_directions', 'SD3500-06', true, 'A route''s turn-by-turn description', 'Route description: US + 3 years, from the day a newer one replaced it.', 7);
update tr_retention_map set note = 'Route description: US + 3 years. The turn-by-turn description above carries the date it was replaced. For the route itself no such date is recorded, so a person classifies it.' where record = 'route';
create or replace function _tr_keep_directions() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return new; end if;
  if new.replaced_on is not null then perform _tr_classify_one(new.org_id, 'tr_directions', new.id::text, 'SD3500-06', jsonb_build_object('superseded', new.replaced_on)); end if;
  return new;
end $$;
create trigger tr_keep after insert or update of replaced_on on tr_directions for each row execute function _tr_keep_directions();
create trigger tr_unkeep after delete on tr_directions for each row execute function _tr_unkeep();

revoke all on function _tr_route_day(uuid), _tr_day_mark(jsonb), _tr_road_ways(uuid, jsonb), _tr_turn_word(float8, float8), _tr_tenths(numeric), _tr_write_directions(uuid, jsonb), _tr_keep_directions() from public, anon, authenticated;

select _hand_functions_to_app();
