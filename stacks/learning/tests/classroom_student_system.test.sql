-- fixture: none
-- Links to a student system the district keeps elsewhere (0690): the switches, class lists that load themselves and stop, who can't be
-- matched, grades going back over the link and in a file, the campus office's look, and the ways students sign in. All synthetic.
\i stacks/learning/tests/classroom_setup.sql
\set ARCH '00000000-0000-0000-0000-000000000001'
reset role;
create function pg_temp.set_to(p_key text, p_value jsonb) returns void language sql security definer as $$ update settings set value = p_value where key = p_key $$;
create function pg_temp.sees(p_ref text default null) returns jsonb language sql as $$ select shared_screen('learning', 'Class lists and grades', p_ref) $$;
create function pg_temp.pull() returns roster_pulls language sql security definer as $$ select * from roster_pulls order by asked_at desc, started_at desc nulls last limit 1 $$;
create function pg_temp.places(p_class uuid) returns bigint language sql security definer as $$ select count(*) from class_enrollments where class = p_class and (ends_on is null or ends_on >= current_date) $$;
create function pg_temp.changes(p_what text) returns bigint language sql security definer as $$ select count(*) from roster_changes where pull = (select (pg_temp.pull()).id) and what = p_what $$;
create function pg_temp.policy(p jsonb) returns void language plpgsql security definer as $$ declare v uuid; begin
  update legal_config_versions set status = 'superseded' where setting_key = 'ai.connectors';
  insert into legal_config_versions (version, baseline_version, setting_key, status, effective_date, change_reason, impact, proposed_by, decided_at)
    values ((select coalesce(max(version), 0) + 1 from legal_config_versions), current_legal_baseline(), 'ai.connectors', 'approved', current_date - 1, 'Test', '{}', '00000000-0000-0000-0000-000000000002', now()) returning id into v;
  insert into legal_config_values (version_id, setting_key, value, decision_reference) values (v, 'ai.connectors', p, 'Test'); end $$;
create function pg_temp.todo() returns bigint language sql security definer as $$ select count(*) from learning_grades_todo('{}') $$;
-- The server function's part: what a student system would send, one page at a time
create function pg_temp.read_list(p_users jsonb, p_enrollments jsonb, p_classes jsonb default null) returns text language plpgsql security definer as $$
declare o uuid := 'a0000000-0000-0000-0000-000000000001'; s jsonb; r jsonb; begin
  s := class_lists_start(o); if not (s ->> 'allowed')::boolean then return s ->> 'reason'; end if;
  perform class_lists_rows(o, (s ->> 'pull')::uuid, 'org', '[{"sourcedId":"o1","type":"school","identifier":"RBE","name":"Another name"}]');
  perform class_lists_rows(o, (s ->> 'pull')::uuid, 'session', jsonb_build_array(jsonb_build_object('sourcedId', 'y1', 'title', '2026-27', 'type', 'schoolYear', 'startDate', current_date - 100, 'endDate', current_date + 150),
    jsonb_build_object('sourcedId', 'p1', 'title', 'Period 1', 'type', 'gradingPeriod', 'parentSourcedId', 'y1', 'startDate', current_date - 100, 'endDate', current_date - 31), jsonb_build_object('sourcedId', 'p2', 'title', 'Period 2', 'type', 'gradingPeriod', 'parentSourcedId', 'y1', 'startDate', current_date - 30, 'endDate', current_date + 20)));
  perform class_lists_rows(o, (s ->> 'pull')::uuid, 'course', '[{"sourcedId":"k1","courseCode":"MATH3","title":"Math, Grade 3"}]');
  perform class_lists_rows(o, (s ->> 'pull')::uuid, 'class', coalesce(p_classes, '[{"sourcedId":"c1","title":"Math, period 1","classCode":"01","periods":"1","courseSourcedId":"k1","schoolSourcedId":"o1","termSourcedIds":"y1"}]'));
  perform class_lists_rows(o, (s ->> 'pull')::uuid, 'user', p_users); perform class_lists_rows(o, (s ->> 'pull')::uuid, 'enrollment', p_enrollments);
  r := class_lists_done(o, (s ->> 'pull')::uuid); return r ->> 'status'; end $$;
create function pg_temp.kid(p_id text, p_no text, p_first text, p_last text) returns jsonb language sql as $$ select jsonb_build_object('sourcedId', p_id, 'role', 'student', 'identifier', p_no, 'givenName', p_first, 'familyName', p_last, 'email', p_id || '@secret.example', 'phone', '555-0100', 'birthDate', '2015-01-01') $$;
create function pg_temp.in_(p_user text, p_class text default 'c1', p_role text default 'student') returns jsonb language sql as $$ select jsonb_build_object('sourcedId', p_user || '-' || p_class, 'classSourcedId', p_class, 'userSourcedId', p_user, 'role', p_role) $$;
insert into auth.users (id) values (:'ARCH') on conflict do nothing;
update class_enrollments set starts_on = current_date - 70; update class_staff set starts_on = current_date - 70;
set role authenticated;

-- ===== Off until every key is turned =====
select who(:'TCH');
select t_ok(not t_allowed(save_student_system(true, 'Sample SIS')), 'A teacher can''t turn the link on');
select t_ok(t_error('select * from grade_sends') ~ 'permission denied' and t_error('select * from roster_changes') ~ 'permission denied' and t_error($$select class_lists_start('a0000000-0000-0000-0000-000000000001')$$) ~ 'permission denied' and t_error($$select grades_start('a0000000-0000-0000-0000-000000000001', gen_random_uuid())$$) ~ 'permission denied', 'Nobody signed in reads the tables or plays the server');
select who(:'ARCH');
select t_ok(save_student_system(true, 'Sample SIS') ->> 'reason' ~ 'keeps its student records in K12 Stack', 'Where Student Records is the source, the link is refused and says why');
reset role;
insert into integration_connectors (id, name, vendor, kind, domains, methods, note, sort) values ('test_sis', 'Sample SIS', 'Sample', 'SIS', '{students}', '{oneroster_api}', 'Test', 99);
insert into org_integrations (domain, connector, mode) values ('students', 'test_sis', 'read') on conflict (org_id, domain) do update set connector = 'test_sis', mode = 'read';
set role authenticated;
select t_ok(not t_allowed(save_student_system(true, 'Sample SIS', '1.1', 'http://sis.example/x', 'https://sis.example/token', true)) and not t_allowed(save_student_system(true, 'Sample SIS', '1.1', 'https://me:secret@sis.example', 'https://sis.example/token', true))
  and not t_allowed(save_student_system(true, 'Sample SIS', '1.1', 'https://localhost', 'https://sis.example/token', true)) and not t_allowed(save_student_system(true, 'Sample SIS', '1.1', 'https://sis.example', null, true)), 'Plain http, a password in the address, a single name and a missing address are refused');
select t_ok(t_allowed(save_student_system(true, 'Sample SIS', '1.1', 'https://sis.example/api', 'https://sis.example/token', true, 'link')), 'The Architect turns it on');
select who(:'CNI');
select t_ok(ask_class_lists() ->> 'reason' ~ 'policy doesn''t list', 'and it stays shut until policy lists it');
reset role; select pg_temp.policy('{"student_system":{"data":[]}}'); set role authenticated;
select t_ok(t_allowed(ask_class_lists()) and not t_allowed(ask_class_lists()), 'Listed, someone in Curriculum asks for a list, once at a time');
select who(:'TCH');
select t_ok(not t_allowed(ask_class_lists()), 'A teacher can''t');
select t_ok(send_grades(gen_random_uuid()) ->> 'reason' ~ 'grades' and send_grades(gen_random_uuid()) ->> 'reason' ~ 'student ids', 'Grades need two kinds of data that policy hasn''t listed');
reset role;
select t_ok(class_lists_start(:'ORG') ->> 'reason' ~ 'id and secret' and (pg_temp.pull()).status = 'Failed', 'With no id and secret nothing is read');
set role authenticated; select who(:'ARCH');
select t_ok((student_system_may_key() ->> 'org')::uuid = :'ORG', 'The Architect may save them');
select who(:'CNI'); select t_ok(not t_allowed(student_system_may_key()), 'and nobody else');
reset role; select student_system_keys_put(:'ORG', :'ARCH', 'sealed');

-- ===== The first list waits; nothing changes =====
select jsonb_build_array(pg_temp.kid('u1', 'S-1001', 'Ava', 'Sample'), pg_temp.kid('u2', 'S-1002', 'Beau', 'Sample'), '{"sourcedId":"t1","role":"teacher","email":"terry@d.example"}'::jsonb) as users,
       jsonb_build_array(pg_temp.in_('u1'), pg_temp.in_('u2'), pg_temp.in_('t1', 'c1', 'teacher')) as enr \gset
select t_ok(pg_temp.read_list(:'users'::jsonb || pg_temp.kid('u9', 'S-9999', 'New', 'Child'), :'enr'::jsonb || pg_temp.in_('u9')) = 'Waiting', 'The first list waits for a person');
select t_ok((select count(*) from roster_rows where data::text ~ 'secret.example|555-0100|2015-01-01') = 0, 'A student''s email, phone and birth date are never kept');
select t_ok((select source_id is null and name <> 'Math, period 1' from classes where id = :'cls') and not exists (select 1 from student_system_ids), 'and nothing here changed');
select t_ok(pg_temp.changes('class_changed') = 1 and pg_temp.changes('class_added') = 0, 'It knows the class by course, campus, term and section');
select t_ok(pg_temp.changes('unmatched') = 1 and pg_temp.changes('name_differs') = 1 and pg_temp.changes('place_ended') = 0, 'One student it can''t match and one whose first name differs are said');
select (pg_temp.pull()).id as p1 \gset
set role authenticated;
select who(:'TCH'); select t_ok(not t_allowed(decide_class_lists(:'p1', true, 'x')) and pg_temp.sees('pull:' || :'p1')::text !~ 'S-9999', 'A teacher neither accepts a list nor reads it');
select who(:'PRIN'); select t_ok(pg_temp.sees('pull:' || :'p1')::text !~ 'S-9999', 'nor a principal');
select who(:'CNI');
select t_ok(pg_temp.sees('pull:' || :'p1')::text ~ 'S-9999' and pg_temp.sees()::text ~ 'Waiting for you', 'Curriculum sees it, with what needs a person');
select t_ok(decide_class_lists(:'p1', true, 'something else') ->> 'reason' ~ 'Look again', 'A list that changed since it was opened is looked at again');
select t_ok(t_allowed(match_in_student_system(:'p1', 'u9', 'student', null, null, null, true)) and not t_allowed(match_in_student_system(:'p1', 'u1', 'student', 'S-1002')), 'Someone unmatched is left out; someone matched isn''t up for choosing');
reset role; select (pg_temp.pull()).mark as m1 \gset
set role authenticated;
select t_ok(t_allowed(decide_class_lists(:'p1', true, :'m1')), 'Accepted');
reset role;
select t_ok((select source_id = 'c1' and name = 'Math, period 1' from classes where id = :'cls') and pg_temp.places(:'cls') = 2 and not exists (select 1 from roster_rows), 'the class has its id and name, everyone is still in it, and the raw list is gone');
select t_ok((select count(*) from student_system_ids where kind = 'student' and not left_out) = 2, 'and who is who is kept');
select t_ok((select first_name from students where id = :'BO') = 'Bo', 'No name here is changed by a list');

-- ===== Every night after that =====
select t_ok(pg_temp.read_list(:'users'::jsonb, :'enr'::jsonb) = 'Loaded' and pg_temp.changes('place_added') + pg_temp.changes('place_ended') = 0, 'The same list again loads by itself and changes nothing');
select t_ok(pg_temp.read_list(jsonb_build_array(:'users'::jsonb -> 0, :'users'::jsonb -> 2), :'enr'::jsonb) = 'Loaded' and pg_temp.places(:'cls') = 2, 'A student missing from the people but still on the class list stays in class');
select t_ok(pg_temp.read_list(:'users'::jsonb, jsonb_build_array(pg_temp.in_('u1'), pg_temp.in_('t1', 'c1', 'teacher'))) = 'Stopped' and pg_temp.places(:'cls') = 2, 'A list that would end half the places stops and changes nothing');
select t_ok((pg_temp.pull()).reason ~ '50.0%' and exists (select 1 from notifications where person = :'CNI' and topic = 'learning.student_system'), 'It says how many, and tells whoever looks after the lists');
select t_ok(pg_temp.read_list(:'users'::jsonb, '[]') = 'Failed' and pg_temp.read_list('[]', '[]', '[]') = 'Failed' and pg_temp.places(:'cls') = 2, 'An empty answer is a failure, never an empty class');
select pg_temp.set_to('lms_roster_end_limit', '60');
select pg_temp.read_list(:'users'::jsonb, jsonb_build_array(pg_temp.in_('u1'), pg_temp.in_('t1', 'c1', 'teacher'))) as st \gset
select t_ok(:'st' = 'Loaded' and pg_temp.places(:'cls') = 1 and (select count(*) from class_enrollments where class = :'cls') = 2 and (select ends_on = current_date - 1 from class_enrollments where student = :'BO'), 'Within the district''s limit the place ends and its row stays');
select pg_temp.read_list(:'users'::jsonb, :'enr'::jsonb) as st \gset
select t_ok(:'st' = 'Loaded' and pg_temp.places(:'cls') = 2 and (select starts_on = current_date - 70 from class_enrollments where student = :'BO' and class = :'cls'), 'and back again, on the first day it had');
-- Another section of the same course: a move is not an ending
select pg_temp.set_to('lms_roster_end_limit', '10');
select t_ok(pg_temp.read_list(:'users'::jsonb, jsonb_build_array(pg_temp.in_('u1'), pg_temp.in_('u2', 'c2'), pg_temp.in_('t1', 'c1', 'teacher')), '[{"sourcedId":"c1","title":"Math, period 1","classCode":"01","periods":"1","courseSourcedId":"k1","schoolSourcedId":"o1","termSourcedIds":"y1"},{"sourcedId":"c2","title":"Math, period 2","classCode":"02","courseSourcedId":"k1","schoolSourcedId":"o1","termSourcedIds":"y1"}]') = 'Loaded' and (pg_temp.pull()).counts ->> 'moved' = '1', 'A move to another section loads by itself');
select t_ok((select count(*) from classes where source_id = 'c2') = 1 and pg_temp.places((select id from classes where source_id = 'c2')) = 1, 'into the new class it made');
select pg_temp.set_to('lms_roster_end_limit', '100');
select t_ok(pg_temp.read_list(:'users'::jsonb, :'enr'::jsonb) = 'Loaded' and (select status from classes where source_id = 'c2') = 'active' and pg_temp.places(:'cls') = 2, 'A class it no longer lists stays, with no one in it');
select pg_temp.set_to('lms_roster_end_limit', '10');
-- The night's turn
select t_ok((select count(*) from roster_pulls where how = 'night') > 0 and jsonb_typeof(student_links_due()) = 'array', 'The timer can ask what is due');

-- ===== Grades going back =====
set role authenticated; select who(:'TCH');
select save_assignment(:'cls', 'First', 'x', 'Daily work', 10, null, current_date - 12, '{}', true) ->> 'id' as a1 \gset
select save_assignment(:'cls', 'Second', 'x', 'Daily work', 10, null, current_date - 5, '{}', true) ->> 'id' as a2 \gset
select save_assignment(:'cls', 'Before', 'x', 'Daily work', 10, null, current_date - 50, '{}', true) ->> 'id' as a0 \gset
select save_assignment(:'cls', 'Practice', 'x', null, null, null, current_date - 5, '{}', true) ->> 'id' as ax \gset
select grade_work(:'a1', :'AVA', 9), grade_work(:'a1', :'BO', 7), grade_work(:'a2', :'AVA', 10), grade_work(:'a0', :'AVA', 1);
reset role;
select id as p2 from academic_sessions where source_id = 'p2' \gset
select id as p1s from academic_sessions where source_id = 'p1' \gset
update grades set released_at = now() where assignment in (:'a1', :'a0'); update grades set released_at = null where assignment = :'a2'; update assignments set submission_type = 'none' where id = :'a2';
create function pg_temp.line(p_student uuid, p_class uuid, p_period uuid) returns text language sql security definer as $$ select concat_ws('|', trim_scale(average), pieces, held, waiting, state) from _send_lines(p_class, p_period) where student = p_student $$;
select t_ok(pg_temp.line(:'AVA', :'cls', :'p2') = '90|1|1|0|Not sent', 'A grade not released yet is held back, and another period''s work isn''t in this one: ' || pg_temp.line(:'AVA', :'cls', :'p2'));
select t_ok(pg_temp.line(:'BO', :'cls', :'p2') = '70|1|0|1|Not sent', 'Work with no score is left out, never a zero: ' || pg_temp.line(:'BO', :'cls', :'p2'));
select t_ok((select bool_and((select round(sum(w * e / p) / nullif(sum(w), 0) * 100, 1) from (select category, max(weight) w, sum(earned) e, sum(points) p from _average_rows(:'cls', s, true) where not dropped group by 1) z)
   is not distinct from _class_average(:'cls', s, true)) from unnest(array[:'AVA', :'BO']::uuid[]) s), 'The gradebook''s own average is what it was');
select pg_temp.set_to('lms_missing_as_zero', 'true');
select t_ok(pg_temp.line(:'BO', :'cls', :'p2') ~ '^70\|1', 'Paper work not graded yet is not a zero even where missing work is');
select pg_temp.set_to('lms_missing_as_zero', 'false');
select pg_temp.policy('{"student_system":{"data":["grades","student_ids"]}}');
set role authenticated; select who(:'TCH');
select t_ok(pg_temp.sees(:'cls' || ':' || :'p2')::text ~ 'never a name' and pg_temp.sees(:'cls' || ':' || :'p2')::text ~ '1 not released yet', 'The teacher sees what would go and what is left out');
select a -> 'args' ->> 'p_mark' as mk from jsonb_array_elements(pg_temp.sees(:'cls' || ':' || :'p2') -> 'actions') a where a ->> 'id' = 'send' \gset
select who(:'TCH2'); select t_ok(not t_allowed(send_grades(:'p2', :'cls')) and pg_temp.sees(:'cls' || ':' || :'p2')::text !~ 'Sample, Ava', 'Another teacher neither sees nor sends them');
select who(:'OTHER'); select t_ok(pg_temp.sees(:'cls' || ':' || :'p2')::text !~ 'Sample, Ava', 'nor the principal of another campus');
select who(:'TCH');
select t_ok(send_grades(:'p2', :'cls', 'stale') ->> 'reason' ~ 'Look again', 'What goes is what was looked at');
select t_ok(t_allowed(send_grades(:'p2', :'cls', :'mk')), 'She sends them');
reset role;
select id as g1 from grade_sends where status = 'Ready' \gset
select t_ok((student_links_due() -> 0 -> 'sends') ? :'g1', 'and the server is told');
select grades_start(:'ORG', :'g1') as pay \gset
select t_ok(jsonb_array_length(:'pay'::jsonb -> 'results') = 2 and jsonb_array_length(:'pay'::jsonb -> 'items') = 1 and :'pay'::jsonb ->> 'class' = 'c1' and :'pay'::jsonb ->> 'period' = 'p2', 'One average each, for the class and period by the student system''s own ids');
select t_ok(:'pay' !~ 'Ava|Sample,|Beau|S-1001|@|Math', 'with no name, number, email or class title in it');
select t_ok((select count(*) from sensitive_access_log where action = 'export' and field = 'grades' and detail ->> 'destination' = 'Sample SIS') = 2, 'Each student''s disclosure is logged, with where it went');
select t_ok(not t_allowed(grades_start(:'ORG', :'g1')), 'The same send never goes twice');
select grades_done(:'ORG', :'g1', (select jsonb_agg(jsonb_build_object('row', r ->> 'row', 'ok', r ->> 'student' = 'u1', 'reason', 'No such student.')) from jsonb_array_elements(:'pay'::jsonb -> 'results') r)) ->> 'status' as st1 \gset
select t_ok(:'st1' = 'Sent in part' and pg_temp.line(:'AVA', :'cls', :'p2') ~ 'Sent$' and pg_temp.line(:'BO', :'cls', :'p2') ~ 'Not taken$', 'What the student system refused shows as not taken');
select t_ok(exists (select 1 from notifications where person = :'TCH' and topic = 'learning.grades_not_taken'), 'and the teacher is told');
set role authenticated; select who(:'TCH'); select grade_work(:'a1', :'AVA', 8); reset role; update grades set released_at = now() where assignment = :'a1';
select t_ok(pg_temp.line(:'AVA', :'cls', :'p2') ~ 'Changed$', 'A grade changed after sending shows as changed');
-- Someone who left between the press and the sending
set role authenticated; select who(:'TCH'); select t_ok(t_allowed(send_grades(:'p2')), 'Every class of hers at once'); reset role;
update class_enrollments set ends_on = current_date - 1 where student = :'BO' and class = :'cls';
select id as g2 from grade_sends where status = 'Ready' \gset
select jsonb_array_length(grades_start(:'ORG', :'g2') -> 'results') as sent \gset
select t_ok(:sent = 1 and (select reason from grade_send_rows where send = :'g2' and student = :'BO' and item = 'average') ~ 'No longer', 'A student who left isn''t sent');
select grades_done(:'ORG', :'g2', '[]', 'The student system did not answer.') ->> 'status' as st \gset
select t_ok(:'st' = 'Not sent' and not exists (select 1 from grade_send_rows where status = 'Waiting'), 'No answer is not taken as a yes');
update class_enrollments set ends_on = null where student = :'BO' and class = :'cls';
-- Student Records can shut it
insert into sis_share_settings (key, enabled) values ('learning.grades_out', false);
set role authenticated; select who(:'TCH'); select t_ok(send_grades(:'p2', :'cls') ->> 'reason' ~ 'Data protection', 'Student Records can turn it off'); reset role;
delete from sis_share_settings;

-- ===== The campus office first, and a file =====
select pg_temp.set_to('lms_grades_approval', 'true');
set role authenticated; select who(:'ARCH'); select t_ok(t_allowed(save_student_system(true, 'Sample SIS', '1.1', 'https://sis.example/api', 'https://sis.example/token', true, 'file')), 'The district takes a file instead');
reset role; select t_ok(exists (select 1 from connection_tokens where provider = 'student_system'), 'The id and secret stay when the addresses do');
set role authenticated; select who(:'TCH');
select t_ok(send_grades(:'p2', :'cls') ->> 'said' ~ 'campus office', 'It waits for the campus office');
reset role; select id as g3 from grade_sends where status = 'Waiting for the office' \gset
set role authenticated;
select t_ok(not t_allowed(grade_file(:'g3')) and not t_allowed(decide_grade_send(:'g3', true)), 'The teacher neither gets the file yet nor approves it');
select who(:'OTHER'); select t_ok(not t_allowed(decide_grade_send(:'g3', true)), 'nor does another campus');
select who(:'PRIN'); select t_ok(pg_temp.sees()::text ~ 'Waiting for you to look over' and pg_temp.todo() = 1, 'The principal''s office sees it');
select t_ok(not t_allowed(decide_grade_send(:'g3', false)) and t_allowed(decide_grade_send(:'g3', true)), 'sending back needs a reason, approving doesn''t');
select who(:'TCH'); select grade_file(:'g3') as f \gset
select t_ok(:'f'::jsonb ->> 'text' = E'Student number,Class,Class id,Grading period,Average\r\nS-1001,"Math, period 1",c1,Period 2,80\r\nS-1002,"Math, period 1",c1,Period 2,70\r\n', 'The plain file: numbers, no names. ' || (:'f'::jsonb ->> 'text'));
select t_ok(grade_file(:'g3', null, null, 'results') ->> 'text' ~ '^sourcedId,status,dateLastModified,lineItemSourcedId,studentSourcedId,scoreStatus,score,scoreDate,comment' and grade_file(:'g3', null, null, 'results') ->> 'text' ~ ',u1,fully graded,80,' and grade_file(:'g3', null, null, 'lineItems') ->> 'text' ~ ',c1,k12-[0-9a-f]{32},p2,0,100'
  and grade_file(:'g3', null, null, 'manifest') ->> 'text' ~ 'file.results,bulk' and grade_file(:'g3', null, null, 'categories') ->> 'text' ~ 'K12 Stack averages', 'and OneRoster''s own four');
select t_ok(not t_allowed(grade_file(:'g3', null, null, 'passwords')), 'No other file');
select who(:'PRIN'); select t_ok(grade_file(null, 'c0000000-0000-0000-0000-000000000001', :'p2') ->> 'text' ~ 'S-1002', 'The office gets one file for the campus');
select who(:'OTHER'); select t_ok(not t_allowed(grade_file(null, 'c0000000-0000-0000-0000-000000000001', :'p2')) and not t_allowed(grade_file(:'g3')), 'Another campus gets none');
reset role; select pg_temp.set_to('lms_grades_approval', 'false'); select pg_temp.set_to('lms_send_each_score', 'true');
set role authenticated; select who(:'TCH'); select send_grades(:'p2', :'cls'); reset role; select id as g4 from grade_sends where status = 'File ready' \gset
set role authenticated; select t_ok(grade_file(:'g4', null, null, 'scores') ->> 'text' ~ 'Period 2,First,8,10' and grade_file(:'g4', null, null, 'scores') ->> 'text' !~ 'Practice|Before|Second', 'With each score turned on, only what counts, is released and is in the period');

-- ===== The link moves to another address: the saved id and secret go =====
select who(:'ARCH'); select save_student_system(true, 'Sample SIS', '1.2', 'https://other.example/api', 'https://other.example/token', true, 'link');
reset role; select t_ok(not exists (select 1 from connection_tokens where provider = 'student_system'), 'An id and secret are never sent to a new address');

-- ===== How students sign in =====
update students set auth_user_id = null, email = 'ava@s.example' where id = :'AVA';
set role authenticated;
create function pg_temp.token(p_providers text, p_method text) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', '50000000-0000-0000-0000-00000000000a', 'email', 'ava@s.example', 'app_metadata', jsonb_build_object('provider', split_part(p_providers, ',', 1), 'providers', to_jsonb(string_to_array(p_providers, ','))), 'amr', jsonb_build_array(jsonb_build_object('method', p_method)))::text, false) $$;
select who(:'TCH'); select t_ok(not t_allowed(save_student_sign_in(true, true)), 'A teacher can''t change how students sign in');
select who(:'ARCH'); select t_ok(not t_allowed(save_student_sign_in(true, false, false, false, false, false)) and not t_allowed(save_student_sign_in(true, true, false, false, false, false, 'Our schools')), 'At least one way, and a whole one');
select t_ok(t_allowed(save_student_sign_in(true, false, false, true, false, false, 'Our schools', 'our-schools')), 'Clever, and the district''s own service');
select t_ok(public_sign_in_ways('district') -> 'ways' = '[{"id":"own","label":"Our schools","provider":"custom:our-schools"},{"id":"clever","label":"Clever","provider":"custom:clever"}]', 'The buttons a student sees');
select t_ok(has_function_privilege('anon', 'public_sign_in_ways(text)', 'execute') and (select bool_and(not has_function_privilege('anon', p.oid, 'execute')) from pg_proc p where p.proname in ('send_grades', 'grade_file', 'grades_start', 'class_lists_start', 'save_student_system', 'decide_class_lists')), 'which anyone may ask before signing in, and nothing else here');
select who(:'SA'); select pg_temp.token('google', 'oauth');
select t_ok(link_student_account('district') ->> 'linked' = 'false' and link_student_account('district') ->> 'reason' ~ 'Our schools or Clever', 'Google isn''t one of them, and it says what is');
select pg_temp.token('custom:our-schools,email', 'otp');
select t_ok(link_student_account('district') ->> 'linked' = 'false', 'nor a code by email, though the account has the other');
select pg_temp.token('email,custom:our-schools', 'oauth');
select link_student_account('district') ->> 'linked' as l \gset
select t_ok(:'l' = 'true' and current_student_id() = :'AVA', 'The district''s own service is');
select pg_temp.token('google', 'oauth');
select t_ok(current_student_id() is null and student_app() ->> 'reason' ~ 'Our schools' and student_home() ->> 'reason' ~ 'Our schools', 'A linked student who comes another way is told');
reset role; update students set birth_date = current_date - interval '9 years' where id = :'AVA'; set role authenticated;
select pg_temp.token('custom:our-schools', 'oauth');
select t_ok(current_student_id() is null, 'Too young is too young, whichever way');
reset role; update student_sign_in set on_ = false; update students set birth_date = current_date - interval '14 years' where id = :'AVA'; set role authenticated;
select pg_temp.token('google', 'oauth'); select t_ok(current_student_id() = :'AVA', 'Turned off, everything is as it was');
select set_config('request.jwt.claims', '', false);
reset role;

-- ===== What the second look found =====
select set_config('k12.org', :'ORG', false), set_config('request.jwt.claims', '', false), who(null);
set role authenticated; select who(:'ARCH');
select t_ok(t_allowed(save_student_system(true, 'Sample SIS', '1.1', 'https://sis.example/api', 'https://sis.example/token', true, 'link')), 'The link again');
reset role; select student_system_keys_put(:'ORG', :'ARCH', 'sealed'); select set_config('k12.org', :'ORG', false);
update roster_pulls set status = 'Set aside' where status in ('Asked', 'Reading');
insert into roster_pulls (how) values ('asked');
-- Bo comes with a number we don't have, and Terry with a new email
select pg_temp.read_list(jsonb_build_array(pg_temp.kid('u1', 'S-1001', 'Ava', 'Sample'), pg_temp.kid('u2', '2002', 'Bo', 'Sample'), '{"sourcedId":"t1","role":"teacher","email":"terry.new@d.example"}'::jsonb), :'enr'::jsonb) as st \gset
select set_config('k12.org', :'ORG', false);
select t_ok(pg_temp.changes('place_ended') = 0 and pg_temp.changes('teacher_ended') = 0 and pg_temp.changes('held') >= 2 and pg_temp.changes('unmatched') = 0 and pg_temp.places(:'cls') = 2, 'A new number or email ends nobody''s place: a person is asked');
set role authenticated; select who(:'CNI'); select t_ok(pg_temp.sees('pull:' || (pg_temp.pull()).id)::text ~ 'new number or email', 'and told why'); reset role; select set_config('k12.org', :'ORG', false);
-- A class put away here stays away
update classes set status = 'archived' where id = :'cls'; insert into roster_pulls (how) values ('asked');
select pg_temp.read_list(:'users', :'enr') as st \gset
select set_config('k12.org', :'ORG', false);
select t_ok((select status from classes where id = :'cls') = 'archived' and pg_temp.changes('skipped') = 1, 'A class put away here isn''t opened again by the nightly list, which says it was left out');
update classes set status = 'active' where id = :'cls';
-- Averages that waited too long, or whose link was turned off, don't go
insert into grade_sends (class, period, way, status, destination, sent_by, asked_at) values (:'cls', :'p2', 'link', 'Ready', 'Sample SIS', :'TCH', now() - interval '3 days') returning id as g8 \gset
select set_config('k12.org', '', false); select student_links_due() is not null as x \gset
select set_config('k12.org', :'ORG', false);
select t_ok((select status = 'Not sent' and reason ~ 'for a day' from grade_sends where id = :'g8'), 'Averages three days old don''t go, and the job finds every district by itself');
insert into grade_sends (class, period, way, status, destination, sent_by) values (:'cls', :'p2', 'link', 'Ready', 'Sample SIS', :'TCH') returning id as g9 \gset
select set_config('k12.org', '', false); set role service_role; select t_ok(student_links_due()::text ~ :'g9', 'The server function, with only what it is granted, is given the new one'); reset role;
select set_config('k12.org', :'ORG', false);
update lms_connections set status = 'off' where kind = 'student_system'; select student_links_run_all() is not null as x \gset
select set_config('k12.org', :'ORG', false);
select t_ok((select status = 'Not sent' and reason ~ 'turned off' from grade_sends where id = :'g9'), 'Turned off, what was waiting doesn''t go later');
update lms_connections set status = 'on' where kind = 'student_system';
-- A legal hold on what a list changed is said, not an error
insert into roster_pulls (how) values ('asked'); update settings set value = '0' where key = 'lms_roster_end_limit';
select pg_temp.read_list(:'users', (select jsonb_agg(e) from jsonb_array_elements(:'enr'::jsonb) e where e ->> 'userSourcedId' <> 'u2')) as st \gset
select set_config('k12.org', :'ORG', false);
select (pg_temp.pull()).id as p9, (pg_temp.pull()).mark as m9 \gset
insert into legal_holds (hold_no, matter_name, matter_type, responsible_contact, scope, reason) values (9901, 'Test matter', 'Litigation', '00000000-0000-0000-0000-000000000002', '{"tables":["roster_changes"]}', 'A test');
set role authenticated; select who(:'CNI');
select t_ok(:'st' = 'Stopped' and decide_class_lists(:'p9', true, :'m9') ->> 'reason' ~ 'legal hold H-9901', 'A hold stops the list with its reason');
reset role;
