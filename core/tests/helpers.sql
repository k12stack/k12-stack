-- Tests run inside the first organization (created by 0011_organizations); trusted test code sets it directly.
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
-- Test helpers, loaded by seed.sql (and on their own for tests that run without the test district, like demo.test.sql)
create or replace function t_ok(cond boolean, msg text) returns void language plpgsql as $$
begin
  if cond is not true then raise exception 'FAIL - %', msg; end if;
  raise notice 'ok - %', msg;
end $$;
create or replace function t_allowed(r jsonb) returns boolean language sql as $$ select (r ->> 'allowed')::boolean $$;
create or replace function t_rec(p_kind text, p_key text) returns uuid language sql stable as $$
  select id from records where kind = p_kind and key = p_key
$$;
-- Sign-ups are closed on a real server until the owner opens them (0500). Tests sign districts up, so they are open here;
-- core/tests/start_a_district.test.sql closes them again to test the door itself.
do $$ begin if to_regclass('public.signup_doors') is not null then update signup_doors set mode = 'open'; end if; end $$;
-- The demo takes our made-up files only (0548). Tests load rows of their own into it, so that door is open here, except in a
-- practice district; core/tests/demo_files_demo.test.sql closes it again (k12.test_door) to test the door itself.
do $$ begin
  if to_regprocedure('public.demo_files_closed()') is not null and to_regprocedure('public.t_demo_files_closed()') is null then
    execute replace(pg_get_functiondef('demo_files_closed()'::regprocedure), 'public.demo_files_closed()', 'public.t_demo_files_closed()');
    create or replace function demo_files_closed() returns boolean language sql stable security definer set search_path = public as $f$
      select t_demo_files_closed() and (_practice() or coalesce(current_setting('k12.test_door', true), '') = 'closed') $f$;
    revoke all on function t_demo_files_closed() from public, anon, authenticated;
    alter function t_demo_files_closed() owner to k12_app;
    grant execute on function t_demo_files_closed() to k12_app;
  end if;
end $$;
-- A new district copies its start from the demo, never from a district people use (0500). The tests without the demo have staff
-- in the first organization, so there it stands in for the demo; core/tests/before_a_district_demo.test.sql turns that off
-- (k12.test_door) to test the real one.
do $$ begin
  if to_regprocedure('public._starting_district(uuid)') is not null and to_regprocedure('public.t_starting_district(uuid)') is null then
    execute replace(replace(pg_get_functiondef('_starting_district(uuid)'::regprocedure), 'public._starting_district(', 'public.t_starting_district('), 'SECURITY DEFINER', '');
    revoke all on function t_starting_district(uuid) from public, anon, authenticated;
    create or replace function _starting_district(p_not uuid) returns uuid language sql stable security definer set search_path = public as $f$
      select case when coalesce(current_setting('k12.test_door', true), '') = 'closed' then t_starting_district(p_not)
        else coalesce((select id from organizations where kind = 'demo' and id is distinct from p_not limit 1), (select id from organizations where id = 'a0000000-0000-0000-0000-000000000001' and id is distinct from p_not), t_starting_district(p_not)) end $f$;
  end if;
end $$;
-- The shared demo's job leaves a server alone for its first quarter hour (0730). A test server is always that new.
do $$ begin
  if to_regprocedure('ops.just_started()') is not null then
    create or replace function ops.just_started() returns boolean language sql stable set search_path = pg_catalog as $f$ select coalesce(current_setting('k12.test_door', true), '') = 'just started' $f$;
    create or replace function ops.server_needs_rest() returns text language sql volatile security definer set search_path = pg_catalog, ops as $f$
      select case when ops.just_started() then 'the server has just started' else nullif(current_setting('k12.test_rest', true), '') end $f$;
  end if;
end $$;
