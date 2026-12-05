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

-- ---------------------------------------------------------------- phase 4: grading periods, posted grades, transcripts
do $p4$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; y uuid := 'da000000-0000-0000-0000-000000000001';
  couns uuid := 'd2000000-0000-0000-0000-000000000002'; ys date; fhs uuid; p1 uuid; p2 uuid; yname text; prev text;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from grading_periods where org_id = t) then return; end if;
  select starts_on, name into ys, yname from school_years where id = y;
  prev := (left(yname, 4)::int - 1) || '-' || right(left(yname, 4), 2);
  select id into fhs from records where org_id = t and kind = 'location' and name like 'Founders High%';
  insert into grading_periods (year, seq, name, starts_on, ends_on, status, org_id)
    select y, n, v.name, ys + (n - 1) * 70, ys + n * 70 - 1, case when ys + n * 70 - 1 < current_date then 'Closed' when ys + (n - 1) * 70 <= current_date then 'Open' else 'Upcoming' end, t
      from (values (1, 'First nine weeks'), (2, 'Second nine weeks'), (3, 'Third nine weeks'), (4, 'Fourth nine weeks')) v(n, name);
  select id into p1 from grading_periods where org_id = t and year = y and seq = 1;
  select id into p2 from grading_periods where org_id = t and year = y and status = 'Open' limit 1;
  -- the closed period: every class posted, from the gradebook's average where there is one
  insert into posted_grades (student, period, course, course_title, class_name, teacher, grade, comment, posted_by, posted_at, org_id)
    select e.student, p1, c.course, k.title, c.name, (select p.full_name from class_staff s join people p on p.id = s.person where s.class = c.id and s.role = 'teacher' limit 1),
           coalesce(round(_class_average(c.id, e.student, false), 0), 62 + (abs(hashtext(e.student::text || c.id::text)) % 37)),
           case when abs(hashtext(e.student::text)) % 5 = 0 then 'Works hard and asks good questions.' end,
           (select person from class_staff s where s.class = c.id and s.role = 'teacher' limit 1), ys + 72, t
      from classes c join courses k on k.id = c.course join class_enrollments e on e.class = c.id where c.org_id = t and c.status = 'active' and c.source_id is null
  on conflict do nothing;
  -- the open period: about half the classes have posted
  if p2 is not null and p2 <> p1 then
    insert into posted_grades (student, period, course, course_title, class_name, teacher, grade, posted_by, org_id)
      select e.student, p2, c.course, k.title, c.name, (select p.full_name from class_staff s join people p on p.id = s.person where s.class = c.id and s.role = 'teacher' limit 1),
             coalesce(round(_class_average(c.id, e.student, false), 0), 60 + (abs(hashtext(e.student::text || c.id::text || 'b')) % 39)),
             (select person from class_staff s where s.class = c.id and s.role = 'teacher' limit 1), t
        from classes c join courses k on k.id = c.course join class_enrollments e on e.class = c.id
       where c.org_id = t and c.status = 'active' and c.source_id is null and abs(hashtext(c.id::text)) % 2 = 0
    on conflict do nothing;
  end if;
  insert into grade_changes (posted_grade, student, old_grade, new_grade, reason, changed_by, changed_at, org_id)
    select g.id, g.student, g.grade - 6, g.grade, 'Teacher regraded the unit test; change form on file', couns, now() - interval '9 days', t
      from posted_grades g where g.org_id = t and g.period = p1 order by g.id limit 1;
  -- last year's final grades for the high school, a district plan, and one transfer credit
  insert into transcript_entries (student, year_name, course_code, course_title, subject, grade, credit_attempted, credit_earned, entered_by, org_id)
    select s.id, prev, v.code, v.title, v.subject, g.grade, 1, case when g.grade >= 70 then 1 else 0 end, couns, t
      from students s cross join (values ('DEMO-ALG1', 'Algebra I', 'Mathematics'), ('DEMO-ENG1', 'English I', 'English'), ('DEMO-WGEO', 'World Geography', 'Social Studies'), ('DEMO-IPC', 'Integrated Physics and Chemistry', 'Science')) v(code, title, subject)
      cross join lateral (select 64 + (abs(hashtext(s.id::text || v.code)) % 35) grade) g
     where s.org_id = t and s.campus = fhs and s.status = 'enrolled';
  insert into transcript_entries (student, year_name, course_title, subject, grade, credit_attempted, credit_earned, source, school, entered_by, org_id)
    select s.id, prev, 'Spanish I', 'Languages', 91, 1, 1, 'transfer', 'Cedar Valley ISD (demo)', couns, t from students s where s.org_id = t and s.campus = fhs order by s.local_id limit 1;
  insert into graduation_requirements (plan, subject, credits, basis, org_id) values
    ('Demo district plan', 'English', 4, 'Demo entry. The district enters its plan and cites the rule.', t), ('Demo district plan', 'Mathematics', 4, null, t),
    ('Demo district plan', 'Science', 4, null, t), ('Demo district plan', 'Social Studies', 3, null, t), ('Demo district plan', 'Languages', 2, null, t), ('Demo district plan', 'Fine Arts', 1, null, t);
  insert into student_grad_plans (student, plan, set_by, org_id) select s.id, 'Demo district plan', couns, t from students s where s.org_id = t and s.campus = fhs and s.status = 'enrolled';
end $p4$;

-- ---------------------------------------------------------------- phase 5: discipline (encrypted narratives, written by the real functions' helpers)
do $p5$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  maya uuid := 'd1000000-0000-0000-0000-000000000001'; ap uuid := 'd2000000-0000-0000-0000-000000000001';
  rbe uuid; tch uuid; k uuid[]; i1 uuid := 'dc000000-0000-0000-0000-000000000001'; i2 uuid := 'dc000000-0000-0000-0000-000000000002'; i3 uuid := 'dc000000-0000-0000-0000-000000000003';
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from discipline_codes where org_id = t) then return; end if;
  select id into rbe from records where org_id = t and kind = 'location' and name like 'Riverbend Elementary%';
  select a.person_id into tch from role_assignments a join org_units u on u.id = a.department_id and u.org_id = t where a.org_id = t and a.role = 'Teacher' and u.location = rbe order by a.person_id limit 1;
  select array_agg(id order by local_id) into k from students where org_id = t and campus = rbe and status = 'enrolled';
  insert into discipline_codes (kind, code, label, removal, org_id) values
    ('behavior', 'B01', 'Classroom disruption', false, t), ('behavior', 'B02', 'Fighting', false, t), ('behavior', 'B03', 'Leaving class without permission', false, t),
    ('action', 'A01', 'Conference with the parent', false, t), ('action', 'A02', 'Lunch detention', false, t), ('action', 'A03', 'In-school suspension', true, t), ('action', 'A04', 'Out-of-school suspension', true, t);
  insert into discipline_incidents (id, campus, occurred_at, location, behavior_code, narrative_enc, status, reported_by, created_at, closed_by, closed_at, org_id) values
    (i1, rbe, now() - interval '2 days', 'Cafeteria', 'B02', sis_encrypt('Demo narrative: two students pushed each other in the lunch line. Staff separated them. No one was hurt.'), 'Open', tch, now() - interval '2 days', null, null, t),
    (i2, rbe, now() - interval '9 days', 'Room 14', 'B01', sis_encrypt('Demo narrative: repeated calling out during a test after two reminders.'), 'Closed', tch, now() - interval '9 days', ap, now() - interval '8 days', t),
    (i3, rbe, now() - interval '20 days', 'Hallway', 'B03', sis_encrypt('Demo narrative: left class twice without a pass and was found in the gym.'), 'Closed', tch, now() - interval '20 days', maya, now() - interval '19 days', t);
  insert into discipline_students (incident, student, role, org_id) values (i1, k[3], 'involved', t), (i1, k[4], 'involved', t), (i1, k[5], 'witness', t), (i2, k[3], 'involved', t), (i3, k[3], 'involved', t);
  insert into discipline_actions (incident, student, action_code, starts_on, days, notes_enc, decided_by, decided_at, parent_notified_on, parent_notified_how, org_id) values
    (i1, k[3], 'A03', current_date - 1, 2, sis_encrypt('Demo note: third referral this semester.'), ap, now() - interval '1 day', null, null, t),
    (i2, k[3], 'A03', current_date - 8, 1, null, ap, now() - interval '8 days', current_date - 8, 'Phone call with a parent', t),
    (i3, k[3], 'A03', current_date - 19, 2, null, maya, now() - interval '19 days', current_date - 19, 'Conference at school', t);
  insert into restraint_log (student, campus, occurred_at, minutes, kind, staff, description_enc, parent_notified_on, parent_notified_how, written_notice_on, created_by, org_id) values
    (k[4], rbe, now() - interval '15 days', 2, 'restraint', 'Assistant principal and classroom teacher (demo)', sis_encrypt('Demo description: held by the forearms for about two minutes to stop the student striking a classmate.'), current_date - 15, 'Phone call', current_date - 14, ap, t);
end $p5$;

-- ---------------------------------------------------------------- phase 6: special programs (through the real functions, as the Director of Student Services)
do $p6$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; couns uuid := 'd2000000-0000-0000-0000-000000000002'; dss uuid := 'd0000000-0000-0000-0000-000000000041';
  rbe uuid; k uuid[]; r jsonb; c1 uuid; c2 uuid; c3 uuid; pl uuid;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from program_cases where org_id = t) then return; end if;
  perform set_config('request.jwt.claims', '{"sub":"ee000000-0000-0000-0000-0000000000aa"}', true);
  perform set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-0000000000aa', true);
  select id into rbe from records where org_id = t and kind = 'location' and name like 'Riverbend Elementary%';
  select array_agg(id order by local_id) into k from students where org_id = t and campus = rbe and status = 'enrolled';
  -- the Riverbend counselor is the campus case manager: a named person, not a role
  insert into person_capabilities (person_id, capability, effect, reason, granted_by, org_id)
    values (couns, 'sis.programs.manage', 'grant', 'Case manager and Section 504 coordinator for Riverbend (demo)', dss, t) on conflict do nothing;
  insert into program_deadline_rules (program, from_kind, to_kind, days, day_kind, label, basis, org_id) values
    ('special_education', 'consent_received', 'evaluation_completed', 45, 'school', 'Evaluation report', 'Demo entry. The district enters the timeline and cites the rule.', t),
    ('special_education', 'evaluation_completed', 'eligible', 30, 'calendar', 'Eligibility meeting', 'Demo entry. The district enters the timeline and cites the rule.', t),
    ('section_504', 'referral', 'evaluation_completed', 30, 'calendar', 'Section 504 evaluation', 'Demo entry: a local practice, not a rule in law.', t);
  -- 1: special education, a plan in force
  r := refer_student(k[6], 'special_education', 'Demo referral: reads well below grade level after two rounds of small-group intervention.', 'Classroom teacher');
  select id into c1 from program_cases where org_id = t and student = k[6];
  r := set_case_team(c1, couns, 'case_manager');
  r := add_program_event(c1, 'consent_requested', current_date - 80); r := add_program_event(c1, 'consent_received', current_date - 75, 'Demo note: signed consent on file.');
  r := add_program_event(c1, 'evaluation_completed', current_date - 30); r := add_program_event(c1, 'eligible', current_date - 21);
  r := save_plan(c1, jsonb_build_object('present_levels', 'Demo: reads 42 words per minute on a grade 2 passage; strong listening comprehension.', 'starts_on', current_date - 20, 'ends_on', current_date + 345,
         'meeting_date', current_date - 21, 'meeting_notes', 'Demo: the committee agreed on daily reading intervention and extra time.'));
  pl := (r ->> 'plan')::uuid;
  r := add_plan_item(pl, 'goal', '{"area":"Reading fluency","goal":"Demo: read 80 words per minute on a grade 3 passage with 95% accuracy.","measure":"Weekly timed reading","baseline":"42 words per minute"}');
  r := add_plan_item(pl, 'goal', '{"area":"Decoding","goal":"Demo: decode two-syllable words with vowel teams in 4 of 5 trials.","measure":"Teacher probe every two weeks","baseline":"1 of 5"}');
  r := add_plan_item(pl, 'service', '{"service":"Demo: reading intervention","minutes":30,"frequency":"Daily","provider":"Reading specialist","location":"Resource room"}');
  r := add_plan_item(pl, 'accommodation', '{"text":"Extra time on tests (time and a half)"}');
  r := add_plan_item(pl, 'accommodation', '{"text":"Directions read aloud","applies_to":"Reading and math"}');
  r := add_plan_item(pl, 'signature', '{"name":"Parent (synthetic)","role":"Parent"}'); r := add_plan_item(pl, 'signature', '{"name":"Case manager (synthetic)","role":"Case manager"}');
  r := add_plan_item(pl, 'signature', '{"name":"Campus administrator (synthetic)","role":"Administrator"}');
  r := finalize_plan(pl);
  r := record_goal_progress((select id from plan_goals where plan = pl order by seq limit 1), 'Progressing', 'Demo: 58 words per minute this week.');
  -- 2: special education, evaluation clock running
  r := refer_student(k[7], 'special_education', 'Demo referral: speech is hard for classmates to understand.', 'Parent request');
  select id into c2 from program_cases where org_id = t and student = k[7];
  r := set_case_team(c2, couns, 'case_manager'); r := add_program_event(c2, 'consent_requested', current_date - 14); r := add_program_event(c2, 'consent_received', current_date - 10);
  -- 3: Section 504, just referred, nobody named yet; 4: gifted, referred
  r := refer_student(k[8], 'section_504', 'Demo referral: parent shared a doctor''s letter and asked about classroom supports.', 'Parent request');
  r := refer_student(k[9], 'gifted', 'Demo referral: works two grade levels ahead in math.', 'Classroom teacher');
end $p6$;

delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000aa';

-- A visitor opening Student Records lands as the principal, who sees every SIS screen (the campus office sees about half).
update demo_personas set is_default = false where stack = 'student_records' and key <> 'student_records_principal' and is_default;
update demo_personas set is_default = true where key = 'student_records_principal';
