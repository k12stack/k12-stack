-- Every other paper a person signs waits in their work list (0299), beside the envelopes of signature_todo_demo.
-- Thomas, Dec 22: "If a signature is needed it shows up in the task list and you can sign with face ID." And Dec 19:
-- Business and Finance, Payroll and money stay on the website. On the demo district, for each kind: who sees it,
-- that nobody else does, its due day, that the phone signs it only after the district has checked Face ID (a
-- timesheet, a supplemental agreement), and that the website-only papers take no phone signature at all (an investment
-- report, a bank reconciliation, the finance cut-over checklist, the payroll cut-over, a part of a state report).
-- Run: core/tests/run.sh core/tests/signature_kinds_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('sk' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('sk' || key)::uuid, key from demo_personas where person is not null;
create function sk_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('sk' || p_persona)::uuid::text, false) $$;
-- The person's to-dos from one source.
create function sk_items(p_source text) returns jsonb language sql as $$
  select coalesce(jsonb_agg(x order by x ->> 'key'), '[]') from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = p_source $$;
create function sk_item(p_source text, p_key text) returns jsonb language sql as $$
  select x from jsonb_array_elements(sk_items(p_source)) x where x ->> 'key' = p_key $$;
create function sk_has(p_source text, p_key text) returns boolean language sql as $$ select sk_item(p_source, p_key) is not null $$;
grant execute on function sk_as(text), sk_items(text), sk_item(text, text), sk_has(text, text) to authenticated;
\set PUB 'BAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8gISIjJCUmJygpKissLS4vMDEyMzQ1Njc4OTo7PD0+P0A='
\set PUB2 'BGRlZmdoaWprbG1ub3BxcnN0dXZ3eHl6e3x9fn+AgYKDhIWGh4iJiouMjY6PkJGSk5SVlpeYmZqbnJ2en6ChoqM='
\set PUB3 'BKSlpqeoqaqrrK2ur7CxsrO0tba3uLm6u7y9vr/AwcLDxMXGx8jJysvMzc7P0NHS09TV1tfY2drb3N3e3+Dh4uM='
\set PUB4 'BAMKERgfJi00O0JJUFdeZWxzeoGIj5adpKuyucDHztXc4+rx+P8GDRQbIikwNz5FTFNaYWhvdn2Ei5KZoKeutbw='
\set AIDE 'd0000000-0000-0000-0000-000000000013'
\set TEACHER 'd0000000-0000-0000-0000-000000000012'
select (now() at time zone _tz())::date::text as today \gset

-- ===================================================================== Registration
select t_ok(exists (select 1 from core_providers where kind = 'todo' and key = 'people.timesheet_sign' and module = 'people')
        and exists (select 1 from core_providers where kind = 'todo' and key = 'learning.agreements' and module = 'learning')
        and exists (select 1 from core_providers where kind = 'todo' and key = 'core.signoffs' and module = 'core'),
            'Timesheets, supplemental agreements and the website''s papers each register a to-do source');
select t_ok((select count(*) from core_providers where kind = 'review' and key in ('people.timesheet_sign', 'learning.agreements', 'core.signoffs')) = 3,
            'each with a card behind it');
select t_ok(not has_function_privilege('authenticated', 'timesheet_sign_todo(jsonb)', 'execute')
        and not has_function_privilege('authenticated', 'agreement_sign_todo(jsonb)', 'execute')
        and not has_function_privilege('authenticated', 'signoff_todo(jsonb)', 'execute')
        and not has_function_privilege('authenticated', '_timesheet_sign_verified(release_challenges)', 'execute')
        and not has_function_privilege('authenticated', '_agreement_sign_verified(release_challenges)', 'execute'),
            'No one calls a to-do source or a Face ID signing step directly');
select t_ok(_face_id_step('people.timesheet_sign', 'timesheet:2026-12-13') = 'submit_timesheet'
        and _face_id_step('learning.agreements', 'agreement:' || gen_random_uuid()) = 'respond_supplemental_agreement'
        and _face_id_step('core.signoffs', 'reconciliation:BS-2') is null
        and _face_id_step('finance.needs_me', 'Approve a requisition:REQ-1') = 'approve_requisition'
        and _face_id_step('core.signatures', 'sign:' || gen_random_uuid()) = 'signature_sign_app',
            'Face ID signs a timesheet and an agreement, keeps every earlier step, and takes none of the website''s papers');

-- ===================================================================== Your weekly timesheet
reset role;
-- After a school break the aide has no work last week. One day of it gives these checks their week, whatever day they run.
insert into time_punches (person, punched_at, kind, source, entered_by)
select :'AIDE', (_hr_week_start(_hr_local_today()) - 5 + v.at) at time zone _hr_tz(), v.kind, 'Web', :'AIDE' from (values (time '07:30', 'In'), (time '15:30', 'Out')) v(at, kind)
 where not exists (select 1 from timesheets where person = :'AIDE' and status = 'Open' and week_start + 7 <= _hr_local_today());
select _hr_timesheet_sync(:'AIDE', _hr_week_start(_hr_local_today()) - 7);
select min(week_start)::text as wk, min(week_start + 7 + hr_setting_int('hr_time_approval_days', 2))::text as wk_due
  from timesheets where person = :'AIDE' and status = 'Open' and week_start + 7 <= _hr_local_today() \gset
select _hr_week_start(_hr_local_today())::text as this_week \gset
select t_ok(:'wk' is not null, 'The demo aide has an ended week still open');
set role authenticated;
select sk_as('hr_hourly');
select t_ok(sk_has('people.timesheet_sign', 'timesheet:' || :'wk'), 'The aide sees their ended week in their work list');
select t_ok(sk_item('people.timesheet_sign', 'timesheet:' || :'wk') ->> 'title' = 'Sign: your timesheet for the week of ' || to_char(:'wk'::date, 'FMMon FMDD'),
            'titled "Sign: your timesheet for the week of ..."');
select t_ok(sk_item('people.timesheet_sign', 'timesheet:' || :'wk') ->> 'due' = :'wk_due', 'due when the supervisor''s approval is due');
select t_ok(sk_item('people.timesheet_sign', 'timesheet:' || :'wk') ->> 'link' = '#/hr/my-hr', 'and it opens My HR on the website');
select t_ok(not sk_has('people.timesheet_sign', 'timesheet:' || :'this_week'), 'This week is not offered: it hasn''t ended');
select t_ok((my_work_review('people.timesheet_sign', 'timesheet:' || :'wk') -> 'review' -> 'facts') @> jsonb_build_array(jsonb_build_array('Status', 'Open')),
            'Its card shows the week''s status');
select sk_as('hr_director');
select t_ok(not exists (select 1 from jsonb_array_elements(sk_items('people.timesheet_sign')) x where x ->> 'detail' like '%' || (select trim_scale(regular_hours + overtime_hours)::text from timesheets where person = :'AIDE' and week_start = :'wk'::date) || ' hours%')
        and jsonb_array_length(sk_items('people.timesheet_sign')) = 0, 'The HR Director, who doesn''t clock in, has no timesheet to sign');
select sk_as('wo_tech');
select t_ok(jsonb_array_length(sk_items('people.timesheet_sign')) = 0, 'Nor does a technician');
select t_ok(approval_challenge('people.timesheet_sign', 'timesheet:' || :'wk', null, gen_random_uuid()) ->> 'reason' = 'This phone is not set up for Face ID approvals. Add it again.',
            'Someone else''s phone gets no challenge');
select (register_release_key(:'PUB3', 'Tech iPhone') ->> 'id') as tech_phone \gset
reset role;
update release_keys set usable_from = now() - interval '1 minute' where id = :'tech_phone';
set role authenticated;
select t_ok(approval_challenge('people.timesheet_sign', 'timesheet:' || :'wk', null, :'tech_phone'::uuid) ->> 'reason' = 'That is not on your list. It may already be done.',
            'and a key naming the week signs nothing for someone whose list it isn''t on');

-- Signing on the phone: Face ID, checked by the district, then the week is signed as the aide.
select sk_as('hr_hourly');
select (register_release_key(:'PUB', 'Aide iPhone') ->> 'id') as aide_phone \gset
reset role;
update release_keys set usable_from = now() - interval '1 minute' where id = :'aide_phone';
set role authenticated;
select approval_challenge('people.timesheet_sign', 'timesheet:' || :'wk', null, :'aide_phone'::uuid) as tch \gset
select t_ok((:'tch'::jsonb ->> 'allowed')::boolean and :'tch'::jsonb ->> 'payload' like 'k12stack-approve-v1|%|people.timesheet_sign|timesheet:' || :'wk' || '|%',
            'The challenge names the step and the week');
select t_ok(:'tch'::jsonb ->> 'face_id' = 'Sign: your timesheet for the week of ' || to_char(:'wk'::date, 'FMMon FMDD'), 'and Face ID says what is being signed');
select t_ok(not (release_payment_run_verified((:'tch'::jsonb ->> 'challenge')::uuid) ->> 'allowed')::boolean, 'Nothing is signed until the district has checked Face ID');
reset role;
select t_ok((select status from timesheets where person = :'AIDE' and week_start = :'wk'::date) = 'Open', 'The week is still open');
select t_ok(_release_mark_verified((:'tch'::jsonb ->> 'challenge')::uuid), 'The service marks the signature checked');
set role authenticated;
select t_ok((release_payment_run_verified((:'tch'::jsonb ->> 'challenge')::uuid) ->> 'face_id')::boolean, 'Then the week is signed, as the aide');
select t_ok(not sk_has('people.timesheet_sign', 'timesheet:' || :'wk'), 'and it leaves the aide''s list');
reset role;
select t_ok((select status = 'Submitted' and submitted_at is not null from timesheets where person = :'AIDE' and week_start = :'wk'::date),
            'The timesheet is signed and sent to the supervisor, by its own function');
select t_ok(exists (select 1 from audit_log where action = 'approval.face_id' and detail = 'people.timesheet_sign timesheet:' || :'wk'),
            'The audit log says it was signed with Face ID');
-- Sent back, it waits again.
update timesheets set status = 'Returned', decision_note = 'Add Tuesday''s lunch (test)' where person = :'AIDE' and week_start = :'wk'::date;
set role authenticated;
select sk_as('hr_hourly');
select t_ok(sk_item('people.timesheet_sign', 'timesheet:' || :'wk') ->> 'detail' like '%Sent back to you: Add Tuesday''s lunch (test)%',
            'A week sent back is in the list again, with the supervisor''s note');
reset role;

-- ===================================================================== A supplemental agreement (TEC 21.4045)
insert into supplemental_agreements (id, teacher, scope, description, compensation, starts_on, ends_on, offered_by)
values ('5a9e0000-0000-4000-8000-0000000000a1', :'TEACHER', array['initial_lesson_design'], 'Write the Unit 5 science lessons (test)', '$30 an hour (test)',
        (:'today')::date + 20, (:'today')::date + 40, 'd0000000-0000-0000-0000-00000000000f'),
       ('5a9e0000-0000-4000-8000-0000000000a2', :'TEACHER', array['material_selection'], 'Choose the Unit 6 readers (test)', null,
        (:'today')::date + 20, (:'today')::date + 40, 'd0000000-0000-0000-0000-00000000000f');
set role authenticated;
select sk_as('hr_employee');
select t_ok(sk_has('learning.agreements', 'agreement:5a9e0000-0000-4000-8000-0000000000a1'), 'The teacher sees the agreement offered to them');
select t_ok(sk_item('learning.agreements', 'agreement:5a9e0000-0000-4000-8000-0000000000a1') ->> 'title' = 'Sign: supplemental agreement, Write the Unit 5 science lessons (test)',
            'titled "Sign: supplemental agreement" and the work');
select t_ok(sk_item('learning.agreements', 'agreement:5a9e0000-0000-4000-8000-0000000000a1') ->> 'due' = ((:'today')::date + 20)::text,
            'due the day it starts');
select t_ok((my_work_review('learning.agreements', 'agreement:5a9e0000-0000-4000-8000-0000000000a1') -> 'review' -> 'facts') @> '[["Pay", "$30 an hour (test)"]]',
            'Its card shows the pay');
select sk_as('hr_director');
select t_ok(jsonb_array_length(sk_items('learning.agreements')) = 0, 'The HR Director who offered it has nothing to sign');
select sk_as('hr_hourly');
select t_ok(jsonb_array_length(sk_items('learning.agreements')) = 0, 'Nor does another employee');
select t_ok(approval_challenge('learning.agreements', 'agreement:5a9e0000-0000-4000-8000-0000000000a1', null, :'aide_phone'::uuid) ->> 'reason' = 'That is not on your list. It may already be done.',
            'and their phone cannot sign it');
select sk_as('hr_employee');
select (register_release_key(:'PUB2', 'Teacher iPhone') ->> 'id') as t_phone \gset
reset role;
update release_keys set usable_from = now() - interval '1 minute' where id = :'t_phone';
set role authenticated;
select approval_challenge('learning.agreements', 'agreement:5a9e0000-0000-4000-8000-0000000000a1', null, :'t_phone'::uuid) as ach \gset
select t_ok(not (release_payment_run_verified((:'ach'::jsonb ->> 'challenge')::uuid) ->> 'allowed')::boolean, 'Nothing is signed until the district has checked Face ID');
reset role;
select t_ok((select status from supplemental_agreements where id = '5a9e0000-0000-4000-8000-0000000000a1') = 'offered', 'The agreement still waits');
select t_ok(_release_mark_verified((:'ach'::jsonb ->> 'challenge')::uuid), 'The service marks the signature checked');
set role authenticated;
select t_ok((release_payment_run_verified((:'ach'::jsonb ->> 'challenge')::uuid) ->> 'face_id')::boolean, 'Then the teacher''s signature is recorded');
select t_ok(not sk_has('learning.agreements', 'agreement:5a9e0000-0000-4000-8000-0000000000a1'), 'and it leaves the list');
reset role;
select t_ok((select status = 'active' and accepted_record ->> 'typed_name' = 'Demo Teacher' and accepted_record ->> 'signed_with' = 'Face ID on the K12 Stack app'
               from supplemental_agreements where id = '5a9e0000-0000-4000-8000-0000000000a1'),
            'The agreement is in effect, with the teacher''s name and how they signed');
set role authenticated;
select sk_as('hr_employee');
select t_ok((respond_supplemental_agreement('5a9e0000-0000-4000-8000-0000000000a2', false) ->> 'allowed')::boolean
        and not sk_has('learning.agreements', 'agreement:5a9e0000-0000-4000-8000-0000000000a2'), 'Declining takes no Face ID, and it leaves the list too');
reset role;

-- ===================================================================== Papers signed on the website
-- A bank reconciliation: BS-2 is matched and agrees. The AP Manager may sign; the Finance Chief released and banked
-- the money on it, so they may not; the AP Clerk wrote its receipts and has no authority to sign.
set role authenticated;
select sk_as('bo_ap_manager');
select t_ok(sk_has('core.signoffs', 'reconciliation:BS-2'), 'The AP Manager sees the bank reconciliation that is ready to sign');
select t_ok(not sk_has('core.signoffs', 'reconciliation:BS-1'), 'but not the statement that still has lines to match');
select t_ok(sk_item('core.signoffs', 'reconciliation:BS-2') ->> 'detail' like '%Signed on the K12 Stack website'
        and sk_item('core.signoffs', 'reconciliation:BS-2') ->> 'link' = '#/business_office/bank-reconciliation'
        and sk_item('core.signoffs', 'reconciliation:BS-2') ->> 'due' is null,
            'It says it is signed on the website, opens the reconciliation there, and has no due day');
select t_ok((my_work_review('core.signoffs', 'reconciliation:BS-2') -> 'review' -> 'rec' ->> 'verdict') = 'Sign it on the website'
        and (my_work_review('core.signoffs', 'reconciliation:BS-2') -> 'review' -> 'facts') @> '[["Where", "The K12 Stack website"]]'
        and (my_work_review('core.signoffs', 'reconciliation:BS-2') -> 'review' -> 'facts' -> 1 ->> 1) like 'Someone in the business office who didn''t release%',
            'Its card says who signs it and that it is signed on the website');
select (register_release_key(:'PUB4', 'AP iPhone') ->> 'id') as ap_phone \gset
reset role;
update release_keys set usable_from = now() - interval '1 minute' where id = :'ap_phone';
set role authenticated;
select t_ok(approval_challenge('core.signoffs', 'reconciliation:BS-2', null, :'ap_phone'::uuid) ->> 'reason' = 'That step does not take Face ID on the phone. Open it on the website.',
            'The phone refuses to sign it, even with Face ID');
select sk_as('bo_finance_chief');
select t_ok(not sk_has('core.signoffs', 'reconciliation:BS-2'), 'The Finance Chief, who released and banked money on it, does not see it');
select sk_as('bo_ap_clerk');
select t_ok(not sk_has('core.signoffs', 'reconciliation:BS-2'), 'nor does the AP Clerk');
select sk_as('bo_ap_manager');
select t_ok((sign_reconciliation('BS-2') ->> 'allowed')::boolean, 'On the website the AP Manager signs it');
select t_ok(not sk_has('core.signoffs', 'reconciliation:BS-2'), 'and it leaves the list');
reset role;

-- An investment report: each officer on the report date signs it.
insert into investment_reports (id, period_start, period_end, snapshot, prepared_by)
values ('IR-900', (:'today')::date - 90, (:'today')::date - 1,
        jsonb_build_object('officers', jsonb_build_array('d0000000-0000-0000-0000-000000000002', 'd0000000-0000-0000-0000-000000000004')), 'd0000000-0000-0000-0000-000000000004');
set role authenticated;
select sk_as('bo_finance_chief');
select t_ok(sk_has('core.signoffs', 'investment:IR-900'), 'An investment officer sees the investment report');
select t_ok(sk_item('core.signoffs', 'investment:IR-900') ->> 'title' like 'Sign: investment report IR-900 for %'
        and sk_item('core.signoffs', 'investment:IR-900') ->> 'link' = '#/business_office/investments', 'titled with the report and its period, opening Investments');
select t_ok((my_work_review('core.signoffs', 'investment:IR-900') -> 'review' -> 'facts' -> 1 ->> 1) = 'Each investment officer on the report date signs it.',
            'Its card says who signs it');
select sk_as('bo_ap_clerk');
select t_ok(not sk_has('core.signoffs', 'investment:IR-900'), 'Someone who isn''t one of its officers does not see it');
select sk_as('bo_ap_manager');
select t_ok((sign_investment_report('IR-900') ->> 'allowed')::boolean and not sk_has('core.signoffs', 'investment:IR-900'),
            'When one officer signs on the website, it leaves that officer''s list');
select sk_as('bo_finance_chief');
select t_ok(sk_has('core.signoffs', 'investment:IR-900'), 'and stays on the other''s until they sign');
reset role;

-- The finance cut-over checklist: the chief over finance signs off once freeze, final import and tie-out are done.
insert into cutover_plans (id, cutover_on, created_by) values ('CO-900', (:'today')::date + 3, 'd0000000-0000-0000-0000-000000000004');
insert into cutover_steps (plan, n, step, due_on, done_by, done_at) values
  ('CO-900', 1, 'Freeze entry in the old system', (:'today')::date + 2, 'd0000000-0000-0000-0000-000000000004', now()),
  ('CO-900', 2, 'Final import', (:'today')::date + 3, 'd0000000-0000-0000-0000-000000000004', now()),
  ('CO-900', 3, 'Tie-out', (:'today')::date + 3, null, null),
  ('CO-900', 4, 'Sign-off by the chief over finance', (:'today')::date + 4, null, null);
set role authenticated;
select sk_as('bo_finance_chief');
select t_ok(not sk_has('core.signoffs', 'switch_over:CO-900'), 'The cut-over checklist is not offered while the tie-out is open');
reset role;
update cutover_steps set done_by = 'd0000000-0000-0000-0000-000000000004', done_at = now() where plan = 'CO-900' and n = 3;
set role authenticated;
select t_ok(sk_has('core.signoffs', 'switch_over:CO-900'), 'Then the chief over finance sees it');
select t_ok(sk_item('core.signoffs', 'switch_over:CO-900') ->> 'due' = ((:'today')::date + 4)::text, 'due the day its sign-off step is due');
select t_ok(approval_challenge('core.signoffs', 'switch_over:CO-900', null, gen_random_uuid()) ->> 'reason' = 'That step does not take Face ID on the phone. Open it on the website.',
            'and the phone takes no Face ID for it');
select sk_as('bo_ap_manager');
select t_ok(not sk_has('core.signoffs', 'switch_over:CO-900'), 'The AP Manager, who isn''t the chief, does not see it');
reset role;

-- The payroll cut-over: the chief over Payroll signs it on a parallel run that matches the old system's register.
insert into payroll_register_lines (pay_date, employee_id, code, amount)
select r.pay_date, pp.employee_id, l.code, sum(l.amount) from pay_run_lines l join pay_runs r on r.id = l.run join payroll_people pp on pp.person = l.person
 where r.id = 'PR-101' group by 1, 2, 3;
set role authenticated;
select sk_as('bo_finance_chief');
select t_ok(sk_has('core.signoffs', 'payroll_cutover:PR-101'), 'The chief over Payroll sees the payroll cut-over once the parallel run matches');
select t_ok((my_work_review('core.signoffs', 'payroll_cutover:PR-101') -> 'review' -> 'facts' -> 1 ->> 1) = 'The chief over Payroll signs the cut-over.'
        and (my_work_review('core.signoffs', 'payroll_cutover:PR-101') -> 'review' -> 'rec' -> 'reasons' -> 1 ->> 'text') like 'Payroll''s steps are signed on the K12 Stack website%',
            'Its card says who signs it and why it is on the website');
select sk_as('bo_ap_manager');
select t_ok(not sk_has('core.signoffs', 'payroll_cutover:PR-101'), 'Nobody else sees it');
reset role;
update payroll_register_lines set amount = amount + 1 where code = (select min(code) from payroll_register_lines);
set role authenticated;
select sk_as('bo_finance_chief');
select t_ok(not sk_has('core.signoffs', 'payroll_cutover:PR-101'), 'A difference takes it off the list until it is explained or fixed');
reset role;
update payroll_register_lines set amount = amount - 1 where code = (select min(code) from payroll_register_lines);
set role authenticated;
select t_ok((sign_payroll_cutover('PR-101') ->> 'signed')::boolean and not sk_has('core.signoffs', 'payroll_cutover:PR-101'),
            'Signed on the website, it leaves the list');
reset role;

-- A part of a state report: a manager or above in the department that feeds it signs it, never whoever built the run.
insert into report_collections (id, name, agency, layout_version, source_id, fixture) values ('sk_test_staff', 'Staff report (test)', 'Test agency', '1', 'test', false);
insert into report_collection_feeds (collection, feed_key, department_work, label) values ('sk_test_staff', 'people.staff', 'human_resources', 'Staff part');
insert into report_runs (id, collection, as_of, status, built_by) values ('5a9e0000-0000-4000-8000-0000000000b1', 'sk_test_staff', (:'today')::date, 'Checked', 'd0000000-0000-0000-0000-000000000011');
set role authenticated;
select sk_as('hr_director');
select t_ok(sk_has('core.signoffs', 'state_report:5a9e0000-0000-4000-8000-0000000000b1:people.staff'), 'The HR Director sees the state report''s part HR feeds');
select t_ok(sk_item('core.signoffs', 'state_report:5a9e0000-0000-4000-8000-0000000000b1:people.staff') ->> 'title' = 'Sign: Staff report (test), Staff part'
        and sk_item('core.signoffs', 'state_report:5a9e0000-0000-4000-8000-0000000000b1:people.staff') ->> 'link' = '#/core/reporting', 'titled with the report and its part, opening Reporting');
select t_ok(approval_challenge('core.signoffs', 'state_report:5a9e0000-0000-4000-8000-0000000000b1:people.staff', null, gen_random_uuid()) ->> 'reason'
              = 'That step does not take Face ID on the phone. Open it on the website.', 'The phone takes no Face ID for it');
select sk_as('hr_clerk');
select t_ok(not sk_has('core.signoffs', 'state_report:5a9e0000-0000-4000-8000-0000000000b1:people.staff'), 'The clerk who built the run does not see it');
select sk_as('bo_ap_manager');
select t_ok(not sk_has('core.signoffs', 'state_report:5a9e0000-0000-4000-8000-0000000000b1:people.staff'), 'nor does a manager in another department');
select sk_as('hr_director');
select t_ok((sign_report_part('5a9e0000-0000-4000-8000-0000000000b1', 'people.staff') ->> 'allowed')::boolean
        and not sk_has('core.signoffs', 'state_report:5a9e0000-0000-4000-8000-0000000000b1:people.staff'), 'Signed on the website, it leaves the list');
reset role;
update report_collections set fixture = true where id = 'sk_test_staff';
insert into report_runs (id, collection, as_of, status, built_by) values ('5a9e0000-0000-4000-8000-0000000000b2', 'sk_test_staff', (:'today')::date, 'Checked', 'd0000000-0000-0000-0000-000000000011');
set role authenticated;
select sk_as('hr_director');
select t_ok(not sk_has('core.signoffs', 'state_report:5a9e0000-0000-4000-8000-0000000000b2:people.staff'), 'A test-only collection is never listed');
reset role;

-- ===================================================================== A district without the stack
delete from org_stacks where org_id = current_org() and stack_id = 'learning';
set role authenticated;
select sk_as('hr_employee');
reset role;
update supplemental_agreements set status = 'offered' where id = '5a9e0000-0000-4000-8000-0000000000a2';
set role authenticated;
select t_ok(jsonb_array_length(sk_items('learning.agreements')) = 0, 'A district without Teaching and Learning lists no agreements');
reset role;
