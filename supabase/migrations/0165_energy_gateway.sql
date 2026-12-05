-- 0165 Energy Stack, phase 3: the site gateway, equipment and fault rules (docs/work-orders/2026-12-05-energy.md).
--
-- A small program inside the district (gateway/) reads building equipment over BACnet/IP, Modbus TCP or MQTT and sends
-- what it reads here, outbound only. This migration is the receiving side: gateways and their one-time setup codes,
-- connections, the points a connection found, the equipment those points belong to, their readings, and five rules that
-- turn readings into exceptions on the same ranked list as everything else.
--
-- READ ONLY, by construction:
--   * There is no table, column or function here that holds a value to send to a building. The gateway's reply to a
--     report is a count. Its config is the list of connections to read.
--   * `writable_at_source` records that the controller would accept a write. It is information for a person, not a
--     switch: nothing reads it to decide to write.
--   * Device passwords and keys never come here. They stay in the gateway's own environment, inside the district.
-- A connection whose protocol is `simulator` is sample data and is labelled so everywhere, in any district.

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select 'energy.gateway.manage', 'Manager', null, 'Energy Management: Manager and above add or remove a site gateway and its connections', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'energy.gateway.manage');
update authority_rules set department = 'energy' where action = 'energy.gateway.manage' and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'energy');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Energy', v.label, 'number', 'department:energy'
  from organizations o, (values
  ('energy_zone_drift_deg', '4'::jsonb, 'A district choice. No law sets it. A room this many degrees from its setpoint through most of a school day is reported.', 'Degrees between a room and its setpoint that raise an exception'),
  ('energy_night_start_hour', '22'::jsonb, 'A district choice. No law sets it. Equipment running between this hour and the morning hour is reported. Building schedules replace this in a later phase.', 'Hour the building is expected to be empty from (0 to 23)'),
  ('energy_night_end_hour', '4'::jsonb, 'A district choice. No law sets it.', 'Hour the building is expected to be empty until (0 to 23)')
  ) v(key, value, basis, label)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ the equipment catalogue (global)
-- Universal data: kinds of building equipment and the readings each usually has. Names follow Project Haystack's
-- marker tags where one exists; this is a starter list, not that project's full ontology. The same for every district
-- and written only by migrations. A district's own equipment and points are behind the wall.
create table energy_equipment_types (key text primary key, label text not null, haystack text[] not null default '{}', sort int not null default 0);
create table energy_point_roles (key text primary key, label text not null, unit_hint text, haystack text[] not null default '{}', sort int not null default 0);
insert into energy_equipment_types (key, label, haystack, sort) values
  ('ahu', 'Air handling unit', '{ahu,equip}', 1), ('rtu', 'Rooftop unit', '{ahu,rooftop,equip}', 2), ('vav', 'VAV box', '{vav,equip}', 3),
  ('chiller', 'Chiller', '{chiller,equip}', 4), ('boiler', 'Boiler', '{boiler,equip}', 5), ('pump', 'Pump', '{pump,equip}', 6),
  ('cooling_tower', 'Cooling tower', '{coolingTower,equip}', 7), ('heat_pump', 'Heat pump', '{heatPump,equip}', 8), ('exhaust_fan', 'Exhaust fan', '{fan,exhaust,equip}', 9),
  ('lighting', 'Lighting panel or zone', '{lighting,equip}', 10), ('meter', 'Electric, gas or water meter', '{meter,equip}', 11), ('other', 'Other equipment', '{equip}', 99);
insert into energy_point_roles (key, label, unit_hint, haystack, sort) values
  ('run_status', 'Running (on or off)', 'on/off', '{run,sensor}', 1), ('zone_temp', 'Room temperature', '°F', '{zone,air,temp,sensor}', 2),
  ('zone_setpoint', 'Room temperature setpoint', '°F', '{zone,air,temp,sp}', 3), ('supply_air_temp', 'Supply air temperature', '°F', '{discharge,air,temp,sensor}', 4),
  ('return_air_temp', 'Return air temperature', '°F', '{return,air,temp,sensor}', 5), ('outside_air_temp', 'Outside air temperature', '°F', '{outside,air,temp,sensor}', 6),
  ('heating_valve', 'Heating valve or stage (%)', '%', '{heating,valve,cmd}', 7), ('cooling_valve', 'Cooling valve or stage (%)', '%', '{cooling,valve,cmd}', 8),
  ('damper', 'Outside air damper (%)', '%', '{outside,damper,cmd}', 9), ('fan_speed', 'Fan speed (%)', '%', '{fan,speed,cmd}', 10),
  ('power_kw', 'Power (kW)', 'kW', '{elec,power,sensor}', 11), ('energy_kwh', 'Energy (kWh)', 'kWh', '{elec,energy,sensor}', 12),
  ('flow', 'Flow', null, '{flow,sensor}', 13), ('occupancy', 'Occupied (yes or no)', 'on/off', '{occupied,sensor}', 14), ('other', 'Other', null, '{point}', 99);
alter table energy_equipment_types enable row level security; alter table energy_point_roles enable row level security;
create policy read_all on energy_equipment_types for select to authenticated using (true);
create policy read_all on energy_point_roles for select to authenticated using (true);
grant select on energy_equipment_types, energy_point_roles to authenticated;

-- ------------------------------------------------------------------ district tables
create table energy_gateways (
  id uuid primary key default gen_random_uuid(), name text not null, secret_hash text, version text, host_info text,
  enrolled_at timestamptz, last_seen timestamptz, revoked_at timestamptz, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table energy_gateway_enrollments (
  id uuid primary key default gen_random_uuid(), code_hash text not null unique, name text not null, expires_at timestamptz not null, used_at timestamptz,
  gateway uuid references energy_gateways(id) on delete set null, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table energy_connections (
  id uuid primary key default gen_random_uuid(),
  gateway uuid references energy_gateways(id), name text not null,
  protocol text not null check (protocol in ('bacnet_ip', 'modbus_tcp', 'mqtt', 'simulator')),
  address text,                                   -- host and port, broker address, or device instance. Never a password.
  poll_seconds int not null default 300 check (poll_seconds between 30 and 3600), enabled boolean not null default true,
  status text not null default 'Not yet connected' check (status in ('Not yet connected', 'Connected', 'Error')), last_ok timestamptz, last_error text,
  check (protocol = 'simulator' or gateway is not null)
);
create table energy_equipment (
  id uuid primary key default gen_random_uuid(),
  site uuid not null references energy_sites(id), type text not null references energy_equipment_types(key), name text not null,
  asset uuid references records(id),              -- the asset record Work Order keeps, when there is one
  parent uuid references energy_equipment(id), serves text
);
create table energy_points (
  id uuid primary key default gen_random_uuid(),
  connection uuid not null references energy_connections(id), address text not null, name text, unit text,
  equipment uuid references energy_equipment(id), role text references energy_point_roles(key),
  writable_at_source boolean not null default false,
  last_value numeric, last_at timestamptz, discovered_at timestamptz not null default now(), mapped_by uuid references people(id)
);
create table point_readings (point uuid not null references energy_points(id) on delete cascade, at timestamptz not null, value numeric not null, primary key (point, at));
select _org_table(t) from unnest(array['energy_gateways', 'energy_gateway_enrollments', 'energy_connections', 'energy_equipment', 'energy_points', 'point_readings']::regclass[]) t;
select _legal_hold_guard_on('energy_equipment');
create unique index energy_points_one on energy_points (org_id, connection, address);
create unique index energy_equipment_one on energy_equipment (org_id, site, lower(name));
create index on point_readings (at); create index on energy_points (equipment);
revoke select on energy_gateways, energy_gateway_enrollments, energy_connections, energy_equipment, energy_points, point_readings from authenticated;
grant all on energy_gateways, energy_gateway_enrollments to service_role;
-- A sandbox copy mints its own codes and secrets, so a copied gateway can never sign in (the 0102 pattern).
create trigger energy_gateway_enrollments_fresh before insert on energy_gateway_enrollments for each row execute function _clone_fresh_token('code_hash');
create trigger energy_gateways_fresh before insert on energy_gateways for each row execute function _clone_fresh_token('secret_hash');

-- exceptions can now be about a piece of equipment
alter table energy_exceptions add column equipment uuid references energy_equipment(id);
drop index energy_exceptions_open;
create unique index energy_exceptions_open on energy_exceptions (org_id, kind, coalesce(bill, meter, account, equipment)) where status in ('Open', 'Acknowledged', 'In progress');

-- ------------------------------------------------------------------ gateways and connections (Manager and above)
create or replace function create_gateway_enrollment(p_name text) returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare a jsonb := authorize('energy.gateway.manage', 'energy'); code text := ''; alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; i int; b bytea;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_name), '') = '' then return refuse('energy.gateway.manage', 'Name the gateway, for example "Founders High mechanical room".'); end if;
  if (select count(*) from energy_gateway_enrollments where used_at is null and expires_at > now()) >= 5 then
    return refuse('energy.gateway.manage', 'Five setup codes are already waiting. Use one or let them expire.'); end if;
  b := gen_random_bytes(12);
  for i in 0..11 loop code := code || substr(alphabet, (get_byte(b, i) % 32) + 1, 1); if i in (3, 7) then code := code || '-'; end if; end loop;
  insert into energy_gateway_enrollments (code_hash, name, expires_at, created_by) values (encode(digest(code, 'sha256'), 'hex'), left(trim(p_name), 80), now() + interval '1 hour', current_person_id());
  return a || jsonb_build_object('code', code, 'expires_at', now() + interval '1 hour', 'note', 'Shown once. It works one time, for one hour.');
end $$;

create or replace function revoke_energy_gateway(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.gateway.manage', 'energy');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update energy_gateways set revoked_at = now(), secret_hash = null where id = p_id and revoked_at is null;
  if not found then return refuse('energy.gateway.manage', 'No such gateway.'); end if;
  update energy_connections set enabled = false where gateway = p_id;
  return a;
end $$;

create or replace function save_energy_connection(p_name text, p_protocol text, p_gateway uuid default null, p_address text default null, p_poll_seconds int default 300, p_enabled boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.gateway.manage', 'energy'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_name), '') = '' or p_protocol not in ('bacnet_ip', 'modbus_tcp', 'mqtt', 'simulator') then
    return refuse('energy.gateway.manage', 'A connection needs a name and a protocol: bacnet_ip, modbus_tcp, mqtt or simulator.'); end if;
  if p_protocol <> 'simulator' and not exists (select 1 from energy_gateways where id = p_gateway and revoked_at is null) then
    return refuse('energy.gateway.manage', 'Pick the gateway that will read this equipment. A gateway runs inside the district; the cloud does not reach into a building.'); end if;
  if p_address ~* '(password|passwd|secret|token|key)\s*[=:]' or p_address ~ '://[^/@\s]+:[^/@\s]+@' then
    return refuse('energy.gateway.manage', 'Leave passwords and keys out of the address. They stay on the gateway.'); end if;
  if coalesce(p_poll_seconds, 300) not between 30 and 3600 then return refuse('energy.gateway.manage', 'Read between every 30 seconds and every hour.'); end if;
  select id into id_ from energy_connections where lower(name) = lower(trim(p_name));
  if id_ is null then
    insert into energy_connections (gateway, name, protocol, address, poll_seconds, enabled) values (p_gateway, trim(p_name), p_protocol, nullif(trim(p_address), ''), coalesce(p_poll_seconds, 300), coalesce(p_enabled, true)) returning id into id_;
  else
    update energy_connections set gateway = p_gateway, protocol = p_protocol, address = nullif(trim(p_address), ''), poll_seconds = coalesce(p_poll_seconds, 300), enabled = coalesce(p_enabled, true) where id = id_;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function save_equipment(p_location_key text, p_site text, p_name text, p_type text, p_asset_key text default null, p_serves text default null, p_parent text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.setup', 'energy'); s uuid; id_ uuid; ast uuid; par uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select e.id into s from energy_sites e join records r on r.id = e.location where r.key = trim(p_location_key) and lower(e.name) = lower(trim(p_site));
  if s is null then return refuse('energy.setup', 'That building isn''t set up yet.'); end if;
  if coalesce(trim(p_name), '') = '' or not exists (select 1 from energy_equipment_types where key = p_type) then return refuse('energy.setup', 'Equipment needs a name and a kind from the list.'); end if;
  if nullif(trim(p_asset_key), '') is not null then
    select id into ast from records where kind = 'asset' and key = trim(p_asset_key);
    if ast is null then return refuse('energy.setup', 'That asset isn''t in the district''s records. Leave it blank, or add the asset in Work Order first.'); end if;
  end if;
  if nullif(trim(p_parent), '') is not null then
    select id into par from energy_equipment where site = s and lower(name) = lower(trim(p_parent));
    if par is null then return refuse('energy.setup', 'The equipment this one sits under isn''t on file at that building.'); end if;
  end if;
  insert into energy_equipment (site, type, name, asset, serves, parent) values (s, p_type, trim(p_name), ast, nullif(trim(p_serves), ''), par)
  on conflict (org_id, site, lower(name)) do update set type = excluded.type, asset = coalesce(excluded.asset, energy_equipment.asset), serves = coalesce(excluded.serves, energy_equipment.serves), parent = excluded.parent
  returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

-- Say what a discovered point is: which equipment it belongs to and what it measures. Null equipment un-maps it.
create or replace function map_energy_point(p_point uuid, p_equipment uuid, p_role text, p_unit text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.setup', 'energy');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_equipment is not null and (not exists (select 1 from energy_equipment where id = p_equipment) or not exists (select 1 from energy_point_roles where key = p_role)) then
    return refuse('energy.setup', 'Pick the equipment and what the point measures.'); end if;
  if p_equipment is not null and p_role <> 'other' and exists (select 1 from energy_points where equipment = p_equipment and role = p_role and id <> p_point) then
    return refuse('energy.setup', 'That equipment already has a point for this. Un-map the other one first, or use Other.'); end if;
  update energy_points set equipment = p_equipment, role = case when p_equipment is null then null else p_role end, unit = coalesce(nullif(trim(p_unit), ''), unit), mapped_by = current_person_id() where id = p_point;
  if not found then return refuse('energy.setup', 'No such point.'); end if;
  return a;
end $$;

-- ------------------------------------------------------------------ what a gateway sends (the edge function calls these)
-- The edge function proves the gateway (id and secret against the stored hash) and passes its district. These run only
-- for the service role. p_payload: {"connections":[{"id","status","error"}], "points":[{"connection","address","name",
-- "unit","writable"}], "readings":[{"connection","address","at","value"}]}. Nothing is returned for the gateway to act on.
create or replace function energy_gateway_config(p_org uuid, p_gateway uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  update energy_gateways set last_seen = now() where id = p_gateway and revoked_at is null;
  if not found then return jsonb_build_object('error', 'Unknown or revoked gateway.'); end if;
  return jsonb_build_object('read_only', true, 'connections', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'protocol', protocol, 'address', address, 'poll_seconds', poll_seconds)), '[]')
           from energy_connections where gateway = p_gateway and enabled));
end $$;

create or replace function energy_gateway_report(p_org uuid, p_gateway uuid, p_payload jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare np int := 0; nr int := 0; skipped int := 0; cx jsonb;
begin
  perform set_config('k12.org', p_org::text, true);
  update energy_gateways set last_seen = now() where id = p_gateway and revoked_at is null;
  if not found then return jsonb_build_object('error', 'Unknown or revoked gateway.'); end if;
  if jsonb_array_length(coalesce(p_payload -> 'readings', '[]')) > 50000 or jsonb_array_length(coalesce(p_payload -> 'points', '[]')) > 20000 then
    return jsonb_build_object('error', 'Too much in one report. Send up to 50,000 readings and 20,000 points at a time.'); end if;
  for cx in select * from jsonb_array_elements(coalesce(p_payload -> 'connections', '[]')) loop
    update energy_connections set status = case when cx ->> 'status' = 'Connected' then 'Connected' else 'Error' end,
           last_ok = case when cx ->> 'status' = 'Connected' then now() else last_ok end, last_error = case when cx ->> 'status' = 'Connected' then null else left(cx ->> 'error', 300) end
     where id = (cx ->> 'id')::uuid and gateway = p_gateway;
  end loop;
  -- points the gateway found: new ones wait, unmapped, for a person to say what they are
  insert into energy_points (connection, address, name, unit, writable_at_source)
    select c.id, left(x ->> 'address', 200), left(x ->> 'name', 200), left(x ->> 'unit', 40), coalesce((x ->> 'writable')::boolean, false)
      from jsonb_array_elements(coalesce(p_payload -> 'points', '[]')) x join energy_connections c on c.id = (x ->> 'connection')::uuid and c.gateway = p_gateway
     where nullif(x ->> 'address', '') is not null
  on conflict (org_id, connection, address) do update set name = coalesce(excluded.name, energy_points.name), unit = coalesce(energy_points.unit, excluded.unit), writable_at_source = excluded.writable_at_source;
  get diagnostics np = row_count;
  -- readings: only for points on this gateway's own connections, only numbers, never from the future
  with r as (select p.id point, (x ->> 'at')::timestamptz at, (x ->> 'value')::numeric value
               from jsonb_array_elements(coalesce(p_payload -> 'readings', '[]')) x
               join energy_connections c on c.id = (x ->> 'connection')::uuid and c.gateway = p_gateway
               join energy_points p on p.connection = c.id and p.address = x ->> 'address'
              where (x ->> 'value') ~ '^-?[0-9]+(\.[0-9]+)?$' and (x ->> 'at')::timestamptz <= now() + interval '5 minutes'),
       ins as (insert into point_readings (point, at, value) select point, at, value from r on conflict (point, at) do nothing returning point, at, value)
  select count(*) into nr from ins;
  update energy_points p set last_value = l.value, last_at = l.at
    from (select distinct on (point) point, at, value from point_readings where at > now() - interval '2 days' order by point, at desc) l
   where l.point = p.id and (p.last_at is null or l.at > p.last_at);
  skipped := jsonb_array_length(coalesce(p_payload -> 'readings', '[]')) - nr;
  return jsonb_build_object('points', np, 'readings', nr, 'not_stored', skipped);
end $$;
revoke all on function energy_gateway_config(uuid, uuid), energy_gateway_report(uuid, uuid, jsonb) from public, anon, authenticated;
grant execute on function energy_gateway_config(uuid, uuid), energy_gateway_report(uuid, uuid, jsonb) to service_role;

-- ------------------------------------------------------------------ fault rules
create or replace function _energy_raise_equipment(p_kind text, p_equipment uuid, p_title text, p_description text, p_cause text, p_action text, p_severity text, p_cost numeric, p_confidence numeric, p_evidence jsonb, p_sample boolean)
returns uuid language plpgsql security definer set search_path = public as $$
declare id_ uuid; s uuid; head uuid;
begin
  if p_cost is not null and p_cost < _energy_num('energy_min_exception_dollars', 50) then p_cost := null; end if;   -- too small to put a number on; the fault still stands
  if exists (select 1 from energy_exceptions where kind = p_kind and equipment = p_equipment and status in ('Resolved', 'Dismissed') and closed_at > now() - interval '7 days') then return null; end if;
  select site into s from energy_equipment where id = p_equipment;
  select id into id_ from energy_exceptions where kind = p_kind and equipment = p_equipment and status in ('Open', 'Acknowledged', 'In progress');
  if id_ is null then
    insert into energy_exceptions (kind, site, equipment, title, description, likely_cause, recommended_action, severity, est_monthly_cost, confidence, evidence, sample)
      values (p_kind, s, p_equipment, p_title, p_description, p_cause, p_action, p_severity, round(p_cost, 0), p_confidence, coalesce(p_evidence, '{}'), coalesce(p_sample, false)) returning id into id_;
    perform _publish('energy.exception.raised', jsonb_build_object('exception', id_, 'kind', p_kind, 'site', s, 'equipment', p_equipment, 'severity', p_severity), null);
    if p_severity in ('High', 'Critical') then
      select head_person into head from org_units where id = 'energy';
      if head is not null then perform notify(head, 'energy.exception', jsonb_build_object('title', p_title, 'site', coalesce(_energy_site_label(s), 'District'), 'action', coalesce(p_action, '')), null); end if;
    end if;
  else
    update energy_exceptions set last_seen = now(), description = p_description, severity = p_severity, est_monthly_cost = round(p_cost, 0), confidence = p_confidence, evidence = coalesce(p_evidence, '{}') where id = id_;
  end if;
  return id_;
end $$;
revoke all on function _energy_raise_equipment(text, uuid, text, text, text, text, text, numeric, numeric, jsonb, boolean) from public, anon, authenticated;

-- Five rules on mapped points. Each needs the roles it names; equipment without them is skipped, not guessed at.
create or replace function _energy_detect_equipment() returns int language plpgsql security definer set search_path = public as $$
declare tz text := _energy_tz(); e record; n int := 0; id_ uuid; a numeric; b numeric; k int; t int;
        n0 int := _energy_num('energy_night_start_hour', 22)::int; n1 int := _energy_num('energy_night_end_hour', 4)::int; drift numeric := _energy_num('energy_zone_drift_deg', 4);
        quiet numeric := _energy_num('energy_missing_hours', 6); rate numeric; label text;
begin
  select sum(bl.amount) / nullif(sum(bl.usage), 0) into rate from utility_bills bl join utility_accounts ac on ac.id = bl.account where ac.commodity = 'electricity' and bl.usage > 0 and bl.period_end > current_date - 400;
  for e in select q.*, _energy_site_label(q.site) site_label, ty.label type_label,
                  (select bool_or(c.protocol = 'simulator') from energy_points p join energy_connections c on c.id = p.connection where p.equipment = q.id) sim,
                  (select id from energy_points p where p.equipment = q.id and p.role = 'run_status') p_run, (select id from energy_points p where p.equipment = q.id and p.role = 'power_kw') p_kw,
                  (select id from energy_points p where p.equipment = q.id and p.role = 'heating_valve') p_heat, (select id from energy_points p where p.equipment = q.id and p.role = 'cooling_valve') p_cool,
                  (select id from energy_points p where p.equipment = q.id and p.role = 'zone_temp') p_zone, (select id from energy_points p where p.equipment = q.id and p.role = 'zone_setpoint') p_sp,
                  (select max(last_at) from energy_points p where p.equipment = q.id) last_at
             from energy_equipment q join energy_equipment_types ty on ty.key = q.type
            where exists (select 1 from energy_points p where p.equipment = q.id) loop
    label := format('%s at %s', e.name, e.site_label);

    -- 1. nothing heard from any of its points
    if e.last_at is null or e.last_at < now() - make_interval(hours => quiet::int) then
      id_ := _energy_raise_equipment('equip_no_data', e.id, format('No data from %s', label),
        format('The last reading from any point on this %s arrived %s. Its other checks cannot run until data returns.', lower(e.type_label), coalesce(to_char(e.last_at at time zone tz, 'Mon FMDD at HH12:MI AM'), 'never')),
        'The controller, the network between it and the gateway, or the gateway itself is down.', 'Check the connection on the Equipment screen, then the gateway.', 'Medium', null, 0.9,
        jsonb_build_object('last_reading', e.last_at), e.sim);
      if id_ is not null then n := n + 1; end if;
      continue;
    end if;

    -- 2. running through the hours the building is expected to be empty, three nights running
    if e.p_run is not null then
      select count(*) filter (where value > 0), count(*), count(distinct (at at time zone tz - interval '12 hours')::date) into k, t, b from point_readings r
       where r.point = e.p_run and r.at > now() - interval '3 days'
         and (extract(hour from r.at at time zone tz) >= n0 or extract(hour from r.at at time zone tz) < n1);
      if t >= 12 and b >= 2 and k >= t * 0.8 then
        a := null;
        if e.p_kw is not null then
          select avg(value) into a from point_readings r where r.point = e.p_kw and r.at > now() - interval '3 days' and (extract(hour from r.at at time zone tz) >= n0 or extract(hour from r.at at time zone tz) < n1);
        end if;
        id_ := _energy_raise_equipment('equip_after_hours', e.id, format('%s is running overnight', label),
          format('Between %s:00 and %s:00 over the last three nights this %s was running in %s of %s readings.%s', n0, n1, lower(e.type_label), k, t, case when a is not null then format(' It drew about %s kW.', round(a, 1)) else '' end),
          'An override left in hand, a schedule that was never set, or a failed occupancy sensor.', 'Check the unit''s schedule and overrides at the controller. Releasing an override is done there, by a person.', 'High',
          case when a is not null and rate is not null then a * ((24 - n0 + n1) % 24) * 30 * rate end, 0.85,
          jsonb_build_object('running_readings', k, 'night_readings', t, 'avg_kw', round(a, 1), 'cost_is', 'an estimate: average power overnight times the empty hours times 30 nights times the district''s billed electricity rate'), e.sim);
        if id_ is not null then n := n + 1; end if;
      end if;
    end if;

    -- 3. heating and cooling open together
    if e.p_heat is not null and e.p_cool is not null then
      select count(*) filter (where h.value > 10 and c.value > 10), count(*) into k, t from point_readings h join point_readings c on c.point = e.p_cool and c.at = h.at where h.point = e.p_heat and h.at > now() - interval '24 hours';
      if t >= 8 and k >= greatest(4, t * 0.25) then
        id_ := _energy_raise_equipment('simultaneous_heat_cool', e.id, format('%s is heating and cooling at once', label),
          format('In %s of the last %s readings both the heating and the cooling were more than 10%% open.', k, t),
          'A leaking or stuck valve, sensors that disagree, or control loops fighting each other.', 'Send a controls technician. This usually needs a valve or a tuning fix, not a schedule change.', 'High', null, 0.8,
          jsonb_build_object('both_open_readings', k, 'readings', t, 'note', 'No dollar figure: the energy wasted depends on valve sizes and plant efficiency, which are not on file.'), e.sim);
        if id_ is not null then n := n + 1; end if;
      end if;
    end if;

    -- 4. a room well away from its setpoint through a weekday
    if e.p_zone is not null and e.p_sp is not null then
      select count(*) filter (where abs(z.value - s.value) > drift), count(*), avg(z.value - s.value) into k, t, a from point_readings z join point_readings s on s.point = e.p_sp and s.at = z.at
       where z.point = e.p_zone and z.at > now() - interval '36 hours' and extract(isodow from z.at at time zone tz) < 6 and extract(hour from z.at at time zone tz) between 8 and 14;
      if t >= 8 and k >= t * 0.75 then
        id_ := _energy_raise_equipment('zone_off_setpoint', e.id, format('%s is not holding its setpoint', label),
          format('Through the last school day the room averaged %s degrees %s its setpoint.', round(abs(a), 1), case when a > 0 then 'above' else 'below' end),
          'The unit cannot keep up: a failed stage, low airflow, a dirty filter or coil, or a setpoint nobody can meet.', 'Open a work order for the unit. Comfort complaints from this room are likely.', 'Medium', null, 0.75,
          jsonb_build_object('avg_degrees_off', round(a, 1), 'readings_off', k, 'readings', t), e.sim);
        if id_ is not null then n := n + 1; end if;
      end if;
    end if;

    -- 5. a temperature sensor that has not moved in a day
    for id_, k in select p.id, count(*) from energy_points p join point_readings r on r.point = p.id and r.at > now() - interval '24 hours'
                   where p.equipment = e.id and p.role in ('zone_temp', 'supply_air_temp', 'return_air_temp', 'outside_air_temp') group by p.id having count(*) >= 20 and max(r.value) = min(r.value) limit 1 loop
      id_ := _energy_raise_equipment('sensor_stuck', e.id, format('A temperature sensor on %s has not changed in a day', label),
        format('%s readings in the last 24 hours, all exactly the same value.', k), 'A failed sensor, or a point that reports a fixed value.', 'Check the sensor. Until it is fixed, the unit is controlling to a number that is not real.', 'Low', null, 0.8,
        jsonb_build_object('identical_readings', k), e.sim);
      if id_ is not null then n := n + 1; end if;
    end loop;
  end loop;
  return n;
end $$;
revoke all on function _energy_detect_equipment() from public, anon, authenticated;

create or replace function _energy_detect() returns int language plpgsql security definer set search_path = public as $$
declare n int; b record;
begin
  n := _energy_detect_meters() + _energy_detect_bills() + _energy_detect_equipment();
  for b in select id from utility_bills where entered_at > now() - interval '45 days' loop n := n + _energy_audit_bill(b.id); end loop;
  update energy_exceptions set priority = _energy_priority(est_monthly_cost, severity, first_seen, confidence) where status in ('Open', 'Acknowledged', 'In progress');
  return n;
end $$;
revoke all on function _energy_detect() from public, anon, authenticated;

-- the command center names the equipment on an exception
do $$
declare d text := pg_get_functiondef('energy_command_center()'::regprocedure);
begin
  d := replace(d, $x$'meter', (select meter_number from meters where id = e.meter),$x$, $x$'meter', (select meter_number from meters where id = e.meter), 'equipment', (select name from energy_equipment where id = e.equipment), 'equipment_id', e.equipment,$x$);
  if position('equipment_id' in d) = 0 then raise exception 'energy_command_center did not take the equipment'; end if;
  execute d;
end $$;

-- ------------------------------------------------------------------ what the Equipment screen reads
create or replace function energy_equipment_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _energy_can('energy.gateway.manage'), 'can_setup', _energy_can('energy.setup'), 'read_only', true,
    'types', (select jsonb_agg(jsonb_build_object('value', key, 'label', label) order by sort) from energy_equipment_types),
    'roles', (select jsonb_agg(jsonb_build_object('value', key, 'label', label, 'unit', unit_hint) order by sort) from energy_point_roles),
    'sites', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'label', _energy_site_label(s.id), 'name', s.name, 'location_key', r.key) order by r.name), '[]') from energy_sites s join records r on r.id = s.location),
    'gateways', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name, 'version', g.version, 'host', g.host_info, 'enrolled_at', g.enrolled_at, 'last_seen', g.last_seen, 'revoked', g.revoked_at is not null,
                   'online', g.revoked_at is null and g.last_seen > now() - interval '15 minutes') order by g.name), '[]') from energy_gateways g),
    'codes_waiting', (select count(*) from energy_gateway_enrollments where used_at is null and expires_at > now()),
    'connections', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'protocol', c.protocol, 'address', c.address, 'poll_seconds', c.poll_seconds, 'enabled', c.enabled, 'status', c.status,
                      'last_ok', c.last_ok, 'last_error', c.last_error, 'gateway', (select name from energy_gateways where id = c.gateway), 'sample', c.protocol = 'simulator',
                      'points', (select count(*) from energy_points p where p.connection = c.id), 'unmapped', (select count(*) from energy_points p where p.connection = c.id and p.equipment is null)) order by c.name), '[]') from energy_connections c),
    'equipment', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'name', q.name, 'type', ty.label, 'site', _energy_site_label(q.site), 'serves', q.serves, 'asset', (select key from records where id = q.asset),
                    'under', (select name from energy_equipment x where x.id = q.parent), 'open', (select count(*) from energy_exceptions x where x.equipment = q.id and x.status in ('Open', 'Acknowledged', 'In progress')),
                    'sample', coalesce((select bool_or(c.protocol = 'simulator') from energy_points p join energy_connections c on c.id = p.connection where p.equipment = q.id), false),
                    'points', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'role', pr.label, 'name', p.name, 'value', p.last_value, 'unit', coalesce(p.unit, pr.unit_hint), 'at', p.last_at, 'writable_at_source', p.writable_at_source) order by pr.sort), '[]')
                                 from energy_points p join energy_point_roles pr on pr.key = p.role where p.equipment = q.id)) order by _energy_site_label(q.site), q.name), '[]')
                    from energy_equipment q join energy_equipment_types ty on ty.key = q.type),
    'unmapped', (select coalesce(jsonb_agg(x), '[]') from (select jsonb_build_object('id', p.id, 'connection', c.name, 'address', p.address, 'name', p.name, 'unit', p.unit, 'value', p.last_value, 'at', p.last_at, 'sample', c.protocol = 'simulator') x
                   from energy_points p join energy_connections c on c.id = p.connection where p.equipment is null order by c.name, p.address limit 200) q))
   where _energy_can('energy.view')
$$;

-- One point's recent readings, for the chart on the Equipment screen. Missing hours stay missing.
create or replace function point_history(p_point uuid, p_hours int default 48) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'meter', coalesce(p.name, p.address), 'unit', coalesce(p.unit, ''), 'sample', c.protocol = 'simulator',
    'hours', (select jsonb_agg(jsonb_build_object('t', h, 'v', (select round(avg(r.value), 2) from point_readings r where r.point = p.id and r.at >= h and r.at < h + interval '1 hour')) order by h)
                from generate_series(date_trunc('hour', now()) - make_interval(hours => least(greatest(p_hours, 1), 336)), date_trunc('hour', now()), interval '1 hour') h))
    from energy_points p join energy_connections c on c.id = p.connection where p.id = p_point and _energy_can('energy.view')
$$;

-- ------------------------------------------------------------------ bulk load (generated from scripts/import_spec.py)
do $$
declare d text := pg_get_functiondef('_import_row'::regproc);
begin
  if position('when ''energy_equipment''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'energy_equipment' then
      perform _ok(save_equipment(_cell(r,'location_key'), _cell(r,'site'), _cell(r,'name'), _cell(r,'type'), _cell(r,'asset_key'), _cell(r,'serves'), _cell(r,'parent')));
      return 'Equipment ' || _cell(r,'name');
    when 'student_families' then$x$);
    if position('when ''energy_equipment''' in d) = 0 then raise exception '_import_row did not take the equipment kind'; end if;
    execute d;
  end if;
end $$;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('energy_equipment', 'Building equipment', 'Air handlers, rooftop units, chillers, boilers and other equipment the district wants watched. Load buildings first. Points are mapped to equipment on the Equipment screen once a gateway has found them.', 'Energy Management (Manager and above)', '[{"name": "location_key", "required": true, "type": "location key", "help": "", "example": "RBE"}, {"name": "site", "required": true, "type": "building name", "help": "", "example": "Main building"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "RTU-3"}, {"name": "type", "required": true, "type": "ahu | rtu | vav | chiller | boiler | pump | cooling_tower | heat_pump | exhaust_fan | lighting | meter | other", "help": "", "example": "rtu"}, {"name": "asset_key", "required": false, "type": "asset key", "help": "The asset record Work Order keeps, if there is one.", "example": ""}, {"name": "serves", "required": false, "type": "text", "help": "", "example": "Rooms 101 to 118"}, {"name": "parent", "required": false, "type": "equipment name", "help": "The equipment this one sits under, at the same building.", "example": ""}]'::jsonb, 67)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;

grant execute on function create_gateway_enrollment(text), revoke_energy_gateway(uuid), save_energy_connection(text, text, uuid, text, int, boolean), save_equipment(text, text, text, text, text, text, text),
  map_energy_point(uuid, uuid, text, text), energy_equipment_overview(), point_history(uuid, int) to authenticated;
select _hand_functions_to_app();
