-- District backups, part two: the district chooses where its copies go, and may choose more than one.
-- The founder, 2026-12-24: "K12 Stack needs back up options. ... let the district decide how they want to do the backups."
-- Builds on 0289 (weekly sealed district backups, the keys, the screens). Design: docs/design/backups-and-mfa.md › Part 3.
--
-- Every copy is the same sealed file the server already made: sealed to the district's own backup keys before it leaves
-- the server, so no destination ever holds a readable record. Rule R7's PII filter screens text sent to outside services;
-- a sealed backup sent to a place the district itself set up and a second person approved is R7's allow-listed path for
-- backups (docs/security.md › Backups), not a general way around it: the bytes are ciphertext and the destination is the
-- district's own.
--
-- The places (backup_destinations.kind):
--   backup_computer  a computer in the district fetches each new copy on a schedule and saves it to a folder: a USB
--                    drive, a network share or a NAS (scripts/district-backup-agent.ps1 for Windows, .sh for Mac and
--                    Linux). It signs in with a fetch key made here, shown once, kept only as its SHA-256.
--   s3               S3-compatible storage the district owns: Amazon S3, Backblaze B2, Wasabi, Cloudflare R2, or a NAS
--                    that speaks S3 (MinIO, TrueNAS, Synology, QNAP). Replaces 0289's single storage setting.
--   google_drive     the district's own Google Drive, in a folder the job makes (drive.file: it sees only its own files)
--   onedrive         the district's own OneDrive, in its app folder (Files.ReadWrite.AppFolder: it sees only that folder)
-- Someone may still download any copy by hand (0289), which covers a computer, a USB drive or a network folder too.
--
-- Two people, as for keys (0289): a new place, a changed place, a new access key, a new fetch key or a new Google or
-- Microsoft sign-in takes effect only when a second backup administrator approves it. Credentials stay on the server,
-- encrypted in the Edge Function (TOKEN_ENCRYPTION_KEY) before the database sees them, in tables nobody can read.

-- ------------------------------------------------------------------ tables
create table backup_destinations (
  id             uuid primary key default gen_random_uuid(),
  kind           text not null check (kind in ('backup_computer', 's3', 'google_drive', 'onedrive')),
  label          text not null check (length(trim(label)) between 2 and 80),
  settings       jsonb not null default '{}'::jsonb,           -- s3: endpoint, bucket, region, prefix. Others: nothing yet.
  keep_count     int not null default 8 check (keep_count between 1 and 400),
  enabled        boolean not null default true,
  proposed_by    uuid references people(id),
  proposed_at    timestamptz not null default now(),
  approved_by    uuid references people(id),
  approved_at    timestamptz,
  connected_by   uuid references people(id),                   -- google_drive, onedrive: who signed in for the district
  connected_at   timestamptz,
  last_copy_at   timestamptz,                                  -- the newest copy that arrived
  last_backup    uuid references district_backups(id) on delete set null,
  last_error     text,
  last_error_at  timestamptz,
  removed_by     uuid references people(id),
  removed_at     timestamptz,
  check (approved_by is null or approved_by is distinct from proposed_by)
);
select _org_table('backup_destinations');

-- Access keys, refresh tokens (encrypted) and fetch-key hashes. No read policy: server functions only.
create table backup_destination_secrets (
  destination_id uuid primary key references backup_destinations(id) on delete cascade,
  secret_enc     text check (secret_enc is null or secret_enc ~ '^v1:[A-Za-z0-9+/=]+:[A-Za-z0-9+/=]+$'),
  fetch_key_sha256 text check (fetch_key_sha256 is null or fetch_key_sha256 ~ '^[0-9a-f]{64}$'),
  saved_by       uuid references people(id),
  saved_at       timestamptz not null default now()
);
select _org_table('backup_destination_secrets');
create unique index backup_destination_fetch_key on backup_destination_secrets (fetch_key_sha256) where fetch_key_sha256 is not null;

-- One line per copy sent to a place (or fetched by a backup computer), kept as long as the backup row.
create table backup_copies (
  id             bigserial primary key,
  destination_id uuid not null references backup_destinations(id) on delete cascade,
  backup_id      uuid references district_backups(id) on delete set null,
  ok             boolean not null,
  bytes          bigint,
  error          text,
  at             timestamptz not null default now()
);
select _org_table('backup_copies');
create index on backup_copies (destination_id, at desc);

-- A Google or Microsoft sign-in in progress: the hash of its state and the PKCE verifier, encrypted. Fifteen minutes.
create table backup_oauth_states (
  state_sha256   text primary key check (state_sha256 ~ '^[0-9a-f]{64}$'),
  destination_id uuid not null references backup_destinations(id) on delete cascade,
  verifier_enc   text not null,
  person_id      uuid not null references people(id),
  created_at     timestamptz not null default now(),
  used_at        timestamptz
);
select _org_table('backup_oauth_states');
-- No read policies on these four tables: backup_overview() shows what may be shown.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0725: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- None of them goes in a backup (credentials, and the backup's own bookkeeping).
select pg_temp.swap('_backup_excluded()', $x$'backup_events',$x$,
  $x$'backup_events', 'backup_destinations', 'backup_destination_secrets', 'backup_copies', 'backup_oauth_states',$x$);

-- 0289's single storage place becomes the district's first S3 destination, with its approval and access key.
insert into backup_destinations (org_id, kind, label, settings, keep_count, proposed_by, proposed_at, approved_by, approved_at, enabled)
select s.org_id, 's3', 'District storage',
       jsonb_strip_nulls(jsonb_build_object('endpoint', s.storage_endpoint, 'bucket', s.storage_bucket, 'region', s.storage_region, 'prefix', s.storage_prefix)),
       s.keep_count, s.storage_proposed_by, s.saved_at, s.storage_approved_by, s.storage_approved_at, s.local_copy = 'storage'
  from backup_settings s where s.storage_endpoint is not null and s.storage_bucket is not null;
insert into backup_destination_secrets (org_id, destination_id, secret_enc, saved_by, saved_at)
select d.org_id, d.id, k.secret_enc, k.saved_by, k.saved_at
  from backup_destinations d join backup_storage_secrets k on k.org_id = d.org_id where d.kind = 's3';

-- ------------------------------------------------------------------ what a place looks like on screen
create or replace function _backup_dest_state(d backup_destinations) returns text
language sql stable security definer set search_path = public as $$
  select case
    when d.removed_at is not null then 'removed'
    when d.kind = 's3' and not exists (select 1 from backup_destination_secrets k where k.destination_id = d.id and k.secret_enc is not null) then 'needs_key'
    when d.kind = 'backup_computer' and not exists (select 1 from backup_destination_secrets k where k.destination_id = d.id and k.fetch_key_sha256 is not null) then 'needs_key'
    when d.kind in ('google_drive', 'onedrive') and d.connected_at is null then 'needs_sign_in'
    when d.approved_by is null then 'needs_approval'
    when not d.enabled then 'paused'
    when d.last_error_at is not null and d.last_error_at > coalesce(d.last_copy_at, '-infinity') then 'failing'
    when d.last_copy_at is not null then 'ok'
    else 'waiting'
  end
$$;

create or replace function _backup_dest_json(d backup_destinations, me uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', d.id, 'kind', d.kind, 'label', d.label, 'keep_count', d.keep_count, 'enabled', d.enabled,
    'state', _backup_dest_state(d),
    'automatic', d.kind <> 'backup_computer',
    'settings', case when d.kind = 's3' then d.settings else '{}'::jsonb end,
    'proposed_by', (select full_name from people where id = d.proposed_by), 'proposed_at', d.proposed_at,
    'approved_by', (select full_name from people where id = d.approved_by), 'approved_at', d.approved_at,
    'connected_by', (select full_name from people where id = d.connected_by), 'connected_at', d.connected_at,
    'last_copy_at', d.last_copy_at, 'last_error', d.last_error, 'last_error_at', d.last_error_at,
    'copies', coalesce((select jsonb_agg(jsonb_build_object('at', c.at, 'ok', c.ok, 'bytes', c.bytes, 'error', c.error) order by c.at desc)
                          from (select * from backup_copies c where c.destination_id = d.id order by c.at desc limit 10) c), '[]'::jsonb),
    'can_approve', d.approved_by is null and d.proposed_by is distinct from me and _backup_can(me, 'approve')
                   and _backup_dest_state(d) = 'needs_approval')
$$;

-- 0289's overview (keeping 0368's rule that a full copy is not listed as a backup), with the places, the newest good
-- backup, and what a backup leaves out.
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
      'keep_count', coalesce(s.keep_count, 8)),
    'last_good', (select max(finished_at) from district_backups where status = 'ready'),
    'destinations', coalesce((select jsonb_agg(_backup_dest_json(d, me) order by d.proposed_at)
                                from backup_destinations d where d.removed_at is null), '[]'::jsonb),
    'methods', jsonb_build_array(
      jsonb_build_object('kind', 'backup_computer', 'automatic', false,
        'label', 'A computer in the district, to a USB drive or network folder',
        'how', 'A small program on a district computer fetches each new copy and saves it to a USB drive, a network share or a NAS. It runs when that computer is on and the drive is plugged in; set it up once with the fetch key made here.'),
      jsonb_build_object('kind', 's3', 'automatic', true, 'label', 'S3-compatible storage the district owns',
        'how', 'Sent automatically after each backup: Amazon S3, Backblaze B2, Wasabi, Cloudflare R2, or a NAS that speaks S3.'),
      jsonb_build_object('kind', 'google_drive', 'automatic', true, 'label', 'The district''s Google Drive',
        'how', 'Sent automatically after each backup, to a folder K12 Stack makes. K12 Stack can see only the files it put there.'),
      jsonb_build_object('kind', 'onedrive', 'automatic', true, 'label', 'The district''s OneDrive',
        'how', 'Sent automatically after each backup, to the K12 Stack app folder. K12 Stack can see only that folder.'),
      jsonb_build_object('kind', 'download', 'automatic', false, 'label', 'Download by hand',
        'how', 'Someone who may download backups saves a copy to a computer, USB drive or network folder whenever they choose.')),
    'not_included', jsonb_build_array(
      'Passwords, authenticator apps and other sign-in secrets: people sign in again, and set up their second step again, after a restore.',
      'Device enrolments and saved keys (AI keys, connection tokens, PINs): enrol them again.',
      'Files kept outside the district''s own folder, such as job applicants'' uploads, and sealed bids before they are opened.',
      'Stored files when they come to more than 150 MB: the backup lists them and says so. Keep those on the district server, or ask for a full copy.',
      'The database design itself: a backup records its version, and opens into K12 Stack at that version or later.',
      'Fields sealed with the district''s encryption key stay sealed: keep that key with the backup private key.'),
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
          'copies_ok', (select count(*) from backup_copies c where c.backup_id = b.id and c.ok),
          'copies_failed', (select count(*) from backup_copies c where c.backup_id = b.id and not c.ok),
          'downloads', (select count(*) from backup_events e where e.backup_id = b.id and e.action = 'downloaded')) x
          from district_backups b left join people p on p.id = b.requested_by
         where b.status <> 'deleted' and b.kind <> 'copy' order by b.requested_at desc limit 30) y), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object('at', e.at, 'action', e.action, 'who', p.full_name, 'detail', e.detail)
                                         order by e.at desc)
        from (select * from backup_events order by at desc limit 40) e left join people p on p.id = e.person_id), '[]'::jsonb));
end $$;

-- 0289's own storage place is now a destination: saving one there is refused, with where to go instead.
select pg_temp.swap('save_backup_settings(text, int, text, int, text, text, text, text)',
  $x$  if p_local_copy not in ('download', 'storage') then$x$,
  $x$  if p_local_copy = 'storage' then
    return refuse('core.backup.configure', 'Storage places are now added under Where copies go, one or more for each district.');
  end if;
  if p_local_copy not in ('download', 'storage') then$x$);

-- ------------------------------------------------------------------ setting places up
create or replace function _backup_dest_guard(p_action text, p_what text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not _backup_can(me, p_what) then
    return refuse(p_action, case p_what when 'approve' then 'Only the System Architect, the Superintendent, the CTO and the Director of IT approve backup places.'
                                         else 'Only the System Architect, the CTO and the Director of IT set up where backups go.' end);
  end if;
  if not _mfa_fresh() then return refuse(p_action, 'Enter a code from your authenticator app again first.'); end if;
  return null;
end $$;

-- Add a place (p_id null) or change one. A changed place loses its approval, its key and its sign-in.
create or replace function save_backup_destination(p_id uuid, p_kind text, p_label text, p_settings jsonb default '{}'::jsonb,
                                                    p_keep_count int default 8)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); g jsonb; d backup_destinations; st jsonb := '{}'::jsonb; moved boolean := true;
        e text; b text; r text; px text;
begin
  g := _backup_dest_guard('core.backup.configure', 'set_up'); if g is not null then return g; end if;
  if p_kind not in ('backup_computer', 's3', 'google_drive', 'onedrive') then
    return refuse('core.backup.configure', 'Choose a backup computer, S3 storage, Google Drive or OneDrive.');
  end if;
  p_label := trim(coalesce(p_label, ''));
  if length(p_label) not between 2 and 80 then return refuse('core.backup.configure', 'Give the place a name of 2 to 80 characters.'); end if;
  if p_keep_count is null or p_keep_count not between 1 and 400 then return refuse('core.backup.configure', 'Keep between 1 and 400 copies there.'); end if;
  if p_kind = 's3' then
    e := nullif(lower(trim(p_settings ->> 'endpoint')), ''); b := nullif(lower(trim(p_settings ->> 'bucket')), '');
    r := nullif(lower(trim(p_settings ->> 'region')), ''); px := nullif(trim(both '/ ' from coalesce(p_settings ->> 'prefix', '')), '');
    if e is null or e !~ '^https://[a-z0-9.-]+(:[0-9]+)?/?$' then
      return refuse('core.backup.configure', 'The storage address starts with https:// and has no path, like https://s3.us-east-1.amazonaws.com.');
    end if;
    if b is null or b !~ '^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$' then return refuse('core.backup.configure', 'A bucket name is 3 to 63 lower-case letters, numbers, dots and dashes.'); end if;
    if r is not null and r !~ '^[a-z0-9-]{2,32}$' then return refuse('core.backup.configure', 'A region looks like us-east-1.'); end if;
    if px is not null and px !~ '^[A-Za-z0-9._/-]{0,100}$' then return refuse('core.backup.configure', 'A folder name uses letters, numbers, dots, dashes and slashes.'); end if;
    st := jsonb_strip_nulls(jsonb_build_object('endpoint', rtrim(e, '/'), 'bucket', b, 'region', r, 'prefix', px));
  end if;
  if p_id is null then
    if (select count(*) from backup_destinations where removed_at is null) >= 6 then
      return refuse('core.backup.configure', 'A district keeps at most six places. Remove one first.');
    end if;
    insert into backup_destinations (kind, label, settings, keep_count, proposed_by) values (p_kind, p_label, st, p_keep_count, me) returning * into d;
  else
    select * into d from backup_destinations where id = p_id and removed_at is null for update;
    if d.id is null then return refuse('core.backup.configure', 'That place is not there.', p_id::text); end if;
    if d.kind <> p_kind then return refuse('core.backup.configure', 'A place keeps its kind. Add a new place instead.'); end if;
    moved := d.settings is distinct from st;
    update backup_destinations set label = p_label, keep_count = p_keep_count, settings = st,
      proposed_by = case when moved then me else proposed_by end, proposed_at = case when moved then now() else proposed_at end,
      approved_by = case when moved then null else approved_by end, approved_at = case when moved then null else approved_at end,
      connected_by = case when moved then null else connected_by end, connected_at = case when moved then null else connected_at end
     where id = d.id returning * into d;
    if moved then delete from backup_destination_secrets where destination_id = d.id; end if;
  end if;
  perform _backup_log(null, case when p_id is null then 'place_added' else 'place_changed' end,
                      format('%s (%s); keep %s%s', d.label, d.kind, d.keep_count,
                             case when d.kind = 's3' then '; ' || (st ->> 'endpoint') || '/' || (st ->> 'bucket') else '' end));
  perform write_audit('core.backup.configure', 'Allowed', format('place %s %s (%s)', case when p_id is null then 'added' else 'changed' end, d.label, d.kind));
  return jsonb_build_object('allowed', true, 'id', d.id, 'state', _backup_dest_state(d), 'needs_approval', d.approved_by is null);
end $$;

-- Ask the other backup administrators to look, once a place is ready for approval.
create or replace function _backup_dest_review(d backup_destinations) returns void
language sql security definer set search_path = public as $$
  select notify(s.id, 'core.backup_review', jsonb_build_object('what', 'a new place for the district''s backup copies: ' || d.label))
    from people s where s.active and not s.demo and s.id is distinct from current_person_id() and s.id is distinct from d.proposed_by
     and _backup_can(s.id, 'approve') and _backup_dest_state(d) = 'needs_approval'
$$;

create or replace function approve_backup_destination(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); g jsonb; d backup_destinations;
begin
  g := _backup_dest_guard('core.backup.approve', 'approve'); if g is not null then return g; end if;
  select * into d from backup_destinations where id = p_id and removed_at is null for update;
  if d.id is null then return refuse('core.backup.approve', 'That place is not there.', p_id::text); end if;
  if _backup_dest_state(d) <> 'needs_approval' then
    return refuse('core.backup.approve', case _backup_dest_state(d)
      when 'needs_key' then 'Finish setting it up first: it has no access key or fetch key yet.'
      when 'needs_sign_in' then 'Finish setting it up first: nobody has signed in to it for the district yet.'
      else 'That place is not waiting for approval.' end);
  end if;
  if d.proposed_by = me then return refuse('core.backup.approve', 'A second person approves where backups go, not the one who set it up.'); end if;
  update backup_destinations set approved_by = me, approved_at = now() where id = d.id;
  perform _backup_log(null, 'place_approved', d.label || ' (' || d.kind || ')');
  perform write_audit('core.backup.approve', 'Allowed', 'place ' || d.label || ' (' || d.kind || ')');
  return jsonb_build_object('allowed', true);
end $$;

create or replace function set_backup_destination_enabled(p_id uuid, p_enabled boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare g jsonb; d backup_destinations;
begin
  g := _backup_dest_guard('core.backup.configure', 'set_up'); if g is not null then return g; end if;
  update backup_destinations set enabled = coalesce(p_enabled, false) where id = p_id and removed_at is null returning * into d;
  if d.id is null then return refuse('core.backup.configure', 'That place is not there.', p_id::text); end if;
  perform _backup_log(null, case when d.enabled then 'place_resumed' else 'place_paused' end, d.label);
  perform write_audit('core.backup.configure', 'Allowed', format('place %s %s', d.label, case when d.enabled then 'resumed' else 'paused' end));
  return jsonb_build_object('allowed', true, 'enabled', d.enabled);
end $$;

-- Remove a place: nothing more goes there, and its key or sign-in is deleted. Copies already there stay where they are.
create or replace function remove_backup_destination(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); g jsonb; d backup_destinations;
begin
  g := _backup_dest_guard('core.backup.configure', 'set_up'); if g is not null then return g; end if;
  update backup_destinations set removed_at = now(), removed_by = me, enabled = false where id = p_id and removed_at is null returning * into d;
  if d.id is null then return refuse('core.backup.configure', 'That place is not there.', p_id::text); end if;
  delete from backup_destination_secrets where destination_id = d.id;
  delete from backup_oauth_states where destination_id = d.id;
  perform _backup_log(null, 'place_removed', d.label || ' (' || d.kind || ')');
  perform write_audit('core.backup.configure', 'Allowed', 'place removed ' || d.label);
  return jsonb_build_object('allowed', true, 'note', 'Copies already in that place stay there. Delete them there if you no longer want them.');
end $$;

-- An S3 place's access key, encrypted by the Edge Function before it gets here. A new key needs a second person again.
create or replace function backup_destination_secret_save(p_id uuid, p_secret_enc text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); g jsonb; d backup_destinations;
begin
  g := _backup_dest_guard('core.backup.configure', 'set_up'); if g is not null then return g; end if;
  if coalesce(p_secret_enc, '') !~ '^v1:[A-Za-z0-9+/=]+:[A-Za-z0-9+/=]+$' then return refuse('core.backup.configure', 'The access key could not be saved.'); end if;
  select * into d from backup_destinations where id = p_id and removed_at is null and kind = 's3' for update;
  if d.id is null then return refuse('core.backup.configure', 'Only an S3 storage place takes an access key.', p_id::text); end if;
  insert into backup_destination_secrets (destination_id, secret_enc, saved_by) values (d.id, p_secret_enc, me)
    on conflict (destination_id) do update set secret_enc = excluded.secret_enc, saved_by = me, saved_at = now();
  update backup_destinations set approved_by = null, approved_at = null, proposed_by = me, proposed_at = now() where id = d.id returning * into d;
  perform _backup_log(null, 'place_key', 'Access key saved for ' || d.label);
  perform write_audit('core.backup.configure', 'Allowed', 'access key saved for place ' || d.label);
  perform _backup_dest_review(d);
  return jsonb_build_object('allowed', true, 'needs_approval', true);
end $$;

-- A new fetch key for a backup computer, shown once: k12bf1.<district>.<place>.<64 hex>. Only its SHA-256 is kept.
-- A new key replaces the old one (the old computer stops) and needs a second person again.
create or replace function new_backup_fetch_key(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); g jsonb; d backup_destinations; k text;
begin
  g := _backup_dest_guard('core.backup.configure', 'set_up'); if g is not null then return g; end if;
  select * into d from backup_destinations where id = p_id and removed_at is null and kind = 'backup_computer' for update;
  if d.id is null then return refuse('core.backup.configure', 'Only a backup computer takes a fetch key.', p_id::text); end if;
  k := 'k12bf1.' || d.org_id::text || '.' || d.id::text || '.' || encode(extensions.gen_random_bytes(32), 'hex');
  insert into backup_destination_secrets (destination_id, fetch_key_sha256, saved_by) values (d.id, encode(sha256(convert_to(k, 'UTF8')), 'hex'), me)
    on conflict (destination_id) do update set fetch_key_sha256 = excluded.fetch_key_sha256, saved_by = me, saved_at = now();
  update backup_destinations set approved_by = null, approved_at = null, proposed_by = me, proposed_at = now() where id = d.id returning * into d;
  perform _backup_log(null, 'place_key', 'New fetch key for ' || d.label);
  perform write_audit('core.backup.configure', 'Allowed', 'fetch key made for place ' || d.label);
  perform _backup_dest_review(d);
  return jsonb_build_object('allowed', true, 'fetch_key', k, 'needs_approval', true,
    'note', 'Copy it now: it is shown only this once. Paste it into the backup program on the district computer.');
end $$;

-- A Google or Microsoft sign-in starts here, as the person, through the Edge Function (which made the state and the
-- PKCE verifier and keeps neither). It finishes in _backup_oauth_finish when the browser comes back.
create or replace function backup_oauth_begin(p_id uuid, p_state_sha256 text, p_verifier_enc text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); g jsonb; d backup_destinations;
begin
  g := _backup_dest_guard('core.backup.configure', 'set_up'); if g is not null then return g; end if;
  select * into d from backup_destinations where id = p_id and removed_at is null and kind in ('google_drive', 'onedrive');
  if d.id is null then return refuse('core.backup.configure', 'Only a Google Drive or OneDrive place signs in.', p_id::text); end if;
  if coalesce(p_state_sha256, '') !~ '^[0-9a-f]{64}$' or coalesce(p_verifier_enc, '') !~ '^v1:[A-Za-z0-9+/=]+:[A-Za-z0-9+/=]+$' then
    return refuse('core.backup.configure', 'The sign-in could not be started.');
  end if;
  delete from backup_oauth_states where created_at < now() - interval '1 day';
  insert into backup_oauth_states (state_sha256, destination_id, verifier_enc, person_id) values (p_state_sha256, d.id, p_verifier_enc, me);
  perform _backup_log(null, 'place_sign_in_started', d.label);
  return jsonb_build_object('allowed', true, 'kind', d.kind, 'org', d.org_id);
end $$;

-- ------------------------------------------------------------------ the Edge Function's side (service key only)
-- The browser came back from Google or Microsoft: the state, once, within fifteen minutes.
create or replace function _backup_oauth_finish(p_org uuid, p_state_sha256 text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare st backup_oauth_states; d backup_destinations;
begin
  perform set_config('k12.org', p_org::text, true);
  update backup_oauth_states set used_at = now()
   where state_sha256 = p_state_sha256 and org_id = p_org and used_at is null and created_at > now() - interval '15 minutes'
  returning * into st;
  if st.state_sha256 is null then return null; end if;
  select * into d from backup_destinations where id = st.destination_id and org_id = p_org and removed_at is null;
  if d.id is null then return null; end if;
  return jsonb_build_object('destination', d.id, 'kind', d.kind, 'verifier_enc', st.verifier_enc, 'person', st.person_id);
end $$;

-- Save the district's new sign-in (the refresh token, encrypted). A new sign-in needs a second person again.
create or replace function _backup_destination_connected(p_org uuid, p_dest uuid, p_secret_enc text, p_person uuid) returns boolean
language plpgsql security definer set search_path = public as $$
declare d backup_destinations;
begin
  perform set_config('k12.org', p_org::text, true);
  if coalesce(p_secret_enc, '') !~ '^v1:[A-Za-z0-9+/=]+:[A-Za-z0-9+/=]+$' then return false; end if;
  update backup_destinations set connected_by = p_person, connected_at = now(), proposed_by = p_person, proposed_at = now(),
         approved_by = null, approved_at = null, last_error = null, last_error_at = null
   where id = p_dest and org_id = p_org and removed_at is null and kind in ('google_drive', 'onedrive') returning * into d;
  if d.id is null then return false; end if;
  insert into backup_destination_secrets (destination_id, secret_enc, saved_by) values (d.id, p_secret_enc, p_person)
    on conflict (destination_id) do update set secret_enc = excluded.secret_enc, saved_by = p_person, saved_at = now();
  insert into backup_events (person_id, action, detail) values (p_person, 'place_signed_in', d.label || ' (' || d.kind || ')');
  perform notify(s.id, 'core.backup_review', jsonb_build_object('what', 'a new place for the district''s backup copies: ' || d.label))
    from people s where s.active and not s.demo and s.id <> p_person and _backup_can(s.id, 'approve');
  return true;
end $$;

-- The places a finished backup is sent to now: approved, on, and ready. A backup computer fetches; it is not listed.
create or replace function _backup_destinations_due(p_org uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  return coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'kind', d.kind, 'settings', d.settings, 'keep_count', d.keep_count,
                                                       'secret_enc', k.secret_enc) order by d.proposed_at)
    from backup_destinations d join backup_destination_secrets k on k.destination_id = d.id
   where d.org_id = p_org and d.removed_at is null and d.enabled and d.approved_by is not null
     and d.kind in ('s3', 'google_drive', 'onedrive') and k.secret_enc is not null
     and (d.kind = 's3' or d.connected_at is not null)), '[]'::jsonb);
end $$;

-- How a copy to one place went. p_new_secret_enc: Microsoft hands back a new sign-in each time; keep it.
create or replace function _backup_destination_result(p_org uuid, p_dest uuid, p_backup uuid, p_ok boolean, p_bytes bigint default null,
                                                      p_error text default null, p_new_secret_enc text default null) returns boolean
language plpgsql security definer set search_path = public as $$
declare d backup_destinations;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into d from backup_destinations where id = p_dest and org_id = p_org;
  if d.id is null then return false; end if;
  if not exists (select 1 from district_backups where id = p_backup and org_id = p_org) then return false; end if;
  insert into backup_copies (destination_id, backup_id, ok, bytes, error) values (d.id, p_backup, p_ok, p_bytes, left(p_error, 300));
  if p_ok then
    update backup_destinations set last_copy_at = now(), last_backup = p_backup where id = d.id;
    update district_backups set copied_at = now(), copy_error = null where id = p_backup and org_id = p_org;
  else
    update backup_destinations set last_error = left(p_error, 300), last_error_at = now() where id = d.id;
    update district_backups set copy_error = left(d.label || ': ' || coalesce(p_error, ''), 300) where id = p_backup and org_id = p_org;
    perform notify(s.id, 'core.backup_failed', jsonb_build_object('error', 'The copy to ' || d.label || ' failed: ' || left(coalesce(p_error, ''), 150)))
      from people s where s.active and not s.demo and _backup_can(s.id, 'set_up');
  end if;
  if p_new_secret_enc ~ '^v1:[A-Za-z0-9+/=]+:[A-Za-z0-9+/=]+$' then
    update backup_destination_secrets set secret_enc = p_new_secret_enc, saved_at = now() where destination_id = d.id;
  end if;
  insert into backup_events (backup_id, action, detail) values (p_backup, case when p_ok then 'copied' else 'copy_failed' end,
    left(d.label || case when p_ok then '' else ': ' || coalesce(p_error, '') end, 300));
  return true;
end $$;

-- A backup computer asks for the newest copy it doesn't have yet. The district and place come from its fetch key, and
-- the key must match the one kept for that place in that district.
create or replace function _backup_fetch_next(p_org uuid, p_dest uuid, p_key_sha256 text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d backup_destinations; b district_backups;
begin
  perform set_config('k12.org', p_org::text, true);
  select dd.* into d from backup_destinations dd join backup_destination_secrets k on k.destination_id = dd.id
   where dd.id = p_dest and dd.org_id = p_org and dd.kind = 'backup_computer' and dd.removed_at is null
     and k.fetch_key_sha256 = p_key_sha256;
  if d.id is null then return jsonb_build_object('allowed', false, 'reason', 'This fetch key is not in use. Make a new one in Core › Backups.'); end if;
  if d.approved_by is null then return jsonb_build_object('allowed', false, 'reason', 'This backup computer is waiting for a second person to approve it in Core › Backups.'); end if;
  if not d.enabled then return jsonb_build_object('allowed', false, 'reason', 'This backup computer is paused in Core › Backups.'); end if;
  select * into b from district_backups x where x.org_id = p_org and x.status = 'ready' and x.kind <> 'copy' and x.path is not null
     and not exists (select 1 from backup_copies c where c.destination_id = d.id and c.backup_id = x.id and c.ok)
   order by x.finished_at desc limit 1;
  if b.id is null then return jsonb_build_object('allowed', true, 'backup', null, 'keep_count', d.keep_count); end if;
  return jsonb_build_object('allowed', true, 'backup', b.id, 'path', b.path, 'sha256', b.sha256, 'bytes', b.bytes, 'keep_count', d.keep_count,
    'name', 'k12stack-backup-' || to_char(b.finished_at, 'YYYYMMDD-HH24MI') || '-' || left(b.id::text, 8) || '.k12b');   -- the district's own time, as placeName in backup.js
end $$;

create or replace function _backup_fetch_done(p_org uuid, p_dest uuid, p_key_sha256 text, p_backup uuid, p_ok boolean, p_error text default null)
returns boolean language plpgsql security definer set search_path = public as $$
declare b district_backups;
begin
  perform set_config('k12.org', p_org::text, true);
  if not exists (select 1 from backup_destinations dd join backup_destination_secrets k on k.destination_id = dd.id
                  where dd.id = p_dest and dd.org_id = p_org and dd.kind = 'backup_computer' and dd.removed_at is null
                    and k.fetch_key_sha256 = p_key_sha256) then return false; end if;
  select * into b from district_backups where id = p_backup and org_id = p_org and status = 'ready';
  if b.id is null then return false; end if;
  return _backup_destination_result(p_org, p_dest, p_backup, p_ok, case when p_ok then b.bytes end, p_error);
end $$;

-- A backup computer's download counts as a download in the log, like a person's.
create or replace function _backup_fetch_log(p_org uuid, p_dest uuid, p_backup uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  insert into backup_events (backup_id, action, detail)
  select p_backup, 'downloaded', 'Fetched by the backup computer ' || d.label from backup_destinations d where d.id = p_dest and d.org_id = p_org;
end $$;

select _hand_functions_to_app();
revoke execute on function _backup_oauth_finish(uuid, text), _backup_destination_connected(uuid, uuid, text, uuid),
  _backup_destinations_due(uuid), _backup_destination_result(uuid, uuid, uuid, boolean, bigint, text, text),
  _backup_fetch_next(uuid, uuid, text), _backup_fetch_done(uuid, uuid, text, uuid, boolean, text), _backup_fetch_log(uuid, uuid, uuid),
  _backup_dest_state(backup_destinations), _backup_dest_json(backup_destinations, uuid), _backup_dest_guard(text, text),
  _backup_dest_review(backup_destinations)
  from public, anon, authenticated;
grant execute on function _backup_oauth_finish(uuid, text), _backup_destination_connected(uuid, uuid, text, uuid),
  _backup_destinations_due(uuid), _backup_destination_result(uuid, uuid, uuid, boolean, bigint, text, text),
  _backup_fetch_next(uuid, uuid, text), _backup_fetch_done(uuid, uuid, text, uuid, boolean, text), _backup_fetch_log(uuid, uuid, uuid)
  to service_role;
grant execute on function save_backup_destination(uuid, text, text, jsonb, int), approve_backup_destination(uuid),
  set_backup_destination_enabled(uuid, boolean), remove_backup_destination(uuid), backup_destination_secret_save(uuid, text),
  new_backup_fetch_key(uuid), backup_oauth_begin(uuid, text, text), backup_overview() to authenticated;

-- 0289's single storage place: its two functions now do nothing useful (copies follow the places above), so a browser
-- can no longer call them. The tables stay, holding what was there, until a later clean-up.
revoke execute on function approve_backup_storage(), backup_storage_secret_save(text) from public, anon, authenticated;

-- The backup schedule import keeps the schedule and the server's copies; places are set up on screen, each approved by
-- a second person (an import row asking for storage is refused with that reason).
update import_kinds set
  description = 'How often the district''s records are backed up and how many copies the server keeps. One row. Backup keys and where copies go (a backup computer, S3 storage, Google Drive or OneDrive) are set up on screen, and each needs a second person to approve it.',
  columns = '[{"name": "schedule", "required": true, "type": "off | daily | weekly", "help": "Weekly runs early Sunday morning.", "example": "weekly"}, {"name": "keep_count", "required": false, "type": "number 1 to 60", "help": "Copies kept on the server. Default 8.", "example": "8"}, {"name": "local_copy", "required": false, "type": "download", "help": "Leave empty or download. Places for copies are added on screen.", "example": "download"}, {"name": "run_hour_utc", "required": false, "type": "number 0 to 23", "help": "Hour of the day in UTC. 8 is 2 or 3 am Central.", "example": "8"}]'::jsonb
 where kind = 'backup_schedule';
