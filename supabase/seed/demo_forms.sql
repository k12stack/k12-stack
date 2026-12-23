-- Demo district: forms (0376). Synthetic only; never run in a real district. Run after demo.sql, demo_it.sql, demo_campus.sql,
-- demo_students.sql, demo_learning.sql and demo_sis.sql.
--   A field trip consent to one grade 3 class: five families said yes, one said no, one changed a yes to a no, the rest haven't answered.
--   A staff equipment request that goes to a supervisor and then to Technology: one waits for the principal, one is approved.
--   A form from Riverbend Elementary's office that waits for a second person before it goes out.
-- It turns on forms to families for the demo district, only adds rows, and adds them once.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; teacher uuid := 'd0000000-0000-0000-0000-000000000012'; principal uuid := 'd1000000-0000-0000-0000-000000000001'; office uuid := 'd2000000-0000-0000-0000-000000000003';
  counselor uuid := 'd2000000-0000-0000-0000-000000000002'; helpdesk uuid := 'd0000000-0000-0000-0000-000000000018'; it uuid := 'd0000000-0000-0000-0000-000000000014';
  trip uuid := 'f7600000-0000-0000-0000-000000000001'; trip1 uuid := 'f7610000-0000-0000-0000-000000000001'; kit uuid := 'f7600000-0000-0000-0000-000000000002'; kit1 uuid := 'f7610000-0000-0000-0000-000000000002';
  club uuid := 'f7600000-0000-0000-0000-000000000003'; club1 uuid := 'f7610000-0000-0000-0000-000000000003';
  cls uuid; x record; n int := 0; a uuid; b uuid; yes jsonb := '{"lunch": "School lunch", "medicine": "No"}'; secs jsonb;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_proc where proname = 'save_form') or not exists (select 1 from people where org_id = t and id = office) or not exists (select 1 from people where org_id = t and id = it) then
    raise notice 'Load demo.sql, demo_it.sql and demo_campus.sql on a database with 0376 first; skipping forms.'; return; end if;
  if exists (select 1 from forms where id = kit) then return; end if;

  -- The equipment request
  secs := '[{"title": "What you need", "questions": [
     {"id": "item", "kind": "choice", "label": "What do you need?", "required": true, "choices": ["Document camera", "Headphones", "Extra charger", "Something else"]},
     {"id": "other", "kind": "short", "label": "What is it?", "required": true, "show_if": {"q": "item", "is": "Something else"}},
     {"id": "how_many", "kind": "number", "label": "How many?", "required": true},
     {"id": "needed_by", "kind": "date", "label": "When do you need it?", "required": false},
     {"id": "why", "kind": "long", "label": "How will students or staff use it?", "required": true, "help": "One or two sentences."},
     {"id": "photo", "kind": "file", "label": "A photo or a quote, if you have one", "required": false}]}]';
  insert into forms (id, unit, title, made_by, made_at, org_id) values (kit, 'technology', 'Classroom equipment request', helpdesk, now() - interval '20 days', t);
  insert into form_versions (id, form, no, status, title, intro, audience, many, staff_to, route, sections, flags, sha256, made_by, made_at, decided_by, decided_at, org_id)
    values (kit1, kit, 1, 'Approved', 'Classroom equipment request', 'Ask Technology for small classroom equipment. Your supervisor approves first, then Technology.', 'staff', true, '{"everyone": true}', '{supervisor,department_head}', secs, _form_flags(secs),
      encode(sha256(convert_to(secs::text, 'UTF8')), 'hex'), helpdesk, now() - interval '20 days', it, now() - interval '19 days', t);
  update forms set live = kit1, told_at = now() - interval '19 days' where id = kit;
  insert into form_answers (form, version, person, answers, how, status, at, org_id) values (kit, kit1, counselor, '{"item": "Headphones", "how_many": "6", "why": "Small group reading in the counseling room."}', 'Signed in', 'Approved', now() - interval '9 days', t) returning id into a;
  insert into form_steps (answer, step, role, person, status, decided_by, decided_at, org_id) values (a, 1, 'supervisor', principal, 'Approved', principal, now() - interval '8 days', t), (a, 2, 'department_head', it, 'Approved', it, now() - interval '7 days', t);
  insert into form_answers (form, version, person, answers, how, status, at, org_id) values (kit, kit1, teacher, '{"item": "Document camera", "how_many": "1", "why": "Showing worked problems to the whole class."}', 'Signed in', 'Waiting', now() - interval '1 day', t) returning id into a;
  insert into form_steps (answer, step, role, person, org_id) values (a, 1, 'supervisor', principal, t), (a, 2, 'department_head', it, t);

  -- One that waits for a second person
  secs := '[{"title": "Your evening", "questions": [{"id": "evening", "kind": "choice", "label": "Which evening can you help?", "required": true, "choices": ["Tuesday", "Wednesday", "Either one"]}, {"id": "note", "kind": "long", "label": "Anything we should plan around?"}]}]';
  insert into forms (id, unit, title, made_by, made_at, org_id) values (club, 'campus_rbe', 'Helping at the spring open house', office, now() - interval '2 days', t);
  insert into form_versions (id, form, no, status, title, intro, audience, staff_to, sections, made_by, made_at, org_id)
    values (club1, club, 1, 'Waiting', 'Helping at the spring open house', 'Tell the office which evening you can help.', 'staff', '{"units": ["campus_rbe"]}', secs, office, now() - interval '2 days', t);

  -- The field trip. It needs the classes from demo_learning.sql and the key from demo_sis.sql.
  select c.id into cls from classes c join class_staff s on s.class = c.id and s.person = teacher where c.org_id = t and c.name like 'Math, Grade 3%' limit 1;
  if cls is null then raise notice 'Load demo_learning.sql first; skipping the field trip form.'; return; end if;
  begin perform sis_encrypt('x'); exception when others then raise notice 'Load demo_sis.sql first, which sets the encryption key; skipping the field trip form.'; return; end;
  update settings set value = 'true' where org_id = t and key = 'forms_to_families' and value = 'false' and set_by is null;
  secs := '[{"title": "The day", "questions": [
     {"id": "lunch", "kind": "choice", "label": "What will your student eat?", "required": true, "choices": ["School lunch", "Lunch from home"]}]},
    {"title": "Keeping your student well", "questions": [
     {"id": "medicine", "kind": "yesno", "label": "Does your student need medicine during the trip?", "required": true},
     {"id": "medicine_what", "kind": "long", "label": "What medicine, and when?", "required": true, "help": "The nurse and the teacher read this.", "show_if": {"q": "medicine", "is": "Yes"}},
     {"id": "ride", "kind": "short", "label": "A phone number for the day of the trip"}]}]';
  insert into forms (id, unit, title, made_by, made_at, org_id) values (trip, 'campus_rbe', 'Grade 3 science museum trip', teacher, now() - interval '6 days', t);
  insert into form_versions (id, form, no, status, title, intro, audience, consent, opens_on, closes_on, family_to, sections, flags, sha256, made_by, made_at, decided_by, decided_at, org_id)
    values (trip1, trip, 1, 'Approved', 'Grade 3 science museum trip', 'Our class is going to a science museum by school bus, and back before the end of the school day. (Demo)', 'families', 'My student may go on this trip.', current_date - 5, current_date + 9,
      jsonb_build_object('campuses', '["campus_rbe"]'::jsonb, 'classes', jsonb_build_array(cls)), secs, _form_flags(secs), encode(sha256(convert_to(secs::text, 'UTF8')), 'hex'), teacher, now() - interval '6 days', principal, now() - interval '5 days', t);
  update forms set live = trip1, told_at = now() - interval '5 days' where id = trip;
  for x in select distinct on (s.last_name, s.first_name, s.id) s.id student, sg.guardian from class_enrollments e join students s on s.id = e.student join student_guardians sg on sg.student = s.id and sg.active and sg.identity_verified
            where e.class = cls and s.id::text like 'd51%' and _transfer_adult(s.id, sg.guardian) is null order by s.last_name, s.first_name, s.id, sg.is_primary desc limit 7 loop
    n := n + 1;
    insert into form_answers (form, version, guardian, student, says, answers_enc, how, at, org_id) values (trip, trip1, x.guardian, x.student, n <> 6,
      sis_encrypt((case when n = 6 then '{}'::jsonb when n = 2 then '{"lunch": "Lunch from home", "medicine": "Yes", "medicine_what": "An inhaler before running. (Demo)"}'::jsonb else yes end)::text), 'In the family portal', now() - make_interval(hours => 110 - n * 9), t) returning id into b;
    if n = 7 then
      insert into form_answers (form, version, guardian, student, says, answers_enc, replaces, how, at, org_id) values (trip, trip1, x.guardian, x.student, false, sis_encrypt('{}'), b, 'In the family portal', now() - interval '20 hours', t); end if;
  end loop;
end $seed$;
