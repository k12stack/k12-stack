-- Signature templates with roles, one document to many people, and a signer put right after sending (0843).
-- Run: core/tests/run.sh core/tests/signature_templates.test.sql
\set CORA '00000000-0000-0000-0000-000000000003'
\set OWEN '00000000-0000-0000-0000-000000000004'
\set CARL '00000000-0000-0000-0000-000000000007'
\set TESS '00000000-0000-0000-0000-000000000013'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set ORG  'a0000000-0000-0000-0000-000000000001'
select set_config('k12.org', :'ORG', false);
update people set email = null;
update people set email = 'owen@district.example' where id = :'OWEN';
update people set email = 'tess@district.example' where id = :'TESS';
update people set email = 'carl@district.example' where id = :'CARL';
update organizations set kind = 'district' where id = :'ORG';
update settings set value = '12' where key = 'signature_batch_limit' and org_id = :'ORG';
select set_config('test.tess_level', (select level::text from people where id = :'TESS'), false);

create function t_link(p_email text) returns text language sql security definer set search_path = public as $$
  select split_part(link, '#/sign/', 2) from email_outbox where to_email = p_email and link like '%#/sign/%' order by created_at desc, id desc limit 1 $$;
create function t_sha(p text) returns text language sql immutable as $$ select encode(sha256(convert_to(p, 'UTF8')), 'hex') $$;
create function t_as(p uuid) returns void language sql as $$ select set_config('request.jwt.claim.sub', p::text, false) $$;
create function t_e() returns uuid language sql as $$ select current_setting('test.e')::uuid $$;
create function t_t() returns uuid language sql as $$ select current_setting('test.t')::uuid $$;
create function t_b() returns uuid language sql as $$ select current_setting('test.b')::uuid $$;
create function t_sign(p_token text) returns jsonb language plpgsql as $$
begin
  perform public_signature_consent(p_token);
  return public_signature_submit(p_token, '{"method": "typed", "typed_name": "Signer", "signature_png": "data:image/png;base64,iVBORw0KGgo="}');
end $$;
grant execute on function t_link(text), t_as(uuid), t_e(), t_t(), t_b(), t_sign(text) to anon, authenticated;
grant select on sig_envelopes, sig_recipients, sig_fields, sig_events, sig_batch_people, sig_batches, sig_templates to authenticated, anon;
do $$ declare t text; begin foreach t in array array['sig_envelopes', 'sig_recipients', 'sig_fields', 'sig_events', 'sig_batch_people', 'sig_batches', 'sig_templates'] loop
  execute format('create policy t_read on %I for select to authenticated, anon using (true)', t); end loop; end $$;

-- ===== A prepared envelope becomes a template =====
set role authenticated;
select t_as(:'TESS');
select set_config('test.e', signature_envelope_save('{"title": "Device agreement", "message": "Please sign before the first day."}') ->> 'id', false);
select set_config('test.sha', t_sha('the agreement'), false);
select signature_document_set(t_e(), jsonb_build_object('name', 'Device agreement.pdf', 'bytes', 900, 'sha256', current_setting('test.sha'),
  'path', signature_file_path(t_e(), current_setting('test.sha')), 'pages', '[{"w":612,"h":792}]'::jsonb));
select signature_recipients_save(t_e(), jsonb_build_array(
  jsonb_build_object('person', :'CARL', 'step', 1), jsonb_build_object('person', :'OWEN', 'step', 2), jsonb_build_object('name', 'Records', 'email', 'records@district.example', 'role', 'Copy')));
select set_config('test.carl', (select id::text from sig_recipients where envelope = t_e() and person = :'CARL'), false),
       set_config('test.owen', (select id::text from sig_recipients where envelope = t_e() and person = :'OWEN'), false),
       set_config('test.copy', (select id::text from sig_recipients where envelope = t_e() and role = 'Copy'), false);
select set_config('test.roles', jsonb_build_array(jsonb_build_object('recipient', current_setting('test.carl'), 'name', 'Employee'),
  jsonb_build_object('recipient', current_setting('test.owen'), 'name', 'District', 'stays', true), jsonb_build_object('recipient', current_setting('test.copy'), 'name', 'Records office'))::text, false);
select t_ok(signature_template_save(jsonb_build_object('envelope', t_e(), 'name', 'Device agreement', 'roles', current_setting('test.roles')::jsonb)) ->> 'reason' like 'Place a signature field for every signer first%',
  'A template needs a signature box for every signer');
select signature_fields_save(t_e(), jsonb_build_array(
  jsonb_build_object('recipient', current_setting('test.carl'), 'kind', 'Signature', 'page', 1, 'x', 0.1, 'y', 0.6, 'w', 0.3, 'h', 0.06),
  jsonb_build_object('recipient', current_setting('test.carl'), 'kind', 'Text', 'page', 1, 'x', 0.1, 'y', 0.5, 'w', 0.3, 'h', 0.04, 'label', 'Device number', 'required', false),
  jsonb_build_object('recipient', current_setting('test.owen'), 'kind', 'Signature', 'page', 1, 'x', 0.1, 'y', 0.8, 'w', 0.3, 'h', 0.06)));
select t_ok(signature_template_save(jsonb_build_object('envelope', t_e(), 'name', 'Device agreement')) ->> 'reason' like 'Name every role%', 'Every signer is given a role name');
select t_ok(signature_template_save(jsonb_build_object('envelope', t_e(), 'name', 'Device agreement', 'roles', replace(current_setting('test.roles'), 'District', 'employee')::jsonb)) ->> 'reason' = 'Give each role a different name.',
  'and no two roles share a name');
select t_as(:'CARL');
select t_ok(not t_allowed(signature_template_save(jsonb_build_object('envelope', t_e(), 'name', 'Mine now', 'roles', current_setting('test.roles')::jsonb))), 'No one makes a template from another person''s envelope');
select t_as(:'TESS');
select set_config('test.t', signature_template_save(jsonb_build_object('envelope', t_e(), 'name', 'Device agreement', 'roles', current_setting('test.roles')::jsonb)) ->> 'id', false);
select t_ok(current_setting('test.t') <> '', 'A prepared envelope is saved as a template');
select t_ok((select roles::text !~ 'carl|Carl|recipient' from sig_templates where id = t_t()), 'The people in it became roles: no name, email or recipient is kept');
select t_ok((select (roles -> 1 ->> 'person') = :'OWEN' or (roles -> 0 ->> 'person') = :'OWEN' from sig_templates where id = t_t()), 'except the one marked as always the same person');
select t_ok((select jsonb_array_length(fields) = 3 and file_sha256 = current_setting('test.sha') from sig_templates where id = t_t()), 'and it keeps the document and its three boxes');
select signature_delete_draft(t_e());
select set_config('test.path', :'ORG' || '/' || t_e()::text || '/' || current_setting('test.sha') || '.pdf', false);
select t_ok(signature_file_access(current_setting('test.path'), false), 'The template''s PDF still opens after the envelope it came from is deleted');

-- ===== Whose it is =====
select t_as(:'CARL');
select t_ok(jsonb_array_length(signature_templates() -> 'templates') = 0, 'A template is its maker''s own until it is shared');
select t_ok(not signature_file_access(current_setting('test.path'), false), 'and so is its PDF');
select t_ok(not t_allowed(signature_from_template(t_t(), '{}')), 'and no one else can use it');
select t_as(:'TESS');
select signature_template_save(jsonb_build_object('id', t_t(), 'name', 'Device agreement 2027', 'shared', true));
select t_as(:'CARL');
select t_ok(signature_templates() -> 'templates' -> 0 ->> 'name' = 'Device agreement 2027' and signature_file_access(current_setting('test.path'), false), 'Once shared, other staff find it and can open its PDF');
select t_ok(not signature_file_access(current_setting('test.path'), true), 'but no one can write over that file');
select t_ok(not t_allowed(signature_template_save(jsonb_build_object('id', t_t(), 'name', 'Changed'))), 'Only its maker changes it');
select t_as(:'TIA');
select t_ok(not t_allowed(signature_templates()) and not signature_file_access(current_setting('test.path'), false), 'A trustee sees none of this');

-- ===== Send from it =====
select t_as(:'CARL');
select t_ok(signature_from_template(t_t(), '{"send": true}') ->> 'reason' = 'Name who fills the role Employee.', 'A role left empty is asked for by its name');
select t_ok((select count(*) from sig_envelopes) = 0, 'and nothing half made is left behind');
select set_config('test.key', gen_random_uuid()::text, false);
select set_config('test.r', signature_from_template(t_t(), jsonb_build_object('key', current_setting('test.key'), 'send', true, 'title', 'Device agreement: Vic',
  'people', '[{"role": "r1", "name": "Vic Visitor", "email": "vic@outside.example"}]'::jsonb))::text, false);
select t_ok((select r ->> 'key' = 'r1' and r ->> 'name' = 'Employee' from sig_templates t, jsonb_array_elements(t.roles) r where t.id = t_t() limit 1), 'Roles are listed in signing order');
select t_ok(t_allowed(current_setting('test.r')::jsonb) and (current_setting('test.r')::jsonb ->> 'sent')::boolean, 'With the roles filled in it is sent at once');
select set_config('test.e', current_setting('test.r')::jsonb ->> 'id', false);
select t_ok((select status = 'Sent' and created_by = :'CARL' and file_sha256 = current_setting('test.sha') from sig_envelopes where id = t_e()), 'from the person who pressed it, on the same document');
select t_ok((select array_agg(name || ':' || step || ':' || verify order by step) from sig_recipients where envelope = t_e() and role = 'Signer') = array['Vic Visitor:1:Email code', (select full_name from people where id = :'OWEN') || ':2:Sign-in'],
  'Someone from outside is checked by an emailed code where an employee would sign in, and the saved person signs second');
select t_ok((select count(*) from sig_recipients where envelope = t_e() and role = 'Copy') = 0, 'A copy left empty goes to no one');
select t_ok((select count(*) from sig_fields f join sig_recipients r on r.id = f.recipient where f.envelope = t_e()) = 3, 'Each box went to whoever fills its role');
select t_ok(signature_from_template(t_t(), jsonb_build_object('key', current_setting('test.key'), 'send', true, 'people', '[{"role": "r1", "name": "Vic Visitor", "email": "vic@outside.example"}]'::jsonb)) ->> 'id' = current_setting('test.e')
  and (select count(*) from sig_envelopes) = 1, 'A second press sends nothing more');
select t_ok(signature_file_access(current_setting('test.path'), false), 'Its sender opens the document');
select set_config('test.d', signature_from_template(t_t(), '{"people": [{"role": "r1", "name": "Vic Visitor", "email": "vic@outside.example"}]}') ->> 'id', false);
select t_ok((select status from sig_envelopes where id = current_setting('test.d')::uuid) = 'Draft', 'or it can stay a draft to look over first');
select signature_delete_draft(current_setting('test.d')::uuid);

-- ===== A signer put right after sending =====
select set_config('test.vic', (select id::text from sig_recipients where envelope = t_e() and step = 1), false), set_config('test.second', (select id::text from sig_recipients where envelope = t_e() and step = 2), false);
select set_config('test.old', t_link('vic@outside.example'), false);
select t_ok(public_signature_open(current_setting('test.old')) ->> 'state' = 'prove', 'The first link works');
select t_as(:'TESS');
select t_ok(not t_allowed(signature_fix_recipient(current_setting('test.vic')::uuid, '{"name": "X", "email": "x@x.example"}')), 'Only the sender puts a signer right');
select t_as(:'CARL');
select t_ok(signature_fix_recipient(current_setting('test.vic')::uuid, '{"name": "Vic Visitor", "email": "VIC@outside.example"}') ->> 'reason' like 'That is the name and email it has now%', 'The same name and email is not a change');
select t_ok(not t_allowed(signature_fix_recipient(current_setting('test.vic')::uuid, '{"name": "Vic Visitor", "email": "not an address"}')), 'and an address must be one');
select t_ok(signature_fix_recipient(current_setting('test.vic')::uuid, '{"name": "Victor Visitor", "email": "victor@outside.example"}') ->> 'sent_to' = 'victor@outside.example', 'The sender puts the name and email right');
select t_ok(public_signature_open(current_setting('test.old')) ->> 'state' = 'invalid' and not t_allowed(public_signature_file(current_setting('test.old'))), 'The old link is dead: it opens neither the page nor the document');
select t_ok(public_signature_open(t_link('victor@outside.example')) ->> 'state' = 'prove', 'and a new one went to the right address');
select t_ok((select detail from sig_events where envelope = t_e() and event = 'corrected') = 'Vic Visitor (vic@outside.example) is now Victor Visitor (victor@outside.example). The link sent before stopped working.',
  'The change is in the signing history, with who it was and who it is');
select t_ok((signature_envelope(t_e()) ->> 'chain_ok')::boolean, 'and the history still checks out');
select t_ok(signature_fix_recipient(current_setting('test.second')::uuid, jsonb_build_object('person', :'TESS')) ->> 'sent_to' is null, 'Someone whose turn has not come is changed without a mail');
select t_ok((select person = :'TESS' and status = 'Waiting' from sig_recipients where id = current_setting('test.second')::uuid), 'and waits for their turn');
reset role;
update sig_recipients set verify = 'Link' where envelope = t_e();   -- the code by email is tested in signatures.test.sql
set role authenticated;
select t_ok(t_allowed(t_sign(t_link('victor@outside.example'))), 'The right person signs');
select t_ok(signature_fix_recipient(current_setting('test.vic')::uuid, '{"name": "Vic", "email": "vic@outside.example"}') ->> 'reason' like '%has already signed%', 'No one who has signed can be changed');
select t_ok(t_link('tess@district.example') is not null and t_link('owen@district.example') is null, 'The next one to sign is the person it was changed to');
select signature_void(t_e(), 'Test is over');
select t_ok(not t_allowed(signature_fix_recipient(current_setting('test.second')::uuid, '{"name": "Vic", "email": "vic@outside.example"}')), 'A voided envelope is not changed');

-- ===== One document to many =====
select t_as(:'CORA');   -- a manager or above
reset role;
update people set level = 1 where id = :'CARL';
update people set level = 3 where id = :'CORA';
update people set active = true, level = 2 where id = :'TESS';
select set_config('test.staff', (select count(*)::text from people where active and level between 1 and 5 and belongs_to is null), false);
set role authenticated;
select t_as(:'CARL');
select t_ok(not t_allowed(signature_groups()) and not t_allowed(signature_batch_start(t_t(), '{"role": "r1", "group": {"scope": "all"}}')), 'Sending to many people takes a manager or above');
select t_as(:'TESS');
select t_ok((signature_groups() ->> 'everyone')::int = current_setting('test.staff')::int, 'They choose from everyone, a campus, a department or a job title');
select t_ok(signature_batch_start(t_t(), '{"role": "r1", "group": {"scope": "all"}, "look": true}') ->> 'people' = '3', 'Looking first counts who has an email');
select t_ok((signature_batch_start(t_t(), '{"role": "r1", "group": {"scope": "all"}, "look": true}') ->> 'no_email_count')::int = current_setting('test.staff')::int - 3, 'and names who has none');
select t_ok((select count(*) from sig_batches) = 0, 'and sends nothing');
select t_ok(signature_batch_start(t_t(), jsonb_build_object('role', 'r1', 'list', (select jsonb_agg(jsonb_build_object('name', 'P' || i, 'email', 'p' || i || '@outside.example')) from generate_series(1, 13) i))) ->> 'reason' like 'That is 13 people. The district allows 12%',
  'The district''s limit on one send holds');
select t_ok(not t_allowed(signature_batch_start(t_t(), '{"role": "r3", "group": {"scope": "all"}}')), 'Only a signer can be the one that goes to many');

-- The day's number: 5 a day, so a sheet of eight goes in two days
reset role;
update settings set value = '5' where key = 'signature_batch_daily' and org_id = :'ORG';
set role authenticated;
select set_config('test.key', gen_random_uuid()::text, false);
select set_config('test.p', jsonb_build_object('key', current_setting('test.key'), 'role', 'r1', 'sheet', 'New hires', 'title', 'Device agreement for new hires', 'list',
  (select jsonb_agg(jsonb_build_object('name', 'Person ' || i, 'email', 'p' || i || '@outside.example')) from generate_series(1, 8) i) || '[{"name": "Person One again", "email": "P1@outside.example"}, {"name": "No Address", "email": ""}, {"name": "x", "email": "carl@district.example"}]'::jsonb)::text, false);
select set_config('test.r', signature_batch_start(t_t(), current_setting('test.p')::jsonb)::text, false);
select set_config('test.b', current_setting('test.r')::jsonb ->> 'id', false);
select t_ok(current_setting('test.r')::jsonb @> '{"people": 9, "twice": 1, "no_email_count": 1, "no_email": ["No Address"], "sent": 5}', 'A sheet: one email twice counts once, a row with no address is named, and today''s five go at once');
select t_ok((signature_batch_start(t_t(), current_setting('test.p')::jsonb) ->> 'again')::boolean and (select count(*) from sig_batches) = 1 and (select count(*) from sig_envelopes where batch = t_b()) = 5, 'A second press starts nothing more');
select t_ok((signature_batch_more(t_b()) ->> 'sent')::int = 0 and (signature_batch(t_b()) ->> 'today')::int = 0, 'No more go today');
select t_ok(signature_batch(t_b()) @> '{"state": "Sending", "sent": 5, "waiting": 4, "signed": 0, "out": 5}', 'The list says how far it is');
select t_ok((select count(distinct envelope) = 5 from sig_batch_people where batch = t_b()) and (select count(*) = 5 from sig_envelopes where batch = t_b() and status = 'Sent' and created_by = :'TESS'), 'Each person has an envelope of their own');
select t_ok((select person = :'CARL' and name = (select full_name from people where id = :'CARL') from sig_batch_people where batch = t_b() and email = 'carl@district.example'), 'An employee on the sheet is matched by email, so they sign in');
select t_ok(not exists (select 1 from jsonb_array_elements(signature_envelopes() -> 'envelopes') x where x ->> 'batch' is not null) and signature_templates() -> 'sends' -> 0 ->> 'title' = 'Device agreement for new hires', 'The sender''s list shows one line for it, not nine');
select t_as(:'CARL');
select t_ok(not t_allowed(signature_batch(t_b())) and not t_allowed(signature_batch_stop(t_b(), 'no')), 'Other staff see and stop none of it');

-- The next day the hourly timer sends the rest, and never twice
reset role;
update sig_envelopes set sent_at = sent_at - interval '25 hours' where batch = t_b();
select set_config('request.jwt.claim.sub', '', false);
select _sig_sweep();
select t_ok((select count(*) from sig_envelopes where batch = t_b()) = 9 and (select count(*) = count(distinct envelope) and bool_and(envelope is not null) from sig_batch_people where batch = t_b()), 'The hourly timer sends the rest the next day, one each');
select set_config('k12.org', :'ORG', false);
select t_ok((select count(*) from sig_events v join sig_envelopes e on e.id = v.envelope where e.batch = t_b() and v.event = 'sent' and v.actor_name = 'K12 Stack') = 4, 'and the history says the timer sent those');
select _sig_sweep();
select set_config('k12.org', :'ORG', false);
select t_ok((select count(*) from sig_envelopes where batch = t_b()) = 9, 'Running it again sends no one a second one');

-- Half of the day's email limit is as far as it goes
update settings set value = '100' where key = 'signature_batch_daily' and org_id = :'ORG';
insert into settings (key, value, basis) values ('email_daily_limit', '40', 'test') on conflict (org_id, key) do update set value = '40';
delete from email_outbox where id in (select id from email_outbox offset 7);
select set_config('test.mail', (select count(*)::text from email_outbox where created_at > now() - interval '1 day' and status <> 'Skipped'), false);
set role authenticated;
select t_as(:'TESS');
select t_ok((signature_batch(t_b()) ->> 'today')::int = greatest(0, 20 - current_setting('test.mail')::int), 'The day also ends at half of the district''s email limit');

-- The sender hears once, at the end
reset role;
update sig_recipients r set verify = 'Link' from sig_envelopes e where e.id = r.envelope and e.batch = t_b();
delete from notifications;
update sig_recipients r set status = 'Signed', signed_at = now() from sig_envelopes e where e.id = r.envelope and e.batch = t_b() and r.step = 1 and r.role = 'Signer';
do $$ declare e uuid; n int := 0; begin
  for e in select id from sig_envelopes where batch = t_b() order by id loop
    update sig_recipients set status = 'Signed', signed_at = now() where envelope = e and role = 'Signer'; perform _sig_complete(e); n := n + 1;
    if n = 8 then perform t_ok(not exists (select 1 from notifications), 'Eight of nine done: the sender hears nothing yet'); end if;
  end loop; end $$;
select t_ok((select count(*) from notifications where person = :'TESS' and topic = 'core.signature_batch_done') = 1 and (select count(*) from notifications) = 1, 'All nine done: one notice, not nine');
set role authenticated;
select t_ok(signature_batch(t_b()) @> '{"state": "Finished", "signed": 9, "waiting": 0}', 'and the list says it is finished');
select t_ok((signature_batch_start(t_t(), current_setting('test.p')::jsonb - 'key' || '{"look": true}') ->> 'people')::int = 0, 'Sending again leaves out everyone who has one');

-- Stopping it
reset role;
update settings set value = '300' where key = 'email_daily_limit' and org_id = :'ORG';
update settings set value = '10' where key = 'signature_batch_daily' and org_id = :'ORG';
set role authenticated;
select set_config('test.b', signature_batch_start(t_t(), jsonb_build_object('role', 'r1', 'list', (select jsonb_agg(jsonb_build_object('name', 'Q' || i, 'email', 'q' || i || '@outside.example')) from generate_series(1, 9) i))) ->> 'id', false);
select t_ok((signature_batch(t_b()) ->> 'waiting')::int > 0, 'Some of the next send wait');
select t_ok(signature_template_take_out(t_t()) ->> 'reason' like 'A send from this template is still going out%', 'A template in use is not taken out');
select t_ok(signature_batch_stop(t_b(), 'Wrong form') @> '{"allowed": true}', 'The sender stops what has not gone');
select t_ok(signature_batch(t_b()) @> '{"state": "Stopped", "waiting": 0, "stop_reason": "Wrong form"}' and (signature_batch(t_b()) ->> 'sent')::int > 0, 'What went out stays out');
select t_ok((signature_batch_more(t_b()) ->> 'sent')::int = 0, 'and no more go');
select t_ok(t_allowed(signature_template_take_out(t_t())), 'The maker takes the template out');
select t_ok(jsonb_array_length(signature_templates() -> 'templates') = 0, 'and it is offered no more');
select t_ok((select count(*) from sig_envelopes where template = t_t()) > 9 and signature_file_access(current_setting('test.path'), false), 'and envelopes made from it keep their document');

-- ===== Contract review and money papers =====
select set_config('test.e', signature_envelope_save('{"title": "Vendor agreement", "source_stack": "procurement", "source_kind": "contract", "source_id": "C-1"}') ->> 'id', false);
select set_config('test.sha', t_sha('a contract'), false);
select signature_document_set(t_e(), jsonb_build_object('name', 'c.pdf', 'bytes', 900, 'sha256', current_setting('test.sha'), 'path', signature_file_path(t_e(), current_setting('test.sha')), 'pages', '[{"w":612,"h":792}]'::jsonb));
select set_config('test.v', signature_recipients_save(t_e(), '[{"name": "Vendor", "email": "v@acme.example", "verify": "Email code"}]') -> 'ids' ->> 0, false);
select signature_fields_save(t_e(), jsonb_build_array(jsonb_build_object('recipient', current_setting('test.v'), 'kind', 'Signature', 'page', 1, 'x', 0.1, 'y', 0.6, 'w', 0.3, 'h', 0.06)));
select set_config('test.t', signature_template_save(jsonb_build_object('envelope', t_e(), 'name', 'Vendor agreement', 'roles', jsonb_build_array(jsonb_build_object('recipient', current_setting('test.v'), 'name', 'Vendor')))) ->> 'id', false);
select t_ok(signature_from_template(t_t(), '{"send": true, "people": [{"role": "r1", "name": "Vic", "email": "v@acme.example"}]}') ->> 'reason' like 'Contract review has not cleared this file%', 'A contract made into a template still waits for Contract review');
select t_ok(signature_batch_start(t_t(), '{"role": "r1", "list": [{"name": "Vic", "email": "v@acme.example"}]}') ->> 'reason' like 'Contract review has not cleared this file%', 'and so does sending it to many');
reset role;
update sig_templates set source_stack = 'payroll' where id = t_t();
set role authenticated;
select t_ok((signature_templates() -> 'templates' -> 0 ->> 'website_only')::boolean, 'A template for a paper that moves money says it is for the website only');
reset role;
