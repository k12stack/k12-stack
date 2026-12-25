-- One shared demo (0730): every visitor works in the same made-up district, it starts over each night, only its owner may start
-- it over sooner, and a real district on the same server is never touched by any of it.
\i supabase/seed/demo.sql
\set TPL 'a0000000-0000-0000-0000-000000000001'
\set ANA '00000000-0000-0000-0000-0000000000f1'
\set BEN '00000000-0000-0000-0000-0000000000f2'
\set OWNER '00000000-0000-0000-0000-0000000000f8'
\set STAFF '00000000-0000-0000-0000-0000000000f9'
insert into auth.users (id, is_anonymous) values (:'ANA', true), (:'BEN', true), (:'OWNER', false), (:'STAFF', false);
create function pg_temp.as_(p uuid, p_anon boolean default true) returns void language sql as $$
  select set_config('request.jwt.claim.sub', '', false), set_config('k12.org', '', false),
         set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', p, 'is_anonymous', p_anon, 'role', 'authenticated')::text end, false) $$;
-- one number for everything a district has, whichever table it is in
create function pg_temp.rows_in(p_org uuid) returns jsonb language plpgsql as $$
declare t regclass; n bigint; out jsonb := '{}';
begin
  for t in select a.attrelid::regclass from pg_attribute a join pg_class c on c.oid = a.attrelid
            where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and a.attname = 'org_id' and not a.attisdropped
              and c.relname not in ('org_members', 'demo_sessions', 'user_org', 'renter_accounts') loop
    execute format('select count(*) from %s where org_id = $1', t) into n using p_org;
    if n > 0 then out := out || jsonb_build_object(t::text, n); end if;
  end loop;
  return out;
end $$;
create function pg_temp.print(p_org uuid) returns text language plpgsql as $$
declare t regclass; h text; out text := '';
begin
  for t in select a.attrelid::regclass from pg_attribute a join pg_class c on c.oid = a.attrelid
            where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and a.attname = 'org_id' and not a.attisdropped order by a.attrelid::regclass::text loop
    execute format('select md5(coalesce(string_agg(x::text, ''|'' order by x::text), '''')) from %s x where org_id = $1', t) into h using p_org;
    out := md5(out || h);
  end loop;
  return out;
end $$;

-- ===== Nobody has it open yet: the job makes the first one =====
select pg_temp.rows_in(:'TPL') as tpl_rows \gset
select pg_temp.print(:'TPL') as tpl_print \gset
select ops.tend_demo() as did \gset
select t_ok(:'did' = 'started over: first' and (select count(*) from organizations where shared) = 1, 'The job makes the first shared demo');
select id as demo1 from organizations where shared \gset
select t_ok((select count(*) from work_orders where org_id = :'demo1') = (select count(*) from work_orders where org_id = :'TPL')
            and not exists (select 1 from jsonb_object_keys(:'tpl_rows'::jsonb) k where not pg_temp.rows_in(:'demo1') ? k), 'with every kind of record the original has');
select t_ok((select expires_at is null and kind = 'sandbox' and not practice from organizations where id = :'demo1') and not exists (select 1 from org_members where org_id = :'demo1'), 'It has no last day and belongs to nobody');
select t_ok(ops.tend_demo() = 'nothing to clear', 'A minute later there is nothing to do');

-- ===== Two visitors, one district =====
select pg_temp.as_(:'ANA'); set role authenticated;
select start_demo('wo_director') as s1 \gset
select t_ok(t_allowed(:'s1'::jsonb) and (:'s1'::jsonb ->> 'shared')::boolean and current_org() = :'demo1', 'Ana opens the demo everybody shares');
select t_ok((:'s1'::jsonb ->> 'starts_over_at')::timestamptz > now() and to_char((:'s1'::jsonb ->> 'starts_over_at')::timestamptz at time zone 'America/Chicago', 'HH24:MI') = '03:00'
        and (whoami() -> 'org' ->> 'shared')::boolean and whoami() -> 'org' ->> 'starts_over_at' is not null, 'and is told it starts over at 3 AM Central');
select t_ok(whoami() -> 'person' ->> 'name' = 'Demo Maintenance Director', 'as the made-up Director of Maintenance');
select create_work_order('Leaking sink by the stage', 'Drips all day', 'RBE', null, 'Medium', 'Teacher', 'Web form', null, 'Plumbing') ->> 'id' as ana_wo \gset
select pg_temp.as_(:'BEN');
select start_demo('wo_director') ->> 'sandbox' as ben_demo \gset
select t_ok(:'ben_demo' = :'demo1' and exists (select 1 from work_orders where id = :'ana_wo'), 'Ben is in the same demo and sees what Ana did');
select start_demo('bo_ap_manager') ->> 'sandbox' as ap_demo \gset
select t_ok(:'ap_demo' = :'demo1' and whoami() ->> 'stack' = 'business_office' and (select count(*) from budget_status) >= 6, 'Another person is the same demo too');
select start_demo('fr_renter') \g /dev/null
select t_ok(whoami() -> 'renter_org' ->> 'name' = 'Demo Soccer Club (synthetic)' and current_org() = :'demo1', 'A renter as well');
reset role;
select t_ok(pg_temp.print(:'TPL') = :'tpl_print', 'Nothing anybody does changes the original by one letter');
select t_ok(not exists (select 1 from requisitions r join purchase_orders p on p.requisition = r.id where r.org_id = :'demo1' and p.org_id <> :'demo1'), 'What was copied points at the copy');
select pg_temp.as_(null), set_config('k12.org', :'demo1', false) \g /dev/null
select t_ok((select ok from verify_audit_chain()) and public_bond_dashboard() ->> 'enabled' = 'true', 'Its audit chain verifies, and it has its public bond page');

-- "Start over" on an older iPhone app takes that visitor back to the list of people, and deletes nothing
select pg_temp.as_(:'ANA'); set role authenticated;
select reset_sandbox() ->> 'allowed' as out_ \gset
select t_ok(:'out_'::boolean and current_person_id() is null and current_org() is null, 'Start over signs Ana out to the list of people');
reset role; select t_ok(exists (select 1 from work_orders where id = :'ana_wo') and exists (select 1 from demo_sessions where auth_user_id = :'BEN'), 'and leaves the demo, and Ben, as they were');
set role authenticated; select start_demo('wo_director') \g /dev/null

-- ===== Who may start it over =====
select t_ok(not (demo_state() ->> 'may_start_over')::boolean and not t_allowed(start_demo_over()) and not demo_state() ? 'last', 'A visitor may not start it over');
do $$ declare p text; begin
  for p in select key from demo_personas where stack = 'core' or key ~ 'architect|superintendent|chief|cio' loop
    if (start_demo(p) ->> 'allowed')::boolean and ((demo_state() ->> 'may_start_over')::boolean or (start_demo_over() ->> 'allowed')::boolean) then raise exception 'FAIL - % started it over', p; end if;
  end loop;
end $$;
select start_demo('core') ->> 'allowed' as arch \gset
select t_ok(:'arch'::boolean and current_level() = 6 and not t_allowed(start_demo_over()), 'not even as the demo''s own System Architect');
do $$ declare f text; begin
  foreach f in array array['select ops.tend_demo()', 'select ops.reset_demo()', 'select ops.copy_demo(null)', 'select ops.empty_demo()', 'select ops.clear_demo_copy()', 'select ops.row_checks(false)', 'select ops.press_demo_reset()',
      'insert into ops.demo_keepers (auth_user_id) values (auth.uid())', 'select * from ops.demo_resets', 'update organizations set shared = false', 'select _clone_org(null, null, null)'] loop
    begin execute f; raise exception 'FAIL - a visitor ran %', f;
    exception when insufficient_privilege or undefined_table then raise notice 'ok - A visitor can''t run %', f; end;
  end loop;
end $$;
reset role; select t_ok(not exists (select 1 from ops.demo_resets where outcome = 'Asked'), 'and nothing was asked for');
select pg_temp.as_(:'STAFF', false); set role authenticated;
select t_ok(not (demo_state() ->> 'may_start_over')::boolean and not t_allowed(start_demo_over()), 'Nor somebody with an account of their own');
reset role; insert into ops.demo_keepers (auth_user_id) values (:'OWNER'), (:'BEN');
select pg_temp.as_(:'BEN'); set role authenticated;
select t_ok(not t_allowed(start_demo_over()), 'nor a temporary sign-in, whatever list it is on');
select pg_temp.as_(:'BEN', false);
select t_ok(not t_allowed(start_demo_over()), 'or whatever its token says');
select pg_temp.as_(:'OWNER', false);
select t_ok((demo_state() ->> 'may_start_over')::boolean and demo_state() -> 'last' ->> 'outcome' = 'Done', 'The owner''s own account may, and sees how the last one went');
select t_ok(not t_allowed(start_demo_over()) and start_demo_over() ->> 'reason' ~ '15 minutes', 'though not within 15 minutes of the last one');
reset role; update ops.demo_resets set started_at = now() - interval '16 minutes'; select setval('ops.demo_began', 0) \g /dev/null
set role authenticated;
select t_ok((start_demo_over() ->> 'starting_over')::boolean and t_allowed(start_demo_over()), 'They press it, twice');
reset role; select pg_temp.as_(null);
select t_ok((select count(*) from ops.demo_resets where outcome = 'Asked') = 1, 'which asks once');
insert into ops.demo_resets (why, outcome, started_at) select 'button', 'Done', now() - n * interval '1 hour' from generate_series(1, 6) n;
select pg_temp.as_(:'OWNER', false);
select t_ok(not t_allowed(start_demo_over()) and start_demo_over() ->> 'reason' ~ 'six times', 'Six in a day is the most');
select pg_temp.as_(null); delete from ops.demo_resets where why = 'button' and outcome = 'Done';

-- ===== Starting over while people are in it =====
select pg_temp.as_(:'BEN'); select start_demo('fr_renter') \g /dev/null
select pg_temp.as_(null);
select ops.tend_demo() as did \gset
select id as demo2 from organizations where shared \gset
select t_ok(:'did' = 'started over: button' and :'demo2' <> :'demo1' and (select why || outcome from ops.demo_resets order by id desc limit 1) = 'buttonDone', 'A minute later there is a new demo');
select t_ok((select rows_copied > 1000 and megabytes > 0 and says ~ 'seconds' from ops.demo_resets order by id desc limit 1), 'and how long it took and how large the database is are written down');
select t_ok(not exists (select 1 from work_orders where org_id = :'demo2' and title = 'Leaking sink by the stage') and pg_temp.rows_in(:'demo2') -> 'work_orders' = pg_temp.rows_in(:'TPL') -> 'work_orders', 'with nothing in it from before');
select pg_temp.as_(:'ANA'); set role authenticated;
select t_ok(current_org() = :'demo2' and whoami() ->> 'persona' = 'core' and current_person_id() is not null and not exists (select 1 from work_orders where id = :'ana_wo'), 'Ana stays signed in, as the same person, in the new one');
select pg_temp.as_(:'BEN');
select t_ok(current_org() = :'demo2' and whoami() -> 'renter_org' ->> 'name' = 'Demo Soccer Club (synthetic)', 'and so does Ben, the renter');
reset role; select pg_temp.as_(null);
select ops.tend_demo() as did \gset
select t_ok(:'did' = 'nothing to clear' and exists (select 1 from organizations where id = :'demo1'), 'The old one stays a moment, for whoever is halfway through a screen');
update organizations set expires_at = now() - interval '3 minutes' where id = :'demo1';
select ops.tend_demo() as did \gset
select t_ok(:'did' = 'cleared one' and pg_temp.rows_in(:'demo1') = '{}' and not exists (select 1 from organizations where id = :'demo1'), 'then it is deleted, with everything in it');
select t_ok(pg_temp.print(:'TPL') = :'tpl_print', 'and the original is as it was');

-- ===== What was there before 0730 =====
insert into organizations (id, name, slug, kind, expires_at) select ('c0000000-0000-0000-0000-00000000000' || n)::uuid, 'An old private copy', 'sandbox-old-' || n, 'sandbox', now() + interval '6 days' from generate_series(1, 3) n;
insert into org_members (org_id, auth_user_id, role) values ('c0000000-0000-0000-0000-000000000001', :'BEN', 'member');
insert into settings (org_id, key, value, basis) select id, 'test', '1', 'A test' from organizations where slug like 'sandbox-old-%';
select pg_temp.as_(:'ANA'); select start_practice('Practice ISD', '{hr}') ->> 'allowed' as practice \gset
select pg_temp.as_(null);
select ops.reset_demo() \g /dev/null
select t_ok((select count(*) from organizations where slug like 'sandbox-old-%' and expires_at <= now()) = 3 and not exists (select 1 from org_members where org_id = 'c0000000-0000-0000-0000-000000000001'), 'The private copies end');
select t_ok((select count(*) from organizations where practice and expires_at > now()) = (:'practice' = 'true')::int, 'A visitor''s practice district does not');
update organizations set expires_at = now() - interval '1 hour' where kind = 'sandbox' and not shared and not practice;
select ops.tend_demo() from generate_series(1, 12) \g /dev/null
select t_ok(not exists (select 1 from organizations where slug like 'sandbox-old-%') and not exists (select 1 from settings where org_id::text like 'c0000000-%') and exists (select 1 from organizations where shared), 'and are deleted one at a time');
-- a little at a time: with no time at all it stops after a table, and goes on the next minute
select ops.reset_demo() \g /dev/null
update organizations set expires_at = now() - interval '1 hour' where kind = 'sandbox' and not shared and not practice;
select t_ok(ops.clear_demo_copy(0) = 'clearing one' and ops.clear_demo_copy(0) = 'clearing one' and ops.clear_demo_copy() = 'cleared one', 'On a slow server a copy goes in pieces, over several minutes');
select t_ok(current_setting('session_replication_role') = 'origin' and coalesce(current_setting('k12.purging', true), '') = '', 'and every check is on again after it');

-- ===== A real district on the same server =====
select set_config('k12.org', '', false), set_config('request.jwt.claims', json_build_object('sub', :'STAFF', 'role', 'authenticated', 'is_anonymous', false, 'email', 'architect@real.example', 'app_metadata', '{"provider": "google"}'::json)::text, false);
select t_ok(t_allowed(create_organization('Real ISD', '{hr}', true)), 'A real district starts beside the demo');
select t_ok(not (demo_state() ->> 'may_start_over')::boolean, 'Its architect may not start over a demo that has an owner');
delete from ops.demo_keepers;
select t_ok((demo_state() ->> 'may_start_over')::boolean, 'On a server of their own, where no owner is named, they may');
select id as real from organizations where name = 'Real ISD' \gset
select t_ok(not _shared_demo(:'real'), 'A district''s id is never one of the demo''s');
do $$ begin insert into organizations (id, name, slug, kind) values ('dede0000-0000-4000-8000-000000000001', 'X', 'x-isd', 'district'); raise exception 'FAIL - a district took a demo id';
exception when check_violation then raise notice 'ok - and could not be'; end $$;
select pg_temp.print(:'real') as real_print \gset
select ops.reset_demo() \g /dev/null
update organizations set expires_at = now() - interval '1 hour' where kind = 'sandbox' and not shared;
select ops.clear_demo_copy() from generate_series(1, 3) \g /dev/null
select ops.purge_demo() \g /dev/null
select t_ok(pg_temp.print(:'real') = :'real_print', 'Starting over, clearing and tidying change nothing in it, to the letter');
select t_ok(exists (select 1 from auth.users where id = :'STAFF') and exists (select 1 from org_members where org_id = :'real' and auth_user_id = :'STAFF'), 'and its people keep their sign-ins');
do $$ begin perform ops.empty_demo(); raise exception 'FAIL - emptied beside a real district';
exception when raise_exception then if sqlerrm like 'FAIL%' then raise; end if; raise notice 'ok - With a real district on the server, nothing empties the original'; end $$;

-- ===== A district's own server =====
update organizations set kind = 'district' where id = :'TPL'; update organizations set shared = false, expires_at = now() where shared;
select ops.tend_demo() as did \gset
select t_ok(:'did' !~ 'started|failed' and not exists (select 1 from organizations where shared), 'A server with no demo makes none');
select pg_temp.as_(:'ANA');
select t_ok(not (demo_state() ->> 'demo')::boolean, 'and says so');
