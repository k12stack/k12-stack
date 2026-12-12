-- Wave 1, CM-01 (0146): the Core notification service.
-- Run: core/tests/run.sh core/tests/notifications.test.sql
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update people set email = 'tess@district.example' where id = :'TESS';
update people set email = 'ray@district.example' where id = :'RAY';
update organizations set kind = 'district' where id = 'a0000000-0000-0000-0000-000000000001' and kind <> 'district';

-- ===== Defaults: in the app and by email =====
select t_ok((notify(:'TESS', 'core.notice', '{"title":"Board packet posted","body":"The December packet is on the portal.","link":"#/core"}') -> 'channels')
            = '["inapp", "email"]'::jsonb, 'By default a notice lands in the app and is emailed');
select t_ok((select title from notifications where person = :'TESS') = 'Board packet posted', 'The template is filled from the data');
select t_ok(exists (select 1 from email_outbox where to_email = 'tess@district.example' and kind = 'notification:core.notice'), 'and the email is queued in the existing outbox');

-- ===== Preferences are honoured =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(save_notification_prefs('core.notice', array['sms'])), 'Texts need a number and consent');
select t_ok(t_allowed(save_notification_prefs('core.notice', array['inapp', 'sms'], '21:00', '07:00', '(713) 555-0142', true)),
            'Ray chooses the app and texts for notices, with quiet hours from 9 pm to 7 am');
select t_ok(t_allowed(save_notification_prefs('payroll.pay_stub', '{}')), 'and opts out of every channel for pay stubs');
reset role;
select t_ok((notify(:'RAY', 'core.notice', '{"title":"Hello","body":"World"}') -> 'channels') = '["inapp", "sms"]'::jsonb,
            'His choice is honoured: no email');
select t_ok(not exists (select 1 from email_outbox where to_email = 'ray@district.example'), 'Nothing emailed to Ray');
select t_ok((select to_phone from sms_outbox where kind = 'notification:core.notice') = '(713)555-0142' or
            (select to_phone from sms_outbox where kind = 'notification:core.notice') = '7135550142', 'The text goes to his own number');

-- ===== Quiet hours hold a text but not the in-app row =====
select t_ok(_after_quiet('21:00', '07:00', ('2026-12-03 23:30'::timestamp at time zone 'America/Chicago'))
            = ('2026-12-04 07:00'::timestamp at time zone 'America/Chicago'), 'A text at 11:30 pm waits until 7 am');
select t_ok(_after_quiet('21:00', '07:00', ('2026-12-03 12:00'::timestamp at time zone 'America/Chicago'))
            = ('2026-12-03 12:00'::timestamp at time zone 'America/Chicago'), 'A text at noon goes now');
select t_ok((select count(*) from notifications where person = :'RAY') = 1, 'The in-app row is written at once, whatever the hour');

-- ===== A required topic always reaches the inbox =====
select t_ok((notify(:'RAY', 'payroll.pay_stub', '{"pay_date":"Dec 15, 2026"}') -> 'channels') = '["inapp"]'::jsonb,
            'A required topic (a pay stub) still lands in the app after he opted out of everything');

-- ===== No sensitive number in any message =====
select notify(:'TESS', 'core.notice', '{"title":"Deposit update","body":"Account 004417123456789 and SSN 123-45-6789 are on file."}');
select t_ok((select body from notifications where person = :'TESS' and title = 'Deposit update') = 'Account ••••6789 and SSN •••-••-6789 are on file.',
            'A long account number and a Social Security number are masked to the last four');
select t_ok(not exists (select 1 from email_outbox where body like '%123-45-6789%' or body like '%004417123456789%'), 'in the email too');

-- ===== The person's own inbox =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((my_notifications() ->> 'unread')::int = 2, 'Ray sees his two unread notifications');
select t_ok((select count(*) from notifications) = 2, 'and only his own');
select t_ok(t_allowed(mark_notification_read()), 'He marks them read');
select t_ok((my_notifications() ->> 'unread')::int = 0, 'and none is unread');
reset role;
select t_ok(not has_function_privilege('authenticated', 'notify(uuid,text,jsonb,bigint)', 'execute'), 'A browser cannot call notify(); only server functions');

-- ===== The senders are called with the shared secret when one is stored =====
select t_ok(_kick_headers() = '{"Content-Type": "application/json"}'::jsonb, 'With no secret stored, the call is as before');
select t_ok((select command from cron.job where jobname = 'email-send') like '%_kick_headers()%'
            and (select command from cron.job where jobname = 'sms-send') like '%_kick_headers()%', 'Both send schedules carry the shared secret header');
