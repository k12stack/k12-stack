-- 0101. An organization could not be deleted, so an expired sandbox could never be purged.
--
-- A bug in 0079. curriculum_reviews is append-only, which is right: the library's history is evidence of who moved
-- material between tiers and when, and TEC 31.1011 certification leans on it. But the trigger raised on every
-- delete with no exception at all, including the cascade that runs when a whole organization is removed.
--
-- Every other append-only guard in the system already allows that one case, with the same test: when the parent
-- organization row is already gone, the delete is a cascade from dropping the org, not someone rewriting history.
-- _grade_history_locked (0076) does it, _legal_hold_guard (0070) does it, the disposition log does it. This one did
-- not, and an audit of every before-delete trigger says it was the only one. (_legal_hold_org_guard also refuses,
-- but deliberately and only for kind = 'district' -- a real district with active holds. That stays.)
--
-- What it cost: `delete from organizations` fails for any org that has a single curriculum_reviews row. So
--   - ops.purge_demo() (0045) could not remove an expired sandbox once a visitor had opened the LMS. It catches the
--     failure per organization and counts it as skipped, so nothing was logged loudly and the sandboxes would have
--     accumulated against the 500 ceiling start_demo enforces, until the demo started turning visitors away.
--   - the demo district itself could not be rebuilt, which is what surfaced it.
-- Nothing has expired on the dev project yet (one cleanup run, nothing removed), so this is caught before it bit.

-- search_path is pinned explicitly: 0084 swept every function to pin it, and `create or replace` here would
-- otherwise leave this one unpinned again (core/tests/orgs.test.sql checks for exactly that).
create or replace function _curriculum_reviews_locked() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  -- A cascade from deleting the organization is not a change to the library's history: the org row is already gone.
  -- Any other delete, and every update, is still refused.
  if not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  raise exception 'The library''s history can''t be changed.' using errcode = 'insufficient_privilege';
end $$;

select _hand_functions_to_app();
