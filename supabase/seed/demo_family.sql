-- Demo district: the student and family side of the app (migrations 0550 to 0553). Every name, message and amount is made up.
-- Synthetic only; never run in a real district. Run after demo_students.sql, demo_learning.sql, demo_classroom.sql and demo_checkout.sql.
--   * Two demo logins: a parent with two children (Mia, grade 3, and Eli, kindergarten) and a tenth grader (Ben).
--   * Ben gets a second class, a quiz to take, a library book that is late and a textbook due soon.
--   * Fees, a library fine and lunch balances. A balance says nothing about who gets free or reduced-price meals, because nothing here does.
--   * School events, and three conversations between families and teachers, one of them waiting for the teacher.
-- Safe to run again: the logins are updated, and the rest stops when it has already run.
insert into demo_personas (key, label, description, guardian_email, student_local_id, sort, stack, role_label, is_default) values
  ('family_parent', 'Students and families', 'A parent with two children at Riverbend Elementary: grades, messages, the calendar, fees and lunch money.', 'maria.rivera@demo.example', null, 5, null, 'Parent of two', false),
  ('student_high', 'Students and families', 'A tenth grader at Founders High: what is due, grades, the calendar and library books.', null, 'DEMO-S0302', 6, null, 'Student, grade 10', false)
on conflict (key) do update set label = excluded.label, description = excluded.description, guardian_email = excluded.guardian_email, student_local_id = excluded.student_local_id, sort = excluded.sort, role_label = excluded.role_label;

create or replace function pg_temp.df_ok(j jsonb, what text) returns jsonb language plpgsql as $$
begin
  if j is null or (j ->> 'allowed') = 'false' then raise exception 'Demo seed step refused: % (%)', what, coalesce(j ->> 'reason', 'no result'); end if;
  return j;
end $$;
-- The first school day (Monday to Friday) on or after a day
create or replace function pg_temp.df_day(d date) returns date language sql as $$ select d + case extract(isodow from d)::int when 6 then 2 when 7 then 1 else 0 end $$;

do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; uid constant uuid := 'd0000000-0000-0000-0000-0000000000fe';
  mia uuid := 'd5000000-0000-0000-0000-000000000001'; eli uuid := 'd5000000-0000-0000-0000-000000000002'; ben uuid := 'd5000000-0000-0000-0000-000000000006';
  maria uuid := 'd6000000-0000-0000-0000-000000000001'; t3 uuid := 'd0000000-0000-0000-0000-000000000012'; lena uuid := 'd1000000-0000-0000-0000-000000000005'; hannah uuid := 'd1000000-0000-0000-0000-000000000012';
  sec uuid := 'd2000000-0000-0000-0000-000000000003'; rbe uuid; fhs uuid; lms uuid; bio uuid; ush uuid; x record; r jsonb; q uuid; th uuid; lib uuid; std uuid[]; today date := _access_today(); n int; other record;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from school_events where org_id = t) then raise notice 'Families demo already loaded; skipping.'; return; end if;
  if not exists (select 1 from classes where org_id = t) then raise notice 'Load the learning demo first; skipping families.'; return; end if;
  select id into rbe from records where org_id = t and kind = 'location' and key = 'RBE'; select id into fhs from records where org_id = t and kind = 'location' and key = 'FHS'; select id into lms from records where org_id = t and kind = 'location' and key = 'LMS';
  insert into auth.users (id, is_anonymous) values (uid, true) on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  perform set_config('request.jwt.claim.sub', uid::text, true);

  -- ---------- Ben: U.S. History beside Biology, with work already graded, and a quiz to take ----------
  select k.id into bio from classes k join courses c on c.id = k.course where k.org_id = t and c.code = 'DEMO-BIO' order by k.name limit 1;
  select k.id into ush from classes k join courses c on c.id = k.course where k.org_id = t and c.code = 'DEMO-USH' order by k.name limit 1;
  insert into class_enrollments (class, student, starts_on, org_id) select ush, ben, today - 60, t where not exists (select 1 from class_enrollments where class = ush and student = ben);
  for x in select a.id, a.points, a.title, a.standards, (select person from class_staff s where s.class = ush and s.role = 'teacher' limit 1) teacher, a.due_at from assignments a where a.class = ush and a.title in ('Practice set 1', 'Unit quiz', 'Practice set 2') loop
    insert into submissions (assignment, student, state, body, attempt, submitted_at, receipt, org_id) values (x.id, ben, 'returned', 'Demo work (synthetic).', 1, x.due_at - interval '1 day', repeat('c', 64), t) on conflict do nothing;
    insert into grades (assignment, student, score, feedback, standard_levels, graded_by, graded_at, released_at, org_id)
      values (x.id, ben, round(x.points * case x.title when 'Unit quiz' then 0.84 else 0.9 end), case x.title when 'Unit quiz' then 'Strong answer on the last question.' else 'Good work.' end, '{}', x.teacher, least(x.due_at + interval '2 days', now() - interval '1 day'), least(x.due_at + interval '2 days', now() - interval '1 day'), t) on conflict do nothing;
  end loop;
  -- The teacher makes the quiz with her own steps, through a sign-in that is put away at the end
  insert into account_hats (auth_user_id, person_id, label, active, org_id) values (uid, hannah, 'Demo seed', true, t);
  select array_agg(id) into std from standards where org_id = t and code = 'DB.1';
  r := pg_temp.df_ok(save_quiz(bio, 'Cells: quick check', jsonb_build_array(
    jsonb_build_object('id', 'q1', 'kind', 'choice', 'prompt', 'Which part of the cell makes most of its energy?', 'choices', '[{"id":"a","text":"Nucleus"},{"id":"b","text":"Mitochondria"},{"id":"c","text":"Cell wall"},{"id":"d","text":"Ribosome"}]'::jsonb, 'answer', 'b', 'points', 2, 'standards', to_jsonb(std)),
    jsonb_build_object('id', 'q2', 'kind', 'true_false', 'prompt', 'Plant cells have a cell wall.', 'answer', true, 'points', 1, 'standards', to_jsonb(std)),
    jsonb_build_object('id', 'q3', 'kind', 'multi', 'prompt', 'Pick every part that both plant and animal cells have.', 'choices', '[{"id":"a","text":"Nucleus"},{"id":"b","text":"Chloroplast"},{"id":"c","text":"Cell membrane"},{"id":"d","text":"Mitochondria"}]'::jsonb, 'answer', '["a","c","d"]'::jsonb, 'points', 3, 'standards', to_jsonb(std)),
    jsonb_build_object('id', 'q4', 'kind', 'number', 'prompt', 'One cell splits in two, and each new cell splits in two again. How many cells are there?', 'answer', '{"value":"4"}'::jsonb, 'points', 1, 'standards', to_jsonb(std)),
    jsonb_build_object('id', 'q5', 'kind', 'order', 'prompt', 'Put these in order, smallest first.', 'choices', '[{"id":"a","text":"Cell"},{"id":"b","text":"Tissue"},{"id":"c","text":"Organ"},{"id":"d","text":"Organ system"}]'::jsonb, 'points', 2, 'standards', to_jsonb(std)),
    jsonb_build_object('id', 'q6', 'kind', 'essay', 'prompt', 'Why does a muscle cell need more mitochondria than a skin cell?', 'points', 3, 'standards', to_jsonb(std))),
    '{"minutes": 20, "attempts": 2, "keep": "highest", "show": "answers"}', 'Two tries. The better one counts. (Synthetic.)', 'Assessments', null, pg_temp.df_day(today + 6), true), 'the quiz');
  delete from account_hats where auth_user_id = uid;

  -- ---------- Books: Ben has a textbook due soon and a library book that is late; Mia has a library book that is late ----------
  insert into material_titles (code, name, kind, numbered, created_by, org_id) values ('LB-2204', 'Library book: Rivers of the Gulf Coast (demo)', 'Book', false, sec, t) returning id into lib;
  insert into material_stock (title, campus, qty, set_by, org_id) values (lib, fhs, 3, sec, t), (lib, rbe, 3, sec, t);
  insert into checkouts (student, campus, title, qty, out_on, out_by, due_on, org_id) values (ben, fhs, lib, 1, today - 24, sec, today - 3, t), (mia, rbe, lib, 1, today - 30, sec, today - 9, t);
  insert into checkouts (student, campus, copy, condition_out, out_on, out_by, due_on, org_id) select ben, fhs, m.id, 'Good', today - 88, sec, today + 5, t from material_copies m where m.org_id = t and m.tag = 'BK-0901-0001' and not exists (select 1 from checkouts c where c.copy = m.id and c.closed_on is null);

  -- ---------- Fees, a fine and lunch balances, by the people who keep them ----------
  insert into demo_sessions (auth_user_id, persona, org_id) values (uid, 'student_records_office', t) on conflict (auth_user_id) do update set persona = excluded.persona, org_id = excluded.org_id;
  perform pg_temp.df_ok(add_student_charge(mia, 'Fine', 'Library book, late', 4.50, today + 12), 'a fine');
  perform pg_temp.df_ok(add_student_charge(mia, 'Fee', 'Science museum trip', 12, pg_temp.df_day(today + 8)), 'a trip fee');
  perform pg_temp.df_ok(add_student_charge(eli, 'Fee', 'Kindergarten art kit', 8, today - 2), 'an art fee');
  for x in select s.id, row_number() over (order by s.last_name, s.first_name) k from students s where s.org_id = t and s.campus = rbe and s.status = 'enrolled' and s.id not in (mia, eli) order by s.last_name, s.first_name limit 6 loop
    perform pg_temp.df_ok(add_student_charge(x.id, case when x.k % 3 = 0 then 'Fine' else 'Fee' end, case when x.k % 3 = 0 then 'Library book, late' else 'Yearbook' end, case when x.k % 3 = 0 then 3.25 else 22 end, today + (x.k * 5)::int - 12), 'a fee');
  end loop;
  insert into student_charges (student, campus, kind, what, amount, due_on, status, added_by, added_at, closed_by, closed_at, paid_how, org_id) values (mia, rbe, 'Fee', 'Recorder for music', 6, today - 40, 'Paid', sec, now() - interval '60 days', sec, now() - interval '44 days', 'Check', t);
  update demo_sessions set persona = 'student_records_director' where auth_user_id = uid;
  for x in select s.id, s.local_id, row_number() over (order by s.local_id) k from students s where s.org_id = t and s.status = 'enrolled' loop
    perform pg_temp.df_ok(student_lunch_balance_row(jsonb_build_object('student', x.local_id, 'balance', case when x.id = mia then 18.50 when x.id = eli then 3.25 when x.id = ben then 11.75 else round((((x.k * 37) % 420) / 10.0 - 3)::numeric, 2) end, 'as_of', to_char(now() at time zone _tz() - interval '1 day', 'YYYY-MM-DD 15:30'))), 'a lunch balance');
  end loop;

  -- ---------- Events ----------
  for x in select * from (values
      (null::uuid, 'Classes start again', 13, null::time, null::text, 'Buses run on their usual times.'),
      (rbe, 'Family reading night', 20, time '18:00', 'Library', 'Bring a favorite book. Dinner is at 5:30 PM.'),
      (rbe, 'Picture day', 27, null, 'Gym', 'Order forms go home the week before.'),
      (rbe, 'Grade 3 science museum trip', 34, time '08:15', 'Leaves from the front door', null),
      (rbe, 'Spring music program', 62, time '18:30', 'Cafeteria', null),
      (fhs, 'College and career fair', 22, time '17:30', 'Main gym', 'Families are welcome. Bring questions.'),
      (fhs, 'Course sign-up for next year opens', 30, null, null, 'See your counselor for help.'),
      (fhs, 'State testing week', 76, null, null, 'Be here by 8:00 AM each day.'),
      (lms, 'Science fair', 29, time '17:00', 'Cafeteria', null)) v(campus, title, days, at, place, note) loop
    perform pg_temp.df_ok(save_school_event(null, x.campus, x.title, pg_temp.df_day(today + x.days), case when x.title = 'State testing week' then pg_temp.df_day(today + x.days) + 3 end, x.at, x.place, x.note), 'an event');
  end loop;
  delete from demo_sessions where auth_user_id = uid;

  -- ---------- Conversations. The words are stored the way the app stores them; the times are in the past ----------
  insert into family_threads (student, guardian, person, created_at, last_at, last_from, family_read_at, staff_read_at, org_id) values (mia, maria, t3, now() - interval '6 days', now() - interval '20 hours', 'staff', now() - interval '3 days', now() - interval '20 hours', t) returning id into th;
  insert into family_messages (thread, sent_from, guardian, person, body_enc, mark, sent_at, org_id) values
    (th, 'family', maria, null, sis_encrypt('Hi, Mia says fractions are hard right now. Is there something we can practice at home?'), 'seed-1', now() - interval '6 days', t),
    (th, 'staff', null, t3, sis_encrypt('Thank you for asking. Fold a strip of paper into fourths and eighths and have Mia tell you which piece is bigger. Ten minutes is plenty.'), 'seed-2', now() - interval '5 days 20 hours', t),
    (th, 'family', maria, null, sis_encrypt('We did it last night and it helped a lot.'), 'seed-3', now() - interval '3 days', t),
    (th, 'staff', null, t3, sis_encrypt('Wonderful. Mia explained it to the class today. There is one practice set still to turn in, and it can come in this week.'), 'seed-4', now() - interval '20 hours', t);
  insert into family_threads (student, guardian, person, created_at, last_at, last_from, family_read_at, staff_read_at, org_id) values (eli, maria, lena, now() - interval '9 days', now() - interval '8 days', 'staff', now() - interval '8 days', now() - interval '8 days', t) returning id into th;
  insert into family_messages (thread, sent_from, guardian, person, body_enc, mark, sent_at, org_id) values
    (th, 'family', maria, null, sis_encrypt('Eli will be out tomorrow morning and back by lunch.'), 'seed-5', now() - interval '9 days', t),
    (th, 'staff', null, lena, sis_encrypt('Thanks for telling me. I will keep his morning work in his folder.'), 'seed-6', now() - interval '8 days', t);
  select s.id sid, g.id gid into other from class_enrollments e join classes k on k.id = e.class join courses c on c.id = k.course and c.code = 'DEMO-MATH3' join students s on s.id = e.student and s.status = 'enrolled' and s.id <> mia
    join student_guardians sg on sg.student = s.id and sg.active and sg.identity_verified join guardians g on g.id = sg.guardian where k.org_id = t order by s.last_name, s.first_name limit 1;
  if other.sid is not null then
    insert into family_threads (student, guardian, person, created_at, last_at, last_from, family_read_at, org_id) values (other.sid, other.gid, t3, now() - interval '5 hours', now() - interval '5 hours', 'family', now() - interval '5 hours', t) returning id into th;
    insert into family_messages (thread, sent_from, guardian, person, body_enc, mark, sent_at, org_id) values (th, 'family', other.gid, null, sis_encrypt('Good morning. Could we find a time to talk about the reading homework? Afternoons are best for me.'), 'seed-7', now() - interval '5 hours', t);
  end if;
  perform set_config('k12.org', '', true); perform set_config('request.jwt.claims', '', true); perform set_config('request.jwt.claim.sub', '', true);
end $seed$;
