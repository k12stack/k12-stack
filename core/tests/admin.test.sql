-- Core administration tests: accounts, org chart, job titles, staffing, approval paths, settings, bulk import, demo logins.
\set ARCH '00000000-0000-0000-0000-000000000001'
\set CFO  '00000000-0000-0000-0000-000000000003'
\set COO  '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set TIA  '00000000-0000-0000-0000-000000000009'
set role authenticated;

-- ===== Accounts =====
select set_config('request.jwt.claim.sub', :'ARCH', false);
select (save_person('lee.nguyen@district.example', 'Lee Nguyen', 3, 'Grounds Supervisor', 'E2001')) ->> 'id' as lee \gset
select t_ok(:'lee' <> '', 'The System Architect creates a staff account');
select t_ok(not t_allowed(save_person('bad-email', 'X', 2)), 'Emails are checked');
select t_ok(not t_allowed(save_person('lee.nguyen@district.example', 'Lee Nguyen', 9)), 'Levels run 0 to 6');
reset role;
update people set email = 'ava.architect@district.example' where id = :'ARCH';
update people set email = 'cora.finch@district.example' where id = :'CFO';
set role authenticated;
select t_ok(not t_allowed(save_person('ava.architect@district.example', 'Ava Architect', 2)), 'The Architect can''t lower their own account');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(save_person('x@district.example', 'X', 2)), 'Staff can''t create accounts');
reset role;
-- A provider-verified email (0143: an unverified one never links)
insert into auth.users (id, email, email_confirmed_at) values ('00000000-0000-0000-0000-0000000000c1', 'LEE.NGUYEN@district.example', now());
select t_ok((select auth_user_id = '00000000-0000-0000-0000-0000000000c1' from people where email = 'lee.nguyen@district.example'), 'A first sign-in with a staff email links to the staff record');
set role authenticated;

-- ===== Org chart: departments assigned to chiefs =====
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(t_allowed(save_org_unit('grounds', 'Grounds', 'department', 'coo')), 'The Architect adds a department under a chief');
select t_ok(not t_allowed(save_org_unit('mowing', 'Mowing', 'department', 'grounds')), 'A department reports to a chief, not another department');
select t_ok(not t_allowed(save_org_unit('Bad Id', 'X', 'department', 'coo')), 'Org ids are checked');
select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok(not t_allowed(authorize('procurement.po.approve', 'purchasing', 100)), 'Before the move, the COO can''t approve for Purchasing');
select t_ok(not t_allowed(assign_department_to_chief('purchasing', 'coo')), 'Chiefs can''t move departments');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok((assign_department_to_chief('purchasing', 'coo')) ->> 'from' = 'cfo', 'The Architect moves Purchasing from the CFO to the COO');
select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok(t_allowed(authorize('procurement.po.approve', 'purchasing', 100)), 'Now the COO approves for Purchasing');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select assign_department_to_chief('purchasing', 'cfo');

-- ===== Job titles and staffing =====
select t_ok(t_allowed(save_role('HVAC Supervisor', 'Manager')), 'The Architect adds a job title at a base role');
select t_ok(not t_allowed(save_role('Clerk', 'Director')), 'Base roles can''t be redefined');
select t_ok(not t_allowed(save_role('Boss', 'Emperor')), 'Base roles come from the five');
select t_ok(t_allowed(staff_department(:'lee', 'grounds', 'HVAC Supervisor', :'COO')), 'The Architect staffs a department');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(t_allowed(staff_department(:'TOM', 'maintenance', 'Specialist', :'MIKE')), 'A Director staffs their own department');
select t_ok(not t_allowed(staff_department(:'TOM', 'maintenance', 'Director', :'MIKE')), 'A Director can''t assign a role at or above their own');
select t_ok(not t_allowed(staff_department(:'TOM', 'grounds', 'Clerk')), 'A Director can''t staff another department');
select t_ok(not t_allowed(staff_department(:'DANA', 'maintenance', 'Manager')), 'No one assigns themselves');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(staff_department(:'TOM', 'maintenance', 'Clerk')), 'A Manager can''t staff the department');
select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok(t_allowed(staff_department(:'TOM', 'maintenance', 'Clerk', :'MIKE')), 'The chief staffs a department they own');

-- ===== Approval paths =====
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(t_allowed(save_approval_rule('procurement.po.approve', 'grounds', null, 'Manager', null, 'Grounds buys')), 'An approval path for one department');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000c1', false);
select t_ok(t_allowed(authorize('procurement.po.approve', 'grounds', 1000)), 'The Grounds supervisor approves Grounds purchases');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select save_approval_rule('facilities.special.approve', 'maintenance', 'lee.nguyen@district.example') as rule \gset
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000c1', false);
select t_ok(t_allowed(authorize('facilities.special.approve', 'maintenance')), 'A named approver approves in the rule''s department');
select t_ok(not t_allowed(authorize('facilities.special.approve', 'purchasing')), '... and not in any other department');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(save_approval_rule('facilities.special.approve', null, 'lee.nguyen@district.example', 'Manager')), 'One approver per rule');
select t_ok(not t_allowed(save_approval_rule('system.people.save', null, null, 'Manager')), 'System actions can''t be handed out');
select t_ok(not t_allowed(save_approval_rule('finance.payment.release', null, 'ava.architect@district.example')), 'The Architect can''t be made an approver');
select t_ok(t_allowed(remove_approval_rule((:'rule'::jsonb ->> 'id')::bigint)), 'A rule can be removed');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000c1', false);
select t_ok(not t_allowed(authorize('facilities.special.approve', 'maintenance')), 'Removing the rule removes the authority');

-- ===== Settings registry =====
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(t_allowed(set_setting('district_name', '"Sample ISD North"')), 'The Architect sets the district name');
select t_ok((set_setting('sign_in_provider', '"okta"')) ->> 'reason' like 'Choose one of: email, entra, google', 'Text settings with a list only take listed values');
select t_ok(not t_allowed(set_setting('district_timezone', '"Mars/Base"')), 'Time zones are checked');
select t_ok(not t_allowed(set_setting('departments', '{"facilities":"nowhere"}')), 'Department settings must point at real departments');
select t_ok((set_setting('board_threshold', '100000')) ->> 'reason' like '%board-action form%', 'The board threshold changes only with a board action');
select t_ok(not t_allowed(set_setting('pm_lead_days', '10')), 'The Architect doesn''t own Facilities settings');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(set_setting('pm_lead_days', '10')), 'A manager doesn''t either');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(t_allowed(set_setting('pm_lead_days', '10')), 'The Facilities director does');
select t_ok((set_setting('pm_lead_days', '100')) ->> 'reason' = 'At most 60.', 'Numbers stay in range');
select t_ok((set_setting('pm_lead_days', '"ten"')) ->> 'reason' = 'Enter a number.', 'Types are checked');
select t_ok((set_setting('wo_categories', '[]')) ->> 'reason' like 'A list needs%', 'Lists can''t be emptied');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(set_setting('ap_second_approval', '30000')), 'Finance settings need the CFO on the approval path');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select save_approval_rule('finance.settings.set', null, 'cora.finch@district.example', null, null, 'CFO');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(set_setting('ap_second_approval', '30000')), 'Then the CFO changes them');
select t_ok((select count(*) from audit_log where action = 'core.setting.set') = 0, 'Staff can''t read the audit log (the Architect can)');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok((select count(*) from audit_log where action = 'core.setting.set' and outcome = 'Allowed') = 3, 'Every setting change is audited');
select t_ok(not t_allowed(set_stack_enabled('nutrition', false)) and (select enabled from stacks where id = 'nutrition'),
            'No one flips the shared stack switch: stacks are turned on per organization');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(set_stack_enabled('nutrition', true)), 'Staff can''t either');

-- ===== Bulk import =====
select set_config('request.jwt.claim.sub', :'ARCH', false);
select import_rows('roles', '[{"title":"Grounds Lead","base_role":"Manager"},{"title":"Boss","base_role":"Emperor"}]', true) as imp \gset
select t_ok((:'imp'::jsonb ->> 'status') = 'Rejected' and (:'imp'::jsonb ->> 'errors')::int = 1, 'One bad row rejects the whole file');
select t_ok((select count(*) from roles where name = 'Grounds Lead') = 0, '... and nothing is saved');
select t_ok((:'imp'::jsonb -> 'results' -> 1 ->> 'message') like 'Base role must be%', 'The bad row says what''s wrong');
select import_rows('roles', '[{"title":"Grounds Lead","base_role":"Manager"},{"title":"Grounds Tech","base_role":"Clerk"}]') as imp \gset
select t_ok((:'imp'::jsonb ->> 'status') = 'Checked' and (select count(*) from roles where name like 'Grounds %') = 0, 'A check run saves nothing');
select t_ok((import_rows('roles', '[{"title":"Grounds Lead","base_role":"Manager"},{"title":"Grounds Tech","base_role":"Clerk"}]', true, 'roles.csv')) ->> 'status' = 'Committed', 'A clean file loads');
select t_ok((select count(*) from roles where name like 'Grounds %') = 2, 'The rows are saved');
select import_rows('roles', '[{"title":"HVAC Supervisor","base_role":"Manager"},{"title":"Irrigation Tech","base_role":"Clerk"}]', true) as imp \gset
select t_ok((:'imp'::jsonb -> 'results' -> 0 ->> 'skipped')::boolean and (:'imp'::jsonb ->> 'status') = 'Committed', 'The template''s example row is skipped, not loaded twice');
select import_rows('people', '[{"email":"a@district.example","full_name":"A","level":"2","shoe_size":"9"},{"email":"b@district.example","level":"2"}]') as imp \gset
select t_ok((:'imp'::jsonb -> 'results' -> 0 ->> 'message') = 'Unknown columns: shoe_size' and (:'imp'::jsonb -> 'results' -> 1 ->> 'message') = 'Missing: full_name', 'Unknown and missing columns are named');
select t_ok((import_rows('people', '[
  {"email":"gail.boss@district.example","full_name":"Gail Boss","level":"3","department":"grounds","job_title":"Director","supervisor_email":""},
  {"email":"gary.crew@district.example","full_name":"Gary Crew","level":"2","department":"grounds","job_title":"Grounds Tech","supervisor_email":"gail.boss@district.example"}]', true)) ->> 'status' = 'Committed', 'People load with departments and supervisors in one file');
select t_ok((select a.supervisor = (select id from people where email = 'gail.boss@district.example') from role_assignments a join people p on p.id = a.person_id where p.email = 'gary.crew@district.example'), 'Supervisors earlier in the file are found');
select t_ok((import_rows('vendors', '[{"key":"V-9","name":"Nine Supply"}]', true)) ->> 'status' = 'Rejected', 'An import runs with the importer''s own authority (the Architect can''t enter records)');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok((import_rows('vendors', '[{"key":"V-9","name":"Nine Supply","w9_on_file":"yes","exempt":"no"}]', true)) ->> 'status' = 'Committed', 'Purchasing loads vendors');
select t_ok((select w9_on_file and not exempt from vendor_profiles v join records r on r.id = v.vendor where r.key = 'V-9'), 'Yes/no cells are read');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok((import_rows('settings', '[{"key":"pm_lead_days","value":"12"}]', true)) ->> 'status' = 'Committed', 'Settings load in bulk under the same owner rules');
select t_ok((select count(*) from import_batches) = 1, 'People see their own import history');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok((select count(*) from import_batches) >= 8, 'The Architect sees every import');
select t_ok((select count(*) from import_kinds) = 185, 'Every kind of data that can be bulk loaded is listed');
select t_ok(not exists (select 1 from import_kinds where jsonb_array_length(columns) = 0), 'and each says its columns, so no real row is taken for the example (0829)');
select t_ok(not t_allowed(import_rows('spaceships', '[{"a":1}]')), 'Unknown kinds are refused');
reset role;
set role anon;
do $$ begin
  perform import_rows('roles', '[]');
  raise exception 'FAIL - anon imported';
exception when insufficient_privilege then
  raise notice 'ok - Signed-out visitors can''t import';
end $$;
reset role;

-- ===== Demo logins =====
-- Demo staff and a demo renter organization, as the demo seed creates them
insert into people (id, full_name, title, level, demo) values
  ('00000000-0000-0000-0000-0000000000d1', 'Demo System Architect', 'System Architect', 6, true),
  ('00000000-0000-0000-0000-0000000000d2', 'Demo Facilities Director', 'Director of Maintenance', 3, true);
insert into role_assignments (person_id, department_id, role) values ('00000000-0000-0000-0000-0000000000d2', 'maintenance', 'Director');
insert into rental_orgs (id, name, status) values ('00000000-0000-0000-0000-0000000000d9', 'Demo Soccer Club', 'Verified');
insert into demo_personas (key, label, description, person, renter_org, sort) values
  ('core', 'Core (System Architect)', 'Accounts, org chart, settings, imports', '00000000-0000-0000-0000-0000000000d1', null, 1),
  ('facilities', 'Facilities', 'Work orders, PM, inspections', '00000000-0000-0000-0000-0000000000d2', null, 4),
  ('renter', 'Renter', 'An outside group booking a gym', null, '00000000-0000-0000-0000-0000000000d9', 9),
  ('fake', 'Not demo', 'A real person must never become a persona', :'MIKE', null, 10);
insert into auth.users (id, is_anonymous) values ('00000000-0000-0000-0000-0000000000e1', true), ('00000000-0000-0000-0000-0000000000e2', false);
set role authenticated;
select set_config('request.jwt.claim.sub', '', false);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","is_anonymous":true}', false);
select t_ok((start_demo('core')) ->> 'reason' = 'Demo logins are off for this district.', 'Demo logins are off by default');
reset role;
update settings set value = 'true' where key = 'demo_mode';
set role authenticated;
select t_ok(t_allowed(start_demo('core')), 'With demo mode on, a demo session picks the Core login');
select t_ok((whoami() -> 'person' ->> 'level')::int = 6 and whoami() ->> 'persona' = 'core', 'The demo session is the demo System Architect');
select t_ok(t_allowed(save_person('demo.added@district.example', 'Added In Demo', 2)), 'The Core demo creates accounts');
select t_ok(t_allowed(start_demo('facilities')), 'The visitor switches to the Facilities demo');
select t_ok(t_allowed(set_setting('pm_lead_days', '14')), 'The Facilities demo works as the Facilities director');
select t_ok(not t_allowed(save_person('x2@district.example', 'X', 2)), '... and no longer as the Architect');
select t_ok(t_allowed(start_demo('renter')), 'The visitor switches to the renter demo');
select t_ok(whoami() -> 'person' = 'null'::jsonb and whoami() -> 'renter_org' ->> 'name' = 'Demo Soccer Club', 'The renter demo is a renter, not staff');
select t_ok(t_allowed(start_demo('fake')) and whoami() -> 'person' = 'null'::jsonb, 'A persona pointing at a real person gives no access');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e2","is_anonymous":false}', false);
select t_ok(not t_allowed(start_demo('core')), 'A real (non-demo) account can''t start a demo');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","is_anonymous":true}', false);
select start_demo('core');
reset role;
update settings set value = 'false' where key = 'demo_mode';
set role authenticated;
select t_ok(whoami() -> 'person' = 'null'::jsonb, 'Turning demo mode off ends every demo session''s access');
select t_ok(t_allowed(end_demo()), 'A demo session can end');
