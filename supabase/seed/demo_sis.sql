-- Demo district: the SIS (work order 2026-12-04). Synthetic only; never run in a real district.
-- Run after demo_students.sql and demo_learning.sql. Each phase of the wave adds its own block below.

-- The demo needs an encryption key to show highly restricted fields. Where there is a vault (Supabase) the key is a
-- vault secret; on a plain local database it is a random database setting. Either way it is made here, never written here.
do $key$
declare k text;
begin
  begin execute 'select decrypted_secret from vault.decrypted_secrets where name = ''k12_sis_key'' limit 1' into k; exception when others then k := null; end;
  if k is null then
    begin execute 'select vault.create_secret(encode(extensions.gen_random_bytes(32), ''hex''), ''k12_sis_key'', ''K12 Stack: student field encryption (demo)'')';
    exception when others then
      k := coalesce(nullif(current_setting('k12.sis_key', true), ''), encode(extensions.gen_random_bytes(32), 'hex'));
      execute format('alter database %I set k12.sis_key = %L', current_database(), k);
      perform set_config('k12.sis_key', k, false);
    end;
  end if;
end $key$;

-- ---------------------------------------------------------------- phase 0: safeguards
do $p0$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  maya uuid := 'd1000000-0000-0000-0000-000000000001';   -- Riverbend principal
  sec uuid := 'd2000000-0000-0000-0000-000000000003';    -- Riverbend administrative assistant
  dss uuid := 'd0000000-0000-0000-0000-000000000041';
  s_mia uuid := 'd5000000-0000-0000-0000-000000000001';
  rbe uuid; kids uuid[];
begin
  perform set_config('k12.org', t::text, true);
  select id into rbe from records where org_id = t and kind = 'location' and name like 'Riverbend Elementary%';
  insert into people (id, full_name, title, level, email, demo, org_id)
    values (dss, 'Demo Director of Student Services', 'Director of Student Services', 3, 'student.services@demo.k12stack.org', true, t)
    on conflict (id) do nothing;
  insert into role_assignments (person_id, department_id, role, supervisor, org_id)
    select dss, 'student_services', 'Director', (select head_person from org_units where org_id = t and id = 'student_services'), t
     where not exists (select 1 from role_assignments where org_id = t and person_id = dss);
  update org_units set head_person = dss where org_id = t and id = 'student_services';
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('student_records_principal', 'Student Records Stack', 'A principal''s view: attendance, discipline, schedules and special programs at one campus.', maya, 88, 'student_records', 'Principal', false),
    ('student_records_director', 'Student Records Stack', 'Student Services: data protection, exports waiting for a second person, the access log and district-wide reports.', dss, 89, 'student_records', 'Director of Student Services', false)
  on conflict (key) do nothing;

  if not exists (select 1 from sis_exports where org_id = t) then
    select array_agg(id) into kids from students where org_id = t and campus = rbe and status = 'enrolled';
    insert into sis_exports (id, kind, purpose, destination, classes, campus, row_count, status, requested_by, requested_at, org_id) values
      ('d9000000-0000-0000-0000-000000000001', 'contacts', 'Call list for the grade 3 field trip on Friday', 'Printed for the trip lead', '{directory,education,restricted}', rbe, cardinality(kids), 'Waiting', sec, now() - interval '2 hours', t),
      ('d9000000-0000-0000-0000-000000000002', 'roster', 'Sign-in sheet for family night', 'Printed', '{directory,education}', rbe, 8, 'Downloaded', sec, now() - interval '3 days', t);
    insert into sis_export_students (export, student, org_id) select 'd9000000-0000-0000-0000-000000000001', unnest(kids), t;
    insert into sis_export_students (export, student, org_id) select 'd9000000-0000-0000-0000-000000000002', unnest(kids[1:8]), t;
    insert into sensitive_access_log (person, student, action, field, reason, at, org_id) values
      (sec, s_mia, 'reveal', 'guardians.phone', 'Calling home about early pickup', now() - interval '1 day', t),
      (maya, s_mia, 'reveal', 'students.birth_date', 'Checking age for a program', now() - interval '4 days', t);
  end if;
end $p0$;

-- ---------------------------------------------------------------- phase 1: school year, enrollment, registration
do $p1$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  sec uuid := 'd2000000-0000-0000-0000-000000000003'; dss uuid := 'd0000000-0000-0000-0000-000000000041';
  y uuid := 'da000000-0000-0000-0000-000000000001'; y2 uuid := 'da000000-0000-0000-0000-000000000002';
  rbe uuid; ys date; ye date; s_ben uuid := 'd5000000-0000-0000-0000-000000000006'; s_nora uuid := 'd5000000-0000-0000-0000-000000000003';
  r1 uuid := 'db000000-0000-0000-0000-000000000001'; r2 uuid := 'db000000-0000-0000-0000-000000000002';
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from school_years where org_id = t) then return; end if;
  select id into rbe from records where org_id = t and kind = 'location' and name like 'Riverbend Elementary%';
  -- the school year runs from mid-August to late May around today
  ys := make_date(extract(year from current_date - 225)::int, 8, 13); ye := make_date(extract(year from ys)::int + 1, 5, 27);
  insert into school_years (id, name, starts_on, ends_on, status, org_id) values
    (y, extract(year from ys)::int || '-' || right((extract(year from ys)::int + 1)::text, 2), ys, ye, 'Current', t),
    (y2, (extract(year from ys)::int + 1) || '-' || right((extract(year from ys)::int + 2)::text, 2), ys + 364, ye + 364, 'Planning', t);
  insert into school_days (year, day, kind, note, org_id)
    select y, d::date, case when to_char(d, 'MM-DD') between '11-23' and '11-27' or to_char(d, 'MM-DD') between '12-21' and '12-31' or to_char(d, 'MM-DD') between '01-01' and '01-02'
                              or to_char(d, 'MM-DD') between '03-15' and '03-19' then 'holiday' else 'instruction' end,
           case when to_char(d, 'MM-DD') between '11-23' and '11-27' then 'Fall break' when to_char(d, 'MM-DD') between '12-21' and '12-31' or to_char(d, 'MM-DD') between '01-01' and '01-02' then 'Winter break'
                when to_char(d, 'MM-DD') between '03-15' and '03-19' then 'Spring break' end, t
      from generate_series(ys, ye, interval '1 day') d where extract(isodow from d) < 6;
  insert into enrollment_codes (kind, code, label, org_id) values ('entry', 'E1', 'New to the district', t), ('entry', 'E2', 'Returning', t),
    ('exit', 'X1', 'Moved to another Texas district', t), ('exit', 'X2', 'Moved out of state', t), ('exit', 'X3', 'Graduated', t);
  insert into enrollments (student, year, campus, grade, entered_on, entry_code, created_by, org_id)
    select s.id, y, s.campus, s.grade, case when s.id = s_nora then current_date - 12 else ys end, case when s.id = s_nora then 'E1' else 'E2' end, sec, t
      from students s where s.org_id = t and s.status = 'enrolled' and s.campus is not null;
  insert into registration_requirements (key, label, required, applies_to, basis, org_id) values
    ('residency', 'Proof of residency', true, 'all', 'Demo entry. The district cites its own policy here.', t),
    ('birth', 'Birth certificate or other proof of identity', true, 'new', 'Demo entry. The district cites its own policy here.', t),
    ('immunization', 'Immunization record', true, 'new', 'Demo entry. The district cites its own policy here.', t),
    ('records', 'Records from the previous school', false, 'new', null, t);
  insert into registrations (id, year, kind, status, first_name, last_name, birth_date, grade, campus, prior_school, address, adult_name, adult_email, adult_phone, submitted_at, created_by, org_id) values
    (r1, y, 'new', 'Submitted', 'Theo', 'Marsh', current_date - interval '8 years 2 months', '2', rbe, 'Pine Hollow Elementary (demo)', '48 Heron Way (demo)', 'Dana Marsh (synthetic)', 'dana.marsh@example.org', '512-555-0163', now() - interval '1 day', null, t),
    (r2, y, 'new', 'Draft', 'Ivy', 'Castell', current_date - interval '5 years 6 months', 'K', rbe, null, '7 Juniper Ct (demo)', 'Rosa Castell (synthetic)', 'rosa.castell@example.org', '512-555-0127', null, sec, t);
  insert into registration_documents (registration, requirement, status, org_id)
    select r.id, q.id, case when r.id = r1 and q.key in ('residency', 'birth') then 'Verified' else 'Missing' end, t
      from registrations r cross join registration_requirements q where r.org_id = t and q.org_id = t and q.applies_to in ('all', 'new');
  insert into records_requests (student, direction, other_school, requested_on, due_on, status, created_by, org_id) values
    (s_nora, 'incoming', 'Cedar Valley ISD (demo)', current_date - 12, _add_working_days(current_date - 12, 10), 'Open', sec, t),
    (s_ben, 'outgoing', 'Lone Prairie ISD (demo)', current_date - 3, _add_working_days(current_date - 3, 10), 'Open', sec, t);
end $p1$;

-- ---------------------------------------------------------------- phase 2: attendance
do $p2$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  sec uuid := 'd2000000-0000-0000-0000-000000000003'; att uuid := 'd2000000-0000-0000-0000-000000000004';
  s_mia uuid := 'd5000000-0000-0000-0000-000000000001'; g_mom uuid := 'd6000000-0000-0000-0000-000000000001';
  last_day date; c record; k record; i int := 0;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from attendance_codes where org_id = t) then return; end if;
  insert into attendance_codes (code, label, kind, excused, org_id) values ('A', 'Absent, unexcused', 'absent', false, t), ('E', 'Absent, excused', 'absent', true, t),
    ('T', 'Tardy', 'tardy', false, t), ('F', 'Field trip', 'present', true, t);
  update settings set value = '"2"' where org_id = t and key = 'sis_attendance_official_period';
  update settings set value = '"E"' where org_id = t and key = 'sis_attendance_excused_code';
  select max(day) into last_day from school_days where org_id = t and kind = 'instruction' and day <= current_date;
  -- the last fifteen school days: a scatter of daily absences and tardies entered by the attendance office
  for k in select s.id, row_number() over (order by s.local_id) n from students s where s.org_id = t and s.status = 'enrolled' loop
    insert into attendance (student, day, class, code, source, taken_by, org_id)
      select k.id, d.day, null, case when (k.n + d.rn) % 9 = 0 then 'E' when (k.n * 3 + d.rn) % 11 = 0 then 'A' else 'T' end, 'office', att, t
        from (select day, row_number() over (order by day desc) rn from school_days where org_id = t and kind = 'instruction' and campus is null and day < last_day order by day desc limit 15) d
       where (k.n + d.rn) % 9 = 0 or (k.n * 3 + d.rn) % 11 = 0 or (k.n * 5 + d.rn * 2) % 23 = 0
    on conflict do nothing;
  end loop;
  -- one student the watch list should catch
  insert into attendance (student, day, class, code, source, taken_by, org_id)
    select (select id from students where org_id = t and local_id = 'DEMO-S0202'), day, null, 'A', 'office', att, t
      from (select day from school_days where org_id = t and kind = 'instruction' and campus is null and day < last_day order by day desc limit 4) d on conflict do nothing;
  -- the latest school day: most rolls are in, a few are not
  for c in select cl.id, cl.campus from classes cl where cl.org_id = t and cl.status = 'active' order by cl.name loop
    i := i + 1;
    if i % 4 <> 0 then
      insert into attendance_rolls (class, day, taken_by, taken_at, org_id)
        values (c.id, last_day, (select person from class_staff where class = c.id and role = 'teacher' limit 1), last_day + time '08:20', t) on conflict do nothing;
      insert into attendance (student, day, class, code, source, org_id)
        select e.student, last_day, c.id, case when row_number() over (order by e.student) = 2 then 'A' else 'T' end, 'teacher', t
          from class_enrollments e where e.class = c.id and e.org_id = t order by e.student limit (i % 3) on conflict do nothing;
    end if;
  end loop;
  insert into absence_notes (student, guardian, day_from, day_to, reason, org_id) values (s_mia, g_mom, last_day, last_day, 'Dentist appointment in the morning (demo)', t);
  insert into attendance_changes (student, day, old_code, new_code, reason, changed_by, changed_at, org_id)
    values (s_mia, last_day - 7, 'A', 'E', 'Doctor''s note brought in', att, now() - interval '5 days', t);
end $p2$;

-- A demo login for the seed itself: later blocks call the real server functions as the Director of Student Services.
insert into auth.users (id) values ('ee000000-0000-0000-0000-0000000000aa') on conflict do nothing;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000aa';
insert into demo_sessions (auth_user_id, persona) values ('ee000000-0000-0000-0000-0000000000aa', 'student_records_director');

-- ---------------------------------------------------------------- phase 3: next year's schedule at the high school (a draft)
do $p3$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; y2 uuid := 'da000000-0000-0000-0000-000000000002';
  fhs uuid; r jsonb; c record; tch uuid[]; i int := 0;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from schedule_sections where org_id = t) then return; end if;
  perform set_config('request.jwt.claims', '{"sub":"ee000000-0000-0000-0000-0000000000aa"}', true);
  perform set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-0000000000aa', true);
  select id into fhs from records where org_id = t and kind = 'location' and name like 'Founders High%';
  insert into courses (code, title, subject, grade_levels, credit, org_id) values
    ('DEMO-ALG2', 'Algebra II', 'Mathematics', '{10,11}', 1, t), ('DEMO-CHEM', 'Chemistry', 'Science', '{10,11}', 1, t),
    ('DEMO-ENG3', 'English III', 'English', '{11}', 1, t), ('DEMO-ART1', 'Art I', 'Fine Arts', '{9,10,11,12}', 1, t), ('DEMO-SPAN2', 'Spanish II', 'Languages', '{10,11}', 1, t)
  on conflict do nothing;
  select array_agg(a.person_id order by a.person_id) into tch from role_assignments a join org_units u on u.id = a.department_id and u.org_id = t
   where a.org_id = t and a.role = 'Teacher' and u.location = fhs;
  -- every grade 10 student asks for four courses; Art I is everyone's second choice and has one small section
  insert into course_requests (student, year, course, priority, alternate, org_id)
    select s.id, y2, k.id, v.p, v.alt, t from students s
      join (values ('DEMO-ALG2', 1, false), ('DEMO-ART1', 2, false), ('DEMO-CHEM', 3, false), ('DEMO-ENG3', 4, false), ('DEMO-SPAN2', 5, true)) v(code, p, alt) on true
      join courses k on k.org_id = t and k.code = v.code
     where s.org_id = t and s.campus = fhs and s.status = 'enrolled' and s.grade = '10';
  for c in select * from (values ('DEMO-ALG2', '01', '1', 8), ('DEMO-ALG2', '02', '2', 8), ('DEMO-CHEM', '01', '2', 8), ('DEMO-CHEM', '02', '3', 8),
                                 ('DEMO-ENG3', '01', '4', 14), ('DEMO-ART1', '01', '1', 6), ('DEMO-SPAN2', '01', '3', 10)) v(code, sec, per, seats) loop
    i := i + 1;
    r := save_schedule_section(y2, fhs, (select id from courses where org_id = t and code = c.code), c.sec, c.per,
           case when coalesce(cardinality(tch), 0) > 0 and c.code <> 'DEMO-SPAN2' then tch[1 + (i % cardinality(tch))] end, 'Room ' || (100 + i), c.seats);
  end loop;
  r := run_scheduler(y2, fhs);
end $p3$;
