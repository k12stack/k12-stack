-- Demo district: attendance areas (migration 0480). Every line, block and count is made up, on the same made-up ground the
-- Transportation demo uses. Synthetic only; never run in a real district. Run after demo_transportation.sql and demo_capital.sql.
--   * A current map of three elementary, two middle and one high school area; Pecan Grove is over its room.
--   * A what-if that moves one strip from Pecan Grove to Cypress Creek.
-- Safe to run again: it stops when it has already run.
create or replace function pg_temp.da_ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ->> 'allowed') = 'false' then raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result'); end if;
  return j;
end $$;
create or replace function pg_temp.da_box(a numeric, b numeric, c numeric, d numeric) returns jsonb language sql as $$ select jsonb_build_array(jsonb_build_array(a, b), jsonb_build_array(a, d), jsonb_build_array(c, d), jsonb_build_array(c, b)) $$;
do $seed$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; uid constant uuid := 'd0000000-0000-0000-0000-0000000000fd'; m text; w text; x record; i int; j int; la numeric; lo numeric; n numeric; kids int;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'attendance_maps') then return; end if;
  if exists (select 1 from attendance_maps where org_id = t) then raise notice 'Attendance areas demo already loaded; skipping.'; return; end if;
  if not exists (select 1 from demo_personas where key = 'student_records_director') then raise notice 'Load the student records demo first; skipping attendance areas.'; return; end if;
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'student_records_director') on conflict (auth_user_id) do update set persona = excluded.persona;
  -- a place for each campus that Transportation has not set yet
  insert into tr_campus_points (campus, lat, lng, landmark, sample) select r.id, z.la, z.lo, 'Front door (made up for the demo)', true from (values ('CCE', 30.990, -97.030), ('PGE', 30.952, -97.040), ('OPM', 30.984, -97.008), ('RBE', 30.970, -97.002), ('LMS', 30.948, -97.024), ('FHS', 30.972, -97.022)) z(k, la, lo)
    join records r on r.org_id = t and r.kind = 'location' and r.key = z.k where not exists (select 1 from tr_campus_points p where p.org_id = t and p.campus = r.id);

  -- ---------- Blocks: a 12 by 12 grid of made-up counts, close to the demo's fall counts at each campus ----------
  for i in 0 .. 11 loop for j in 0 .. 11 loop
    la := 30.930 + i * 0.006 + 0.003; lo := -97.060 + j * 0.006 + 0.003; n := 0.55 + 0.45 * sin(i * 1.7 + j * 0.9) + case when i < 5 and j < 6 then 0.55 else 0 end;
    kids := greatest(1, round(9 * n));
    perform pg_temp.da_ok(student_planning_block_row(jsonb_build_object('block', format('B-%s', lpad((i * 12 + j + 1)::text, 3, '0')), 'lat', la, 'lng', lo, 'level', l.lv, 'students', greatest(0, round(kids * l.f)), 'later', greatest(0, round(kids * l.f * case when i >= 9 and j < 4 then 2.2 else 1.03 end)))), 'block')
      from (values ('Elementary', 1.5), ('Middle', 0.75), ('High', 1.07)) l(lv, f);
  end loop; end loop;

  -- ---------- The current map ----------
  m := pg_temp.da_ok(start_attendance_map('Areas in use (synthetic)', extract(year from current_date)::int - 1), 'map') ->> 'id';
  for x in select r.id, z.* from (values ('PGE', 'Elementary', 30.930, -97.060, 30.966, -97.018), ('CCE', 'Elementary', 30.966, -97.060, 31.002, -97.018), ('RBE', 'Elementary', 30.930, -97.018, 31.002, -96.988),
      ('LMS', 'Middle', 30.930, -97.060, 30.966, -96.988), ('OPM', 'Middle', 30.966, -97.060, 31.002, -96.988), ('FHS', 'High', 30.930, -97.060, 31.002, -96.988)) z(k, lv, a, b, c, d) join records r on r.org_id = t and r.kind = 'location' and r.key = z.k loop
    perform pg_temp.da_ok(save_attendance_area(m, x.id, x.lv, pg_temp.da_box(x.a, x.b, x.c, x.d)), 'area ' || x.k);
  end loop;
  perform pg_temp.da_ok(adopt_attendance_map(m, current_date - 500), 'adopt');
  -- ---------- A what-if: the strip north of 30.954 goes from Pecan Grove to Cypress Creek ----------
  w := pg_temp.da_ok(start_attendance_map('Move the north strip to Cypress Creek (synthetic)', extract(year from current_date)::int + 1, m, 'Pecan Grove is over its room.'), 'what if') ->> 'id';
  for x in select a.id, a.campus, r.key from attendance_areas a join records r on r.id = a.campus where a.org_id = t and a.map = w and a.level = 'Elementary' and r.key in ('PGE', 'CCE') loop
    perform pg_temp.da_ok(save_attendance_area(w, x.campus, 'Elementary', case x.key when 'PGE' then pg_temp.da_box(30.930, -97.060, 30.954, -97.018) else pg_temp.da_box(30.954, -97.060, 31.002, -97.018) end, null, x.id), 'move');
  end loop;
  delete from demo_sessions where auth_user_id = uid; delete from auth.users where id = uid;
  raise notice 'Attendance areas demo loaded.';
end $seed$;
