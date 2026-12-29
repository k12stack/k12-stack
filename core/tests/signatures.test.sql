-- Core › Signatures (0204): a draft, signing order, identity checks, consent, signing, the hash chain, sealing and Verify.
-- Run: core/tests/run.sh core/tests/signatures.test.sql
\set CORA '00000000-0000-0000-0000-000000000003'
\set OWEN '00000000-0000-0000-0000-000000000004'
\set CARL '00000000-0000-0000-0000-000000000007'
\set TESS '00000000-0000-0000-0000-000000000013'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set ORG  'a0000000-0000-0000-0000-000000000001'
select set_config('k12.org', :'ORG', false);
update people set email = 'owen@district.example' where id = :'OWEN';
update people set email = 'tess@district.example' where id = :'TESS';
update organizations set kind = 'district' where id = :'ORG';
-- The link a recipient was emailed, newest first (tests read it the way a signer would).
create function t_link(p_email text) returns text language sql security definer set search_path = public as $$
  select split_part(link, '#/sign/', 2) from email_outbox where to_email = p_email and link like '%#/sign/%' order by created_at desc, id desc limit 1
$$;
grant execute on function t_link(text) to anon, authenticated;
-- Screens never read these tables: only the server functions do.
set role authenticated;
do $$ begin perform 1 from sig_recipients; raise exception 'readable'; exception when insufficient_privilege then perform t_ok(true, 'Staff can''t read signature tables directly'); end $$;
reset role;
-- (the test itself reads them to check results)
grant select on sig_envelopes, sig_recipients, sig_fields, sig_events to authenticated, anon;
create policy t_read on sig_envelopes for select to authenticated, anon using (true);
create policy t_read on sig_recipients for select to authenticated, anon using (true);
create policy t_read on sig_fields for select to authenticated, anon using (true);
create policy t_read on sig_events for select to authenticated, anon using (true);
create function t_sha(p text) returns text language sql immutable as $$ select encode(sha256(convert_to(p, 'UTF8')), 'hex') $$;

-- Contract review (0311) holds a vendor contract until Purchasing clears its file. That hold is tested in
-- contract_review_demo.test.sql; this file is about signing, so it is off here.
update settings set value = 'false' where key = 'contract_review_required';

-- ===== A trustee can't send; staff can =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(not t_allowed(signature_envelope_save('{"title": "Nope"}')), 'A trustee cannot send a document for signature');
select set_config('request.jwt.claim.sub', :'TESS', false);
select set_config('test.e', signature_envelope_save(jsonb_build_object('title', 'Vendor agreement: Acme HVAC', 'message', 'Please sign by Friday.',
  'source_stack', 'procurement', 'source_kind', 'contract', 'source_id', 'C-100', 'source_ref', '#/business_office/contracts?c=C-100')) ->> 'id', false);
select t_ok(current_setting('test.e') <> '', 'Staff create a draft linked to a record in another stack');
select t_ok(not t_allowed(signature_envelope_save('{"title": "Bad", "source_stack": "nowhere"}')), 'An unknown source stack is refused');

-- the document: stored where the server says, then recorded
select set_config('test.sha', t_sha('the pdf'), false);
select t_ok(signature_file_path(current_setting('test.e')::uuid, current_setting('test.sha')) = :'ORG' || '/' || current_setting('test.e') || '/' || current_setting('test.sha') || '.pdf',
  'The server names where the PDF is stored');
select t_ok(not t_allowed(signature_document_set(current_setting('test.e')::uuid, jsonb_build_object('path', 'elsewhere/x.pdf', 'sha256', current_setting('test.sha'), 'pages', '[{"w":612,"h":792}]'::jsonb))),
  'A file stored anywhere else is refused');
select t_ok(t_allowed(signature_document_set(current_setting('test.e')::uuid, jsonb_build_object('name', 'Acme agreement.pdf', 'bytes', 1000, 'sha256', current_setting('test.sha'),
  'path', signature_file_path(current_setting('test.e')::uuid, current_setting('test.sha')), 'pages', '[{"w":612,"h":792},{"w":612,"h":792}]'::jsonb))), 'The sender adds the PDF');

-- recipients: a district chief signs first with his sign-in, then the vendor with an access code, plus a copy
select t_ok(not t_allowed(signature_recipients_save(current_setting('test.e')::uuid, '[{"name": "Vic Vendor", "email": "vic@acme.example", "verify": "Sign-in"}]')),
  'Only district staff sign with a sign-in');
select t_ok(not t_allowed(signature_recipients_save(current_setting('test.e')::uuid, '[{"name": "Vic Vendor", "email": "vic@acme.example", "verify": "Access code"}]')),
  'An access code is required when that check is chosen');
select set_config('test.ids', (signature_recipients_save(current_setting('test.e')::uuid, jsonb_build_array(
  jsonb_build_object('person', :'OWEN', 'step', 1, 'title', 'Chief Operations Officer'),
  jsonb_build_object('name', 'Vic Vendor', 'email', 'vic@acme.example', 'step', 2, 'title', 'Vendor', 'verify', 'Access code', 'access_code', 'blue42'),
  jsonb_build_object('name', 'Pat Purchasing', 'email', 'pat@district.example', 'role', 'Copy'))) -> 'ids')::text, false);
select t_ok((select count(*) from sig_recipients where envelope = current_setting('test.e')::uuid) = 3, 'Three recipients saved');
select t_ok((select verify from sig_recipients where person = :'OWEN' and envelope = current_setting('test.e')::uuid) = 'Sign-in', 'A staff signer signs with their sign-in by default');
select t_ok((select access_code_hash <> 'blue42' from sig_recipients where email = 'vic@acme.example'), 'The access code is stored only as a hash');

-- fields
select set_config('test.owen', (select id::text from sig_recipients where person = :'OWEN' and envelope = current_setting('test.e')::uuid), false);
select set_config('test.vic', (select id::text from sig_recipients where email = 'vic@acme.example'), false);
select set_config('test.pat', (select id::text from sig_recipients where email = 'pat@district.example'), false);
select t_ok(not t_allowed(signature_fields_save(current_setting('test.e')::uuid, jsonb_build_array(
  jsonb_build_object('recipient', current_setting('test.owen'), 'kind', 'Signature', 'page', 3, 'x', 0.1, 'y', 0.8, 'w', 0.3, 'h', 0.06)))), 'A field on a page the PDF lacks is refused');
select t_ok(not t_allowed(signature_fields_save(current_setting('test.e')::uuid, jsonb_build_array(
  jsonb_build_object('recipient', current_setting('test.owen'), 'kind', 'Signature', 'page', 1, 'x', 0.9, 'y', 0.8, 'w', 0.3, 'h', 0.06)))), 'A field must sit inside its page');
select t_ok(not t_allowed(signature_fields_save(current_setting('test.e')::uuid, jsonb_build_array(
  jsonb_build_object('recipient', current_setting('test.pat'), 'kind', 'Signature', 'page', 1, 'x', 0.1, 'y', 0.8, 'w', 0.3, 'h', 0.06)))), 'A copy recipient has no fields');
select t_ok(t_allowed(signature_fields_save(current_setting('test.e')::uuid, jsonb_build_array(
  jsonb_build_object('recipient', current_setting('test.owen'), 'kind', 'Signature', 'page', 2, 'x', 0.1, 'y', 0.8, 'w', 0.3, 'h', 0.06),
  jsonb_build_object('recipient', current_setting('test.owen'), 'kind', 'Date signed', 'page', 2, 'x', 0.45, 'y', 0.8, 'w', 0.2, 'h', 0.04)))), 'Fields placed for the first signer');
select t_ok(not t_allowed(signature_send(current_setting('test.e')::uuid)), 'Sending is refused while a signer has no signature field');
select t_ok(signature_send(current_setting('test.e')::uuid) ->> 'reason' like '%Vic Vendor%', 'and names who is missing one');
select t_ok(t_allowed(signature_fields_save(current_setting('test.e')::uuid, jsonb_build_array(
  jsonb_build_object('recipient', current_setting('test.owen'), 'kind', 'Signature', 'page', 2, 'x', 0.1, 'y', 0.8, 'w', 0.3, 'h', 0.06),
  jsonb_build_object('recipient', current_setting('test.owen'), 'kind', 'Date signed', 'page', 2, 'x', 0.45, 'y', 0.8, 'w', 0.2, 'h', 0.04),
  jsonb_build_object('recipient', current_setting('test.vic'), 'kind', 'Signature', 'page', 2, 'x', 0.1, 'y', 0.9, 'w', 0.3, 'h', 0.06),
  jsonb_build_object('recipient', current_setting('test.vic'), 'kind', 'Initials', 'page', 1, 'x', 0.85, 'y', 0.92, 'w', 0.1, 'h', 0.04),
  jsonb_build_object('recipient', current_setting('test.vic'), 'kind', 'Text', 'page', 2, 'x', 0.45, 'y', 0.9, 'w', 0.3, 'h', 0.04, 'label', 'Vendor ID')))), 'Fields placed for both signers');

-- someone else can't touch or see the draft
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(not t_allowed(signature_send(current_setting('test.e')::uuid)), 'Only the sender sends');
select t_ok(not t_allowed(signature_envelope(current_setting('test.e')::uuid)), 'Another staff member cannot open someone''s envelope');
select t_ok(signature_file_path(current_setting('test.e')::uuid, current_setting('test.sha')) is null, 'and gets no place to store a file in it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(signature_send(current_setting('test.e')::uuid)), 'The sender sends it');
select t_ok((select status from sig_envelopes where id = current_setting('test.e')::uuid) = 'Sent', 'The envelope is out for signature');
select t_ok(not t_allowed(signature_fields_save(current_setting('test.e')::uuid, '[]')), 'A sent envelope can''t be changed');
reset role;
select t_ok(exists (select 1 from events where name = 'core.signature.sent' and payload -> 'source' ->> 'id' = 'C-100'), 'core.signature.sent names the source record');
select t_ok(t_link('owen@district.example') is not null, 'The first signer is emailed a link');
select t_ok(t_link('vic@acme.example') is null, 'The second signer is not emailed until it is their turn');
select t_ok((select token_hash from sig_recipients where id = current_setting('test.owen')::uuid) = t_sha(t_link('owen@district.example')), 'Only the link''s hash is stored');

-- ===== Owen signs: his link needs his own sign-in =====
select set_config('test.t1', t_link('owen@district.example'), false);
set role anon;
select set_config('request.jwt.claim.sub', '', false);
select t_ok(public_signature_open('nonsense') ->> 'state' = 'invalid', 'A made-up link opens nothing');
select t_ok(public_signature_open(current_setting('test.t1')) ->> 'state' = 'prove' and public_signature_open(current_setting('test.t1')) ->> 'needs' = 'Sign-in', 'Without signing in, Owen''s link asks him to sign in');
select t_ok(not t_allowed(public_signature_consent(current_setting('test.t1'))), 'and nothing can be signed with it');
select t_ok(not t_allowed(public_signature_file(current_setting('test.t1'))), 'or opened with it: the document needs his sign-in too');
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(public_signature_open(current_setting('test.t1')) ->> 'state' = 'prove', 'Someone else signed in still can''t use it');
select t_ok(not t_allowed(public_signature_file(current_setting('test.t1'))), 'or open its document');
select set_config('request.jwt.claim.sub', :'OWEN', false);
select t_ok(public_signature_open(current_setting('test.t1')) ->> 'state' = 'sign', 'Signed in as himself, Owen sees the document to sign');
select t_ok(t_allowed(public_signature_file(current_setting('test.t1'))), 'and his link opens the document itself');
select t_ok(jsonb_array_length(public_signature_open(current_setting('test.t1')) -> 'fields') = 2, 'He sees only his own fields (no one else has signed)');
select t_ok(public_signature_open(current_setting('test.t1')) ->> 'consent_text' like '%322.007%', 'and the district''s disclosure');
select t_ok(not t_allowed(public_signature_submit(current_setting('test.t1'), '{"method": "typed", "signature_png": "data:image/png;base64,iVBORw0KGgo="}')), 'Signing before consenting is refused');
select t_ok(t_allowed(public_signature_consent(current_setting('test.t1'))), 'He agrees to use electronic records and signatures');
select t_ok(not t_allowed(public_signature_submit(current_setting('test.t1'), '{"method": "typed"}')), 'A signature is required');
select t_ok(t_allowed(public_signature_submit(current_setting('test.t1'), '{"method": "typed", "typed_name": "Owen Park", "signature_png": "data:image/png;base64,iVBORw0KGgo="}')), 'Owen signs');
select t_ok(not t_allowed(public_signature_submit(current_setting('test.t1'), '{"method": "typed", "signature_png": "data:image/png;base64,iVBORw0KGgo="}')), 'He can''t sign twice');
reset role;
select t_ok((select value from sig_fields where recipient = current_setting('test.owen')::uuid and kind = 'Date signed') = to_char(now() at time zone 'America/Chicago', 'MM/DD/YYYY'),
  'His date field reads the day he signed');
select t_ok(t_link('vic@acme.example') is not null, 'Step 2: the vendor is emailed now');

-- ===== The vendor: an access code, a required text field, initials =====
select set_config('test.t2', t_link('vic@acme.example'), false);
set role anon;
select set_config('request.jwt.claim.sub', '', false);
select t_ok(public_signature_open(current_setting('test.t2')) ->> 'needs' = 'Access code', 'The vendor''s link asks for the access code');
select t_ok(not t_allowed(public_signature_prove(current_setting('test.t2'), 'wrong')), 'A wrong code is refused');
select t_ok(t_allowed(public_signature_prove(current_setting('test.t2'), 'blue42')), 'The right code works');
select t_ok(public_signature_open(current_setting('test.t2')) ->> 'state' = 'sign', 'Now the vendor sees the document');
select t_ok((select count(*) from jsonb_array_elements(public_signature_open(current_setting('test.t2')) -> 'fields') f where not (f ->> 'mine')::boolean and f ->> 'image' is not null) = 1,
  'The chief''s signature is shown, locked');
select t_ok(t_allowed(public_signature_consent(current_setting('test.t2'))), 'The vendor consents');
select t_ok(not t_allowed(public_signature_submit(current_setting('test.t2'), '{"method": "drawn", "signature_png": "data:image/png;base64,iVBORw0KGgo="}')), 'Initials are required when placed');
select t_ok(public_signature_submit(current_setting('test.t2'), '{"method": "drawn", "signature_png": "data:image/png;base64,iVBORw0KGgo=", "initials_png": "data:image/png;base64,iVBORw0KGgo="}') ->> 'reason' like '%Vendor ID%',
  'A required text field is named when it is empty');
select t_ok((public_signature_submit(current_setting('test.t2'), jsonb_build_object('method', 'drawn', 'signature_png', 'data:image/png;base64,iVBORw0KGgo=', 'initials_png', 'data:image/png;base64,iVBORw0KGgo=',
  'fields', jsonb_build_object((select id::text from sig_fields where recipient = current_setting('test.vic')::uuid and kind = 'Text'), 'V-7781'))) ->> 'completed')::boolean,
  'The vendor signs and the envelope completes');
reset role;
select t_ok((select status from sig_envelopes where id = current_setting('test.e')::uuid) = 'Completed', 'The envelope is Completed');
select t_ok(exists (select 1 from events where name = 'core.signature.completed' and payload ->> 'envelope' = current_setting('test.e')), 'core.signature.completed is raised');
select t_ok(exists (select 1 from cron.job where jobname = 'signature-seal'), 'Sealing is retried on a schedule');

-- ===== The audit trail is a hash chain, and can't be changed =====
select t_ok(_sig_chain_ok(current_setting('test.e')::uuid), 'The audit trail''s hash chain checks out');
select t_ok((select array_agg(event order by seq) @> array['created', 'document', 'sent', 'notified', 'viewed', 'consented', 'signed', 'code wrong', 'identity checked', 'completed']
  from sig_events where envelope = current_setting('test.e')::uuid), 'Every step is in the trail');
do $$ begin
  update sig_events set detail = 'edited' where envelope = current_setting('test.e')::uuid and event = 'signed';
  raise exception 'not blocked';
exception when others then perform t_ok(sqlerrm like 'sig_events_append_only%', 'An audit row can''t be edited');
end $$;
begin;
alter table sig_events disable trigger sig_events_append_only;
update sig_events set detail = 'edited' where envelope = current_setting('test.e')::uuid and event = 'consented' and seq = (select min(seq) from sig_events where envelope = current_setting('test.e')::uuid and event = 'consented');
select t_ok(not _sig_chain_ok(current_setting('test.e')::uuid), 'An edit made behind the database''s back breaks the chain');
rollback;
select t_ok(_sig_chain_ok(current_setting('test.e')::uuid), 'Undone, the chain checks out again');

-- ===== Sealing (the signatures function, as the service role) =====
select set_config('k12.org', :'ORG', false);
set role service_role;
select t_ok(jsonb_array_length(signature_seal_queue()) = 1, 'The completed envelope is waiting to be sealed');
select t_ok((signature_seal_input(:'ORG', current_setting('test.e')::uuid) -> 'recipients' -> 0 ->> 'signature_png') is not null, 'The sealing input carries each signature');
select set_config('test.ssha', t_sha('sealed pdf'), false);
select t_ok(not t_allowed(signature_seal_done(:'ORG', current_setting('test.e')::uuid, 'x/y.pdf', current_setting('test.ssha'))), 'A sealed copy stored elsewhere is refused');
select t_ok(t_allowed(signature_seal_done(:'ORG', current_setting('test.e')::uuid,
  :'ORG' || '/' || current_setting('test.e') || '/sealed-' || current_setting('test.ssha') || '.pdf', current_setting('test.ssha'))), 'The sealed copy is recorded');
reset role;
select set_config('k12.org', :'ORG', false);
select t_ok((select d.kind = 'signed_document' and d.links @> '[{"id": "C-100"}]' from sig_envelopes e join documents d on d.id = e.document_id where e.id = current_setting('test.e')::uuid),
  'It is filed once in documents, linked to the source record');
select t_ok(exists (select 1 from email_outbox where to_email = 'pat@district.example' and subject like 'Completed:%'), 'The copy recipient is told it is complete');
select t_ok(exists (select 1 from events where name = 'core.signature.sealed'), 'core.signature.sealed is raised');

-- ===== Verify (public) =====
set role anon;
select set_config('request.jwt.claim.sub', '', false);
select t_ok((public_signature_verify('district', current_setting('test.ssha')) ->> 'match') = 'sealed', 'Verify finds the sealed copy by its fingerprint');
select t_ok(jsonb_array_length(public_signature_verify('district', current_setting('test.ssha')) -> 'signers') = 2, 'and lists who signed');
select t_ok((public_signature_verify('district', current_setting('test.sha')) ->> 'match') = 'original', 'The unsigned original is recognized as not the signed copy');
select t_ok(not (public_signature_verify('district', t_sha('tampered')) ->> 'found')::boolean, 'Any other file is not a match');
select t_ok(public_signature_open(current_setting('test.t2')) ->> 'state' = 'invalid', 'Sealing sends everyone a fresh link; the old one stops');
reset role;
select set_config('test.t2b', t_link('vic@acme.example'), false);
select set_config('test.tp', t_link('pat@district.example'), false);
set role anon;
select t_ok(not t_allowed(public_signature_file(current_setting('test.t2b'))), 'The vendor proves who they are again to download');
select t_ok(t_allowed(public_signature_prove(current_setting('test.t2b'), 'blue42')), 'with the same access code');
select t_ok((public_signature_file(current_setting('test.t2b')) ->> 'sealed')::boolean, 'and the link downloads the sealed copy');
select t_ok((public_signature_file(current_setting('test.tp')) ->> 'sealed')::boolean, 'The copy recipient''s link downloads the sealed copy');
select t_ok(public_signature_open(current_setting('test.tp')) ->> 'state' = 'completed', 'and their page says everyone has signed');
reset role;

-- ===== Visibility =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'OWEN', false);
select t_ok(t_allowed(signature_envelope(current_setting('test.e')::uuid)), 'A signer on staff sees the envelope');
select set_config('request.jwt.claim.sub', :'CORA', false);
select t_ok(t_allowed(signature_envelope(current_setting('test.e')::uuid)), 'A chief sees any sent envelope');
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(jsonb_array_length(signature_envelopes() -> 'envelopes') = 0, 'A clerk not on it doesn''t see it in the list');

-- ===== A decline stops the envelope =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select set_config('test.e2', signature_envelope_save('{"title": "Field trip permission: Grade 5 museum"}') ->> 'id', false);
select signature_document_set(current_setting('test.e2')::uuid, jsonb_build_object('sha256', t_sha('trip'), 'path', signature_file_path(current_setting('test.e2')::uuid, t_sha('trip')), 'pages', '[{"w":612,"h":792}]'::jsonb));
select signature_recipients_save(current_setting('test.e2')::uuid, '[{"name": "Gina Guardian", "email": "gina@home.example", "title": "Parent or guardian", "verify": "Email code"}]');
select signature_fields_save(current_setting('test.e2')::uuid, jsonb_build_array(jsonb_build_object('recipient', (select id from sig_recipients where email = 'gina@home.example'),
  'kind', 'Signature', 'page', 1, 'x', 0.1, 'y', 0.8, 'w', 0.3, 'h', 0.06)));
select t_ok(t_allowed(signature_send(current_setting('test.e2')::uuid)), 'A permission form goes to a guardian with an emailed code');
reset role;
select set_config('test.t3', t_link('gina@home.example'), false);
set role anon;
select set_config('request.jwt.claim.sub', '', false);
select t_ok(public_signature_open(current_setting('test.t3')) ->> 'email_hint' = 'g•••@home.example', 'The page shows only a hint of the address the code goes to');
select t_ok(t_allowed(public_signature_send_code(current_setting('test.t3'))), 'A code is emailed');
select t_ok(not t_allowed(public_signature_decline(current_setting('test.t3'), 'No')), 'Declining needs the identity check too');
reset role;
select set_config('test.code', (select substring(subject from '(\d{6})$') from email_outbox where to_email = 'gina@home.example' and kind = 'signature_code' order by created_at desc limit 1), false);
set role anon;
select t_ok(t_allowed(public_signature_prove(current_setting('test.t3'), current_setting('test.code'))), 'The emailed code proves it''s her');
select t_ok(not t_allowed(public_signature_decline(current_setting('test.t3'), '')), 'A decline needs a reason');
select t_ok(t_allowed(public_signature_decline(current_setting('test.t3'), 'We will be out of town that day.')), 'She declines with a reason');
reset role;
select t_ok((select status from sig_envelopes where id = current_setting('test.e2')::uuid) = 'Declined', 'The envelope is Declined');
select t_ok(exists (select 1 from email_outbox where to_email = 'tess@district.example' and subject like 'Declined:%'), 'The sender is told');
-- 0815: in the app too, once for each envelope
select t_ok((select count(*) = 1 and bool_and(person = :'TESS' and body ~ '^Gina Guardian declined' and body !~ 'out of town') from notifications where topic = 'core.signature_declined'), 'and in the app, by who declined; the reason stays on the envelope');
select t_ok((select count(*) from notifications n join sig_envelopes e on n.link = '#/signatures?e=' || e.id where n.topic = 'core.signature_completed' and n.person = e.created_by and e.status = 'Completed') = (select count(*) from sig_envelopes where status = 'Completed')
  and (select count(*) from notifications where topic = 'core.signature_completed') >= 1, 'An envelope everyone signed told its sender, once');

-- ===== Expiry and drafts =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select set_config('test.e3', signature_envelope_save('{"title": "Old form", "link_days": 3}') ->> 'id', false);
select signature_document_set(current_setting('test.e3')::uuid, jsonb_build_object('sha256', t_sha('old'), 'path', signature_file_path(current_setting('test.e3')::uuid, t_sha('old')), 'pages', '[{"w":612,"h":792}]'::jsonb));
select signature_recipients_save(current_setting('test.e3')::uuid, '[{"name": "Sam Slow", "email": "sam@slow.example"}]');
select signature_fields_save(current_setting('test.e3')::uuid, jsonb_build_array(jsonb_build_object('recipient', (select id from sig_recipients where email = 'sam@slow.example'), 'kind', 'Signature', 'page', 1, 'x', 0.1, 'y', 0.8, 'w', 0.3, 'h', 0.06)));
select signature_send(current_setting('test.e3')::uuid);
reset role;
update sig_envelopes set expires_at = now() - interval '1 minute' where id = current_setting('test.e3')::uuid;
select _sig_sweep();
select set_config('k12.org', :'ORG', false);
select t_ok((select status from sig_envelopes where id = current_setting('test.e3')::uuid) = 'Expired', 'The hourly sweep expires an envelope past its deadline');
select t_ok((select count(*) = 1 and bool_and(person = :'TESS' and title = 'Not signed in time: Old form' and body ~ '^No one signed before the link expired\.') from notifications where topic = 'core.signature_expired')
  and (select count(*) from email_outbox where to_email = 'tess@district.example' and subject = 'Not signed in time: Old form') = 1, 'The sender hears that the days ran out, in the app and by email');
update settings set value = 'false' where key = 'signature_notices_on';
select t_ok((select close_reason from sig_envelopes where id = current_setting('test.e3')::uuid) = 'No one signed before the link expired.', 'and says so when nobody signed');
set role anon;
select set_config('request.jwt.claim.sub', '', false);
select t_ok(public_signature_open(t_link('sam@slow.example')) ->> 'state' = 'closed', 'and its link no longer opens it for signing');
reset role;

-- The sweep with papers waiting in two districts (0331): each signer is reminded inside their own district, and a sample
-- paper is left alone. Before 0331 the first district's turn reached the second district's signer and the run failed.
\set ORGB 'b0000000-0000-0000-0000-0000000000b9'
insert into organizations (id, name, slug) values (:'ORGB', 'Second ISD (synthetic)', 'second-signs');
select set_config('k12.org', :'ORGB', false);
insert into people (id, org_id, full_name) values ('b9000000-0000-0000-0000-0000000000a1', :'ORGB', 'Second Sender');
insert into sig_envelopes (id, org_id, created_by, title, status, link_days, reminder_days, sent_at, expires_at, sample, file_path, file_sha256) values
  ('b9000000-0000-0000-0000-0000000000e1', :'ORGB', 'b9000000-0000-0000-0000-0000000000a1', 'Second district form', 'Sent', 14, 3, now() - interval '5 days', now() + interval '9 days', false, 'sample:x.pdf', t_sha('x')),
  ('b9000000-0000-0000-0000-0000000000e2', :'ORGB', 'b9000000-0000-0000-0000-0000000000a1', 'Second district late form', 'Sent', 14, 3, now() - interval '15 days', now() - interval '1 day', false, 'sample:x.pdf', t_sha('x')),
  ('b9000000-0000-0000-0000-0000000000e3', :'ORGB', 'b9000000-0000-0000-0000-0000000000a1', 'Sample form', 'Sent', 14, 3, now() - interval '15 days', now() - interval '1 day', true, 'sample:x.pdf', t_sha('x')),
  ('b9000000-0000-0000-0000-0000000000e4', :'ORGB', 'b9000000-0000-0000-0000-0000000000a1', 'Sample form still open', 'Sent', 14, 3, now() - interval '5 days', now() + interval '9 days', true, 'sample:x.pdf', t_sha('x'));
insert into sig_recipients (org_id, envelope, role, name, email, status, notified_at) values
  (:'ORGB', 'b9000000-0000-0000-0000-0000000000e1', 'Signer', 'Bea Second', 'bea@second.example', 'Notified', now() - interval '5 days'),
  (:'ORGB', 'b9000000-0000-0000-0000-0000000000e2', 'Signer', 'Ann Early', 'ann@second.example', 'Signed', now() - interval '15 days'),
  (:'ORGB', 'b9000000-0000-0000-0000-0000000000e2', 'Signer', 'Lee Late', 'lee@second.example', 'Notified', now() - interval '15 days'),
  (:'ORGB', 'b9000000-0000-0000-0000-0000000000e2', 'Copy', 'Cy Copy', 'cy@second.example', 'Waiting', null),
  (:'ORGB', 'b9000000-0000-0000-0000-0000000000e4', 'Signer', 'Pat Sample', 'pat@sample.example', 'Notified', now() - interval '5 days');
select set_config('k12.org', :'ORG', false);
\set first_wait 'b9000000-0000-0000-0000-0000000000e5'
insert into sig_envelopes (id, org_id, created_by, title, status, link_days, reminder_days, sent_at, expires_at, file_path, file_sha256)
values (:'first_wait', :'ORG', :'TESS', 'First district form', 'Sent', 14, 3, now() - interval '5 days', now() + interval '9 days', 'sample:x.pdf', t_sha('x'));
insert into sig_recipients (org_id, envelope, role, name, email, status, notified_at)
values (:'ORG', :'first_wait', 'Signer', 'Abe First', 'abe@first.example', 'Notified', now() - interval '5 days');
select _sig_sweep();
select t_ok((select count(*) from sig_events where envelope = :'first_wait' and event = 'reminded') = 1, 'The first district''s signer is reminded once');
select t_ok((select count(*) from sig_events where envelope = 'b9000000-0000-0000-0000-0000000000e1' and event = 'reminded' and org_id = :'ORGB') = 1,
            'and the second district''s signer is reminded in their own district');
select t_ok((select count(*) from email_outbox where to_email = 'bea@second.example' and org_id = :'ORGB') = 1, 'with one email, logged there');
select t_ok((select status from sig_envelopes where id = 'b9000000-0000-0000-0000-0000000000e2') = 'Expired', 'Its late form expires');
select t_ok((select count(*) from notifications where topic = 'core.signature_expired' and person = 'b9000000-0000-0000-0000-0000000000a1') = 1 and not exists (select 1 from notifications where topic like 'core.signature%' and title ~ 'Sample'), 'Its own sender is told in their own district, and a sample tells nobody');
select t_ok((select close_reason from sig_envelopes where id = 'b9000000-0000-0000-0000-0000000000e2') = '1 of 2 people signed before the link expired.', 'and says how many had signed, not counting who gets a copy');
select t_ok((select count(*) from sig_envelopes where sample and org_id = :'ORGB' and status = 'Sent') = 2
            and not exists (select 1 from email_outbox where to_email = 'pat@sample.example'), 'Sample papers stay open and remind nobody');
select _sig_sweep();
select t_ok((select count(*) from sig_events where event = 'reminded') = 2, 'The next hour reminds nobody again');
select set_config('k12.org', :'ORG', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select set_config('test.e4', signature_envelope_save('{"title": "Scratch"}') ->> 'id', false);
select t_ok(not t_allowed(signature_delete_draft(current_setting('test.e')::uuid)), 'A sent envelope can''t be deleted');
select t_ok(t_allowed(signature_delete_draft(current_setting('test.e4')::uuid)), 'A draft can be deleted by its sender');
reset role;
select t_ok(not exists (select 1 from sig_events where envelope = current_setting('test.e4')::uuid), 'and its trail goes with it');

-- ===================================================================== phase 2 (0206): the digital seal and records
reset role;
select set_config('k12.org', :'ORG', false);
select set_config('k12.sis_key', repeat('k', 40), false);
create policy t_read on sig_seal_identities for select to authenticated, anon using (true);

-- the district's seal: kept once (fake PEM text, split so the secrets check sees no key), key encrypted, read only by the service role
set role service_role;
select t_ok(signature_seal_identity(:'ORG') is null, 'A district has no seal until its first sealing');
select set_config('test.fp', repeat('ab', 32), false);
select t_ok((signature_seal_identity_save(:'ORG', 'Sample ISD document seal', E'-----BEGIN CERTIFICATE-----\nAAA\n-----END CERTIFICATE-----\n',
  '-----BEGIN ' || 'PRIVATE KEY-----' || E'\nSECRET\n', current_setting('test.fp'), now() + interval '10 years') ->> 'key_pem') like '%SECRET%', 'The seal is kept and its key reads back for sealing');
select t_ok((signature_seal_identity_save(:'ORG', 'Another', E'-----BEGIN CERTIFICATE-----\nBBB\n-----END CERTIFICATE-----\n',
  '-----BEGIN ' || 'PRIVATE KEY-----' || E'\nOTHER\n', repeat('cd', 32), now()) ->> 'fingerprint') = current_setting('test.fp'), 'A second run does not replace the district''s seal');
reset role;
select t_ok((select position(convert_to('SECRET', 'UTF8') in key_cipher) = 0 from sig_seal_identities where org_id = :'ORG'), 'The key is stored encrypted');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
do $$ begin perform signature_seal_identity('a0000000-0000-0000-0000-000000000001'); raise exception 'callable'; exception when insufficient_privilege then perform t_ok(true, 'Staff can''t read the seal''s key'); end $$;
select t_ok(signature_seal_certificate() ->> 'fingerprint' = current_setting('test.fp') and not (signature_seal_certificate() ? 'key_pem'), 'Staff see the seal certificate, never its key');

-- a second envelope, completed and sealed with the digital seal
select set_config('test.e5', signature_start(jsonb_build_object('title', 'Offer letter: Ana Lopez', 'source_stack', 'people', 'source_kind', 'offer', 'source_id', 'APP-7',
  'source_ref', '#/hr/hiring', 'recipients', jsonb_build_array(jsonb_build_object('name', 'Ana Lopez', 'email', 'ana@example.org', 'title', 'Candidate', 'verify', 'Link'))))->> 'id', false);
select t_ok((signature_start(jsonb_build_object('title', 'Offer letter again', 'source_stack', 'people', 'source_kind', 'offer', 'source_id', 'APP-7')) ->> 'id') = current_setting('test.e5'),
  'Send for signature on a record reuses the draft already open for it');
select t_ok(not t_allowed(signature_start('{"title": "No record"}')), 'Send for signature needs the record it belongs to');
select t_ok((select count(*) from sig_recipients where envelope = current_setting('test.e5')::uuid) = 1, 'The screen''s known signer is filled in');
select signature_document_set(current_setting('test.e5')::uuid, jsonb_build_object('sha256', t_sha('offer'), 'path', signature_file_path(current_setting('test.e5')::uuid, t_sha('offer')), 'pages', '[{"w":612,"h":792}]'::jsonb));
select signature_fields_save(current_setting('test.e5')::uuid, jsonb_build_array(jsonb_build_object('recipient', (select id from sig_recipients where email = 'ana@example.org'), 'kind', 'Signature', 'page', 1, 'x', 0.1, 'y', 0.8, 'w', 0.3, 'h', 0.06)));
select t_ok(t_allowed(signature_send(current_setting('test.e5')::uuid)), 'The offer goes out');
select t_ok(jsonb_array_length(signatures_for_record('people', 'offer', 'APP-7') -> 'envelopes') = 1, 'The record lists its envelope');
reset role;
select set_config('test.t5', t_link('ana@example.org'), false);
set role anon;
select set_config('request.jwt.claim.sub', '', false);
select public_signature_consent(current_setting('test.t5'));
select t_ok((public_signature_submit(current_setting('test.t5'), '{"method": "typed", "signature_png": "data:image/png;base64,iVBORw0KGgo="}') ->> 'completed')::boolean, 'The candidate signs');
reset role;
set role service_role;
select set_config('test.s5', t_sha('sealed offer'), false);
select t_ok(not t_allowed(signature_seal_done(:'ORG', current_setting('test.e5')::uuid, :'ORG' || '/' || current_setting('test.e5') || '/sealed-' || current_setting('test.s5') || '.pdf',
  current_setting('test.s5'), repeat('ee', 32), 'Fake seal')), 'A seal that is not the district''s is refused');
select t_ok(t_allowed(signature_seal_done(:'ORG', current_setting('test.e5')::uuid, :'ORG' || '/' || current_setting('test.e5') || '/sealed-' || current_setting('test.s5') || '.pdf',
  current_setting('test.s5'), current_setting('test.fp'), 'Sample ISD document seal')), 'The digitally sealed copy is recorded');
reset role;
select set_config('k12.org', :'ORG', false);
select t_ok((select seal_fingerprint = current_setting('test.fp') from sig_envelopes where id = current_setting('test.e5')::uuid), 'The envelope keeps the seal''s fingerprint');
select t_ok((select payload -> 'signers' -> 0 ->> 'name' = 'Ana Lopez' and (payload ->> 'digital_seal')::boolean from events where name = 'core.signature.sealed' order by id desc limit 1),
  'core.signature.sealed says who signed and that it was digitally sealed');
set role anon;
select t_ok((public_signature_verify('district', current_setting('test.s5')) ->> 'seal_fingerprint') = current_setting('test.fp'), 'Verify shows the seal''s fingerprint');
reset role;
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((signature_envelope(current_setting('test.e5')::uuid) -> 'sealed' ->> 'digital')::boolean, 'The envelope screen shows the digital seal');
reset role;

-- ===== Student Records hears a sealed plan =====
select set_config('k12.org', :'ORG', false);
insert into students (id, local_id, first_name, last_name, birth_date) values ('5d000000-0000-0000-0000-000000000001', 'S-1', 'Test', 'Student', '2015-01-01');
insert into program_cases (id, student, program, status) values ('5d000000-0000-0000-0000-000000000002', '5d000000-0000-0000-0000-000000000001', 'section_504', 'Plan');
insert into program_plans (id, "case") values ('5d000000-0000-0000-0000-000000000003', '5d000000-0000-0000-0000-000000000002');
select _publish('core.signature.sealed', jsonb_build_object('envelope', gen_random_uuid(), 'signers', jsonb_build_array(jsonb_build_object('name', 'Gina Guardian', 'title', 'Parent or guardian', 'signed_at', now()),
  jsonb_build_object('name', 'Pat Principal', 'title', 'Section 504 coordinator', 'signed_at', now())),
  'source', jsonb_build_object('stack', 'student', 'kind', 'plan', 'id', '5d000000-0000-0000-0000-000000000003')), null);
select t_ok((select count(*) from plan_signatures where plan = '5d000000-0000-0000-0000-000000000003') = 2, 'A sealed plan envelope adds its signers to the plan''s signatures');
select t_ok((select role from plan_signatures where name = 'Gina Guardian') = 'Parent or guardian (signed electronically)', 'each with the part they signed as');
select _publish('core.signature.sealed', jsonb_build_object('source', jsonb_build_object('stack', 'people', 'kind', 'offer', 'id', 'APP-7'), 'signers', '[]'::jsonb), null);
select t_ok((select count(*) from plan_signatures) = 2, 'Other stacks'' papers don''t touch plans');

-- 0205: the signatures function reads the sealing queue as the service role (Supabase grants it nothing by default)
select t_ok(has_table_privilege('service_role', 'sig_envelopes', 'select'), 'The service role can read the sealing queue');
