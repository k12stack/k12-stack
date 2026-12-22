-- Demo district: time and pay (migrations 0320 to 0323), so every new screen shows its work. Synthetic only; never run in
-- a real district. Run after demo.sql, demo_campus.sql, demo_payroll.sql and demo_business_screens.sql.
--   * Demo Instructional Aide (hr_hourly): pay split between campus wages and Title I; Saturday tutoring approved, so
--     clocking in asks which job; Family literacy night waiting for the principal.
--   * Demo Teacher (campus_teacher): the robotics club, done and waiting for the principal to confirm; a Title I time
--     record to sign.
--   * Maya Ellison (campus_principal) finds these on My team and in the work list, with last week's timesheets.
--   * Luis Romero: comp time carried in, with his agreement. Rosa Mendez: a badge. Shifts for the aide and custodians.
--     Riverbend Elementary is a listed place. Substitutes' days wait for the campus office, and one is confirmed.
-- The time clock's own settings stay as they were (overtime is paid, places and Face ID off).
-- Safe to run again: it stops when it has already run.
create or replace function pg_temp.tp_act(p_persona text) returns void language sql as $$
  update demo_sessions set persona = p_persona where auth_user_id = 'd0000000-0000-0000-0000-0000000000fe'
$$;
create or replace function pg_temp.tp_ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ->> 'allowed') = 'false' then raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result'); end if;
  return j;
end $$;
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  uid constant uuid := 'd0000000-0000-0000-0000-0000000000fe';
  aide constant uuid := 'd0000000-0000-0000-0000-000000000013';
  teacher constant uuid := 'd0000000-0000-0000-0000-000000000012';
  rosa constant uuid := 'd1000000-0000-0000-0000-000000000015';
  luis constant uuid := 'd1000000-0000-0000-0000-000000000017';
  jordan constant uuid := 'd1000000-0000-0000-0000-000000000004';
  spec constant uuid := 'd0000000-0000-0000-0000-000000000010';
  today date; wk date; r jsonb; x record;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'time_jobs') then return; end if;
  if exists (select 1 from time_jobs where org_id = t) then raise notice 'Time and pay demo already loaded; skipping.'; return; end if;
  if not exists (select 1 from people where org_id = t and id = aide) or not exists (select 1 from positions where org_id = t and code = 'A-RBE-201') then
    raise notice 'Load demo.sql first; skipping the time and pay demo.'; return; end if;
  today := _hr_local_today(); wk := _hr_week_start(today);

  -- An account for staff paid by Title I
  insert into records (org_id, kind, key, name, data) values (t, 'account_code', 'T1-STAFF', '211-11-6129.00-101 Title I campus staff (demo)',
    '{"fasrg": {"org": "101", "pic": "24", "sub": "00", "fund": "211", "object": "6129", "function": "11"}}') on conflict (org_id, kind, key) do nothing;
  insert into budget_lines (org_id, account, fiscal_year, amount, is_grant) select t, id, fiscal_year(), 180000, true from records where org_id = t and kind = 'account_code' and key = 'T1-STAFF' on conflict do nothing;

  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'hr_specialist') on conflict (auth_user_id) do update set persona = excluded.persona;

  -- ---------- Where pay is charged ----------
  perform pg_temp.tp_ok(save_pay_split(aide, wk - 7, '[{"account": "SAL-AUX", "percent": 60}, {"account": "T1-STAFF", "percent": 40}]', 'Title I pays the reading groups'), 'split aide');
  perform pg_temp.tp_ok(save_pay_split(teacher, wk + 7, '[{"account": "SAL-TCH", "percent": 75}, {"account": "T1-STAFF", "percent": 25}]', 'Title I pays the intervention block'), 'split teacher');
  -- the teachers' split began with the year; HR entered it before the weeks it covers
  insert into pay_splits (person, starts, splits, note, entered_by) values
    (teacher, today - 120, '[{"account": "SAL-TCH", "percent": 80}, {"account": "T1-STAFF", "percent": 20}]', 'Title I pays the intervention block', spec),
    (jordan, today - 120, '[{"account": "SAL-TCH", "percent": 50}, {"account": "T1-STAFF", "percent": 50}]', 'Half-time Title I reading teacher', spec);
  -- last week's hours, still open, follow the aide's split
  for x in select person, week_start from timesheets where org_id = t and status <> 'Approved' loop perform _hr_timesheet_sync(x.person, x.week_start); end loop;

  -- ---------- Extra duty ----------
  r := pg_temp.tp_ok(request_extra_duty(aide, 'Saturday tutoring', today, today + 90, '[{"account": "T1-STAFF", "percent": 100}]', 30, 'Reading groups before the spring test'), 'tutoring');
  perform pg_temp.tp_act('campus_principal'); perform pg_temp.tp_ok(decide_extra_duty((r ->> 'id')::uuid, true, 'Approved (demo)'), 'approve tutoring');
  perform pg_temp.tp_act('hr_specialist');
  r := pg_temp.tp_ok(request_extra_duty(teacher, 'Robotics club, fall', today - 60, today - 2, '[{"account": "SAL-TCH", "percent": 100}]', null, 'Club sponsor', 'Flat', null, 600), 'robotics');
  perform pg_temp.tp_act('campus_principal'); perform pg_temp.tp_ok(decide_extra_duty((r ->> 'id')::uuid, true, null), 'approve robotics');
  perform pg_temp.tp_act('hr_hourly');
  perform pg_temp.tp_ok(request_extra_duty(aide, 'Family literacy night', today + 9, today + 9, null, 3, 'Set up, childcare and clean up'), 'literacy night');

  -- ---------- Shifts, a place and a badge ----------
  perform pg_temp.tp_act('hr_specialist');
  perform pg_temp.tp_ok(save_work_shift(array[1, 2, 3, 4, 5], '07:30', '15:30', wk - 7, null, 'A-RBE-201'), 'shift aide');
  perform pg_temp.tp_ok(save_work_shift(array[1, 2, 3, 4, 5], '06:00', '15:00', wk - 7, rosa), 'shift rosa');
  perform pg_temp.tp_ok(save_work_shift(array[1, 2, 3, 4, 5], '14:00', '22:30', wk - 7, null, 'X-LMS-001'), 'shift luis');
  perform pg_temp.tp_ok(save_time_place(null, 'RBE', coalesce((select (data ->> 'lat')::numeric from records where org_id = t and kind = 'location' and key = 'RBE'), 29.601),
    coalesce((select coalesce(data ->> 'lng', data ->> 'lon')::numeric from records where org_id = t and kind = 'location' and key = 'RBE'), -95.602), 250), 'place RBE');
  perform pg_temp.tp_ok(make_time_badge(rosa), 'badge rosa');

  -- ---------- Comp time carried in from the old system ----------
  perform pg_temp.tp_act('hr_director');
  perform pg_temp.tp_ok(save_comp_agreement(luis, today - 200, 120, null, 'Signed form in the personnel file (demo)'), 'agreement');
  perform pg_temp.tp_ok(correct_comp_time(luis, 12, 'Carried in from the old time clock (demo)'), 'comp balance');

  -- ---------- Two weeks of time records for grant-paid staff ----------
  perform pg_temp.tp_act('hr_specialist');
  perform pg_temp.tp_ok(build_grant_time_records(wk - 14, wk - 1), 'grant records');
  -- Jordan Patel signed: a little more Title I work than was planned. The principal confirms it.
  update grant_time_records set status = 'To confirm', signed_at = now(), signed_with = 'signed in to the K12 Stack website', differs = true,
         statement = 'This is a true record of how I spent my work time in this period.',
         lines = (select jsonb_agg(l || jsonb_build_object('percent', case when l ->> 'account' = 'T1-STAFF' then 60 else 40 end) order by o) from jsonb_array_elements(lines) with ordinality y(l, o))
   where org_id = t and person = jordan and status = 'To sign';

  -- ---------- One substitute day confirmed; the rest wait for the campus office ----------
  perform pg_temp.tp_act('campus_principal');
  for x in select * from _sub_days_waiting() order by day limit 1 loop perform pg_temp.tp_ok(confirm_sub_day(x.job, x.day), 'sub day'); end loop;

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
end $seed$;
