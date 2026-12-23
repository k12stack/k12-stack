-- What a stranger gets from the six functions that work before a person belongs to a district (0500, docs/organizations.md), and
-- from the API's door (0545). None of them shows a district's records or people. Which districts are here is public: the job board lists them.
\i supabase/seed/demo.sql
select set_config('k12.org', '', false), set_config('k12.test_door', 'closed', false);   -- the real doors, not the tests' (core/tests/helpers.sql)
create function pg_temp.in_(p text, p_provider text default 'google', p_anon boolean default false) returns void language plpgsql as $$ declare u uuid := md5(p)::uuid; begin
  insert into auth.users (id, email, is_anonymous) values (u, case when not p_anon then p end, p_anon) on conflict do nothing;
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u, 'role', 'authenticated', 'is_anonymous', p_anon, 'app_metadata', jsonb_build_object('provider', p_provider), 'email', case when not p_anon then p end)::text, false),
    set_config('request.jwt.claim.sub', u::text, false), set_config('k12.org', '', false); end $$;
create function pg_temp.out_() returns void language sql as $$ select set_config('request.jwt.claims', '', false), set_config('request.jwt.claim.sub', '', false), set_config('k12.org', '', false) $$;
-- Two districts that have things to hide
select pg_temp.in_('owner@hidden.example');
select create_organization('Hidden Valley ISD', array['work_orders', 'business_office'], true) ->> 'org' as hid \gset
insert into settings (key, value, basis, category, label, value_type) values ('test_secret', '"HIDDEN-SETTING"', 'Test', 'Test', 'HIDDEN-LABEL', 'text');
update settings set value = '"HIDDEN-SETTING"' where org_id = :'hid' and key = 'public_finance_url';
insert into roles (name, base) values ('HIDDEN-ROLE', 'Clerk');
insert into cost_codes (code, name, category) select 'HID', 'HIDDEN-CODE', category from cost_codes limit 1;
insert into people (full_name, title, level, email) values ('HIDDEN-PERSON', 'Clerk', 1, 'clerk@hidden.example');
select pg_temp.in_('owner@other.example');
select create_organization('Other Creek ISD', array['work_orders'], true) ->> 'org' as oth \gset
select pg_temp.out_();
create function pg_temp.tells(p text) returns boolean language sql as $$ select p ~* 'hidden|valley|other creek|clerk' $$;

-- ===== Four of the six are parts of the other two, and nobody calls them =====
select t_ok(not exists (select 1 from pg_proc f, unnest(array['anon', 'authenticated', 'service_role']) r where f.pronamespace = 'public'::regnamespace
    and f.proname in ('_signup_state', '_starting_district', '_build_organization', '_stack_needs') and has_function_privilege(r, f.oid, 'execute')), 'The sign-up check, the starting copy, the builder and the stack starter answer nobody from outside');
select t_ok((select count(*) = 4 from pg_proc where pronamespace = 'public'::regnamespace and proname in ('_signup_state', '_starting_district', '_build_organization', '_stack_needs')), 'all four of them');
select t_ok(not exists (select 1 from pg_proc f where f.pronamespace = 'public'::regnamespace and f.proname in ('start_practice', 'use_practice', 'signup_state', 'create_organization') and has_function_privilege('anon', f.oid, 'execute')), 'Someone who is not signed in at all calls none of the others');

-- ===== 1. May a new district start here =====
update signup_doors set mode = 'invited';
insert into signup_invites (email, district, checked_how) values ('invited@hidden.example', 'Hidden Valley ISD', 'test');
select pg_temp.in_('stranger@nowhere.example');
select t_ok(signup_state() = '{"state": "closed", "district": null}', 'A stranger learns only that sign-ups are closed to them, not that anyone else is invited');
select pg_temp.in_('a visitor', 'anonymous', true);
select t_ok(signup_state() = '{"state": "closed", "district": null}', 'and a demo visitor the same');
select pg_temp.in_('invited@hidden.example', 'email');
select t_ok(signup_state() = '{"state": "closed", "district": null}', 'and someone who typed an invited address that neither Google nor Microsoft vouches for');
select pg_temp.in_('invited@hidden.example');
select t_ok(signup_state() = '{"state": "invited", "district": "Hidden Valley ISD"}', 'The invited person sees the name on their own invitation');
update signup_doors set mode = 'open';

-- ===== 2 to 4. Making a district: what it copies, and what it says =====
select t_ok((select kind = 'demo' from organizations where id = _starting_district(null)), 'A new district copies its start from the demo');
select pg_temp.in_('stranger@nowhere.example');
select create_organization('Hidden Valley ISD', array['work_orders', 'business_office'], true) as same \gset
select create_organization('Never Seen ISD', array['work_orders', 'business_office'], true) as fresh \gset
select t_ok((select array_agg(k order by k) from jsonb_object_keys(:'same'::jsonb) k) = (select array_agg(k order by k) from jsonb_object_keys(:'fresh'::jsonb) k)
   and :'same'::jsonb ->> 'slug' ~ '^hidden-valley-isd-[0-9a-f]{4}$' and :'same'::jsonb ->> 'org' <> :'hid', 'A name that is taken still starts a separate district. The answer holds the new one''s number and web address, and nothing else');
-- A longer address says the plain one is taken. That is public already: the job board lists every district (approved by the owner, Nov 2026)
select t_ok(public_districts()::text ~ 'Hidden Valley', 'which only says what the public job board says');
do $$ declare t text; n int; begin   -- every district table, in the two new ones
  for t in select c.table_name from information_schema.columns c join information_schema.tables b using (table_schema, table_name) where c.table_schema = 'public' and c.column_name = 'org_id' and b.table_type = 'BASE TABLE' loop
    execute format('select count(*) from %I x join organizations o on o.id = x.org_id where o.created_by = md5(''stranger@nowhere.example'')::uuid and to_jsonb(x)::text ~ ''HIDDEN-''', t) into n;
    if n > 0 then raise exception 'FAIL - % holds another district''s words', t; end if;
  end loop; perform t_ok(true, 'and no table of the new district holds a word of the one that was here'); end $$;
select t_ok(not pg_temp.tells(whoami()::text), 'The new owner''s own profile names no other district') where whoami() -> 'org' ->> 'name' = 'Never Seen ISD';
select t_ok(position(:'hid' in my_organizations()::text) = 0 and position(:'oth' in my_organizations()::text) = 0 and jsonb_array_length(my_organizations()) = 2, 'nor does their list of districts');

-- ===== 5 and 6. A practice district, and leaving it =====
select t_ok(start_practice('Hidden Valley ISD', array['work_orders']) = '{"allowed": false, "reason": "A practice district belongs to the demo. Sign out of your account first."}', 'An account gets no practice district');
select t_ok(use_practice(true) = '{"allowed": false, "reason": "You have no practice district. Start one."}', 'and is told only about its own');
select pg_temp.in_('a visitor', 'anonymous', true);
select t_ok(use_practice(true) = '{"allowed": false, "reason": "You have no practice district. Start one."}' and use_practice(false) = '{"allowed": true, "practice": false}', 'A visitor without one hears the same');
select start_practice('Hidden Valley ISD', array['work_orders']) as mine \gset
select t_ok((select array_agg(k order by k) from jsonb_object_keys(:'mine'::jsonb) k) = '{allowed,expires_at,org}' and (:'mine'::jsonb ->> 'org')::uuid not in (:'hid', :'oth'), 'With one, they get its number and its last day, whatever they call it');
set role authenticated;
select t_ok(current_org() = (:'mine'::jsonb ->> 'org')::uuid and (select count(*) from work_orders) = 0 and (select count(*) from people) = 2 and not exists (select 1 from settings where value::text ~ 'HIDDEN-'), 'It holds nobody''s records, and they see no others');
reset role;
select pg_temp.in_('another visitor', 'anonymous', true);
select t_ok(use_practice(true) ->> 'allowed' = 'false', 'Nobody opens someone else''s');

-- ===== A server with no demo =====
begin;
update organizations set kind = 'district' where kind = 'demo';
insert into org_members (org_id, auth_user_id, role) select id, md5('owner@other.example')::uuid, 'owner' from organizations where id = 'a0000000-0000-0000-0000-000000000001';
select t_ok(_starting_district(null) is null, 'With no demo, a new district never copies one that people use');
select pg_temp.in_('stranger2@nowhere.example');
select t_ok(create_organization('New ISD', array['work_orders'], true) = '{"allowed": false, "reason": "This server has no starting district to copy, so a new one can''t start here."}', 'so it is refused');
select pg_temp.in_('a third visitor', 'anonymous', true);
select t_ok(start_practice('Practice', array['work_orders']) = '{"allowed": false, "reason": "There is no demo on this server."}', 'and a visitor starts no practice district there');
rollback;

-- ===== The API's door, which is not one of the six: it runs behind the wall, in the district the key itself names =====
insert into auth.users (id, email) values (md5('owner@hidden.example')::uuid, 'owner@hidden.example') on conflict do nothing;
select pg_temp.in_('owner@hidden.example');
select set_api(true, true), set_api_stack('work_orders', 'read');
select make_api_key('Old help desk', false, '[{"app": "work_orders", "mode": "read"}]', current_date + 30) ->> 'key' as key \gset
select pg_temp.out_();
create function pg_temp.door(p_org uuid, p_key text) returns text language plpgsql as $$ declare h text := encode(sha256(convert_to(p_key, 'UTF8')), 'hex'); a text; begin
  a := api_about(p_org, h)::text; perform pg_temp.out_(); a := a || api_read(p_org, h, 'work_orders', 0, 10)::text; perform pg_temp.out_(); a := a || api_write(p_org, h, 'work_orders', '[{"title": "x"}]', true)::text; perform pg_temp.out_(); return a; end $$;
select pg_temp.door(gen_random_uuid(), 'k12_nothing') as nobody \gset
select t_ok(:'nobody' = repeat('{"reason": "That key is not valid. It may have ended or been cancelled.", "status": 401, "allowed": false}', 3), 'A made-up key gets one short sentence: ' || :'nobody');
select t_ok(pg_temp.door(:'hid', 'k12_nothing') = :'nobody', 'The same one when the district is here');
select t_ok(pg_temp.door(:'oth', :'key') = :'nobody', 'The same one for a real key held up to another district');
select t_ok(pg_temp.door(:'oth', 'k12_nothing') = :'nobody' and pg_temp.door(null, :'key') = :'nobody', 'or to one with the API off, or to none');
select t_ok(position('"allowed": true' in pg_temp.door(:'hid', :'key')) > 0, 'The real key in its own district is let in');
select t_ok((select count(*) from api_calls where org_id = :'oth') = 0 and not exists (select 1 from work_orders where org_id = :'oth'), 'and nothing of the others'' tries was written');
select t_ok(not exists (select 1 from pg_proc f, unnest(array['anon', 'authenticated']) r where f.pronamespace = 'public'::regnamespace and f.proname in ('_api_open', '_api_close', 'api_read', 'api_write', 'api_about') and has_function_privilege(r, f.oid, 'execute')), 'Only the server''s own door reaches these, never a browser');
