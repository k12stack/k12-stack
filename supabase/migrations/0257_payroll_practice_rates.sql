-- 0257 Payroll: made-up practice rates that only a demo or a sandbox can read.
--
-- Why: the tax tables and the TRS rates stay empty until P-01 and P-03 are supplied (decision 0003, G7), so every
-- run says "Pause and confirm" and nothing after Submit can be tried. Approve, Release, Void and Reissue are the
-- Payroll Manager's steps, and the owner asked to test them in the demo. A demo district's data is synthetic already
-- (decision 0003, G1); this lets its rates be synthetic too, without a real district ever reading one.
--
-- What holds, by construction:
--   * A practice row is marked `sample`. It is not law, it cites no source, and it has no verified date. Its
--     source_id is 'DEMO', so every pay line figured from it says so in its own explanation.
--   * Only a demo or a sandbox reads a practice row. The read rule on both tables hides them from a real district, and
--     every payroll function reads the tables as the app's role, under that same rule. A real district's runs go on
--     saying "Pause and confirm" until the real tables are loaded.
--   * A real row still needs its verified date. Only a practice row may go without one.
--   * This migration loads no rate. The practice rows are demo data, so the demo's seed loads them
--     (supabase/seed/demo_payroll.sql).
--   * When P-01 or P-03 is loaded for a year (PY-05, PY-06), that migration deletes the practice rows for the year
--     first: the real row takes the same key.

alter table tax_tables add column sample boolean not null default false;
alter table trs_rates add column sample boolean not null default false;
alter table tax_tables alter column verified drop not null;
alter table trs_rates alter column verified drop not null;
alter table tax_tables add constraint tax_tables_real_rows_are_verified check (sample or verified is not null);
alter table trs_rates add constraint trs_rates_real_rows_are_verified check (sample or verified is not null);
comment on column tax_tables.sample is 'A made-up practice row for a demo or sandbox. Not law. A real district never reads it.';
comment on column trs_rates.sample is 'A made-up practice row for a demo or sandbox. Not law. A real district never reads it.';

-- True only in a demo or a sandbox. With no district at all it is false, so a practice row stays hidden.
create or replace function practice_district() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select o.kind in ('demo', 'sandbox') from organizations o where o.id = current_org()), false)
$$;
grant execute on function practice_district() to authenticated;

drop policy tax_tables_read on tax_tables;
drop policy trs_rates_read on trs_rates;
create policy tax_tables_read on tax_tables for select to authenticated using (not sample or (select practice_district()));
create policy trs_rates_read on trs_rates for select to authenticated using (not sample or (select practice_district()));

select _hand_functions_to_app();
