-- 0814: a late bus rings a parent's phone, and a family hears once when their child's stop, time or bus changes.
-- Run: core/tests/run.sh stacks/transportation/tests/family_notices.test.sql
-- fixture: none
\i stacks/student/tests/sis_fixture.sql
\set DIRT '00000000-0000-0000-0000-0000000000d1'
\set DAD 'f1000000-0000-0000-0000-0000000000d1'
insert into auth.users (id) values (:'DIRT');
insert into people (id, auth_user_id, full_name, title, level) values (:'DIRT', :'DIRT', 'Dana Rhodes', 'Director of Transportation', 3);
insert into org_units (id, name, kind, reports_to, head_person) values ('transportation', 'Transportation', 'department', 'coo', :'DIRT');
insert into department_stacks values ('transportation', 'transportation');
insert into role_assignments (person_id, department_id, role) values (:'DIRT', 'transportation', 'Director');
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null;
insert into sis_share_settings (key, enabled) values ('transportation.riders', true);
insert into guardians (id, full_name, email, language) values (:'DAD', 'Marco Sample', 'marco@example.org', 'es');
insert into student_guardians (student, guardian, relationship, identity_verified) values (:'AVA', :'DAD', 'parent', true);
insert into push_subscriptions (guardian, endpoint, p256dh, auth) values (:'MOM', 'https://fcm.googleapis.com/fcm/send/mom', repeat('A', 87), repeat('b', 22)), (:'DAD', 'https://fcm.googleapis.com/fcm/send/dad', repeat('A', 87), repeat('c', 22));
insert into tr_vehicles (number, kind, capacity) values ('14', 'School bus', 40), ('22', 'School bus', 40);
insert into tr_routes (name, vehicle) select 'Route ' || number, id from tr_vehicles;
insert into tr_stops (name, lat, lng) values ('Oak Park gate', 29.62, -95.62), ('Mill Lane', 29.63, -95.63);
insert into tr_runs (route, name, direction, campus) select id, name || ' morning', 'To school', :'RBE' from tr_routes;
insert into tr_run_stops (run, stop, seq, at) select r.id, s.id, row_number() over (partition by r.id order by s.name desc), case s.name when 'Oak Park gate' then time '07:05' else time '07:15' end from tr_runs r, tr_stops s;
insert into tr_riders (student, campus) values (:'AVA', :'RBE'), (:'CAL', :'RBE') on conflict do nothing;
select id as run14 from tr_runs where name = 'Route 14 morning' \gset
select id as run22 from tr_runs where name = 'Route 22 morning' \gset
select id as oakp from tr_stops where name = 'Oak Park gate' \gset
select id as mill from tr_stops where name = 'Mill Lane' \gset
select id as r_ava from tr_riders where student = :'AVA' \gset
insert into tr_assignments (rider, run, stop, direction, starts_on) values (:'r_ava', :'run14', :'oakp', 'To school', current_date - 30);
-- hours of a Tuesday at least a day ahead, so "today" and "tomorrow" below are both week days
select (d::date + time '09:00') at time zone _tr_tz() as t1, (d::date + time '03:00') at time zone _tr_tz() as night, (d::date + 1 + time '09:00') at time zone _tr_tz() as t2, d::date as tue
  from generate_series(current_date + 1, current_date + 7, interval '1 day') d where extract(isodow from d) = 2 \gset
create function pg_temp.mails(p text default '%') returns bigint language sql as $$ select count(*) from email_outbox where kind = 'transportation:changed' and to_email like p $$;
create function pg_temp.rings(p text default '%') returns bigint language sql as $$ select count(*) from push_outbox where topic like 'transportation.family_' || p $$;

-- ===== a change =====
select transportation_change_sweep(:'t1') as n \gset
select t_ok(:n = 0 and (select count(*) from tr_rider_told) = 1 and pg_temp.mails() = 0, 'The first look only writes down the plan. Nothing already in force is news');
update tr_run_stops set at = '07:25' where run = :'run14' and stop = :'mill';
select transportation_change_sweep(:'t1') as n \gset
select t_ok(:n = 0, 'A change at a stop this child does not use is not their news');
update tr_run_stops set at = '06:55' where run = :'run14' and stop = :'oakp';
select transportation_change_sweep(:'night') as n \gset
select t_ok(:n = 0, 'Nothing goes in the night');
select transportation_change_sweep(:'t1') as n \gset
select t_ok(:n = 2 and pg_temp.mails() = 2 and pg_temp.rings('changed') = 2, 'The stop''s time changed: both parents get one email and one notice on their phone');
select t_ok((select subject = 'Your child''s bus stop or time has changed' and body !~ 'Oak|Mill|Ava|6:55|14' and link like '%/family' from email_outbox where kind = 'transportation:changed' and to_email = 'maria@example.org')
        and (select body = 'Your child''s bus stop or time has changed. Open the app to see it.' from push_outbox p join push_subscriptions s on s.id = p.subscription where s.guardian = :'MOM'), 'It names no child, no stop and no time: the bus card has them');
select t_ok((select subject ~ '^Cambió la parada' and link_label = 'Abrir el portal para familias' from email_outbox where kind = 'transportation:changed' and to_email = 'marco@example.org')
        and (select body ~ '^Cambió la parada o la hora' from push_outbox p join push_subscriptions s on s.id = p.subscription where s.guardian = :'DAD'), 'The parent whose language is Spanish reads both in Spanish');
select transportation_change_sweep(:'t1') as n \gset
select t_ok(:n = 0, 'An hour later there is nothing more to say');
update tr_run_stops set at = '06:50' where run = :'run14' and stop = :'oakp';
select transportation_change_sweep(:'t1') as n \gset
select t_ok(:n = 0 and pg_temp.mails() = 2, 'Changed again the same day: not told twice in a day');
select transportation_change_sweep(:'t2') as n \gset
select t_ok(:n = 2 and pg_temp.mails() = 4, 'told the next morning');

-- ===== only the bus =====
delete from email_outbox; delete from push_outbox; update tr_rider_told set told_on = null;
update tr_run_stops set at = '06:50' where run = :'run22' and stop = :'oakp';
update tr_assignments set ends_on = :'tue', end_reason = 'Reassigned' where rider = :'r_ava';
insert into tr_assignments (rider, run, stop, direction, starts_on) values (:'r_ava', :'run22', :'oakp', 'To school', :'tue'::date + 1);
select transportation_change_sweep(:'t1') as n \gset
select t_ok(:n = 2 and (select body ~ 'rides a different bus\. The stop and the time are the same' from email_outbox where to_email = 'maria@example.org'), 'The day before a new route starts, the family hears that the bus is another one');
select _tr_family_bus(:'AVA', :'MOM', :'t1') as card \gset
select t_ok(:'card'::jsonb #>> '{rides,0,bus}' = '14' and :'card'::jsonb #>> '{next,rides,0,bus}' = '22' and (:'card'::jsonb #>> '{next,day}')::date = :'tue'::date + 1 and (:'card'::jsonb ->> 'changed_on')::date = :'tue'::date, 'The bus card shows today''s bus, the next day''s, and the day it changed');
select t_ok(jsonb_array_length(_fs_bus_more(:'card'::jsonb)) = 2 and _fs_bus_more(:'card'::jsonb) -> 1 ->> 'title' like 'Starting %' and _fs_bus_more('{}') = '[]', 'The phone''s Bus screen says the same');
select t_ok(not _tr_family_bus(:'AVA', :'MOM', :'t2') ? 'next', 'Once it is in force there is nothing ahead to show');

-- ===== who does not hear =====
delete from email_outbox; delete from push_outbox; update tr_rider_told set told_on = null;
insert into court_orders (order_no, student, document_sha256, uploaded_by, review_status, reviewed_by, reviewed_at, effective_date) values (902, :'AVA', repeat('b', 64), :'DIRT', 'uploaded', null, null, current_date - 1) returning id as co \gset
insert into court_order_effects (court_order, guardian, permission, effect) values (:'co', :'MOM', 'authorized_pickup', 'deny');
update tr_run_stops set at = '06:40' where run = :'run22' and stop = :'oakp';
select transportation_change_sweep(:'t2') as n \gset
select t_ok(:n = 1 and pg_temp.mails('maria%') = 0 and pg_temp.mails('marco%') = 1 and pg_temp.rings('changed') = 1, 'A parent named in an order that limits pickup, reviewed or not, hears nothing; the other parent does');
update student_guardians set address_confidential = true where student = :'AVA' and guardian = :'MOM';
update tr_rider_told set told_on = null; update tr_run_stops set at = '06:41' where run = :'run22' and stop = :'oakp';
select transportation_change_sweep(:'t2') as n \gset
select t_ok(:n = 0, 'Where one parent''s address is confidential the other has no bus card, and hears nothing');
delete from court_order_effects; delete from court_orders; update student_guardians set address_confidential = false where student = :'AVA';
delete from email_outbox; delete from push_outbox; update tr_rider_told set told_on = null;
insert into class_notice_choices (guardian, push) values (:'MOM', false);
update settings set value = 'false' where key = 'transportation_notices_on';
update tr_run_stops set at = '06:30' where run = :'run22' and stop = :'oakp';
select transportation_change_sweep(:'t2') as n \gset
update settings set value = 'true' where key = 'transportation_notices_on';
select transportation_change_sweep(:'t2') as m \gset
select t_ok(:n = 0 and :m = 0 and pg_temp.mails() = 0, 'Switched off: nothing goes, and what changed meanwhile is not told when it is switched on');
update tr_run_stops set at = '06:35' where run = :'run22' and stop = :'oakp';
select transportation_change_sweep(:'t2') as n \gset
select t_ok(:n = 2 and pg_temp.rings('changed') = 1 and not exists (select 1 from push_outbox p join push_subscriptions s on s.id = p.subscription where s.guardian = :'MOM'), 'A parent who wants no notices on their phone still gets the email');
update tr_rider_told set told_on = null;
update tr_assignments set ends_on = :'tue', end_reason = 'Moved away' where rider = :'r_ava' and ends_on is null;
update tr_assignments set ends_on = greatest(starts_on, :'tue'::date) where rider = :'r_ava';
select transportation_change_sweep(:'t2') as n \gset
select t_ok(:n = 0, 'A child taken off every bus is not told here');

-- ===== a late bus =====
delete from email_outbox; delete from push_outbox; delete from tr_family_told; delete from class_notice_choices;
insert into class_notice_choices (guardian, quiet_from, quiet_to) values (:'MOM', null, null), (:'DAD', ((now() at time zone _tz())::time - interval '1 hour')::time, ((now() at time zone _tz())::time + interval '1 hour')::time);
update tr_assignments set ends_on = null, starts_on = current_date - 30 where rider = :'r_ava' and run = :'run22';
update settings set value = 'true' where key = 'transportation_family_late_email';
create or replace function _tr_run_state(p_run uuid, p_day date, p_at timestamptz) returns jsonb language sql stable as $$ select '{"state": "Late", "minutes_late": 15}'::jsonb $$;
select _tr_check_late(:'run22', _tr_today(), now(), false);
select t_ok((select count(*) = 2 from email_outbox where kind = 'transportation_late') and (select count(*) = 1 and bool_and(p.body = 'Bus 22 is running late. Open K12 Stack.' and s.guardian = :'MOM') from push_outbox p join push_subscriptions s on s.id = p.subscription where p.topic = 'transportation.family_late'),
            'A late bus rings the parent''s phone beside the email; one in their quiet hours gets the email alone, and nothing is held for later');
select _tr_check_late(:'run22', _tr_today(), now(), false);
select t_ok(pg_temp.rings('late') = 1, 'and once, however long it stays late');
select t_ok((select count(*) from tr_family_told where kind = 'late') = 2, 'The phone''s own look for news finds it');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'MOMU')::text, false) \gset
set role authenticated;
select t_ok((family_news(now() - interval '1 minute') ->> 'news')::boolean and not (family_news(now() + interval '1 minute') ->> 'news')::boolean, 'and only what is new since it last looked');
select t_ok(not has_function_privilege('authenticated', 'transportation_change_sweep(timestamptz)', 'execute') and not has_table_privilege('authenticated', 'tr_rider_told', 'select') and not has_table_privilege('authenticated', 'tr_family_told', 'select'), 'Nobody signed in runs it or reads what families were told');
