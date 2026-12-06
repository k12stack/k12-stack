-- Board and Governance, phase 4 (0170): recordings of open meetings, timestamps, transcripts a person loads, search,
-- the closed-session safeguards, the gate in front of any transcription provider, and the separate store for the records
-- of closed meetings.
-- Run: core/tests/run.sh stacks/governance/tests/recordings.test.sql
-- fixture: none
\set DIR '00000000-0000-0000-0000-0000000000b1'
\set SAM '00000000-0000-0000-0000-0000000000b2'
\set CLK '00000000-0000-0000-0000-0000000000b3'
\set MGR '00000000-0000-0000-0000-0000000000b4'
\set ARCH '00000000-0000-0000-0000-000000000001'
\set SUPT '00000000-0000-0000-0000-000000000002'
\set COO  '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SAM'), (:'CLK'), (:'MGR');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Bea Marsh', 'Board Secretary', 3, 'bea@district.example'), (:'SAM', :'SAM', 'Sam Poole', 'Board Services Specialist', 2, 'sam@district.example'),
  (:'CLK', :'CLK', 'Cleo Park', 'Board Services Clerk', 1, 'cleo@district.example'), (:'MGR', :'MGR', 'Max Reed', 'Board Services Manager', 2, 'max@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('board_services', 'Board Services and Governance', 'department', 'supt', :'DIR');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'board_services', 'Director'), (:'SAM', 'board_services', 'Specialist'), (:'CLK', 'board_services', 'Clerk'), (:'MGR', 'board_services', 'Manager');
update authority_rules set department = 'board_services' where action like 'governance.%' and action not like 'governance.hold%' and action not like 'governance.disposition%' and role_min is not null;

-- one meeting a month ago with an open agenda and two closed sections, one meeting two days ago, one in the future
insert into board_meetings (id, kind, meeting_date, starts_at, place, status, version) values
  ('aa000000-0000-0000-0000-000000000001', 'Regular', current_date - 30, '18:00', 'Board room', 'Held', 1), ('aa000000-0000-0000-0000-000000000002', 'Regular', current_date - 2, '18:00', 'Board room', 'Held', 1),
  ('aa000000-0000-0000-0000-000000000003', 'Regular', current_date + 20, '18:00', 'Board room', 'Planned', 1);
insert into agenda_sections (id, meeting, kind, title, position, closed_under) values
  ('ab000000-0000-0000-0000-000000000001', 'aa000000-0000-0000-0000-000000000001', 'action', 'Action items', 4, null),
  ('ab000000-0000-0000-0000-000000000003', 'aa000000-0000-0000-0000-000000000001', 'closed', 'Closed session: personnel', 7, 'Tex. Gov''t Code §551.074'),
  ('ab000000-0000-0000-0000-000000000005', 'aa000000-0000-0000-0000-000000000001', 'closed', 'Closed session: consultation with the attorney', 8, '§551.071'),
  ('ab000000-0000-0000-0000-000000000004', 'aa000000-0000-0000-0000-000000000002', 'consent', 'Consent agenda', 3, null);
insert into agenda_items (id, title, action_type, meeting, section, position, status) values
  ('ac000000-0000-0000-0000-000000000001', 'Contract award: routing software', 'approval', 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000001', 1, 'Ready'),
  ('ac000000-0000-0000-0000-000000000003', 'Superintendent contract', 'closed', 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000003', 1, 'Ready'),
  ('ac000000-0000-0000-0000-000000000004', 'Minutes of the previous meeting', 'consent', 'aa000000-0000-0000-0000-000000000002', 'ab000000-0000-0000-0000-000000000004', 1, 'Ready');
insert into board_members (id, name, office) values ('bb000000-0000-0000-0000-000000000001', 'Ana Ruiz', 'President');
insert into board_motions (id, meeting, item, motion, moved_by, outcome, struck_at, struck_reason) values
  ('bc000000-0000-0000-0000-000000000001', 'aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000001', 'Approve the award as recommended.', 'bb000000-0000-0000-0000-000000000001', 'Carried', null, null),
  ('bc000000-0000-0000-0000-000000000002', 'aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000001', 'A motion entered in error.', 'bb000000-0000-0000-0000-000000000001', 'Failed', now(), 'Entered in error for the test.');

-- ===== settings start closed =====
select t_ok((select value from settings where key = 'governance_transcription_provider') = '"none"'::jsonb, 'No transcription provider is chosen until the district chooses one');
select t_ok((select value from settings where key = 'governance_broadcast_applies') = '"unconfirmed"'::jsonb, 'Whether the archive rule applies is unconfirmed until the district says');
select t_ok(_gov_closed_attorney_only('§551.071') and _gov_closed_attorney_only('Tex. Gov''t Code §551.071 (consultation with attorney)') and not _gov_closed_attorney_only('§551.071 and §551.074')
            and not _gov_closed_attorney_only('Tex. Gov''t Code §551.074') and not _gov_closed_attorney_only(null) and not _gov_closed_attorney_only('551.0715'),
            'A section named under 551.071 alone is read as a consultation with the attorney; any other citation beside it is not');

set role authenticated;
-- ===== the attention list, before anything is filed =====
select set_config('request.jwt.claim.sub', :'DIR', false);
select governance_command_center() as cc \gset
select t_ok(exists (select 1 from jsonb_array_elements(:'cc'::jsonb -> 'attention') x where x ->> 'kind' = 'Closed meeting' and x ->> 'title' like '%Closed session: personnel%'),
            'A closed section with no record on file is on the attention list');
select t_ok(not exists (select 1 from jsonb_array_elements(:'cc'::jsonb -> 'attention') x where x ->> 'title' like '%consultation with the attorney%'),
            'A private consultation with the attorney asks for no record, so it is not on the list');
select t_ok(exists (select 1 from jsonb_array_elements(:'cc'::jsonb -> 'attention') x where x ->> 'kind' = 'Confirm') and not exists (select 1 from jsonb_array_elements(:'cc'::jsonb -> 'attention') x where x ->> 'kind' = 'Online archive'),
            'While the archive rule is unconfirmed, the list asks the district to confirm it and computes no deadline');
select t_ok((:'cc'::jsonb -> 'recordings' ->> 'closed_missing')::int = 1, 'The command center counts the closed section with no record');

-- ===== filing a recording =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(save_recording(null, '{"meeting": "aa000000-0000-0000-0000-000000000001", "kind": "Video", "title": "x", "source_url": "https://video.example/m1"}')), 'A Clerk cannot file a recording');
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(save_recording(null, '{"meeting": "aa000000-0000-0000-0000-000000000003", "kind": "Video", "title": "x", "source_url": "https://video.example/m3"}')), 'A meeting that has not happened has no recording');
select t_ok(not t_allowed(save_recording(null, '{"meeting": "aa000000-0000-0000-0000-000000000001", "kind": "Video", "title": "x", "source_url": "http://video.example/m1"}')), 'A link must be https');
select t_ok(not t_allowed(save_recording(null, '{"meeting": "aa000000-0000-0000-0000-000000000001", "kind": "Video", "title": "x"}')), 'A recording needs a link or a filed document');
select t_ok(not t_allowed(save_recording(null, format('{"meeting": "aa000000-0000-0000-0000-000000000001", "kind": "Video", "title": "x", "source_url": "https://video.example/m1", "recorded_on": "%s"}', current_date + 1)::jsonb)), 'A recording cannot be dated in the future');
select save_recording(null, '{"meeting": "aa000000-0000-0000-0000-000000000001", "kind": "Video", "title": "Regular meeting, full video (test)", "source_url": "https://video.example/m1", "duration_seconds": 7200}') as r1 \gset
select t_ok(t_allowed(:'r1'::jsonb), 'A Specialist files the recording');
select :'r1'::jsonb ->> 'id' as rec1 \gset
select save_recording(null, '{"meeting": "aa000000-0000-0000-0000-000000000001", "kind": "Audio", "title": "Regular meeting, audio only (test)", "source_url": "https://video.example/m1-audio", "duration_seconds": 7200}') ->> 'id' as rec2 \gset

-- ===== the archive deadline =====
select set_config('request.jwt.claim.sub', :'DIR', false);
reset role;
update settings set value = '"yes"' where key = 'governance_broadcast_applies';
set role authenticated;
select governance_command_center() as cc \gset
select t_ok(exists (select 1 from jsonb_array_elements(:'cc'::jsonb -> 'attention') x where x ->> 'kind' = 'Online archive' and x ->> 'title' like '%was due online%'),
            'Seven days after the recording, with the rule confirmed: the late archive is on the list');
select t_ok(not exists (select 1 from jsonb_array_elements(:'cc'::jsonb -> 'attention') x where x ->> 'kind' = 'Confirm'), 'Once it is confirmed, the confirm line goes away');
reset role;
select t_ok(_gov_archive_due('aa000000-0000-0000-0000-000000000001') = current_date - 30 + 7, 'The date is the recording date plus seven days');
set role authenticated;
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(save_recording(:'rec1'::uuid, format('{"online_on": "%s"}', current_date - 31)::jsonb)), 'It cannot have gone online before it was recorded');
select t_ok(t_allowed(save_recording(:'rec1'::uuid, format('{"online_on": "%s"}', current_date - 26)::jsonb)), 'The day it went online is entered by a person');
select set_config('request.jwt.claim.sub', :'DIR', false);
select governance_command_center() as cc \gset
select t_ok(not exists (select 1 from jsonb_array_elements(:'cc'::jsonb -> 'attention') x where x ->> 'kind' = 'Online archive'), 'Once it is online the line is gone');

-- ===== timestamps =====
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(t_allowed(save_mark(:'rec1'::uuid, 'Item', 300, null, 'ac000000-0000-0000-0000-000000000001')), 'An agenda item is marked at a time');
select t_ok(not t_allowed(save_mark(:'rec1'::uuid, 'Item', 5500, null, 'ac000000-0000-0000-0000-000000000003')), 'An item in a closed section cannot be marked on the open recording');
select t_ok(not t_allowed(save_mark(:'rec1'::uuid, 'Item', 300, null, 'ac000000-0000-0000-0000-000000000004')), 'An item from another meeting cannot be marked');
select t_ok(not t_allowed(save_mark(:'rec1'::uuid, 'Note', 9000, null, null, null, 'Past the end')), 'A mark must fall inside the recording');
select t_ok(not t_allowed(save_mark(:'rec1'::uuid, 'Closed session', 200, 100)), 'A closed range ends after it starts');
select t_ok(not t_allowed(save_mark(:'rec1'::uuid, 'Motion', 900, null, null, 'bc000000-0000-0000-0000-000000000002')), 'A struck motion cannot be marked');
select t_ok(t_allowed(save_mark(:'rec1'::uuid, 'Motion', 900, null, null, 'bc000000-0000-0000-0000-000000000001')), 'A recorded motion is marked at a time');
select t_ok(not t_allowed(save_mark(:'rec1'::uuid, 'Note', 50)), 'A note says what it is about');

-- ===== a transcript from a caption file =====
select jsonb_build_array(
  jsonb_build_object('start', 0, 'end', 10, 'speaker', 'President', 'text', 'Good evening. The regular meeting is called to order.'),
  jsonb_build_object('start', 300, 'end', 340, 'speaker', 'Superintendent', 'text', 'The bus routing contract comes with a recommendation.'),
  jsonb_build_object('start', 901.5, 'end', 920, 'text', '<v Trustee>I move to approve the award.</v>'),
  jsonb_build_object('start', 5390, 'end', 5410, 'text', 'We now go into closed session. The secret lease terms follow.'),
  jsonb_build_object('start', 5800, 'end', 5830, 'speaker', 'Trustee', 'text', 'The confidential salary figure is discussed.'),
  jsonb_build_object('start', 6890, 'end', 6910, 'text', 'The Board returns to open session.'),
  jsonb_build_object('start', 6950, 'end', 6990, 'text', 'The Board is back in open session. The vote on the lease follows.'),
  jsonb_build_object('start', 7000, 'end', 7010, 'text', '   ')) as cues \gset
select t_ok(not t_allowed(load_transcript(:'rec2'::uuid, :'cues'::jsonb, 'WebVTT')), 'A meeting with a closed section needs the closed range marked, or a person''s word that the recording stops there');
select t_ok(not t_allowed(load_transcript(:'rec1'::uuid, '[{"start": 5, "end": 2, "text": "backwards"}]'::jsonb, 'WebVTT')) , 'Without a closed range marked on it, rec1 also needs the same word');
select t_ok(t_allowed(save_mark(:'rec1'::uuid, 'Closed session', 5400, 6900, null, null, 'Closed session (personnel)')), 'A person marks where the closed session runs');
select t_ok(not t_allowed(load_transcript(:'rec1'::uuid, '[{"start": 5, "end": 2, "text": "backwards"}]'::jsonb, 'WebVTT')), 'A caption with an end before its start is refused, and nothing is loaded');
select t_ok(not t_allowed(load_transcript(:'rec1'::uuid, '[]'::jsonb, 'WebVTT')), 'An empty file is refused');
select load_transcript(:'rec1'::uuid, :'cues'::jsonb, 'WebVTT', 'Exported from the meeting host (test)') as lt \gset
select t_ok(t_allowed(:'lt'::jsonb) and (:'lt'::jsonb ->> 'cues')::int = 4 and (:'lt'::jsonb ->> 'left_out')::int = 3 and (:'lt'::jsonb ->> 'blank')::int = 1,
            'Four captions kept; three inside the closed range left out and counted; one blank skipped');
reset role;
select t_ok(not exists (select 1 from transcript_segments where body ilike '%secret%' or body ilike '%salary%' or original_body ilike '%secret%' or original_body ilike '%salary%'),
            'Nothing said inside the closed range is stored anywhere');
select t_ok((select body from transcript_segments where body like '%approve the award%') = 'I move to approve the award.', 'Caption markup is stripped');
set role authenticated;

-- ===== search =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select search_transcripts('bus routing') as s1 \gset
select t_ok(jsonb_array_length(:'s1'::jsonb -> 'hits') = 1 and (:'s1'::jsonb -> 'hits' -> 0 ->> 'start')::numeric = 300 and :'s1'::jsonb -> 'hits' -> 0 ->> 'item' = 'Contract award: routing software',
            'Search finds the caption, its time, and the agenda item it was said under');
select t_ok(jsonb_array_length(search_transcripts('secret lease') -> 'hits') = 0 and jsonb_array_length(search_transcripts('salary') -> 'hits') = 0, 'Closed-session words are not searchable');
select t_ok((search_transcripts('a') ->> 'too_short')::boolean and jsonb_array_length(search_transcripts('a') -> 'hits') = 0, 'A one-letter search returns nothing');
select t_ok(jsonb_array_length(search_transcripts('lease', 'aa000000-0000-0000-0000-000000000002') -> 'hits') = 0, 'A search can be limited to one meeting');
select governance_recording(:'rec1'::uuid) as rr \gset
select t_ok(jsonb_array_length(:'rr'::jsonb -> 'segments') = 4 and (:'rr'::jsonb -> 'recording' ->> 'closed_marked')::boolean and (:'rr'::jsonb -> 'transcript' ->> 'left_out')::int = 3,
            'The recording page gets four captions, says a closed range is marked, and says three were left out');

-- ===== corrections keep the original =====
select set_config('request.jwt.claim.sub', :'SAM', false);
select (:'rr'::jsonb -> 'segments' -> 1 ->> 'id') as seg \gset
select t_ok(not t_allowed(correct_segment(:'seg'::uuid, '   ')), 'A caption cannot be emptied');
select t_ok(t_allowed(correct_segment(:'seg'::uuid, 'The bus routing contract comes with a recommendation to renew.')), 'A person corrects a caption');
reset role;
select t_ok((select edited and original_body = 'The bus routing contract comes with a recommendation.' and body like '%to renew.' from transcript_segments where id = :'seg'::uuid), 'The caption as loaded is kept beside the correction');
set role authenticated;

-- ===== a closed range marked after captions were loaded blanks them =====
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(t_allowed(load_transcript(:'rec2'::uuid, :'cues'::jsonb, 'WebVTT', null, true)), 'With a person''s word that the recording stops at closed session, captions load');
select t_ok((select count(*) from jsonb_array_elements(governance_recording(:'rec2'::uuid) -> 'segments')) = 7, 'All seven captions are there, closed-session words included, because nothing was marked');
select save_mark(:'rec2'::uuid, 'Closed session', 5400, 6900, null, null, 'Closed session (personnel)') as sm \gset
select t_ok(t_allowed(:'sm'::jsonb) and (:'sm'::jsonb ->> 'blanked')::int = 3, 'Marking the range afterwards blanks the three captions inside it');
reset role;
select t_ok(not exists (select 1 from transcript_segments g join meeting_transcripts t on t.id = g.transcript where t.recording = :'rec2'::uuid and (g.body ilike '%secret%' or g.original_body ilike '%salary%')), 'Their text is gone, original included');
select t_ok((select cues = 4 and left_out = 3 from meeting_transcripts where recording = :'rec2'::uuid and status = 'Current'), 'The transcript counts four kept and three left out');
select g.id as blanked from transcript_segments g join meeting_transcripts t on t.id = g.transcript where t.recording = :'rec2'::uuid and g.withheld limit 1 \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(correct_segment(:'blanked'::uuid, 'Put it back')), 'A caption left out for a closed session cannot be corrected back in');

-- ===== a new load replaces the transcript; the earlier one is never shown =====
select t_ok(t_allowed(load_transcript(:'rec1'::uuid, '[{"start": 1, "end": 4, "text": "A shorter file."}]'::jsonb, 'SubRip')), 'A caption file can be loaded again');
reset role;
select t_ok((select count(*) filter (where status = 'Current') = 1 and count(*) filter (where status = 'Replaced') = 1 from meeting_transcripts where recording = :'rec1'::uuid), 'One transcript is current; the earlier one is kept, marked replaced');
set role authenticated;
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not exists (select 1 from jsonb_array_elements(search_transcripts('bus routing') -> 'hits') x where x ->> 'recording' = :'rec1') and exists (select 1 from jsonb_array_elements(search_transcripts('shorter file') -> 'hits') x where x ->> 'recording' = :'rec1'),
            'The replaced transcript is not searched; the new one is');

-- ===== striking a mark =====
select set_config('request.jwt.claim.sub', :'SAM', false);
select (governance_recording(:'rec1'::uuid) -> 'marks') as mk \gset
select (select x ->> 'id' from jsonb_array_elements(:'mk'::jsonb) x where x ->> 'kind' = 'Closed session') as cmark \gset
select (select x ->> 'id' from jsonb_array_elements(:'mk'::jsonb) x where x ->> 'kind' = 'Item') as imark \gset
select t_ok(not t_allowed(strike_mark(:'cmark'::uuid, 'Marked the wrong minutes.')), 'A Specialist cannot strike a closed-session range: it is what keeps closed speech out');
select t_ok(not t_allowed(strike_mark(:'imark'::uuid, 'short')), 'A reason is needed to strike a mark');
select t_ok(t_allowed(strike_mark(:'imark'::uuid, 'Marked at the wrong time.')), 'A Specialist can strike an item mark');
select set_config('request.jwt.claim.sub', :'MGR', false);
select t_ok(t_allowed(strike_mark(:'cmark'::uuid, 'Marked the wrong minutes.')) and (strike_mark(:'cmark'::uuid, 'Marked again by mistake.') ->> 'reason') like '%already struck%', 'A Manager can strike it, and a second strike is refused');

-- ===== the records of closed meetings =====
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(governance_closed_records() is null, 'A Specialist sees neither the closed-meeting records nor the log');
select t_ok(not t_allowed(file_closed_record('ab000000-0000-0000-0000-000000000003', 'Certified agenda', repeat('a', 64), 'Sealed envelope, Board Services safe')), 'A Specialist cannot file a closed-meeting record');
select set_config('request.jwt.claim.sub', :'MGR', false);
select t_ok(not t_allowed(file_closed_record('ab000000-0000-0000-0000-000000000001', 'Certified agenda', repeat('a', 64), 'Safe')), 'The record belongs to a closed section');
select t_ok(not t_allowed(file_closed_record('ab000000-0000-0000-0000-000000000003', 'Minutes', repeat('a', 64), 'Safe')), 'It is a certified agenda or a recording');
select t_ok(not t_allowed(file_closed_record('ab000000-0000-0000-0000-000000000003', 'Certified agenda', 'not a hash', 'Safe')), 'The fingerprint must be a SHA-256');
select t_ok(not t_allowed(file_closed_record('ab000000-0000-0000-0000-000000000003', 'Certified agenda', repeat('a', 64), '  ')), 'It says where the original is kept');
select t_ok(file_closed_record('ab000000-0000-0000-0000-000000000003', 'Certified agenda', repeat('a', 64), 'Safe', current_date) ->> 'reason' like '%at least two years%', 'It cannot be kept for less than two years after the meeting');
select file_closed_record('ab000000-0000-0000-0000-000000000003', 'Certified agenda', repeat('a', 64), 'Sealed envelope, Board Services safe (test)') as fc \gset
select t_ok(t_allowed(:'fc'::jsonb) and (:'fc'::jsonb ->> 'kept_until')::date = (current_date - 30 + interval '2 years')::date, 'A Manager files it; the kept-until date defaults to two years after the meeting');
select :'fc'::jsonb ->> 'id' as crec \gset
select t_ok(not t_allowed(file_closed_record('ab000000-0000-0000-0000-000000000003', 'Certified agenda', repeat('b', 64), 'Safe')), 'A second record of the same kind for the section is refused');
select governance_closed_records() as cr \gset
select t_ok(not (:'cr'::jsonb ->> 'can_read')::boolean and :'cr'::jsonb -> 'log' = '[]'::jsonb and position('Sealed envelope' in :'cr'::text) = 0 and position(repeat('a', 64) in :'cr'::text) = 0,
            'A Manager sees that the record is filed, but not where it is kept, not its fingerprint, and not the log');
select t_ok(not t_allowed(open_closed_record(:'crec'::uuid, 'Checking the envelope for the audit')), 'A Manager cannot open it');
select t_ok(not t_allowed(change_closed_record(:'crec'::uuid, format('{"kept_until": "%s"}', current_date)::jsonb)), 'The kept-until date cannot be moved earlier');
select t_ok(t_allowed(change_closed_record(:'crec'::uuid, format('{"kept_until": "%s"}', (current_date + interval '5 years')::date)::jsonb)), 'It can be moved later');
select t_ok(not t_allowed(change_closed_record(:'crec'::uuid, '{"action_pending": true}')), 'Marking an action pending needs a note');
select t_ok(t_allowed(change_closed_record(:'crec'::uuid, '{"action_pending": true, "action_note": "A complaint about the meeting was filed (test)."}')), 'An action about the meeting is marked pending');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(not t_allowed(open_closed_record(:'crec'::uuid, 'look')), 'A reason is needed to open it');
select open_closed_record(:'crec'::uuid, 'Counsel asked to confirm the envelope is sealed') as oc \gset
select t_ok(t_allowed(:'oc'::jsonb) and :'oc'::jsonb ->> 'kept_at' like 'Sealed envelope%' and :'oc'::jsonb ->> 'sha256' = repeat('a', 64) and (:'oc'::jsonb ->> 'action_pending')::boolean, 'A Director opens it and sees where it is kept and its fingerprint');
select governance_closed_records() as cr \gset
select t_ok((:'cr'::jsonb ->> 'can_read')::boolean and jsonb_array_length(:'cr'::jsonb -> 'log') = 4
            and (select array_agg(x ->> 'action' order by x ->> 'action') from jsonb_array_elements(:'cr'::jsonb -> 'log') x) = array['Changed', 'Changed', 'Filed', 'Opened']
            and (select x ->> 'purpose' from jsonb_array_elements(:'cr'::jsonb -> 'log') x where x ->> 'action' = 'Opened') = 'Counsel asked to confirm the envelope is sealed',
            'The log has what was filed, what changed, and who opened it and why');
select governance_command_center() as cc \gset
select t_ok(not exists (select 1 from jsonb_array_elements(:'cc'::jsonb -> 'attention') x where x ->> 'kind' = 'Closed meeting') and (:'cc'::jsonb -> 'recordings' ->> 'closed_missing')::int = 0,
            'With the record filed, the closed section leaves the attention list');
reset role;
select t_ok((select count(*) from closed_session_log where record = :'crec'::uuid) = 4, 'Every look and every change is a row in the log');
do $$ declare ok boolean := false; begin
  begin delete from closed_session_records where section = 'ab000000-0000-0000-0000-000000000003'; exception when sqlstate 'P0001' then ok := true; end;
  perform t_ok(ok, 'The database refuses to delete a closed-meeting record while it must be kept');
  ok := false;
  begin update closed_session_log set purpose = 'edited'; exception when sqlstate 'P0001' then ok := true; end;
  perform t_ok(ok, 'The access log cannot be edited');
  ok := false;
  begin delete from closed_session_log; exception when sqlstate 'P0001' then ok := true; end;
  perform t_ok(ok, 'The access log cannot be deleted');
end $$;

-- ===== the gate in front of any transcription provider =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(governance_transcription_gate()) and governance_transcription_gate() ->> 'reason' like 'No transcription provider is connected%', 'No provider is connected: the gate is closed and says to load a caption file');
select t_ok(not t_allowed(governance_transcription_gate('closed_session_audio')) and governance_transcription_gate('closed_session_audio') ->> 'reason' like '%never sent%', 'Closed-session material is refused');
select t_ok(not t_allowed(governance_transcription_gate('anything else')), 'Any other kind of material is refused');
reset role;
update settings set value = '"claude_mcp"' where key = 'governance_transcription_provider';
set role authenticated;
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(governance_transcription_gate()) and governance_transcription_gate() ->> 'reason' like '%System Architect%' and governance_transcription_gate() ->> 'reason' like '%ai.connectors%',
            'A provider is named but neither key is turned: refused for both reasons');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select set_lms_connection('claude_mcp', true, '{"vendor":"Anthropic","model":"claude"}');
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(governance_transcription_gate()) and governance_transcription_gate() ->> 'reason' like '%ai.connectors%' and governance_transcription_gate() ->> 'reason' not like '%System Architect%',
            'The Architect''s key alone is not enough');
select set_config('request.jwt.claim.sub', :'SUPT', false);
select assign_legal_role('records_management_officer', :'DANA', 'Board minutes item 7');
select set_config('request.jwt.claim.sub', :'COO', false);
select (propose_legal_change('ai.connectors', '{"claude_mcp":{"data":["open_meeting_audio"]}}', 'Approve the connector for open-meeting audio', 'CTO memo')) ->> 'id' as pc \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select approve_legal_change(:'pc', 'records_management_officer');
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(t_allowed(governance_transcription_gate()), 'Both keys turned, for open-meeting audio: the gate opens');
select t_ok(not t_allowed(governance_transcription_gate('closed_session_audio')), 'and closed-session material is still refused');
select t_ok(not t_allowed(connection_check('claude_mcp', '{closed_session_audio}')), 'and the policy does not list closed-session audio for it either');
reset role;
