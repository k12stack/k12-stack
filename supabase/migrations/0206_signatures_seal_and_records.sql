-- 0206 Core › Signatures, phase 2 (owner, 2026-12-10: "move on to the digital seal and adding send for signature where
-- needed"). Design: docs/design/signatures.md. Work order: docs/work-orders/2026-12-10-signatures.md (SG-09 to SG-12).
--
-- The digital seal
--   * Each district has one seal certificate, made by the signatures function the first time it seals (RSA 2048, a
--     self-issued X.509 certificate named "<district> document seal"). Its private key is kept encrypted with the
--     district's encryption key (the one Student Records uses, _sis_key) and never leaves the server: only the service
--     role reads it, to sign.
--   * Every sealed copy then carries a PDF signature by that certificate over the whole file (adbe.pkcs7.detached,
--     SHA-256). Any PDF reader checks it and shows a change made after sealing. The certificate's SHA-256 fingerprint
--     is printed on the certificate of completion, kept on the envelope and shown on the Verify page.
--   * The certificate is self-issued, so a reader reports the signature intact but the signer "not yet trusted" until
--     the district adds the certificate to its trusted list (docs/design/signatures.md) or brings one from a public
--     certificate authority (backlog).
--   * Where a district has no encryption key, sealing still happens (the fingerprint and the hash chain), without the
--     digital seal, and the envelope says so.
--
-- Send for signature where it is needed
--   * signature_start opens a draft for a record in any stack, with the signers the screen already knows, and goes on
--     from there in Signatures. A draft already open for the same record is reused, not doubled.
--   * signatures_for_record lists the envelopes for a record (those the person may see), so each record shows where its
--     signatures stand.
--   * Screens: Business and Finance contracts, Project Management construction contracts and change orders, Human
--     Resource offers, Student Records special program plans (IEP and 504), Business and Finance investment reports,
--     Facility Rental bookings (rental agreements).
--   * core.signature.sealed now carries who signed and when, so a stack can record it without reading Core's tables.
--     Student Records listens: a sealed plan envelope adds its signers to the plan's signatures (plan_signatures).

-- ------------------------------------------------------------------ the district's seal certificate
create table sig_seal_identities (
  org_id uuid primary key default current_org() references organizations(id) on delete cascade,
  subject text not null, cert_pem text not null check (cert_pem like '-----BEGIN CERTIFICATE-----%'),
  key_cipher bytea not null, fingerprint text not null check (fingerprint ~ '^[0-9a-f]{64}$'),
  not_after timestamptz not null, created_at timestamptz not null default now()
);
select _org_table('sig_seal_identities');
revoke all on sig_seal_identities from public, anon, authenticated;

alter table sig_envelopes add column seal_subject text, add column seal_fingerprint text check (seal_fingerprint is null or seal_fingerprint ~ '^[0-9a-f]{64}$');

-- For the signatures function (service role): the district's seal, key included, or null when there is none yet.
create or replace function signature_seal_identity(p_org uuid) returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s sig_seal_identities;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into s from sig_seal_identities where org_id = p_org;
  if s.org_id is null then return null; end if;
  return jsonb_build_object('subject', s.subject, 'cert_pem', s.cert_pem, 'fingerprint', s.fingerprint, 'not_after', s.not_after,
    'key_pem', pgp_sym_decrypt(s.key_cipher, _sis_key()));
exception when raise_exception then
  if sqlerrm = 'sis_key_missing' then return jsonb_build_object('error', 'sis_key_missing'); end if;
  raise;
end $$;

-- Keeps a new seal, unless another run kept one first; answers with the one kept.
create or replace function signature_seal_identity_save(p_org uuid, p_subject text, p_cert_pem text, p_key_pem text, p_fingerprint text, p_not_after timestamptz)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
begin
  perform set_config('k12.org', p_org::text, true);
  if p_key_pem not like '-----BEGIN %PRIVATE KEY-----%' then raise exception 'not a private key'; end if;
  insert into sig_seal_identities (org_id, subject, cert_pem, key_cipher, fingerprint, not_after)
  values (p_org, left(p_subject, 200), p_cert_pem, pgp_sym_encrypt(p_key_pem, _sis_key()), lower(p_fingerprint), p_not_after)
  on conflict (org_id) do nothing;
  insert into audit_log (actor, action, outcome, detail) values (null, 'core.signatures.seal_identity', 'Allowed', 'Seal certificate ' || lower(p_fingerprint));
  return signature_seal_identity(p_org);
exception when raise_exception then
  if sqlerrm = 'sis_key_missing' then return jsonb_build_object('error', 'sis_key_missing'); end if;
  raise;
end $$;

-- Staff see the district's seal (not its key), to add it to their trusted list.
create or replace function signature_seal_certificate() returns jsonb language sql stable security definer set search_path = public as $$
  select case when coalesce(current_level(), -1) between 1 and 6 then
    coalesce((select jsonb_build_object('allowed', true, 'subject', subject, 'fingerprint', fingerprint, 'not_after', not_after, 'cert_pem', cert_pem, 'created_at', created_at)
                from sig_seal_identities where org_id = current_org()),
             jsonb_build_object('allowed', true, 'subject', null, 'says', 'The district''s seal is made the first time a document is sealed.'))
  else jsonb_build_object('allowed', false, 'reason', 'For district staff.') end
$$;

-- ------------------------------------------------------------------ sealing records the seal and tells the source who signed
drop function if exists signature_seal_done(uuid, uuid, text, text);
create or replace function signature_seal_done(p_org uuid, p_envelope uuid, p_path text, p_sha256 text, p_seal_fingerprint text default null, p_seal_subject text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare e sig_envelopes; d uuid; r record; sha text := lower(p_sha256); body text; tok text; signed boolean := p_seal_fingerprint is not null;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into e from sig_envelopes where id = p_envelope and status = 'Completed' and sealed_at is null for update;
  if e.id is null then return jsonb_build_object('allowed', false, 'reason', 'Not waiting to be sealed.'); end if;
  if sha !~ '^[0-9a-f]{64}$' or p_path is distinct from p_org::text || '/' || e.id::text || '/sealed-' || sha || '.pdf' then
    return jsonb_build_object('allowed', false, 'reason', 'The sealed copy is not where this envelope keeps it.'); end if;
  if signed and (lower(p_seal_fingerprint) is distinct from (select fingerprint from sig_seal_identities where org_id = p_org)) then
    return jsonb_build_object('allowed', false, 'reason', 'That is not the district''s seal.'); end if;
  select id into d from documents where sha256 = sha;
  if d is null then
    insert into documents (title, kind, sha256, storage_path, links, created_by)
    values (e.title || ' (signed)', 'signed_document', sha, 'signature-files/' || p_path,
            jsonb_build_array(jsonb_build_object('type', 'signature_envelope', 'id', e.id))
              || case when e.source_id is not null then jsonb_build_array(jsonb_build_object('type', coalesce(e.source_kind, 'record'), 'stack', e.source_stack, 'id', e.source_id, 'ref', e.source_ref)) else '[]'::jsonb end,
            e.created_by)
    returning id into d;
  end if;
  update sig_envelopes set sealed_path = p_path, sealed_sha256 = sha, sealed_at = now(), seal_error = null, document_id = d,
         seal_fingerprint = lower(p_seal_fingerprint), seal_subject = left(p_seal_subject, 200) where id = e.id;
  perform _sig_log(e.id, 'sealed', 'Signed copy with certificate of completion, SHA-256 ' || sha
    || case when signed then '; digitally sealed by ' || coalesce(p_seal_subject, 'the district''s seal') || ', certificate SHA-256 ' || lower(p_seal_fingerprint)
            else '; no digital seal (the district''s encryption key is not set up)' end, null, 'K12 Stack');
  for r in select id, name, email from sig_recipients where envelope = e.id loop
    tok := _sig_new_token();
    update sig_recipients set token_hash = _sig_hash(tok), token_expires_at = now() + interval '60 days', code_attempts = 0 where id = r.id;
    body := format(E'Hello %s,\n\nEveryone has signed "%s". The signed copy, with its certificate of completion, is ready to download for 60 days.%s\n\nAnyone can check a copy is unchanged at %s.',
      split_part(r.name, ' ', 1), e.title, case when signed then E'\n\nIt carries the district''s digital seal, which your PDF reader checks.' else '' end,
      'https://app.k12stack.org/#/verify/' || (select slug from organizations where id = e.org_id));
    perform _queue_email('signature', null, r.email, r.name, 'Completed: ' || e.title, body, 'https://app.k12stack.org/#/sign/' || tok, 'Download the signed copy',
      (select email from people where id = e.created_by));
  end loop;
  perform _queue_email('signature', null, (select email from people where id = e.created_by), (select full_name from people where id = e.created_by), 'Completed: ' || e.title,
    format(E'Everyone has signed "%s". The sealed copy is filed and linked to the envelope.', e.title), 'https://app.k12stack.org/#/signatures?e=' || e.id, 'Open the envelope');
  perform _publish('core.signature.sealed', jsonb_build_object('envelope', e.id, 'title', e.title, 'document', d, 'sha256', sha, 'digital_seal', signed,
    'signers', (select coalesce(jsonb_agg(jsonb_build_object('name', x.name, 'title', x.title, 'person', x.person, 'signed_at', x.signed_at) order by x.step, x.signed_at), '[]')
                  from sig_recipients x where x.envelope = e.id and x.role = 'Signer' and x.status = 'Signed'),
    'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref)), null);
  return jsonb_build_object('allowed', true, 'document', d);
end $$;

-- The seal on screens: the envelope and the Verify page.
create or replace function _sig_envelope_seal(e sig_envelopes) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('path', e.sealed_path, 'sha256', e.sealed_sha256, 'at', e.sealed_at, 'error', e.seal_error, 'document', e.document_id,
    'digital', e.seal_fingerprint is not null, 'subject', e.seal_subject, 'fingerprint', e.seal_fingerprint)
$$;
do $$ declare d text; begin
  d := pg_get_functiondef('_sig_envelope_json(sig_envelopes, boolean)'::regprocedure);
  d := replace(d, $x$'sealed', jsonb_build_object('path', e.sealed_path, 'sha256', e.sealed_sha256, 'at', e.sealed_at, 'error', e.seal_error, 'document', e.document_id),$x$,
                  $x$'sealed', _sig_envelope_seal(e),$x$);
  if position('_sig_envelope_seal(e)' in d) = 0 then raise exception '_sig_envelope_json did not take the seal'; end if;
  execute d;
end $$;

create or replace function public_signature_verify(p_district text, p_sha256 text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare o record; e sig_envelopes; sha text := lower(trim(coalesce(p_sha256, '')));
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('found', false, 'reason', 'No district by that name.'); end if;
  if sha !~ '^[0-9a-f]{64}$' then return jsonb_build_object('found', false, 'reason', 'That isn''t a file fingerprint.'); end if;
  perform set_config('k12.org', o.id::text, true);
  select * into e from sig_envelopes where sealed_sha256 = sha limit 1;
  if e.id is not null then
    return jsonb_build_object('found', true, 'match', 'sealed', 'district', _sig_district(), 'title', e.title, 'completed_at', e.completed_at, 'sealed_at', e.sealed_at,
      'signers', (select coalesce(jsonb_agg(jsonb_build_object('name', r.name, 'signed_at', r.signed_at) order by r.step, r.signed_at), '[]') from sig_recipients r where r.envelope = e.id and r.role = 'Signer'),
      'chain_ok', _sig_chain_ok(e.id), 'digital_seal', e.seal_fingerprint is not null, 'seal_subject', e.seal_subject, 'seal_fingerprint', e.seal_fingerprint);
  end if;
  select * into e from sig_envelopes where file_sha256 = sha and status <> 'Draft' limit 1;
  if e.id is not null then
    return jsonb_build_object('found', true, 'match', 'original', 'district', _sig_district(), 'title', e.title, 'status', e.status,
      'says', 'This is the document as it was sent for signature, before anyone signed. It is not the signed copy.');
  end if;
  return jsonb_build_object('found', false, 'district', _sig_district(),
    'reason', 'This file doesn''t match any signed copy from this district. If it was signed here, it was changed after it was sealed, or it is a different copy.');
end $$;

-- ------------------------------------------------------------------ send for signature from a record
-- p_fields: {title, source_stack, source_kind, source_id, source_ref, message?, recipients?: [as signature_recipients_save]}
create or replace function signature_start(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; e sig_envelopes; r jsonb;
begin
  if nullif(trim(p_fields ->> 'source_stack'), '') is null or nullif(trim(p_fields ->> 'source_id'), '') is null then
    return refuse('core.signatures.send', 'Name the record this paper belongs to.'); end if;
  select * into e from sig_envelopes where created_by = current_person_id() and status = 'Draft'
     and source_stack = p_fields ->> 'source_stack' and source_kind is not distinct from nullif(p_fields ->> 'source_kind', '') and source_id = p_fields ->> 'source_id'
   order by created_at desc limit 1;
  if e.id is not null then return jsonb_build_object('allowed', true, 'id', e.id, 'reused', true); end if;
  a := signature_envelope_save(p_fields - 'id' - 'recipients');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if jsonb_typeof(p_fields -> 'recipients') = 'array' and jsonb_array_length(p_fields -> 'recipients') > 0 then
    r := signature_recipients_save((a ->> 'id')::uuid, p_fields -> 'recipients');
    if not (r ->> 'allowed')::boolean then return a || jsonb_build_object('recipients_note', r ->> 'reason'); end if;
  end if;
  return a || jsonb_build_object('reused', false);
end $$;

create or replace function signatures_for_record(p_stack text, p_kind text, p_id text) returns jsonb language sql stable security definer set search_path = public as $$
  select case when coalesce(current_level(), -1) not between 1 and 5 then jsonb_build_object('allowed', false, 'reason', 'Signatures are for district staff.')
  else jsonb_build_object('allowed', true, 'envelopes', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'title', e.title, 'status', e.status,
      'signed', (select count(*) from sig_recipients r where r.envelope = e.id and r.role = 'Signer' and r.status = 'Signed'),
      'signers', (select count(*) from sig_recipients r where r.envelope = e.id and r.role = 'Signer'),
      'sealed', e.sealed_at is not null, 'digital_seal', e.seal_fingerprint is not null, 'sent_at', e.sent_at, 'completed_at', e.completed_at) order by e.created_at desc), '[]')
    from sig_envelopes e
   where e.source_stack = p_stack and e.source_kind is not distinct from nullif(p_kind, '') and e.source_id = p_id
     and (e.created_by = current_person_id() or (e.status <> 'Draft' and _sig_can_see(e.id)))))
  end
$$;

-- ------------------------------------------------------------------ Student Records hears a sealed plan
-- An IEP or 504 plan signed through Signatures adds its signers to the plan's signatures, from the event alone.
create or replace function student_on_signature_sealed(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare ev events; s jsonb; v_plan uuid;
begin
  select * into ev from events where id = p_event;
  if ev.payload -> 'source' ->> 'stack' is distinct from 'student' or ev.payload -> 'source' ->> 'kind' is distinct from 'plan' then return; end if;
  begin v_plan := (ev.payload -> 'source' ->> 'id')::uuid; exception when others then return; end;
  if not exists (select 1 from program_plans where id = v_plan) then return; end if;
  for s in select * from jsonb_array_elements(coalesce(ev.payload -> 'signers', '[]')) loop
    insert into plan_signatures (plan, name, role, agreed, signed_on, recorded_by)
    select v_plan, left(s ->> 'name', 120), left(coalesce(nullif(s ->> 'title', ''), 'Signer') || ' (signed electronically)', 120), true,
           coalesce((s ->> 'signed_at')::timestamptz at time zone _tz(), now())::date, null
     where not exists (select 1 from plan_signatures p where p.plan = v_plan and p.name = left(s ->> 'name', 120)
                         and p.signed_on = coalesce((s ->> 'signed_at')::timestamptz at time zone _tz(), now())::date);
  end loop;
end $$;
revoke all on function student_on_signature_sealed(bigint) from public, anon, authenticated;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('student', 'core.signature.sealed', 'A plan signed through Signatures adds its signers to the plan''s signatures', 'student_on_signature_sealed')
on conflict (stack, pattern) do update set handler = excluded.handler, purpose = excluded.purpose;

-- ------------------------------------------------------------------ grants
revoke all on function signature_seal_identity(uuid), signature_seal_identity_save(uuid, text, text, text, text, timestamptz),
  signature_seal_done(uuid, uuid, text, text, text, text), _sig_envelope_seal(sig_envelopes) from public, anon, authenticated;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function signature_seal_identity(uuid), signature_seal_identity_save(uuid, text, text, text, text, timestamptz),
      signature_seal_done(uuid, uuid, text, text, text, text) to service_role;
  end if;
end $$;
grant execute on function signature_start(jsonb), signatures_for_record(text, text, text), signature_seal_certificate() to authenticated;
revoke execute on function signature_start(jsonb), signatures_for_record(text, text, text), signature_seal_certificate() from public, anon;
grant execute on function public_signature_verify(text, text) to anon, authenticated;

select _hand_functions_to_app();
