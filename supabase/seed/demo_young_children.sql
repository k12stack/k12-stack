-- Demo district: one made-up class of young children who sign in with a badge or a picture (0692). A small afternoon group of six
-- made-up kindergartners, three pieces of work for the picture view, and what two of them turned in. The demo is the one place
-- it is on; a real district starts with all of it off, and its counsel decides. Nothing a visitor draws, photographs or says is
-- kept, and their camera is never used without a press. Made up; never run in a real district. Run after
-- demo_everyday_grading.sql. Safe to run again.
insert into auth.users (id) values ('ee000000-0000-0000-0000-0000000000ae') on conflict do nothing;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ae';
insert into demo_sessions (auth_user_id, persona) values ('ee000000-0000-0000-0000-0000000000ae', 'learning_teacher');
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; teacher uuid := 'd0000000-0000-0000-0000-000000000012'; old classes; co uuid; cls uuid; kids uuid[]; r jsonb; apples uuid; animal uuid; quiz uuid; f uuid; k uuid; s uuid; n int := 0;
  files jsonb; at timestamptz := now() - interval '40 minutes'; sha constant text := '5b8a4ead9c62eabb7c63a2a0b5ff9accd9ef2741ebce4714bcfd3bd676c8c1d5';
begin
  perform set_config('k12.org', t::text, true);
  update settings set value = v.value, set_at = least(settings.set_at, now() - interval '45 days') from (values ('lms_picture_sign_in', 'true'::jsonb), ('lms_picture_counsel', '"Made up for the demo: no real counsel, and no real children"'),
      ('lms_picture_from', '"00:00"'), ('lms_picture_until', '"24:00"'), ('lms_picture_school_days', 'false'), ('lms_picture_photo', 'true'), ('lms_picture_voice', 'true')) v(key, value)
   where settings.org_id = t and settings.key = v.key;
  -- Six children of the kindergarten class, in a small group of their own in the afternoon
  select c.* into old from classes c join courses o on o.id = c.course where c.org_id = t and o.code = 'DEMO-K' and c.status = 'active' order by c.name limit 1;
  select array_agg(x.student order by x.last_name, x.first_name) into kids from (select e.student, st.last_name, st.first_name from class_enrollments e join students st on st.id = e.student where e.class = old.id and st.status = 'enrolled' and st.first_name <> 'Eli' order by st.last_name, st.first_name limit 6) x;
  if old.id is null or cardinality(kids) < 6 or exists (select 1 from courses where org_id = t and code = 'DEMO-KSTORY') then perform set_config('k12.org', '', true); return; end if;
  insert into courses (code, title, subject, grade_levels, org_id) values ('DEMO-KSTORY', 'Story and number time, Kindergarten', 'Self-contained', '{K}', t) returning id into co;
  insert into classes (course, campus, session, section, period, name, org_id) values (co, old.campus, old.session, '01', 'PM', 'Story and number time, Kindergarten (demo)', t) returning id into cls;
  insert into class_staff (class, person, role, starts_on, org_id) values (cls, teacher, 'teacher', current_date - 60, t);
  insert into class_enrollments (class, student, starts_on, org_id) select cls, x, current_date - 60, t from unnest(kids) x;

  perform set_config('request.jwt.claims', '{"sub":"ee000000-0000-0000-0000-0000000000ae"}', true);
  perform set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-0000000000ae', true);
  insert into learning_files (class, added_by, name, ext, path, sha256, bytes, sample_url, words) values
    (cls, teacher, 'Five apples.png', 'png', 'demo/kinder/class-five-apples.png', 'fdad107626c97877acf7dd6c116628fe82d960e295a293e589072e4375c24fff', 4105, '/app/samples/class-five-apples.png', 'Five red apples in a row.') returning id into apples;
  -- No due dates, so nothing here is ever late or missing
  r := save_quiz(cls, 'Count the apples', jsonb_build_array(
      jsonb_build_object('kind', 'choice', 'prompt', 'How many apples do you see?', 'points', 1, 'answer', 'b', 'files', jsonb_build_array(jsonb_build_object('id', apples)), 'choices', '[{"id":"a","text":"4"},{"id":"b","text":"5"},{"id":"c","text":"6"}]'::jsonb),
      jsonb_build_object('kind', 'true_false', 'prompt', 'The apples are red.', 'points', 1, 'answer', true)), '{}', 'Look at the apples. Tap your answer.', null, null, null, true);
  quiz := (r ->> 'id')::uuid; if quiz is null then raise exception 'demo apples: %', r; end if;
  r := save_assignment(cls, 'Draw your favorite animal', 'Draw an animal you like. Give it a face.', null, null, null, null, '{}', true);
  animal := (r ->> 'id')::uuid; if animal is null then raise exception 'demo animal: %', r; end if;
  r := save_assignment(cls, 'Tell us about your day', 'Say one thing you did today, or draw it.', null, null, null, null, '{}', true);
  if not (r ->> 'allowed')::boolean then raise exception 'demo day: %', r; end if;
  r := save_picture_class(cls, true, true, false);
  if not (r ->> 'allowed')::boolean then raise exception 'demo picture sign-in: %', r; end if;

  -- Two of them turned a drawing in: ours, not a child's
  foreach k in array kids[1:2] loop
    n := n + 1;
    insert into learning_files (class, assignment, student, name, ext, path, sha256, bytes, sample_url, added_at)
      values (cls, animal, k, 'Drawing.png', 'png', format('demo/kinder/%s/class-child-drawing.png', n), sha, 6300, '/app/samples/class-child-drawing.png', at) returning id into f;
    files := (select jsonb_build_array(_file_json(x)) from learning_files x where x.id = f);
    insert into submissions (assignment, student, state, files, submitted_at, attempt, receipt) values (animal, k, 'submitted', files, at, 1, md5('demo animal') || md5(n::text)) returning id into s;
    insert into submission_versions (submission, assignment, student, attempt, files, submitted_at, receipt) values (s, animal, k, 1, files, at, md5('demo animal') || md5(n::text));
  end loop;
  perform set_config('k12.org', '', true); perform set_config('request.jwt.claims', '', true); perform set_config('request.jwt.claim.sub', '', true);
end $seed$;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ae';
