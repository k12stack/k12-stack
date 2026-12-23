-- Demo district: attendance follow-up (0366) and discipline limits (0367), so Attendance and Discipline have something to show.
-- Synthetic only; never run in a real district. Run after demo_students.sql, demo_learning.sql and demo_sis.sql.
--   The counts, limits and dates are made up for the demo and say so. They are not the law and not any district's policy.
--   Riverbend Elementary: one student nobody has followed up yet, one with a letter waiting for a second person, and one
--   with a call, a delivered letter, a plan and a referral file to review. One removal waits for Student Services, and one
--   conference is due.
-- It only adds rows, and adds nothing the second time.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'd0000000-0000-0000-0000-000000000041'; csl uuid := 'd0000000-0000-0000-0000-000000000040';
  ray uuid := 'd2000000-0000-0000-0000-000000000004'; ap uuid := 'd2000000-0000-0000-0000-000000000001';
  silas uuid := 'd5100000-0000-0000-0000-000000000064'; opal uuid := 'd5100000-0000-0000-0000-000000000086'; abel uuid := 'd5100000-0000-0000-0000-000000000083';
  k text := 'fb000000-0000-0000-0000-0000000000'; pol text := 'Made up for the demo: Demo Attendance Plan, page 2'; code text := 'Made up for the demo: Demo Student Code of Conduct, page 7';
  en uuid; es uuid; fo uuid; fa uuid; l1 uuid; act uuid; r record; today date; body text;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'student_limits') then return; end if;
  if not exists (select 1 from students where org_id = t and id = abel) or not exists (select 1 from attendance_codes where org_id = t) then
    raise notice 'Load demo_students.sql and demo_sis.sql first; skipping attendance follow-up.'; return;
  end if;
  if exists (select 1 from student_limits where org_id = t) then return; end if;
  today := _access_today();

  insert into student_limits (id, area, kind, label, source, basis, read_on, absences, within_days, step, due_days, day_kind, status, entered_by, entered_at, confirmed_by, confirmed_at) values
    ((k || '01')::uuid, 'attendance', 'mark', '4 absences', 'District policy', pol, today - 60, 4, 30, 'Notice', 5, 'school', 'Confirmed', dir, now() - interval '60 days', csl, now() - interval '58 days'),
    ((k || '02')::uuid, 'attendance', 'mark', '7 absences', 'District policy', pol, today - 60, 7, null, 'Prevention plan', 10, 'school', 'Confirmed', dir, now() - interval '60 days', csl, now() - interval '58 days'),
    ((k || '03')::uuid, 'attendance', 'mark', '6 absences', 'District policy', pol, today - 3, 6, 30, 'Meeting', null, null, 'Not confirmed', dir, now() - interval '3 days', null, null);
  insert into student_limits (id, area, kind, label, source, basis, read_on, status, entered_by, entered_at, confirmed_by, confirmed_at) values
    ((k || '04')::uuid, 'attendance', 'paper', 'Attendance record printed by the campus', 'District policy', pol, today - 60, 'Confirmed', dir, now() - interval '60 days', csl, now() - interval '58 days'),
    ((k || '05')::uuid, 'discipline', 'paper', 'Conference with the student', 'District policy', code, today - 60, 'Confirmed', dir, now() - interval '60 days', csl, now() - interval '58 days');
  update student_limits set actions = '{A04}' where id = (k || '05')::uuid;
  insert into student_limits (id, area, kind, label, source, basis, read_on, actions, grades, days, per, effect, office, step, due_days, day_kind, due_from, repeats, status, entered_by, entered_at, confirmed_by, confirmed_at) values
    ((k || '06')::uuid, 'discipline', 'longest', 'Longest out-of-school suspension', 'District policy', code, today - 60, '{A04}', '{}', 5, 'incident', 'refuse', null, null, null, null, null, false, 'Confirmed', dir, now() - interval '60 days', csl, now() - interval '58 days'),
    ((k || '07')::uuid, 'discipline', 'grades', 'Youngest grades', 'District policy', code, today - 60, '{A04}', '{PK,K,1}', null, null, 'office', 'Student Services', null, null, null, null, false, 'Confirmed', dir, now() - interval '60 days', csl, now() - interval '58 days'),
    ((k || '08')::uuid, 'discipline', 'due', 'Conference with the parent', 'District policy', code, today - 60, '{}', '{}', null, null, null, null, 'Conference', 3, 'school', 'first day', false, 'Confirmed', dir, now() - interval '60 days', csl, now() - interval '58 days'),
    ((k || '09')::uuid, 'discipline', 'due', 'Review a long removal', 'District policy', code, today - 2, '{A03}', '{}', null, null, null, null, 'Review', 5, 'school', 'first day', true, 'Not confirmed', dir, now() - interval '2 days', null, null);

  -- the district's wording, in two languages; no counsel has read it, and each letter says so
  insert into attendance_templates (name, language, title, body, basis, saved_by) values
    ('First notice (demo)', 'en', 'Attendance of {student}', E'{date}\n\nDear {parent},\n\n{student}, grade {grade}, has been absent from {campus} {absences} days this school year with no note: {days}.\n\nPlease call the campus attendance office so we can help. If you have a note for any of these days, send it in.\n\nThis is a sample letter in the demo district.', 'Made up for the demo', dir) returning id into en;
  insert into attendance_templates (name, language, title, body, basis, saved_by) values
    ('First notice (demo)', 'es', 'Asistencia de {student}', E'{date}\n\nEstimado(a) {parent}:\n\n{student}, grado {grade}, ha faltado a {campus} {absences} días este año escolar sin una nota: {days}.\n\nLlame a la oficina de asistencia de la escuela para que podamos ayudarle. Si tiene una nota para alguno de estos días, envíela.\n\nEsta es una carta de muestra del distrito de demostración.', 'Made up for the demo', dir) returning id into es;

  -- more absences on days that have no office entry
  insert into attendance (student, day, class, code, source, taken_by, org_id)
    select x.s, d.day, null, 'A', 'office', ray, t from (values (silas, 6), (opal, 6), (abel, 10)) x(s, n)
      join (select day, row_number() over (order by day desc) rn from school_days where org_id = t and kind = 'instruction' and campus is null and day < today) d on d.rn between 2 and x.n
    on conflict do nothing;

  -- Opal: a letter Ray wrote, waiting for someone else
  insert into attendance_follow_ups (student, opened_by, opened_on, owner, next_step, next_on) values (opal, ray, today - 1, ray, 'Get the letter approved and out', today + 1) returning id into fo;
  insert into attendance_steps (follow_up, kind, done_on, note_enc, done_by) values (fo, 'Call', today - 1, sis_encrypt('Demo note: left a message with the grandmother; will call again after 4.'), ray);
  select body_ into body from (select _fill(a.body, jsonb_build_object('date', to_char(today, 'FMMonth FMDD, YYYY'), 'parent', 'Finn Morales', 'student', 'Opal Morales', 'grade', '3', 'campus', 'Riverbend Elementary (demo)',
      'absences', (select count(*) from _unexcused_days(array[opal], _year_start())), 'days', (select string_agg(to_char(u.day, 'FMMon FMDD, YYYY'), '; ' order by u.day) from _unexcused_days(array[opal], _year_start()) u))) body_ from attendance_templates a where a.id = en) q;
  insert into attendance_letters (follow_up, student, guardian, template, title, language, body_enc, drafted_by, drafted_at)
    values (fo, opal, 'd6100000-0000-0000-0000-000000000086', en, 'Attendance of Opal Morales', 'en', sis_encrypt(body), ray, now() - interval '20 hours');

  -- Abel: a call, a letter that went out, a plan, and a file for a second person to read
  insert into attendance_follow_ups (student, opened_by, opened_on, owner, next_step, next_on) values (abel, ray, today - 9, ray, 'Look at attendance again', today + 8) returning id into fa;
  insert into attendance_letters (follow_up, student, guardian, template, title, language, body_enc, status, drafted_by, drafted_at, approved_by, approved_at, sha256, delivered_on, delivered_how, delivered_by)
    values (fa, abel, 'd6100000-0000-0000-0000-000000000083', en, 'Attendance of Abel Meyer', 'en', sis_encrypt('Demo letter: please call the campus attendance office about the days your child was away.'), 'Delivered', ray, now() - interval '8 days', ap, now() - interval '7 days',
            encode(sha256(convert_to(E'Attendance of Abel Meyer\nDemo letter: please call the campus attendance office about the days your child was away.', 'UTF8')), 'hex'), today - 6, 'Mail', ray) returning id into l1;
  insert into attendance_steps (follow_up, kind, letter, done_on, note_enc, done_by, created_at) values
    (fa, 'Call', null, today - 9, sis_encrypt('Demo note: the parent works nights and the bus comes before they are home.'), ray, now() - interval '9 days'),
    (fa, 'Notice', l1, today - 6, sis_encrypt('Letter "Attendance of Abel Meyer": mail'), ray, now() - interval '6 days'),
    (fa, 'Prevention plan', null, today, sis_encrypt('Demo plan: a neighbor brings the student for two weeks; the counselor checks in each Monday; we look again in eight days.'), ray, now());
  insert into attendance_packets (follow_up, student, prepared_by) values (fa, abel, ray);

  -- Discipline: the open cafeteria incident has a removal waiting, and the last one there has a conference due
  for r in select i.id, s.student from discipline_incidents i join discipline_students s on s.incident = i.id and s.role = 'involved' where i.org_id = t and i.id = 'dc000000-0000-0000-0000-000000000001' order by s.student desc limit 1 loop
    insert into discipline_requests (incident, student, action_code, starts_on, days, notes_enc, why, office, asked_by, asked_at)
      select r.id, r.student, 'A04', today + 1, 1, sis_encrypt('Demo note: asked for after a second shove the same day.'), _limit_says(l), 'Student Services', ap, now() - interval '3 hours' from student_limits l where l.id = (k || '07')::uuid;
    insert into discipline_papers (request, limit_id, dated, kept_at, added_by) select q.id, (k || '05')::uuid, today, 'Front office file (demo)', ap from discipline_requests q where q.incident = r.id;
  end loop;
  select a.id into act from discipline_actions a where a.incident = 'dc000000-0000-0000-0000-000000000001' order by a.decided_at limit 1;
  if act is not null then insert into discipline_due (action, limit_id, counted_from, due_on) values (act, (k || '08')::uuid, today, today + 1); end if;
end $seed$;
