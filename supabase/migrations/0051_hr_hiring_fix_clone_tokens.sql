-- Applied to the dev project on 2026-11-28 as migration 20261128232926_hr_hiring_fix_clone_tokens.

-- A sandbox copy gets fresh reference links: the token is a public key and must be unique across every district.
create or replace function _hire_fresh_token() returns trigger language plpgsql set search_path = public, pg_temp as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then new.token := gen_random_uuid(); end if;
  return new;
end $$;
create trigger application_references_fresh_token before insert on application_references for each row execute function _hire_fresh_token();
