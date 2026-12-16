-- Visit files and voice notes, and a person's own AI key (0201).
-- Run: core/tests/run.sh stacks/elevate/tests/visit_files.test.sql
-- fixture: none
-- Dates are the district's (_elv_today, America/Chicago), so the test's own dates are too, whatever the runner's clock zone.
set timezone = 'America/Chicago';
select set_config('k12.sis_key', 'test-key-test-key-test-key-test-key-0001', false) is not null as ok \gset
\set DIR '00000000-0000-0000-0000-0000000000a1'
\set SPC '00000000-0000-0000-0000-0000000000a2'
\set PRN '00000000-0000-0000-0000-0000000000b1'
\set TCH '00000000-0000-0000-0000-0000000000b2'
\set TC2 '00000000-0000-0000-0000-0000000000b3'
\set OUT '00000000-0000-0000-0000-0000000000b6'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'TCH'), (:'TC2'), (:'OUT');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dee Marsh', 'Director of Educator Effectiveness', 3, 'dee@district.example'), (:'SPC', :'SPC', 'Sy Boone', 'Appraisal Specialist', 2, 'sy@district.example'),
  (:'PRN', :'PRN', 'Paz Ruiz', 'Principal', 3, 'paz@district.example'), (:'TCH', :'TCH', 'Tia Cole', 'Teacher, grade 4', 1, 'tia@district.example'),
  (:'TC2', :'TC2', 'Ted Shaw', 'Teacher, grade 5', 1, 'ted@district.example'), (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('educator_effectiveness', 'Educator Effectiveness', 'department', 'supt', :'DIR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'educator_effectiveness', 'Director'), (:'SPC', 'educator_effectiveness', 'Specialist'),
  (:'PRN', 'campus_t', 'Director'), (:'TCH', 'campus_t', 'Clerk'), (:'TC2', 'campus_t', 'Clerk');
update authority_rules set department = 'educator_effectiveness' where action like 'elevate.%' and role_min is not null;

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;

-- ===== set up: one T-TESS appraisal taken to a shared summative =====
set role authenticated;
select pg_temp.as_user(:'SPC');
select elevate_framework_adopt('ttess') ->> 'id' as fw \gset
select elevate_framework_save(:'fw', '{"effective_from":"2016-08-01","policy_reference":"DNA(LOCAL)","board_action":"MIN-2016-06-14 item 9"}') is not null as ok \gset
select elevate_cycle_save(null, jsonb_build_object('name', 'This year', 'starts', current_date - 120, 'ends', current_date + 200)) ->> 'id' as cy \gset
select elevate_appraiser_save(jsonb_build_object('person', :'PRN', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate (synthetic)', 'certified_on', current_date - 400)) is not null as ok \gset
select elevate_measure_save(null, jsonb_build_object('name', 'Grade-level unit assessments (synthetic)', 'kind', 'District assessment', 'method', 'Pre-test and post-test on each unit; growth is the change between them.',
  'expected', 'A gain of at least one band between pre-test and post-test.', 'source', 'District assessment platform export')) ->> 'id' as gm \gset
select pg_temp.as_user(:'DIR');
select elevate_framework_approve(:'fw') is not null as ok \gset
select elevate_measure_approve(:'gm') is not null as ok \gset
select pg_temp.as_user(:'SPC');
select elevate_assign(:'cy', :'TCH', :'PRN', :'fw') ->> 'id' as e1 \gset
select elevate_orientation_record(:'TCH', 'T-TESS', current_date - 30) is not null as ok \gset
select pg_temp.as_user(:'PRN');
select elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() - interval '3 hours', 'minutes', 50)) ->> 'id' as o1 \gset
select elevate_evidence_add(jsonb_build_object('observation', :'o1', 'body', 'Students explained their strategies to a partner before sharing with the class.',
  'codes', '["1.1","1.2","1.3","1.4","2.1","2.2","2.3","2.4","2.5","3.1","3.2","3.3","4.1","4.2","4.3","4.4"]'::jsonb)) is not null as ok \gset
select elevate_observation_save(:'o1', jsonb_build_object('feedback', jsonb_build_object('observed',
  'Students planned a fair test in pairs and named the variable they would change. The teacher asked each pair to justify its prediction before starting.'))) is not null as ok \gset
select elevate_evidence_add(jsonb_build_object('observation', :'o1', 'body', 'Pairs recorded results in a shared table and compared them aloud.')) ->> 'id' as v2 \gset

\set ORG 'a0000000-0000-0000-0000-000000000001'
\set SHA1 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
\set SHA2 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'

-- ===== a person's own AI key =====
select t_ok(not (ai_my_key_status() ->> 'has_key')::boolean and (ai_my_key_status() ->> 'district_allows')::boolean, 'No key yet; personal keys are allowed unless the district turns them off (0231)');
reset role;
update settings set value = '"off"' where key = 'ai_personal_keys';
set role authenticated;
select t_ok(not t_allowed(ai_my_key_save('anthropic', 'claude-test', 'fake-key-for-tests-0000000000000000-W1x9')), 'While the district has them off, none is saved');
reset role;
update settings set value = '"allowed"' where key = 'ai_personal_keys';
set role authenticated;
select t_ok(not t_allowed(ai_my_key_save('anthropic', 'claude-x', 'short')) and not t_allowed(ai_my_key_save('gemini', 'g1', 'not-a-real-key-aaaaaaaaaaaaaaa'))
        and not t_allowed(ai_my_key_save('anthropic', 'claude-x', 'not-a-real-key-aaaaaaaaaaaaaaa', 'https://example.test/v1')), 'A key that is not one, an unknown provider, or a server address for Anthropic are refused');
select t_ok((ai_my_key_save('anthropic', 'claude-test', 'fake-key-for-tests-0000000000000000-W1x9') ->> 'last4') = 'W1x9', 'Paz saves her own Anthropic key; only its last four characters come back');
select t_ok(ai_my_key_status()::text not like '%fake-key-for-tests%', 'The status never carries the key');
reset role;
select t_ok((select key_cipher::text not like '%fake-key%' from ai_personal_keys where person = :'PRN'), 'The key is stored encrypted');
select t_ok((ai_key_for_call(:'ORG', :'PRN', 'personal') ->> 'key') = 'fake-key-for-tests-0000000000000000-W1x9' and (ai_key_for_call(:'ORG', :'PRN', 'personal') ->> 'provider') = 'anthropic',
            'The drafting service, with its own key and the district the database named, gets Paz''s key');
select t_ok(ai_key_for_call(:'ORG', :'TCH', 'personal') is null, 'Tia gets no key: a key is its owner''s alone');
select t_ok(ai_key_for_call('a0000000-0000-0000-0000-00000000ffff', :'PRN', 'personal') is null, 'and no key is read under another district');
set role authenticated;
do $$ begin perform ai_my_key(); raise exception 'callable'; exception when insufficient_privilege then perform t_ok(true, 'The browser can no longer read a saved key (K12-SEC-032)'); end $$;
select pg_temp.as_user(:'TCH');
select t_ok(not (ai_my_key_status() ->> 'has_key')::boolean, 'Tia sees no key of her own');
select pg_temp.as_user(:'PRN');
select t_ok((elevate_assist_input(:'o1', 'Dimensions', 'Anthropic (own key)', 'claude-test', true) ->> 'use') = 'model'
        and (elevate_assist_input(:'o1', 'Dimensions', 'Anthropic (own key)', 'claude-test', true) ->> 'own_key')::boolean,
            'With her own key, Paz gets model drafting though the district''s setting keeps its own models off');
select t_ok((elevate_assist_input(:'o1', 'Dimensions', 'Anthropic', 'other-model', true) ->> 'use') = 'rules', 'A model that is not the one she saved does not count as her own');
select t_ok((elevate_assist_input(:'o1', 'Dimensions', 'Anthropic', 'claude-test') ->> 'use') = 'rules', 'Without saying it is her own key, the district''s rules apply');
reset role;
select t_ok((select count(*) from audit_log where action like 'ai.personal_key.%') >= 2, 'Setting and using the key are in the audit log');
update settings set value = '"off"' where key = 'ai_personal_keys';
select t_ok(ai_key_for_call(:'ORG', :'PRN', 'personal') is null, 'When the district turns personal keys off, the service reads none');
set role authenticated;
select t_ok((elevate_assist_input(:'o1', 'Dimensions', 'Anthropic (own key)', 'claude-test', true) ->> 'use') = 'rules'
        and not t_allowed(ai_my_key_save('openai', 'gpt-x', 'not-a-real-key-aaaaaaaaaaaaaaa')), 'When the district turns personal keys off, none is used or saved');
reset role;
update settings set value = '"allowed"' where key = 'ai_personal_keys';
set role authenticated;

-- ===== files on a visit =====
select elevate_visit_file_path(:'o1', :'SHA1', 'pdf') as p1 \gset
select elevate_visit_file_path(:'o1', :'SHA2', 'webm') as p2 \gset
select t_ok(:'p1' = :'ORG' || '/' || :'o1' || '/' || :'SHA1' || '.pdf', 'The server names the place: district, visit, hash');
select t_ok(not t_allowed(elevate_visit_file_add(jsonb_build_object('observation', :'o1', 'kind', 'Attachment', 'name', 'x.pdf', 'path', :'ORG' || '/' || gen_random_uuid() || '/' || :'SHA1' || '.pdf', 'sha256', :'SHA1', 'mime', 'application/pdf', 'bytes', 100))),
            'A file stored anywhere else is refused');
select t_ok(not t_allowed(elevate_visit_file_add(jsonb_build_object('observation', :'o1', 'kind', 'Attachment', 'name', 'x.exe', 'path', :'p1', 'sha256', :'SHA1', 'mime', 'application/x-msdownload', 'bytes', 100))),
            'Only PDFs and photos are attachments');
select elevate_visit_file_add(jsonb_build_object('observation', :'o1', 'kind', 'Attachment', 'name', 'Lesson plan.pdf', 'path', :'p1', 'sha256', :'SHA1', 'mime', 'application/pdf', 'bytes', 20480)) ->> 'id' as f1 \gset
select elevate_visit_file_add(jsonb_build_object('observation', :'o1', 'kind', 'Voice note', 'name', 'Voice note', 'path', :'p2', 'sha256', :'SHA2', 'mime', 'audio/webm;codecs=opus', 'bytes', 90000, 'seconds', 42)) ->> 'id' as f2 \gset
select t_ok(:'f1' <> '' and :'f2' <> '', 'Paz attaches the lesson plan and records a voice note');
select t_ok(t_allowed(elevate_visit_file_transcript(:'f2', 'Pairs compared results aloud; one pair changed its prediction.')) and not t_allowed(elevate_visit_file_transcript(:'f1', 'text')),
            'She types the voice note''s transcript; an attachment has none');
select t_ok(not t_allowed(elevate_transcribe_input(:'f2')) and (elevate_transcribe_input(:'f2') ->> 'reason') like '%voice carries names%', 'No recording is sent to a model: a voice carries names (0203)');
select t_ok(jsonb_array_length(elevate_observation(:'o1') -> 'files') = 2 and (elevate_observation(:'o1') -> 'files' -> 1 ->> 'transcript') like 'Pairs compared%', 'Her visit lists both files');
select t_ok((elevate_assist_input(:'o1', 'Organize notes', 'Anthropic (own key)', 'claude-test', true) -> 'input' -> 'transcripts' ->> 0) like 'Pairs compared%', 'Drafting help can read the transcript');
-- ===== nothing identifying goes to a model (0203) =====
select t_ok(t_allowed(elevate_visit_file_transcript(:'f2', 'Tia Cole asked Ms. Ortiz to call 281-555-0134 or email tia.cole@district.example; Cole used ID 4471209. Paz Ruiz agreed. Ted Shaw watched at Test Elementary.')), 'Paz types a transcript full of names');
select elevate_assist_input(:'o1', 'Organize notes', 'Anthropic (own key)', 'claude-test', true) as sent \gset
select t_ok(:'sent'::jsonb::text !~* '\m(tia|cole|ortiz|paz|ruiz|ted|shaw|elementary|281-555|district\.example|4471209)\M', 'No name, phone, email or ID is in what is sent');
select t_ok((:'sent'::jsonb -> 'input' -> 'transcripts' ->> 0) like 'the teacher asked [name] to call [phone] or email [email]; the teacher used ID [number]. the % agreed. [name] watched at the campus.', 'The visit''s people become their part; others are withheld');
select t_ok((:'sent'::jsonb ->> 'withheld') like 'Names, IDs%', 'Drafting help says what was withheld');
select t_ok(elevate_file_access(:'p1', false) and elevate_file_access(:'p1', true) and elevate_file_removable(:'p1'), 'Paz may read, add and remove while the visit is a draft');
select pg_temp.as_user(:'TCH');
select t_ok(not elevate_file_access(:'p1', false) and elevate_visit_file_path(:'o1', :'SHA1', 'pdf') is null and not t_allowed(elevate_visit_file_transcript(:'f2', 'mine')),
            'Tia cannot read a draft visit''s files, place a file, or write a transcript');
select pg_temp.as_user(:'PRN');
select t_ok(t_allowed(elevate_observation_share(:'o1')), 'Paz shares the visit');
select t_ok(not t_allowed(elevate_visit_file_remove(:'f1')) and not elevate_file_removable(:'p1'), 'A shared visit keeps its files');
select pg_temp.as_user(:'TCH');
select t_ok(elevate_file_access(:'p1', false) and not elevate_file_access(:'p1', true) and jsonb_array_length(elevate_observation(:'o1') -> 'files') = 2, 'Once shared, Tia reads the files, and cannot add one');
select pg_temp.as_user(:'OUT');
select t_ok(not elevate_file_access(:'p1', false), 'Someone with no part in the visit reads nothing');
select pg_temp.as_user(:'SPC');
select t_ok(elevate_evaluation(:'e1') ->> 'role' = 'tracker' and not (elevate_evaluation(:'e1')::text like '%Lesson plan%'), 'The office''s tracking view shows no file');
select t_ok(not elevate_file_access(:'p1', false), 'The office cannot read a visit''s files');

-- ===== removing while a draft =====
select pg_temp.as_user(:'PRN');
select elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Walkthrough', 'started_at', now() - interval '1 hour', 'minutes', 10)) ->> 'id' as o2 \gset
select elevate_visit_file_path(:'o2', :'SHA1', 'jpg') as p3 \gset
select elevate_visit_file_add(jsonb_build_object('observation', :'o2', 'kind', 'Attachment', 'name', 'Board photo.jpg', 'path', :'p3', 'sha256', :'SHA1', 'mime', 'image/jpeg', 'bytes', 5000)) ->> 'id' as f3 \gset
select elevate_visit_file_remove(:'f3') ->> 'path' as gone \gset
select t_ok(:'gone' = :'p3' and jsonb_array_length(elevate_observation(:'o2') -> 'files') = 0, 'A file on a draft is removed by its observer');

-- ===== students are never named (0207) =====
select pg_temp.as_user(:'PRN');
select t_ok((select count(*) from jsonb_array_elements_text(elevate_observation(:'o2') -> 'notes') n where n like '%name a student%') = 0, 'Nothing flags a draft with no student named');
select elevate_observation_save(:'o2', jsonb_build_object('feedback', jsonb_build_object('observed', 'Tia Cole asked a question; the student Maria answered first and Jaylen explained his method.'))) ->> 'id' as ok \gset
select t_ok(exists (select 1 from jsonb_array_elements_text(elevate_observation(:'o2') -> 'notes') n where n like '%name a student ("Maria")%'), 'The check flags a likely student name, and says to write "a student"');
select elevate_observation_save(:'o2', jsonb_build_object('feedback', jsonb_build_object('observed', 'Tia asked a question; a student answered first and another explained a method. She said to compare.'))) ->> 'id' as ok \gset
select t_ok((select count(*) from jsonb_array_elements_text(elevate_observation(:'o2') -> 'notes') n where n like '%name a student%') = 0, 'A staff member''s name or a pronoun is not flagged');

-- ===== records =====
reset role;
select t_ok((select count(*) from elv_retention_map where table_name = 'elv_visit_files') = 2
        and (select series_number from elv_retention_map where record = 'visit_file') = 'SD3575-05c', 'A file on an appraisal visit is what the appraiser recorded (SD3575-05c); on a coaching visit, the default rules');
select _elv_classify(:'e1') > 0 as ok \gset
select t_ok(exists (select 1 from record_classifications where table_name = 'elv_visit_files' and record_id = :'f1' and series_number = 'SD3575-05c'), 'Classifying the appraisal classifies its visit files');
select t_ok(has_table_privilege('authenticated', 'elv_visit_files', 'select') = false and has_table_privilege('authenticated', 'ai_personal_keys', 'select') = false, 'Neither table is readable from the browser');
