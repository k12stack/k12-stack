-- Demo district: goals, targets and a little history behind the Dashboard numbers (0380 to 0383), so four weeks have four
-- weeks to be compared with. Every person, school and record here is made up. Synthetic only; never run in a real district.
-- Run after demo_order_lines.sql and everything it names. Safe to run again.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; today date; first date; i int := 0; r record; loc uuid[]; who uuid; made timestamptz; hrs numeric;
  hvac uuid := 'd0000000-0000-0000-0000-000000000009'; net uuid := 'd0000000-0000-0000-0000-000000000015'; field uuid := 'd0000000-0000-0000-0000-000000000016';
  att uuid := 'd2000000-0000-0000-0000-000000000004'; hr uuid := 'd0000000-0000-0000-0000-00000000000f';
begin
  if not exists (select 1 from organizations where id = t) then return; end if;
  perform set_config('k12.org', t::text, true);
  today := (now() at time zone _tz())::date;

  -- ---------- The departments' goals, each carrying out one of the district's priorities ----------
  insert into district_goals (org_id, goal, title, serves, owner, set_by, set_at)
  select t, g.key, coalesce(x.title, g.title), (select id from pf_priorities p where p.org_id = t and p.name = x.serves), u.head_person, coalesce(u.head_person, 'd0000000-0000-0000-0000-0000000000f5'), now() - interval '90 days'
    from (values ('student.present', null, 'Every day counts'), ('learning.grow', null, 'Early literacy'), ('elevate.better', null, 'Early literacy'),
                 ('people.staffed', 'A qualified adult in every position by the first day of school', 'Early literacy'), ('employee.covered', null, 'Every day counts'),
                 ('facilities.ready', null, 'Every day counts'), ('transportation.safe', null, 'Every day counts'), ('safety.ready', null, 'Every day counts'),
                 ('technology.works', null, 'Ready for what comes next'), ('comms.reach', null, 'Every day counts'), ('payroll.right', null, null)) x (key, title, serves)
    join goal_library g on g.key = x.key
    left join lateral (select o.head_person from department_stacks d join org_units o on o.id = d.department_id where d.org_id = t and d.stack_id = g.module limit 1) u on true
  on conflict (org_id, goal) do nothing;

  -- ---------- Targets the district set, with the reason each one gives ----------
  insert into measure_targets (org_id, measure, target, note, set_by, set_at)
  select t, m, n, why, 'd0000000-0000-0000-0000-0000000000f5', now() - interval '90 days' from (values
    ('student.attendance:rate', 95, 'The improvement plan''s own target (sample).'), ('facilities.work:on_time', 85, 'Last year ended at 78% (sample).'),
    ('technology.tickets:on_time', 90, 'Agreed with the help desk in August (sample).'), ('learning.campus:on_time', 90, 'From the grading procedures (sample).'),
    ('people.hr:filled', 95, 'Where the district wants to be by spring (sample).'), ('employee.subs:fill', 85, 'Last year ended at 81% (sample).'),
    ('finance.payables:on_time', 98, 'Leaves room for a bill in dispute (sample).'), ('communications.messages:delivered', 97, 'Two wrong addresses in a hundred, at most (sample).')) v (m, n, why)
  on conflict (org_id, measure) do nothing;

  -- ---------- Attendance: a believable share of days missed, over the last twelve weeks ----------
  -- demo_sis.sql scatters absences over fifteen days, about one in six. Keep about a third of those, and give the weeks before some.
  if not exists (select 1 from attendance where org_id = t and note = 'Sample history') then
    delete from attendance a using students s where a.org_id = t and s.id = a.student and a.source = 'office' and a.class is null and a.code in ('A', 'E') and a.note is null
       and s.local_id <> 'DEMO-S0202' and ('x' || left(md5(s.local_id || a.day::text), 6))::bit(24)::int % 100 >= 28;
    select min(day) into first from attendance where org_id = t and source = 'office';
    insert into attendance (org_id, student, day, class, code, note, source, taken_by)
    select t, e.student, d.day, null, case when q.n % 3 = 0 then 'A' else 'E' end, 'Sample history', 'office', att
      from enrollments e join students s on s.id = e.student
      join (select day from school_days where org_id = t and campus is null and kind = 'instruction' and day < first order by day desc limit 45) d on d.day >= e.entered_on
      cross join lateral (select ('x' || left(md5(s.local_id || d.day::text), 6))::bit(24)::int % 1000 as n) q
     where e.org_id = t and e.exited_on is null and q.n < 68
    on conflict do nothing;
  end if;

  -- ---------- Repairs and tickets finished over the last eight weeks, a little faster lately ----------
  select array_agg(id order by key) into loc from records where org_id = t and kind = 'location' and key in ('CCE', 'FHS', 'LMS', 'OPM', 'PGE', 'RBE');
  for r in select * from (values ('Classroom too cold', 'HVAC'), ('Filter change, rooftop unit', 'HVAC'), ('Thermostat not responding', 'HVAC'), ('Condensate line clogged', 'HVAC'), ('Fan noise in the library', 'HVAC'),
                                 ('Light out in the hallway', 'Electrical'), ('Outlet cover missing', 'Electrical'), ('Sink will not drain', 'Plumbing'), ('Faucet drips', 'Plumbing'), ('Cabinet hinge loose', 'General')) v (title, cat) loop
    for k in 0..2 loop
      made := (today - 55 + (i * 11) % 54)::timestamp + time '08:00' + ((i % 7) || ' hours')::interval;
      hrs := case when i % 6 = 1 and made < now() - interval '28 days' then 190 when i % 11 = 5 then 180 else 20 + (i * 7) % 45 end;
      insert into work_orders (org_id, id, title, location, priority, status, assigned_to, requested_by, channel, created_at, completed_at, due_at, kind, category, room, note)
      values (t, 'WO-08' || lpad(i::text, 2, '0'), r.title, loc[1 + i % cardinality(loc)], 'Medium', 'Completed', hvac, 'Front office', 'Web form', made, least(made + make_interval(hours => hrs::int), now() - interval '1 hour'), made + interval '5 days', 'Corrective', r.cat, 'Room ' || 101 + i, 'Sample history')
      on conflict do nothing;
      i := i + 1;
    end loop;
  end loop;
  i := 0;
  for r in select * from (values ('Projector will not turn on', 'Classroom AV'), ('Cannot print', 'Printing'), ('Wi-Fi drops in the gym', 'Network'), ('Laptop will not charge', 'Device'), ('Password locked', 'Account'),
                                 ('Switch port dead', 'Network'), ('Tablet screen cracked', 'Device'), ('Phone has no dial tone', 'Phone')) v (title, cat) loop
    for k in 0..2 loop
      made := (today - 54 + (i * 13) % 53)::timestamp + time '07:45' + ((i % 8) || ' hours')::interval;
      who := case when r.cat in ('Network', 'Phone') then net else field end;
      hrs := case when i % 7 = 3 and made < now() - interval '28 days' then 60 when i % 9 = 4 then 40 else 2 + (i * 5) % 18 end;
      insert into it_tickets (org_id, id, title, category, priority, status, location, room, requester, assigned_to, channel, created_at, due_at, resolved_at, resolution, note)
      values (t, 'IT-08' || lpad(i::text, 2, '0'), r.title, r.cat, 'Medium', 'Resolved', loc[1 + i % cardinality(loc)], 'Room ' || 201 + i, 'Classroom teacher', who, 'Web form', made, made + interval '1 day', least(made + make_interval(hours => hrs::int), now() - interval '1 hour'), 'Fixed and checked with the teacher.', 'Sample history')
      on conflict do nothing;
      i := i + 1;
    end loop;
  end loop;

  -- one repair and one ticket that came back, so "stayed fixed" is not always all of them
  update work_orders a set location = b.location, room = b.room, category = b.category from work_orders b where a.org_id = t and b.org_id = t and a.id = 'WO-0812' and b.id = 'WO-0802';
  update it_tickets a set location = b.location, room = b.room, category = b.category from it_tickets b where a.org_id = t and b.org_id = t and a.id = 'IT-0808' and b.id = 'IT-0804';

  -- ---------- Class rolls for the last eight weeks: nearly all taken the same day ----------
  insert into attendance_rolls (org_id, class, day, taken_by, taken_at)
  select t, c.id, d.day, (select s.person from class_staff s where s.class = c.id and s.role = 'teacher' order by s.starts_on limit 1), d.day::timestamp at time zone 'America/Chicago' + interval '8 hours 20 minutes'
    from classes c cross join lateral (select g::date as day from generate_series(today - 56, today - 1, interval '1 day') g) d
   where c.org_id = t and c.status = 'active' and is_school_day(d.day, c.campus) and ('x' || left(md5(c.id::text || (today - d.day)), 6))::bit(24)::int % 100 < 94
  on conflict do nothing;

  -- ---------- Three people who had a job title and no department, so their Dashboard shows their department's numbers ----------
  insert into role_assignments (person_id, department_id, role, supervisor, org_id)
  select v.p::uuid, v.d, v.r, (select a.person_id from role_assignments a where a.org_id = t and a.department_id = v.d and a.role = 'Director' limit 1), t
    from (values ('e4000000-0000-0000-0000-000000000001', 'construction', 'Specialist'), ('e4000000-0000-0000-0000-000000000003', 'student_services', 'Specialist'),
                 ('e4000000-0000-0000-0000-000000000004', 'federal_programs', 'Specialist')) v(p, d, r)
   where not exists (select 1 from role_assignments a where a.person_id = v.p::uuid);

  -- ---------- Absence notes the attendance clerk answered ----------
  if not exists (select 1 from absence_notes where org_id = t and reason like '%(sample history)') then
    insert into absence_notes (org_id, student, guardian, day_from, day_to, reason, status, decided_by, decided_at, created_at)
    select t, q.student, q.guardian, today - 6 * q.n::int, today - 6 * q.n::int, 'Out sick, back today (sample history)', 'Accepted', att, now() - make_interval(days => 6 * q.n::int - 1), now() - make_interval(days => 6 * q.n::int)
      from (select g.student, g.guardian, row_number() over (order by s.local_id) as n from student_guardians g join students s on s.id = g.student where g.org_id = t and g.active and g.is_primary order by s.local_id limit 8) q;
  end if;

  -- ---------- A few signed thank-yous, each from the person's own supervisor ----------
  if not exists (select 1 from thank_yous where org_id = t) then
    insert into thank_yous (org_id, person, sender, about, sent_at)
    select t, p.id, coalesce(a.supervisor, c.boss), v.about, now() - make_interval(days => v.ago)
      from (values ('HVAC Technician', 'You had the gym warm before first bell, and the coach told me so.', 5), ('HVAC Technician', 'You stayed to get the kitchen cooler running again.', 24),
                   ('Teacher, Grade 3', 'You called every family about the reading night, and the room was full.', 9), ('Field Technician', 'You got the whole testing cart ready a day early.', 12),
                   ('AP Clerk', 'You caught the double invoice before it was paid.', 7), ('Attendance Clerk, Riverbend Elementary', 'You found the family who had moved and got them enrolled the same day.', 15)) v (title, about, ago)
      join people p on p.org_id = t and p.active and p.title = v.title
      left join lateral (select ra.supervisor from role_assignments ra where ra.person_id = p.id and ra.supervisor is not null order by ra.starts limit 1) a on true
      left join lateral (select h.person_id as boss from role_assignments ra join role_assignments h on h.department_id = ra.department_id and h.role = 'Principal' where ra.person_id = p.id limit 1) c on true
     where coalesce(a.supervisor, c.boss) is not null;
  end if;

  -- ---------- Yearly training: most people are done, a few have one left ----------
  insert into training_records (org_id, person, requirement, completed_on, source, entered_by)
  select t, p.id, q.id, greatest(make_date(extract(year from today)::int - case when extract(month from today) < 8 then 1 else 0 end, 8, 10), today - 100), 'K12 Stack', hr
    from people p cross join training_requirements q
   where p.org_id = t and q.org_id = t and p.active and p.level between 1 and 5 and q.active and coalesce(q.due_month, 10) >= 8
     and ('x' || left(md5(p.id::text || q.id), 6))::bit(24)::int % 100 < 86
     and not exists (select 1 from training_records x where x.org_id = t and x.person = p.id and x.requirement = q.id);
end $seed$;
