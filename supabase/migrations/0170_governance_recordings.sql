-- 0170 Board and Governance Stack, phase 4: meeting intelligence (docs/work-orders/2026-12-05-governance.md).
--
-- Recordings of open meetings, transcripts a person loads from a caption file, timestamps that tie the recording to the
-- agenda and the motions, search across transcripts, and a separate store for the records of closed meetings.
--
--   * A transcript is not the record. The minutes, approved by the Board, are. Every screen says so.
--   * No provider is connected. A transcript comes from a caption file (WebVTT or SubRip) that a person loads. The
--     provider setting defaults to none, and the gate that stands in front of any provider refuses closed-session
--     material always, and refuses open-meeting audio unless the System Architect has turned the connection on AND
--     district policy lists it for that data (ai.connectors). Which provider, if any, is the owner's decision (G4).
--   * A person marks where a closed session runs on a recording. Captions inside a marked range are left out when a
--     transcript is loaded, and text already loaded inside a range that is marked later is blanked. Nothing said in a
--     closed session is searchable.
--   * The records of closed meetings (Tex. Gov't Code §551.103, §551.104) are their own table, with their own
--     capabilities and an access log that cannot be edited. The file itself is NOT kept in the general document store,
--     which every staff member can read: this table keeps its SHA-256 fingerprint, where the original is kept, and the
--     date before which it may not be destroyed. Nothing here authorizes destruction.
--   * What a certified agenda must contain, and who may see a closed-meeting record and when, were not read. They are
--     not encoded: treat the record as restricted until counsel says otherwise.

insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, null, x.n, o.id from organizations o, (values
  ('governance.recording.manage', 'Specialist', 'Board Services: file recordings of open meetings, mark them, load and correct transcripts'),
  ('governance.closed.manage',    'Manager',    'Board Services Manager and above file the record of a closed meeting and keep its dates. They do not read it.'),
  ('governance.closed.read',      'Director',   'Board Services Director opens the record of a closed meeting. Each look is logged with its purpose.')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
update authority_rules set department = 'board_services' where action in ('governance.recording.manage', 'governance.closed.manage', 'governance.closed.read') and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'board_services');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Governance', v.label, v.value_type, 'department:board_services'
  from organizations o, (values
  ('governance_transcription_provider', '"none"'::jsonb, 'A district choice. Nothing is sent to a provider unless the System Architect turns the connection on and district policy lists it for open-meeting audio (ai.connectors). Closed-session material is never sent.', 'Transcription provider for open-meeting audio (none until the district chooses one)', 'text'),
  ('governance_broadcast_applies', '"unconfirmed"'::jsonb, 'A district fact to confirm with counsel: an elected school board of a district with 10,000 or more students posts an archived recording within seven days (Tex. Gov''t Code §551.128). Use yes, no or unconfirmed.', 'The archived-recording rule applies to this district (yes, no or unconfirmed)', 'text')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ tables
create table meeting_recordings (
  id uuid primary key default gen_random_uuid(),
  meeting uuid not null references board_meetings(id),
  kind text not null check (kind in ('Audio', 'Video')), title text not null,
  source_url text check (source_url is null or source_url ~ '^https://[^[:space:]]+$'), document uuid references documents(id),
  recorded_on date not null, duration_seconds int check (duration_seconds is null or duration_seconds between 1 and 86400),
  online_on date,                                  -- the day the archived recording went online (entered by a person)
  note text, sample boolean not null default false, filed_by uuid references people(id), filed_at timestamptz not null default now(),
  check (source_url is not null or document is not null), check (online_on is null or online_on >= recorded_on)
);
create table recording_marks (
  id uuid primary key default gen_random_uuid(),
  recording uuid not null references meeting_recordings(id),
  kind text not null check (kind in ('Item', 'Motion', 'Closed session', 'Note')),
  at_s int not null check (at_s >= 0), to_s int, label text not null,
  item uuid references agenda_items(id), motion uuid references board_motions(id),
  created_by uuid references people(id), created_at timestamptz not null default now(),
  struck_at timestamptz, struck_by uuid references people(id), struck_reason text,
  check (kind <> 'Closed session' or (to_s is not null and to_s > at_s)), check (kind <> 'Item' or item is not null), check (kind <> 'Motion' or motion is not null)
);
create table meeting_transcripts (
  id uuid primary key default gen_random_uuid(),
  recording uuid not null references meeting_recordings(id),
  source text not null default 'Caption file' check (source in ('Caption file')), format text,
  status text not null default 'Current' check (status in ('Current', 'Replaced')),
  cues int not null default 0, left_out int not null default 0,
  open_only boolean not null default false,        -- a person said this recording stops when the Board goes into closed session
  note text, sample boolean not null default false, loaded_by uuid references people(id), loaded_at timestamptz not null default now()
);
create table transcript_segments (
  id uuid primary key default gen_random_uuid(),
  transcript uuid not null references meeting_transcripts(id),
  start_s numeric(9, 2) not null check (start_s >= 0), end_s numeric(9, 2) not null check (end_s >= start_s),
  speaker text, body text not null, original_body text not null,
  edited boolean not null default false, edited_by uuid references people(id), edited_at timestamptz,
  withheld boolean not null default false          -- blanked because a closed-session range was marked over it
);
create table closed_session_records (
  id uuid primary key default gen_random_uuid(),
  meeting uuid not null references board_meetings(id), section uuid not null references agenda_sections(id),
  record_kind text not null check (record_kind in ('Certified agenda', 'Recording')),
  sha256 text not null check (sha256 ~ '^[0-9a-f]{64}$'), kept_at text not null, kept_until date not null,
  action_pending boolean not null default false, action_note text, note text,
  sample boolean not null default false, filed_by uuid references people(id), filed_at timestamptz not null default now()
);
create table closed_session_log (
  id uuid primary key default gen_random_uuid(),
  record uuid not null references closed_session_records(id), person uuid references people(id),
  action text not null check (action in ('Filed', 'Changed', 'Opened')), purpose text, logged_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['meeting_recordings', 'recording_marks', 'meeting_transcripts', 'transcript_segments', 'closed_session_records', 'closed_session_log']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['meeting_recordings', 'recording_marks', 'meeting_transcripts', 'transcript_segments', 'closed_session_records', 'closed_session_log']::regclass[]) t;
create index on recording_marks (recording, at_s);
create index on transcript_segments (transcript, start_s);
create index transcript_segments_text on transcript_segments using gin (to_tsvector('english', body)) where not withheld;
create unique index meeting_transcripts_current on meeting_transcripts (org_id, recording) where status = 'Current';
create unique index closed_session_records_one on closed_session_records (org_id, section, record_kind);
create index on closed_session_log (record, logged_at);
revoke select on meeting_recordings, recording_marks, meeting_transcripts, transcript_segments, closed_session_records, closed_session_log from authenticated;

-- The record of a closed meeting is kept at least two years and while an action about it is pending (§551.104(a)). The
-- database refuses to delete it before then. After that, destruction still goes through the disposition workflow.
create or replace function _closed_record_keep_guard() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  if old.action_pending or old.kept_until >= current_date then
    raise exception 'The record of a closed meeting is kept until % and while any action about the meeting is pending (Tex. Gov''t Code §551.104).', to_char(old.kept_until, 'FMMonth FMDD, YYYY')
      using errcode = 'P0001', hint = 'closed_record_kept';
  end if;
  return old;
end $$;
create trigger closed_record_keep_guard before delete on closed_session_records for each row execute function _closed_record_keep_guard();
-- the access log is append-only
create or replace function _closed_log_fixed() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' and not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  raise exception 'The closed-session access log cannot be changed or deleted.' using errcode = 'P0001', hint = 'closed_log_fixed';
end $$;
create trigger closed_log_fixed before update or delete on closed_session_log for each row execute function _closed_log_fixed();

-- ------------------------------------------------------------------ rules the screens and the attention list share
-- A section named under §551.071 alone is a private consultation with the attorney: §551.103(a) asks for no certified
-- agenda or recording of it. This reads how a person named the section on the agenda. It is not a legal determination.
create or replace function _gov_closed_attorney_only(p text) returns boolean language sql immutable set search_path = public as $$
  select coalesce(p, '') ~ '551\.071' and not exists (select 1 from regexp_matches(coalesce(p, ''), '551\.[0-9]+', 'g') as m(x) where m.x[1] <> '551.071')
$$;
create or replace function _gov_broadcast_applies() returns text language sql stable security definer set search_path = public as $$
  select case coalesce(_setting('governance_broadcast_applies') #>> '{}', '') when 'yes' then 'yes' when 'no' then 'no' else 'unconfirmed' end
$$;
-- Seven days after the recording was made (§551.128(b-4)). With no recording filed, counted from the meeting date.
create or replace function _gov_archive_due(p_meeting uuid) returns date language sql stable security definer set search_path = public as $$
  select coalesce((select min(recorded_on) from meeting_recordings where meeting = p_meeting), (select meeting_date from board_meetings where id = p_meeting)) + 7
$$;
create or replace function _gov_in_closed(p_recording uuid, p_start numeric, p_end numeric) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from recording_marks m where m.recording = p_recording and m.kind = 'Closed session' and m.struck_at is null and m.at_s < greatest(p_end, p_start + 0.01) and m.to_s > p_start)
$$;
create or replace function _gov_item_is_closed(p_item uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from agenda_items i left join agenda_sections s on s.id = i.section where i.id = p_item and (s.kind = 'closed' or i.action_type = 'closed'))
$$;

-- ------------------------------------------------------------------ the gate in front of any transcription provider
-- No provider is built. When one is, it calls this first. It answers for the kind of material, not for a person's wish.
create or replace function governance_transcription_gate(p_kind text default 'open_meeting_audio') returns jsonb language plpgsql stable security definer set search_path = public as $$
declare prov text := nullif(trim(coalesce(_setting('governance_transcription_provider') #>> '{}', 'none')), ''); r text[];
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.', 'provider', null); end if;
  if p_kind is distinct from 'open_meeting_audio' then
    return jsonb_build_object('allowed', false, 'provider', null, 'reason',
      case when coalesce(p_kind, '') like 'closed%' then 'Closed-session material is never sent to a provider. A person keeps and reads it.' else 'Only the audio of an open meeting can go to a transcription provider.' end);
  end if;
  if prov is null or lower(prov) = 'none' then
    return jsonb_build_object('allowed', false, 'provider', null, 'reason', 'No transcription provider is connected. Load a caption file instead.');
  end if;
  r := _connection_reasons(prov, array['open_meeting_audio']);
  return jsonb_build_object('allowed', cardinality(r) = 0, 'provider', prov, 'reason', case when cardinality(r) = 0 then 'Open-meeting audio may go to this provider.' else array_to_string(r, ' ') end);
end $$;

-- ------------------------------------------------------------------ recordings, marks, transcripts
-- p_id null files a recording; otherwise it changes the title, link, length, the day it went online, or the note.
create or replace function save_recording(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.recording.manage', 'board_services'); f jsonb := coalesce(p_fields, '{}'); m board_meetings; r meeting_recordings; id_ uuid;
        url text; dur int; onl date; rec_on date; doc uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is null then
    select * into m from board_meetings where id = nullif(f ->> 'meeting', '')::uuid;
    if not found then return refuse('governance.recording.manage', 'Choose the meeting this recording belongs to.'); end if;
    if m.status not in ('Posted', 'Held') or m.meeting_date > current_date then return refuse('governance.recording.manage', 'Only a meeting that has taken place can have a recording filed.'); end if;
    if coalesce(f ->> 'kind', '') not in ('Audio', 'Video') then return refuse('governance.recording.manage', 'Say whether it is audio or video.'); end if;
    if coalesce(trim(f ->> 'title'), '') = '' then return refuse('governance.recording.manage', 'Give the recording a title.'); end if;
    url := nullif(trim(f ->> 'source_url'), ''); doc := nullif(f ->> 'document', '')::uuid;
    if url is not null and url !~ '^https://[^[:space:]]+$' then return refuse('governance.recording.manage', 'The link must start with https:// and have no spaces.'); end if;
    if url is null and doc is null then return refuse('governance.recording.manage', 'Give the link to the recording, or file the recording as a document first.'); end if;
    if doc is not null and not exists (select 1 from documents where id = doc) then return refuse('governance.recording.manage', 'That document is not on file.'); end if;
    rec_on := coalesce(nullif(f ->> 'recorded_on', '')::date, m.meeting_date);
    if rec_on < m.meeting_date or rec_on > current_date then return refuse('governance.recording.manage', 'The recording date cannot be before the meeting or in the future.'); end if;
    dur := nullif(f ->> 'duration_seconds', '')::int;
    if dur is not null and dur not between 1 and 86400 then return refuse('governance.recording.manage', 'The length must be between one second and 24 hours.'); end if;
    onl := nullif(f ->> 'online_on', '')::date;
    if onl is not null and (onl < rec_on or onl > current_date) then return refuse('governance.recording.manage', 'It cannot have gone online before it was recorded or on a day that has not come.'); end if;
    insert into meeting_recordings (meeting, kind, title, source_url, document, recorded_on, duration_seconds, online_on, note, filed_by)
      values (m.id, f ->> 'kind', trim(f ->> 'title'), url, doc, rec_on, dur, onl, nullif(trim(f ->> 'note'), ''), current_person_id()) returning id into id_;
    perform write_audit('governance.recording.save', 'Allowed', format('%s recording of the %s meeting filed: %s', lower(f ->> 'kind'), to_char(m.meeting_date, 'FMMonth FMDD, YYYY'), trim(f ->> 'title')));
    return a || jsonb_build_object('id', id_);
  end if;
  select * into r from meeting_recordings where id = p_id;
  if not found then return refuse('governance.recording.manage', 'No such recording.'); end if;
  url := case when f ? 'source_url' then nullif(trim(f ->> 'source_url'), '') else r.source_url end;
  if url is not null and url !~ '^https://[^[:space:]]+$' then return refuse('governance.recording.manage', 'The link must start with https:// and have no spaces.'); end if;
  if url is null and r.document is null then return refuse('governance.recording.manage', 'A recording needs a link or a filed document.'); end if;
  dur := case when f ? 'duration_seconds' then nullif(f ->> 'duration_seconds', '')::int else r.duration_seconds end;
  if dur is not null and dur not between 1 and 86400 then return refuse('governance.recording.manage', 'The length must be between one second and 24 hours.'); end if;
  onl := case when f ? 'online_on' then nullif(f ->> 'online_on', '')::date else r.online_on end;
  if onl is not null and (onl < r.recorded_on or onl > current_date) then return refuse('governance.recording.manage', 'It cannot have gone online before it was recorded or on a day that has not come.'); end if;
  if f ? 'title' and coalesce(trim(f ->> 'title'), '') = '' then return refuse('governance.recording.manage', 'Give the recording a title.'); end if;
  update meeting_recordings set title = case when f ? 'title' then trim(f ->> 'title') else title end, source_url = url, duration_seconds = dur, online_on = onl,
         note = case when f ? 'note' then nullif(trim(f ->> 'note'), '') else note end where id = p_id;
  perform write_audit('governance.recording.save', 'Allowed', format('Recording changed: %s', r.title));
  return a || jsonb_build_object('id', p_id);
end $$;

-- A timestamp tied to the recording. Closed-session ranges tell the system where captions must be left out.
create or replace function save_mark(p_recording uuid, p_kind text, p_at int, p_to int default null, p_item uuid default null, p_motion uuid default null, p_label text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.recording.manage', 'board_services'); r meeting_recordings; lbl text := nullif(trim(coalesce(p_label, '')), ''); id_ uuid; n int := 0; mo board_motions;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from meeting_recordings where id = p_recording;
  if not found then return refuse('governance.recording.manage', 'No such recording.'); end if;
  if p_kind not in ('Item', 'Motion', 'Closed session', 'Note') then return refuse('governance.recording.manage', 'A mark is an agenda item, a motion, a closed-session range or a note.'); end if;
  if p_at is null or p_at < 0 or (r.duration_seconds is not null and p_at > r.duration_seconds) then return refuse('governance.recording.manage', 'The time must be inside the recording.'); end if;
  if p_kind = 'Closed session' then
    if p_to is null or p_to <= p_at or (r.duration_seconds is not null and p_to > r.duration_seconds) then return refuse('governance.recording.manage', 'A closed-session range needs an end after its start, inside the recording.'); end if;
    lbl := coalesce(lbl, 'Closed session');
  elsif p_kind = 'Item' then
    if p_item is null or not exists (select 1 from agenda_items i where i.id = p_item and i.meeting = r.meeting and i.status <> 'Withdrawn') then return refuse('governance.recording.manage', 'Choose an item from this meeting''s agenda.'); end if;
    if _gov_item_is_closed(p_item) then return refuse('governance.recording.manage', 'An item in a closed section cannot be marked on the open recording.'); end if;
    lbl := coalesce(lbl, (select title from agenda_items where id = p_item));
  elsif p_kind = 'Motion' then
    select * into mo from board_motions where id = p_motion and meeting = r.meeting and struck_at is null;
    if not found then return refuse('governance.recording.manage', 'Choose a motion recorded for this meeting.'); end if;
    lbl := coalesce(lbl, left(mo.motion, 120));
  elsif lbl is null then return refuse('governance.recording.manage', 'Say what the note is about.'); end if;
  insert into recording_marks (recording, kind, at_s, to_s, label, item, motion, created_by)
    values (p_recording, p_kind, p_at, case when p_kind = 'Closed session' then p_to end, lbl, case when p_kind = 'Item' then p_item end, case when p_kind = 'Motion' then p_motion end, current_person_id()) returning id into id_;
  if p_kind = 'Closed session' then
    -- text already loaded inside the new range is blanked, in every transcript of this recording
    with w as (update transcript_segments g set body = '', original_body = '', withheld = true, edited = false from meeting_transcripts t
                where t.id = g.transcript and t.recording = p_recording and not g.withheld and g.start_s < p_to and g.end_s > p_at returning g.transcript),
         c as (select transcript, count(*) k from w group by transcript),
         u as (update meeting_transcripts t set left_out = t.left_out + c.k, cues = greatest(t.cues - c.k, 0) from c where t.id = c.transcript returning c.k)
    select coalesce(sum(k), 0) into n from u;
  end if;
  perform write_audit('governance.recording.mark', 'Allowed', format('%s mark at %s seconds on the recording of %s%s', p_kind, p_at, (select to_char(meeting_date, 'FMMonth FMDD, YYYY') from board_meetings where id = r.meeting),
    case when n > 0 then format('; %s captions inside the range were blanked', n) else '' end));
  return a || jsonb_build_object('id', id_, 'blanked', n);
end $$;

-- A mark entered in error is struck, with the reason, and stays on file. Striking a closed-session range needs the
-- same authority as filing a closed-meeting record: the range is what keeps closed speech out of the open transcript.
create or replace function strike_mark(p_mark uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare k recording_marks; a jsonb;
begin
  select * into k from recording_marks where id = p_mark;
  if not found then return refuse('governance.recording.manage', 'No such mark.'); end if;
  a := authorize(case when k.kind = 'Closed session' then 'governance.closed.manage' else 'governance.recording.manage' end, 'board_services');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(coalesce(trim(p_reason), '')) < 10 then return refuse('governance.recording.manage', 'Say what was wrong with the mark.'); end if;
  if k.struck_at is not null then return refuse('governance.recording.manage', 'That mark is already struck.'); end if;
  update recording_marks set struck_at = now(), struck_by = current_person_id(), struck_reason = trim(p_reason) where id = p_mark;
  perform write_audit('governance.recording.mark_strike', 'Allowed', format('%s mark struck: %s', k.kind, trim(p_reason)));
  return a || jsonb_build_object('note', case when k.kind = 'Closed session' then 'Captions already left out stay out. Load the caption file again to bring back anything the range had covered.' end);
end $$;

-- Captions a person has parsed from a caption file: [{"start": 12.5, "end": 15, "speaker": "President", "text": "..."}].
-- Cues inside a marked closed-session range are left out and counted. A new load replaces the current transcript; the
-- earlier one is kept, marked replaced, and is never shown or searched.
create or replace function load_transcript(p_recording uuid, p_cues jsonb, p_format text default null, p_note text default null, p_open_only boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.recording.manage', 'board_services'); r meeting_recordings; bad int; blank int; kept int; total int; tid uuid; mx numeric;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from meeting_recordings where id = p_recording;
  if not found then return refuse('governance.recording.manage', 'No such recording.'); end if;
  if p_cues is null or jsonb_typeof(p_cues) <> 'array' or jsonb_array_length(p_cues) = 0 then return refuse('governance.recording.manage', 'That file has no captions in it.'); end if;
  if jsonb_array_length(p_cues) > 20000 then return refuse('governance.recording.manage', 'That file has more than 20,000 captions. Split it by part of the meeting.'); end if;
  -- a meeting with a closed section needs the closed range marked on this recording, or a person's word that it stops there
  if exists (select 1 from agenda_sections s where s.meeting = r.meeting and s.kind = 'closed') and not p_open_only
     and not exists (select 1 from recording_marks k where k.recording = p_recording and k.kind = 'Closed session' and k.struck_at is null) then
    return refuse('governance.recording.manage', 'This meeting had a closed section. Mark where it runs on this recording, or confirm that the recording stops when the Board goes into closed session.');
  end if;
  select count(*) filter (where s is null or en is null or s < 0 or en < s), count(*) filter (where tx = ''), count(*) into bad, blank, total
    from (select case when (e ->> 'start') ~ '^[0-9]+(\.[0-9]+)?$' then (e ->> 'start')::numeric end s, case when (e ->> 'end') ~ '^[0-9]+(\.[0-9]+)?$' then (e ->> 'end')::numeric end en,
                 trim(regexp_replace(regexp_replace(coalesce(e ->> 'text', ''), '<[^>]*>', '', 'g'), '\s+', ' ', 'g')) tx from jsonb_array_elements(p_cues) e) c;
  if bad > 0 then return refuse('governance.recording.manage', format('%s of the captions have no usable time. Each needs a start, and an end that is not before it.', bad)); end if;
  update meeting_transcripts set status = 'Replaced' where recording = p_recording and status = 'Current';
  insert into meeting_transcripts (recording, format, cues, left_out, open_only, note, loaded_by) values (p_recording, nullif(trim(coalesce(p_format, '')), ''), 0, 0, coalesce(p_open_only, false), nullif(trim(coalesce(p_note, '')), ''), current_person_id()) returning id into tid;
  insert into transcript_segments (transcript, start_s, end_s, speaker, body, original_body)
    select tid, c.s, c.en, c.sp, c.tx, c.tx
      from (select (e ->> 'start')::numeric s, (e ->> 'end')::numeric en, nullif(left(trim(coalesce(e ->> 'speaker', '')), 80), '') sp,
                   trim(regexp_replace(regexp_replace(coalesce(e ->> 'text', ''), '<[^>]*>', '', 'g'), '\s+', ' ', 'g')) tx
              from jsonb_array_elements(p_cues) e) c
     where c.tx <> '' and not _gov_in_closed(p_recording, c.s, c.en);
  get diagnostics kept = row_count;
  update meeting_transcripts set cues = kept, left_out = total - blank - kept where id = tid;
  select max((e ->> 'end')::numeric) into mx from jsonb_array_elements(p_cues) e;
  if r.duration_seconds is null and mx is not null and mx >= 1 then update meeting_recordings set duration_seconds = least(86400, ceil(mx)::int) where id = p_recording; end if;
  perform write_audit('governance.recording.transcript', 'Allowed', format('Captions loaded for the recording of %s: %s kept, %s left out inside closed-session ranges, %s blank',
    (select to_char(meeting_date, 'FMMonth FMDD, YYYY') from board_meetings where id = r.meeting), kept, total - blank - kept, blank));
  return a || jsonb_build_object('transcript', tid, 'cues', kept, 'left_out', total - blank - kept, 'blank', blank);
end $$;

-- A correction keeps the caption as loaded. A person fixes a word; nobody rewrites what was said without the original beside it.
create or replace function correct_segment(p_segment uuid, p_body text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.recording.manage', 'board_services'); g transcript_segments; nb text := trim(regexp_replace(coalesce(p_body, ''), '\s+', ' ', 'g'));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into g from transcript_segments where id = p_segment;
  if not found then return refuse('governance.recording.manage', 'No such caption.'); end if;
  if g.withheld then return refuse('governance.recording.manage', 'That caption was left out because it fell inside a closed session.'); end if;
  if not exists (select 1 from meeting_transcripts t where t.id = g.transcript and t.status = 'Current') then return refuse('governance.recording.manage', 'Only the current transcript can be corrected.'); end if;
  if nb = '' then return refuse('governance.recording.manage', 'A caption cannot be empty.'); end if;
  update transcript_segments set body = nb, edited = nb <> original_body, edited_by = current_person_id(), edited_at = now() where id = p_segment;
  perform write_audit('governance.recording.correct', 'Allowed', format('Caption at %s seconds corrected', g.start_s));
  return a;
end $$;

-- ------------------------------------------------------------------ the records of closed meetings
-- p_sha256: the fingerprint of the original, worked out in the browser. The file does not leave the person's computer.
create or replace function file_closed_record(p_section uuid, p_kind text, p_sha256 text, p_kept_at text, p_kept_until date default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.closed.manage', 'board_services'); s agenda_sections; m board_meetings; floor_ date; id_ uuid; h text := lower(trim(coalesce(p_sha256, '')));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from agenda_sections where id = p_section;
  if not found or s.kind <> 'closed' then return refuse('governance.closed.manage', 'Choose a closed section of a meeting.'); end if;
  select * into m from board_meetings where id = s.meeting;
  if m.status <> 'Held' then return refuse('governance.closed.manage', 'The meeting has not been recorded as held.'); end if;
  if p_kind not in ('Certified agenda', 'Recording') then return refuse('governance.closed.manage', 'The record is a certified agenda or a recording.'); end if;
  if h !~ '^[0-9a-f]{64}$' then return refuse('governance.closed.manage', 'Choose the file so its fingerprint can be worked out.'); end if;
  if coalesce(trim(p_kept_at), '') = '' then return refuse('governance.closed.manage', 'Say where the original is kept.'); end if;
  floor_ := (m.meeting_date + interval '2 years')::date;
  if p_kept_until is not null and p_kept_until < floor_ then return refuse('governance.closed.manage', format('It must be kept at least two years after the meeting, until %s (Tex. Gov''t Code §551.104(a)).', to_char(floor_, 'FMMonth FMDD, YYYY'))); end if;
  if exists (select 1 from closed_session_records where section = p_section and record_kind = p_kind) then return refuse('governance.closed.manage', 'A record of that kind is already filed for this section.'); end if;
  insert into closed_session_records (meeting, section, record_kind, sha256, kept_at, kept_until, note, filed_by)
    values (m.id, p_section, p_kind, h, trim(p_kept_at), coalesce(p_kept_until, floor_), nullif(trim(coalesce(p_note, '')), ''), current_person_id()) returning id into id_;
  insert into closed_session_log (record, person, action, purpose) values (id_, current_person_id(), 'Filed', null);
  perform write_audit('governance.closed.file', 'Allowed', format('%s filed for a closed section of the %s meeting', p_kind, to_char(m.meeting_date, 'FMMonth FMDD, YYYY')));
  return a || jsonb_build_object('id', id_, 'kept_until', coalesce(p_kept_until, floor_));
end $$;

-- p_fields: kept_until (only later), kept_at, action_pending with action_note, note. Each change is logged.
create or replace function change_closed_record(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.closed.manage', 'board_services'); f jsonb := coalesce(p_fields, '{}'); c closed_session_records; nd date; flag boolean; said text[] := '{}';
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from closed_session_records where id = p_id;
  if not found then return refuse('governance.closed.manage', 'No such record.'); end if;
  if f ? 'kept_until' then
    nd := nullif(f ->> 'kept_until', '')::date;
    if nd is null or nd <= c.kept_until then return refuse('governance.closed.manage', 'The kept-until date can only be moved later. Two years after the meeting is the least the law allows (Tex. Gov''t Code §551.104(a)).'); end if;
    c.kept_until := nd; said := said || ('kept until moved to ' || to_char(nd, 'FMMonth FMDD, YYYY'));
  end if;
  if f ? 'kept_at' then
    if coalesce(trim(f ->> 'kept_at'), '') = '' then return refuse('governance.closed.manage', 'Say where the original is kept.'); end if;
    c.kept_at := trim(f ->> 'kept_at'); said := said || 'place changed';
  end if;
  if f ? 'action_pending' then
    flag := (f ->> 'action_pending')::boolean;
    if flag is distinct from c.action_pending then
      if length(coalesce(trim(f ->> 'action_note'), '')) < 10 then return refuse('governance.closed.manage', 'Say what the action is, or how it ended.'); end if;
      c.action_pending := flag; c.action_note := trim(f ->> 'action_note'); said := said || (case when flag then 'action marked pending' else 'action marked ended' end);
    end if;
  end if;
  if f ? 'note' then c.note := nullif(trim(coalesce(f ->> 'note', '')), ''); said := said || 'note changed'; end if;
  if cardinality(said) = 0 then return refuse('governance.closed.manage', 'Nothing changed.'); end if;
  update closed_session_records set kept_until = c.kept_until, kept_at = c.kept_at, action_pending = c.action_pending, action_note = c.action_note, note = c.note where id = p_id;
  insert into closed_session_log (record, person, action, purpose) values (p_id, current_person_id(), 'Changed', array_to_string(said, '; '));
  perform write_audit('governance.closed.change', 'Allowed', array_to_string(said, '; '));
  return a;
end $$;

-- The only way to see where the original is kept and its fingerprint. Each look is logged with the reason given.
create or replace function open_closed_record(p_id uuid, p_purpose text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.closed.read', 'board_services'); c closed_session_records;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from closed_session_records where id = p_id;
  if not found then return refuse('governance.closed.read', 'No such record.'); end if;
  if length(coalesce(trim(p_purpose), '')) < 8 then return refuse('governance.closed.read', 'Say why you are opening it. The reason is logged.'); end if;
  insert into closed_session_log (record, person, action, purpose) values (p_id, current_person_id(), 'Opened', trim(p_purpose));
  perform write_audit('governance.closed.open', 'Allowed', format('Closed-meeting record opened: %s', trim(p_purpose)));
  return a || jsonb_build_object('kind', c.record_kind, 'kept_at', c.kept_at, 'sha256', c.sha256, 'kept_until', c.kept_until, 'action_pending', c.action_pending, 'action_note', c.action_note, 'note', c.note);
end $$;

-- ------------------------------------------------------------------ what the screens read
create or replace function governance_recordings() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _gov_can('governance.recording.manage'), 'can_closed', _gov_can('governance.closed.manage') or _gov_can('governance.closed.read'),
    'broadcast', jsonb_build_object('applies', _gov_broadcast_applies(), 'authority', (select authority from governance_requirements where key = 'tx.oma.broadcast'), 'source', (select source_url from governance_requirements where key = 'tx.oma.broadcast')),
    'provider', governance_transcription_gate('open_meeting_audio'),
    'meetings', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'kind', b.kind, 'date', b.meeting_date, 'sample', b.sample,
        'has_closed', exists (select 1 from agenda_sections s where s.meeting = b.id and s.kind = 'closed'),
        'recordings', (select count(*) from meeting_recordings r where r.meeting = b.id), 'due', _gov_archive_due(b.id), 'days_to_due', _gov_archive_due(b.id) - current_date,
        'online_on', (select min(online_on) from meeting_recordings r where r.meeting = b.id)) order by b.meeting_date desc), '[]')
      from board_meetings b where b.status = 'Held' and b.meeting_date > current_date - 400),
    'recordings', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'meeting', r.meeting, 'meeting_date', b.meeting_date, 'kind', r.kind, 'title', r.title, 'source_url', r.source_url, 'recorded_on', r.recorded_on,
        'duration', r.duration_seconds, 'online_on', r.online_on, 'sample', r.sample,
        'cues', (select t.cues from meeting_transcripts t where t.recording = r.id and t.status = 'Current'), 'left_out', (select t.left_out from meeting_transcripts t where t.recording = r.id and t.status = 'Current')) order by b.meeting_date desc, r.filed_at), '[]')
      from meeting_recordings r join board_meetings b on b.id = r.meeting)
  ) where _gov_can('governance.view')
$$;

create or replace function governance_recording(p_id uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _gov_can('governance.recording.manage'), 'can_closed', _gov_can('governance.closed.manage'),
    'recording', jsonb_build_object('id', r.id, 'meeting', r.meeting, 'meeting_date', b.meeting_date, 'meeting_kind', b.kind, 'kind', r.kind, 'title', r.title, 'source_url', r.source_url, 'recorded_on', r.recorded_on,
        'duration', r.duration_seconds, 'online_on', r.online_on, 'note', r.note, 'sample', r.sample,
        'has_closed', exists (select 1 from agenda_sections s where s.meeting = b.id and s.kind = 'closed'),
        'closed_marked', exists (select 1 from recording_marks k where k.recording = r.id and k.kind = 'Closed session' and k.struck_at is null)),
    'marks', (select coalesce(jsonb_agg(jsonb_build_object('id', k.id, 'kind', k.kind, 'at', k.at_s, 'to', k.to_s, 'label', k.label) order by k.at_s, k.created_at), '[]') from recording_marks k where k.recording = r.id and k.struck_at is null),
    'items', (select coalesce(jsonb_agg(jsonb_build_object('value', i.id, 'label', left(i.title, 90)) order by sx.position, i.position), '[]')
                from agenda_items i join agenda_sections sx on sx.id = i.section where i.meeting = r.meeting and i.status <> 'Withdrawn' and sx.kind <> 'closed' and coalesce(i.action_type, '') <> 'closed'),
    'motions', (select coalesce(jsonb_agg(jsonb_build_object('value', mo.id, 'label', left(mo.motion, 90)) order by mo.recorded_at), '[]') from board_motions mo where mo.meeting = r.meeting and mo.struck_at is null),
    'transcript', (select jsonb_build_object('id', t.id, 'cues', t.cues, 'left_out', t.left_out, 'loaded_at', t.loaded_at, 'loaded_by', (select full_name from people where id = t.loaded_by), 'open_only', t.open_only, 'format', t.format, 'note', t.note,
        'edited', (select count(*) from transcript_segments g where g.transcript = t.id and g.edited), 'sample', t.sample)
        from meeting_transcripts t where t.recording = r.id and t.status = 'Current'),
    'segments', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'start', g.start_s, 'end', g.end_s, 'speaker', g.speaker, 'body', g.body, 'edited', g.edited,
        'item', (select k.label from recording_marks k where k.recording = r.id and k.kind = 'Item' and k.struck_at is null and k.at_s <= g.start_s order by k.at_s desc limit 1)) order by g.start_s, g.id), '[]')
        from transcript_segments g join meeting_transcripts t on t.id = g.transcript and t.status = 'Current' where t.recording = r.id and not g.withheld)
  ) from meeting_recordings r join board_meetings b on b.id = r.meeting where r.id = p_id and _gov_can('governance.view')
$$;

-- Search reads the current transcripts of open meetings only. Withheld captions are blank and are not in the index.
create or replace function search_transcripts(p_q text, p_meeting uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  with q as (select websearch_to_tsquery('english', coalesce(trim(p_q), '')) tq, length(coalesce(trim(p_q), '')) n),
       h as (select g.id, g.start_s, g.speaker, g.body, r.id rec, r.title, b.id mtg, b.meeting_date, b.kind,
                    (select k.label from recording_marks k where k.recording = r.id and k.kind = 'Item' and k.struck_at is null and k.at_s <= g.start_s order by k.at_s desc limit 1) item
               from transcript_segments g join meeting_transcripts t on t.id = g.transcript and t.status = 'Current'
               join meeting_recordings r on r.id = t.recording join board_meetings b on b.id = r.meeting
              where not g.withheld and (select n from q) >= 2 and to_tsvector('english', g.body) @@ (select tq from q) and (p_meeting is null or b.id = p_meeting))
  select jsonb_build_object('allowed', true, 'q', trim(p_q), 'too_short', (select n from q) < 2, 'total', (select count(*) from h),
    'hits', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'start', x.start_s, 'speaker', x.speaker, 'body', x.body, 'recording', x.rec, 'title', x.title, 'meeting', x.mtg, 'date', x.meeting_date, 'kind', x.kind, 'item', x.item)
                      order by x.meeting_date desc, x.start_s), '[]') from (select * from h order by meeting_date desc, start_s limit 100) x))
   where _gov_can('governance.view')
$$;

create or replace function governance_closed_records() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _gov_can('governance.closed.manage'), 'can_read', _gov_can('governance.closed.read'),
    'authority_record', (select authority from governance_requirements where key = 'tx.oma.closed_record'), 'authority_keep', (select authority from governance_requirements where key = 'tx.oma.closed_keep'),
    'sections', (select coalesce(jsonb_agg(jsonb_build_object('section', s.id, 'meeting', b.id, 'date', b.meeting_date, 'meeting_kind', b.kind, 'title', s.title, 'closed_under', s.closed_under,
        'attorney_only', _gov_closed_attorney_only(s.closed_under), 'least_until', (b.meeting_date + interval '2 years')::date, 'sample', b.sample,
        'records', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'kind', c.record_kind, 'kept_until', c.kept_until, 'action_pending', c.action_pending, 'filed_by', (select full_name from people where id = c.filed_by),
            'filed_at', c.filed_at, 'opens', (select count(*) from closed_session_log l where l.record = c.id and l.action = 'Opened'), 'sample', c.sample) order by c.filed_at), '[]')
            from closed_session_records c where c.section = s.id)) order by b.meeting_date desc, s.position), '[]')
      from agenda_sections s join board_meetings b on b.id = s.meeting where s.kind = 'closed' and b.status = 'Held'),
    'log', case when _gov_can('governance.closed.read') then (select coalesce(jsonb_agg(jsonb_build_object('at', l.logged_at, 'action', l.action, 'purpose', l.purpose, 'who', (select full_name from people where id = l.person),
        'date', b.meeting_date, 'section', s.title, 'kind', c.record_kind) order by l.logged_at desc), '[]')
        from (select * from closed_session_log order by logged_at desc limit 100) l join closed_session_records c on c.id = l.record join board_meetings b on b.id = c.meeting join agenda_sections s on s.id = c.section) else '[]'::jsonb end)
   where _gov_can('governance.closed.manage') or _gov_can('governance.closed.read')
$$;

-- ------------------------------------------------------------------ the command center
-- Two things go on the attention list as rules with their reasons: a closed section that has no record filed, and an
-- archived recording that is due or late. A third, a setup line, asks the district to confirm the archive rule applies.
do $$
declare d text := pg_get_functiondef('governance_command_center()'::regprocedure); n int := length(d);
begin
  d := replace(d, $x$        union all select jsonb_build_object('rank', 6, 'kind', 'Due soon',$x$,
    $x$        union all select jsonb_build_object('rank', 1, 'kind', 'Closed meeting', 'title', format('No record is on file for the closed section "%s" of the %s meeting', left(cs.title, 80), to_char(cb.meeting_date, 'FMMonth FMDD')),
                 'why', 'A certified agenda or a recording is required for each closed meeting, except a private consultation with the attorney (Tex. Gov''t Code §551.103(a)).', 'link', 'closed-sessions')
          from agenda_sections cs join board_meetings cb on cb.id = cs.meeting
         where cs.kind = 'closed' and cb.status = 'Held' and cb.meeting_date > current_date - 400 and not _gov_closed_attorney_only(cs.closed_under)
           and not exists (select 1 from closed_session_records cr where cr.section = cs.id)
        union all select jsonb_build_object('rank', 2, 'kind', 'Online archive', 'title', format('The archived recording of the %s meeting %s', to_char(ab.meeting_date, 'FMMonth FMDD'),
                   case when _gov_archive_due(ab.id) < current_date then 'was due online ' || to_char(_gov_archive_due(ab.id), 'FMMonth FMDD') else 'is due online by ' || to_char(_gov_archive_due(ab.id), 'FMMonth FMDD') end),
                 'why', 'The archived video and audio recording goes online not later than seven days after it was made (Tex. Gov''t Code §551.128). Counted from the recording date, or the meeting date when none is filed.', 'link', 'recordings')
          from board_meetings ab where ab.status = 'Held' and ab.meeting_date > current_date - 60 and _gov_broadcast_applies() = 'yes'
           and not exists (select 1 from meeting_recordings ar where ar.meeting = ab.id and ar.online_on is not null) and _gov_archive_due(ab.id) <= current_date + 3
        union all select jsonb_build_object('rank', 7, 'kind', 'Confirm', 'title', 'Confirm whether the archived-recording rule applies to this district',
                 'why', 'An elected school board of a district with 10,000 or more students must post archived recordings (Tex. Gov''t Code §551.128). Set it in Core › Settings once counsel confirms.', 'link', 'recordings')
          where _gov_broadcast_applies() = 'unconfirmed' and exists (select 1 from board_meetings where status = 'Held')
        union all select jsonb_build_object('rank', 6, 'kind', 'Due soon',$x$);
  d := replace(d, $x$    'requirements', (select jsonb_build_object('verified',$x$,
    $x$    'recordings', jsonb_build_object(
        'closed_missing', (select count(*) from agenda_sections cs join board_meetings cb on cb.id = cs.meeting where cs.kind = 'closed' and cb.status = 'Held' and cb.meeting_date > current_date - 400
                             and not _gov_closed_attorney_only(cs.closed_under) and not exists (select 1 from closed_session_records cr where cr.section = cs.id)),
        'archive_late', (select count(*) from board_meetings ab where ab.status = 'Held' and ab.meeting_date > current_date - 60 and _gov_broadcast_applies() = 'yes'
                             and not exists (select 1 from meeting_recordings ar where ar.meeting = ab.id and ar.online_on is not null) and _gov_archive_due(ab.id) < current_date)),
    'requirements', (select jsonb_build_object('verified',$x$);
  if length(d) < n + 800 then raise exception 'governance_command_center did not take the recordings lines'; end if;
  execute d;
end $$;

grant execute on function governance_transcription_gate(text), save_recording(uuid, jsonb), save_mark(uuid, text, int, int, uuid, uuid, text), strike_mark(uuid, text),
  load_transcript(uuid, jsonb, text, text, boolean), correct_segment(uuid, text), file_closed_record(uuid, text, text, text, date, text), change_closed_record(uuid, jsonb), open_closed_record(uuid, text),
  governance_recordings(), governance_recording(uuid), search_transcripts(text, uuid), governance_closed_records() to authenticated;
select _hand_functions_to_app();
