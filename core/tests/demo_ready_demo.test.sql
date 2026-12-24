-- 0554: the demo keeps private copies ready, so a first visit doesn't wait for one to be made.
\i supabase/seed/demo.sql
\set TPL 'a0000000-0000-0000-0000-000000000001'
insert into auth.users (id, is_anonymous) select ('00000000-0000-0000-0000-0000000000c' || n)::uuid, true from generate_series(1, 9) n;
create function pg_temp.visit(p_n int, p_persona text) returns jsonb language plpgsql as $$
begin
  perform set_config('request.jwt.claims', format('{"sub":"00000000-0000-0000-0000-0000000000c%s","is_anonymous":true}', p_n), false);
  return start_demo(p_persona);
end $$;
create function pg_temp.rows_in(p_org uuid) returns jsonb language plpgsql as $$
declare t regclass; n bigint; out jsonb := '{}';
begin
  for t in select a.attrelid::regclass from pg_attribute a join pg_class c on c.oid = a.attrelid
            where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and a.attname = 'org_id' and not a.attisdropped
              and c.relname not in ('org_members', 'demo_sessions', 'user_org') loop
    execute format('select count(*) from %s where org_id = $1', t) into n using p_org;
    if n > 0 then out := out || jsonb_build_object(t::text, n); end if;
  end loop;
  return out;
end $$;

-- A family leave as an older load of the demo left it, with no notice day: copying it places the HR task (0562)
alter table absences disable trigger user;
insert into absences (org_id, person, leave_type, starts, ends, status, workdays, calendar_days)
  select :'TPL', id, 'FML', current_date + 30, current_date + 60, 'Requested', 21, 31 from people where org_id = :'TPL' and active and level = 1 order by full_name limit 1;
alter table absences enable trigger user;

-- ===== Making them =====
-- The sweep's own reminders in the demo district first, so that every copy below starts from the same rows
select sweep_all_organizations() \g /dev/null
select ops.keep_demo_ready() as did \gset
select t_ok(:'did' = 'made one' and (select count(*) from organizations where spare) = 1, 'The job makes one copy at a time');
select t_ok(not exists (select 1 from org_members m join organizations g on g.id = m.org_id where g.spare)
            and not exists (select 1 from organizations where spare and created_by is not null), 'A waiting copy belongs to nobody');
select ops.keep_demo_ready() from generate_series(1, 4);
select ops.keep_demo_ready() as did \gset
select t_ok(:'did' = 'ready' and (select count(*) from organizations where spare) = 5, 'It stops at five');
select sweep_all_organizations() as swept \gset
select t_ok(not exists (select 1 from organizations g where g.spare and :'swept'::jsonb ? g.slug) and :'swept'::jsonb ? (select slug from organizations where id = :'TPL'),
            'The hourly sweep passes over waiting copies');
do $$ begin
  update organizations set created_by = '00000000-0000-0000-0000-0000000000c1' where spare;
  raise exception 'FAIL - a waiting copy was given an owner';
exception when check_violation then raise notice 'ok - A waiting copy can''t have an owner'; end $$;

-- ===== A visitor who has not picked a role can't reach one =====
select id as waiting from organizations where spare order by created_at limit 1 \gset
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c9","is_anonymous":true}', false);
select t_ok(not exists (select 1 from organizations where spare), 'A visitor can''t see that a copy is waiting');
select t_ok(not t_allowed(choose_organization(:'waiting')) and not exists (select 1 from people), 'choose it, or read what is in it');
do $$ declare f text; begin
  foreach f in array array['select ops.keep_demo_ready()', 'select ops.demo_loading(true)', 'select ops.copy_demo(null, null)', 'select ops.take_demo_copy(null, null, null)'] loop
    begin execute f; raise exception 'FAIL - a visitor ran %', f;
    exception when insufficient_privilege then raise notice 'ok - A visitor can''t run %', f; end;
  end loop;
end $$;

-- ===== Taking one =====
select clock_timestamp() as t0 \gset
select pg_temp.visit(1, 'wo_director') as v1 \gset
select t_ok(clock_timestamp() - :'t0'::timestamptz < interval '1 second', 'A first visit opens without waiting for a copy to be made');
select t_ok((:'v1'::jsonb ->> 'allowed')::boolean and (:'v1'::jsonb ->> 'new_sandbox')::boolean and :'v1'::jsonb ->> 'sandbox' = :'waiting', 'The visitor gets the copy that waited longest');
select t_ok(current_org() = :'waiting' and whoami() -> 'person' ->> 'name' = 'Demo Maintenance Director', 'and is signed in inside it');
select t_ok(pg_temp.visit(2, 'wo_director') ->> 'sandbox' <> :'waiting', 'The next visitor gets another one');
select t_ok(not exists (select 1 from people where org_id = :'waiting'), 'and sees nothing of the first');
reset role;
select t_ok((select count(*) from org_members where org_id = :'waiting') = 1
            and exists (select 1 from organizations where id = :'waiting' and not spare and created_by = '00000000-0000-0000-0000-0000000000c1' and expires_at > now() + interval '6 days 23 hours'),
            'A copy that was taken has one member and the usual seven days');
select t_ok(ops.keep_demo_ready() = 'one was just taken', 'The next copy waits, so it doesn''t slow the visitor who just came');

-- ===== The same as a copy made on the spot =====
select id as ready from organizations where spare order by created_at limit 1 \gset
update organizations set expires_at = now() where spare and id <> :'ready';
select pg_temp.visit(3, 'wo_director') ->> 'sandbox' as taken \gset
select t_ok(:'taken' = :'ready', 'The last ready copy is taken');
select pg_temp.visit(4, 'wo_director') as v4 \gset
select t_ok((:'v4'::jsonb ->> 'new_sandbox')::boolean and :'v4'::jsonb ->> 'sandbox' <> :'ready', 'With none left, a copy is made on the spot');
select set_config('request.jwt.claims', '', false);
select t_ok(pg_temp.rows_in(:'ready') = pg_temp.rows_in((:'v4'::jsonb ->> 'sandbox')::uuid), 'Both hold the same number of rows in every table');
select t_ok((select max(created_at) from work_orders where org_id = :'ready') = (select max(created_at) from work_orders where org_id = (:'v4'::jsonb ->> 'sandbox')::uuid), 'and the same dates');
select set_config('k12.org', :'ready', false);
select t_ok((select ok from verify_audit_chain()), 'The audit chain of a ready copy verifies');
select set_config('k12.org', '', false);
select t_ok(ops.keep_demo_ready() = 'made one', 'With none left, the job doesn''t wait');

-- ===== When a waiting copy is no longer right =====
update people set template_id = null where org_id in (select id from organizations where spare) and template_id = (select person from demo_personas where key = 'pm_director');
select pg_temp.visit(5, 'pm_director') ->> 'allowed' as did \gset
select t_ok(:'did' = 'true' and (select count(*) from organizations where spare and expires_at > now()) = 1, 'A copy without this login is passed over');
select set_config('request.jwt.claims', '', false);
update organizations set seeded_at = seeded_at - interval '10 days' where id = :'TPL';
update organizations set seeded_at = seeded_at - interval '8 days' where spare;
select id as old_week from organizations where spare and expires_at > now() \gset
select pg_temp.visit(6, 'wo_director') ->> 'sandbox' as fresh \gset
select t_ok(:'fresh' <> :'old_week', 'A copy from before this week''s move of the dates is passed over');
select set_config('request.jwt.claims', '', false);
select ops.keep_demo_ready();
select t_ok(not exists (select 1 from organizations where id = :'old_week' and expires_at > now()), 'and the job retires it');

-- ===== While the demo data is loading =====
select ops.demo_loading(true);
select ops.keep_demo_ready() as did \gset
select t_ok(:'did' = 'the demo data is loading' and not exists (select 1 from organizations where spare and expires_at > now()), 'Loading the demo data retires waiting copies and makes no new ones');
select t_ok(exists (select 1 from organizations where id = :'taken' and expires_at > now()), 'but a visitor''s own copy stays');
select ops.demo_loading(false);
select t_ok(ops.keep_demo_ready() = 'made one', 'After the load, copies are made again');
select sweep_all_organizations();
select t_ok((select count(*) from organizations where spare) = 1, 'The hourly sweep removes the retired ones');

-- ===== When a copy can't be made (0562) =====
update organizations set expires_at = now() where spare;
create function pg_temp.fails() returns trigger language plpgsql as $$ begin if current_setting('k12.cloning', true) = 'on' then raise exception 'no copy today'; end if; return new; end $$;
create trigger zz_fails before insert on work_orders for each row execute function pg_temp.fails();
select ops.keep_demo_ready() as did \gset
select t_ok(:'did' = 'could not make one' and not exists (select 1 from organizations where spare and expires_at > now()), 'A copy that fails leaves nothing behind');
select t_ok(ops.keep_demo_ready() = 'the demo data is loading', 'and the job waits before it tries again');
drop trigger zz_fails on work_orders;
select ops.demo_loading(false);
select t_ok(ops.keep_demo_ready() = 'made one', 'then makes one');

-- ===== When a copy runs out of time (0721) =====
update organizations set expires_at = now() where spare;
create function pg_temp.slow() returns trigger language plpgsql as $$ begin if current_setting('k12.cloning', true) = 'on' then perform pg_sleep(20); end if; return new; end $$;
create trigger zz_slow before insert on work_orders for each row execute function pg_temp.slow();
set statement_timeout = '4s';
select ops.keep_demo_ready() as did \gset
reset statement_timeout;
select t_ok(:'did' = 'could not make one' and not exists (select 1 from organizations where spare and expires_at > now()), 'A copy that runs out of time leaves nothing behind');
select t_ok(ops.keep_demo_ready() = 'the demo data is loading', 'and the job rests half an hour instead of trying again the next minute');
drop trigger zz_slow on work_orders;
select ops.demo_loading(false);

-- ===== Never beside a delete (0721) =====
update organizations set expires_at = now() - interval '1 hour' where spare;
update organizations set claimed_at = now() - interval '1 hour' where claimed_at is not null;
select ops.clear_demo_copy() from generate_series(1, 12) \g /dev/null
select ops.keep_demo_ready(), ops.keep_demo_ready();
select t_ok((select count(*) from organizations where spare and expires_at > now()) = 2, 'Two copies are ready');
insert into organizations (name, slug, kind, expires_at) values ('An old copy', 'old-copy-0721', 'sandbox', now() - interval '3 minutes');
select t_ok(ops.keep_demo_ready() = 'old copies go first', 'With two ready, the old ones are deleted before another is made');
select t_ok(ops.clear_demo_copy() = 'cleared one' and ops.keep_demo_ready() = 'made one', 'and then it is');
select t_ok((select count(*) = 1 and bool_and(command = $c$set statement_timeout = '10min'; select ops.clear_demo_copy()$c$ and schedule = '* * * * *') from cron.job where jobname = 'demo-clear-old'), 'Deleting one may take ten minutes, so a slow try is not undone');

-- ===== A district's own server =====
update organizations set kind = 'district' where id = :'TPL';
select t_ok(ops.keep_demo_ready() = 'no demo here', 'A server with no demo district makes no copies');
