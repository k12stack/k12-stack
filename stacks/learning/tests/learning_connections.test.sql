-- fixture: none  (written against core/tests/seed.sql alone; moved from core/tests in work order task 5)
-- Teaching and Learning, phase 5 (0080): connections. Two keys (System Architect + district policy ai.connectors),
-- cloud files, LTI 1.3 (launch, scores held for the teacher, roster by pseudonym), OneRoster CSV import, the Claude
-- connector (reads curriculum, drafts only, no student information), and Canva's token plumbing.
\set ARCH '00000000-0000-0000-0000-000000000001'
\set SUPT '00000000-0000-0000-0000-000000000002'
\set COO  '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
\set PRIN '00000000-0000-0000-0000-000000000020'
\set SEC  '00000000-0000-0000-0000-000000000021'
\set TCH  '00000000-0000-0000-0000-000000000023'
\set TCH2 '00000000-0000-0000-0000-000000000024'
\set CNI  '00000000-0000-0000-0000-000000000025'
\set GA   'e0000000-0000-0000-0000-000000000001'
\set AVA  'f0000000-0000-0000-0000-000000000001'
\set ORG  'a0000000-0000-0000-0000-000000000001'
select set_config('k12.org', :'ORG', false);

insert into auth.users (id) values (:'PRIN'), (:'SEC'), (:'TCH'), (:'TCH2'), (:'CNI'), (:'AVA');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'pat@d.example'), (:'SEC', :'SEC', 'Sue Office', 'Administrative Assistant', 2, 'sue@d.example'),
  (:'TCH', :'TCH', 'Terry Teacher', 'Teacher', 2, 'terry@d.example'), (:'TCH2', :'TCH2', 'Tina Other', 'Teacher', 2, 'tina@d.example'),
  (:'CNI', :'CNI', 'Cam Curriculum', 'Director', 3, 'cam@d.example');
insert into records (id, kind, key, name) values ('c0000000-0000-0000-0000-000000000001', 'location', 'RBE', 'Riverbend Elementary');
insert into org_units (id, name, kind, reports_to, head_person, location) values
  ('campus_rbe', 'Riverbend Elementary', 'campus', 'supt', :'PRIN', 'c0000000-0000-0000-0000-000000000001');
insert into org_units (id, name, kind, reports_to) values ('curriculum_instruction', 'Curriculum and Instruction', 'department', 'supt') on conflict do nothing;
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'PRIN', 'campus_rbe', 'Principal', :'SUPT'), (:'SEC', 'campus_rbe', 'Administrative Assistant', :'PRIN'),
  (:'TCH', 'campus_rbe', 'Teacher', :'PRIN'), (:'TCH2', 'campus_rbe', 'Teacher', :'PRIN'), (:'CNI', 'curriculum_instruction', 'Director', :'SUPT');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, email, auth_user_id) values
  (:'AVA', 'S-1001', 'Ava', 'Sample', current_date - interval '13 years', '7', 'c0000000-0000-0000-0000-000000000001', 'ava@students.d.example', :'AVA');
insert into academic_sessions (id, name, kind, starts_on, ends_on) values
  ('a5000000-0000-0000-0000-000000000001', '2026-27', 'school_year', current_date - 100, current_date + 150);
insert into standards (framework, code, statement, subject, grade) values ('TEKS', '7.4(A)', 'Represent constant rates of change (test text)', 'Mathematics', '7');

set role authenticated;
select set_config('request.jwt.claim.sub', :'CNI', false);
select save_course('MATH7', 'Math, Grade 7', 'Mathematics', '{7}', null, true);
select set_config('request.jwt.claim.sub', :'PRIN', false);
select save_class('MATH7', 'RBE', '2026-27', '01', '1', 'terry@d.example') ->> 'id' as cls \gset
select enroll_student(:'cls', 'S-1001');
select set_config('request.jwt.claim.sub', :'TCH', false);
select save_curriculum_item(null, 'Rates warm-up', 'lesson', 'MATH7') ->> 'id' as item \gset

-- ===== Key one: the System Architect =====
select t_ok(not t_allowed(set_lms_connection('google_files', true, '{"client_id":"x.apps.googleusercontent.com"}')), 'A teacher can''t turn on a connection');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(set_lms_connection('google_files', true, '{"client_secret":"abc"}')), 'Settings that aren''t the connection''s public fields are refused');
select t_ok(not t_allowed(set_lms_connection('microsoft_files', true, format('{"client_id":"%s"}', '-----' || 'BEGIN PRIV' || 'ATE KEY-----')::jsonb)), 'Something that looks like a credential is refused');
select t_ok(not t_allowed(set_lms_connection('microsoft_files', true, '{"sharepoint_url":"http://d.sharepoint.com"}')), 'Addresses must be https');
select t_ok(not t_allowed(set_lms_connection('canva', true, '{}', array['canva secret'])), 'Secret names are names, not values');
select t_ok(t_allowed(set_lms_connection('google_files', true, '{"client_id":"123.apps.googleusercontent.com","app_id":"123"}')), 'The Architect turns on Google Drive files');
select set_lms_connection('lti', true, '{"issuer":"https://k12.example/functions/v1/lti"}');
select set_lms_connection('claude_mcp', true, '{"vendor":"Anthropic","model":"claude"}');
select set_lms_connection('canva', true, '{"client_id":"OC-test"}');
select set_config('request.jwt.claim.sub', :'TCH', false);
select connection_check('google_files', '{curriculum}') as cc \gset
select t_ok(not t_allowed(:'cc'::jsonb) and :'cc'::jsonb ->> 'reason' like '%ai.connectors%', 'Switched on but not in district policy: still blocked');
select t_ok(not t_allowed(attach_cloud_file('library_item', :'item', 'google_files', '{"name":"Slides","url":"https://docs.google.com/presentation/d/abc"}')),
  'so a teacher can''t attach a Drive file yet');

-- ===== Key two: district policy, through the legal configuration lifecycle =====
reset role;
set role authenticated;
select set_config('request.jwt.claim.sub', :'SUPT', false);
select assign_legal_role('records_management_officer', :'DANA', 'Board minutes item 7');
select set_config('request.jwt.claim.sub', :'COO', false);
select record_ai_vendor('Anthropic', 'DPA on file (test)', false, true, false, 'us');
select (propose_legal_change('ai.connectors', '{"google_files":{"data":["curriculum"]},"canva":{"data":["curriculum"]},"lti":{"data":["curriculum","student_pii"]},"claude_mcp":{"data":["curriculum","class_names"]}}',
  'Approve connectors', 'CTO memo')) ->> 'id' as p1 \gset
select (propose_legal_change('ai.approved_vendors', '["Anthropic"]', 'Approve Anthropic', 'CTO memo')) ->> 'id' as p2 \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select approve_legal_change(:'p1', 'records_management_officer'), approve_legal_change(:'p2', 'records_management_officer');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(t_allowed(connection_check('google_files', '{curriculum}')), 'Both keys turned: Drive files open for curriculum');
select t_ok(not t_allowed(connection_check('google_files', '{student_pii}')), 'but not for student information');
select t_ok(not t_allowed(connection_check('microsoft_files', '{curriculum}')), 'A connection the Architect never turned on stays closed');
select t_ok((my_connections() -> 'connections' -> 'google_files' ->> 'open')::boolean and (my_connections() -> 'connections' -> 'google_files' -> 'config' ->> 'client_id') like '%googleusercontent%',
  'Screens get open connections with their public settings');

-- ===== Cloud files =====
select t_ok(not t_allowed(attach_cloud_file('library_item', :'item', 'google_files', '{"name":"Evil","url":"https://evil.example/docs.google.com"}')), 'Only the provider''s own addresses');
select t_ok(t_allowed(attach_cloud_file('library_item', :'item', 'google_files', '{"name":"Slides","url":"https://docs.google.com/presentation/d/abc","mime":"application/vnd.google-apps.presentation"}')),
  'A Drive file is linked to the teacher''s material');
reset role;
select t_ok((select links -> 0 ->> 'provider' from curriculum_items where id = :'item') = 'google_files', 'It is stored as a link, with its provider');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(attach_cloud_file('library_item', :'item', 'google_files', '{"name":"x","url":"https://docs.google.com/d/x"}')), 'Another teacher can''t add files to it');

-- ===== LTI 1.3 =====
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(save_lti_tool('Reading Lab', 'Vendor', 'dep-1', 'https://tool.example/login', 'https://tool.example/launch', 'https://tool.example/jwks', array['https://tool.example/launch'])),
  'Only the Architect registers tools');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(save_lti_tool('Reading Lab', 'Vendor', 'dep-1', 'https://tool.example/login', 'https://tool.example/launch', 'https://tool.example/jwks',
  array['https://tool.example/launch'], '{ags_score}', false, false, true, null)), 'Student launches need the district''s contract on file (TEC §32.153(d))');
select save_lti_tool('Reading Lab', 'Vendor', 'dep-1', 'https://tool.example/login', 'https://tool.example/launch', 'https://tool.example/jwks',
  array['https://tool.example/launch'], '{ags_lineitem,ags_score,nrps}', false, false, true, 'DPA 2026-14') as tool \gset
select (:'tool'::jsonb ->> 'id') as tid, (:'tool'::jsonb ->> 'client_id') as client \gset
select t_ok(:'client' like :'ORG' || '.%', 'The client id carries the district so the server can find it');
-- Since 0694 the curriculum office approves what the Architect registered, with the contract's last day
select t_ok(not t_allowed(approve_lti_tool(:'tid', true, '{}', '{}', null, 'DPA 2026-14', current_date + 200)), 'The Architect approves nothing');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(add_lti_link(:'cls', :'tid', 'Fluency check', 20)), 'A tool nobody approved can''t be added to a class');
select set_config('request.jwt.claim.sub', :'CNI', false);
select t_ok(t_allowed(approve_lti_tool(:'tid', true, '{}', '{}', null, 'DPA 2026-14', current_date + 200)), 'Curriculum and Instruction approves it');
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(add_lti_link(:'cls', :'tid', 'Reading Lab')), 'Only the class''s teacher adds a tool');
select set_config('request.jwt.claim.sub', :'TCH', false);
select add_lti_link(:'cls', :'tid', 'Fluency check', 20) as lk \gset
select (:'lk'::jsonb ->> 'id') as link, (:'lk'::jsonb ->> 'assignment') as asg \gset
select t_ok(:'asg' is not null, 'With scores on, the link gets a gradebook column');
select lti_begin_launch(:'link') as bl \gset
select t_ok(t_allowed(:'bl'::jsonb) and :'bl'::jsonb -> 'params' ->> 'client_id' = :'client' and :'bl'::jsonb ->> 'login_url' = 'https://tool.example/login',
  'A teacher''s launch starts at the tool''s login with the platform''s parameters');
select (:'bl'::jsonb -> 'params' ->> 'login_hint') as lh, (:'bl'::jsonb -> 'params' ->> 'lti_message_hint') as mh \gset
select t_ok((select count(*) from jsonb_object_keys(:'bl'::jsonb -> 'params')) = 6, 'Only the six OIDC login parameters go to the tool');
-- The browser can't sign its own launch
do $$ begin
  begin perform lti_launch_claims('a', 'b', 'c', 'd', 'e', 'f'); raise exception 'callable'; exception when insufficient_privilege then null; end;
end $$;
select t_ok(true, 'The id_token claims are only for the server');
reset role;
set role service_role;
select set_config('k12.org', '', false);
select t_ok(lti_launch_claims(:'lh', :'mh', :'client', 'https://evil.example/cb', 'n-1', 'https://k12.example/functions/v1/lti') ->> 'reason' = 'unauthorized_client',
  'A redirect the tool didn''t register is refused');
select lti_launch_claims(:'lh', :'mh', :'client', 'https://tool.example/launch', 'n-1', 'https://k12.example/functions/v1/lti') as lc \gset
select t_ok(t_allowed(:'lc'::jsonb) and :'lc'::jsonb -> 'claims' ->> 'https://purl.imsglobal.org/spec/lti/claim/version' = '1.3.0'
        and :'lc'::jsonb -> 'claims' -> 'https://purl.imsglobal.org/spec/lti/claim/roles' ->> 0 like '%#Instructor', 'The launch carries LTI 1.3 claims for an instructor');
select t_ok(not (:'lc'::jsonb -> 'claims' ? 'name') and not (:'lc'::jsonb -> 'claims' ? 'email') and length(:'lc'::jsonb -> 'claims' ->> 'sub') = 64,
  'The tool gets a pseudonymous id, not a name or email');
select t_ok(:'lc'::jsonb -> 'claims' -> 'https://purl.imsglobal.org/spec/lti-ags/claim/endpoint' ->> 'lineitem' like 'https://k12.example/functions/v1/lti/ags/%',
  'and the grade service address');
select t_ok(lti_launch_claims(:'lh', :'mh', :'client', 'https://tool.example/launch', 'n-2', 'https://k12.example/functions/v1/lti') ->> 'reason' = 'login_required',
  'A launch is used once');
reset role;
select set_config('k12.org', :'ORG', false);
set role authenticated;
-- A draft isn't open to anyone in the class yet, in the tool either (0694)
select set_config('request.jwt.claim.sub', :'AVA', false);
select t_ok(not t_allowed(lti_begin_launch(:'link')), 'A student can''t open a tool through work that is still a draft');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(t_allowed(publish_assignment(:'asg')), 'The teacher posts it');
-- Ava launches from the student portal
select set_config('request.jwt.claim.sub', :'AVA', false);
select lti_begin_launch(:'link') as sl \gset
reset role;
set role service_role;
select lti_launch_claims(:'sl'::jsonb -> 'params' ->> 'login_hint', :'sl'::jsonb -> 'params' ->> 'lti_message_hint', :'client', 'https://tool.example/launch', 'n-3', 'https://k12.example/l') as slc \gset
select (:'slc'::jsonb -> 'claims' ->> 'sub') as avasub \gset
select t_ok(:'slc'::jsonb -> 'claims' -> 'https://purl.imsglobal.org/spec/lti/claim/roles' ->> 0 like '%#Learner', 'A student launches as a learner under the contract');
-- A student on a later visit: no district set by hand, found from their sign-in
reset role;
select set_config('k12.org', '', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'AVA', false);
select t_ok(current_org() = :'ORG'::uuid and t_allowed(student_home()) and jsonb_array_length(class_tools(:'cls') -> 'links') = 1,
  'A signed-in student finds their district, portal and class tools without help');
reset role;
set role service_role;
-- Scores: token, post, held for the teacher
select t_ok(not t_allowed(lti_store_token('nope', repeat('a', 64), '{ags_score}')), 'Tokens are only for registered tools');
select t_ok(t_allowed(lti_store_token(:'client', encode(sha256(convert_to(:'ORG' || '.tok1', 'UTF8')), 'hex'), '{ags_score,nrps,anything}')), 'A verified tool gets a token');
select t_ok(not t_allowed(lti_post_score(:'ORG' || '.wrong', :'ORG' || '.' || :'link', :'avasub', 18, 20, 'Completed', 'FullyGraded', now())), 'A bad token is refused');
select t_ok(not t_allowed(lti_post_score(:'ORG' || '.tok1', :'ORG' || '.' || :'link', 'someone-else', 18, 20, 'Completed', 'FullyGraded', now())), 'Unknown users are refused');
select t_ok(t_allowed(lti_post_score(:'ORG' || '.tok1', :'ORG' || '.' || :'link', :'avasub', 9, 10, 'Completed', 'FullyGraded', now(), 'Nice reading')), 'The tool sends Ava''s score');
select t_ok((lti_members(:'ORG' || '.tok1', :'ORG' || '.' || :'link') -> 'members' -> 0 ->> 'user_id') is not null
        and not exists (select 1 from jsonb_array_elements(lti_members(:'ORG' || '.tok1', :'ORG' || '.' || :'link') -> 'members') m where m ? 'name'),
  'The roster goes out by pseudonym, without names');
reset role;
select t_ok(not exists (select 1 from grades where assignment = :'asg'), 'A tool''s score never enters the gradebook on its own');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH', false);
select (class_tools(:'cls') -> 'links' -> 0 -> 'pending' -> 0 ->> 'id') as sc \gset
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(decide_lti_scores(array[:'sc'::uuid], true)), 'Another teacher can''t accept it');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(t_allowed(decide_lti_scores(array[:'sc'::uuid], true)), 'Terry accepts it');
reset role;
select t_ok((select score from grades where assignment = :'asg' and student = :'AVA') = 18, 'It is scaled to the column''s points (9 of 10 is 18 of 20)');
-- Deletion requests (TEC §32.156)
set role authenticated;
select set_config('request.jwt.claim.sub', :'CNI', false);
select t_ok((request_lti_deletion(:'tid'::uuid, :'AVA'::uuid) ->> 'due_on')::date = current_date + 60, 'A deletion request is due in 60 days unless the contract says otherwise');

-- ===== OneRoster =====
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(oneroster_import('{}', true)), 'Teachers don''t load rosters');
reset role;
insert into role_assignments (person_id, department_id, role, supervisor) values (:'CNI', 'campus_rbe', 'Director', :'SUPT');
set role authenticated;
select set_config('request.jwt.claim.sub', :'CNI', false);
\set files '{"orgs.csv":[{"sourcedId":"o1","name":"Riverbend Elementary","type":"school","identifier":"RBE"},{"sourcedId":"o2","name":"Nowhere School","type":"school","identifier":"NOPE"}],"academicSessions.csv":[{"sourcedId":"y1","title":"2026-27","type":"schoolYear","startDate":"2026-08-12","endDate":"2027-05-28"},{"sourcedId":"t1","title":"Fall 2026","type":"semester","startDate":"2026-08-12","endDate":"2026-12-18","parentSourcedId":"y1"}],"courses.csv":[{"sourcedId":"c1","title":"Science, Grade 7","courseCode":"SCI7","subjects":"Science","grades":"07"}],"classes.csv":[{"sourcedId":"k1","title":"Science 7 (period 2)","courseSourcedId":"c1","classCode":"02","schoolSourcedId":"o1","termSourcedIds":"t1","periods":"2"}],"users.csv":[{"sourcedId":"u1","role":"student","identifier":"S-1001","givenName":"Ava","familyName":"Sample"},{"sourcedId":"u2","role":"teacher","email":"tina@d.example"},{"sourcedId":"u3","role":"student","identifier":"S-9999"}],"enrollments.csv":[{"sourcedId":"e1","classSourcedId":"k1","userSourcedId":"u1","role":"student"},{"sourcedId":"e2","classSourcedId":"k1","userSourcedId":"u2","role":"teacher"},{"sourcedId":"e3","classSourcedId":"k1","userSourcedId":"u3","role":"student"}]}'
select oneroster_import(:'files', true) as dry \gset
select t_ok((:'dry'::jsonb ->> 'dry_run')::boolean and (:'dry'::jsonb -> 'loaded' ->> 'classes')::int = 1 and (:'dry'::jsonb -> 'loaded' ->> 'enrollments')::int = 2,
  'A preview reports what would load');
select t_ok((select count(*) from jsonb_array_elements(:'dry'::jsonb -> 'problems') p where p ->> 'problem' like 'No campus matches Nowhere%') = 1
        and (select count(*) from jsonb_array_elements(:'dry'::jsonb -> 'problems') p where p ->> 'problem' like 'No student with district id S-9999%') = 1,
  'and names what didn''t match: campuses and students are never invented');
reset role;
select t_ok(not exists (select 1 from courses where code = 'SCI7'), 'A preview changes nothing');
set role authenticated;
select set_config('request.jwt.claim.sub', :'CNI', false);
select oneroster_import(:'files', false) as lr \gset
reset role;
select t_ok((select source_id from classes where name = 'Science 7 (period 2)') = 'k1' and exists (select 1 from class_enrollments e join classes k on k.id = e.class where k.source_id = 'k1' and e.student = :'AVA')
        and exists (select 1 from class_staff s join classes k on k.id = s.class where k.source_id = 'k1' and s.person = :'TCH2'),
  'Loading creates the class with its OneRoster id, the enrollment and the teacher');
select t_ok((select status from sync_runs where id = (:'lr'::jsonb ->> 'run')::uuid) = 'Finished with problems', 'The run is logged with its problems');

-- ===== The Claude connector =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'SEC', false);
select t_ok(not t_allowed(mcp_call('my_classes')), 'Only teachers and curriculum staff use the connector');
select set_config('request.jwt.claim.sub', :'TCH', false);
select mcp_call('my_classes') as mc \gset
select t_ok(t_allowed(:'mc'::jsonb) and (:'mc'::jsonb -> 'result' -> 0 ->> 'students')::int = 1 and :'mc'::jsonb::text not like '%Sample%',
  'Terry''s classes come back with counts, never student names');
select t_ok(not t_allowed(mcp_call('not_a_tool')), 'Only the listed tools run');
select mcp_call('draft_material', '{"title":"Rates exit ticket","body":"Three questions on unit rates.","teks":["7.4(A)"],"course":"MATH7"}') as dm \gset
reset role;
select t_ok((select ai_drafted and tier = 'personal' and not parent_visible from curriculum_items where id = (:'dm'::jsonb -> 'result' ->> 'id')::uuid),
  'A drafted material lands as a private, AI-drafted personal item');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH', false);
select mcp_call('draft_assignment', format('{"class_id":"%s","title":"Rates practice","instructions":"Do 1-5","points":10}', :'cls')::jsonb) as da \gset
reset role;
select t_ok((select status = 'draft' and ai_drafted from assignments where id = (:'da'::jsonb -> 'result' ->> 'assignment')::uuid), 'A drafted assignment stays a draft');
select t_ok(exists (select 1 from ai_use_log where vendor = 'Anthropic' and outcome = 'Allowed'), 'Every call is in the AI use log');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH2', false);
select t_ok(not t_allowed(mcp_call('draft_assignment', format('{"class_id":"%s","title":"x","instructions":"y"}', :'cls')::jsonb)), 'No drafting in someone else''s class');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select set_lms_connection('claude_mcp', true, '{"vendor":"Anthropic","model":"claude","client_ids":["approved-client"]}');
select set_config('request.jwt.claim.sub', :'TCH', false);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000023","client_id":"other-client"}', false);
select t_ok(not t_allowed(mcp_call('my_classes')), 'When the Architect lists approved apps, others are refused');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000023","client_id":"approved-client"}', false);
select t_ok(t_allowed(mcp_call('my_classes')), 'and the approved app works');
select set_config('request.jwt.claims', '', false);

-- ===== Canva plumbing =====
select t_ok(t_allowed(oauth_state_put('canva', :'ORG' || '.' || md5('s1'), 'enc-verifier')), 'Starting Canva sign-in stores the state');
select t_ok(not t_allowed(oauth_state_put('canva', 'b0000000-0000-0000-0000-000000000009.' || md5('s2'), 'enc')), 'A state for another district is refused');
do $$ begin
  begin perform oauth_tokens_get('a0000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000023', 'canva'); raise exception 'callable';
  exception when insufficient_privilege then null; end;
end $$;
select t_ok(true, 'Tokens are only reachable by the server');
reset role;
set role service_role;
select oauth_state_take(:'ORG' || '.' || md5('s1')) as os \gset
select t_ok((:'os'::jsonb ->> 'person') = :'TCH' and not t_allowed(oauth_state_take(:'ORG' || '.' || md5('s1'))), 'The callback takes the state once');
reset role;

-- ===== Switching off =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'ARCH', false);
select set_lms_connection('lti', false, '{"issuer":"https://k12.example/functions/v1/lti"}');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(lti_begin_launch(:'link')), 'Turning a connection off stops launches at once');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'core.connection.set'), 'Every change is audited');
