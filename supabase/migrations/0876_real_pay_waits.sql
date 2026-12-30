-- Real pay waits for the same lock as W-4s, orders and the bank and tax files (Dec 29, 2026).
-- 0864 gave the chief over Payroll a button for it. A real district could then have paid people with W-4s and orders still off, before
-- counsel had confirmed the rules. The button now says no there until _real_numbers_open() (0606) is opened by a migration. Turning real
-- pay off always works, and practice districts are as they were.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0876: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

select pg_temp.swap('set_payroll_release(boolean)', $x$  if p_on and not exists (select 1 from payroll_cutover$x$,
$x$  if p_on and not _real_numbers_open() and exists (select 1 from organizations where id = current_org() and kind = 'district') then
    return refuse('payroll.release.enable', 'Real pay is not open to any district yet. The rules for tax, orders and files wait for counsel. You can still compare and sign a run.');
  end if;
  if p_on and not exists (select 1 from payroll_cutover$x$);
select pg_temp.swap('register_compare(text,text,integer)', $x$ when c.signed_at is null then 'Real pay stays off until$x$,
$x$ when not _real_numbers_open() then 'Real pay is not open to any district yet. The rules for tax, orders and files wait for counsel. You can still compare and sign a run.' when c.signed_at is null then 'Real pay stays off until$x$);

-- A made-up person's name says so in brackets. They sign their W-4 as they sign their I-9 (0870): without it, or with it.
select pg_temp.swap('file_w4(uuid,jsonb,text,text)', $x$lower(regexp_replace(trim(coalesce(p_signed_name, '')), '\s+', ' ', 'g')) <> lower(regexp_replace(trim(full_), '\s+', ' ', 'g'))$x$,
  $x$lower(regexp_replace(trim(regexp_replace(coalesce(p_signed_name, ''), '\s*\((synthetic|demo)\)', '', 'gi')), '\s+', ' ', 'g')) <> lower(regexp_replace(trim(regexp_replace(full_, '\s*\((synthetic|demo)\)', '', 'gi')), '\s+', ' ', 'g'))$x$);

select _hand_functions_to_app();
