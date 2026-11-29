-- Demo district data (synthetic). Load after supabase/seed/demo.sql; never run in a real district.
-- Applied to the dev project on 2026-11-28 as migration 20261128193831_it_network_demo_seed.

do $seed$
declare
  org uuid := 'a0000000-0000-0000-0000-000000000001';
  elem text[] := array['Bluebonnet','Magnolia','Live Oak','Cedar Ridge','Willow Bend','Prairie View','Sugar Mill','Brazos Bend','Heritage','Sienna','Meadow Creek','Briar Grove','Juniper','Cottonwood','Sycamore','Laurel Park','Sunrise','Lone Star','Mission Trail','Redbud','Hickory Hill','Riverstone','Aspen','Palmetto','Canyon Lake','Seabrook'];
  mid text[] := array['Pinewood','Stonebridge','Westfield','Eagle Point','Harbor View','Granite Falls','Timber Creek','Northgate','Lakeshore'];
  high text[] := array['Ridgemont','Crestview','Bayou City','Clear Springs','Summit'];
  dc uuid; core1 uuid; core2 uuid; fw1 uuid; fw2 uuid; r1 uuid; r2 uuid; wlc uuid; dcups1 uuid; dcups2 uuid; sv uuid;
  s record; i int; j int; k int; n_idf int; n_sw int; n_ap int; site_no int := 10;
  refresh date; ap_refresh date; dist uuid; closet text; cups uuid; first_sw uuid; sw uuid; swl uuid[]; ap_parent uuid; cold boolean;
  ang float8; rad float8; lvl text; nm text; skey text; pk uuid; ev_node record; dur int; t0 timestamptz; kids int;
  fhs_sw uuid; pge_ups uuid;
begin
  perform set_config('k12.org', org::text, true);
  if exists (select 1 from net_sites where org_id = org) then return; end if;   -- once only
  perform setseed(0.4242);

  insert into net_sites (key, name, kind, level, lat, lng) values ('DC', 'District data center (demo)', 'Data center', 'Other', 29.6125, -95.6141) returning id into dc;
  insert into net_sites (key, name, kind, level, lat, lng, location)
    select r.key, r.name, case when r.key in ('IT-DEPOT', 'WH-MAIN') then 'Admin' else 'Campus' end,
           case r.key when 'FHS' then 'High' when 'LMS' then 'Middle' when 'OPM' then 'Middle' when 'IT-DEPOT' then 'Other' when 'WH-MAIN' then 'Other' else 'Elementary' end,
           (r.data ->> 'lat')::float8, (r.data ->> 'lng')::float8, r.id
      from records r where r.org_id = org and r.kind = 'location';
  for i in 1 .. array_length(elem, 1) + array_length(mid, 1) + array_length(high, 1) loop
    if i <= array_length(elem, 1) then nm := elem[i] || ' Elementary'; lvl := 'Elementary';
    elsif i <= array_length(elem, 1) + array_length(mid, 1) then nm := mid[i - array_length(elem, 1)] || ' Middle'; lvl := 'Middle';
    else nm := high[i - array_length(elem, 1) - array_length(mid, 1)] || ' High'; lvl := 'High'; end if;
    ang := i * 2.399963 + random() * 0.3; rad := 0.045 + sqrt(i / 40.0) * 0.13;
    skey := upper(substr(regexp_replace(nm, '[^A-Za-z]', '', 'g'), 1, 3)) || lpad(i::text, 2, '0');
    insert into net_sites (key, name, kind, level, lat, lng) values (skey, nm || ' (demo)', 'Campus', lvl, 29.6 + rad * sin(ang) * 0.85, -95.62 + rad * cos(ang));
  end loop;

  insert into net_nodes (site, hostname, kind, role, closet, rack, ip, vendor, model, serial, firmware, purchased, warranty_ends, cost, replacement_cost, life_years, criticality, cpu_pct, latency_ms, mem_pct, temp_c, ports_total, ports_up)
    values (dc, 'DC-UPS-A', 'UPS', 'Room UPS', 'Data center', 'Row A', '10.0.0.5', 'APC', 'Symmetra PX 20kW', 'PX20A-' || floor(random() * 99999), '7.1', '2019-07-15', '2022-07-15', 18000, 19500, 10, 5, 8, 1, 30, 24, 1, 1),
           (dc, 'DC-UPS-B', 'UPS', 'Room UPS', 'Data center', 'Row B', '10.0.0.6', 'APC', 'Symmetra PX 20kW', 'PX20B-' || floor(random() * 99999), '7.1', '2019-07-15', '2022-07-15', 18000, 19500, 10, 5, 8, 1, 30, 24, 1, 1);
  select id into dcups1 from net_nodes where hostname = 'DC-UPS-A'; select id into dcups2 from net_nodes where hostname = 'DC-UPS-B';
  insert into net_nodes (site, hostname, kind, role, closet, rack, ip, vendor, model, serial, firmware, purchased, warranty_ends, cost, replacement_cost, life_years, criticality, cpu_pct, latency_ms, mem_pct, temp_c, ports_total, ports_up, ups)
    values (dc, 'DC-CORE-1', 'Core', 'Core', 'Data center', 'A1', '10.0.0.1', 'Aruba', 'CX 8400', 'CX84-' || floor(random() * 99999), '10.13.1010', '2021-06-20', '2031-06-20', 42000, 46000, 8, 5, 22, 0.4, 41, 38, 48, 44, dcups1),
           (dc, 'DC-CORE-2', 'Core', 'Core', 'Data center', 'B1', '10.0.0.2', 'Aruba', 'CX 8400', 'CX84-' || floor(random() * 99999), '10.13.1010', '2021-06-20', '2031-06-20', 42000, 46000, 8, 5, 19, 0.4, 39, 37, 48, 43, dcups2);
  select id into core1 from net_nodes where hostname = 'DC-CORE-1'; select id into core2 from net_nodes where hostname = 'DC-CORE-2';
  insert into net_nodes (site, hostname, kind, role, closet, rack, ip, vendor, model, serial, firmware, purchased, warranty_ends, cost, replacement_cost, life_years, criticality, cpu_pct, latency_ms, mem_pct, temp_c, ports_total, ports_up, ups, parent)
    values (dc, 'DC-FW-1', 'Firewall', 'Internet edge', 'Data center', 'A2', '10.0.0.11', 'Palo Alto Networks', 'PA-5410', 'PA54-' || floor(random() * 99999), '11.1.4', '2020-08-01', '2025-08-01', 28000, 31000, 6, 5, 31, 0.6, 52, 41, 16, 8, dcups1, core1),
           (dc, 'DC-FW-2', 'Firewall', 'Internet edge', 'Data center', 'B2', '10.0.0.12', 'Palo Alto Networks', 'PA-5410', 'PA54-' || floor(random() * 99999), '11.1.4', '2020-08-01', '2025-08-01', 28000, 31000, 6, 5, 27, 0.6, 50, 40, 16, 8, dcups2, core2),
           (dc, 'DC-WLC-1', 'Wireless controller', 'Wireless', 'Data center', 'A3', '10.0.0.21', 'Aruba', '7240XM', 'WC72-' || floor(random() * 99999), '8.10.0.12', '2018-03-10', '2023-03-10', 16000, 18000, 6, 4, 44, 0.5, 61, 39, 4, 4, dcups1, core1);
  select id into fw1 from net_nodes where hostname = 'DC-FW-1'; select id into fw2 from net_nodes where hostname = 'DC-FW-2'; select id into wlc from net_nodes where hostname = 'DC-WLC-1';
  insert into net_nodes (site, hostname, kind, role, closet, rack, ip, vendor, model, serial, firmware, purchased, warranty_ends, cost, replacement_cost, life_years, criticality, cpu_pct, latency_ms, mem_pct, temp_c, ports_total, ports_up, ups, parent)
    values (dc, 'DC-RTR-ISP-A', 'Router', 'WAN edge, ISP A', 'Data center', 'A4', '10.0.0.31', 'Cisco', 'ASR 1001-X', 'ASR1-' || floor(random() * 99999), '17.9.4', '2017-09-01', '2022-09-01', 9000, 11000, 7, 5, 18, 2.1, 35, 42, 6, 2, dcups1, fw1),
           (dc, 'DC-RTR-ISP-B', 'Router', 'WAN edge, ISP B', 'Data center', 'B4', '10.0.0.32', 'Cisco', 'ASR 1001-X', 'ASR1-' || floor(random() * 99999), '17.9.4', '2017-09-01', '2022-09-01', 9000, 11000, 7, 5, 16, 2.4, 33, 41, 6, 2, dcups2, fw2);
  select id into r1 from net_nodes where hostname = 'DC-RTR-ISP-A'; select id into r2 from net_nodes where hostname = 'DC-RTR-ISP-B';
  for i in 1 .. 6 loop
    insert into net_nodes (site, hostname, kind, role, closet, rack, ip, vendor, model, serial, firmware, purchased, warranty_ends, cost, replacement_cost, life_years, criticality, cpu_pct, latency_ms, mem_pct, temp_c, ports_total, ports_up, ups, parent)
      values (dc, 'DC-SRV-' || lpad(i::text, 2, '0'), 'Server', (array['Student information','Directory and DNS','Content filter','Virtual hosts','Virtual hosts','Backups'])[i], 'Data center', 'C' || i,
              '10.0.1.' || (10 + i), 'Dell', 'PowerEdge R750', 'SRV-' || floor(random() * 99999), 'BIOS 1.13', (date '2019-01-01' + (floor(random() * 1500))::int), null, 11000, 12000, 5, 4,
              20 + random() * 40, 0.3, 50 + random() * 30, 35, 4, 2, case when i % 2 = 1 then dcups1 else dcups2 end, case when i % 2 = 1 then core1 else core2 end)
      returning id into sv;
    update net_nodes set warranty_ends = purchased + 1826 where id = sv;
    insert into net_links (a, b, a_port, b_port, media, speed_mbps, util_pct) values (case when i % 2 = 1 then core1 else core2 end, sv, '1/1/' || (20 + i), 'NIC1', 'Copper', 10000, 8 + random() * 30);
  end loop;
  update net_nodes set parent = core1 where id = core2;
  insert into net_links (a, b, a_port, b_port, media, speed_mbps, util_pct) values
    (core1, core2, '1/1/49', '1/1/49', 'Fiber', 100000, 18),
    (core1, fw1, '1/1/1', 'ethernet1/1', 'Fiber', 40000, 34),
    (core2, fw2, '1/1/1', 'ethernet1/1', 'Fiber', 40000, 29),
    (fw1, r1, 'ethernet1/2', 'Te0/0/0', 'Fiber', 10000, 46),
    (fw2, r2, 'ethernet1/2', 'Te0/0/0', 'Fiber', 10000, 38),
    (core1, wlc, '1/1/3', 'port 1', 'Fiber', 10000, 22);
  insert into net_ups (node, capacity_va, rated_runtime_min, load_pct, charge_pct, battery_installed, battery_life_months, last_self_test, self_test_result, input_v, temp_c) values
    (dcups1, 20000, 14, 46, 100, date '2023-02-01', 60, current_date - 12, 'Passed', 121, 23),
    (dcups2, 20000, 14, 42, 100, date '2023-02-01', 60, current_date - 12, 'Passed', 120, 23);

  for s in select * from net_sites where kind in ('Campus', 'Admin') order by name loop
    site_no := site_no + 1;
    refresh := date '2014-06-01' + (floor(random() * 3800))::int;
    ap_refresh := greatest(refresh, date '2017-01-01' + (floor(random() * 2700))::int);
    cold := refresh < date '2018-01-01';
    n_idf := case s.level when 'High' then 8 when 'Middle' then 5 when 'Elementary' then 3 else 1 end;
    n_sw := case s.level when 'High' then 3 else 2 end;
    n_ap := case s.level when 'High' then 80 when 'Middle' then 45 when 'Elementary' then 30 else 6 end;
    if s.kind = 'Admin' then n_sw := 1; end if;
    swl := array[]::uuid[];
    insert into net_nodes (site, hostname, kind, role, closet, rack, ip, mac, vendor, model, serial, firmware, purchased, warranty_ends, cost, replacement_cost, life_years, criticality, cpu_pct, latency_ms, temp_c, ports_total, ports_up)
      values (s.id, s.key || '-MDF-UPS', 'UPS', 'Closet UPS', 'MDF', 'R1', format('10.%s.0.5', site_no), upper(md5(random()::text)::varchar(12)), 'APC', 'Smart-UPS SMT3000RM2U', 'AS' || floor(random() * 9999999),
              'UPS 15.5', refresh, refresh + 1095, 2400, 2600, 8, 4, 5, 1.2, 27, 1, 1) returning id into cups;
    insert into net_ups (node, capacity_va, rated_runtime_min, load_pct, charge_pct, battery_installed, battery_life_months, last_self_test, self_test_result, input_v, temp_c)
      values (cups, 3000, 6, 30 + random() * 45, 100, greatest(refresh, current_date - (floor(random() * 1900))::int), 48, current_date - (floor(random() * 30))::int,
              case when random() < 0.06 then 'Failed' else 'Passed' end, 118 + random() * 5, 24 + random() * 6);
    insert into net_nodes (site, hostname, kind, role, closet, rack, ip, mac, vendor, model, serial, firmware, purchased, warranty_ends, cost, replacement_cost, life_years, criticality, cpu_pct, latency_ms, mem_pct, temp_c, ports_total, ports_up, ups, parent)
      values (s.id, s.key || '-MDF-DS1', 'Distribution', 'Campus distribution', 'MDF', 'R1', format('10.%s.0.1', site_no), upper(md5(random()::text)::varchar(12)),
              case when cold then 'Cisco' else 'Aruba' end, case when cold then 'Catalyst 3850-12XS' else 'CX 8360-12C' end, 'DS' || floor(random() * 9999999),
              case when cold then '16.12.10' else '10.13.1010' end, refresh, refresh + case when cold then 1826 else 3652 end, 14000, 15000, 8, 5,
              10 + random() * 30, 1 + random() * 6, 30 + random() * 30, 34 + random() * 8, 12, 6 + floor(random() * 5), cups, case when site_no % 2 = 0 then core1 else core2 end)
      returning id into dist;
    update net_nodes set parent = dist where id = cups;
    insert into net_links (a, b, a_port, b_port, media, speed_mbps, util_pct, carrier, circuit_id)
      values (case when site_no % 2 = 0 then core1 else core2 end, dist, '1/2/' || site_no, '1/1/1', case when s.kind = 'Admin' or random() < 0.35 then 'Fiber' else 'WAN' end,
              case when s.level in ('High', 'Middle') or random() < 0.4 then 10000 else 1000 end, 12 + random() * 45,
              case when random() < 0.5 then 'Metro Ethernet (demo carrier)' else 'District dark fiber' end, 'CKT-' || lpad(site_no::text, 4, '0'));
    for i in 0 .. n_idf loop
      closet := case when i = 0 then 'MDF' else 'IDF-' || i end;
      if i > 0 then
        insert into net_nodes (site, hostname, kind, role, closet, rack, ip, mac, vendor, model, serial, firmware, purchased, warranty_ends, cost, replacement_cost, life_years, criticality, cpu_pct, latency_ms, temp_c, ports_total, ports_up)
          values (s.id, s.key || '-IDF' || i || '-UPS', 'UPS', 'Closet UPS', closet, 'R1', format('10.%s.%s.5', site_no, i), upper(md5(random()::text)::varchar(12)), 'APC', 'Smart-UPS SMT1500RM2U',
                  'AS' || floor(random() * 9999999), 'UPS 15.5', refresh, refresh + 1095, 1100, 1250, 8, 3, 5, 1.5, 28, 1, 1) returning id into cups;
        insert into net_ups (node, capacity_va, rated_runtime_min, load_pct, charge_pct, battery_installed, battery_life_months, last_self_test, self_test_result, input_v, temp_c)
          values (cups, 1500, 5.5, 25 + random() * 50 + case when random() < 0.05 then 30 else 0 end, 100, greatest(refresh, current_date - (floor(random() * 2100))::int), 48,
                  current_date - (floor(random() * 30))::int, case when random() < 0.06 then 'Failed' else 'Passed' end, 118 + random() * 5, 25 + random() * 8);
      end if;
      first_sw := null;
      for j in 1 .. case when i = 0 then 1 else n_sw end loop
        insert into net_nodes (site, hostname, kind, role, closet, rack, ip, mac, vendor, model, serial, firmware, purchased, warranty_ends, cost, replacement_cost, life_years, criticality, cpu_pct, latency_ms, mem_pct, temp_c, ports_total, ports_up, poe_budget_w, poe_used_w, ups, parent)
          values (s.id, s.key || case when i = 0 then '-MDF' else '-IDF' || i end || '-SW' || j, 'Access switch', 'Access', closet, 'R1', format('10.%s.%s.%s', site_no, i, 10 + j), upper(md5(random()::text)::varchar(12)),
                  case when cold then 'Cisco' else 'Aruba' end, case when cold then 'Catalyst 2960X-48FPD' else 'CX 6300M 48G PoE' end, 'SW' || floor(random() * 9999999),
                  case when cold then '15.2(7)E8' else '10.13.1010' end, refresh + (floor(random() * 60))::int, refresh + case when cold then 1826 else 3652 end, 3800, 4200, 7, 3,
                  6 + random() * 25, 1 + random() * 4, 25 + random() * 30, 33 + random() * 12, 52, 20 + floor(random() * 30), 740, 120 + random() * 400,
                  cups, case when j = 1 or i = 0 then dist else first_sw end)
          returning id into sw;
        if j = 1 then first_sw := sw; end if;
        swl := swl || sw;
        insert into net_links (a, b, a_port, b_port, media, speed_mbps, util_pct)
          values (case when j = 1 or i = 0 then dist else first_sw end, sw, case when j = 1 or i = 0 then '1/1/' || (2 + i) else '1/1/52' end, '1/1/49',
                  case when j = 1 or i = 0 then 'Fiber' else 'Copper' end, 10000, 4 + random() * 35);
      end loop;
      if i = 0 then update net_nodes set parent = first_sw where id = (select id from net_nodes where hostname = s.key || '-MDF-UPS'); end if;
      if i > 0 then update net_nodes set parent = first_sw where id = cups; end if;
    end loop;
    for k in 1 .. n_ap loop
      ap_parent := swl[1 + (k - 1) % array_length(swl, 1)];
      insert into net_nodes (site, hostname, kind, role, closet, ip, mac, vendor, model, serial, firmware, purchased, warranty_ends, cost, replacement_cost, life_years, criticality, clients, latency_ms, parent, ups)
        select s.id, s.key || '-AP-' || lpad(k::text, 3, '0'), 'Access point', 'Classroom wireless', p.closet, format('10.%s.%s.%s', site_no, 100 + (k / 250), 1 + k % 250),
               upper(md5(random()::text)::varchar(12)), case when ap_refresh < date '2020-01-01' then 'Cisco' else 'Aruba' end,
               case when ap_refresh < date '2020-01-01' then 'AIR-AP2802I' else 'AP-535' end, 'AP' || floor(random() * 9999999),
               case when ap_refresh < date '2020-01-01' then '8.10.185' else '10.4.1.3' end, ap_refresh, ap_refresh + 1826, 650, 780, 5, 1,
               (floor(random() * 32))::int, 2 + random() * 5, ap_parent, p.ups
          from net_nodes p where p.id = ap_parent;
    end loop;
  end loop;

  select id into fhs_sw from net_nodes where hostname = 'FHS-IDF3-SW1';
  perform _net_set_down(fhs_sw, 'Down', false, 'Switch stopped responding. Last log: PSU 1 fault.');
  update net_events set started_at = now() - interval '22 minutes' where node = fhs_sw;
  update net_nodes set status_since = now() - interval '22 minutes' where status in ('Down', 'Unreachable');
  select n.id into pge_ups from net_nodes n where n.hostname = 'PGE-MDF-UPS';
  update net_ups set on_battery = true, on_battery_since = now() - interval '6 minutes', runtime_min = 17, charge_pct = 71, battery_installed = current_date - 1550 where node = pge_ups;
  insert into net_events (node, root, kind, severity, message, started_at) values (pge_ups, pge_ups, 'On battery', 'Critical', 'Utility power lost. Running on battery.', now() - interval '6 minutes');
  for ev_node in select id from net_nodes where kind = 'Access point' and status = 'Up' and site in (select id from net_sites where level = 'Elementary') order by random() limit 3 loop
    perform _net_set_down(ev_node.id, 'Down', false, 'No response to ping or SNMP.');
    update net_events set started_at = now() - (random() * interval '3 hours') where node = ev_node.id and ended_at is null;
  end loop;
  select id into pk from net_nodes where hostname like 'CRE%-MDF-DS1' limit 1;
  if pk is not null then update net_nodes set cpu_pct = 96, temp_c = 58 where id = pk; perform _net_set_down(pk, 'Degraded', false, 'CPU above 90% for 3 polls; temperature 58 C.'); end if;
  update net_links set util_pct = 93, speed_mbps = 1000 where b = (select id from net_nodes where hostname like 'RID%-MDF-DS1' limit 1) and a in (core1, core2);
  insert into net_events (node, root, kind, severity, message, started_at)
    select id, id, 'High utilization', 'Warning', 'WAN uplink above 90% for 15 minutes on a 1 Gbps circuit.', now() - interval '41 minutes' from net_nodes where hostname like 'RID%-MDF-DS1' limit 1;

  for ev_node in select id, kind from net_nodes where kind in ('Access point', 'Access switch', 'Distribution') and status = 'Up' order by random() limit 140 loop
    dur := case when ev_node.kind = 'Access point' then 3 + floor(random() * 40) else 4 + floor(random() * 90) end;
    t0 := now() - (random() * interval '29 days') - interval '1 day';
    select count(*) into kids from net_nodes where parent = ev_node.id;
    insert into net_events (node, root, kind, severity, message, started_at, ended_at, suppressed)
      values (ev_node.id, ev_node.id, 'Down', case when ev_node.kind = 'Access point' then 'Warning' else 'Critical' end,
              case when ev_node.kind = 'Access point' then 'No response to ping or SNMP.' else 'Switch stopped responding.' end, t0, t0 + make_interval(mins => dur), kids);
  end loop;
  insert into net_events (node, root, kind, severity, message, started_at, ended_at)
    select x.node, x.node, 'On battery', 'Critical', 'Utility power lost. Running on battery.', x.t, x.t + interval '9 minutes'
      from (select u.node, now() - (random() * interval '25 days') - interval '2 days' t from net_ups u order by random() limit 12) x;

  for i in 0 .. 59 loop
    insert into net_samples (at, up, down, degraded, unreachable, wan_mbps, health)
      select now() - make_interval(secs => (59 - i) * 10), count(*) filter (where status = 'Up'), count(*) filter (where status = 'Down'), count(*) filter (where status = 'Degraded'),
             count(*) filter (where status = 'Unreachable'), 14000 + random() * 3000, _net_health() + (random() - 0.5)::numeric from net_nodes;
  end loop;

  update records r set data = r.data || jsonb_build_object('lead_days', case r.key when 'T-AP' then 21 when 'T-SFP' then 14 when 'T-TONER' then 5 else 7 end)
   where r.org_id = org and r.kind = 'item' and r.data ->> 'department' = 'technology';

  insert into roles (org_id, name, base, is_base) values (org, 'Network Administrator', 'Specialist', false) on conflict do nothing;
  update role_assignments set role = 'Network Administrator' where org_id = org and person_id = 'd0000000-0000-0000-0000-000000000015' and department_id = 'technology';
  update people set title = 'Network Administrator', full_name = 'Demo Network Administrator' where id = 'd0000000-0000-0000-0000-000000000015';
  insert into role_capabilities (org_id, base, capability) values
    (org, 'Director', 'technology.plan.manage'), (org, 'Director', 'technology.network.view'), (org, 'Director', 'technology.network.manage'),
    (org, 'Network Administrator', 'technology.network.view'), (org, 'Network Administrator', 'technology.network.manage'), (org, 'Network Administrator', 'technology.device.manage')
  on conflict do nothing;
end $seed$;

update demo_personas set role_label = 'Network Administrator',
  description = 'Runs the network command center: live map, alerts folded to root cause, UPS runtime. Also works network tickets.'
 where key = 'it_network';
