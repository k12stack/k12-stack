-- Demo district: schedules, closeout, the capital plan and the facility plan (migrations 0470 to 0479). Every name, figure and
-- date is made up. Synthetic only; never run in a real district. Run after demo_sites.sql and demo_forecast.sql.
--   * pm_director plans five years: needs from Maintenance's records and from walks, unit costs, and money that does not cover
--     them all. pm_manager works closeout on the camera upgrade and loads the schedule for the Riverbend renovation twice.
-- Safe to run again: it stops when it has already run.
create or replace function pg_temp.dc_act(p_persona text) returns void language sql as $$ update demo_sessions set persona = p_persona where auth_user_id = 'd0000000-0000-0000-0000-0000000000fd' $$;
create or replace function pg_temp.dc_ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ->> 'allowed') = 'false' then raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result'); end if;
  return j;
end $$;
-- a small made-up schedule in Microsoft Project's own XML; slip moves the work not yet done
create or replace function pg_temp.dc_schedule(p_start date, p_slip int, p_asof date) returns text language sql as $$
  select '<?xml version="1.0" encoding="UTF-8"?><Project xmlns="http://schemas.microsoft.com/project"><Name>Riverbend renovation (synthetic)</Name><Tasks>' || string_agg(format('<Task><UID>%s</UID><Name>%s</Name><OutlineNumber>%s</OutlineNumber><Start>%sT08:00:00</Start><Finish>%sT17:00:00</Finish><PercentComplete>%s</PercentComplete><Milestone>%s</Milestone><Summary>%s</Summary><Critical>%s</Critical>%s</Task>',
      n, nm, wbs, s, e, case when e <= p_asof then 100 when s >= p_asof then 0 else round(100.0 * (p_asof - s) / greatest(1, e - s)) end, ms, su, cr, coalesce('<PredecessorLink><PredecessorUID>' || pr || '</PredecessorUID></PredecessorLink>', '')), '' order by n) || '</Tasks></Project>'
    from (select z.*, p_start + a + case when a > 170 then p_slip else 0 end s, p_start + b + case when b > 170 then p_slip else 0 end e from (values
      (1, 'Phase 1: classroom wing A', '1', 0, 300, 0, 1, 0, null::int), (2, 'Notice to proceed', '1.1', 0, 0, 1, 0, 1, null), (3, 'Remove hazardous materials, wing A', '1.2', 7, 45, 0, 0, 1, 2), (4, 'Demolition, wing A', '1.3', 40, 85, 0, 0, 1, 3), (5, 'Underslab plumbing', '1.4', 80, 120, 0, 0, 1, 4), (6, 'Metal studs and framing', '1.5', 110, 165, 0, 0, 1, 5),
      (7, 'Rooftop air handlers delivered', '1.6', 196, 196, 1, 0, 1, 6), (8, 'Ductwork and overhead rough-in', '1.7', 150, 215, 0, 0, 1, 6), (9, 'Electrical gear energized', '1.8', 224, 224, 1, 0, 1, 7), (10, 'Drywall and paint, wing A', '1.9', 205, 262, 0, 0, 1, 8), (11, 'Flooring and casework, wing A', '1.10', 250, 292, 0, 0, 1, 10), (12, 'Students move into wing A', '1.11', 300, 300, 1, 0, 1, 11),
      (13, 'Phase 2: classroom wing B', '2', 300, 610, 0, 1, 0, null), (14, 'Demolition, wing B', '2.1', 305, 350, 0, 0, 1, 12), (15, 'Framing and rough-in, wing B', '2.2', 345, 455, 0, 0, 1, 14), (16, 'Kitchen equipment set', '2.3', 470, 500, 0, 0, 0, 15), (17, 'Finishes, wing B', '2.4', 450, 575, 0, 0, 1, 15), (18, 'Fire marshal''s inspection', '2.5', 590, 590, 1, 0, 1, 17), (19, 'Substantial completion', '2.6', 725, 725, 1, 0, 1, 18), (20, 'Final completion', '2.7', 755, 755, 1, 0, 0, 19)) z(n, nm, wbs, a, b, ms, su, cr, pr)) q $$;
do $seed$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; uid constant uuid := 'd0000000-0000-0000-0000-0000000000fd'; p text := 'CP-DEMO1'; st date; td date; y int; pl text; x record; u uuid; n text; loc uuid;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'capital_plans') then return; end if;
  if exists (select 1 from capital_plans where org_id = t) then raise notice 'Capital plan demo already loaded; skipping.'; return; end if;
  if not exists (select 1 from demo_personas where key = 'pm_manager') or not exists (select 1 from capital_projects where org_id = t and id = p) then raise notice 'Load demo.sql first; skipping the capital plan demo.'; return; end if;
  td := _gov_today(); y := fiscal_year(); select starts into st from capital_projects where id = p;
  perform set_config('k12.sample', 'on', true);   -- our own made-up files (0548)
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'pm_manager') on conflict (auth_user_id) do update set persona = excluded.persona;

  -- ---------- The schedule, first as it was sent and then a month later, 24 days behind ----------
  perform pg_temp.dc_ok(load_schedule(p, greatest(st, td - 45), pg_temp.dc_schedule(st, 0, greatest(st, td - 45)), 'Riverbend schedule, first (synthetic).xml'), 'schedule');
  perform pg_temp.dc_ok(load_schedule(p, td - 4, pg_temp.dc_schedule(st, 24, td - 4), 'Riverbend schedule, update 2 (synthetic).xml'), 'schedule update');
  perform pg_temp.dc_ok(mark_key_date(p, '12', 'The bell schedule and buses change this day'), 'key date');

  -- ---------- Closeout: wing A opens in the spring, so the contractor has its list; and the camera upgrade is nearly done ----------
  perform pg_temp.dc_ok(start_closeout(p), 'closeout list');
  perform pg_temp.dc_ok(start_closeout('CP-DEMO4'), 'closeout');
  for x in select i.*, row_number() over (order by i.kind, i.title) r from closeout_items i where i.org_id = t and i.project = 'CP-DEMO4' loop
    if x.title in ('Roof warranty', 'Test and balance report', 'Fire alarm and sprinkler tests', 'Approved submittals and finish schedule') then perform pg_temp.dc_ok(decide_closeout_item(x.id, 'Not needed', 'Not part of a camera project'), 'not needed');
    elsif x.title = 'General warranty' then perform pg_temp.dc_ok(decide_closeout_item(x.id, 'Accepted', null, td - 320, td + 45), 'warranty');
    elsif x.title in ('Record drawings', 'Train the building''s staff', 'Keys and access cards') then perform pg_temp.dc_ok(decide_closeout_item(x.id, 'Accepted'), 'accepted');
    elsif x.title = 'Operation and maintenance manuals' then perform pg_temp.dc_ok(decide_closeout_item(x.id, 'Received'), 'received'); end if;
  end loop;
  select id into loc from records where org_id = t and kind = 'location' and key = 'RBE';
  for x in select * from (values ('CAM-SRV-1', 'Camera recorder, main (synthetic)', 'Security', 7, 18500, 180), ('CAM-SW-1', 'Camera network switch (synthetic)', 'Technology', 6, 6200, 365), ('CAM-UPS-1', 'Battery backup for the recorder (synthetic)', 'Electrical', 5, 2100, 180)) z(tag, nm, cat, life, cost, pm) loop
    perform pg_temp.dc_ok(save_handover_equipment('CP-DEMO4', x.tag, x.nm, loc, x.cat, 'Sample maker', 'Model ' || x.life, 'SN-' || x.cost, case when x.tag <> 'CAM-UPS-1' then td - 320 end, x.life, x.cost, x.pm, td + 45), 'equipment');
  end loop;

  -- ---------- What the buildings need, and a plan the money does not cover ----------
  perform pg_temp.dc_act('pm_director');
  perform pg_temp.dc_ok(save_unit_cost('Roof replacement', 'square foot', 24.50, extract(year from td)::int - 1, 'Bid opened for Cypress Creek (synthetic)'), 'unit');
  perform pg_temp.dc_ok(save_unit_cost('Classroom addition', 'square foot', 410, extract(year from td)::int, 'Architect''s estimate for Lakeview (synthetic)'), 'unit');
  perform pg_temp.dc_ok(save_unit_cost('Fire alarm replacement', 'square foot', 5.75, extract(year from td)::int, 'District estimate (synthetic)'), 'unit');
  for x in select * from (values ('FHS', 'Replace the fire alarm in the main building', 'Safety', 'Parts are no longer made for the panel.', null::numeric, 'Fire alarm replacement', 212000::numeric, 5, 4, 0, 1), ('OPM', 'Roof over the gym and cafeteria', 'Building condition', 'It leaks in three places after a hard rain.', null, 'Roof replacement', 48000, 2, 5, 0, 2),
      ('PGE', 'Six classrooms to take the place of portables', 'Rooms and space', 'Twelve classes meet in portables.', null, 'Classroom addition', 8400, 2, 1, 5, 4), ('LMS', 'Science rooms brought up to date', 'Learning', 'Two rooms have no working gas or fume hoods.', 1450000, null, null, 1, 2, 1, 5), ('RBE', 'Bus and parent drives kept apart', 'Site', 'Buses and cars share one drive at arrival.', 890000, null, null, 4, 1, 0, 0),
      ('CCE', 'Secure front entry', 'Safety', 'Visitors reach the hall before the office sees them.', 385000, null, null, 5, 1, 0, 1), ('FHS', 'Track resurfaced', 'Site', null, 620000, null, null, 1, 3, 0, 2), ('LMS', 'Band hall sound panels', 'Learning', null, 95000, null, null, 0, 1, 1, 3)) z(c, ti, k, d, cost, un, q, s1, s2, s3, s4) loop
    select id into u from unit_costs where org_id = t and name = x.un; select id into loc from records where org_id = t and kind = 'location' and key = x.c;
    if loc is not null then perform pg_temp.dc_ok(save_facility_need(loc, x.ti || ' (synthetic)', x.k, x.d, x.cost, u, x.q, x.s1, x.s2, x.s3, x.s4), 'need ' || x.ti); end if;
  end loop;
  perform pg_temp.dc_ok(find_facility_needs(), 'find');
  for x in select f.* from facility_needs f where f.org_id = t and f.status = 'Suggested' and f.cost is not null order by f.cost desc, f.id limit 3 loop
    perform pg_temp.dc_ok(save_facility_need(x.location, x.title, x.kind, null, null, null, null, x.safety, x.condition, x.space, x.learning, x.id), 'confirm');
  end loop;
  pl := pg_temp.dc_ok(save_capital_plan('Five years, no new bonds (synthetic)', y + 1, 5, 4.5, 'What the last three bids did (synthetic)'), 'plan') ->> 'id';
  for x in select * from (values (1, 1500000, 'Transfer from the general fund, and interest'), (2, 1500000, 'Transfer from the general fund'), (3, 1800000, 'Transfer, and the tax note'), (4, 1800000, 'Transfer, and the tax note'), (5, 2000000, 'Transfer, and the tax note')) z(i, a, s) loop perform pg_temp.dc_ok(set_plan_money(pl, y + x.i, x.a, x.s || ' (synthetic)'), 'money'); end loop;
  select id into n from facility_needs where org_id = t and title like 'Bus and parent drives%';
  perform pg_temp.dc_ok(pick_plan_need(pl, n, y + 1, 'The Board asked for it before the new bell schedule'), 'pick');
  for x in select r.id, r.key, c.students from records r join (values ('RBE', 560), ('CCE', 480), ('PGE', 420), ('LMS', 420), ('OPM', 400), ('FHS', 1100)) c(k, students) on c.k = r.key where r.org_id = t and r.kind = 'location' loop
    perform pg_temp.dc_ok(save_campus_capacity(x.id, x.students, td - 200, 'Architect''s count of rooms (synthetic)'), 'capacity');
  end loop;
  perform pg_temp.dc_ok(save_facility_plan_part('programs', 'Every elementary campus teaches prekindergarten to grade 5, with dual language at two. Career and technical programs are at the high school, with health science to be added in two years. Made up for the demo.', td - 90), 'part');
  perform pg_temp.dc_ok(save_facility_plan_part('site', 'Riverbend sits on 12 acres with one shared drive. Drainage is good. The north lot floods in a hard rain. Made up for the demo.', td - 120, (select id from records where org_id = t and kind = 'location' and key = 'RBE')), 'part');
  perform pg_temp.dc_ok(record_plan_presentation(td - 400, 'Presented with the bond update (synthetic)'), 'board');
  delete from demo_sessions where auth_user_id = uid; delete from auth.users where id = uid;
  raise notice 'Capital plan demo loaded.';
end $seed$;
