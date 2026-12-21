-- 0289 District backups, with a copy the district keeps itself.
-- Founder, 2026-12-21: "We need to work on backups and MFA. Allow for local backup setting and incorporate MFA."
--
-- What this adds: one district's own records, exported on a schedule or on request, encrypted so that only the district
-- can open them, kept on the server for a set number of copies, and copied to the district: downloaded by a backup
-- keeper, or sent automatically to storage the district owns (any S3-compatible bucket: its own server, a NAS, or a
-- cloud account in the district's name). docs/design/backups.md has the whole design; docs/security.md the rules.
--
-- What it is not: a backup of the whole database. On Supabase that is the platform's job (daily backups on the Pro plan
-- and above, point-in-time recovery as a paid add-on; https://supabase.com/docs/guides/platform/backups, read
-- 2026-12-21). On a district's own server, scripts/district-server-backup.sh dumps the whole database to a local folder.
--
-- Isolation (a release blocker if it fails): every row is read by _backup_chunk, a function owned by k12_app, which
-- cannot bypass row-level security. It sets the district (k12.org) from the backup's own row, so the restrictive
-- org_wall policy on every table limits the read to that district, and the query also says org_id = that district.
-- core/tests/district_backups.test.sql checks that a second district's rows never appear.
--
-- Encryption: the export is sealed in the Edge Function (supabase/functions/district-backup, _shared/backupcrypto.js)
-- to the district's backup keys: hybrid X25519 + ML-KEM-768 key exchange, HKDF-SHA256, AES-256-GCM. The database keeps
-- only public keys. Whoever holds the private key file can open a backup; K12 Stack can't.
--
-- Two people: a backup key and a storage destination take effect only when a second backup administrator approves
-- them, so one person can't quietly send the district's records somewhere. A download needs a fresh second sign-in
-- step (0288). Every request, run, download, copy and deletion is in backup_events and the audit log.
--
-- Who:
--   see and run now:        System Architect, Superintendent, CTO (the chief over IT), Director of IT
--   set up (schedule, keys, destination): System Architect, CTO, Director of IT
--   approve a key or destination: any of the four above, but not the one who proposed it
--   download:               Superintendent, CTO, Director of IT (the System Architect reads no records)
--
-- Left out of every export: sign-in secrets and device enrolments (keys, tokens, PIN and code hashes), which a restore
-- re-creates by enrolling again, and the backup and second-step tables themselves. Fields sealed with the district's
-- encryption key (sis_encrypt) stay sealed; keep that key (Vault k12_sis_key) with the backup private key.

-- ------------------------------------------------------------------ settings
create table backup_settings (
  schedule          text not null default 'weekly' check (schedule in ('off', 'daily', 'weekly')),
  run_hour_utc      int not null default 8 check (run_hour_utc between 0 and 23),      -- 8 UTC is 2 or 3 am Central
  keep_count        int not null default 8 check (keep_count between 1 and 60),
  local_copy        text not null default 'download' check (local_copy in ('download', 'storage')),
  storage_endpoint  text check (storage_endpoint is null or storage_endpoint ~ '^https://[a-z0-9.-]+(:[0-9]+)?/?$'),
  storage_bucket    text check (storage_bucket is null or storage_bucket ~ '^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$'),
  storage_region    text check (storage_region is null or storage_region ~ '^[a-z0-9-]{2,32}$'),
  storage_prefix    text check (storage_prefix is null or storage_prefix ~ '^[A-Za-z0-9._/-]{0,100}$'),
  storage_proposed_by uuid references people(id),
  storage_approved_by uuid references people(id),
  storage_approved_at timestamptz,
  saved_by          uuid references people(id),
  saved_at          timestamptz not null default now(),
  check (storage_approved_by is null or storage_approved_by <> storage_proposed_by)
);
select _org_table('backup_settings');
alter table backup_settings add primary key (org_id);

-- The destination's access key, encrypted in the Edge Function with TOKEN_ENCRYPTION_KEY. No read policy.
create table backup_storage_secrets (
  secret_enc text not null,
  saved_by   uuid references people(id),
  saved_at   timestamptz not null default now()
);
select _org_table('backup_storage_secrets');
alter table backup_storage_secrets add primary key (org_id);

create table backup_keys (
  id           uuid primary key default gen_random_uuid(),
  label        text not null check (length(trim(label)) between 2 and 80),
  public_key   text not null,
  fingerprint  text not null,
  added_by     uuid not null references people(id),
  added_at     timestamptz not null default now(),
  approved_by  uuid references people(id),
  approved_at  timestamptz,
  retired_by   uuid references people(id),
  retired_at   timestamptz,
  check (approved_by is null or approved_by <> added_by)
);
select _org_table('backup_keys');
create unique index backup_keys_fp on backup_keys (org_id, fingerprint) where retired_at is null;

create table district_backups (
  id               uuid primary key default gen_random_uuid(),
  kind             text not null check (kind in ('scheduled', 'on_demand')),
  requested_by     uuid references people(id),
  requested_at     timestamptz not null default now(),
  status           text not null default 'queued' check (status in ('queued', 'running', 'ready', 'failed', 'deleted')),
  started_at       timestamptz,
  finished_at      timestamptz,
  schema_version   text,
  table_count      int,
  row_count        bigint,
  bytes            bigint,
  sha256           text check (sha256 is null or sha256 ~ '^[0-9a-f]{64}$'),
  path             text,
  key_fingerprints text[],
  copied_at        timestamptz,
  copy_error       text,
  error            text
);
select _org_table('district_backups');
create index on district_backups (status, requested_at);

create table backup_events (
  id         bigserial primary key,
  backup_id  uuid references district_backups(id) on delete set null,
  person_id  uuid references people(id),
  action     text not null,
  detail     text,
  at         timestamptz not null default now()
);
select _org_table('backup_events');
-- No read policies on these five tables: backup_overview() shows them to the people who may see them.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('district-backups', 'district-backups', false, null, array['application/octet-stream'])
on conflict (id) do nothing;
-- No storage policies: only the service key reads or writes this bucket, and only through the Edge Function.

-- ------------------------------------------------------------------ who
create or replace function _backup_role(p_person uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when p.level = 6 then 'architect'
    when p.level = 5 then 'superintendent'
    when chief_over(p.id, 'technology') then 'cto'
    when person_rank(p.id, 'technology') >= 5 then 'it_director'
  end from people p where p.id = p_person and p.active
$$;
create or replace function _backup_can(p_person uuid, p_what text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(case p_what
    when 'see'      then _backup_role(p_person) is not null
    when 'set_up'   then _backup_role(p_person) in ('architect', 'cto', 'it_director')
    when 'approve'  then _backup_role(p_person) is not null
    when 'download' then _backup_role(p_person) in ('superintendent', 'cto', 'it_director')
  end, false)
$$;

create or replace function _backup_log(p_backup uuid, p_action text, p_detail text default null) returns void
language sql security definer set search_path = public as $$
  insert into backup_events (backup_id, person_id, action, detail) values (p_backup, current_person_id(), p_action, p_detail)
$$;

-- The tables in a district export, and the credential columns blanked in them.
create or replace function _backup_excluded() returns text[] language sql immutable set search_path = public as $$
  select array['ai_district_keys', 'ai_internal_servers', 'ai_personal_keys', 'connection_oauth_states', 'connection_tokens',
               'lti_access_tokens', 'lti_launches', 'energy_gateway_enrollments', 'net_enrollments', 'tr_worker_enrollments',
               'push_subscriptions', 'release_challenges', 'release_keys', 'sig_seal_identities', 'time_pins',
               'demo_sessions', 'mfa_people', 'mfa_resets', 'backup_settings', 'backup_storage_secrets', 'backup_keys',
               'district_backups', 'backup_events']
$$;
create or replace function _backup_redacted() returns text[] language sql immutable set search_path = public as $$
  select array['secret_hash', 'code_hash', 'token_hash', 'token_sha256', 'access_code_hash', 'key_hash', 'pin_hash',
               'key_cipher', 'access_enc', 'refresh_enc', 'verifier_enc', 'secret_enc']
$$;
create or replace function _backup_tables() returns text[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(c.relname::text order by c.relname), '{}')
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r'
     and exists (select 1 from pg_attribute a where a.attrelid = c.oid and a.attname = 'org_id' and not a.attisdropped)
     and exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname and p.policyname = 'org_wall')
     and c.relname <> all (_backup_excluded())
      or (n.nspname = 'public' and c.relkind = 'r' and c.relname = 'org_stacks')   -- the district's stacks; no org_wall, read by org_id
$$;

-- The newest migration file name this database ran (supabase_migrations.schema_migrations on Supabase), so a restore
-- can be matched to the same schema. 'unknown' where that table is absent (a district server applying files by hand).
create or replace function _backup_schema_version() returns text language plpgsql stable security definer set search_path = public as $$
declare v text;
begin
  if to_regclass('supabase_migrations.schema_migrations') is null then return 'unknown'; end if;
  execute 'select max(coalesce(name, version)) from supabase_migrations.schema_migrations' into v;
  return coalesce(v, 'unknown');
exception when others then return 'unknown';
end $$;

-- ------------------------------------------------------------------ what the screens show
create or replace function backup_overview() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); s backup_settings;
begin
  if me is null or not _backup_can(me, 'see') then
    return jsonb_build_object('allowed', false, 'reason', 'Only the System Architect, the Superintendent, the CTO and the Director of IT see backups.');
  end if;
  select * into s from backup_settings where org_id = current_org();
  return jsonb_build_object(
    'allowed', true, 'role', _backup_role(me),
    'can', jsonb_build_object('set_up', _backup_can(me, 'set_up'), 'approve', _backup_can(me, 'approve'),
                              'download', _backup_can(me, 'download'), 'run', true),
    'fresh', _mfa_fresh(),
    'settings', jsonb_build_object(
      'schedule', coalesce(s.schedule, 'weekly'), 'run_hour_utc', coalesce(s.run_hour_utc, 8),
      'keep_count', coalesce(s.keep_count, 8), 'local_copy', coalesce(s.local_copy, 'download'),
      'storage', case when s.storage_endpoint is null then null else jsonb_build_object(
        'endpoint', s.storage_endpoint, 'bucket', s.storage_bucket, 'region', s.storage_region, 'prefix', s.storage_prefix,
        'has_secret', exists (select 1 from backup_storage_secrets where org_id = current_org()),
        'proposed_by', (select full_name from people where id = s.storage_proposed_by),
        'approved_by', (select full_name from people where id = s.storage_approved_by), 'approved_at', s.storage_approved_at,
        'can_approve', s.storage_approved_by is null and s.storage_proposed_by is distinct from me and _backup_can(me, 'approve')) end),
    'keys', coalesce((select jsonb_agg(jsonb_build_object(
        'id', k.id, 'label', k.label, 'fingerprint', k.fingerprint, 'added_by', a.full_name, 'added_at', k.added_at,
        'approved_by', b.full_name, 'approved_at', k.approved_at,
        'can_approve', k.approved_by is null and k.added_by <> me and _backup_can(me, 'approve')) order by k.added_at)
        from backup_keys k join people a on a.id = k.added_by left join people b on b.id = k.approved_by
       where k.retired_at is null), '[]'::jsonb),
    'ready_to_run', exists (select 1 from backup_keys where approved_by is not null and retired_at is null),
    'backups', coalesce((select jsonb_agg(x order by x ->> 'requested_at' desc) from (
        select jsonb_build_object('id', b.id, 'kind', b.kind, 'status', b.status, 'requested_at', b.requested_at,
          'requested_by', p.full_name, 'finished_at', b.finished_at, 'tables', b.table_count, 'rows', b.row_count,
          'bytes', b.bytes, 'sha256', b.sha256, 'copied_at', b.copied_at, 'copy_error', b.copy_error, 'error', b.error,
          'downloads', (select count(*) from backup_events e where e.backup_id = b.id and e.action = 'downloaded')) x
          from district_backups b left join people p on p.id = b.requested_by
         where b.status <> 'deleted' order by b.requested_at desc limit 30) y), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object('at', e.at, 'action', e.action, 'who', p.full_name, 'detail', e.detail)
                                         order by e.at desc)
        from (select * from backup_events order by at desc limit 40) e left join people p on p.id = e.person_id), '[]'::jsonb));
end $$;
grant execute on function backup_overview() to authenticated;

-- ------------------------------------------------------------------ setting up
create or replace function save_backup_settings(
  p_schedule text, p_keep_count int, p_local_copy text, p_run_hour_utc int default 8,
  p_endpoint text default null, p_bucket text default null, p_region text default null, p_prefix text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); old backup_settings; moved boolean;
begin
  if me is null or not _backup_can(me, 'set_up') then
    return refuse('core.backup.configure', 'Only the System Architect, the CTO and the Director of IT set up backups.');
  end if;
  if not _mfa_fresh() then return refuse('core.backup.configure', 'Enter a code from your authenticator app again first.'); end if;
  if p_schedule not in ('off', 'daily', 'weekly') then return refuse('core.backup.configure', 'Choose off, daily or weekly.'); end if;
  if p_keep_count is null or p_keep_count not between 1 and 60 then
    return refuse('core.backup.configure', 'Keep between 1 and 60 copies on the server.');
  end if;
  if p_run_hour_utc is null or p_run_hour_utc not between 0 and 23 then
    return refuse('core.backup.configure', 'Pick an hour from 0 to 23.');
  end if;
  if p_local_copy not in ('download', 'storage') then
    return refuse('core.backup.configure', 'Choose download, or the district''s own storage.');
  end if;
  p_endpoint := nullif(lower(trim(p_endpoint)), ''); p_bucket := nullif(lower(trim(p_bucket)), '');
  p_region := nullif(lower(trim(p_region)), ''); p_prefix := nullif(trim(both '/ ' from coalesce(p_prefix, '')), '');
  if p_local_copy = 'storage' and (p_endpoint is null or p_bucket is null) then
    return refuse('core.backup.configure', 'Give the storage address and bucket name.');
  end if;
  if p_endpoint is not null and p_endpoint !~ '^https://[a-z0-9.-]+(:[0-9]+)?/?$' then
    return refuse('core.backup.configure', 'The storage address starts with https:// and has no path, like https://s3.us-east-1.amazonaws.com.');
  end if;
  if p_bucket is not null and p_bucket !~ '^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$' then
    return refuse('core.backup.configure', 'A bucket name is 3 to 63 lower-case letters, numbers, dots and dashes.');
  end if;
  if p_region is not null and p_region !~ '^[a-z0-9-]{2,32}$' then
    return refuse('core.backup.configure', 'A region looks like us-east-1.');
  end if;
  if p_prefix is not null and p_prefix !~ '^[A-Za-z0-9._/-]{0,100}$' then
    return refuse('core.backup.configure', 'A folder name uses letters, numbers, dots, dashes and slashes.');
  end if;
  select * into old from backup_settings where org_id = current_org();
  moved := (old.storage_endpoint, old.storage_bucket, old.storage_region, old.storage_prefix)
           is distinct from (p_endpoint, p_bucket, p_region, p_prefix);
  insert into backup_settings (schedule, run_hour_utc, keep_count, local_copy, storage_endpoint, storage_bucket,
                               storage_region, storage_prefix, storage_proposed_by, saved_by)
  values (p_schedule, p_run_hour_utc, p_keep_count, p_local_copy, p_endpoint, p_bucket, p_region, p_prefix,
          case when p_endpoint is not null then me end, me)
  on conflict (org_id) do update set schedule = excluded.schedule, run_hour_utc = excluded.run_hour_utc,
    keep_count = excluded.keep_count, local_copy = excluded.local_copy, saved_by = me, saved_at = now(),
    storage_endpoint = excluded.storage_endpoint, storage_bucket = excluded.storage_bucket,
    storage_region = excluded.storage_region, storage_prefix = excluded.storage_prefix,
    storage_proposed_by = case when moved then excluded.storage_proposed_by else backup_settings.storage_proposed_by end,
    storage_approved_by = case when moved then null else backup_settings.storage_approved_by end,
    storage_approved_at = case when moved then null else backup_settings.storage_approved_at end;
  if moved then delete from backup_storage_secrets where org_id = current_org(); end if;
  perform _backup_log(null, 'settings', format('schedule=%s; keep=%s; copy=%s; hour=%s%s', p_schedule, p_keep_count,
                                               p_local_copy, p_run_hour_utc,
                                               case when moved then '; storage changed to ' || coalesce(p_endpoint || '/' || p_bucket, 'none') end));
  perform write_audit('core.backup.configure', 'Allowed', format('schedule=%s; keep=%s; copy=%s', p_schedule, p_keep_count, p_local_copy));
  if moved and p_endpoint is not null then
    perform notify(s.id, 'core.backup_review', jsonb_build_object('what', 'a new storage place for the district''s backup copies'))
      from people s where s.active and not s.demo and s.id <> me and _backup_can(s.id, 'approve');
  end if;
  return jsonb_build_object('allowed', true, 'storage_needs_approval', moved and p_endpoint is not null);
end $$;
grant execute on function save_backup_settings(text, int, text, int, text, text, text, text) to authenticated;

-- The Edge Function calls this as the person, with the access key already encrypted (TOKEN_ENCRYPTION_KEY).
create or replace function backup_storage_secret_save(p_secret_enc text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not _backup_can(me, 'set_up') then
    return refuse('core.backup.configure', 'Only the System Architect, the CTO and the Director of IT set up backups.');
  end if;
  if not _mfa_fresh() then return refuse('core.backup.configure', 'Enter a code from your authenticator app again first.'); end if;
  if coalesce(p_secret_enc, '') !~ '^v1:[A-Za-z0-9+/=]+:[A-Za-z0-9+/=]+$' then
    return refuse('core.backup.configure', 'The access key could not be saved.');
  end if;
  if not exists (select 1 from backup_settings where org_id = current_org() and storage_endpoint is not null) then
    return refuse('core.backup.configure', 'Save the storage address first.');
  end if;
  insert into backup_storage_secrets (secret_enc, saved_by) values (p_secret_enc, me)
    on conflict (org_id) do update set secret_enc = excluded.secret_enc, saved_by = me, saved_at = now();
  -- A new access key is a new way into the destination: it needs a second person again.
  update backup_settings set storage_approved_by = null, storage_approved_at = null, storage_proposed_by = me
   where org_id = current_org();
  perform _backup_log(null, 'storage_key', 'Access key for the district''s storage saved');
  perform write_audit('core.backup.configure', 'Allowed', 'storage access key saved');
  return jsonb_build_object('allowed', true, 'storage_needs_approval', true);
end $$;
grant execute on function backup_storage_secret_save(text) to authenticated;

create or replace function approve_backup_storage() returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); s backup_settings;
begin
  if me is null or not _backup_can(me, 'approve') then
    return refuse('core.backup.approve', 'Only the System Architect, the Superintendent, the CTO and the Director of IT approve backup settings.');
  end if;
  if not _mfa_fresh() then return refuse('core.backup.approve', 'Enter a code from your authenticator app again first.'); end if;
  select * into s from backup_settings where org_id = current_org() for update;
  if s.storage_endpoint is null or s.storage_approved_by is not null then
    return refuse('core.backup.approve', 'There is no storage place waiting for approval.');
  end if;
  if s.storage_proposed_by = me then
    return refuse('core.backup.approve', 'A second person approves where backups go, not the one who set it up.');
  end if;
  update backup_settings set storage_approved_by = me, storage_approved_at = now() where org_id = current_org();
  perform _backup_log(null, 'storage_approved', s.storage_endpoint || '/' || s.storage_bucket);
  perform write_audit('core.backup.approve', 'Allowed', 'storage ' || s.storage_endpoint || '/' || s.storage_bucket);
  return jsonb_build_object('allowed', true);
end $$;
grant execute on function approve_backup_storage() to authenticated;

-- A key is "k12bk1:" and the base64 of the 32-byte X25519 public key followed by the 1184-byte ML-KEM-768 public key.
create or replace function _backup_key_bytes(p_key text) returns bytea language plpgsql immutable set search_path = public as $$
declare b bytea;
begin
  if p_key !~ '^k12bk1:[A-Za-z0-9+/]+={0,2}$' then return null; end if;
  b := decode(substr(p_key, 8), 'base64');
  if length(b) <> 32 + 1184 then return null; end if;
  return b;
exception when others then return null;
end $$;

create or replace function add_backup_key(p_label text, p_public_key text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); b bytea; fp text; kid uuid;
begin
  if me is null or not _backup_can(me, 'set_up') then
    return refuse('core.backup.configure', 'Only the System Architect, the CTO and the Director of IT add backup keys.');
  end if;
  if not _mfa_fresh() then return refuse('core.backup.configure', 'Enter a code from your authenticator app again first.'); end if;
  b := _backup_key_bytes(trim(coalesce(p_public_key, '')));
  if b is null then
    return refuse('core.backup.configure', 'That is not a backup public key. It starts with k12bk1: and comes from Make a backup key or scripts/backup-keys.mjs.');
  end if;
  if length(trim(coalesce(p_label, ''))) < 2 then
    return refuse('core.backup.configure', 'Name the key, for example "IT safe, sealed envelope".');
  end if;
  fp := encode(sha256(b), 'hex');
  fp := upper(substr(fp, 1, 4) || '-' || substr(fp, 5, 4) || '-' || substr(fp, 9, 4) || '-' || substr(fp, 13, 4));
  if exists (select 1 from backup_keys where fingerprint = fp and retired_at is null) then
    return refuse('core.backup.configure', 'That key is already on the list.');
  end if;
  insert into backup_keys (label, public_key, fingerprint, added_by) values (trim(p_label), trim(p_public_key), fp, me)
    returning id into kid;
  perform _backup_log(null, 'key_added', trim(p_label) || ' ' || fp);
  perform write_audit('core.backup.configure', 'Allowed', 'backup key added ' || fp);
  perform notify(s.id, 'core.backup_review', jsonb_build_object('what', 'a new backup key, ' || fp))
    from people s where s.active and not s.demo and s.id <> me and _backup_can(s.id, 'approve');
  return jsonb_build_object('allowed', true, 'id', kid, 'fingerprint', fp);
end $$;
grant execute on function add_backup_key(text, text) to authenticated;

create or replace function approve_backup_key(p_key uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); k backup_keys;
begin
  if me is null or not _backup_can(me, 'approve') then
    return refuse('core.backup.approve', 'Only the System Architect, the Superintendent, the CTO and the Director of IT approve backup keys.');
  end if;
  if not _mfa_fresh() then return refuse('core.backup.approve', 'Enter a code from your authenticator app again first.'); end if;
  select * into k from backup_keys where id = p_key and retired_at is null for update;
  if not found or k.approved_by is not null then return refuse('core.backup.approve', 'That key is not waiting for approval.'); end if;
  if k.added_by = me then return refuse('core.backup.approve', 'A second person approves a backup key, not the one who added it.'); end if;
  update backup_keys set approved_by = me, approved_at = now() where id = k.id;
  perform _backup_log(null, 'key_approved', k.label || ' ' || k.fingerprint);
  perform write_audit('core.backup.approve', 'Allowed', 'backup key ' || k.fingerprint);
  return jsonb_build_object('allowed', true);
end $$;
grant execute on function approve_backup_key(uuid) to authenticated;

create or replace function retire_backup_key(p_key uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); k backup_keys;
begin
  if me is null or not _backup_can(me, 'set_up') then
    return refuse('core.backup.configure', 'Only the System Architect, the CTO and the Director of IT retire backup keys.');
  end if;
  if not _mfa_fresh() then return refuse('core.backup.configure', 'Enter a code from your authenticator app again first.'); end if;
  update backup_keys set retired_by = me, retired_at = now() where id = p_key and retired_at is null returning * into k;
  if k.id is null then return refuse('core.backup.configure', 'No such key.'); end if;
  perform _backup_log(null, 'key_retired', k.label || ' ' || k.fingerprint);
  perform write_audit('core.backup.configure', 'Allowed', 'backup key retired ' || k.fingerprint);
  return jsonb_build_object('allowed', true,
    'warning', case when not exists (select 1 from backup_keys where approved_by is not null and retired_at is null)
                    then 'No approved key is left, so backups stop until one is added and approved.' end);
end $$;
grant execute on function retire_backup_key(uuid) to authenticated;

-- ------------------------------------------------------------------ running and downloading
create or replace function request_backup() returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); bid uuid;
begin
  if me is null or not _backup_can(me, 'see') then
    return refuse('core.backup.run', 'Only the System Architect, the Superintendent, the CTO and the Director of IT run backups.');
  end if;
  if not exists (select 1 from backup_keys where approved_by is not null and retired_at is null) then
    return refuse('core.backup.run', 'Add a backup key and have a second person approve it first.');
  end if;
  if exists (select 1 from district_backups where status in ('queued', 'running')) then
    return refuse('core.backup.run', 'A backup is already on its way.');
  end if;
  if (select count(*) from district_backups where kind = 'on_demand' and requested_at > now() - interval '1 day') >= 4 then
    return refuse('core.backup.run', 'Four backups were run by hand today. The next one runs on the schedule.');
  end if;
  insert into district_backups (kind, requested_by) values ('on_demand', me) returning id into bid;
  perform _backup_log(bid, 'requested');
  perform write_audit('core.backup.run', 'Allowed', 'on demand');
  return jsonb_build_object('allowed', true, 'id', bid);
end $$;
grant execute on function request_backup() to authenticated;

-- The Edge Function calls this as the person; it then hands out a link that lasts one minute.
create or replace function backup_download(p_backup uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); b district_backups;
begin
  if me is null or not _backup_can(me, 'download') then
    return refuse('core.backup.download', 'Only the Superintendent, the CTO and the Director of IT download backups.');
  end if;
  if not _mfa_fresh() then
    return refuse('core.backup.download', 'Enter a code from your authenticator app again, then download.');
  end if;
  select * into b from district_backups where id = p_backup;
  if not found or b.status <> 'ready' then return refuse('core.backup.download', 'That backup is not ready.'); end if;
  perform _backup_log(b.id, 'downloaded');
  perform write_audit('core.backup.download', 'Allowed', 'backup ' || b.id);
  perform notify(s.id, 'core.backup_review', jsonb_build_object('what', 'a download of the backup from ' ||
                 to_char(b.finished_at at time zone 'America/Chicago', 'FMMon FMDD') || ' by ' || (select full_name from people where id = me)))
    from people s where s.active and not s.demo and s.id <> me and _backup_can(s.id, 'approve');
  return jsonb_build_object('allowed', true, 'path', b.path, 'sha256', b.sha256, 'bytes', b.bytes,
    'name', 'k12stack-backup-' || to_char(b.finished_at at time zone 'UTC', 'YYYY-MM-DD-HH24MI') || '.k12b');
end $$;
grant execute on function backup_download(uuid) to authenticated;

-- ------------------------------------------------------------------ the Edge Function (service key only)
-- k12_app sees only the district it is working for (organizations has a wall too), so the Edge Function lists the
-- districts with the service key and calls these once for each.
-- Queue a scheduled backup for p_org if it is due. Returns 1 when one was queued.
create or replace function _backups_due(p_org uuid) returns int language plpgsql security definer set search_path = public as $$
declare s backup_settings; last timestamptz; due timestamptz;
begin
  perform set_config('k12.org', p_org::text, true);
  if not exists (select 1 from organizations where id = p_org and status = 'Active' and (expires_at is null or expires_at > now())) then
    return 0;
  end if;
  select * into s from backup_settings where org_id = p_org;
  if coalesce(s.schedule, 'weekly') = 'off' then return 0; end if;
  if not exists (select 1 from backup_keys where approved_by is not null and retired_at is null) then return 0; end if;
  if exists (select 1 from district_backups where status in ('queued', 'running')) then return 0; end if;
  due := date_trunc('day', now()) + make_interval(hours => coalesce(s.run_hour_utc, 8));
  if now() < due then due := due - interval '1 day'; end if;
  if coalesce(s.schedule, 'weekly') = 'weekly' then
    due := due - make_interval(days => extract(dow from due)::int);   -- the most recent Sunday at that hour
  end if;
  select max(requested_at) into last from district_backups where kind = 'scheduled';
  if last is not null and last >= due then return 0; end if;
  insert into district_backups (kind) values ('scheduled');
  return 1;
end $$;

-- Claim p_org's next queued backup: {id, org_id, keys, schema_version, tables}, or null. A run left 'running' for
-- six hours is marked failed first, so a crashed run doesn't block the schedule.
create or replace function _backup_claim(p_org uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare b district_backups;
begin
  perform set_config('k12.org', p_org::text, true);
  update district_backups set status = 'failed', finished_at = now(), error = 'Stopped before it finished.'
   where status = 'running' and started_at < now() - interval '6 hours';
  update district_backups set status = 'running', started_at = now(), schema_version = _backup_schema_version()
   where id = (select id from district_backups where status = 'queued' order by requested_at limit 1 for update skip locked)
  returning * into b;
  if b.id is null then return null; end if;
  insert into backup_events (backup_id, action) values (b.id, 'started');
  return jsonb_build_object('id', b.id, 'org_id', b.org_id, 'schema_version', b.schema_version,
    'requested_at', b.requested_at, 'tables', to_jsonb(_backup_tables()),
    'keys', coalesce((select jsonb_agg(jsonb_build_object('fingerprint', fingerprint, 'public_key', public_key))
                        from backup_keys where approved_by is not null and retired_at is null), '[]'::jsonb));
end $$;

-- One piece of one district's export: rows from table number p_table (1-based, in _backup_tables() order) starting
-- at p_offset, at most p_limit rows, across tables until the limit is reached. The district comes from the backup's own
-- row; the read runs as k12_app under org_wall and also says org_id = that district.
create or replace function _backup_chunk(p_org uuid, p_backup uuid, p_table int, p_offset bigint, p_limit int default 2000)
returns jsonb language plpgsql security definer set search_path = public as $$
declare b district_backups; tabs text[]; t int := p_table; off bigint := p_offset; budget int := least(greatest(p_limit, 1), 10000);
        rows jsonb; n int; out jsonb := '[]'::jsonb; keys text; red text[]; sel text;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into b from district_backups where id = p_backup and org_id = p_org;
  if b.id is null or b.status <> 'running' then raise exception 'No running backup % in that district', p_backup; end if;
  perform set_config('k12.org', b.org_id::text, true);
  tabs := _backup_tables();
  while t <= coalesce(array_length(tabs, 1), 0) and budget > 0 loop
    select string_agg(quote_ident(a.attname), ', ' order by array_position(i.indkey::int[], a.attnum::int)) into keys
      from pg_index i join pg_attribute a on a.attrelid = i.indrelid and a.attnum = any (i.indkey)
     where i.indrelid = ('public.' || quote_ident(tabs[t]))::regclass and i.indisprimary;
    select coalesce(array_agg(attname::text), '{}') into red from pg_attribute
     where attrelid = ('public.' || quote_ident(tabs[t]))::regclass and attname = any (_backup_redacted()) and not attisdropped;
    -- Each row goes out as JSON text, so numbers keep every digit (1495.00 stays 1495.00) through JavaScript. The alias
    -- k12_row can't collide with a column name (sig_fields has a column x).
    sel := format('select coalesce(jsonb_agg(((to_jsonb(k12_row.*) - $4))::text), ''[]''::jsonb), count(*) from (select * from public.%I where org_id = $1 order by %s offset $2 limit $3) k12_row',
                  tabs[t], coalesce(keys, 'ctid'));
    execute sel into rows, n using b.org_id, off, budget, red;
    if n > 0 then out := out || jsonb_build_array(jsonb_build_object('table', tabs[t], 'rows_text', rows)); end if;
    if n = budget then off := off + n; budget := 0;
    else budget := budget - n; t := t + 1; off := 0; end if;
  end loop;
  return jsonb_build_object('chunks', out,
    'next', case when t <= coalesce(array_length(tabs, 1), 0) then jsonb_build_object('table', t, 'offset', off) end);
end $$;

create or replace function _backup_finish(p_org uuid, p_backup uuid, p_ok boolean, p_path text default null,
  p_sha256 text default null, p_bytes bigint default null, p_tables int default null, p_rows bigint default null,
  p_fingerprints text[] default null, p_error text default null)
returns boolean language plpgsql security definer set search_path = public as $$
declare b district_backups;
begin
  if p_ok and p_path is distinct from (p_org::text || '/' || p_backup::text || '.k12b') then
    raise exception 'A backup is stored only at <district>/<backup>.k12b';
  end if;
  perform set_config('k12.org', p_org::text, true);
  update district_backups set status = case when p_ok then 'ready' else 'failed' end, finished_at = now(),
    path = p_path, sha256 = p_sha256, bytes = p_bytes, table_count = p_tables, row_count = p_rows,
    key_fingerprints = p_fingerprints, error = left(p_error, 500)
   where id = p_backup and org_id = p_org and status = 'running' returning * into b;
  if b.id is null then return false; end if;
  insert into backup_events (backup_id, action, detail) values (b.id, case when p_ok then 'ready' else 'failed' end,
    case when p_ok then format('%s tables, %s rows, %s bytes', p_tables, p_rows, p_bytes) else left(p_error, 300) end);
  if not p_ok then
    perform notify(s.id, 'core.backup_failed', jsonb_build_object('error', left(coalesce(p_error, 'unknown'), 200)))
      from people s where s.active and not s.demo and _backup_can(s.id, 'set_up');
  end if;
  return true;
end $$;

-- Where to send the district's own copy: the approved storage place and its encrypted access key, or null.
create or replace function _backup_storage_target(p_org uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare s backup_settings; sec text;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into s from backup_settings where org_id = p_org;
  select secret_enc into sec from backup_storage_secrets where org_id = p_org;
  if s.local_copy <> 'storage' or s.storage_endpoint is null or s.storage_approved_by is null or sec is null then return null; end if;
  return jsonb_build_object('endpoint', s.storage_endpoint, 'bucket', s.storage_bucket, 'region', coalesce(s.storage_region, 'us-east-1'),
                            'prefix', s.storage_prefix, 'secret_enc', sec);
end $$;

create or replace function _backup_copied(p_org uuid, p_backup uuid, p_ok boolean, p_error text default null)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  update district_backups set copied_at = case when p_ok then now() end, copy_error = case when p_ok then null else left(p_error, 300) end
   where id = p_backup and org_id = p_org and status = 'ready';
  if not found then return false; end if;
  insert into backup_events (backup_id, action, detail) values (p_backup, case when p_ok then 'copied' else 'copy_failed' end, left(p_error, 300));
  if not p_ok then
    perform notify(s.id, 'core.backup_failed', jsonb_build_object('error', 'The copy to the district''s storage failed: ' || left(coalesce(p_error, ''), 150)))
      from people s where s.active and not s.demo and _backup_can(s.id, 'set_up');
  end if;
  return true;
end $$;

-- Copies past keep_count (oldest first) and failed runs older than a week: their files go, the rows say deleted.
create or replace function _backups_to_prune(p_org uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare keep int;
begin
  perform set_config('k12.org', p_org::text, true);
  keep := coalesce((select keep_count from backup_settings where org_id = p_org), 8);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'path', path)) from (
    select id, path from district_backups where org_id = p_org and status = 'ready'
     order by finished_at desc offset keep) x), '[]'::jsonb);
end $$;
create or replace function _backup_pruned(p_org uuid, p_ids uuid[]) returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  perform set_config('k12.org', p_org::text, true);
  update district_backups set status = 'deleted' where org_id = p_org and id = any (p_ids) and status = 'ready';
  get diagnostics n = row_count;
  insert into backup_events (backup_id, action, detail) select id, 'deleted', 'Older than the copies kept' from unnest(p_ids) id;
  delete from district_backups where org_id = p_org and status = 'failed' and requested_at < now() - interval '7 days';
  return n;
end $$;

-- ------------------------------------------------------------------ notices
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.backup_review', 'core', 'Backup settings need a second look', true, '{inapp,email}',
   'Backups: {what}', 'Backups: {what}. Open Core › Backups to check it.', '#/core/backups'),
  ('core.backup_failed', 'core', 'A backup failed', true, '{inapp,email}',
   'A district backup failed', '{error}', '#/core/backups')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ the schedule: the database starts each run
-- Every hour the database asks the Edge Function to queue what is due and run what is queued. It sends the shared
-- secret (_kick_headers, 0146); the function refuses a run without it once KICK_SECRET is set.
do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    begin perform cron.unschedule('district-backups'); exception when others then null; end;
    perform cron.schedule('district-backups', '17 * * * *', $c$
      select net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/district-backup?do=run', body := '{}'::jsonb,
        headers := public._kick_headers(), timeout_milliseconds := 10000)$c$);
  end if;
exception when others then raise notice 'district-backups schedule not set: %', sqlerrm;
end $$;

-- ------------------------------------------------------------------ import kind backup_schedule
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''backup_schedule''' in d) = 0 then
    d := replace(d, $x$  when 'sign_in_rules' then$x$, $x$  when 'backup_schedule' then
    perform _ok(save_backup_settings(_cell(r,'schedule'), coalesce(nullif(_cell(r,'keep_count'), '')::int, 8),
                                     coalesce(nullif(_cell(r,'local_copy'), ''), 'download'),
                                     coalesce(nullif(_cell(r,'run_hour_utc'), '')::int, 8),
                                     nullif(_cell(r,'storage_endpoint'), ''), nullif(_cell(r,'storage_bucket'), ''),
                                     nullif(_cell(r,'storage_region'), ''), nullif(_cell(r,'storage_prefix'), '')));
    return 'Backup schedule saved';
  when 'sign_in_rules' then$x$);
    if position('when ''backup_schedule''' in d) = 0 then raise exception '_import_row did not take backup_schedule'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
('backup_schedule', 'Backup schedule', 'How often the district''s records are backed up, how many copies the server keeps, and where the district''s own copy goes. One row. Backup keys and a storage place''s access key are added on screen, and each needs a second person to approve it.', 'System Architect, CTO or Director of IT', '[{"name": "schedule", "required": true, "type": "off | daily | weekly", "help": "Weekly runs early Sunday morning.", "example": "weekly"}, {"name": "keep_count", "required": false, "type": "number 1 to 60", "help": "Copies kept on the server. Default 8.", "example": "8"}, {"name": "local_copy", "required": false, "type": "download | storage", "help": "download: a backup keeper downloads each copy. storage: sent to the district''s own S3-compatible storage.", "example": "download"}, {"name": "run_hour_utc", "required": false, "type": "number 0 to 23", "help": "Hour of the day in UTC. 8 is 2 or 3 am Central.", "example": "8"}, {"name": "storage_endpoint", "required": false, "type": "https address", "help": "For storage only, e.g. https://s3.us-east-1.amazonaws.com or the district NAS.", "example": ""}, {"name": "storage_bucket", "required": false, "type": "bucket name", "help": "For storage only.", "example": ""}, {"name": "storage_region", "required": false, "type": "region", "help": "For storage only. Default us-east-1.", "example": ""}, {"name": "storage_prefix", "required": false, "type": "folder", "help": "For storage only. Optional folder inside the bucket.", "example": "k12stack"}]'::jsonb, 50)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
revoke execute on function _backups_due(uuid), _backup_claim(uuid), _backup_chunk(uuid, uuid, int, bigint, int),
  _backup_finish(uuid, uuid, boolean, text, text, bigint, int, bigint, text[], text), _backup_storage_target(uuid),
  _backup_copied(uuid, uuid, boolean, text), _backups_to_prune(uuid), _backup_pruned(uuid, uuid[])
  from public, anon, authenticated;
grant execute on function _backups_due(uuid), _backup_claim(uuid), _backup_chunk(uuid, uuid, int, bigint, int),
  _backup_finish(uuid, uuid, boolean, text, text, bigint, int, bigint, text[], text), _backup_storage_target(uuid),
  _backup_copied(uuid, uuid, boolean, text), _backups_to_prune(uuid), _backup_pruned(uuid, uuid[])
  to service_role;
