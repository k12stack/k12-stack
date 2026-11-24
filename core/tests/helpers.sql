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
