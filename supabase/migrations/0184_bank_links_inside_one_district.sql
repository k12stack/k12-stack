-- A demo sandbox still could not be thrown away on the hosted demo: "update or delete on table records violates
-- foreign key constraint bank_cash_accounts_account_fkey".
--
-- The demo seed linked every bank account to every cash account in the database (0093's bank_cash_accounts), whichever
-- district each belonged to. Loaded beside visitors' sandboxes, it gave the demo district links to records inside
-- those sandboxes; every later sandbox copied them; and a sandbox whose records another district pointed at could not
-- be deleted. The seed now links only the demo district's own accounts (supabase/seed/demo.sql).
--
-- This removes the links that cross from one district into another. A link whose bank account and cash account both
-- belong to the district that holds it is not touched. No district's own setup is such a link: the screens and the
-- server functions only ever pair accounts inside one district.
--
-- core/tests/sandbox_full_demo.test.sql now loads the demo again beside four sandboxes and checks every link.

do $$
declare n int;
begin
  delete from bank_cash_accounts b
   where exists (select 1 from records r where r.id in (b.account, b.bank_account) and r.org_id <> b.org_id);
  get diagnostics n = row_count;
  raise notice '0184: % bank account link(s) that crossed districts removed', n;
end $$;
