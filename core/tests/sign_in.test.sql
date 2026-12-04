-- Wave 1, ID-01 and ID-02 (0143): verified email only, and each district's sign-in rules.
-- Run: core/tests/run.sh core/tests/sign_in.test.sql
\set AVA  '00000000-0000-0000-0000-000000000001'
\set TESS '00000000-0000-0000-0000-000000000013'
\set NEW  '00000000-0000-0000-0000-0000000000e1'
\set DUP  '00000000-0000-0000-0000-0000000000e2'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select set_config('request.jwt.claim.sub', '', false);

-- ===== ID-01: a sign-in links to a staff record only with a verified email =====
insert into people (id, full_name, title, level, email) values
  ('00000000-0000-0000-0000-0000000000e9', 'Nia New', 'AP Clerk', 2, 'nia.new@district.example');
insert into auth.users (id, email) values (:'NEW', 'nia.new@district.example');
select t_ok((select auth_user_id from people where email = 'nia.new@district.example') is null,
            'An unverified email does not claim the staff record');
update auth.users set email_confirmed_at = now() where id = :'NEW';
select t_ok((select auth_user_id from people where email = 'nia.new@district.example') = :'NEW',
            'Once the provider verifies it, the record links');
insert into auth.users (id, email, email_confirmed_at) values (:'DUP', 'NIA.NEW@district.example', now());
select t_ok((select count(*) from people where email = 'nia.new@district.example') = 1
            and (select auth_user_id from people where email = 'nia.new@district.example') = :'NEW',
            'A second account with the same email gets nothing: one person, one staff record');

-- ===== ID-02: district sign-in rules =====
set role authenticated;
-- Ava, the System Architect, signed in with Microsoft at district.example in tenant T1
select set_config('request.jwt.claims', json_build_object('sub', :'AVA', 'email', 'ava@district.example',
  'app_metadata', json_build_object('provider', 'azure'),
  'user_metadata', json_build_object('custom_claims', json_build_object('tid', '11111111-2222-3333-4444-555555555555')))::text, false);
select t_ok(current_person_id() = :'AVA', 'With no rules saved, every provider works');

select t_ok(not t_allowed(save_org_sign_in(array['google'])), 'A rule that would lock the saver out is refused');
select t_ok(position('lock you out' in save_org_sign_in(array['google']) ->> 'reason') > 0, 'and says why');
select t_ok(not t_allowed(save_org_sign_in(array['azure'], array['@bad'])), 'A malformed domain is refused');
select t_ok(not t_allowed(save_org_sign_in(array['azure'], '{}', array['not-a-tenant'])), 'A malformed tenant id is refused');
select t_ok(t_allowed(save_org_sign_in(array['azure', 'google'], array['district.example'], array['11111111-2222-3333-4444-555555555555'])),
            'The System Architect saves Microsoft and Google, district.example, one tenant');
select t_ok(current_person_id() = :'AVA', 'and still signs in');

-- Tess, AP Manager, from the wrong tenant
reset role;
update people set email = 'tess@district.example' where id = :'TESS';
set role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', :'TESS', 'email', 'tess@district.example',
  'app_metadata', json_build_object('provider', 'azure'),
  'user_metadata', json_build_object('custom_claims', json_build_object('tid', '99999999-2222-3333-4444-555555555555')))::text, false);
select t_ok(current_person_id() is null, 'A Microsoft account from another tenant is no staff member here');
select t_ok(not t_allowed(check_sign_in()), 'check_sign_in refuses it');
select t_ok(not t_allowed(save_org_sign_in(array['email'])), 'and she cannot change the rules either');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'system.sign_in.check' and outcome = 'Denied'), 'The refusal is logged');
set role authenticated;

-- The same person from the right tenant, then from Google at the district domain, then a personal Gmail
select set_config('request.jwt.claims', json_build_object('sub', :'TESS', 'email', 'tess@district.example',
  'app_metadata', json_build_object('provider', 'azure'),
  'user_metadata', json_build_object('iss', 'https://login.microsoftonline.com/11111111-2222-3333-4444-555555555555/v2.0'))::text, false);
select t_ok(current_person_id() = :'TESS', 'The district tenant passes (read from the issuer too)');
select set_config('request.jwt.claims', json_build_object('sub', :'TESS', 'email', 'tess@district.example',
  'app_metadata', json_build_object('provider', 'google'))::text, false);
select t_ok(current_person_id() = :'TESS' and t_allowed(check_sign_in()), 'Google at the district domain passes');
select set_config('request.jwt.claims', json_build_object('sub', :'TESS', 'email', 'tess@gmail.example',
  'app_metadata', json_build_object('provider', 'google'))::text, false);
select t_ok(current_person_id() is null, 'A personal address at another domain does not');
select set_config('request.jwt.claims', json_build_object('sub', :'TESS', 'email', 'tess@district.example',
  'app_metadata', json_build_object('provider', 'email'))::text, false);
select t_ok(current_person_id() is null, 'An emailed code is not allowed when the district left it out');

-- Not staff: a candidate or a parent signing in is untouched by the staff rules
select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000f1', 'email', 'parent@gmail.example',
  'app_metadata', json_build_object('provider', 'email'))::text, false);
select t_ok(t_allowed(check_sign_in()), 'Someone who is not staff (a candidate, a parent) is not checked against the staff rules');
reset role;
