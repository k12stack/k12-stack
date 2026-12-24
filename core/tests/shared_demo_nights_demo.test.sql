-- The shared demo's nights (0730): it starts over at 3 AM Central, a night that fails leaves yesterday's standing, and its dates
-- move by whole weeks on the calendar where the district is. shared_demo_demo.test.sql has the rest.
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
insert into ops.demo_keepers (auth_user_id) values (:'OWNER');
select ops.tend_demo() \g /dev/null

-- ===== At night =====
select date_trunc('day', now() at time zone 'America/Chicago') + interval '1 day' as tomorrow \gset
select t_ok(ops.tend_demo((:'tomorrow'::timestamp + interval '2 hours 59 minutes') at time zone 'America/Chicago') = 'nothing to clear', 'At 2:59 AM Central it stays');
select t_ok(ops.tend_demo((:'tomorrow'::timestamp + interval '3 hours') at time zone 'America/Chicago') = 'started over: night', 'at 3 AM Central it starts over');
select id as demo3 from organizations where shared \gset
update organizations set created_at = (:'tomorrow'::timestamp + interval '3 hours') at time zone 'America/Chicago' where shared;
select t_ok(ops.tend_demo((:'tomorrow'::timestamp + interval '3 hours 5 minutes') at time zone 'America/Chicago') !~ 'started', 'once');
select t_ok(ops.tend_demo((:'tomorrow'::timestamp + interval '15 hours') at time zone 'America/Chicago') !~ 'started', 'and not in the day');
select t_ok(ops.tend_demo((:'tomorrow'::timestamp + interval '45 hours') at time zone 'America/Chicago') = 'started over: night', 'A server that slept through the night catches up');
select t_ok(_demo_starts_over('2026-03-07 20:00-06') = '2026-03-08 03:00-05'::timestamptz and _demo_starts_over('2026-12-24 08:59Z') = '2026-12-24 09:00Z'::timestamptz and _demo_starts_over('2026-12-24 09:00Z') = '2026-12-25 09:00Z'::timestamptz,
            '3 AM is 3 AM on the night the clocks change too');

-- ===== When it can't =====
select id as standing from organizations where shared \gset
delete from ops.demo_resets; select setval('ops.demo_began', 0) \g /dev/null

select pg_temp.as_(:'ANA'); select start_demo('wo_director') \g /dev/null
select create_work_order('Loose handrail', 'By the gym', 'RBE', null, 'Medium', 'Teacher', 'Web form', null, 'Plumbing') \g /dev/null
select pg_temp.as_(null);
create function pg_temp.fails() returns trigger language plpgsql as $$ begin if current_setting('k12.cloning', true) = 'on' then raise exception 'no copy today'; end if; return new; end $$;
create trigger zz_fails before insert on work_orders for each row execute function pg_temp.fails(); alter table work_orders enable always trigger zz_fails;
update organizations set created_at = created_at - interval '3 days' where shared;
select ops.tend_demo() as did \gset
select t_ok(:'did' = 'failed: no copy today' and (select id from organizations where shared) = :'standing' and (select count(*) from organizations where kind = 'sandbox' and expires_at is null) = 1, 'A night that fails leaves yesterday''s demo standing, and nothing half made');
select pg_temp.as_(:'ANA');
select t_ok(current_org() = :'standing' and exists (select 1 from work_orders where org_id = :'standing' and title = 'Loose handrail'), 'with what visitors did, and the visitors still in it');
select pg_temp.as_(null);
select t_ok(ops.tend_demo() !~ 'started|failed', 'The job rests before it tries again');
select t_ok(ops.tend_demo(now() + interval '21 minutes') ~ '^failed', 'and then does');
select ops.tend_demo(now() + n * interval '21 minutes') from generate_series(2, 9) n \g /dev/null
select t_ok((select count(*) from ops.demo_resets where outcome = 'Failed') = 5, 'five times, and no more that night');
select pg_temp.as_(:'OWNER', false);
select t_ok(demo_state() -> 'last' ->> 'says' = 'no copy today', 'Its owner is told why');
select pg_temp.as_(null);
drop trigger zz_fails on work_orders;
-- out of time, as the live server's limit would stop it
create function pg_temp.slow() returns trigger language plpgsql as $$ begin if current_setting('k12.cloning', true) = 'on' then perform pg_sleep(20); end if; return new; end $$;
create trigger zz_slow before insert on work_orders for each row execute function pg_temp.slow(); alter table work_orders enable always trigger zz_slow;
delete from ops.demo_resets; select setval('ops.demo_began', 0) \g /dev/null
set statement_timeout = '5s';
select ops.tend_demo() as did \gset
reset statement_timeout; drop trigger zz_slow on work_orders;
select t_ok(:'did' ~ '^failed' and (select id from organizations where shared) = :'standing', 'One that runs out of time leaves it standing too');
-- A made-up person is missing from the original's copy
delete from ops.demo_resets; select setval('ops.demo_began', 0) \g /dev/null

insert into demo_personas (key, label, description, stack, person) select 'nobody', 'Nobody', 'Nobody', 'core', id from people where org_id = :'standing' limit 1;
select t_ok(ops.tend_demo() = 'failed: The new demo has nobody for nobody', 'and so does one that a made-up person is missing from');
delete from demo_personas where key = 'nobody'; delete from ops.demo_resets; select setval('ops.demo_began', 0) \g /dev/null

select t_ok(ops.tend_demo() = 'started over: night', 'Put right, it starts over');

-- ===== A person whom another visitor's work signed out =====
select pg_temp.as_(:'ANA');
update people set active = false where org_id = (select id from organizations where shared) and template_id = (select person from demo_personas where key = 'pm_director');
select t_ok(not t_allowed(start_demo('pm_director')) and start_demo('pm_director') ->> 'reason' ~ 'away from the demo today' and t_allowed(start_demo('wo_director')), 'is away until the next one, and everybody else is there');
select pg_temp.as_(null);

-- ===== The dates =====
-- Whole weeks, counted on the calendar where the district is: a sample made on a Wednesday stays on a Wednesday
select t_ok(ops.demo_tz() = 'America/Chicago', 'The day is the one in Central time');
update organizations set seeded_at = '2026-12-02 23:30-06' where id = :'TPL';
select t_ok(ops.demo_shift(:'TPL', '2026-12-02') = '0 days' and ops.demo_shift(:'TPL', '2026-12-08') = '0 days' and ops.demo_shift(:'TPL', '2026-12-09') = '7 days' and ops.demo_shift(:'TPL', '2026-12-24') = '21 days',
            'Made late on December 2, it moves a week on December 9 and three by December 24');
update organizations set seeded_at = now() - interval '10 days' where id = :'TPL';
select ops.reset_demo() as cal \gset
select t_ok((select max(due_at) from work_orders where org_id = :'cal') - (select max(due_at) from work_orders where org_id = :'TPL') = interval '7 days' and (select max(created_at) from work_orders where org_id = :'cal') <= now(),
            'Ten days on, what is due moves by a week, and nothing that has happened is in the future');

-- ===== The server stops in the middle =====
-- Everything a stopped start did is undone. A sequence keeps its number, so the next minute knows it was cut off.
delete from ops.demo_resets; select setval('ops.demo_began', 0) \g /dev/null

select id as standing from organizations where shared \gset
update organizations set created_at = now() - interval '3 days' where shared;
select setval('ops.demo_began', extract(epoch from now())::bigint) \g /dev/null
select ops.tend_demo() as did \gset
select t_ok(:'did' = 'the last one was cut off' and (select id from organizations where shared) = :'standing' and (select says ~ 'stopped partway' from ops.demo_resets order by id desc limit 1), 'A start that the server''s own stop cut off is written down, and yesterday''s demo stands');
select t_ok(ops.tend_demo(now() + interval '1 hour') !~ 'started', 'It is not tried again that night');
select t_ok(ops.tend_demo(now() + interval '21 hours') ~ 'started over: night', 'but the next');
select ops.ask_demo_reset('button') \g /dev/null
select setval('ops.demo_began', extract(epoch from now() + interval '1 day')::bigint) \g /dev/null
select ops.tend_demo() as did \gset
select t_ok(:'did' = 'the last one was cut off' and not exists (select 1 from ops.demo_resets where outcome = 'Asked'), 'A press of the button that was cut off doesn''t run by itself either');
select setval('ops.demo_began', extract(epoch from now())::bigint) \g /dev/null
delete from ops.demo_resets where outcome = 'Failed'; insert into ops.demo_resets (why, started_at, outcome) values ('night', now() + interval '1 second', 'Done');

-- ===== A small server comes first =====
update organizations set created_at = now() - interval '3 days' where shared;
update organizations set expires_at = now() - interval '1 hour' where kind = 'sandbox' and not shared;
select count(*) as ended from organizations where kind = 'sandbox' and not shared \gset
select set_config('k12.test_rest', 'the server is slow', false) \g /dev/null
select t_ok(ops.tend_demo((date_trunc('day', now() at time zone 'America/Chicago') + interval '1 day 3 hours 30 minutes') at time zone 'America/Chicago') = 'the server is slow' and ops.clear_demo_copy() = 'the server is slow', 'On a slow or busy server neither the night nor the deleting begins');
select set_config('k12.test_rest', '', false), set_config('k12.test_door', 'just started', false) \g /dev/null
select t_ok(ops.tend_demo() = 'the server has just started' and (select count(*) from organizations where kind = 'sandbox' and not shared) = :ended, 'nor in the first quarter hour after a restart');
select set_config('k12.test_door', '', false) \g /dev/null
select set_config('k12.test_rest', 'the server is slow', false) \g /dev/null
select t_ok(ops.tend_demo((date_trunc('day', now() at time zone 'America/Chicago') + interval '1 day 5 hours') at time zone 'America/Chicago') = 'started over: night', 'At 5 AM it no longer waits for a server that is always slow');
select set_config('k12.test_rest', '', false) \g /dev/null
