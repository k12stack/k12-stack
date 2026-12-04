-- fixture: none
-- SIS phase 6 (0158): one case file for four programs, named access, deadline clocks, the plan writer, accommodations for teachers.
\i stacks/student/tests/sis_fixture.sql
-- Cora the counselor is the campus's case manager: a named person given the capability, not a role (decision 0004).
insert into person_capabilities (person_id, capability, effect, reason) values (:'CNS', 'sis.programs.manage', 'grant', 'Section 504 coordinator and case manager for Riverbend');
insert into program_deadline_rules (program, from_kind, to_kind, days, day_kind, label) values
  ('special_education', 'consent_received', 'evaluation_completed', 45, 'school', 'Evaluation report'), ('special_education', 'evaluation_completed', 'eligible', 30, 'calendar', 'Eligibility meeting');

set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(not t_allowed(refer_student(:'BEN', 'special_education', 'Struggles to decode grade-level text.')), 'A teacher can''t refer a student at another campus');
select t_ok(t_allowed(refer_student(:'AVA', 'special_education', 'Struggles to decode grade-level text despite small-group help.')), 'A teacher refers a student');
select t_ok(refer_student(:'AVA', 'special_education', 'Still struggling, wanted to add more detail.') ->> 'note' like 'Thank you%', 'A second referral gets the same answer: it never confirms a case exists');
select t_ok(jsonb_array_length(programs_overview() -> 'cases') = 0 and (programs_overview() ->> 'sees_cases')::boolean = false, 'The teacher who referred sees no cases');
select t_ok(jsonb_array_length(programs_overview() -> 'students') = 2, 'and can refer only from their own classes');
reset role;
select id as cs from program_cases \gset
select t_ok((select count(*) from program_cases) = 1 and (select position('decode' in encode(referral_reason_enc, 'escape')) from program_cases) = 0, 'One case, with the reason encrypted');
select t_ok((select count(*) from notifications where topic = 'student.program_referral' and person = :'CNS') = 1, 'The case manager is told');

-- Named access.
set role authenticated;
select t_ok(not t_allowed(program_case_detail(:'cs')), 'The referring teacher can''t open the case');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select t_ok(not t_allowed(program_case_detail(:'cs')) and programs_overview() is null, 'The campus office can''t open it or see the list');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRN2')::text, false);
select t_ok(not t_allowed(program_case_detail(:'cs')), 'A principal at another campus can''t open it');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok(program_case_detail(:'cs') ->> 'referral_reason' like 'Struggles to decode%' and not (program_case_detail(:'cs') ->> 'can_write')::boolean, 'The campus principal reads it but doesn''t write it');
select t_ok(not t_allowed(add_program_event(:'cs', 'consent_requested')), 'so can''t add a step');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok(t_allowed(set_case_team(:'cs', :'CNS', 'case_manager')) and t_allowed(set_case_team(:'cs', :'TCH2', 'evaluator')), 'The program lead names a case manager and an evaluator');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH2')::text, false);
select t_ok(t_allowed(program_case_detail(:'cs')), 'Someone named on the case can open it');
reset role;
select t_ok((select count(*) from sensitive_access_log where field = 'program_cases' and action = 'decrypt') >= 3 and (select count(*) from audit_log where action = 'sis.programs.open' and outcome = 'Denied') >= 3,
  'Openings are logged and refusals are audited');

-- Steps move the case, and the district's own clocks run.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok(not t_allowed(save_plan(:'cs', '{}')), 'No plan before eligibility');
select t_ok(t_allowed(add_program_event(:'cs', 'consent_requested', current_date - 20)) and t_allowed(add_program_event(:'cs', 'consent_received', current_date - 15, 'Signed consent on file.')), 'Consent is requested and received');
select t_ok((program_case_detail(:'cs') ->> 'status') = 'Evaluation' and (program_case_detail(:'cs') #>> '{deadlines,0,label}') = 'Evaluation report', 'The case is in evaluation and the evaluation clock is running');
select t_ok((program_case_detail(:'cs') #>> '{deadlines,0,due}')::date = (select day from (select day, row_number() over (order by day) rn from school_days where day > current_date - 15 and kind = 'instruction') q where rn = 45),
  'It is due 45 school days after consent, counted on the district calendar');
select t_ok(t_allowed(add_program_event(:'cs', 'evaluation_completed', current_date - 2)), 'The evaluation is completed');
select t_ok((program_case_detail(:'cs') #>> '{deadlines,0,label}') = 'Eligibility meeting' and (program_case_detail(:'cs') #>> '{deadlines,0,due}')::date = current_date + 28, 'The next clock starts: 30 calendar days');
select t_ok(t_allowed(add_program_event(:'cs', 'eligible', current_date - 1)) and jsonb_array_length(program_case_detail(:'cs') -> 'deadlines') = 0, 'Found eligible; no clock is open');

-- The plan writer.
select save_plan(:'cs', jsonb_build_object('present_levels', 'Reads 42 words per minute on a grade 2 passage.', 'starts_on', current_date, 'ends_on', current_date + 364, 'meeting_date', current_date - 1)) ->> 'plan' as plan \gset
select t_ok(:'plan' is not null, 'A draft plan is started');
select t_ok(not t_allowed(finalize_plan(:'plan')), 'An empty plan can''t be made final');
select t_ok(t_allowed(add_plan_item(:'plan', 'goal', jsonb_build_object('area', 'Reading', 'goal', 'Read 80 words per minute on a grade 3 passage.', 'measure', 'Weekly timed reading', 'baseline', '42 wpm')))
  and t_allowed(add_plan_item(:'plan', 'service', jsonb_build_object('service', 'Reading intervention', 'minutes', 30, 'frequency', 'Daily')))
  and t_allowed(add_plan_item(:'plan', 'accommodation', jsonb_build_object('text', 'Extra time on tests (time and a half)'))), 'A goal, a service and an accommodation are added');
select t_ok(not t_allowed(finalize_plan(:'plan')), 'It still needs signatures');
select t_ok(t_allowed(add_plan_item(:'plan', 'signature', jsonb_build_object('name', 'Maria Sample', 'role', 'Parent'))) and t_allowed(add_plan_item(:'plan', 'signature', jsonb_build_object('name', 'Cora Counselor', 'role', 'Case manager'))), 'Two people sign');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false);
select t_ok(not t_allowed(finalize_plan(:'plan')) and not t_allowed(add_plan_item(:'plan', 'accommodation', jsonb_build_object('text', 'x'))), 'A reader can''t change or finalize the plan');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'CNS')::text, false);
select t_ok(t_allowed(finalize_plan(:'plan')), 'The case manager makes it final');
select t_ok(not t_allowed(add_plan_item(:'plan', 'accommodation', jsonb_build_object('text', 'Preferential seating'))), 'A final plan is never edited');
select t_ok((program_case_detail(:'cs') ->> 'status') = 'Active' and (program_case_detail(:'cs') #>> '{plans,0,goals,0,goal}') like 'Read 80 words%', 'The case is active and the plan reads back');
select t_ok(t_allowed(record_goal_progress((program_case_detail(:'cs') #>> '{plans,0,goals,0,id}')::uuid, 'Progressing', '58 wpm this week')), 'Progress is recorded on a goal');
select save_plan(:'cs', jsonb_build_object('meeting_date', current_date)) ->> 'plan' as plan2 \gset
select t_ok(:'plan2' <> :'plan' and jsonb_array_length(program_case_detail(:'cs') #> '{plans,0,goals}') = 1, 'A review starts a new draft from the plan in force');
reset role;
select t_ok(not exists (select 1 from plan_goals g where position('words per minute' in encode(g.goal_enc, 'escape')) > 0) and not exists (select 1 from plan_accommodations a where position('Extra' in encode(a.text_enc, 'escape')) > 0),
  'Goals and accommodations are ciphertext in the tables');
select t_ok((select payload from events where name = 'student.plan.finalized') = jsonb_build_object('student', :'AVA'), 'The event says a plan was finalized for a student, and nothing about which program');

-- A teacher sees the accommodations to deliver, and only that.
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(jsonb_array_length(my_accommodations() -> 'students') = 1 and (my_accommodations() #>> '{students,0,accommodations,0,text}') like 'Extra time%', 'Ava''s teacher sees her accommodations');
select t_ok(my_accommodations()::text !~* 'special|504|reading intervention|words per minute', 'with no program, service or goal in it');
select t_ok(not t_allowed(program_case_detail(:'cs')), 'and still can''t open the case');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH2')::text, false);
reset role; delete from program_team where person = :'TCH2'; set role authenticated;
select t_ok(jsonb_array_length(my_accommodations() -> 'students') = 0, 'A teacher who doesn''t teach her sees none');
reset role;
select t_ok((select count(*) from sensitive_access_log where field = 'plan_accommodations' and person = :'TCH' and student = :'AVA') >= 1, 'Reading accommodations is logged too');
select t_ok(not exists (select 1 from sis_shares where 'high' = any (classes)) and not exists (select 1 from sis_export_kinds where 'high' = any (classes)), 'No share and no export carries program records');
select t_ok(not has_table_privilege('authenticated', 'program_cases', 'select') and not has_table_privilege('authenticated', 'plan_goals', 'select'), 'Browsers can''t read the tables');
