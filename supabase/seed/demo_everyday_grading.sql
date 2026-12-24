-- Demo district: everyday grading in the Grade 3 math class (0590 to 0593). Extra practice for three students, two pages that
-- open after a step, one low score left out, letters beside averages, a late rule, and one piece of work with the teacher's
-- voice and pen on it. Synthetic only; never run in a real district. Run after demo_classroom.sql. Safe to run again.
-- The recording is a computer's voice reading made-up words (app/samples/class-voice-comment.wav).
insert into auth.users (id) values ('ee000000-0000-0000-0000-0000000000ac') on conflict do nothing;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ac';
insert into demo_sessions (auth_user_id, persona) values ('ee000000-0000-0000-0000-0000000000ac', 'learning_teacher');
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; t3 uuid := 'd0000000-0000-0000-0000-000000000012';   -- Demo Teacher, Grade 3
  m3 uuid; mia uuid := 'd5000000-0000-0000-0000-000000000001'; r jsonb; asg uuid; extra uuid; u1 uuid; first_ uuid; quiz_ uuid; f uuid; v uuid; kids uuid[]; c uuid;
begin
  perform set_config('k12.org', t::text, true);
  -- Google Drive, Canva, outside tools and Claude have no live service behind them in the demo, so their switches are off
  update lms_connections set status = 'off' where org_id = t and status = 'on' and kind in ('google_files', 'canva', 'lti', 'claude_mcp');
  select k.id into m3 from classes k join courses co on co.id = k.course where k.org_id = t and co.code = 'DEMO-MATH3' and k.status = 'active' order by k.name limit 1;
  select id into asg from assignments where class = m3 and title = 'Comparing fractions: show your thinking';
  if asg is null or exists (select 1 from work_marks where org_id = t) then perform set_config('k12.org', '', true); return; end if;
  perform set_config('request.jwt.claims', '{"sub":"ee000000-0000-0000-0000-0000000000ac"}', true);
  perform set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-0000000000ac', true);
  select array_agg(e.student order by s.last_name, s.first_name) into kids from class_enrollments e join students s on s.id = e.student where e.class = m3;

  -- The district's choices, made up for the demo. A real district starts with both off
  update settings set value = '"A 90, B 80, C 75, D 70, F 0"' where org_id = t and key = 'lms_letter_scale';
  update settings set value = '10' where org_id = t and key = 'lms_late_percent_per_day';
  update settings set value = '30' where org_id = t and key = 'lms_late_percent_most';
  update grading_categories set drop_lowest = 1 where class = m3 and name = 'Daily work';

  -- Work for three of the class
  r := save_assignment(m3, 'Extra practice: number lines', E'Draw three number lines from 0 to 1.\n\n1. Cut one in 3 parts, one in 6 and one in 8.\n2. Mark a fraction on each.', 'Daily work', 10, null, current_date + 4, '{}', false);
  extra := (r ->> 'id')::uuid; if extra is null then raise exception 'demo extra work: %', r; end if;
  r := set_assignment_students(extra, array[kids[4], kids[8], mia]); if not (r ->> 'allowed')::boolean then raise exception 'demo students: %', r; end if;
  perform publish_assignment(extra);

  -- Two pages that open after a step
  select id into u1 from class_units where class = m3 and title = 'Unit 4: Fractions';
  select id into first_ from class_items where class = m3 and title = 'What a fraction means';
  select i.id into quiz_ from class_items i join assignments a on a.id = i.assignment where i.class = m3 and a.title = 'Fractions check';
  perform save_class_item(m3, 'work', null, u1, null, null, null, extra, null, true);
  r := save_class_item(m3, 'page', 'Same amount, different name', u1, E'Fold a strip of paper in half. Then fold it again.\n\nHow many fourths fit in one half? Two of them, so **1/2 and 2/4 are the same amount**.', null, null, null, null, true);
  r := set_next_step((r ->> 'id')::uuid, null, first_); if not (r ->> 'allowed')::boolean then raise exception 'demo step: %', r; end if;
  r := save_class_item(m3, 'page', 'Fractions greater than 1', u1, E'Five fourths is one whole and one more fourth.\n\nDraw two number lines, end to end, and mark **5/4**.', null, null, null, null, true);
  r := set_next_step((r ->> 'id')::uuid, null, quiz_, 70); if not (r ->> 'allowed')::boolean then raise exception 'demo step: %', r; end if;

  -- One student's page with the teacher's pen and voice on it, graded a day late
  select id into f from learning_files where assignment = asg and student = mia and name = 'Page 1.jpg';
  if f is not null then
    r := save_work_marks(asg, mia, f, 1, '[{"t":"pen","c":"green","w":0.006,"p":[0.80,0.185,0.815,0.20,0.85,0.155]},{"t":"pen","c":"green","w":0.006,"p":[0.80,0.365,0.815,0.38,0.85,0.335]},{"t":"light","c":"yellow","w":0.035,"p":[0.135,0.462,0.32,0.458]},
      {"t":"pen","c":"red","w":0.005,"p":[0.13,0.63,0.30,0.622,0.47,0.618,0.64,0.615,0.80,0.612]},{"t":"pen","c":"red","w":0.005,"p":[0.12,0.66,0.115,0.72,0.12,0.78,0.30,0.785,0.60,0.78,0.82,0.775,0.83,0.71,0.82,0.65,0.60,0.655,0.30,0.655,0.12,0.66]}]');
    if not (r ->> 'allowed')::boolean then raise exception 'demo marks: %', r; end if;
    insert into learning_files (class, assignment, student, added_by, name, ext, path, sha256, bytes, sample_url, voice)
    values (m3, asg, mia, t3, 'Voice comment.wav', 'wav', 'demo/11/class-voice-comment.wav', '78d8abe0bfbfc39a44aa3567b5831e247bcc4962e08557d3e1f5ae89c13ea1f2', 216718, '/app/samples/class-voice-comment.wav', true) returning id into v;
    r := add_work_comment(asg, mia, 'Equal parts on all three. Number 4 is missing: do you agree with Pat, and why?', f, 1, 0.47, 0.72, false); c := (r ->> 'id')::uuid;
    if c is null then raise exception 'demo voice: %', r; end if;
    update work_comments set audio = v, seconds = 10 where id = c;
    -- Always late, and always by less than a day, whatever hour the demo is loaded
    update submissions s set late = true, late_at = x.at, submitted_at = x.at
      from (select least(greatest(b.submitted_at, a.due_at + interval '1 hour'), a.due_at + interval '1 day', now()) at from submissions b join assignments a on a.id = b.assignment where a.id = asg and b.student = mia) x
     where s.assignment = asg and s.student = mia;
    r := grade_work(asg, mia, 16, 'Careful number lines. Finish number 4 and show me tomorrow.', '{}', false, false, null);
    if not (r ->> 'allowed')::boolean then raise exception 'demo late grade: %', r; end if;
  end if;
  perform set_config('k12.org', '', true);
  perform set_config('request.jwt.claims', '', true);
  perform set_config('request.jwt.claim.sub', '', true);
end $seed$;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ac';
