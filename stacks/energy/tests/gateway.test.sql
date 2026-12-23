-- Energy Stack, phase 3 (0165): gateways, connections, discovered points, equipment, and the five fault rules.
-- Run: core/tests/run.sh stacks/energy/tests/gateway.test.sql
\set EVA '00000000-0000-0000-0000-0000000000e1'
\set MAX '00000000-0000-0000-0000-0000000000e2'
\set ORG 'a0000000-0000-0000-0000-000000000001'
select set_config('k12.org', :'ORG', false);
insert into auth.users (id) values (:'EVA'), (:'MAX');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'EVA', :'EVA', 'Eva Stone', 'Energy Manager', 3, 'eva@district.example'), (:'MAX', :'MAX', 'Max Reed', 'Energy Specialist', 2, 'max@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('energy', 'Energy Management', 'department', 'supt', :'EVA');
insert into role_assignments (person_id, department_id, role) values (:'EVA', 'energy', 'Manager'), (:'MAX', 'energy', 'Specialist');
update authority_rules set department = 'energy' where action like 'energy.%' and role_min is not null;
update settings set value = '"America/Chicago"' where key = 'district_timezone';

set role authenticated;
select set_config('request.jwt.claim.sub', :'MAX', false);
select t_ok(not t_allowed(create_gateway_enrollment('Mechanical room')), 'A Specialist cannot add a gateway');
select set_config('request.jwt.claim.sub', :'EVA', false);
select t_ok(t_allowed(save_energy_site('RBE', 'Main building', 80000)), 'A building');
select create_gateway_enrollment('Riverbend mechanical room') ->> 'code' as code \gset
select t_ok(:'code' ~ '^[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}$', 'The Manager gets a one-time setup code');
select t_ok(not t_allowed(save_energy_connection('RBE BACnet', 'bacnet_ip', null, '10.20.0.5:47808')), 'A real connection needs a gateway: the cloud does not reach into a building');
reset role;
select t_ok((select code_hash = encode(extensions.digest(:'code', 'sha256'), 'hex') from energy_gateway_enrollments), 'Only the code''s hash is stored');
-- what the edge function does on /enroll, with the service role
insert into energy_gateways (id, name, secret_hash, enrolled_at, last_seen) values ('9a000000-0000-0000-0000-000000000001', 'Riverbend mechanical room', repeat('a', 64), now(), now());
set role authenticated;
select t_ok(not t_allowed(save_energy_connection('RBE BACnet', 'bacnet_ip', '9a000000-0000-0000-0000-000000000001', 'bacnet://admin:hunter2@10.20.0.5')), 'An address that carries a password is refused');
select save_energy_connection('RBE BACnet', 'bacnet_ip', '9a000000-0000-0000-0000-000000000001', '10.20.0.5:47808', 300) ->> 'id' as conn \gset
select t_ok(:'conn' is not null and not t_allowed(save_energy_connection('Training simulator', 'simulator')), 'A BACnet connection on the gateway; a simulator is refused in a real district (0373)');
select current_setting('role') as was_role \gset
reset role;
insert into settings (key, value, basis) values ('demo_mode', 'true', 'Test') on conflict (org_id, key) do update set value = 'true';
set role :was_role;
select t_ok(t_allowed(save_energy_connection('Training simulator', 'simulator')), 'In a demo district it is allowed, and needs no gateway');
select t_ok(t_allowed(save_equipment('RBE', 'Main building', 'RTU-3', 'rtu', 'RTU-3', 'Rooms 101 to 118')) and not t_allowed(save_equipment('RBE', 'Main building', 'RTU-9', 'rtu', 'NO-SUCH-ASSET'))
        and not t_allowed(save_equipment('RBE', 'Main building', 'Thing', 'spaceship')), 'Equipment links to the asset Work Order keeps; an unknown asset or kind is refused');
select (x ->> 'id') as eq from jsonb_array_elements(energy_equipment_overview() -> 'equipment') x \gset

-- ===== the gateway talks (service role only) =====
do $$ begin
  begin perform energy_gateway_report('a0000000-0000-0000-0000-000000000001', '9a000000-0000-0000-0000-000000000001', '{}'); raise exception 'FAIL - a signed-in person called the gateway door'; exception when insufficient_privilege then null; end;
  begin perform 1 from point_readings; raise exception 'FAIL - the browser read point_readings'; exception when insufficient_privilege then null; end;
end $$;
reset role;
select t_ok((energy_gateway_config(:'ORG', '9a000000-0000-0000-0000-000000000001') ->> 'read_only')::boolean
        and jsonb_array_length(energy_gateway_config(:'ORG', '9a000000-0000-0000-0000-000000000001') -> 'connections') = 1
        and not (energy_gateway_config(:'ORG', '9a000000-0000-0000-0000-000000000001') -> 'connections' -> 0) ?| array['write', 'commands', 'setpoints'],
            'The gateway''s config is its connections to read, marked read only, with nothing to write');
select t_ok(energy_gateway_config(:'ORG', '9a000000-0000-0000-0000-0000000000ff') ? 'error', 'An unknown gateway gets nothing');
-- discovery: six points
select energy_gateway_report(:'ORG', '9a000000-0000-0000-0000-000000000001', jsonb_build_object('connections', jsonb_build_array(jsonb_build_object('id', :'conn', 'status', 'Connected')),
  'points', (select jsonb_agg(jsonb_build_object('connection', :'conn', 'address', a, 'name', nm, 'unit', u, 'writable', w)) from (values
     ('device:1201/binary-value:1', 'RTU-3 Fan Status', 'on/off', false), ('device:1201/analog-input:1', 'RTU-3 Zone Temp', 'degF', false), ('device:1201/analog-value:1', 'RTU-3 Zone SP', 'degF', true),
     ('device:1201/analog-output:1', 'RTU-3 Htg Valve', '%', true), ('device:1201/analog-output:2', 'RTU-3 Clg Valve', '%', true), ('device:1201/analog-input:9', 'RTU-3 kW', 'kW', false)) v(a, nm, u, w)))) as rep \gset
select t_ok((:'rep'::jsonb ->> 'points')::int = 6, 'Six points discovered');
set role authenticated;
select t_ok(jsonb_array_length(energy_equipment_overview() -> 'unmapped') = 6 and (select (c ->> 'status') = 'Connected' and (c ->> 'unmapped')::int = 6 from jsonb_array_elements(energy_equipment_overview() -> 'connections') c where c ->> 'name' = 'RBE BACnet'),
            'They wait, unmapped, for a person to say what they are');
select t_ok((select bool_and(t_allowed(map_energy_point((p ->> 'id')::uuid, :'eq', case p ->> 'name' when 'RTU-3 Fan Status' then 'run_status' when 'RTU-3 Zone Temp' then 'zone_temp' when 'RTU-3 Zone SP' then 'zone_setpoint'
              when 'RTU-3 Htg Valve' then 'heating_valve' when 'RTU-3 Clg Valve' then 'cooling_valve' else 'power_kw' end))) from jsonb_array_elements(energy_equipment_overview() -> 'unmapped') p), 'The Manager maps all six to RTU-3');
select t_ok(not t_allowed(map_energy_point((select (p ->> 'id')::uuid from jsonb_array_elements(energy_equipment_overview() -> 'equipment' -> 0 -> 'points') p limit 1), :'eq', 'run_status'))
         or (select count(*) from jsonb_array_elements(energy_equipment_overview() -> 'equipment' -> 0 -> 'points') p) = 6, 'One point per role on a piece of equipment');
reset role;

-- three days of 15-minute readings: the fan never stops, both valves sit open, the room runs 6 degrees warm
select energy_gateway_report(:'ORG', '9a000000-0000-0000-0000-000000000001', jsonb_build_object('readings', (select jsonb_agg(jsonb_build_object('connection', :'conn', 'address', a, 'at', t, 'value', v))
   from generate_series(now() - interval '3 days', now() - interval '5 minutes', interval '15 minutes') t,
        (values ('device:1201/binary-value:1', 1), ('device:1201/analog-input:1', 78), ('device:1201/analog-value:1', 72), ('device:1201/analog-output:1', 40), ('device:1201/analog-output:2', 55), ('device:1201/analog-input:9', 12)) v(a, v)))) as rep \gset
select t_ok((:'rep'::jsonb ->> 'readings')::int = 6 * 288 and (:'rep'::jsonb ->> 'not_stored')::int = 0, 'Three days of readings stored');
select energy_gateway_report(:'ORG', '9a000000-0000-0000-0000-000000000001', jsonb_build_object('readings', jsonb_build_array(
   jsonb_build_object('connection', :'conn', 'address', 'device:1201/analog-input:1', 'at', now() + interval '2 days', 'value', 70),
   jsonb_build_object('connection', :'conn', 'address', 'device:1201/analog-input:1', 'at', now(), 'value', 'DROP TABLE'),
   jsonb_build_object('connection', :'conn', 'address', 'device:9999/analog-input:1', 'at', now(), 'value', 70)))) as rep \gset
select t_ok((:'rep'::jsonb ->> 'readings')::int = 0 and (:'rep'::jsonb ->> 'not_stored')::int = 3, 'A reading from the future, one that is not a number and one for an unknown point are not stored');

set role authenticated;
select set_config('request.jwt.claim.sub', :'MAX', false);
select run_energy_detectors() \g /dev/null
create temp table ex as select x.* from jsonb_to_recordset(energy_command_center() -> 'exceptions') as x(kind text, severity text, est_monthly_cost numeric, equipment text, site text, evidence jsonb, sample boolean);
-- The setpoint check reads school hours only (weekdays, 8 to 2, district time) in the last 36 hours. From Saturday night to
-- Monday morning there are none, so it rightly raises nothing then, and this test expects three faults instead of four.
reset role;
select (count(*) >= 8) as school from generate_series(now() - interval '3 days', now() - interval '5 minutes', interval '15 minutes') t
 where t > now() - interval '36 hours' and extract(isodow from t at time zone 'America/Chicago') < 6 and extract(hour from t at time zone 'America/Chicago') between 8 and 14 \gset
set role authenticated;
select t_ok((select array_agg(kind order by kind) from ex) = array['equip_after_hours', 'sensor_stuck', 'simultaneous_heat_cool'] || case when :'school' then array['zone_off_setpoint'] else '{}'::text[] end,
            'The faults on RTU-3: running overnight, heating and cooling at once, a sensor that never moves, and off setpoint when the last 36 hours held school hours');
select t_ok((select bool_and(equipment = 'RTU-3' and not sample) from ex), 'Each names the equipment, and none is sample data');
select t_ok((select est_monthly_cost is null and (evidence ->> 'avg_kw')::numeric = 12 from ex where kind = 'equip_after_hours'), 'With no electricity bills on file the overnight fault has its kW and no invented dollar figure');
select t_ok((select evidence ->> 'note' like 'No dollar figure%' from ex where kind = 'simultaneous_heat_cool'), 'Heating against cooling carries no dollar figure');
select t_ok((run_energy_detectors() ->> 'raised_or_refreshed')::int = 3 + (:'school')::boolean::int and jsonb_array_length(energy_command_center() -> 'exceptions') = 3 + (:'school')::boolean::int, 'Running again refreshes the same faults');
reset role;
update energy_points set last_at = now() - interval '9 hours';
set role authenticated;
select run_energy_detectors() \g /dev/null
select t_ok(exists (select 1 from jsonb_array_elements(energy_command_center() -> 'exceptions') x where x ->> 'kind' = 'equip_no_data'), 'When its points go quiet the equipment is reported silent');

-- the simulator is labelled wherever it shows
select t_ok((select (c ->> 'sample')::boolean from jsonb_array_elements(energy_equipment_overview() -> 'connections') c where c ->> 'protocol' = 'simulator')
        and (select not (c ->> 'sample')::boolean from jsonb_array_elements(energy_equipment_overview() -> 'connections') c where c ->> 'protocol' = 'bacnet_ip'), 'A simulator connection is marked sample data; a real one is not');
select set_config('request.jwt.claim.sub', :'EVA', false);
select t_ok(t_allowed(revoke_energy_gateway('9a000000-0000-0000-0000-000000000001')), 'The Manager removes the gateway');
reset role;
select t_ok(energy_gateway_report(:'ORG', '9a000000-0000-0000-0000-000000000001', '{}') ? 'error' and (select secret_hash is null from energy_gateways), 'A removed gateway is refused and its secret is gone');
select t_ok(not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name like 'energy_%' and column_name ~ '(command|write_value|setpoint_to|desired)'),
            'No energy table has a column for a value to send to a building');
