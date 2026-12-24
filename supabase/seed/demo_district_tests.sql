-- Demo district: one district test and one master course (0594, 0595). A made-up fall math check given to Grade 3 at two
-- campuses, taken and mostly marked, with a second test still being written; and a made-up master course that both classes
-- follow, where Demo Teacher rewrote one page. Cypress Creek gets a teacher, a class and eight made-up students for it.
-- Synthetic only; never run in a real district. Run last: it adds a class to a campus other parts of the demo
-- count. Safe to run again.
insert into auth.users (id) values ('ee000000-0000-0000-0000-0000000000ad') on conflict do nothing;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ad';
insert into demo_sessions (auth_user_id, persona) values ('ee000000-0000-0000-0000-0000000000ad', 'learning_cao');
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; wren uuid := 'd2000000-0000-0000-0000-0000000000a1'; t3 uuid := 'd0000000-0000-0000-0000-000000000012';
  cce uuid; co uuid; ses uuid; m3 uuid; c2 uuid; kid uuid; r jsonb; s1 uuid; s2 uuid; items jsonb; tid uuid; quiz uuid; cls uuid; cp record; k record; a uuid; i int; m uuid; u uuid; it uuid;
  names text[] := array['Nora Whitfield', 'Omar Haddad', 'Priya Lund', 'Quinn Barros', 'Rosa Ferrell', 'Sam Okafor', 'Tess Navarro', 'Uri Kaplan'];
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from district_tests where org_id = t) then perform set_config('k12.org', '', true); return; end if;
  select id into co from courses where org_id = t and code = 'DEMO-MATH3';
  select k3.id, k3.session into m3, ses from classes k3 where k3.course = co and k3.status = 'active' order by k3.name limit 1;
  select id into cce from records where org_id = t and kind = 'location' and key = 'CCE';
  if m3 is null or cce is null then perform set_config('k12.org', '', true); return; end if;

  -- Cypress Creek's Grade 3 math class
  insert into org_units (id, name, kind, reports_to, location, org_id) values ('campus_cce', 'Cypress Creek Elementary', 'campus', 'cao', cce, t) on conflict do nothing;
  insert into people (id, full_name, title, level, active, email, demo, org_id) values (wren, 'Wren Castellano (synthetic)', 'Teacher, Grade 3', 2, true, 'wren.castellano@demo.example', true, t) on conflict (id) do nothing;
  insert into role_assignments (person_id, department_id, role, starts, org_id) select wren, 'campus_cce', 'Teacher', current_date - 200, t where not exists (select 1 from role_assignments where person_id = wren);
  insert into classes (course, campus, session, section, period, name, org_id) values (co, cce, ses, '01', '2', 'Math, Grade 3 (period 2) (demo)', t) returning id into c2;
  insert into grading_categories (class, name, weight) values (c2, 'Daily work', 40), (c2, 'Assessments', 60);
  insert into class_staff (class, person, role, starts_on, org_id) values (c2, wren, 'teacher', current_date - 120, t);
  for i in 1 .. 8 loop
    insert into students (local_id, first_name, last_name, birth_date, grade, campus, org_id) values ('DEMO-S09' || lpad(i::text, 2, '0'), split_part(names[i], ' ', 1), split_part(names[i], ' ', 2), current_date - (9 * 365 + i * 20), '3', cce, t) returning id into kid;
    insert into class_enrollments (class, student, starts_on, org_id) values (c2, kid, current_date - 120, t);
  end loop;

  perform set_config('request.jwt.claims', '{"sub":"ee000000-0000-0000-0000-0000000000ad"}', true);
  perform set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-0000000000ad', true);
  select id into s1 from standards where org_id = t and active and grade = '3' and statement ilike '%fraction%' order by code limit 1;
  select id into s2 from standards where org_id = t and active and grade = '3' and statement ilike '%adds and subtracts%' order by code limit 1;
  s1 := coalesce(s1, (select id from standards where org_id = t and active order by code limit 1)); s2 := coalesce(s2, s1);

  -- The test: written, given to both campuses, taken, and closed
  r := create_district_test('Fall math check, Grade 3 (demo)', co); tid := (r ->> 'id')::uuid; quiz := (r ->> 'quiz')::uuid; if tid is null then raise exception 'demo district test: %', r; end if;
  select class into cls from assignments where id = quiz;
  items := jsonb_build_array(
    jsonb_build_object('id', 'q1', 'kind', 'choice', 'prompt', 'Which fraction names the same amount as 1/2?', 'points', 1, 'choices', '[{"id":"a","text":"1/3"},{"id":"b","text":"2/4"},{"id":"c","text":"2/3"},{"id":"d","text":"1/4"}]'::jsonb, 'answer', 'b', 'feedback', 'Two of four equal parts is half.', 'standards', jsonb_build_array(s1)),
    jsonb_build_object('id', 'q2', 'kind', 'choice', 'prompt', 'Which is greater?', 'points', 1, 'choices', '[{"id":"a","text":"3/8"},{"id":"b","text":"5/8"},{"id":"c","text":"They are the same"}]'::jsonb, 'answer', 'b', 'feedback', 'Same size parts, and more of them.', 'standards', jsonb_build_array(s1)),
    jsonb_build_object('id', 'q3', 'kind', 'number', 'prompt', 'What is 356 + 278?', 'points', 1, 'answer', '{"value":"634","within":"0"}'::jsonb, 'standards', jsonb_build_array(s2)),
    jsonb_build_object('id', 'q4', 'kind', 'true_false', 'prompt', '500 - 125 is 385.', 'points', 1, 'answer', false, 'feedback', 'It is 375.', 'standards', jsonb_build_array(s2)),
    jsonb_build_object('id', 'q5', 'kind', 'essay', 'prompt', 'Mara cut a ribbon in 4 equal parts and used 3. What fraction is left? Tell how you know.', 'points', 2, 'feedback', '1 point for one fourth, 1 point for the reason.', 'standards', jsonb_build_array(s1)));
  r := save_quiz(cls, 'Fall math check, Grade 3 (demo)', items, '{"minutes": 40, "attempts": 1, "show": "answers", "code": "maple"}', 'Work by yourself. Show what you know.', null, null, null, false, quiz); if not (r ->> 'allowed')::boolean then raise exception 'demo questions: %', r; end if;
  r := save_district_test_days(tid, current_date - 9, '08:00', current_date + 1, '15:30'); if not (r ->> 'allowed')::boolean then raise exception 'demo days: %', r; end if;
  r := give_district_test(tid); if (r ->> 'given')::int is distinct from 2 then raise exception 'demo give: %', r; end if;
  i := 0;
  for k in select c.assignment, e.student, c.class, row_number() over (partition by c.class order by s.last_name, s.first_name) n, count(*) over (partition by c.class) all_
             from district_test_copies c join class_enrollments e on e.class = c.class and e.ends_on is null join students s on s.id = e.student where c.test = tid order by c.class = m3 desc, 4 loop
    continue when k.n = k.all_;                 -- one student in each class was out
    i := i + 1;
    insert into quiz_attempts (assignment, student, number, paper, answers, started_at, closes_at)
    values (k.assignment, k.student, 1, (select z.items from quizzes z where z.assignment = k.assignment),
      jsonb_build_object('q1', case when k.n % 4 = 0 then 'c' else 'b' end, 'q2', case when k.n % 5 = 0 then 'a' else 'b' end, 'q3', case when k.n % 3 = 0 then '624' else '634' end, 'q4', k.n % 2 = 0,
        'q5', (array['One fourth. She used 3 of the 4 parts so 1 is left.', '1/4', 'There is 1 left.', 'One fourth is left because 4 take away 3 is 1 and each part is a fourth.'])[1 + k.n % 4]),
      now() - make_interval(days => 6, mins => 30 + i), now() - make_interval(days => 6) + interval '10 minutes') returning id into a;
    perform _attempt_close(a, false);
    if k.n > 2 or k.class <> m3 then            -- two papers in Demo Teacher's class still wait for a mark
      update quiz_attempts set marks = marks || jsonb_build_object('q5', jsonb_build_object('points', (array[2, 1, 1, 2])[1 + k.n % 4], 'by', 'teacher')) where id = a;
      perform _attempt_mark(a); perform _quiz_grade(k.assignment, k.student);
    end if;
    update quiz_attempts set submitted_at = started_at + make_interval(mins => 22 + (k.n % 9)::int) where id = a;
    update submissions set submitted_at = now() - interval '6 days' where assignment = k.assignment and student = k.student;
  end loop;
  r := save_district_test_days(tid, current_date - 9, '08:00', current_date - 3, '15:30'); if not (r ->> 'allowed')::boolean then raise exception 'demo close: %', r; end if;
  -- And one still being written, with something to read in front of its two questions
  r := create_district_test('Winter math check, Grade 3 (demo)', co);
  select class into cls from assignments where id = (r ->> 'quiz')::uuid;
  r := save_quiz(cls, 'Winter math check, Grade 3 (demo)', jsonb_build_array(
    '{"id":"q1","kind":"passage","prompt":"The library had 356 books on its shelves. In the winter book drive, families gave 278 more. Then students took 125 books home to read."}'::jsonb,
    jsonb_build_object('id', 'q2', 'kind', 'number', 'prompt', 'How many books did the library have after the book drive?', 'points', 1, 'answer', '{"value":"634","within":"0"}'::jsonb, 'standards', jsonb_build_array(s2)),
    jsonb_build_object('id', 'q3', 'kind', 'true_false', 'prompt', 'After students took books home, 509 were left.', 'points', 1, 'answer', true, 'feedback', '634 take away 125 is 509.', 'standards', jsonb_build_array(s2))), '{"minutes": 30, "attempts": 1}', null, null, null, null, false, (r ->> 'quiz')::uuid); if not (r ->> 'allowed')::boolean then raise exception 'demo draft test: %', r; end if;

  -- The master course: one unit, sent once, rewritten by one teacher, sent again, and one new page not sent yet
  r := create_master_course('Math, Grade 3: district master (demo)', co); m := (r ->> 'id')::uuid; if m is null then raise exception 'demo master: %', r; end if;
  u := (save_unit(m, 'Unit 6: Telling time', 'To the minute, and how long things take.', true) ->> 'id')::uuid;
  it := (save_class_item(m, 'page', 'Reading a clock to the minute', u, E'The short hand tells the hour. The long hand tells the minutes.\n\n- Count by fives from the 12.\n- Then count on by ones.', p_published => true) ->> 'id')::uuid;
  a := (save_assignment(m, 'My day on a clock', E'Draw four clocks that show four times in your day.\n\nWrite the time under each one.', null, 10, p_standards => array[s2]) ->> 'id')::uuid;
  perform save_class_item(m, 'work', null, u, p_assignment => a);
  a := (save_quiz(m, 'Time check', '[{"id":"q1","kind":"number","prompt":"How many minutes are in one hour?","answer":{"value":"60"}},{"id":"q2","kind":"true_false","prompt":"3:45 is fifteen minutes before 4:00.","answer":true}]', '{"attempts": 2}') ->> 'id')::uuid;
  perform save_class_item(m, 'work', null, u, p_assignment => a);
  r := add_master_followers(m); if (r ->> 'added')::int is distinct from 2 then raise exception 'demo follow: %', r; end if;
  r := send_master_changes(m); if not (r ->> 'allowed')::boolean then raise exception 'demo send: %', r; end if;
  update class_items x set body = body || E'\n\nOur class says: **short hand, short word, hour**.', updated_at = now() from followed_parts p where p.class = m3 and p.kind = 'page' and x.id = p.item;
  r := save_class_item(m, 'page', 'Reading a clock to the minute', u, E'The short hand tells the hour. The long hand tells the minutes.\n\n- Count by fives from the 12.\n- Then count on by ones.\n- Say it two ways: 3:50, and ten minutes to four.', p_published => true, p_id => it);
  if not (r ->> 'allowed')::boolean then raise exception 'demo master change: %', r; end if;
  r := send_master_changes(m); if (r ->> 'sent')::int is distinct from 1 then raise exception 'demo second send: %', r; end if;
  r := save_class_item(m, 'page', 'How long did it take?', u, E'Start at the first time and hop to the next hour. Then count the minutes left.\n\nFrom 2:40 to 3:15 is 20 minutes and 15 minutes. That is 35 minutes.', p_published => true);
  if not (r ->> 'allowed')::boolean then raise exception 'demo master page: %', r; end if;
  perform set_config('k12.org', '', true);
end $seed$;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ad';
delete from auth.users where id = 'ee000000-0000-0000-0000-0000000000ad';
