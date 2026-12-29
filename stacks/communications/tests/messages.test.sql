-- Wave 1, CM-02 to CM-05 (0147): audiences, compose, approve and send, emergency alerts, family messages.
-- Run: core/tests/run.sh stacks/communications/tests/messages.test.sql
\set CORA '00000000-0000-0000-0000-000000000003'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CAMI '00000000-0000-0000-0000-0000000000c3'
\set CLEO '00000000-0000-0000-0000-0000000000c4'
\set DEX  '00000000-0000-0000-0000-0000000000c5'
\set GA   '00000000-0000-0000-0000-0000000000a1'
\set GB   '00000000-0000-0000-0000-0000000000a2'
\set GC   '00000000-0000-0000-0000-0000000000a3'
\set GD   '00000000-0000-0000-0000-0000000000a4'
\set S1   '00000000-0000-0000-0000-0000000000b1'
\set S2   '00000000-0000-0000-0000-0000000000b2'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update organizations set kind = 'district' where id = current_org() and kind <> 'district';

-- ===== Communications department: a Director, a Manager, a Specialist =====
insert into auth.users (id) values (:'CAMI'), (:'CLEO'), (:'DEX');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'CAMI', :'CAMI', 'Cami Cole', 'Communications Manager', 3, 'cami@district.example'),
  (:'CLEO', :'CLEO', 'Cleo Diaz', 'Director of Communications', 3, 'cleo@district.example'),
  (:'DEX', :'DEX', 'Dex Ford', 'Communications Specialist', 2, 'dex@district.example');
update people set email = 'ray@district.example' where id = :'RAY';
insert into org_units (id, name, kind, reports_to) values ('communications', 'Communications', 'department', 'supt');
insert into role_assignments (person_id, department_id, role) values
  (:'CLEO', 'communications', 'Director'), (:'CAMI', 'communications', 'Manager'), (:'DEX', 'communications', 'Specialist');
update authority_rules set department = 'communications'
 where action in ('communications.message.district', 'communications.message.approve', 'communications.alert.template');
update settings set value = '5' where key = 'comm_approval_over';
update settings set value = '["cami@district.example"]' where key = 'comm_alert_senders';

-- ===== Families at Riverbend (location RBE from the fixture) =====
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values
  (:'S1', 'S-1', 'Mia', 'Rivera', '2017-02-01', '3', (select id from records where kind = 'location' and key = 'RBE')),
  (:'S2', 'S-2', 'Eli', 'Rivera', '2020-03-01', 'K', (select id from records where kind = 'location' and key = 'RBE'));
insert into auth.users (id, email, email_confirmed_at) values (:'GA', 'maria@family.example', now());
insert into guardians (id, auth_user_id, full_name, email, language) values
  (:'GA', :'GA', 'Maria Rivera', 'maria@family.example', 'es'),
  (:'GB', null, 'Daniel Rivera', 'daniel@family.example', 'en'),
  (:'GC', null, 'Unverified Uncle', 'uncle@family.example', 'en'),
  (:'GD', null, 'Grandma Bad Address', 'not-an-email', 'en');
insert into student_guardians (student, guardian, relationship, identity_verified, is_primary) values
  (:'S1', :'GA', 'parent', true, true), (:'S1', :'GB', 'parent', true, false), (:'S2', :'GA', 'parent', true, true),
  (:'S1', :'GC', 'acting_as_parent', false, false), (:'S2', :'GD', 'legal_guardian', true, false);
insert into student_restricted_contacts (student, email, reason, set_by) values (:'S1', 'daniel@family.example', 'Reviewed order', :'CORA');

-- ===== CM-02 audiences =====
select t_ok((select count(*) from jsonb_array_elements(_comm_recipients('guardians_campus', 'RBE'))) = 2,
            'Riverbend''s families: Maria and the grandma; not the unverified uncle, not the restricted parent');
select t_ok(not exists (select 1 from jsonb_array_elements(_comm_recipients('guardians_campus', 'RBE')) x
                         where x ->> 'email' in ('daniel@family.example', 'uncle@family.example')),
            'A barred or unverified guardian is in no audience');
select t_ok(not exists (select 1 from jsonb_array_elements(_comm_recipients('guardians_campus', 'RBE')) x where x ? 'address'),
            'No audience carries an address');
select t_ok((select count(*) from jsonb_array_elements(_comm_recipients('staff_department', 'accounts_payable'))) = 3, 'Staff of one department');

set role authenticated;
-- ===== CM-03 compose, approve, send =====
select set_config('request.jwt.claim.sub', :'DEX', false);
select t_ok(not t_allowed(draft_message('Closure', 'Schools close early.', 'staff_all', null, array['inapp', 'sms'])),
            'Texts are refused until the texting rules are supplied (Pause and confirm)');
select set_config('test.m0', draft_message('All staff', 'Early release Friday.', 'staff_all') ->> 'id', false);
select t_ok(not t_allowed(submit_message(current_setting('test.m0'))), 'A Specialist cannot send to all staff');

select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_notification_prefs('communications.message', array['inapp'])), 'Ray turns off email for district messages');

select set_config('request.jwt.claim.sub', :'CAMI', false);
select set_config('test.m1', draft_message('All staff', 'Early release Friday at 1 pm.', 'staff_all') ->> 'id', false);
select t_ok(submit_message(current_setting('test.m1')) ->> 'status' = 'Awaiting approval', 'A message to more than 5 people waits for approval');
select t_ok(not t_allowed(approve_message(current_setting('test.m1'))), 'The drafter cannot approve it');
select set_config('request.jwt.claim.sub', :'CLEO', false);
select t_ok(t_allowed(approve_message(current_setting('test.m1'))), 'Another Manager in Communications approves it, and it goes');
reset role;
select t_ok((select status from comm_messages where id = current_setting('test.m1')) = 'Sent', 'It is sent');
select t_ok(not exists (select 1 from comm_deliveries where message = current_setting('test.m1') and recipient = :'RAY' and channel = 'email')
            and exists (select 1 from comm_deliveries where message = current_setting('test.m1') and recipient = :'RAY' and channel = 'inapp'),
            'Ray''s opt-out is respected: in the app, not by email');
select t_ok(exists (select 1 from events where name = 'communications.message.sent'), 'communications.message.sent is raised');

set role authenticated;
select set_config('request.jwt.claim.sub', :'CAMI', false);
select set_config('test.m2', draft_message('AP team', 'Lunch at noon.', 'staff_department', 'accounts_payable') ->> 'id', false);
select t_ok(submit_message(current_setting('test.m2'), now() + interval '2 days') ->> 'status' = 'Scheduled', 'A small message can be scheduled');
select t_ok(t_allowed(cancel_message(current_setting('test.m2'))), 'and cancelled before it goes');
reset role;
select comm_send_due();
select t_ok(not exists (select 1 from comm_deliveries where message = current_setting('test.m2')), 'A cancelled message delivers nothing');

-- A family message with a bad address: the failure is listed with its reason
set role authenticated;
select set_config('request.jwt.claim.sub', :'CAMI', false);
select set_config('test.m3', draft_message('Eli''s class', 'Picture day Monday.', 'guardians_student', :'S2') ->> 'id', false);
select t_ok(t_allowed(submit_message(current_setting('test.m3'))), 'A message about one student goes to his guardians');
reset role;
select t_ok((select reason from comm_deliveries where message = current_setting('test.m3') and status = 'Failed') = 'No usable email address on file.',
            'A failed delivery is listed with its reason');
select t_ok(exists (select 1 from events where name = 'communications.delivery.failed'), 'and communications.delivery.failed is raised');

-- ===== CM-05 languages =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'CAMI', false);
select set_config('test.m4', draft_message('Mia''s class', 'Field trip forms are due Friday.', 'guardians_student', :'S1') ->> 'id', false);
select t_ok(t_allowed(save_message_version(current_setting('test.m4'), 'es', 'La clase de Mia', 'Los formularios vencen el viernes.', true)),
            'A Spanish version is drafted (by machine)');
select t_ok(t_allowed(submit_message(current_setting('test.m4'))), 'and the message is sent before anyone approves the Spanish');
reset role;
select t_ok((select language from comm_deliveries where message = current_setting('test.m4') and recipient = :'GA') = 'en',
            'An unapproved language version is not sent: Maria gets the English');
select t_ok(not exists (select 1 from comm_deliveries where message = current_setting('test.m4') and recipient = :'GB'),
            'Rights per student: the restricted parent gets nothing about Mia');
set role authenticated;
select set_config('test.m5', draft_message('Mia''s class', 'Field trip Tuesday.', 'guardians_student', :'S1') ->> 'id', false);
select save_message_version(current_setting('test.m5'), 'es', 'La clase de Mia', 'Excursión el martes.', true);
select t_ok(not t_allowed(approve_message_version(current_setting('test.m5'), 'es')), 'Whoever drafted a version does not approve it');
select set_config('request.jwt.claim.sub', :'CLEO', false);
select t_ok(t_allowed(approve_message_version(current_setting('test.m5'), 'es')), 'A person approves the Spanish');
select set_config('request.jwt.claim.sub', :'CAMI', false);
select submit_message(current_setting('test.m5'));
reset role;
select t_ok((select language from comm_deliveries where message = current_setting('test.m5') and recipient = :'GA') = 'es', 'Once approved, Maria gets it in Spanish');
set role authenticated;
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok(jsonb_array_length(my_family_messages()) = 3 and (my_family_messages() -> 0 ->> 'title') = 'La clase de Mia',
            'Maria''s message history in the portal shows what she received, in her language');

-- ===== CM-04 emergency alerts =====
select set_config('request.jwt.claim.sub', :'DEX', false);
select t_ok(t_allowed(save_alert_template('LOCKOUT', 'Lockout in effect', 'A lockout is in effect at your campus. Stay inside.')), 'Dex writes an alert template');
select t_ok(not t_allowed(approve_alert_template('LOCKOUT')), 'and cannot approve his own');
select t_ok(not t_allowed(send_alert('LOCKOUT', 'staff_department', 'accounts_payable')), 'An alert not yet approved cannot be sent');
select set_config('request.jwt.claim.sub', :'CLEO', false);
select t_ok(t_allowed(approve_alert_template('LOCKOUT')), 'Cleo approves it');
select t_ok(not t_allowed(send_alert('LOCKOUT', 'staff_department', 'accounts_payable')), 'Someone not named in the setting is refused');
select set_config('request.jwt.claim.sub', :'CAMI', false);
select t_ok((send_alert('LOCKOUT', 'staff_all', null, true) ->> 'recipients')::int = 1, 'Practice mode reaches only the sender');
select t_ok((send_alert('LOCKOUT', 'staff_department', 'accounts_payable') ->> 'recipients')::int = 3, 'Cami, who is named, sends it with no approval step');
reset role;
select t_ok(exists (select 1 from notifications where person = :'RAY' and topic = 'communications.alert'),
            'An alert reaches the in-app inbox even of someone who turned off district messages');
select t_ok(exists (select 1 from audit_log where action = 'communications.alert.send' and outcome = 'Allowed' and detail like '%cami@district.example to 3 people%'),
            'Every alert is audited with who sent it and how many it reached');

-- ===== 0817: messages that arrive, and a report that says what happened =====
-- The family tests above left Maria with a browser that can take notices, and Ray too; both have quiet hours all day
insert into push_subscriptions (guardian, endpoint, p256dh, auth) values (:'GA', 'https://push.example/maria', repeat('a', 87), repeat('b', 22));
insert into push_subscriptions (person, endpoint, p256dh, auth) values (:'RAY', 'https://push.example/ray', repeat('a', 87), repeat('b', 22));
insert into class_notice_choices (guardian, quiet_from, quiet_to) values (:'GA', ((now() at time zone _tz()) - interval '1 hour')::time, ((now() at time zone _tz()) + interval '1 hour')::time);
insert into notification_prefs (person, topic, channels, quiet_start, quiet_end) values (:'RAY', '*', '{inapp}', ((now() at time zone _tz()) - interval '1 hour')::time, ((now() at time zone _tz()) + interval '1 hour')::time)
  on conflict (org_id, person, topic) do update set quiet_start = excluded.quiet_start, quiet_end = excluded.quiet_end;

-- A phone number stays readable; identity, card and account numbers do not
select t_ok(_mask_message_numbers('Call 2815550142 or 12815550142.') = 'Call 2815550142 or 12815550142.', 'A phone number typed without dashes is left as it is');
select t_ok(_mask_message_numbers('123-45-6789, 123456789') = '•••-••-6789, ••••6789', 'A Social Security number is masked, dashed or not');
select t_ok(_mask_message_numbers('Card 4111 1111 1111 1111, 4111111111111111. Account 2815550142. 1234567890') = 'Card ••••1111, ••••1111. Account ••••0142. ••••7890',
            'and so are a card number, a number called an account, and ten digits that are no phone number');
select t_ok(_mask_numbers('Call 2815550142') = 'Call ••••0142', 'Every other stack''s filter is as it was');
set role authenticated;
select set_config('request.jwt.claims', '', false);
select set_config('request.jwt.claim.sub', :'CAMI', false);
select set_config('test.p1', draft_message('Mia''s class', 'Questions? Call 2815550142.', 'guardians_student', :'S1') ->> 'id', false);
reset role;
select t_ok((select body from comm_messages where id = current_setting('test.p1')) like '%2815550142%', 'A message keeps the office''s phone number');

-- Reply address, family phone, delivery truth
update settings set value = '"hiring@district.example"' where key = 'hr_email_reply_to';
set role authenticated;
select t_ok(t_allowed(submit_message(current_setting('test.p1'))), 'It goes to the family');
reset role;
select t_ok((select reply_to is null and kind = 'communications:message' from email_outbox order by created_at desc, id limit 1), 'With no reply address set, a message to families carries none, never the hiring inbox');
select t_ok((select count(*) = 1 and bool_and(o.title = 'K12 Stack' and o.body = 'You have a message from school. Open K12 Stack.' and o.next_try_at > now()) from push_outbox o join push_subscriptions s on s.id = o.subscription where s.guardian = :'GA'),
            'Maria''s phone says only that a message is waiting, and it keeps her quiet hours');
create function pg_temp.report(p text) returns jsonb language sql as $$ select comm_message_report(p) $$;
set role authenticated;
select t_ok((pg_temp.report(current_setting('test.p1')) -> 'people') = '{"all": 1, "sent": 0, "waiting": 1, "not_sent": 0}', 'Queued is Waiting, not delivered');
reset role;
update email_outbox set status = 'Sent', sent_at = now() where id = (select email from comm_deliveries where message = current_setting('test.p1') and channel = 'email');
set role authenticated;
select t_ok((pg_temp.report(current_setting('test.p1')) -> 'people' ->> 'sent')::int = 1, 'Once the mail service took it, it is Sent');
reset role;
update email_outbox set status = 'Failed', error = '422: Invalid address' where id = (select email from comm_deliveries where message = current_setting('test.p1') and channel = 'email');
update push_outbox set status = 'Failed' where id = (select push from comm_deliveries where message = current_setting('test.p1') and channel = 'push');
set role authenticated;
select t_ok((pg_temp.report(current_setting('test.p1')) -> 'people' ->> 'not_sent')::int = 1 and pg_temp.report(current_setting('test.p1')) #>> '{rows,0,who}' = 'A family member'
            and exists (select 1 from jsonb_array_elements(pg_temp.report(current_setting('test.p1')) -> 'rows') r where r ->> 'why' = '422: Invalid address'), 'Refused, it is Not sent, and the report says why, and names no family');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(comm_message_report(current_setting('test.p1'))), 'Someone outside Communications who did not write it cannot read who got it');
reset role;
update settings set value = '"office@district.example"' where key = 'comm_reply_to';
select _queue_email('family:absence', null, 'maria@family.example', 'Maria', 'x', 'y') as q1, _queue_email('candidate_update', null, 'c@example.org', 'C', 'x', 'y') as q2, _queue_email('sub_offer', null, 's@example.org', 'S', 'x', 'y') as q3,
       _queue_email('rentals:balance', null, 'r@example.org', 'R', 'x', 'y') as q4, _queue_email('family_message', null, 'f@example.org', 'F', 'x', 'y') as q5, _queue_email('family:form', null, 'f@example.org', 'F', 'x', 'y', null, null, 'campus@district.example') as q6 \gset
select t_ok((select array_agg(coalesce(reply_to, '-') order by array_position(array[:'q1', :'q2', :'q3', :'q4', :'q5', :'q6']::uuid[], id)) from email_outbox where id in (:'q1', :'q2', :'q3', :'q4', :'q5', :'q6'))
            = array['office@district.example', 'hiring@district.example', 'hiring@district.example', '-', '-', 'campus@district.example'],
            'Family mail is answered to Communications, hiring and substitute mail to the hiring inbox, other mail to nobody, and a named address always wins');

-- An alert: past the limit, through quiet hours, in Spanish once that is approved
insert into settings (key, value, basis) values ('email_daily_limit', '1', 'Test') on conflict (org_id, key) do update set value = excluded.value;
set role authenticated;
select set_config('request.jwt.claim.sub', :'DEX', false);
select t_ok(t_allowed(save_alert_template('SHELTER', 'Shelter in place', 'Stay inside. Call 2815550142 only in an emergency.', 'Refugiarse en el lugar', 'Quédese adentro. Llame al 2815550142 solo en una emergencia.')), 'Dex writes an alert in both languages');
select t_ok(not t_allowed(save_alert_template('HALF', 'Shelter in place', 'Stay inside.', 'Refugiarse en el lugar', null)), 'A Spanish version needs its title and its words');
select set_config('request.jwt.claim.sub', :'CLEO', false);
select t_ok(t_allowed(approve_alert_template('SHELTER')), 'Cleo approves both');
select set_config('request.jwt.claim.sub', :'CAMI', false);
select send_alert('SHELTER', 'guardians_campus', 'RBE') ->> 'id' as al1 \gset
select send_alert('SHELTER', 'staff_department', 'accounts_payable') ->> 'id' as al2 \gset
select draft_message('After the limit', 'Picture day.', 'guardians_student', :'S1') ->> 'id' as lim \gset
select submit_message(:'lim');
reset role;
select t_ok((select count(*) = 1 and bool_and(e.status = 'Queued' and e.subject = 'Refugiarse en el lugar') from comm_deliveries d join email_outbox e on e.id = d.email where d.message = :'al1' and d.recipient = :'GA'), 'An alert goes out though the day''s limit is used up, and Maria gets the approved Spanish');
select t_ok((select e.status = 'Skipped' from comm_deliveries d join email_outbox e on e.id = d.email where d.message = :'lim'), 'while an ordinary message past the limit is held');
select t_ok((select state = 'Not sent' and why like '%daily email limit%' from _comm_delivery_rows(array[:'lim']) where channel = 'email'), 'and its report says so');
select t_ok((select o.title = 'Alerta de emergencia' and o.body = 'Refugiarse en el lugar' and o.next_try_at <= now() from comm_deliveries d join push_outbox o on o.id = d.push where d.message = :'al1' and d.recipient = :'GA'), 'Maria''s phone shows the alert''s own title at once, quiet hours or not');
select t_ok((select o.title = 'Shelter in place' and o.body like 'Stay inside. Call 2815550142%' and length(o.body) <= 160 and o.next_try_at <= now() from comm_deliveries d join push_outbox o on o.id = d.push where d.message = :'al2' and d.recipient = :'RAY'), 'Ray''s too, with its words');
select t_ok(exists (select 1 from notifications where person = :'RAY' and topic = 'communications.alert' and title = 'Shelter in place' and body like '%2815550142%'), 'and it is in his notices with the whole text');
select notify(:'RAY', 'communications.message', '{"title": "Lunch", "body": "At noon"}');
select t_ok((select o.title <> 'Lunch' and o.body = 'District messages' and o.next_try_at > now() from push_outbox o join push_subscriptions s on s.id = o.subscription where s.person = :'RAY' and o.topic = 'communications.message' order by o.created_at desc limit 1), 'An ordinary message to staff still names only its kind and waits for quiet hours');
set role authenticated;
select set_config('request.jwt.claim.sub', :'GA', false);
select t_ok((select count(*) from jsonb_array_elements(my_family_messages()) x where x ->> 'title' = 'Refugiarse en el lugar') = 1, 'In the family portal the alert is there once, though it went two ways');

-- The dashboard counts what is so
reset role;
select set_config('request.jwt.claim.sub', :'CLEO', false);
select t_ok((select num = (select count(*) from _comm_delivery_rows(array(select id from comm_messages where status = 'Sent' and not practice)) where state = 'Sent') and base > num from communications_measures('{}') where key = 'delivered'),
            'Messages that reached people: what was sent, out of what was tried, family email included');

-- ===== 0816: a message to a class still reaches the class when a second person approves it, or when the timer sends it =====
select set_config('request.jwt.claim.sub', '', false);
insert into courses (code, title, subject, grade_levels) values ('T-COMM', 'Reading', 'ELAR', '{3}') returning id as course \gset
insert into academic_sessions (name, kind, starts_on, ends_on) values ('Test term', 'term', current_date - 10, current_date + 90) returning id as term \gset
insert into classes (course, name, campus, session) values (:'course', 'Reading, Grade 3', (select id from records where kind = 'location' and key = 'RBE'), :'term') returning id as cls \gset
insert into class_staff (class, person) values (:'cls', :'DEX');
insert into class_enrollments (class, student) values (:'cls', :'S1');
update settings set value = '0' where key = 'comm_approval_over';
insert into settings (key, value, basis) values ('email_daily_limit', '300', 'Test') on conflict (org_id, key) do update set value = excluded.value;
set role authenticated;
select set_config('request.jwt.claim.sub', :'DEX', false);
select draft_message('Class news', 'Bring a book on Friday.', 'guardians_class', :'cls') ->> 'id' as c1 \gset
select t_ok(submit_message(:'c1') ->> 'status' = 'Awaiting approval', 'A message to a class waits for a second person');
select set_config('request.jwt.claim.sub', :'CLEO', false);
select t_ok((approve_message(:'c1') ->> 'recipients')::int = 1, 'and still reaches the family once Cleo, who is not on the class''s staff, approves it');

-- ===== 0818: who it goes to, picked from a list; languages, alerts and audiences on screen =====
select set_config('request.jwt.claim.sub', :'CAMI', false);
select comm_choices() as ch \gset
select t_ok((select bool_and(exists (select 1 from jsonb_array_elements(:'ch'::jsonb -> 'options') o where o ->> 'value' = v)) from unnest(array['staff_all|', 'staff_department|accounts_payable']) v)
        and not exists (select 1 from jsonb_array_elements(:'ch'::jsonb -> 'options') o where o ->> 'value' like 'guardians_class|%'), 'Communications picks from departments and campuses; a class is offered only to its own staff');
select t_ok((preview_audience('staff_department|accounts_payable') ->> 'count')::int = 3, 'The list''s own value counts the same people');
select t_ok(comm_choices('Mia Rivera') -> 'students' = '[]' and comm_choices('S-1') #>> '{students,0,label}' = 'Family of student S-1', 'Communications finds a student by exact number only, and is shown no name');
select set_config('request.jwt.claim.sub', :'DEX', false);
select t_ok(exists (select 1 from jsonb_array_elements(comm_choices() -> 'options') o where o ->> 'value' = 'guardians_class|' || :'cls' and o ->> 'label' = 'Families of Reading, Grade 3'), 'Dex, on the class''s staff, is offered its families by name');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not exists (select 1 from jsonb_array_elements(coalesce(comm_choices() -> 'options', '[]')) o where o ->> 'value' = 'staff_all|' or o ->> 'value' like 'guardians%') and coalesce(jsonb_array_length(comm_choices('S-1') -> 'students'), 0) <= 1,
            'Someone in another office is offered only the people they may write to');
select set_config('request.jwt.claim.sub', :'CAMI', false);
select draft_message('Two languages', 'Reading night is Thursday.', 'guardians_student', :'S1') ->> 'id' as v1 \gset
select save_message_version(:'v1', 'es', 'Noche de lectura', 'La noche de lectura es el jueves.');
select t_ok((select count(*) from jsonb_array_elements(comm_messages_board() -> 'messages') m, jsonb_array_elements(m -> 'versions') v where m ->> 'id' = :'v1' and v ->> 'body' is not null) = 2
        and (select (m ->> 'mine')::boolean from jsonb_array_elements(comm_messages_board('Draft') -> 'messages') m where m ->> 'id' = :'v1'), 'The list of messages carries both texts, for whoever approves the second one');
select cancel_message(:'v1');
select set_config('request.jwt.claim.sub', :'CLEO', false);
select t_ok(not t_allowed(approve_message_version(:'v1', 'es')), 'A language is not approved once the message has gone or was cancelled');
select t_ok(not t_allowed(save_alert_template('SHELTER', 'x', 'y', null, null, true)) and not t_allowed(save_alert_template('  ', 'x', 'y')), 'A new alert does not write over one with the same name, and needs a name');
select save_alert_template('SHELTER', 'Shelter in place', 'Stay inside.');
select t_ok((select approved_at is null and title_es is null from alert_templates where id = 'SHELTER'), 'A changed alert loses its approval, and a Spanish text that no longer matches goes with it');
select save_comm_audience('Payables', 'staff_department', 'accounts_payable') ->> 'id' as aud \gset
select save_comm_audience('Accounts Payable team', 'staff_department', 'accounts_payable', :'aud');
select t_ok((select count(*) = 1 and min(name) = 'Accounts Payable team' from comm_audiences where id = :'aud' or name = 'Payables'), 'A saved audience is renamed, not copied');
select t_ok(not t_allowed(save_comm_audience('Nowhere', 'staff_department', 'no_such_place')), 'An audience points at something that exists');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(remove_comm_audience(:'aud')) and not t_allowed(comm_messages_board()), 'Someone outside Communications removes none, and does not see the messages');
select set_config('request.jwt.claim.sub', :'CLEO', false);
select t_ok(t_allowed(remove_comm_audience(:'aud')), 'Communications removes one');
reset role;
select t_ok(not exists (select 1 from comm_audiences where id = :'aud') and exists (select 1 from audit_log where action = 'communications.audience.save' and detail like 'Accounts Payable team removed%'), 'and it is on the log');
