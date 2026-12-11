-- fixture: none
-- Student-field encryption at AES-256 (0207): new writes, older AES-128 rows still readable, and the owner's re-encrypt.
\i stacks/student/tests/sis_fixture.sql
insert into discipline_codes (kind, code, label) values ('behavior', 'B1', 'Classroom disruption');

-- New writes are AES-256 and read back.
select t_ok(_sis_cipher(sis_encrypt('Speech impairment')) = 9, 'sis_encrypt writes AES-256');
select t_ok(extensions.pgp_sym_decrypt(sis_encrypt('Speech impairment'), _sis_key()) = 'Speech impairment', 'and it reads back with the district key');

set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select report_incident(:'RBE', now() - interval '1 hour', 'B1', 'Ava threw a chair across the room.',
  jsonb_build_array(jsonb_build_object('student', :'AVA', 'role', 'involved'))) ->> 'id' as inc \gset
reset role;
select t_ok((select _sis_cipher(narrative_enc) from discipline_incidents where id = :'inc') = 9, 'A referral narrative is stored as AES-256');

-- A field written before 0207 (AES-128, SHA-1 key step) still reads, with no change to the readers.
update discipline_incidents set narrative_enc = extensions.pgp_sym_encrypt('Older narrative, written at AES-128.', _sis_key()) where id = :'inc';
select t_ok((select _sis_cipher(narrative_enc) from discipline_incidents where id = :'inc') = 7, 'The older field is AES-128');
select t_ok((select extensions.pgp_sym_decrypt(narrative_enc, _sis_key()) from discipline_incidents where id = :'inc') = 'Older narrative, written at AES-128.', 'and still reads back');

-- The owner's re-encrypt: counts first, rewrites only when asked, and keeps the text.
select t_ok((sis_reencrypt_aes256() -> 'older_fields' ->> 'discipline_incidents.narrative_enc')::int = 1, 'A dry run counts the older field');
select t_ok((select _sis_cipher(narrative_enc) from discipline_incidents where id = :'inc') = 7, 'and changes nothing');
select t_ok((sis_reencrypt_aes256(true) ->> 'rewritten')::int = 1, 'Applied, it rewrites the older field');
select t_ok((select _sis_cipher(narrative_enc) from discipline_incidents where id = :'inc') = 9
  and (select extensions.pgp_sym_decrypt(narrative_enc, _sis_key()) from discipline_incidents where id = :'inc') = 'Older narrative, written at AES-128.',
  'The field is now AES-256 with the same text');
select t_ok(sis_reencrypt_aes256() -> 'older_fields' = '{}'::jsonb, 'A second dry run finds nothing left');
select t_ok((select count(*) from audit_log where action = 'sis.reencrypt_aes256') = 1, 'The re-encrypt is in the audit log');
select t_ok(current_setting('k12.org', true) = 'a0000000-0000-0000-0000-000000000001', 'The session''s district is put back afterwards');

-- The district's seal key (0206) is sealed the same way, and still opens for the signatures function.
select signature_seal_identity_save(current_org(), 'Test district document seal', '-----BEGIN CERTIFICATE-----
test', '-----BEGIN PRIVATE KEY-----
test
-----END PRIVATE KEY-----', repeat('a', 64), now() + interval '1 year');
select t_ok((select _sis_cipher(key_cipher) from sig_seal_identities where org_id = current_org()) = 9, 'The seal key is stored as AES-256');
select t_ok(signature_seal_identity(current_org()) ->> 'key_pem' like '-----BEGIN PRIVATE KEY-----%', 'and opens for the signatures function');

-- Every encrypted column the re-encrypt knows about exists, so a renamed column can't be skipped quietly.
select t_ok(not exists (select 1 from _sis_encrypted_columns() c
  where not exists (select 1 from information_schema.columns i where i.table_schema = 'public' and i.table_name = c.tbl and i.column_name = c.col and i.data_type = 'bytea')),
  'Every listed encrypted column exists');
select t_ok(not exists (select 1 from information_schema.columns i where i.table_schema = 'public' and i.data_type = 'bytea' and (i.column_name like '%\_enc' or i.column_name = 'key_cipher')
  and not exists (select 1 from _sis_encrypted_columns() c where c.tbl = i.table_name and c.col = i.column_name)),
  'Every *_enc and key_cipher column is on the re-encrypt list');

select t_ok(not has_function_privilege('authenticated', 'sis_reencrypt_aes256(boolean)', 'execute')
  and not has_function_privilege('anon', 'sis_reencrypt_aes256(boolean)', 'execute')
  and not has_function_privilege('authenticated', '_sis_cipher(bytea)', 'execute'), 'No browser role can run the re-encrypt');
