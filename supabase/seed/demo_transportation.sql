-- Demo district: the Transportation Stack (synthetic; never run in a real district). Phase 2, the foundation (0238).
-- Everything here is sample data and is marked so: sample = true on every depot, vehicle, driver, tier, stop, route,
-- run and rider. The screens show a "Sample data" label. Run after demo.sql, demo_campus.sql and demo_sis.sql.
-- The streets do not exist. Every home point is made up, marked 'Made up for the demo', and sits around a made-up
-- centre, placed to fit why the rider rides. Each campus gets a made-up landmark on the same made-up map to measure to
-- (0240), and one made-up hazardous area with the made-up board policy it rests on. No distance here was measured on
-- a real road: each is a number a person is said to have read off this map, and most still wait to be confirmed,
-- because that is what a district would see in its first week.
-- Route 3's two runs (morning and afternoon) have more riders than its bus has seats, one rider waits for a person to look, and one route has no driver.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'e2000000-0000-0000-0000-000000000001';
  spec uuid := 'e2000000-0000-0000-0000-000000000002';
  d1 uuid := 'e2000000-0000-0000-0000-000000000011';
  d2 uuid := 'e2000000-0000-0000-0000-000000000012';
  d3 uuid := 'e2000000-0000-0000-0000-000000000013';
  d4 uuid := 'e2000000-0000-0000-0000-000000000014';
  rbe uuid; lms uuid; fhs uuid; d0 date := current_date;
  barn uuid; lot uuid; b101 uuid; b102 uuid; b103 uuid; b104 uuid;
  dr1 uuid; dr2 uuid; dr3 uuid; t1 uuid; t2 uuid; t3 uuid;
  rt1 uuid; rt2 uuid; rt3 uuid; rt4 uuid; run_ uuid; am uuid; pm uuid;
  s uuid[]; c record; r record; n int; lat0 numeric := 31.000000; lng0 numeric := -97.000000;
  pol uuid; area_ uuid; clat numeric; clng numeric; hlat numeric; hlng numeric; mi numeric; est numeric; cat text;
begin
  perform set_config('k12.org', t::text, true);
  insert into org_units (id, name, kind, reports_to, org_id) values ('transportation', 'Transportation', 'department', 'coo', t) on conflict do nothing;
  insert into department_stacks (department_id, stack_id, org_id) values ('transportation', 'transportation', t) on conflict do nothing;
  insert into org_stacks (org_id, stack_id) values (t, 'transportation') on conflict do nothing;
  insert into people (id, full_name, title, level, email, demo, org_id) values
    (dir, 'Lena Okafor', 'Director of Transportation', 3, 'lena.okafor@demo.example', true, t),
    (spec, 'Sam Whitfield', 'Routing Specialist', 2, 'sam.whitfield@demo.example', true, t),
    (d1, 'Ruth Castillo', 'Bus Driver', 1, 'ruth.castillo@demo.example', true, t),
    (d2, 'Devon Marsh', 'Bus Driver', 1, 'devon.marsh@demo.example', true, t),
    (d3, 'Hana Kowalski', 'Bus Driver', 1, 'hana.kowalski@demo.example', true, t),
    (d4, 'Otis Bell', 'Bus Driver', 1, 'otis.bell@demo.example', true, t)
  on conflict (id) do nothing;
  update org_units set head_person = dir where org_id = t and id = 'transportation' and head_person is null;
  insert into role_assignments (person_id, department_id, role, org_id) values
    (dir, 'transportation', 'Director', t), (spec, 'transportation', 'Specialist', t),
    (d1, 'transportation', 'Clerk', t), (d2, 'transportation', 'Clerk', t), (d3, 'transportation', 'Clerk', t), (d4, 'transportation', 'Clerk', t)
  on conflict (person_id, department_id) do nothing;
  update authority_rules set department = 'transportation' where org_id = t and action like 'transportation.%' and role_min is not null;

  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('transportation_director', 'Transportation Stack', 'Open the overview: two runs have more riders than seats, one route has no driver, and riders wait for you to confirm why they ride.', dir, 120, 'transportation', 'Director of Transportation', true),
    ('transportation_specialist', 'Transportation Stack', 'Open Riders and assign a rider to a run. Then open that rider''s home and stop: it asks for a reason and keeps it.', spec, 121, 'transportation', 'Routing Specialist', false)
  on conflict (key) do nothing;

  -- The demo district has turned the share on, so the screens show names. A real district starts with it off.
  insert into sis_share_settings (key, enabled, set_by) values ('transportation.riders', true, null) on conflict (org_id, key) do nothing;

  if exists (select 1 from tr_depots where org_id = t) then return; end if;   -- run once

  select location into rbe from org_units where org_id = t and id = 'campus_rbe';
  select location into lms from org_units where org_id = t and id = 'campus_lms';
  select location into fhs from org_units where org_id = t and id = 'campus_fhs';
  if rbe is null or lms is null or fhs is null then return; end if;

  -- ---------------------------------------------------------------- depots, fleet, drivers
  insert into tr_depots (name, address, lat, lng, sample, created_by) values ('Central bus barn', '100 Sample Yard Road (made up)', lat0 - 0.012, lng0 - 0.020, true, dir) returning id into barn;
  insert into tr_depots (name, address, lat, lng, sample, created_by) values ('North lot', '9 Sample Mill Lane (made up)', lat0 + 0.031, lng0 + 0.006, true, dir) returning id into lot;
  insert into tr_vehicles (number, kind, capacity, wheelchair_positions, three_point_belts, model_year, make, depot, sample, created_by)
    values ('101', 'School bus', 71, 0, true, 2021, 'Sample Coach', barn, true, dir) returning id into b101;
  insert into tr_vehicles (number, kind, capacity, wheelchair_positions, three_point_belts, model_year, make, depot, sample, created_by)
    values ('102', 'School bus', 71, 0, true, 2019, 'Sample Coach', barn, true, dir) returning id into b102;
  insert into tr_vehicles (number, kind, capacity, wheelchair_positions, three_point_belts, model_year, make, depot, sample, created_by)
    values ('103', 'School bus', 20, 2, true, 2022, 'Sample Coach', lot, true, dir) returning id into b103;
  insert into tr_vehicles (number, kind, capacity, wheelchair_positions, three_point_belts, model_year, make, depot, sample, created_by)
    values ('104', 'School bus', 47, 0, null, 2014, 'Sample Coach', barn, true, dir) returning id into b104;
  insert into tr_vehicles (number, kind, capacity, wheelchair_positions, three_point_belts, model_year, make, depot, status, note, sample, created_by) values
    ('105', 'School bus', 71, 0, false, 2012, 'Sample Coach', barn, 'Out of service', 'In the shop: brakes (sample data)', true, dir),
    ('A1', 'School activity bus', 44, 0, true, 2020, 'Sample Coach', lot, 'In service', null, true, dir);
  insert into tr_drivers (person, depot, sample, created_by) values (d1, barn, true, dir) returning id into dr1;
  insert into tr_drivers (person, depot, sample, created_by) values (d2, barn, true, dir) returning id into dr2;
  insert into tr_drivers (person, depot, sample, created_by) values (d3, lot, true, dir) returning id into dr3;
  insert into tr_drivers (person, depot, status, note, sample, created_by) values (d4, barn, 'Inactive', 'On leave until spring (sample data)', true, dir);

  -- ---------------------------------------------------------------- bell tiers, as Transportation entered them
  insert into tr_tiers (name, morning_bell, afternoon_bell, campuses, sample, created_by) values ('Tier 1, high school', '07:25', '14:35', array[fhs], true, spec) returning id into t1;
  insert into tr_tiers (name, morning_bell, afternoon_bell, campuses, sample, created_by) values ('Tier 2, elementary', '08:05', '15:20', array[rbe], true, spec) returning id into t2;
  insert into tr_tiers (name, morning_bell, afternoon_bell, campuses, sample, created_by) values ('Tier 3, middle school', '08:50', '16:05', array[lms], true, spec) returning id into t3;

  -- ---------------------------------------------------------------- where distance is measured (0240)
  -- The demo's map is made up, so each campus gets a made-up landmark on it to measure to. The campus's own record
  -- (Core) keeps its own point and is not touched.
  insert into tr_campus_points (campus, lat, lng, landmark, sample, set_by) values
    (rbe, lat0 - 0.030, lng0 - 0.002, 'Front door flagpole (made up for the demo)', true, spec),
    (lms, lat0 - 0.052, lng0 - 0.024, 'Bus loop entrance (made up for the demo)', true, spec),
    (fhs, lat0 - 0.028, lng0 - 0.022, 'Front door flagpole (made up for the demo)', true, spec);
  update settings set value = to_jsonb('From the landmark at the campus to the end of the driveway, along public roads (sample data).'::text)
   where org_id = t and key = 'transportation_measuring_standard' and value = '""'::jsonb;
  -- One hazardous-area policy the board adopted (made up), entered by the routing specialist and confirmed by the
  -- director, and the one area it names: the crossing by the Depot Street stop.
  insert into tr_hazard_policies (title, adopted_on, kept_at, state, recorded_by, recorded_at, confirmed_by, confirmed_at, sample)
    values ('Hazardous traffic areas (sample data)', d0 - 200, 'Made-up board meeting, item 7 (sample data)', 'Confirmed', spec, now() - interval '195 days', dir, now() - interval '190 days', true)
    returning id into pol;
  insert into tr_hazard_areas (policy, name, kind, conditions, shape, sample, created_by, created_at)
    values (pol, 'Sample Depot Street crossing', 'Hazardous traffic conditions', 'Four lanes, no sidewalk and no signal at the crossing (sample data)',
            jsonb_build_array(jsonb_build_array(lat0 - 0.0470, lng0 - 0.0190), jsonb_build_array(lat0 - 0.0470, lng0 - 0.0070),
                              jsonb_build_array(lat0 - 0.0360, lng0 - 0.0070), jsonb_build_array(lat0 - 0.0360, lng0 - 0.0190)), true, spec, now() - interval '195 days')
    returning id into area_;

  -- ---------------------------------------------------------------- stops (nine, on streets that do not exist)
  with x as (
    insert into tr_stops (name, description, lat, lng, sample, created_by)
    select v.name, v.description, lat0 + v.dlat, lng0 + v.dlng, true, spec
      from (values (1, 'Sample Oak Street at 1st', 'Corner by the mailbox cluster', 0.024, -0.031),
                   (2, 'Sample Oak Street at 4th', 'In front of the park gate', 0.021, -0.018),
                   (3, 'Sample Creek Road at Mill', 'Gravel pull-off on the east side', 0.036, 0.004),
                   (4, 'Sample Ridge Court', 'End of the cul-de-sac', 0.047, 0.019),
                   (5, 'Sample Prairie Lane at County Road 12', 'By the green cattle gate', -0.028, 0.041),
                   (6, 'Sample Prairie Lane at Elm', 'Bus shelter', -0.019, 0.027),
                   (7, 'Sample Depot Street at 9th', 'Across from the feed store', -0.041, -0.012),
                   (8, 'Sample Orchard Way', 'Entrance to the apartments', -0.033, -0.029),
                   (9, 'Sample Quarry Road at Farm Road 7', 'Wide shoulder, north side', 0.058, -0.044)) as v(n, name, description, dlat, dlng)
     order by v.n returning id, name)
  select array_agg(id order by name) into s from x;
  -- s is in name order: Creek, Depot, Oak 1st, Oak 4th, Orchard, Prairie CR12, Prairie Elm, Quarry, Ridge.
  -- The Map's history (0239). Every stop above left an "Added" line; one stop is then moved, so Recent changes has a
  -- move to read and to undo. The lines carry the routing specialist's name and dates in the past, as if entered by hand.
  update tr_stops set lat = lat + 0.0006, lng = lng - 0.0004 where id = s[9];
  update tr_versions v set person = spec,
         at = case when v.label like 'Moved %' then now() - interval '6 days'
                   else now() - interval '75 days' + (select count(*) from tr_stops x where x.org_id = t and x.name <= st.name) * interval '2 minutes' end
    from tr_stops st where st.id = v.stop and v.org_id = t;

  -- ---------------------------------------------------------------- routes and runs
  insert into tr_routes (name, vehicle, driver, depot, sample, created_by) values ('Route 1, Riverbend north', b101, dr1, barn, true, spec) returning id into rt1;
  insert into tr_routes (name, vehicle, driver, depot, sample, created_by) values ('Route 2, Lakeview south', b102, dr2, barn, true, spec) returning id into rt2;
  insert into tr_routes (name, vehicle, driver, depot, sample, created_by) values ('Route 3, Founders north', b103, dr3, lot, true, spec) returning id into rt3;
  insert into tr_routes (name, vehicle, driver, depot, sample, created_by) values ('Route 4, Riverbend south', b104, null, barn, true, spec) returning id into rt4;

  for c in select * from (values
      (1, rt1, rbe, t2, 'Riverbend north', array[s[8], s[3], s[4], s[1]], time '07:20', time '15:35', 14),
      (2, rt2, lms, t3, 'Lakeview south', array[s[6], s[7], s[2], s[5]], time '08:05', time '16:20', 16),
      (3, rt3, fhs, t1, 'Founders north', array[s[8], s[9], s[1], s[3]], time '06:40', time '14:50', 21),
      (4, rt4, rbe, t2, 'Riverbend south', array[s[6], s[7], s[5]], time '07:25', time '15:35', 0)
    ) as v(n, route, campus, tier, name, stops, am_at, pm_at, riders) order by n loop
    insert into tr_runs (route, name, direction, tier, campus, sample, created_by) values (c.route, c.name || ', morning', 'To school', c.tier, c.campus, true, spec) returning id into am;
    insert into tr_runs (route, name, direction, tier, campus, sample, created_by) values (c.route, c.name || ', afternoon', 'From school', c.tier, c.campus, true, spec) returning id into pm;
    insert into tr_run_stops (run, stop, seq, at) select am, c.stops[i], i, c.am_at + (i - 1) * interval '6 minutes' from generate_subscripts(c.stops, 1) i;
    insert into tr_run_stops (run, stop, seq, at)
      select pm, c.stops[array_length(c.stops, 1) + 1 - i], i, c.pm_at + (i - 1) * interval '6 minutes' from generate_subscripts(c.stops, 1) i;

    -- Riders of this campus, in a fixed order. The first `riders` of them ride this route; route 4 has none yet.
    -- Each home is made up to fit why the rider rides: two miles or more from the campus, inside the sample hazardous
    -- area, or close by. The distance on the record is then the one a person would have read off this made-up map.
    select lat, lng into clat, clng from tr_campus_points where org_id = t and campus = c.campus;
    n := 0;
    for r in select st.id from students st where st.org_id = t and st.status = 'enrolled' and st.campus = c.campus
              and not exists (select 1 from tr_riders x where x.student = st.id) order by st.last_name, st.first_name, st.id loop
      n := n + 1;
      cat := case when n <= c.riders and n % 7 = 0 then 'hazard' when n <= c.riders and n % 5 = 0 then 'choice' when n <= c.riders then 'far'
                  when n = c.riders + 1 then 'near' else 'none' end;
      mi := case cat when 'far' then 1.8 + (n % 9) * 0.25 when 'choice' then 0.7 + (n % 4) * 0.15 when 'near' then 0.6 else 0.5 + (n % 13) * 0.25 end;
      if cat = 'hazard' then
        hlat := lat0 - 0.0440 + (n % 5) * 0.0012; hlng := lng0 - 0.0160 + (n % 4) * 0.0018;
      else
        hlat := round(clat + mi / 69.09 * cos(n * 2.399963)::numeric, 6);
        hlng := round(clng + mi / (69.09 * cos(radians(clat::float8))::numeric) * sin(n * 2.399963)::numeric, 6);
      end if;
      est := round(_tr_miles(hlat, hlng, clat, clng) * 1.3, 2);
      insert into tr_riders (student, campus, home_lat, home_lng, home_source, sample)
        values (r.id, c.campus, hlat, hlng, 'Made up for the demo', true) returning id into run_;
      if n <= c.riders then
        insert into tr_assignments (rider, run, stop, direction, starts_on, assigned_by) values
          (run_, am, c.stops[1 + (n % array_length(c.stops, 1))], 'To school', d0 - 60, spec),
          (run_, pm, c.stops[1 + (n % array_length(c.stops, 1))], 'From school', d0 - 60, spec);
        -- Why the rider rides. Most are recorded and wait for a manager; some are confirmed; a few ride by district choice.
        if cat = 'hazard' then
          insert into tr_eligibility (rider, category, distance_miles, measured_how, note, recorded_by, hazard_area)
            values (run_, 'Hazardous area', least(round(est, 1), 1.9), 'Measured on a map by a person', 'Crossing at Sample Depot Street (sample data)', spec, area_);
        elsif cat = 'choice' then
          insert into tr_eligibility (rider, category, distance_miles, measured_how, note, recorded_by, state, basis, confirmed_by, confirmed_at)
            values (run_, 'District choice', round(est, 1), 'Measured on a map by a person', 'Seat available on the run (sample data)', spec, 'Confirmed', 'Local decision of the district (sample data)', dir, now() - interval '20 days');
        elsif n % 3 = 0 then
          insert into tr_eligibility (rider, category, distance_miles, measured_how, recorded_by, state, basis, confirmed_by, confirmed_at)
            values (run_, 'Two or more miles', round(est + ((n % 3) - 1) * 0.1, 1), 'Measured on a map by a person', spec, 'Confirmed', 'Read off the district map, nearest practical route (sample data)', dir, now() - interval '30 days');
        else
          insert into tr_eligibility (rider, category, distance_miles, measured_how, recorded_by) values (run_, 'Two or more miles', round(est + ((n % 3) - 1) * 0.1, 1), 'Measured on a map by a person', spec);
        end if;
      elsif cat = 'near' then
        insert into tr_eligibility (rider, category, distance_miles, measured_how, recorded_by, state, basis, confirmed_by, confirmed_at)
          values (run_, 'Not eligible', round(est, 1), 'Measured on a map by a person', spec, 'Confirmed', 'Under two miles and no hazardous area on the way (sample data)', dir, now() - interval '25 days');
      end if;
    end loop;
  end loop;

  -- One rider waits for a person to look: Student Records moved them to another campus.
  update tr_riders set review = 'Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.'
   where id = (select x.id from tr_riders x where x.org_id = t and x.campus = lms and not exists (select 1 from tr_assignments a where a.rider = x.id) order by x.id limit 1);
end $seed$;

-- Phase 5, scenarios (0241). One sample scenario, in its dry run: the last morning stop of the Riverbend north run
-- moves to the Riverbend south run, with the riders who board there. A driver has driven the north run and it
-- worked. Nobody has driven the south run yet, so its check card stops the publish, which is what a district would
-- see a week before a change. Nothing here is published: what is in force stays as the block above left it.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  spec uuid := 'e2000000-0000-0000-0000-000000000002';
  sc uuid; north uuid; south uuid; moved uuid; dr uuid;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from tr_scenarios where org_id = t) then return; end if;   -- run once
  if not exists (select 1 from tr_runs where org_id = t and name = 'Riverbend north, morning')
     or not exists (select 1 from tr_runs where org_id = t and name = 'Riverbend south, morning') then return; end if;
  insert into tr_scenarios (name, note, planned_on, state, based_at, sample, created_by)
    values ('Ease the Riverbend north run', 'Moves its last morning stop to the south run (sample data)', current_date + 21, 'Dry run', now() - interval '4 days', true, spec)
    returning id into sc;
  -- The copy, as starting a scenario makes it: every run in use, its stops, and where each rider boards.
  insert into tr_scenario_runs (scenario, source_run, route, name, direction, tier, campus, source_stops, source_times)
    select sc, n.id, n.route, n.name, n.direction, n.tier, n.campus, l.stops, l.times from tr_runs n, _tr_live_stops(n.id) l where n.org_id = t and n.active;
  insert into tr_scenario_stops (scenario_run, stop, seq, at)
    select sr.id, rs.stop, rs.seq, rs.at from tr_scenario_runs sr join tr_run_stops rs on rs.run = sr.source_run where sr.scenario = sc;
  insert into tr_scenario_riders (scenario, rider, scenario_run, stop, direction, source_run, source_stop)
    select sc, x.rider, sr.id, x.stop, x.direction, x.run, x.stop from tr_assignments x join tr_scenario_runs sr on sr.scenario = sc and sr.source_run = x.run where x.ends_on is null;
  select sr.id into north from tr_scenario_runs sr where sr.scenario = sc and sr.name = 'Riverbend north, morning';
  select sr.id into south from tr_scenario_runs sr where sr.scenario = sc and sr.name = 'Riverbend south, morning';
  -- The change: the north run's last stop goes last on the south run, six minutes after its last stop.
  select ss.stop into moved from tr_scenario_stops ss where ss.scenario_run = north order by ss.seq desc limit 1;
  update tr_scenario_stops set scenario_run = south, seq = (select max(seq) + 1 from tr_scenario_stops where scenario_run = south),
         at = (select max(at) + interval '6 minutes' from tr_scenario_stops where scenario_run = south)
   where scenario_run = north and stop = moved;
  update tr_scenario_riders set scenario_run = south where scenario_run = north and stop = moved;
  update tr_scenario_runs set changed_at = now() - interval '3 days' where id in (north, south);
  -- The dry run so far: the north run's own driver drove it yesterday.
  select r.driver into dr from tr_scenario_runs sr join tr_routes r on r.id = sr.route where sr.id = north;
  if dr is not null then
    insert into tr_dry_runs (scenario_run, driver, driven_on, result, note, recorded_by, recorded_at)
      values (north, dr, current_date - 1, 'Works', 'On time at every stop (sample data)', spec, now() - interval '1 day');
  end if;
end $seed$;

-- Phase 7, drivers and the fleet (0244). Human Resource holds two made-up credential types a driver needs, and the
-- district has named them in the setting. Ruth's are in order; Devon's medical certificate expires in twelve days;
-- Hana is off on the day the demo is loaded (an approved absence; the screens never say why), so Route 3 needs
-- someone to cover it that day. The
-- checklist is a sample a district would replace with its own: no inspection rule was read in phase 1. Bus 103
-- failed a pre-trip three days ago, which opened a repair through Work Order. Each bus has odometer readings from
-- the start of the school year and fuel put in since.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'e2000000-0000-0000-0000-000000000001';
  d1 uuid := 'e2000000-0000-0000-0000-000000000011';
  d2 uuid := 'e2000000-0000-0000-0000-000000000012';
  d3 uuid := 'e2000000-0000-0000-0000-000000000013';
  y date; v record; d0 date := _tr_today(); ins uuid; ev bigint; n int := 0; bad uuid;
begin
  perform set_config('k12.org', t::text, true);
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('transportation_driver', 'Transportation Stack', 'Open My bus: the pre-trip inspection waits on the checklist, and the post-trip follows it.', d1, 122, 'transportation', 'Bus Driver', false)
  on conflict (key) do nothing;
  if exists (select 1 from tr_inspection_items where org_id = t) then return; end if;   -- run once
  if not exists (select 1 from tr_vehicles where org_id = t) then return; end if;

  insert into credential_types (id, name, kind, renew_years, basis, org_id) values
    ('SCHOOL-BUS', 'School bus driver certificate (sample)', 'Certificate', 3, 'Sample data: what a district names here comes from What the rules ask (Drivers)', t),
    ('DOT-MEDICAL', 'Medical examiner''s certificate (sample)', 'Certificate', 2, 'Sample data: what a district names here comes from What the rules ask (Drivers)', t)
  on conflict do nothing;
  update settings set value = '["SCHOOL-BUS", "DOT-MEDICAL"]'::jsonb where org_id = t and key = 'transportation_driver_credentials';
  insert into employee_credentials (person, credential_type, number, issued, expires, verified_by, verified_at, org_id) values
    (d1, 'SCHOOL-BUS', 'SAMPLE-0001', d0 - 400, d0 + 695, dir, now() - interval '400 days', t),
    (d1, 'DOT-MEDICAL', 'SAMPLE-0002', d0 - 200, d0 + 530, dir, now() - interval '200 days', t),
    (d2, 'SCHOOL-BUS', 'SAMPLE-0003', d0 - 300, d0 + 795, dir, now() - interval '300 days', t),
    (d2, 'DOT-MEDICAL', 'SAMPLE-0004', d0 - 718, d0 + 12, dir, now() - interval '718 days', t),
    (d3, 'SCHOOL-BUS', 'SAMPLE-0005', d0 - 100, d0 + 995, dir, now() - interval '100 days', t),
    (d3, 'DOT-MEDICAL', 'SAMPLE-0006', d0 - 100, d0 + 630, dir, now() - interval '100 days', t);
  insert into background_checks (person, kind, checked_on, result, entered_by)
    select p, 'Fingerprint (FAST)', d0 - 700, 'Cleared', dir from unnest(array[d1, d2, d3]) p
     where not exists (select 1 from background_checks b where b.person = p);
  if exists (select 1 from leave_types where org_id = t and id = 'LSL') then
    insert into absences (person, leave_type, starts, ends, status, workdays, calendar_days, charged, unpaid_days, requested_by, requested_at, decided_by, decided_at, needs_sub, portion, org_id)
      values (d3, 'LSL', d0, d0, 'Approved', 1, 1, '{"LSL": 1}', 0, d3, d0 - 2, dir, d0 - 1, false, 'Full day', t);
  end if;

  insert into tr_inspection_items (kind, label, critical, sort, sample, created_by) values
    ('Pre-trip', 'Brakes and air pressure', true, 10, true, dir), ('Pre-trip', 'Lights, flashers and stop arm', true, 20, true, dir),
    ('Pre-trip', 'Emergency exits open and the alarm sounds', true, 30, true, dir), ('Pre-trip', 'Tires and wheels', false, 40, true, dir),
    ('Pre-trip', 'Mirrors set and clean', false, 50, true, dir), ('Pre-trip', 'First aid kit and fire extinguisher on board', false, 60, true, dir),
    ('Post-trip', 'Walked to the back: no one left on the bus', true, 10, true, dir), ('Post-trip', 'Windows closed and the bus locked', false, 20, true, dir);

  -- Readings: the start of the school year, and each school day's fuel and odometer since, made up.
  y := _tr_year_start(d0);
  for v in select id, number, 40000 + 9000 * row_number() over (order by number) base from tr_vehicles where org_id = t and status <> 'Retired' order by number loop
    insert into tr_vehicle_readings (vehicle, day, at, odometer, source, sample, entered_by) values (v.id, y, y + time '06:00', v.base, 'Entered', true, dir);
    insert into tr_vehicle_readings (vehicle, day, at, odometer, gallons, source, sample, entered_by)
      values (v.id, d0 - 1, (d0 - 1) + time '15:30', v.base + 60 * greatest(d0 - 1 - y, 0), 38.5, 'Entered', true, dir);
  end loop;
  -- Bus 103 failed its pre-trip three days ago. The event opens the repair in Work Order, as it would in a district.
  select id into bad from tr_vehicles where org_id = t and number = '103';
  if bad is not null then
    insert into tr_inspections (vehicle, kind, day, driver, route, result, submitted_by, submitted_at, sample)
      values (bad, 'Pre-trip', d0 - 3, (select id from tr_drivers where person = d3), (select id from tr_routes where vehicle = bad limit 1), 'Failed', d3,
              (d0 - 3) + time '06:10', true) returning id into ins;
    insert into tr_inspection_answers (inspection, item, label, critical, ok, note)
      select ins, i.id, i.label, i.critical, i.label <> 'Tires and wheels', case when i.label = 'Tires and wheels' then 'Left rear tread looks low (sample data)' end
        from tr_inspection_items i where i.org_id = t and i.kind = 'Pre-trip' and i.active;
    ev := _publish('transportation.inspection.failed', jsonb_build_object('inspection', ins, 'vehicle', bad, 'kind', 'Pre-trip', 'failed', 1, 'critical', false), null);
    update tr_inspections set event = ev where id = ins;
  end if;
end $seed$;

-- ---------------------------------------------------------------- phase 8 (0245): trips
-- Rates a director confirmed, and three made-up trips from Riverbend: one waiting for a bus, one with a bus waiting on
-- the principal's approval, and one approved. The approval raises its event, as it would in a district. Sample data.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'e2000000-0000-0000-0000-000000000001';
  d1 uuid := 'e2000000-0000-0000-0000-000000000011';
  d3 uuid := 'e2000000-0000-0000-0000-000000000013';
  tch uuid := 'd0000000-0000-0000-0000-000000000012';
  maya uuid := 'd1000000-0000-0000-0000-000000000001';
  rbe uuid; acct uuid; d0 date := _tr_today(); day1 date; day2 date; day3 date; z text := _tr_tz(); est jsonb; a text; b text; c text;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from tr_trips where org_id = t) or not exists (select 1 from tr_vehicles where org_id = t) then return; end if;   -- run once
  select location into rbe from org_units where org_id = t and id = 'campus_rbe';
  if rbe is null then return; end if;
  insert into records (kind, key, name, data, owner_stack)
    select 'account_code', 'TRIPS', '199-11-6412.00-999 Student travel, field trips (demo)',
           '{"fasrg":{"fund":"199","function":"11","object":"6412","sub":"00","org":"999","pic":"99"}}', 'finance'
     where not exists (select 1 from records where org_id = t and kind = 'account_code' and key = 'TRIPS');
  select id into acct from records where org_id = t and kind = 'account_code' and key = 'TRIPS';
  insert into tr_trip_rates (kind, amount, starts_on, note, confirmed_by, sample) values
    ('Per mile', 2.85, _tr_year_start(d0), 'Sample data: a district takes this from its own fee schedule', dir, true),
    ('Driver per hour', 24.50, _tr_year_start(d0), 'Sample data: a district takes this from its own pay schedule', dir, true);
  select min(g::date) into day1 from generate_series(d0 + 10, d0 + 40, interval '1 day') g where is_school_day(g::date, rbe);
  select min(g::date) into day2 from generate_series(day1 + 1, d0 + 50, interval '1 day') g where is_school_day(g::date, rbe);
  select min(g::date) into day3 from generate_series(day2 + 3, d0 + 60, interval '1 day') g where is_school_day(g::date, rbe);
  if day3 is null then return; end if;

  insert into tr_trips (campus, kind, purpose, destination, leaves_at, returns_at, students, adults, miles, account, requested_by, requested_at, sample) values
    (rbe, 'Field trip', 'Grade 3 science museum visit', 'City science museum (made up)', (day1 + time '09:15') at time zone z, (day1 + time '13:30') at time zone z,
     44, 5, 38, acct, tch, now() - interval '6 days', true) returning id into a;
  insert into tr_trip_vehicles (trip, vehicle, driver, students, adults, assigned_by)
    select a, v.id, (select id from tr_drivers where person = d1), 44, 5, dir from tr_vehicles v where v.org_id = t and v.number = '104';
  est := _tr_trip_estimate(a);
  update tr_trips set status = 'Approved', decided_by = maya, decided_at = now() - interval '4 days', estimate = (est ->> 'amount')::numeric where id = a;
  perform _publish('transportation.trip.approved', jsonb_build_object('trip', a, 'kind', 'Field trip', 'campus', rbe, 'account', acct, 'day', day1,
    'leaves_at', (day1 + time '09:15') at time zone z, 'returns_at', (day1 + time '13:30') at time zone z, 'students', 44, 'adults', 5,
    'vehicles', est -> 'vehicles', 'miles', 38, 'hours', est -> 'hours', 'estimate', (est ->> 'amount')::numeric), null);

  insert into tr_trips (campus, kind, purpose, destination, leaves_at, returns_at, students, adults, miles, account, requested_by, requested_at, sample) values
    (rbe, 'Extracurricular', 'Robotics club regional contest', 'Regional event center (made up)', (day2 + time '10:00') at time zone z, (day2 + time '14:00') at time zone z,
     12, 2, 52, acct, tch, now() - interval '3 days', true) returning id into b;
  insert into tr_trip_vehicles (trip, vehicle, driver, students, adults, assigned_by)
    select b, v.id, (select id from tr_drivers where person = d3), 12, 2, dir from tr_vehicles v where v.org_id = t and v.number = 'A1';

  insert into tr_trips (campus, kind, purpose, destination, leaves_at, returns_at, students, adults, miles, account, requested_by, requested_at, sample) values
    (rbe, 'Field trip', 'Grade 3 nature center walk', 'County nature center (made up)', (day3 + time '08:45') at time zone z, (day3 + time '12:15') at time zone z,
     46, 6, null, acct, tch, now() - interval '1 day', true) returning id into c;
end $seed$;

-- ---------------------------------------------------------------- phase 9 (0246): special transportation and incidents
-- Mia Torres, a made-up bus aide, rides the Riverbend north morning run. The Riverbend student whose special education
-- plan is in force (demo_sis.sql) has a made-up record of what the ride needs: a safety vest and an aide. Ruth reported
-- a made-up behavior incident on the Riverbend north afternoon run, sent to Riverbend and not filed yet. Devon reported
-- a small made-up collision with bus 102, whose facts the specialist recorded. One drill is on record. Sample data, all of it.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  spec uuid := 'e2000000-0000-0000-0000-000000000002';
  d1 uuid := 'e2000000-0000-0000-0000-000000000011';
  d2 uuid := 'e2000000-0000-0000-0000-000000000012';
  aide uuid := 'e2000000-0000-0000-0000-000000000015';
  rbe uuid; rid uuid; am uuid; pm uuid; v102 uuid; v101 uuid; st uuid; inc uuid; d0 date := _tr_today(); z text := _tr_tz(); day_ date;
begin
  perform set_config('k12.org', t::text, true);
  insert into people (id, full_name, title, level, email, demo, org_id) values (aide, 'Mia Torres', 'Bus Aide', 1, 'mia.torres@demo.example', true, t)
  on conflict (id) do nothing;
  insert into role_assignments (person_id, department_id, role, org_id) values (aide, 'transportation', 'Clerk', t) on conflict (person_id, department_id) do nothing;
  if exists (select 1 from tr_incidents where org_id = t) or not exists (select 1 from tr_runs where org_id = t) then return; end if;   -- run once
  select location into rbe from org_units where org_id = t and id = 'campus_rbe';
  select id into am from tr_runs where org_id = t and name = 'Riverbend north, morning';
  select id into pm from tr_runs where org_id = t and name = 'Riverbend north, afternoon';
  select id into v101 from tr_vehicles where org_id = t and number = '101';
  select id into v102 from tr_vehicles where org_id = t and number = '102';
  if rbe is null or am is null or pm is null or v102 is null then return; end if;

  insert into tr_run_aides (run, person, starts_on, named_by, sample) values (am, aide, d0 - 30, spec, true);
  select r.id into rid from tr_riders r join program_cases c on c.student = r.student and c.program = 'special_education' and c.status in ('Plan', 'Active')
   where r.org_id = t order by r.id limit 1;
  if rid is not null then
    insert into tr_rider_needs (rider, plan, restraint, aide, note_enc, plan_date, starts_on, recorded_by, sample)
      values (rid, 'Special education', 'Safety vest', true, sis_encrypt('Demo note: the vest buckles at the back. The aide checks it before the bus moves.'), d0 - 21, d0 - 20, spec, true);
  end if;

  select a.rider into rid from tr_assignments a where a.run = pm and a.ends_on is null order by a.rider limit 1;
  select student into st from tr_riders where id = rid;
  select max(g::date) into day_ from generate_series(d0 - 10, d0 - 1, interval '1 day') g where is_school_day(g::date, rbe);
  if st is not null and day_ is not null then
    insert into tr_incidents (occurred_at, run, vehicle, campus, kind, what_enc, location, status, reported_by, reported_at, sample)
      values ((day_ + time '15:40') at time zone z, pm, v101, rbe, 'Student behavior', sis_encrypt('Demo narrative: stood up while the bus was moving and would not sit after two reminders.'),
              'Middle seats', 'Referred', d1, (day_ + time '16:30') at time zone z, true) returning id into inc;
    insert into tr_incident_students (incident, student) values (inc, st);
    insert into tr_incident_referrals (incident, campus) values (inc, rbe);
    perform _publish('transportation.incident.reported', jsonb_build_object('incident', inc, 'kind', 'Student behavior', 'at', (day_ + time '15:40') at time zone z,
      'students', jsonb_build_array(jsonb_build_object('student', st, 'campus', rbe))), null);

    insert into tr_incidents (occurred_at, vehicle, kind, what_enc, location, status, reported_by, reported_at, sample)
      values ((day_ + time '07:10') at time zone z, v102, 'Collision', sis_encrypt('Demo narrative: a car backed into the bus at the depot gate. Slow speed. Mirror bent.'),
              'Depot gate', 'Open', d2, (day_ + time '07:30') at time zone z, true) returning id into inc;
    insert into tr_collisions (incident, vehicle, bus_type, belts, students, adults, completed_by, completed_at)
      select inc, v.id, v.kind, case when v.three_point_belts then 'Lap and shoulder (three-point)' else 'Lap only' end, 0, 1, spec, now() from tr_vehicles v where v.id = v102;
  end if;

  if day_ is not null then
    insert into tr_drills (day, run, vehicle, riders, note, recorded_by, sample) values (day_, am, v101, 18, 'Sample data: rear door, everyone off in under two minutes.', spec, true);
  end if;
end $seed$;

-- ---------------------------------------------------------------- phase 10 (0247): State reports
-- What a district would have by mid-year: three routes with their service and daily miles read off made-up route
-- descriptions (the fourth still waits for a person), official counts from two made-up months, one month of bus passes,
-- other-use miles, and a made-up Operations Report due date a person confirmed, two weeks out, so the reminder shows
-- on the to-do list. The date is not the State's: it is sample data, and so is every figure here.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  spec uuid := 'e2000000-0000-0000-0000-000000000002';
  y school_years; d0 date := _tr_today(); m1 date; m2 date; r record;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from tr_report_dates where org_id = t) or not exists (select 1 from tr_routes where org_id = t) then return; end if;   -- run once
  y := _tr_year(null);
  if y.id is null then return; end if;
  -- The first school day of the second and third months of the year, if they have come.
  select min(g::date) filter (where date_trunc('month', g) = date_trunc('month', y.starts_on) + interval '1 month'),
         min(g::date) filter (where date_trunc('month', g) = date_trunc('month', y.starts_on) + interval '2 months')
    into m1, m2 from generate_series(y.starts_on, least(y.ends_on, d0 - 1), interval '1 day') g where is_school_day(g::date, null);

  for r in select x.id, x.name, row_number() over (order by x.name) n,
                  (select count(distinct a.rider) from tr_assignments a join tr_runs u on u.id = a.run where u.route = x.id and a.ends_on is null) riders
             from tr_routes x where x.org_id = t and x.active order by x.name loop
    if r.n < 4 then
      update tr_routes set report_service = 'Regular', report_daily_miles = 18.5 + 6 * r.n, report_set_by = spec where id = r.id;
    end if;
    if m1 is not null and m2 is not null and r.riders > 0 then
      insert into tr_rider_counts (route, counted_on, riders, counted_by, sample) values
        (r.id, m1, greatest(r.riders - 2, 1), spec, true), (r.id, m2, greatest(r.riders - 1, 1), spec, true);
    end if;
  end loop;
  update tr_vehicles set report_program = 'Regular' where org_id = t and status <> 'Retired' and kind ilike '%bus%';

  if m1 is not null then
    insert into tr_bus_passes (month, passes, cost_each, entered_by, sample) values (date_trunc('month', m1)::date, 12, 25.00, spec, true);
  end if;
  insert into tr_mileage_entries (year, grp, miles, method, entered_by, sample)
    values (y.id, 'Other use', 140, 'Sample data: odometer readings before and after each driver training run.', spec, true);
  insert into tr_report_dates (report, due_on, basis, remind_days, confirmed_by, sample)
    values ('Operations Report', d0 + 14, 'Sample data: a made-up due date for the demo, not one the State set.', 30, spec, true);
end $seed$;

-- ---------------------------------------------------------------- the phone (0252): more to show
-- Enough for the iPhone app's three Transportation pieces to have something on every screen, all of it made up:
--   * Inspections: each driver's pre-trip and post-trip on the school days of the last two weeks, all passed but bus
--     103's failed pre-trip above, one with a note. Today's are left undone, so Ruth's pre-trip still waits on her list.
--   * Trips at every step, from all three campuses: waiting on Transportation (one leaves in two school days), waiting
--     on each principal, approved with two buses, denied with its reason, and one that went and was recorded.
-- Nothing names a rider: trips carry counts only. Sample data, all of it.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'e2000000-0000-0000-0000-000000000001';
  d1 uuid := 'e2000000-0000-0000-0000-000000000011';
  d3 uuid := 'e2000000-0000-0000-0000-000000000013';
  maya uuid := 'd1000000-0000-0000-0000-000000000001';
  marcus uuid := 'd1000000-0000-0000-0000-000000000002';
  renee uuid := 'd1000000-0000-0000-0000-000000000003';
  carmen uuid := 'd2000000-0000-0000-0000-000000000001';
  lena_o uuid := 'd1000000-0000-0000-0000-000000000005';
  tyrell uuid := 'd1000000-0000-0000-0000-000000000010';
  priya uuid := 'd1000000-0000-0000-0000-000000000009';
  hannah uuid := 'd1000000-0000-0000-0000-000000000012';
  david uuid := 'd1000000-0000-0000-0000-000000000013';
  d0 date := _tr_today(); z text := _tr_tz(); y date := _tr_year_start(_tr_today());
  rbe uuid; lms uuid; fhs uuid; acct uuid; r record; dy date; ins uuid; n int := 0; base int; id_ text;
  past date; soon date; f1 date; f2 date; f3 date; f4 date;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from tr_trips where org_id = t and purpose = 'Varsity volleyball away game') then return; end if;   -- run once
  if not exists (select 1 from tr_inspection_items where org_id = t) then return; end if;
  select location into rbe from org_units where org_id = t and id = 'campus_rbe';
  select location into lms from org_units where org_id = t and id = 'campus_lms';
  select location into fhs from org_units where org_id = t and id = 'campus_fhs';
  select id into acct from records where org_id = t and kind = 'account_code' and key = 'TRIPS';
  if rbe is null or lms is null or fhs is null or acct is null then return; end if;

  -- Inspections: the last ten school days, the driver's own bus, before and after the runs. Once only: a load that
  -- found no school days ahead for the trips below still left these, and the next load adds only the trips.
  if not exists (select 1 from tr_inspections where org_id = t and kind = 'Post-trip') then
  for r in select rt.id route, rt.vehicle, dr.id driver, dr.person, v.number from tr_routes rt
             join tr_drivers dr on dr.id = rt.driver join tr_vehicles v on v.id = rt.vehicle
            where rt.org_id = t and v.status = 'In service' loop
    select coalesce(min(odometer), 40000) into base from tr_vehicle_readings where vehicle = r.vehicle and day = y;
    for dy in select g::date from generate_series(d0 - 16, d0 - 1, interval '1 day') g where is_school_day(g::date, rbe) loop
      continue when r.number = '103' and dy = d0 - 3;   -- its failed pre-trip is above
      insert into tr_inspections (vehicle, kind, day, driver, route, odometer, result, note, submitted_by, submitted_at, sample)
        values (r.vehicle, 'Pre-trip', dy, r.driver, r.route, base + 60 * (dy - y), 'Passed',
                case when r.number = '102' and dy = (select max(g::date) from generate_series(d0 - 9, d0 - 5, interval '1 day') g where is_school_day(g::date, rbe))
                     then 'Mirror bracket was loose; tightened before the run (sample data)' end,
                r.person, dy + time '06:05' + (n % 7) * interval '1 minute', true) returning id into ins;
      insert into tr_inspection_answers (inspection, item, label, critical, ok, note)
        select ins, i.id, i.label, i.critical, true, null from tr_inspection_items i where i.org_id = t and i.kind = 'Pre-trip' and i.active;
      insert into tr_inspections (vehicle, kind, day, driver, route, odometer, result, submitted_by, submitted_at, sample)
        values (r.vehicle, 'Post-trip', dy, r.driver, r.route, base + 60 * (dy - y) + 58, 'Passed', r.person, dy + time '16:20' + (n % 5) * interval '1 minute', true)
        returning id into ins;
      insert into tr_inspection_answers (inspection, item, label, critical, ok, note)
        select ins, i.id, i.label, i.critical, true, null from tr_inspection_items i where i.org_id = t and i.kind = 'Post-trip' and i.active;
      n := n + 1;
    end loop;
  end loop;
  end if;

  -- School days to hang trips on. The windows are wide enough to reach past a winter or spring break: a load during
  -- one finds the first school days after it.
  select max(g::date) into past from generate_series(d0 - 60, d0 - 7, interval '1 day') g where is_school_day(g::date, rbe);
  select min(g::date) into soon from generate_series(d0 + 2, d0 + 45, interval '1 day') g where is_school_day(g::date, fhs);
  select min(g::date) into f1 from generate_series(greatest(d0 + 12, soon + 10), soon + 60, interval '1 day') g where is_school_day(g::date, lms);
  select min(g::date) into f2 from generate_series(f1 + 2, f1 + 30, interval '1 day') g where is_school_day(g::date, fhs);
  select min(g::date) into f3 from generate_series(f2 + 2, f2 + 30, interval '1 day') g where is_school_day(g::date, rbe);
  select min(g::date) into f4 from generate_series(f3 + 3, f3 + 30, interval '1 day') g where is_school_day(g::date, lms);
  if past is null or soon is null or f4 is null then return; end if;

  -- Founders: a game on the first school day at least two days out, with no bus yet, so Transportation sees it first.
  insert into tr_trips (campus, kind, purpose, destination, leaves_at, returns_at, students, adults, miles, account, requested_by, requested_at, sample) values
    (fhs, 'Extracurricular', 'Varsity volleyball away game', 'Northgate High gym (made up)', (soon + time '15:45') at time zone z, (soon + time '21:30') at time zone z,
     14, 3, 34, acct, hannah, now() - interval '2 days', true);

  -- Lakeview: the band has a bus and waits on its principal.
  insert into tr_trips (campus, kind, purpose, destination, leaves_at, returns_at, students, adults, miles, account, requested_by, requested_at, sample) values
    (lms, 'Extracurricular', 'Band at the regional winter festival', 'Regional performing arts hall (made up)', (f1 + time '09:15') at time zone z, (f1 + time '14:15') at time zone z,
     48, 4, 46, acct, priya, now() - interval '4 days', true) returning id into id_;
  insert into tr_trip_vehicles (trip, vehicle, driver, students, adults, assigned_by)
    select id_, v.id, (select id from tr_drivers where person = d3), 48, 4, dir from tr_vehicles v where v.org_id = t and v.number = '102';

  -- Riverbend: the assistant principal's trip has a bus and waits on Maya too.
  insert into tr_trips (campus, kind, purpose, destination, leaves_at, returns_at, students, adults, miles, account, requested_by, requested_at, sample) values
    (rbe, 'Field trip', 'Grade 5 visit to the county history center', 'County history center (made up)', (f3 + time '09:00') at time zone z, (f3 + time '13:00') at time zone z,
     40, 5, 28, acct, carmen, now() - interval '2 days', true) returning id into id_;
  insert into tr_trip_vehicles (trip, vehicle, driver, students, adults, assigned_by)
    select id_, v.id, (select id from tr_drivers where person = d1), 40, 5, dir from tr_vehicles v where v.org_id = t and v.number = '101';

  -- Founders: approved, on two buses.
  insert into tr_trips (campus, kind, purpose, destination, leaves_at, returns_at, students, adults, miles, account, requested_by, requested_at, sample) values
    (fhs, 'Field trip', 'U.S. History classes at the state history museum', 'State history museum (made up)', (f2 + time '09:00') at time zone z, (f2 + time '14:30') at time zone z,
     80, 8, 96, acct, david, now() - interval '9 days', true) returning id into id_;
  insert into tr_trip_vehicles (trip, vehicle, driver, students, adults, assigned_by)
    select id_, v.id, (select id from tr_drivers where person = case v.number when '104' then d1 else d3 end), 40, 4, dir
      from tr_vehicles v where v.org_id = t and v.number in ('104', '102');
  update tr_trips set status = 'Approved', decided_by = renee, decided_at = now() - interval '6 days', estimate = (_tr_trip_estimate(id_) ->> 'amount')::numeric where id = id_;

  -- Lakeview: denied, with the principal's reason.
  insert into tr_trips (campus, kind, purpose, destination, leaves_at, returns_at, students, adults, miles, account, requested_by, requested_at, sample,
                        status, decided_by, decided_at, decision_note) values
    (lms, 'Extracurricular', 'PE elective trip to the climbing gym', 'Climbing gym (made up)', (f4 + time '12:30') at time zone z, (f4 + time '15:30') at time zone z,
     30, 2, 18, acct, tyrell, now() - interval '5 days', true,
     'Denied', marcus, now() - interval '3 days', 'Two adults are too few for 30 students at a climbing gym. Please ask again with four.');

  -- Riverbend: a pumpkin farm visit that went last month, with what it took.
  insert into tr_trips (campus, kind, purpose, destination, leaves_at, returns_at, students, adults, miles, account, requested_by, requested_at, sample) values
    (rbe, 'Field trip', 'Kindergarten visit to the pumpkin farm', 'Pumpkin farm (made up)', (past + time '09:00') at time zone z, (past + time '12:00') at time zone z,
     36, 6, 30, acct, lena_o, (past - 20) + time '10:00', true) returning id into id_;
  insert into tr_trip_vehicles (trip, vehicle, driver, students, adults, assigned_by, assigned_at)
    select id_, v.id, (select id from tr_drivers where person = d1), 36, 6, dir, (past - 15) + time '10:00' from tr_vehicles v where v.org_id = t and v.number = '104';
  update tr_trips set status = 'Completed', decided_by = maya, decided_at = (past - 12) + time '14:00', estimate = (_tr_trip_estimate(id_) ->> 'amount')::numeric,
                      actual_miles = 31.5, actual_hours = 3.5, actual_cost = round(31.5 * 2.85 + 3.5 * 24.50, 2),
                      completed_by = dir, completed_at = (past + 1) + time '09:00', completion_note = 'Went as planned (sample data)'
   where id = id_;
end $seed$;

-- A sandbox moves every date forward by the whole weeks since the district was seeded (0185). This file was first loaded
-- on a later day than the district was seeded, and every row here is dated from the day it was loaded, so in a new
-- sandbox "moved last week" read as next week. Date the rows from the seeding instead, by whole weeks so each keeps its
-- weekday: every Transportation table, and the dates this file wrote for its own made-up people (their credentials,
-- background checks and Hana's absence). The depots are the first rows this file writes, so their date says when it was
-- loaded; once they are moved there is nothing left to do, and loading the file again moves nothing.
-- It runs after the phone's block above, so the phone's inspections and trips move with the rest: the trips are placed
-- on school days ahead of the day the file is loaded, and a sandbox made that day moves them back onto those days.
do $backdate$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  ours uuid[] := array['e2000000-0000-0000-0000-000000000001', 'e2000000-0000-0000-0000-000000000002',
                       'e2000000-0000-0000-0000-000000000011', 'e2000000-0000-0000-0000-000000000012',
                       'e2000000-0000-0000-0000-000000000013', 'e2000000-0000-0000-0000-000000000014',
                       'e2000000-0000-0000-0000-000000000015']::uuid[];
  lag interval; c record; a record; sets text; keycol text;
begin
  select make_interval(days => (floor((min(d.created_at)::date - o.seeded_at::date) / 7.0) * 7)::int) into lag
    from tr_depots d join organizations o on o.id = d.org_id where d.org_id = t group by o.seeded_at;
  if lag is null or lag <= interval '0' then return; end if;
  perform set_config('k12.org', t::text, true);
  perform set_config('k12.cloning', 'on', true);          -- as a sandbox copy does: no versions, keeps or posted subs
  for c in select k.oid::regclass as tbl, k.relname from pg_class k join pg_namespace s on s.oid = k.relnamespace
            where s.nspname = 'public' and k.relkind = 'r'
              and (k.relname like 'tr\_%' or k.relname in ('people', 'employee_credentials', 'background_checks', 'absences'))
              and exists (select 1 from pg_attribute x where x.attrelid = k.oid and x.attname = 'org_id' and not x.attisdropped) loop
    sets := '';
    for a in select x.attname, format_type(x.atttypid, x.atttypmod) as typ from pg_attribute x
              where x.attrelid = c.tbl and x.attnum > 0 and not x.attisdropped and x.attgenerated = ''
                and format_type(x.atttypid, x.atttypmod) in ('timestamp with time zone', 'date', 'tstzrange') order by x.attnum loop
      sets := sets || case when sets = '' then '' else ', ' end || format('%I = ', a.attname) || case
        -- a column that must be the first of a month moves by whole months, as the sandbox copy moves it (0180)
        when a.typ = 'date' and exists (select 1 from pg_constraint k where k.conrelid = c.tbl and k.contype = 'c'
                 and pg_get_constraintdef(k.oid) ~* ('EXTRACT\(day FROM ' || a.attname || '\) = \(?1\M'))
          then format('(%I - make_interval(months => %s))::date', a.attname, round(extract(epoch from lag) / 86400 / 30.4375)::int)
        when a.typ = 'date' then format('(%I - %L::interval)::date', a.attname, lag)
        when a.typ = 'tstzrange'
          then format('tstzrange(lower(%I) - %L::interval, upper(%I) - %L::interval, ''[)'')', a.attname, lag, a.attname, lag)
        else format('%I - %L::interval', a.attname, lag) end;
    end loop;
    continue when sets = '';
    keycol := case c.relname when 'people' then 'id' when 'employee_credentials' then 'person' when 'background_checks' then 'person'
                             when 'absences' then 'person' end;
    if keycol is null then
      execute format('update %s set %s where org_id = $1', c.tbl, sets) using t;
    else
      execute format('update %s set %s where org_id = $1 and %I = any ($2)', c.tbl, sets, keycol) using t, ours;
    end if;
  end loop;
  perform set_config('k12.cloning', '', true);
end $backdate$;
