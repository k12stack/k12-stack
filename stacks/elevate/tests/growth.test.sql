-- Elevate Stack, phase 5 (0188): professional growth. A need named in feedback or a goal becomes a line in the
-- educator's plan, with resources filed under the same dimension or a priority beside it. Learning is recorded and is
-- never treated as evidence of better practice. Coaches make coaching visits, which stay between coach and teacher
-- unless the district chooses otherwise. The four new import kinds load as if entered by hand.
-- Run: core/tests/run.sh stacks/elevate/tests/growth.test.sql
-- fixture: none
-- Dates are the district's (_elv_today, America/Chicago), so the test's own dates are too, whatever the runner's clock zone.
set timezone = 'America/Chicago';
\set DIR '00000000-0000-0000-0000-0000000000a1'
\set SPC '00000000-0000-0000-0000-0000000000a2'
\set PRN '00000000-0000-0000-0000-0000000000b1'
\set TCH '00000000-0000-0000-0000-0000000000b2'
\set TC2 '00000000-0000-0000-0000-0000000000b3'
\set CCH '00000000-0000-0000-0000-0000000000b5'
\set OUT '00000000-0000-0000-0000-0000000000b6'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'TCH'), (:'TC2'), (:'CCH'), (:'OUT');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dee Marsh', 'Director of Educator Effectiveness', 3, 'dee@district.example'), (:'SPC', :'SPC', 'Sy Boone', 'Appraisal Specialist', 2, 'sy@district.example'),
  (:'PRN', :'PRN', 'Paz Ruiz', 'Principal', 3, 'paz@district.example'), (:'TCH', :'TCH', 'Tia Cole', 'Teacher, grade 4', 1, 'tia@district.example'),
  (:'TC2', :'TC2', 'Ted Shaw', 'Teacher, grade 5', 1, 'ted@district.example'), (:'CCH', :'CCH', 'Cora Bell', 'Instructional Coach', 2, 'cora@district.example'),
  (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('educator_effectiveness', 'Educator Effectiveness', 'department', 'supt', :'DIR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'educator_effectiveness', 'Director'), (:'SPC', 'educator_effectiveness', 'Specialist'),
  (:'PRN', 'campus_t', 'Director'), (:'TCH', 'campus_t', 'Clerk'), (:'TC2', 'campus_t', 'Clerk');
update authority_rules set department = 'educator_effectiveness' where action like 'elevate.%' and role_min is not null;

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;
set role authenticated;

-- ===== set up: T-TESS approved, a cycle, Paz appraises Tia and Ted, one shared formal visit, one agreed goal =====
select pg_temp.as_user(:'SPC');
select elevate_framework_adopt('ttess') ->> 'id' as fw \gset
select elevate_framework_save(:'fw', '{"effective_from":"2016-08-01","policy_reference":"DNA(LOCAL)","board_action":"MIN-2016-06-14 item 9"}') is not null as ok \gset
select elevate_cycle_save(null, jsonb_build_object('name', 'This year', 'starts', current_date - 120, 'ends', current_date + 200)) ->> 'id' as cy \gset
select elevate_appraiser_save(jsonb_build_object('person', :'PRN', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate (synthetic)', 'certified_on', current_date - 400)) is not null as ok \gset
select pg_temp.as_user(:'DIR');
select elevate_framework_approve(:'fw') is not null as ok \gset
select pg_temp.as_user(:'SPC');
select elevate_assign(:'cy', :'TCH', :'PRN', :'fw') ->> 'id' as e1 \gset
select elevate_assign(:'cy', :'TC2', :'PRN', :'fw') ->> 'id' as e2 \gset
select elevate_orientation_record(:'TCH', 'T-TESS', current_date - 20) is not null as ok \gset
select pg_temp.as_user(:'PRN');
select elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() - interval '2 hours',
  'feedback', '{"observed":"Three students explained regrouping with the place value chart.","improve":"Check every table at the midpoint before moving on.","support":"Visit a colleague who uses whiteboards for a midpoint check."}'::jsonb)) ->> 'id' as o1 \gset
select elevate_evidence_add(jsonb_build_object('observation', :'o1', 'body', 'Teacher asked three students to explain regrouping; the rest were not checked.', 'codes', '["2.5"]'::jsonb)) is not null as ok \gset
select elevate_observation_share(:'o1') is not null as ok \gset
select pg_temp.as_user(:'TCH');
select elevate_goal_save(null, jsonb_build_object('evaluation', :'e1', 'kind', 'Professional growth', 'statement', 'Plan a check for understanding into every math lesson.')) ->> 'id' as g1 \gset
select pg_temp.as_user(:'PRN');
select t_ok(t_allowed(elevate_goal_save(:'g1', '{"status":"Agreed"}')), 'Set up: a shared formal visit and an agreed goal');

-- ===== the resource library =====
select pg_temp.as_user(:'OUT');
select t_ok(not t_allowed(elevate_resource_save(null, '{"title":"Something","kind":"Workshop","source":"Me"}')) and (elevate_resources() ->> 'allowed')::boolean
        and elevate_resources() -> 'alignment' = 'null'::jsonb, 'Anyone on staff reads the library; only the office adds to it, and only the office sees the district picture');
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(elevate_resource_save(null, '{"title":"Midpoint checks","kind":"Seminar","source":"District"}'))
        and not t_allowed(elevate_resource_save(null, '{"title":"Midpoint checks","kind":"Workshop"}'))
        and not t_allowed(elevate_resource_save(null, '{"title":"Midpoint checks","kind":"Workshop","source":"District","url":"ftp://x"}'))
        and not t_allowed(elevate_resource_save(null, '{"title":"Midpoint checks","kind":"Workshop","source":"District","published_on":"2026-08-01","review_on":"2026-01-01"}')),
            'A resource says what kind it is and where it comes from; a bad link or a review date before publication is refused');
select elevate_resource_save(null, '{"title":"Checks for understanding that reach every student","kind":"Workshop","source":"District curriculum office","roles":["Teacher"],"licence":"District staff only","accessibility":"Captioned recording"}') ->> 'id' as r1 \gset
select elevate_resource_save(null, '{"title":"Whiteboards at the midpoint","kind":"Observation of a colleague","source":"Test Elementary"}') ->> 'id' as r2 \gset
select elevate_resource_save(null, '{"title":"Small-group reading routines","kind":"Video","source":"Region service center","url":"https://example.org/video"}') ->> 'id' as r3 \gset
select elevate_priority_save(null, '{"name":"Every student shows their thinking","kind":"Instructional priority"}') ->> 'id' as p1 \gset
select t_ok(t_allowed(elevate_resource_link(:'r1', 'T-TESS', '2.5')) and not t_allowed(elevate_resource_link(:'r1', 'T-TESS', '9.9')) and not t_allowed(elevate_resource_link(:'r1', 'Danielson', '2.5'))
        and t_allowed(elevate_resource_link(:'r2', null, null, :'p1')) and t_allowed(elevate_priority_link(:'p1', :'fw', '2.5')),
            'A resource is filed under a real dimension of a district framework, by short name and code, or beside a district priority');
select t_ok((select count(*) = 3 from jsonb_array_elements(elevate_resources() -> 'resources')) and (select count(*) = 1 from jsonb_array_elements(elevate_resources(null, '2.5') -> 'resources'))
        and (select count(*) = 1 from jsonb_array_elements(elevate_resources('reading') -> 'resources')), 'The library searches by words and filters by dimension');
select t_ok(t_allowed(elevate_resource_save(:'r3', '{"status":"Retired"}')), 'A resource is retired, never deleted');
select pg_temp.as_user(:'TCH');
select t_ok((select count(*) = 2 from jsonb_array_elements(elevate_resources() -> 'resources')), 'A retired resource is not offered to staff');

-- ===== the growth plan =====
select pg_temp.as_user(:'OUT');
select t_ok(elevate_plan_item_save(null, jsonb_build_object('employee', :'TCH', 'need', 'Someone else''s idea of what Tia needs.')) ->> 'reason' like 'A growth plan is written by%'
        and not t_allowed(elevate_plan(:'TCH')), 'Someone with no part in Tia''s growth neither writes nor reads her plan');
select pg_temp.as_user(:'TCH');
select t_ok(not t_allowed(elevate_plan_item_save(null, '{"need":"tiny"}')) and not t_allowed(elevate_plan_item_save(null, '{"need":"A dimension the framework does not have.","code":"9.9"}')),
            'A need says what it is, and is filed only under a dimension of the educator''s own framework');
select elevate_plan_item_save(null, jsonb_build_object('observation', :'o1', 'need', 'Check every table at the midpoint before moving on.', 'code', '2.5', 'action', 'Try whiteboards at the midpoint for two weeks.')) ->> 'id' as i1 \gset
select elevate_plan_item_save(null, '{"need":"I want to get better at small-group reading routines.","code":"2.4"}') ->> 'id' as i2 \gset
reset role;
select t_ok((select came_from = 'Feedback on a visit' and observation = :'o1' and code = '2.5' from elv_plan_items where id = :'i1') and (select came_from = 'The educator' from elv_plan_items where id = :'i2')
        and (select count(*) = 1 from elv_plans where employee = :'TCH' and status = 'Active') and exists (select 1 from events where name = 'elevate.growth.need_named' and not payload::text ~* '(rank|level|rating)'),
            'Tia takes a need from the feedback on her visit and adds one of her own; each says where it came from; one plan holds both; the event carries no rating');
set role authenticated;
select pg_temp.as_user(:'PRN');
select elevate_plan_item_save(null, jsonb_build_object('employee', :'TCH', 'goal', :'g1', 'need', 'Plan the check for understanding before the lesson, not during it.', 'code', '1.2')) ->> 'id' as i3 \gset
select t_ok(:'i3' is not null and not t_allowed(elevate_plan_item_save(null, jsonb_build_object('employee', :'TCH', 'observation', '00000000-0000-0000-0000-000000000000', 'need', 'From a visit that does not exist.'))),
            'Her appraiser adds a need from her goal; a need cannot point at a visit that does not exist');
select t_ok(elevate_plan_item_save(:'i1', '{"reflection":"Written by someone else."}') ->> 'reason' like 'Only the educator%' and elevate_plan_item_save(:'i1', '{"need":"Reworded later."}') ->> 'reason' like '%kept as it was written%',
            'Only the educator writes her reflection, and where a need came from is never reworded');
select elevate_plan(:'TCH') as plan \gset
select t_ok((:'plan'::jsonb ->> 'role') = 'appraiser' and (select count(*) = 3 from jsonb_array_elements(:'plan'::jsonb -> 'items'))
        and (select bool_or(s ->> 'title' like 'Checks for understanding%') and bool_or(s ->> 'title' like 'Whiteboards%') from jsonb_array_elements(:'plan'::jsonb -> 'items') i, jsonb_array_elements(i -> 'suggested') s where i ->> 'code' = '2.5')
        and (select count(*) = 0 from jsonb_array_elements(:'plan'::jsonb -> 'items') i, jsonb_array_elements(i -> 'suggested') s where i ->> 'code' = '2.4'),
            'The plan suggests resources filed under the same dimension, and those beside a district priority for it; a retired resource is not suggested');
select pg_temp.as_user(:'TCH');
select t_ok(t_allowed(elevate_plan_item_save(:'i1', jsonb_build_object('resource', :'r2', 'status', 'In progress', 'reflection', 'The whiteboards showed me two tables were lost.')))
        and not t_allowed(elevate_plan_item_save(:'i2', '{"status":"Set aside"}')) and t_allowed(elevate_plan_item_save(:'i2', '{"status":"Set aside","status_note":"Covered by the campus PLC this term."}')),
            'Tia picks a resource, moves the line along and reflects; setting a line aside needs a reason');

-- ===== learning is recorded, and is not evidence of better practice =====
reset role;
create temp table before_counts as select (select count(*) from elv_evidence) ev, (select count(*) from elv_evidence_tags) tags, (select count(*) from elv_ratings) ratings,
  (select status from elv_plan_items where id = :'i1') st, (select status from elv_goals where id = :'g1') gs;
grant select on before_counts to authenticated;
set role authenticated;
select t_ok(not t_allowed(elevate_learning_record(jsonb_build_object('resource', :'r1', 'kind', 'Attended', 'on_date', current_date + 3)))
        and not t_allowed(elevate_learning_record(jsonb_build_object('resource', :'r1', 'kind', 'Enjoyed', 'on_date', current_date)))
        and not t_allowed(elevate_learning_record(jsonb_build_object('employee', :'TC2', 'resource', :'r1', 'kind', 'Attended', 'on_date', current_date))),
            'Learning is attended or completed, not in the future, and an educator records only their own');
select t_ok(t_allowed(elevate_learning_record(jsonb_build_object('resource', :'r1', 'kind', 'Attended', 'on_date', current_date - 1, 'hours', 3, 'plan_item', :'i1'))), 'Tia records the workshop against her plan line');
reset role;
select t_ok((select count(*) from elv_evidence) = (select ev from before_counts) and (select count(*) from elv_evidence_tags) = (select tags from before_counts)
        and (select count(*) from elv_ratings) = (select ratings from before_counts) and (select status from elv_plan_items where id = :'i1') = (select st from before_counts)
        and (select status from elv_goals where id = :'g1') = (select gs from before_counts),
            'Recording learning adds no evidence, files nothing under a dimension, and changes no plan line, goal or rating');
do $$ begin
  begin update elv_learning set hours = 30; raise exception 'a learning record was edited';
  exception when check_violation then null; end;
  begin delete from elv_learning; raise exception 'a learning record was removed';
  exception when check_violation then null; end;
end $$;
select t_ok(not exists (select 1 from information_schema.columns where table_name in ('elv_learning', 'elv_plan_items', 'elv_plans', 'elv_resources') and column_name ~ '(score|improv|effect|impact|growth_level|rating)'),
            'A learning record is never changed, and no table holds a score, an effect or an improvement');
set role authenticated;
select pg_temp.as_user(:'TCH');
select t_ok((elevate_plan() ->> 'says') like '%not evidence that practice changed%' and (elevate_plan() ->> 'hours_this_year')::numeric = 3
        and (select count(*) = 1 from jsonb_array_elements(elevate_plan() -> 'items') i, jsonb_array_elements(i -> 'learning') l where i ->> 'id' = :'i1'),
            'Her plan lists the learning beside the line, and says what a learning record is and is not');
select pg_temp.as_user(:'SPC');
select t_ok(t_allowed(elevate_learning_record(jsonb_build_object('employee', :'TC2', 'title', 'Campus PLC: reading routines', 'kind', 'Attended', 'on_date', current_date - 2))),
            'The office records learning from a sign-in sheet');

-- ===== coaches =====
select t_ok(not t_allowed(elevate_coach_assign(:'CCH', :'CCH', current_date)) and not t_allowed(elevate_coach_assign(:'CCH', :'TCH', current_date, current_date - 5))
        and t_allowed(elevate_coach_assign(:'CCH', :'TCH', current_date - 30, null, 'Midpoint checks in math')) and not t_allowed(elevate_coach_assign(:'CCH', :'TCH', current_date)),
            'The office assigns Cora to coach Tia; no one coaches themselves, and the same assignment is not made twice');
select pg_temp.as_user(:'OUT');
select t_ok(not t_allowed(elevate_coach_assign(:'OUT', :'TC2', current_date)), 'Only the office assigns coaches');
select pg_temp.as_user(:'CCH');
select t_ok(elevate_observation_save(null, jsonb_build_object('employee', :'TC2', 'purpose', 'Formative coaching', 'kind', 'Walkthrough', 'started_at', now() - interval '1 hour')) ->> 'reason' like '%assigned to coach%'
        and elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() - interval '1 hour')) ->> 'reason' like 'Only the assigned appraiser%',
            'A coach visits only the people they coach, and never makes an appraisal visit');
select elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formative coaching', 'kind', 'Coaching conversation', 'started_at', now() - interval '1 hour',
  'feedback', '{"observed":"We looked at two weeks of whiteboard photos together and sorted them by error."}'::jsonb)) ->> 'id' as o2 \gset
select t_ok(t_allowed(elevate_evidence_add(jsonb_build_object('observation', :'o2', 'body', 'Two tables made the same regrouping error on three days out of five.', 'codes', '["2.5"]'::jsonb)))
        and t_allowed(elevate_observation_share(:'o2')) and (select count(*) = 1 from jsonb_array_elements(elevate_observations() -> 'may_visit')),
            'Cora records a coaching conversation, files what she saw under a dimension of Tia''s framework, and shares it');
reset role;
select t_ok((select evaluation is null and framework = :'fw' from elv_observations where id = :'o2'), 'Under the district''s default the coach''s visit is not attached to the appraisal');
set role authenticated;
select pg_temp.as_user(:'PRN');
select t_ok(not t_allowed(elevate_observation(:'o2')) and not exists (select 1 from jsonb_array_elements(elevate_evaluation(:'e1') -> 'visits') v where v ->> 'id' = :'o2')
        and not exists (select 1 from jsonb_array_elements(elevate_evaluation(:'e1') -> 'domains') d, jsonb_array_elements(d -> 'dimensions') m, jsonb_array_elements(m -> 'evidence') x where x ->> 'visit' = :'o2'),
            'Paz, the appraiser and campus leader, sees neither the coach''s visit nor what she saw');
select t_ok(elevate_observation_use(:'o2', 'Trying to count a coach''s visit toward the appraisal.') ->> 'reason' like 'Only the assigned appraiser%', 'A coach''s private visit cannot be marked as appraisal evidence');
select pg_temp.as_user(:'TCH');
select t_ok((elevate_observation(:'o2') ->> 'coach_visit')::boolean and (elevate_observation(:'o2') ->> 'can_plan')::boolean
        and (select count(*) = 1 from jsonb_array_elements(elevate_plan() -> 'coaches')), 'Tia sees the coach''s visit, can take a need from it, and sees who coaches her');
select pg_temp.as_user(:'CCH');
select t_ok((elevate_plan(:'TCH') ->> 'role') = 'coach' and t_allowed(elevate_plan_item_save(null, jsonb_build_object('employee', :'TCH', 'need', 'Sort exit tickets by error before planning small groups.', 'code', '2.5')))
        and not t_allowed(elevate_plan(:'TC2')) and (select count(*) = 1 from jsonb_array_elements(elevate_plan() -> 'people')), 'Cora reads and adds to Tia''s plan, and no one else''s');
select t_ok(elevate_plan_close(:'TCH', 'The coach is closing it.') ->> 'reason' like 'The educator or their appraiser%', 'A coach does not close a plan');
select t_ok(elevate_home() -> 'coach_visits_to_appraiser' = 'false', 'The Overview says a coach''s visits stay between them');
reset role;
update settings set value = '"yes"' where key = 'elevate_coach_visits_to_appraiser';
set role authenticated;
select pg_temp.as_user(:'TCH');
select t_ok(elevate_home() -> 'coach_visits_to_appraiser' = 'true', 'and tells the teacher when the district shares them with the appraiser');
select pg_temp.as_user(:'CCH');
select elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formative coaching', 'kind', 'Walkthrough', 'started_at', now() - interval '20 minutes',
  'feedback', '{"observed":"Whiteboards up at the midpoint; Tia regrouped two tables on the spot."}'::jsonb)) ->> 'id' as o3 \gset
select elevate_observation_share(:'o3') is not null as ok \gset
select pg_temp.as_user(:'PRN');
select t_ok((elevate_observation(:'o3') ->> 'allowed')::boolean and exists (select 1 from jsonb_array_elements(elevate_evaluation(:'e1') -> 'visits') v where v ->> 'id' = :'o3' and not (v ->> 'in_appraisal')::boolean),
            'Where the district chooses to share coaching with the appraiser, Paz reads the coach''s visit, and it is still not appraisal evidence');
select pg_temp.as_user(:'SPC');
select elevate_coaches() as c \gset
select t_ok((select count(*) = 1 from jsonb_array_elements(:'c'::jsonb -> 'coaching')) and (:'c'::jsonb -> 'coaching' -> 0 ->> 'visits')::int = 2 and (:'c'::jsonb ->> 'visits_to_appraiser') = 'yes',
            'The office lists who coaches whom and how many visits were shared');
select t_ok(t_allowed(elevate_coach_end((:'c'::jsonb -> 'coaching' -> 0 ->> 'id')::uuid, current_date - 1)), 'The office ends a coaching assignment');
select pg_temp.as_user(:'CCH');
select t_ok(elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formative coaching', 'kind', 'Walkthrough', 'started_at', now() - interval '5 minutes')) ->> 'reason' like '%assigned to coach%'
        and not t_allowed(elevate_plan(:'TCH')), 'When the coaching ends, so do the coach''s visits and her view of the plan');

-- ===== the district picture of needs and learning =====
select pg_temp.as_user(:'SPC');
select t_ok((select (a ->> 'hidden')::boolean and a -> 'needs' = 'null'::jsonb from jsonb_array_elements(elevate_resources() -> 'alignment') a where a ->> 'code' = '2.5')
        and (select (a ->> 'resources')::int = 1 from jsonb_array_elements(elevate_resources() -> 'alignment') a where a ->> 'code' = '2.5')
        and not (elevate_resources())::text ~ '(Tia Cole|Ted Shaw)', 'The office sees what the library offers by dimension; needs named by fewer people than the smallest group are hidden; no one is named');

-- ===== import =====
select t_ok((import_rows('elevate_cycles', '[{"name":"Next year","starts":"2027-08-01","ends":"2028-06-15","status":"Planned"}]', true) ->> 'errors')::int = 0
        and (import_rows('elevate_resources', '[{"title":"PLC protocol: looking at student work","kind":"PLC protocol","source":"District curriculum office","roles":"Teacher; Instructional Coach","dimensions":"T-TESS:1.2; T-TESS:2.5"}]', true) ->> 'errors')::int = 0
        and (import_rows('elevate_resources', '[{"title":"A link to a dimension that does not exist","kind":"Video","source":"Somewhere","dimensions":"T-TESS:9.9"}]', true) ->> 'errors')::int = 1,
            'Cycles and resources load from a file, and a bad dimension is refused');
reset role;
select t_ok((select roles = array['Teacher', 'Instructional Coach'] and (select count(*) = 2 from elv_resource_links l where l.resource = r.id) from elv_resources r where title like 'PLC protocol%')
        and not exists (select 1 from elv_resources where title like 'A link to a dimension%'), 'The loaded resource keeps its roles and its two dimensions; a refused row loads nothing');
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok((import_rows('elevate_descriptors', '[{"framework":"T-TESS","version":"2016","code":"2.5","level":"3","text":"Text the district pasted from the published rubric."}]', true) ->> 'errors')::int = 1,
            'Descriptors are not loaded into an approved framework: it is sealed');
select elevate_framework_adopt('ttess2-pilot') ->> 'id' as fw2 \gset
select t_ok((import_rows('elevate_descriptors', '[{"framework":"T-TESS 2 pilot","version":"2026-27 pilot","code":"D2.C","level":"3","text":"Level three text pasted by the district."},{"framework":"T-TESS 2 pilot","version":"2026-27 pilot","code":"D2.C","level":"4","text":"Level four text pasted by the district."}]', true) ->> 'errors')::int = 0,
            'Into a draft they load one level per row');
reset role;
select t_ok((select descriptors ? '3' and descriptors ? '4' from elv_framework_items where framework = :'fw2' and code = 'D2.C'), 'and each row adds its level without losing the others');
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok((import_rows('elevate_assignments', '[{"cycle":"This year","employee_email":"paz@district.example","appraiser_email":"paz@district.example","framework":"T-TESS","version":"2016"}]', true) ->> 'errors')::int = 1
        and (import_rows('elevate_assignments', '[{"cycle":"This year","employee_email":"cora@district.example","appraiser_email":"paz@district.example","framework":"T-TESS","version":"2016"}]', true) ->> 'errors')::int = 0,
            'Assignments load from a file with the same checks: no one appraises themselves');
