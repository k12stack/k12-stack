-- On the live demo, "Check now" on Connectors said the Microsoft 365 simulator answered, but nothing was recorded and
-- the connector stayed Failing.
--
-- A server function in supabase/functions records its result with its own account (service_role), through database
-- functions that are closed to everyone else. On the hosted database a new function is executable only by what a
-- migration grants (its default privileges name k12_app alone), and four of these were revoked from public with no
-- grant to service_role. The service's call was refused, so:
--   pir_connector_checked   a connector check was never recorded (0178)
--   pir_search_finish       a Microsoft 365 search ran but its results were never kept (0178)
--   sync_connection_get     the scheduled rostering pull could not read its connection (0150)
--   sync_stage_scheduled    nor stage what it pulled (0150)
-- The test database granted service_role every function by default, so no test saw it. It now grants what the
-- hosted database grants, and core/tests/service_calls.test.sql checks every function a server function calls with
-- its own account. Signed-in people still cannot call any of these.

do $$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace
            and p.proname in ('pir_connector_checked', 'pir_search_finish', 'sync_connection_get', 'sync_stage_scheduled') loop
    execute format('grant execute on function %s to service_role', f);
  end loop;
end $$;
select _hand_functions_to_app();
