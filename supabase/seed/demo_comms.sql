-- Demo district: the Communications Stack (Wave 1, CM-06). Synthetic only; never run in a real district.
-- Run after demo_students.sql (it messages the demo families).
-- Shows: a Director and a Specialist in Communications, a message waiting for approval (the drafter can't approve
-- it), a sent message with its delivery report and one failed delivery, two saved audiences, an approved lockout alert
-- the Director may send, and a Spanish version of a family message waiting for a person to approve it.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'da000000-0000-0000-0000-000000000001';
  spec uuid := 'da000000-0000-0000-0000-000000000002';
  m1 text; m2 text; m3 text;
begin
  perform set_config('k12.org', t::text, true);
  insert into org_units (id, name, kind, reports_to, org_id) values ('communications', 'Communications', 'department', 'cco', t) on conflict do nothing;
  insert into department_stacks (department_id, stack_id, org_id) values ('communications', 'communications', t) on conflict do nothing;
  insert into org_stacks (org_id, stack_id) values (t, 'communications') on conflict do nothing;
  insert into people (id, full_name, title, level, email, demo, org_id) values
    (dir, 'Morgan Ellis', 'Director of Communications', 3, 'morgan.ellis@demo.example', true, t),
    (spec, 'Jamie Park', 'Communications Specialist', 2, 'jamie.park@demo.example', true, t)
  on conflict (id) do nothing;
  update org_units set head_person = dir where org_id = t and id = 'communications';
  insert into role_assignments (person_id, department_id, role, org_id) values
    (dir, 'communications', 'Director', t), (spec, 'communications', 'Specialist', t)
  on conflict (person_id, department_id) do nothing;
  update authority_rules set department = 'communications'
   where org_id = t and action in ('communications.message.district', 'communications.message.approve', 'communications.alert.template')
     and department is null;   -- Human Resources' own all-staff row (0560) keeps its department
  -- Human Resources' Managers and its chief message all staff too (0560, the owner's "Let HR reach all staff").
  insert into authority_rules (action, role_min, note, department, org_id)
  select 'communications.message.district', 'Manager', 'Human Resources: Manager and above send to all staff', 'human_resources', t
   where exists (select 1 from org_units where org_id = t and id = 'human_resources')
     and not exists (select 1 from authority_rules where org_id = t and action = 'communications.message.district' and department = 'human_resources');
  update settings set value = '["morgan.ellis@demo.example"]' where org_id = t and key = 'comm_alert_senders';

  -- The demo logins come before the early return below. demo.sql clears every login it does not list each time the
  -- demo is loaded, so a login added only on the first load is gone after the second, and nobody can open this stack.
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('comm_director', 'Communications Stack',
     'Approve messages others drafted, send an approved emergency alert, and see every delivery.', dir, 90, 'communications', 'Director of Communications', true),
    ('comm_specialist', 'Communications Stack',
     'Draft messages and alerts. Anything over the approval size waits for someone else.', spec, 91, 'communications', 'Communications Specialist', false)
  on conflict (key) do nothing;

  if exists (select 1 from comm_messages where org_id = t) then return; end if;

  insert into comm_audiences (name, kind, ref, saved_by, org_id) values
    ('All staff', 'staff_all', null, dir, t), ('Riverbend families', 'guardians_campus', 'RBE', spec, t);

  -- Sent: a staff notice, delivered in the app and by email
  insert into comm_messages (title, body, audience, ref, status, drafted_by, approved_by, approved_at, sent_at, recipients, org_id)
    values ('Winter break schedule', 'Offices close December 21 and reopen January 5. Payroll runs on its normal date.', 'staff_department', 'accounts_payable',
            'Sent', spec, dir, now() - interval '3 days', now() - interval '3 days', 3, t) returning id into m1;
  insert into comm_message_versions (message, language, title, body, drafted_by, approved_by, approved_at, org_id)
    values (m1, 'en', 'Winter break schedule', 'Offices close December 21 and reopen January 5. Payroll runs on its normal date.', spec, spec, now() - interval '3 days', t);
  insert into comm_deliveries (message, recipient, kind, channel, language, status, at, org_id)
    select m1, a.person_id, 'staff', c, 'en', 'Sent', now() - interval '3 days', t
      from role_assignments a, unnest(array['inapp', 'email']) c where a.org_id = t and a.department_id = 'accounts_payable';
  insert into comm_deliveries (message, recipient, kind, channel, language, status, reason, at, org_id)
    values (m1, spec, 'staff', 'email', 'en', 'Failed', 'The mailbox refused it (demo).', now() - interval '3 days', t);

  -- Waiting: a family message to Riverbend, more than the approval size, drafted by the Specialist
  insert into comm_messages (title, body, audience, ref, status, drafted_by, recipients, org_id)
    values ('Riverbend picture day', 'Picture day is Monday. Order forms went home in folders.', 'guardians_campus', 'RBE',
            'Awaiting approval', spec, 30, t) returning id into m2;
  insert into comm_message_versions (message, language, title, body, drafted_by, approved_by, approved_at, org_id)
    values (m2, 'en', 'Riverbend picture day', 'Picture day is Monday. Order forms went home in folders.', spec, spec, now(), t);
  insert into comm_message_versions (message, language, title, body, machine, drafted_by, org_id)
    values (m2, 'es', 'Día de fotos en Riverbend', 'El día de fotos es el lunes. Los formularios se enviaron en las carpetas.', true, spec, t);

  -- A draft
  insert into comm_messages (title, body, audience, status, drafted_by, org_id)
    values ('Inclement weather plan', 'How we decide on closures, and how you will hear.', 'staff_all', 'Draft', dir, t) returning id into m3;
  insert into comm_message_versions (message, language, title, body, drafted_by, approved_by, approved_at, org_id)
    values (m3, 'en', 'Inclement weather plan', 'How we decide on closures, and how you will hear.', dir, dir, now(), t);

  insert into alert_templates (id, title, body, written_by, approved_by, approved_at, org_id) values
    ('LOCKOUT', 'Lockout in effect', 'A lockout is in effect at your campus. Stay inside. More information soon.', spec, dir, now() - interval '30 days', t),
    ('CLOSURE', 'District closed today', 'All campuses and offices are closed today. Watch for updates.', spec, null, null, t)
  on conflict do nothing;

end $seed$;
