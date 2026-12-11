-- 0208 Student-field encryption moves from AES-128 to AES-256 (post-quantum readiness, Dec 2026). The district's
-- seal key from 0206 (sig_seal_identities.key_cipher) moves with it, since it is sealed with the same district key.
-- pgp_sym_encrypt with no options uses AES-128 and a SHA-1 key step. Post-quantum guidance (CNSA 2.0) asks for
-- AES-256, so new writes use cipher-algo=aes256 and s2k-digest-algo=sha256.
--
-- Old rows stay readable with no change: a PGP message names its own cipher, and pgp_sym_decrypt reads it from
-- there. Nothing in this migration rewrites stored data. sis_reencrypt_aes256() rewrites the older rows, and only
-- when the owner runs it with p_apply => true (docs/design/sis-safeguards.md, "Re-encrypting older fields").

create or replace function sis_encrypt(p_text text) returns bytea language sql security definer set search_path = public as $$
  select case when p_text is null then null
              else extensions.pgp_sym_encrypt(p_text, _sis_key(), 'cipher-algo=aes256, s2k-digest-algo=sha256') end
$$;
revoke all on function sis_encrypt(text) from public, anon, authenticated;

-- The cipher a stored field was written with: 9 = AES-256, 7 = AES-128 (RFC 4880 symmetric algorithm ids).
-- pgcrypto writes a new-format symmetric-key packet first: tag byte 0xC3, a length byte, version 4, then the cipher.
create or replace function _sis_cipher(p bytea) returns int language sql immutable set search_path = public as $$
  select case when p is null or length(p) < 4 then null
              when get_byte(p, 0) = 195 and get_byte(p, 2) = 4 then get_byte(p, 3) end
$$;
revoke all on function _sis_cipher(bytea) from public, anon, authenticated;

-- Personal AI keys (0201) are sealed with the same district key; they now go through sis_encrypt.
create or replace function ai_my_key_save(p_provider text, p_model text, p_key text, p_base_url text default null) returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare me uuid := current_person_id(); k text := trim(coalesce(p_key, '')); u text := nullif(trim(coalesce(p_base_url, '')), '');
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if not _ai_personal_on() then return refuse('ai.personal_key', 'Your district has turned personal AI keys off (setting ai_personal_keys).'); end if;
  if p_provider not in ('anthropic', 'openai') then return refuse('ai.personal_key', 'Choose Anthropic, or OpenAI (or a server that speaks its shape).'); end if;
  if length(trim(coalesce(p_model, ''))) < 2 then return refuse('ai.personal_key', 'Name the model, as your provider spells it.'); end if;
  if length(k) < 20 or length(k) > 400 or k ~ '\s' then return refuse('ai.personal_key', 'That does not look like an API key.'); end if;
  if u is not null and (p_provider <> 'openai' or u !~ '^https://[^\s]+$') then return refuse('ai.personal_key', 'A server address is only for OpenAI-shaped servers, and must start with https://.'); end if;
  insert into ai_personal_keys (person, provider, model, base_url, key_cipher, last4)
  values (me, p_provider, left(trim(p_model), 120), u, sis_encrypt(k), right(k, 4))
  on conflict (org_id, person) do update set provider = excluded.provider, model = excluded.model, base_url = excluded.base_url,
    key_cipher = excluded.key_cipher, last4 = excluded.last4, set_at = now(), used_at = null;
  perform _ai_audit('ai.personal_key.set', format('%s, %s, ending %s', p_provider, left(trim(p_model), 120), right(k, 4)));
  return ai_my_key_status();
exception when raise_exception then
  if sqlerrm = 'sis_key_missing' then return refuse('ai.personal_key', 'The district''s encryption key is not set up, so no key can be stored. The System Architect sets it (vault secret k12_sis_key).'); end if;
  raise;
end $$;
grant execute on function ai_my_key_save(text, text, text, text) to authenticated;

-- The district's seal key (0206) is sealed with sis_encrypt too, so it is AES-256 like every other secret under the
-- district key. Same function as 0206 otherwise.
create or replace function signature_seal_identity_save(p_org uuid, p_subject text, p_cert_pem text, p_key_pem text, p_fingerprint text, p_not_after timestamptz)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
begin
  perform set_config('k12.org', p_org::text, true);
  if p_key_pem not like '-----BEGIN %PRIVATE KEY-----%' then raise exception 'not a private key'; end if;
  insert into sig_seal_identities (org_id, subject, cert_pem, key_cipher, fingerprint, not_after)
  values (p_org, left(p_subject, 200), p_cert_pem, sis_encrypt(p_key_pem), lower(p_fingerprint), p_not_after)
  on conflict (org_id) do nothing;
  insert into audit_log (actor, action, outcome, detail) values (null, 'core.signatures.seal_identity', 'Allowed', 'Seal certificate ' || lower(p_fingerprint));
  return signature_seal_identity(p_org);
exception when raise_exception then
  if sqlerrm = 'sis_key_missing' then return jsonb_build_object('error', 'sis_key_missing'); end if;
  raise;
end $$;

-- Every column that holds sis_encrypt output (0157, 0158, 0201). A new encrypted column is added here too.
create or replace function _sis_encrypted_columns() returns table (tbl text, col text) language sql immutable set search_path = public as $$
  values ('discipline_incidents', 'narrative_enc'), ('discipline_students', 'statement_enc'), ('discipline_actions', 'notes_enc'),
         ('restraint_log', 'description_enc'), ('program_cases', 'referral_reason_enc'), ('program_events', 'notes_enc'),
         ('program_plans', 'present_levels_enc'), ('program_plans', 'meeting_notes_enc'),
         ('plan_goals', 'area_enc'), ('plan_goals', 'goal_enc'), ('plan_goals', 'measure_enc'), ('plan_goals', 'baseline_enc'),
         ('plan_goal_progress', 'note_enc'), ('plan_services', 'service_enc'), ('plan_accommodations', 'text_enc'),
         ('ai_personal_keys', 'key_cipher'), ('sig_seal_identities', 'key_cipher')
$$;
revoke all on function _sis_encrypted_columns() from public, anon, authenticated;

-- Rewrites older AES-128 fields as AES-256, one district at a time (every district, sandboxes included). With p_apply
-- false (the default) it only counts. Each row is decrypted with its own district's key, sealed again, and checked to
-- read back the same before it is saved; one failure stops the whole run and nothing is kept. It runs as k12_app like
-- every server function, so each district is read inside its own wall (k12.org). No browser role can call it: the
-- owner runs it from the SQL editor (docs/design/sis-safeguards.md, "Re-encrypting older fields").
create or replace function sis_reencrypt_aes256(p_apply boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare o record; c record; r record; plain text; sealed bytea; was_org text := current_setting('k12.org', true);
        counts jsonb := '{}'; n int; done int; total int := 0;
begin
  for o in select id from organizations order by created_at loop
    perform set_config('k12.org', o.id::text, true);
    done := 0;
    for c in select * from _sis_encrypted_columns() loop
      if to_regclass(c.tbl) is null then continue; end if;
      execute format('select count(*) from %I where %I is not null and coalesce(_sis_cipher(%I), 0) <> 9', c.tbl, c.col, c.col) into n;
      if n > 0 then counts := jsonb_set(counts, array[c.tbl || '.' || c.col], to_jsonb(coalesce((counts ->> (c.tbl || '.' || c.col))::int, 0) + n)); end if;
      if not p_apply or n = 0 then continue; end if;
      for r in execute format('select ctid as rid, %I as v from %I where %I is not null and coalesce(_sis_cipher(%I), 0) <> 9', c.col, c.tbl, c.col, c.col) loop
        plain := extensions.pgp_sym_decrypt(r.v, _sis_key());
        sealed := sis_encrypt(plain);
        if _sis_cipher(sealed) <> 9 or extensions.pgp_sym_decrypt(sealed, _sis_key()) is distinct from plain then
          raise exception 'sis_reencrypt_check_failed' using hint = format('%s.%s did not read back after sealing again.', c.tbl, c.col);
        end if;
        execute format('update %I set %I = $1 where ctid = $2', c.tbl, c.col) using sealed, r.rid;
        done := done + 1;
      end loop;
    end loop;
    if done > 0 then
      insert into audit_log (actor, action, outcome, detail)
      values (current_person_id(), 'sis.reencrypt_aes256', 'Allowed', format('%s older student field(s) sealed again with AES-256.', done));
      total := total + done;
    end if;
  end loop;
  perform set_config('k12.org', coalesce(was_org, ''), true);
  return jsonb_build_object('applied', p_apply, 'rewritten', total, 'older_fields', counts);
end $$;
revoke all on function sis_reencrypt_aes256(boolean) from public, anon, authenticated;

select _hand_functions_to_app();
