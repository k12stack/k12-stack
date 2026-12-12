-- 0161 The application role can read the vault secret it was meant to (found loading the demo after 0152 to 0160).
--
-- 0152 gave k12_app (the role that owns every server function, and that nobody can sign in as) usage on the vault
-- schema and select on vault.decrypted_secrets. On Supabase that view reads vault.secrets and calls the vault's own
-- decrypt function, and k12_app had neither, so `_sis_key()` saw no key and every encrypted write was refused with
-- "Encryption key not set" even though the secret existed. Failing closed was right; the missing grants were not.
--
-- What this allows: server functions written in migrations can read vault secrets. No browser role gains anything:
-- anon and authenticated have no rights on the vault, and `_sis_key()` is not executable by them.
-- On a database with no vault (a district's own server using the k12.sis_key setting, or the test database) this does nothing.
do $$ begin
  if not exists (select 1 from pg_namespace where nspname = 'vault') then return; end if;
  execute 'grant usage on schema vault to k12_app';
  execute 'grant select on vault.secrets, vault.decrypted_secrets to k12_app';
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'vault' and p.proname = '_crypto_aead_det_decrypt') then
    execute 'grant execute on function vault._crypto_aead_det_decrypt(bytea, bytea, bigint, bytea, bytea) to k12_app';
  end if;
  if not has_table_privilege('k12_app', 'vault.secrets', 'select') then
    raise exception 'k12_app still cannot read the vault; grant it by hand and run this migration again';
  end if;
end $$;
