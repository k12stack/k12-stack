-- Every setting a server function reads is a registered setting, with an owner and a type (work order 2026-12-01,
-- task 10). A district choice that isn't in the registry can't be seen, changed or explained (CLAUDE.md: district
-- choices go in the settings registry, not in code). Session values (k12.org, k12.cloning, k12.purging, and
-- Postgres's own transaction_read_only, which reading_only() asks through current_setting) are not settings and are
-- skipped; legal settings live in legal_setting_defs.
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
create temp table reads as
  select distinct m[2] as key, p.proname as fn
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace and n.nspname = 'public',
         regexp_matches(p.prosrc, '(setting_num|_setting|it_setting|_er_setting|hr_setting_int|legal_value)\(\s*''([a-z0-9_]+)''', 'g') m
   where m[2] <> 'transaction_read_only'
  union
  select distinct m[1], p.proname
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace and n.nspname = 'public',
         regexp_matches(p.prosrc, 'from settings\s+where\s+key\s*=\s*''([a-z0-9_]+)''', 'g') m;

select t_ok((select count(*) from reads) > 50, 'The scan finds the settings functions read');
select t_ok(not exists (
    select 1 from reads r
     where not exists (select 1 from settings s where s.key = r.key)
       and not exists (select 1 from legal_setting_defs d where d.key = r.key)),
  'Every setting a function reads is registered: ' || coalesce((
    select string_agg(r.key || ' (' || r.fn || ')', ', ') from reads r
     where not exists (select 1 from settings s where s.key = r.key)
       and not exists (select 1 from legal_setting_defs d where d.key = r.key)), 'none missing'));
select t_ok(not exists (select 1 from settings where owner is null or value_type is null),
  'Every registered setting has an owner and a type');
