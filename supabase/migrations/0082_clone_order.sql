-- Fix: sandboxes copy tables in dependency order (audit 2026-11-29, F-06 / T-04).
-- _clone_org (0013) copied tables in catalog order and relied on "set constraints all deferred". Most foreign keys are
-- not deferrable (302 at the time of this fix), so a table could be copied before the table it points to, and the copy
-- failed when the catalog happened to list them that way (CI on main, merge of #42: departure_checklists before people).
-- Now each table is copied after every table it references. Self-references are fine within one insert. A true cycle
-- between tables, if one ever appears, is listed by _clone_cycles() and must use deferrable keys (tested in orgs.test.sql).

-- Tables _clone_org copies (every public table with org_id, minus the ones it skips), parents first
create or replace function _clone_order(p_skip text[]) returns table (tbl regclass, relname text, pos int)
language plpgsql stable security definer set search_path = public as $$
declare remaining oid[]; placed oid[] := '{}'; pick oid; n int := 0;
begin
  remaining := array(select c.oid from pg_class c join pg_namespace s on s.oid = c.relnamespace
                      where s.nspname = 'public' and c.relkind = 'r' and c.relname <> all (p_skip)
                        and exists (select 1 from pg_attribute x where x.attrelid = c.oid and x.attname = 'org_id' and not x.attisdropped)
                      order by c.oid);
  while cardinality(remaining) > 0 loop
    -- the first table whose parents (other copied tables) are all placed
    select r into pick from unnest(remaining) r
     where not exists (select 1 from pg_constraint f where f.conrelid = r and f.contype = 'f' and f.confrelid <> r
                         and f.confrelid = any (remaining))
     order by r limit 1;
    -- a cycle: place the oldest table and rely on its deferrable keys
    if pick is null then pick := remaining[1]; end if;
    n := n + 1;
    tbl := pick::regclass; relname := (select c.relname from pg_class c where c.oid = pick); pos := n;
    return next;
    placed := placed || pick;
    remaining := array_remove(remaining, pick);
  end loop;
end $$;

-- Foreign keys between copied tables that form a cycle (expect none, or only deferrable ones)
create or replace function _clone_cycles(p_skip text[]) returns table (constraint_name text, from_table text, to_table text, is_deferrable boolean)
language sql stable security definer set search_path = public as $$
  with o as (select * from _clone_order(p_skip))
  select f.conname::text, f.conrelid::regclass::text, f.confrelid::regclass::text, f.condeferrable
    from pg_constraint f join o a on a.tbl = f.conrelid join o b on b.tbl = f.confrelid
   where f.contype = 'f' and f.conrelid <> f.confrelid and b.pos > a.pos
$$;

do $$ declare d text; old text; new text; begin
  -- Production's copy was saved with Windows line endings (CR LF), so the text below did not match there (2026-11-30).
  -- Same function, same behavior: drop the CRs before matching.
  d := replace(pg_get_functiondef('_clone_org(uuid, uuid, interval)'::regprocedure), E'\r', '');
  old := $o$for t in select c.oid::regclass as tbl, c.relname from pg_class c join pg_namespace s on s.oid = c.relnamespace
            where s.nspname = 'public' and c.relkind = 'r' and c.relname <> all (skip)
              and exists (select 1 from pg_attribute x where x.attrelid = c.oid and x.attname = 'org_id' and not x.attisdropped) loop
    cols := ''; sel := '';$o$;
  new := $n$for t in select o.tbl, o.relname from _clone_order(skip) o order by o.pos loop
    cols := ''; sel := '';$n$;
  if position(old in d) = 0 then raise exception '_clone_org has changed; update 0082 to match'; end if;
  execute replace(d, old, new);
end $$;

revoke all on function _clone_order(text[]), _clone_cycles(text[]) from public, anon, authenticated;
select _hand_functions_to_app();
