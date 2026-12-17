-- Demo district: cleanliness inspections in the Work Order Stack (0270). Synthetic only; never run in a real district.
-- Run after demo.sql (it uses the demo campuses and the Maintenance department).
-- Everything here is SAMPLE DATA: each inspection is flagged sample, so the screen labels it.
-- Shows: a custodial supervisor's login; six campuses walked about once a month for six months; Riverbend getting
-- cleaner, Lakeview Middle with weak restrooms and a follow-up work order from its latest walk, and Oak Park Middle
-- past the district's 30 days, so it is due. Dates are relative to the day the seed is loaded.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  sup uuid := 'dc000000-0000-0000-0000-000000000001';
  uid constant uuid := 'dc000000-0000-0000-0000-0000000000ff';
  c record; a record; i int; n int; ago int; lvl int; x numeric; ins uuid; r jsonb; ratings jsonb; latest boolean;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from org_units where org_id = t and id = 'maintenance') then return; end if;

  insert into people (id, full_name, title, level, email, demo, org_id) values
    (sup, 'Demo Custodial Supervisor', 'Custodial Supervisor', 2, 'custodial.supervisor@demo.example', true, t)
  on conflict (id) do nothing;
  insert into role_assignments (person_id, department_id, role, org_id) values (sup, 'maintenance', 'Manager', t)
  on conflict (person_id, department_id) do nothing;
  -- demo.sql clears the logins it does not list, so this one is added on every load, before the run-once guard.
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('wo_supervisor', 'Work Order Stack', 'Open Cleanliness: walk a campus, choose a level for each area, and see which campus needs attention.', sup, 33, 'work_orders', 'Custodial Supervisor', false)
  on conflict (key) do nothing;

  if exists (select 1 from cleanliness_inspections where org_id = t) then return; end if;   -- run once

  -- The supervisor is signed in for the latest walk of each campus, so those go through the same function the screen
  -- calls: the event, the audit line and any follow-up work order are the real ones.
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'wo_supervisor');

  for c in select l.id, l.key, v.base, v.gain, v.walks from (values
      -- campus, the level it hovers at, how much cleaner it got over the six months, days ago of each walk (oldest first)
      ('FHS', 2.0, 0.0, array[160, 128, 97, 66, 34, 6]),
      ('RBE', 3.3, 1.0, array[150, 120, 88, 57, 27, 4]),
      ('CCE', 2.8, 0.2, array[140, 110, 80, 52, 20]),
      ('PGE', 1.9, 0.0, array[135, 100, 70, 41, 12]),
      ('LMS', 2.9, 0.0, array[145, 115, 85, 55, 25, 3]),
      ('OPM', 3.1, 0.1, array[165, 130, 95, 45])) v(key, base, gain, walks)
      join records l on l.org_id = t and l.kind = 'location' and l.key = v.key loop
    n := array_length(c.walks, 1);
    for i in 1 .. n loop
      ago := c.walks[i]; latest := (i = n); ratings := '[]'::jsonb;
      for a in select e.key as area, case when jsonb_typeof(e.value) = 'number' then (e.value #>> '{}')::int else 3 end as target
                 from settings s, jsonb_each(s.value) e where s.org_id = t and s.key = 'cleanliness_areas' order by e.key loop
        -- Middle and high schools have no early childhood rooms
        continue when a.area like 'Early childhood%' and c.key in ('FHS', 'LMS', 'OPM');
        x := c.base - c.gain * (i - 1)::numeric / greatest(n - 1, 1)
             + case a.area when 'Restrooms' then 0.3 when 'Gym and locker rooms' then 0.3 when 'Cafeteria and kitchen' then 0.1
                           when 'Offices' then -0.4 when 'Library' then -0.3 when 'Entrance and lobby' then -0.2 else 0 end
             + case when c.key = 'LMS' and a.area = 'Restrooms' then 1.3 when c.key = 'LMS' and a.area = 'Gym and locker rooms' then 0.5 else 0 end
             + ((('x' || substr(md5(c.key || a.area || i::text), 1, 6))::bit(24)::int % 100) / 100.0 - 0.5) * 0.9;
        lvl := least(5, greatest(1, round(x)::int));
        -- Only Lakeview's latest walk opens follow-up work; the other campuses' latest walks stay at 3 or better
        if latest and c.key <> 'LMS' then lvl := least(lvl, 3); end if;
        -- Founders High and Pecan Grove are the district's cleanest: every area at its target on the latest walk but one
        if latest and c.key in ('FHS', 'PGE') and not (c.key = 'FHS' and a.area = 'Clinic') then lvl := least(lvl, a.target); end if;
        if latest and c.key = 'LMS' and a.area = 'Restrooms' then
          ratings := ratings || jsonb_build_array(
            jsonb_build_object('area', a.area, 'place', 'Second floor, east', 'level', 4, 'note', 'Soap dispensers empty and the floor is sticky.'),
            jsonb_build_object('area', a.area, 'place', 'First floor', 'level', 3));
          continue;
        end if;
        if latest and c.key = 'LMS' and a.area = 'Gym and locker rooms' then lvl := 3; end if;
        ratings := ratings || (jsonb_build_object('area', a.area, 'level', lvl, 'target', a.target)
                   || case when lvl >= 4 then jsonb_build_object('note', case a.area when 'Restrooms' then 'Trash overflowing and a strong odor.'
                        when 'Cafeteria and kitchen' then 'Floor not mopped after lunch.' when 'Gym and locker rooms' then 'Locker room floor not swept.'
                        else 'Dust and litter built up.' end) else '{}'::jsonb end);
      end loop;

      if latest then
        r := record_cleanliness_inspection(c.key, (select jsonb_agg(e - 'target') from jsonb_array_elements(ratings) e), current_date - ago,
               case c.key when 'LMS' then 'Second floor restrooms need attention before Monday.' else null end, 'seed-' || c.key);
        if coalesce((r ->> 'allowed')::boolean, false) is not true then raise exception 'Cleanliness seed: % was refused: %', c.key, r ->> 'reason'; end if;
        update cleanliness_inspections set sample = true where id = (r ->> 'id')::uuid;
      else
        insert into cleanliness_inspections (location, day, inspector, sample, created_at, org_id)
          values (c.id, current_date - ago, sup, true, now() - make_interval(days => ago), t) returning id into ins;
        insert into cleanliness_ratings (inspection, area, place, level, target, note, org_id)
          select ins, e ->> 'area', e ->> 'place', (e ->> 'level')::int, (e ->> 'target')::int, e ->> 'note', t from jsonb_array_elements(ratings) e;
      end if;
    end loop;
  end loop;

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
  perform set_config('request.jwt.claims', '', true);
end $seed$;
