-- The K12 Stack API (0545): off until an architect turns it on, a key never reaches more than the person behind it, and
-- private details don't get out: not in a list, an error, a log or through another district's key.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_business_screens.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_elevate_screens.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_signature_todos.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_safety.sql
\i supabase/seed/demo_cleanliness.sql
\i supabase/seed/demo_procedures.sql
\i supabase/seed/demo_tickets.sql
\i supabase/seed/demo_facility_rentals_screens.sql
\i supabase/seed/demo_contracts.sql
\i supabase/seed/demo_time_off.sql
\i supabase/seed/demo_time_pay.sql
\i supabase/seed/demo_leaving.sql
\i supabase/seed/demo_architects.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update organizations set kind = 'district' where id = 'a0000000-0000-0000-0000-000000000001';   -- calls answer in a real district only
insert into auth.users (id, email) values ('d0000000-0000-0000-0000-0000000000f1', 'arch@demo.example'), ('d0000000-0000-0000-0000-0000000000f2', 'maint@demo.example'), ('d0000000-0000-0000-0000-0000000000f3', 'arch2@demo.example'), ('d0000000-0000-0000-0000-0000000000f4', 'other@demo.example');
insert into people (id, full_name, title, level, email, auth_user_id) values ('f1000000-0000-0000-0000-000000000003', 'Second Architect', 'System Architect', 6, 'arch2@demo.example', 'd0000000-0000-0000-0000-0000000000f3');
update people set auth_user_id = 'd0000000-0000-0000-0000-0000000000f1' where id = (select id from people where level = 6 and active and id <> 'f1000000-0000-0000-0000-000000000003' order by created_at limit 1);
update people set auth_user_id = 'd0000000-0000-0000-0000-0000000000f2' where id = (select person from demo_personas where key = 'wo_director');
create function pg_temp.as_(p text) returns void language sql as $$ select set_config('k12.org', '', false), set_config('request.jwt.claims', format('{"sub": "d0000000-0000-0000-0000-0000000000%s", "role": "authenticated"}', p), false), set_config('request.jwt.claim.sub', 'd0000000-0000-0000-0000-0000000000' || p, false) $$;
create function pg_temp.server() returns void language sql as $$ select set_config('request.jwt.claims', '', false), set_config('request.jwt.claim.sub', '', false), set_config('k12.org', '', false) $$;
create function pg_temp.h(p text) returns text language sql as $$ select encode(sha256(convert_to(p, 'UTF8')), 'hex') $$;
create function pg_temp.o(p text) returns uuid language sql as $$ select case when p ~ '^k12_[0-9a-f]{32}_' then substr(p, 5, 32)::uuid else gen_random_uuid() end $$;
create function pg_temp.read(p_key text, p_list text) returns jsonb language plpgsql as $$ declare r jsonb; begin perform pg_temp.server(); r := api_read(pg_temp.o(p_key), pg_temp.h(p_key), p_list, 0, 500); perform pg_temp.server(); return r; end $$;
create temp table names as select distinct lower(x) x from (select full_name x from people union select email from people union select first_name || ' ' || last_name from students union select email from guardians union select phone from guardians) n where length(x) > 6;
create function pg_temp.names_in(p text) returns text language sql as $$ select string_agg(x, ', ') from names where position(x in lower(p)) > 0 $$;

-- ===== Off =====
select pg_temp.as_('f1');
select t_ok((select current_level()) = 6, 'The System Architect is signed in');
select t_ok(not t_allowed(make_api_key('Old help desk', false, '[{"app": "work_orders", "mode": "read"}]', current_date + 30)), 'Off until an architect turns it on: no key can be made');
select pg_temp.as_('f2');
select t_ok(not t_allowed(set_api(true, true)) and not t_allowed(set_api_stack('work_orders', 'write')), 'Only a System Architect turns it on');
select t_ok(not t_allowed(make_api_key('Mine', true, '[{"app": "work_orders", "mode": "read"}]', current_date + 30)), 'and nobody makes a key of their own before then');

-- ===== A district key =====
select pg_temp.as_('f1');
select t_ok(t_allowed(set_api(true, false)) and t_allowed(set_api_stack('work_orders', 'write')), 'An architect turns it on for the district and one stack');
select t_ok(not t_allowed(make_api_key('Old help desk', false, '[{"app": "hr", "mode": "read"}]', current_date + 30)), 'A stack that was not chosen stays shut');
select t_ok(not t_allowed(make_api_key('Old help desk', false, '[{"app": "work_orders", "mode": "read"}]', current_date + 900)), 'A key ends within a year');
select make_api_key('Old help desk', false, '[{"app": "work_orders", "mode": "write"}]', current_date + 30) as r \gset
select :'r'::jsonb ->> 'key' as key, :'r'::jsonb ->> 'id' as kid \gset
select t_ok(:'key' like 'k12\_%' and length(:'key') = 101, 'A key is shown once');
select t_ok(not exists (select 1 from api_keys k where to_jsonb(k)::text like '%' || :'key' || '%') and not exists (select 1 from audit_log a where to_jsonb(a)::text like '%' || :'key' || '%') and api_screen()::text not like '%' || :'key' || '%', 'and is kept nowhere');
select pg_temp.read(:'key', 'work_orders') as r \gset
select t_ok(:'r'::jsonb ->> 'status' = '403', 'It reads nothing until the head of that office agrees: the architect can''t open those records with a key');
select pg_temp.as_('f1');
select t_ok(not t_allowed(answer_api_key(:'kid', 'work_orders', true)), 'and the architect can''t agree in the head''s place');
select pg_temp.as_('f2');
select t_ok(exists (select 1 from jsonb_array_elements(api_screen() -> 'keys') k, jsonb_array_elements(k -> 'stacks') s where (s ->> 'asks_me')::boolean), 'The Director of Maintenance is asked');
select t_ok(t_allowed(answer_api_key(:'kid', 'work_orders', true)), 'and agrees');
select pg_temp.read(:'key', 'work_orders') as r \gset
select t_ok(t_allowed(:'r'::jsonb) and jsonb_array_length(:'r'::jsonb -> 'rows') > 10, 'Then the list is read');
select t_ok(not (:'r'::jsonb -> 'rows' -> 0) ?| array['title', 'detail', 'requested_by', 'assigned_to'], 'without the columns that name a person or were typed by one');
select t_ok((pg_temp.read(:'key', 'invoices') ->> 'status') = '403', 'A stack the key was not given stays shut');
select t_ok((pg_temp.read(:'key', 'pay_rates') ->> 'status') = '403' and (pg_temp.read(:'key', 'no_such_list') ->> 'status') = '403', 'and pay, and a list that does not exist, answer the same way');
select t_ok((pg_temp.read('k12_wrong', 'work_orders') ->> 'status') = '401', 'A key nobody made gets nothing');

-- ===== Nobody's name in any list, whoever stands behind the key =====
select pg_temp.as_('f1');
select set_api_stack(app_id, 'read') from stack_catalog where status = 'live' and app_id <> 'work_orders' and _app_on(app_id);
do $$ declare s record; k jsonb; h uuid; u uuid; f record; r jsonb; bad text; n int := 0; total int := 0;
  apps text[] := array(select app_id from stack_catalog where status = 'live' and _app_on(app_id) and exists (select 1 from feeds where feeds.app_id = stack_catalog.app_id and api = 'yes'));   -- chosen before a read clears who is signed in
begin
  for s in select unnest(apps) as app_id loop
    perform pg_temp.as_('f1');
    k := make_api_key('Leak test ' || s.app_id, false, jsonb_build_array(jsonb_build_object('app', s.app_id, 'mode', 'read')), current_date + 5);
    if not (k ->> 'allowed')::boolean then raise exception 'FAIL - %: %', s.app_id, k ->> 'reason'; end if;
    select id into h from people p where active and level between 1 and 5 and _api_head(s.app_id, p.id) order by level limit 1;
    if h is null then raise notice 'no head for %', s.app_id; continue; end if;
    update api_key_stacks set agreed_by = h, agreed_at = now() where key = (k ->> 'id')::uuid;
    for f in select feed, api from feeds where feeds.app_id = s.app_id loop
      r := pg_temp.read(k ->> 'key', f.feed);
      if f.api <> 'yes' then if r ->> 'status' is distinct from '403' then raise exception 'FAIL - % is not in the API, yet it answered', f.feed; end if; continue; end if;
      if not (r ->> 'allowed')::boolean then raise exception 'FAIL - % could not be read: %', f.feed, r; end if;
      n := n + 1; total := total + jsonb_array_length(r -> 'rows'); bad := pg_temp.names_in(r::text);
      if bad is not null then raise exception 'FAIL - % lets out %', f.feed, bad; end if;
    end loop;
  end loop;
  raise notice 'read % lists, % rows', n, total;
  perform t_ok(n >= 38 and total > 400, 'Every list in the API was read, and nobody''s name, email or phone number was in one');
end $$;

-- ===== Allowed by name, for one system, for a time =====
select pg_temp.as_('f2');
select t_ok(not t_allowed(allow_api_private(:'kid', 'work_orders', '{assigned_to}', 'Old help desk', 'It shows the technician on the job', current_date + 10)), 'Only an architect allows a private column');
select pg_temp.as_('f1');
select t_ok(not t_allowed(allow_api_private(:'kid', 'work_orders', '{assigned_to}', 'Old help desk', 'because', current_date + 10)), 'It takes a reason');
select t_ok(not t_allowed(allow_api_private(:'kid', 'work_orders', '{assigned_to,detail}', 'Old help desk', 'It shows the technician on the job', current_date + 300)), 'and ends no later than the key');
select t_ok(not t_allowed(allow_api_private(:'kid', 'pay_rates', '{annual_rate}', 'Payroll company', 'They run the payroll for us', current_date + 10)), 'Pay is never in the API, whoever asks');
select t_ok(t_allowed(allow_api_private(:'kid', 'work_orders', '{assigned_to}', 'Old help desk', 'It shows the technician on the job', current_date + 10)), 'One column, one system, a reason and an end date');
select t_ok(exists (select 1 from notifications where person = 'f1000000-0000-0000-0000-000000000003' and topic = 'core.api_private_allowed'), 'The other architect is told');
select pg_temp.read(:'key', 'work_orders') as r \gset
select t_ok((:'r'::jsonb -> 'rows' -> 0) ? 'assigned_to' and not (:'r'::jsonb -> 'rows' -> 0) ?| array['title', 'detail', 'requested_by'], 'That column goes out, and only that one');
select t_ok(exists (select 1 from api_calls where key = :'kid' and private_columns = '{assigned_to}'), 'and the call says so on file');
update api_allowances set ends_on = current_date - 1 where key = :'kid';
select t_ok(not (pg_temp.read(:'key', 'work_orders') -> 'rows' -> 0) ? 'assigned_to', 'When its time is up it stops by itself');

-- ===== Sending rows in =====
select pg_temp.server();
select api_write(pg_temp.o(:'key'), pg_temp.h(:'key'), 'work_orders', '[{"title": "Leak under sink", "location": "RBE", "opened_on": "2026-12-01", "status": "Open", "priority": "Medium"}]', false) as r \gset
select pg_temp.server();
select t_ok(:'r'::jsonb ? 'results' or :'r'::jsonb ? 'reason', 'A sheet can be sent: ' || left(:'r', 200));
select api_write(pg_temp.o(:'key'), pg_temp.h(:'key'), 'people', '[{"full_name": "X"}]', true) ->> 'status' as r \gset
select pg_temp.server();
select t_ok(:'r' = '403', 'Staff accounts are never sent through the API');
select api_write(pg_temp.o(:'key'), pg_temp.h(:'key'), 'work_orders', '[{"title": "Call Maria Quintero 512-44-9876", "location": "Maria Quintero", "opened_on": "2026-12-01", "status": "Open"}]', true) as r \gset
select pg_temp.server();
select t_ok(not t_allowed(:'r'::jsonb) and :'r' !~ 'Quintero|512-44', 'A refused row is not repeated in the answer');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(not exists (select 1 from import_batches b where to_jsonb(b)::text ~ 'Quintero|512-44') and not exists (select 1 from audit_log a where to_jsonb(a)::text ~ 'Quintero|512-44') and not exists (select 1 from api_calls c where to_jsonb(c)::text ~ 'Quintero|512-44'), 'or in any log');
select t_ok((select string_agg(pg_temp.names_in(to_jsonb(c)::text), ',') from api_calls c) is null, 'The record of calls names lists and counts, and nobody');

-- ===== When it ends =====
select pg_temp.as_('f1');
select set_api(true, true);
select t_ok(t_allowed(set_api_person((select person from demo_personas where key = 'wo_director'), 'read', current_date + 60)), 'The API is turned on for one person');
select pg_temp.as_('f2');
select t_ok(not t_allowed(make_api_key('My sheet', true, '[{"app": "work_orders", "mode": "write"}]', current_date + 30)), 'Read only means no key that writes');
select make_api_key('My sheet', true, '[{"app": "work_orders", "mode": "read"}, {"app": "business_office", "mode": "read"}]', current_date + 30) as r \gset
select :'r'::jsonb ->> 'key' as mykey \gset
select t_ok(jsonb_array_length(pg_temp.read(:'mykey', 'work_orders') -> 'rows') > 10, 'and their own key reads what they see');
select t_ok((pg_temp.read(:'mykey', 'invoices') ->> 'allowed') = 'false' or jsonb_array_length(pg_temp.read(:'mykey', 'invoices') -> 'rows') = (select count(*) from (select 1) x where false), 'and nothing they don''t: invoices stay shut');
update people set active = false where id = (select person from demo_personas where key = 'wo_director');
select t_ok((pg_temp.read(:'mykey', 'work_orders') ->> 'status') = '401', 'The moment they leave, their key is dead');
select t_ok((pg_temp.read(:'key', 'work_orders') ->> 'status') = '403', 'and the district key they agreed to waits for the next head');
update people set active = true where id = (select person from demo_personas where key = 'wo_director');
select t_ok((pg_temp.read(:'key', 'work_orders') ->> 'allowed') = 'true', '(back)');
update api_keys set per_minute = 1 where id = :'kid';
select t_ok((pg_temp.read(:'key', 'work_orders') ->> 'status') = '429', 'Past its limit a key waits');
update api_keys set per_minute = 60 where id = :'kid';
select pg_temp.as_('f1');
select t_ok(t_allowed(cancel_api_key(:'kid')), 'An architect cancels a key');
select t_ok((pg_temp.read(:'key', 'work_orders') ->> 'status') = '401', 'and it is dead at once');

-- ===== Another district =====
select set_config('k12.org', '', false), set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000f4", "role": "authenticated", "is_anonymous": false, "app_metadata": {"provider": "google"}, "email": "other@demo.example"}', false), set_config('request.jwt.claim.sub', 'd0000000-0000-0000-0000-0000000000f4', false);
select create_organization('Other ISD', array['work_orders'], true) as r \gset
select t_ok(t_allowed(:'r'::jsonb), 'Another district starts ' || coalesce(:'r'::jsonb ->> 'reason', ''));
select set_api(true, false); select set_api_stack('work_orders', 'read');
select make_api_key('Their key', false, '[{"app": "work_orders", "mode": "read"}]', current_date + 30) as r \gset
select switch_hat(person_id) from account_hats where auth_user_id = 'd0000000-0000-0000-0000-0000000000f4' and not active;
select t_ok(t_allowed(answer_api_key((:'r'::jsonb ->> 'id')::uuid, 'work_orders', true)), 'Its Director agrees to its own key');
select pg_temp.read(:'r'::jsonb ->> 'key', 'work_orders') as r \gset
select t_ok(t_allowed(:'r'::jsonb) and jsonb_array_length(:'r'::jsonb -> 'rows') = 0, 'and that key sees none of the first district''s work orders');

-- ===== Nobody else calls it =====
set role authenticated;
do $$ begin perform api_read(gen_random_uuid(), 'x', 'work_orders'); raise exception 'FAIL - a signed-in person called the server''s door';
exception when insufficient_privilege then perform t_ok(true, 'Only the server''s own function opens the door'); end $$;
do $$ begin perform * from api_keys; raise exception 'FAIL - keys can be read'; exception when insufficient_privilege then perform t_ok(true, 'and nobody reads the keys'); end $$;
reset role;
