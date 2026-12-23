-- 0288 A second sign-in step, checked on the server.
-- Run: core/tests/run.sh core/tests/mfa.test.sql
\set AVA  '00000000-0000-0000-0000-000000000001'
\set SAM  '00000000-0000-0000-0000-000000000002'
\set CORA '00000000-0000-0000-0000-000000000003'
\set OWEN '00000000-0000-0000-0000-000000000004'
\set CARL '00000000-0000-0000-0000-000000000007'
\set TESS '00000000-0000-0000-0000-000000000013'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

-- The test district was made before 0288 ran, so it has a 14-day window. Start each case from a known rule.
select t_ok((select enroll_by from org_mfa where org_id = 'a0000000-0000-0000-0000-000000000001') > now() + interval '13 days',
            'A district that already existed gets 14 days to set it up');
select t_ok((select require_groups from org_mfa where org_id = 'a0000000-0000-0000-0000-000000000001') = array['admin', 'finance'],
            'Administrators and finance must use it by default');

-- Claims helpers: aal1, aal2 with a code entered p minutes ago
create or replace function t_claims(p_sub uuid, p_aal text default 'aal1', p_minutes int default 1) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_sub, 'email', 'x@district.example', 'aal', p_aal,
    'app_metadata', jsonb_build_object('provider', 'google'),
    'amr', case when p_aal = 'aal2' then jsonb_build_array(
             jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now() - make_interval(mins => p_minutes))::bigint),
             jsonb_build_object('method', 'oauth', 'timestamp', extract(epoch from now() - interval '1 hour')::bigint))
           else jsonb_build_array(jsonb_build_object('method', 'oauth', 'timestamp', extract(epoch from now())::bigint)) end)::text, false)
$$;

-- ===== Groups =====
select t_ok('admin' = any (_mfa_groups(:'AVA')), 'The System Architect is an administrator');
select t_ok('admin' = any (_mfa_groups(:'SAM')), 'The Superintendent is an administrator');
select t_ok('admin' = any (_mfa_groups(:'CORA')) and 'finance' = any (_mfa_groups(:'CORA')), 'The CFO is an administrator and finance');
select t_ok('finance' = any (_mfa_groups(:'TESS')) and not ('admin' = any (_mfa_groups(:'TESS'))), 'An AP Manager is finance');
select t_ok(not (_mfa_groups(:'CARL') && array['admin', 'finance']), 'A maintenance clerk is neither');
select t_ok(_mfa_required(:'TESS') and not _mfa_required(:'CARL'), 'So Tess must use it and Carl need not');

-- ===== During the window: asked, not blocked =====
set role authenticated;
select t_claims(:'TESS');
select t_ok(current_person_id() = :'TESS', 'Inside the 14 days, Tess still signs in without it');
select t_ok(check_sign_in() ->> 'mfa' = 'soon' and t_allowed(check_sign_in()), 'and is told to set it up soon');

-- ===== After the window: aal1 is nobody =====
reset role;
update org_mfa set enroll_by = null where org_id = 'a0000000-0000-0000-0000-000000000001';
set role authenticated;
select t_claims(:'TESS');
select t_ok(current_person_id() is null, 'Once required, Tess at aal1 is no staff member anywhere on the server');
select t_ok(check_sign_in() ->> 'mfa' = 'enroll' and not t_allowed(check_sign_in()), 'check_sign_in says set it up (not a sign-out)');
select t_ok(current_level() is null and not core_admin(), 'and holds no level or role anywhere');
select t_ok(not t_allowed(mfa_verified()), 'An aal1 token cannot record that the step was passed');
select t_ok(mfa_status() ->> 'required' = 'true' and mfa_status() ->> 'turned_on' = 'false', 'mfa_status works before the step and says why');

-- She sets it up: Supabase Auth gives her an aal2 token
select t_claims(:'TESS', 'aal2');
select t_ok(current_person_id() = :'TESS', 'With aal2 she is herself again');
select t_ok(t_allowed(check_sign_in()) and check_sign_in() ->> 'aal' = 'aal2', 'check_sign_in passes and records it');
reset role;
select t_ok(exists (select 1 from mfa_people where auth_user_id = :'TESS'), 'Her account is on the list');
select t_ok(exists (select 1 from audit_log where action = 'core.mfa.enrolled'), 'Turning it on is logged');
set role authenticated;

-- A stolen Google sign-in without the code
select t_claims(:'TESS');
select t_ok(current_person_id() is null and check_sign_in() ->> 'mfa' = 'verify', 'Next time, aal1 must enter the code');

-- Carl turns it on for himself; then it binds him too
select t_claims(:'CARL', 'aal2');
select t_ok(t_allowed(mfa_verified()), 'Carl, who need not, turns it on');
select t_claims(:'CARL');
select t_ok(current_person_id() is null, 'and from then on his aal1 sign-in must enter the code too');
select t_claims(:'CARL', 'aal2', 30);
select t_ok(not t_allowed(mfa_turn_off()), 'Turning it off needs a code from the last 10 minutes');
select t_claims(:'CARL', 'aal2', 2);
select t_ok(t_allowed(mfa_turn_off()), 'With a fresh code he may turn it off, since his role does not need it');
select t_claims(:'CARL');
select t_ok(current_person_id() = :'CARL', 'and signs in with Google alone again');
select t_claims(:'TESS', 'aal2', 2);
select t_ok(not t_allowed(mfa_turn_off()), 'Tess cannot turn it off: her role needs it');

-- ===== Fresh code for sensitive actions =====
select t_claims(:'TESS', 'aal2', 40);
select t_ok(current_person_id() = :'TESS' and not (mfa_status() ->> 'fresh')::boolean, 'aal2 from 40 minutes ago is signed in but not fresh');
select t_claims(:'TESS', 'aal2', 3);
select t_ok((mfa_status() ->> 'fresh')::boolean, 'a code from 3 minutes ago is fresh');

-- ===== Rules: only the System Architect, only with a fresh code, admin always on =====
select t_claims(:'AVA', 'aal2', 40);
select t_ok(not t_allowed(save_mfa_rules(array['finance'])), 'The System Architect needs a fresh code to change the rules');
select t_claims(:'AVA', 'aal2', 2);
select t_ok(t_allowed(save_mfa_rules(array['finance', 'hr'])), 'With one, she saves finance and HR');
reset role;
select t_ok((select require_groups from org_mfa where org_id = 'a0000000-0000-0000-0000-000000000001') @> array['admin', 'finance', 'hr'],
            'and administrators stay required even when left out');
set role authenticated;
select t_ok(not t_allowed(save_mfa_rules(array['everyone'])), 'An unknown group is refused');
select t_ok(not t_allowed(save_mfa_rules(array['admin'], now() + interval '200 days')), 'A window over 90 days is refused');
select t_claims(:'TESS', 'aal2', 2);
select t_ok(not t_allowed(save_mfa_rules(array['admin'])), 'An AP Manager cannot change them');

-- ===== Reset: two administrators, neither the person =====
select t_claims(:'AVA', 'aal2', 2);
select t_ok(not t_allowed(mfa_reset_request(:'TESS', 'short', 'in_person')), 'A reset needs a reason');
select t_ok(not t_allowed(mfa_reset_request(:'TESS', 'Lost her phone on a field trip', 'email')), 'and says how identity was checked');
select t_ok(not t_allowed(mfa_reset_request(:'AVA', 'Lost my own phone on a trip', 'in_person')), 'No one resets their own');
select t_ok(t_allowed(mfa_reset_request(:'TESS', 'Lost her phone on a field trip', 'in_person')), 'Ava asks to reset Tess');
reset role;
select id as rid from mfa_resets where person_id = :'TESS' and status = 'requested' \gset
set role authenticated;
select t_ok(not t_allowed(mfa_reset_decide(:'rid', true)), 'Ava cannot approve her own request');
select t_claims(:'TESS', 'aal2', 2);
select t_ok(not t_allowed(mfa_reset_decide(:'rid', true)), 'Tess cannot approve her own reset');
select t_ok(mfa_resets_list() = '[]'::jsonb, 'and does not see the resets list');
select t_claims(:'SAM', 'aal2', 2);
select t_ok(jsonb_array_length(mfa_resets_list()) = 1 and (mfa_resets_list() -> 0 ->> 'can_decide')::boolean, 'The Superintendent sees it and may decide');
select t_ok(t_allowed(mfa_reset_decide(:'rid', true)), 'and approves it');
reset role;
select t_ok(not exists (select 1 from mfa_people where auth_user_id = :'TESS'), 'Tess is off the list, so she must set up a new factor');
select t_ok((select status from mfa_resets where id = :'rid') = 'approved', 'The reset waits for Supabase Auth to remove her old factors');
select t_ok(exists (select 1 from notifications where person = :'TESS' and topic = 'core.mfa_changed'), 'and she is told');
set role authenticated;
select t_claims(:'TESS');
select t_ok(check_sign_in() ->> 'mfa' = 'enroll', 'At her next sign-in she sets up a new one; nothing lets her skip it');

-- The service side only
select t_ok(not has_function_privilege('authenticated', '_mfa_resets_due()', 'execute'), 'Signed-in people cannot list resets due');
select t_ok(has_function_privilege('service_role', '_mfa_reset_done(uuid)', 'execute'), 'The Edge Function can mark them done');
reset role;
select t_ok(jsonb_array_length(_mfa_resets_due()) = 1 and _mfa_reset_done(:'rid'), 'The Edge Function lists and closes it');

-- ===== Demo sessions are unchanged =====
-- Their body moved to _current_person_id_now in 0295, and to _signed_in_person in 0354. core/tests/mfa_demo.test.sql signs in as every demo login.
select t_ok(exists (select 1 from pg_proc where proname = '_signed_in_person' and prosrc like '%demo_sessions%' and prosrc like '%_mfa_need%'), 'Demo personas still sign in, and staff are still checked');
