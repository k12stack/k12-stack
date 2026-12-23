-- Demo district: people leaving and people who left (0350), so Positions › People leaving has something to show.
-- Synthetic only; never run in a real district. Run after demo.sql, demo_campus.sql, demo_learning.sql and demo_payroll.sql.
--   Luis Romero, a custodian, gave notice: his last day is three weeks out. A visitor can end his access and watch it.
--   Marcus Webb, a principal, retires in six weeks and nobody is named to lead his campus, so the warning shows.
--   Three made-up people already left: a teacher last week with her class ended, a custodian let go last month with
--   access ended the same hour, and a teacher who moved away in the summer and can be hired again.
-- No demo login leaves. Safe to run again: a person who already has a departure on file gets no second one.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  hrdir uuid := 'd0000000-0000-0000-0000-00000000000f';
  luis uuid := 'd1000000-0000-0000-0000-000000000017'; marcus uuid := 'd1000000-0000-0000-0000-000000000002';
  nina uuid := 'e5000000-0000-0000-0000-000000000001'; dale uuid := 'e5000000-0000-0000-0000-000000000002'; iris uuid := 'e5000000-0000-0000-0000-000000000003';
  today date; x record; cls uuid;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'staff_departures') then return; end if;
  if not exists (select 1 from people where org_id = t and id = luis) or not exists (select 1 from people where org_id = t and id = hrdir) then
    raise notice 'Load demo.sql and demo_campus.sql first; skipping people leaving.'; return;
  end if;
  today := _access_today();

  -- Two people working out their notice
  for x in select * from (values (luis, today - 2, today + 21, 'Resignation'), (marcus, today - 9, today + 42, 'Retirement')) v(who, noticed, last, why) loop
    continue when exists (select 1 from staff_departures where person = x.who);
    perform _plan_departure(x.who, x.noticed, x.last, x.why);
    update staff_departures set recorded_by = hrdir, recorded_at = x.noticed + time '15:00' where person = x.who;
  end loop;

  -- Three who already left
  insert into people (id, full_name, title, level, employee_id, active, org_id) values
    (nina, 'Nina Calder (synthetic)', 'Teacher, Grade 5', 1, 'DEMO-2401', false, t),
    (dale, 'Dale Pruitt (synthetic)', 'Custodian, Founders High', 1, 'DEMO-2402', false, t),
    (iris, 'Iris Fontaine (synthetic)', 'Teacher, Science 7', 1, 'DEMO-2403', false, t)
  on conflict (id) do nothing;
  for x in select * from (values
      (nina, today - 900, today - 7, 'Resignation', null, 'Last day', 'Exempt', 'Salaried'),
      (dale, today - 400, today - 31, 'Termination', 'Keys and badge were handed in the same day (demo)', 'Ended now', 'Nonexempt', 'Hourly'),
      (iris, today - 1500, today - 175, 'Resignation', null, 'Last day', 'Exempt', 'Salaried')) v(who, hired, last, why, note, how, flsa, pay) loop
    continue when exists (select 1 from staff_departures where person = x.who);
    insert into hr_employees (person, hire_date, employment_type, pay_type, flsa, status, last_day, created_by)
      values (x.who, x.hired, 'Full time', x.pay, x.flsa, 'Terminated', x.last, hrdir) on conflict (person) do nothing;
    insert into staff_departures (person, notice_date, last_day, ends_at, reason, note, how, status, recorded_by, recorded_at, finished_at)
      values (x.who, case when x.how = 'Last day' then x.last - 14 end, x.last,
              case when x.how = 'Last day' then _access_end(x.last) else (x.last + time '10:20') at time zone _tz() end,
              x.why, x.note, x.how, 'Ended', hrdir, (x.last - case when x.how = 'Last day' then 14 else 0 end + time '10:20') at time zone _tz(),
              case when x.how = 'Last day' then _access_end(x.last) + interval '5 minutes' else (x.last + time '10:20') at time zone _tz() end);
    insert into background_checks (person, kind, checked_on, result, entered_by) select x.who, 'Fingerprint (FAST)', x.hired - 20, 'Cleared', hrdir where not exists (select 1 from background_checks where person = x.who);
    insert into registry_checks (person, checked_on, result, entered_by) select x.who, x.hired - 20, 'Not listed', hrdir where not exists (select 1 from registry_checks where person = x.who);
  end loop;
  -- Nina taught a class with someone who still does; her place on it ended with her
  select c.class into cls from class_staff c where c.person = 'd1000000-0000-0000-0000-000000000005' and c.ends_on is null limit 1;
  if cls is not null then
    insert into class_staff (class, person, role, starts_on, ends_on) values (cls, nina, 'co_teacher', today - 120, today - 7) on conflict do nothing;
  end if;
end $seed$;
