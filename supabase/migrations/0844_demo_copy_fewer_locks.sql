-- The demo's nightly copy leaves tables that hold nothing alone (Dec 29, 2026).
-- One transaction copies every table, and asking a table whether it has rows locks it and each of its indexes until the end. A small server
-- keeps room for about 64 locks for each connection it allows, and each release adds tables. A table whose file is empty has no rows for
-- anybody, and reading a file's size keeps no lock. Nothing else about the copy changes.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0844: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

select pg_temp.swap('_clone_org(uuid,uuid,interval)', $x$where s.nspname = 'public' and c.relkind = 'r' and c.relname <> all (skip)$x$,
  $x$where s.nspname = 'public' and c.relkind = 'r' and c.relname <> all (skip) and pg_relation_size(c.oid) > 0$x$);
select pg_temp.swap('_clone_org(uuid,uuid,interval)', $x$    execute format('select exists (select 1 from %s where org_id = $1)', t.tbl) into has using p_from;$x$,
  $x$    continue when pg_relation_size(t.tbl) = 0;
    execute format('select exists (select 1 from %s where org_id = $1)', t.tbl) into has using p_from;$x$);

-- and the list of the samples' own names and words, made again only after the samples were loaded
select pg_temp.swap('ops.learn_demo(uuid)', $x$where t.relnamespace = 'public'::regnamespace and t.relkind = 'r' and a.atttypid in$x$,
  $x$where t.relnamespace = 'public'::regnamespace and t.relkind = 'r' and pg_relation_size(t.oid) > 0 and a.atttypid in$x$);

select _hand_functions_to_app();
