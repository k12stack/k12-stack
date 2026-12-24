-- Demo district: roads, addresses and turn by turn (0761 to 0763). Synthetic; never run in a real district. Run after demo_transportation.sql.
-- The roads and the houses do not exist. They are a plain grid on the same made-up map the demo's stops and campuses sit
-- on, marked sample and named "Made up for the demo". Small on purpose: every visitor's copy of the demo carries it.
-- Loaded: a road map and an address book in use; Lakeview's homes measured; six riders with no home point yet, so
-- Place homes has something to do; and Route 1 described turn by turn, waiting for someone to check it.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; spec uuid := 'e2000000-0000-0000-0000-000000000002'; lat0 numeric := 31.0; lng0 numeric := -97.0;
  m uuid; f uuid; n int; lms uuid; w record; dy jsonb; rt record;
  -- 13 roads run east and west, a little under a mile and a half apart; 66 streets run north and south, about a quarter of a mile apart.
  ew text[] := array['Sample Farm Road 1', 'Sample Farm Road 3', 'Sample Farm Road 5', 'Sample Station Road', 'Sample Depot Street', 'Sample Prairie Lane', 'Sample Center Street', 'Sample Oak Street', 'Sample Creek Road', 'Sample Quarry Road', 'Sample Farm Road 9', 'Sample Farm Road 11', 'Sample Farm Road 13'];
  ns text[] := array['Demo Street', 'Testing Way', 'Fictional Blvd', 'Mock Road', 'Placeholder Lane', 'Example Avenue', 'Sample Avenue'];
begin
  perform set_config('k12.org', t::text, true);
  if to_regclass('public.tr_road_maps') is null or exists (select 1 from tr_road_maps where org_id = t) or not exists (select 1 from tr_riders where org_id = t) then return; end if;   -- run once
  insert into tr_road_maps (source, made_on, credit, sample) values ('Made up for the demo', current_date - 30, 'These roads do not exist', true) returning id into m;
  perform _tr_road_rows(m, jsonb_agg(jsonb_build_array(k, a, b, mi, nm, 0, 1, mph, line))) from (
    select row_number() over () k, q.* from (
      select i * 66 + j + 1 a, i * 66 + j + 2 b, 0.004 * 69.093 * cos(radians(31)) mi, ew[i + 1] nm, case when i in (4, 7) then 40 else 30 end mph,
             jsonb_build_array(((lat0 - 0.12 + i * 0.02) * 1e6)::int, ((lng0 - 0.13 + j * 0.004) * 1e6)::int, ((lat0 - 0.12 + i * 0.02) * 1e6)::int, ((lng0 - 0.13 + (j + 1) * 0.004) * 1e6)::int) line from generate_series(0, 12) i, generate_series(0, 64) j
      union all
      select i * 66 + j + 1, (i + 1) * 66 + j + 1, 0.02 * 69.093, coalesce(ns[(j - 12) / 6 + case when (j - 12) % 6 = 0 and j >= 12 then 1 else 100 end], 'Sample ' || to_char(j + 1, 'FM99th') || ' Street'), 25,
             jsonb_build_array(((lat0 - 0.12 + i * 0.02) * 1e6)::int, ((lng0 - 0.13 + j * 0.004) * 1e6)::int, ((lat0 - 0.12 + (i + 1) * 0.02) * 1e6)::int, ((lng0 - 0.13 + j * 0.004) * 1e6)::int) from generate_series(0, 11) i, generate_series(0, 65) j) q) z;
  if _tr_road_finish(m) is not null then raise exception 'the demo road map did not load'; end if;
  update tr_road_maps set state = 'In use', used_by = spec, used_at = now() - interval '20 days' where id = m;

  -- a house every few hundred feet on the named streets, numbered as the demo families' addresses are
  insert into tr_address_files (source, made_on, credit, sample) values ('Made up for the demo', current_date - 30, 'These addresses do not exist', true) returning id into f;
  perform _tr_address_rows(f, jsonb_agg(jsonb_build_array(ns[s], null, null, nums, lats, lngs))) from (
    select s, jsonb_agg(h) nums, jsonb_agg(((lat0 - 0.05 + h * 0.00016) * 1e6)::int) lats, jsonb_agg(((lng0 - 0.13 + (12 + 6 * (s - 1)) * 0.004) * 1e6)::int + case when h % 2 = 0 then 250 else -250 end) lngs
      from generate_subscripts(ns, 1) s, generate_series(1, 600) h where h % 11 <> 0 group by s) q;
  update tr_address_files set state = 'In use', ready_at = now(), used_by = spec, used_at = now() - interval '20 days', streets = (select count(*) from tr_address_streets where file = f), points = (select sum(cardinality(numbers)) from tr_address_streets where file = f) where id = f;

  select location into lms from org_units where org_id = t and id = 'campus_lms';
  update tr_riders r set home_lat = null, home_lng = null, home_source = null where r.id in (
    select x.id from tr_riders x join student_guardians g on g.student = x.student and g.is_primary and g.active and not g.address_confidential join guardians a on a.id = g.guardian and a.address is not null
     where x.org_id = t and x.enrolled and x.campus is distinct from lms and x.sample and not exists (select 1 from tr_eligibility e where e.rider = x.id) and not exists (select 1 from tr_assignments e where e.rider = x.id) order by x.id limit 6);
  if lms is not null then
    perform _tr_measure(lms, null, false, 20);
    update tr_road_measures set sample = true, measured_by = spec, measured_at = now() - interval '18 days' where org_id = t;
  end if;
  for rt in select id, name from tr_routes where org_id = t and name like 'Route 1,%' loop
    dy := _tr_route_day(rt.id); select * into w from _tr_write_directions(m, dy);
    insert into tr_directions (route, version, name, miles, minutes, whole, legs, mark, source, credit, built_by, built_at, sample)
      values (rt.id, 1, rt.name || ', description 1', w.miles, w.minutes, w.whole, w.legs, _tr_day_mark(dy), 'Made up for the demo', 'These roads do not exist', spec, now() - interval '10 days', true);
  end loop;
end $seed$;
