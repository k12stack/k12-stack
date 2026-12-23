-- More answers a person can ask for (0228), on the whole demo district: each counted the way the screens count it,
-- offered only to the people who read its records, and given in a read-only transaction. And a technology problem
-- reported by voice (technology.request). Run: core/tests/run.sh core/tests/more_answers_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('ma' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('ma' || key)::uuid, key from demo_personas where person is not null;
-- Ask as a demo persona, the way the App does once someone has started that demo login.
create function ma_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('ma' || p_persona)::uuid::text, false) $$;
create function ma_keys() returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'key' order by x ->> 'key'), '{}') from jsonb_array_elements(my_answers() -> 'items') x $$;
create function ma_ans(p_key text, p_facts jsonb default '{}') returns jsonb language sql as $$
  select answer_step(p_key, 'answer', jsonb_build_object('facts', p_facts)) -> 'answer' $$;
create function ma_new() returns text[] language sql immutable as $$
  select array['capital.contractor_pay', 'core.measures', 'core.my_requests', 'facilities.cleanliness', 'facilities.close_time',
               'facilities.work_orders', 'finance.old_invoices', 'people.leave_balance', 'procurement.approvals',
               'technology.close_time', 'technology.tickets'] $$;

-- ===== What the records say, counted here without the answers, to hold the answers to =====
create temp table ma_truth as select
  (select count(*) from work_orders where status <> 'Completed')::int as wo_open,
  (select count(*) from it_tickets where status not in ('Resolved', 'Closed'))::int as it_open,
  (select avg(extract(epoch from completed_at - created_at) / 3600) from work_orders
    where status = 'Completed' and kind = 'Corrective' and completed_at::date >= (_answer_year() ->> 'starts_on')::date) as mttr,
  (select avg(extract(epoch from resolved_at - created_at) / 3600) from it_tickets
    where resolved_at::date >= (_answer_year() ->> 'starts_on')::date) as it_avg,
  (select count(*) from invoices where status <> 'Paid' and current_date - invoice_date > 40)::int as old40,
  (select count(*) from invoices where status <> 'Paid' and current_date - invoice_date > 20)::int as old20,
  (select avg(m.paid_on - (pa.submitted_at at time zone _tz())::date) from pay_apps pa
     join lateral (select min(paid_on) as paid_on from payments where invoice = pa.invoice and status = 'Issued') m on true
    where m.paid_on >= (_answer_year() ->> 'starts_on')::date) as pay_days;
alter table ma_truth add column mttr_w text, add column it_avg_w text;
update ma_truth set mttr_w = _span_words(mttr), it_avg_w = _span_words(it_avg);
grant select on ma_truth to authenticated;
select t_ok(_span_words(0.5) = 'under an hour' and _span_words(1) = '1 hour' and _span_words(20) = '20 hours' and _span_words(43.3) = '43 hours'
        and _span_words(60) = '2.5 days' and _span_words(24 * 9) = '9 days', 'A length of time is said the way a person says it');
select t_ok(_answer_year() is not null and (select wo_open > 0 and it_open > 0 and mttr > 0 and it_avg > 0 and pay_days > 0 and old20 > 0 from ma_truth),
  'The demo district has a school year that covers today, and open work, finished work, old invoices and paid contractors to count');

-- ===== The registry =====
-- Later answers (transportation, payroll, 0276's every stack) are tested in their own files.
select t_ok((select count(*) from core_providers where kind = 'answer' and key = any (ma_new() || array['finance.account', 'procurement.stock'])) = 13,
  'Eleven answers are added to the first two');
select t_ok(not exists (select 1 from core_providers c join pg_proc p on p.oid = c.fn
                         where c.kind = 'answer' and (p.provolatile <> 's' or not p.prosecdef or has_function_privilege('authenticated', p.oid, 'execute'))),
  'Every answer is STABLE, so it cannot write, and only my_answers() and answer_step() can reach it');
select t_ok(exists (select 1 from core_providers where kind = 'process' and key = 'technology.request' and module = 'technology')
        and not has_function_privilege('authenticated', 'technology_request_process(jsonb)', 'execute'),
  'Reporting a technology problem is a process of the Technology stack, reached only through process_step()');

-- ===== Who is offered which: the people who read the records =====
set role authenticated;
select ma_as('wo_director');
select t_ok(ma_keys() @> array['facilities.cleanliness', 'facilities.close_time', 'facilities.work_orders']
        and not ma_keys() && array['technology.tickets', 'technology.close_time', 'finance.old_invoices', 'capital.contractor_pay'],
  'The Director of Maintenance is asked about maintenance work, and not about technology tickets or invoices');
select ma_as('it_director');
select t_ok(ma_keys() @> array['technology.close_time', 'technology.tickets']
        and not ma_keys() && array['facilities.work_orders', 'facilities.close_time', 'facilities.cleanliness'],
  'The Director of Technology is asked about technology tickets, and not about maintenance work orders');
select t_ok(not t_allowed(answer_step('facilities.work_orders', 'answer', '{}')), 'and asking for maintenance work orders anyway is refused');
select ma_as('bo_ap_manager');
select t_ok(ma_keys() @> array['capital.contractor_pay', 'finance.old_invoices'] and not ma_keys() && array['facilities.work_orders', 'technology.tickets'],
  'The Accounts Payable Manager is asked about old invoices and paying contractors');
select ma_as('pm_manager');
select t_ok(ma_keys() @> array['capital.contractor_pay', 'finance.old_invoices'], 'A Project Manager reads pay applications and their invoices');
select ma_as('campus_teacher');
-- 0276's answers for every stack have their own tests, so they are set aside here.
select t_ok(array(select k from unnest(ma_keys()) k where k <> all (array['planning.objectives', 'planning.reviews_due',
    'governance.next_meeting', 'governance.my_directives', 'public_information.requests_due', 'communications.today',
    'elevate.owed', 'elevate.my_appraisal', 'capital.project_status', 'capital.open_items', 'technology.replacements_due',
    'transportation.today', 'safety.this_week', 'safety.drills', 'rentals.booked', 'rentals.requests', 'energy.month',
    'energy.bills', 'employee.out_today', 'employee.sub_jobs', 'people.credentials_expiring', 'learning.grading_alerts',
    'learning.progress_notices', 'student.attendance_today']) order by k)
    = array['core.measures', 'core.my_requests', 'people.leave_balance', 'procurement.approvals', 'transportation.my_trips'],
  'A teacher is asked only about their own: dashboard, requests, leave, approvals and trips');
select t_ok(not t_allowed(answer_step('finance.old_invoices', 'answer', '{}')) and not t_allowed(answer_step('facilities.cleanliness', 'answer', '{}')),
  'A teacher asking about invoices or campus cleanliness is refused');
select ma_as('supt_work_orders');
select t_ok(ma_keys() @> ma_new(), 'The superintendent is offered every answer');

-- ===== How many work orders, by who is asking =====
select ma_as('wo_director');
select t_ok((ma_ans('facilities.work_orders') ->> 'count')::int = (select wo_open from ma_truth)
        and ma_ans('facilities.work_orders') ->> 'say' like (select wo_open from ma_truth) || ' maintenance work orders are open: %'
        and ma_ans('facilities.work_orders') ->> 'say' like '% were opened this school year.'
        and ma_ans('facilities.work_orders') ->> 'link' = '#/work_orders/work-orders',
  'Maintenance hears its open work orders, by status, with how many are past their deadline and how many were opened this school year');
select t_ok(ma_ans('facilities.work_orders') -> 'rows' @> '[{"label":"Past their deadline"}]'
        and (ma_ans('facilities.work_orders', '{"location_key":"RBE"}') ->> 'count')::int < (select wo_open from ma_truth)
        and ma_ans('facilities.work_orders', '{"location_key":"RBE"}') ->> 'say' like '% open at Riverbend Elementary (demo):%',
  'One campus can be asked for');
select ma_as('it_director');
select t_ok((ma_ans('technology.tickets') ->> 'count')::int = (select it_open from ma_truth)
        and ma_ans('technology.tickets') ->> 'say' like (select it_open from ma_truth) || ' technology tickets are open: %'
        and ma_ans('technology.tickets') ->> 'link' = '#/technology/tickets',
  'Technology hears its open tickets');

-- ===== How long work takes =====
select ma_as('wo_director');
select t_ok(ma_ans('facilities.close_time') ->> 'say' like 'The mean time to resolution this school year is ' || (select mttr_w from ma_truth) || ', across %'
        and ma_ans('facilities.close_time') ->> 'say' like '%The average time to close any maintenance work order is %'
        and ma_ans('facilities.close_time') -> 'rows' @> jsonb_build_array(jsonb_build_object('label', 'Mean time to resolution', 'value', (select mttr_w from ma_truth))),
  'Mean time to resolution is the average time, opened to completed, of the corrective repairs completed this school year');
select ma_as('it_director');
select t_ok(ma_ans('technology.close_time') ->> 'say' like 'Technology tickets took ' || (select it_avg_w from ma_truth) || ' on average to resolve this school year, across %',
  'A technology ticket''s time to resolve is opened to resolved, this school year');

-- ===== How clean the campuses are =====
select ma_as('wo_director');
select t_ok(ma_ans('facilities.cleanliness') ->> 'say' like 'Custodial walkthroughs passed 7 of 8 times this school year, 88%. The lowest is Lakeview Middle (demo), 1 of 2. % custodial work orders are open, the most at %'
        and ma_ans('facilities.cleanliness') #>> '{rows,0,label}' = 'Lakeview Middle (demo)' and ma_ans('facilities.cleanliness') #>> '{rows,0,tone}' = 'bad'
        and ma_ans('facilities.cleanliness') ->> 'link' = '#/work_orders/inspections',
  'Clean is the share of custodial walkthroughs that passed this school year, the lowest campus first, beside the custodial work still open');

-- ===== Paying contractors =====
select ma_as('pm_manager');
select t_ok(ma_ans('capital.contractor_pay') ->> 'say'
            like format('%%This school year the district paid contractors %s days on average after they submitted a pay application, across %%', trim_scale(round((select pay_days from ma_truth), 1)))
        and ma_ans('capital.contractor_pay') ->> 'say' like '%-day prompt-payment day.%'
        and ma_ans('capital.contractor_pay') ->> 'link' = '#/projects/pay-applications',
  'Time to pay a contractor is submitted to paid, for pay applications paid this school year, against the prompt-payment day');

-- ===== Old invoices =====
select ma_as('bo_ap_manager');
select t_ok((ma_ans('finance.old_invoices') ->> 'count')::int = (select old40 from ma_truth) and ma_ans('finance.old_invoices') #>> '{facts,days}' = '40',
  'With no number of days named, unpaid invoices more than 40 days old are counted');
select t_ok((ma_ans('finance.old_invoices', '{"days":"over 20 days"}') ->> 'count')::int = (select old20 from ma_truth)
        and ma_ans('finance.old_invoices', '{"days":"over 20 days"}') ->> 'say' like '% more than 20 days old, $%'
        and ma_ans('finance.old_invoices', '{"days":"over 20 days"}') ->> 'quiet' not like '%$%'
        and (ma_ans('finance.old_invoices', '{"days":"over 20 days"}') ->> 'private')::boolean,
  'A number of days can be named; the total is said only where amounts may be said aloud');
select t_ok(ma_ans('finance.old_invoices', '{"days":"lots"}') #>> '{facts,days}' = '40' and ma_ans('finance.old_invoices', '{"days":"9999"}') #>> '{facts,days}' = '40',
  'A number of days that is not one, or is over a year, falls back to 40');

-- ===== Requisitions waiting for my approval =====
select ma_as('bo_finance_chief');
select t_ok((ma_ans('procurement.approvals') ->> 'count')::int = (select count(*) from needs_me() where kind = 'Approve a requisition')
        and ma_ans('procurement.approvals') ->> 'quiet' not like '%$%',
  'The requisitions waiting are the ones the Approve button would let this person approve, the same rule as their to-dos');
select ma_as('campus_teacher');
select t_ok(ma_ans('procurement.approvals') ->> 'say' = 'No requisitions are waiting for your approval.', 'Someone with nothing to approve hears so');

-- ===== My dashboard, my leave =====
select ma_as('wo_director');
select t_ok((ma_ans('core.measures') ->> 'count')::int = (select count(*) from jsonb_array_elements(my_measures() -> 'items') x where (x ->> 'shown')::boolean)
        and ma_ans('core.measures') ->> 'say' like 'Your dashboard shows % measures. ' || (select x ->> 'label' from jsonb_array_elements(my_measures() -> 'items') x where (x ->> 'shown')::boolean limit 1) || ', %',
  'My KPIs are the measures my Home screen shows, read out');
select ma_as('hr_employee');
select t_ok(ma_ans('people.leave_balance') ->> 'say' like 'You have % of %leave%' and ma_ans('people.leave_balance') ->> 'link' = '#/hr/my-hr',
  'An employee hears their own leave balances');

-- ===== A technology problem, by voice, and where my requests stand =====
select ma_as('campus_teacher');
select t_ok(exists (select 1 from jsonb_array_elements(my_processes() -> 'items') x where x ->> 'key' = 'technology.request'),
  'Any staff member may report a technology problem');
select t_ok(process_step('technology.request', 'preview', '{"facts":{"title":"Projector will not turn on"}}') #> '{answer,missing}' = '["location_key","room"]'::jsonb,
  'It asks where the problem is');
select t_ok(not t_allowed(process_step('technology.request', 'submit', '{"facts":{"title":"Projector will not turn on"}}')),
  'and is not sent without it');
select t_ok(process_step('technology.request', 'preview', '{"facts":{"title":"Projector will not turn on","location_key":"RBE","room":"Room 104","category":"Classroom AV"}}')
              #>> '{answer,review,rec,verdict}' = 'Ready to send', 'With what and where, it is ready to send');
select t_ok(t_allowed(process_step('technology.request', 'submit',
              '{"facts":{"title":"Projector will not turn on","location_key":"RBE","room":"Room 104","category":"Classroom AV","priority":"High"},"said":"the projector in room 104 will not turn on"}')),
  'A spoken yes sends it');
reset role;
select t_ok((select count(*) from it_tickets where title = 'Projector will not turn on' and status = 'New' and assigned_to is null and priority = 'High'
               and category = 'Classroom AV' and room = 'Room 104' and channel = 'Assistant' and detail = 'the projector in room 104 will not turn on'
               and requester_person = (select person from demo_personas where key = 'campus_teacher')) = 1,
  'The ticket is the teacher''s own, new and unassigned, for the help desk to dispatch, with what they said');
set role authenticated;
select t_ok(process_step('technology.request', 'preview', '{"facts":{"title":"Projector again","location_key":"RBE","room":"Room 104","category":"Classroom AV"}}')
              #>> '{answer,review,rec,verdict}' = 'Review, then send', 'Reporting it again asks whether it is the same problem');
select t_ok(ma_ans('core.my_requests') ->> 'say' like 'You have 1 open request. IT-%, Projector will not turn on, is new.'
        and ma_ans('core.my_requests') ->> 'link' = '#/campus/my-tickets', 'Where my requests stand lists the ticket they sent');
select ma_as('elevate_coach');
select t_ok(ma_ans('core.my_requests') ->> 'say' not like '%Projector%', 'and nobody else''s');

-- ===== Read only, as the API runs them =====
select ma_as('supt_work_orders');
begin;
set transaction read only;
select t_ok((select bool_and(t_allowed(answer_step(k, 'answer', '{}'))) from unnest(ma_new()) k), 'Every answer works in a read-only transaction');
commit;

-- ===== No school year covering today: nothing is counted =====
reset role;
begin;
update school_years set starts_on = starts_on - 2000, ends_on = ends_on - 2000;
set local role authenticated;
select ma_as('wo_director');
select t_ok(ma_ans('facilities.close_time') ->> 'say' = 'No school year covers today, so there is no time to close to count.'
        and ma_ans('facilities.work_orders') ->> 'say' not like '%school year%', 'With no school year covering today, nothing is counted for one');
rollback;
reset role;
