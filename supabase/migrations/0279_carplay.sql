-- 0279: what CarPlay shows a bus driver (Thomas, 2026-12-20: "Car play should support routing and student
-- ridership in Transportaion and anything else a bus driver would need"). The stops of a run the driver or aide
-- serves today, in order, with how many riders get on or off at each. Counts only: names come from tr_run_riders,
-- which the app shows only when the bus is stopped (Texas Transportation Code 545.425(c): no device use by a school
-- bus driver with a minor aboard unless the bus is stopped). Nothing here changes anything.
create or replace function tr_my_run_stops(p_run uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d date := _tr_today();
begin
  if not _tr_serves_run(p_run, d) then
    return refuse('transportation.special.manage', 'A run''s stops open for its driver and aide on the day they serve it. Ask the Transportation office if this is your run.');
  end if;
  return jsonb_build_object('allowed', true, 'run', p_run, 'day', d,
    'name', (select n.name from tr_runs n where n.id = p_run),
    'direction', (select n.direction from tr_runs n where n.id = p_run),
    'stops', (select coalesce(jsonb_agg(jsonb_build_object('seq', s.seq, 'stop', t.id, 'name', t.name, 'at', to_char(s.at, 'HH24:MI'),
                       'lat', t.lat, 'lng', t.lng,
                       'riders', (select count(distinct a.rider) from tr_assignments a
                                   where a.run = p_run and a.stop = t.id and a.starts_on <= d and (a.ends_on is null or a.ends_on >= d)))
                     order by s.seq), '[]')
                from tr_run_stops s join tr_stops t on t.id = s.stop where s.run = p_run));
end $$;
grant execute on function tr_my_run_stops(uuid) to authenticated;
revoke execute on function tr_my_run_stops(uuid) from public, anon;

select _hand_functions_to_app();
