-- Demo district: a time off request waiting on every leader, so the demo shows leave approval working.
-- Synthetic only; never run in a real district. Run after demo.sql, demo_hiring.sql and demo_campus.sql (and the seeds
-- that add the district's directors: Communications, Payroll, Energy, Planning, Elevate, Transportation, Safety).
-- Leave waits on the person's supervisor: whoever holds the position their position reports to (hr_supervisor, 0016).
-- The demo had reporting lines only in Human Resources and on the campuses, so most directors, the chiefs and the
-- superintendent had no one whose request could wait on them. This gives each demo login at director level or above
-- (people.level 3 to 5) a position in the district office, one person in their department in a position that reports to
-- theirs, and one leave request from that person waiting for them: a doctor's appointment, a family event, a personal
-- day. Chiefs report to the superintendent, and directors and managers to the chief over their department.
-- Existing demo staff are used wherever the department has someone; four made-up people fill departments that had none.
-- Each request is counted exactly as request_absence counts it (_hr_absence_plan), on upcoming workdays on the person's
-- own work calendar, from the district's own day when the seed runs. Each person is given this year's local sick and
-- state personal leave when they had none, so every request is covered by leave and no pay is docked if it is approved.
-- Safe to run again: nothing is added twice, and a leader who already has a request waiting from someone who reports to
-- them gets no second one.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  hrdir uuid := 'd0000000-0000-0000-0000-00000000000f';
  z text; today date; sal uuid; x record; cal uuid; wd date[]; d1 date; d2 date; sy text; plan jsonb;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'absences') then return; end if;
  if not exists (select 1 from people where org_id = t and id = hrdir)
     or not exists (select 1 from work_calendars where org_id = t and code = '260JUL') then
    raise notice 'Load demo.sql first; skipping the time off demo.';
    return;
  end if;
  z := coalesce(nullif((select value #>> '{}' from settings where org_id = t and key = 'district_timezone'), ''), 'America/Chicago');
  today := (now() at time zone z)::date;   -- the district's own day, not the server's
  select id into sal from records where org_id = t and kind = 'account_code' and key = 'SAL-CO';

  -- The Founders High principal is a demo login (hr_hiring_manager); a person signed in as a demo login needs demo = true.
  update people set demo = true where org_id = t and id = 'd1000000-0000-0000-0000-000000000003' and not demo;

  -- Four made-up staff, for the departments that had no one under their leader
  insert into people (id, full_name, title, level, employee_id, org_id) values
    ('e4000000-0000-0000-0000-000000000001', 'Felix Moreno (synthetic)', 'Construction Inspector', 1, 'DEMO-2301', t),
    ('e4000000-0000-0000-0000-000000000002', 'Paula Jensen (synthetic)', 'Paralegal', 1, 'DEMO-2302', t),
    ('e4000000-0000-0000-0000-000000000003', 'Nora Lindqvist (synthetic)', 'Student Services Coordinator', 1, 'DEMO-2303', t),
    ('e4000000-0000-0000-0000-000000000004', 'Victor Huang (synthetic)', 'Federal Programs Coordinator', 1, 'DEMO-2304', t)
  on conflict (id) do nothing;

  -- District office positions, each held by the person named (only if that person holds no position yet). The CHRO,
  -- the HR staff, the principals and the campus staff already hold theirs.
  for x in select * from (values
    (1, 'D-SUPT-001', 'Superintendent', 'supt', null, 'd0000000-0000-0000-0000-0000000000f5'),
    (2, 'D-CFO-001', 'Chief Financial Officer', 'cfo', 'D-SUPT-001', 'd0000000-0000-0000-0000-000000000002'),
    (3, 'D-COO-001', 'Chief Operations Officer', 'coo', 'D-SUPT-001', 'd0000000-0000-0000-0000-000000000003'),
    (4, 'D-CTO-001', 'Chief Technology Officer', 'cto', 'D-SUPT-001', 'd0000000-0000-0000-0000-000000000019'),
    (5, 'D-CAO-001', 'Chief Academic Officer', 'cao', 'D-SUPT-001', 'd2000000-0000-0000-0000-000000000030'),
    (6, 'D-GC-001', 'General Counsel', 'supt', 'D-SUPT-001', 'd0000000-0000-0000-0000-000000000040'),
    (7, 'D-GC-002', 'Paralegal', 'supt', 'D-GC-001', 'e4000000-0000-0000-0000-000000000002'),
    (8, 'D-PIO-001', 'Public Information Officer', 'public_information_office', 'D-SUPT-001', 'd7000000-0000-0000-0000-000000000001'),
    (9, 'D-PIO-002', 'Public Information Specialist', 'public_information_office', 'D-PIO-001', 'd7000000-0000-0000-0000-000000000002'),
    (10, 'D-BRD-001', 'Board Secretary', 'board_services', 'D-SUPT-001', 'd9000000-0000-0000-0000-000000000001'),
    (11, 'D-BRD-002', 'Board Services Specialist', 'board_services', 'D-BRD-001', 'd9000000-0000-0000-0000-000000000002'),
    (12, 'D-COM-001', 'Director of Communications', 'communications', 'D-SUPT-001', 'da000000-0000-0000-0000-000000000001'),
    (13, 'D-COM-002', 'Communications Specialist', 'communications', 'D-COM-001', 'da000000-0000-0000-0000-000000000002'),
    (14, 'D-AP-001', 'Accounts Payable Manager', 'accounts_payable', 'D-CFO-001', 'd0000000-0000-0000-0000-000000000004'),
    (15, 'D-AP-002', 'Accounts Payable Clerk', 'accounts_payable', 'D-AP-001', 'd0000000-0000-0000-0000-00000000000a'),
    (16, 'D-PUR-001', 'Purchasing Manager', 'purchasing', 'D-CFO-001', 'd0000000-0000-0000-0000-000000000005'),
    (17, 'D-PUR-002', 'Buyer', 'purchasing', 'D-PUR-001', 'd0000000-0000-0000-0000-00000000000b'),
    (18, 'D-PAY-001', 'Director of Payroll', 'payroll', 'D-CFO-001', 'db000000-0000-0000-0000-000000000001'),
    (19, 'D-PAY-002', 'Payroll Manager', 'payroll', 'D-PAY-001', 'db000000-0000-0000-0000-000000000002'),
    (20, 'D-PLN-001', 'Director of Planning and Accountability', 'improvement_planning', 'D-CFO-001', 'df000000-0000-0000-0000-000000000001'),
    (21, 'D-PLN-002', 'Planning Specialist', 'improvement_planning', 'D-PLN-001', 'df000000-0000-0000-0000-000000000002'),
    (22, 'D-FED-001', 'Director of Federal Programs', 'federal_programs', 'D-CFO-001', 'df000000-0000-0000-0000-000000000003'),
    (23, 'D-FED-002', 'Federal Programs Coordinator', 'federal_programs', 'D-FED-001', 'e4000000-0000-0000-0000-000000000004'),
    (24, 'D-MNT-001', 'Director of Maintenance', 'maintenance', 'D-COO-001', 'd0000000-0000-0000-0000-000000000006'),
    (25, 'D-MNT-002', 'HVAC Technician', 'maintenance', 'D-MNT-001', 'd0000000-0000-0000-0000-000000000009'),
    (26, 'D-FR-001', 'Director of Facility Rentals', 'facility_rentals', 'D-COO-001', 'd0000000-0000-0000-0000-000000000007'),
    (27, 'D-FR-002', 'Rentals Coordinator', 'facility_rentals', 'D-FR-001', 'd0000000-0000-0000-0000-00000000000c'),
    (28, 'D-CON-001', 'Director of Construction', 'construction', 'D-COO-001', 'd0000000-0000-0000-0000-000000000008'),
    (29, 'D-CON-002', 'Project Manager', 'construction', 'D-CON-001', 'd0000000-0000-0000-0000-00000000000d'),
    (30, 'D-CON-003', 'Construction Inspector', 'construction', 'D-CON-002', 'e4000000-0000-0000-0000-000000000001'),
    (31, 'D-EN-001', 'Energy Manager', 'energy', 'D-COO-001', 'de000000-0000-0000-0000-000000000001'),
    (32, 'D-EN-002', 'Energy Specialist', 'energy', 'D-EN-001', 'de000000-0000-0000-0000-000000000002'),
    (33, 'D-TR-001', 'Director of Transportation', 'transportation', 'D-COO-001', 'e2000000-0000-0000-0000-000000000001'),
    (34, 'D-TR-002', 'Transportation Specialist', 'transportation', 'D-TR-001', 'e2000000-0000-0000-0000-000000000002'),
    (35, 'D-SAF-001', 'Director of Safety and Security', 'safety', 'D-COO-001', 'e3000000-0000-0000-0000-000000000001'),
    (36, 'D-SAF-002', 'Safety Specialist', 'safety', 'D-SAF-001', 'e3000000-0000-0000-0000-000000000002'),
    (37, 'D-IT-001', 'Director of Technology', 'technology', 'D-CTO-001', 'd0000000-0000-0000-0000-000000000014'),
    (38, 'D-IT-002', 'Help Desk Clerk', 'technology', 'D-IT-001', 'd0000000-0000-0000-0000-000000000018'),
    (39, 'D-STS-001', 'Director of Student Services', 'student_services', 'D-CAO-001', 'd0000000-0000-0000-0000-000000000041'),
    (40, 'D-STS-002', 'Student Services Coordinator', 'student_services', 'D-STS-001', 'e4000000-0000-0000-0000-000000000003'),
    (41, 'D-EE-001', 'Director of Educator Effectiveness', 'educator_effectiveness', 'D-CAO-001', 'e1e00000-0000-0000-0000-000000000001'),
    (42, 'D-EE-002', 'Educator Effectiveness Specialist', 'educator_effectiveness', 'D-EE-001', 'e1e00000-0000-0000-0000-000000000002')
  ) v(n, code, title, dept, boss, holder) order by n loop
    continue when not exists (select 1 from people where org_id = t and id = x.holder::uuid)
               or not exists (select 1 from org_units where org_id = t and id = x.dept);
    insert into positions (code, title, department_id, calendar_code, fte, account, status, reports_to, created_by, org_id)
    select x.code, x.title, x.dept, '260JUL', 1, sal, 'Filled', (select id from positions where org_id = t and code = x.boss), hrdir, t
     where not exists (select 1 from positions where org_id = t and code = x.code);
    insert into position_assignments (position, person, starts, created_by, org_id)
    select p.id, x.holder::uuid, today - 365, hrdir, t from positions p
     where p.org_id = t and p.code = x.code
       and not exists (select 1 from position_assignments a where a.position = p.id and a.ends is null)
       and not exists (select 1 from position_assignments a where a.org_id = t and a.person = x.holder::uuid and a.ends is null);
  end loop;
  -- The CHRO's position reports to the superintendent's; Riverbend's attendance clerk reports to the assistant principal
  update positions set reports_to = (select id from positions where org_id = t and code = 'D-SUPT-001')
   where org_id = t and code = 'C-CHRO-001' and reports_to is null;
  update positions set reports_to = (select id from positions where org_id = t and code = 'AP-RBE-001')
   where org_id = t and code = 'AC-RBE-001' and reports_to = (select id from positions where org_id = t and code = 'P-RBE-001');

  -- One request waiting on each leader: leader, the person asking, leave type, which upcoming workday, days, reason
  for x in select * from (values
    (1, 'd0000000-0000-0000-0000-0000000000f5', 'd0000000-0000-0000-0000-000000000002', 'STPB', 6, 2, 'Family event (demo)'),
    (2, 'd0000000-0000-0000-0000-000000000002', 'd0000000-0000-0000-0000-000000000004', 'LSL', 3, 1, 'Doctor''s appointment (demo)'),
    (3, 'd0000000-0000-0000-0000-000000000003', 'd0000000-0000-0000-0000-000000000006', 'STPB', 4, 1, 'Personal day (demo)'),
    (4, 'd0000000-0000-0000-0000-00000000000e', 'd0000000-0000-0000-0000-00000000000f', 'STPB', 7, 1, 'Family event (demo)'),
    (5, 'd0000000-0000-0000-0000-000000000019', 'd0000000-0000-0000-0000-000000000014', 'LSL', 2, 1, 'Dentist appointment (demo)'),
    (6, 'd2000000-0000-0000-0000-000000000030', 'd0000000-0000-0000-0000-000000000041', 'STPB', 5, 1, 'Personal day (demo)'),
    (7, 'd0000000-0000-0000-0000-000000000004', 'd0000000-0000-0000-0000-00000000000a', 'LSL', 4, 1, 'Doctor''s appointment (demo)'),
    (8, 'd0000000-0000-0000-0000-000000000005', 'd0000000-0000-0000-0000-00000000000b', 'STPB', 8, 1, 'Personal day (demo)'),
    (9, 'd0000000-0000-0000-0000-000000000006', 'd0000000-0000-0000-0000-000000000009', 'STPB', 9, 2, 'Family event (demo)'),
    (10, 'd0000000-0000-0000-0000-000000000007', 'd0000000-0000-0000-0000-00000000000c', 'LSL', 3, 1, 'Doctor''s appointment (demo)'),
    (11, 'd0000000-0000-0000-0000-000000000008', 'd0000000-0000-0000-0000-00000000000d', 'STPB', 10, 1, 'Personal day (demo)'),
    (12, 'd0000000-0000-0000-0000-00000000000d', 'e4000000-0000-0000-0000-000000000001', 'LSL', 2, 1, 'Doctor''s appointment (demo)'),
    (13, 'd0000000-0000-0000-0000-00000000000f', 'd0000000-0000-0000-0000-000000000011', 'STPB', 5, 1, 'Personal day (demo)'),
    (14, 'd0000000-0000-0000-0000-000000000014', 'd0000000-0000-0000-0000-000000000018', 'STPB', 6, 1, 'Family event (demo)'),
    (15, 'd0000000-0000-0000-0000-000000000040', 'e4000000-0000-0000-0000-000000000002', 'LSL', 4, 1, 'Dentist appointment (demo)'),
    (16, 'd0000000-0000-0000-0000-000000000041', 'e4000000-0000-0000-0000-000000000003', 'STPB', 3, 1, 'Personal day (demo)'),
    (17, 'd1000000-0000-0000-0000-000000000001', 'd1000000-0000-0000-0000-000000000004', 'LSL', 5, 1, 'Doctor''s appointment (demo)'),
    (18, 'd1000000-0000-0000-0000-000000000003', 'd1000000-0000-0000-0000-000000000012', 'STPB', 4, 1, 'Personal day (demo)'),
    (19, 'd2000000-0000-0000-0000-000000000001', 'd2000000-0000-0000-0000-000000000004', 'STPB', 3, 1, 'Personal day (demo)'),
    (20, 'd7000000-0000-0000-0000-000000000001', 'd7000000-0000-0000-0000-000000000002', 'LSL', 6, 1, 'Doctor''s appointment (demo)'),
    (21, 'd9000000-0000-0000-0000-000000000001', 'd9000000-0000-0000-0000-000000000002', 'STPB', 7, 1, 'Personal day (demo)'),
    (22, 'da000000-0000-0000-0000-000000000001', 'da000000-0000-0000-0000-000000000002', 'STPB', 2, 2, 'Family event (demo)'),
    (23, 'db000000-0000-0000-0000-000000000001', 'db000000-0000-0000-0000-000000000002', 'LSL', 8, 1, 'Dentist appointment (demo)'),
    (24, 'de000000-0000-0000-0000-000000000001', 'de000000-0000-0000-0000-000000000002', 'STPB', 4, 1, 'Personal day (demo)'),
    (25, 'df000000-0000-0000-0000-000000000001', 'df000000-0000-0000-0000-000000000002', 'LSL', 6, 1, 'Doctor''s appointment (demo)'),
    (26, 'df000000-0000-0000-0000-000000000003', 'e4000000-0000-0000-0000-000000000004', 'STPB', 5, 2, 'Family event (demo)'),
    (27, 'e1e00000-0000-0000-0000-000000000001', 'e1e00000-0000-0000-0000-000000000002', 'STPB', 9, 1, 'Personal day (demo)'),
    (28, 'e2000000-0000-0000-0000-000000000001', 'e2000000-0000-0000-0000-000000000002', 'LSL', 3, 1, 'Doctor''s appointment (demo)'),
    (29, 'e3000000-0000-0000-0000-000000000001', 'e3000000-0000-0000-0000-000000000002', 'STPB', 8, 2, 'Family event (demo)')
  ) v(n, leader, who, leave_type, nth, days, note) order by n loop
    continue when not exists (select 1 from people where org_id = t and id = x.who::uuid);
    continue when exists (select 1 from absences a where a.org_id = t and a.status = 'Requested' and a.starts >= today
                            and a.person <> x.leader::uuid and hr_supervisor(a.person) = x.leader::uuid);
    if hr_supervisor(x.who::uuid) is distinct from x.leader::uuid then
      raise notice 'Time off demo: % does not report to %; no request added.', x.who, x.leader;
      continue;
    end if;
    cal := _hr_person_calendar(x.who::uuid, today);
    -- Upcoming weekdays the person works, from tomorrow: not a day any district calendar has off (a holiday or a break),
    -- and not a day a request or absence of theirs already covers
    wd := array(select w.day from calendar_workdays w
                 where w.org_id = t and w.calendar = cal and w.day > today and extract(isodow from w.day) < 6
                   and not exists (select 1 from work_calendars c where c.org_id = t and w.day between c.first_day and c.last_day
                                     and not exists (select 1 from calendar_workdays o where o.calendar = c.id and o.day = w.day))
                   and not exists (select 1 from absences a where a.person = x.who::uuid and a.status in ('Requested', 'Approved')
                                     and w.day between a.starts and a.ends)
                 order by w.day limit 30);
    if cal is null or coalesce(array_length(wd, 1), 0) < x.nth + x.days then
      raise notice 'Time off demo: no upcoming workdays for %; no request added.', x.who;
      continue;
    end if;
    d1 := wd[x.nth];
    d2 := wd[x.nth + x.days - 1];
    if exists (select 1 from absences a where a.person = x.who::uuid and a.status in ('Requested', 'Approved')
                 and daterange(a.starts, a.ends, '[]') && daterange(d1, d2, '[]')) then
      d2 := d1;
    end if;
    -- This year's leave, for someone the demo never granted any
    sy := _hr_school_year(cal, d1);
    insert into leave_ledger (person, leave_type, school_year, entry_date, days, kind, note, entered_by, org_id)
    select x.who::uuid, k, sy, today, 5, 'Grant', 'This year''s grant (demo)', hrdir, t from unnest(array['LSL', 'STPB']) k
    on conflict (person, leave_type, school_year) where kind = 'Grant' do nothing;
    plan := _hr_absence_plan(x.who::uuid, x.leave_type, d1, d2, null, null);
    if d2 > d1 and (plan ->> 'workdays')::numeric <> x.days then   -- the two days straddle a day off: ask for the first alone
      d2 := d1;
      plan := _hr_absence_plan(x.who::uuid, x.leave_type, d1, d2, null, null);
    end if;
    if plan ? 'problem' or jsonb_array_length(plan -> 'problems') > 0 or (plan ->> 'unpaid_days')::numeric > 0 then
      raise notice 'Time off demo: the request for % would not be covered by leave (%); no request added.', x.who, plan;
      continue;
    end if;
    insert into absences (person, leave_type, starts, ends, partial_days, use_order, note, event_date, workdays, calendar_days, charged,
      unpaid_days, daily_rate, dock_amount, requested_by, campus, org_id)
    values (x.who::uuid, x.leave_type, d1, d2, null, null, x.note, null,
      (plan ->> 'workdays')::numeric, (plan ->> 'calendar_days')::int, plan -> 'charged', (plan ->> 'unpaid_days')::numeric,
      (plan ->> 'daily_rate')::numeric, (plan ->> 'dock_amount')::numeric, x.who::uuid, campus_of(x.who::uuid), t);
  end loop;
end $seed$;
