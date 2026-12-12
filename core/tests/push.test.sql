-- Core: phone notifications (0222). A device is turned on by its own person, a push is queued beside the in-app
-- notification, and it carries the stack's name and the kind of ask, never a record's words.
-- Run: core/tests/run.sh core/tests/push.test.sql
\set CFO '00000000-0000-0000-0000-000000000003'
\set RAY '00000000-0000-0000-0000-000000000014'
\set K 'BNcRdreALRFXTkOOUHK1EtK2wtaz5Ry4YfYCA_0QTpQtUbVlUls0VJXg7A8u-Ts1XbjhazAkj7I99e8QcYP7DkM'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(jsonb_array_length(my_push() -> 'devices') = 0, 'A person starts with no device turned on');
select t_ok(not t_allowed(save_push_subscription('https://evil.example/push/abc', :'K', 'tBHItJI5svbpez7KI4CCXg')) and not t_allowed(save_push_subscription('http://fcm.googleapis.com/fcm/send/abc', :'K', 'tBHItJI5svbpez7KI4CCXg'))
            and not t_allowed(save_push_subscription('https://fcm.googleapis.com.evil.example/x', :'K', 'tBHItJI5svbpez7KI4CCXg')) and not t_allowed(save_push_subscription('https://10.0.0.8/fcm.googleapis.com/', :'K', 'tBHItJI5svbpez7KI4CCXg')),
            'Only a browser maker''s push service is accepted as an address');
select t_ok(not t_allowed(save_push_subscription('https://fcm.googleapis.com/fcm/send/abc', 'short', 'x')), 'An incomplete subscription is refused');
select t_ok(t_allowed(save_push_subscription('https://fcm.googleapis.com/fcm/send/abc', :'K', 'tBHItJI5svbpez7KI4CCXg', 'Ray''s phone')), 'Ray turns on his phone');
select t_ok(t_allowed(save_push_subscription('https://fcm.googleapis.com/fcm/send/abc', :'K', 'tBHItJI5svbpez7KI4CCXg')) and jsonb_array_length(my_push() -> 'devices') = 1
            and (my_push() -> 'devices' -> 0 ->> 'device') = 'Ray''s phone' and (my_push() -> 'devices' -> 0) ? 'endpoint' is false,
            'Turning the same device on again keeps one row, and the list does not hand back the address or its keys');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(jsonb_array_length(my_push() -> 'devices') = 0 and (remove_push_subscription('https://fcm.googleapis.com/fcm/send/abc') ->> 'removed')::int = 0, 'Another person neither sees nor removes it');
reset role;
select t_ok(not has_table_privilege('authenticated', 'push_subscriptions', 'select') and not has_table_privilege('authenticated', 'push_outbox', 'select')
            and not has_function_privilege('authenticated', 'notify(uuid,text,jsonb,bigint)', 'execute'), 'Staff read neither table, and still cannot call notify()');

-- a notification reaches the phone as the stack and the ask, nothing more
select notify(:'RAY', 'payroll.pay_stub', '{"pay_date":"December 15, 2026"}') as n \gset
select t_ok((:'n'::jsonb -> 'channels') ? 'push' and (select count(*) from push_outbox) = 1, 'A notification queues one push for the one device');
select t_ok((select body = 'Your pay stub' and title !~ 'December' and body !~ 'December|15|2026' from push_outbox), 'The push names the kind of ask and carries no date, amount or record text');
select t_ok((select title from push_outbox) = (_push_words('payroll.pay_stub') ->> 'title') and length((select title from push_outbox)) > 0, 'Its title is the stack that raised it');
select t_ok((select channels @> '{inapp,push}' from notifications where id = (:'n'::jsonb ->> 'id')::uuid), 'The inbox row records that the phone was used');
select t_ok(((notify(:'CFO', 'payroll.pay_stub', '{"pay_date":"x"}') -> 'channels') ? 'push') is false and (select count(*) from push_outbox) = 1, 'A person with no device gets no push');

-- quiet hours hold a push; a shared phone follows whoever turned it on last; turning off stops it
insert into notification_prefs (person, topic, channels, quiet_start, quiet_end) values (:'RAY', '*', '{inapp}', '00:00', '23:59');
select notify(:'RAY', 'payroll.pay_stub', '{"pay_date":"x"}') \g /dev/null
select t_ok((select count(*) from push_outbox where next_try_at > now()) = 1, 'Quiet hours hold the push until they end');
delete from notification_prefs where person = :'RAY';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(save_push_subscription('https://fcm.googleapis.com/fcm/send/abc', :'K', 'tBHItJI5svbpez7KI4CCXg')), 'The same phone is turned on by someone else');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(jsonb_array_length(my_push() -> 'devices') = 0, 'It stops being the first person''s device');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok((remove_push_subscription('https://fcm.googleapis.com/fcm/send/abc') ->> 'removed')::int = 1, 'Its person turns it off');
reset role;
select t_ok((select count(*) from push_subscriptions) = 0 and (select count(*) from push_outbox) = 0, 'Turning a device off removes it and anything still queued for it');
select t_ok(((notify(:'CFO', 'payroll.pay_stub', '{"pay_date":"x"}') -> 'channels') ? 'push') is false, 'and nothing more is queued');
select t_ok(exists (select 1 from cron.job where jobname = 'push-send') and (select count(*) from audit_log where action = 'core.notification.push') >= 3, 'The sender is scheduled, and turning a device on or off is logged');
