-- Every table the application owns has row-level security (work order 2026-12-01, task 11).
-- Application schemas: public and ops. Supabase's own schemas (auth, storage, realtime, cron, net, vault...) are theirs.
select t_ok(not exists (
    select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
     where n.nspname in ('public', 'ops') and c.relkind in ('r', 'p') and not c.relrowsecurity),
  'Every table in public and ops has row-level security: ' || coalesce((
    select string_agg(n.nspname || '.' || c.relname, ', ') from pg_class c join pg_namespace n on n.oid = c.relnamespace
     where n.nspname in ('public', 'ops') and c.relkind in ('r', 'p') and not c.relrowsecurity), 'none without'));
