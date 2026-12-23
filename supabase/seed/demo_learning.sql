-- Demo district: Teaching and Learning (migration 0076). Synthetic only; never run in a real district.
-- Run after demo_students.sql. The standards are a SYNTHETIC demo set (framework "Demo standards"), not TEKS text.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  rbe uuid; lms uuid; fhs uuid; yr uuid; sem uuid;
  -- teachers (demo_campus)
  t3 uuid := 'd0000000-0000-0000-0000-000000000012';   -- Demo Teacher, Grade 3 (RBE)
  tk uuid := 'd1000000-0000-0000-0000-000000000005';   -- Kindergarten (RBE)
  tm7 uuid := 'd1000000-0000-0000-0000-000000000007';  -- Math 7 (LMS)
  te6 uuid := 'd1000000-0000-0000-0000-000000000009';  -- English 6 (LMS)
  tbio uuid := 'd1000000-0000-0000-0000-000000000012'; -- Biology (FHS)
  tush uuid := 'd1000000-0000-0000-0000-000000000013'; -- U.S. History (FHS)
  -- students (demo_students)
  s_mia uuid := 'd5000000-0000-0000-0000-000000000001'; s_eli uuid := 'd5000000-0000-0000-0000-000000000002';
  s_nora uuid := 'd5000000-0000-0000-0000-000000000003'; s_jay uuid := 'd5000000-0000-0000-0000-000000000004';
  s_ana uuid := 'd5000000-0000-0000-0000-000000000005'; s_ben uuid := 'd5000000-0000-0000-0000-000000000006';
  c record; a uuid; cls uuid; std uuid[]; d date := current_date; daily uuid; assess uuid; i int;
begin
  perform set_config('k12.org', t::text, true);
  select id into rbe from records where org_id = t and kind = 'location' and name like 'Riverbend Elementary%';
  select id into lms from records where org_id = t and kind = 'location' and name like 'Lakeview Middle%';
  select id into fhs from records where org_id = t and kind = 'location' and name like 'Founders High%';
  insert into org_stacks (org_id, stack_id) values (t, 'learning') on conflict do nothing;
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('learning_teacher', 'Teaching and Learning Stack', 'My classes, the gradebook with TEKS, posting and grading work, and grading alerts.', t3, 90, 'learning', 'Teacher', true),
    ('learning_principal', 'Teaching and Learning Stack', 'Every class at the campus, read-only and logged, and grading timeliness by teacher.', 'd1000000-0000-0000-0000-000000000001', 91, 'learning', 'Principal', false),
    ('learning_cao', 'Teaching and Learning Stack', 'Grading timeliness across campuses, the course catalog and the TEKS.', 'd2000000-0000-0000-0000-000000000030', 92, 'learning', 'Chief Academic Officer', false)
  on conflict (key) do nothing;
  update students set email = lower(first_name || '.' || last_name || '@students.demo.example') where org_id = t and email is null and local_id like 'DEMO-%';
  if exists (select 1 from courses where org_id = t) then perform set_config('k12.org', '', true); return; end if;

  insert into academic_sessions (id, name, kind, starts_on, ends_on, org_id)
  values ('d9000000-0000-0000-0000-000000000001', '2026-27', 'school_year', make_date(extract(year from d - 200)::int, 8, 12), make_date(extract(year from d - 200)::int + 1, 5, 28), t)
  returning id into yr;
  insert into academic_sessions (name, kind, parent, starts_on, ends_on, org_id)
  select 'Six weeks ' || n, 'grading_period', yr, (select starts_on from academic_sessions where id = yr) + (n - 1) * 42,
         (select starts_on from academic_sessions where id = yr) + n * 42 - 1, t from generate_series(1, 6) n;

  -- A synthetic standards set for the demo (not TEKS text)
  insert into standards (framework, code, statement, subject, grade, org_id) values
    ('Demo standards', 'DM3.1', 'Demo: adds and subtracts within 1,000 (synthetic)', 'Mathematics', '3', t),
    ('Demo standards', 'DM3.2', 'Demo: represents fractions on a number line (synthetic)', 'Mathematics', '3', t),
    ('Demo standards', 'DR3.1', 'Demo: retells a story''s key events in order (synthetic)', 'Reading', '3', t),
    ('Demo standards', 'DM7.1', 'Demo: solves proportional relationships (synthetic)', 'Mathematics', '7', t),
    ('Demo standards', 'DM7.2', 'Demo: writes and solves one-variable equations (synthetic)', 'Mathematics', '7', t),
    ('Demo standards', 'DE6.1', 'Demo: supports a claim with text evidence (synthetic)', 'English', '6', t),
    ('Demo standards', 'DB.1', 'Demo: explains how cells carry out life processes (synthetic)', 'Science', 'HS', t),
    ('Demo standards', 'DH.1', 'Demo: explains causes of a historical event (synthetic)', 'Social Studies', 'HS', t);

  insert into courses (code, title, subject, grade_levels, org_id) values
    ('DEMO-MATH3', 'Math, Grade 3', 'Mathematics', '{3}', t), ('DEMO-READ3', 'Reading, Grade 3', 'Reading', '{3}', t),
    ('DEMO-K', 'Kindergarten', 'Self-contained', '{K}', t), ('DEMO-MATH7', 'Math, Grade 7', 'Mathematics', '{7}', t),
    ('DEMO-ENG6', 'English, Grade 6', 'English', '{6}', t), ('DEMO-BIO', 'Biology', 'Science', '{9,10}', t),
    ('DEMO-USH', 'U.S. History', 'Social Studies', '{11}', t);

  for c in select * from (values
      ('DEMO-MATH3', rbe, '01', '1', t3, array[s_mia]::uuid[], array['DM3.1', 'DM3.2']),
      ('DEMO-READ3', rbe, '01', '2', t3, array[s_mia]::uuid[], array['DR3.1']),
      ('DEMO-K', rbe, '01', 'AM', tk, array[s_eli]::uuid[], array[]::text[]),
      ('DEMO-MATH7', lms, '03', '3', tm7, array[s_jay]::uuid[], array['DM7.1', 'DM7.2']),
      ('DEMO-ENG6', lms, '02', '2', te6, array[s_nora]::uuid[], array['DE6.1']),
      ('DEMO-BIO', fhs, '04', '4', tbio, array[s_ben]::uuid[], array['DB.1']),
      ('DEMO-USH', fhs, '01', '1', tush, array[s_ana]::uuid[], array['DH.1'])) x(code, campus, sec, per, teacher, kids, stds) loop
    insert into classes (course, campus, session, section, period, name, org_id)
    select id, c.campus, yr, c.sec, c.per, title || ' (period ' || c.per || ')', t from courses where org_id = t and code = c.code returning id into cls;
    insert into class_staff (class, person, role, starts_on, org_id) values (cls, c.teacher, 'teacher', d - 120, t);
    insert into class_enrollments (class, student, starts_on, org_id) select cls, k, d - 120, t from unnest(c.kids) k;
    insert into grading_categories (class, name, weight, org_id) values (cls, 'Daily work', 40, t) returning id into daily;
    insert into grading_categories (class, name, weight, org_id) values (cls, 'Assessments', 60, t) returning id into assess;
    insert into record_classifications (table_name, record_id, series_number, trigger_dates, source, org_id)
    values ('classes', cls::text, 'SD3325-02', '{}', 'default_map', t) on conflict do nothing;
    std := array(select id from standards where org_id = t and code = any (c.stds) order by code);
    -- A paper quiz from nine days ago, not graded yet: it never counts against the student, and it raises a grading alert
    insert into assignments (class, title, instructions, category, points, due_at, status, standards, created_by, created_at, submission_type, org_id)
    values (cls, 'Paper quiz', 'Demo assignment (synthetic), collected in class.', assess, 30, (d - 9) + time '16:00', 'published', std, c.teacher,
            now() - interval '12 days', 'in_class', t);
    -- Four assignments per class: graded, graded quiz, missing, and one coming up
    for i in 1..4 loop
      insert into assignments (class, title, instructions, category, points, due_at, status, standards, created_by, created_at, org_id)
      values (cls, case i when 1 then 'Practice set 1' when 2 then 'Unit quiz' when 3 then 'Practice set 2' else 'Project check-in' end,
              'Demo assignment (synthetic).', case when i = 2 then assess else daily end, case when i = 2 then 50 else 20 end,
              case i when 1 then d - 20 when 2 then d - 12 when 3 then d - 4 else d + 5 end + time '16:00', 'published', std, c.teacher, now() - interval '30 days', t)
      returning id into a;
      if i in (1, 2) then
        insert into submissions (assignment, student, state, body, attempt, submitted_at, receipt, org_id)
        select a, k, 'returned', 'Demo work (synthetic).', 1, now() - make_interval(days => case i when 1 then 21 else 13 end), repeat('a', 64), t from unnest(c.kids) k;
        insert into grades (assignment, student, score, feedback, standard_levels, graded_by, graded_at, released_at, org_id)
        select a, k, case i when 1 then 17 else 41 end, case i when 1 then 'Good work. Check your regrouping.' else 'Solid. Review problem 4.' end,
               coalesce((select jsonb_object_agg(sid, case i when 1 then 3 else 4 end) from unnest(std) sid), '{}'), c.teacher,
               now() - make_interval(days => case i when 1 then 18 else 10 end), now() - make_interval(days => case i when 1 then 18 else 10 end), t
          from unnest(c.kids) k;
      end if;
      -- Two students turn the upcoming project check-in in early and nobody has marked it yet. This is what a teacher
      -- actually opens the portal to see, and without it every "waiting to be graded" count in the demo reads zero.
      -- It is deliberately the future-dated assignment: nothing here is overdue, so it raises no grading alert and
      -- leaves the missing-work and progress-notice stories alone.
      if i = 4 then
        insert into submissions (assignment, student, state, body, attempt, submitted_at, receipt, org_id)
        select a, k, 'submitted', 'Demo work turned in early (synthetic).', 1, now() - interval '2 days', repeat('b', 64), t
          from unnest(c.kids[1:2]) k;
      end if;
    end loop;
  end loop;
  -- Foundation subjects (TEC §28.002(a)(1)) get three-week progress notices
  update courses set foundation = true where org_id = t and code in ('DEMO-MATH3', 'DEMO-READ3', 'DEMO-MATH7', 'DEMO-ENG6', 'DEMO-BIO', 'DEMO-USH');
  -- Ben is struggling in Biology: below 70, a progress notice sent a week ago and not signed yet, and on the eligibility watch
  update grades g set score = case when a.title = 'Practice set 1' then 10 else 22 end, feedback = 'Let''s meet about the lab write-up.'
    from assignments a join classes k on k.id = a.class join courses co on co.id = k.course
   where g.assignment = a.id and g.student = s_ben and co.code = 'DEMO-BIO' and g.org_id = t;
  insert into progress_notices (notice_no, kind, student, class, campus, as_of, average, snapshot, teacher_comment, status, drafted_by, sent_by, sent_at, org_id)
  select 1, 'unsatisfactory', s_ben, k.id, fhs, d - 7, 46.4,
         jsonb_build_object('class', k.name, 'threshold', 70, 'teacher', 'Hannah Lee (synthetic)', 'missing', jsonb_build_array('Practice set 2'),
           'basis', 'TEC §28.022(a)(3): notice of consistently unsatisfactory performance in a foundation subject, as determined by the district.'),
         'Ben can turn in the lab write-up again by Friday. Tutoring is Tuesdays after school.', 'sent', tbio, tbio, now() - interval '7 days', t
    from classes k join courses co on co.id = k.course where co.code = 'DEMO-BIO' and k.org_id = t;

  -- One accommodation: Jay gets extra time on the upcoming check-in (no reason stored)
  insert into assignment_overrides (assignment, student, extra_minutes, kind, set_by, org_id)
  select x.id, s_jay, 1440, 'accommodation', tm7, t from assignments x join classes k on k.id = x.class join courses co on co.id = k.course
   where co.code = 'DEMO-MATH7' and x.title = 'Project check-in' and x.org_id = t;
  perform set_config('k12.org', '', true);
end $seed$;

-- Phase 4 (0079): the curriculum library. Loads once; safe to run again.
do $lib$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  cao uuid := 'd2000000-0000-0000-0000-000000000030'; maya uuid := 'd1000000-0000-0000-0000-000000000001';
  t3 uuid := 'd0000000-0000-0000-0000-000000000012'; lena uuid := 'd1000000-0000-0000-0000-000000000005';
  sam uuid := 'd1000000-0000-0000-0000-000000000006'; grace uuid := 'd1000000-0000-0000-0000-000000000007';
  hannah uuid := 'd1000000-0000-0000-0000-000000000012';
  s_ben uuid := 'd5000000-0000-0000-0000-000000000006'; g_lopez uuid := 'd6000000-0000-0000-0000-000000000008';
  rbe uuid; fhs uuid; it curriculum_items; x record; base uuid;
begin
  perform set_config('k12.org', t::text, true);
  -- High school standards belong to their course by title (the demo set uses grade "HS")
  update standards set course_title = 'Biology' where org_id = t and code = 'DB.1' and course_title is null;
  update standards set course_title = 'U.S. History' where org_id = t and code = 'DH.1' and course_title is null;
  if not exists (select 1 from courses where org_id = t) or exists (select 1 from curriculum_items where org_id = t) then
    perform set_config('k12.org', '', true); return;
  end if;
  select id into rbe from records where org_id = t and kind = 'location' and name like 'Riverbend Elementary%';
  select id into fhs from records where org_id = t and kind = 'location' and name like 'Founders High%';
  for x in select * from (values
      -- title, kind, course, owner, tier, status, requested, campus, standards, source, sboe, order, visible, approver, summary
      ('Unit 2: Proportional relationships', 'unit', 'DEMO-MATH7', grace, 'district', 'active', null, null, array['DM7.1'], 'adopted', true, 2, true, cao,
       'Ratios, rates and proportional relationships, from the district''s adopted math materials (synthetic).'),
      ('Unit 2 check', 'assessment', 'DEMO-MATH7', grace, 'district', 'active', null, null, array['DM7.1'], 'adopted', true, 3, true, cao,
       'End-of-unit check. Never shown to parents before it is given (TEC §26.006(b)).'),
      ('Unit 3: Cells and life processes', 'unit', 'DEMO-BIO', hannah, 'district', 'active', null, null, array['DB.1'], 'district_developed', false, 3, true, cao,
       'Cell structure and function, with two labs (synthetic).'),
      ('Regrouping with base-ten blocks', 'lesson', 'DEMO-MATH3', t3, 'campus', 'active', null, rbe, array['DM3.1'], 'teacher_developed', false, 1, true, maya,
       'A hands-on lesson on regrouping in addition and subtraction within 1,000 (synthetic).'),
      ('Fraction strips warm-up', 'activity', 'DEMO-MATH3', t3, 'personal', 'active', null, null, array['DM3.2'], 'teacher_developed', false, null, false, null,
       'Five-minute warm-up placing fractions on a number line (synthetic).'),
      ('Story sequencing cards', 'activity', 'DEMO-READ3', lena, 'personal', 'pending', 'campus', rbe, array['DR3.1'], 'teacher_developed', false, 2, false, null,
       'Picture cards for retelling a story''s key events in order (synthetic).')
    ) v(title, kind, course, owner, tier, status, req, campus, stds, source, sboe, ord, vis, approver, summary) loop
    insert into curriculum_items (title, kind, tier, status, requested_tier, owner, campus, course, subject, grade_levels, summary, body, links, standards,
      source, sboe_approved, unit_order, parent_visible, approved_by, approved_at, created_at, updated_at, org_id)
    select x.title, x.kind, x.tier, x.status, x.req, x.owner, x.campus, c.id, c.subject, c.grade_levels, x.summary,
      'Objective, materials, steps and checks for understanding. (Synthetic demo text.)',
      jsonb_build_array(jsonb_build_object('label', 'Open in the district drive', 'url', 'https://drive.demo.example/' || lower(replace(x.title, ' ', '-')))),
      array(select id from standards where org_id = t and code = any (x.stds)), x.source, x.sboe, x.ord, x.vis, x.approver,
      case when x.approver is not null then now() - interval '20 days' end, now() - interval '30 days', now() - interval '20 days', t
      from courses c where c.org_id = t and c.code = x.course
    returning * into it;
    update curriculum_items set root = id, approved_sha256 = case when approved_by is not null then _item_sha(curriculum_items) end where id = it.id;
    insert into curriculum_reviews (item, action, from_tier, to_tier, by_person, at, org_id) values (it.id, 'created', null, 'personal', x.owner, now() - interval '30 days', t);
    if x.tier <> 'personal' or x.status = 'pending' then
      insert into curriculum_reviews (item, action, from_tier, to_tier, by_person, at, org_id)
      values (it.id, 'submitted', 'personal', coalesce(x.req, x.tier), x.owner, now() - interval '25 days', t);
    end if;
    if x.approver is not null then
      insert into curriculum_reviews (item, action, from_tier, to_tier, content_sha256, by_person, at, org_id)
      select it.id, 'approved', 'personal', x.tier, approved_sha256, x.approver, now() - interval '20 days', t from curriculum_items where id = it.id;
    end if;
  end loop;
  -- Sam forked the Campus Shared lesson for his small group
  select id into base from curriculum_items where org_id = t and title = 'Regrouping with base-ten blocks';
  insert into curriculum_items (title, kind, owner, course, subject, grade_levels, summary, body, links, standards, source, unit_order, parent_visible, forked_from, root, org_id)
  select 'Regrouping with base-ten blocks (small group)', kind, sam, course, subject, grade_levels, summary || ' Adapted for a small group.', body, links, standards, source,
         unit_order, false, id, id, t from curriculum_items where id = base returning id into it.id;
  insert into curriculum_reviews (item, action, from_tier, to_tier, note, by_person, at, org_id)
  values (it.id, 'forked', 'campus', 'personal', 'Forked from Regrouping with base-ten blocks', sam, now() - interval '10 days', t);
  -- TEC §21.4045: an agreement waiting for the Demo Teacher's signature
  insert into supplemental_agreements (teacher, scope, courses, description, compensation, starts_on, ends_on, offered_by, offered_at, org_id)
  values (t3, '{initial_lesson_design}', '{DEMO-MATH3}', 'Write the Unit 4 lessons for Math, Grade 3 over winter break.', '$35 an hour, up to 12 hours (synthetic)',
          current_date + 20, current_date + 40, cao, now() - interval '2 days', t);
  -- TEC §26.0061: a parent's request for a review, waiting for the board
  insert into material_review_requests (request_no, source, student, guardian, campus, subject, grade, school_year, reason, created_at, org_id)
  values (1, 'parent', s_ben, g_lopez, fhs, 'Science', '10', 'd9000000-0000-0000-0000-000000000001',
          'I''d like the Biology unit on cells reviewed for rigor.', now() - interval '3 days', t);
  perform set_config('k12.org', '', true);
end $lib$;

-- Phase 5 (0080): connections. Synthetic settings only: no real client ids, keys or tool addresses.
do $conn$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  arch uuid; cos uuid := 'd2000000-0000-0000-0000-000000000030'; t3 uuid := 'd0000000-0000-0000-0000-000000000012';
  s_mia uuid := 'd5000000-0000-0000-0000-000000000001'; v uuid; cls uuid; tool uuid; aid uuid; lid uuid;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from courses where org_id = t) or exists (select 1 from lms_connections where org_id = t) then
    perform set_config('k12.org', '', true); return;
  end if;
  select id into arch from people where org_id = t and level = 6 order by created_at limit 1;
  -- Set up, and off: the demo has no live service behind any of them
  insert into lms_connections (kind, status, config, secret_names, set_by, org_id) values
    ('google_files', 'off', '{"client_id":"demo-client.apps.googleusercontent.example","app_id":"000000000000"}', '{}', arch, t),
    ('microsoft_files', 'off', '{}', '{}', arch, t),
    ('canva', 'off', '{"client_id":"OC-demo"}', '{CANVA_CLIENT_SECRET,TOKEN_ENCRYPTION_KEY}', arch, t),
    ('lti', 'off', '{"issuer":"https://demo.supabase.example/functions/v1/lti"}', '{LTI_PRIVATE_JWK}', arch, t),
    ('claude_mcp', 'off', '{"vendor":"Anthropic","model":"claude"}', '{}', arch, t);
  -- District policy (ai.connectors) and the AI vendor, as if approved through Legal settings
  if not exists (select 1 from ai_vendors where org_id = t and name = 'Anthropic') then
    insert into ai_vendors (name, dpa_reference, district_hosted, zero_retention, trains_on_data, data_residency, notes, recorded_by, org_id)
    values ('Anthropic', 'Demo agreement (synthetic)', false, true, false, 'us', 'Teacher planning only; no student information.', cos, t);
  end if;
  insert into legal_config_versions (version, baseline_version, setting_key, status, effective_date, change_reason, impact, proposed_by, decided_at, org_id)
  select (select coalesce(max(version), 0) from legal_config_versions where org_id = t) + x.n, current_legal_baseline(), k, 'approved', current_date - 30, r, '{}', cos, now() - interval '30 days', t
    from (values (1, 'ai.connectors', 'Approve the LMS connections for curriculum (demo)'), (2, 'ai.approved_vendors', 'Approve Anthropic for teacher planning (demo)')) x(n, k, r)
   where not exists (select 1 from legal_config_versions where org_id = t and setting_key = x.k);
  insert into legal_config_values (version_id, setting_key, value, decision_reference, org_id)
  select c.id, c.setting_key, case c.setting_key
      when 'ai.connectors' then '{"google_files":{"data":["curriculum"]},"microsoft_files":{"data":["curriculum"]},"canva":{"data":["curriculum"]},"lti":{"data":["curriculum","student_pii"]},"claude_mcp":{"data":["curriculum","class_names"]}}'::jsonb
      else '["Anthropic"]'::jsonb end, 'Demo board item (synthetic)', t
    from legal_config_versions c where c.org_id = t and c.setting_key in ('ai.connectors', 'ai.approved_vendors')
     and not exists (select 1 from legal_config_values x where x.version_id = c.id);
  -- One LTI tool, placed in the Demo Teacher's reading class, with a score waiting
  insert into lti_tools (name, vendor, client_id, deployment_id, oidc_login_url, target_link_uri, jwks_url, redirect_uris, scopes, student_launch, dpa_reference, created_by, org_id)
  values ('Fluency Lab (synthetic)', 'Demo vendor', t::text || '.0e000000-0000-0000-0000-000000000001', 'demo-1', 'https://fluency.demo.example/lti/login',
    'https://fluency.demo.example/lti/launch', 'https://fluency.demo.example/.well-known/jwks.json', array['https://fluency.demo.example/lti/launch'],
    '{ags_lineitem,ags_score,nrps}', true, 'Demo agreement (synthetic), TEC §32.153(d)', arch, t) returning id into tool;
  select k.id into cls from classes k join courses co on co.id = k.course where k.org_id = t and co.code = 'DEMO-READ3';
  insert into assignments (class, title, points, due_at, status, submission_type, created_by, instructions, org_id)
  values (cls, 'Fluency check', 20, now() - interval '2 days', 'published', 'none', t3, 'Opens Fluency Lab (synthetic). Scores the tool sends wait for the teacher to accept them.', t)
  returning id into aid;
  insert into lti_links (class, tool, title, assignment, created_by, org_id) values (cls, tool, 'Fluency check', aid, t3, t) returning id into lid;
  insert into lti_scores (link, student, score_given, score_maximum, activity_progress, grading_progress, comment, tool_timestamp, received_at, org_id)
  values (lid, s_mia, 9, 10, 'Completed', 'FullyGraded', 'Read 92 words a minute (synthetic).', now() - interval '1 day', now() - interval '1 day', t);
  -- A Drive file on the Demo Teacher's personal warm-up
  update curriculum_items set links = links || '[{"label":"Fraction strips (Drive)","url":"https://docs.google.com/presentation/d/demo-fraction-strips","provider":"google_files"}]'::jsonb
   where org_id = t and title = 'Fraction strips warm-up';
  perform set_config('k12.org', '', true);
end $conn$;

-- The App's assistant bar (app/me/gemma.js): the open copy of Gemma that runs on the person's own device, as if the
-- district had approved it through Legal settings. It is listed as district hosted because nothing is sent anywhere:
-- the sentence is read on the phone. A newer approved version of ai.approved_vendors that keeps every vendor already
-- approved and adds this one. Runs once: a district whose list already names it is left alone, so it also fills in a
-- demo district that was loaded before this block existed.
do $gemma$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; cos uuid := 'd2000000-0000-0000-0000-000000000030';
  name text := 'Gemma on this device'; cur jsonb; vid uuid; today date;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from people where org_id = t and id = cos) then perform set_config('k12.org', '', true); return; end if;
  if not exists (select 1 from ai_vendors where org_id = t and ai_vendors.name = 'Gemma on this device') then
    insert into ai_vendors (name, dpa_reference, district_hosted, zero_retention, trains_on_data, data_residency, notes, recorded_by, org_id)
    values (name, 'Gemma Terms of Use (open model, no agreement needed: synthetic)', true, true, false, 'us',
            'Runs in the browser on the person''s own device. What they type is never sent to a vendor.', cos, t);
  end if;
  -- The list in force now, and its date. The new version takes the same date (and a higher number, which is what puts
  -- it in force): a sandbox moves every date forward by the same whole weeks, so wherever the earlier approval is in
  -- force, this one is too, however long after seeding the demo is loaded again.
  select v.value, c.effective_date into cur, today from legal_config_values v join legal_config_versions c on c.id = v.version_id
   where c.org_id = t and v.setting_key = 'ai.approved_vendors' and c.status = 'approved' and c.effective_date <= current_date
   order by c.effective_date desc, c.version desc limit 1;
  if today is null then select least(current_date, coalesce(seeded_at::date, current_date)) into today from organizations where id = t; end if;
  if coalesce(cur, '[]'::jsonb) ? name then perform set_config('k12.org', '', true); return; end if;
  insert into legal_config_versions (version, baseline_version, setting_key, status, effective_date, change_reason, impact, proposed_by, decided_at, org_id)
  values ((select coalesce(max(version), 0) + 1 from legal_config_versions where org_id = t), current_legal_baseline(), 'ai.approved_vendors', 'approved',
          today, 'Approve the model that runs on the device for the App''s assistant bar (demo)', '{}', cos, today, t)
  returning id into vid;
  insert into legal_config_values (version_id, setting_key, value, decision_reference, org_id)
  values (vid, 'ai.approved_vendors', coalesce(cur, '[]'::jsonb) || to_jsonb(name), 'Demo board item (synthetic)', t);
  perform set_config('k12.org', '', true);
end $gemma$;

-- The iPhone app's assistant uses the model built into the phone (Apple Intelligence) to understand an ask and to
-- suggest troubleshooting steps. Like Gemma above, nothing leaves the phone, and the server is asked only whether AI
-- may be used (ai_check). A newer approved version of ai.approved_vendors that keeps every vendor already approved
-- and adds this one. Runs once, so it also fills in a demo district that was loaded before this block existed.
do $apple_ai$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; cos uuid := 'd2000000-0000-0000-0000-000000000030';
  name text := 'Apple Intelligence on this device'; cur jsonb; vid uuid; today date;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from people where org_id = t and id = cos) then perform set_config('k12.org', '', true); return; end if;
  if not exists (select 1 from ai_vendors where org_id = t and ai_vendors.name = 'Apple Intelligence on this device') then
    insert into ai_vendors (name, dpa_reference, district_hosted, zero_retention, trains_on_data, data_residency, notes, recorded_by, org_id)
    values (name, 'Apple Foundation Models framework, runs on the iPhone (synthetic)', true, true, false, 'us',
            'Runs on the person''s own iPhone. What they say or type is never sent to a vendor.', cos, t);
  end if;
  -- The list in force now, and its date. The new version takes the same date (and a higher number, which is what puts
  -- it in force): a sandbox moves every date forward by the same whole weeks, so wherever the earlier approval is in
  -- force, this one is too, however long after seeding the demo is loaded again.
  select v.value, c.effective_date into cur, today from legal_config_values v join legal_config_versions c on c.id = v.version_id
   where c.org_id = t and v.setting_key = 'ai.approved_vendors' and c.status = 'approved' and c.effective_date <= current_date
   order by c.effective_date desc, c.version desc limit 1;
  if today is null then select least(current_date, coalesce(seeded_at::date, current_date)) into today from organizations where id = t; end if;
  if coalesce(cur, '[]'::jsonb) ? name then perform set_config('k12.org', '', true); return; end if;
  insert into legal_config_versions (version, baseline_version, setting_key, status, effective_date, change_reason, impact, proposed_by, decided_at, org_id)
  values ((select coalesce(max(version), 0) + 1 from legal_config_versions where org_id = t), current_legal_baseline(), 'ai.approved_vendors', 'approved',
          today, 'Approve the model that runs on the iPhone for the phone app''s assistant (demo)', '{}', cos, today, t)
  returning id into vid;
  insert into legal_config_values (version_id, setting_key, value, decision_reference, org_id)
  values (vid, 'ai.approved_vendors', coalesce(cur, '[]'::jsonb) || to_jsonb(name), 'Demo board item (synthetic)', t);
  perform set_config('k12.org', '', true);
end $apple_ai$;

-- Classmates. Each demo class had one student, which made a gradebook of a single row. This gives every class a
-- roster (the same eleven classmates in both Grade 3 classes, since one teacher has them all day), each with one
-- verified primary caregiver, and grades spread the way a real class's are: most passing, one below 70 in Math 3,
-- a couple with Practice set 2 missing, and nobody graded on the paper quiz (that is the grading-alert story).
-- Synthetic names only. Runs once per class: a class that already has five or more students is left alone, so it
-- also fills in a demo district that was loaded before this block existed.
do $mates$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  sec uuid := 'd2000000-0000-0000-0000-000000000003';
  firsts text[] := array['Ava','Noah','Zoe','Liam','Ivy','Owen','Maya','Luke','Ruby','Finn','Elena','Caleb','Nina','Theo','Lucy','Omar','Tessa','Jude','Clara','Miles',
                         'Sofia','Ezra','Hazel','Leo','Priya','Jonah','Iris','Mateo','Willa','Reid','Amara','Silas','Naomi','Cole','Esme','Tariq','June','Wyatt','Lena','Abel',
                         'Kira','Dean','Opal','Rhys','Talia','Hugo','Mina','Seth','Paige','Idris','Rosa','Grant','Thea','Nico','Vera','Kofi','Daisy','Emmett','Lila','Soren','Anya','Beau','Carys','Dario'];
  lasts text[] := array['Nguyen','Brooks','Alvarez','Kim','Harper','Singh','Morales','Ellis','Tran','Bennett','Okoye','Reyes','Foster','Haddad','Castillo','Wright',
                        'Yamada','Dawson','Mensah','Flores','Schmidt','Pham','Greene','Novak','Santos','Hughes','Ibarra','Walsh','Khan','Meyer','Ortega','Lindqvist'];
  g record; k int; n int := 0; sid uuid; gid uuid; mates uuid[]; grade3 uuid[]; asg record; pct numeric; want int;
begin
  perform set_config('k12.org', t::text, true);
  for g in select c.id as class, co.code, c.campus, s.grade, (select person from class_staff x where x.class = c.id and x.role = 'teacher' limit 1) as teacher,
                  (select count(*) from class_enrollments e where e.class = c.id) as have
             from classes c join courses co on co.id = c.course
             join lateral (select st.grade from class_enrollments e join students st on st.id = e.student where e.class = c.id order by e.starts_on limit 1) s on true
            where c.org_id = t and co.code like 'DEMO-%' order by co.code loop
    n := n + 20;                                         -- each class draws its names from its own stretch of the lists
    continue when g.have >= 5;
    mates := '{}';
    if g.code = 'DEMO-READ3' and grade3 is not null then
      mates := grade3;                                   -- the Grade 3 homeroom: the same children as Math 3
    else
      want := case when g.code = 'DEMO-K' then 9 else 11 end;
      for k in 1..want loop
        sid := ('d5100000-0000-0000-0000-' || lpad((n + k)::text, 12, '0'))::uuid;
        gid := ('d6100000-0000-0000-0000-' || lpad((n + k)::text, 12, '0'))::uuid;
        insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, email, org_id)
        values (sid, 'DEMO-S' || (1000 + n + k), firsts[(n / 20 * 9 + k) % 64 + 1], lasts[(n / 20 * 5 + k * 3) % 32 + 1],
                current_date - make_interval(years => case g.grade when 'K' then 6 else g.grade::int + 6 end, days => 30 + k * 23), g.grade, g.campus,
                lower(firsts[(n / 20 * 9 + k) % 64 + 1] || '.' || lasts[(n / 20 * 5 + k * 3) % 32 + 1] || (n + k) || '@students.demo.example'), t)
        on conflict (id) do nothing;
        insert into guardians (id, full_name, email, phone, address, org_id)
        values (gid, firsts[(n / 20 * 9 + k + 31) % 64 + 1] || ' ' || lasts[(n / 20 * 5 + k * 3) % 32 + 1],
                'family' || (n + k) || '@demo.example', '281-555-' || lpad((1000 + n + k)::text, 4, '0'), (100 + n + k) || ' Demo Street', t)
        on conflict (id) do nothing;
        insert into student_guardians (student, guardian, relationship, identity_verified, verified_by, verified_at, is_primary, pickup, emergency_contact, address_confidential, org_id)
        values (sid, gid, 'parent', true, sec, now() - interval '200 days', true, true, true, false, t)
        on conflict (org_id, student, guardian) do nothing;
        mates := mates || sid;
      end loop;
      if g.code = 'DEMO-MATH3' then grade3 := mates; end if;
    end if;

    insert into class_enrollments (class, student, starts_on, org_id)
    select g.class, m, current_date - 120, t from unnest(mates) m
     where not exists (select 1 from class_enrollments e where e.class = g.class and e.student = m);

    -- Work and grades. The percent each classmate earns is fixed by their place on the roster, so every load is the same.
    for asg in select a.id, a.title, a.points from assignments a where a.class = g.class and a.org_id = t
                and a.title in ('Practice set 1', 'Unit quiz', 'Practice set 2', 'Project check-in') loop
      for k in 1..cardinality(mates) loop
        continue when asg.title = 'Practice set 2' and k in (4, 9);          -- two classmates have it missing
        continue when asg.title = 'Project check-in' and k not in (2, 6, 10); -- three turned the upcoming one in early
        continue when exists (select 1 from submissions s where s.assignment = asg.id and s.student = mates[k]);
        if asg.title = 'Project check-in' then
          insert into submissions (assignment, student, state, body, attempt, submitted_at, receipt, org_id)
          values (asg.id, mates[k], 'submitted', 'Demo work turned in early (synthetic).', 1, now() - interval '1 day', repeat('b', 64), t);
          continue;
        end if;
        pct := case when g.code = 'DEMO-MATH3' and k = 7 then 62
                    else 74 + ((k * 7 + length(asg.title) * 3 + n / 20 * 5) % 25) end;       -- 74 to 98
        insert into submissions (assignment, student, state, body, attempt, submitted_at, receipt, org_id)
        values (asg.id, mates[k], 'returned', 'Demo work (synthetic).', 1,
                now() - make_interval(days => case asg.title when 'Practice set 1' then 21 when 'Unit quiz' then 13 else 5 end), repeat('a', 64), t);
        insert into grades (assignment, student, score, feedback, standard_levels, graded_by, graded_at, released_at, org_id)
        select asg.id, mates[k], round(asg.points * pct / 100 * 2) / 2, null,
               coalesce((select jsonb_object_agg(sid2, case when pct >= 90 then 4 when pct >= 70 then 3 else 2 end) from unnest(a.standards) sid2), '{}'),
               g.teacher, now() - make_interval(days => case asg.title when 'Practice set 1' then 18 when 'Unit quiz' then 10 else 2 end),
               now() - make_interval(days => case asg.title when 'Practice set 1' then 18 when 'Unit quiz' then 10 else 2 end), t
          from assignments a where a.id = asg.id
           and not exists (select 1 from grades x where x.assignment = asg.id and x.student = mates[k]);
      end loop;
    end loop;
  end loop;
  perform set_config('k12.org', '', true);
end $mates$;
