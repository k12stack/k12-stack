-- A made-up district of a given size for timing the Transportation screens: no real place, person or address.
-- Used by scripts/transportation-size.mjs, on a throwaway database that has every migration and core/tests/seed.sql. Never on a district's.
-- Needs: \set buses, \set riders. Every bus makes two morning and two afternoon runs of twelve stops; the afternoon run makes the same stops back.
\set ON_ERROR_STOP 1
\i stacks/student/tests/sis_fixture.sql
\set DIRT '00000000-0000-0000-0000-0000000000d1'
\set ROU  '00000000-0000-0000-0000-0000000000d2'
insert into auth.users (id) values (:'DIRT'), (:'ROU');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'DIRT', :'DIRT', 'Dana Rhodes', 'Director of Transportation', 3), (:'ROU', :'ROU', 'Rui Ortega', 'Routing Specialist', 2);
insert into org_units (id, name, kind, reports_to, head_person) values ('transportation', 'Transportation', 'department', 'coo', :'DIRT');
insert into department_stacks values ('transportation', 'transportation');
insert into role_assignments (person_id, department_id, role) values (:'DIRT', 'transportation', 'Director'), (:'ROU', 'transportation', 'Specialist');
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null;
insert into sis_share_settings (key, enabled) values ('transportation.riders', true);
select setseed(0.42);
\set as 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'

create temp table c as select n, gen_random_uuid() id, 29.40 + 0.40 * random() lat, -95.90 + 0.45 * random() lng from generate_series(1, greatest(4, :buses * 3 / 20)) n;
insert into records (id, kind, key, name, data) select id, 'location', 'Z' || n, 'Campus ' || n, jsonb_build_object('lat', round(lat::numeric, 6), 'lng', round(lng::numeric, 6)) from c;
insert into org_units (id, name, kind, reports_to, location) select 'campus_z' || n, 'Campus ' || n, 'campus', 'supt', id from c;
insert into tr_depots (name, lat, lng) select 'Yard ' || n, 29.4 + 0.1 * n, -95.7 from generate_series(1, 4) n;
insert into tr_tiers (name, morning_bell, afternoon_bell, campuses) select 'Tier 1', '07:30', '14:50', array_agg(id) from c where n % 2 = 1;
insert into tr_tiers (name, morning_bell, afternoon_bell, campuses) select 'Tier 2', '08:40', '16:00', array_agg(id) from c where n % 2 = 0;
create temp table b as select n, gen_random_uuid() veh, gen_random_uuid() rt, gen_random_uuid() drv, gen_random_uuid() per from generate_series(1, :buses) n;
insert into people (id, full_name, title, level) select per, 'Driver ' || n, 'Bus Driver', 1 from b;
insert into role_assignments (person_id, department_id, role) select per, 'transportation', 'Clerk' from b;
insert into tr_drivers (id, person) select drv, per from b;
insert into tr_vehicles (id, number, kind, capacity, wheelchair_positions) select veh, n::text, 'School bus', 71, n % 3 from b;
insert into tr_routes (id, name, vehicle, driver, depot) select rt, 'Route ' || n, veh, drv, (select id from tr_depots order by name limit 1) from b;
-- p: a pair of runs, morning and afternoon, for one campus
create temp table p as select b.n * 2 - 2 + k pn, b.rt, k tn, c.id campus, c.lat, c.lng, gen_random_uuid() am, gen_random_uuid() pm, c.n cn
  from b, generate_series(1, 2) k, lateral (select * from c where c.n % 2 = k % 2 order by c.n offset (b.n % (select count(*) from c x where x.n % 2 = k % 2)) limit 1) c;
insert into tr_runs (id, route, name, direction, tier, campus)
  select am, rt, 'Morning ' || pn, 'To school', (select id from tr_tiers where p.campus = any (campuses)), campus from p
  union all select pm, rt, 'Afternoon ' || pn, 'From school', (select id from tr_tiers where p.campus = any (campuses)), campus from p;
create temp table s as select p.pn, g.k, gen_random_uuid() id, round((p.lat + (random() - 0.5) * 0.14)::numeric, 6) lat, round((p.lng + (random() - 0.5) * 0.16)::numeric, 6) lng from p, generate_series(1, 12) g(k);
insert into tr_stops (id, name, lat, lng) select id, 'Stop ' || pn || '-' || k, lat, lng from s;
insert into tr_run_stops (run, stop, seq, at) select p.am, s.id, s.k, time '06:30' + s.k * interval '3 min' + p.tn * interval '50 min' from s join p using (pn);
insert into tr_run_stops (run, stop, seq, at) select p.pm, s.id, 13 - s.k, time '15:10' + (13 - s.k) * interval '3 min' + p.tn * interval '50 min' from s join p using (pn);
create temp table r as select n, gen_random_uuid() st, gen_random_uuid() rd, 1 + n % (:buses * 2) pn, 1 + (n / (:buses * 2)) % 12 k from generate_series(1, :riders) n;
insert into students (id, local_id, first_name, last_name, grade, campus) select st, 'Z' || n, 'First' || n, 'Last' || n, '4', p.campus from r join p using (pn);
insert into tr_riders (id, student, campus, home_lat, home_lng, home_source) select rd, st, p.campus, s.lat + 0.002 * (random() - 0.5), s.lng + 0.002 * (random() - 0.5), 'Made up for the demo' from r join p using (pn) join s using (pn, k);
insert into tr_eligibility (rider, category, distance_miles, measured_how, recorded_by) select rd, 'Two or more miles', 2.5, 'Measured on a map by a person', :'ROU' from r;
insert into tr_assignments (rider, run, stop, direction, starts_on)
  select rd, p.am, s.id, 'To school', current_date - 60 from r join p using (pn) join s using (pn, k)
  union all select rd, p.pm, s.id, 'From school', current_date - 60 from r join p using (pn) join s using (pn, k);
insert into tr_rider_needs (rider, plan, wheelchair, aide, door_to_door, plan_date, starts_on, recorded_by) select rd, 'Special education', n % 50 = 0, n % 75 = 0, true, current_date - 70, current_date - 60, :'ROU' from r where n % 25 = 0;
-- made-up roads: a grid of 200 by 200 corners, about a fifth of a mile apart (79,600 stretches, a large county's), every tenth avenue one-way,
-- and an address book with about 318,000 houses on them. Each rider's family lives at one of those.
select current_org() as org \gset
insert into tr_workers (name, secret_hash) values ('Size test', 'none') returning id as w \gset
select tr_worker_roads(:'org', :'w', 'start', '{"source": "Made-up grid", "made_on": "2026-12-01"}') ->> 'map' as map \gset
select sum(_tr_road_rows(:'map', q.rows)) as kept from (select jsonb_agg(z.r) as rows from (
  select row_number() over () rn, jsonb_build_array(row_number() over (), a, b, mi, nm, ow, 1, mph, line) r from (
    select i * 200 + j + 1 a, i * 200 + j + 2 b, 0.0031 * 69.093 * cos(radians(29.6)) mi, 'Avenue ' || i nm, case when i % 10 = 9 then 1 else 0 end ow, case when i % 5 = 0 then 45 else 30 end mph,
           jsonb_build_array(((29.32 + i * 0.0028) * 1e6)::int, ((-95.98 + j * 0.0031) * 1e6)::int, ((29.32 + i * 0.0028) * 1e6)::int, ((-95.98 + (j + 1) * 0.0031) * 1e6)::int) line from generate_series(0, 199) i, generate_series(0, 198) j
    union all
    select i * 200 + j + 1, (i + 1) * 200 + j + 1, 0.0028 * 69.093, j || ' Street', 0, case when j % 5 = 0 then 45 else 30 end,
           jsonb_build_array(((29.32 + i * 0.0028) * 1e6)::int, ((-95.98 + j * 0.0031) * 1e6)::int, ((29.32 + (i + 1) * 0.0028) * 1e6)::int, ((-95.98 + j * 0.0031) * 1e6)::int) from generate_series(0, 198) i, generate_series(0, 199) j) g) z group by rn / 5000) q \gset
select tr_worker_roads(:'org', :'w', 'finish', jsonb_build_object('map', :'map', 'segments', 79600)) \g /dev/null
select tr_worker_addresses(:'org', :'w', 'start', '{"source": "Made-up address book"}') ->> 'file' as file \gset
select tr_worker_addresses(:'org', :'w', 'rows', jsonb_build_object('file', :'file', 'rows', (select jsonb_agg(jsonb_build_array('Avenue ' || i, 'Rosewood', '77001', n, la, lo)) from (
    select i, jsonb_agg(100 + 2 * h) n, jsonb_agg(((29.32 + i * 0.0028) * 1e6)::int + 200) la, jsonb_agg(((-95.98 + (h + 0.5) * 0.0031 / 4) * 1e6)::int) lo from generate_series(0, 199) i, generate_series(0, 795) h group by i) q))) \g /dev/null
select tr_worker_addresses(:'org', :'w', 'rows', jsonb_build_object('file', :'file', 'rows', (select jsonb_agg(jsonb_build_array(i || ' Street', 'Rosewood', '77001', n, la, lo)) from (
    select i, jsonb_agg(100 + 2 * h) n, jsonb_agg(((29.32 + (h + 0.5) * 0.0028 / 4) * 1e6)::int) la, jsonb_agg(((-95.98 + i * 0.0031) * 1e6)::int + 200) lo from generate_series(0, 199) i, generate_series(0, 795) h group by i) q))) \g /dev/null
select tr_worker_addresses(:'org', :'w', 'finish', jsonb_build_object('file', :'file', 'points', 318400)) \g /dev/null
create temp table fam as select st, gen_random_uuid() g, (100 + 2 * greatest(0, least(795, round(((s.lng + 95.98) / 0.0031 * 4) + (r.n % 5) - 2)::int))) || ' Avenue ' || greatest(0, least(199, round((s.lat - 29.32) / 0.0028)::int)) || ', Rosewood, TX 77001' address from r join s using (pn, k);
insert into guardians (id, full_name, email, address) select g, 'Guardian ' || left(st::text, 8), left(g::text, 8) || '@example.org', address from fam;
insert into student_guardians (student, guardian, is_primary, active, relationship) select st, g, true, true, 'parent' from fam;
set role authenticated;
\set WHO :ROU
:as
select tr_create_scenario('Next fall') ->> 'id' as sc \gset
select tr_use_road_map(:'map') \g /dev/null
select tr_use_address_file(:'file') \g /dev/null
reset role;
-- the scenario changes one run in ten: its first two stops trade places
update tr_scenario_stops ss set seq = 3 - ss.seq from tr_scenario_runs sr where sr.id = ss.scenario_run and ss.seq in (1, 2) and abs(hashtext(sr.name)) % 10 = 0;
analyze;
select (select count(*) from tr_runs) runs, (select count(*) from tr_stops) stops, (select count(*) from tr_assignments) assignments;
