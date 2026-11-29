-- Applied to the dev project on 2026-11-28 as migration 20261128195407_it_network_fix_rebase_perf.

create or replace function _net_rebase() returns void
language plpgsql security definer set search_path to 'public' as $$
declare last timestamptz; d interval;
begin
  select max(at) into last from net_samples;
  if last is null or abs(extract(epoch from now() - last)) < 1800 then return; end if;
  d := now() - last;
  update net_events set started_at = started_at + d, ended_at = ended_at + d, acknowledged_at = acknowledged_at + d;
  update net_nodes set status_since = least(now(), status_since + d), last_poll = now();
  update net_ups set on_battery_since = on_battery_since + d;
  update net_samples set at = at + d;
end $$;

-- Cheap projected runtime for counting and sorting; ups_eval() gives the full recommendation.
create or replace function _ups_proj(u net_ups) returns numeric language sql stable as $$
  select round((u.rated_runtime_min * power(100.0 / greatest(u.load_pct, 5), 1.2)
         * greatest(0.3, 1 - 0.55 * power(least(round(((current_date - coalesce(u.battery_installed, current_date)) / 30.44)::numeric, 0) / nullif(u.battery_life_months, 0), 1.6), 1.6))
         * (u.charge_pct / 100.0))::numeric)
$$;

create or replace function net_overview() returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); win interval := interval '30 days'; total int; down_s numeric; out jsonb;
begin
  if not _net_can_view() then return refuse('technology.network.view', 'The network command center needs "See network health".', null); end if;
  select count(*) into total from net_nodes where monitored;
  select coalesce(sum(greatest(0, extract(epoch from (least(coalesce(e.ended_at, now()), now()) - greatest(e.started_at, now() - win)))) * (1 + e.suppressed)), 0) into down_s
    from net_events e where e.kind = 'Down' and coalesce(e.ended_at, now()) > now() - win and e.started_at < now();
  select jsonb_build_object('allowed', true, 'at', now(),
    'demo', exists (select 1 from organizations where id = current_org() and kind in ('demo', 'sandbox')),
    'can_manage', has_capability(me, 'technology.network.manage'),
    'health', _net_health(),
    'availability', round(100 * greatest(0, 1 - down_s / nullif(total * extract(epoch from win), 0)), 3),
    'counts', (select jsonb_build_object('total', count(*), 'up', count(*) filter (where status = 'Up'), 'down', count(*) filter (where status = 'Down'),
                 'degraded', count(*) filter (where status = 'Degraded'), 'unreachable', count(*) filter (where status = 'Unreachable'),
                 'maintenance', count(*) filter (where status = 'Maintenance'), 'clients', coalesce(sum(clients), 0),
                 'sites', (select count(*) from net_sites)) from net_nodes),
    'kinds', (select jsonb_object_agg(kind, jsonb_build_object('n', n, 'bad', bad)) from (select kind, count(*) n, count(*) filter (where status in ('Down', 'Unreachable', 'Degraded')) bad from net_nodes group by kind) k),
    'wan', (select jsonb_build_object('mbps', round(coalesce(sum(l.util_pct * l.speed_mbps / 100.0), 0)), 'capacity', coalesce(sum(l.speed_mbps), 0))
              from net_links l join net_nodes a on a.id = l.a join net_nodes b on b.id = l.b where l.media = 'WAN' or (a.kind = 'Core' and b.kind = 'Distribution')),
    'ups', (select jsonb_build_object('total', count(*), 'on_battery', count(*) filter (where u.on_battery),
               'battery_due', count(*) filter (where (current_date - u.battery_installed) / 30.44 >= u.battery_life_months),
               'low', count(*) filter (where _ups_proj(u) < 15)) from net_ups u),
    'ups_watch', (select coalesce(jsonb_agg(x order by x.ord, x.proj), '[]') from (
        select n.id, n.hostname, s.name site, n.closet, ups_eval(u.node) eval, _ups_proj(u) proj,
               case when u.on_battery then 0 when (current_date - u.battery_installed) / 30.44 >= u.battery_life_months then 1 else 2 end ord
          from net_ups u join net_nodes n on n.id = u.node join net_sites s on s.id = n.site
         where u.on_battery or _ups_proj(u) < 15 or (current_date - u.battery_installed) / 30.44 >= u.battery_life_months
         order by case when u.on_battery then 0 else 1 end, _ups_proj(u) limit 8) x),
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
               count(*) filter (where n.kind = 'UPS' and exists (select 1 from net_ups u where u.node = n.id and u.on_battery)) on_battery
          from net_sites s left join net_nodes n on n.site = s.id group by s.id) x),
    'top_links', (select coalesce(jsonb_agg(x), '[]') from (
        select l.id, a.hostname a, b.hostname b, l.media, l.speed_mbps, round(l.util_pct) util, sb.name site
          from net_links l join net_nodes a on a.id = l.a join net_nodes b on b.id = l.b join net_sites sb on sb.id = b.site
         where a.kind = 'Core' and b.kind = 'Distribution'
         order by l.util_pct desc limit 8) x),
    'samples', (select coalesce(jsonb_agg(x order by x.at), '[]') from (select at, health, wan_mbps, down, degraded, unreachable from net_samples order by at desc limit 60) x),
    'live', jsonb_build_object(
       'nodes', (select coalesce(jsonb_agg(jsonb_build_array(id, _net_code(status))), '[]') from net_nodes where status <> 'Up'),
       'links', (select coalesce(jsonb_agg(jsonb_build_array(id, round(util_pct), _net_code(status))), '[]') from net_links))
  ) into out;
  return out;
end $$;
select _hand_functions_to_app();
