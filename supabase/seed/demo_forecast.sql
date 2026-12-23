-- Demo district: the forecast (migrations 0450 to 0455). Every figure is made up. Synthetic only; never run in a real
-- district. Run after demo.sql, demo_campus.sql, demo_sis.sql and demo_business_screens.sql.
--   * Student Records (student_records_director): five falls of counts, births, an outlook with one number changed by
--     hand, shared with Finance.
--   * Finance (bo_ap_manager drafts, bo_finance_chief shares): three closed years, two forecasts side by side with their
--     raises priced, a version for the Board waiting for a second person, cash by month and eight made-up districts.
-- Safe to run again: it stops when it has already run.
create or replace function pg_temp.fs_act(p_persona text) returns void language sql as $$
  update demo_sessions set persona = p_persona where auth_user_id = 'd0000000-0000-0000-0000-0000000000fd' $$;
create or replace function pg_temp.fs_ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ->> 'allowed') = 'false' then raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result'); end if;
  return j;
end $$;
do $seed$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; uid constant uuid := 'd0000000-0000-0000-0000-0000000000fd'; fy int; f0 int; a text; b text; y int; g text; c record; i int; x record; m date; share numeric[]; e int;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'fc_plans') then return; end if;
  if exists (select 1 from fc_plans where org_id = t) then raise notice 'Forecast demo already loaded; skipping.'; return; end if;
  if not exists (select 1 from demo_personas where key = 'bo_ap_manager') or not exists (select 1 from demo_personas where key = 'student_records_director') then raise notice 'Load demo.sql and demo_sis.sql first; skipping the forecast demo.'; return; end if;
  fy := fiscal_year(); f0 := fy - 1;   -- the fall of the current school year
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  insert into demo_sessions (auth_user_id, persona) values (uid, 'student_records_director') on conflict (auth_user_id) do update set persona = excluded.persona;

  -- ---------- Five falls of counts: a district that grew, then slowed ----------
  for i in 0..4 loop
    foreach g in array array['PK', 'K', '1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12'] loop
      -- a class of students moves up one grade a fall, so the counts behave like real ones
      e := case g when 'PK' then 128 when 'K' then 214 - i * 4 else 222 - 2 * abs(f0 - 4 + i - g::int - 2017) + (hashtext('k' || (f0 - 4 + i - g::int)) % 7) + case when g::int >= 9 then 10 else 0 end + i end;
      for c in select * from (values ('RBE', array['PK', 'K', '1', '2', '3', '4', '5'], 0.36), ('CCE', array['PK', 'K', '1', '2', '3', '4', '5'], 0.33), ('PGE', array['PK', 'K', '1', '2', '3', '4', '5'], 0.31),
                                     ('LMS', array['6', '7', '8'], 0.53), ('OPM', array['6', '7', '8'], 0.47), ('FHS', array['9', '10', '11', '12'], 1.0)) z(campus, grades, part) where g = any (z.grades) loop
        insert into enrollment_history (org_id, fall, campus, grade, students, source) values (t, f0 - 4 + i, c.campus, g, round(e * c.part), 'Fall snapshot (made up)');
      end loop;
    end loop;
    insert into enrollment_births (org_id, fall, births, source) values (t, f0 - 4 + i, 268 - i * 5, 'County births (made up)');
  end loop;
  insert into enrollment_births (org_id, fall, births, source) select t, f0 + s, 243 - s * 4, 'County births (made up)' from generate_series(1, 5) s;
  perform pg_temp.fs_ok(start_enrollment_outlook(5, 4, 'For the budget workshop'), 'outlook');
  perform pg_temp.fs_ok(change_enrollment_figure(f0 + 2, 'K', 215, '120 new homes open on the west side that summer (made up)'), 'hand change');
  perform pg_temp.fs_ok(share_enrollment_outlook(), 'share outlook');
  -- the event reaches Finance the way every event does; the demo does not wait for the dispatcher
  if not exists (select 1 from fc_enrollment where org_id = t) then perform finance_on_enrollment_outlook((select max(id) from events where org_id = t and name = 'student.enrollment_outlook.shared')); end if;

  -- ---------- Three closed years for the general fund ----------
  perform pg_temp.fs_act('bo_ap_manager');
  for i in 0..2 loop
    y := fy - 3 + i;
    insert into fc_history (org_id, fiscal_year, fund, kind, function, grp, amount, source)
      select t, y, '199', z.k, z.f, z.gr, round(z.a * (1 + z.gw * i), -2), 'Annual financial report (made up)' from (values
        ('revenue', '00', '571', 15400000, 0.018), ('revenue', '00', '57', 780000, 0.01), ('revenue', '00', '58', 13900000, 0.006), ('revenue', '00', '59', 460000, -0.02),
        ('spending', '11', '611', 13050000, 0.024), ('spending', '11', '612', 1240000, 0.03), ('spending', '11', '614', 1980000, 0.05), ('spending', '11', '62', 310000, 0.03), ('spending', '11', '63', 640000, 0.02), ('spending', '11', '64', 90000, 0.02),
        ('spending', '12', '611', 330000, 0.02), ('spending', '13', '611', 360000, 0.02), ('spending', '21', '611', 410000, 0.02), ('spending', '23', '611', 1790000, 0.024), ('spending', '23', '614', 240000, 0.05), ('spending', '31', '611', 980000, 0.03),
        ('spending', '33', '611', 290000, 0.02), ('spending', '34', '612', 760000, 0.03), ('spending', '34', '63', 260000, 0.05), ('spending', '36', '64', 520000, 0.03), ('spending', '41', '611', 940000, 0.02), ('spending', '41', '62', 230000, 0.04),
        ('spending', '51', '612', 1420000, 0.03), ('spending', '51', '62', 1610000, 0.05), ('spending', '51', '63', 380000, 0.03), ('spending', '52', '62', 470000, 0.08), ('spending', '53', '612', 390000, 0.03), ('spending', '53', '63', 210000, 0.05), ('spending', '99', '62', 220000, 0.02)) z(k, f, gr, a, gw);
    insert into fc_history (org_id, fiscal_year, fund, kind, function, grp, amount, source) values (t, y, '199', 'balance', '00', '36', 9350000 + i * 130000, 'Annual financial report (made up)');
  end loop;
  a := pg_temp.fs_ok(start_forecast('Steady (demo)', 'year:' || (fy - 1), 5, '199'), 'forecast') ->> 'id';
  -- the last closed year ends where the plan starts: its opening balance is the year before's
  perform pg_temp.fs_ok(set_forecast_assumption(a, 'local_growth', 'all', 1, 'Finance estimate (made up)'), 'a1');
  for i in 0..4 loop
    perform pg_temp.fs_ok(set_forecast_assumption(a, 'taxable_value', (fy + i)::text, round(2130000000 * power(1.025, i)), 'Appraisal district estimate (made up)'), 'a2');
    perform pg_temp.fs_ok(set_forecast_assumption(a, 'state_aid', (fy + i)::text, 14420000 + i * 10000, 'Service center template, middle enrollment (made up)'), 'a3');
  end loop;
  perform pg_temp.fs_ok(set_forecast_assumption(a, 'tax_rate', 'all', 0.7552, 'Adopted rate (made up)'), 'a4');
  perform pg_temp.fs_ok(set_forecast_assumption(a, 'collection_rate', 'all', 98.5, 'Average of three years (made up)'), 'a5');
  perform pg_temp.fs_ok(set_forecast_assumption(a, 'step_percent', 'all', 1, 'Pay schedule (made up)'), 'a6');
  perform pg_temp.fs_ok(set_forecast_assumption(a, 'benefits_growth', 'all', 4, 'Health plan renewal (made up)'), 'a7');
  perform pg_temp.fs_ok(set_forecast_assumption(a, 'retirement_rate', 'all', 9, 'Finance estimate (made up)'), 'a8');
  perform pg_temp.fs_ok(set_forecast_assumption(a, 'staff_fte', 'all', 402, 'Position count for the whole district (made up)'), 'a12');
  perform pg_temp.fs_ok(set_forecast_assumption(a, 'price_growth', 'all', 2.5, 'Finance estimate (made up)'), 'a9');
  perform pg_temp.fs_ok(set_forecast_assumption(a, 'attendance_rate', 'all', 94.6, 'Three-year average (made up)'), 'a10');
  perform pg_temp.fs_ok(set_forecast_assumption(a, 'one_time_out', (fy + 1)::text, 450000, 'Two buses (made up)'), 'a11');
  perform pg_temp.fs_ok(save_forecast_raise(a, '2 percent', 2, null, null), 'r1');
  perform pg_temp.fs_ok(save_forecast_raise(a, '3 percent', 3, null, null), 'r2');
  perform pg_temp.fs_ok(save_forecast_raise(a, '$1,500 for everyone', null, 1500, null), 'r3');
  b := pg_temp.fs_ok(start_forecast('3 percent every year (demo)', 'copy:' || a, 5), 'copy') ->> 'id';
  perform pg_temp.fs_ok(set_forecast_assumption(b, 'raise_percent', 'all', 3, 'What the pay study asks (made up)'), 'b1');
  perform pg_temp.fs_ok(mark_forecast(a, 'compare'), 'c1'); perform pg_temp.fs_ok(mark_forecast(b, 'compare'), 'c2');
  perform pg_temp.fs_ok(propose_forecast_version(a, 'January workshop'), 'version');

  -- ---------- Cash: three years of months, then this year ----------
  for x in select * from (values ('property', 15900000, array[0.4, 0.3, 0.3, 0.4, 2.5, 8, 38, 40, 6, 2, 1.1, 1]), ('state', 14000000, array[2, 14, 14, 12, 9, 6, 2, 2, 7, 10, 11, 11]), ('federal', 455000, array[4, 6, 8, 9, 9, 9, 9, 9, 9, 9, 9, 10]), ('local', 790000, array[7, 9, 9, 9, 8, 7, 8, 8, 9, 9, 9, 8]),
                                     ('payroll', 24100000, array[8.0, 8.3, 8.4, 8.4, 8.4, 8.4, 8.3, 8.4, 8.4, 8.4, 8.4, 8.2]), ('bills', 4900000, array[11, 12, 9, 8, 7, 7, 7, 7, 8, 8, 8, 8])) z(line, total, part) loop
    for i in 1..3 loop
      for y in 0..11 loop
        m := (fiscal_year_start(fy - i) + make_interval(months => y))::date;
        insert into cash_months (org_id, fiscal_year, month, line, amount, source) values (t, fy - i, m, x.line, round(x.total * (1 - 0.015 * i) * x.part[y + 1] / 100, -2), 'Bank statements (made up)');
      end loop;
    end loop;
  end loop;
  perform pg_temp.fs_ok(set_cash_year(fy, a, 8900000, 'July 1 bank reconciliation (made up)'), 'cash year');
  for x in select r.month, r.line, r.amount from _cash_run(fy) r where r.month < date_trunc('month', current_date) and r.amount > 0 loop
    perform pg_temp.fs_ok(save_cash_month(x.month, x.line, round(x.amount * (1 + (hashtext(x.month || x.line) % 5) / 100.0), -2), 'Bank statements (made up)'), 'month');
  end loop;

  -- ---------- Eight made-up districts and this one ----------
  update settings set value = '"999001"' where org_id = t and key = 'district_number';
  for x in select * from (values ('999001', 'Demo ISD', '4', 2944, 730000, 201, 61200, 9.6, 1.00, 1.0), ('999002', 'Cedar Flats ISD', '4', 2710, 610000, 178, 60100, 8.1, 0.96, 0.9), ('999003', 'Mesa Verde ISD', '4', 3350, 560000, 214, 60800, 11.9, 0.93, 1.1), ('999004', 'Lantana Bend ISD', '4', 3105, 805000, 219, 62900, 12.4, 1.05, 1.15),
      ('999005', 'Post Oak ISD', '6', 2890, 495000, 186, 58700, 7.2, 0.95, 0.85), ('999006', 'Salt Fork ISD', '6', 2480, 690000, 170, 59500, 9.9, 1.02, 1.0), ('999007', 'Prairie Star ISD', '10', 3620, 880000, 249, 63400, 15.8, 1.08, 1.2), ('999008', 'Caprock Hills ISD', '17', 2250, 455000, 151, 57900, 6.4, 0.97, 0.8), ('999009', 'Blue Heron ISD', '4', 6900, 640000, 452, 62100, 24.0, 0.90, 1.05)) z(num, name, region, n, value, teachers, pay, fb, lvl, admin) loop
    perform pg_temp.fs_ok(save_peer_district(jsonb_build_object('number', x.num, 'year', (fy - 1)::text, 'name', x.name || case when x.num = '999001' then '' else ' (made up)' end, 'region', x.region, 'enrollment', x.n::text, 'value_per_student', x.value::text, 'teachers', x.teachers::text, 'teacher_pay', x.pay::text, 'fund_balance', (x.fb * 1000000)::text, 'source', 'Made-up file for the demo')), 'peer');
    insert into peer_money (org_id, number, year, basis, function, grp, amount, source)
      select t, x.num, fy - 1, 'Actual', h.function, h.grp, round(sum(h.amount) / 2944 * x.n * x.lvl * case when h.function = '41' then x.admin when h.function in ('34', '51') then 1 + (hashtext(x.num || h.function) % 18) / 100.0 when h.function = '52' then 1 + (hashtext(x.num) % 30) / 100.0 else 1 + (hashtext(x.num || h.function || h.grp) % 6) / 100.0 end), 'Made-up file for the demo'
        from fc_history h where h.org_id = t and h.fiscal_year = fy - 1 and h.kind = 'spending' group by h.function, h.grp;
  end loop;
  perform pg_temp.fs_ok(save_peer_group('About our size', 'Enrollment', 25), 'g1');
  perform pg_temp.fs_ok(save_peer_group('Our region', 'Region'), 'g2');
  perform pg_temp.fs_ok(save_peer_group('Growing suburbs', 'By hand', null, '999004, 999007, 999009', 'The three the Board asks about (made up)'), 'g3');

  delete from demo_sessions where auth_user_id = uid;
  delete from auth.users where id = uid;
end $seed$;
