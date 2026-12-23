-- Demo district: the Grade 3 teacher's class page, work turned in as photos and files, a rubric, a question bank and a
-- quiz that marked itself (0400 to 0403). Synthetic only; never run in a real district. Run after demo_learning.sql and
-- demo_learning_screens.sql. The files are app/samples/class-* (scripts/build-class-samples.py). Safe to run again.
insert into auth.users (id) values ('ee000000-0000-0000-0000-0000000000ab') on conflict do nothing;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ab';
insert into demo_sessions (auth_user_id, persona) values ('ee000000-0000-0000-0000-0000000000ab', 'learning_teacher');
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  t3 uuid := 'd0000000-0000-0000-0000-000000000012';   -- Demo Teacher, Grade 3
  m3 uuid; r3 uuid; s1 uuid; s2 uuid; r jsonb; rub uuid; bank uuid; asg uuid; qz uuid; draft uuid; u1 uuid; u2 uuid; u3 uuid; ws uuid; kids uuid[]; k uuid; f uuid; sid uuid; x record; n int; mat uuid;
  crit jsonb; atts jsonb; items jsonb; ask record;
begin
  perform set_config('k12.org', t::text, true);
  select k2.id into m3 from classes k2 join courses c on c.id = k2.course where k2.org_id = t and c.code = 'DEMO-MATH3' order by k2.name limit 1;
  select k2.id into r3 from classes k2 join courses c on c.id = k2.course where k2.org_id = t and c.code = 'DEMO-READ3' order by k2.name limit 1;
  if m3 is null or exists (select 1 from class_units where org_id = t) then perform set_config('k12.org', '', true); return; end if;
  perform set_config('request.jwt.claims', '{"sub":"ee000000-0000-0000-0000-0000000000ab"}', true);
  perform set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-0000000000ab', true);
  select id into s1 from standards where org_id = t and code = 'DM3.1';
  select id into s2 from standards where org_id = t and code = 'DM3.2';
  select array_agg(e.student order by s.last_name, s.first_name) into kids from class_enrollments e join students s on s.id = e.student where e.class = m3;

  -- The rubric
  crit := jsonb_build_array(
    jsonb_build_object('title', 'Number lines', 'about', 'Each fraction is in the right place', 'standard', s2, 'levels', jsonb_build_array(
      jsonb_build_object('points', 4, 'label', 'Got it', 'about', 'Every fraction is placed by counting equal parts.'), jsonb_build_object('points', 3, 'label', 'Almost', 'about', 'One is off by a part.'),
      jsonb_build_object('points', 2, 'label', 'Getting there', 'about', 'The parts aren''t equal, or are counted wrong.'), jsonb_build_object('points', 1, 'label', 'Not yet', 'about', 'Let''s work on this together.'))),
    jsonb_build_object('title', 'Explaining', 'about', 'Says why, with a picture or an example', 'levels', jsonb_build_array(
      jsonb_build_object('points', 4, 'label', 'Got it', 'about', 'A reason and an example that shows it.'), jsonb_build_object('points', 3, 'label', 'Almost', 'about', 'A reason, no example.'),
      jsonb_build_object('points', 2, 'label', 'Getting there', 'about', 'An answer with part of a reason.'), jsonb_build_object('points', 1, 'label', 'Not yet', 'about', 'An answer only.'))),
    jsonb_build_object('title', 'Neat and complete', 'about', '', 'levels', jsonb_build_array(
      jsonb_build_object('points', 2, 'label', 'Yes'), jsonb_build_object('points', 1, 'label', 'Partly'), jsonb_build_object('points', 0, 'label', 'No'))));
  r := save_rubric('Show your thinking (demo)', crit, true); rub := (r ->> 'id')::uuid;
  if rub is null then raise exception 'demo rubric: %', r; end if;

  -- Work with files: the worksheet attached, six pieces turned in
  r := save_assignment(m3, 'Comparing fractions: show your thinking', E'Do all four on paper, then take a photo of each page.\n\nFor number 4, tell me **why**.', 'Daily work', 20, null, current_date - 1, array[s2], true);
  asg := (r ->> 'id')::uuid; if asg is null then raise exception 'demo work: %', r; end if;
  update assignments set created_at = now() - interval '6 days' where id = asg;
  insert into learning_files (class, added_by, name, ext, path, sha256, bytes, sample_url) values
    (m3, t3, 'Comparing fractions.pdf', 'pdf', 'demo/class-fractions-worksheet.pdf', '3297a090b53c9097dcb255f8965de3a3ca172a09ca411b618b268f160aa61e98', 2052, '/app/samples/class-fractions-worksheet.pdf') returning id into ws;
  r := set_assignment_files(asg, jsonb_build_array(jsonb_build_object('id', ws)), '[]');
  if not (r ->> 'allowed')::boolean then raise exception 'demo worksheet: %', r; end if;
  r := set_assignment_rubric(asg, rub); if not (r ->> 'allowed')::boolean then raise exception 'demo rubric use: %', r; end if;

  for x in select * from (values
      (1, 'explain', 'I used pizza to explain number 4.', 30), (2, 'mixed', null, 28), (3, 'lines', null, 27), (5, 'lines', 'Sorry it is a little crooked.', 26), (8, 'explain', null, 25), (11, 'lines', null, 7), (12, 'typed', 'I typed mine.', 6)) v(kid, what, note, hrs) loop
    k := kids[x.kid]; atts := '[]';
    for ask in select * from (values ('lines', 'Page 1.jpg', 'class-work-number-lines.jpg', '4fdad082f0442d3fb5e1aa2fff4b561845d0786fcb64340cddc120701b418199', 44554),
        ('explain', 'Page 1.jpg', 'class-work-number-lines.jpg', '4fdad082f0442d3fb5e1aa2fff4b561845d0786fcb64340cddc120701b418199', 44554),
        ('explain', 'Page 2.jpg', 'class-work-explain.jpg', '4a438f49764756019c6383fef0e6c6e92631dc4b05f74e58dacb4f44fbf50b68', 53983),
        ('mixed', 'Math homework.jpg', 'class-work-mixed-up.jpg', '9615c6cb5bfd65953124a5ba02fbc77103358409696c0545f5941215bc3acea4', 44952)) f2(what, name, file, sha, bytes) where f2.what = x.what loop
      insert into learning_files (class, assignment, student, name, ext, path, sha256, bytes, sample_url, added_at)
      values (m3, asg, k, ask.name, 'jpg', 'demo/' || x.kid || '/' || ask.file, ask.sha, ask.bytes, '/app/samples/' || ask.file, now() - make_interval(hours => x.hrs)) returning id into f;
      atts := atts || jsonb_build_object('id', f, 'name', ask.name, 'ext', 'jpg', 'bytes', ask.bytes, 'path', 'demo/' || x.kid || '/' || ask.file, 'sha256', ask.sha, 'url', '/app/samples/' || ask.file);
    end loop;
    insert into submissions (assignment, student, state, body, files, note, submitted_at, late, attempt, receipt)
    values (asg, k, 'submitted', case when x.what = 'typed' then E'1. 3/4 goes three jumps from 0.\n2. 5/6 is greater because it is closer to 1.\n3. 1/2 and 2/4 are the same spot.\n4. I do not agree. Fourths are bigger pieces than eighths.' end,
            atts, x.note, now() - make_interval(hours => x.hrs), false, 1, encode(sha256(convert_to('demo' || x.kid, 'UTF8')), 'hex')) returning id into sid;
    insert into submission_versions (submission, assignment, student, attempt, body, files, note, submitted_at, receipt) select id, assignment, student, attempt, body, files, note, submitted_at, receipt from submissions where id = sid;
  end loop;
  -- One scored with the rubric and two comments on it, one sent back to fix, the rest waiting
  perform add_work_comment(asg, kids[1], 'Your pizza example makes this so clear.', (select id from learning_files where assignment = asg and student = kids[1] and name = 'Page 2.jpg'), 1, 0.62, 0.32, true);
  perform add_work_comment(asg, kids[1], 'Nice equal parts.', (select id from learning_files where assignment = asg and student = kids[1] and name = 'Page 1.jpg'), 1, 0.60, 0.19, true);
  r := grade_work(asg, kids[1], null, 'You explained your thinking so another person could follow it. Next time, label 0 and 1 on each line.', '{}', false, false, '{"r101": {"points": 4}, "r102": {"points": 4}, "r103": {"points": 1, "note": "Label 0 and 1"}}');
  if not (r ->> 'allowed')::boolean then raise exception 'demo grade: %', r; end if;
  perform add_work_comment(asg, kids[2], 'Count the jumps from 0. How many jumps is 3/4?', (select id from learning_files where assignment = asg and student = kids[2]), 1, 0.50, 0.19, true);
  r := return_work(asg, kids[2], 'Look at number 1 and number 4 again. Fold a strip of paper in 4 and another in 8, then tell me which piece is bigger.', current_date + 2);
  if not (r ->> 'allowed')::boolean then raise exception 'demo send back: %', r; end if;

  -- A question bank for the course, shared with other teachers
  r := save_question_bank('Fractions, Grade 3 (demo)', 'DEMO-MATH3', true); bank := (r ->> 'id')::uuid;
  items := jsonb_build_array(
    jsonb_build_object('id', 'q1', 'kind', 'choice', 'prompt', 'A pie is cut in 4 equal pieces. Sam eats 1 piece. How much of the pie is left?', 'choices', '[{"id":"a","text":"1/4"},{"id":"b","text":"2/4"},{"id":"c","text":"3/4"},{"id":"d","text":"4/4"}]'::jsonb, 'answer', 'c', 'points', 2, 'standards', jsonb_build_array(s2), 'feedback', '4 pieces take away 1 piece leaves 3 pieces.'),
    jsonb_build_object('id', 'q2', 'kind', 'true_false', 'prompt', '1/8 is greater than 1/4.', 'answer', false, 'points', 1, 'standards', jsonb_build_array(s2), 'feedback', 'More pieces means smaller pieces.'),
    jsonb_build_object('id', 'q3', 'kind', 'multi', 'prompt', 'Pick every fraction that is the same as 1/2.', 'choices', '[{"id":"a","text":"2/4"},{"id":"b","text":"3/6"},{"id":"c","text":"2/3"},{"id":"d","text":"4/8"}]'::jsonb, 'answer', '["a","b","d"]'::jsonb, 'points', 3, 'standards', jsonb_build_array(s2)),
    jsonb_build_object('id', 'q4', 'kind', 'number', 'prompt', 'What is 247 + 385?', 'answer', '{"value":"632"}'::jsonb, 'points', 2, 'standards', jsonb_build_array(s1)),
    jsonb_build_object('id', 'q5', 'kind', 'order', 'prompt', 'Put these in order, smallest first.', 'choices', '[{"id":"a","text":"1/8"},{"id":"b","text":"1/4"},{"id":"c","text":"1/2"},{"id":"d","text":"3/4"}]'::jsonb, 'points', 3, 'standards', jsonb_build_array(s2)),
    jsonb_build_object('id', 'q6', 'kind', 'match', 'prompt', 'Match each fraction to the words.', 'choices', '[{"id":"a","text":"1/2"},{"id":"b","text":"3/4"},{"id":"c","text":"1/3"}]'::jsonb, 'options', '[{"id":"r1","text":"one half"},{"id":"r2","text":"three fourths"},{"id":"r3","text":"one third"},{"id":"r4","text":"one fourth"}]'::jsonb, 'answer', '{"a":"r1","b":"r2","c":"r3"}'::jsonb, 'points', 3, 'standards', jsonb_build_array(s2)),
    jsonb_build_object('id', 'q7', 'kind', 'blank', 'prompt', 'In the fraction 3/8, the [[1]] tells how many equal parts there are in all.', 'answer', '[["denominator","bottom number"]]'::jsonb, 'points', 1, 'standards', jsonb_build_array(s2)),
    jsonb_build_object('id', 'q8', 'kind', 'essay', 'prompt', 'Tell how you know that 2/4 and 1/2 are the same amount.', 'points', 2, 'standards', jsonb_build_array(s2), 'feedback', 'Look for equal parts of the same whole.'));
  r := save_questions(bank, (select jsonb_agg(i - 'id') from jsonb_array_elements(items) i));
  if not (r ->> 'allowed')::boolean then raise exception 'demo bank: %', r; end if;
  -- The quiz: the key marks seven of the eight, and one answer waits for the teacher
  r := save_quiz(m3, 'Fractions check', items, '{"minutes": 25, "attempts": 2, "keep": "highest", "show": "answers_after_due"}', 'Take your time. You can use scratch paper.', 'Assessments', null, current_date + 3, true);
  qz := (r ->> 'id')::uuid; if qz is null then raise exception 'demo quiz: %', r; end if;
  for x in select * from (values
      (1, '{"q1":"c","q2":false,"q3":["a","b","d"],"q4":"632","q5":["a","b","c","d"],"q6":{"a":"r1","b":"r2","c":"r3"},"q7":["denominator"],"q8":"If you cut one of the halves in two you get 2/4. It is the same amount of pie."}', 2::numeric, 50),
      (3, '{"q1":"c","q2":false,"q3":["a","b"],"q4":"632","q5":["a","b","c","d"],"q6":{"a":"r1","b":"r2","c":"r3"},"q7":["bottom number"],"q8":"They are at the same spot on the number line."}', 2, 49),
      (4, '{"q1":"a","q2":true,"q3":["a","c"],"q4":"622","q5":["d","c","b","a"],"q6":{"a":"r1","b":"r4","c":"r3"},"q7":["top"],"q8":"They look the same."}', 1, 48),
      (6, '{"q1":"c","q2":true,"q3":["a","b","d"],"q4":"632","q5":["a","b","d","c"],"q6":{"a":"r1","b":"r2","c":"r3"},"q7":["denominater"],"q8":"2 is half of 4."}', null, 26),
      (8, '{"q1":"c","q2":true,"q3":["a","d"],"q4":"632","q5":["d","c","b","a"],"q6":{"a":"r1","b":"r2","c":"r3"},"q7":["denominator"],"q8":"Because 2 pieces of 4 is half the pieces."}', null, 25),
      (10, '{"q1":"c","q2":false,"q3":["a","b","d"],"q4":"532","q5":["a","b","c","d"],"q6":{"a":"r1","b":"r2","c":"r4"},"q7":["denominator"],"q8":"I folded paper and they matched."}', null, 24)) v(kid, answers, essay, hrs) loop
    insert into quiz_attempts (assignment, student, number, paper, answers, started_at, closes_at)
    values (qz, kids[x.kid], 1, (select z.items from quizzes z where z.assignment = qz), x.answers::jsonb, now() - make_interval(hours => x.hrs, mins => 18), now() - make_interval(hours => x.hrs) + interval '7 minutes') returning id into f;
    perform _attempt_close(f, false);
    if x.essay is not null then perform score_quiz_answer(f, 'q8', x.essay); end if;
    update quiz_attempts set submitted_at = now() - make_interval(hours => x.hrs) where id = f;
    update submissions set submitted_at = now() - make_interval(hours => x.hrs) where assignment = qz and student = kids[x.kid];
  end loop;
  perform set_extra_time(m3, kids[4], 50);
  -- A second quiz, still a draft, that draws from the bank
  r := save_quiz(m3, 'Fractions practice', jsonb_build_array(jsonb_build_object('draw', jsonb_build_object('bank', bank, 'count', 4, 'points', 1))), '{"show": "answers", "shuffle_choices": true}', 'Practice as many times as you like.', 'Daily work', 4, null, false);
  draft := (r ->> 'id')::uuid; if draft is null then raise exception 'demo practice: %', r; end if;

  -- The class page
  r := save_class_page(m3, E'Welcome to Grade 3 math with Demo Teacher.\n\nWe are working on **fractions** this month. Everything for the week is in the unit below.', true, true);
  r := save_unit(m3, 'Unit 4: Fractions', 'What a fraction is, where it goes on a number line, and which is greater.', true); u1 := (r ->> 'id')::uuid;
  r := save_unit(m3, 'Unit 3: Adding and subtracting', 'Within 1,000, with regrouping.', true); u2 := (r ->> 'id')::uuid;
  r := save_unit(m3, 'Unit 5: Area', 'Counting square units. Opens after the break.', false, (current_date + 14)::timestamptz); u3 := (r ->> 'id')::uuid;
  perform save_class_item(m3, 'page', 'What a fraction means', u1, E'A fraction names **equal parts** of one whole.\n\n## The two numbers\n- The bottom number (the denominator) tells how many equal parts there are.\n- The top number (the numerator) tells how many of them we mean.\n\n## Try it\n1. Fold a strip of paper in 4 equal parts.\n2. Color 3 of them.\n3. Say it: three fourths.', jsonb_build_array(jsonb_build_object('id', ws)), '[]', null, null, true);
  perform save_class_item(m3, 'work', 'Comparing fractions: show your thinking', u1, null, null, null, asg, null, true);
  perform save_class_item(m3, 'heading', 'Check yourself', u1, null, null, null, null, null, true);
  perform save_class_item(m3, 'work', 'Fractions check', u1, null, null, null, qz, null, true);
  perform save_class_item(m3, 'work', 'Fractions practice', u1, null, null, null, draft, null, true);
  select id into mat from curriculum_items where org_id = t and title = 'Regrouping with base-ten blocks' and tier = 'campus' limit 1;
  if mat is not null then perform save_class_item(m3, 'material', 'Regrouping with base-ten blocks', u2, null, null, null, null, mat, true); end if;
  for x in select id, title from assignments where class = m3 and title in ('Practice set 1', 'Unit quiz') order by title loop
    perform save_class_item(m3, 'work', x.title, u2, null, null, null, x.id, null, true);
  end loop;
  perform save_class_item(m3, 'page', 'Square units', u3, 'How many squares cover the rectangle?', null, null, null, null, true);
  r := post_class_update(array[m3], E'Bring your folded paper strips tomorrow. We will use them on the number line.', null, null, true);
  if not (r ->> 'allowed')::boolean then raise exception 'demo update: %', r; end if;
  if r3 is not null then
    perform save_class_page(r3, 'Grade 3 reading. We retell stories in order.', false, false);
    r := save_unit(r3, 'Unit 2: Retelling a story', 'First, next, then, last.', true);
    perform save_class_item(r3, 'page', 'Words that tell order', (r ->> 'id')::uuid, E'- First\n- Next\n- Then\n- Last', null, null, null, null, true);
    perform post_class_update(array[m3, r3], 'Library books are due Friday.');
  end if;
  perform set_config('k12.org', '', true);
  perform set_config('request.jwt.claims', '', true);
  perform set_config('request.jwt.claim.sub', '', true);
end $seed$;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ab';
