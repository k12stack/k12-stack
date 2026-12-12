-- Opening a demo sandbox failed for every new visitor. Two causes, both in how a district is copied (0013):
--
--   1. A first-of-month column was moved by days. The copy moves every date forward by the whole weeks since the demo
--      district was seeded, so energy_budgets.month (0166: the day must be 1) landed mid-month and the copy was refused, from the
--      day after the Energy demo data was loaded. Such a column now moves by whole months: it stays a first of the
--      month, and no two months land on the same one.
--   2. The automatic legal hold for a public information task (0070) fired while tasks were being copied, so each
--      copied task placed a new hold and the copy of the district's own holds then collided with them, from the day the
--      Public Information demo data was loaded. The copy already carries the holds; the trigger now stands aside.
--
-- core/tests/sandbox_full_demo.test.sql opens a sandbox on the fully seeded demo district, weeks after seeding: no
-- test did before, which is how both got through.

do $$
declare src text; anchor text := $a$        elsif a.typ = 'date' then
          expr := format('(t.%I + %L::interval)::date', a.attname, p_shift);$a$;
begin
  src := pg_get_functiondef('_clone_org(uuid, uuid, interval)'::regprocedure);
  if position(anchor in src) = 0 then raise exception '_clone_org changed: anchor not found'; end if;
  src := replace(src, anchor, $r$        elsif a.typ = 'date' and exists (select 1 from pg_constraint c where c.conrelid = t.tbl and c.contype = 'c'
                 and pg_get_constraintdef(c.oid) ~* ('EXTRACT\(day FROM ' || a.attname || '\) = \(?1\M')) then
          -- a column that must be the first of a month moves by whole months
          expr := format('(t.%I + make_interval(months => %s))::date', a.attname, round(extract(epoch from p_shift) / 86400 / 30.4375)::int);
        elsif a.typ = 'date' then
          expr := format('(t.%I + %L::interval)::date', a.attname, p_shift);$r$);
  execute src;
end $$;

do $$
declare src text; anchor text := $a$declare n int; contact uuid;
begin
$a$;
begin
  src := pg_get_functiondef('_pia_auto_hold()'::regprocedure);
  if position(anchor in src) = 0 then raise exception '_pia_auto_hold changed: anchor not found'; end if;
  src := replace(src, anchor, anchor || $r$  -- copying a district copies its holds too; placing one here would make a second
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return new; end if;
$r$);
  execute src;
end $$;
select _hand_functions_to_app();
