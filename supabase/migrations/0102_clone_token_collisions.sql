-- 0102. A sandbox copy must mint its own one-time tokens.
--
-- Found by clicking a stack in the demo: duplicate key value violates unique constraint
-- "family_invitations_token_sha256_key".
--
-- These columns hold the hash of a one-time link, and a link is a public key: it has to be unique across every
-- district, so the unique index is on the hash alone rather than on (org_id, hash). _clone_org copies the rows
-- verbatim, so the second district to hold the same seeded invitation collides and the whole clone fails -- which
-- means creating a sandbox fails, which means opening any stack in the demo fails.
--
-- 0051 already met this and set the pattern: a before-insert trigger that mints a fresh value while cloning. It
-- fixed application_references.token and nothing else. Same treatment here for the rest, found by auditing every
-- unique index on a per-district table whose key does not include org_id and whose value a clone copies unchanged.
--
-- A fresh value is also the honest answer, not a workaround: the plaintext token is never stored, only its hash, so
-- a copied hash is a link nobody can present anyway. The sandbox gets its own links, which is what a separate
-- district copy should have.

create or replace function _clone_fresh_token() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') <> 'on' then return new; end if;
  -- tg_argv[0] is the column to replace; every one of these holds a 64-character hex sha256
  new := jsonb_populate_record(new, to_jsonb(new) || jsonb_build_object(
           tg_argv[0], encode(sha256(gen_random_uuid()::text::bytea), 'hex')));
  return new;
end $$;

drop trigger if exists family_invitations_fresh_token on family_invitations;
create trigger family_invitations_fresh_token before insert on family_invitations
  for each row execute function _clone_fresh_token('token_sha256');
drop trigger if exists family_welcomes_fresh_token on family_welcomes;
create trigger family_welcomes_fresh_token before insert on family_welcomes
  for each row execute function _clone_fresh_token('token_sha256');

-- ---------------------------------------------------------------- the history trigger fought the clone
--
-- Next failure from the same click: new row violates row-level security policy "org_wall" for table
-- "grade_history". _clone_org copies rows as the table owner, so RLS does not apply to its own inserts, and it
-- never sets k12.org. But _grade_history is a separate SECURITY DEFINER function owned by k12_app, which cannot
-- bypass the wall (docs/organizations.md) -- so when the clone copied a grades row, the trigger tried to write
-- history for the target org while current_org() was still the template, and the wall refused it.
--
-- Skipping while cloning is right on its own terms, not just to get past the wall: grade_history is a per-district
-- table that the clone already copies, so the trigger was about to add a second, invented history row for every
-- grade it copied. A copy is not a grade change.
create or replace function _grade_history() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return new; end if;
  if tg_op = 'UPDATE' and old.score is not distinct from new.score and old.excused = new.excused then return new; end if;
  insert into grade_history (assignment, student, old_score, new_score, old_excused, new_excused, changed_by, org_id)
  values (new.assignment, new.student, case when tg_op = 'UPDATE' then old.score end, new.score,
          case when tg_op = 'UPDATE' then old.excused end, new.excused, current_person_id(), new.org_id);
  return new;
end $$;

-- ---------------------------------------------------------------- why the tests did not catch this
--
-- sandbox_demo.test.sql does clone: start_demo() runs _clone_org for real, several times. But it clones the core
-- test fixture, which has no family_invitations row and no grades row, so neither path was ever exercised. Three
-- clone-breaking bugs in a row (0100's account guard, 0101's library history, and these two) all got through the
-- same hole: the only data that reaches a clone in the suite is the fixture's, and the demo seed's shapes are what
-- actually break it.
--
-- Verified here by cloning the seeded demo district four times in a row on a local build -- 94 records each time,
-- and all four sandboxes minted distinct tokens. A clone test that runs against scripts/load-demo.sh data, rather
-- than the fixture, is the thing that would make this a test failure instead of a click in the demo. Worth doing,
-- and bigger than this fix.

select _hand_functions_to_app();
