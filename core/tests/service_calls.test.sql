-- Every database function a server function calls with its own account can be called by that account (0216).
-- A server function in supabase/functions that calls service.rpc('name') runs as service_role. A function that was
-- revoked from public without a grant to service_role refuses it, and on the hosted database the service then
-- answers but records nothing: "Check now" on Connectors, a finished Microsoft 365 search and the scheduled
-- rostering pull all failed this way.
-- Run: core/tests/run.sh core/tests/service_calls.test.sql
\set called `grep -rhoE "service\.rpc\('[a-z_0-9]+'" supabase/functions | sed -E "s/.*'([a-z_0-9]+)'/\1/" | sort -u | paste -sd, -`
select t_ok(length(:'called') > 40 and :'called' like '%pir_connector_checked%', 'The server functions'' own calls are found: ' || :'called');
select t_ok(not exists (select 1 from unnest(string_to_array(:'called', ',')) n where not exists (select 1 from pg_proc p where p.proname = n and p.pronamespace = 'public'::regnamespace)),
            'Each of them exists in the database');
select t_ok(not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = any (string_to_array(:'called', ','))
                          and not has_function_privilege('service_role', p.oid, 'execute')),
            'The service account may call each of them: ' || coalesce((select string_agg(p.proname, ', ') from pg_proc p where p.pronamespace = 'public'::regnamespace
               and p.proname = any (string_to_array(:'called', ',')) and not has_function_privilege('service_role', p.oid, 'execute')), 'none refused'));
select t_ok(not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = any (string_to_array(:'called', ','))
                          and has_function_privilege('authenticated', p.oid, 'execute') and p.proname in ('pir_connector_checked', 'pir_search_finish', 'sync_stage_scheduled', 'oauth_tokens_put')),
            'A signed-in person still cannot call the ones only a service may call');
