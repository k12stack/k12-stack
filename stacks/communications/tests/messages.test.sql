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
