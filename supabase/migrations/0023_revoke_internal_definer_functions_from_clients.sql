-- Applied to the dev project on 2026-11-28 as migration 20261128162343_revoke_internal_definer_functions_from_clients.

-- These SECURITY DEFINER helpers are internal: they are called only from other
-- definer functions (owned by postgres / k12_app) and from pg_cron. Clients must
-- not be able to call them directly through the API.
revoke execute on function public._clone_org(uuid, uuid, interval) from public, anon, authenticated;
revoke execute on function public.auth_user_for_email(text) from public, anon, authenticated;
revoke execute on function public.sweep_all_organizations() from public, anon, authenticated;
revoke execute on function public._enable_stacks(text[], uuid) from public, anon, authenticated;
grant execute on function public._clone_org(uuid, uuid, interval) to k12_app, service_role;
grant execute on function public.auth_user_for_email(text) to k12_app, service_role;
grant execute on function public.sweep_all_organizations() to k12_app, service_role;
grant execute on function public._enable_stacks(text[], uuid) to k12_app, service_role;
