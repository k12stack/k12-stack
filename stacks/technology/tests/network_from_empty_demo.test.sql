-- A real district's network map and cybersecurity page from nothing (0786): its campuses become places on the map, a found device is given
-- a campus and a kind and added as Not checked, a battery unit gets its row in Power, and nothing reads as healthy, live or met before
-- anything has been watched or entered. The demo's sample network keeps moving.
-- Run: core/tests/run.sh stacks/technology/tests/network_from_empty_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values ('23000000-0000-0000-0000-0000000000a1', 'owner@fromnothing-isd.example', now(), false);
select set_config('request.jwt.claims', '{"sub":"23000000-0000-0000-0000-0000000000a1","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"owner@fromnothing-isd.example","user_metadata":{"full_name":"Theo Owner"}}', false);
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
create function pg_temp.give() returns void language plpgsql security definer as $$ declare o uuid := (select id from public.organizations where slug = 'fromnothing-isd'); begin
  insert into public.role_capabilities (org_id, base, capability) select o, base, capability from public.role_capabilities where org_id = 'a0000000-0000-0000-0000-000000000001' on conflict do nothing; end $$;
create function pg_temp.req(p_check text) returns jsonb language sql as $$ select x from jsonb_array_elements(cyber_overview() -> 'live' -> 'results') x where x ->> 'check' = p_check $$;
create function pg_temp.place(p_key text) returns uuid language sql as $$ select (x ->> 'id')::uuid from jsonb_array_elements(net_discovery_state() -> 'places') x where x ->> 'key' = p_key $$;
create function pg_temp.site(p_key text) returns uuid language sql as $$ select (x ->> 'id')::uuid from jsonb_array_elements(net_topology() -> 'sites') x where x ->> 'key' = p_key $$;
create function pg_temp.found(p_name text) returns jsonb language sql as $$ select x from jsonb_array_elements(net_discovered_list(null, null, 'Pending', 300, 0) -> 'rows') x where x ->> 'hostname' = p_name $$;
-- What the collector's door writes for a district (supabase/functions/net-collector)
create function pg_temp.reported(p_schedule text, p_heard interval) returns void language plpgsql security definer as $$
declare o uuid := (select id from public.organizations where slug = 'fromnothing-isd'); r uuid; begin
  insert into public.net_discovery_config (org_id, schedule) values (o, p_schedule) on conflict (org_id) do update set schedule = p_schedule;
  delete from public.net_collectors where org_id = o;
  insert into public.net_collectors (org_id, name, enrolled_at, last_seen) values (o, 'Closet server', now() - interval '30 days', now() - p_heard);
  if exists (select 1 from public.net_discovery_runs where org_id = o) then return; end if;
  insert into public.net_discovery_runs (org_id, source, status, finished_at, found, new_count) values (o, 'Collector', 'Done', now(), 3, 3) returning id into r;
  insert into public.net_discovered (org_id, run, ip, hostname, model, kind, change, raw) values
    (o, r, '10.1.0.2', 'NES-MDF-SW1', 'CX 6300', 'Access switch', 'New', '{}'), (o, r, '10.1.0.3', 'mystery', null, null, 'New', '{}'),
    (o, r, '10.1.0.4', 'NES-UPS1', 'Smart-UPS', 'UPS', 'New', '{"ups": {"runtime_min": "42 minutes", "load_pct": "31"}}'); end $$;
select set_config('k12.org', '', false);
set role authenticated;
select t_ok(t_allowed(create_organization('FromNothing ISD', '{technology}', true)), 'A district signs up');
reset role; select pg_temp.give(); set role authenticated;
select pg_temp.hat('Director');
select t_ok(import_rows('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"},{"kind":"location","key":"ADM","name":"Administration"}]', true, 'x') ->> 'status' = 'Committed', 'with a school and an office');

-- ===== Before anything =====
select t_ok(not (net_overview() ->> 'watched')::boolean and net_overview() ->> 'health' is null and net_overview() ->> 'availability' is null, 'An empty network has no health to show');
select t_ok(pg_temp.req('mfa') ->> 'status' = 'Not entered' and pg_temp.req('policy') ->> 'status' = 'Not entered' and pg_temp.req('covered_devices') ->> 'status' = 'Not entered' and pg_temp.req('incident_48h') ->> 'status' = 'N/A',
  'and cybersecurity says nothing is entered yet, with incident duties not coming up');
select t_ok((cyber_overview() -> 'live' ->> 'required_met')::int = 0 or not exists (select 1 from jsonb_array_elements(cyber_overview() -> 'live' -> 'results') x where x ->> 'status' = 'Met'), 'so nothing is met');

-- ===== Sites =====
select pg_temp.reported('Daily', interval '20 hours');
select t_ok(net_discovery_state() #>> '{collectors,0,state}' = 'Online', 'A daily collector heard from 20 hours ago is online');
select pg_temp.reported('Hourly', interval '20 hours');
select t_ok(net_discovery_state() #>> '{collectors,0,state}' = 'Offline', 'an hourly one isn''t');
select pg_temp.reported('Weekly', interval '6 days');
select t_ok(net_discovery_state() #>> '{collectors,0,state}' = 'Online', 'and a weekly one is, for a week');
select t_ok(net_apply_discovered(array[(pg_temp.found('NES-MDF-SW1') ->> 'id')::uuid], 'apply') ->> 'skipped' = '1', 'A device with no campus isn''t added');
select t_ok(not t_allowed(net_save_sites('{}')) and jsonb_array_length(net_discovery_state() -> 'places') = 2, 'The district''s own places are offered');
select t_ok(t_allowed(net_save_sites(array[pg_temp.place('NES')], pg_temp.place('ADM'))), 'The Director puts them on the map');
select t_ok((select string_agg((x ->> 'key') || ':' || (x ->> 'kind'), ' ' order by x ->> 'key') from jsonb_array_elements(net_topology() -> 'sites') x) = 'ADM:Data center NES:Campus', 'with the main network room at the office');
select t_ok(pg_temp.found('NES-MDF-SW1') ->> 'site' = 'Northside Elementary' and pg_temp.found('mystery') ->> 'site_id' is null, 'and what waits for a campus finds it by its name');

-- ===== Found devices =====
select t_ok(t_allowed(net_place_discovered(array[(pg_temp.found('mystery') ->> 'id')::uuid], pg_temp.site('NES'), 'Server')) and not t_allowed(net_place_discovered(array[(pg_temp.found('mystery') ->> 'id')::uuid], null, 'Toaster')), 'The rest is given a campus and a kind');
select t_ok(net_apply_discovered(array(select (x ->> 'id')::uuid from jsonb_array_elements(net_discovered_list(null, null, 'Pending', 300, 0) -> 'rows') x), 'apply') ->> 'added' = '3', 'and all three go on the map');
select t_ok((net_overview() #>> '{counts,not_checked}')::int = 3 and (net_overview() #>> '{counts,up}')::int = 0 and not (net_overview() ->> 'watched')::boolean and net_overview() ->> 'health' is null, 'as Not checked: not up, and still no health to show');
select t_ok((net_search(null, null, null, 'Problems') ->> 'total')::int = 0 and (net_search(null, null, null, 'Not checked') ->> 'total')::int = 3, 'Not checked isn''t a problem');
select x ->> 'id' as ups from jsonb_array_elements(net_ups_list() -> 'rows') x \gset
select t_ok(net_ups_list() #>> '{rows,0,eval,projected_min}' = '42' and net_ups_list() #>> '{rows,0,capacity_va}' is null and net_ups_list() #>> '{rows,0,eval,rec,verdict}' = 'Add the battery date', 'The battery unit is in Power with the runtime it reported, and nothing made up');
select t_ok(t_allowed(net_save_ups(:'ups', 1500, current_date - 1500)) and not t_allowed(net_save_ups(:'ups', 1500, current_date + 1)), 'Its size and battery date are typed in');
select t_ok(net_ups_list() #>> '{rows,0,eval,rec,verdict}' = 'Replace battery', 'and the old battery is called');
select t_ok(t_allowed(net_set_maintenance(:'ups', true)) and t_allowed(net_set_maintenance(:'ups', false)), 'Maintenance goes on and off');
select t_ok(net_node(:'ups') #>> '{node,status}' = 'Not checked', 'and back to Not checked, not Up');
select t_ok(not (net_create_enrollment('Closet server') ? 'endpoint'), 'A setup code doesn''t point at someone else''s server');

-- ===== Cybersecurity once something is entered =====
select cyber_save_app(null, 'Staff notes', 'Demo Vendor', 'Staff', false, null, null, false, false, 'Approved');
select t_ok(pg_temp.req('dpa') ->> 'status' = 'Not entered' and pg_temp.req('consent') ->> 'status' = 'Not entered', 'One staff app doesn''t make the student rules met');
select cyber_save_metric('mfa_pct', 100, null, current_date - 200, 'email console');
select t_ok(pg_temp.req('mfa') ->> 'status' = 'At risk' and pg_temp.req('mfa') ->> 'detail' like '%more than 4 months old%', 'A number from 200 days ago doesn''t count as today''s');
select cyber_save_metric('mfa_pct', 100, null, current_date, 'email console');
select t_ok(pg_temp.req('mfa') ->> 'status' = 'Met', 'a fresh one does');
select cyber_record_evidence((pg_temp.req('covered_devices') ->> 'id')::uuid, 'Device report, none found', current_date);
select t_ok(pg_temp.req('covered_devices') ->> 'status' = 'Met', 'and a recorded check with no findings is met');

-- ===== The demo =====
reset role;
insert into auth.users (id, is_anonymous) values ('23000000-0000-0000-0000-0000000000d1', true);
insert into demo_sessions (auth_user_id, persona) values ('23000000-0000-0000-0000-0000000000d1', 'it_director');
select set_config('request.jwt.claims', '{"sub": "23000000-0000-0000-0000-0000000000d1", "role": "authenticated", "is_anonymous": true}', false), set_config('k12.org', '', false);
set role authenticated;
select t_ok((net_overview() ->> 'watched')::boolean and (net_overview() ->> 'health')::numeric > 80, 'The demo''s sample network has its health');
select net_demo_discover();
select net_apply_discovered(array(select (x ->> 'id')::uuid from jsonb_array_elements(net_discovered_list(null, 'New', 'Pending', 300, 0) -> 'rows') x), 'apply');
select t_ok((net_overview() #>> '{counts,not_checked}')::int = 9, 'What a sample discovery adds starts as Not checked');
reset role; update net_samples set at = at - interval '1 minute'; set role authenticated;
select net_tick();
select t_ok((net_overview() #>> '{counts,not_checked}')::int = 0, 'and the sample network starts moving it');
