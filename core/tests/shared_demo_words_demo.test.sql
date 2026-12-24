-- What the shared demo keeps out (0731): a visitor's personal details, anything that would leave it, and anybody's keys.
-- demo-words.test.mjs reads the samples below too, and checks that the filter for outside services stops the same ones.
\i supabase/seed/demo.sql
\set TPL 'a0000000-0000-0000-0000-000000000001'
\set ANA '00000000-0000-0000-0000-0000000000f1'
\set STAFF '00000000-0000-0000-0000-0000000000f9'
insert into auth.users (id, is_anonymous) values (:'ANA', true), (:'STAFF', false);
create function pg_temp.as_(p uuid) returns void language sql as $$
  select set_config('request.jwt.claim.sub', '', false), set_config('k12.org', '', false),
         set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', p, 'is_anonymous', true, 'role', 'authenticated')::text end, false) $$;
-- the sentence a visitor is told, or 'kept'
create function pg_temp.says(p_sql text) returns text language plpgsql as $$ begin execute p_sql; return 'kept'; exception when raise_exception then return sqlerrm; end $$;
create function pg_temp.wo(p_title text, p_text text default 'Drips all day') returns text language sql as $$
  select pg_temp.says(format('select create_work_order(%L, %L, ''RBE'', null, ''Medium'', ''Teacher'', ''Web form'', null, ''Plumbing'')', p_title, p_text)) $$;
select ops.tend_demo() \g /dev/null
select pg_temp.as_(:'ANA'); select start_demo('wo_director') \g /dev/null

-- ===== Words =====
create temp table stopped (kind text, words text); create temp table kept (words text);
-- samples: stopped
insert into stopped values
  ('phone', 'Call me at 713-226-1187 after lunch'),
  ('phone', 'My cell is (832) 226 1187'),
  ('email', 'Write to jquill@gmail.com about it'),
  ('ssn', 'SSN 219-09-9999'),
  ('ssn', 'It is 219-09-9999 on the form'),
  ('card_number', 'Card 4111 1111 1111 1111'),
  ('birth_date', 'DOB 4/12/2012'),
  ('birth_date', 'born on March 3, 2011'),
  ('id_number', 'Student ID 8841276'),
  ('long_number', 'Account 733019284455'),
  ('street_address', 'Drop it at 4217 Pecan Hollow Lane'),
  ('name', 'Priya Raman said it leaks'),
  ('name', 'It was Jamal W. who saw it'),
  ('name', 'Ask Juan De La Cruz'),
  ('name', 'Ms. Quillfeather has the key'),
  ('name', 'student Zorah Quill was there');
-- samples: kept
insert into kept values
  ('The sink in room 214 drips since 8:15 AM'), ('Travis High needs two units by Friday'), ('PO-2302 for 48 tubes at $11.25'),
  ('Meet by the North Gym at noon'), ('Please Replace The Filter');
-- samples: kept here only
insert into kept values
  ('Lincoln Elementary, James Bowie High and Austin Hall'), ('Account 199-51-6319.01-999 is short $1,200.50'), ('Order 20261224 of 12/24/2026');
select t_ok(count(*) = 16 and bool_and(ops.found_in(words) = kind), 'Each kind of personal detail is found: ' || coalesce(string_agg(words, '; ') filter (where ops.found_in(words) is distinct from kind), 'all')) from stopped;
select t_ok(bool_and(pg_temp.wo('Sample request', words) ~ '^Everybody in this demo sees what you type'), 'and stopped before it is stored, with a plain sentence') from stopped;
select t_ok(not exists (select 1 from work_orders w, stopped s where w.detail = s.words), 'Nothing of it is kept');
select t_ok(bool_and(pg_temp.wo('Sample request', words) = 'kept'), 'Ordinary words, places, rooms, accounts, orders and dates are taken: ' || coalesce(string_agg(words, '; ') filter (where ops.found_in(words) is not null), 'all')) from kept;
select t_ok(pg_temp.wo('Call 713-226-1187') ~ 'phone number' and pg_temp.wo('See https://tinyurl.com/xyz') ~ 'web link' and pg_temp.wo('Look', 'data:image/png;base64,iVBORw0KGgo=') ~ 'picture', 'In a title as well, and a web link and a picture');
-- what a visitor is told to use instead
select t_ok(pg_temp.wo('Call 281-555-0123') = 'kept' and pg_temp.wo('Ask jordan@example.org') = 'kept' and pg_temp.wo('Jordan Sample saw it') = 'kept' and pg_temp.wo('Drop it at 100 Sample Street') = 'kept', 'The made-up ones it suggests are taken');
select initcap(value) as known from ops.demo_known where kind = 'name' and not ops.sample_word(value) and value !~ '^(mr|ms|mrs|dr|student|coach)' order by value limit 1 \gset
select t_ok(pg_temp.wo('With ' || :'known') = 'kept', 'and so are the made-up people (' || :'known' || ')');
-- said plainly in docs/organizations.md: these get through
select t_ok(pg_temp.wo('Ask Zorah Quill about it') = 'kept', 'What it can''t catch: an uncommon name in ordinary text');

-- ===== A name field takes only made-up people =====
create function pg_temp.guest(p_first text, p_last text) returns text language sql as $$
  select pg_temp.says(format('insert into people (full_name, email, level, active, org_id) values (%L, ''x%s@example.org'', 1, true, current_org())', p_first || ' ' || p_last, md5(p_first || p_last))) $$;
select t_ok(pg_temp.guest('Zorah', 'Quill') ~ 'person''s name' and pg_temp.guest('Zorah', 'Sample') = 'kept', 'In a name field even an uncommon name is stopped, and "Sample" is taken');

-- ===== An edit is looked at for what it adds =====
select id as wo from work_orders where org_id = current_org() order by id limit 1 \gset
select set_config('request.jwt.claims', '', false) \g /dev/null
update work_orders set detail = 'From the samples: 713-226-1187' where id = :'wo';
select pg_temp.as_(:'ANA');
select t_ok(pg_temp.says(format('update work_orders set priority = ''High'' where id = %L', :'wo')) = 'kept' and pg_temp.says(format('update work_orders set detail = detail where id = %L', :'wo')) = 'kept'
        and pg_temp.says(format('update work_orders set detail = detail || '' and 832-226-1188'' where id = %L', :'wo')) ~ 'phone number', 'What was there already stops nobody; what is added is stopped');

-- ===== Text that is sealed before it is stored =====
select t_ok(pg_temp.says('select sis_encrypt(''Call 713-226-1187'')') ~ 'phone number' and pg_temp.says('select sis_encrypt(''{"note": "Priya Raman"}'')') ~ 'person''s name' and pg_temp.says('select sis_encrypt(''A quiet morning'')') !~ '^Everybody', 'Sealed text is looked at before it is sealed');

-- ===== Nothing leaves =====
select t_ok((select count(*) from pg_trigger where tgname = 'shared_demo_sends') = 3, 'Email, texts and phone notifications each have a stop');
select set_config('k12.org', id::text, false) from organizations where shared \g /dev/null
select set_config('request.jwt.claims', '', false) \g /dev/null
insert into email_outbox (kind, to_email, subject, body, status) values ('notice', 'sam@example.org', 'Hello', 'A sample', 'Queued') returning id as mail \gset
update email_outbox set status = 'Queued' where id = :'mail';
select t_ok((select status = 'Skipped' and error ~ 'sends none' from email_outbox where id = :'mail'), 'A message is listed and never queued, even by a job, even asked again');

-- ===== Nobody's keys, and nobody locked out =====
select pg_temp.as_(:'ANA');
select t_ok(count(*) >= 12, 'Every table that holds keys, addresses or locks has a stop (' || string_agg(tgrelid::regclass::text, ', ') || ')') from pg_trigger where tgname = 'shared_demo_refuses';
select t_ok(pg_temp.says(format('insert into push_subscriptions (person, endpoint) values (current_person_id(), ''https://push.example.org/x'')')) ~ 'sends nothing to your phone', 'No phone is rung');
select t_ok(pg_temp.says('insert into org_mfa (org_id, require_groups) values (current_org(), ''{all}'')') ~ 'lock the others out', 'Nobody can ask the others for a second sign-in step');
select t_ok(pg_temp.says('insert into settings (org_id, key, value, basis) values (current_org(), ''demo_mode'', ''false'', ''x'') on conflict (org_id, key) do update set value = excluded.value') ~ 'demo logins stay on' and demo_mode(), 'or turn the demo logins off');

-- ===== Where somebody really is =====
insert into staff_locations (person_id, sharing, lat, lng) values (current_person_id(), true, 47.6205, -122.3493) on conflict (person_id) do update set lat = excluded.lat, lng = excluded.lng;
select t_ok((select coalesce(lat, 0) not between 47 and 48 from staff_locations where person_id = current_person_id()), 'A shared location never keeps the real place');
select set_config('request.headers', '{"x-forwarded-for": "198.51.100.77", "user-agent": "My phone"}', false) \g /dev/null
select t_ok(_sig_request()::text !~ '198|phone', 'and a signature keeps no internet address or device');

-- ===== Every table, now and later =====
select t_ok(count(*) = 0, 'Every district table with words in it has the stop: ' || coalesce(string_agg(c.relname, ', '), 'all'))
  from pg_class c join pg_attribute a on a.attrelid = c.oid and a.attname = 'org_id' and not a.attisdropped
 where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and not exists (select 1 from pg_trigger t where t.tgrelid = c.oid and t.tgname = 'zz_shared_demo_words')
   and exists (select 1 from pg_attribute x where x.attrelid = c.oid and x.attnum > 0 and not x.attisdropped and x.atttypid in ('text'::regtype, 'jsonb'::regtype, 'text[]'::regtype, 'varchar'::regtype));
create table later_notes (id uuid primary key default gen_random_uuid(), note text);
select _org_table('later_notes') \g /dev/null
select t_ok(exists (select 1 from pg_trigger where tgrelid = 'later_notes'::regclass and tgname = 'zz_shared_demo_words'), 'A table made later gets it with its district wall');

create table later_secrets (id uuid primary key default gen_random_uuid(), secret_enc text);
select _org_table('later_secrets') \g /dev/null
select t_ok(pg_temp.says('insert into later_secrets (secret_enc) values (''abc'')') ~ 'keeps no keys', 'and a table of keys made later takes none');

-- ===== A real district is not looked at =====
select set_config('request.headers', '', false), set_config('request.jwt.claims', json_build_object('sub', :'STAFF', 'role', 'authenticated', 'is_anonymous', false, 'email', 'a@real.example', 'app_metadata', '{"provider": "google"}'::json)::text, false), set_config('k12.org', '', false) \g /dev/null
select create_organization('Real ISD', '{hr}', true) ->> 'org' as real \gset
select set_config('k12.org', :'real', false) \g /dev/null
insert into later_notes (org_id, note) select :'real', words from stopped;
select t_ok((select count(*) from later_notes where org_id = :'real') = 16, 'A district''s own names, numbers and addresses are kept as they were typed');
insert into org_mfa (org_id, require_groups) values (:'real', '{admin}') on conflict (org_id) do update set require_groups = excluded.require_groups;
insert into email_outbox (kind, to_email, subject, body, status) values ('notice', 'parent@realmail.test', 'Hello', 'A note', 'Queued') returning id as mail \gset
select t_ok((select status = 'Queued' from email_outbox where id = :'mail') and exists (select 1 from org_mfa where org_id = :'real'), 'its mail is sent, and its second sign-in step is its own');
select t_ok(pg_temp.says('select sis_encrypt(''Call 713-226-1187'')') !~ '^Everybody' and _sig_request()::text !~ 'Not kept', 'and so are its sealed text and its signatures');
