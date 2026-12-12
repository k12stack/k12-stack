-- A fresh demo sandbox showed things that had not happened yet: a request "received -1 days ago", history dated next week.
--
-- Opening a sandbox moves every date forward by the whole weeks since the demo district was seeded, so a Monday stays
-- a Monday (0020). The weeks were rounded to the nearest: four to six days after seeding the copy moved seven days,
-- further than time had. It now moves by the whole weeks that have fully passed, so a copy is never ahead of today.
-- A copy can be up to six days behind instead, which reads as a district that was busy last week.
--
-- This does not cover demo data loaded on a later day than the district was seeded: those rows are dated from their
-- own load day and still run ahead by the days between (docs/backlog.md). 0182 keeps roles in force either way.

do $$
declare src text; old text := 'make_interval(days => (round((current_date - coalesce(tpl.seeded_at, tpl.created_at)::date) / 7.0) * 7)::int)';
begin
  src := replace(pg_get_functiondef('start_demo(text)'::regprocedure), E'\r', '');
  if position(old in src) = 0 then raise exception 'start_demo changed: anchor not found'; end if;
  execute replace(src, old, 'make_interval(days => (floor((current_date - coalesce(tpl.seeded_at, tpl.created_at)::date) / 7.0) * 7)::int)');
end $$;
select _hand_functions_to_app();
