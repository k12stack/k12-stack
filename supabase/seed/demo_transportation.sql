-- Demo district: the Transportation Stack (synthetic; never run in a real district). Phase 2, the foundation (0227).
-- Everything here is sample data and is marked so: sample = true on every depot, vehicle, driver, tier, stop, route,
-- run and rider. The screens show a "Sample data" label. Run after demo.sql, demo_campus.sql and demo_sis.sql.
-- The streets do not exist. Every home point is made up, marked 'Made up for the demo', and sits on a grid around a
-- made-up centre. No distance here was measured on a real road: each is a made-up number a person is said to have read
-- off a map, and most still wait to be confirmed, because that is what a district would see in its first week.
-- One run has more riders than its bus has seats, one rider waits for a person to look, and one route has no driver.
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
    ('transportation_director', 'Transportation Stack', 'Open the overview: one run has more riders than seats, one route has no driver, and riders wait for you to confirm why they ride.', dir, 120, 'transportation', 'Director of Transportation', true),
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
  -- The Map's history (0228). Every stop above left an "Added" line; one stop is then moved, so Recent changes has a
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
    n := 0;
    for r in select st.id from students st where st.org_id = t and st.status = 'enrolled' and st.campus = c.campus
              and not exists (select 1 from tr_riders x where x.student = st.id) order by st.last_name, st.first_name, st.id loop
      n := n + 1;
      insert into tr_riders (student, campus, home_lat, home_lng, home_source, sample)
        values (r.id, c.campus, lat0 + ((n * 37) % 91 - 45) * 0.0011, lng0 + ((n * 53 + c.n * 17) % 97 - 48) * 0.0012, 'Made up for the demo', true) returning id into run_;
      if n <= c.riders then
        insert into tr_assignments (rider, run, stop, direction, starts_on, assigned_by) values
          (run_, am, c.stops[1 + (n % array_length(c.stops, 1))], 'To school', d0 - 60, spec),
          (run_, pm, c.stops[1 + (n % array_length(c.stops, 1))], 'From school', d0 - 60, spec);
        -- Why the rider rides. Most are recorded and wait for a manager; some are confirmed; a few ride by district choice.
        if n % 7 = 0 then
          insert into tr_eligibility (rider, category, distance_miles, measured_how, note, recorded_by) values (run_, 'Hazardous area', 1.2 + (n % 5) * 0.1, 'Measured on a map by a person', 'Crossing at Sample Depot Street (sample data)', spec);
        elsif n % 5 = 0 then
          insert into tr_eligibility (rider, category, distance_miles, measured_how, note, recorded_by, state, basis, confirmed_by, confirmed_at)
            values (run_, 'District choice', 1.1 + (n % 4) * 0.2, 'Measured on a map by a person', 'Seat available on the run (sample data)', spec, 'Confirmed', 'Local decision of the district (sample data)', dir, now() - interval '20 days');
        elsif n % 3 = 0 then
          insert into tr_eligibility (rider, category, distance_miles, measured_how, recorded_by, state, basis, confirmed_by, confirmed_at)
            values (run_, 'Two or more miles', 2.3 + (n % 9) * 0.4, 'Measured on a map by a person', spec, 'Confirmed', 'Read off the district map, nearest practical route (sample data)', dir, now() - interval '30 days');
        else
          insert into tr_eligibility (rider, category, distance_miles, measured_how, recorded_by) values (run_, 'Two or more miles', 2.1 + (n % 11) * 0.3, 'Measured on a map by a person', spec);
        end if;
      elsif n = c.riders + 1 then
        insert into tr_eligibility (rider, category, distance_miles, measured_how, recorded_by, state, basis, confirmed_by, confirmed_at)
          values (run_, 'Not eligible', 0.8, 'Measured on a map by a person', spec, 'Confirmed', 'Under two miles and no hazardous area on the way (sample data)', dir, now() - interval '25 days');
      end if;
    end loop;
  end loop;

  -- One rider waits for a person to look: Student Records moved them to another campus.
  update tr_riders set review = 'Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.'
   where id = (select x.id from tr_riders x where x.org_id = t and x.campus = lms and not exists (select 1 from tr_assignments a where a.rider = x.id) order by x.id limit 1);
end $seed$;
