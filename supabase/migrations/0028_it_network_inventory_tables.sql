-- Applied to the dev project on 2026-11-28 as migration 20261128192750_it_network_inventory_tables.

create table net_sites (
  id uuid primary key default gen_random_uuid(),
  key text not null,
  name text not null,
  kind text not null default 'Campus' check (kind in ('Data center', 'Campus', 'Admin')),
  level text check (level in ('Elementary', 'Middle', 'High', 'Other')),
  lat float8, lng float8,
  location uuid references records(id) deferrable
);
select _org_table('net_sites');
create unique index on net_sites (org_id, key);

create table net_nodes (
  id uuid primary key default gen_random_uuid(),
  site uuid not null references net_sites(id) on delete cascade deferrable,
  hostname text not null,
  kind text not null check (kind in ('Core', 'Distribution', 'Access switch', 'Router', 'Firewall', 'Wireless controller', 'Access point', 'UPS', 'Server')),
  role text, closet text, rack text,
  ip text, mac text, vendor text, model text, serial text, firmware text,
  parent uuid references net_nodes(id) on delete set null deferrable,
  ups uuid references net_nodes(id) on delete set null deferrable,
  status text not null default 'Up' check (status in ('Up', 'Down', 'Degraded', 'Unreachable', 'Maintenance')),
  status_since timestamptz not null default now(),
  last_poll timestamptz default now(),
  latency_ms numeric, cpu_pct numeric, mem_pct numeric, temp_c numeric,
  ports_total int, ports_up int, poe_budget_w numeric, poe_used_w numeric, clients int,
  purchased date, warranty_ends date, cost numeric, replacement_cost numeric, life_years int,
  criticality int not null default 2 check (criticality between 1 and 5),
  monitored boolean not null default true,
  notes text,
  created_at timestamptz not null default now()
);
select _org_table('net_nodes');
create unique index on net_nodes (org_id, hostname);
create index on net_nodes (site); create index on net_nodes (parent); create index on net_nodes (ups);
create index on net_nodes (org_id, status) where status <> 'Up';
create index on net_nodes (org_id, kind);

create table net_links (
  id uuid primary key default gen_random_uuid(),
  a uuid not null references net_nodes(id) on delete cascade deferrable,
  b uuid not null references net_nodes(id) on delete cascade deferrable,
  a_port text, b_port text,
  media text not null default 'Fiber' check (media in ('Fiber', 'Copper', 'WAN', 'Wireless')),
  speed_mbps int not null default 10000,
  util_pct numeric not null default 10,
  status text not null default 'Up' check (status in ('Up', 'Down', 'Degraded')),
  carrier text, circuit_id text
);
select _org_table('net_links');
create index on net_links (a); create index on net_links (b);

create table net_ups (
  node uuid primary key references net_nodes(id) on delete cascade deferrable,
  capacity_va int not null default 1500,
  rated_runtime_min numeric not null default 6,   -- minutes at full load on a new battery
  load_pct numeric not null default 40,
  charge_pct numeric not null default 100,
  runtime_min numeric,                             -- what the UPS itself reports (UPS-MIB upsEstimatedMinutesRemaining)
  on_battery boolean not null default false,
  on_battery_since timestamptz,
  battery_installed date,
  battery_life_months int not null default 48,
  last_self_test date, self_test_result text,
  input_v numeric, temp_c numeric
);
select _org_table('net_ups');

create table net_events (
  id uuid primary key default gen_random_uuid(),
  node uuid not null references net_nodes(id) on delete cascade deferrable,
  root uuid references net_nodes(id) on delete set null deferrable,
  kind text not null check (kind in ('Down', 'Degraded', 'On battery', 'High utilization', 'Unreachable', 'Config change')),
  severity text not null default 'Warning' check (severity in ('Critical', 'Warning', 'Info')),
  message text,
  started_at timestamptz not null default now(),
  ended_at timestamptz,
  suppressed int not null default 0,
  simulated boolean not null default false,
  acknowledged_by uuid references people(id) deferrable,
  acknowledged_at timestamptz,
  ticket text
);
select _org_table('net_events');
create index on net_events (node, started_at);
create index on net_events (org_id) where ended_at is null;

create table net_samples (
  id uuid primary key default gen_random_uuid(),
  at timestamptz not null default now(),
  up int, down int, degraded int, unreachable int,
  wan_mbps numeric, health numeric
);
select _org_table('net_samples');
create index on net_samples (org_id, at desc);

create sequence if not exists it_rp_seq start 101;
create table it_replacement_plans (
  id text primary key default ('RP-' || nextval('it_rp_seq')),
  name text not null,
  start_fy int not null,
  horizon_years int not null default 5 check (horizon_years between 1 and 10),
  annual_budget numeric not null check (annual_budget >= 0),
  strategy text not null default 'Risk first' check (strategy in ('Risk first', 'Oldest first')),
  status text not null default 'Draft' check (status in ('Draft', 'Adopted', 'Archived')),
  summary jsonb, recommendation jsonb,
  created_by uuid references people(id) deferrable,
  created_at timestamptz not null default now(),
  adopted_by uuid references people(id) deferrable,
  adopted_at timestamptz
);
select _org_table('it_replacement_plans');

create table it_replacement_plan_lines (
  id uuid primary key default gen_random_uuid(),
  plan text not null references it_replacement_plans(id) on delete cascade deferrable,
  source text not null, tag text not null, name text, category text, site text,
  due_fy int, fy int, cost numeric not null default 0, score numeric, reason text
);
select _org_table('it_replacement_plan_lines');
create index on it_replacement_plan_lines (plan);

grant usage on sequence it_rp_seq to k12_app;
grant select on net_sites, net_nodes, net_links, net_ups, net_events, net_samples, it_replacement_plans, it_replacement_plan_lines to authenticated;

-- capabilities
insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
 ('technology.plan.manage', 'technology', 'Equipment', 'Build replacement plans', 'Create replacement plans from equipment age, warranty and repair history. Adopting a plan also needs "Approve department purchases".', false, 31),
 ('technology.network.view', 'technology', 'Network', 'See network health', 'The network command center, live map, device list, UPS power and alerts.', false, 60),
 ('technology.network.manage', 'technology', 'Network', 'Manage network devices', 'Acknowledge alerts, put devices in maintenance and open tickets from alerts.', false, 61)
on conflict (key) do nothing;
update capabilities set area = 'Equipment', label = 'Add and edit equipment' where key = 'technology.device.manage';
