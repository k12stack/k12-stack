-- Releasing a payment run from the phone with Face ID (0251), on the demo district: only someone who may release
-- adds a phone, a new phone waits, the run is checked (every approval in place, nothing held, and not released by
-- anyone who made something in it), the challenge is used once and only after the district's payment-release service
-- has checked the phone's signature, and a run that changed after the check is not released.
-- Run: core/tests/run.sh core/tests/phone_release_demo.test.sql
\i supabase/seed/demo.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('pr' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('pr' || key)::uuid, key from demo_personas where person is not null;
create function pr_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('pr' || p_persona)::uuid::text, false) $$;
create function pr_todo(p_source text) returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'key' order by x ->> 'key'), '{}') from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = p_source $$;
-- A phone's public key: 0x04 and 64 more bytes.
create function pr_key(p_seed text) returns text language sql as $$
  select encode('\x04'::bytea || sha256(p_seed::bytea) || sha256((p_seed || '2')::bytea), 'base64') $$;
-- What the district's payment-release service does once the signature checks out. Only it may call this.
create function pr_verified(p_challenge uuid) returns boolean language sql security definer as $$
  select _release_mark_verified(p_challenge) $$;
grant execute on function pr_verified(uuid) to authenticated;
create function pr_fiddle(p_sql text) returns void language plpgsql security definer as $$ begin execute p_sql; end $$;
grant execute on function pr_fiddle(text) to authenticated;
set role authenticated;

-- ===== Get a run ready: approvals, then a run made by the AP manager =====
select pr_as('bo_ap_manager');
select t_ok(t_allowed(approve_invoice('AP-7109')), 'Accounts Payable approves the invoice for pay application PA-502');
select pr_as('wo_chief');
select t_ok(t_allowed(approve_invoice('AP-7105')) and t_allowed(approve_invoice('AP-7106')) and t_allowed(approve_invoice('AP-7109')),
  'The Operations Chief gives the second approvals');
select pr_as('bo_ap_manager');
select create_payment_run() ->> 'id' as run \gset
select t_ok((select count(*) from invoices where run = :'run') = 3, 'The run has the three approved invoices');

-- ===== Who may add a phone =====
select pr_as('bo_ap_clerk');
select t_ok(not (release_key_status() ->> 'may_release')::boolean, 'The AP clerk may not release, so the app does not offer it');
select t_ok(not t_allowed(register_release_key(pr_key('clerk'), 'Clerk''s iPhone')), 'The AP clerk cannot add a phone for releasing');
select t_ok(pr_todo('finance.payment_release') = '{}', 'The AP clerk does not see the run to release');

select pr_as('bo_finance_chief');
select t_ok((release_key_status() ->> 'may_release')::boolean and release_key_status() -> 'keys' = '[]', 'The Finance Chief may release and has no phone yet');
select t_ok(not t_allowed(register_release_key('not a key', 'iPhone')), 'Something that is not a public key is refused');
select t_ok(not t_allowed(register_release_key(encode('\x05'::bytea || sha256('x'::bytea) || sha256('y'::bytea), 'base64'), 'iPhone')),
  'Only an uncompressed P-256 public key is taken');
select register_release_key(pr_key('chief'), 'Finance Chief''s iPhone') as reg \gset
select (:'reg'::jsonb ->> 'id') as key \gset
select t_ok(t_allowed(:'reg') and not (:'reg'::jsonb ->> 'ready')::boolean and :'reg'::jsonb ->> 'say' like 'This phone can release payment runs with your Face ID from %',
  'A new phone is added, and says when it can release');
select t_ok((release_key_status() -> 'keys' -> 0 ->> 'device') = 'Finance Chief''s iPhone', 'The person sees the phone on their list');
select t_ok(not t_allowed(register_release_key(pr_key('chief'), 'Again')), 'The same key is not added twice');
reset role;
select t_ok((select count(*) from notifications n where n.topic = 'finance.release_phone'
              and n.person = (select person from demo_personas where key = 'bo_finance_chief')) = 1,
  'The person is told a phone was added for releasing payments');
select t_ok((select count(*) from audit_log where action = 'finance.payment.release_phone') = 1, 'Adding the phone is in the audit log');
set role authenticated;

-- ===== The to-do list and the guided step =====
select t_ok(pr_todo('finance.payment_release') = array['Release:' || :'run'], 'The run is on the Finance Chief''s to-do list');
select t_ok((select s -> 'decide' ->> 'source' from jsonb_array_elements(answer_step('capital.contractor_pay', 'answer', '{"facts":{}}') -> 'answer' -> 'steps') s
              where s ->> 'step' like 'Accounts Payable releases payment run%' and (s ->> 'mine')::boolean limit 1) = 'finance.payment_release',
  'The guided contractor pay step "release" opens the Face ID release when it is the person''s own');
select pr_as('bo_ap_manager');
select t_ok(pr_todo('finance.payment_release') = '{}', 'The AP manager made the run and approved its invoices, so it is not on their list');
select pr_as('bo_finance_chief');

-- ===== A new phone waits =====
select t_ok(release_challenge(:'run', :'key') ->> 'reason' like 'This phone can release payments from %', 'A new phone cannot release until the wait is over');
select pr_fiddle(format('update release_keys set usable_from = now() - interval ''1 minute'' where id = %L', :'key'));

-- ===== Someone who made something in the run cannot release it =====
select pr_as('bo_ap_manager');
select register_release_key(pr_key('manager'), 'AP Manager''s iPhone') ->> 'id' as mkey \gset
select pr_fiddle(format('update release_keys set usable_from = now() - interval ''1 minute'' where id = %L', :'mkey'));
select t_ok(not t_allowed(release_challenge(:'run', :'mkey')), 'The AP manager, who made the run, gets no challenge for it');
select t_ok(not t_allowed(release_challenge(:'run', :'key')), 'Nobody can use another person''s phone key');

-- ===== The challenge =====
select pr_as('bo_finance_chief');
select release_challenge(:'run', :'key') as ch \gset
select (:'ch'::jsonb ->> 'challenge') as c1 \gset
select t_ok(t_allowed(:'ch') and (:'ch'::jsonb #>> '{facts,approvals_in_place}')::boolean and jsonb_array_length(:'ch'::jsonb #> '{facts,holds}') = 0,
  'The run is ready: every approval is in place and nothing holds it');
select t_ok(:'ch'::jsonb ->> 'payload' like 'k12stack-release-v1|a0000000-0000-0000-0000-000000000001|' || :'run' || '|%|AP-7105,AP-7106,AP-7109|%',
  'The challenge names the district, the run, its total and its invoices');
select t_ok(:'ch'::jsonb ->> 'face_id' like 'Release ' || :'run' || ': $%', 'Face ID is asked with the run and its total');
select t_ok((select bool_and(x ->> 'approved' is not null and (not (x ->> 'needs_second')::boolean or x ->> 'second' is not null))
               from jsonb_array_elements(:'ch'::jsonb #> '{facts,invoices}') x), 'Each invoice shows who approved it, and the second approval where needed');
select t_ok(not t_allowed(release_payment_run_verified(:'c1')), 'Without the service''s signature check, nothing is released');

select pr_as('bo_ap_manager');
select t_ok(not t_allowed(release_proof_input(:'c1')), 'Someone else cannot get the challenge checked');
select pr_as('bo_finance_chief');
select t_ok(release_proof_input(:'c1') ->> 'public_key' = pr_key('chief'), 'The service checks the signature against the person''s own phone key');
do $$ begin
  perform _release_mark_verified(gen_random_uuid());
  raise exception 'a signed-in person could mark a challenge checked';
exception when insufficient_privilege then null;
end $$;
select t_ok(true, 'A signed-in person cannot mark a challenge checked themselves');

-- ===== A run that changed after the check is not released =====
select t_ok(pr_verified(:'c1'), 'The service marks the challenge checked');
select t_ok(not pr_verified(:'c1'), 'A challenge is checked once');
select pr_fiddle(format('update payment_runs set total = total + 1 where id = %L', :'run'));
select t_ok(release_payment_run_verified(:'c1') ->> 'reason' like '% changed after you looked at it. Nothing was released.%',
  'A run whose total changed after Face ID is not released');
select pr_fiddle(format('update payment_runs set total = total - 1 where id = %L', :'run'));
select t_ok(not t_allowed(release_payment_run_verified(:'c1')), 'A used challenge cannot be tried again');
select t_ok((select status from payment_runs where id = :'run') = 'Draft', 'The run is still a draft');

-- ===== Out of time =====
select release_challenge(:'run', :'key') ->> 'challenge' as c2 \gset
select pr_fiddle(format('update release_challenges set expires_at = now() - interval ''1 second'' where id = %L', :'c2'));
select t_ok(release_proof_input(:'c2') ->> 'reason' like 'The release check ran out of time%', 'A challenge lasts two minutes');
select t_ok(not pr_verified(:'c2'), 'An expired challenge cannot be marked checked');

-- ===== Released =====
select release_challenge(:'run', :'key') ->> 'challenge' as c3 \gset
select t_ok(pr_verified(:'c3'), 'The service checks the Face ID signature');
select release_payment_run_verified(:'c3') as done \gset
select t_ok(t_allowed(:'done') and :'done'::jsonb ->> 'say' like 'Released ' || :'run' || ': $% for 3 invoices. The invoices are marked paid.',
  'The run is released, and the phone says what was paid');
reset role;
select t_ok((select status = 'Released' and released_with_key = :'key'::uuid
                    and released_by = (select person from demo_personas where key = 'bo_finance_chief') from payment_runs where id = :'run'),
  'The run records who released it and with which phone');
select t_ok((select bool_and(status = 'Paid') from invoices where run = :'run'), 'Its invoices are paid');
select t_ok((select count(*) from audit_log where action = 'finance.payment.release_face_id') = 1, 'The Face ID release is in the audit log');
set role authenticated;
select pr_as('bo_finance_chief');
select t_ok(not t_allowed(release_payment_run_verified(:'c3')), 'The challenge cannot release twice');
select t_ok(pr_todo('finance.payment_release') = '{}', 'The run is off the to-do list');

-- ===== Removing the phone =====
select t_ok(t_allowed(remove_release_key(:'key')), 'The person can remove the phone');
select t_ok(release_key_status() -> 'keys' = '[]', 'It is off their list');
select t_ok(release_challenge(:'run', :'key') ->> 'set_up' = 'true', 'A removed phone cannot ask for a challenge');
select pr_as('bo_finance_chief');
select t_ok(not t_allowed(remove_release_key(:'mkey')), 'Someone else''s phone cannot be removed');
