-- Demo district: job sites, drawings and contractors (migrations 0460 to 0463). Every name, figure and drawing is made up.
-- Synthetic only; never run in a real district. Run after demo.sql, demo_campus.sql and demo_business_screens.sql.
--   * pm_director runs the Riverbend Elementary renovation and checks what pm_manager marked fixed: two weeks of daily
--     reports, a walk's punch items, two site meetings, materials, four drawing sheets with pins, and one more report to sign.
--   * Contractor sign-in is on here, with sample terms. A visitor's own copy opens it as the first invited person.
-- Safe to run again: it stops when it has already run.
create or replace function pg_temp.ds_act(p_persona text) returns void language sql as $$ update demo_sessions set persona = p_persona where auth_user_id = 'd0000000-0000-0000-0000-0000000000fd' $$;
create or replace function pg_temp.ds_ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ->> 'allowed') = 'false' then raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result'); end if;
  return j;
end $$;
do $seed$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; uid constant uuid := 'd0000000-0000-0000-0000-0000000000fd'; p text := 'CP-DEMO1'; c text; d date; td date; i int := 0; r jsonb; m text; s uuid; doc uuid; x record; k uuid; mgr uuid;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'contractor_people') then return; end if;
  if exists (select 1 from field_reports where org_id = t) then raise notice 'Job site demo already loaded; skipping.'; return; end if;
  if not exists (select 1 from demo_personas where key = 'pm_manager') or not exists (select 1 from capital_projects where org_id = t and id = p) then raise notice 'Load demo.sql first; skipping the job site demo.'; return; end if;
  select id into c from construction_contracts where org_id = t and project = p and kind = 'Construction' order by id limit 1;
  td := _gov_today();
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'pm_director') on conflict (auth_user_id) do update set persona = excluded.persona;
  update settings set value = 'true' where org_id = t and key = 'contractor_portal';
  update settings set value = to_jsonb('Sample terms, for the demo only. A real district writes its own with its attorney. This sign-in is for you alone. Send only what belongs to your firm''s contract. The district keeps what you send with the project''s records.'::text) where org_id = t and key = 'contractor_terms';

  -- ---------- Two weeks of daily reports; one day is missing, and yesterday's is not signed ----------
  for d in select g::date from generate_series(td - 14, td - 1, interval '1 day') g where extract(isodow from g) < 6 order by g loop
    i := i + 1; if i = 4 then continue; end if;
    r := pg_temp.ds_ok(save_field_report(p, d, jsonb_build_object('weather', (array['Clear', 'Cloudy', 'Rain in the morning', 'Clear and cold'])[1 + i % 4], 'high', 58 + (i * 7) % 15, 'low', 41 + (i * 5) % 9,
      'work', (array['Hung drywall in the east classrooms. Set door frames in the main corridor.', 'Ran conduit above the ceiling grid in the library. Taped drywall in rooms 104 to 108.', 'Poured the ramp at the bus loop. Primed the east classrooms.', 'Set the rooftop unit curbs. Started ceiling grid in rooms 101 to 103.'])[1 + i % 4],
      'crews', format(E'Drywall, %s, %s\nElectrical, 6, 48\nCarpentry, 4, 32\nPlumbing, 3, 24', 10 + i % 3, (10 + i % 3) * 8), 'equipment', E'Scissor lift, 3\nForklift, 1', 'deliveries', case when i % 3 = 0 then E'Ceiling grid, 40' end,
      'delays', case when i % 4 = 2 then 'Rain kept the crew off the bus loop until noon.' end, 'delay_hours', case when i % 4 = 2 then '3' end, 'visitors', case when i % 5 = 1 then 'City inspector' end), c), 'report');
    if d < (select max(g::date) from generate_series(td - 14, td - 1, interval '1 day') g where extract(isodow from g) < 6) then perform pg_temp.ds_ok(sign_field_report(r ->> 'id'), 'sign'); end if;
  end loop;

  -- ---------- A walk: nine things found, some fixed, some closed ----------
  for x in select * from (values ('Punch item', 'Paint is thin above the chalk rail', 'Room 104, north wall', 6, 'Open', false), ('Punch item', 'Door does not latch', 'Room 106', -2, 'Open', false), ('Issue', 'Extension cord across the open corridor', 'East corridor by the library', 0, 'Open', true),
      ('Punch item', 'Ceiling tile is chipped', 'Room 102', 4, 'Fixed', false), ('Punch item', 'Outlet cover is missing', 'Room 108, by the sink', 3, 'Fixed', false), ('Observation', 'Material is stacked in front of the fire extinguisher', 'East corridor', 1, 'Closed', true),
      ('Punch item', 'Caulk is missing at the window', 'Room 101', 2, 'Closed', false), ('Punch item', 'Threshold sits high at the door', 'Main entry', 9, 'Open', false), ('Issue', 'Handrail bracket is loose', 'Bus loop ramp', 5, 'Open', false)) z(kind, title, place, due, st, safe) loop
    m := pg_temp.ds_ok(save_field_item(p, x.kind, x.title, null, x.place, c, td + x.due, x.safe), 'item') ->> 'id';
    if x.st in ('Fixed', 'Closed') then perform pg_temp.ds_act('pm_manager'); perform pg_temp.ds_ok(fix_field_item(m, 'Done and cleaned up.'), 'fix'); perform pg_temp.ds_act('pm_director'); end if;
    if x.st = 'Closed' then perform pg_temp.ds_ok(close_field_item(m, true), 'close'); end if;
  end loop;
  update field_items set created_at = now() - interval '6 days', closed_at = case when closed_at is not null then now() - interval '2 days' end where org_id = t;

  -- ---------- Two meetings ----------
  select person into mgr from demo_personas where key = 'pm_manager';
  m := pg_temp.ds_ok(save_site_meeting(p, 'Weekly site meeting', td - 7, '9:00 AM', 'Site trailer', 'District, architect, general contractor, electrical', E'Drywall is two days behind in the west wing.\nThe architect will answer the flooring question this week.\nThe next inspection is the above-ceiling walk.', null, true), 'meeting') ->> 'id';
  perform pg_temp.ds_ok(save_site_action(m, 'Send the revised schedule for the west wing', null, 'Gulf Coast Builders', td - 1), 'action');
  perform pg_temp.ds_ok(save_site_action(m, 'Confirm the move dates with the campus', mgr, null, td + 3), 'action');
  m := pg_temp.ds_ok(save_site_meeting(p, 'Above-ceiling walk', td + 2, '1:30 PM', 'East wing', 'District, city inspector, mechanical, electrical', null, null, true), 'meeting') ->> 'id';

  -- ---------- Materials with long lead times ----------
  perform pg_temp.ds_ok(save_site_material(p, 'Packaged rooftop units', td + 60, 18, td - 50, td + 74, null, 'The maker moved the ship date by two weeks.', (select id from submittals where org_id = t and project = p and title ilike 'Packaged rooftop%' limit 1), c), 'material');
  perform pg_temp.ds_ok(save_site_material(p, 'Door hardware for the secure vestibule', td + 75, 10, null, null, null, null, (select id from submittals where org_id = t and project = p and title ilike 'Door hardware%' limit 1), c), 'material');
  perform pg_temp.ds_ok(save_site_material(p, 'Luxury vinyl tile', td + 40, 5, td - 10, td + 24, null, null, (select id from submittals where org_id = t and project = p and title ilike 'Luxury vinyl%' limit 1), c), 'material');
  perform pg_temp.ds_ok(save_site_material(p, 'Structural steel', td - 30, 12, td - 130, td - 34, td - 35, null, (select id from submittals where org_id = t and project = p and title ilike 'Structural steel%' limit 1), c), 'material');

  -- ---------- Four sheets (the sample drawings ship with the website, app/samples), one of them reissued ----------
  for x in select * from (values ('A-101', 'First floor plan, east wing', 'Architectural', 'Issued for construction', 120, 'a-101'), ('A-101', 'First floor plan, east wing', 'Architectural', 'Addendum 2', 20, 'a-101-2'), ('E-101', 'First floor power plan', 'Electrical', 'Issued for construction', 120, 'e-101'), ('C-100', 'Site and paving plan', 'Civil', 'Issued for construction', 120, 'c-100')) z(num, title, disc, issue, ago, f) loop
    insert into documents (org_id, title, kind, sha256, storage_path) values (t, x.num || ' ' || x.title || ', ' || x.issue, 'drawing', encode(sha256(convert_to('k12stack sample drawing ' || x.f, 'UTF8')), 'hex'), 'sample/' || x.f || '.pdf') on conflict (org_id, sha256) do update set title = excluded.title returning id into doc;
    s := (pg_temp.ds_ok(add_drawing_sheet(p, doc, x.num, x.title, x.disc, x.issue, td - x.ago), 'sheet') ->> 'id')::uuid;
    if x.f = 'a-101' then
      perform pg_temp.ds_ok(add_drawing_mark(s, '[[0.735,0.43]]', 'pin', 'Which way does the vestibule door swing?', 'question', 1, c), 'pin'); perform pg_temp.ds_ok(add_drawing_mark(s, '[[0.49,0.35]]', 'pin', 'Patch the wall at the old thermostat', 'item', 1, c), 'pin');
    elsif x.f = 'e-101' then perform pg_temp.ds_ok(add_drawing_mark(s, '[[0.235,0.46],[0.265,0.445],[0.295,0.46],[0.295,0.485],[0.265,0.50],[0.235,0.485],[0.235,0.46]]', 'cloud', 'Check the panel schedule here'), 'cloud'); end if;
  end loop;
  perform pg_temp.ds_ok(save_model_link(p, 'East wing model (demo)', 'https://k12stack.org'), 'model');

  -- ---------- The firm's own people, and what it paid its subcontractors ----------
  perform pg_temp.ds_ok(invite_contractor(c, 'Marisol Trent (demo)', 'marisol.trent@gulfcoastbuilders.example', td + 240), 'invite');
  perform pg_temp.ds_ok(invite_contractor(c, 'Owen Pike (demo)', 'owen.pike@gulfcoastbuilders.example', td + 120), 'invite');
  update contractor_people set first_in = now() - interval '20 days', terms_at = now() - interval '20 days', terms_hash = _contractor_hash() where org_id = t and email like 'marisol%' returning id into k;
  for x in select * from (values ('Bayou Electric (demo)', 'Electrical', 640000, true, 'Regional certification agency, SB-4471 (made up)'), ('Lone Pine Drywall (demo)', 'Drywall and ceilings', 710000, true, 'Regional certification agency, SB-2093 (made up)'), ('Coastal Mechanical (demo)', 'Heating and cooling', 1180000, false, null), ('Prairie Concrete (demo)', 'Concrete', 540000, true, 'Regional certification agency, SB-3315 (made up)')) z(firm, work, amt, small, cert) loop
    for i in 1..3 loop perform pg_temp.ds_ok(save_sub_payment(c, (date_trunc('month', td) - make_interval(months => i))::date, x.firm, round(x.amt * (0.85 + 0.1 * i), -3), x.small, x.cert, x.work), 'sub'); end loop;
  end loop;
  delete from email_outbox where org_id = t and kind = 'contractor_invite';
  delete from demo_sessions where auth_user_id = uid; delete from auth.users where id = uid;
  raise notice 'Job site demo loaded.';
end $seed$;
