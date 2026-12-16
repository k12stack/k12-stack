-- 0243 Transportation Stack, phase 6: live buses (docs/work-orders/2026-12-12-transportation.md,
-- docs/design/transportation.md, rules 6 to 8).
--
-- Buses report where they are. A district's real feed comes from its GPS provider (Zonar is the first; the server
-- pulls it with a read-only account, supabase/functions/zonar-pull). In a demo district or a sandbox the simulator
-- drives the buses along their runs; a real district never has simulated buses. The same code reads both.
--
-- What holds, by construction:
--   * A reading is a bus, a time and a point. It is tied to a bus through the unit the district entered for it;
--     a reading from a unit nobody entered is counted and dropped. Readings are kept only the district's days.
--   * A stop is reached when the bus comes within the district's metres of it, at the time of that reading, ahead of
--     the furthest stop reached and no more than ten minutes before its time. A stop with no reading near it is
--     passed when the bus reaches a later stop, or the school (to school) or its depot (from school) at the end.
--     No time is claimed for a passed stop.
--   * A run is late when it is behind its stop times by the district's minutes, at the last stop it reached or at
--     a stop it is overdue for. Only while its bus is reporting: a bus not heard from in ten minutes shows no
--     signal, never late.
--   * Real lateness raises one event per run and day, with the run, the day and the minutes, and tells the head
--     of Transportation in the app. Families get one email only when the district turns that on, never from the
--     simulator, never in a visitor's sandbox, and the email names the bus and the minutes, not a stop or a child.
--   * The simulator's lateness is pretend: it is marked simulated, raises no event and tells no one.
--   * A parent sees their own child's stop, its time, the bus number and whether it is late. The bus's position
--     shows only while it is fresh and near the child's stop. Only a verified guardian with access to school
--     information, not on the campus's restricted list, with no order on file that limits pickup or possession
--     (or one still under review) or restricts contact, and where no other guardian's address is kept
--     confidential, sees the card. Each opening is logged as a disclosure. Counsel should confirm that rule.
--   * Zonar's password never reaches the database. The edge function keeps it encrypted, as connectors do.
-- Not here: ridership from card readers (Zonar Z Pass), speeds and idling, a driver's tablet, route replay.

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, null::int, x.n, o.id from organizations o,
  (values ('transportation.dispatch', 'Specialist', 'Transportation Specialist and above work the live buses: acknowledge a late run'),
          ('transportation.gps.manage', 'Manager', 'Transportation Manager and above tie buses to GPS units and set up the provider connection')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'transportation');

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options, min_value, max_value)
select o.id, x.k, x.v, x.b, 'Transportation', x.l, x.d, x.t, 'department:transportation', x.opt, x.lo, x.hi
  from organizations o,
  (values
    ('transportation_gps_provider', '"Simulator"'::jsonb, 'A district choice. Real GPS feeds are the district''s own.', 'Where bus positions come from',
     'Simulator drives the buses along their runs, for a demo or before a feed is connected. Zonar reads the district''s own Zonar account. Nothing real is shown until this says Zonar and a Manager connects the account.',
     'text', '["Simulator","Zonar"]'::jsonb, null::numeric, null::numeric),
    ('transportation_late_minutes', '10'::jsonb, 'A district choice. No law sets it.', 'Minutes behind before a run is late',
     'A run is late when its bus is this many minutes behind a stop''s time. From 3 to 60.', 'number', null, 3, 60),
    ('transportation_arrive_meters', '150'::jsonb, 'A district choice. GPS is good to a few metres; stops differ.', 'Metres from a stop that count as reaching it',
     'A bus that reports within this many metres of a stop has reached it. From 50 to 500.', 'number', null, 50, 500),
    ('transportation_parent_bus_meters', '800'::jsonb, 'A district choice (decision T6): parents see the bus only near their own stop.', 'Metres from a stop before a parent sees the bus',
     'A parent sees where the bus is only while it is this close to their child''s stop. From 100 to 3000.', 'number', null, 100, 3000),
    ('transportation_family_late_email', 'false'::jsonb, 'A district choice. Off until the district decides to send it.', 'Email families when a bus runs late',
     'When on, the parents of riders whose stop the late bus has not reached get one email per run and day, naming the bus and the minutes. Never from the simulator.', 'boolean', null, null, null),
    ('transportation_position_days', '30'::jsonb, 'A district choice: the shortest that serves questions about a run.', 'Days bus positions are kept',
     'Bus positions older than this are removed. Stop times reached and late runs are kept with the run. From 1 to 365.', 'number', null, 1, 365)
  ) x(k, v, b, l, d, t, opt, lo, hi)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('transportation.run_late', 'transportation', 'A bus is running late', false, '{inapp}', 'Bus {bus} is late', 'Bus {bus} on {run} is {minutes} minutes late.', '#/transportation/map')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ tables
create table tr_gps_units (
  id uuid primary key default gen_random_uuid(), vehicle uuid not null references tr_vehicles(id) on delete cascade,
  provider text not null default 'zonar' check (provider in ('zonar')),
  unit text not null check (length(trim(unit)) between 1 and 60),   -- the provider's name for the device on the bus
  set_by uuid references people(id), set_at timestamptz not null default now()
);
create table tr_positions (
  id uuid primary key default gen_random_uuid(), vehicle uuid not null references tr_vehicles(id) on delete cascade,
  at timestamptz not null, lat numeric(9,6) not null, lng numeric(9,6) not null,
  speed_mph numeric(5,1), heading int, source text not null check (source in ('simulator', 'zonar'))
);
create table tr_stop_visits (
  id uuid primary key default gen_random_uuid(), run_stop uuid not null references tr_run_stops(id) on delete cascade, day date not null,
  reached_at timestamptz,                                          -- null: passed, seen only at a later stop
  passed boolean not null default false, source text not null check (source in ('simulator', 'zonar')),
  passed_at timestamptz,                                           -- when the reading that passed it came, so a look back is true to then
  check ((reached_at is null) = passed), check (passed = (passed_at is not null))
);
create table tr_late_runs (
  id uuid primary key default gen_random_uuid(), run uuid not null references tr_runs(id) on delete cascade, day date not null,
  minutes int not null, first_late_at timestamptz not null, last_at timestamptz not null, cleared_at timestamptz,
  simulated boolean not null default false, event bigint references events(id), families_emailed int not null default 0,
  acknowledged_by uuid references people(id), acknowledged_at timestamptz, note text
);
create table tr_gps_connections (
  id uuid primary key default gen_random_uuid(), provider text not null default 'zonar' check (provider in ('zonar')),
  account text not null, base_url text not null,
  owner uuid not null references people(id),                       -- whose saved sign-in the puller uses (kept encrypted by the edge function)
  saved_at timestamptz not null default now(), last_pull_at timestamptz, last_error text, positions_last int
);
select _org_table(t) from unnest(array['tr_gps_units', 'tr_positions', 'tr_stop_visits', 'tr_late_runs', 'tr_gps_connections']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['tr_stop_visits', 'tr_late_runs']::regclass[]) t;
create unique index tr_gps_units_vehicle on tr_gps_units (vehicle);
create unique index tr_gps_units_unit on tr_gps_units (org_id, provider, lower(unit));
create index tr_positions_vehicle_at on tr_positions (vehicle, at desc);
create index on tr_positions (org_id, at);
create unique index tr_stop_visits_day on tr_stop_visits (run_stop, day);
create unique index tr_late_runs_day on tr_late_runs (run, day);
create unique index tr_gps_connections_provider on tr_gps_connections (org_id, provider);
revoke select on tr_gps_units, tr_positions, tr_stop_visits, tr_late_runs, tr_gps_connections from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _tr_tz() returns text language sql stable security definer set search_path = public as $$
  select coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago')
$$;
create or replace function _tr_meters(p_lat1 numeric, p_lng1 numeric, p_lat2 numeric, p_lng2 numeric) returns numeric language sql immutable set search_path = public as $$
  select _tr_miles(p_lat1, p_lng1, p_lat2, p_lng2) * 1609.344
$$;
create or replace function _tr_provider() returns text language sql stable security definer set search_path = public as $$
  select case when _setting('transportation_gps_provider') #>> '{}' = 'Zonar' then 'Zonar' else 'Simulator' end
$$;
-- The simulator drives only a demo district or a sandbox copy of one. A real district never has made-up buses,
-- so no parent or office screen there can show one, whatever the provider setting says.
create or replace function _tr_simulates() returns boolean language sql stable security definer set search_path = public as $$
  select _tr_provider() = 'Simulator' and coalesce((select kind from organizations where id = current_org()), 'district') in ('demo', 'sandbox')
$$;
-- A planned stop time on a day, in the district's time zone.
create or replace function _tr_at(p_day date, p_at time) returns timestamptz language sql stable security definer set search_path = public as $$
  select (p_day + p_at) at time zone _tr_tz()
$$;
create or replace function _tr_clock(p timestamptz) returns text language sql stable security definer set search_path = public as $$
  select to_char(p at time zone _tr_tz(), 'HH24:MI')
$$;

-- The simulator runs one run a day twelve minutes late, so a demo always has one to show. Which one changes each day.
create or replace function _tr_sim_delay(p_run uuid, p_day date) returns int language sql stable security definer set search_path = public as $$
  select case when p_run = (select r.id from tr_runs r join tr_routes ro on ro.id = r.route
                             where r.active and ro.active and ro.vehicle is not null
                               and (select count(*) from tr_run_stops rs where rs.run = r.id and rs.at is not null) >= 2
                             order by md5(r.id::text || p_day::text) limit 1) then 12 else 0 end
$$;

-- Where a run stands at a moment, from the readings up to that moment. Looking back gives what was known then.
create or replace function _tr_run_state(p_run uuid, p_day date, p_at timestamptz) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare veh uuid; first_p timestamptz; last_p timestamptz; n int; n_done int; delay numeric; overdue numeric;
        seen timestamptz; mins int; st text; late_m int := _tr_setting_num('transportation_late_minutes', 3, 60, 10)::int;
begin
  select ro.vehicle into veh from tr_runs r join tr_routes ro on ro.id = r.route where r.id = p_run;
  with s as (select rs.seq, _tr_at(p_day, rs.at) as planned, v.reached_at, coalesce(v.passed and v.passed_at <= p_at, false) as skipped
               from tr_run_stops rs left join tr_stop_visits v on v.run_stop = rs.id and v.day = p_day
              where rs.run = p_run and rs.at is not null),
       e as (select s.seq, s.planned, s.reached_at, coalesce(s.reached_at <= p_at, false) as got, s.skipped from s)
  select min(planned), max(planned), count(*), count(*) filter (where got or skipped),
         (select extract(epoch from e2.reached_at - e2.planned) / 60 from e e2 where e2.got order by e2.seq desc limit 1),
         (select extract(epoch from p_at - e3.planned) / 60 from e e3 where not e3.got and not e3.skipped order by e3.seq limit 1)
    into first_p, last_p, n, n_done, delay, overdue from e;
  if coalesce(n, 0) = 0 then return jsonb_build_object('state', 'No stop times'); end if;
  select max(p.at) into seen from tr_positions p where p.vehicle = veh and p.at <= p_at and p.at > p_at - interval '1 day';
  if n_done = n then st := 'Done';
  elsif p_at < first_p - interval '15 minutes' then st := 'Not started';
  elsif p_at > last_p + interval '60 minutes' then st := 'Not finished';
  elsif seen is null or seen < p_at - interval '10 minutes' then st := 'No signal';
  else
    mins := floor(greatest(0, coalesce(delay, 0), coalesce(overdue, 0)))::int;
    st := case when mins >= late_m then 'Late' else 'On time' end;
  end if;
  return jsonb_build_object('state', st, 'minutes_late', case when st in ('Late', 'On time') then mins end, 'last_seen', seen,
                            'stops', n, 'stops_done', n_done, 'first', first_p, 'last', last_p);
end $$;

-- After a reading: is the run late now? The first time on a run and day, a real feed tells people; the simulator does not.
create or replace function _tr_check_late(p_run uuid, p_day date, p_at timestamptz, p_simulated boolean) returns void
language plpgsql security definer set search_path = public as $$
declare s jsonb := _tr_run_state(p_run, p_day, p_at); lr tr_late_runs; ev bigint; head uuid; bus text; rname text; mins int; n int := 0; g record; studs uuid[];
begin
  select * into lr from tr_late_runs where run = p_run and day = p_day for update;
  if s ->> 'state' <> 'Late' then
    if lr.id is not null and lr.cleared_at is null and s ->> 'state' in ('On time', 'Done') then
      update tr_late_runs set cleared_at = p_at where id = lr.id;
    end if;
    return;
  end if;
  mins := (s ->> 'minutes_late')::int;
  if lr.id is not null then
    update tr_late_runs set minutes = mins, last_at = greatest(last_at, p_at), cleared_at = null where id = lr.id;
    return;
  end if;
  insert into tr_late_runs (run, day, minutes, first_late_at, last_at, simulated) values (p_run, p_day, mins, p_at, p_at, p_simulated) returning * into lr;
  if p_simulated then return; end if;
  select v.number, r.name into bus, rname from tr_runs r join tr_routes ro on ro.id = r.route join tr_vehicles v on v.id = ro.vehicle where r.id = p_run;
  ev := _publish('transportation.run.late', jsonb_build_object('run', p_run, 'day', p_day, 'minutes', mins), null);
  select head_person into head from org_units where id = 'transportation';
  if head is not null then
    perform notify(head, 'transportation.run_late', jsonb_build_object('bus', bus, 'run', rname, 'minutes', mins), ev);
  end if;
  if coalesce((_setting('transportation_family_late_email') #>> '{}')::boolean, false)
     and coalesce((select kind from organizations where id = current_org()), 'sandbox') <> 'sandbox' then
    -- Parents of riders on this run whose stop the bus has not reached or passed. Student Records' rules decide who,
    -- and only a parent who may see that child's bus card is told: an order or a confidential address keeps the email back too.
    select coalesce(array_agg(distinct rd.student), '{}') into studs from tr_assignments x join tr_riders rd on rd.id = x.rider
      join tr_run_stops rs on rs.run = x.run and rs.stop = x.stop
      left join tr_stop_visits v on v.run_stop = rs.id and v.day = p_day
     where x.run = p_run and x.starts_on <= p_day and (x.ends_on is null or x.ends_on >= p_day) and v.id is null;
    for g in
      select distinct a.person, a.channel_hints ->> 'email' as email, a.channel_hints ->> 'name' as name
        from student_guardians_audience(jsonb_build_object('students', to_jsonb(studs))) a
       where exists (select 1 from unnest(studs) st where coalesce((_tr_family_bus(st, a.person, p_at) ->> 'allowed')::boolean, false))
    loop
      if _queue_email('transportation_late', null, g.email, g.name, 'Bus ' || bus || ' is running late',
           'Bus ' || bus || ' is running about ' || mins || ' minutes late. It last reported at ' || to_char(p_at at time zone _tr_tz(), 'FMHH12:MI AM') || '.'
           || E'\n\nYour child''s card in the family portal shows the bus as it comes close.') is not null then
        n := n + 1;
      end if;
    end loop;
  end if;
  update tr_late_runs set event = ev, families_emailed = n where id = lr.id;
end $$;

-- One reading of one bus. Marks the stops it reached, then checks the bus's runs that day.
create or replace function _tr_take(p_vehicle uuid, p_at timestamptz, p_lat numeric, p_lng numeric, p_speed numeric, p_heading int, p_source text) returns void
language plpgsql security definer set search_path = public as $$
declare d date := (p_at at time zone _tr_tz())::date; arrive numeric := _tr_setting_num('transportation_arrive_meters', 50, 500, 150); r record; top int;
        el numeric; eg numeric;
begin
  insert into tr_positions (vehicle, at, lat, lng, speed_mph, heading, source) values (p_vehicle, p_at, p_lat, p_lng, p_speed, p_heading, p_source);
  for r in select x.id, x.direction, x.campus, coalesce(dp.lat, vd.lat) as dlat, coalesce(dp.lng, vd.lng) as dlng
             from tr_runs x join tr_routes ro on ro.id = x.route join tr_vehicles v on v.id = ro.vehicle
             left join tr_depots dp on dp.id = ro.depot left join tr_depots vd on vd.id = v.depot
            where ro.vehicle = p_vehicle and x.active and ro.active
              and exists (select 1 from tr_run_stops rs where rs.run = x.id and rs.at is not null
                           group by rs.run having p_at between min(_tr_at(d, rs.at)) - interval '15 minutes' and max(_tr_at(d, rs.at)) + interval '60 minutes')
  loop
    -- The furthest stop already reached. A stop counts as reached only ahead of it, and no more than ten minutes
    -- before its time: a bus that drives by a later stop on its way to the first has not served it.
    select max(rs.seq) into top from tr_run_stops rs join tr_stop_visits v on v.run_stop = rs.id and v.day = d where rs.run = r.id and v.reached_at is not null;
    insert into tr_stop_visits (run_stop, day, reached_at, passed, source)
      select rs.id, d, p_at, false, p_source from tr_run_stops rs join tr_stops s on s.id = rs.stop
       where rs.run = r.id and rs.at is not null and s.lat is not null and rs.seq > coalesce(top, 0)
         and p_at >= _tr_at(d, rs.at) - interval '10 minutes' and _tr_meters(s.lat, s.lng, p_lat, p_lng) <= arrive
    on conflict (run_stop, day) do nothing;
    select max(rs.seq) into top from tr_run_stops rs join tr_stop_visits v on v.run_stop = rs.id and v.day = d where rs.run = r.id and v.reached_at is not null;
    if top is not null then
      -- The end of the run: the school for a run to school, the depot for one from school. A bus there has passed every stop left.
      if r.direction = 'To school' then select cp.lat, cp.lng into el, eg from _tr_campus_point(r.campus) cp;
      else el := r.dlat; eg := r.dlng; end if;
      if el is not null and _tr_meters(el, eg, p_lat, p_lng) <= arrive then
        top := (select max(rs.seq) + 1 from tr_run_stops rs where rs.run = r.id);
      end if;
      insert into tr_stop_visits (run_stop, day, reached_at, passed, passed_at, source)
        select rs.id, d, null, true, p_at, p_source from tr_run_stops rs where rs.run = r.id and rs.seq < top and rs.at is not null
      on conflict (run_stop, day) do nothing;
    end if;
    perform _tr_check_late(r.id, d, p_at, p_source = 'simulator');
  end loop;
end $$;

-- The simulator: moves every bus with a run along it, from the last time it reported up to p_at. Each bus waits at
-- its depot fifteen minutes before its first stop, reaches each stop at the stop's time (or twelve minutes after,
-- on the day's late run), and reports every two minutes between. It is never shown as near a stop before it gets there.
-- Readings older than the district's days are deleted, by the simulator and at every provider pull.
create or replace function _tr_purge_positions() returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  delete from tr_positions where at < now() - make_interval(days => _tr_setting_num('transportation_position_days', 1, 365, 30)::int);
  get diagnostics n = row_count;
  return n;
end $$;
create or replace function _tr_simulate(p_at timestamptz) returns jsonb language plpgsql security definer set search_path = public as $$
declare tz text := _tr_tz(); d date := (p_at at time zone _tr_tz())::date; day_start timestamptz := (((p_at at time zone _tr_tz())::date)::timestamp) at time zone _tr_tz();
        arrive numeric := _tr_setting_num('transportation_arrive_meters', 50, 500, 150); r record; prevs jsonb := '{}'; prev timestamptz;
        ts timestamptz[]; la numeric[]; lg numeric[]; isstop boolean[]; st_t timestamptz[]; st_la numeric[]; st_ln numeric[]; first_p timestamptz;
        dl int; lo timestamptz; hi timestamptz; g timestamptz; ct timestamptz[]; ck int[]; c record; last_t timestamptz; i int; f numeric;
        x numeric; y numeric; taken int := 0;
begin
  if not _tr_simulates() then return jsonb_build_object('positions', 0); end if;
  perform _tr_purge_positions();
  for r in select x0.id as run, ro.vehicle, coalesce(dp.lat, vd.lat) as dlat, coalesce(dp.lng, vd.lng) as dlng,
                  (select min(_tr_at(d, rs.at)) from tr_run_stops rs where rs.run = x0.id and rs.at is not null) as first_at
             from tr_runs x0 join tr_routes ro on ro.id = x0.route join tr_vehicles v on v.id = ro.vehicle
             left join tr_depots dp on dp.id = ro.depot left join tr_depots vd on vd.id = v.depot
            where x0.active and ro.active and v.status = 'In service' and is_school_day(d, x0.campus)
            order by 5 nulls last
  loop
    continue when r.first_at is null;
    if not prevs ? r.vehicle::text then
      select max(p.at) into prev from tr_positions p where p.vehicle = r.vehicle and p.at >= day_start and p.at <= p_at;
      prevs := prevs || jsonb_build_object(r.vehicle::text, coalesce(prev, '-infinity'::timestamptz));
    end if;
    prev := (prevs ->> r.vehicle::text)::timestamptz;
    dl := _tr_sim_delay(r.run, d);
    select array_agg(_tr_at(d, rs.at) + make_interval(mins => dl) order by rs.seq), array_agg(s.lat order by rs.seq), array_agg(s.lng order by rs.seq)
      into st_t, st_la, st_ln
      from tr_run_stops rs join tr_stops s on s.id = rs.stop where rs.run = r.run and rs.at is not null and s.lat is not null;
    continue when st_t is null;
    first_p := r.first_at;
    -- The path: depot (or the first stop) from fifteen minutes before the first stop's time, waiting there while late.
    ts := array[first_p - interval '15 minutes']; la := array[coalesce(r.dlat, st_la[1])]; lg := array[coalesce(r.dlng, st_ln[1])]; isstop := array[false];
    if dl > 0 then
      ts := ts || (st_t[1] - interval '15 minutes'); la := la || coalesce(r.dlat, st_la[1]); lg := lg || coalesce(r.dlng, st_ln[1]); isstop := isstop || false;
    end if;
    ts := ts || st_t; la := la || st_la; lg := lg || st_ln; isstop := isstop || array_fill(true, array[array_length(st_t, 1)]);
    lo := ts[1]; hi := ts[array_length(ts, 1)];
    continue when p_at < lo or prev >= hi;
    -- What to report: each stop at its time, every two minutes between, and now.
    ct := '{}'; ck := '{}';
    for i in 1 .. array_length(ts, 1) loop
      if isstop[i] and ts[i] > prev and ts[i] <= p_at then ct := ct || ts[i]; ck := ck || 0; end if;
    end loop;
    g := lo;
    while g <= least(hi, p_at) loop
      if g > prev then ct := ct || g; ck := ck || 1; end if;
      g := g + interval '2 minutes';
    end loop;
    if p_at > prev and p_at <= hi then ct := ct || p_at; ck := ck || 1; end if;
    last_t := null;
    for c in select u.t, u.k from unnest(ct, ck) u(t, k) order by u.t, u.k loop
      continue when c.t = last_t;
      i := 1;
      while i < array_length(ts, 1) and ts[i + 1] <= c.t loop i := i + 1; end loop;
      if c.k = 0 or i = array_length(ts, 1) then
        x := la[i]; y := lg[i];
        if c.k = 0 then select st_la[j], st_ln[j] into x, y from generate_subscripts(st_t, 1) j where st_t[j] = c.t limit 1; end if;
      else
        f := case when ts[i + 1] > ts[i] then extract(epoch from c.t - ts[i]) / extract(epoch from ts[i + 1] - ts[i]) else 0 end;
        x := round(la[i] + (la[i + 1] - la[i]) * f, 6); y := round(lg[i] + (lg[i + 1] - lg[i]) * f, 6);
        -- Never near the next stop before its time: a reading there would mark it reached early.
        continue when isstop[i + 1] and _tr_meters(x, y, la[i + 1], lg[i + 1]) <= arrive * 1.2;
      end if;
      perform _tr_take(r.vehicle, c.t, x, y, null, null, 'simulator');
      taken := taken + 1; last_t := c.t;
    end loop;
  end loop;
  return jsonb_build_object('positions', taken);
end $$;

-- ------------------------------------------------------------------ the provider's door (service role only)
-- The edge function has read the district's feed. It passes the district and the readings: unit, at, lat, lng,
-- and speed and heading where the feed has them.
create or replace function tr_record_positions(p_org uuid, p_source text, p_rows jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare x jsonb; veh uuid; at_ timestamptz; lat numeric; lng numeric; ok int := 0; unknown int := 0; bad int := 0;
        keep int := _tr_setting_num('transportation_position_days', 1, 365, 30)::int; rows_ jsonb := '[]';
begin
  perform set_config('k12.org', p_org::text, true);
  if p_source is distinct from 'zonar' or jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 5000 then
    return jsonb_build_object('error', 'Readings come as a list of at most 5000, from a known provider.');
  end if;
  perform _tr_purge_positions();
  for x in select v from jsonb_array_elements(p_rows) v loop
    veh := null; at_ := null;
    if jsonb_typeof(x) = 'object' and jsonb_typeof(x -> 'unit') in ('string', 'number') then
      select u.vehicle into veh from tr_gps_units u where u.provider = p_source and lower(u.unit) = lower(trim(x ->> 'unit'));
    end if;
    if veh is null then unknown := unknown + 1; continue; end if;
    begin
      if jsonb_typeof(x -> 'at') = 'string' and x ->> 'at' ~ '^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}' then at_ := (x ->> 'at')::timestamptz; end if;
    exception when others then at_ := null;
    end;
    lat := _tr_json_num(x -> 'lat', -90, 90); lng := _tr_json_num(x -> 'lng', -180, 180);
    if at_ is null or lat is null or lng is null or at_ > now() + interval '10 minutes' or at_ < now() - make_interval(days => keep) then
      bad := bad + 1; continue;
    end if;
    rows_ := rows_ || jsonb_build_object('v', veh, 'at', at_, 'lat', round(lat, 6), 'lng', round(lng, 6),
               'speed', _tr_json_num(x -> 'speed_mph', 0, 150), 'heading', _tr_json_int(x -> 'heading', 0, 359));
  end loop;
  for x in select v from jsonb_array_elements(rows_) v order by (v ->> 'at')::timestamptz loop
    continue when exists (select 1 from tr_positions p where p.vehicle = (x ->> 'v')::uuid and p.at = (x ->> 'at')::timestamptz);   -- the same reading twice
    perform _tr_take((x ->> 'v')::uuid, (x ->> 'at')::timestamptz, (x ->> 'lat')::numeric, (x ->> 'lng')::numeric,
                     (x ->> 'speed')::numeric, (x ->> 'heading')::int, p_source);
    ok := ok + 1;
  end loop;
  return jsonb_build_object('taken', ok, 'unknown', unknown, 'refused', bad);
end $$;

-- Which districts the puller reads, where, and whose saved sign-in to use. Never a password.
create or replace function tr_gps_due() returns jsonb language plpgsql security definer set search_path = public as $$
declare o record; out_ jsonb := '[]'; c tr_gps_connections;
begin
  for o in select id from organizations where kind <> 'sandbox' order by id loop
    perform set_config('k12.org', o.id::text, true);
    continue when _tr_provider() <> 'Zonar';
    select * into c from tr_gps_connections where provider = 'zonar';
    continue when c.id is null;
    out_ := out_ || jsonb_build_object('org', o.id, 'provider', 'zonar', 'account', c.account, 'base_url', c.base_url, 'owner', c.owner);
  end loop;
  return out_;
end $$;

create or replace function tr_gps_pulled(p_org uuid, p_provider text, p_error text default null, p_positions int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  update tr_gps_connections set last_pull_at = now(), positions_last = p_positions,
         last_error = nullif(left(regexp_replace(coalesce(p_error, ''), '[[:cntrl:]]+', ' ', 'g'), 300), '')
   where provider = p_provider;
  return jsonb_build_object('ok', found);
end $$;

-- ------------------------------------------------------------------ the office: reads and writes
create or replace function tr_simulate_now() returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.view', 'transportation');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if _tr_provider() <> 'Simulator' then
    return refuse('transportation.view', 'The district reads its buses from its GPS provider, so there are no simulated buses to move.');
  end if;
  if not _tr_simulates() then
    return refuse('transportation.view', 'The simulator drives only the demo district. Connect the district''s GPS provider to see its buses.');
  end if;
  return a || _tr_simulate(now());
end $$;

create or replace function tr_live(p_at timestamptz default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare t timestamptz := coalesce(p_at, now()); d date := (coalesce(p_at, now()) at time zone _tr_tz())::date; mg boolean; out_ jsonb;
begin
  if not _tr_can('transportation.view') then return null; end if;
  mg := _tr_can('transportation.gps.manage');
  out_ := jsonb_build_object('allowed', true, 'provider', _tr_provider(), 'simulated', _tr_simulates(), 'at', t, 'day', d,
    'school_day', is_school_day(d, null), 'can_dispatch', _tr_can('transportation.dispatch'), 'can_manage', mg,
    'late_minutes', _tr_setting_num('transportation_late_minutes', 3, 60, 10),
    'runs', (select coalesce(jsonb_agg(q.j order by q.first_at, q.name), '[]') from (
        select r.name, (_tr_run_state(r.id, d, t) ->> 'first')::timestamptz as first_at,
               jsonb_build_object('run', r.id, 'name', r.name, 'route', ro.name, 'bus', v.number, 'direction', r.direction, 'campus', _tr_campus_name(r.campus),
                 'first', min(rs.at)::text, 'last', max(rs.at)::text) || (_tr_run_state(r.id, d, t) - 'first' - 'last' - 'stops' - 'stops_done')
                 || jsonb_build_object('late', (select jsonb_build_object('minutes', l.minutes, 'simulated', l.simulated, 'acknowledged_by', _tr_person(l.acknowledged_by),
                                                  'note', l.note, 'cleared', l.cleared_at is not null and l.cleared_at <= t)
                                                  from tr_late_runs l where l.run = r.id and l.day = d and l.first_late_at <= t)) as j
          from tr_runs r join tr_routes ro on ro.id = r.route join tr_vehicles v on v.id = ro.vehicle
          join tr_run_stops rs on rs.run = r.id and rs.at is not null
         where r.active and ro.active and is_school_day(d, r.campus)
         group by r.id, r.name, ro.name, v.number, r.direction, r.campus) q),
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

-- Planned against actual for one run on one day.
create or replace function tr_run_actual(p_run uuid, p_day date) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not _tr_can('transportation.view') then return null; end if;
  if not exists (select 1 from tr_runs where id = p_run) then return null; end if;
  return (select jsonb_build_object('allowed', true, 'run', r.id, 'name', r.name, 'route', ro.name, 'bus', v.number, 'day', p_day,
            'stops', (select coalesce(jsonb_agg(jsonb_build_object('seq', rs.seq, 'stop', s.name, 'planned', to_char(rs.at, 'HH24:MI'),
                         'reached', case when vi.reached_at is not null then _tr_clock(vi.reached_at) end,
                         'state', case when vi.reached_at is not null then 'Reached' when vi.passed then 'Passed' else 'Not yet' end,
                         'minutes_off', case when vi.reached_at is not null then round(extract(epoch from vi.reached_at - _tr_at(p_day, rs.at)) / 60)::int end)
                         order by rs.seq), '[]')
                        from tr_run_stops rs join tr_stops s on s.id = rs.stop
                        left join tr_stop_visits vi on vi.run_stop = rs.id and vi.day = p_day
                       where rs.run = r.id and rs.at is not null),
            'late', (select jsonb_build_object('minutes', l.minutes, 'simulated', l.simulated, 'first_late_at', l.first_late_at, 'acknowledged_by', _tr_person(l.acknowledged_by), 'note', l.note)
                       from tr_late_runs l where l.run = r.id and l.day = p_day))
            from tr_runs r join tr_routes ro on ro.id = r.route left join tr_vehicles v on v.id = ro.vehicle where r.id = p_run);
end $$;

create or replace function tr_acknowledge_late(p_run uuid, p_day date, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.dispatch', 'transportation'); n text := nullif(trim(coalesce(p_note, '')), '');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(n) > 500 then return refuse('transportation.dispatch', 'Keep the note under 500 characters.'); end if;
  update tr_late_runs set acknowledged_by = current_person_id(), acknowledged_at = now(), note = n where run = p_run and day = p_day;
  if not found then return refuse('transportation.dispatch', 'That run was not late that day.'); end if;
  return a || jsonb_build_object('run', p_run, 'day', p_day);
end $$;

create or replace function tr_set_gps_unit(p_vehicle uuid, p_unit text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.gps.manage', 'transportation'); u text := nullif(trim(coalesce(p_unit, '')), '');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from tr_vehicles where id = p_vehicle) then return refuse('transportation.gps.manage', 'No such bus.'); end if;
  if u is null then
    delete from tr_gps_units where vehicle = p_vehicle;
    return a || jsonb_build_object('vehicle', p_vehicle, 'unit', null);
  end if;
  if length(u) > 60 or u ~ '[[:cntrl:]]' then return refuse('transportation.gps.manage', 'A unit is the provider''s short name for the device, under 60 characters.'); end if;
  if exists (select 1 from tr_gps_units where provider = 'zonar' and lower(unit) = lower(u) and vehicle <> p_vehicle) then
    return refuse('transportation.gps.manage', 'That unit is already tied to another bus. One unit reports for one bus.');
  end if;
  insert into tr_gps_units (vehicle, provider, unit, set_by) values (p_vehicle, 'zonar', u, current_person_id())
  on conflict (vehicle) do update set unit = excluded.unit, provider = excluded.provider, set_by = excluded.set_by, set_at = now();
  return a || jsonb_build_object('vehicle', p_vehicle, 'unit', u);
end $$;

-- The Zonar account and its address. The password goes to the edge function, which keeps it encrypted; this never sees it.
create or replace function tr_gps_connection_save(p_account text, p_base_url text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.gps.manage', 'transportation'); acct text := trim(coalesce(p_account, '')); u text := trim(coalesce(p_base_url, ''));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(acct) not between 1 and 80 or acct ~ '[[:cntrl:][:space:]]' then
    return refuse('transportation.gps.manage', 'Enter the Zonar account code, as Zonar gave it, with no spaces.');
  end if;
  if u !~ '^https://([a-z0-9-]+\.)+zonarsystems\.net(/[A-Za-z0-9._~/-]*)?$' then
    return refuse('transportation.gps.manage', 'The address must start with https:// and be on Zonar''s own domain, zonarsystems.net, with nothing after a question mark.');
  end if;
  insert into tr_gps_connections (provider, account, base_url, owner) values ('zonar', acct, u, current_person_id())
  on conflict (org_id, provider) do update set account = excluded.account, base_url = excluded.base_url, owner = excluded.owner, saved_at = now(), last_error = null;
  return a || jsonb_build_object('account', acct, 'base_url', u);
end $$;

-- ------------------------------------------------------------------ the parent's card
-- What one guardian may see of one student's bus at a moment. Student Records' rules decide who; an order on file
-- about pickup or possession, reviewed or not, hides the card until the campus clears it.
create or replace function _tr_family_bus(p_student uuid, p_guardian uuid, p_at timestamptz) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare sg student_guardians; g guardians; d date := (p_at at time zone _tr_tz())::date; near_m numeric := _tr_setting_num('transportation_parent_bus_meters', 100, 3000, 800);
        no_ jsonb := jsonb_build_object('allowed', false, 'reason', 'Bus information for this student is not available to you. The campus office can help.');
begin
  select * into sg from student_guardians where student = p_student and guardian = p_guardian and active;
  select * into g from guardians where id = p_guardian;
  if sg.id is null or not sg.identity_verified or g.id is null then return no_; end if;
  if not coalesce((_parent_permissions(p_student, p_guardian) -> 'permissions' -> 'receive_information' ->> 'access')::boolean, false) then return no_; end if;
  if exists (select 1 from student_restricted_contacts c where c.student = p_student and c.active and lower(c.email) = lower(coalesce(g.email, ''))) then return no_; end if;
  if exists (select 1 from court_orders o join court_order_effects e on e.court_order = o.id
              where o.student = p_student and o.review_status <> 'superseded' and (o.expiration_date is null or o.expiration_date >= d)
                and e.guardian = p_guardian
                and ((e.permission in ('physical_possession', 'authorized_pickup')
                      and (e.effect in ('deny', 'limit', 'unclear') or o.review_status in ('uploaded', 'under_review', 'ambiguous')))
                     or (e.permission = 'contact_restrictions' and e.effect <> 'no_change'))) then
    return no_;
  end if;
  -- Where the campus keeps another guardian's address confidential, the stop could lead to that home: no card.
  if exists (select 1 from student_guardians o where o.student = p_student and o.active and o.address_confidential and o.guardian <> p_guardian) then
    return no_;
  end if;
  return jsonb_build_object('allowed', true, 'day', d, 'rides', (select coalesce(jsonb_agg(q.j order by q.at), '[]') from (
    select rs.at, jsonb_build_object('direction', x.direction, 'stop', s.name, 'stop_lat', s.lat, 'stop_lng', s.lng, 'time', to_char(rs.at, 'FMHH12:MI AM'),
             'bus', v.number, 'state', st.j ->> 'state', 'minutes_late', (st.j ->> 'minutes_late')::int,
             'reached', case when vi.reached_at is not null and vi.reached_at <= p_at then _tr_clock(vi.reached_at) end,
             'near', case when p.at is not null and _tr_meters(p.lat, p.lng, s.lat, s.lng) <= near_m then jsonb_build_object('lat', p.lat, 'lng', p.lng, 'at', p.at) end,
             'near_note', case when p.at is null then 'No recent position from the bus.'
                               when _tr_meters(p.lat, p.lng, s.lat, s.lng) > near_m then 'The bus is not near your stop right now.' end) as j
      from tr_riders rd join tr_assignments x on x.rider = rd.id and x.starts_on <= d and (x.ends_on is null or x.ends_on >= d)
      join tr_runs r on r.id = x.run and r.active join tr_routes ro on ro.id = r.route
      join tr_run_stops rs on rs.run = r.id and rs.stop = x.stop join tr_stops s on s.id = x.stop
      left join tr_vehicles v on v.id = ro.vehicle
      left join tr_stop_visits vi on vi.run_stop = rs.id and vi.day = d
      cross join lateral (select _tr_run_state(r.id, d, p_at) as j) st
      left join lateral (select pp.at, pp.lat, pp.lng from tr_positions pp where pp.vehicle = ro.vehicle and pp.at <= p_at and pp.at > p_at - interval '10 minutes'
                          order by pp.at desc limit 1) p on true
     where rd.student = p_student and rs.at is not null) q));
end $$;

-- Each opening is a disclosure from the student's record, logged as the rest of the portal is.
create or replace function tr_family_bus(p_student uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_guardian_id(); out_ jsonb;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to the parent portal.'); end if;
  out_ := _tr_family_bus(p_student, me, now());
  if (out_ ->> 'allowed')::boolean then
    insert into disclosure_log (student, guardian, area, basis) values (p_student, me, 'transportation', 'parent rights');
  end if;
  return out_;
end $$;

revoke all on function _tr_purge_positions(), _tr_tz(), _tr_provider(), _tr_simulates(), _tr_at(date, time), _tr_clock(timestamptz), _tr_sim_delay(uuid, date), _tr_run_state(uuid, date, timestamptz),
  _tr_check_late(uuid, date, timestamptz, boolean), _tr_take(uuid, timestamptz, numeric, numeric, numeric, int, text), _tr_simulate(timestamptz),
  _tr_family_bus(uuid, uuid, timestamptz) from public, anon, authenticated;
revoke all on function tr_record_positions(uuid, text, jsonb), tr_gps_due(), tr_gps_pulled(uuid, text, text, int) from public, anon, authenticated;
grant execute on function tr_record_positions(uuid, text, jsonb), tr_gps_due(), tr_gps_pulled(uuid, text, text, int) to service_role;

select _hand_functions_to_app();
