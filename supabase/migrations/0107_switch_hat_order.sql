-- Switching hats could fail with "duplicate key value violates unique constraint account_hats_one_active"
-- (work order 2026-12-01, task 6: core/tests/stack_isolation.test.sql found it).
--
-- 0014's switch_hat set every hat's `active` in one UPDATE. A unique index is checked row by row, so when Postgres
-- happened to turn the new hat on before turning the old one off, two hats were active for that moment and the
-- switch failed. Whether it failed depended on row order: going from the System Architect to the Director worked in
-- the tests, going back did not. The UPDATE also wasn't limited to one organization, so someone who owns two
-- districts could have their hats changed in both.
--
-- Now: find the hat's organization, turn the other hats there off, then turn this one on.
create or replace function switch_hat(p_person uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o uuid;
begin
  select org_id into o from account_hats where auth_user_id = auth.uid() and person_id = p_person;
  if o is null then
    return jsonb_build_object('allowed', false, 'reason', 'That isn''t one of your roles.');
  end if;
  update account_hats set active = false
   where auth_user_id = auth.uid() and org_id = o and active and person_id <> p_person;
  update account_hats set active = true
   where auth_user_id = auth.uid() and org_id = o and person_id = p_person and not active;
  return jsonb_build_object('allowed', true);
end $$;
revoke all on function switch_hat(uuid) from public;
grant execute on function switch_hat(uuid) to authenticated;

select _hand_functions_to_app();
