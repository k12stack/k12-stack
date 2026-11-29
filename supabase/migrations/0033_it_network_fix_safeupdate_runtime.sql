-- Applied to the dev project on 2026-11-28 as migration 20261128195450_it_network_fix_safeupdate_runtime.

create or replace function _net_rebase() returns void
language plpgsql security definer set search_path to 'public' as $$
declare last timestamptz; d interval;
begin
  select max(at) into last from net_samples;
  if last is null or abs(extract(epoch from now() - last)) < 1800 then return; end if;
  d := now() - last;
  update net_events set started_at = started_at + d, ended_at = ended_at + d, acknowledged_at = acknowledged_at + d where started_at is not null;
  update net_nodes set status_since = least(now(), status_since + d), last_poll = now() where status_since is not null;
  update net_ups set on_battery_since = on_battery_since + d where on_battery_since is not null;
  update net_samples set at = at + d where at is not null;
end $$;

create or replace function _ups_proj(u net_ups) returns numeric language sql stable as $$
  select round((u.rated_runtime_min * power(100.0 / greatest(u.load_pct, 5), 1.45)
         * greatest(0.3, 1 - 0.55 * power(least(round(((current_date - coalesce(u.battery_installed, current_date)) / 30.44)::numeric, 0) / nullif(u.battery_life_months, 0), 1.6), 1.6))
         * (u.charge_pct / 100.0))::numeric)
$$;

create or replace function ups_eval(p_node uuid) returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare u net_ups; age numeric; health numeric; proj numeric; protects int; reasons jsonb := '[]'; verdict text; tone text; summ text; bat_cost numeric;
begin
  select * into u from net_ups where node = p_node;
  if not found then return null; end if;
  age := round(((current_date - coalesce(u.battery_installed, current_date)) / 30.44)::numeric, 0);
  health := greatest(0.3, 1 - 0.55 * power(least(age / nullif(u.battery_life_months, 0), 1.6), 1.6))::numeric;
  proj := _ups_proj(u);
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
  elsif coalesce(u.self_test_result, 'Passed') <> 'Passed' then
    verdict := 'Replace battery'; tone := 'bad'; summ := format('It failed its last self-test. Replace the battery (about %s).', money_text(bat_cost));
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
select _hand_functions_to_app();

-- Demo data: a realistic mix (about a third of the gear past its life, about one battery in six due)
do $$
begin
  perform setseed(0.77);
  update net_ups set rated_runtime_min = case when capacity_va <= 1500 then 7 when capacity_va <= 3000 then 8 else 14 end
   where org_id = 'a0000000-0000-0000-0000-000000000001';
  update net_ups u set battery_installed = greatest(u.battery_installed, current_date - (random() * 1600)::int)
   where u.org_id = 'a0000000-0000-0000-0000-000000000001' and u.node not in (select id from net_nodes where hostname = 'PGE-MDF-UPS')
     and u.capacity_va < 20000;
  update net_nodes set purchased = least(current_date - 90, purchased + 730), warranty_ends = warranty_ends + 730
   where org_id = 'a0000000-0000-0000-0000-000000000001' and kind in ('Access switch', 'Distribution', 'Access point', 'UPS');
end $$;
