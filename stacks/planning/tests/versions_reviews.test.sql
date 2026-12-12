-- Planning and Funding Stack, phase 3 (0215): a new version of an approved plan, copy-forward, review windows and
-- reviews, overdue work shown to the lead, and bulk loading.
-- Run: core/tests/run.sh stacks/planning/tests/versions_reviews.test.sql
\set DIR '00000000-0000-0000-0000-0000000000f1'
\set SPC '00000000-0000-0000-0000-0000000000f2'
\set PRN '00000000-0000-0000-0000-0000000000f3'
\set TCH '00000000-0000-0000-0000-0000000000f4'
\set RAY '00000000-0000-0000-0000-000000000014'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'TCH');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dora Quill', 'Director of Planning and Accountability', 3, 'dora@district.example'),
  (:'SPC', :'SPC', 'Sol Pace', 'Planning Specialist', 2, 'sol@district.example'),
  (:'PRN', :'PRN', 'Pat Rivers', 'Principal', 2, 'pat@district.example'),
  (:'TCH', :'TCH', 'Tam Cho', 'Teacher', 1, 'tam@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values
  ('improvement_planning', 'Planning and Accountability', 'department', 'cfo', :'DIR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'improvement_planning', 'Director'), (:'SPC', 'improvement_planning', 'Specialist');
update authority_rules set department = 'improvement_planning' where action like 'planning.%' and role_min is not null;
update settings set value = '"America/Chicago"' where key = 'district_timezone';
select (now() at time zone 'America/Chicago')::date as today \gset

-- a district plan, approved, with work under it
set role authenticated;
select set_config('request.jwt.claim.sub', :'SPC', false);
select pf_create_plan('District', null, '2026-27') ->> 'id' as d1 \gset
select pf_save_need(:'d1', null, '{"category":"Student achievement","statement":"Grade 3 reading is below the state average","data_source":"State assessment results"}') \g /dev/null
select pf_save_goal(:'d1', null, '{"title":"Every student reads on grade level","required_for_campuses":true}') ->> 'id' as g1 \gset
select pf_save_objective(:'g1', null, jsonb_build_object('statement', 'Raise grade 3 reading from 58 to 70 percent', 'measure', 'State reading assessment', 'population', 'Grade 3', 'unit', '%',
  'baseline', 58, 'target', 70, 'starts_on', :'today'::date - 100, 'due_on', :'today'::date + 100, 'owner', :'SPC')) ->> 'id' as o1 \gset
select pf_save_strategy(:'o1', null, jsonb_build_object('description', 'Daily small-group reading intervention', 'owner', :'TCH')) ->> 'id' as s1 \gset
select pf_save_funding(:'s1', 'General Fund', 85000, 2027, 'INST') \g /dev/null
select t_ok(not t_allowed(pf_revise_plan(:'d1')), 'A draft gets no new version: it can still be edited');
select pf_submit_plan(:'d1') \g /dev/null
select set_config('request.jwt.claim.sub', :'DIR', false);
select pf_decide_plan(:'d1', true) ->> 'sha256' as seal1 \gset
select set_config('request.jwt.claim.sub', :'TCH', false);
select pf_save_action(:'s1', null, 'Schedule the blocks', :'TCH', :'today'::date - 10) ->> 'id' as a1 \gset
select pf_set_strategy_status(:'s1', 'Under way') \g /dev/null
select set_config('request.jwt.claim.sub', :'SPC', false);
select pf_record_measurement(:'o1', :'today'::date - 5, 63) \g /dev/null

-- a campus plan that supports the district goal
select set_config('request.jwt.claim.sub', :'PRN', false);
select pf_create_plan('Campus', 'campus_t', '2026-27') ->> 'id' as c1 \gset
select pf_save_need(:'c1', null, '{"category":"Student achievement","statement":"Grade 3 reading at Meets is 52 percent","data_source":"State assessment results"}') \g /dev/null
select pf_save_goal(:'c1', null, jsonb_build_object('title', 'Campus readers', 'supports', :'g1')) ->> 'id' as cg \gset
select pf_save_objective(:'cg', null, jsonb_build_object('statement', 'Raise grade 3 reading from 52 to 64 percent', 'measure', 'State reading assessment', 'population', 'Grade 3', 'unit', '%',
  'baseline', 52, 'target', 64, 'starts_on', :'today'::date - 100, 'due_on', :'today'::date + 100, 'owner', :'PRN')) ->> 'id' as co \gset
select pf_save_strategy(:'co', null, jsonb_build_object('description', 'A daily intervention block in grades 1 to 3', 'owner', :'TCH')) \g /dev/null

-- a new version
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(pf_revise_plan(:'d1')), 'Someone who neither leads nor owns a plan cannot start a new version of it');
select set_config('request.jwt.claim.sub', :'SPC', false);
select pf_revise_plan(:'d1') as rv \gset
select t_ok(t_allowed(:'rv'::jsonb) and (:'rv'::jsonb ->> 'version')::int = 2, 'Planning and Accountability starts version 2 of the approved plan');
select (:'rv'::jsonb) ->> 'id' as d2 \gset
select t_ok(not t_allowed(pf_revise_plan(:'d1')), 'Only one new version is drafted at a time');
select t_ok((pf_plan(:'d2') ->> 'status') = 'Draft' and (pf_plan(:'d2') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'strategies' -> 0 ->> 'planned')::numeric = 85000
            and jsonb_array_length(pf_plan(:'d2') -> 'needs') = 1, 'The new version is a draft copy: needs, goals, objectives, strategies and planned funding');
select t_ok((pf_plan(:'d1') ->> 'status') = 'Approved' and (pf_plan(:'d1') ->> 'can_edit') = 'false', 'The approved version stays in force and sealed while the new one is drafted');
select t_ok((pf_overview() ->> 'planned')::numeric = 170000, 'While both exist, the draft and the plan in force are both listed (the draft is not yet the plan)');
select (pf_plan(:'d2') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'strategies' -> 0 ->> 'id') as s2 \gset
select (pf_plan(:'d2') -> 'goals' -> 0 -> 'objectives' -> 0 ->> 'id') as o2 \gset
select t_ok(t_allowed(pf_save_funding(:'s2', 'Title I, Part A', 25000, 2027)), 'The draft version is edited: a second funding source is added');
select t_ok(jsonb_array_length(pf_plan(:'d2') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'measurements') = 0, 'Until it is approved, the work stays with the plan in force');
select pf_submit_plan(:'d2') \g /dev/null
select set_config('request.jwt.claim.sub', :'DIR', false);
select pf_decide_plan(:'d2', true) as ap2 \gset
select t_ok(t_allowed(:'ap2'::jsonb) and (:'ap2'::jsonb ->> 'supersedes') = :'d1' and (:'ap2'::jsonb ->> 'sha256') <> :'seal1', 'Approving version 2 seals it with its own fingerprint and names the version it replaces');
select t_ok((pf_plan(:'d1') ->> 'status') = 'Superseded' and (pf_plan(:'d1') ->> 'sha256') = :'seal1', 'Version 1 is superseded and keeps its fingerprint');
select t_ok(jsonb_array_length(pf_plan(:'d2') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'measurements') = 1
            and jsonb_array_length(pf_plan(:'d2') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'strategies' -> 0 -> 'actions') = 1
            and (pf_plan(:'d2') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'strategies' -> 0 ->> 'status') = 'Under way',
            'The work moved with the plan: the measurement, the action step and the strategy''s status');
select t_ok(jsonb_array_length(pf_plan(:'d1') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'measurements') = 0, 'and is not counted twice');
select t_ok((pf_overview() ->> 'planned')::numeric = 110000 and (pf_overview() -> 'by_status' ->> 'Superseded') is null, 'Totals count the plan in force, never the version it replaced');
select t_ok(jsonb_array_length(pf_plan_more(:'d2') -> 'versions') = 2 and (pf_plan_more(:'d2') ->> 'can_revise') = 'true' and (pf_plan_more(:'d1') ->> 'can_revise') = 'false', 'A plan lists its versions; only the one in force can be revised');
select t_ok(not t_allowed(pf_revise_plan(:'d1')), 'A superseded version gets no new version');
reset role;
do $$
begin
  begin
    update pf_plans set title = 'Changed' where status = 'Superseded';
    raise exception 'FAIL - a superseded plan changed';
  exception when check_violation then raise notice 'ok - The database refuses any change to a superseded plan';
  end;
  begin
    update pf_plans set status = 'Draft' where status = 'Approved' and kind = 'District';
    raise exception 'FAIL - an approved plan went back to draft';
  exception when check_violation then raise notice 'ok - and refuses to turn an approved plan back into a draft';
  end;
end $$;
set role authenticated;

-- the campus goal still supports the district goal after the district plan changed version
select set_config('request.jwt.claim.sub', :'PRN', false);
select t_ok(t_allowed(pf_submit_plan(:'c1')), 'A campus goal still counts under the district''s required goal after the district plan is revised');
select t_ok((select count(*) from jsonb_array_elements(pf_plan(:'c1') -> 'district_goals')) = 1, 'A campus is offered the goals of the district plan in force, once');

-- copy forward
select set_config('request.jwt.claim.sub', :'SPC', false);
select t_ok(not t_allowed(pf_copy_plan_forward(:'d1')), 'A superseded version is not copied forward');
select pf_copy_plan_forward(:'d2') as cf \gset
select t_ok(t_allowed(:'cf'::jsonb) and (:'cf'::jsonb ->> 'school_year') = '2027-28', 'The plan in force is copied forward to 2027-28 as a draft');
select (:'cf'::jsonb) ->> 'id' as d3 \gset
select t_ok((pf_plan(:'d3') ->> 'status') = 'Draft' and (pf_plan(:'d3') ->> 'version')::int = 1 and (pf_plan(:'d3') ->> 'title') like '%2027-28'
            and (pf_plan(:'d3') -> 'goals' -> 0 -> 'objectives' -> 0 ->> 'due_on')::date = (:'today'::date + 100 + interval '1 year')::date
            and (pf_plan(:'d3') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'strategies' -> 0 -> 'funding' -> 0 ->> 'fiscal_year')::int = 2028
            and (pf_plan(:'d3') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'strategies' -> 0 ->> 'status') = 'Not started'
            and jsonb_array_length(pf_plan(:'d3') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'measurements') = 0,
            'Dates and fiscal years move a year, strategies start over, and last year''s measurements stay with last year');
select t_ok(not t_allowed(pf_copy_plan_forward(:'d2')), 'A plan is copied forward once');
select t_ok((pf_plan(:'d2') ->> 'status') = 'Approved' and jsonb_array_length(pf_plan(:'d2') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'measurements') = 1, 'This year''s plan is untouched');

-- review windows and reviews
select t_ok(not t_allowed(pf_save_review_window(null, '2026-27', 'Fall formative review', 'Formative', :'today'::date - 5, :'today'::date + 10)), 'A Specialist cannot set a review window');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(not t_allowed(pf_save_review_window(null, '2026-27', 'Fall formative review', 'Formative', :'today'::date + 10, :'today'::date)), 'A window is due on or after the day it opens');
select pf_save_review_window(null, '2026-27', 'Fall formative review', 'Formative', :'today'::date - 5, :'today'::date + 10) ->> 'id' as w1 \gset
select pf_save_review_window(null, '2026-27', 'Summative review', 'Summative', :'today'::date + 150, :'today'::date + 170) ->> 'id' as w2 \gset
select t_ok(:'w1' is not null and :'w2' is not null, 'The Director sets a formative and a summative window');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(pf_save_review(:'o2', :'w1', '{"implementation":"Under way"}')), 'Someone who does not own the objective cannot write its review');
select set_config('request.jwt.claim.sub', :'SPC', false);
select t_ok(not t_allowed(pf_save_review(:'o2', :'w2', '{"implementation":"Under way"}')), 'A review is not written before its window opens');
select t_ok(t_allowed(pf_save_review(:'o2', :'w1', '{"implementation":"Under way","obstacles":"Two vacancies"}')), 'The owner saves a draft review');
select t_ok(not t_allowed(pf_save_review(:'o2', :'w1', '{"implementation":"Under way"}', true)), 'A review is not filed without the evidence it rests on');
select t_ok(t_allowed(pf_save_review(:'o2', :'w1', '{"implementation":"Under way","evidence":"Middle-of-year benchmark report","obstacles":"Two vacancies","corrective":"Reassign an interventionist"}', true)), 'The owner files the review');
select t_ok(not t_allowed(pf_save_review(:'o2', :'w1', '{"implementation":"Done","evidence":"Changed my mind"}', true)), 'A filed review is not edited');
select t_ok((select (r ->> 'actual')::numeric = 63 and (r ->> 'expected')::numeric between 63.5 and 64.5 and r ->> 'status' = 'Filed'
               from jsonb_array_elements(pf_reviews_overview() -> 'reviews') r where r ->> 'objective' = :'o2' and r ->> 'window' = :'w1'),
            'The filed review carries the latest measurement on file (63) and where a straight line would be (about 64)');
select t_ok((select (w ->> 'filed')::int = 1 and (w ->> 'objectives')::int = 1 from jsonb_array_elements(pf_reviews_overview() -> 'windows') w where w ->> 'id' = :'w1'), 'The window counts reviews filed against objectives in approved plans');
select t_ok(jsonb_array_length(pf_plan_more(:'d2') -> 'reviews') = 1, 'The plan shows its filed reviews');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(not t_allowed(pf_save_review_window(:'w1', '2026-27', 'Fall formative review', 'Summative', :'today'::date - 5, :'today'::date + 10))
            and t_allowed(pf_save_review_window(:'w1', '2026-27', 'Fall formative review', 'Formative', :'today'::date - 5, :'today'::date + 20)),
            'Once a review is filed the window''s kind is fixed; its dates can still move');

-- overdue work reaches the lead
select t_ok((select count(*) from jsonb_array_elements(pf_reviews_overview() -> 'overdue')) = 1, 'An action step ten days late is shown to the office');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((select count(*) from jsonb_array_elements(pf_reviews_overview() -> 'overdue')) = 0, 'and not to staff who lead nothing');

-- the App and bulk loading
reset role;
select t_ok(exists (select 1 from events where name = 'planning.plan.revision_started') and exists (select 1 from events where name = 'planning.review.filed')
            and exists (select 1 from events where name = 'planning.plan.approved' and payload ->> 'supersedes' is not null), 'Starting a version, approving it over the old one and filing a review are announced');
set role authenticated;
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok((import_rows('planning_priorities', '[{"name":"Early literacy","description":"Every child reads on grade level","order":"1"},{"name":"Every day counts"}]', true) ->> 'errors')::int = 0
            and (import_rows('planning_review_windows', '[{"school_year":"2027-28","name":"Fall formative review","kind":"Formative","opens_on":"2027-11-01","due_on":"2027-11-19"}]', true) ->> 'errors')::int = 0,
            'Priorities and review windows are bulk-loaded');
select t_ok((import_rows('planning_review_windows', '[{"school_year":"2027-28","name":"Bad","kind":"Yearly","opens_on":"2027-11-01","due_on":"2027-11-19"}]', true) ->> 'errors')::int = 1, 'and a bad row is refused with its reason');
select t_ok(jsonb_array_length(pf_priorities_overview() -> 'priorities') = 2 and (select count(*) from jsonb_array_elements(pf_reviews_overview() -> 'windows')) = 3, 'What was loaded is on the screens');
