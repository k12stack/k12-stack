-- 0021 Human Resource Stack: read a district setting for this district only.
--
-- hr_setting_int() and _hr_tz() aren't security definer, so when trusted code calls them as a role that sees every
-- district (the demo seed in the SQL editor, a maintenance script), the row-level wall doesn't narrow the settings to one
-- district and the lookup finds one row per district. Saying the district explicitly fixes that everywhere.

create or replace function hr_setting_int(p_key text, p_default int) returns int
language sql stable set search_path = public as $$
  select coalesce((select (value #>> '{}')::int from settings where key = p_key and org_id = current_org()), p_default)
$$;

create or replace function _hr_tz() returns text language sql stable set search_path = public as $$
  select coalesce((select value #>> '{}' from settings where key = 'hr_time_zone' and org_id = current_org()), 'America/Chicago')
$$;
revoke all on function _hr_tz() from public;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then execute 'revoke all on function _hr_tz() from anon'; end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then execute 'revoke all on function _hr_tz() from authenticated'; end if;
end $$;

select _hand_functions_to_app();
