-- fixture: none
-- Outside tools finished, live class, videos on a page, locked-down tests and checks for copying (0694, 0695). A stand-in tool's calls are
-- made by hand here, some of them cheating; signatures are tested in supabase/functions/lti.
\i stacks/learning/tests/classroom_setup.sql
reset role;
\set ARCH '00000000-0000-0000-0000-000000000001'
\set COO  '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
create function pg_temp.sha(p text) returns text language sql as $$ select encode(sha256(convert_to(p, 'UTF8')), 'hex') $$;
create function pg_temp.sub_of(p_tool uuid, p_student uuid) returns text language sql security definer as $$ select _lti_sub(p_tool, p_student) $$;
-- As the tool: signed out of everything, on the server's side of the door
create function pg_temp.as_tool() returns void language sql as $$ select set_config('k12.org', '', false), set_config('request.jwt.claim.sub', '', false) $$;
create function pg_temp.policy(p jsonb) returns void language plpgsql security definer as $$
declare i uuid;
begin
  perform set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', false); perform assign_legal_role('records_management_officer', '00000000-0000-0000-0000-000000000005', 'Board minutes item 7');
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', false); i := (propose_legal_change('ai.connectors', p, 'Test', 'Memo') ->> 'id')::uuid;
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', false); perform approve_legal_change(i, 'records_management_officer');
end $$;
create function pg_temp.todos() returns text language sql security definer as $$ select coalesce(string_agg(title || ' ' || detail, ' | '), '') from learning_outside_tools_todo('{}') $$;
\set WEB 'https://k12.example/functions/v1/lti'
\set NS 'https://purl.imsglobal.org/spec/lti/claim/'
insert into records (id, kind, key, name) values ('c1000000-0000-0000-0000-000000000001', 'vendor', 'V-TOOL', 'Sample Learning Co'), ('c1000000-0000-0000-0000-000000000002', 'contract', 'C-TOOL', 'Reading Lab agreement');
insert into contract_terms (contract, vendor, what, method, nte, starts, ends, board_action) values ('c1000000-0000-0000-0000-000000000002', 'c1000000-0000-0000-0000-000000000001', 'Reading Lab', 'Competitive sealed proposal', 5000, current_date - 10, current_date + 20, 'Item 4');

-- ===== Off until both keys turn, and until someone approves =====
set role authenticated;
select who(:'TCH');
select t_ok(shared_screen('learning', 'Outside tools') ->> 'allowed' = 'true' and jsonb_array_length(shared_screen('learning', 'Outside tools') -> 'actions') = 1, 'A teacher opens Outside tools and can only ask');
select t_ok(t_allowed(ask_for_tool('Reading Lab', 'Fluency practice for my third graders', 'https://tool.example')), 'A teacher asks for a tool');
select t_ok(not t_allowed(ask_for_tool('reading lab', 'Again')), 'once');
select t_ok(not t_allowed(ask_for_tool('X', 'y', 'http://tool.example')), 'An address is https');
select who(:'CNI');
select t_ok(pg_temp.todos() like '%A teacher asks for a tool: Reading Lab%', 'It is on the curriculum office''s list');
select t_ok(shared_screen('learning', 'Outside tools')::text like '%Fluency practice for my third graders%', 'The curriculum office reads what was asked');
select who(:'ARCH');
select t_ok(core_app_screen('Outside tools') ->> 'allowed' = 'true', 'The System Architect has the same screen in Core');
select save_lti_tool('Reading Lab', 'Sample Learning Co', 'dep-1', 'https://tool.example/login', 'https://tool.example/launch', 'https://tool.example/jwks', array['https://tool.example/launch', 'https://tool.example/pick'],
  '{ags_lineitem,ags_score,ags_result,nrps}', true, true, false, null) as tool \gset
select (:'tool'::jsonb ->> 'id') as tid, (:'tool'::jsonb ->> 'client_id') as client \gset
select t_ok(t_allowed(set_lti_tool_more(:'tid', 'learning', 'https://tool.example/pick', 'Reading speed and answers')), 'The Architect says what it is for');
select t_ok(not t_allowed(approve_lti_tool(:'tid', false)), 'and approves nothing');
select who(:'CNI');
select t_ok(not t_allowed(approve_lti_tool(:'tid', true)), 'Students need a contract on file');
select t_ok(not t_allowed(approve_lti_tool(:'tid', true, '{}', '{}', null, 'Agreement', null)), 'with its last day');
select t_ok(not t_allowed(approve_lti_tool(:'tid', true, '{}', '{}', null, 'Agreement', current_date - 1)), 'that has not passed');
select t_ok(not t_allowed(approve_lti_tool(:'tid', true, '{99}', '{}', 'c1000000-0000-0000-0000-000000000002')), 'Grades are the district''s own');
select t_ok(approve_lti_tool(:'tid', true, '{3}', '{c0000000-0000-0000-0000-000000000001}', 'c1000000-0000-0000-0000-000000000002') ->> 'ends' = (current_date + 20)::text, 'The last day comes from Purchasing''s own list');
reset role;
select t_ok((select status from lti_tool_requests) = 'approved', 'The teacher who asked has a yes');
set role authenticated;
select who(:'TCH');
select t_ok(add_lti_link(:'cls', :'tid', 'Fluency') ->> 'reason' like '%turned this connection on%', 'Approved, but nothing is connected: it stays shut');
select who(:'ARCH');
select t_ok(not t_allowed(set_lms_connection('live_class', true, '{"services":"zoom, skype"}')), 'Only services it knows');
select set_lms_connection('lti', true, format('{"issuer":"%s"}', :'WEB')::jsonb), set_lms_connection('live_class', true, '{"services":"zoom, google_meet"}'), set_lms_connection('class_video', true, '{"services":"youtube"}');
select who(:'TCH');
select t_ok(add_lti_link(:'cls', :'tid', 'Fluency') ->> 'reason' like '%ai.connectors%', 'One key is not two');
reset role;
select pg_temp.policy('{"lti":{"data":["curriculum","student_pii"]},"live_class":{"data":[]},"class_video":{"data":[]}}');
set role authenticated;
select who(:'TCH');
select add_lti_link(:'cls', :'tid', 'Fluency check', 20) as lk \gset
select (:'lk'::jsonb ->> 'id') as link, (:'lk'::jsonb ->> 'assignment') as asg \gset
select t_ok(:'link' <> '', 'Both keys and an approval: the teacher adds it');
select who(:'TCH2');
select t_ok(not t_allowed(add_lti_link(:'cls', :'tid', 'Mine')) and not t_allowed(lti_begin_pick(:'cls', :'tid')) and not t_allowed(lti_begin_launch(:'link')), 'Another teacher neither adds, picks nor opens');

-- ===== A student opens it, by code and no name =====
select who(:'SA');
select t_ok(not t_allowed(lti_begin_launch(:'link')), 'A draft opens for no student');
select who(:'TCH'); select publish_assignment(:'asg');
select who(:'GA');
select t_ok(not t_allowed(lti_begin_launch(:'link')), 'A parent doesn''t open a student''s tool');
select who(:'SA');
select t_ok(my_work_detail(:'asg') -> 'doors' -> 0 ->> 'call' = 'lti_begin_launch' and not my_work_detail(:'asg') -> 'doors' -> 0 ? 'why', 'The work has a door to the tool');
select lti_begin_launch(:'link') -> 'params' as p \gset
select t_ok(jsonb_array_length(class_tools(:'cls') -> 'links') = 1 and class_tools(:'cls') -> 'picks' = '[]' and class_tools(:'cls') -> 'available' = '[]', 'A student''s list has only what they can open');
reset role; set role service_role; select pg_temp.as_tool();
select t_ok(not t_allowed(lti_launch_claims(:'p'::jsonb ->> 'login_hint', 'wrong', :'client', 'https://tool.example/launch', 'n', :'WEB')), 'The hint must be the one from the press');
select lti_launch_claims(:'p'::jsonb ->> 'login_hint', :'p'::jsonb ->> 'lti_message_hint', :'client', 'https://tool.example/launch', 'n-1', :'WEB') -> 'claims' as c \gset
select t_ok(:'c'::jsonb ->> 'sub' = pg_temp.sub_of(:'tid', :'AVA') and not :'c'::jsonb ?| array['name', 'given_name', 'family_name', 'email'] and :'c'::jsonb::text not like '%Ava%' and :'c'::jsonb::text not like '%S-1001%',
  'The tool is set to get names, but policy doesn''t list them, so none go');
select t_ok(:'c'::jsonb ->> 'azp' = :'client' and :'c'::jsonb ->> (:'NS' || 'message_type') = 'LtiResourceLinkRequest', 'A launch in the published shape');
select t_ok(not t_allowed(lti_launch_claims(:'p'::jsonb ->> 'login_hint', :'p'::jsonb ->> 'lti_message_hint', :'client', 'https://tool.example/launch', 'n-1', :'WEB')), 'It is good once');
select lti_note_key(:'p'::jsonb ->> 'login_hint', 'k-2026', current_date - 400);

-- ===== A tool that cheats =====
select t_ok(t_allowed(lti_take_assertion(:'client', 'jti-1', now() + interval '5 minutes')) and not t_allowed(lti_take_assertion(:'client', 'jti-1', now() + interval '5 minutes')), 'A signed request is good once');
select t_ok(not t_allowed(lti_take_assertion(:'client', 'jti-2', now() + interval '3 days')), 'and not for days');
select t_ok(not t_allowed(lti_tool_for_client('b0000000-0000-0000-0000-000000000009.' || split_part(:'client', '.', 2))), 'Another district''s client id opens nothing here');
select lti_store_token(:'client', pg_temp.sha(:'ORG' || '.tok'), '{ags_score,ags_lineitem,ags_result,nrps}');
select :'ORG' || '.' || :'link' as ref \gset
select t_ok(lti_post_score('b0000000-0000-0000-0000-000000000009.tok', :'ref', pg_temp.sub_of(:'tid', :'AVA'), 5, 10, 'Completed', 'FullyGraded', now()) ->> 'reason' = 'unauthorized', 'A token from another district scores nothing');
select t_ok(lti_post_score(:'ORG' || '.tok', :'ref', :'AVA', 5, 10, 'Completed', 'FullyGraded', now()) ->> 'reason' = 'unknown user', 'A student''s real id is not their code');
select t_ok(lti_post_score(:'ORG' || '.tok', :'ref', repeat('a', 64), 5, 10, 'Completed', 'FullyGraded', now()) ->> 'reason' = 'unknown user', 'No score for someone who isn''t in the class');
select t_ok(not t_allowed(lti_post_score(:'ORG' || '.tok', :'ref', pg_temp.sub_of(:'tid', :'AVA'), 5, 10, 'Completed', 'FullyGraded', now() + interval '1 year')), 'No score from the future');
select t_ok(t_allowed(lti_post_score(:'ORG' || '.tok', :'ref', pg_temp.sub_of(:'tid', :'AVA'), 9, 10, 'Completed', 'FullyGraded', now() - interval '1 minute', 'Good')), 'Ava''s score comes in');
select t_ok(lti_post_score(:'ORG' || '.tok', :'ref', pg_temp.sub_of(:'tid', :'AVA'), 1, 10, 'Completed', 'FullyGraded', now() - interval '1 hour') ->> 'ignored' = 'true', 'An older one doesn''t replace it');
select t_ok(t_allowed(lti_post_score(:'ORG' || '.tok', :'ref', pg_temp.sub_of(:'tid', :'BO'), 15, 10, 'Completed', 'FullyGraded', now())), 'A score above the points is taken, as the standard asks');
select t_ok((select count(*) from jsonb_array_elements(lti_members(:'ORG' || '.tok', :'ref') -> 'members')) = 3 and not jsonb_path_exists(lti_members(:'ORG' || '.tok', :'ref'), '$.members[*] ? (@.roles[0] like_regex "Learner").name'), 'The class list has codes, and no student''s name');
select t_ok(jsonb_array_length(lti_members(:'ORG' || '.tok', :'ref', 'Learner', 1) -> 'members') = 1 and lti_members(:'ORG' || '.tok', :'ref', 'Learner', 1) ->> 'next' = '1' and lti_members(:'ORG' || '.tok', :'ref', 'Learner', 1, 1) -> 'next' = 'null', 'by role, and a page at a time');
select t_ok(jsonb_array_length(lti_results(:'ORG' || '.tok', :'ref', :'WEB') -> 'results') = 0, 'No grade yet to read back');
reset role; select set_config('k12.org', :'ORG', false);
select t_ok(not exists (select 1 from grades where assignment = :'asg'), 'Nothing is in the gradebook until the teacher says');
set role authenticated; select who(:'TCH');
select t_ok(jsonb_path_exists(class_tools(:'cls'), '$.links[*].pending[*] ? (@.look like_regex "Above the points")'), 'The odd one is marked');
select t_ok(pg_temp.todos() like '%Scores from an outside tool%2 scores wait for you%', 'and the scores are on the teacher''s to-do list');
select array(select (x ->> 'id')::uuid from jsonb_array_elements(class_tools(:'cls') -> 'links' -> 0 -> 'pending') x) as pend \gset
select t_ok(decide_lti_scores(:'pend', true) @> '{"count":1,"left":1}', 'Accept all takes the plain one and leaves the odd one');
reset role;
select t_ok((select score from grades where assignment = :'asg' and student = :'AVA') = 18 and not exists (select 1 from grades where assignment = :'asg' and student = :'BO'), 'Nine of ten is 18 of 20');
set role authenticated; select who(:'TCH');
select grade_work(:'asg', :'AVA', 12, 'My own words');
reset role; set role service_role; select pg_temp.as_tool();
select lti_post_score(:'ORG' || '.tok', :'ref', pg_temp.sub_of(:'tid', :'AVA'), 10, 10, 'Completed', 'FullyGraded', now(), 'Tool words');
select t_ok((lti_results(:'ORG' || '.tok', :'ref', :'WEB') -> 'results' -> 0 ->> 'resultScore')::numeric = 12, 'The tool reads back the grade the student sees');
reset role; select set_config('k12.org', :'ORG', false); set role authenticated; select who(:'TCH');
select (select x from jsonb_array_elements(class_tools(:'cls') -> 'links' -> 0 -> 'pending') x where x ->> 'look' like 'Replaces the 12%') ->> 'id' as again \gset
select t_ok(t_allowed(decide_lti_scores(array[:'again'::uuid], true)), 'Taken on its own');
reset role;
select t_ok((select score = 20 and feedback = 'My own words' from grades where assignment = :'asg' and student = :'AVA'), 'it changes the score and keeps the teacher''s words');
-- A student who left the class
update class_enrollments set ends_on = current_date - 1 where student = :'BO';
set role service_role; select pg_temp.as_tool();
select t_ok(lti_post_score(:'ORG' || '.tok', :'ref', pg_temp.sub_of(:'tid', :'BO'), 1, 10, 'Completed', 'FullyGraded', now() + interval '1 second') ->> 'reason' = 'unknown user', 'No score for a student who has left');
reset role; select set_config('k12.org', :'ORG', false);
update class_enrollments set ends_on = null where student = :'BO';

-- ===== A teacher picks an item in the tool =====
set role authenticated; select who(:'TCH');
select lti_begin_pick(:'cls', :'tid') -> 'params' as p \gset
select t_ok(:'p'::jsonb ->> 'target_link_uri' = 'https://tool.example/pick', 'Picking opens the tool''s own picking page');
reset role; set role service_role; select pg_temp.as_tool();
select t_ok(not t_allowed(lti_take_pick(:'p'::jsonb ->> 'login_hint', :'client', 'dep-1', :'p'::jsonb ->> 'lti_message_hint', '[]')), 'Nothing comes back before the tool was opened');
select lti_launch_claims(:'p'::jsonb ->> 'login_hint', :'p'::jsonb ->> 'lti_message_hint', :'client', 'https://tool.example/pick', 'n-9', :'WEB') -> 'claims' as c \gset
select t_ok(:'c'::jsonb ->> (:'NS' || 'message_type') = 'LtiDeepLinkingRequest' and :'c'::jsonb -> 'https://purl.imsglobal.org/spec/lti-dl/claim/deep_linking_settings' ->> 'deep_link_return_url' = :'WEB' || '/pick/' || (:'p'::jsonb ->> 'login_hint')
  and not :'c'::jsonb ? (:'NS' || 'resource_link'), 'The pick is asked for in the published shape');
\set items '[{"type":"ltiResourceLink","title":"Lesson 3","text":"Read and answer","url":"https://tool.example/l/3","custom":{"level":"3"},"lineItem":{"scoreMaximum":10,"resourceId":"r3","tag":"quiz"}},{"type":"ltiResourceLink","title":"Bad","url":"javascript:alert(1)"},{"type":"link","url":"https://evil.example"},{"type":"ltiResourceLink"}]'
select t_ok(not t_allowed(lti_take_pick(:'p'::jsonb ->> 'login_hint', :'client', 'dep-1', 'other data', :'items')), 'Its data must match');
select t_ok(not t_allowed(lti_take_pick(:'p'::jsonb ->> 'login_hint', :'ORG' || '.' || gen_random_uuid(), 'dep-1', :'p'::jsonb ->> 'lti_message_hint', :'items')), 'Another tool can''t answer for it');
select t_ok(not t_allowed(lti_take_pick(:'p'::jsonb ->> 'login_hint', :'client', 'dep-2', :'p'::jsonb ->> 'lti_message_hint', :'items')), 'nor another deployment');
select t_ok(lti_take_pick(:'p'::jsonb ->> 'login_hint', :'client', 'dep-1', :'p'::jsonb ->> 'lti_message_hint', :'items') ->> 'items' = '2', 'Two good items come back, and the rest are dropped');
select t_ok(not t_allowed(lti_take_pick(:'p'::jsonb ->> 'login_hint', :'client', 'dep-1', :'p'::jsonb ->> 'lti_message_hint', :'items')), 'once');
reset role; select set_config('k12.org', :'ORG', false); set role authenticated; select who(:'TCH');
select t_ok(jsonb_array_length(class_tools(:'cls') -> 'picks') = 2 and jsonb_array_length(class_tools(:'cls') -> 'links') = 1, 'They wait for the teacher');
select (select x from jsonb_array_elements(class_tools(:'cls') -> 'picks') x where x ->> 'title' = 'Lesson 3') ->> 'id' as pk, (select x from jsonb_array_elements(class_tools(:'cls') -> 'picks') x where x ->> 'title' <> 'Lesson 3') ->> 'id' as pk2 \gset
select who(:'TCH2');
select t_ok(not t_allowed(place_lti_pick(:'pk', 'work')), 'Only this class''s teacher places them');
select who(:'TCH');
select place_lti_pick(:'pk', 'work', p_publish => true) as pl \gset
select t_ok(t_allowed(:'pl'::jsonb) and not t_allowed(place_lti_pick(:'pk', 'work')), 'One becomes an assignment, once');
select t_ok(t_allowed(place_lti_pick(:'pk2', 'page', 'Practice', p_publish => true)), 'and the other goes on the class page');
select who(:'SA');
select t_ok(lti_begin_launch((:'pl'::jsonb ->> 'id')::uuid) -> 'params' ->> 'target_link_uri' = 'https://tool.example/l/3', 'The student lands on the very item');
select t_ok(jsonb_path_exists(class_page(:'cls'), '$.top[*] ? (@.title == "Practice").doors[*] ? (@.call == "lti_begin_launch")'), 'The page has its door');
select t_ok(jsonb_path_exists(student_screen('Class', :'cls'), '$.sections[*].rows[*].actions[*] ? (@.kind == "launch")'), 'and so has the phone''s');
reset role;
select t_ok((select points = 10 and status = 'published' from assignments where id = (:'pl'::jsonb ->> 'assignment')::uuid), 'It has the tool''s points');

-- ===== Names only with their own line in policy; the last day; one press to stop =====
select pg_temp.policy('{"lti":{"data":["curriculum","student_pii","student_names"]},"live_class":{"data":[]},"class_video":{"data":[]}}');
set role authenticated; select who(:'SA');
select lti_begin_launch(:'link') -> 'params' as p \gset
reset role; set role service_role; select pg_temp.as_tool();
select lti_launch_claims(:'p'::jsonb ->> 'login_hint', :'p'::jsonb ->> 'lti_message_hint', :'client', 'https://tool.example/launch', 'n', :'WEB') -> 'claims' as c \gset
select t_ok(:'c'::jsonb ->> 'given_name' = 'Ava' and not :'c'::jsonb ? 'email', 'With names in policy a name goes, and still no email');
reset role; select set_config('k12.org', :'ORG', false);
update contract_terms set ends = current_date + 1 - 2, starts = current_date - 30 where contract = 'c1000000-0000-0000-0000-000000000002';
set role authenticated; select who(:'SA');
select t_ok(lti_begin_launch(:'link') ->> 'reason' like '%has ended%' and my_work_detail(:'asg') -> 'doors' -> 0 ->> 'why' like '%has ended%', 'When the contract ends the tool stops for students');
select who(:'TCH');
select t_ok(t_allowed(lti_begin_launch(:'link')), 'and the teacher can still look');
reset role; update contract_terms set ends = current_date + 20 where contract = 'c1000000-0000-0000-0000-000000000002'; set role authenticated;
select who(:'CNI');
select t_ok(shared_screen('learning', 'Outside tools')::text like '%Contract ends soon%' and shared_screen('learning', 'Outside tools')::text not like '%k-2026%', 'The office is warned first');
select who(:'ARCH');
select t_ok(core_app_screen('Outside tools')::text like '%over a year old%', 'The Architect sees an old key');
select who(:'TCH'); select t_ok(not t_allowed(stop_lti_tool(:'tid')), 'A teacher doesn''t stop it for everyone');
select who(:'CNI'); select t_ok(t_allowed(stop_lti_tool(:'tid', 'A question about its data')), 'The office does, with one press');
reset role; set role service_role; select pg_temp.as_tool();
select t_ok(lti_post_score(:'ORG' || '.tok', :'ref', pg_temp.sub_of(:'tid', :'AVA'), 1, 10, 'Completed', 'FullyGraded', now() + interval '1 minute') ->> 'reason' = 'unauthorized' and not t_allowed(lti_store_token(:'client', repeat('b', 64), '{ags_score}')), 'and what the tool already held stops too');
reset role; select set_config('k12.org', :'ORG', false); set role authenticated;
select who(:'ARCH'); select set_lti_tool_status(:'tid', 'active');
select who(:'TCH'); select t_ok(lti_begin_launch(:'link') ->> 'reason' like '%hasn''t approved%', 'Started again, it waits for approval again');

-- ===== Live class =====
select (now() at time zone 'America/Chicago')::date as today, to_char(now() at time zone 'America/Chicago' + interval '1 minute', 'HH24:MI') as soon, ((now() at time zone 'America/Chicago') + interval '3 hours') as later \gset
select t_ok(not t_allowed(save_class_meeting(:'cls', 'Class', 'https://evil.example/zoom.us/j/1', (:'today'::date + 1), '10:00')) and not t_allowed(save_class_meeting(:'cls', 'Class', 'https://zoom.us.evil.example/j/123456789', (:'today'::date + 1), '10:00')), 'Only the service''s own address');
select t_ok(save_class_meeting(:'cls', 'Class', 'https://teams.microsoft.com/l/meetup-join/abc', (:'today'::date + 1), '10:00') ->> 'reason' like '%Microsoft Teams%', 'and only a service that is switched on');
select save_class_meeting(:'cls', 'Morning class', 'https://district.zoom.us/j/99999999999?pwd=sampleroomkey', (:'later'::timestamp)::date, (:'later'::timestamp)::time, 30, true, :'today'::date + 60) ->> 'id' as mt \gset
select t_ok(:'mt' <> '', 'A meeting every week');
select who(:'TCH2'); select t_ok(not t_allowed(save_class_meeting(:'cls', 'x', 'https://zoom.us/j/123456789', :'today'::date + 1, '10:00')) and not t_allowed(stop_class_meeting(:'mt')) and not t_allowed(join_class_meeting(:'mt')), 'Not another teacher''s business');
select who(:'SA');
select t_ok(join_class_meeting(:'mt') ->> 'reason' like 'You can join from%', 'Three hours early, a student waits');
select t_ok(class_page(:'cls')::text not like '%zoom.us%' and student_screen('Class', :'cls')::text not like '%zoom.us%', 'and the address is nowhere on the page');
reset role; update class_meetings set starts_at = now() + interval '5 minutes' where id = :'mt'; set role authenticated; select who(:'SA');
select t_ok(join_class_meeting(:'mt') ->> 'url' like 'https://district.zoom.us/%', 'Five minutes before, Join works');
reset role; update class_meetings set starts_at = now() - interval '7 days 40 minutes' where id = :'mt'; set role authenticated; select who(:'SA');
select t_ok(not t_allowed(join_class_meeting(:'mt')), 'After it ends, it doesn''t');
reset role; update classes set family_page = true where id = :'cls'; set role authenticated;
select who(:'GA');
select t_ok(jsonb_path_exists(family_class_page(:'AVA', :'cls'), '$.doors[*] ? (@.title == "Morning class")') and family_class_page(:'AVA', :'cls')::text not like '%zoom.us%' and not jsonb_path_exists(family_class_page(:'AVA', :'cls'), '$.doors[*].call') and not t_allowed(join_class_meeting(:'mt')),
  'A family reads when it is, with no address and no way in');
select who(:'TCH');
select t_ok(post_class_update(array[:'cls']::uuid[], 'Join at https://zoom.us/j/123456789 today') ->> 'reason' like '%Live class instead%', 'The address doesn''t go in an update, which goes out in notices');
select t_ok(shared_screen('learning', 'Live class', :'cls')::text not like '%sampleroomkey%', 'The teacher''s list doesn''t show it either');
reset role;
select t_ok(not exists (select 1 from audit_log where detail like '%zoom.us%' or detail like '%sampleroomkey%') and not exists (select 1 from events where payload::text like '%zoom.us%'), 'and it is in no log');
set role authenticated; select who(:'SA');
do $$ begin begin perform url from class_meetings; raise exception 'readable'; exception when insufficient_privilege then null; end; end $$;

-- ===== Videos =====
select who(:'TCH');
select save_class_item(:'cls', 'page', 'Watch', null, 'See this', p_links => '[{"label":"Fractions song","url":"https://www.youtube.com/watch?v=abcdefghijk&t=3","play":"https://evil.example"},{"label":"On Vimeo","url":"https://vimeo.com/123456789"}]', p_published => true) ->> 'id' as vid \gset
select who(:'SA');
select t_ok(jsonb_path_exists(class_page(:'cls'), '$.top[*].links[*] ? (@.play == "https://www.youtube-nocookie.com/embed/abcdefghijk")') and not jsonb_path_exists(class_page(:'cls'), '$.top[*].links[*] ? (@.label == "On Vimeo").play') and class_page(:'cls')::text not like '%evil%',
  'A video from a service that is on plays on the page; one that isn''t stays a link');
select who(:'TCH');
select t_ok(jsonb_path_exists(check_class_words(:'cls', 'x', '[]', '[{"label":"Fractions song","url":"https://youtu.be/abcdefghijk"}]'), '$.findings[*] ? (@.rule == "film")'), 'The check asks about its captions');
select t_ok(shared_screen('learning', 'Easy for everyone', :'cls')::text like '%Fractions song%', 'and it is on the list');
select t_ok(t_allowed(mark_video_captions('page', :'vid', 'https://www.youtube.com/watch?v=abcdefghijk&t=3')) and shared_screen('learning', 'Easy for everyone', :'cls')::text not like '%Fractions song%', 'until the teacher has seen them');
select who(:'TCH2'); select t_ok(not t_allowed(mark_video_captions('page', :'vid', 'https://vimeo.com/123456789')), 'Only this class''s teacher says so');

-- ===== A locked-down test and a check for copying =====
select who(:'ARCH');
select save_lti_tool('Quiet Test', 'Sample', 'd', 'https://lock.example/login', 'https://lock.example/launch', 'https://lock.example/jwks', array['https://lock.example/launch'], '{ags_score,ags_lineitem}') ->> 'id' as lock \gset
select save_lti_tool('Copy Look', 'Sample', 'd', 'https://copy.example/login', 'https://copy.example/launch', 'https://copy.example/jwks', array['https://copy.example/launch'], '{ags_score,ags_lineitem}') as copyt \gset
select (:'copyt'::jsonb ->> 'id') as copy, (:'copyt'::jsonb ->> 'client_id') as copyc \gset
select set_lti_tool_more(:'lock', 'locked_test'), set_lti_tool_more(:'copy', 'copying_check');
select who(:'CNI');
select approve_lti_tool(:'lock', true, '{}', '{}', null, 'Agreement', current_date + 90), approve_lti_tool(:'copy', true, '{}', '{}', null, 'Agreement', current_date + 90);
select who(:'TCH');
select t_ok(not t_allowed(add_lti_link(:'cls', :'lock', 'x')), 'These go on a piece of work, not on the class');
select save_quiz(:'cls', 'Unit test', '[{"id":"a","kind":"true_false","prompt":"Yes?","points":5,"answer":true}]', '{}', p_publish => true) ->> 'id' as qz \gset
select save_assignment(:'cls', 'Essay', 'Write', p_points => 10, p_publish => true) ->> 'id' as es \gset
select t_ok(shared_screen('learning', 'Outside tools', 'work/' || :'qz') ->> 'title' = 'Unit test' and shared_screen('learning', 'Outside tools', 'work/' || :'qz')::text like '%not sent to the tool%', 'The quiz''s page says plainly what it does');
select t_ok(not t_allowed(set_outside_check(:'qz', 'copying_check', :'copy')) and not t_allowed(set_outside_check(:'es', 'locked_test', :'lock')) and not t_allowed(set_outside_check(:'qz', 'locked_test', :'copy')), 'Each on its own kind of work');
select t_ok(t_allowed(set_outside_check(:'qz', 'locked_test', :'lock')) and t_allowed(set_outside_check(:'es', 'copying_check', :'copy')), 'The teacher sets both');
select who(:'TCH2'); select t_ok(not t_allowed(set_outside_check(:'qz', 'locked_test')) and shared_screen('learning', 'Outside tools', 'work/' || :'qz') ->> 'title' = 'Outside tools', 'Another teacher neither sees nor changes it');
select who(:'SA');
select t_ok(my_quiz(:'qz') ->> 'may_start' = 'false' and my_quiz(:'qz') -> 'doors' -> 0 ->> 'title' = 'Unit test' and start_quiz(:'qz') ->> 'reason' = 'This test opens in Quiet Test.', 'The quiz opens in the tool and nowhere else');
select t_ok(my_work_detail(:'es') -> 'doors' -> 0 ->> 'line' like '%doesn''t change your grade%', 'The student is told what the check is');
select (my_work_detail(:'es') -> 'doors' -> 0 ->> 'id') as cl \gset
select lti_begin_launch(:'cl') -> 'params' as p \gset
reset role; set role service_role; select pg_temp.as_tool();
select t_ok(not lti_launch_claims(:'p'::jsonb ->> 'login_hint', :'p'::jsonb ->> 'lti_message_hint', :'copyc', 'https://copy.example/launch', 'n', :'WEB') -> 'claims' ? 'https://purl.imsglobal.org/spec/lti-ags/claim/endpoint', 'A copying check is never told where a score would go');
select lti_store_token(:'copyc', pg_temp.sha(:'ORG' || '.copy'), '{ags_score}');
select t_ok(not t_allowed(lti_post_score(:'ORG' || '.copy', :'ORG' || '.' || :'cl', pg_temp.sub_of(:'copy', :'AVA'), 0, 10, 'Completed', 'FullyGraded', now())), 'and is refused if it tries');
reset role; select set_config('k12.org', :'ORG', false);

-- ===== A class that was put away, and a test that belongs to a tool =====
select lti_store_token(:'copyc', pg_temp.sha(:'ORG' || '.late'), '{ags_score,nrps}');
select t_ok((select ok from _lti_token(:'ORG' || '.late', :'ORG' || '.' || :'cl', 'ags_score')), 'A tool reaches its class');
select set_config('k12.org', :'ORG', false); update classes set status = 'archived' where id = :'cls';
select t_ok(not (select ok from _lti_token(:'ORG' || '.late', :'ORG' || '.' || :'cl', 'ags_score')), 'and not once the class is put away');
select set_config('k12.org', :'ORG', false); update classes set status = 'active' where id = :'cls';
select t_ok((select _picture_no(a) from assignments a where id = :'qz') = 'Opens in an outside tool', 'A test in a locked browser isn''t in a young child''s pictures either');
select t_ok((select prosrc from pg_proc where proname = 'lti_post_score') ~ 'pg_advisory_xact_lock', 'Two scores for one student at once wait for each other');

-- ===== Off again =====
set role authenticated; select who(:'ARCH'); select set_lms_connection('lti', false, '{}'), set_lms_connection('live_class', false, '{}'), set_lms_connection('class_video', false, '{}');
select who(:'SA');
select t_ok(not t_allowed(join_class_meeting(:'mt')) and not t_allowed(lti_begin_launch(:'cl')) and not jsonb_path_exists(class_page(:'cls'), '$.top[*].links[*].play'), 'Turned off, everything closes at once');
select who(:'TCH'); select t_ok(not t_allowed(save_class_meeting(:'cls', 'x', 'https://zoom.us/j/123456789', :'today'::date + 1, '10:00')) and t_allowed(stop_class_meeting(:'mt')), 'and a teacher can still take a meeting off');
reset role;
