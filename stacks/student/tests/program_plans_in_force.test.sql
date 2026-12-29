-- fixture: none
-- 0784: a plan is in force only while its case is active, a reevaluation leaves it in force, and repeating clocks run.
\i stacks/student/tests/sis_fixture.sql
insert into person_capabilities (person_id, capability, effect, reason) values (:'CNS', 'sis.programs.manage', 'grant', 'Case manager for Riverbend');
insert into program_deadline_rules (program, from_kind, to_kind, days, day_kind, label) values
  ('section_504', 'annual_review', 'annual_review', 365, 'calendar', 'Yearly review'), ('section_504', 'reevaluation', 'reevaluation', 1095, 'calendar', 'Three-year reevaluation'),
  ('section_504', 'plan_final', 'annual_review', 365, 'calendar', 'First review'), ('section_504', 'consent_requested', 'consent_received', 10, 'calendar', 'Consent answer');
insert into program_cases (student, program, status, case_manager) values (:'AVA', 'section_504', 'Plan', :'CNS') returning id as cs \gset
create function lines() returns int language sql as $$ select jsonb_array_length(my_accommodations() -> 'students') $$;

set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select save_plan(:'cs', jsonb_build_object('starts_on', current_date - 5, 'ends_on', current_date + 360, 'meeting_date', current_date - 5)) ->> 'plan' as plan \gset
select t_ok(t_allowed(add_plan_item(:'plan', 'accommodation', jsonb_build_object('text', 'Large print')))
  and t_allowed(add_plan_item(:'plan', 'goal', jsonb_build_object('goal', 'Read for twenty minutes.')))
  and t_allowed(add_plan_item(:'plan', 'service', jsonb_build_object('service', 'Vision support', 'location', 'Resource room')))
  and t_allowed(add_plan_item(:'plan', 'signature', jsonb_build_object('name', 'Maria Sample', 'role', 'Parent', 'agreed', false)))
  and t_allowed(add_plan_item(:'plan', 'signature', jsonb_build_object('name', 'Cora Counselor', 'role', 'Case manager', 'agreed', true)))
  and t_allowed(finalize_plan(:'plan')), 'A plan is made final');
select t_ok((select count(*) from jsonb_array_elements(program_case_detail(:'cs') #> '{plans,0,signatures}') s where s ->> 'agreed' = 'false' and s ->> 'role' = 'Parent') = 1
  and program_case_detail(:'cs') #>> '{plans,0,services,0,location}' = 'Resource room', 'A parent''s disagreement and where a service is given are on the plan');

-- Two notes on one day: the later one shows.
select program_case_detail(:'cs') #>> '{plans,0,goals,0,id}' as goal \gset
select record_goal_progress(:'goal', 'Not enough progress', 'morning ' || n) from generate_series(1, 8) n \g /dev/null
select record_goal_progress(:'goal', 'Mastered', 'afternoon') \g /dev/null
select t_ok(program_case_detail(:'cs') #>> '{plans,0,goals,0,progress,note}' = 'afternoon', 'The later progress note shows');

-- Clocks that repeat.
create function pg_temp.clock(p_case uuid, p_label text) returns date language sql as $$
  select (d ->> 'due')::date from jsonb_array_elements(program_case_detail(p_case) -> 'deadlines') d where d ->> 'label' = p_label $$;
select t_ok(pg_temp.clock(:'cs', 'First review') = current_date + 365 and pg_temp.clock(:'cs', 'Yearly review') is null, 'The first review counts from the final plan');
select t_ok(t_allowed(add_program_event(:'cs', 'annual_review', current_date - 3)) and pg_temp.clock(:'cs', 'Yearly review') = current_date + 362, 'A review held starts the next year''s clock');
select t_ok(t_allowed(add_program_event(:'cs', 'reevaluation', current_date - 2)) and pg_temp.clock(:'cs', 'Three-year reevaluation') = current_date + 1093, 'and a reevaluation the next three years');

-- A reevaluation leaves the plan in force.
select t_ok(add_program_event(:'cs', 'consent_requested') ->> 'note' like '%plan in force stays%' and program_case_detail(:'cs') ->> 'status' = 'Active'
  and pg_temp.clock(:'cs', 'Consent answer') = current_date + 10, 'Asking consent to reevaluate leaves the case active');
select t_ok(add_program_event(:'cs', 'consent_refused') ->> 'note' like 'Recorded. The reevaluation stops%' and program_case_detail(:'cs') ->> 'status' = 'Active'
  and pg_temp.clock(:'cs', 'Consent answer') is null, 'A refusal ends the reevaluation and its clock, not the plan');
select t_ok(t_allowed(add_program_event(:'cs', 'consent_requested')), 'Consent is asked again');
select t_ok(t_allowed(add_program_event(:'cs', 'consent_received')), 'and given');
select t_ok(t_allowed(add_program_event(:'cs', 'evaluation_completed')) and program_case_detail(:'cs') ->> 'status' = 'Active' and t_allowed(save_plan(:'cs', jsonb_build_object('meeting_date', current_date))), 'A review can be drafted in the middle of a reevaluation');
select t_ok(t_allowed(add_program_event(:'cs', 'eligible')) and program_case_detail(:'cs') ->> 'status' = 'Active', 'Found eligible again, still active');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(lines() = 1, 'Her teacher sees the accommodation all along');

-- Leaving the program, not eligible, or consent withdrawn: the list stops and the plan stays on file.
reset role;
select t_ok((select count(*) from sensitive_access_log where person = :'TCH' and field = 'plan_accommodations') >= 1, 'and reading it is logged');
create function ends_with(p_case uuid, p_kind text, p_manager uuid, p_teacher uuid) returns text language plpgsql as $$
declare said jsonb; n int; logged int; st text;
begin
  update program_cases set status = 'Active', closed_on = null where id = p_case;
  perform set_config('request.jwt.claims', jsonb_build_object('sub', p_manager)::text, true);
  said := add_program_event(p_case, p_kind);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', p_teacher)::text, true);
  select count(*) into logged from sensitive_access_log where field = 'plan_accommodations';
  n := lines();
  select status into st from program_cases where id = p_case;
  return format('%s, %s shown, %s logged, %s plan, %s', st, n, (select count(*) from sensitive_access_log where field = 'plan_accommodations') - logged,
    (select count(*) from program_plans where "case" = p_case and status = 'Final'), said ->> 'note' like '%no longer see its accommodations%');
end $$;
select t_ok(ends_with(:'cs', 'exit', :'CNS', :'TCH') = 'Exited, 0 shown, 0 logged, 1 plan, t', 'Leaving the program ends the accommodations and keeps the plan');
select t_ok(ends_with(:'cs', 'not_eligible', :'CNS', :'TCH') = 'Not eligible, 0 shown, 0 logged, 1 plan, t', 'so does being found not eligible');
select t_ok(ends_with(:'cs', 'consent_refused', :'CNS', :'TCH') = 'Closed, 0 shown, 0 logged, 1 plan, t', 'and consent withdrawn with no reevaluation waiting');
-- A closed case opened again does not bring the old plan back.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok(t_allowed(add_program_event(:'cs', 'consent_requested')) and program_case_detail(:'cs') ->> 'status' = 'Consent', 'A closed case starts again at consent');
select id as draft from (select (p ->> 'id')::uuid id from jsonb_array_elements(program_case_detail(:'cs') -> 'plans') p where p ->> 'status' = 'Draft') q \gset
select t_ok(not t_allowed(finalize_plan(:'draft')), 'and an old draft can''t be made final before the student is found eligible');
select t_ok((select c ->> 'review_due' from jsonb_array_elements(programs_overview() -> 'cases') c where c ->> 'id' = :'cs') is null, 'nor does the old plan ask for a review');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(lines() = 0, 'Her teacher still sees none');
