-- Wave 1, SR-01 (0144): the Core provider registry.
-- Run: core/tests/run.sh core/tests/providers.test.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

-- Every registered provider has the shape its kind promises and is a definer function
do $$ declare bad text; begin
  select string_agg(key, ', ') into bad from core_providers
   where pg_get_function_result(fn) is distinct from _provider_shape(kind)
      or pg_get_function_identity_arguments(fn) <> 'p_args jsonb'
      or not (select prosecdef from pg_proc where oid = fn);
  perform t_ok(bad is null, 'Every registered provider has its kind''s shape' || coalesce(' (wrong: ' || bad || ')', ''));
end $$;

-- An unregistered name is refused, even when a function by that name exists
do $$ begin
  perform call_provider('audience', 'core.nobody');
  perform t_ok(false, 'An unregistered provider is refused');
exception when others then
  perform t_ok(sqlerrm like 'No audience provider is registered as core.nobody%', 'An unregistered provider is refused');
end $$;
do $$ begin
  perform call_provider('audience', 'core_staff_audience');
  perform t_ok(false, 'A function name is not a provider key');
exception when others then perform t_ok(true, 'A function name is not a provider key'); end $$;

-- A function of the wrong shape cannot be registered
create function t_bad_feed(p_args jsonb) returns table (person uuid) language sql security definer as $$ select null::uuid $$;
do $$ begin
  perform _register_provider('report_feed', 'core.bad', 'core', 't_bad_feed(jsonb)', 'Bad');
  perform t_ok(false, 'A feed with the wrong columns cannot be registered');
exception when others then perform t_ok(sqlerrm like 'Provider core.bad%must be%', 'A feed with the wrong columns cannot be registered'); end $$;
create function t_open_feed(p_args jsonb) returns table (record_type text, record_key text, source_ref text, data jsonb)
  language sql as $$ select 'x', 'y', null, '{}'::jsonb $$;
do $$ begin
  perform _register_provider('report_feed', 'core.open', 'core', 't_open_feed(jsonb)', 'Open');
  perform t_ok(false, 'A provider that is not SECURITY DEFINER cannot be registered');
exception when others then perform t_ok(sqlerrm like '%SECURITY DEFINER%', 'A provider that is not SECURITY DEFINER cannot be registered'); end $$;
do $$ begin
  perform _register_provider('report_feed', 'finance.x', 'core', 't_bad_feed(jsonb)', 'x');
  perform t_ok(false, 'A key must start with its module');
exception when others then perform t_ok(true, 'A key must start with its module'); end $$;

-- The browser cannot call the registry or a provider directly
select t_ok(not has_function_privilege('authenticated', 'call_provider(text,text,jsonb)', 'execute'), 'A signed-in browser cannot call call_provider');
select t_ok(not has_function_privilege('authenticated', 'core_staff_audience(jsonb)', 'execute'), 'or a provider function');

-- Core's staff audience: everyone, a department
select t_ok(jsonb_array_length(call_provider('audience', 'core.staff', '{"scope":"all"}')) >= 15, 'Core''s staff audience lists the staff');
select t_ok((select count(*) from jsonb_array_elements(call_provider('audience', 'core.staff', '{"scope":"department","id":"accounts_payable"}'))) = 3,
            'and one department''s staff (Accounts Payable: 3)');
select t_ok(not exists (select 1 from jsonb_array_elements(call_provider('audience', 'core.staff', '{"scope":"all"}')) x
                         join people p on p.id = (x ->> 'person')::uuid where p.level in (0, 6)),
            'Trustees and the System Architect are not staff audiences');
