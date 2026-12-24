-- Demo district: group work and Falling behind in the Grade 3 classes (0684, 0685). A fraction poster made in groups, with one
-- group's work turned in and waiting for its grade, one started, one not, and one student in no group yet; an earlier piece of group
-- work with one grade for each group and one student with a score of their own; and the last day each student opened class work. Made up; never run in a real district. Run after demo_everyday_grading.sql. Safe to run again.
insert into auth.users (id) values ('ee000000-0000-0000-0000-0000000000ad') on conflict do nothing;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ad';
insert into demo_sessions (auth_user_id, persona) values ('ee000000-0000-0000-0000-0000000000ad', 'learning_teacher');
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; m3 uuid; r jsonb; walk uuid; post uuid; kids uuid[]; k uuid; f uuid; s uuid; at timestamptz := now() - interval '3 hours'; words text; files jsonb;
begin
  perform set_config('k12.org', t::text, true);
  -- The district keeps the last day class work was opened, for the demo. A real district starts with this off
  update settings set value = 'true', set_at = least(set_at, now() - interval '45 days') where org_id = t and key = 'lms_last_opened';
  select c.id into m3 from classes c join courses co on co.id = c.course where c.org_id = t and co.code = 'DEMO-MATH3' and c.status = 'active' order by c.name limit 1;
  select array_agg(e.student order by st.last_name, st.first_name) into kids from class_enrollments e join students st on st.id = e.student where e.class = m3;
  if m3 is null or cardinality(kids) < 12 or exists (select 1 from assignments where class = m3 and title = 'Fraction poster') then perform set_config('k12.org', '', true); return; end if;
  perform set_config('request.jwt.claims', '{"sub":"ee000000-0000-0000-0000-0000000000ad"}', true);
  perform set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-0000000000ad', true);

  -- Earlier work on paper, one grade for each group. It is in no category, so nobody's average moves
  r := save_assignment(m3, 'Fraction walk', E'In your group, find 4 things in the hallway that show equal parts. Draw each one and write its fraction.', null, 10, null, current_date - 12, '{}', true, p_submission_type => 'in_class');
  walk := (r ->> 'id')::uuid; if walk is null then raise exception 'demo group walk: %', r; end if;
  r := set_assignment_groups(walk, jsonb_build_array(jsonb_build_object('name', 'Red team', 'students', to_jsonb(kids[1:4])), jsonb_build_object('name', 'Blue team', 'students', to_jsonb(kids[5:8])), jsonb_build_object('name', 'Green team', 'students', to_jsonb(kids[9:12]))));
  if not (r ->> 'allowed')::boolean then raise exception 'demo teams: %', r; end if;
  perform grade_group(walk, kids[1], 9, 'You found a window with 8 equal parts. Good eyes.'), grade_group(walk, kids[5], 8, 'Check that the parts are equal on the last one.'), grade_group(walk, kids[9], 10, 'Clear drawings, and every fraction is right.');
  perform grade_work(walk, kids[6], 10, 'You wrote about the last one again on your own. Thank you.');
  update grades set graded_at = now() - interval '9 days', released_at = now() - interval '9 days' where assignment = walk;

  -- A poster three groups are making now
  r := save_assignment(m3, 'Fraction poster', E'Make a poster in your group that shows one fraction in **three ways**: a drawing, a number line and a story.\n\nEach of you adds one part. One of you turns it in for everyone.', 'Daily work', 20, null, current_date + 6, '{}', true);
  post := (r ->> 'id')::uuid; if post is null then raise exception 'demo poster: %', r; end if;
  r := set_assignment_groups(post, jsonb_build_array(jsonb_build_object('name', 'Halves and fourths', 'students', jsonb_build_array(kids[11], kids[4], kids[8])), jsonb_build_object('name', 'Thirds and sixths', 'students', to_jsonb(kids[1:3])),
    jsonb_build_object('name', 'Fifths and tenths', 'students', jsonb_build_array(kids[5], kids[6], kids[7], kids[9], kids[12]))));
  if not (r ->> 'allowed')::boolean then raise exception 'demo poster groups: %', r; end if;
  insert into learning_files (class, assignment, student, name, ext, path, sha256, bytes, sample_url, added_at)
  values (m3, post, kids[11], 'Our number lines.jpg', 'jpg', 'demo/poster/class-work-number-lines.jpg', '4fdad082f0442d3fb5e1aa2fff4b561845d0786fcb64340cddc120701b418199', 44554, '/app/samples/class-work-number-lines.jpg', at - interval '1 day') returning id into f;
  files := jsonb_build_array(jsonb_build_object('id', f, 'name', 'Our number lines.jpg', 'ext', 'jpg', 'bytes', 44554, 'path', 'demo/poster/class-work-number-lines.jpg', 'sha256', '4fdad082f0442d3fb5e1aa2fff4b561845d0786fcb64340cddc120701b418199', 'url', '/app/samples/class-work-number-lines.jpg'));
  words := E'**One half**\n\nOur story: we had one long sandwich and 2 friends. We cut it in 2 equal parts, so each friend got one half.\n\nThe number line shows that 1/2 and 2/4 are at the same place.';
  foreach k in array array[kids[11], kids[4], kids[8]] loop
    insert into submissions (assignment, student, state, body, files, submitted_at, attempt, receipt, edits, changed_by, turned_in_by) values (post, k, 'submitted', words, files, at, 1, md5('demo poster') || md5('halves'), 4, kids[8], kids[8]) returning id into s;
    insert into submission_versions (submission, assignment, student, attempt, body, files, submitted_at, receipt, turned_in_by) values (s, post, k, 1, words, files, at, md5('demo poster') || md5('halves'), kids[8]);
  end loop;
  foreach k in array kids[1:3] loop
    insert into submissions (assignment, student, state, body, edits, changed_by) values (post, k, 'draft', E'Two thirds. We still need a drawing.', 2, kids[2]);
  end loop;
  -- The last day each one turned something in, or a school day or two ago
  insert into class_last_opened (class, student, last_day)
  select e.class, e.student, least(_access_today(), coalesce((select max(z.submitted_at at time zone _tz())::date from submissions z join assignments a on a.id = z.assignment where a.class = e.class and z.student = e.student), calendar_add_working_days(_access_today(), -2, c.campus), _access_today() - 2))
    from class_enrollments e join classes c on c.id = e.class where c.org_id = t and c.status = 'active' and (e.ends_on is null or e.ends_on >= current_date)
  on conflict (org_id, class, student) do update set last_day = excluded.last_day;
  perform set_config('k12.org', '', true);
  perform set_config('request.jwt.claims', '', true);
  perform set_config('request.jwt.claim.sub', '', true);
end $seed$;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ad';
