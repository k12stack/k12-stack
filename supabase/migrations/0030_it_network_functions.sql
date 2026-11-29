-- Applied to the dev project on 2026-11-28 as migration 20261128193508_it_network_functions.

create or replace function _net_can_view() returns boolean language sql stable security definer set search_path to 'public' as $$
  select has_capability(current_person_id(), 'technology.network.view')
$$;

create or replace function ups_eval(p_node uuid) returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare u net_ups; age numeric; health numeric; at_load numeric; proj numeric; protects int; reasons jsonb := '[]'; verdict text; tone text; summ text; bat_cost numeric;
begin
  select * into u from net_ups where node = p_node;
  if not found then return null; end if;
  age := round(((current_date - coalesce(u.battery_installed, current_date)) / 30.44)::numeric, 0);
  health := greatest(0.3, 1 - 0.55 * power(least(age / nullif(u.battery_life_months, 0), 1.6), 1.6))::numeric;
  at_load := (u.rated_runtime_min * power(100.0 / greatest(u.load_pct, 5), 1.2))::numeric;
  proj := round(at_load * health * (u.charge_pct / 100.0));
  select count(*) into protects from net_nodes where ups = p_node;
  bat_cost := case when u.capacity_va <= 1500 then 180 when u.capacity_va <= 3000 then 420 else 2400 end;
  reasons := reasons || jsonb_build_object('ok', u.load_pct <= 80, 'text', format('Load: %s%% of %s VA, powering %s devices.', round(u.load_pct), u.capacity_va, protects));
  reasons := reasons || jsonb_build_object('ok', age < u.battery_life_months, 'text', format('Battery: %s months old of a %s-month life, about %s%% of new capacity.', age, u.battery_life_months, round(health * 100)));
  reasons := reasons || jsonb_build_object('ok', proj >= 15, 'text', format('Runtime: about %s minutes at this load%s.', proj,
                 case when u.runtime_min is not null then format('; the UPS itself reports %s', round(u.runtime_min)) else '' end));
  if u.last_self_test is not null then
    reasons := reasons || jsonb_build_object('ok', coalesce(u.self_test_result, 'Passed') = 'Passed', 'text', format('Self-test: %s on %s.', lower(coalesce(u.self_test_result, 'passed')), to_char(u.last_self_test, 'Mon DD, YYYY')));
  end if;
  if u.on_battery then
    verdict := 'On battery'; tone := 'bad';
    summ := format('Running on battery%s. About %s minutes left before the closet goes dark.', case when u.on_battery_since is not null then ' for ' || greatest(1, round(extract(epoch from now() - u.on_battery_since) / 60)) || ' min' else '' end, coalesce(round(u.runtime_min), proj));
  elsif age >= u.battery_life_months then
    verdict := 'Replace battery'; tone := 'bad'; summ := format('The battery is past its life. Replace it (about %s).', money_text(bat_cost));
  elsif proj < 10 then
    verdict := 'Replace battery'; tone := 'warn'; summ := format('Under 10 minutes of runtime at this load. Replace the battery (about %s) or move load.', money_text(bat_cost));
  elsif u.load_pct > 80 then
    verdict := 'Overloaded'; tone := 'warn'; summ := 'Over 80% load. Move devices to another UPS or size up.';
  elsif age >= u.battery_life_months - 6 then
    verdict := 'Plan battery replacement'; tone := 'warn'; summ := format('The battery reaches its life within 6 months. Budget about %s.', money_text(bat_cost));
  else
    verdict := 'Healthy'; tone := 'ok'; summ := format('About %s minutes of runtime. Nothing to do.', proj);
  end if;
  return jsonb_build_object('projected_min', proj, 'health_pct', round(health * 100), 'age_months', age, 'protects', protects, 'battery_cost', bat_cost,
    'rec', jsonb_build_object('verdict', verdict, 'tone', tone, 'summary', summ, 'reasons', reasons));
end $$;

create or replace function _net_health() returns numeric language sql stable security definer set search_path to 'public' as $$
  select greatest(0, round((100 * (1 - coalesce(sum(case when status in ('Down', 'Unreachable') then criticality * criticality when status = 'Degraded' then criticality * criticality * 0.4 else 0 end), 0)
                                 / nullif(sum(criticality * criticality), 0))
                     - least(10, 2 * (select count(*) from net_ups where on_battery)))::numeric, 1))
    from net_nodes where monitored and status <> 'Maintenance'
$$;

create or replace function _net_code(s text) returns text language sql immutable as $$
  select case s when 'Up' then 'U' when 'Down' then 'D' when 'Degraded' then 'G' when 'Unreachable' then 'X' else 'M' end
$$;

create or replace function net_overview() returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); win interval := interval '30 days'; total int; down_s numeric; out jsonb;
begin
  if not _net_can_view() then return refuse('technology.network.view', 'The network command center needs "See network health".', null); end if;
  select count(*) into total from net_nodes where monitored;
  select coalesce(sum(extract(epoch from (least(coalesce(e.ended_at, now()), now()) - greatest(e.started_at, now() - win))) * (1 + e.suppressed)), 0) into down_s
    from net_events e where e.kind = 'Down' and coalesce(e.ended_at, now()) > now() - win;
  select jsonb_build_object('allowed', true, 'at', now(),
    'demo', exists (select 1 from organizations where id = current_org() and kind in ('demo', 'sandbox')),
    'can_manage', has_capability(me, 'technology.network.manage'),
    'health', _net_health(),
    'availability', round(100 * (1 - down_s / nullif(total * extract(epoch from win), 0)), 3),
    'counts', (select jsonb_build_object('total', count(*), 'up', count(*) filter (where status = 'Up'), 'down', count(*) filter (where status = 'Down'),
                 'degraded', count(*) filter (where status = 'Degraded'), 'unreachable', count(*) filter (where status = 'Unreachable'),
                 'maintenance', count(*) filter (where status = 'Maintenance'), 'clients', coalesce(sum(clients), 0),
                 'sites', (select count(*) from net_sites)) from net_nodes),
    'kinds', (select jsonb_object_agg(kind, jsonb_build_object('n', n, 'bad', bad)) from (select kind, count(*) n, count(*) filter (where status in ('Down', 'Unreachable', 'Degraded')) bad from net_nodes group by kind) k),
    'wan', (select jsonb_build_object('mbps', round(coalesce(sum(l.util_pct * l.speed_mbps / 100.0), 0)), 'capacity', coalesce(sum(l.speed_mbps), 0))
              from net_links l join net_nodes a on a.id = l.a join net_nodes b on b.id = l.b where l.media = 'WAN' or (a.kind = 'Core' and b.kind = 'Distribution')),
    'ups', (select jsonb_build_object('total', count(*), 'on_battery', count(*) filter (where u.on_battery),
               'battery_due', count(*) filter (where (current_date - u.battery_installed) / 30.44 >= u.battery_life_months),
               'low', count(*) filter (where (ups_eval(u.node) ->> 'projected_min')::numeric < 15)) from net_ups u),
    'ups_watch', (select coalesce(jsonb_agg(x order by x.ord, (x.eval ->> 'projected_min')::numeric), '[]') from (
        select n.id, n.hostname, s.name site, n.closet, ue.eval, case when u.on_battery then 0 when ue.eval -> 'rec' ->> 'tone' = 'bad' then 1 else 2 end ord
          from net_ups u join net_nodes n on n.id = u.node join net_sites s on s.id = n.site cross join lateral (select ups_eval(u.node) eval) ue
         where u.on_battery or ue.eval -> 'rec' ->> 'tone' <> 'ok' order by ord, (ue.eval ->> 'projected_min')::numeric limit 8) x),
    'incidents', (select coalesce(jsonb_agg(x), '[]') from (
        select e.id, e.kind, e.severity, e.message, e.started_at, e.suppressed, e.acknowledged_at is not null as acknowledged, e.ticket,
               n.id node, n.hostname, n.kind node_kind, n.closet, s.name site, s.id site_id
          from net_events e join net_nodes n on n.id = e.node join net_sites s on s.id = n.site
         where e.ended_at is null
         order by case e.severity when 'Critical' then 0 when 'Warning' then 1 else 2 end, e.suppressed desc, e.started_at desc limit 40) x),
    'sites', (select coalesce(jsonb_agg(x order by x.name), '[]') from (
        select s.id, s.key, s.name, s.kind, s.level, s.lat, s.lng, count(n.*) nodes,
               count(*) filter (where n.status in ('Down', 'Unreachable')) down, count(*) filter (where n.status = 'Degraded') degraded,
               coalesce(sum(n.clients), 0) clients,
               (select count(*) from net_ups u join net_nodes un on un.id = u.node where un.site = s.id and u.on_battery) on_battery
          from net_sites s left join net_nodes n on n.site = s.id group by s.id) x),
    'top_links', (select coalesce(jsonb_agg(x), '[]') from (
        select l.id, a.hostname a, b.hostname b, l.media, l.speed_mbps, round(l.util_pct) util, sb.name site
          from net_links l join net_nodes a on a.id = l.a join net_nodes b on b.id = l.b join net_sites sb on sb.id = b.site
         order by l.util_pct desc limit 8) x),
    'samples', (select coalesce(jsonb_agg(x order by x.at), '[]') from (select at, health, wan_mbps, down, degraded, unreachable from net_samples order by at desc limit 60) x),
    'live', jsonb_build_object(
       'nodes', (select coalesce(jsonb_agg(jsonb_build_array(id, _net_code(status))), '[]') from net_nodes where status <> 'Up'),
       'links', (select coalesce(jsonb_agg(jsonb_build_array(id, round(util_pct), _net_code(status))), '[]') from net_links))
  ) into out;
  return out;
end $$;

create or replace function net_topology() returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare out jsonb;
begin
  if not _net_can_view() then return refuse('technology.network.view', 'The network map needs "See network health".', null); end if;
  with s as (select row_number() over (order by kind <> 'Data center', name) - 1 as i, * from net_sites),
  n as (select row_number() over (order by s.i, case x.kind when 'Core' then 0 when 'Router' then 1 when 'Firewall' then 2 when 'Wireless controller' then 3 when 'Server' then 4
                                   when 'Distribution' then 5 when 'Access switch' then 6 when 'UPS' then 7 else 8 end, x.closet, x.hostname) - 1 as i, x.*, s.i as si
          from net_nodes x join s on s.id = x.site)
  select jsonb_build_object('allowed', true,
    'sites', (select jsonb_agg(jsonb_build_object('i', i, 'id', id, 'key', key, 'name', name, 'kind', kind, 'level', level, 'lat', lat, 'lng', lng) order by i) from s),
    'nodes', (select jsonb_agg(jsonb_build_array(n.id, n.si,
                 case n.kind when 'Core' then 'C' when 'Distribution' then 'D' when 'Access switch' then 'S' when 'Router' then 'R' when 'Firewall' then 'F'
                             when 'Wireless controller' then 'W' when 'Access point' then 'A' when 'UPS' then 'U' else 'V' end,
                 _net_code(n.status), p.i, n.closet, n.hostname, u.i) order by n.i)
                from n left join n p on p.id = n.parent left join n u on u.id = n.ups),
    'links', (select coalesce(jsonb_agg(jsonb_build_array(l.id, na.i, nb.i, round(l.util_pct), l.media, _net_code(l.status), l.speed_mbps)), '[]')
                from net_links l join n na on na.id = l.a join n nb on nb.id = l.b)
  ) into out;
  return out;
end $$;

create or replace function net_search(p_q text default null, p_site uuid default null, p_kind text default null, p_status text default null,
  p_limit int default 50, p_offset int default 0) returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare q text := nullif(trim(coalesce(p_q, '')), ''); out jsonb;
begin
  if not _net_can_view() then return refuse('technology.network.view', 'The device list needs "See network health".', null); end if;
  with f as (
    select n.*, s.name site_name from net_nodes n join net_sites s on s.id = n.site
     where (q is null or n.hostname ilike '%' || q || '%' or coalesce(n.ip, '') ilike q || '%' or coalesce(n.mac, '') ilike '%' || q || '%'
            or coalesce(n.model, '') ilike '%' || q || '%' or coalesce(n.serial, '') ilike '%' || q || '%' or coalesce(n.closet, '') ilike '%' || q || '%'
            or coalesce(n.vendor, '') ilike '%' || q || '%' or s.name ilike '%' || q || '%')
  ),
  g as (select * from f where (p_site is null or site = p_site) and (p_kind is null or kind = p_kind)
          and (p_status is null or status = p_status or (p_status = 'Problems' and status <> 'Up')))
  select jsonb_build_object('allowed', true, 'total', (select count(*) from g),
    'facets', jsonb_build_object(
      'kind', (select coalesce(jsonb_agg(jsonb_build_object('v', kind, 'n', c) order by c desc), '[]') from (select kind, count(*) c from f where (p_site is null or site = p_site) group by 1) x),
      'status', (select coalesce(jsonb_agg(jsonb_build_object('v', status, 'n', c) order by c desc), '[]') from (select status, count(*) c from f where (p_site is null or site = p_site) and (p_kind is null or kind = p_kind) group by 1) x)),
    'rows', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'hostname', g.hostname, 'kind', g.kind, 'site', g.site_name, 'site_id', g.site, 'closet', g.closet,
                 'ip', g.ip, 'mac', g.mac, 'vendor', g.vendor, 'model', g.model, 'status', g.status, 'status_since', g.status_since, 'cpu', round(g.cpu_pct),
                 'latency', g.latency_ms, 'clients', g.clients, 'ports_up', g.ports_up, 'ports_total', g.ports_total, 'warranty_ends', g.warranty_ends,
                 'ups', (select hostname from net_nodes x where x.id = g.ups), 'parent', (select hostname from net_nodes x where x.id = g.parent))), '[]')
             from (select * from g order by case status when 'Down' then 0 when 'Unreachable' then 1 when 'Degraded' then 2 when 'Maintenance' then 3 else 4 end, site_name, hostname
                    limit least(greatest(p_limit, 1), 500) offset greatest(p_offset, 0)) g)
  ) into out;
  return out;
end $$;

create or replace function net_node(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare n net_nodes; s net_sites; out jsonb; path jsonb; anc uuid[]; up jsonb := '{}'; w text; secs numeric; down_s numeric; rep jsonb; age numeric; reasons jsonb := '[]';
begin
  if not _net_can_view() then return refuse('technology.network.view', 'Device details need "See network health".', null); end if;
  select * into n from net_nodes where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That device no longer exists.'); end if;
  select * into s from net_sites where id = n.site;
  with recursive a as (select id, parent, hostname, kind, status, 0 d from net_nodes where id = p_id
                       union all select x.id, x.parent, x.hostname, x.kind, x.status, a.d + 1 from net_nodes x join a on x.id = a.parent where a.d < 12)
  select jsonb_agg(jsonb_build_object('id', id, 'hostname', hostname, 'kind', kind, 'status', status) order by d desc), array_agg(id) into path, anc from a;
  foreach w in array array['24 hours', '7 days', '30 days'] loop
    secs := extract(epoch from w::interval);
    select coalesce(sum(extract(epoch from (least(coalesce(e.ended_at, now()), now()) - greatest(e.started_at, now() - w::interval)))), 0) into down_s
      from net_events e where e.node = any (anc) and e.kind = 'Down' and coalesce(e.ended_at, now()) > now() - w::interval;
    up := up || jsonb_build_object(w, round(100 * greatest(0, 1 - least(down_s, secs) / secs), 3));
  end loop;
  age := round(((current_date - n.purchased) / 365.25)::numeric, 1);
  if n.purchased is not null then
    reasons := reasons || jsonb_build_object('ok', age < coalesce(n.life_years, 7), 'text', format('Age: %s of %s expected years.', age, coalesce(n.life_years, 7)));
    reasons := reasons || jsonb_build_object('ok', n.warranty_ends >= current_date, 'text', case when n.warranty_ends >= current_date then format('Warranty: covered until %s.', to_char(n.warranty_ends, 'Mon DD, YYYY')) else format('Warranty: ended %s.', to_char(n.warranty_ends, 'Mon DD, YYYY')) end);
    reasons := reasons || jsonb_build_object('ok', null, 'text', format('Replacement: about %s.', money_text(coalesce(n.replacement_cost, n.cost, 0))));
    rep := case when age >= coalesce(n.life_years, 7) then jsonb_build_object('verdict', 'Plan replacement', 'tone', 'warn', 'summary', 'Past its expected life. Put it in the replacement plan.', 'reasons', reasons)
                when n.warranty_ends < current_date then jsonb_build_object('verdict', 'Keep, watch closely', 'tone', 'warn', 'summary', 'Within its life but out of warranty; failures are paid by the district.', 'reasons', reasons)
                else jsonb_build_object('verdict', 'Keep', 'tone', 'ok', 'summary', 'Within its life and under warranty.', 'reasons', reasons) end;
  end if;
  select jsonb_build_object('allowed', true, 'can_manage', has_capability(current_person_id(), 'technology.network.manage'),
    'node', to_jsonb(n), 'site', jsonb_build_object('id', s.id, 'name', s.name, 'key', s.key, 'location_key', (select key from records where id = s.location)),
    'path', path, 'uptime', up, 'lifecycle', rep,
    'children', (select coalesce(jsonb_object_agg(kind, c), '{}') from (select kind, count(*) c from net_nodes where parent = p_id group by 1) z),
    'ups', case when n.ups is not null then jsonb_build_object('id', n.ups, 'hostname', (select hostname from net_nodes where id = n.ups)) || coalesce(ups_eval(n.ups), '{}') end,
    'ups_self', case when n.kind = 'UPS' then (select to_jsonb(u) from net_ups u where u.node = p_id) || coalesce(ups_eval(p_id), '{}') end,
    'protects', case when n.kind = 'UPS' then (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'hostname', hostname, 'kind', kind, 'status', status) order by kind, hostname), '[]') from net_nodes where ups = p_id) end,
    'links', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'other', o.hostname, 'other_id', o.id, 'other_kind', o.kind, 'port', case when l.a = p_id then l.a_port else l.b_port end,
                 'other_port', case when l.a = p_id then l.b_port else l.a_port end, 'media', l.media, 'speed', l.speed_mbps, 'util', round(l.util_pct), 'status', l.status, 'carrier', l.carrier, 'circuit', l.circuit_id)), '[]')
              from net_links l join net_nodes o on o.id = case when l.a = p_id then l.b else l.a end where l.a = p_id or l.b = p_id),
    'events', (select coalesce(jsonb_agg(x order by x.started_at desc), '[]') from (select id, kind, severity, message, started_at, ended_at, suppressed, node <> p_id as upstream,
                  (select hostname from net_nodes where id = e.node) hostname from net_events e where e.node = any (anc) and e.started_at > now() - interval '30 days' order by started_at desc limit 25) x)
  ) into out;
  return out;
end $$;

create or replace function net_ups_list(p_q text default null, p_site uuid default null, p_verdict text default null) returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare q text := nullif(trim(coalesce(p_q, '')), ''); out jsonb;
begin
  if not _net_can_view() then return refuse('technology.network.view', 'UPS power needs "See network health".', null); end if;
  with f as (
    select n.id, n.hostname, n.closet, n.model, n.status, s.name site, s.id site_id, u.capacity_va, u.load_pct, u.charge_pct, u.runtime_min, u.on_battery, u.battery_installed,
           u.battery_life_months, u.last_self_test, u.self_test_result, ups_eval(n.id) eval
      from net_ups u join net_nodes n on n.id = u.node join net_sites s on s.id = n.site
     where (q is null or n.hostname ilike '%' || q || '%' or s.name ilike '%' || q || '%' or coalesce(n.closet, '') ilike '%' || q || '%' or coalesce(n.model, '') ilike '%' || q || '%')
       and (p_site is null or s.id = p_site)
  )
  select jsonb_build_object('allowed', true,
    'summary', (select jsonb_build_object('total', count(*), 'protected', coalesce(sum((eval ->> 'protects')::int), 0), 'on_battery', count(*) filter (where on_battery),
                  'min_runtime', min((eval ->> 'projected_min')::numeric), 'median_runtime', percentile_cont(0.5) within group (order by (eval ->> 'projected_min')::numeric),
                  'replace', count(*) filter (where eval -> 'rec' ->> 'verdict' = 'Replace battery'),
                  'replace_cost', coalesce(sum((eval ->> 'battery_cost')::numeric) filter (where eval -> 'rec' ->> 'verdict' = 'Replace battery'), 0),
                  'plan', count(*) filter (where eval -> 'rec' ->> 'verdict' = 'Plan battery replacement'),
                  'plan_cost', coalesce(sum((eval ->> 'battery_cost')::numeric) filter (where eval -> 'rec' ->> 'verdict' = 'Plan battery replacement'), 0)) from f),
    'facets', (select coalesce(jsonb_agg(jsonb_build_object('v', v, 'n', c) order by c desc), '[]') from (select eval -> 'rec' ->> 'verdict' v, count(*) c from f group by 1) x),
    'rows', (select coalesce(jsonb_agg(to_jsonb(f) order by case when f.on_battery then 0 when f.eval -> 'rec' ->> 'tone' = 'bad' then 1 when f.eval -> 'rec' ->> 'tone' = 'warn' then 2 else 3 end,
                                                   (f.eval ->> 'projected_min')::numeric), '[]')
               from f where p_verdict is null or f.eval -> 'rec' ->> 'verdict' = p_verdict)
  ) into out;
  return out;
end $$;

create or replace function _net_set_down(p_node uuid, p_status text, p_simulated boolean, p_message text) returns int
language plpgsql security definer set search_path to 'public' as $$
declare n net_nodes; kids int := 0;
begin
  select * into n from net_nodes where id = p_node;
  update net_nodes set status = p_status, status_since = now() where id = p_node;
  if p_status = 'Down' then
    with recursive d as (select id from net_nodes where parent = p_node union all select x.id from net_nodes x join d on x.parent = d.id)
    update net_nodes set status = 'Unreachable', status_since = now() where id in (select id from d) and status in ('Up', 'Degraded');
    get diagnostics kids = row_count;
  end if;
  insert into net_events (node, root, kind, severity, message, suppressed, simulated)
    values (p_node, p_node, p_status, case when p_status = 'Down' and n.kind <> 'Access point' then 'Critical' else 'Warning' end,
            p_message || case when kids > 0 then format(' %s devices behind it are unreachable; their alerts are folded into this one.', kids) else '' end, kids, p_simulated);
  return kids;
end $$;

create or replace function _net_recover(p_event uuid) returns void
language plpgsql security definer set search_path to 'public' as $$
declare e net_events;
begin
  select * into e from net_events where id = p_event;
  update net_events set ended_at = now() where id = p_event;
  if e.kind in ('Down', 'Degraded') then
    update net_nodes set status = 'Up', status_since = now(), cpu_pct = least(cpu_pct, 40) where id = e.node and status in ('Down', 'Degraded');
    if e.kind = 'Down' then
      with recursive d as (select id from net_nodes where parent = e.node union all select x.id from net_nodes x join d on x.parent = d.id)
      update net_nodes set status = 'Up', status_since = now() where id in (select id from d) and status = 'Unreachable';
    end if;
  elsif e.kind = 'On battery' then
    update net_ups set on_battery = false, on_battery_since = null, charge_pct = greatest(charge_pct, 60), runtime_min = null where node = e.node;
  end if;
end $$;

create or replace function net_tick() returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare last timestamptz; pick uuid; e record; h numeric;
begin
  if not _net_can_view() then return jsonb_build_object('allowed', false); end if;
  if not exists (select 1 from organizations where id = current_org() and kind in ('demo', 'sandbox')) then return jsonb_build_object('allowed', true, 'ticked', false); end if;
  select max(at) into last from net_samples;
  if last > now() - interval '6 seconds' then return jsonb_build_object('allowed', true, 'ticked', false); end if;

  update net_links set util_pct = least(97, greatest(1, util_pct + ((random() - 0.5) * 9)::numeric)) where status <> 'Down';
  update net_nodes set cpu_pct = least(99, greatest(2, cpu_pct + ((random() - 0.5) * 7)::numeric)),
                       latency_ms = round(least(60, greatest(0.3, latency_ms + ((random() - 0.5) * 1.5)::numeric)), 1), last_poll = now()
   where kind <> 'Access point' and status in ('Up', 'Degraded');
  update net_nodes set clients = greatest(0, clients + floor((random() - 0.5) * 6)::int) where kind = 'Access point' and status = 'Up' and random() < 0.12;

  if random() < 0.22 then
    select id into pick from net_nodes where kind = 'Access point' and status = 'Up' order by random() limit 1;
    if pick is not null then perform _net_set_down(pick, 'Down', true, 'No response to ping or SNMP.'); end if;
  end if;
  if random() < 0.05 then
    select id into pick from net_nodes where kind = 'Access switch' and status = 'Up' order by random() limit 1;
    if pick is not null then perform _net_set_down(pick, 'Down', true, 'Switch stopped responding.'); end if;
  end if;
  if random() < 0.08 then
    select id into pick from net_nodes where kind in ('Access switch', 'Distribution') and status = 'Up' order by random() limit 1;
    if pick is not null then update net_nodes set cpu_pct = 94 + (random() * 5)::numeric where id = pick; perform _net_set_down(pick, 'Degraded', true, 'CPU above 90% for 3 polls.'); end if;
  end if;
  if random() < 0.03 then
    select node into pick from net_ups where not on_battery order by random() limit 1;
    if pick is not null then
      update net_ups set on_battery = true, on_battery_since = now(), runtime_min = (ups_eval(pick) ->> 'projected_min')::numeric where node = pick;
      insert into net_events (node, root, kind, severity, message, simulated) values (pick, pick, 'On battery', 'Critical', 'Utility power lost. Running on battery.', true);
    end if;
  end if;

  for e in select id from net_events where simulated and ended_at is null and started_at < now() - interval '40 seconds' and random() < 0.35 loop
    perform _net_recover(e.id);
  end loop;
  update net_ups set runtime_min = greatest(2, coalesce(runtime_min, 20) - 0.3), charge_pct = greatest(5, charge_pct - 1.2) where on_battery;
  update net_ups set charge_pct = least(100, charge_pct + 3) where not on_battery and charge_pct < 100;

  h := _net_health();
  insert into net_samples (up, down, degraded, unreachable, wan_mbps, health)
    select count(*) filter (where status = 'Up'), count(*) filter (where status = 'Down'), count(*) filter (where status = 'Degraded'), count(*) filter (where status = 'Unreachable'),
           (select round(coalesce(sum(l.util_pct * l.speed_mbps / 100.0), 0)) from net_links l join net_nodes a on a.id = l.a join net_nodes b on b.id = l.b where l.media = 'WAN' or (a.kind = 'Core' and b.kind = 'Distribution')),
           h
      from net_nodes;
  delete from net_samples where at < now() - interval '3 hours';
  return jsonb_build_object('allowed', true, 'ticked', true);
end $$;

create or replace function net_ack(p_event uuid) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id();
begin
  if not has_capability(me, 'technology.network.manage') then return refuse('technology.network.manage', 'Acknowledging alerts needs "Manage network devices".', p_event::text); end if;
  update net_events set acknowledged_by = me, acknowledged_at = now() where id = p_event and acknowledged_at is null;
  perform write_audit('technology.network.ack', 'Allowed', p_event::text);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function net_set_maintenance(p_node uuid, p_on boolean) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); h text;
begin
  if not has_capability(me, 'technology.network.manage') then return refuse('technology.network.manage', 'Maintenance mode needs "Manage network devices".', p_node::text); end if;
  select hostname into h from net_nodes where id = p_node;
  if p_on then
    update net_nodes set status = 'Maintenance', status_since = now() where id = p_node;
    update net_events set ended_at = now() where node = p_node and ended_at is null;
  else
    update net_nodes set status = 'Up', status_since = now() where id = p_node and status = 'Maintenance';
  end if;
  insert into net_events (node, root, kind, severity, message, ended_at)
    values (p_node, p_node, 'Config change', 'Info', case when p_on then 'Put in maintenance by ' else 'Taken out of maintenance by ' end || (select full_name from people where id = me) || '.', now());
  perform write_audit('technology.network.maintenance', 'Allowed', h || case when p_on then ' on' else ' off' end);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function net_open_ticket(p_event uuid) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); e net_events; n net_nodes; s net_sites; r jsonb; loc text;
begin
  if not (has_capability(me, 'technology.network.manage') or has_capability(me, 'technology.ticket.create')) then
    return refuse('technology.network.manage', 'Opening a ticket from an alert needs "Manage network devices".', p_event::text);
  end if;
  select * into e from net_events where id = p_event;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That alert no longer exists.'); end if;
  if e.ticket is not null then return jsonb_build_object('allowed', false, 'reason', format('%s is already open for this alert.', e.ticket)); end if;
  select * into n from net_nodes where id = e.node; select * into s from net_sites where id = n.site;
  select key into loc from records where id = s.location;
  r := create_it_ticket(format('%s %s: %s', n.kind, lower(e.kind), n.hostname),
         concat_ws(E'\n', e.message, format('Site: %s%s.', s.name, coalesce(', ' || n.closet, '')), case when e.suppressed > 0 then format('%s dependent devices are unreachable.', e.suppressed) end, 'Opened from the network command center.'),
         'Network', case when e.severity = 'Critical' then 'Critical' else 'High' end, loc, n.closet);
  if coalesce((r ->> 'allowed')::boolean, false) then
    update net_events set ticket = coalesce(r ->> 'id', r ->> 'ticket'), acknowledged_by = coalesce(acknowledged_by, me), acknowledged_at = coalesce(acknowledged_at, now()) where id = p_event;
  end if;
  return r;
end $$;

select _hand_functions_to_app();
