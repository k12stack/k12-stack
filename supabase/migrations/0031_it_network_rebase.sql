-- Applied to the dev project on 2026-11-28 as migration 20261128194257_it_network_rebase.

create or replace function _net_rebase() returns void
language plpgsql security definer set search_path to 'public' as $$
declare last timestamptz; d interval;
begin
  select max(at) into last from net_samples;
  if last is null or last > now() - interval '30 minutes' then return; end if;
  d := now() - last;
  update net_events set started_at = started_at + d, ended_at = ended_at + d, acknowledged_at = acknowledged_at + d;
  update net_nodes set status_since = status_since + d, last_poll = now();
  update net_ups set on_battery_since = on_battery_since + d;
  update net_samples set at = at + d;
end $$;

create or replace function net_tick() returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare last timestamptz; pick uuid; e record; h numeric;
begin
  if not _net_can_view() then return jsonb_build_object('allowed', false); end if;
  if not exists (select 1 from organizations where id = current_org() and kind in ('demo', 'sandbox')) then return jsonb_build_object('allowed', true, 'ticked', false); end if;
  perform _net_rebase();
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
select _hand_functions_to_app();
