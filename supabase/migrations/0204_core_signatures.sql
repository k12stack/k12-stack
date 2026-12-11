-- 0204 Core › Signatures: real signatures on documents, not only approvals. Owner request, 2026-12-10: "embed a
-- signature tool like DocuSign in K12stack ... a tool to get signatures and not just approvals where they are needed."
-- Modeled on SignuDoc (github.com/NYLLON-SOFTWARE/SignuDoc, MIT): envelopes, signing order, placed fields, consent to
-- electronic records, a hash-chained audit trail, a sealed copy with a certificate, and a public Verify page.
-- Design: docs/design/signatures.md. Work order: docs/work-orders/2026-12-10-signatures.md.
--
-- Why Core: every stack has papers that need a signature (a contract, an offer letter, an IEP or 504 plan, a field trip
-- form, an investment report, a restraint report). One engine, one audit trail, one sealed copy filed once in
-- `documents` (principle 4). A stack names its record as the envelope's source and listens for core.signature.*.
--
-- How a signature happens
--   * A staff member uploads a PDF to a draft envelope, names who signs (district staff or anyone by email, in steps:
--     the same step signs at the same time), places fields on the pages, and sends it.
--   * Each signer gets a link. The link is a one-time-shown token (<district>.<random>); only its SHA-256 is stored.
--     A signer may also have to prove who they are: an access code the sender gives them, a code emailed to them, or,
--     for district staff, their own sign-in.
--   * Before signing, the signer agrees to use electronic records and signatures (Tex. Bus. & Com. Code 322.005 and
--     15 U.S.C. 7001(c)); the exact words they saw are fingerprinted with their consent.
--   * The signer types or draws a signature, fills their fields, and submits. Fields from earlier signers are shown
--     and locked. A signer may decline with a reason, which stops the envelope and tells the sender.
--   * When the last signer signs, the server marks the envelope Completed and asks the `signatures` function to
--     build the signed PDF with a certificate of completion, store it, and record its SHA-256. The sealed copy is
--     filed in `documents`, linked to the envelope and its source record, and every signer and copy recipient is
--     emailed a link to it.
--   * Every step is a row in sig_events, each carrying the hash of the one before (a hash chain): an edited or
--     deleted row shows. Rows can't be updated or deleted.
--   * Anyone holding a copy can check it on the district's Verify page (#/verify/<district>): the browser computes the
--     file's fingerprint; the file never leaves the device.
--
-- Law (not legal advice). An electronic signature satisfies a law that requires a signature (Tex. Bus. & Com. Code
-- 322.007(d)); the parties must agree to transact electronically (322.005); a governmental agency decides whether and
-- how far it sends and accepts electronic records and signatures (322.017), recorded here as the district's decision
-- (setting signature_district_decision). Retention: the signed copy follows the record series of the document it is
-- (a contract, a personnel record, a student record); no series is assigned here (UNVERIFIED — LEGAL REVIEW REQUIRED
-- for any default). Legal holds block deleting an envelope.

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('core.signatures.send',    null::text, 1, 'Staff send a document for signature and manage their own envelopes'),
  ('core.signatures.oversee', null,       4, 'Chiefs and the superintendent see every envelope in the district and may void one')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, v.key, v.value, v.basis, 'Signatures', v.label, v.descr, v.value_type, 'cfo', v.mn, v.mx
  from organizations o, (values
  ('signature_consent_text',
   to_jsonb('Before you sign, please read this. You agree to receive this document and sign it electronically, and that your electronic signature has the same effect as signing on paper (Texas Business and Commerce Code 322.007). You may ask for a paper copy, or ask to sign on paper instead, by contacting the person who sent it to you; signing on paper may take longer. You can download this document before and after you sign. To view and sign it you need a device with a current web browser and an email address. You may withdraw this agreement before you sign by declining.'::text),
   'Tex. Bus. & Com. Code 322.005 (agreement to transact electronically) and 15 U.S.C. 7001(c) (consumer disclosure). The district''s own words; have the district''s attorney review them.',
   'Words a signer agrees to before signing', 'Shown to every signer before they sign. The exact text each signer saw is fingerprinted with their consent.', 'text', null::numeric, null::numeric),
  ('signature_link_days', '30'::jsonb,
   'District practice. How long an envelope stays open for signing after it is sent.',
   'Days to sign', 'After this many days an unsigned envelope expires and its links stop working (3 to 90).', 'number', 3, 90),
  ('signature_reminder_days', '3'::jsonb,
   'District practice. Automatic reminders to whoever an envelope is waiting on.',
   'Days between reminders', 'Remind a signer who has not signed after this many days. 0 turns automatic reminders off (0 to 14).', 'number', 0, 14),
  ('signature_district_decision', '""'::jsonb,
   'Tex. Bus. & Com. Code 322.017: each governmental agency decides whether, and to what extent, it sends and accepts electronic records and signatures. Record where the district made that decision (a board policy or an administrative decision).',
   'Where the district decided to use electronic signatures', 'A board policy, a board action or an administrative regulation. Blank shows "Pause and confirm" on the Signatures screen.', 'text', null, null)) v(key, value, basis, label, descr, value_type, mn, mx)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ tables
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('signature-files', 'signature-files', false, 26214400, array['application/pdf'])
on conflict (id) do nothing;

create table sig_envelopes (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  title text not null check (length(trim(title)) between 1 and 200),
  message text check (message is null or length(message) <= 2000),
  status text not null default 'Draft' check (status in ('Draft', 'Sent', 'Completed', 'Declined', 'Voided', 'Expired')),
  -- the record this paper belongs to: the stack, the kind of record, its id and a link to it
  source_stack text, source_kind text, source_id text, source_ref text check (source_ref is null or source_ref ~ '^#/'),
  -- the document as uploaded ('sample:<file>' for demo papers served with the app)
  file_name text, file_path text, file_sha256 text check (file_sha256 is null or file_sha256 ~ '^[0-9a-f]{64}$'),
  file_bytes bigint check (file_bytes is null or file_bytes between 1 and 26214400),
  pages jsonb not null default '[]',             -- [{w, h}] in PDF points, page 1 first
  link_days int not null default 30 check (link_days between 3 and 90),
  reminder_days int not null default 3 check (reminder_days between 0 and 14),
  created_by uuid not null default current_person_id() references people(id),
  created_at timestamptz not null default now(),
  sent_at timestamptz, expires_at timestamptz, completed_at timestamptz, closed_at timestamptz, close_reason text,
  last_reminder_at timestamptz,
  -- the sealed copy: the document with every signature and a certificate of completion
  sealed_path text, sealed_sha256 text check (sealed_sha256 is null or sealed_sha256 ~ '^[0-9a-f]{64}$'), sealed_at timestamptz,
  seal_attempts int not null default 0, seal_error text, document_id uuid references documents(id),
  sample boolean not null default false,
  check (status = 'Draft' or (file_path is not null and file_sha256 is not null))
);
select _org_table('sig_envelopes');
select _legal_hold_guard_on('sig_envelopes');
create index on sig_envelopes (created_by);
create index on sig_envelopes (status);
create index on sig_envelopes (sealed_sha256);
revoke select on sig_envelopes from authenticated;

create table sig_recipients (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  envelope uuid not null references sig_envelopes(id) on delete cascade,
  role text not null default 'Signer' check (role in ('Signer', 'Copy')),
  step int not null default 1 check (step between 1 and 25),
  person uuid references people(id),
  name text not null check (length(trim(name)) between 1 and 120),
  email text not null check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  title text check (title is null or length(title) <= 120),          -- what they sign as: "Parent or guardian", "Vendor"
  verify text not null default 'Link' check (verify in ('Link', 'Access code', 'Email code', 'Sign-in')),
  access_code_hash text,
  status text not null default 'Waiting' check (status in ('Waiting', 'Notified', 'Viewed', 'Signed', 'Declined')),
  token_hash text unique, token_expires_at timestamptz, notified_at timestamptz, viewed_at timestamptz,
  code_hash text, code_expires_at timestamptz, code_attempts int not null default 0, verified_until timestamptz,
  consent_at timestamptz, consent_sha256 text,
  signature_png text check (signature_png is null or (signature_png ~ '^data:image/png;base64,[A-Za-z0-9+/=]+$' and length(signature_png) <= 300000)),
  initials_png text check (initials_png is null or (initials_png ~ '^data:image/png;base64,[A-Za-z0-9+/=]+$' and length(initials_png) <= 150000)),
  signature_method text check (signature_method in ('typed', 'drawn')),
  signed_name text, signed_at timestamptz, signed_ip text, signed_agent text,
  declined_at timestamptz, decline_reason text,
  check (role = 'Signer' or verify = 'Link'),
  check (verify <> 'Sign-in' or person is not null),
  check (verify <> 'Access code' or access_code_hash is not null)
);
select _org_table('sig_recipients');
create index on sig_recipients (envelope);
create index on sig_recipients (person);
revoke select on sig_recipients from authenticated;

create table sig_fields (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  envelope uuid not null references sig_envelopes(id) on delete cascade,
  recipient uuid not null references sig_recipients(id) on delete cascade,
  kind text not null check (kind in ('Signature', 'Initials', 'Date signed', 'Name', 'Text', 'Checkbox')),
  page int not null check (page >= 1),
  -- position and size as fractions of the page, from its top-left corner
  x numeric not null check (x >= 0 and x <= 1), y numeric not null check (y >= 0 and y <= 1),
  w numeric not null check (w > 0 and w <= 1), h numeric not null check (h > 0 and h <= 1),
  required boolean not null default true,
  label text check (label is null or length(label) <= 80),
  value text check (value is null or length(value) <= 500),
  filled_at timestamptz,
  check (x + w <= 1.000001 and y + h <= 1.000001)
);
select _org_table('sig_fields');
create index on sig_fields (envelope);
revoke select on sig_fields from authenticated;

-- The audit trail: one chain per envelope. Each row's hash covers the row and the hash before it.
create table sig_events (
  id bigserial primary key,
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  envelope uuid not null references sig_envelopes(id) on delete cascade,
  seq int not null,
  at timestamptz not null default clock_timestamp(),
  event text not null,
  actor uuid references people(id), actor_name text, recipient uuid,
  detail text, ip text, agent text,
  prev_hash text not null, hash text not null,
  unique (envelope, seq)
);
select _org_table('sig_events');
revoke select on sig_events from authenticated;

-- Each row's place in its chain is set here, on insert, whoever inserts it (a server function, or a sandbox being
-- copied from the demo, whose times move): the next number, the hash before it, and its own hash.
create or replace function _sig_row_hash(e sig_events) returns text language sql immutable set search_path = public as $$
  select encode(sha256(convert_to(concat_ws('|', e.prev_hash, e.seq, to_char(e.at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
                                            e.event, e.actor, e.actor_name, e.recipient, e.detail), 'UTF8')), 'hex')
$$;
create or replace function _sig_events_chain() returns trigger language plpgsql set search_path = public as $$
declare prev sig_events;
begin
  perform pg_advisory_xact_lock(hashtext('sig_events:' || new.envelope::text));   -- one writer per chain at a time
  select * into prev from sig_events where envelope = new.envelope order by seq desc limit 1;
  new.seq := coalesce(prev.seq, 0) + 1;
  new.prev_hash := coalesce(prev.hash, repeat('0', 64));
  new.hash := _sig_row_hash(new);
  return new;
end $$;
create trigger sig_events_chain before insert on sig_events for each row execute function _sig_events_chain();

-- Append only. A draft's trail goes with the draft when its sender deletes it (session flag k12.sig_purge), and a
-- sandbox's when the sandbox is thrown away (k12.purging, as for the audit log).
create or replace function _sig_events_append_only() returns trigger language plpgsql set search_path = public as $$
begin
  if tg_op = 'DELETE' and (coalesce(current_setting('k12.sig_purge', true), '') = 'on' or current_setting('k12.purging', true) = old.org_id::text) then return old; end if;
  raise exception 'sig_events_append_only: an envelope''s audit trail can''t be changed';
end $$;
create trigger sig_events_append_only before update or delete on sig_events for each row execute function _sig_events_append_only();

-- ------------------------------------------------------------------ helpers
create or replace function _sig_request() returns jsonb language sql stable set search_path = public as $$
  select jsonb_build_object(
    'ip', left(split_part(coalesce(h ->> 'x-forwarded-for', h ->> 'x-real-ip', ''), ',', 1), 60),
    'agent', left(coalesce(h ->> 'user-agent', ''), 300))
    from (select coalesce(nullif(current_setting('request.headers', true), ''), '{}')::jsonb h) r
$$;

create or replace function _sig_hash(p_text text) returns text language sql immutable set search_path = public as $$
  select encode(sha256(convert_to(coalesce(p_text, ''), 'UTF8')), 'hex')
$$;

create or replace function _sig_log(p_envelope uuid, p_event text, p_detail text default null, p_recipient uuid default null, p_actor_name text default null)
returns void language plpgsql security definer set search_path = public as $$
declare rq jsonb := _sig_request(); me uuid := current_person_id();
begin
  insert into sig_events (envelope, seq, at, event, actor, actor_name, recipient, detail, ip, agent, prev_hash, hash)
  values (p_envelope, 0, clock_timestamp(), p_event, me, coalesce(p_actor_name, (select full_name from people where id = me)), p_recipient, p_detail,
          nullif(rq ->> 'ip', ''), nullif(rq ->> 'agent', ''), '', '');   -- seq and hashes are set by sig_events_chain
end $$;

-- Recompute an envelope's chain: true when every row still matches its hash and the one before it.
create or replace function _sig_chain_ok(p_envelope uuid) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(bool_and(ok), true) from (
    select e.prev_hash = coalesce(lag(e.hash) over w, repeat('0', 64)) and e.seq = row_number() over w and e.hash = _sig_row_hash(e) as ok
      from sig_events e where e.envelope = p_envelope
    window w as (order by e.seq)) q
$$;

create or replace function _sig_new_token() returns text language sql volatile set search_path = public as $$
  select current_org()::text || '.' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')
$$;

-- The recipient a link names. Sets the district for the rest of the call, from the link itself.
create or replace function _sig_by_token(p_token text) returns sig_recipients language plpgsql security definer set search_path = public as $$
declare o uuid; r sig_recipients;
begin
  begin o := split_part(coalesce(p_token, ''), '.', 1)::uuid; exception when others then return null; end;
  if length(split_part(p_token, '.', 2)) < 40 then return null; end if;
  perform set_config('k12.org', o::text, true);
  select * into r from sig_recipients where token_hash = _sig_hash(p_token);
  return r;
end $$;

create or replace function _sig_district() returns text language sql stable security definer set search_path = public as $$
  select coalesce((select display_name from brand_kits limit 1), _setting('district_name') #>> '{}', 'Your school district')
$$;

create or replace function _sig_can_see(p_envelope uuid) returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and exists (select 1 from sig_envelopes e where e.id = p_envelope and (
           e.created_by = current_person_id()
        or coalesce(current_level(), -1) between 4 and 5
        or exists (select 1 from sig_recipients r where r.envelope = e.id and r.person = current_person_id())))
$$;

create or replace function _sig_mine_draft(p_envelope uuid) returns sig_envelopes language sql stable security definer set search_path = public as $$
  select * from sig_envelopes where id = p_envelope and created_by = current_person_id() and status = 'Draft'
$$;

-- Email a signer their link (a new one each time: the old link stops working).
create or replace function _sig_notify(p_recipient uuid, p_reminder boolean default false) returns void language plpgsql security definer set search_path = public as $$
declare r sig_recipients; e sig_envelopes; tok text := _sig_new_token(); sender text; body text;
begin
  select * into r from sig_recipients where id = p_recipient;
  select * into e from sig_envelopes where id = r.envelope;
  sender := (select full_name from people where id = e.created_by);
  update sig_recipients set token_hash = _sig_hash(tok), token_expires_at = coalesce(e.expires_at, now() + make_interval(days => e.link_days)),
         status = case when status = 'Waiting' then 'Notified' else status end, notified_at = now(), code_attempts = 0
   where id = r.id;
  body := case when r.role = 'Copy' then format(E'Hello %s,\n\n%s sent "%s" for signature and asked that you receive a copy. You will get the signed copy when everyone has signed.', split_part(r.name, ' ', 1), sender, e.title)
    else format(E'Hello %s,\n\n%s of %s asks you to sign "%s".%s\n\nThe link opens the document in your browser. No account or password is needed%s. It works until %s.%s',
      split_part(r.name, ' ', 1), sender, _sig_district(), e.title,
      case when e.message is not null then E'\n\n' || e.message else '' end,
      case r.verify when 'Access code' then ', but you will need the access code the district gave you' when 'Email code' then ', but we will email you a code to confirm it''s you'
                    when 'Sign-in' then ', but you will sign in with your district account' else '' end,
      to_char(coalesce(e.expires_at, now() + make_interval(days => e.link_days)) at time zone _tz(), 'FMMonth FMDD, YYYY'),
      case when p_reminder then E'\n\nThis is a reminder. This link replaces any earlier one.' else '' end) end;
  if r.role = 'Signer' then
    perform _queue_email('signature', null, r.email, r.name, (case when p_reminder then 'Reminder: ' else '' end) || 'Please sign: ' || e.title, body,
      'https://app.k12stack.org/#/sign/' || tok, 'Review and sign', (select email from people where id = e.created_by));
  end if;
  perform _sig_log(e.id, case when p_reminder then 'reminded' else 'notified' end, format('%s (%s)', r.name, r.email), r.id, 'K12 Stack');
end $$;

-- Move an envelope forward: notify the lowest step still waiting, or complete it.
create or replace function _sig_advance(p_envelope uuid) returns void language plpgsql security definer set search_path = public as $$
declare st int; r record;
begin
  select min(step) into st from sig_recipients where envelope = p_envelope and role = 'Signer' and status <> 'Signed';
  if st is null then perform _sig_complete(p_envelope); return; end if;
  for r in select id from sig_recipients where envelope = p_envelope and role = 'Signer' and step = st and status = 'Waiting' loop
    perform _sig_notify(r.id, false);
  end loop;
end $$;

create or replace function _sig_kick_seal() returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  perform net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/signatures?do=seal', body := '{}'::jsonb,
    headers := public._kick_headers(), timeout_milliseconds := 5000);
exception when others then null;
end $$;

create or replace function _sig_complete(p_envelope uuid) returns void language plpgsql security definer set search_path = public as $$
declare e sig_envelopes;
begin
  update sig_envelopes set status = 'Completed', completed_at = now() where id = p_envelope and status = 'Sent' returning * into e;
  if e.id is null then return; end if;
  -- the date fields read the day the last signer signed
  perform _sig_log(e.id, 'completed', 'Everyone signed. The sealed copy is being built.', null, 'K12 Stack');
  perform _publish('core.signature.completed', jsonb_build_object('envelope', e.id, 'title', e.title,
    'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref)), null);
  perform _sig_kick_seal();
end $$;

-- ------------------------------------------------------------------ the staff screens
create or replace function _sig_envelope_json(e sig_envelopes, p_full boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', e.id, 'title', e.title, 'message', e.message, 'status', e.status, 'sample', e.sample,
    'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref),
    'file', jsonb_build_object('name', e.file_name, 'path', e.file_path, 'sha256', e.file_sha256, 'bytes', e.file_bytes, 'pages', e.pages),
    'link_days', e.link_days, 'reminder_days', e.reminder_days,
    'from', (select full_name from people where id = e.created_by), 'mine', e.created_by = current_person_id(),
    'created_at', e.created_at, 'sent_at', e.sent_at, 'expires_at', e.expires_at, 'completed_at', e.completed_at,
    'closed_at', e.closed_at, 'close_reason', e.close_reason,
    'sealed', jsonb_build_object('path', e.sealed_path, 'sha256', e.sealed_sha256, 'at', e.sealed_at, 'error', e.seal_error, 'document', e.document_id),
    'waiting_on', (select coalesce(jsonb_agg(r.name order by r.name), '[]') from sig_recipients r where r.envelope = e.id and r.role = 'Signer' and e.status = 'Sent'
                      and r.status in ('Notified', 'Viewed')),
    'my_turn', exists (select 1 from sig_recipients r where r.envelope = e.id and r.person = current_person_id() and r.role = 'Signer' and r.status in ('Notified', 'Viewed') and e.status = 'Sent'),
    'signed', (select count(*) from sig_recipients r where r.envelope = e.id and r.role = 'Signer' and r.status = 'Signed'),
    'signers', (select count(*) from sig_recipients r where r.envelope = e.id and r.role = 'Signer'))
  || case when not p_full then '{}'::jsonb else jsonb_build_object(
    'recipients', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'role', r.role, 'step', r.step, 'person', r.person, 'name', r.name, 'email', r.email,
        'title', r.title, 'verify', r.verify, 'status', r.status, 'notified_at', r.notified_at, 'viewed_at', r.viewed_at, 'signed_at', r.signed_at,
        'declined_at', r.declined_at, 'decline_reason', r.decline_reason, 'consent_at', r.consent_at, 'signature_method', r.signature_method,
        'signature_png', case when r.status = 'Signed' then r.signature_png end) order by r.role desc, r.step, r.name), '[]') from sig_recipients r where r.envelope = e.id),
    'fields', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'recipient', f.recipient, 'kind', f.kind, 'page', f.page, 'x', f.x, 'y', f.y, 'w', f.w, 'h', f.h,
        'required', f.required, 'label', f.label, 'value', f.value) order by f.page, f.y, f.x), '[]') from sig_fields f where f.envelope = e.id),
    'events', (select coalesce(jsonb_agg(jsonb_build_object('seq', v.seq, 'at', v.at, 'event', v.event, 'by', v.actor_name, 'detail', v.detail, 'ip', v.ip, 'hash', v.hash) order by v.seq), '[]')
                 from sig_events v where v.envelope = e.id),
    'chain_ok', _sig_chain_ok(e.id)) end
$$;

create or replace function signature_envelopes() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); all_ boolean := coalesce(current_level(), -1) between 4 and 5;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Signatures are for district staff.'); end if;
  return jsonb_build_object('allowed', true, 'oversee', all_,
    'decision', nullif(_setting('signature_district_decision') #>> '{}', ''),
    'envelopes', (select coalesce(jsonb_agg(_sig_envelope_json(e, false) order by coalesce(e.sent_at, e.created_at) desc), '[]')
       from sig_envelopes e
      where (e.created_by = me and true)
         or (e.status <> 'Draft' and (all_ or exists (select 1 from sig_recipients r where r.envelope = e.id and r.person = me)))));
end $$;

create or replace function signature_envelope(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare e sig_envelopes;
begin
  select * into e from sig_envelopes where id = p_id;
  if e.id is null or not _sig_can_see(e.id) or (e.status = 'Draft' and e.created_by <> current_person_id()) then
    return jsonb_build_object('allowed', false, 'reason', 'You can see envelopes you sent, are named on, or, as a chief, any in your district.');
  end if;
  return jsonb_build_object('allowed', true) || _sig_envelope_json(e, true);
end $$;

-- Create or change a draft. A stack opening a draft for one of its records passes source_stack, source_kind,
-- source_id and source_ref (a link back to the record).
create or replace function signature_envelope_save(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send'); e sig_envelopes; id_ uuid := nullif(p_fields ->> 'id', '')::uuid;
        ld int := coalesce(nullif(p_fields ->> 'link_days', '')::int, (_setting('signature_link_days') #>> '{}')::int, 30);
        rd int := coalesce(nullif(p_fields ->> 'reminder_days', '')::int, (_setting('signature_reminder_days') #>> '{}')::int, 3);
        st text := nullif(trim(p_fields ->> 'source_stack'), '');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_fields ->> 'title', ''))) not between 1 and 200 then return refuse('core.signatures.send', 'Give the envelope a title (up to 200 characters).'); end if;
  if ld not between 3 and 90 then return refuse('core.signatures.send', 'An envelope stays open 3 to 90 days.'); end if;
  if rd not between 0 and 14 then return refuse('core.signatures.send', 'Reminders go every 1 to 14 days, or 0 for none.'); end if;
  if st is not null and st <> 'core' and not exists (select 1 from stacks where stacks.id = st) then return refuse('core.signatures.send', 'That source stack isn''t known.'); end if;
  if nullif(p_fields ->> 'source_ref', '') is not null and p_fields ->> 'source_ref' !~ '^#/' then return refuse('core.signatures.send', 'A source link starts with #/.'); end if;
  if id_ is null then
    insert into sig_envelopes (title, message, link_days, reminder_days, source_stack, source_kind, source_id, source_ref)
    values (trim(p_fields ->> 'title'), nullif(left(trim(coalesce(p_fields ->> 'message', '')), 2000), ''), ld, rd,
            st, nullif(left(p_fields ->> 'source_kind', 60), ''), nullif(left(p_fields ->> 'source_id', 80), ''), nullif(left(p_fields ->> 'source_ref', 300), ''))
    returning * into e;
    perform _sig_log(e.id, 'created', e.title);
  else
    e := _sig_mine_draft(id_);
    if e.id is null then return refuse('core.signatures.send', 'Only the sender changes an envelope, and only while it is a draft.'); end if;
    update sig_envelopes set title = trim(p_fields ->> 'title'), message = nullif(left(trim(coalesce(p_fields ->> 'message', '')), 2000), ''),
           link_days = ld, reminder_days = rd where id = e.id returning * into e;
  end if;
  return a || jsonb_build_object('id', e.id);
end $$;

-- Where the browser stores the PDF for a draft. The server names the place.
create or replace function signature_file_path(p_envelope uuid, p_sha256 text) returns text language sql stable security definer set search_path = public as $$
  select current_org()::text || '/' || p_envelope::text || '/' || lower(p_sha256) || '.pdf'
   where lower(coalesce(p_sha256, '')) ~ '^[0-9a-f]{64}$' and (_sig_mine_draft(p_envelope)).id is not null
$$;

create or replace function signature_document_set(p_envelope uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send'); e sig_envelopes := _sig_mine_draft(p_envelope); sha text := lower(p_fields ->> 'sha256'); p text := p_fields ->> 'path';
        pg jsonb := coalesce(p_fields -> 'pages', '[]');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.id is null then return refuse('core.signatures.send', 'Only the sender changes an envelope, and only while it is a draft.'); end if;
  if sha !~ '^[0-9a-f]{64}$' or p is distinct from signature_file_path(e.id, sha) then return refuse('core.signatures.send', 'The PDF was not stored where this envelope keeps its file.'); end if;
  if jsonb_typeof(pg) <> 'array' or jsonb_array_length(pg) not between 1 and 200
     or exists (select 1 from jsonb_array_elements(pg) x where coalesce((x ->> 'w')::numeric, 0) not between 36 and 5000 or coalesce((x ->> 'h')::numeric, 0) not between 36 and 5000) then
    return refuse('core.signatures.send', 'The PDF needs 1 to 200 pages of a normal size.');
  end if;
  update sig_envelopes set file_name = left(coalesce(nullif(trim(p_fields ->> 'name'), ''), 'document.pdf'), 200), file_path = p, file_sha256 = sha,
         file_bytes = (p_fields ->> 'bytes')::bigint, pages = pg where id = e.id;
  delete from sig_fields where envelope = e.id and page > jsonb_array_length(pg);
  perform _sig_log(e.id, 'document', format('%s, %s pages, SHA-256 %s', left(coalesce(nullif(trim(p_fields ->> 'name'), ''), 'document.pdf'), 200), jsonb_array_length(pg), sha));
  return a || jsonb_build_object('id', e.id);
end $$;

-- Replace who receives the envelope. Each: {name, email, person?, role, step, title?, verify, access_code?}.
-- Fields placed for a recipient that is dropped go with them; keep "key" (the recipient id) to keep fields.
create or replace function signature_recipients_save(p_envelope uuid, p_list jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send'); e sig_envelopes := _sig_mine_draft(p_envelope); x jsonb; v text; rid uuid; keep uuid[] := '{}';
        p people; nm text; em text; ids jsonb := '[]';
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.id is null then return refuse('core.signatures.send', 'Only the sender changes an envelope, and only while it is a draft.'); end if;
  if jsonb_typeof(p_list) <> 'array' or jsonb_array_length(p_list) > 30 then return refuse('core.signatures.send', 'Up to 25 signers and 5 copy recipients.'); end if;
  if (select count(*) from jsonb_array_elements(p_list) y where coalesce(y ->> 'role', 'Signer') = 'Signer') > 25 then return refuse('core.signatures.send', 'Up to 25 signers.'); end if;
  for x in select * from jsonb_array_elements(p_list) loop
    p := null;
    if nullif(x ->> 'person', '') is not null then
      select * into p from people where id = (x ->> 'person')::uuid and active;
      if p.id is null then return refuse('core.signatures.send', 'A staff signer must be an active person in the district.'); end if;
    end if;
    nm := coalesce(nullif(trim(x ->> 'name'), ''), p.full_name); em := lower(coalesce(nullif(trim(x ->> 'email'), ''), p.email));
    v := coalesce(nullif(x ->> 'verify', ''), case when p.id is not null then 'Sign-in' else 'Link' end);
    if coalesce(x ->> 'role', 'Signer') not in ('Signer', 'Copy') then return refuse('core.signatures.send', 'A recipient signs or receives a copy.'); end if;
    if nm is null or em is null or em !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return refuse('core.signatures.send', 'Every recipient needs a name and an email address.'); end if;
    if v not in ('Link', 'Access code', 'Email code', 'Sign-in') then return refuse('core.signatures.send', 'Choose how the signer proves who they are: the link, an access code, an emailed code, or (staff) their sign-in.'); end if;
    if v = 'Sign-in' and p.id is null then return refuse('core.signatures.send', 'Only district staff sign in to sign. Pick the person, or choose another check.'); end if;
    if v = 'Access code' and length(trim(coalesce(x ->> 'access_code', ''))) < 4 and nullif(x ->> 'key', '') is null then return refuse('core.signatures.send', 'An access code has at least 4 characters. Give it to the signer yourself, not by email.'); end if;
    if coalesce(x ->> 'role', 'Signer') = 'Copy' and v <> 'Link' then v := 'Link'; end if;
    rid := nullif(x ->> 'key', '')::uuid;
    if rid is not null and exists (select 1 from sig_recipients where id = rid and envelope = e.id) then
      update sig_recipients set role = coalesce(x ->> 'role', 'Signer'), step = greatest(1, least(25, coalesce((x ->> 'step')::int, 1))), person = p.id, name = left(nm, 120), email = em,
             title = nullif(left(trim(coalesce(x ->> 'title', '')), 120), ''), verify = v,
             access_code_hash = case when v <> 'Access code' then null when length(trim(coalesce(x ->> 'access_code', ''))) >= 4 then _sig_hash(rid::text || trim(x ->> 'access_code')) else access_code_hash end
       where id = rid;
      if v = 'Access code' and (select access_code_hash from sig_recipients where id = rid) is null then return refuse('core.signatures.send', 'Give the signer an access code (at least 4 characters).'); end if;
    else
      rid := gen_random_uuid();
      insert into sig_recipients (id, envelope, role, step, person, name, email, title, verify, access_code_hash)
      values (rid, e.id, coalesce(x ->> 'role', 'Signer'), greatest(1, least(25, coalesce((x ->> 'step')::int, 1))), p.id, left(nm, 120), em,
              nullif(left(trim(coalesce(x ->> 'title', '')), 120), ''), v, case when v = 'Access code' then _sig_hash(rid::text || trim(x ->> 'access_code')) end);
    end if;
    keep := keep || rid; ids := ids || to_jsonb(rid);
  end loop;
  delete from sig_recipients where envelope = e.id and id <> all (keep);
  delete from sig_fields f using sig_recipients r where f.recipient = r.id and r.role = 'Copy' and f.envelope = e.id;
  return a || jsonb_build_object('ids', ids);
end $$;

-- Replace the fields on the pages. Each: {recipient, kind, page, x, y, w, h, required?, label?}.
create or replace function signature_fields_save(p_envelope uuid, p_list jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send'); e sig_envelopes := _sig_mine_draft(p_envelope); it jsonb; n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.id is null then return refuse('core.signatures.send', 'Only the sender changes an envelope, and only while it is a draft.'); end if;
  if jsonb_typeof(p_list) <> 'array' or jsonb_array_length(p_list) > 500 then return refuse('core.signatures.send', 'Up to 500 fields on an envelope.'); end if;
  n := jsonb_array_length(e.pages);
  for it in select * from jsonb_array_elements(p_list) loop
    if not exists (select 1 from sig_recipients r where r.id = (it ->> 'recipient')::uuid and r.envelope = e.id and r.role = 'Signer') then
      return refuse('core.signatures.send', 'Every field belongs to one signer on this envelope.'); end if;
    if coalesce((it ->> 'page')::int, 0) not between 1 and greatest(n, 1) then return refuse('core.signatures.send', 'A field is on a page the document doesn''t have.'); end if;
    if (it ->> 'kind') not in ('Signature', 'Initials', 'Date signed', 'Name', 'Text', 'Checkbox') then return refuse('core.signatures.send', 'Unknown field type.'); end if;
    if (it ->> 'x')::numeric < 0 or (it ->> 'y')::numeric < 0 or (it ->> 'w')::numeric <= 0 or (it ->> 'h')::numeric <= 0
       or (it ->> 'x')::numeric + (it ->> 'w')::numeric > 1.000001 or (it ->> 'y')::numeric + (it ->> 'h')::numeric > 1.000001 then
      return refuse('core.signatures.send', 'A field must sit inside its page.'); end if;
  end loop;
  delete from sig_fields where envelope = e.id;
  insert into sig_fields (envelope, recipient, kind, page, x, y, w, h, required, label)
  select e.id, (j ->> 'recipient')::uuid, j ->> 'kind', (j ->> 'page')::int, round((j ->> 'x')::numeric, 5), round((j ->> 'y')::numeric, 5),
         round((j ->> 'w')::numeric, 5), round((j ->> 'h')::numeric, 5),
         case when j ->> 'kind' in ('Signature', 'Initials', 'Date signed', 'Name') then true else coalesce((j ->> 'required')::boolean, true) end,
         nullif(left(trim(coalesce(j ->> 'label', '')), 80), '')
    from jsonb_array_elements(p_list) j;
  return a || jsonb_build_object('fields', jsonb_array_length(p_list));
end $$;

create or replace function signature_send(p_envelope uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send'); e sig_envelopes := _sig_mine_draft(p_envelope); bad text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.id is null then return refuse('core.signatures.send', 'Only the sender sends an envelope, once, from a draft.'); end if;
  if e.file_path is null then return refuse('core.signatures.send', 'Add the PDF to be signed first.'); end if;
  if not exists (select 1 from sig_recipients where envelope = e.id and role = 'Signer') then return refuse('core.signatures.send', 'Name at least one signer.'); end if;
  select string_agg(r.name, ', ' order by r.step, r.name) into bad from sig_recipients r
   where r.envelope = e.id and r.role = 'Signer' and not exists (select 1 from sig_fields f where f.recipient = r.id and f.kind = 'Signature');
  if bad is not null then return refuse('core.signatures.send', 'Place a signature field for every signer. Missing: ' || bad || '.'); end if;
  update sig_envelopes set status = 'Sent', sent_at = now(), expires_at = now() + make_interval(days => link_days) where id = e.id returning * into e;
  perform _sig_log(e.id, 'sent', format('%s signer(s), %s copy recipient(s); open until %s', (select count(*) from sig_recipients where envelope = e.id and role = 'Signer'),
    (select count(*) from sig_recipients where envelope = e.id and role = 'Copy'), to_char(e.expires_at at time zone _tz(), 'YYYY-MM-DD')));
  perform _publish('core.signature.sent', jsonb_build_object('envelope', e.id, 'title', e.title,
    'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref)), null);
  perform _sig_advance(e.id);
  return a || jsonb_build_object('id', e.id, 'expires_at', e.expires_at);
end $$;

create or replace function signature_remind(p_envelope uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send'); e sig_envelopes; r record; n int := 0;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from sig_envelopes where id = p_envelope and created_by = current_person_id() and status = 'Sent';
  if e.id is null then return refuse('core.signatures.send', 'The sender reminds signers of an envelope that is out for signature.'); end if;
  if e.last_reminder_at > now() - interval '1 hour' then return refuse('core.signatures.send', 'A reminder went out less than an hour ago.'); end if;
  for r in select id from sig_recipients where envelope = e.id and role = 'Signer' and status in ('Notified', 'Viewed') loop
    perform _sig_notify(r.id, true); n := n + 1;
  end loop;
  update sig_envelopes set last_reminder_at = now() where id = e.id;
  return a || jsonb_build_object('reminded', n);
end $$;

create or replace function signature_void(p_envelope uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare e sig_envelopes; a jsonb; r record;
begin
  select * into e from sig_envelopes where id = p_envelope and status = 'Sent';
  if e.id is null then return refuse('core.signatures.send', 'Only an envelope out for signature can be voided.'); end if;
  a := authorize(case when e.created_by = current_person_id() then 'core.signatures.send' else 'core.signatures.oversee' end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_reason, ''))) < 3 then return refuse('core.signatures.send', 'Say why it is being voided. Signers see the reason.'); end if;
  update sig_envelopes set status = 'Voided', closed_at = now(), close_reason = left(trim(p_reason), 500) where id = e.id;
  update sig_recipients set verified_until = null where envelope = e.id;   -- links stay, and now say the envelope was voided
  for r in select name, email from sig_recipients where envelope = e.id and role = 'Signer' and status in ('Notified', 'Viewed', 'Signed') loop
    perform _queue_email('signature', null, r.email, r.name, 'Voided: ' || e.title,
      format(E'Hello %s,\n\n"%s" was voided and no longer needs your signature.\n\nReason: %s', split_part(r.name, ' ', 1), e.title, trim(p_reason)), null, null,
      (select email from people where id = e.created_by));
  end loop;
  perform _sig_log(e.id, 'voided', trim(p_reason));
  perform _publish('core.signature.voided', jsonb_build_object('envelope', e.id, 'title', e.title, 'reason', trim(p_reason),
    'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref)), null);
  return a || jsonb_build_object('id', e.id);
end $$;

create or replace function signature_delete_draft(p_envelope uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send'); e sig_envelopes := _sig_mine_draft(p_envelope);
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.id is null then return refuse('core.signatures.send', 'Only the sender deletes an envelope, and only while it is a draft. A sent envelope is voided instead.'); end if;
  perform set_config('k12.sig_purge', 'on', true);
  begin
    delete from sig_envelopes where id = e.id;
  exception when others then
    perform set_config('k12.sig_purge', '', true);
    if sqlerrm like '%legal_hold%' then return refuse('core.signatures.send', 'A legal hold covers this record, so it cannot be deleted.'); end if;
    raise;
  end;
  perform set_config('k12.sig_purge', '', true);
  return a || jsonb_build_object('removed', e.id, 'path', e.file_path);
end $$;

-- A staff signer signs from inside the app: a fresh link for themselves, when it is their turn.
create or replace function signature_sign_link(p_envelope uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r sig_recipients; tok text := _sig_new_token();
begin
  select r0.* into r from sig_recipients r0 join sig_envelopes e on e.id = r0.envelope
   where r0.envelope = p_envelope and r0.person = current_person_id() and r0.role = 'Signer' and r0.status in ('Notified', 'Viewed') and e.status = 'Sent'
   order by r0.step limit 1;
  if r.id is null or current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'This envelope isn''t waiting on your signature.'); end if;
  update sig_recipients set token_hash = _sig_hash(tok), token_expires_at = (select expires_at from sig_envelopes where id = r.envelope) where id = r.id;
  return jsonb_build_object('allowed', true, 'token', tok);
end $$;

-- ------------------------------------------------------------------ the signing page (no account needed)
create or replace function _sig_link_state(r sig_recipients) returns text language sql stable security definer set search_path = public as $$
  select case when r.id is null then 'invalid'
              when (select status from sig_envelopes where id = r.envelope) in ('Voided', 'Declined', 'Expired') then 'closed'
              when r.token_expires_at < now() and (select status from sig_envelopes where id = r.envelope) <> 'Completed' then 'expired'
              when r.code_attempts >= 5 then 'locked'
              else 'ok' end
$$;

-- Whether the person holding the link has proved who they are, when the sender asked for it.
create or replace function _sig_proved(r sig_recipients) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(case r.verify when 'Link' then true
                       when 'Sign-in' then r.person = current_person_id()
                       else r.verified_until > now() end, false)
$$;

create or replace function public_signature_open(p_token text) returns jsonb language plpgsql security definer set search_path = public as $$
declare r sig_recipients := _sig_by_token(p_token); e sig_envelopes; st text := _sig_link_state(r); txt text;
begin
  if st = 'invalid' then return jsonb_build_object('allowed', false, 'state', 'invalid', 'reason', 'This link isn''t valid. It may be from an older email, or it was copied only in part.'); end if;
  select * into e from sig_envelopes where id = r.envelope;
  if st <> 'ok' then
    return jsonb_build_object('allowed', false, 'state', st, 'district', _sig_district(), 'title', e.title,
      'reason', case st when 'closed' then format('This envelope is %s.%s', lower(e.status), coalesce(' Reason: ' || e.close_reason, ''))
                        when 'expired' then 'This link has expired. Ask the sender for a new one.'
                        else 'Too many wrong codes. Ask the sender to send you a new link.' end);
  end if;
  if not _sig_proved(r) then
    return jsonb_build_object('allowed', true, 'state', 'prove', 'needs', r.verify, 'district', _sig_district(), 'title', e.title,
      'name', r.name, 'from', (select full_name from people where id = e.created_by),
      'email_hint', case when r.verify = 'Email code' then regexp_replace(r.email, '^(.).*(@.*)$', '\1•••\2') end);
  end if;
  if r.viewed_at is null then
    update sig_recipients set viewed_at = now(), status = case when status = 'Notified' then 'Viewed' else status end where id = r.id returning * into r;
    perform _sig_log(e.id, 'viewed', r.name, r.id, r.name);
  end if;
  txt := coalesce(_setting('signature_consent_text') #>> '{}', '');
  return jsonb_build_object('allowed', true, 'state', case when e.status = 'Completed' then 'completed' when r.role = 'Copy' then 'copy' when r.status = 'Signed' then 'signed'
                                                            when exists (select 1 from sig_recipients x where x.envelope = e.id and x.role = 'Signer' and x.step < r.step and x.status <> 'Signed') then 'waiting' else 'sign' end,
    'district', _sig_district(), 'title', e.title, 'message', e.message, 'from', (select full_name from people where id = e.created_by),
    'me', jsonb_build_object('name', r.name, 'title', r.title, 'role', r.role, 'consented', r.consent_at is not null),
    'consent_text', txt, 'expires_at', e.expires_at, 'sealed', e.sealed_sha256 is not null, 'sealed_sha256', e.sealed_sha256,
    'verify_url', 'https://app.k12stack.org/#/verify/' || (select slug from organizations where id = current_org()),
    'file', jsonb_build_object('name', e.file_name, 'pages', e.pages, 'sample', case when e.file_path like 'sample:%' then substr(e.file_path, 8) end, 'sha256', e.file_sha256),
    'fields', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'kind', f.kind, 'page', f.page, 'x', f.x, 'y', f.y, 'w', f.w, 'h', f.h, 'required', f.required, 'label', f.label,
        'mine', f.recipient = r.id, 'value', f.value,
        'image', case when f.kind = 'Signature' and x.status = 'Signed' then x.signature_png when f.kind = 'Initials' and x.status = 'Signed' then x.initials_png end)
        order by f.page, f.y, f.x), '[]')
        from sig_fields f join sig_recipients x on x.id = f.recipient where f.envelope = e.id and (f.recipient = r.id or x.status = 'Signed')));
end $$;

create or replace function public_signature_send_code(p_token text) returns jsonb language plpgsql security definer set search_path = public as $$
declare r sig_recipients := _sig_by_token(p_token); code text;
begin
  if _sig_link_state(r) <> 'ok' or r.verify <> 'Email code' then return jsonb_build_object('allowed', false, 'reason', 'This link doesn''t use an emailed code.'); end if;
  if r.code_expires_at > now() + interval '9 minutes' then return jsonb_build_object('allowed', false, 'reason', 'A code was just sent. Wait a minute and try again.'); end if;
  code := lpad((floor(random() * 1000000))::int::text, 6, '0');
  update sig_recipients set code_hash = _sig_hash(r.id::text || code), code_expires_at = now() + interval '10 minutes' where id = r.id;
  perform _queue_email('signature_code', null, r.email, r.name, 'Your code to sign: ' || code,
    format(E'Hello %s,\n\nYour code is %s. It works for 10 minutes.\n\nIf you didn''t open a signing link just now, ignore this email.', split_part(r.name, ' ', 1), code));
  perform _sig_log(r.envelope, 'code sent', r.email, r.id, 'K12 Stack');
  return jsonb_build_object('allowed', true, 'sent_to', regexp_replace(r.email, '^(.).*(@.*)$', '\1•••\2'));
end $$;

create or replace function public_signature_prove(p_token text, p_code text) returns jsonb language plpgsql security definer set search_path = public as $$
declare r sig_recipients := _sig_by_token(p_token); ok boolean;
begin
  if _sig_link_state(r) <> 'ok' then return jsonb_build_object('allowed', false, 'reason', 'This link can''t be used now.'); end if;
  ok := case r.verify when 'Access code' then r.access_code_hash = _sig_hash(r.id::text || trim(coalesce(p_code, '')))
                      when 'Email code' then r.code_expires_at > now() and r.code_hash = _sig_hash(r.id::text || trim(coalesce(p_code, '')))
                      else false end;
  if not ok then
    update sig_recipients set code_attempts = code_attempts + 1 where id = r.id returning * into r;
    perform _sig_log(r.envelope, 'code wrong', format('%s, attempt %s of 5', r.name, r.code_attempts), r.id, r.name);
    return jsonb_build_object('allowed', false, 'reason', case when r.code_attempts >= 5 then 'Too many wrong codes. Ask the sender to send you a new link.' else 'That code isn''t right.' end);
  end if;
  update sig_recipients set verified_until = now() + interval '30 minutes', code_hash = null, code_attempts = 0 where id = r.id;
  perform _sig_log(r.envelope, 'identity checked', format('%s, by %s', r.name, lower(r.verify)), r.id, r.name);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function public_signature_consent(p_token text) returns jsonb language plpgsql security definer set search_path = public as $$
declare r sig_recipients := _sig_by_token(p_token); txt text;
begin
  if _sig_link_state(r) <> 'ok' or not _sig_proved(r) or r.role <> 'Signer' or r.status in ('Signed', 'Declined') then return jsonb_build_object('allowed', false, 'reason', 'This link can''t be used to sign now.'); end if;
  txt := coalesce(_setting('signature_consent_text') #>> '{}', '');
  update sig_recipients set consent_at = now(), consent_sha256 = _sig_hash(txt) where id = r.id;
  perform _sig_log(r.envelope, 'consented', format('%s agreed to use electronic records and signatures (disclosure SHA-256 %s)', r.name, _sig_hash(txt)), r.id, r.name);
  return jsonb_build_object('allowed', true);
end $$;

-- Submit a signature. p_values: {signature_png, initials_png?, method: typed|drawn, typed_name?, fields: {<field id>: value}}
create or replace function public_signature_submit(p_token text, p_values jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare r sig_recipients := _sig_by_token(p_token); e sig_envelopes; f sig_fields; v text; missing text; rq jsonb := _sig_request();
        today text; vals jsonb := coalesce(p_values -> 'fields', '{}');
begin
  if _sig_link_state(r) <> 'ok' or not _sig_proved(r) or r.role <> 'Signer' then return jsonb_build_object('allowed', false, 'reason', 'This link can''t be used to sign now.'); end if;
  select * into e from sig_envelopes where id = r.envelope for update;
  if e.status <> 'Sent' or r.status not in ('Notified', 'Viewed') then return jsonb_build_object('allowed', false, 'reason', 'This envelope isn''t waiting on your signature.'); end if;
  if exists (select 1 from sig_recipients x where x.envelope = e.id and x.role = 'Signer' and x.step < r.step and x.status <> 'Signed') then
    return jsonb_build_object('allowed', false, 'reason', 'Someone signs before you. You''ll get an email when it''s your turn.'); end if;
  if r.consent_at is null then return jsonb_build_object('allowed', false, 'reason', 'Agree to use electronic records and signatures first.'); end if;
  if coalesce(p_values ->> 'signature_png', '') !~ '^data:image/png;base64,[A-Za-z0-9+/=]+$' or length(p_values ->> 'signature_png') > 300000 then
    return jsonb_build_object('allowed', false, 'reason', 'Type or draw your signature.'); end if;
  if coalesce(p_values ->> 'method', '') not in ('typed', 'drawn') then return jsonb_build_object('allowed', false, 'reason', 'Type or draw your signature.'); end if;
  if exists (select 1 from sig_fields where recipient = r.id and kind = 'Initials')
     and (coalesce(p_values ->> 'initials_png', '') !~ '^data:image/png;base64,[A-Za-z0-9+/=]+$' or length(p_values ->> 'initials_png') > 150000) then
    return jsonb_build_object('allowed', false, 'reason', 'Add your initials.'); end if;
  select string_agg(coalesce(fx.label, fx.kind), ', ') into missing from sig_fields fx
   where fx.recipient = r.id and fx.required and fx.kind in ('Text', 'Checkbox')
     and nullif(trim(coalesce(vals ->> fx.id::text, '')), '') is null;
  if missing is not null then return jsonb_build_object('allowed', false, 'reason', 'Fill in: ' || missing || '.'); end if;
  today := to_char(now() at time zone _tz(), 'MM/DD/YYYY');
  for f in select * from sig_fields where recipient = r.id loop
    v := case f.kind when 'Signature' then 'signed' when 'Initials' then 'initialed' when 'Date signed' then today when 'Name' then r.name
                     when 'Checkbox' then case when lower(coalesce(vals ->> f.id::text, '')) in ('true', 'yes', 'on', '1', 'x') then 'X' end
                     else nullif(left(trim(coalesce(vals ->> f.id::text, '')), 500), '') end;
    update sig_fields set value = v, filled_at = now() where id = f.id;
  end loop;
  update sig_recipients set status = 'Signed', signed_at = now(), signature_png = p_values ->> 'signature_png', initials_png = nullif(p_values ->> 'initials_png', ''),
         signature_method = p_values ->> 'method', signed_name = coalesce(nullif(left(trim(p_values ->> 'typed_name'), 120), ''), r.name),
         signed_ip = nullif(rq ->> 'ip', ''), signed_agent = nullif(rq ->> 'agent', ''), verified_until = null
   where id = r.id;
  perform _sig_log(e.id, 'signed', format('%s signed (%s signature, SHA-256 %s)', r.name, p_values ->> 'method', _sig_hash(p_values ->> 'signature_png')), r.id, r.name);
  perform _publish('core.signature.signed', jsonb_build_object('envelope', e.id, 'recipient', r.id, 'title', e.title,
    'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref)), null);
  if not exists (select 1 from sig_recipients x where x.envelope = e.id and x.role = 'Signer' and x.step = r.step and x.status <> 'Signed') then
    perform _sig_advance(e.id);
  end if;
  return jsonb_build_object('allowed', true, 'completed', (select status from sig_envelopes where id = e.id) = 'Completed');
end $$;

create or replace function public_signature_decline(p_token text, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare r sig_recipients := _sig_by_token(p_token); e sig_envelopes;
begin
  if _sig_link_state(r) <> 'ok' or not _sig_proved(r) or r.role <> 'Signer' or r.status not in ('Notified', 'Viewed') then return jsonb_build_object('allowed', false, 'reason', 'This link can''t be used now.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say why you are declining. The sender sees it.'); end if;
  update sig_recipients set status = 'Declined', declined_at = now(), decline_reason = left(trim(p_reason), 500), verified_until = null where id = r.id;
  update sig_envelopes set status = 'Declined', closed_at = now(), close_reason = format('%s declined: %s', r.name, left(trim(p_reason), 500)) where id = r.envelope and status = 'Sent' returning * into e;
  perform _sig_log(r.envelope, 'declined', format('%s: %s', r.name, trim(p_reason)), r.id, r.name);
  if e.id is not null then
    perform _queue_email('signature', null, (select email from people where id = e.created_by), (select full_name from people where id = e.created_by), 'Declined: ' || e.title,
      format(E'%s declined to sign "%s".\n\nTheir reason: %s\n\nOpen Signatures to follow up into a new draft or follow up.', r.name, e.title, trim(p_reason)), 'https://app.k12stack.org/#/signatures', 'Open Signatures');
    perform _publish('core.signature.declined', jsonb_build_object('envelope', e.id, 'title', e.title, 'by', r.name,
      'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref)), null);
  end if;
  return jsonb_build_object('allowed', true);
end $$;

-- For the signatures function: which file a link may download (the original, or the sealed copy once it exists).
create or replace function public_signature_file(p_token text) returns jsonb language plpgsql security definer set search_path = public as $$
declare r sig_recipients := _sig_by_token(p_token); e sig_envelopes;
begin
  if _sig_link_state(r) <> 'ok' or not _sig_proved(r) then return jsonb_build_object('allowed', false, 'reason', 'This link can''t open the document now.'); end if;
  select * into e from sig_envelopes where id = r.envelope;
  if r.role = 'Copy' and e.status <> 'Completed' then return jsonb_build_object('allowed', false, 'reason', 'The signed copy is sent when everyone has signed.'); end if;
  return jsonb_build_object('allowed', true, 'org', e.org_id, 'path', coalesce(e.sealed_path, e.file_path), 'sealed', e.sealed_path is not null,
    'name', case when e.sealed_path is not null then regexp_replace(coalesce(e.file_name, 'document.pdf'), '\.pdf$', '', 'i') || ' (signed).pdf' else e.file_name end);
end $$;

-- ------------------------------------------------------------------ sealing (the signatures function, service role only)
create or replace function signature_seal_queue() returns jsonb language sql stable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('org', org_id, 'envelope', id) order by completed_at), '[]')
    from (select org_id, id, completed_at from sig_envelopes where status = 'Completed' and sealed_at is null and seal_attempts < 5 order by completed_at limit 10) q
$$;

create or replace function signature_seal_input(p_org uuid, p_envelope uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare e sig_envelopes;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into e from sig_envelopes where id = p_envelope and status = 'Completed' and sealed_at is null;
  if e.id is null then return null; end if;
  update sig_envelopes set seal_attempts = seal_attempts + 1 where id = e.id;
  return jsonb_build_object('id', e.id, 'org', e.org_id, 'title', e.title, 'district', _sig_district(), 'tz', _tz(),
    'verify_url', 'https://app.k12stack.org/#/verify/' || (select slug from organizations where id = e.org_id),
    'file', jsonb_build_object('path', e.file_path, 'sha256', e.file_sha256, 'name', e.file_name, 'pages', e.pages),
    'from', (select jsonb_build_object('name', full_name, 'email', email) from people where id = e.created_by),
    'sent_at', e.sent_at, 'completed_at', e.completed_at,
    'recipients', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'role', r.role, 'step', r.step, 'name', r.name, 'email', r.email, 'title', r.title,
        'verify', r.verify, 'consent_at', r.consent_at, 'consent_sha256', r.consent_sha256, 'viewed_at', r.viewed_at, 'signed_at', r.signed_at,
        'ip', r.signed_ip, 'agent', r.signed_agent, 'method', r.signature_method, 'signature_png', r.signature_png, 'initials_png', r.initials_png) order by r.role desc, r.step, r.name), '[]')
        from sig_recipients r where r.envelope = e.id),
    'fields', (select coalesce(jsonb_agg(jsonb_build_object('recipient', f.recipient, 'kind', f.kind, 'page', f.page, 'x', f.x, 'y', f.y, 'w', f.w, 'h', f.h, 'value', f.value)), '[]')
        from sig_fields f where f.envelope = e.id),
    'events', (select coalesce(jsonb_agg(jsonb_build_object('seq', v.seq, 'at', v.at, 'event', v.event, 'by', v.actor_name, 'detail', v.detail, 'ip', v.ip, 'hash', v.hash) order by v.seq), '[]')
        from sig_events v where v.envelope = e.id),
    'chain_ok', _sig_chain_ok(e.id));
end $$;

create or replace function signature_seal_done(p_org uuid, p_envelope uuid, p_path text, p_sha256 text) returns jsonb language plpgsql security definer set search_path = public as $$
declare e sig_envelopes; d uuid; r record; sha text := lower(p_sha256); body text; tok text;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into e from sig_envelopes where id = p_envelope and status = 'Completed' and sealed_at is null for update;
  if e.id is null then return jsonb_build_object('allowed', false, 'reason', 'Not waiting to be sealed.'); end if;
  if sha !~ '^[0-9a-f]{64}$' or p_path is distinct from p_org::text || '/' || e.id::text || '/sealed-' || sha || '.pdf' then
    return jsonb_build_object('allowed', false, 'reason', 'The sealed copy is not where this envelope keeps it.'); end if;
  select id into d from documents where sha256 = sha;
  if d is null then
    insert into documents (title, kind, sha256, storage_path, links, created_by)
    values (e.title || ' (signed)', 'signed_document', sha, 'signature-files/' || p_path,
            jsonb_build_array(jsonb_build_object('type', 'signature_envelope', 'id', e.id))
              || case when e.source_id is not null then jsonb_build_array(jsonb_build_object('type', coalesce(e.source_kind, 'record'), 'stack', e.source_stack, 'id', e.source_id, 'ref', e.source_ref)) else '[]'::jsonb end,
            e.created_by)
    returning id into d;
  end if;
  update sig_envelopes set sealed_path = p_path, sealed_sha256 = sha, sealed_at = now(), seal_error = null, document_id = d where id = e.id;
  perform _sig_log(e.id, 'sealed', 'Signed copy with certificate of completion, SHA-256 ' || sha, null, 'K12 Stack');
  -- everyone named on it gets a fresh link to the signed copy, good for 60 days (a link that asked for a code still does)
  for r in select id, name, email from sig_recipients where envelope = e.id loop
    tok := _sig_new_token();
    update sig_recipients set token_hash = _sig_hash(tok), token_expires_at = now() + interval '60 days', code_attempts = 0 where id = r.id;
    body := format(E'Hello %s,\n\nEveryone has signed "%s". The signed copy, with its certificate of completion, is ready to download for 60 days.\n\nAnyone can check a copy is unchanged at %s.',
      split_part(r.name, ' ', 1), e.title, 'https://app.k12stack.org/#/verify/' || (select slug from organizations where id = e.org_id));
    perform _queue_email('signature', null, r.email, r.name, 'Completed: ' || e.title, body, 'https://app.k12stack.org/#/sign/' || tok, 'Download the signed copy',
      (select email from people where id = e.created_by));
  end loop;
  perform _queue_email('signature', null, (select email from people where id = e.created_by), (select full_name from people where id = e.created_by), 'Completed: ' || e.title,
    format(E'Everyone has signed "%s". The sealed copy is filed and linked to the envelope.', e.title), 'https://app.k12stack.org/#/signatures?e=' || e.id, 'Open the envelope');
  perform _publish('core.signature.sealed', jsonb_build_object('envelope', e.id, 'title', e.title, 'document', d, 'sha256', sha,
    'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref)), null);
  return jsonb_build_object('allowed', true, 'document', d);
end $$;

create or replace function signature_seal_failed(p_org uuid, p_envelope uuid, p_error text) returns void language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  update sig_envelopes set seal_error = left(coalesce(p_error, 'unknown error'), 500) where id = p_envelope and sealed_at is null;
end $$;

-- ------------------------------------------------------------------ the Verify page (public, one district at a time)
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
      'chain_ok', _sig_chain_ok(e.id));
  end if;
  select * into e from sig_envelopes where file_sha256 = sha and status <> 'Draft' limit 1;
  if e.id is not null then
    return jsonb_build_object('found', true, 'match', 'original', 'district', _sig_district(), 'title', e.title, 'status', e.status,
      'says', 'This is the document as it was sent for signature, before anyone signed. It is not the signed copy.');
  end if;
  return jsonb_build_object('found', false, 'district', _sig_district(),
    'reason', 'This file doesn''t match any signed copy from this district. If it was signed here, it was changed after it was sealed, or it is a different copy.');
end $$;

-- ------------------------------------------------------------------ reminders and expiry (every hour, every district)
-- Not SECURITY DEFINER on purpose: pg_cron runs it as the owner, who walks each district in turn.
create or replace function _sig_sweep() returns int language plpgsql set search_path = public as $$
declare o record; e record; r record; n int := 0;
begin
  for o in select distinct org_id from sig_envelopes where status = 'Sent' loop
    perform set_config('k12.org', o.org_id::text, true);
    for e in select * from sig_envelopes where status = 'Sent' and expires_at < now() loop
      update sig_envelopes set status = 'Expired', closed_at = now(), close_reason = 'No one signed before the link expired.' where id = e.id;
      perform _sig_log(e.id, 'expired', 'The signing deadline passed.', null, 'K12 Stack');
      perform _publish('core.signature.expired', jsonb_build_object('envelope', e.id, 'title', e.title,
        'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref)), null);
      n := n + 1;
    end loop;
    for r in select x.id from sig_recipients x join sig_envelopes v on v.id = x.envelope
              where v.status = 'Sent' and v.reminder_days > 0 and x.role = 'Signer' and x.status in ('Notified', 'Viewed')
                and x.notified_at < now() - make_interval(days => v.reminder_days) loop
      perform _sig_notify(r.id, true); n := n + 1;
    end loop;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;
revoke all on function _sig_sweep() from public, anon, authenticated;
select cron.unschedule(jobid) from cron.job where jobname in ('signature-sweep', 'signature-seal');
select cron.schedule('signature-sweep', '17 * * * *', $c$ select public._sig_sweep() $c$);
-- Retry sealing for anything completed but not sealed (the function is asked on completion too).
select cron.schedule('signature-seal', '*/5 * * * *', $c$
  select net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/signatures?do=seal', body := '{}'::jsonb,
    headers := public._kick_headers(), timeout_milliseconds := 10000)
  where exists (select 1 from public.sig_envelopes where status = 'Completed' and sealed_at is null and seal_attempts < 5);
$c$);

-- ------------------------------------------------------------------ files in storage
-- The sender stores the original while the envelope is a draft. Reading: whoever may see the envelope.
-- The sealed copy is written by the signatures function (service role) and read the same way.
create or replace function signature_file_access(p_name text, p_write boolean) returns boolean language plpgsql stable security definer set search_path = public as $$
declare parts text[] := string_to_array(coalesce(p_name, ''), '/'); e sig_envelopes;
begin
  if array_length(parts, 1) <> 3 or parts[1] <> current_org()::text or parts[2] !~ '^[0-9a-f-]{36}$' then return false; end if;
  select * into e from sig_envelopes where id = parts[2]::uuid;
  if e.id is null or current_person_id() is null then return false; end if;
  if p_write then return e.created_by = current_person_id() and e.status = 'Draft' and parts[3] ~ '^[0-9a-f]{64}\.pdf$'; end if;
  return _sig_can_see(e.id) and (e.status <> 'Draft' or e.created_by = current_person_id());
end $$;
drop policy if exists signature_files_insert on storage.objects;
drop policy if exists signature_files_read on storage.objects;
create policy signature_files_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'signature-files' and (select public.signature_file_access(name, true)));
create policy signature_files_read on storage.objects for select to authenticated
  using (bucket_id = 'signature-files' and (select public.signature_file_access(name, false)));

-- ------------------------------------------------------------------ grants
revoke all on function _sig_row_hash(sig_events), _sig_events_chain(), _sig_request(), _sig_hash(text), _sig_log(uuid, text, text, uuid, text), _sig_chain_ok(uuid), _sig_new_token(), _sig_by_token(text),
  _sig_district(), _sig_can_see(uuid), _sig_mine_draft(uuid), _sig_notify(uuid, boolean), _sig_advance(uuid), _sig_kick_seal(), _sig_complete(uuid),
  _sig_envelope_json(sig_envelopes, boolean), _sig_link_state(sig_recipients), _sig_proved(sig_recipients), _sig_events_append_only() from public, anon, authenticated;

grant execute on function signature_envelopes(), signature_envelope(uuid), signature_envelope_save(jsonb), signature_file_path(uuid, text),
  signature_document_set(uuid, jsonb), signature_recipients_save(uuid, jsonb), signature_fields_save(uuid, jsonb), signature_send(uuid),
  signature_remind(uuid), signature_void(uuid, text), signature_delete_draft(uuid), signature_sign_link(uuid), signature_file_access(text, boolean) to authenticated;
revoke execute on function signature_envelopes(), signature_envelope(uuid), signature_envelope_save(jsonb), signature_file_path(uuid, text),
  signature_document_set(uuid, jsonb), signature_recipients_save(uuid, jsonb), signature_fields_save(uuid, jsonb), signature_send(uuid),
  signature_remind(uuid), signature_void(uuid, text), signature_delete_draft(uuid), signature_sign_link(uuid), signature_file_access(text, boolean) from public, anon;

grant execute on function public_signature_open(text), public_signature_send_code(text), public_signature_prove(text, text), public_signature_consent(text), public_signature_submit(text, jsonb),
  public_signature_decline(text, text), public_signature_file(text), public_signature_verify(text, text) to anon, authenticated;
revoke execute on function public_signature_open(text), public_signature_send_code(text), public_signature_prove(text, text), public_signature_consent(text), public_signature_submit(text, jsonb),
  public_signature_decline(text, text), public_signature_file(text), public_signature_verify(text, text) from public;

revoke all on function signature_seal_queue(), signature_seal_input(uuid, uuid), signature_seal_done(uuid, uuid, text, text), signature_seal_failed(uuid, uuid, text) from public, anon, authenticated;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function signature_seal_queue(), signature_seal_input(uuid, uuid), signature_seal_done(uuid, uuid, text, text), signature_seal_failed(uuid, uuid, text) to service_role;
  end if;
end $$;

select _hand_functions_to_app();
