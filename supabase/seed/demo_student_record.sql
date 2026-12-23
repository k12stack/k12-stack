-- Demo district: next year's plan, semesters, a student who may already be here, and a check beside an old system (0404 to 0407).
-- Synthetic only; never run in a real district. Run after demo_sis.sql and demo_learning.sql.
do $do$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; y1 uuid := 'da000000-0000-0000-0000-000000000001'; y2 uuid := 'da000000-0000-0000-0000-000000000002';
  dss uuid := 'd0000000-0000-0000-0000-000000000041'; sec uuid := 'd2000000-0000-0000-0000-000000000003'; ad uuid := 'd0000000-0000-0000-0000-000000000042';
  rbe uuid; mid uuid; fhs uuid; p uuid; fall uuid; spring uuid; k uuid[]; s students;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from year_plans where org_id = t) then return; end if;
  select id into rbe from records where org_id = t and kind = 'location' and name like 'Riverbend Elementary%';
  select id into mid from records where org_id = t and kind = 'location' and name like 'Lakeview Middle%';
  select id into fhs from records where org_id = t and kind = 'location' and name like 'Founders High%';
  insert into people (id, full_name, title, level, email, demo, org_id) values (ad, 'Demo Assistant Director of Student Services', 'Assistant Director of Student Services', 3, 'student.services.ad@demo.k12stack.org', true, t) on conflict (id) do nothing;
  insert into role_assignments (person_id, department_id, role, supervisor, org_id) select ad, 'student_services', 'Assistant Director', dss, t where not exists (select 1 from role_assignments where org_id = t and person_id = ad);

  -- Where grades go when a campus stops teaching them. Eighth grade is left for the visitor to decide.
  insert into campus_feeders (campus, grade, to_campus, set_by, org_id) values (rbe, '4', rbe, ad, t), (rbe, '6', mid, ad, t), (mid, '9', fhs, ad, t) on conflict do nothing;
  insert into year_plans (id, year, from_year, made_by, made_at, org_id) values ('da100000-0000-0000-0000-000000000001', y2, y1, ad, now() - interval '2 days', t) returning id into p;
  perform _fill_year_plan(p);
  k := array(select id from students where org_id = t and campus = rbe and status = 'enrolled' and grade = '3' order by last_name, first_name);
  update year_moves set action = 'same_grade', to_grade = from_grade, to_campus = rbe, by_hand = true, reason = 'Decided with the family at the May conference (demo).', set_by = sec, set_at = now() - interval '1 day' where plan = p and student = k[2];
  update year_moves set action = 'leaving', to_grade = null, to_campus = null, by_hand = true, reason = 'The family is moving in June (demo).', set_by = sec, set_at = now() - interval '1 day' where plan = p and student = k[5];

  -- Two semesters next year, with a half-year class in each sharing a period, a teacher and a room
  insert into school_terms (id, year, seq, name, starts_on, ends_on, org_id)
    select v.id::uuid, y.id, v.seq, v.name, case v.seq when 1 then y.starts_on else y.starts_on + 145 end, case v.seq when 1 then y.starts_on + 128 else y.ends_on end, t
      from school_years y, (values ('da200000-0000-0000-0000-000000000001', 1, 'Fall'), ('da200000-0000-0000-0000-000000000002', 2, 'Spring')) v(id, seq, name) where y.id = y2;
  fall := 'da200000-0000-0000-0000-000000000001'; spring := 'da200000-0000-0000-0000-000000000002';
  insert into courses (code, title, subject, grade_levels, credit, org_id) values ('DEMO-HLTH', 'Health', 'Health', '{9,10}', 0.5, t), ('DEMO-SPCH', 'Speech', 'Speech', '{9,10}', 0.5, t) on conflict do nothing;
  insert into schedule_sections (year, campus, course, section, period, teacher, room, seats, term, org_id)
    select y2, fhs, c.id, '01', '5', (select teacher from schedule_sections where org_id = t and campus = fhs and teacher is not null order by period, section limit 1), 'Room 110', 14, case c.code when 'DEMO-HLTH' then fall else spring end, t
      from courses c where c.org_id = t and c.code in ('DEMO-HLTH', 'DEMO-SPCH');

  -- A student who left last month, and a registration that looks a lot like them
  insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, status, withdrawn_on, org_id)
    values ('d5000000-0000-0000-0000-0000000000f1', 'S-0999', 'Jose', 'Delacruz', current_date - interval '11 years 40 days', '5', rbe, 'withdrawn', current_date - 60, t) on conflict do nothing;
  -- Someone entered a student twice last spring, a year off on the birth date
  select x.* into s from students x where x.org_id = t and x.campus = rbe and x.status = 'enrolled' and x.grade = '3' order by last_name, first_name limit 1;
  insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, status, withdrawn_on, org_id)
    values ('d5000000-0000-0000-0000-0000000000f2', 'S-0998', s.first_name, s.last_name, s.birth_date + interval '1 year', '2', rbe, 'withdrawn', current_date - 220, t) on conflict do nothing;
  insert into registrations (id, year, kind, status, first_name, last_name, birth_date, grade, campus, prior_school, adult_name, adult_email, relationship, submitted_at, created_by, org_id)
    values ('d5100000-0000-0000-0000-0000000000f1', y1, 'new', 'Submitted', 'José', 'De La Cruz', current_date - interval '11 years 40 days', '6', mid, 'A school in the next county', 'Demo Parent of José', 'parent.jose@demo.k12stack.org', 'parent', now() - interval '3 hours', ad, t) on conflict do nothing;
  insert into registration_documents (registration, requirement, org_id) select 'd5100000-0000-0000-0000-0000000000f1', q.id, t from registration_requirements q where q.org_id = t and q.applies_to in ('all', 'new') on conflict do nothing;

  -- Three checks beside the old system, getting better each week
  insert into old_system_checks (filename, rows_, same_, different, not_here, not_there, fields, person, at, org_id) values
    ('old-system-students.csv', 71, 52, 15, 4, 3, '{"Grade": 6, "Campus": 5, "Last name": 3, "Credits earned": 4}', ad, now() - interval '15 days', t),
    ('old-system-students.csv', 70, 63, 6, 1, 1, '{"Credits earned": 4, "Last name": 2}', ad, now() - interval '8 days', t),
    ('old-system-students.csv', 70, 69, 1, 0, 0, '{"Credits earned": 1}', dss, now() - interval '1 day', t);
end $do$;
