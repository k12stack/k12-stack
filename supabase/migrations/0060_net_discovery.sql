-- Applied to the dev project on 2026-11-29 as migration 20261129013750_net_discovery.

-- Network discovery: an on-site collector (enrolled once with a one-time code) scans the district's ranges with ping, SNMP
-- and LLDP, and reports what it found. Nothing is added to the map until the network manager reviews it.

create table if not exists public.net_discovery_config (
  org_id uuid primary key default current_org() references organizations(id) on delete cascade,
  ranges text[] not null default '{}',
  exclude text[] not null default '{}',
  snmp_version text not null default 'v3' check (snmp_version in ('v3', 'v2c')),
  schedule text not null default 'Daily' check (schedule in ('Hourly', 'Daily', 'Weekly', 'Manual')),
  updated_by uuid,
  updated_at timestamptz not null default now()
);
create table if not exists public.net_collectors (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  name text not null,
  secret_hash text,
  version text,
  host_info text,
  enrolled_at timestamptz,
  last_seen timestamptz,
  revoked_at timestamptz,
  created_by uuid,
  created_at timestamptz not null default now()
);
create table if not exists public.net_enrollments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  code_hash text not null unique,
  name text not null,
  expires_at timestamptz not null,
  used_at timestamptz,
  collector uuid references net_collectors(id) on delete set null,
  created_by uuid,
  created_at timestamptz not null default now()
);
create table if not exists public.net_discovery_runs (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  collector uuid references net_collectors(id) on delete set null,
  source text not null default 'Collector' check (source in ('Collector', 'Sample')),
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  hosts_scanned int not null default 0,
  found int not null default 0,
  new_count int not null default 0,
  changed_count int not null default 0,
  missing_count int not null default 0,
  status text not null default 'Running' check (status in ('Running', 'Done', 'Failed')),
  note text
);
create table if not exists public.net_discovered (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  run uuid not null references net_discovery_runs(id) on delete cascade,
  ip text, mac text, hostname text, descr text, vendor text, model text, serial text, firmware text,
  kind text check (kind is null or kind in ('Core', 'Distribution', 'Access switch', 'Router', 'Firewall', 'Wireless controller', 'Access point', 'UPS', 'Server')),
  site uuid references net_sites(id) on delete set null,
  closet text,
  parent uuid references net_nodes(id) on delete set null,
  parent_name text,
  parent_port text,
  matched_node uuid references net_nodes(id) on delete set null,
  change text not null check (change in ('New', 'Changed', 'Same', 'Missing')),
  changes jsonb not null default '{}',
  decision text not null default 'Pending' check (decision in ('Pending', 'Added', 'Updated', 'Ignored')),
  decided_by uuid,
  decided_at timestamptz,
  raw jsonb not null default '{}'
);
create index if not exists net_discovered_run on public.net_discovered (run, change, decision);
create index if not exists net_collectors_org on public.net_collectors (org_id);

do $$ declare t text; begin
  foreach t in array array['net_discovery_config', 'net_collectors', 'net_enrollments', 'net_discovery_runs', 'net_discovered'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('grant select, insert, update, delete on public.%I to k12_app', t);
    execute format('grant all on public.%I to service_role', t);
    execute format('drop policy if exists app_all on public.%I', t);
    execute format('create policy app_all on public.%I to k12_app using (true) with check (true)', t);
    execute format('drop policy if exists org_wall on public.%I', t);
    execute format('create policy org_wall on public.%I as restrictive using (org_id = (select current_org())) with check (org_id = (select current_org()))', t);
  end loop;
end $$;

-- ---------- what the Discover tab shows ----------
create or replace function public.net_discovery_state() returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare me uuid := current_person_id(); cfg net_discovery_config; lr net_discovery_runs; o organizations;
begin
  if not _net_can_view() then return refuse('technology.network.view', 'Discovery needs "See network health".', null); end if;
  select * into cfg from net_discovery_config;
  select * into lr from net_discovery_runs order by started_at desc limit 1;
  select * into o from organizations where id = current_org();
  return jsonb_build_object('allowed', true,
    'can_manage', has_capability(me, 'technology.network.manage'),
    'demo', o.kind <> 'district',
    'config', coalesce(to_jsonb(cfg) - 'org_id', jsonb_build_object('ranges', '[]'::jsonb, 'exclude', '[]'::jsonb, 'snmp_version', 'v3', 'schedule', 'Daily')),
    'collectors', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'version', c.version, 'host', c.host_info, 'enrolled_at', c.enrolled_at,
        'last_seen', c.last_seen, 'revoked', c.revoked_at is not null,
        'state', case when c.revoked_at is not null then 'Revoked' when c.enrolled_at is null then 'Waiting for setup'
                      when c.last_seen > now() - interval '20 minutes' then 'Online' else 'Offline' end) order by c.created_at), '[]')
      from net_collectors c),
    'pending_codes', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'name', e.name, 'expires_at', e.expires_at) order by e.created_at desc), '[]')
      from net_enrollments e where e.used_at is null and e.expires_at > now()),
    'last_run', case when lr.id is null then null else to_jsonb(lr) - 'org_id' end,
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'started_at', r.started_at, 'source', r.source, 'found', r.found, 'new', r.new_count,
        'changed', r.changed_count, 'missing', r.missing_count, 'status', r.status) order by r.started_at desc), '[]')
      from (select * from net_discovery_runs order by started_at desc limit 8) r),
    'pending', (select count(*) from net_discovered d where d.decision = 'Pending' and d.change <> 'Same'),
    'sites', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name) order by s.kind <> 'Data center', s.name), '[]') from net_sites s));
end $$;

create or replace function public.net_save_discovery_config(p_ranges text[], p_exclude text[], p_snmp text, p_schedule text) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare me uuid := current_person_id(); r text; bad text;
begin
  if not has_capability(me, 'technology.network.manage') then return refuse('technology.network.manage', 'Changing discovery needs "Manage network devices".', null); end if;
  foreach r in array coalesce(p_ranges, '{}') || coalesce(p_exclude, '{}') loop
    begin
      if masklen(r::cidr) < 16 then bad := r || ' is larger than a /16. Split it into smaller ranges.'; exit; end if;
    exception when others then bad := r || ' isn''t a range like 10.20.0.0/16 or 10.20.30.0/24.'; exit;
    end;
  end loop;
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad); end if;
  if array_length(p_ranges, 1) > 64 then return jsonb_build_object('allowed', false, 'reason', 'Up to 64 ranges.'); end if;
  insert into net_discovery_config (ranges, exclude, snmp_version, schedule, updated_by, updated_at)
  values (coalesce(p_ranges, '{}'), coalesce(p_exclude, '{}'), coalesce(p_snmp, 'v3'), coalesce(p_schedule, 'Daily'), me, now())
  on conflict (org_id) do update set ranges = excluded.ranges, exclude = excluded.exclude, snmp_version = excluded.snmp_version,
    schedule = excluded.schedule, updated_by = me, updated_at = now();
  perform write_audit('technology.network.discovery_config', 'Allowed', array_to_string(p_ranges, ', '));
  return jsonb_build_object('allowed', true);
end $$;

-- One-time setup code for a collector: shown once, good for an hour, works once. Only its hash is stored.
create or replace function public.net_create_enrollment(p_name text) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare me uuid := current_person_id(); code text; alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; i int; b bytea;
begin
  if not has_capability(me, 'technology.network.manage') then return refuse('technology.network.manage', 'Adding a collector needs "Manage network devices".', null); end if;
  if coalesce(trim(p_name), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Name the collector, for example "Data center collector".'); end if;
  if (select count(*) from net_enrollments where used_at is null and expires_at > now()) >= 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Five setup codes are already waiting. Use one or let them expire.');
  end if;
  b := gen_random_bytes(12); code := '';
  for i in 0..11 loop code := code || substr(alphabet, (get_byte(b, i) % 32) + 1, 1); if i in (3, 7) then code := code || '-'; end if; end loop;
  insert into net_enrollments (code_hash, name, expires_at, created_by) values (encode(digest(code, 'sha256'), 'hex'), left(trim(p_name), 80), now() + interval '1 hour', me);
  perform write_audit('technology.network.collector_code', 'Allowed', trim(p_name));
  return jsonb_build_object('allowed', true, 'code', code, 'expires_at', now() + interval '1 hour',
    'endpoint', 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/net-collector');
end $$;

create or replace function public.net_revoke_collector(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare me uuid := current_person_id(); n text;
begin
  if not has_capability(me, 'technology.network.manage') then return refuse('technology.network.manage', 'Removing a collector needs "Manage network devices".', null); end if;
  update net_collectors set revoked_at = now(), secret_hash = null where id = p_id and revoked_at is null returning name into n;
  if n is null then return jsonb_build_object('allowed', false, 'reason', 'No such collector.'); end if;
  perform write_audit('technology.network.collector_revoke', 'Allowed', n);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function public.net_discovered_list(p_run uuid, p_change text, p_decision text, p_limit int default 100, p_offset int default 0) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare r uuid := coalesce(p_run, (select id from net_discovery_runs order by started_at desc limit 1));
begin
  if not _net_can_view() then return refuse('technology.network.view', 'Discovery needs "See network health".', null); end if;
  return jsonb_build_object('allowed', true, 'run', r,
    'counts', (select jsonb_object_agg(change, n) from (select change, count(*) n from net_discovered where run = r and decision = 'Pending' group by change) x),
    'total', (select count(*) from net_discovered d where d.run = r and (p_change is null or d.change = p_change) and (p_decision is null or d.decision = p_decision) and d.change <> 'Same'),
    'rows', (select coalesce(jsonb_agg(x order by x.ord, x.hostname), '[]') from (
      select jsonb_build_object('id', d.id, 'ip', d.ip, 'mac', d.mac, 'hostname', d.hostname, 'vendor', d.vendor, 'model', d.model, 'firmware', d.firmware,
        'kind', d.kind, 'site', s.name, 'site_id', d.site, 'closet', d.closet, 'parent', coalesce(p.hostname, d.parent_name), 'parent_port', d.parent_port,
        'matched', m.hostname, 'change', d.change, 'changes', d.changes, 'decision', d.decision) x,
        case d.change when 'New' then 0 when 'Missing' then 1 when 'Changed' then 2 else 3 end ord, d.hostname
      from net_discovered d left join net_sites s on s.id = d.site left join net_nodes p on p.id = d.parent left join net_nodes m on m.id = d.matched_node
      where d.run = r and d.change <> 'Same' and (p_change is null or d.change = p_change) and (p_decision is null or d.decision = p_decision)
      order by ord, d.hostname limit least(coalesce(p_limit, 100), 500) offset coalesce(p_offset, 0)) x));
end $$;

-- Apply the review: add new devices (and their uplink), update changed ones, retire missing ones, or ignore
create or replace function public.net_apply_discovered(p_ids uuid[], p_action text) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare me uuid := current_person_id(); d net_discovered; nid uuid; added int := 0; updated int := 0; ignored int := 0; skipped int := 0;
begin
  if not has_capability(me, 'technology.network.manage') then return refuse('technology.network.manage', 'Adding devices needs "Manage network devices".', null); end if;
  if p_action not in ('apply', 'ignore') then return jsonb_build_object('allowed', false, 'reason', 'Apply or ignore.'); end if;
  for d in select * from net_discovered where id = any(p_ids) and decision = 'Pending' loop
    if p_action = 'ignore' then
      update net_discovered set decision = 'Ignored', decided_by = me, decided_at = now() where id = d.id; ignored := ignored + 1; continue;
    end if;
    if d.change = 'New' then
      if d.kind is null or d.site is null then skipped := skipped + 1; continue; end if;
      insert into net_nodes (site, hostname, kind, closet, ip, mac, vendor, model, serial, firmware, parent, status, status_since, last_poll, monitored, notes)
      values (d.site, coalesce(d.hostname, d.ip), d.kind, d.closet, d.ip, d.mac, d.vendor, d.model, d.serial, d.firmware, d.parent, 'Up', now(), now(), true,
              'Added from discovery ' || to_char(now(), 'YYYY-MM-DD') || '.')
      returning id into nid;
      if d.parent is not null then
        insert into net_links (a, b, b_port, media, speed_mbps, util_pct, status)
        values (d.parent, nid, d.parent_port, case when d.kind = 'Access point' then 'Copper' else 'Fiber' end, case when d.kind = 'Access point' then 1000 else 10000 end, 0, 'Up');
      end if;
      update net_discovered set decision = 'Added', matched_node = nid, decided_by = me, decided_at = now() where id = d.id; added := added + 1;
    elsif d.change = 'Changed' and d.matched_node is not null then
      update net_nodes n set firmware = coalesce(d.firmware, n.firmware), model = coalesce(d.model, n.model), ip = coalesce(d.ip, n.ip),
        serial = coalesce(d.serial, n.serial), parent = coalesce(d.parent, n.parent) where n.id = d.matched_node;
      update net_discovered set decision = 'Updated', decided_by = me, decided_at = now() where id = d.id; updated := updated + 1;
    elsif d.change = 'Missing' and d.matched_node is not null then
      update net_nodes set monitored = false, notes = coalesce(notes || ' ', '') || 'Not found by discovery ' || to_char(now(), 'YYYY-MM-DD') || '; monitoring off.' where id = d.matched_node;
      update net_discovered set decision = 'Updated', decided_by = me, decided_at = now() where id = d.id; updated := updated + 1;
    else skipped := skipped + 1;
    end if;
  end loop;
  perform write_audit('technology.network.discovery_apply', 'Allowed', format('%s added, %s updated, %s ignored', added, updated, ignored));
  return jsonb_build_object('allowed', true, 'added', added, 'updated', updated, 'ignored', ignored, 'skipped', skipped);
end $$;

-- Demo and sandbox districts can't run a real collector, so this writes a realistic sample run
create or replace function public.net_demo_discover() returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare me uuid := current_person_id(); o organizations; rid uuid; sw record; ap record; k int := 0; nnew int := 0; nchg int := 0; nmiss int := 0;
begin
  if not has_capability(me, 'technology.network.manage') then return refuse('technology.network.manage', 'Discovery needs "Manage network devices".', null); end if;
  select * into o from organizations where id = current_org();
  if o.kind = 'district' then return jsonb_build_object('allowed', false, 'reason', 'Your district runs discovery with its collector.'); end if;
  insert into net_discovery_runs (source, started_at, hosts_scanned, status, note) values ('Sample', now() - interval '6 minutes', 4096, 'Running', 'Sample run for the demo district.')
  returning id into rid;
  -- every known device is seen, so the review shows only the differences
  insert into net_discovered (run, ip, mac, hostname, vendor, model, firmware, kind, site, closet, parent, matched_node, change)
    select rid, n.ip, n.mac, n.hostname, n.vendor, n.model, n.firmware, n.kind, n.site, n.closet, n.parent, n.id, 'Same' from net_nodes n where n.monitored;
  -- new access points on switches that have room, new switch in one closet
  for sw in select n.id, n.hostname, n.site, n.closet, s.key from net_nodes n join net_sites s on s.id = n.site
            where n.kind = 'Access switch' and n.status = 'Up' order by md5(n.id::text || current_date) limit 4 loop
    for k in 1..2 loop
      insert into net_discovered (run, ip, mac, hostname, vendor, model, firmware, kind, site, closet, parent, parent_name, parent_port, change, raw)
      values (rid, '10.' || (20 + (abs(hashtext(sw.id::text)) % 200)) || '.' || (40 + k) || '.' || (100 + nnew), upper(substr(md5(sw.id::text || k), 1, 12)),
        sw.key || '-' || coalesce(sw.closet, 'MDF') || '-AP' || (90 + nnew), 'Aruba', 'AP-635', '10.6.0.2', 'Access point', sw.site, sw.closet, sw.id, sw.hostname,
        'Gi1/0/' || (40 + k), 'New', jsonb_build_object('lldp', true));
      nnew := nnew + 1;
    end loop;
  end loop;
  select n.id, n.hostname, n.site, n.closet, s.key into sw from net_nodes n join net_sites s on s.id = n.site where n.kind = 'Distribution' order by md5(n.id::text || current_date) limit 1;
  insert into net_discovered (run, ip, mac, hostname, vendor, model, firmware, kind, site, closet, parent, parent_name, parent_port, change)
  values (rid, '10.99.12.' || (50 + nnew), upper(substr(md5(sw.id::text || 'sw'), 1, 12)), sw.key || '-IDF9-SW1', 'Aruba', 'CX 6300M', '10.13.1010', 'Access switch',
    sw.site, 'IDF-9', sw.id, sw.hostname, '1/1/49', 'New');
  nnew := nnew + 1;
  -- firmware drift on a few switches
  update net_discovered d set change = 'Changed', firmware = coalesce(d.firmware, '') || '-u2', changes = jsonb_build_object('firmware', jsonb_build_array(n.firmware, coalesce(n.firmware, '') || '-u2'))
    from net_nodes n where d.run = rid and d.matched_node = n.id and d.change = 'Same'
      and n.id in (select id from net_nodes where kind = 'Access switch' order by md5(id::text || 'fw' || current_date) limit 3);
  get diagnostics nchg = row_count;
  -- two access points not answering in their ranges
  for ap in select id from net_nodes where kind = 'Access point' and status = 'Up' order by md5(id::text || 'miss' || current_date) limit 2 loop
    update net_discovered set change = 'Missing' where run = rid and matched_node = ap.id;
    nmiss := nmiss + 1;
  end loop;
  update net_discovery_runs set finished_at = now(), status = 'Done',
    found = (select count(*) from net_discovered where run = rid and change <> 'Missing'), new_count = nnew, changed_count = nchg, missing_count = nmiss where id = rid;
  return jsonb_build_object('allowed', true, 'run', rid, 'new', nnew, 'changed', nchg, 'missing', nmiss);
end $$;

select _hand_functions_to_app();
