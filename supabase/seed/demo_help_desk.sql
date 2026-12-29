-- Demo district: the help desk, how-to guides, the staff directory and links to other systems (0358, 0359).
-- Synthetic only; never run in a real district. Run after demo.sql, demo_it.sql and demo_campus.sql.
--   Demo Teacher sent IT two tickets: one waits on an answer, one is fixed and can be closed or opened again.
--   Six guides staff can read, one waiting for the IT Director's approval and one sent back to the Help Desk Clerk.
--   Work phones (555 numbers) and rooms (Demo Teacher's is Room 204, so "it's cold in my room" has one to find); one person left out of the directory, who shows only to Human Resources.
--   Five links: three for everyone, one for a campus's teachers, one for one department. Their addresses are made up.
-- Only adds rows. Safe to run again: each row is looked for first.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'd0000000-0000-0000-0000-000000000014'; tech uuid := 'd0000000-0000-0000-0000-000000000016'; clerk uuid := 'd0000000-0000-0000-0000-000000000018';
  teacher uuid := 'd0000000-0000-0000-0000-000000000012'; hrdir uuid := 'd0000000-0000-0000-0000-00000000000f'; hrspec uuid := 'd0000000-0000-0000-0000-000000000010';
  x record; g uuid; tid text; loc uuid;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_tables where tablename = 'staff_guides') then return; end if;
  if not exists (select 1 from people where org_id = t and id = dir) or not exists (select 1 from people where org_id = t and id = teacher) then
    raise notice 'Load demo.sql and demo_it.sql first; skipping the help desk.'; return;
  end if;

  -- ---------- tickets a teacher sent
  select id into loc from records where org_id = t and kind = 'location' and key = 'RBE';
  if not exists (select 1 from it_tickets where org_id = t and requester_person = teacher and title = 'Sound cuts out on the classroom display') then
    insert into it_tickets (title, detail, category, priority, status, location, room, requester, requester_person, assigned_to, channel, created_by, created_at, due_at)
      values ('Sound cuts out on the classroom display', 'It stops a few minutes into a video. Restarting the display brings it back.', 'Classroom AV', 'Medium', 'Waiting on requester', loc, 'Room 204',
              'Demo Teacher', teacher, tech, 'Web form', teacher, now() - interval '1 day 3 hours', now() + interval '1 day') returning id into tid;
    insert into it_ticket_replies (ticket, person, from_it, body, at) values
      (tid, tech, true, 'I can come by today. Does it also cut out when you plug the laptop in with the cable, or only over wireless?', now() - interval '3 hours');
  end if;
  if not exists (select 1 from it_tickets where org_id = t and requester_person = teacher and title = 'Can''t print to the workroom copier') then
    insert into it_tickets (title, category, priority, status, location, room, requester, requester_person, assigned_to, channel, created_by, created_at, due_at, resolved_at, resolution, note)
      values ('Can''t print to the workroom copier', 'Printing', 'Low', 'Resolved', loc, 'Workroom', 'Demo Teacher', teacher, tech, 'Web form', teacher,
              now() - interval '4 days', now() - interval '1 day', now() - interval '2 days', 'The copier had moved to a new address. Your laptop now points to it.', 'The copier had moved to a new address. Your laptop now points to it.') returning id into tid;
    insert into it_ticket_replies (ticket, person, from_it, body, at) values
      (tid, teacher, false, 'It says the printer is offline. Other people can print.', now() - interval '3 days'),
      (tid, tech, true, 'Thanks. I''ll reset the connection from here. No need to bring the laptop.', now() - interval '2 days 4 hours');
  end if;

  -- ---------- guides
  for x in select * from (values
      ('technology', 'Connect a laptop to the classroom display', 'projector, screen, HDMI, board, TV, mirror', 'Published', clerk, dir, 20,
       E'1. Turn the display on and wait for the home screen.\n2. Plug the HDMI cable into the laptop.\n3. Press the Windows key and P together, then choose Duplicate.\n4. If there is no picture, press Input on the display until it says HDMI 1.\n\nNo sound? Click the speaker at the bottom right of the laptop and choose the display''s name.'),
      ('technology', 'Reset your own password', 'locked out, login, sign in, forgot', 'Published', tech, dir, 34,
       E'1. On the sign-in page, choose "Forgot my password".\n2. Enter your work email.\n3. Follow the steps on your second sign-in device.\n4. Pick a new password you don''t use anywhere else.\n\nNever send your password to anyone, IT included. If you no longer have your second device, send a ticket and choose "Account and access".'),
      ('technology', 'Join the staff wireless network', 'wifi, wi-fi, internet, connect', 'Published', clerk, dir, 41,
       E'1. Open the wireless settings on your device.\n2. Choose the staff network, not the guest one.\n3. Sign in with your work email and password.\n4. If it asks whether to trust the network, check that the name matches step 2 first.'),
      ('technology', 'Clear a paper jam in a classroom printer', 'printer, printing, copier, stuck', 'Published', clerk, dir, 12,
       E'1. Turn the printer off and wait for the parts to cool.\n2. Open the front door and pull the paper out slowly, in the direction it was going.\n3. Close the door and turn the printer on.\n4. If it jams again in the same place, stop and send a ticket with the printer''s tag number.'),
      ('technology', 'Turn on captions in a video meeting', 'accessibility, subtitles, meeting', 'Waiting', clerk, null, 0,
       E'1. Join the meeting.\n2. Open the menu with three dots.\n3. Choose Captions, then your language.\nEveryone turns captions on for themselves.'),
      ('technology', 'Borrow a loaner laptop', 'spare, loan, repair', 'Sent back', clerk, dir, 0,
       E'1. Ask the front office for a loaner.\n2. Sign the card.\n3. Bring it back when yours is ready.'),
      ('human_resources', 'Change your name after a legal name change', 'marriage, married name, new name, ID card', 'Published', hrspec, hrdir, 6,
       E'1. Bring your new papers to Human Resources in person. Don''t email them.\n2. Human Resources changes your record, and payroll follows it.\n3. Your work email changes on the date you pick.\n4. Ask for a new badge at the front desk.'),
      ('maintenance', 'What to do when a room is too hot or too cold', 'temperature, heat, AC, air conditioning, thermostat', 'Published', 'd0000000-0000-0000-0000-000000000009'::uuid, 'd0000000-0000-0000-0000-000000000006'::uuid, 15,
       E'1. Check that nothing blocks the vents, such as shelves or curtains.\n2. Close outside doors and windows.\n3. Wait 20 minutes. The system adjusts a room slowly.\n4. Still wrong? Send a work order with the room number and how it feels. Say so if a student or staff member needs a steady temperature for their health, without naming them.'))
      v(dep, title, names, st, by_, ok_, helped, body) loop
    continue when exists (select 1 from staff_guide_versions v join staff_guides y on y.id = v.guide where v.org_id = t and y.department = x.dep and v.title = x.title);
    insert into staff_guides (department, created_by, created_at) values (x.dep, x.by_, now() - interval '30 days') returning id into g;
    insert into staff_guide_versions (guide, title, keywords, body, status, written_by, written_at, decided_by, decided_at, reason)
      values (g, x.title, x.names, x.body, x.st, x.by_, now() - interval '30 days', x.ok_, case when x.ok_ is not null then now() - interval '29 days' end,
              case when x.st = 'Sent back' then 'Say where the card is and how long someone may keep the loaner.' end);
    -- People who said it helped: real rows from the demo's own staff, so the count is what it says
    insert into staff_guide_marks (guide, person, helped, before_ticket, at)
      select g, p.id, true, p.k % 3 = 0, now() - make_interval(days => (p.k % 25)::int) from (select id, row_number() over (order by id) k from people where org_id = t and active and level between 1 and 4 and id <> teacher) p where p.k <= x.helped;
  end loop;

  -- ---------- work phones and rooms: 555 numbers, which reach nobody
  insert into staff_contacts (person, work_phone, extension, room, updated_by)
    select p.id, '(555) 555-0' || (100 + row_number() over (order by p.id)), (4100 + row_number() over (order by p.id))::text,
           case when p.id = teacher then 'Room 204' when p.title like 'Teacher%' then 'Room ' || (100 + row_number() over (order by p.id)) when p.title like 'Principal%' then 'Front office' else 'Administration, office ' || (10 + row_number() over (order by p.id)) end, hrspec
      from people p where p.org_id = t and p.active and p.level between 1 and 5 and p.title is not null and p.title <> 'Substitute' and p.id <> 'd1000000-0000-0000-0000-000000000009'
    on conflict (person) do nothing;
  insert into staff_directory_left_out (person, by_) select id, hrdir from people where org_id = t and id = 'd1000000-0000-0000-0000-000000000009' on conflict do nothing;   -- a made-up teacher at Lakeview Middle

  -- ---------- links
  for x in select * from (values
      ('Library catalog', 'https://library.demo-district.example/', 'Find and hold books and class sets', '{}'::text[], '{}'::text[], '{}'::text[], 10),
      ('Staff email', 'https://mail.demo-district.example/', 'Work email on the web', '{}', '{}', '{}', 5),
      ('Lunch menus', 'https://menus.demo-district.example/', 'What is served this week', '{}', '{}', '{}', 30),
      ('Reading assessments', 'https://reading.demo-district.example/', 'Riverbend''s reading checks', '{}', '{campus_rbe}', '{Teacher}', 20),
      ('Network monitor', 'https://monitor.demo-district.example/', 'Live view of the district network', '{technology}', '{}', '{}', 40)) v(name, address, about, deps, camps, jobs, sort) loop
    continue when exists (select 1 from district_links where org_id = t and lower(name) = lower(x.name));
    insert into district_links (name, address, about, departments, campuses, jobs, sort, saved_by, saved_at) values (x.name, x.address, x.about, x.deps, x.camps, x.jobs, x.sort, dir, now() - interval '12 days');
  end loop;
end $seed$;
