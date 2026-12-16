-- The outbound gate's database half (0231): the provider list, the district's own model server, which key a server
-- function may read, and what the screen leaves in the district's AI log.
-- Run: core/tests/run.sh core/tests/ai_outbound.test.sql
\set SAM  '00000000-0000-0000-0000-000000000002'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set A    'a0000000-0000-0000-0000-000000000001'
\set B    'b0000000-0000-0000-0000-00000000000b'
\set BEN  'b0000000-0000-0000-0000-0000000000b2'
select set_config('k12.sis_key', 'test-key-test-key-test-key-test-key-0231', false) is not null as ok \gset

-- ===== The provider list (R3), the same as outbound.js =====
select t_ok(_ai_host_ok('https://api.anthropic.com/v1/messages') and _ai_host_ok('https://api.openai.com/v1') and _ai_host_ok('https://my-district.openai.azure.com/openai/v1'),
            'Anthropic, OpenAI and a district''s Azure OpenAI are on the list');
select t_ok(not _ai_host_ok('http://api.openai.com/v1') and not _ai_host_ok('https://api.openai.com:8443/v1') and not _ai_host_ok('https://user:pw@api.openai.com/v1')
        and not _ai_host_ok('https://openai.azure.com/') and not _ai_host_ok('https://api.openai.com.evil.example/v1') and not _ai_host_ok('https://models.example.test/v1'),
            'Not over http, not another port, no password in the address, no look-alike, nothing off the list');
select t_ok(_ai_host_ok('http://10.0.0.5:11434', true) and _ai_host_ok('http://ollama:11434', true) and _ai_host_ok('https://llm.district.example/v1', true),
            'The district''s own server: http on its own network, or https');
select t_ok(not _ai_host_ok('http://llm.district.example', true) and not _ai_host_ok('https://api.openai.com/v1', true) and not _ai_host_ok('http://169.254.169.254.evil.example', true),
            'Not plain http across the internet, and an AI company''s address is never the district''s own server');

-- ===== District B, with its own key =====
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second');
select set_config('k12.org', :'B', false);
insert into auth.users (id, is_anonymous) values (:'BEN', false);
insert into people (id, auth_user_id, full_name, title, level) values (:'BEN', :'BEN', 'Ben Byrd', 'HVAC Technician', 2);
insert into ai_district_keys (provider, model, key_cipher, last4) values ('openai', 'gpt-b', sis_encrypt('fake-key-for-district-b-000000000000-B0B0'), 'B0B0');
select set_config('k12.org', '', false);

-- ===== District A: its key and its own server =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select ai_route() as r \gset
select t_ok(t_allowed(:'r'::jsonb) and (:'r'::jsonb ->> 'org')::uuid = :'A' and not (:'r'::jsonb #>> '{district,has_key}')::boolean and not (:'r'::jsonb #>> '{internal,set}')::boolean,
            'The service learns Tom''s district from the database: no key, no server yet');
select t_ok((:'r'::jsonb #>> '{personal,allowed}')::boolean and not (:'r'::jsonb #>> '{personal,has_key}')::boolean, 'Personal keys are allowed unless the district turns them off; Tom has none yet');
select t_ok(:'r'::jsonb::text not like '%fake-key%', 'The route never carries a key');
select t_ok(not t_allowed(ai_internal_server_save('http://10.0.0.5:11434', 'llama3.1')), 'A technician can''t declare the district''s model server');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000ff', false);
select t_ok(not t_allowed(ai_route()), 'Someone with no person record in the district gets no route');

select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(ai_internal_server_save('https://api.openai.com/v1', 'gpt-4o', 'openai')), 'OpenAI''s address can''t be declared as the district''s own server');
select t_ok(not t_allowed(ai_internal_server_save('http://llm.district.example', 'llama3.1')), 'Nor plain http across the internet');
select t_ok((ai_internal_server_save('http://10.0.0.5:11434', 'llama3.1') ->> 'set')::boolean, 'The Superintendent declares the district''s own server');
select t_ok((ai_district_key_save('anthropic', 'claude-test', 'fake-key-for-district-a-000000000000-A1A1') ->> 'last4') = 'A1A1', 'and saves the district''s key');
select t_ok(not has_table_privilege('authenticated', 'ai_internal_servers', 'select'), 'Staff can''t read the server table');
do $$ begin perform ai_key_for_call(current_org(), current_person_id(), 'district'); raise exception 'callable';
exception when insufficient_privilege then perform t_ok(true, 'A signed-in person can''t call the service''s key reader'); end $$;
do $$ begin perform ai_my_key(); raise exception 'callable';
exception when insufficient_privilege then perform t_ok(true, 'nor read a saved personal key from the browser (K12-SEC-032)'); end $$;

-- ===== Which key the service may read (R2) =====
reset role;
select t_ok((ai_key_for_call(:'A', :'TOM', 'district') ->> 'key') = 'fake-key-for-district-a-000000000000-A1A1', 'For Tom, the service reads District A''s key');
select t_ok((ai_key_for_call(:'A', :'TOM', 'internal') ->> 'url') = 'http://10.0.0.5:11434', 'and District A''s own server');
select t_ok(ai_key_for_call(:'B', :'TOM', 'district') is null, 'Naming District B for Tom reads nothing: he is not in District B');
select t_ok(ai_key_for_call(:'A', :'BEN', 'district') is null, 'Naming District A for Ben reads nothing');
select t_ok((ai_key_for_call(:'B', :'BEN', 'district') ->> 'key') = 'fake-key-for-district-b-000000000000-B0B0', 'Ben gets District B''s key, and only that one');
select t_ok(ai_key_for_call(:'A', :'TOM', 'personal') is null, 'No personal key is read while he has none');
select set_config('k12.org', :'A', false);
select t_ok(exists (select 1 from audit_log where action = 'ai.district_key.used' and actor = :'TOM'), 'Each read is in the audit log, under the person it was for');
select t_ok(_sis_cipher((select key_cipher from ai_district_keys where org_id = :'A')) = 9, 'Keys are sealed with AES-256');
select set_config('k12.org', '', false);

-- ===== What the screen did, in the AI log =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(ai_outbound_note('wo-help', 'Anthropic', 'claude-test', 'external', 'api.anthropic.com', 'Removed', '{}', '{"phone": 1, "email": 2}')), 'The service records what it removed');
select t_ok(t_allowed(ai_outbound_note('pir-assist', 'OpenAI', 'gpt-x', 'external', 'api.openai.com', 'Refused', '{student_record}', '{}')), 'and what it refused');
select t_ok(not t_allowed(ai_outbound_note('x', null, null, 'elsewhere', null, 'Sent')), 'A made-up destination is not a screen result');
reset role;
select t_ok((select reasons #> '{0,removed}' from ai_use_log where use_case = 'wo-help' and action = 'outbound.removed') = '{"phone": 1, "email": 2}'::jsonb,
            'The log keeps counts');
select t_ok((select outcome = 'Denied' and data_categories = '{student_record}' from ai_use_log where action = 'outbound.refused'), 'A refusal is logged as denied, with its class');

-- ===== Personal keys: allowed by default, allow-listed, and a district can turn them off =====
select set_config('k12.org', :'A', false);
select t_ok(_ai_personal_on(), 'Personal keys are allowed by default (founder, 2026-12-16)');
insert into settings (key, value, basis) select 'ai_personal_keys', '"off"', 'Test' where not exists (select 1 from settings where key = 'ai_personal_keys');
update settings set value = '"off"' where key = 'ai_personal_keys';
select t_ok(not _ai_personal_on(), 'A district can turn them off');
select set_config('k12.org', '', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(ai_my_key_save('openai', 'gpt-own', 'fake-key-for-tests-0000000000000000-O1x2')), 'While off, no one can save a personal key');
reset role;
select set_config('k12.org', :'A', false);
update settings set value = '"allowed"' where key = 'ai_personal_keys';
select set_config('k12.org', '', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(ai_my_key_save('openai', 'gpt-own', 'fake-key-for-tests-0000000000000000-O1x2', 'https://models.example.test/v1')), 'A personal key for a server off the list is refused (K12-SEC-033)');
select t_ok(t_allowed(ai_my_key_save('openai', 'gpt-own', 'fake-key-for-tests-0000000000000000-O1x2')), 'Tom saves his own OpenAI key');
reset role;
select t_ok((ai_key_for_call(:'A', :'TOM', 'personal') ->> 'key') = 'fake-key-for-tests-0000000000000000-O1x2', 'and the service may read it for him');
select t_ok(ai_key_for_call(:'B', :'TOM', 'personal') is null, 'never under another district');
select set_config('k12.org', :'A', false);
update settings set value = '"off"' where key = 'ai_personal_keys';
select set_config('k12.org', '', false);
select t_ok(ai_key_for_call(:'A', :'TOM', 'personal') is null, 'Once the district turns them off, his saved key is no longer read');
select set_config('k12.org', :'A', false);
update settings set value = '"allowed"' where key = 'ai_personal_keys';
select set_config('k12.org', '', false);

-- ===== Names of the district's own people (R7, "Fix names first") =====
select set_config('k12.org', :'A', false);
insert into students (local_id, first_name, last_name, birth_date) values ('A-0231-1', 'Zinnia', 'Quillfeather', '2012-03-04');
insert into guardians (full_name, email) values ('Odalys Marisol Feverwick', 'odalys.f@example.test');
select set_config('k12.org', :'B', false);
insert into students (local_id, first_name, last_name, birth_date) values ('B-0231-1', 'Thaddeus', 'Ormsby', '2011-05-06');
select set_config('k12.org', '', false);
\set TXT 'ZINNIA QUILLFEATHER asked; Quillfeather, Zinnia was out. Odalys Feverwick called. Ben Byrd and Thaddeus Ormsby too. Travis High chiller.'
set role service_role;
select t_ok(ai_names_in_text(:'A', :'TXT') = '{"odalys feverwick","quillfeather zinnia","zinnia quillfeather"}',
            'District A''s student and guardian are found, in any case, last-first, and first-last of a middle name');
select t_ok(ai_names_in_text(:'B', :'TXT') = '{"ben byrd","thaddeus ormsby"}', 'District B''s check finds only District B''s people');
select t_ok(ai_names_in_text(:'A', 'Travis High chiller, Room 214, Lakeview MS') = '{}', 'Nothing comes back when no person of the district is named');
select t_ok(ai_names_in_text(null, :'TXT') = '{}' and ai_names_in_text(:'A', '') = '{}', 'No district or no text: nothing');
reset role;
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
do $$ begin perform ai_names_in_text('a0000000-0000-0000-0000-000000000001', 'Zinnia Quillfeather'); perform t_ok(false, 'A signed-in person ran the name check');
exception when insufficient_privilege then perform t_ok(true, 'A signed-in person can''t use the name check to learn who is enrolled'); end $$;
reset role;
