-- K12 Stack: explicit table access
-- New Supabase projects can be created without "Grant API access to new tables automatically",
-- and self-hosted installs may not grant anything by default. This makes access explicit either way:
--   anon (signed out):     nothing
--   authenticated:         read, filtered by row-level security; all writes go through server functions
--   service_role (server): everything, for jobs and imports

grant usage on schema public to authenticated;
grant select on all tables in schema public to authenticated;
alter default privileges in schema public grant select on tables to authenticated;

do $$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on all tables in schema public from anon';
    execute 'revoke all on all sequences in schema public from anon';
    execute 'alter default privileges in schema public revoke all on tables from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    -- Writes only through server functions (security definer), never directly
    execute 'revoke insert, update, delete, truncate on all tables in schema public from authenticated';
    execute 'alter default privileges in schema public revoke insert, update, delete, truncate on tables from authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'grant all on all tables in schema public to service_role';
    execute 'grant all on all sequences in schema public to service_role';
  end if;
end $$;
