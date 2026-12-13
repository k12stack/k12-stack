-- Demo district: the Employee Stack (app id `campus`) (synthetic; never run in a real district).
-- Riverbend Elementary gets a full campus team, ten substitutes, pay stubs, required training, and a week of absences
-- and sub jobs relative to today. Run after demo.sql and migrations 0023-0025.
-- Pay stubs for every demo employee with an approved rate, on their calendar's paydays
create or replace function _demo_pay_stubs(t uuid) returns int language plpgsql set search_path to 'public' as $$
declare r record; pd date; g numeric; tr numeric; fed numeric; med numeric; hl numeric := 245.00; n int := 0;
begin
  for r in select x.person, x.pay_type, x.check_amount, x.hourly_rate, x.hours_per_day, x.calendar from pay_rates x
            where x.org_id = t and x.status = 'Approved' and x.check_amount > 0 loop
    for pd in select pay_date from pay_dates where calendar = r.calendar and pay_date <= current_date order by pay_date desc limit 6 loop
      g := r.check_amount; tr := round(g * 0.0825, 2); fed := round(greatest(g - tr - hl, 0) * 0.09, 2); med := round(g * 0.0145, 2);
      insert into pay_stubs (person, pay_date, gross, net, hours, earnings, deductions, source, external_id, org_id)
      values (r.person, pd, g, g - tr - hl - fed - med, case when r.pay_type = 'Hourly' then round(g / nullif(r.hourly_rate, 0), 2) end,
        jsonb_build_array(jsonb_build_object('code', 'REG', 'name', case when r.pay_type = 'Hourly' then 'Regular hours at ' || to_char(r.hourly_rate, 'FM$990.00') else 'Regular salary' end,
          'hours', case when r.pay_type = 'Hourly' then round(g / nullif(r.hourly_rate, 0), 2) end, 'amount', g)),
        jsonb_build_array(jsonb_build_object('code', 'TRS', 'name', 'TRS member contribution (8.25%)', 'amount', tr, 'pretax', true),
          jsonb_build_object('code', 'HLTH', 'name', 'TRS-ActiveCare health', 'amount', hl, 'pretax', true),
          jsonb_build_object('code', 'FIT', 'name', 'Federal income tax', 'amount', fed, 'pretax', false),
          jsonb_build_object('code', 'MED', 'name', 'Medicare', 'amount', med, 'pretax', false),
          jsonb_build_object('code', 'TRS-ER', 'name', 'District TRS contribution (not taken from your pay)', 'amount', round(g * 0.0825, 2), 'employer', true)),
        'Demo payroll', 'DD-' || to_char(pd, 'YYMMDD'), t)
      on conflict do nothing;
      n := n + 1;
    end loop;
  end loop;
  return n;
end $$;

do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  rbe uuid; lms uuid; fhs uuid;
  p_rbe uuid; p_lms uuid; p_fhs uuid;   -- principal positions
  teacher uuid := 'd0000000-0000-0000-0000-000000000012'; aide uuid := 'd0000000-0000-0000-0000-000000000013';
  maya uuid := 'd1000000-0000-0000-0000-000000000001'; marcus uuid := 'd1000000-0000-0000-0000-000000000002'; renee uuid := 'd1000000-0000-0000-0000-000000000003';
  jordan uuid := 'd1000000-0000-0000-0000-000000000004'; lena uuid := 'd1000000-0000-0000-0000-000000000005'; sam uuid := 'd1000000-0000-0000-0000-000000000006';
  rosa uuid := 'd1000000-0000-0000-0000-000000000015';
  cao uuid := 'd2000000-0000-0000-0000-000000000030';
  ap uuid := 'd2000000-0000-0000-0000-000000000001'; couns uuid := 'd2000000-0000-0000-0000-000000000002'; sec uuid := 'd2000000-0000-0000-0000-000000000003';
  att uuid := 'd2000000-0000-0000-0000-000000000004'; caf uuid := 'd2000000-0000-0000-0000-000000000005';
  subs uuid[] := array['d2000000-0000-0000-0000-000000000011', 'd2000000-0000-0000-0000-000000000012', 'd2000000-0000-0000-0000-000000000013',
    'd2000000-0000-0000-0000-000000000014', 'd2000000-0000-0000-0000-000000000015', 'd2000000-0000-0000-0000-000000000016',
    'd2000000-0000-0000-0000-000000000017', 'd2000000-0000-0000-0000-000000000018', 'd2000000-0000-0000-0000-000000000019',
    'd2000000-0000-0000-0000-000000000020']::uuid[];
  names text[] := array['Pat Okafor (synthetic)', 'Linda Garza (synthetic)', 'Marcus Hale (synthetic)', 'Joy Nguyen (synthetic)', 'Ben Alvarez (synthetic)',
    'Carla Reyes (synthetic)', 'Tom Whitaker (synthetic)', 'Ana Delgado (synthetic)', 'Gary Stone (synthetic)', 'Mei Tran (synthetic)'];
  kinds text[] := array['Teacher|Instructional aide', 'Teacher|Special education teacher|Instructional aide', 'Teacher', 'Teacher|Office', 'Custodian|Cafeteria',
    'Instructional aide|Office', 'Teacher|Special education teacher', 'Cafeteria|Custodian|Office', 'Teacher|Instructional aide', 'Teacher|Office|Nurse'];
  cert boolean[] := array[true, true, false, false, false, false, true, false, true, false];
  wd date[] := '{}'; d date := current_date; i int; aid uuid; jid uuid;
begin
  if not exists (select 1 from organizations where id = t) then return; end if;
  perform set_config('k12.org', t::text, true);
  -- next 8 weekdays
  while cardinality(wd) < 8 loop d := d + 1; if extract(isodow from d) between 1 and 5 then wd := wd || d; end if; end loop;

  select id into rbe from records where org_id = t and kind = 'location' and name like 'Riverbend Elementary%';
  select id into lms from records where org_id = t and kind = 'location' and name like 'Lakeview Middle%';
  select id into fhs from records where org_id = t and kind = 'location' and name like 'Founders High%';
  select id into p_rbe from positions where org_id = t and code = 'P-RBE-001';
  select id into p_lms from positions where org_id = t and code = 'P-LMS-001';
  select id into p_fhs from positions where org_id = t and code = 'P-FHS-001';

  insert into org_stacks (org_id, stack_id) values (t, 'student') on conflict do nothing;
  perform _campus_setup(t);
  perform _ensure_chiefs();

  -- People
  insert into people (id, full_name, title, level, active, email, demo, org_id) values
    (cao, 'Dr. Alicia Grant (synthetic)', 'Chief Academic Officer', 4, true, null, true, t),
    (ap, 'Carmen Ruiz (synthetic)', 'Assistant Principal, Riverbend Elementary', 3, true, null, true, t),
    (couns, 'Dana Whitfield (synthetic)', 'Counselor, Riverbend Elementary', 2, true, null, true, t),
    (sec, 'Gloria Pham (synthetic)', 'Administrative Assistant, Riverbend Elementary', 2, true, null, true, t),
    (att, 'Ray Thompson (synthetic)', 'Attendance Clerk, Riverbend Elementary', 1, true, null, true, t),
    (caf, 'Bettye Morales (synthetic)', 'Cafeteria Worker, Riverbend Elementary', 1, true, null, true, t)
  on conflict (id) do nothing;
  for i in 1..10 loop
    insert into people (id, full_name, title, level, active, email, demo, org_id)
    values (subs[i], names[i], 'Substitute', 1, true, 'sub' || i || '@demo.k12stack.org', true, t) on conflict (id) do nothing;
  end loop;

  -- Org chart: the CAO, Campus Services, and each campus
  insert into org_units (org_id, id, name, kind, reports_to, head_person, location) values
    (t, 'cao', 'Chief Academic Officer', 'chief', 'supt', cao, null) on conflict (org_id, id) do update set head_person = excluded.head_person;
  insert into org_units (org_id, id, name, kind, reports_to, head_person, location) values
    (t, 'campus_services', 'Campus Services', 'department', 'chro', cao, null),   -- the Employee Stack is the CHRO's (0096); the campuses below stay with the CAO
    (t, 'campus_rbe', 'Riverbend Elementary', 'campus', 'cao', maya, rbe),
    (t, 'campus_lms', 'Lakeview Middle', 'campus', 'cao', marcus, lms),
    (t, 'campus_fhs', 'Founders High', 'campus', 'cao', renee, fhs)
  on conflict (org_id, id) do update set location = excluded.location, head_person = excluded.head_person, kind = excluded.kind;
  insert into department_stacks (org_id, department_id, stack_id) values (t, 'campus_services', 'employee') on conflict do nothing;

  -- The CAO's two departments (0099). Student Services owns student records -- enrolment, family and custody --
  -- and Curriculum and Instruction owns the classroom. Without these the two stacks resolve to no chief at all,
  -- which is what stack_chiefs() reports and what Core > Stacks shows.
  insert into org_units (org_id, id, name, kind, reports_to, head_person) values
    (t, 'student_services', 'Student Services', 'department', 'cao', cao),
    (t, 'curriculum_instruction', 'Curriculum and Instruction', 'department', 'cao', cao)
  on conflict (org_id, id) do update set reports_to = excluded.reports_to, head_person = excluded.head_person;
  insert into department_stacks (org_id, department_id, stack_id) values
    (t, 'student_services', 'student'), (t, 'curriculum_instruction', 'learning') on conflict do nothing;

  -- Positions for the new campus team, reporting to the principal
  insert into positions (code, title, campus, calendar_code, fte, status, reports_to, sub_kind, org_id)
  select x.* from (values
    ('AP-RBE-001', 'Assistant Principal, Riverbend', rbe, '226JUL', 1, 'Filled', p_rbe, null, t),
    ('CN-RBE-001', 'Counselor, Riverbend', rbe, '226JUL', 1, 'Filled', p_rbe, null, t),
    ('AA-RBE-001', 'Administrative Assistant, Riverbend', rbe, '260JUL', 1, 'Filled', p_rbe, 'Office', t),
    ('AC-RBE-001', 'Attendance Clerk, Riverbend', rbe, '187SEP', 1, 'Filled', p_rbe, 'Office', t),
    ('CF-RBE-001', 'Cafeteria Worker, Riverbend', rbe, '187SEP', 1, 'Filled', p_rbe, 'Cafeteria', t)) x(code, title, campus, calendar_code, fte, status, reports_to, sub_kind, org_id)
  where not exists (select 1 from positions p where p.org_id = t and p.code = x.code);
  insert into position_assignments (position, person, starts, org_id)
  select p.id, x.person, current_date - 400, t from (values ('AP-RBE-001', ap), ('CN-RBE-001', couns), ('AA-RBE-001', sec), ('AC-RBE-001', att), ('CF-RBE-001', caf)) x(code, person)
    join positions p on p.code = x.code and p.org_id = t
   where not exists (select 1 from position_assignments a where a.person = x.person and a.ends is null);
  insert into hr_employees (person, hire_date, employment_type, pay_type, flsa, status, trs_member, org_id) values
    (ap, current_date - 3650, 'Full time', 'Salaried', 'Exempt', 'Active', true, t),
    (couns, current_date - 2200, 'Full time', 'Salaried', 'Exempt', 'Active', true, t),
    (sec, current_date - 4100, 'Full time', 'Hourly', 'Nonexempt', 'Active', true, t),
    (att, current_date - 900, 'Full time', 'Hourly', 'Nonexempt', 'Active', true, t),
    (caf, current_date - 1500, 'Full time', 'Hourly', 'Nonexempt', 'Active', true, t)
  on conflict (person) do nothing;
  update hr_employees set trs_service_years = case person when teacher then 7.0 when aide then 3.5 when maya then 19.0 when jordan then 11.0 when lena then 4.0
    when sam then 9.5 when rosa then 13.0 when ap then 14.0 when couns then 8.0 when sec then 16.5 when att then 2.5 when caf then 6.0 else round((random() * 15 + 1)::numeric, 1) end,
    phone = coalesce(phone, '281-555-01' || lpad((abs(hashtext(person::text)) % 100)::text, 2, '0'))
  where org_id = t;

  -- Campus roles
  insert into role_assignments (person_id, department_id, role, starts, org_id) values
    (maya, 'campus_rbe', 'Principal', current_date - 400, t), (marcus, 'campus_lms', 'Principal', current_date - 400, t), (renee, 'campus_fhs', 'Principal', current_date - 400, t),
    (ap, 'campus_rbe', 'Assistant Principal', current_date - 400, t), (couns, 'campus_rbe', 'Counselor', current_date - 400, t),
    (sec, 'campus_rbe', 'Administrative Assistant', current_date - 400, t), (att, 'campus_rbe', 'Attendance Clerk', current_date - 400, t),
    (teacher, 'campus_rbe', 'Teacher', current_date - 400, t), (jordan, 'campus_rbe', 'Teacher', current_date - 400, t),
    (lena, 'campus_rbe', 'Teacher', current_date - 400, t), (sam, 'campus_rbe', 'Teacher', current_date - 400, t),
    (aide, 'campus_rbe', 'Instructional Aide', current_date - 400, t)
  on conflict (person_id, department_id) do nothing;
  insert into role_assignments (person_id, department_id, role, starts, org_id)
  select x.person, case p.campus when lms then 'campus_lms' else 'campus_fhs' end, 'Teacher', current_date - 400, t
    from position_assignments x join positions p on p.id = x.position
   where x.org_id = t and x.ends is null and p.campus in (lms, fhs) and p.title ~* 'teacher'
  on conflict (person_id, department_id) do nothing;

  -- Substitutes
  for i in 1..10 loop
    insert into role_assignments (person_id, department_id, role, starts, org_id) values (subs[i], 'campus_services', 'Substitute', current_date - 300, t)
      on conflict (person_id, department_id) do nothing;
    insert into sub_profiles (person, phone, email, kinds, certified, cleared_on, org_id, weekdays, campuses)
    values (subs[i], '281-555-01' || lpad((10 + i)::text, 2, '0'), 'sub' || i || '@demo.k12stack.org', string_to_array(kinds[i], '|'), cert[i], current_date - 200 - i * 9, t,
      case when i = 4 then '{1,2,3}'::int[] else '{1,2,3,4,5}'::int[] end, case when i = 9 then array[lms, fhs] else '{}'::uuid[] end)
    on conflict (person) do nothing;
  end loop;
  insert into sub_unavailable (person, day, org_id) values (subs[3], wd[2], t), (subs[3], wd[3], t), (subs[10], wd[1], t) on conflict do nothing;
  insert into sub_favorites (sub, owner_person, org_id)
  select x.sub, x.owner, t from (values (subs[1], teacher), (subs[2], sam)) x(sub, owner)
   where not exists (select 1 from sub_favorites f where f.org_id = t and f.sub = x.sub and f.owner_person = x.owner);
  insert into sub_favorites (sub, campus, org_id)
  select x.sub, rbe, t from (values (subs[1]), (subs[7])) x(sub)
   where not exists (select 1 from sub_favorites f where f.org_id = t and f.sub = x.sub and f.campus = rbe);

  -- Pay stubs from each person's approved pay rate and the paydays on their calendar (Texas districts in TRS often don't withhold
  -- Social Security; TRS member contribution is 8.25%)
  perform _demo_pay_stubs(t);

  -- Required training (district list; HR can change it)
  insert into training_requirements (id, title, basis, audience, due_month, due_day, renews, sort, org_id) values
    ('CHILD-ABUSE', 'Child abuse, trafficking and maltreatment prevention', 'TEC 38.0041; FFG(LEGAL)', 'All staff', 10, 1, 'Yearly', 10, t),
    ('SUICIDE', 'Suicide prevention', 'TEC 21.451; Health and Safety Code 161.325', 'Campus staff', 10, 1, 'Yearly', 20, t),
    ('BBP', 'Bloodborne pathogens', '29 CFR 1910.1030 (district practice for campus staff)', 'Campus staff', 10, 15, 'Yearly', 30, t),
    ('TITLE-IX', 'Title IX: sexual harassment', '34 CFR 106.45(b)(1)(iii)', 'All staff', 11, 1, 'Yearly', 40, t),
    ('CYBER', 'Cybersecurity awareness', 'Gov''t Code 2054.5191', 'All staff', 6, 14, 'Yearly', 50, t),
    ('DYSLEXIA', 'Dyslexia and related disorders', 'TEC 21.054(b)', 'Teachers', 6, 1, 'Once', 60, t)
  on conflict (org_id, id) do nothing;
  insert into training_records (person, requirement, completed_on, source, org_id)
  select x.person, x.req, x.on_, 'Demo training system', t from (values
    (teacher, 'CHILD-ABUSE', current_date - 100), (teacher, 'BBP', current_date - 95), (teacher, 'DYSLEXIA', current_date - 1300), (teacher, 'SUICIDE', current_date - 98),
    (aide, 'CHILD-ABUSE', current_date - 90), (maya, 'CHILD-ABUSE', current_date - 110), (maya, 'TITLE-IX', current_date - 110), (maya, 'CYBER', current_date - 160),
    (sec, 'CHILD-ABUSE', current_date - 80), (sec, 'CYBER', current_date - 40)) x(person, req, on_)
  where not exists (select 1 from training_records r where r.person = x.person and r.requirement = x.req);

  -- Absences and sub jobs. The trigger posts the jobs and offers them to subs (demo districts log messages but never send).
  if not exists (select 1 from sub_jobs where org_id = t) then
    -- Past: Jordan Patel, out on several Mondays and Fridays (a pattern the principal sees), each covered
    for i in 1..4 loop
      d := current_date - (i * 14);
      while extract(isodow from d) not in (1, 5) loop d := d - 1; end loop;
      insert into absences (person, leave_type, starts, ends, status, workdays, calendar_days, charged, unpaid_days, requested_by, requested_at, decided_by, decided_at,
        needs_sub, portion, campus, org_id)
      values (jordan, 'LSL', d, d, 'Approved', 1, 1, '{"LSL": 1}', 0, jordan, d - 3, maya, d - 2, true, 'Full day', rbe, t) returning id into aid;
      select id into jid from sub_jobs where absence = aid;
      if jid is not null then perform _sub_take(jid, subs[1 + (i % 3)], 'Office'); end if;
    end loop;
    -- Past: the demo teacher's own absence, covered by a favorite
    d := current_date - 9; while extract(isodow from d) > 5 loop d := d - 1; end loop;
    insert into absences (person, leave_type, starts, ends, status, workdays, calendar_days, charged, unpaid_days, requested_by, requested_at, decided_by, decided_at,
      needs_sub, sub_notes, portion, campus, org_id)
    values (teacher, 'STPB', d, d, 'Approved', 1, 1, '{"STPB": 1}', 0, teacher, d - 5, maya, d - 4, true, 'Plans are on the desk in the blue folder.', 'Full day', rbe, t) returning id into aid;
    select id into jid from sub_jobs where absence = aid;
    if jid is not null then perform _sub_take(jid, subs[1], 'Office'); end if;
    -- Next weekday: Jordan is out sick, already covered
    insert into absences (person, leave_type, starts, ends, status, workdays, calendar_days, charged, unpaid_days, requested_by, requested_at, decided_by, decided_at,
      needs_sub, sub_notes, portion, campus, org_id)
    values (jordan, 'LSL', wd[1], wd[1], 'Approved', 1, 1, '{"LSL": 1}', 0, jordan, now() - interval '1 day', maya, now() - interval '20 hours', true,
      'Math block 8:00-9:30, then reading groups. Lunch duty at 11:15.', 'Full day', rbe, t) returning id into aid;
    select id into jid from sub_jobs where absence = aid;
    if jid is not null then perform _sub_take(jid, subs[2], 'Office'); end if;
    -- Next weekday: Rosa Mendez (custodian) is out; a custodian sub is needed
    insert into absences (person, leave_type, starts, ends, status, workdays, calendar_days, charged, unpaid_days, requested_by, requested_at, decided_by, decided_at,
      needs_sub, sub_notes, portion, campus, org_id)
    values (rosa, 'VAC', wd[1], wd[1], 'Approved', 1, 1, '{"VAC": 1}', 0, rosa, now() - interval '3 days', maya, now() - interval '2 days', true,
      'Cafeteria after lunch, then halls B and C. Keys at the front office.', 'Full day', rbe, t);
    -- In two weekdays: Lena Ortiz asks for a morning off; waiting for the principal
    insert into absences (person, leave_type, starts, ends, partial_days, status, workdays, calendar_days, charged, unpaid_days, requested_by, requested_at,
      needs_sub, sub_notes, portion, campus, note, org_id)
    values (lena, 'STPB', wd[2], wd[2], 0.5, 'Requested', 0.5, 1, '{"STPB": 0.5}', 0, lena, now() - interval '2 hours', true,
      'Circle time and centers. The aide knows the routine.', 'Morning', rbe, 'Doctor appointment', t);
    -- Two days for Sam Rivera (special education): needs a sub qualified for special education
    insert into absences (person, leave_type, starts, ends, status, workdays, calendar_days, charged, unpaid_days, requested_by, requested_at, decided_by, decided_at,
      needs_sub, sub_notes, portion, campus, org_id)
    values (sam, 'STPB', wd[3], wd[4], 'Approved', 2, 2, '{"STPB": 2}', 0, sam, now() - interval '1 day', ap, now() - interval '6 hours', true,
      'Schedules and IEP accommodations are in the sub binder. Two students have behavior plans; follow them as written.', 'Full day', rbe, t);
    -- A vacancy: Grade 5 has no teacher yet, so the office posted a week of coverage
    insert into sub_jobs (position, campus, kind, title, starts, ends, notes, reason, absent_person, posted_by, org_id)
    select p.id, rbe, 'Teacher', p.title, wd[1], wd[5], 'Long-term coverage while we hire. Lesson plans from the grade-level team.', 'Vacancy', null, sec, t
      from positions p where p.org_id = t and p.code = 'T-RBE-105'
    returning id into jid;
    if jid is not null then
      update sub_jobs set pay_rate = 110 where id = jid;
      perform _sub_dispatch(jid);
    end if;
    -- The seeded fills went through the office path; show them as subs accepting in the app
    update sub_jobs set assigned_via = 'App' where org_id = t and assigned_via = 'Office';
  end if;

  -- Demo logins for the stack (people who sign in as a demo login need demo = true)
  update people set demo = true where org_id = t and id in (maya, rosa);
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('campus_teacher', 'Employee Stack', 'My day: pay, TRS, payday, leave, absences with a sub, training, certificates, and quick work orders and tech tickets.', teacher, 77, 'campus', 'Teacher', true),
    ('campus_principal', 'Employee Stack', 'Approves absences, sees who is out and sub coverage, spots absence patterns, and manages the campus team''s access.', maya, 78, 'campus', 'Principal', false),
    ('campus_ap', 'Employee Stack', 'Approves absences and fills sub jobs with the office.', ap, 79, 'campus', 'Assistant Principal', false),
    ('campus_secretary', 'Employee Stack', 'The fill board: open jobs, eligible subs with phone numbers, post a job for a vacancy, assign after a call.', sec, 80, 'campus', 'Administrative Assistant', false),
    ('campus_attendance', 'Employee Stack', 'Sees who is out today. Student attendance arrives with the SIS sync.', att, 81, 'campus', 'Attendance Clerk', false),
    ('campus_counselor', 'Employee Stack', 'My day and the campus staff list. The discipline and counseling tracker comes next.', couns, 82, 'campus', 'Counselor', false),
    ('campus_custodian', 'Employee Stack', 'An hourly employee: clock in and out, paydays, leave, and a sub when out.', rosa, 83, 'campus', 'Custodian', false),
    ('campus_sub', 'Employee Stack', 'A substitute: the job calendar, availability, one-tap accept, schedule and earnings.', subs[1], 84, 'campus', 'Substitute', false),
    ('campus_chro', 'Employee Stack', 'Every campus: absences, coverage and fill rates.', 'd0000000-0000-0000-0000-00000000000e', 85, 'campus', 'Chief Human Resources Officer', false)
  on conflict (key) do nothing;

  perform set_config('k12.org', '', true);
end $seed$;
