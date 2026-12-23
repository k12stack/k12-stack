-- Department approvals on the phone take Face ID, checked by the district; releasing payment is on the website
-- (0273, Thomas, Dec 19). On the demo district: a director adds a phone, waits, approves a requisition through the
-- signed challenge, and nothing runs without the district marking the signature checked.
-- Run: core/tests/run.sh core/tests/face_id_approvals_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_cleanliness.sql
\i supabase/seed/demo_safety.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('fi' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('fi' || key)::uuid, key from demo_personas where person is not null;
create function fi_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('fi' || p_persona)::uuid::text, false) $$;
create function fi_has(p_key text) returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(my_work() -> 'items') i where i ->> 'key' = p_key) $$;
-- A made-up public key in the phone's shape: 0x04 and 64 bytes.
\set PUB 'BAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8gISIjJCUmJygpKissLS4vMDEyMzQ1Njc4OTo7PD0+P0A='
set role authenticated;

-- ===== Releasing a payment run is on the website =====
select fi_as('bo_ap_manager');
select t_ok(not (release_key_status() ->> 'may_release')::boolean, 'No one releases a payment run from the phone');
select t_ok((release_challenge('RUN-1', gen_random_uuid()) ->> 'website')::boolean, 'and the phone is told it is done on the website');

-- ===== A director adds a phone =====
select fi_as('wo_director');
select t_ok((release_key_status() ->> 'may_approve')::boolean, 'Staff may add a phone for Face ID approvals');
select t_ok(fi_has('Approve a requisition:REQ-1004'), 'REQ-1004 is on the director''s list');
select (register_release_key(:'PUB', 'Test iPhone') ->> 'id') as phone \gset
select t_ok(:'phone' <> '', 'The phone is added');
select t_ok(not t_allowed(register_release_key('not a key', 'iPhone')), 'Something that is not a public key is refused');
select t_ok(not t_allowed(register_release_key(:'PUB', 'Again')), 'The same key is not added twice');
select t_ok((release_key_status() -> 'keys' -> 0 ->> 'device') = 'Test iPhone', 'The person sees the phone on their list');
reset role;
select t_ok((select count(*) from notifications n where n.topic = 'finance.release_phone' and n.person = (select person from demo_personas where key = 'wo_director')) = 1,
            'The person is told a phone was added');
select t_ok((select count(*) from audit_log where action = 'finance.payment.release_phone') = 1, 'Adding the phone is in the audit log');
set role authenticated;
select t_ok(approval_challenge('finance.needs_me', 'Approve a requisition:REQ-1004', null, :'phone'::uuid) ->> 'reason' like 'This phone can approve with Face ID from%',
            'A new phone waits before it can approve');
reset role;
update release_keys set usable_from = now() - interval '1 minute' where id = :'phone';
set role authenticated;

-- ===== What may and may not be approved with Face ID =====
select t_ok(approval_challenge('finance.needs_me', 'Approve an invoice:INV-1', null, :'phone'::uuid) ->> 'reason' = 'That step does not take Face ID on the phone. Open it on the website.',
            'Business and Finance''s own steps do not');
select t_ok(not (approval_challenge('finance.needs_me', 'Approve a requisition:REQ-1011', null, :'phone'::uuid) ->> 'allowed')::boolean,
            'A requisition that is not on the person''s list cannot be approved');

-- ===== The signed approval =====
select approval_challenge('finance.needs_me', 'Approve a requisition:REQ-1004', null, :'phone'::uuid) as ch \gset
select t_ok((:'ch'::jsonb ->> 'allowed')::boolean and :'ch'::jsonb ->> 'payload' like 'k12stack-approve-v1|%|finance.needs_me|Approve a requisition:REQ-1004|%',
            'The challenge names the district, the step and the requisition');
select t_ok((release_proof_input((:'ch'::jsonb ->> 'challenge')::uuid) ->> 'public_key') = :'PUB', 'The service checks it against the phone''s own key');
select t_ok(not (release_payment_run_verified((:'ch'::jsonb ->> 'challenge')::uuid) ->> 'allowed')::boolean and fi_has('Approve a requisition:REQ-1004'),
            'Nothing is approved until the district has checked the signature');
reset role;
select t_ok(_release_mark_verified((:'ch'::jsonb ->> 'challenge')::uuid), 'The service marks the signature checked');
set role authenticated;
select t_ok((release_payment_run_verified((:'ch'::jsonb ->> 'challenge')::uuid) ->> 'face_id')::boolean, 'Then the approval runs, as the director');
select t_ok(not fi_has('Approve a requisition:REQ-1004'), 'and REQ-1004 leaves the director''s list');
select t_ok(not (release_payment_run_verified((:'ch'::jsonb ->> 'challenge')::uuid) ->> 'allowed')::boolean, 'A challenge is used once');

-- ===== Someone else's phone =====
select fi_as('pm_chief');
select t_ok((approval_challenge('finance.needs_me', 'Approve a requisition:REQ-1006', null, :'phone'::uuid) ->> 'set_up')::boolean,
            'No one approves with another person''s phone');
select t_ok(not t_allowed(remove_release_key(:'phone'::uuid)), 'or removes it');

-- ===== Removing the phone =====
select fi_as('wo_director');
select t_ok(t_allowed(remove_release_key(:'phone'::uuid)), 'The person can remove the phone');
select t_ok(release_key_status() -> 'keys' = '[]', 'and it is off their list');
select t_ok((approval_challenge('finance.needs_me', 'Approve a requisition:REQ-1006', null, :'phone'::uuid) ->> 'set_up')::boolean,
            'A removed phone cannot approve');
reset role;
