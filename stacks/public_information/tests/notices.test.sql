-- Public Information Stack (0812): the person who asked hears where the request stands, and the coordinator hears of a date in time.
-- Run: core/tests/run.sh stacks/public_information/tests/notices.test.sql
-- fixture: none
\set DIR '00000000-0000-0000-0000-0000000000e1'
\set SPC '00000000-0000-0000-0000-0000000000e2'
\set MGR '00000000-0000-0000-0000-0000000000e4'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'MGR');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Pia Okafor', 'Public Information Officer', 3, 'pia@example.org'), (:'SPC', :'SPC', 'Sol Reyes', 'Records Specialist', 2, 'sol@example.org'),
  (:'MGR', :'MGR', 'Mae Dunn', 'Records Manager', 2, 'mae@example.org');
insert into org_units (id, name, kind, reports_to, head_person) values ('public_information_office', 'Public Information Office', 'department', 'supt', :'DIR');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'public_information_office', 'Director'), (:'SPC', 'public_information_office', 'Specialist'), (:'MGR', 'public_information_office', 'Manager');
update authority_rules set department = 'public_information_office' where action like 'pir.%' and role_min is not null;
create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false); end $$;
create function pg_temp.req(extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('request_text', 'All invoices paid to the roofing contractor for the gym roof.', 'channel', 'Email', 'received_at', now() - interval '1 minute', 'requestor_name', 'Rae Lund', 'requestor_email', 'rae@example.org') || extra
$$;
create function pg_temp.mail(p_like text default '%') returns bigint language sql security definer as $$ select count(*) from email_outbox where kind like 'public_information:%' and subject like p_like $$;
create function pg_temp.body(p_like text) returns text language sql security definer as $$ select body from email_outbox where kind like 'public_information:%' and subject like p_like order by created_at desc limit 1 $$;

select t_ok((select count(*) = 1 and bool_and(value = 'true'::jsonb and category = 'Public Information' and owner = 'department:public_information_office') from settings where key = 'pir_notices_on'), 'A district has one switch for these notices, on to start');

-- ===== received =====
set role authenticated;
select pg_temp.as_user(:'SPC');
select pir_intake(pg_temp.req()) as r1 \gset
select :'r1'::jsonb ->> 'id' as rid, :'r1'::jsonb ->> 'tracking_no' as no \gset
reset role;
select t_ok((:'r1'::jsonb ->> 'emailed')::boolean and (select count(*) = 1 and bool_and(to_email = 'rae@example.org' and subject = 'We have your request ' || :'no' and body ~ :'no' and body !~ 'roof|invoice|Rae') from email_outbox where kind = 'public_information:received'),
            'The person who asked gets one email with the number, and not the words of the request');
select t_ok((select count(*) from pir_events where request = :'rid' and kind = 'Note' and detail ~ 'was emailed: "We have your request') = 1, 'The history of the request says so');
set role authenticated;
select t_ok(not (pir_intake(pg_temp.req('{"requestor_email":""}')) ->> 'emailed')::boolean and pg_temp.mail() = 1, 'No address, no email');
select t_ok(not (pir_intake(pg_temp.req(jsonb_build_object('received_at', now() - interval '20 days', 'late_entry_reason', 'Found in a drawer'))) ->> 'emailed')::boolean and pg_temp.mail() = 1, 'A request that came in weeks ago is not announced as new');
select set_config('k12.load', gen_random_uuid()::text, false) \gset
select t_ok(not (pir_intake(pg_temp.req()) ->> 'emailed')::boolean and pg_temp.mail() = 1, 'Loading an old log tells nobody');
select set_config('k12.load', '', false) \gset

-- ===== a question, an estimate, ready =====
select pir_record_event(:'rid', 'Clarification sent', _pir_today_for_test.d, '{"method":"Email to the address the request came from","consequences_stated":"Yes"}') as c1 from (select (now() at time zone 'America/Chicago')::date d) _pir_today_for_test \gset
select t_ok((:'c1'::jsonb ->> 'emailed')::boolean and pg_temp.body('A question about%') ~ 'answer it in writing by [A-Z][a-z]+ \d+, \d{4}\.', 'When a question is sent, the email says to answer it and the day the system counts');
select pir_record_event(:'rid', 'Clarification sent', (now() at time zone 'America/Chicago')::date, '{"method":"Email to the address the request came from","consequences_stated":"Yes"}') as c2 \gset
select t_ok(not (:'c2'::jsonb ->> 'emailed')::boolean and pg_temp.mail('A question about%') = 1, 'Recording the same step again sends nothing more');
select pir_intake(pg_temp.req('{"requestor_email":"ben@example.org","delivery":"Inspection in person"}')) ->> 'id' as rid2 \gset
select t_ok(t_allowed(pir_record_event(:'rid2', 'Clarification sent', (now() at time zone 'America/Chicago')::date, '{"method":"Another way","consequences_stated":"No"}'))
        and pg_temp.body('A question about%') ~ 'answer it in writing\.', 'Where the record does not show the rule was met, the email gives no day');
select t_ok(t_allowed(pir_record_event(:'rid2', 'Cost estimate sent', (now() at time zone 'America/Chicago')::date, '{"amount":"85"}')) and pg_temp.mail('A cost estimate%') = 1
        and pg_temp.body('A cost estimate%') !~ '85' and pg_temp.body('A cost estimate%') ~ 'answer it in writing by', 'An estimate: read it and answer by the day; the amount stays in the district''s own message');
select t_ok(t_allowed(pir_record_event(:'rid2', 'Clarification answered', (now() at time zone 'America/Chicago')::date)) and pg_temp.mail('%') = 5, 'Steps the requestor took themselves send nothing');
select t_ok(t_allowed(pir_record_event(:'rid2', 'Made available', (now() at time zone 'America/Chicago')::date)) and pg_temp.body('The records for%') ~ 'set a time to look at them', 'Records ready to look at in person: the email says to set a time');

-- ===== closed =====
select pg_temp.as_user(:'MGR');
select t_ok(t_allowed(pir_set_status(:'rid', 'Closed', 'Sent the wrong district by mistake', 'Duplicate of another request')) and pg_temp.mail('%is closed') = 1
        and pg_temp.body('%is closed') ~ 'The reason on file: duplicate of another request\.' and pg_temp.body('%is closed') !~ 'wrong district', 'Closed: the email gives the reason on file and not the office''s own note');
select t_ok(t_allowed(pir_set_status(:'rid', 'In progress', 'Opened again to check')) and t_allowed(pir_set_status(:'rid', 'Closed', 'Checked again', 'Duplicate of another request')) and pg_temp.mail('%is closed') = 1, 'Opened and closed again the same day: one email');

-- ===== turned off =====
reset role;
update settings set value = 'false' where key = 'pir_notices_on';
set role authenticated; select pg_temp.as_user(:'SPC');
select t_ok(not (pir_intake(pg_temp.req()) ->> 'emailed')::boolean and pg_temp.mail('We have%') = 2, 'With the setting off nothing is sent');
select t_ok(not has_function_privilege('authenticated', '_daily_public_information_notices()', 'execute') and not has_function_privilege('authenticated', '_pir_tell(uuid,text,date)', 'execute') and not has_table_privilege('authenticated', 'pir_told', 'select'), 'Nobody signed in calls these or reads the marks');

-- ===== the coordinator's dates =====
reset role;
delete from pir_told; delete from notifications;
update pir_requests set status = 'Closed';
insert into pir_requests (tracking_no, request_text, received_at, channel, original_sha256, coordinator, status) values
  ('PIR-T-1', 'Bus route sheets for last year.', now(), 'Mail', repeat('a', 64), :'SPC', 'In progress'), ('PIR-T-2', 'The gym roof contract, please.', now() - interval '60 days', 'Mail', repeat('b', 64), :'SPC', 'In progress');
select _daily_public_information_notices() as n1 \gset
select t_ok(:n1 = 0 and not exists (select 1 from notifications), 'Off: no reminder');
update settings set value = 'true' where key = 'pir_notices_on';
select _daily_public_information_notices() as n2 \gset
select t_ok(:n2 = 0 and not exists (select 1 from notifications), 'A date still far off says nothing, and one already gone by when this starts is not brought up');
-- a request eight business days old: two are left
insert into pir_requests (tracking_no, request_text, received_at, channel, original_sha256, coordinator, status)
  select 'PIR-T-3', 'Bus route sheets for this year.', (max(d)::date + time '10:00') at time zone _pir_tz(), 'Mail', repeat('c', 64), :'SPC', 'In progress'
    from generate_series(_pir_today() - 30, _pir_today(), interval '1 day') d where _pir_business_days_between(d::date, _pir_today()) = 8;
select _daily_public_information_notices() as n3 \gset
select t_ok(:n3 = 1 and (select count(*) = 1 and bool_and(person = :'SPC' and topic = 'public_information.date_soon' and title = 'PIR-T-3: a date is close' and body ~ 'The 10th business day \(' and body !~ 'route') from notifications), 'A date inside the district''s own days: the coordinator is told once, with the date');
select _daily_public_information_notices() as n4 \gset
select t_ok(:n4 = 0 and (select count(*) from notifications) = 1, 'The next morning says nothing new');
update pir_told set on_day = (select (e ->> 'due')::date from pir_requests r, jsonb_array_elements(_pir_deadlines(r)) e where r.tracking_no = 'PIR-T-2' and e ->> 'key' = 'tx.pia.ten_day_certify'), request = (select id from pir_requests where tracking_no = 'PIR-T-2');
select _daily_public_information_notices() as n5 \gset
select t_ok(:n5 = 2 and (select count(*) = 1 and bool_and(title = 'PIR-T-2: a date went by') from notifications where topic = 'public_information.date_passed'), 'A date that went by after its reminder is told once');
select _daily_public_information_notices() as n6 \gset
select t_ok(:n6 = 0, 'and not again');
update people set active = false where id = :'SPC'; delete from pir_told; delete from notifications;
select _daily_public_information_notices() as n7 \gset
select t_ok(:n7 = 1 and (select bool_and(person = :'DIR') from notifications), 'With the coordinator gone, the head of the office is told');
