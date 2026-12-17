-- Work orders, part two (0229): a note before closing, the district's AI key, and help on a work order.
-- Run: core/tests/run.sh stacks/facilities/tests/work_order_help.test.sql
\set SAM  '00000000-0000-0000-0000-000000000002'
\set OWEN '00000000-0000-0000-0000-000000000004'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAUL '00000000-0000-0000-0000-000000000010'
select set_config('k12.sis_key', 'test-key-test-key-test-key-test-key-0002', false) is not null as ok \gset
set role authenticated;

-- ----- A note before closing -----
select set_config('request.jwt.claim.sub', :'MIKE', false);
select (create_work_order('No heat in room 204', 'Teacher reports a cold room', 'RBE', 'RTU-3', 'High', null, 'Web form', :'TOM')) ->> 'id' as wo \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(update_work_order(:'wo', 'In progress')), 'The technician starts it');
select update_work_order(:'wo', 'Completed') as r \gset
select t_ok(not t_allowed(:'r'::jsonb) and (:'r'::jsonb ->> 'reason') like 'Add a note that says what was done%', 'Closing with no note is refused, and says why');
select t_ok(not t_allowed(update_work_order(:'wo', 'Completed', null, '   ')), 'A blank note is no note');
select t_ok((select status from work_orders where id = :'wo') = 'In progress', 'and the work order stays open');
select t_ok(t_allowed(update_work_order(:'wo', null, null, 'Reset the heat pump breaker; room at 70 in 20 minutes.')), 'The technician saves a note');
select t_ok(t_allowed(update_work_order(:'wo', 'Completed')), 'With a note on the work order, it closes');

select set_config('request.jwt.claim.sub', :'MIKE', false);
select (create_work_order('Door closer leaking', 'Front office', 'RBE', null, 'Low', null, 'Web form', :'TOM')) ->> 'id' as wo2 \gset
select t_ok(t_allowed(update_work_order(:'wo2', 'Completed', null, 'Replaced the closer.')), 'A manager closes with a note in the same step');

-- ----- The district's AI key -----
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((ai_district_key_status() ->> 'allowed')::boolean and not (ai_district_key_status() ->> 'has_key')::boolean
        and not (ai_district_key_status() ->> 'may_set')::boolean, 'Staff see that the district has no key, and that they can''t set one');
select t_ok(not t_allowed(ai_district_key_save('anthropic', 'claude-test', 'fake-key-for-tests-0000000000000000-D1s7')), 'A technician can''t set the district''s key');

select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok((ai_district_key_status() ->> 'may_set')::boolean, 'The Superintendent may set it');
select t_ok(not t_allowed(ai_district_key_save('gemini', 'g1', 'fake-key-for-tests-0000000000000000-D1s7'))
        and not t_allowed(ai_district_key_save('anthropic', 'claude-test', 'short')), 'An unknown provider or a key that is not one is refused');
select t_ok((ai_district_key_save('anthropic', 'claude-test', 'fake-key-for-tests-0000000000000000-D1s7') ->> 'last4') = 'D1s7', 'The district''s key is saved; only its last four come back');
select t_ok(not (ai_district_key_status() ? 'key'), 'The status never holds the key');

-- No signed-in person can read it back: not the table, not the service's reader.
select t_ok(not has_table_privilege('authenticated', 'ai_district_keys', 'select'), 'Staff can''t read the key table');
do $$ begin perform wo_help_key(current_org()); raise exception 'callable'; exception when insufficient_privilege then perform t_ok(true, 'Staff can''t call the service''s key reader'); end $$;
reset role;
select t_ok(exists (select 1 from audit_log where action = 'ai.district_key.set'), 'Setting it is audited');
select t_ok(_sis_cipher((select key_cipher from ai_district_keys limit 1)) = 9, 'The key is sealed with AES-256');
select t_ok((wo_help_key(current_org()) ->> 'key') = 'fake-key-for-tests-0000000000000000-D1s7', 'The service reads it for this district');
select t_ok(wo_help_key('a0000000-0000-0000-0000-00000000ffff') is null, 'and nothing for a district with no key');
set role authenticated;

-- ----- Help on a work order -----
select set_config('request.jwt.claim.sub', :'MIKE', false);
select (create_work_order('Chiller alarm', 'Low refrigerant pressure alarm at 6 AM', 'RBE', 'RTU-3', 'High', null, 'Sensor', :'TOM')) ->> 'id' as wo3 \gset
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(wo_help_input(:'wo3', 'Anthropic', 'claude-test')), 'Someone outside Facilities can''t ask about a work order');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(wo_help_input(:'wo3', 'OpenAI', 'gpt-x')), 'Only the district''s own model may be asked');
select wo_help_input(:'wo3', 'Anthropic', 'claude-test') as h \gset
select t_ok(not t_allowed(:'h'::jsonb) and (:'h'::jsonb ->> 'reason') like 'District AI policy does not allow it%', 'Until the district approves the vendor, policy says no');

-- The district approves Anthropic (as the board would) and records its terms.
reset role;
insert into ai_vendors (name, dpa_reference, district_hosted, zero_retention, trains_on_data, data_residency, notes, recorded_by)
values ('Anthropic', 'Education agreement (test)', false, true, false, 'us', 'Test terms', :'SAM');
insert into legal_config_versions (version, baseline_version, setting_key, status, effective_date, change_reason, impact, proposed_by, decided_at)
values ((select coalesce(max(version), 0) + 1 from legal_config_versions), current_legal_baseline(), 'ai.approved_vendors', 'approved', current_date, 'Test', '{}', :'SAM', current_date);
insert into legal_config_values (version_id, setting_key, value, decision_reference)
values ((select id from legal_config_versions order by version desc limit 1), 'ai.approved_vendors', coalesce(legal_value('ai.approved_vendors'), '[]') || '"Anthropic"', 'Test');
set role authenticated;

select wo_help_input(:'wo3', 'Anthropic', 'claude-test') as h \gset
select t_ok(t_allowed(:'h'::jsonb), 'With the vendor approved, the technician may ask');
select t_ok((:'h'::jsonb #>> '{input,title}') = 'Chiller alarm' and (:'h'::jsonb ->> 'org')::uuid = current_org(), 'The model is told the work order, and the service learns the district');
select t_ok(not (:'h'::jsonb -> 'input' ? 'requested_by') and not (:'h'::jsonb -> 'input' ? 'assigned_to'), 'The model is not told who asked or who is assigned');
select t_ok(exists (select 1 from ai_use_log where use_case = 'drafting' and action = 'troubleshoot' and outcome = 'Allowed'), 'The district''s AI log records it');

-- A person's own key: allowed unless the district turns personal keys off (0254), and only at providers on the list.
reset role;
update settings set value = '"off"' where key = 'ai_personal_keys';
set role authenticated;
select t_ok(not t_allowed(ai_my_key_save('openai', 'gpt-own', 'fake-key-for-tests-0000000000000000-O1x2')), 'With personal keys turned off, none is saved');
reset role;
update settings set value = '"allowed"' where key = 'ai_personal_keys';
set role authenticated;
select t_ok(not t_allowed(wo_help_input(:'wo3', 'OpenAI (own key)', 'gpt-own', true)), 'No own key saved: refused');
select t_ok(not t_allowed(ai_my_key_save('openai', 'gpt-own', 'fake-key-for-tests-0000000000000000-O1x2', 'https://models.example.test/v1')), 'A key that points at a server off the provider list is refused (0254)');
select t_ok(t_allowed(ai_my_key_save('openai', 'gpt-own', 'fake-key-for-tests-0000000000000000-O1x2', 'https://my-district.openai.azure.com/openai/v1')), 'Tom saves a key for his district''s Azure OpenAI');
select t_ok(not t_allowed(wo_help_input(:'wo3', 'OpenAI (own key)', 'gpt-own', true)), 'A key for another server is not used for help');
select t_ok(t_allowed(ai_my_key_save('openai', 'gpt-own', 'fake-key-for-tests-0000000000000000-O1x2')), 'Tom saves an OpenAI key');
select t_ok((wo_help_input(:'wo3', 'OpenAI (own key)', 'gpt-own', true) ->> 'own_key')::boolean, 'His own key may be used');
reset role;
update settings set value = '"off"' where key = 'ai_personal_keys';
set role authenticated;
select t_ok(not t_allowed(wo_help_input(:'wo3', 'OpenAI (own key)', 'gpt-own', true)), 'When the district turns personal keys off, it isn''t');

-- With no district key, the answer says how to set it up.
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not (ai_district_key_remove() ->> 'has_key')::boolean, 'The Superintendent removes the district''s key');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((wo_help_input(:'wo3', 'Anthropic', 'claude-test') ->> 'set_up')::boolean, 'With no key, help says it is not set up yet');
