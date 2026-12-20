-- Payroll on the phone (0272), on the demo district: Payroll's own people get the Payroll screen, the pay run card and
-- the pay runs and adjustments waiting on them, with the stack's own checks; everyone else gets none of it. Releasing
-- pay stays on the website (Thomas, Dec 19: "Anything extremely sensitive like sending money out stays on the site").
-- Run: core/tests/run.sh stacks/payroll/tests/payroll_app_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_cleanliness.sql
\i supabase/seed/demo_safety.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('py' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('py' || key)::uuid, key from demo_personas where person is not null;
create function py_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('py' || p_persona)::uuid::text, false) $$;
create function py_keys(p_source text) returns text[] language sql as $$
  select coalesce(array_agg(i ->> 'key' order by i ->> 'key'), '{}') from jsonb_array_elements(my_work() -> 'items') i where i ->> 'source' = p_source $$;
set role authenticated;

-- ===== Who sees Payroll =====
select py_as('hr_employee');
select t_ok(not (payroll_app() ->> 'allowed')::boolean and not payroll_app() ? 'runs', 'A teacher gets no Payroll screen');
select t_ok(not (payroll_run_app('PR-101') ->> 'allowed')::boolean and not payroll_run_app('PR-101') ? 'people', 'and no pay run');
select t_ok(not (payroll_setup_app() ->> 'allowed')::boolean, 'and no Payroll setup');
select t_ok(cardinality(py_keys('payroll.runs')) = 0 and cardinality(py_keys('payroll.adjustments')) = 0, 'and nothing of Payroll on their list');
select t_ok(answer_step('payroll.status', 'answer', '{"facts":{}}') -> 'answer' is null
            or answer_step('payroll.status', 'answer', '{"facts":{}}') -> 'answer' = 'null'::jsonb, 'and no payroll answer');

select py_as('pay_specialist');
select t_ok((payroll_app() ->> 'allowed')::boolean and jsonb_array_length(payroll_app() -> 'runs') >= 1, 'The Payroll Specialist gets the Payroll screen');
select t_ok(payroll_app() -> 'runs' -> 0 -> 'next' ->> 'who' <> 'You', 'and the submitted run waits on someone else');
select t_ok(cardinality(py_keys('payroll.runs')) = 0, 'Sam drafted PR-101, so approving it is not on Sam''s list');
select t_ok(cardinality(py_keys('payroll.adjustments')) = 0, 'and Sam entered the adjustment, so approving it is not either');

-- ===== The Payroll Manager approves =====
select py_as('pay_manager');
select t_ok(py_keys('payroll.runs') = array['Approve:PR-101'], 'The Payroll Manager has PR-101 to approve');
select t_ok(cardinality(py_keys('payroll.adjustments')) = 1, 'and the adjustment to approve');
select t_ok(my_work_review('payroll.runs', 'Approve:PR-101') -> 'review' -> 'rec' -> 'reasons' @> '[{"name": "Separation of duties", "ok": true}]',
            'The card checks who drafted it');
select t_ok(jsonb_array_length(payroll_run_app('PR-101') -> 'people') = 16 and payroll_run_app('PR-101') -> 'people' -> 0 -> 'lines' -> 0 ? 'explanation',
            'The run shows each person''s lines with where each number came from');
select t_ok((payroll_run_app('PR-101') -> 'can' ->> 'approve')::boolean and not (payroll_run_app('PR-101') -> 'can' ->> 'submit')::boolean, 'Approve is offered, Submit is not');
select t_ok(answer_step('payroll.status', 'answer', '{"facts":{}}') -> 'answer' ->> 'say' like 'The next step is yours%', 'The answer says the next step is theirs');
select t_ok(answer_step('payroll.status', 'answer', '{"facts":{}}') -> 'answer' ->> 'say' !~ '\$', 'and says no amount aloud');
select t_ok((approve_pay_run('PR-101') ->> 'allowed')::boolean, 'Approving runs the stack''s own function');
select t_ok(not 'Approve:PR-101' = any(py_keys('payroll.runs')), 'and the approval leaves the list');
select t_ok((approve_pay_adjustment(split_part((py_keys('payroll.adjustments'))[1], ':', 2)::uuid) ->> 'allowed')::boolean,
            'Approving the adjustment runs the stack''s own function');
select t_ok(cardinality(py_keys('payroll.adjustments')) = 0, 'and it leaves the list');

-- ===== Releasing stays on the website =====
select py_as('pay_director');
select t_ok(py_keys('payroll.runs') = array['Release:PR-101'], 'The Director of Payroll has PR-101 to release');
select t_ok(my_work_review('payroll.runs', 'Release:PR-101') -> 'review' -> 'rec' ->> 'recommend' = 'hold',
            'Its card never recommends releasing it from the phone');
select t_ok(not exists (select 1 from pg_proc p where p.proname like 'payroll%release%challenge%'), 'There is no phone release for pay runs');

-- ===== Payroll setup =====
select t_ok((payroll_setup_app() ->> 'allowed')::boolean and jsonb_array_length(payroll_setup_app() -> 'people') >= 16, 'Payroll setup lists who is paid');
select t_ok((payroll_person_app((payroll_setup_app() -> 'people' -> 0 ->> 'id')::uuid) ->> 'allowed')::boolean, 'and one person''s part of Payroll');
select py_as('pay_specialist');
select t_ok(payroll_person_app((payroll_setup_app() -> 'people' -> 0 ->> 'id')::uuid) -> 'orders' = 'null'::jsonb
            or not (payroll_person_app((payroll_setup_app() -> 'people' -> 0 ->> 'id')::uuid) ? 'orders')
            or payroll_person_app((payroll_setup_app() -> 'people' -> 0 ->> 'id')::uuid) ->> 'orders' is null,
            'Withholding orders are Managers in Payroll only');
reset role;
