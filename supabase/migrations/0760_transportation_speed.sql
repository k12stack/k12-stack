-- 0760 Transportation Stack: the screens of a large district (docs/work-orders/2026-12-24-transportation-real-roads.md).
--
-- At 400 buses and 30,000 riders the map took 33 seconds here, comparing a scenario 14 and Special transportation 11,
-- and the hosted database stops a read at 8. Two causes: no way in to the assignments and run stops by stop, and
-- reads that asked the same questions again for every run. Nothing any of these reads answers changes: each was
-- compared with its earlier version, answer for answer, at 100 and at 400 buses (scripts/transportation-size.mjs).

create index tr_assignments_stop_open on tr_assignments (stop) where ends_on is null;
create index tr_assignments_run_stop_open on tr_assignments (run, stop) where ends_on is null;
create index tr_assignments_run_days on tr_assignments (run, starts_on, ends_on);
create index tr_run_stops_by_stop on tr_run_stops (stop);
create index tr_scenario_riders_run_stop on tr_scenario_riders (scenario_run, stop);
drop index if exists tr_assignments_run_idx;        -- (run) where open: the first column of the one above
drop index if exists tr_scenario_riders_scenario_run_idx;

-- ------------------------------------------------------------------ a scenario's runs beside what is in force, all at once
-- For every run of one scenario what _tr_scenario_kind, _tr_needs_drive and _tr_drive_state (0241) answer for one.
create or replace function _tr_scenario_facts(p_scenario uuid)
returns table (id uuid, kind text, drive text, stops uuid[], times text[], live_stops uuid[], live_times text[])
language sql stable security definer set search_path = public as $$
  with sr as materialized (select x.* from tr_scenario_runs x where x.scenario = p_scenario),
  mine as (select ss.scenario_run, array_agg(ss.stop order by ss.seq) stops, array_agg(to_char(ss.at, 'HH24:MI') order by ss.seq) times
             from tr_scenario_stops ss where ss.scenario_run in (select sr.id from sr) group by 1),
  live as (select rs.run, array_agg(rs.stop order by rs.seq) stops, array_agg(to_char(rs.at, 'HH24:MI') order by rs.seq) times
             from tr_run_stops rs where rs.run in (select sr.source_run from sr) group by 1),
  last_drive as (select distinct on (d.scenario_run) d.scenario_run, d.recorded_at, d.result from tr_dry_runs d
                  where d.scenario_run in (select sr.id from sr) order by d.scenario_run, d.recorded_at desc),
  both_ as (select sr.id, sr.keep, sr.published, sr.source_run, sr.route, sr.name, sr.tier, sr.changed_at, n.id is not null as has_live,
                   n.route as n_route, n.name as n_name, n.tier as n_tier, n.active as n_active,
                   coalesce(mine.stops, '{}') stops, coalesce(mine.times, '{}') times, coalesce(live.stops, '{}') live_stops, coalesce(live.times, '{}') live_times
              from sr left join tr_runs n on n.id = sr.source_run left join mine on mine.scenario_run = sr.id left join live on live.run = sr.source_run)
  select b.id,
         case when b.published is not null then 'Published' when not b.keep then 'Closing' when b.source_run is null then 'New'
              when b.has_live and (b.n_route is distinct from b.route or b.n_name <> b.name or b.n_tier is distinct from b.tier or not b.n_active) then 'Changed'
              when b.live_stops <> b.stops or b.live_times <> b.times then 'Changed' else 'Same' end,
         case when not (b.keep and b.published is null and (b.source_run is null or (b.has_live and b.n_route is distinct from b.route) or b.live_stops <> b.stops or b.live_times <> b.times)) then 'Not needed'
              when d.scenario_run is null then 'Not driven'
              when d.recorded_at <= coalesce(b.changed_at, '-infinity') then 'Driven before the last change' else d.result end,
         b.stops, b.times, b.live_stops, b.live_times
    from both_ b left join last_drive d on d.scenario_run = b.id
$$;

-- One scenario: its runs with their stops and how many board at each. Never who boards where. (0241, read all at once.)
create or replace function tr_scenario(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not _tr_can('transportation.view') then return null; end if;
  return (with f as materialized (select * from _tr_scenario_facts(p_id)),
    board as materialized (select l.scenario_run, l.stop, count(*)::int n from tr_scenario_riders l where l.scenario = p_id group by 1, 2),
    riders as (select b.scenario_run, sum(b.n)::int n from board b group by 1),
    stops as (select ss.scenario_run, jsonb_agg(jsonb_build_object('stop', ss.stop, 'name', t.name, 'at', to_char(ss.at, 'HH24:MI'), 'riders', coalesce(b.n, 0)) order by ss.seq) j
                from tr_scenario_runs sr join tr_scenario_stops ss on ss.scenario_run = sr.id join tr_stops t on t.id = ss.stop
                left join board b on b.scenario_run = ss.scenario_run and b.stop = ss.stop where sr.scenario = p_id group by 1),
    drove as (select distinct on (d.scenario_run) d.* from tr_dry_runs d join tr_scenario_runs sr on sr.id = d.scenario_run where sr.scenario = p_id order by d.scenario_run, d.recorded_at desc)
  select jsonb_build_object('allowed', true, 'can_manage', _tr_can('transportation.scenario.manage'), 'can_publish', _tr_can('transportation.scenario.publish'),
    'id', s.id, 'name', s.name, 'note', s.note, 'state', s.state, 'open', _tr_scenario_open(s.state), 'planned_on', s.planned_on, 'copied_at', s.based_at,
    'created_by', _tr_person(s.created_by),
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', sr.id, 'name', sr.name, 'direction', sr.direction, 'campus', sr.campus, 'campus_name', c.name,
                'tier', sr.tier, 'tier_name', tt.name, 'route', sr.route, 'route_name', rt.name, 'vehicle_number', v.number, 'seats', v.capacity,
                'driver_name', dp.full_name,
                'keep', sr.keep, 'kind', f.kind, 'changed', f.kind = 'Changed', 'published', sr.published is not null, 'proposed_by', sr.proposed_by, 'times_estimated', sr.times_estimated,
                'riders', coalesce(n.n, 0), 'over', v.capacity is not null and coalesce(n.n, 0) > v.capacity,
                'drive', f.drive,
                'dry_run', case when d.id is not null then jsonb_build_object('result', d.result, 'driven_on', d.driven_on, 'note', d.note, 'recorded_by', _tr_person(d.recorded_by),
                              'driver_name', (select p.full_name from tr_drivers x join people p on p.id = x.person where x.id = d.driver)) end,
                'stops', coalesce(st.j, '[]'))
              order by c.name, (sr.direction = 'To school') desc, sr.name), '[]')
               from tr_scenario_runs sr join f on f.id = sr.id left join records c on c.id = sr.campus left join tr_tiers tt on tt.id = sr.tier
               left join tr_routes rt on rt.id = sr.route left join tr_vehicles v on v.id = rt.vehicle
               left join tr_drivers dr on dr.id = rt.driver left join people dp on dp.id = dr.person
               left join riders n on n.scenario_run = sr.id left join drove d on d.scenario_run = sr.id left join stops st on st.scenario_run = sr.id
              where sr.scenario = s.id),
    'publishes', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'campus_name', _tr_campus_name(p.campus), 'tier_name', (select name from tr_tiers where id = p.tier),
                    'published_by', _tr_person(p.published_by), 'published_at', p.published_at, 'effective_on', p.effective_on, 'runs', p.runs, 'riders_moved', p.riders_moved,
                    'rolled_back', p.rolled_back_at is not null, 'rolled_back_by', _tr_person(p.rolled_back_by), 'rolled_back_at', p.rolled_back_at, 'rollback_reason', p.rollback_reason) order by p.published_at desc), '[]')
                    from tr_publications p where p.scenario = s.id),
    'notices', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'audience', x.audience, 'campus', x.campus, 'campus_name', _tr_campus_name(x.campus), 'route_name', (select name from tr_routes where id = x.route),
                    'subject', x.subject, 'body', x.body, 'state', x.state, 'sent_how', x.sent_how, 'marked_by', _tr_person(x.marked_by), 'marked_at', x.marked_at)
                  order by _tr_campus_name(x.campus), x.audience desc, x.drafted_at), '[]') from tr_notices x where x.scenario = s.id),
    'notices_note', 'The system sends nothing. A person copies a notice, sends it their own way, and marks it sent here. The notice to families names no stop, time or child: the office tells each family its own.',
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.name), '[]') from records c
                  where c.kind = 'location' and exists (select 1 from org_units u where u.kind = 'campus' and u.location = c.id)),
    'tiers', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'campuses', t.campuses) order by t.morning_bell nulls last, t.name), '[]') from tr_tiers t),
    'routes', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'name', r.name, 'label', r.name || coalesce(', bus ' || v.number || ', ' || v.capacity || ' seats', ', no bus')) order by length(r.name), r.name), '[]')
                 from tr_routes r left join tr_vehicles v on v.id = r.vehicle where r.active),
    'stops', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'placed', t.lat is not null) order by t.name), '[]') from tr_stops t where t.active),
    'drivers', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', p.full_name) order by p.full_name), '[]') from tr_drivers d join people p on p.id = d.person where d.status = 'Active'))
    from tr_scenarios s where s.id = p_id);
end $$;

-- Estimated miles along many runs at once: what _tr_path_miles (0241) answers for one. Runs come as
-- their ids; a run with no stop, or with a point missing, has no line in the answer. The distance is _tr_miles (0240)
-- written out, because calling it for every leg was most of the work.
create or replace function _tr_paths_miles(p_keys uuid[], p_scenario uuid) returns table (id uuid, miles numeric) language sql stable security definer set search_path = public as $$
  with run as (select n.id, n.campus, n.direction from tr_runs n where p_scenario is null and n.id = any (p_keys)
               union all select sr.id, sr.campus, sr.direction from tr_scenario_runs sr where sr.scenario = p_scenario and sr.id = any (p_keys)),
  camp as materialized (select c.campus, cp.lat, cp.lng from (select distinct run.campus from run) c, _tr_campus_point(c.campus) cp),
  pt as (select run.id, x.seq, t.lat, t.lng from run join tr_run_stops x on p_scenario is null and x.run = run.id join tr_stops t on t.id = x.stop
         union all select run.id, x.seq, t.lat, t.lng from run join tr_scenario_stops x on p_scenario is not null and x.scenario_run = run.id join tr_stops t on t.id = x.stop),
  leg as (select pt.id, pt.lat, pt.lng, lag(pt.lat) over w plat, lag(pt.lng) over w plng, row_number() over w o, count(*) over (partition by pt.id) n from pt window w as (partition by pt.id order by pt.seq)),
  tot as (select leg.id, sum(case when leg.o > 1 then (2 * 3958.8 * asin(least(1, sqrt(power(sin(radians((leg.lat - leg.plat)::float8) / 2), 2) + cos(radians(leg.plat::float8)) * cos(radians(leg.lat::float8)) * power(sin(radians((leg.lng - leg.plng)::float8) / 2), 2)))))::numeric else 0 end) m, bool_or(leg.lat is null) gap,
                 max(leg.lat) filter (where leg.o = 1) la1, max(leg.lng) filter (where leg.o = 1) lo1, max(leg.lat) filter (where leg.o = leg.n) lan, max(leg.lng) filter (where leg.o = leg.n) lon
            from leg group by leg.id)
  select tot.id, round((tot.m + case when run.direction = 'To school' then _tr_miles(tot.lan, tot.lon, camp.lat, camp.lng) else _tr_miles(camp.lat, camp.lng, tot.la1, tot.lo1) end) * (select _tr_factor()), 2)
    from tot join run on run.id = tot.id join camp on camp.campus = run.campus where not tot.gap and camp.lat is not null
$$;

-- Riders each campus's stage would move, and would leave without a seat, for the whole scenario at once: what
-- _tr_stage_moved and _tr_stage_stranded (0241) answer for one campus. The row with no campus is the whole scenario.
create or replace function _tr_stage_riders(p_scenario uuid) returns table (campus uuid, moved int, stranded int) language sql stable security definer set search_path = public as $$
  with sr as materialized (select x.id, x.campus, x.keep, x.source_run, x.made_run from tr_scenario_runs x where x.scenario = p_scenario and x.published is null),
  line as materialized (select l.rider, l.direction, l.stop, sr.campus, coalesce(sr.source_run, sr.made_run) as run from tr_scenario_riders l join sr on sr.id = l.scenario_run and sr.keep where l.scenario = p_scenario),
  open_ as materialized (select x.id, x.rider, x.direction, x.run, x.stop from tr_assignments x where x.ends_on is null),
  moved as (select line.campus, count(*)::int n from line left join open_ x on x.rider = line.rider and x.direction = line.direction
             where x.id is null or x.run is distinct from line.run or x.stop <> line.stop group by 1),
  made as materialized (select ss.scenario_run, ss.stop from tr_scenario_stops ss where ss.scenario_run in (select sr.id from sr)),
  lost as (select x.rider, sr.campus, line.rider is null as anywhere, line.campus is distinct from sr.campus as here
             from open_ x join sr on sr.source_run = x.run left join made m on m.scenario_run = sr.id and m.stop = x.stop
             left join line on line.rider = x.rider and line.direction = x.direction
            where not sr.keep or m.stop is null),
  camps as (select distinct x.campus from tr_scenario_runs x where x.scenario = p_scenario)
  select c.campus, coalesce((select n from moved where moved.campus = c.campus), 0), (select count(*)::int from lost where lost.campus = c.campus and lost.here) from camps c
  union all select null, coalesce((select sum(n)::int from moved), 0), (select count(*)::int from lost where lost.anywhere)
$$;

-- A scenario beside what is in force now (0241, read all at once).
create or replace function tr_scenario_compare(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not _tr_can('transportation.view') then return null; end if;
  return (with f as materialized (select * from _tr_scenario_facts(p_id)),
       live as materialized (select n.id, n.campus, n.direction, rt.vehicle, l.times from tr_runs n join tr_routes rt on rt.id = n.route
                  left join lateral (select array_agg(to_char(rs.at, 'HH24:MI') order by rs.seq) times from tr_run_stops rs where rs.run = n.id) l on true where n.active),
       live_miles as (select * from _tr_paths_miles((select array_agg(live.id) from live), null)),
       scn as materialized (select sr.id, sr.campus, sr.route, rt.vehicle, f.times from tr_scenario_runs sr join f on f.id = sr.id left join tr_routes rt on rt.id = sr.route where sr.scenario = p_id and sr.keep),
       scn_miles as (select * from _tr_paths_miles((select array_agg(scn.id) from scn), p_id)),
       kinds as materialized (select sr.campus, f.kind from tr_scenario_runs sr join f on f.id = sr.id where sr.scenario = p_id),
       stage as materialized (select * from _tr_stage_riders(p_id))
  select jsonb_build_object('allowed', true, 'id', s.id, 'name', s.name, 'state', s.state,
    'in_force', (select jsonb_build_object('runs', count(*), 'buses', count(distinct live.vehicle), 'riders', (select count(*) from tr_assignments x join tr_runs n on n.id = x.run where x.ends_on is null and n.active),
                   'miles', sum(m.miles), 'miles_known_for', count(m.miles), 'longest_minutes', max(_tr_span_minutes(live.times)))
                   from live left join live_miles m on m.id = live.id),
    'scenario', (select jsonb_build_object('runs', count(*), 'buses', count(distinct scn.vehicle), 'routes', count(distinct scn.route), 'riders', (select count(*) from tr_scenario_riders l where l.scenario = p_id),
                   'miles', sum(m.miles), 'miles_known_for', count(m.miles), 'longest_minutes', max(_tr_span_minutes(scn.times)))
                   from scn left join scn_miles m on m.id = scn.id),
    'riders_moved', (select moved from stage where campus is null),
    'riders_without_seat', (select stranded from stage where campus is null),
    'runs_new', (select count(*) from kinds where kind = 'New'), 'runs_changed', (select count(*) from kinds where kind = 'Changed'),
    'runs_closed', (select count(*) from kinds where kind = 'Closing'), 'runs_published', (select count(*) from kinds where kind = 'Published'),
    'miles_note', 'Miles are a built-in estimate: straight lines from stop to stop and to the campus, times the district''s factor. They are not road miles. A run is counted only when every one of its points is on file.',
    'minutes_note', 'Minutes run from the first stop to the last stop of a run, read from the stop times on file. The ride between the campus and the nearest stop is not counted.',
    'stages', (select coalesce(jsonb_agg(jsonb_build_object('campus', c.campus, 'campus_name', _tr_campus_name(c.campus),
                 'runs', c.waiting, 'runs_new', c.new_, 'runs_changed', c.changed, 'runs_closed', c.closed, 'runs_published', c.published,
                 'riders_moved', g.moved, 'riders_without_seat', g.stranded) order by _tr_campus_name(c.campus)), '[]')
                 from (select k.campus, count(*) filter (where k.kind <> 'Published') waiting, count(*) filter (where k.kind = 'New') new_, count(*) filter (where k.kind = 'Changed') changed,
                              count(*) filter (where k.kind = 'Closing') closed, count(*) filter (where k.kind = 'Published') published from kinds k group by 1) c join stage g on g.campus = c.campus))
    from tr_scenarios s where s.id = p_id);
end $$;
-- ------------------------------------------------------------------ stops and routes, the map and live buses, each run asked once
create or replace function tr_routes()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $$
  select jsonb_build_object('allowed', true, 'can_route', _tr_can('transportation.route.manage'),
    'sample', exists (select 1 from tr_stops where sample),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.name), '[]') from records c where c.kind = 'location' and _tr_campus_ok(c.id)),
    'vehicles', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'label', v.number || ', ' || v.kind || ', ' || v.capacity || ' seats') order by length(v.number), v.number), '[]') from tr_vehicles v where v.status <> 'Retired'),
    'drivers', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', p.full_name) order by p.full_name), '[]') from tr_drivers d join people p on p.id = d.person where d.status = 'Active'),
    'depots', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name) order by d.name), '[]') from tr_depots d where d.active),
    'tiers', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'morning_bell', to_char(t.morning_bell, 'HH24:MI'), 'afternoon_bell', to_char(t.afternoon_bell, 'HH24:MI'),
                'campuses', t.campuses, 'campus_names', (select coalesce(jsonb_agg(_tr_campus_name(c) order by _tr_campus_name(c)), '[]') from unnest(t.campuses) c), 'note', t.note,
                'bells_from', 'Entered by Transportation. Campus bell schedules are not in the system yet.') order by t.morning_bell nulls last, t.name), '[]') from tr_tiers t),
    'stops', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'description', s.description, 'lat', s.lat, 'lng', s.lng, 'active', s.active,
                'runs', coalesce(k.n, 0)) order by s.name), '[]')
                from tr_stops s left join (select rs.stop, count(*) n from tr_run_stops rs join tr_runs n on n.id = rs.run where n.active group by 1) k on k.stop = s.id),
    'routes', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'name', r.name, 'active', r.active, 'vehicle', r.vehicle, 'vehicle_number', v.number, 'seats', v.capacity,
                'driver', r.driver, 'driver_name', (select p.full_name from tr_drivers d join people p on p.id = d.person where d.id = r.driver), 'depot', r.depot, 'depot_name', (select name from tr_depots where id = r.depot),
                'runs', coalesce(q.runs, '[]'))
                order by r.active desc, length(r.name), r.name), '[]') from tr_routes r left join tr_vehicles v on v.id = r.vehicle
                left join (select n.route, jsonb_agg(jsonb_build_object('id', n.id, 'name', n.name, 'direction', n.direction, 'active', n.active, 'tier', n.tier, 'tier_name', tt.name,
                                    'campus', n.campus, 'campus_name', c.name, 'seats', v2.capacity, 'riders', coalesce(k.riders, 0), 'over', v2.capacity is not null and coalesce(k.riders, 0) > v2.capacity,
                                    'stops', coalesce(st.j, '[]')) order by (n.direction = 'To school') desc, n.name) as runs
                             from tr_runs n join tr_routes r2 on r2.id = n.route left join tr_vehicles v2 on v2.id = r2.vehicle left join tr_tiers tt on tt.id = n.tier
                             left join (select x.campus, _tr_campus_name(x.campus) as name from (select distinct campus from tr_runs) x) c on c.campus = n.campus
                             left join (select x.run, count(*)::int riders from tr_assignments x where x.ends_on is null group by 1) k on k.run = n.id
                             left join (select rs.run, jsonb_agg(jsonb_build_object('stop', rs.stop, 'name', t.name, 'at', to_char(rs.at, 'HH24:MI')) order by rs.seq) j
                                          from tr_run_stops rs join tr_stops t on t.id = rs.stop group by 1) st on st.run = n.id
                            group by n.route) q on q.route = r.id))
   where _tr_can('transportation.view')
$$;

create or replace function tr_map()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $$
  select jsonb_build_object('allowed', true, 'can_route', _tr_can('transportation.route.manage'),
    'tiles', _tr_tiles(),
    'sample', exists (select 1 from tr_stops where sample) or exists (select 1 from tr_depots where sample),
    'line_note', 'Lines run straight from stop to stop in the order the run makes them. They are not the road the bus takes, and they measure nothing.',
    'depots', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name, 'lat', d.lat, 'lng', d.lng) order by d.name), '[]') from tr_depots d where d.active and d.lat is not null),
    'stops', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'description', s.description, 'lat', s.lat, 'lng', s.lng,
                'boarding', coalesce(b.n, 0), 'runs', coalesce(k.n, 0)) order by s.name), '[]')
                from tr_stops s left join (select x.stop, count(*) n from tr_assignments x where x.ends_on is null group by 1) b on b.stop = s.id
                left join (select rs.stop, count(*) n from tr_run_stops rs join tr_runs n on n.id = rs.run where n.active group by 1) k on k.stop = s.id where s.active),
    'stops_without_point', (select count(*) from tr_stops s where s.active and s.lat is null),
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'name', n.name, 'route', r.name, 'direction', n.direction, 'campus_name', c.name,
                'stops', coalesce(k.stops, 0), 'unplaced', coalesce(k.unplaced, 0), 'line', coalesce(k.line, '[]')) order by length(r.name), r.name, (n.direction = 'To school') desc, n.name), '[]')
               from tr_runs n join tr_routes r on r.id = n.route
               left join (select x.campus, _tr_campus_name(x.campus) as name from (select distinct campus from tr_runs) x) c on c.campus = n.campus
               left join (select rs.run, count(*)::int as stops, (count(*) filter (where t.lat is null))::int as unplaced,
                                 jsonb_agg(jsonb_build_array(t.lng, t.lat) order by rs.seq) filter (where t.lat is not null) as line
                            from tr_run_stops rs join tr_stops t on t.id = rs.stop group by 1) k on k.run = n.id
              where n.active and r.active),
    'history', (select coalesce(jsonb_agg(h.j order by h.at desc), '[]')
                  from (select v.at, jsonb_build_object('id', v.id, 'label', v.label, 'at', v.at, 'by', _tr_person(v.person), 'what', case when v.stop is not null then 'stop' else 'run' end,
                                 'undone', v.undone_by is not null, 'can_undo', _tr_can('transportation.route.manage') and _tr_undo_refusal(v) is null) as j
                          from tr_versions v order by v.at desc limit 40) h))
   where _tr_can('transportation.view')
$$;

create or replace function tr_live(p_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare t timestamptz := coalesce(p_at, now()); d date := (coalesce(p_at, now()) at time zone _tr_tz())::date; mg boolean; out_ jsonb;
begin
  if not _tr_can('transportation.view') then return null; end if;
  mg := _tr_can('transportation.gps.manage');
  out_ := jsonb_build_object('allowed', true, 'provider', _tr_provider(), 'simulated', _tr_simulates(), 'at', t, 'day', d,
    'school_day', is_school_day(d, null), 'can_dispatch', _tr_can('transportation.dispatch'), 'can_manage', mg,
    'late_minutes', _tr_setting_num('transportation_late_minutes', 3, 60, 10),
    'runs', (select coalesce(jsonb_agg(q.j order by q.first_at, q.name), '[]') from (
        select r.name, (r.st ->> 'first')::timestamptz as first_at,
               jsonb_build_object('run', r.id, 'name', r.name, 'route', ro.name, 'bus', v.number, 'direction', r.direction, 'campus', r.campus_name,
                 'first', r.first_at::text, 'last', r.last_at::text) || (r.st - 'first' - 'last' - 'stops' - 'stops_done')
                 || jsonb_build_object('late', (select jsonb_build_object('minutes', l.minutes, 'simulated', l.simulated, 'acknowledged_by', _tr_person(l.acknowledged_by),
                                                  'note', l.note, 'cleared', l.cleared_at is not null and l.cleared_at <= t)
                                                  from tr_late_runs l where l.run = r.id and l.day = d and l.first_late_at <= t)) as j
          from (select n.id, n.name, n.route, n.direction, c.campus_name, x.first_at, x.last_at, _tr_run_state(n.id, d, t) as st
                  from (select k.campus, _tr_campus_name(k.campus) as campus_name from (select distinct campus from tr_runs where active) k where is_school_day(d, k.campus)) c
                  join tr_runs n on n.campus = c.campus and n.active
                  join (select rs.run, min(rs.at) as first_at, max(rs.at) as last_at from tr_run_stops rs where rs.at is not null group by rs.run) x on x.run = n.id
                offset 0) r   -- each run's state is worked out once
          join tr_routes ro on ro.id = r.route and ro.active join tr_vehicles v on v.id = ro.vehicle) q),
    'buses', (select coalesce(jsonb_agg(jsonb_build_object('vehicle', v.id, 'bus', v.number, 'lat', p.lat, 'lng', p.lng, 'at', p.at, 'speed_mph', p.speed_mph)
                order by v.number), '[]')
                from tr_vehicles v cross join lateral (select * from tr_positions p where p.vehicle = v.id and p.at <= t order by p.at desc limit 1) p
               where p.at > t - interval '10 minutes'),
    'units', case when mg then (select coalesce(jsonb_agg(jsonb_build_object('vehicle', v.id, 'bus', v.number, 'unit', u.unit) order by v.number), '[]')
                                  from tr_vehicles v left join tr_gps_units u on u.vehicle = v.id where v.status <> 'Retired') end,
    'connection', case when mg then (select jsonb_build_object('account', c.account, 'base_url', c.base_url, 'owner', _tr_person(c.owner), 'saved_at', c.saved_at,
                                              'last_pull_at', c.last_pull_at, 'last_error', c.last_error, 'positions_last', c.positions_last)
                                       from tr_gps_connections c where c.provider = 'zonar') end);
  return case when mg then out_ else out_ - 'units' - 'connection' end;   -- below Manager the keys are not there at all
end $$;
revoke all on function _tr_scenario_facts(uuid), _tr_paths_miles(uuid[], uuid), _tr_stage_riders(uuid) from public, anon, authenticated;

select _hand_functions_to_app();
