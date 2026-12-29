-- Demo: courses for staff (0409). A safety course that counts for a district practice, a short welcome course, and a draft.
-- It only adds rows, and running it again adds nothing. Every word is made up for the demo.
do $do$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; hr uuid := 'd0000000-0000-0000-0000-000000000010';
  lift uuid := 'dc000000-0000-0000-0000-000000000001'; hello uuid := 'dc000000-0000-0000-0000-000000000002'; heat uuid := 'dc000000-0000-0000-0000-000000000003';
  who uuid; n int := 0; on_ timestamptz; tr uuid; sc int;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from staff_courses where id = lift) then return; end if;
  insert into training_requirements (id, title, basis, audience, due_month, due_day, renews, sort, org_id) values ('LIFTING', 'Lifting and ladders', 'District practice', 'All staff', 3, 1, 'Yearly', 70, t) on conflict (org_id, id) do nothing;
  insert into staff_courses (id, title, about, minutes, requirement, pass_mark, status, created_by, created_at, org_id) values
    (lift, 'Lifting and ladders', 'How to move boxes, chairs and yourself without getting hurt.', 8, 'LIFTING', 75, 'Open', hr, now() - interval '40 days', t),
    (hello, 'Your first week', 'Where to find your pay, your leave and help.', 5, null, 0, 'Open', hr, now() - interval '35 days', t),
    (heat, 'Working in the heat', 'For crews outside from May to September.', 10, null, 80, 'Draft', hr, now() - interval '3 days', t);
  insert into staff_course_steps (id, course, seq, kind, title, body, choices, answer, why, org_id) values
    ('dc100000-0000-0000-0000-000000000001', lift, 1, 'read', 'Before you lift', E'Look at the load and the path first.\n\n- Is it heavier than you can hold close to your body? Get a cart or a second person.\n- Is the way clear, with the door already open?\n- Can it be two trips?', null, null, null, t),
    ('dc100000-0000-0000-0000-000000000002', lift, 2, 'check', 'A box of paper is on the floor. What comes first?', null, '["Bend at the waist and pull", "Look at the path and test the weight", "Lift it quickly so it is over with"]', 2, 'A quick look tells you whether you need a cart.', t),
    ('dc100000-0000-0000-0000-000000000003', lift, 3, 'check', 'Where should the load be while you carry it?', null, '["Close to your body", "At arm''s length", "Above your shoulders"]', 1, 'The closer it is, the less your back has to hold.', t),
    ('dc100000-0000-0000-0000-000000000004', lift, 4, 'read', 'Ladders, not chairs', E'Use a ladder or a step stool to hang something on a wall. A rolling chair is never a ladder.\n\nKeep both feet and one hand on the ladder, and climb down to move it.', null, null, null, t),
    ('dc100000-0000-0000-0000-000000000005', lift, 5, 'check', 'You need to hang a poster and the step stool is in another room. What do you do?', null, '["Stand on a desk", "Stand on a rolling chair while someone holds it", "Go get the step stool"]', 3, 'It takes two minutes, and a fall can take months.', t),
    ('dc100000-0000-0000-0000-000000000006', lift, 6, 'check', 'You feel a sharp pain while lifting. What now?', null, '["Finish the job, then rest", "Stop, and tell your supervisor the same day", "Wait a week to see if it goes away"]', 2, 'Telling someone the same day gets you help sooner.', t),
    ('dc200000-0000-0000-0000-000000000001', hello, 1, 'read', 'Your pay and leave', 'My day shows your next payday, your leave and your schedule. My HR explains how your pay is figured.', null, null, null, t),
    ('dc200000-0000-0000-0000-000000000002', hello, 2, 'read', 'When something breaks', 'Ask for a repair or for help with your computer from My day. You can add a photo.', null, null, null, t),
    ('dc200000-0000-0000-0000-000000000003', hello, 3, 'check', 'Where do you ask for a day off?', null, '["My day", "A paper form in the front office", "An email to payroll"]', 1, 'Request leave is at the top of My day.', t),
    ('dc300000-0000-0000-0000-000000000001', heat, 1, 'read', 'Water, rest and shade', 'Drink before you are thirsty, and take your breaks in the shade.', null, null, null, t);
  -- Some people have finished, one was below the mark, and one is partway
  for who in select p.id from people p where p.org_id = t and p.active and p.id not in ('d0000000-0000-0000-0000-000000000012') order by p.id limit 14 loop
    n := n + 1; on_ := now() - make_interval(days => 34 - n * 2); sc := case when n = 9 then 50 when n % 3 = 0 then 75 else 100 end;
    if n = 14 then
      insert into staff_course_tries (course, person, started_at, done, org_id) values (lift, who, now() - interval '1 day', '{"dc100000-0000-0000-0000-000000000001": {}, "dc100000-0000-0000-0000-000000000002": {"choice": 2}}', t);
    else
      insert into staff_course_tries (course, person, started_at, done, score, passed, finished_at, org_id) values (lift, who, on_, jsonb_build_object('dc100000-0000-0000-0000-000000000001', '{}'::jsonb, 'dc100000-0000-0000-0000-000000000004', '{}'::jsonb,
          'dc100000-0000-0000-0000-000000000002', jsonb_build_object('choice', 2), 'dc100000-0000-0000-0000-000000000003', jsonb_build_object('choice', 1),
          'dc100000-0000-0000-0000-000000000005', jsonb_build_object('choice', case when sc = 50 then 1 else 3 end), 'dc100000-0000-0000-0000-000000000006', jsonb_build_object('choice', case when sc = 100 then 2 else 1 end)),
        sc, sc >= 75, on_ + interval '9 minutes', t) returning id into tr;
      if sc >= 75 then insert into training_records (person, requirement, completed_on, source, external_id, org_id) values (who, 'LIFTING', on_::date, 'K12 Stack course', 'course:' || tr, t); end if;
    end if;
  end loop;
end $do$;

-- Training sessions (0835): two to come, one of them full with someone waiting, and one that is over with its hours. All made up.
do $do$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; hr uuid := 'd0000000-0000-0000-0000-000000000010'; prin uuid := 'd1000000-0000-0000-0000-000000000001'; teacher uuid := 'd0000000-0000-0000-0000-000000000012';
  coun uuid := 'd2000000-0000-0000-0000-000000000002'; clerk uuid := 'd2000000-0000-0000-0000-000000000004'; monday timestamp := date_trunc('week', now() at time zone 'America/Chicago');
  reading uuid := 'dc400000-0000-0000-0000-000000000001'; bleed uuid := 'dc400000-0000-0000-0000-000000000002'; talks uuid := 'dc400000-0000-0000-0000-000000000003';
begin
  if to_regclass('public.training_sessions') is null then return; end if;
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from training_sessions where id = reading) or (select count(*) from people where id in (hr, prin, teacher, coun, clerk)) < 5 then return; end if;
  insert into training_sessions (id, title, about, place, starts_at, ends_at, seats, hours, leader, code, status, created_by, org_id) values
    (reading, 'Small-group reading, in practice', 'Plan next week''s groups with your own class list. Bring the list and one book you use.', 'Riverbend Elementary, library', (monday + interval '8 days 15 hours 45 minutes') at time zone 'America/Chicago', (monday + interval '8 days 17 hours 15 minutes') at time zone 'America/Chicago', 12, 1.5, prin, '204618', 'Open', prin, t),
    (bleed, 'Bleeding control, hands on', 'Practice with the kits in every building. Wear something you can kneel in.', 'Central office, training room', (monday + interval '15 days 9 hours') at time zone 'America/Chicago', (monday + interval '15 days 11 hours') at time zone 'America/Chicago', 2, 2, hr, '731905', 'Open', hr, t),
    (talks, 'Number talks', 'Ten minutes a day that get students explaining their thinking.', 'Online', (monday - interval '13 days' + interval '15 hours 45 minutes') at time zone 'America/Chicago', (monday - interval '13 days' + interval '16 hours 45 minutes') at time zone 'America/Chicago', null, 1, prin, '558120', 'Finished', prin, t);
  insert into training_signups (session, person, state, asked_at, here_at, here_by, org_id) values
    (reading, teacher, 'In', now() - interval '3 days', null, null, t), (reading, coun, 'In', now() - interval '2 days', null, null, t),
    (bleed, coun, 'In', now() - interval '4 days', null, null, t), (bleed, prin, 'In', now() - interval '3 days', null, null, t), (bleed, clerk, 'Waiting', now() - interval '1 day', null, null, t),
    (talks, teacher, 'In', now() - interval '30 days', (monday - interval '13 days' + interval '15 hours 50 minutes') at time zone 'America/Chicago', prin, t), (talks, coun, 'In', now() - interval '29 days', null, null, t);
end $do$;
