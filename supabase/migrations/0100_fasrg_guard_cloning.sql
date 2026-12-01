-- 0100. The chart-of-accounts guard must not re-validate rows a clone is copying.
--
-- This is a bug in 0090 (BF-01). _fasrg_account_guard refuses an account_code record whose FASRG segments are
-- missing or wrong, which is right for someone entering an account. But it fired during _clone_org too, and a
-- clone is not an entry: it copies rows the district already has. Every other guard in the system checks the
-- cloning flag for exactly this reason (0013 set the convention and sets k12.cloning while it copies; 0051, 0061,
-- 0063 and the BF-02 to BF-06 guards all honour it). This one did not, and it was the only one that did not.
--
-- What it cost, which is worth recording because the symptom was nowhere near the cause: a district whose chart of
-- accounts predates 0090 has account codes with no state segments. Copying those rows tripped the guard, so
-- _clone_org failed, so creating a sandbox failed -- and because opening ANY stack in the demo creates a sandbox
-- first, EVERY stack broke at once with a finance error. The dev project is in exactly that state: 7 of the demo
-- district's 14 account codes are pre-0090 rows, and nothing in the demo could be opened.
--
-- The guard still refuses a bad account on entry, which is the whole point of BF-01. It just no longer refuses a
-- copy of a row the district is already living with. Fixing those rows is a data job, not a guard's job: a guard
-- that blocks cloning cannot be worked around by the person who owns the data, and it takes the rest of the
-- district down with it.

create or replace function _fasrg_account_guard() returns trigger
language plpgsql set search_path = public, pg_temp as $$
declare res jsonb; first_bad jsonb;
begin
  -- A sandbox copy is not an entry. Re-checking rows that already exist would mean one non-conforming account,
  -- however old, permanently stops the district from making a sandbox (0013's convention).
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if new.kind <> 'account_code' then return new; end if;
  res := fasrg_check(new.data -> 'fasrg');
  if (res ->> 'ok')::boolean then return new; end if;
  first_bad := (res -> 'refusals') -> 0;
  raise exception 'Account % is not a state account code: %  (%, %)',
        new.key, first_bad ->> 'reason', first_bad ->> 'segment', first_bad ->> 'rule'
    using errcode = 'check_violation';
end $$;

select _hand_functions_to_app();
