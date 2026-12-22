-- Signatures in the work list, signed on the phone with Face ID (0299). Thomas, Dec 22: "I want signatures to be
-- imbedded in the workflow not separate and not repeated multiple times on a page. If a signature is needed it shows
-- up in the task list and you can sign with face ID." On the demo district: each signer sees "Sign: ..." in their own
-- work list only when it is their turn; the phone's signature is recorded only after the district has checked the
-- Face ID signature; papers that move money show but are signed on the website; Signatures is in no one's Areas.
-- Run: core/tests/run.sh core/tests/signature_todo_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_signature_todos.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('sg' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('sg' || key)::uuid, key from demo_personas where person is not null;
create function sg_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('sg' || p_persona)::uuid::text, false) $$;
-- The person's signature to-dos.
create function sg_items() returns jsonb language sql as $$
  select coalesce(jsonb_agg(x order by x ->> 'key'), '[]') from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'core.signatures' $$;
create function sg_has(p_key text) returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(sg_items()) x where x ->> 'key' = p_key) $$;
-- Whether a persona is given a Signatures screen anywhere in the phone's Areas.
create function sg_areas_have_signatures(p_persona text) returns boolean language plpgsql as $$
begin
  perform sg_as(p_persona);
  return exists (select 1 from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s where s ->> 'screen' = 'Signatures');
end $$;
grant execute on function sg_as(text), sg_items(), sg_has(text), sg_areas_have_signatures(text) to authenticated;
\set CO '5a9e0000-0000-4000-8000-000000000003'
\set OFFER '5a9e0000-0000-4000-8000-000000000004'
\set VENDOR '5a9e0000-0000-4000-8000-000000000001'
-- Made-up public keys in the phone's shape: 0x04 and 64 bytes. A one-pixel PNG for the signature.
\set PUB 'BAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8gISIjJCUmJygpKissLS4vMDEyMzQ1Njc4OTo7PD0+P0A='
\set PUB2 'BGRlZmdoaWprbG1ub3BxcnN0dXZ3eHl6e3x9fn+AgYKDhIWGh4iJiouMjY6PkJGSk5SVlpeYmZqbnJ2en6ChoqM='
\set PNG 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=='
select _tz() as tz \gset

-- ===================================================================== Registration
select t_ok(exists (select 1 from core_providers where kind = 'todo' and key = 'core.signatures' and module = 'core'),
            'Signatures registers a to-do source in Core, so it is on every district''s list');
select t_ok(exists (select 1 from core_providers where kind = 'review' and key = 'core.signatures'), 'with a card behind it');
select t_ok(not has_function_privilege('authenticated', '_sig_submit(sig_recipients, jsonb, text)', 'execute')
        and not has_function_privilege('authenticated', '_sig_sign_verified(release_challenges)', 'execute')
        and not has_function_privilege('authenticated', 'signature_todo(jsonb)', 'execute'),
            'No one calls the signing step or the to-do source directly');
select t_ok(has_function_privilege('authenticated', 'signature_challenge(uuid, jsonb, uuid)', 'execute')
        and not has_function_privilege('anon', 'signature_challenge(uuid, jsonb, uuid)', 'execute'), 'Only a signed-in person asks for a signing challenge');

set role authenticated;

-- ===================================================================== Each signer sees their own, in turn
select sg_as('pm_director');
select t_ok(my_work() ->> 'time_zone' = :'tz', 'The work list says its dates are in the district''s time zone');
select t_ok(sg_has('sign:' || :'CO'), 'The Construction Director sees the change order in their work list');
select t_ok((select x ->> 'title' from jsonb_array_elements(sg_items()) x where x ->> 'key' = 'sign:' || :'CO') = 'Sign: Change order 3 on CC-100: revise storm drain (demo)',
            'titled "Sign:" and the document');
reset role;
select (expires_at at time zone _tz())::date::text as co_due from sig_envelopes where id = :'CO' \gset
set role authenticated;
select t_ok((select x ->> 'due' from jsonb_array_elements(sg_items()) x where x ->> 'key' = 'sign:' || :'CO') = :'co_due',
            'due the day signing closes, in the district''s time zone');
select t_ok((select x ->> 'link' from jsonb_array_elements(sg_items()) x where x ->> 'key' = 'sign:' || :'CO') = '#/signatures?e=' || :'CO',
            'and its link opens the envelope');
select t_ok((my_work_review('core.signatures', 'sign:' || :'CO') -> 'review' -> 'next' ->> 'text') = 'After you sign, it goes to Demo Operations Chief.',
            'The card says who signs next');
select t_ok((my_work_review('core.signatures', 'sign:' || :'CO') -> 'review' -> 'facts') @> '[["Signed so far", "0 of 2"]]',
            'and how many have signed');

select sg_as('pm_chief');
select t_ok(sg_has('sign:' || :'VENDOR'), 'The Operations Chief sees the vendor agreement the vendor has signed');
select t_ok(not sg_has('sign:' || :'CO'), 'but not the change order, which the Construction Director signs first');
select sg_as('hr_director');
select t_ok(sg_has('sign:' || :'OFFER'), 'The HR Director sees the offer letter');
select sg_as('pm_manager');
select t_ok(jsonb_array_length(sg_items()) = 0, 'The Project Manager who sent the change order has nothing to sign');
select t_ok(exists (select 1 from jsonb_array_elements(signature_envelopes() -> 'envelopes') e where e ->> 'id' = :'CO' and (e ->> 'mine')::boolean),
            'and still finds the envelope they sent, to remind or void it');
select sg_as('wo_tech');
select t_ok(jsonb_array_length(sg_items()) = 0, 'A technician named on no envelope has nothing to sign');

-- ===================================================================== Signing on the phone takes Face ID
select sg_as('pm_director');
select (register_release_key(:'PUB', 'Test iPhone') ->> 'id') as phone \gset
reset role;
update release_keys set usable_from = now() - interval '1 minute' where id = :'phone';
set role authenticated;
select t_ok(signature_challenge(:'CO', jsonb_build_object('signature_png', :'PNG', 'method', 'drawn'), :'phone'::uuid) ->> 'reason'
              = 'Agree to use electronic records and signatures first. Then sign again.',
            'Nothing is asked of Face ID until the signer agrees to sign electronically');
-- The signer agrees, as on the signing page: their own link, then the district's words.
select (signature_sign_link(:'CO') ->> 'token') as tok \gset
select t_ok(public_signature_open(:'tok') ->> 'state' = 'sign' and length(public_signature_open(:'tok') ->> 'consent_text') > 50,
            'The phone opens the document with the district''s words on signing electronically');
select t_ok((public_signature_consent(:'tok') ->> 'allowed')::boolean, 'The signer agrees, themselves');
select t_ok(signature_challenge(:'CO', jsonb_build_object('method', 'drawn'), :'phone'::uuid) ->> 'reason' = 'Type or draw your signature. Then sign again.',
            'A signature that is missing is caught before Face ID');
select t_ok(not (signature_challenge(:'VENDOR', jsonb_build_object('signature_png', :'PNG', 'method', 'drawn'), :'phone'::uuid) ->> 'allowed')::boolean,
            'Someone else''s document cannot be signed');
select t_ok(approval_challenge('core.signatures', 'website:' || :'CO', null, :'phone'::uuid) ->> 'reason' = 'That step does not take Face ID on the phone. Open it on the website.',
            'A key that is not a phone signature takes no Face ID');
select signature_challenge(:'CO', jsonb_build_object('signature_png', :'PNG', 'method', 'drawn', 'fields', '{}'::jsonb), :'phone'::uuid) as ch \gset
select t_ok((:'ch'::jsonb ->> 'allowed')::boolean and :'ch'::jsonb ->> 'payload' like 'k12stack-approve-v1|%|core.signatures|sign:' || :'CO' || '|%',
            'The challenge names the district, the step and the document');
select t_ok(:'ch'::jsonb ->> 'face_id' = 'Sign: Change order 3 on CC-100: revise storm drain (demo)', 'and Face ID says what is being signed');
select t_ok(not (release_payment_run_verified((:'ch'::jsonb ->> 'challenge')::uuid) ->> 'allowed')::boolean and sg_has('sign:' || :'CO'),
            'Nothing is signed until the district has checked the phone''s signature');
reset role;
select t_ok((select status from sig_recipients where envelope = :'CO' and step = 1) = 'Viewed', 'and the signer has not signed');
select t_ok(_release_mark_verified((:'ch'::jsonb ->> 'challenge')::uuid), 'The service marks the signature checked');
set role authenticated;
select t_ok((release_payment_run_verified((:'ch'::jsonb ->> 'challenge')::uuid) ->> 'face_id')::boolean, 'Then the signature is recorded, as the director');
select t_ok(not sg_has('sign:' || :'CO'), 'and the change order leaves the director''s list');
select t_ok(not (release_payment_run_verified((:'ch'::jsonb ->> 'challenge')::uuid) ->> 'allowed')::boolean, 'A challenge is used once');
reset role;
select t_ok((select status = 'Signed' and signature_png = :'PNG' and signature_method = 'drawn' from sig_recipients where envelope = :'CO' and step = 1),
            'The director''s signature is on the envelope');
select t_ok((select detail like '%on the K12 Stack app, confirmed with Face ID' from sig_events where envelope = :'CO' and event = 'signed' order by seq desc limit 1),
            'The audit trail says it was signed on the app with Face ID');
select t_ok((select value from sig_fields f join sig_recipients r on r.id = f.recipient where f.envelope = :'CO' and r.step = 1 and f.kind = 'Date signed')
              = to_char(now() at time zone _tz(), 'MM/DD/YYYY'), 'and the date fills itself in, in the district''s day');
select t_ok(_sig_chain_ok(:'CO'), 'The envelope''s audit trail is still intact');

-- ===================================================================== The next signer gets it only now
set role authenticated;
select sg_as('pm_chief');
select t_ok(sg_has('sign:' || :'CO'), 'The Operations Chief now has the change order to sign');
-- The signing page itself still signs the same way (the link, no Face ID), and the last signature completes it.
select (signature_sign_link(:'CO') ->> 'token') as tok2 \gset
select t_ok(public_signature_open(:'tok2') ->> 'state' = 'sign' and (public_signature_consent(:'tok2') ->> 'allowed')::boolean, 'On the website, the chief agrees');
select t_ok(public_signature_submit(:'tok2', jsonb_build_object('method', 'drawn')) ->> 'reason' = 'Type or draw your signature.',
            'and the signing page still checks what was filled in, in its own words');
select t_ok((public_signature_submit(:'tok2', jsonb_build_object('signature_png', :'PNG', 'method', 'typed', 'typed_name', 'Demo Operations Chief')) ->> 'completed')::boolean,
            'The last signature completes the envelope');
select t_ok(not sg_has('sign:' || :'CO'), 'and it leaves the chief''s list');
reset role;
select t_ok((select status from sig_envelopes where id = :'CO') = 'Completed', 'The change order is completed');
select t_ok((select detail not like '%Face ID%' from sig_events where envelope = :'CO' and event = 'signed' order by seq desc limit 1),
            'The website''s signature is recorded as before');
select t_ok(_sig_chain_ok(:'CO'), 'and the trail checks out');

-- ===================================================================== Papers that move money are signed on the website
-- A journal entry's paper waiting on the Finance Chief: in their list, never signed on the phone.
do $$
declare e uuid := '5a9e0000-0000-4000-8000-0000000000f1'; r uuid := '5a9e0000-0000-4000-8000-0000000000f2';
begin
  insert into sig_envelopes (id, title, status, source_stack, source_kind, source_id, file_name, file_path, file_sha256, file_bytes, pages, created_by, sent_at, expires_at, sample)
  values (e, 'Journal entry JE-9 backup (test)', 'Sent', 'finance', 'journal_entry', 'JE-9', 'je.pdf', 'sample:vendor-agreement.pdf',
          '433ac3d8f97324d7e0a949322da752f7f6beea43367b4063ef89dda96f98d1ab', 3178, '[{"w":612,"h":792}]', 'd0000000-0000-0000-0000-000000000004', now(), now() + interval '3 days', true);
  insert into sig_recipients (id, envelope, role, step, person, name, email, verify, status, notified_at, consent_at)
  values (r, e, 'Signer', 1, 'd0000000-0000-0000-0000-000000000002', 'Demo Finance Chief', 'cfo@demo.k12stack.org', 'Sign-in', 'Notified', now(), now());
  insert into sig_fields (envelope, recipient, kind, page, x, y, w, h) values (e, r, 'Signature', 1, 0.1, 0.1, 0.3, 0.05);
  perform _sig_log(e, 'sent', '1 signer(s), 0 copy recipient(s)', null, 'Demo AP Manager');
end $$;
set role authenticated;
select sg_as('bo_finance_chief');
select t_ok(sg_has('website:5a9e0000-0000-4000-8000-0000000000f1'), 'The Finance Chief sees the journal entry''s paper in their work list');
select t_ok((select x ->> 'detail' from jsonb_array_elements(sg_items()) x where x ->> 'key' = 'website:5a9e0000-0000-4000-8000-0000000000f1') like '%Signed on the K12 Stack website',
            'and it says it is signed on the website');
select t_ok((my_work_review('core.signatures', 'website:5a9e0000-0000-4000-8000-0000000000f1') -> 'review' -> 'rec' ->> 'verdict') = 'Sign it on the website',
            'Its card says so too');
select (register_release_key(:'PUB2', 'Finance iPhone') ->> 'id') as cfo_phone \gset
reset role;
update release_keys set usable_from = now() - interval '1 minute' where id = :'cfo_phone';
set role authenticated;
select t_ok(signature_challenge('5a9e0000-0000-4000-8000-0000000000f1', jsonb_build_object('signature_png', :'PNG', 'method', 'drawn'), :'cfo_phone'::uuid) ->> 'reason'
              = 'This document is signed on the K12 Stack website, where the district keeps its tighter security for money. Open it there to sign.',
            'The phone cannot sign it, even with Face ID');
select t_ok(approval_challenge('core.signatures', 'sign:5a9e0000-0000-4000-8000-0000000000f1', null, :'cfo_phone'::uuid) ->> 'reason' = 'That is not on your list. It may already be done.',
            'nor by naming it as a phone signature');
reset role;
select t_ok((select status from sig_recipients where envelope = '5a9e0000-0000-4000-8000-0000000000f1') = 'Notified', 'It is still waiting on the website');

-- ===================================================================== Signatures is in no one's Areas
select t_ok(not exists (select 1 from app_screens where screen = 'Signatures'), 'Signatures is registered for no stack''s Areas, so no demo login is given it');
set role authenticated;
select t_ok(not sg_areas_have_signatures('campus_teacher') and not sg_areas_have_signatures('pm_director') and not sg_areas_have_signatures('hr_director'),
            'A teacher, the Construction Director and the HR Director find no Signatures screen in their Areas');
reset role;
select t_ok((select bool_and(_sig_chain_ok(id)) from sig_envelopes), 'Every demo envelope''s audit trail checks out');
