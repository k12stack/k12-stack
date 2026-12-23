-- Grievances from parents, students and the public: who hears each level, the days, the record, the Board, and the draft for
-- the State; and an employee's grievance never goes to someone it names (0363)
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_board_desk.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fc', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fc", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fc', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;

insert into auth.users (id, email, email_confirmed_at) values ('e0000000-0000-0000-0000-0000000000a1', 'ana.lopez@families.example', now()), ('e0000000-0000-0000-0000-0000000000a2', 'other@families.example', now()), ('e0000000-0000-0000-0000-0000000000a3', 'unconfirmed@families.example', null);
create function pg_temp.signed(p_n int, p_email text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', jsonb_build_object('sub', 'e0000000-0000-0000-0000-0000000000a' || p_n, 'role', 'authenticated', 'email', p_email)::text, false); perform set_config('k12.org', '', false); end $$;
create function pg_temp.home() returns void language sql as $$ select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false) $$;
create function pg_temp.form(p jsonb) returns jsonb language sql as $$ select '{"filer_kind": "Parent or guardian", "name": "Ana Lopez", "campus": "campus_rbe", "title": "Seat plan", "summary": "My child was moved from the seat plan with no call home.", "relief": "Put the plan back"}'::jsonb || jsonb_build_object('knew_on', _gov_today() - 5) || p $$;
select slug from organizations where id = 'a0000000-0000-0000-0000-000000000001' \gset

-- ===== filing =====
select pg_temp.signed(1, 'ana.lopez@families.example');
select public_grievance_guide(:'slug') as guide \gset
select t_ok((:'guide'::jsonb ->> 'open')::boolean and jsonb_array_length(:'guide'::jsonb -> 'levels') = 3 and (:'guide'::jsonb -> 'days' ->> 'file')::int = 60 and (:'guide'::jsonb -> 'days' ->> 'appeal')::int = 20, 'The page says who hears a grievance and the days');
select t_ok(pg_temp.said(file_public_grievance(:'slug', '{"filer_kind": "Employee", "name": "Ana Lopez"}')) like '%My HR%', 'An employee is sent to My HR');
select t_ok(pg_temp.said(file_public_grievance(:'slug', '{"filer_kind": "Student", "name": "Ana Lopez", "title": "abc"}')) like 'Give it a short title%', 'What happened and what they ask for are needed');
select file_public_grievance(:'slug', pg_temp.form('{}')) as f1 \gset
select t_ok((:'f1'::jsonb ->> 'allowed')::boolean and :'f1'::jsonb ->> 'late' = 'false', 'A parent files');
select pg_temp.home();
select * from grievances where id = (:'f1'::jsonb ->> 'id')::uuid \gset g_
select t_ok(:'g_filer_email' = 'ana.lopez@families.example' and :'g_level' = 'Campus' and :'g_file_by'::date = _gov_today() + 55, 'It is theirs, at the campus, inside the 60 days');
select t_ok((select hearer from grievance_steps where grievance = :'g_id') = 'd1000000-0000-0000-0000-000000000001' and (select hearing_due from grievance_steps where grievance = :'g_id') = _gov_today() + 10, 'The principal hears it within ten days');
select t_ok((select count(*) from notifications where topic like 'governance.grievance%' and concat(title, body) ~* 'seat|lopez|child') = 0, 'No notice says what it is about or who filed it');
select t_ok((select count(*) from audit_log where action like 'governance.grievance%' and coalesce(detail, '') ~* 'seat|lopez|child') = 0, 'nor does the activity log');
select t_ok(exists (select 1 from email_outbox where to_email = 'ana.lopez@families.example' and body !~* 'seat'), 'They are told by email that the district has it, and no more');
select pg_temp.signed(3, 'unconfirmed@families.example');
select t_ok(pg_temp.said(file_public_grievance(:'slug', pg_temp.form('{}'))) like 'Sign in with your email first%', 'An email nobody confirmed files nothing');
select pg_temp.signed(2, 'other@families.example');
select t_ok(jsonb_array_length(my_grievances(:'slug') -> 'grievances') = 0 and pg_temp.said(my_grievance_step(:'slug', :'g_id', 'Add', 'hello')) like 'That grievance is not yours%', 'Someone else sees and changes nothing');
select t_ok(not board_file_access('a0000000-0000-0000-0000-000000000001/grievance/' || :'g_id' || '/' || repeat('a', 64) || '.pdf', true), 'and adds no paper to it');
select pg_temp.signed(1, 'ana.lopez@families.example');
select t_ok(board_file_access('a0000000-0000-0000-0000-000000000001/grievance/' || :'g_id' || '/' || repeat('a', 64) || '.pdf', true), 'The parent may put a paper with it');
select t_ok((add_my_grievance_file(:'slug', :'g_id', 'Photo of the plan', repeat('a', 64), 'a0000000-0000-0000-0000-000000000001/grievance/' || :'g_id' || '/' || repeat('a', 64) || '.pdf') ->> 'allowed')::boolean, 'and files it');
select file_public_grievance(:'slug', pg_temp.form(jsonb_build_object('knew_on', _gov_today() - 61))) as late \gset
select t_ok((:'late'::jsonb ->> 'late')::boolean and (:'late'::jsonb ->> 'allowed')::boolean, 'One on the 61st day is marked late and still taken');
select t_ok(file_public_grievance(:'slug', pg_temp.form(jsonb_build_object('knew_on', _gov_today() - 89, 'informal', true))) ->> 'late' = 'false', 'After trying to settle it informally there are 90');
select t_ok(file_public_grievance(:'slug', pg_temp.form(jsonb_build_object('knew_on', _gov_today() - 200, 'informal', true, 'told_on', _gov_today() - 29))) ->> 'late' = 'false', 'or 30 from being told how, whichever is later');
select file_public_grievance(:'slug', pg_temp.form('{}')) is not null as x \gset
select t_ok(pg_temp.said(file_public_grievance(:'slug', pg_temp.form('{}'))) like 'You have filed five today%', 'Five in a day is the most');

-- ===== who it names =====
select pg_temp.home(); select pg_temp.as_('board_secretary');
select enter_grievance(pg_temp.form(jsonb_build_object('summary', 'Maya Ellison raised her voice at my child.', 'filed_on', _gov_today()))) as named \gset
select t_ok((select level from grievances where id = (:'named'::jsonb ->> 'id')::uuid) = 'Superintendent', 'One that names the principal is never the principal''s to hear: the next level takes it');
select pg_temp.as_('campus_principal');
select t_ok(not (governance_app_screen('Grievances', :'named'::jsonb ->> 'id') ->> 'allowed')::boolean and governance_app_screen('Grievances')::text not like '%' || (:'named'::jsonb ->> 'case_no') || '%', 'and they don''t see it');
select pg_temp.as_('board_secretary');
select t_ok(pg_temp.said(assign_grievance((:'named'::jsonb ->> 'id')::uuid, 'd1000000-0000-0000-0000-000000000001')) like 'Maya Ellison can''t hear it. It names them.', 'and can''t be given it');
select enter_grievance(pg_temp.form(jsonb_build_object('summary', 'Mrs. Ellison raised her voice at my child.', 'filed_on', _gov_today()))) as maybe \gset
select t_ok((select hearer from grievance_steps where grievance = (:'maybe'::jsonb ->> 'id')::uuid) is null, 'A last name alone stops it until a person has looked');
select t_ok(exists (select 1 from governance_todo('{}') where title like 'Choose who hears grievance ' || (:'maybe'::jsonb ->> 'case_no')), 'which is on Board Services'' list');
select t_ok((set_grievance_named((:'maybe'::jsonb ->> 'id')::uuid, array['d1000000-0000-0000-0000-000000000001'::uuid]) ->> 'allowed')::boolean and (assign_grievance((:'maybe'::jsonb ->> 'id')::uuid, 'd2000000-0000-0000-0000-000000000030') ->> 'allowed')::boolean, 'They mark who it names and choose someone else');
select enter_grievance(pg_temp.form(jsonb_build_object('about_head', true, 'filed_on', _gov_today()))) as head \gset
select t_ok((select level from grievances where id = (:'head'::jsonb ->> 'id')::uuid) = 'Superintendent', 'One about "the principal", by job and not by name, goes up a level too');
select enter_grievance(pg_temp.form(jsonb_build_object('summary', 'Demo Superintendent and Maya Ellison both refused to meet with me.', 'filed_on', _gov_today()))) as top \gset
select t_ok((select level from grievances where id = (:'top'::jsonb ->> 'id')::uuid) = 'Board', 'One that names the superintendent as well goes to the Board');
select t_ok((select hearing_due from grievance_steps where grievance = (:'top'::jsonb ->> 'id')::uuid) = _gov_today() + 60 and exists (select 1 from agenda_items where source_kind = 'grievance' and source_ref like (:'top'::jsonb ->> 'id') || '%' and title not like '%Ellison%' and status = 'Proposed' and meeting is null), 'as an item with no names, on no agenda until a person places it');
select enter_grievance(pg_temp.form(jsonb_build_object('summary', 'Marisol Reyes would not take my call about it.', 'filed_on', _gov_today()))) as office \gset
select t_ok(not (governance_app_screen('Grievances', :'office'::jsonb ->> 'id') ->> 'allowed')::boolean and pg_temp.said(assign_grievance((:'office'::jsonb ->> 'id')::uuid, 'd2000000-0000-0000-0000-000000000030')) like 'That grievance is not open%', 'The Board Secretary has no part in one that names them');
select pg_temp.as_('pir_counsel');
select t_ok((assign_grievance((:'office'::jsonb ->> 'id')::uuid, 'd2000000-0000-0000-0000-000000000030') ->> 'allowed')::boolean, 'counsel handles that one');

-- ===== private =====
select pg_temp.as_('campus_teacher');
select t_ok(not (governance_app_screen('Grievances') ->> 'allowed')::boolean or jsonb_array_length(governance_app_screen('Grievances') -> 'sections' -> 0 -> 'rows') = 0, 'A teacher sees none');
select t_ok(not (enter_grievance(pg_temp.form('{}')) ->> 'allowed')::boolean and not (grievance_state_draft() ->> 'allowed')::boolean, 'enters none and reads no report');
select pg_temp.as_('board_specialist');
select t_ok(not (governance_app_screen('Grievances', :'g_id') ->> 'allowed')::boolean, 'nor does a Specialist in Board Services');
set role authenticated;
select (select count(*) from grievances) + (select count(*) from grievance_steps) + (select count(*) from grievance_entries) + (select count(*) from grievance_files) as direct \gset
reset role;
select t_ok(:direct = 0, 'and no table answers them directly');

-- ===== hearing and deciding =====
select pg_temp.as_('campus_principal');
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'title' = 'Hear grievance ' || (:'f1'::jsonb ->> 'case_no') and x ->> 'due' = (_gov_today() + 10)::text), 'It is on the principal''s to-do list with its day');
select t_ok(exists (select 1 from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s where s ->> 'stack' = 'campus' and s ->> 'screen' = 'Grievances'), 'and the screen is on their phone');
select t_ok(pg_temp.said(decide_district_grievance(:'g_id', '{"outcome": "Denied", "decision": "We looked and disagree."}')) = 'Record the hearing first.', 'No decision comes before a hearing');
select t_ok((set_grievance_hearing(:'g_id', now() + interval '2 days', 'Room 12') ->> 'allowed')::boolean, 'They set the hearing');
select t_ok((record_grievance_hearing(:'g_id', _gov_today(), 'The parent, the principal', 'The parent showed the old plan and asked why it changed.') ->> 'decision_due')::date = _gov_today() + 20, 'record it, and have twenty days to decide');
select t_ok(pg_temp.said(decide_district_grievance(:'g_id', '{"outcome": "Granted", "decision": "The plan is put back today."}')) = 'Say what the district will do.', 'A grant says what will be done');
select t_ok((decide_district_grievance(:'g_id', '{"outcome": "Partly granted", "decision": "The plan is put back from Monday.", "relief": "Seat 4 from Monday", "corrective": "Front office reminded to call home"}') ->> 'appeal_by')::date = _gov_today() + 20, 'They decide in writing, with twenty days to appeal');
do $$ begin update grievance_steps set decision = 'x' where decision = 'The plan is put back from Monday.'; raise exception 'no'; exception when raise_exception then perform t_ok(sqlerrm like 'A written decision is kept%', 'A decision is never rewritten'); end $$;
do $$ begin delete from grievance_entries; raise exception 'no'; exception when raise_exception then perform t_ok(sqlerrm like 'The record of a grievance is kept%', 'and the record only grows'); end $$;
select pg_temp.signed(1, 'ana.lopez@families.example');
select x as mine from jsonb_array_elements(my_grievances(:'slug') -> 'grievances') x where x ->> 'id' = :'g_id' \gset
select t_ok(:'mine'::jsonb -> 'steps' -> 0 ->> 'decision' like 'The plan is put back%' and (:'mine'::jsonb ->> 'can_appeal')::boolean, 'The parent reads the decision and may appeal');
select t_ok(:'mine' not like '%Front office reminded%' and :'mine' not like '%Maya Ellison%', 'but not corrective action, and staff are shown by title');

-- ===== appeal, sending back, and the Board =====
select t_ok(my_grievance_step(:'slug', :'g_id', 'Appeal', 'Monday is too late for the test.') ->> 'level' = 'Superintendent', 'An appeal goes to the superintendent');
select pg_temp.home(); select pg_temp.as_('supt_governance');
select t_ok((send_grievance_back(:'g_id', 'Ask the teacher what the plan was for.') ->> 'level') = 'Campus', 'A higher level can send it back to fill in the record');
select t_ok((select hearer from grievance_steps where grievance = :'g_id' order by no desc limit 1) = 'd1000000-0000-0000-0000-000000000001', 'to the same person');
select pg_temp.as_('campus_principal');
select t_ok((record_grievance_hearing(:'g_id', _gov_today(), 'The parent, the teacher', 'The teacher said what the plan was for.') ->> 'allowed')::boolean, 'The campus hears it again');
select t_ok((decide_district_grievance(:'g_id', '{"outcome": "Denied", "decision": "Monday stands, for the reasons in the record."}') ->> 'allowed')::boolean, 'and decides again');
select pg_temp.signed(1, 'ana.lopez@families.example');
select t_ok((my_grievance_step(:'slug', :'g_id', 'Appeal', 'I ask the superintendent.') ->> 'allowed')::boolean, 'The parent appeals again');
select t_ok((my_grievance_step(:'slug', :'g_id', 'Add', 'Demo Superintendent told me they had made up their mind.') ->> 'allowed')::boolean, 'and adds words that name the superintendent');
select pg_temp.home();
select t_ok((select level from grievances where id = :'g_id') = 'Board', 'so the Board takes it, and not the person named');
select id as e from board_members where name like 'Elena%' \gset
select id as m from board_members where name like 'Marcus%' \gset
select id as p from board_members where name like 'Priya%' \gset
select pg_temp.as_('supt_governance');
select t_ok(not (decide_district_grievance(:'g_id', '{"outcome": "Denied", "decision": "I decide this one myself."}') ->> 'allowed')::boolean, 'The superintendent, now named, decides nothing');
select pg_temp.as_('board_secretary');
select t_ok((record_grievance_hearing(:'g_id', _gov_today(), 'Three trustees, the parent', 'The parent spoke and the record was read.') ->> 'decision_due')::date = _gov_today() + 30, 'The Board has thirty days from its meeting');
select t_ok(pg_temp.said(decide_district_grievance(:'g_id', jsonb_build_object('outcome', 'Granted', 'decision', 'The plan is put back now.', 'relief', 'Seat 4', 'heard_by', 'Committee', 'recorded_how', 'Audio', 'members', jsonb_build_array(:'e', :'m')))) like '%at least three%', 'Two trustees are not a committee');
select t_ok(pg_temp.said(decide_district_grievance(:'g_id', jsonb_build_object('outcome', 'Granted', 'decision', 'The plan is put back now.', 'relief', 'Seat 4', 'heard_by', 'Committee', 'members', jsonb_build_array(:'e', :'m', :'p')))) like 'Say how the meeting was recorded%', 'The meeting is recorded');
select set_grievance_named(:'g_id', array['d0000000-0000-0000-0000-0000000000f5'::uuid], array[:'p'::uuid]);
select t_ok(pg_temp.said(decide_district_grievance(:'g_id', jsonb_build_object('outcome', 'Granted', 'decision', 'The plan is put back now.', 'relief', 'Seat 4', 'heard_by', 'Committee', 'recorded_how', 'Audio', 'members', jsonb_build_array(:'e', :'m', :'p')))) like 'A trustee the grievance names%', 'A trustee it names takes no part');
select set_grievance_named(:'g_id', array['d0000000-0000-0000-0000-0000000000f5'::uuid], '{}');
select t_ok((decide_district_grievance(:'g_id', jsonb_build_object('outcome', 'Granted', 'decision', 'The plan is put back now.', 'relief', 'Seat 4', 'heard_by', 'Committee', 'recorded_how', 'Audio', 'members', jsonb_build_array(:'e', :'m', :'p'))) ->> 'allowed')::boolean, 'Three trustees decide it');
select t_ok((select status from grievances where id = :'g_id') = 'Closed', 'and it is closed');
select t_ok(jsonb_array_length(governance_app_screen('Grievances', :'g_id') -> 'sections') = 4 and jsonb_array_length(governance_app_screen('Grievances', :'g_id') -> 'actions') = 1, 'The whole record is on one screen, with nothing left to do but check who it names');

-- ===== stepping aside =====
select pg_temp.as_('campus_principal');
select id as mine2 from grievances where title = 'Pick-up line at Riverbend (demo)' \gset
select t_ok(step_aside_from_grievance(:'mine2', 'A close friend filed it') ->> 'level' = 'Superintendent', 'Someone too close to it steps aside and it goes up a level');
select t_ok(not (governance_app_screen('Grievances', :'mine2') ->> 'allowed')::boolean, 'and is theirs no longer');

-- ===== an employee's grievance (Human Resource) =====
select pg_temp.as_('campus_teacher');
select file_grievance(_gov_today() - 1, 'Duty schedule', 'Maya Ellison gave me a second duty week.', 'One duty week') as hr \gset
select t_ok((select assigned_to from er_cases where id = (:'hr'::jsonb ->> 'id')::uuid) is distinct from 'd1000000-0000-0000-0000-000000000001', 'An employee''s grievance that names their supervisor goes to someone else');
select t_ok(exists (select 1 from grievances where source_ref = :'hr'::jsonb ->> 'id' and filer_kind = 'Employee' and filer_name is null and summary is null and title not like '%Duty%'), 'Board and Governance keeps its number and dates, and none of its words');
select pg_temp.as_('campus_principal');
select t_ok(pg_temp.said(decide_grievance((:'hr'::jsonb ->> 'id')::uuid, 'Denied', 'No')) = 'It names you, so someone else decides it.', 'and the person named can''t decide it');
update er_cases set status = 'Decided', level = 2, due = current_date + 5 where id = (:'hr'::jsonb ->> 'id')::uuid;
select pg_temp.as_('campus_teacher');
select t_ok((appeal_grievance((:'hr'::jsonb ->> 'id')::uuid, 'Still two weeks') ->> 'level')::int = 3, 'An employee appeals to the Board');
select t_ok(exists (select 1 from agenda_items where title = 'Appeal of grievance ' || (:'hr'::jsonb ->> 'case_no') and status = 'Proposed'), 'which is proposed to the Board now');

-- ===== the page, as the phone reads it =====
select set_config('request.jwt.claims', '', false), set_config('k12.org', '', false); set role anon;
select public_board_screen(:'slug', 'Grievance') as pg \gset
reset role;
select t_ok(:'pg'::jsonb ->> 'signin' is not null and :'pg'::jsonb -> 'actions' = '[]' and :'pg' like '%60 days to file%' and :'pg' not like '%Your grievances%', 'Anyone reads the steps and the days; filing asks for a sign-in');
select pg_temp.signed(1, 'ana.lopez@families.example');
select public_board_screen(:'slug', 'Grievance') as pg \gset
select t_ok(:'pg'::jsonb -> 'actions' -> 0 ->> 'call' = 'file_public_grievance' and :'pg' like '%' || (:'f1'::jsonb ->> 'case_no') || '%' and :'pg' not like '%reminded to call home%', 'Signed in, a parent files and follows theirs, without what was corrected');
select pg_temp.signed(2, 'other@families.example');
select t_ok(public_board_screen(:'slug', 'Grievance')::text not like '%' || (:'f1'::jsonb ->> 'case_no') || '%', 'and never someone else''s');
select pg_temp.home();

-- ===== the draft for the State =====
select pg_temp.as_('board_secretary');
select grievance_state_draft('2026-06-01', '2027-05-31') as st \gset
select t_ok((select count(*) from jsonb_array_elements(:'st'::jsonb -> 'rows')) = (select count(*) from grievances where filed_on between '2026-06-01' and '2027-05-31') and exists (select 1 from jsonb_array_elements(:'st'::jsonb -> 'rows') x where x ->> 'filer' = 'Employee'), 'The draft lists every grievance of the period, employees'' too');
select t_ok((select x ->> 'corrective' from jsonb_array_elements(:'st'::jsonb -> 'rows') x where x ->> 'case_no' = :'f1'::jsonb ->> 'case_no') = 'Front office reminded to call home' and :'st' not like '%Ana Lopez%' and :'st' not like '%seat plan%', 'with what was decided and corrected, and no names or words');
select t_ok(grievance_state_draft('2027-06-01', '2028-05-31')::text like '%"carried": true%', 'One still open is carried into the next year''s');
select t_ok(governance_app_screen('Grievances', 'state')::text like '%June 17, 2027%draft%' or governance_app_screen('Grievances', 'state')::text like '%a draft for review%', 'The screen says it is a draft');

-- ===== off =====
update settings set value = 'false' where key = 'grievance_intake';
select pg_temp.signed(1, 'ana.lopez@families.example');
select t_ok(pg_temp.said(file_public_grievance(:'slug', pg_temp.form('{}'))) like '%doesn''t take grievances here yet%' and not (district_portals(:'slug') -> 'portals') @> '[{"key": "grievance", "open": true}]', 'With the setting off, nothing is taken and the page isn''t listed');
select t_ok(jsonb_array_length(my_grievances(:'slug') -> 'grievances') > 0, 'but people still read the ones they filed');
select t_ok(public_board_screen(:'slug', 'Grievance')::text like '%Your grievances%' and public_board_screen(:'slug', 'Grievance') -> 'actions' = '[]', 'on the page too, with no way to file a new one');
