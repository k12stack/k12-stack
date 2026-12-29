-- Planning and Funding Stack, phase 2 (0214): plans, needs, goals, objectives, strategies, action steps, planned
-- funding, measurements, submit and approve, the seal, and what the law asks.
-- Run: core/tests/run.sh stacks/planning/tests/core.test.sql
\set DIR '00000000-0000-0000-0000-0000000000f1'
\set SPC '00000000-0000-0000-0000-0000000000f2'
\set PRN '00000000-0000-0000-0000-0000000000f3'
\set TCH '00000000-0000-0000-0000-0000000000f4'
\set PR2 '00000000-0000-0000-0000-0000000000f5'
\set RAY '00000000-0000-0000-0000-000000000014'
\set CFO '00000000-0000-0000-0000-000000000003'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'TCH'), (:'PR2');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dora Quill', 'Director of Planning and Accountability', 3, 'dora@district.example'),
  (:'SPC', :'SPC', 'Sol Pace', 'Planning Specialist', 2, 'sol@district.example'),
  (:'PRN', :'PRN', 'Pat Rivers', 'Principal', 2, 'pat@district.example'),
  (:'TCH', :'TCH', 'Tam Cho', 'Teacher', 1, 'tam@district.example'),
  (:'PR2', :'PR2', 'Quinn Other', 'Principal', 2, 'quinn@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values
  ('improvement_planning', 'Planning and Accountability', 'department', 'cfo', :'DIR'),
  ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN'),
  ('campus_u', 'Other Elementary', 'campus', 'supt', :'PR2');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'improvement_planning', 'Director'), (:'SPC', 'improvement_planning', 'Specialist');
update authority_rules set department = 'improvement_planning' where action like 'planning.%' and role_min is not null;
update settings set value = '"America/Chicago"' where key = 'district_timezone';
-- "today" is the district's day, taken once, so the file passes at any hour (the database's own date runs ahead in the evening)
select (now() at time zone 'America/Chicago')::date as today \gset

select t_ok((select status from stack_catalog where app_id = 'planning_funding') = 'live', 'The Planning and Funding Stack is live in the catalog');
select t_ok((select count(*) from pf_requirements where applies_to = 'District') = 10 and (select count(*) from pf_requirements where applies_to = 'Campus') = 10
            and not exists (select 1 from pf_sources where read_on is null),
            'What the law asks is loaded: ten items of 11.252(a), ten of 11.253(d), each from a source with the day it was read');

set role authenticated;
-- priorities: the office keeps them
select set_config('request.jwt.claim.sub', :'SPC', false);
select t_ok(not t_allowed(pf_save_priority(null, 'Early literacy')), 'A Specialist cannot set a district priority');
select set_config('request.jwt.claim.sub', :'DIR', false);
select pf_save_priority(null, 'Early literacy', 'Every child reading on grade level by grade 3') as pr \gset
select t_ok(t_allowed(:'pr'::jsonb), 'The Director sets a district priority');
select t_ok(not t_allowed(pf_save_priority(null, 'early LITERACY')), 'The same priority is not entered twice');

-- the district plan
select set_config('request.jwt.claim.sub', :'PRN', false);
select t_ok(not t_allowed(pf_create_plan('District', null, '2026-27')), 'A principal cannot start the district plan');
select t_ok(not t_allowed(pf_create_plan('Campus', 'campus_u', '2026-27')), 'A principal cannot start another campus''s plan');
select set_config('request.jwt.claim.sub', :'SPC', false);
select t_ok(not t_allowed(pf_create_plan('District', null, '2026')), 'The school year is written like 2026-27');
select pf_create_plan('District', null, '2026-27') ->> 'id' as dplan \gset
select t_ok(:'dplan' is not null, 'Planning and Accountability starts the district plan');
select t_ok(not t_allowed(pf_create_plan('District', null, '2026-27')), 'A second draft for the same year is refused');
select t_ok(not t_allowed(pf_submit_plan(:'dplan')) and jsonb_array_length(pf_plan(:'dplan') -> 'gaps') >= 2, 'An empty plan is not submitted, and the screen lists what is missing');
select t_ok(not t_allowed(pf_save_need(:'dplan', null, '{"category":"Student achievement","statement":"Grade 3 reading is below the state average"}')), 'A finding with no data source is not kept');
select t_ok(t_allowed(pf_save_need(:'dplan', null, '{"category":"Student achievement","statement":"Grade 3 reading is below the state average","data_source":"State assessment results, spring 2026","priority":true,"addresses":["TEC-11.252-a-1"]}')),
            'A finding is kept with its source and what it addresses');
select t_ok(not t_allowed(pf_save_need(:'dplan', null, '{"category":"Attendance","statement":"Attendance fell in grade 9 this year","data_source":"Attendance report","addresses":["TEC-11.253-d-1"]}')),
            'A campus item cannot be claimed on a district plan');
select pf_save_goal(:'dplan', null, jsonb_build_object('title', 'Every student reads on grade level', 'required_for_campuses', true, 'priority', :'pr'::jsonb ->> 'id')) ->> 'id' as dgoal \gset
select pf_save_objective(:'dgoal', null, '{"statement":"Raise grade 3 reading at Meets or above"}') as o1 \gset
select t_ok(t_allowed(:'o1'::jsonb) and jsonb_array_length(:'o1'::jsonb -> 'still_needs') >= 5, 'An objective is saved and says what it still needs to be measurable');
select (:'o1'::jsonb) ->> 'id' as dobj \gset
select t_ok(not t_allowed(pf_record_measurement(:'dobj', :'today'::date, 60)), 'A measurement is refused until the objective is measurable');
select t_ok(jsonb_array_length(pf_save_objective(null, :'dobj', jsonb_build_object('statement', 'Raise grade 3 reading at Meets or above from 58% to 70%', 'measure', 'State reading assessment', 'population', 'All grade 3 students',
     'unit', '%', 'baseline', 58, 'target', 70, 'starts_on', :'today'::date - 100, 'due_on', :'today'::date + 100, 'owner', :'SPC', 'addresses', array['TEC-11.252-a-2'])) -> 'still_needs') = 0,
     'With a baseline, target, measure, population, date and owner it is measurable');
select t_ok(not t_allowed(pf_submit_plan(:'dplan')), 'A plan with an objective and no strategy is not submitted');
select pf_save_strategy(:'dobj', null, jsonb_build_object('description', 'Daily small-group reading intervention in kindergarten to grade 3', 'owner', :'TCH', 'monitoring', 'Every six weeks', 'formative', 'Benchmark results', 'addresses', array['TEC-11.252-a-3', 'TEC-11.252-a-6'])) ->> 'id' as dstr \gset
select t_ok(:'dstr' is not null, 'A strategy is saved with a responsible person');
select t_ok(not t_allowed(pf_save_funding(:'dstr', 'General Fund', 0, 2027)) and not t_allowed(pf_save_funding(:'dstr', 'General Fund', 85000, 2027, 'NOPE')),
            'Planned funding needs an amount above zero and, when given, an account code the district has');
select t_ok(t_allowed(pf_save_funding(:'dstr', 'General Fund', 85000, 2027, 'INST')) and t_allowed(pf_save_funding(:'dstr', 'Title I, Part A', 25000, 2027, 'T1'))
            and t_allowed(pf_save_funding(:'dstr', 'Title II, Part A', 10000, 2027)), 'One strategy takes planned funding from three sources');
-- The grant is picked from the list on Grants (0783)
reset role;
insert into fp_grants (name, program, school_year, grant_ref) select 'Title II, Part A', 'Title II, Part A', school_year, null from pf_plans where id = :'dplan';
set role authenticated;
select t_ok((select pf_plan(:'dplan') -> 'grants' -> 0 ->> 'value') = 'Title II, Part A' and jsonb_array_length(pf_plan(:'dplan') -> 'grants') = 1, 'A plan offers the grants on the Grants screen to pick from');
select t_ok((select jsonb_path_exists(_x, '$.** ? (@.name == "p_grant_ref" || @.key == "p_grant_ref")') from (select planning_app_screen('Plans', jsonb_build_object('plan', :'dplan')) _x) y), 'and so does the phone');
select t_ok((pf_plan(:'dplan') -> 'goals' -> 0 -> 'objectives' -> 0 -> 'strategies' -> 0 ->> 'planned')::numeric = 120000, 'and the plan totals them: 120,000');
select t_ok(t_allowed(pf_submit_plan(:'dplan')), 'A complete plan is submitted');
select t_ok((pf_plan(:'dplan') ->> 'status') = 'Submitted', 'and shows as submitted');
select t_ok(not t_allowed(pf_decide_plan(:'dplan', true)), 'No one approves a plan they submitted');
select t_ok(not t_allowed(pf_save_goal(:'dplan', null, '{"title":"Another goal"}')), 'A submitted plan is not edited');
select set_config('request.jwt.claim.sub', :'PRN', false);
select t_ok(not t_allowed(pf_decide_plan(:'dplan', true)) and pf_plan(:'dplan') is null, 'A principal can neither approve the district draft nor read it');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(not t_allowed(pf_decide_plan(:'dplan', false, '')), 'Returning a plan needs a reason');
select t_ok(t_allowed(pf_decide_plan(:'dplan', false, 'Add the dropout strategy.')), 'The Director returns it with a reason');
select t_ok((pf_plan(:'dplan') ->> 'status') = 'Returned' and (pf_plan(:'dplan') ->> 'return_reason') like 'Add the dropout%', 'and the plan carries the reason');
select set_config('request.jwt.claim.sub', :'SPC', false);
select t_ok(t_allowed(pf_submit_plan(:'dplan')), 'A returned plan is submitted again');
select set_config('request.jwt.claim.sub', :'DIR', false);
select pf_decide_plan(:'dplan', true) as ap \gset
select t_ok(t_allowed(:'ap'::jsonb) and length(:'ap'::jsonb ->> 'sha256') = 64, 'The Director approves it and the plan is sealed with a fingerprint');
select t_ok(t_allowed(pf_record_board_action(:'dplan', 'Performance objectives approved 7-0', :'today'::date)), 'The board''s action is recorded on the plan');

-- sealed
select set_config('request.jwt.claim.sub', :'SPC', false);
reset role;
do $$
begin
  begin
    update pf_goals set title = 'Changed' where plan = (select id from pf_plans where kind = 'District');
    raise exception 'FAIL - the seal did not hold';
  exception when check_violation then raise notice 'ok - The database refuses an edit to an approved plan, whoever asks';
  end;
  begin
    delete from pf_funding where strategy in (select id from pf_strategies);
    raise exception 'FAIL - the seal did not hold for funding';
  exception when check_violation then raise notice 'ok - and refuses to remove its planned funding';
  end;
end $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'SPC', false);
select t_ok(not t_allowed(pf_save_goal(:'dplan', null, '{"title":"Late goal"}')) and not t_allowed(pf_save_funding(:'dstr', 'Local', 5, 2027)), 'The server functions refuse too, with the reason');

-- doing the work carries on after approval
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(pf_plan(:'dplan') ->> 'status' = 'Approved', 'Any staff member can read an approved plan');
select pf_save_action(:'dstr', null, 'Schedule the intervention blocks', :'TCH', :'today'::date + 14) ->> 'id' as act1 \gset
select t_ok(:'act1' is not null and t_allowed(pf_complete_action(:'act1', 'Done for all four grades')), 'The responsible person adds an action step and marks it done');
select t_ok(not t_allowed(pf_record_measurement(:'dobj', :'today'::date, 62)), 'Someone who does not own the objective cannot record its measurement');
select set_config('request.jwt.claim.sub', :'SPC', false);
select t_ok(not t_allowed(pf_record_measurement(:'dobj', :'today'::date + 1, 62)), 'A measurement is not dated in the future');
select pf_record_measurement(:'dobj', :'today'::date, 64) as m1 \gset
select t_ok(t_allowed(:'m1'::jsonb) and (:'m1'::jsonb -> 'standing' ->> 'label') = 'On track' and (:'m1'::jsonb -> 'standing' ->> 'progress')::numeric = 0.5,
            'The owner records 64 against 58 to 70: halfway, halfway through the time, on track');
select t_ok(t_allowed(pf_set_strategy_status(:'dstr', 'Under way')), 'A strategy''s status moves after approval');

-- the campus plan
select set_config('request.jwt.claim.sub', :'PRN', false);
select pf_create_plan('Campus', 'campus_t', '2026-27') ->> 'id' as cplan \gset
select t_ok(:'cplan' is not null and (pf_plan(:'cplan') ->> 'owner') = :'PRN', 'A principal starts the plan for the campus they lead and owns it');
select t_ok(jsonb_array_length(pf_plan(:'cplan') -> 'requirements') = 10 and (pf_plan(:'cplan') -> 'requirements' -> 0 ->> 'cite') = '11.253(d)(1)', 'A campus plan shows the ten items of 11.253(d)');
select t_ok(t_allowed(pf_save_need(:'cplan', null, '{"category":"Student achievement","statement":"Grade 3 reading at Meets is 52 percent","data_source":"State assessment results, spring 2026","addresses":["TEC-11.253-d-1"]}')), 'The principal records a finding');
select pf_save_goal(:'cplan', null, '{"title":"Campus attendance"}') ->> 'id' as cg0 \gset
select pf_save_objective(:'cg0', null, jsonb_build_object('statement', 'Raise attendance from 93 to 95 percent', 'measure', 'Attendance rate', 'population', 'All students', 'unit', '%', 'baseline', 93, 'target', 95, 'due_on', :'today'::date + 150, 'owner', :'PRN')) ->> 'id' as cobj0 \gset
select t_ok(t_allowed(pf_save_strategy(:'cobj0', null, jsonb_build_object('description', 'Call home on the second absence', 'owner', :'TCH'))), 'The principal adds a goal, an objective and a strategy');
select t_ok(not t_allowed(pf_submit_plan(:'cplan')) and (pf_submit_plan(:'cplan') ->> 'reason') like '%required for every campus%', 'A campus plan is not submitted without a goal under the district goal marked required');
select t_ok(t_allowed(pf_save_goal(:'cplan', null, jsonb_build_object('title', 'Grade 3 reading', 'supports', :'dgoal'))), 'The campus adds a goal that supports the district goal');
select set_config('request.jwt.claim.sub', :'PR2', false);
select t_ok(pf_plan(:'cplan') is null and not t_allowed(pf_save_goal(:'cplan', null, '{"title":"Not mine"}')), 'Another principal can neither read nor edit this campus''s draft');
select t_ok(jsonb_array_length(pf_plan_list() -> 'plans') = 1 and jsonb_array_length(pf_plan_list() -> 'units') = 1, 'and sees only the approved district plan and their own campus to plan for');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(pf_plan(:'cplan') is not null and (pf_funding_overview() ->> 'planned')::numeric = 120000 and jsonb_array_length(pf_funding_overview() -> 'by_source') = 3,
            'A chief reads every plan and the planned funding by source');
select t_ok(jsonb_array_length(pf_funding_overview() -> 'unfunded') = 1, 'and the strategies with no funding assigned');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(pf_plan(:'cplan') is null and (pf_overview() ->> 'planned')::numeric = 120000, 'Other staff see approved plans only');

-- every read answers for the office, and the App hears about work
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(pf_overview() ->> 'allowed' = 'true' and (pf_overview() -> 'by_status' ->> 'Approved')::int = 1 and pf_progress_overview() is not null and pf_requirements_overview() is not null
            and (pf_priorities_overview() -> 'priorities' -> 0 ->> 'planned')::numeric = 120000, 'Each screen''s read answers, and a priority shows the money planned under it');
select t_ok((select count(*) from (select (jsonb_array_elements(pf_requirements_overview() -> 'requirements') ->> 'plans_addressing')::int n) x where n > 0) >= 4,
            'What the law asks shows which items a plan has pointed at');
reset role;
select t_ok(exists (select 1 from events where name = 'planning.plan.approved') and exists (select 1 from events where name = 'planning.plan.submitted')
            and exists (select 1 from events where name = 'planning.strategy.assigned') and exists (select 1 from events where name = 'planning.objective.measured'),
            'Submitting, approving, assigning and measuring are announced as events');
select t_ok(exists (select 1 from audit_log where action like 'planning.%' and outcome = 'Denied'), 'Refusals are logged');
select t_ok(exists (select 1 from notifications where person = :'TCH' and topic = 'planning.assigned'), 'The person assigned a strategy is told');
select t_ok(not has_table_privilege('authenticated', 'pf_plans', 'select') and not has_table_privilege('authenticated', 'pf_funding', 'select'), 'Staff have no direct read on planning tables');
