-- The rest of Safety and Security on the phone (0287), on the demo district: who gets each screen on the phone's Areas
-- list, that each screen's reader answers on the demo with what the website shows the same person, that someone
-- outside Safety gets nothing, and that the one new reader (the people the website's pickers offer) gives names only.
-- Run: core/tests/run.sh stacks/safety/tests/safety_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_safety.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('s3' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('s3' || key)::uuid, key from demo_personas where person is not null;
create function s3_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('s3' || p_persona)::uuid::text, false) $$;
create function s3_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by s ->> 'screen' collate "C"), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s where s ->> 'stack' = 'safety' $$;
create function s3_len(j jsonb) returns int language sql immutable as $$ select coalesce(jsonb_array_length(j), 0) $$;
-- Read as the test's owner: how many active staff the district has, for the people list.
create function s3_staff() returns int language sql security definer as $$
  select count(*)::int from people where active and level between 1 and 5 $$;
grant execute on function s3_as(text), s3_screens(), s3_len(jsonb), s3_staff() to authenticated;
select location as rbe from org_units where org_id = 'a0000000-0000-0000-0000-000000000001' and id = 'campus_rbe' \gset
select location as lms from org_units where org_id = 'a0000000-0000-0000-0000-000000000001' and id = 'campus_lms' \gset
select _ss_today() as td \gset
create temp table s3_new (screen text);
insert into s3_new values ('Calendar'), ('Drills'), ('Plans'), ('Committee'), ('Audits and findings'), ('People'), ('Equipment'),
  ('Threat teams'), ('Events'), ('Incidents'), ('Evidence'), ('What the rules ask');
grant select on s3_new to authenticated;

select t_ok((select count(*) from app_screens a join s3_new n on n.screen = a.screen where a.stack = 'safety') = 12,
            'Each of the twelve Safety screens from the website''s menu is a phone screen');
select t_ok((select bool_and(area = 'Safety and Security') from app_screens where stack = 'safety'),
            'and each sits in the Safety and Security area with the stack''s first screens');
select t_ok(has_function_privilege('authenticated', 'ss_app_people()', 'execute')
              and not has_function_privilege('anon', 'ss_app_people()', 'execute'),
            'The people list is for signed-in people only');
set role authenticated;

-- ===== Who gets which screen =====
select s3_as('safety_director');
select t_ok(s3_screens() @> (select array_agg(screen) from s3_new), 'The Director of Safety gets all twelve screens');
select s3_as('safety_principal');
select t_ok(s3_screens() @> (select array_agg(screen) from s3_new where screen <> 'People'),
            'A campus principal gets the screens the website''s menu opens to campus leads');
select t_ok(not ('People' = any (s3_screens())), 'but not People, which the menu keeps for the stack''s staff');
select s3_as('supt_safety');
select t_ok(s3_screens() @> (select array_agg(screen) from s3_new), 'The superintendent, who reads every stack, gets them all');
select s3_as('hr_employee');
select t_ok(not (s3_screens() && (select array_agg(screen) from s3_new)), 'A teacher gets none of them');
select s3_as('campus_teacher');
select t_ok(not (s3_screens() && (select array_agg(screen) from s3_new)), 'nor does a campus teacher');

-- ===== Each reader answers on the demo =====
select s3_as('safety_director');
select t_ok(s3_len(ss_calendar(null, null, 'All') -> 'items') > 0, 'Calendar: the duties of the year');
select t_ok(s3_len(ss_drills(:'lms') -> 'drills') > 0 and s3_len(ss_drills(:'lms') -> 'asks') > 0, 'Drills: what is asked, planned and held');
select t_ok(s3_len(ss_exercises(null) -> 'exercises') > 0, 'Drills: the active threat exercise');
select t_ok(s3_len(ss_plans(null) -> 'plans') > 0 and s3_len(ss_site_plans(:'rbe') -> 'plans') > 0, 'Plans: the plans and a campus''s site plan');
select t_ok(s3_len(ss_committee() -> 'seats') > 0 and s3_len(ss_committee() -> 'meetings') > 0, 'Committee: its seats and meetings');
select t_ok(s3_len(ss_audits() -> 'audits') > 0 and s3_len(ss_findings(null, 'All') -> 'findings') > 0, 'Audits and findings');
select t_ok(s3_len(ss_people() -> 'coverage') > 0, 'People: officers at each campus');
select t_ok((select sum(s3_len(c -> 'items')) from jsonb_array_elements(ss_equipment(null) -> 'campuses') c) > 0, 'Equipment: each campus''s items');
select t_ok(s3_len(ss_teams(null) -> 'teams') > 0, 'Threat teams: each campus''s team');
select t_ok(s3_len(ss_events(null, 'All') -> 'events') > 0, 'Events');
select t_ok(s3_len(ss_incidents(null, 'All') -> 'incidents') > 0 and s3_len(ss_incidents(null, 'All') -> 'reunifications') > 0,
            'Incidents: what happened and the reunification');
select t_ok(s3_len(ss_notice_templates() -> 'templates') > 0, 'Incidents: the notice templates');
select t_ok(s3_len(ss_evidence(null, 'Filed') -> 'lines') > 0 and s3_len(ss_report_list() -> 'reports') > 0, 'Evidence: the binder and the reports');
select t_ok(ss_report('Drill log', :'lms', null) -> 'body' is not null, 'Evidence: a report opens');
select t_ok(s3_len(ss_public_sheet(null) -> 'items') > 0, 'Evidence: the public verification sheet');
select t_ok(s3_len(ss_rules() -> 'topics') > 0, 'What the rules ask');

-- ===== Only what the website shows the same person =====
select t_ok(ss_threat_log(:'rbe', 'All') is null, 'The director, named for no campus''s log, gets no process log on the phone either');
select s3_as('safety_principal');
select t_ok(s3_len(ss_threat_log(:'rbe', 'All') -> 'entries') > 0, 'The principal named for Riverbend''s log reads it');
select t_ok(ss_threat_log(:'lms', 'All') is null, 'but not another campus''s');
select t_ok(not exists (select 1 from jsonb_array_elements(ss_threat_log(:'rbe', 'All') -> 'entries') e
                         where e ?| array['student', 'student_name', 'narrative']),
            'and an entry carries no student and no narrative');
select t_ok(ss_committee() is null and ss_audits() is null and ss_people() is null,
            'A principal gets no committee, audits or officers, as on the website');
select t_ok(s3_len(ss_findings(null, 'All') -> 'findings') >= 0 and ss_findings(null, 'All') is not null, 'but sees the findings at the campus');
select s3_as('supt_safety');
select t_ok(ss_threat_log(:'rbe', 'All') ->> 'needs_notice' = 'student',
            'The superintendent first acknowledges the student-record notice, as on the website');
select t_ok(t_allowed(acknowledge_record_notice('student')) and s3_len(ss_threat_log(:'rbe', 'All') -> 'entries') > 0,
            'and then reads the log');

-- ===== The people the pickers offer =====
select s3_as('safety_director');
select t_ok(t_allowed(ss_app_people()) and s3_len(ss_app_people() -> 'people') = s3_staff(),
            'The people list holds the district''s active staff, as the website''s pickers do');
select t_ok(not exists (select 1 from jsonb_array_elements(ss_app_people() -> 'people') p
                         where (select array_agg(k order by k) from jsonb_object_keys(p) k) <> array['id', 'name']),
            'and nothing but each one''s id and name');
select s3_as('safety_principal');
select t_ok(t_allowed(ss_app_people()), 'A principal gets it for the campus''s own forms');
select s3_as('hr_employee');
select t_ok(not t_allowed(ss_app_people()) and ss_app_people() -> 'people' is null, 'A teacher is refused the list');

-- ===== Someone outside Safety =====
select t_ok(ss_calendar(null, null, 'All') is null and ss_drills(:'rbe') is null and ss_plans(null) is null and ss_events(null, 'All') is null
              and ss_incidents(null, 'All') is null and ss_evidence(null, 'Filed') is null and ss_rules() is null and ss_teams(null) is null,
            'A teacher gets nothing from the screens'' readers');

-- ===== A change made on the phone runs the stack's own function =====
select s3_as('safety_principal');
create temp table s3_item as
  select (i ->> 'id')::uuid id from jsonb_array_elements(ss_calendar(:'rbe', null, 'Open') -> 'items') i
   where i ->> 'campus' = :'rbe' and (i ->> 'starts_on')::date <= :'td'::date
   order by i ->> 'requirement' = 'drill.accommodations' desc limit 1;
select t_ok((select count(*) from s3_item) = 1, 'The principal has an open duty at Riverbend to mark done');
select t_ok(t_allowed(ss_complete_item((select id from s3_item), :'td'::date, 'Minutes, binder 2 (sample)')), 'Marking it done runs ss_complete_item');
select t_ok(exists (select 1 from jsonb_array_elements(ss_calendar(:'rbe', null, 'Done') -> 'items') i where (i ->> 'id')::uuid = (select id from s3_item)),
            'and it shows as done');
select s3_as('hr_employee');
select t_ok(not t_allowed(ss_complete_item((select id from s3_item), :'td'::date, 'Minutes, binder 2 (sample)')),
            'A teacher cannot mark a duty done');
reset role;
