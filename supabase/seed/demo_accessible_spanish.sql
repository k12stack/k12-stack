-- Demo district: a class that is easy for everyone, and one with things left to add (0596); Spanish between a family and a
-- teacher (0597). All in the Grade 3 reading class. Synthetic only; never run in a real district. Run after
-- demo_everyday_grading.sql. Safe to run again.
insert into auth.users (id) values ('ee000000-0000-0000-0000-0000000000ad') on conflict do nothing;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ad';
insert into demo_sessions (auth_user_id, persona) values ('ee000000-0000-0000-0000-0000000000ad', 'learning_teacher');
do $seed$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; t3 uuid := 'd0000000-0000-0000-0000-000000000012'; r3 uuid; u uuid; mountain uuid; poem uuid; r jsonb; kid uuid; parent uuid; th uuid;
begin
  perform set_config('k12.org', t::text, true);
  select k.id into r3 from classes k where k.org_id = t and k.name like 'Reading, Grade 3%' order by k.name limit 1;
  if r3 is null or exists (select 1 from class_items where class = r3 and title = 'Poem of the week (made up)') then perform set_config('k12.org', '', true); return; end if;
  perform set_config('request.jwt.claims', '{"sub":"ee000000-0000-0000-0000-0000000000ad"}', true);
  perform set_config('request.jwt.claim.sub', 'ee000000-0000-0000-0000-0000000000ad', true);
  select id into u from class_units where class = r3 order by position limit 1;
  insert into learning_files (class, added_by, name, ext, path, sha256, bytes, sample_url) values
    (r3, t3, 'Story mountain.jpg', 'jpg', 'demo/reading/class-story-mountain.jpg', 'd143f0e4b3e1ab1831bd58ef0f6cb6475ef37e9e73867a0800bf87941991b53b', 29261, '/app/samples/class-story-mountain.jpg') returning id into mountain;
  insert into learning_files (class, added_by, name, ext, path, sha256, bytes, sample_url, has_text) values
    (r3, t3, 'Poem of the week.pdf', 'pdf', 'demo/reading/class-poem-scan.pdf', '13451b74df22a21d9dc38ccf72f3b9ce5c4856b7c318b2bc08964ea1305214bc', 43448, '/app/samples/class-poem-scan.pdf', false) returning id into poem;

  -- Done well: the picture has its words, the headings are in order, the link says what it opens. In both languages.
  r := save_class_item(r3, 'page', 'The story mountain (made up)', u, E'Every story climbs and comes down again.\n\n# The five parts\n- **Beginning**: who and where\n- **Rising action**: the problem grows\n- **Climax**: the biggest moment\n- **Falling action**: things settle\n- **End**: how it comes out',
    jsonb_build_array(jsonb_build_object('id', mountain)), null, null, null, true);
  if not (r ->> 'allowed')::boolean then raise exception 'demo page: %', r; end if;
  perform save_file_words(mountain, 'A line drawn like a mountain. From left to right: Beginning at the bottom, Rising action going up, Climax at the top, Falling action coming down, End at the bottom.');
  r := save_class_item(r3, 'page', 'La montaña del cuento (inventado)', u, E'Todos los cuentos suben y vuelven a bajar.\n\n# Las cinco partes\n- **Principio**: quién y dónde\n- **El problema crece**: algo sale mal\n- **El momento más importante**: la parte más emocionante\n- **Las cosas se calman**: el problema empieza a arreglarse\n- **Final**: cómo termina todo\n\nCuéntale el cuento a alguien de tu familia.',
    jsonb_build_array(jsonb_build_object('id', mountain)), null, null, null, true);
  if not (r ->> 'allowed')::boolean then raise exception 'demo page in Spanish: %', r; end if;

  -- With things left to add, so the check has something to say
  r := save_class_item(r3, 'page', 'Poem of the week (made up)', u, E'# Before you read\n## Look\n# After you read\n### Talk about it\nWhat sounds do you hear in the poem? The whole poem is [here](https://example.org/poem).\n\nBRING YOUR SIGNED READING LOG BACK TO CLASS ON FRIDAY.',
    jsonb_build_array(jsonb_build_object('id', poem)), null, null, null, true);
  if not (r ->> 'allowed')::boolean then raise exception 'demo poem: %', r; end if;

  -- A draft quiz that tests reading, so it isn't read aloud, and one student who always has it
  r := save_quiz(r3, 'Reading check: The Lost Kite (made up)', '[{"kind":"choice","prompt":"Read this by yourself. *The kite pulled hard, and then the string went slack.* What happened to the kite?","points":2,"answer":"b","choices":[{"id":"a","text":"It landed softly"},{"id":"b","text":"The string broke"},{"id":"c","text":"Someone caught it"}]},{"kind":"true_false","prompt":"Slack means loose.","points":1,"answer":true}]',
    '{"attempts": 1, "read_aloud_off": true}', 'Read each part by yourself first.', null, null, null, false);
  if not (r ->> 'allowed')::boolean then raise exception 'demo reading quiz: %', r; end if;
  select e.student into kid from class_enrollments e join students s on s.id = e.student where e.class = r3 and (e.ends_on is null or e.ends_on >= current_date) order by s.last_name, s.first_name offset 3 limit 1;
  if kid is not null then perform set_read_aloud(r3, kid, true); end if;

  -- A parent who reads and writes Spanish, and a teacher who reads English (0597). Each can ask for the other's words in their own
  -- language. Stored the way the app stores them; the times are in the past.
  select s.id, g.id into kid, parent from class_enrollments e join students s on s.id = e.student and s.status = 'enrolled' and s.first_name <> 'Mia' join student_guardians sg on sg.student = s.id and sg.active and sg.identity_verified join guardians g on g.id = sg.guardian
   where e.class = r3 and (e.ends_on is null or e.ends_on >= current_date) and not exists (select 1 from family_threads f where f.student = s.id) order by s.last_name, s.first_name offset 4 limit 1;
  if parent is not null then
    update guardians set language = 'es' where id = parent;
    insert into family_threads (student, guardian, person, created_at, last_at, last_from, family_read_at, staff_read_at, org_id)
      values (kid, parent, t3, now() - interval '2 days', now() - interval '3 hours', 'family', now() - interval '3 hours', now() - interval '1 day', t) returning id into th;
    insert into family_messages (thread, sent_from, guardian, person, body_enc, mark, sent_at, org_id) values
      (th, 'staff', null, t3, sis_encrypt('Hello. Our reading log goes home every Friday. Please read together for 15 minutes and sign it. Any book is fine, in English or in Spanish.'), 'seed-es-1', now() - interval '2 days', t),
      (th, 'family', parent, null, sis_encrypt('Buenas tardes, maestra. Anoche leímos un cuento juntos en español. ¿Dónde firmo el registro?'), 'seed-es-2', now() - interval '3 hours', t);
  end if;
  perform set_config('k12.org', '', true); perform set_config('request.jwt.claims', '', true); perform set_config('request.jwt.claim.sub', '', true);
end $seed$;
delete from demo_sessions where auth_user_id = 'ee000000-0000-0000-0000-0000000000ad';
