-- 0201 Visit files and voice notes (Elevate), and a person's own AI key (Core). Owner decisions, 2026-12-10:
-- "Attachments and voice notes on visits are needed... we need to be able to store these as well" and "if an
-- individual has an API key they can use it to enable the AI tools".
--
-- A person's own AI key (Core, any module may use it)
--   * ai_personal_keys holds one key per person: the provider (anthropic, or openai for any server that speaks the
--     chat-completions shape), the model, and the key itself, encrypted with the district's encryption key (the one
--     Student Records uses: the vault secret k12_sis_key, or the k12.sis_key setting on a district's own server).
--   * The browser never reads a key back: ai_my_key_status() shows the provider, the model and the last four
--     characters. ai_my_key() returns the key to its owner only, for the drafting services, which run as that person.
--     Every set, removal and use is in the audit log.
--   * A district can turn personal keys off (setting ai_personal_keys, owned by the CFO with the other AI settings).
--     The default is "allowed".
--   * When someone drafts with their own key, the district's own model settings (elevate_ai_visits, ai_check) are not
--     what decides: the person chose the provider. Each suggestion still names the model that made it, and the
--     observer still accepts or declines it. Elevate's prompts still forbid ratings and student names, and the
--     database still drops anything that does not fit.
--     Legal note, not legal advice: appraisal documents are confidential under Educ. Code 21.355, and sending visit
--     notes to a provider under a personal agreement is a reading no attorney has reviewed (decision P4).
--
-- Visit files and voice notes (Elevate)
--   * A private bucket, elevate-visit-files, one folder per district and per visit: <org>/<visit>/<sha256>.<ext>.
--     Who may read a file is who may read the visit (its observer; once shared, its employee and the appraiser or
--     campus lead). Only the observer adds a file, while the visit is not set aside, and removes one only while the
--     visit is a draft. The appraisal office's tracking view (0200) never shows them.
--   * A voice note may carry a transcript: typed by the observer, or drafted by a model through the observer's own
--     OpenAI key (elevate-assist, /transcribe). A drafted transcript says which model made it.
--   * Records: a file attached to a visit that is part of an appraisal is what the appraiser recorded during visits
--     (SD3575-05c, VERIFIED in the records knowledge base); on a coaching visit it follows the default rules for an
--     unscheduled record, as the visit does (0198). Legal holds block deleting one.

-- ------------------------------------------------------------------ a person's own AI key
create table ai_personal_keys (
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  person uuid not null references people(id),
  provider text not null check (provider in ('anthropic', 'openai')),
  model text not null check (length(trim(model)) between 2 and 120),
  base_url text check (base_url is null or base_url ~ '^https://[^\s]+$'),
  key_cipher bytea not null, last4 text not null,
  set_at timestamptz not null default now(), used_at timestamptz,
  primary key (org_id, person)
);
select _org_table('ai_personal_keys');
revoke all on ai_personal_keys from public, anon, authenticated;

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'ai_personal_keys', '"allowed"'::jsonb,
  'A district choice. "allowed": a person may save their own AI key and use it for drafting help on their own work; every suggestion names the model that made it. "off": only models the district connects are used.',
  'AI', 'May people use their own AI key for drafting help (allowed or off)', 'text', 'cfo' from organizations o
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'ai_personal_keys');

create or replace function _ai_personal_on() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(_setting('ai_personal_keys') #>> '{}', 'allowed') <> 'off'
$$;
create or replace function _ai_audit(p_action text, p_detail text) returns void language sql security definer set search_path = public as $$
  insert into audit_log (actor, action, outcome, detail) values (current_person_id(), p_action, 'Allowed', p_detail)
$$;
revoke all on function _ai_personal_on(), _ai_audit(text, text) from public, anon, authenticated;

create or replace function ai_my_key_status() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'district_allows', _ai_personal_on(),
    'has_key', k.person is not null, 'provider', k.provider, 'model', k.model, 'base_url', k.base_url, 'last4', k.last4, 'set_at', k.set_at, 'used_at', k.used_at,
    'transcribes', k.provider = 'openai',
    'says', 'Your own key is stored encrypted and is never shown again. It is used only when you ask for drafting help, and each suggestion names the model that made it.')
    from (select 1) one left join ai_personal_keys k on k.person = current_person_id()
   where current_person_id() is not null
$$;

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
  values (me, p_provider, left(trim(p_model), 120), u, pgp_sym_encrypt(k, _sis_key()), right(k, 4))
  on conflict (org_id, person) do update set provider = excluded.provider, model = excluded.model, base_url = excluded.base_url,
    key_cipher = excluded.key_cipher, last4 = excluded.last4, set_at = now(), used_at = null;
  perform _ai_audit('ai.personal_key.set', format('%s, %s, ending %s', p_provider, left(trim(p_model), 120), right(k, 4)));
  return ai_my_key_status();
exception when raise_exception then
  if sqlerrm = 'sis_key_missing' then return refuse('ai.personal_key', 'The district''s encryption key is not set up, so no key can be stored. The System Architect sets it (vault secret k12_sis_key).'); end if;
  raise;
end $$;

create or replace function ai_my_key_remove() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if exists (select 1 from ai_personal_keys where person = current_person_id()) then
    delete from ai_personal_keys where person = current_person_id();
    perform _ai_audit('ai.personal_key.removed', 'Removed by its owner.');
  end if;
  return ai_my_key_status();
end $$;

-- For the drafting services, which run as the signed-in person: their own key, or nothing.
create or replace function ai_my_key() returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare k ai_personal_keys; plain text;
begin
  select * into k from ai_personal_keys where person = current_person_id();
  if k.person is null or not _ai_personal_on() then return null; end if;
  begin plain := pgp_sym_decrypt(k.key_cipher, _sis_key()); exception when others then return null; end;
  update ai_personal_keys set used_at = now() where person = k.person;
  perform _ai_audit('ai.personal_key.used', format('%s, %s', k.provider, k.model));
  return jsonb_build_object('provider', k.provider, 'model', k.model, 'base_url', k.base_url, 'key', plain);
end $$;
grant execute on function ai_my_key_status(), ai_my_key_save(text, text, text, text), ai_my_key_remove(), ai_my_key() to authenticated;
revoke execute on function ai_my_key_status(), ai_my_key_save(text, text, text, text), ai_my_key_remove(), ai_my_key() from public, anon;

-- ------------------------------------------------------------------ Elevate drafting with a personal key
drop function if exists elevate_assist_input(uuid, text, text, text);
create or replace function elevate_assist_input(p_observation uuid, p_kind text, p_vendor text, p_model text, p_personal boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); o elv_observations := _elv_my_draft(p_observation); chk jsonb; fb elv_feedback; own boolean;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if o.id is null then return refuse('elevate.appraise', 'Help is offered on your own visit while it is a draft.'); end if;
  if p_kind not in ('Dimensions', 'Organize notes', 'Feedback draft') then return refuse('elevate.appraise', 'Ask for dimensions, organized notes or a first draft of the feedback.'); end if;
  if nullif(trim(coalesce(p_vendor, '')), '') is null or nullif(trim(coalesce(p_model, '')), '') is null then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'No model is connected. You can add your own AI key.'); end if;
  own := coalesce(p_personal, false) and _ai_personal_on() and exists (select 1 from ai_personal_keys k where k.person = current_person_id() and k.model = p_model);
  if not own then
    if coalesce(_setting('elevate_ai_visits') #>> '{}', 'never') <> 'policy' then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'The district''s setting keeps visit notes from its own models. You can add your own AI key.'); end if;
    chk := ai_check(p_vendor, p_model, 'drafting', 'suggest', array['personnel_records', 'student_pii']);
    if not (chk ->> 'allowed')::boolean then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'District AI policy does not allow it: ' || (select string_agg(x, ' ') from jsonb_array_elements_text(chk -> 'reasons') x)); end if;
  end if;
  select * into fb from elv_feedback where observation = o.id;
  return jsonb_build_object('allowed', true, 'use', 'model', 'own_key', own, 'input', jsonb_build_object('kind', p_kind, 'visit_kind', o.kind, 'observed', left(coalesce(fb.observed, ''), 4000),
    'evidence', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'body', left(x.body, 600))), '[]') from elv_evidence x where x.observation = o.id and not x.superseded),
    'transcripts', (select coalesce(jsonb_agg(left(f.transcript, 4000) order by f.added_at), '[]') from elv_visit_files f where f.observation = o.id and f.transcript is not null),
    'dimensions', (select coalesce(jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name) order by i.sort, i.code), '[]') from elv_framework_items i where i.framework = o.framework and i.kind = 'dimension')));
end $$;

-- ------------------------------------------------------------------ visit files and voice notes
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('elevate-visit-files', 'elevate-visit-files', false, 26214400,
  array['application/pdf', 'image/png', 'image/jpeg', 'image/heic', 'image/webp',
        'audio/webm', 'audio/ogg', 'audio/mp4', 'audio/mpeg', 'audio/wav', 'audio/x-m4a', 'audio/aac'])
on conflict (id) do nothing;

create table elv_visit_files (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  observation uuid not null references elv_observations(id),
  kind text not null check (kind in ('Attachment', 'Voice note')),
  name text not null check (length(trim(name)) between 1 and 200),
  path text not null, sha256 text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  mime text not null, bytes bigint not null check (bytes between 1 and 26214400),
  seconds int check (seconds between 1 and 7200),
  transcript text check (transcript is null or length(transcript) <= 20000),
  transcript_by text check (transcript_by in ('observer', 'model')), transcript_model text, transcript_at timestamptz,
  added_by uuid not null references people(id), added_at timestamptz not null default now(),
  sample boolean not null default false,
  check (kind = 'Voice note' or transcript is null),
  unique (org_id, path)
);
select _org_table('elv_visit_files');
select _legal_hold_guard_on('elv_visit_files');
create index on elv_visit_files (observation);
revoke select on elv_visit_files from authenticated;

create or replace function _elv_file_mime_ok(p_kind text, p_mime text) returns boolean language sql immutable set search_path = public as $$
  select case p_kind when 'Voice note' then split_part(lower(p_mime), ';', 1) in ('audio/webm', 'audio/ogg', 'audio/mp4', 'audio/mpeg', 'audio/wav', 'audio/x-m4a', 'audio/aac')
                     when 'Attachment' then lower(p_mime) in ('application/pdf', 'image/png', 'image/jpeg', 'image/heic', 'image/webp') else false end
$$;
-- The visit a storage path names, if the caller may read it (p_write false) or change it (p_write true).
-- Reading follows elevate_observation; writing is the observer's, on a visit not set aside.
create or replace function elevate_file_access(p_name text, p_write boolean) returns boolean language plpgsql stable security definer set search_path = public as $$
declare parts text[] := string_to_array(coalesce(p_name, ''), '/'); o elv_observations;
begin
  if array_length(parts, 1) <> 3 or parts[1] <> current_org()::text or parts[2] !~ '^[0-9a-f-]{36}$' then return false; end if;
  select * into o from elv_observations where id = parts[2]::uuid;
  if o.id is null or current_person_id() is null then return false; end if;
  if p_write then return coalesce(o.observer = current_person_id() and o.status <> 'Discarded', false); end if;
  return coalesce(o.observer = current_person_id() or (o.status = 'Shared' and (o.employee = current_person_id() or _elv_role(o.evaluation) in ('appraiser', 'lead'))), false);
end $$;
create or replace function elevate_file_removable(p_name text) returns boolean language sql stable security definer set search_path = public as $$
  select elevate_file_access(p_name, true)
     and exists (select 1 from elv_visit_files f join elv_observations o on o.id = f.observation where f.path = p_name and o.status = 'Draft')
$$;
grant execute on function elevate_file_access(text, boolean), elevate_file_removable(text) to authenticated;
revoke execute on function elevate_file_access(text, boolean), elevate_file_removable(text) from public, anon;

drop policy if exists elevate_visit_files_insert on storage.objects;
drop policy if exists elevate_visit_files_read on storage.objects;
drop policy if exists elevate_visit_files_delete on storage.objects;
create policy elevate_visit_files_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'elevate-visit-files' and (select public.elevate_file_access(name, true)));
create policy elevate_visit_files_read on storage.objects for select to authenticated
  using (bucket_id = 'elevate-visit-files' and (select public.elevate_file_access(name, false)));
-- Removing the bytes: the observer, while the visit is a draft and the file is still listed.
create policy elevate_visit_files_delete on storage.objects for delete to authenticated
  using (bucket_id = 'elevate-visit-files' and (select public.elevate_file_removable(name)));

-- Where the browser puts a file for this visit. The server names the place; the browser never chooses the district.
create or replace function elevate_visit_file_path(p_observation uuid, p_sha256 text, p_ext text default null) returns text language sql stable security definer set search_path = public as $$
  select current_org()::text || '/' || p_observation::text || '/' || lower(p_sha256) || coalesce('.' || nullif(lower(regexp_replace(left(coalesce(p_ext, ''), 5), '[^A-Za-z0-9]', '', 'g')), ''), '')
   where lower(coalesce(p_sha256, '')) ~ '^[0-9a-f]{64}$'
     and exists (select 1 from elv_observations o where o.id = p_observation and o.observer = current_person_id() and o.status <> 'Discarded')
$$;

create or replace function elevate_visit_file_add(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); o elv_observations; k text := p_fields ->> 'kind'; sha text := lower(p_fields ->> 'sha256'); p text := p_fields ->> 'path'; new_id uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from elv_observations where elv_observations.id = (p_fields ->> 'observation')::uuid and observer = current_person_id() and status <> 'Discarded';
  if o.id is null then return refuse('elevate.appraise', 'Files are added by the visit''s observer, to a visit that was not set aside.'); end if;
  if k not in ('Attachment', 'Voice note') then return refuse('elevate.appraise', 'Add an attachment or a voice note.'); end if;
  if not _elv_file_mime_ok(k, p_fields ->> 'mime') then
    return refuse('elevate.appraise', case k when 'Voice note' then 'A voice note is a recording (WebM, Ogg, MP4, MP3, WAV, M4A or AAC).' else 'Attach a PDF or a photo (PNG, JPEG, HEIC or WebP).' end);
  end if;
  if sha !~ '^[0-9a-f]{64}$' or p is null or p !~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f]{64}(\.[a-z0-9]{1,5})?$' or split_part(p, '.', 1) <> current_org()::text || '/' || o.id::text || '/' || sha then
    return refuse('elevate.appraise', 'The file was not stored where this visit keeps its files.');
  end if;
  if exists (select 1 from elv_visit_files f where f.path = p) then return a || jsonb_build_object('id', (select f.id from elv_visit_files f where f.path = p), 'already', true); end if;
  insert into elv_visit_files (observation, kind, name, path, sha256, mime, bytes, seconds, added_by)
  values (o.id, k, left(coalesce(nullif(trim(p_fields ->> 'name'), ''), k), 200), p, sha, left(p_fields ->> 'mime', 80), (p_fields ->> 'bytes')::bigint,
          nullif(p_fields ->> 'seconds', '')::numeric::int, current_person_id())
  returning elv_visit_files.id into new_id;
  if o.evaluation is not null then perform _elv_log(o.evaluation, 'visit.file', format('%s added to a visit', k)); end if;
  return a || jsonb_build_object('id', new_id);
end $$;

create or replace function elevate_visit_file_remove(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); f elv_visit_files;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select f0.* into f from elv_visit_files f0 join elv_observations o on o.id = f0.observation where f0.id = p_id and o.observer = current_person_id() and o.status = 'Draft';
  if f.id is null then return refuse('elevate.appraise', 'A file is removed by the observer while the visit is a draft. A shared visit keeps its files.'); end if;
  begin
    delete from elv_visit_files where id = f.id;
  exception when others then
    if sqlerrm like '%legal_hold%' then return refuse('elevate.appraise', 'A legal hold covers this record, so it cannot be removed.'); end if;
    raise;
  end;
  return a || jsonb_build_object('removed', f.id, 'path', f.path);
end $$;

create or replace function elevate_visit_file_transcript(p_id uuid, p_text text, p_by text default 'observer', p_model text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); f elv_visit_files;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select f0.* into f from elv_visit_files f0 join elv_observations o on o.id = f0.observation where f0.id = p_id and o.observer = current_person_id() and o.status <> 'Discarded';
  if f.id is null then return refuse('elevate.appraise', 'The transcript is the observer''s.'); end if;
  if f.kind <> 'Voice note' then return refuse('elevate.appraise', 'Only a voice note has a transcript.'); end if;
  if coalesce(p_by, 'observer') not in ('observer', 'model') or (p_by = 'model' and nullif(trim(coalesce(p_model, '')), '') is null) then return refuse('elevate.appraise', 'Say who wrote the transcript.'); end if;
  update elv_visit_files set transcript = nullif(left(trim(coalesce(p_text, '')), 20000), ''), transcript_by = case when nullif(trim(coalesce(p_text, '')), '') is null then null else coalesce(p_by, 'observer') end,
         transcript_model = case when p_by = 'model' then left(p_model, 120) end, transcript_at = now()
   where id = f.id;
  return a || jsonb_build_object('id', f.id);
end $$;

-- For the drafting service: the observer's own voice note, and where its bytes are.
create or replace function elevate_transcribe_input(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); f elv_visit_files;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select f0.* into f from elv_visit_files f0 join elv_observations o on o.id = f0.observation where f0.id = p_id and o.observer = current_person_id() and o.status <> 'Discarded';
  if f.id is null or f.kind <> 'Voice note' then return refuse('elevate.appraise', 'Transcripts are drafted for the observer''s own voice notes.'); end if;
  return a || jsonb_build_object('path', f.path, 'mime', f.mime, 'name', f.name);
end $$;

-- What a reader of the visit sees of its files.
create or replace function _elv_visit_files_json(p_observation uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'kind', f.kind, 'name', f.name, 'path', f.path, 'mime', f.mime, 'bytes', f.bytes, 'seconds', f.seconds,
      'transcript', f.transcript, 'transcript_by', f.transcript_by, 'transcript_model', f.transcript_model, 'added_at', f.added_at) order by f.added_at), '[]')
    from elv_visit_files f where f.observation = p_observation
$$;
revoke all on function _elv_visit_files_json(uuid), _elv_file_mime_ok(text, text) from public, anon, authenticated;

create or replace function pg_temp._elv_patch(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn);
begin
  if position(p_from in d) = 0 then raise exception 'The text to change was not found in %', p_fn; end if;
  execute replace(d, p_from, p_to);
end $$;
select pg_temp._elv_patch('_elv_observation_json(elv_observations, boolean)'::regprocedure,
  $x$'responses', (select$x$, $x$'files', _elv_visit_files_json(o.id), 'responses', (select$x$);

-- Records: a file on an appraisal visit is what the appraiser recorded during visits (SD3575-05c).
insert into elv_retention_map (record, table_name, series_number, what, note, sort) values
  ('visit_file', 'elv_visit_files', 'SD3575-05c', 'A file or voice note attached to a visit that is part of an appraisal', 'Runs from the date the teacher signs for receipt of the form: no date is computed.', 13),
  ('visit_file_coaching', 'elv_visit_files', null, 'A file or voice note attached to a coaching visit',
   'As its visit: no TSLAC series describes it, so the default rules for an unscheduled record apply (Loc. Gov''t Code §202.001(a)(3); Gov''t Code §441.169(3)).', 14);
select pg_temp._elv_patch('_elv_classify(uuid)'::regprocedure,
  $x$  for r in select id, created_at from elv_goals where evaluation = e.id loop$x$,
  $x$  for r in select f.id, f.added_at from elv_visit_files f join elv_observations o on o.id = f.observation where o.evaluation = e.id and o.in_appraisal and o.status = 'Shared' loop
    perform _elv_classify_one('elv_visit_files', r.id, 'SD3575-05c', jsonb_build_object('created', r.added_at::date)); n := n + 1;
  end loop;
  for r in select id, created_at from elv_goals where evaluation = e.id loop$x$);

grant execute on function elevate_visit_file_path(uuid, text, text), elevate_visit_file_add(jsonb), elevate_visit_file_remove(uuid),
  elevate_visit_file_transcript(uuid, text, text, text), elevate_transcribe_input(uuid), elevate_assist_input(uuid, text, text, text, boolean) to authenticated;
revoke execute on function elevate_visit_file_path(uuid, text, text), elevate_visit_file_add(jsonb), elevate_visit_file_remove(uuid),
  elevate_visit_file_transcript(uuid, text, text, text), elevate_transcribe_input(uuid), elevate_assist_input(uuid, text, text, text, boolean) from public, anon;

select _hand_functions_to_app();
