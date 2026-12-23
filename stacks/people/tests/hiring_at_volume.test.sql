-- Hiring at volume (0574): asking for a position, the money, the vacancy it makes; the money check on a posting; many applicants
-- changed at once; an offer outside the posted pay; and the two sheets that bring open jobs and past applicants from another system.
\i stacks/people/tests/hr_group_setup.sql
\set CASH '00000000-0000-0000-0000-000000000029'
reset role;
insert into auth.users (id) values (:'CASH'); insert into people (id, auth_user_id, full_name, title, level, employee_id) values (:'CASH', :'CASH', 'Cass Payables', 'AP Manager', 3, 'E-29');
insert into role_assignments (person_id, department_id, role, supervisor) values (:'CASH', dept_for('accounts_payable'), 'Manager', :'CHRO');
update settings set value = 'true' where org_id = :'A' and key = 'hr_budget_check';
select key as acct from records where org_id = :'A' and kind = 'account_code' order by key limit 1 \gset
set role authenticated;

-- ===== Asking for a position =====
select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(request_position('{"title":"Aide","why":"More hands"}')), 'A teacher does not ask for a position');
select pg_temp.as_(:'PRIN');
select t_ok(not t_allowed(request_position('{"title":"Teacher"}')) and not t_allowed(request_position('{"title":"Teacher","why":"x","how_many":"900"}')) and not t_allowed(request_position('{"title":"Teacher","why":"x","fte":"two"}')), 'It says why, for a number of people that makes sense');
select set_config('my.r', request_position('{"title":"Teacher, Grade 4","why":"Two more sections","how_many":"2","pay_grade":"Teacher scale","calendar_code":"187SEP"}') ->> 'id', false) <> '' as made;
select t_ok(shared_screen('campus', 'Staffing')::text ~ 'Waiting on the business office', 'A principal asks, and sees where it is');
select t_ok(not t_allowed(fund_position(current_setting('my.r')::uuid, true, :'acct')), 'but does not answer for the money');
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(decide_position(current_setting('my.r')::uuid, true, 'T-NEW')), 'Human Resources waits for the business office');
select pg_temp.as_(:'CASH');
select t_ok(shared_screen('business_office', 'Positions to fund', null, null, true)::text ~ 'Two more sections' and not shared_screen('business_office', 'Positions to fund')::text ~ 'fund_position', 'The business office sees it, and answers on the website');
select t_ok(not t_allowed(fund_position(current_setting('my.r')::uuid, true)) and not t_allowed(fund_position(current_setting('my.r')::uuid, false)) and t_allowed(fund_position(current_setting('my.r')::uuid, true, :'acct', 'In the staffing plan')), 'Yes names the account, and no says why');
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(decide_position(current_setting('my.r')::uuid, true, 't-new')), 'Human Resources says yes');
select t_ok((select count(*) = 2 and bool_and(status = 'Vacant' and pay_grade = 'Teacher scale' and account is not null) from positions where code like 'T-NEW-%'), 'Two vacant positions, with their pay grade and account');
select t_ok(not t_allowed(decide_position(current_setting('my.r')::uuid, true, 'T-MORE')), 'once');

-- ===== A posting waits for the money too =====
select pg_temp.as_(:'SPEC');
select set_config('my.j', save_posting(null, '{"title":"Teacher, Grade 4","category":"Teaching","position_code":"T-NEW-01","salary_min":"58000","salary_max":"66000","summary":"Teach grade 4.","duties":"Teach grade 4.","qualifications":"A certificate."}'::jsonb || jsonb_build_object('hiring_manager', :'PRIN')) ->> 'id', false) <> '' as made;
select t_ok(t_allowed(submit_posting(current_setting('my.j')::uuid)), 'A specialist sends a posting for approval');
select pg_temp.as_(:'DIR');
select t_ok(approve_posting(current_setting('my.j')::uuid) ->> 'reason' ~ 'business office', 'which waits for the business office');
select pg_temp.as_(:'CASH');
select t_ok(t_allowed(fund_position(current_setting('my.j')::uuid, true)), 'The money is there');
select pg_temp.as_(:'SPEC');
select save_posting(current_setting('my.j')::uuid, '{"title":"Teacher, Grade 4","category":"Teaching","position_code":"T-NEW-01","salary_min":"58000","salary_max":"67000","summary":"Teach grade 4.","duties":"Teach grade 4.","qualifications":"A certificate."}'::jsonb || jsonb_build_object('hiring_manager', :'PRIN'));
select pg_temp.as_(:'DIR'); select t_ok(approve_posting(current_setting('my.j')::uuid) ->> 'reason' ~ 'business office', 'When its pay changes, the money is checked again');
select pg_temp.as_(:'SPEC');
select save_posting(current_setting('my.j')::uuid, '{"title":"Teacher, Grade 4","category":"Teaching","position_code":"T-NEW-01","salary_min":"58000","salary_max":"66000","summary":"Teach grade 4.","duties":"Teach grade 4.","qualifications":"A certificate."}'::jsonb || jsonb_build_object('hiring_manager', :'PRIN'));
select pg_temp.as_(:'CASH'); select t_ok(t_allowed(fund_position(current_setting('my.j')::uuid, true)), 'and it is there');
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(approve_posting(current_setting('my.j')::uuid)), 'and it goes up');

-- ===== Sixty applicants =====
reset role;
insert into applications (org_id, app_no, posting, snapshot, status, knockout) select :'A', 'A-2020-' || lpad(n::text, 5, '0'), current_setting('my.j')::uuid, jsonb_build_object('full_name', 'Applicant ' || n, 'email', 'a' || n || '@example.com'), 'Submitted', n <= 5 from generate_series(1, 60) n;
set role authenticated;
select pg_temp.as_(:'SPEC');
select t_ok(shared_screen('hr', 'Hiring desk')::text ~ '60 to screen' and jsonb_array_length(shared_screen('hr', 'Hiring desk', current_setting('my.j')) #> '{sections,0,rows}') = 60, 'The desk counts them and opens them');
select t_ok(not t_allowed(change_applicants(current_setting('my.j')::uuid, 'Submitted', 'no', 4, 'Not selected', 'No certificate')), 'If the list changed since it was opened, nothing happens');
select t_ok(not t_allowed(change_applicants(current_setting('my.j')::uuid, 'Submitted', 'no', 5, 'Not selected')), 'Turning people down takes a reason for the record');
select t_ok(change_applicants(current_setting('my.j')::uuid, 'Submitted', 'no', 5, 'Not selected', 'No certificate') ->> 'done' = '5', 'Five who said no to a must-have are closed together');
select t_ok(change_applicants(current_setting('my.j')::uuid, 'Submitted', '', 55, 'Manager review') ->> 'done' = '0', 'Nobody skips the screen for minimum qualifications');
select t_ok(change_applicants(current_setting('my.j')::uuid, 'Submitted', '', 55, 'Meets the minimum') ->> 'done' = '55' and change_applicants(current_setting('my.j')::uuid, 'HR screening', '', 55, 'Meets the minimum') ->> 'say' ~ '^0 applicants changed. 55 were that way already' and change_applicants(current_setting('my.j')::uuid, 'HR screening', 'meets', 55, 'Manager review') ->> 'done' = '55', 'Fifty-five are screened, then moved on');
select t_ok(not t_allowed(change_applicants(current_setting('my.j')::uuid, 'Not selected', '', 5, 'Manager review')), 'A finished one is opened by itself');
select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(change_applicants(current_setting('my.j')::uuid, 'Manager review', '', 55, 'Interview')) and not t_allowed(shared_screen('hr', 'Hiring desk')), 'and nobody outside Human Resources does any of it');

-- ===== An offer outside the posted pay =====
reset role; update applications set status = 'Recommended', meets_minimum = true where app_no = 'A-2020-00010'; update settings set value = '0' where org_id = :'A' and key = 'hr_min_references';
insert into application_affidavits (application, answers, signed_name, reviewed_by, reviewed_at) select id, '{}', 'Applicant 10', :'SPEC', now() from applications where app_no = 'A-2020-00010' on conflict do nothing;
select id as ap from applications where app_no = 'A-2020-00010' \gset
set role authenticated;
select pg_temp.as_(:'MONA');
select t_ok(make_offer(:'ap', 71000, current_date + 30, current_date + 7) ->> 'reason' ~ 'outside the posted pay' and make_offer(:'ap', 71000, current_date + 30, current_date + 7, 'Fourteen years') ->> 'waiting' = 'true', 'An offer above the posted pay says why, and waits');
select t_ok((select status = 'Recommended' and offer is null and offer_waiting ->> 'why' = 'Fourteen years' from applications where id = :'ap'), 'The candidate sees nothing yet');
select t_ok(not t_allowed(answer_offer_request(:'ap', true)), 'Its maker does not approve it');
select move_application(:'ap', 'References', 'One more call');
select t_ok((select status = 'References' and offer_waiting is null from applications where id = :'ap'), 'Moved back a stage, the offer that waited goes away');
reset role; update applications set status = 'Recommended', person = :'DIR' where id = :'ap'; set role authenticated; select pg_temp.as_(:'MONA');
select t_ok(make_offer(:'ap', 71000, current_date + 30, current_date + 7, 'Fourteen years') ->> 'waiting' = 'true', 'It is made again');
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(answer_offer_request(:'ap', true)) and not my_work()::text ~ 'offer outside the posted pay', 'Nobody approves an offer to themselves, or is asked to');
reset role; update applications set person = null where id = :'ap'; set role authenticated;
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(answer_offer_request(:'ap', false)) and t_allowed(answer_offer_request(:'ap', true)), 'A second person does, or says why not');
select t_ok((select status = 'Offer' and offer ->> 'salary' = '71000' and not offer ? 'why' and offer_waiting is null from applications where id = :'ap'), 'and then it goes, without the reason');

-- ===== From another system =====
select pg_temp.as_(:'SPEC');
select t_ok(import_rows('open_postings', '[{"old_number":"REQ-77","title":"Bus driver","category":"Transportation","openings":"5","campus":"RBE"}]', true) ->> 'status' = 'Committed', 'Open jobs load');
select t_ok((select status = 'Pending approval' and old_number = 'REQ-77' from job_postings where title = 'Bus driver'), 'and wait: a sheet posts nothing by itself');
select pg_temp.as_(:'CASH'); select fund_position((select id from job_postings where old_number = 'REQ-77'), true);
select pg_temp.as_(:'DIR'); select t_ok(approve_posting((select id from job_postings where old_number = 'REQ-77')) ->> 'reason' ~ 'hiring manager' and approve_loaded_postings((select file from job_postings where old_number = 'REQ-77')) ->> 'say' ~ '0 jobs posted. 1 left', 'and one with no hiring manager, or nothing to read about the job, isn''t posted');
select pg_temp.as_(:'SPEC');
select t_ok(import_rows('past_applicants', '[{"job":"REQ-77","name":"Ana Sample","email":"ana@example.com","status":"Submitted","applied_on":"2026-11-01"},{"job":"REQ-99","name":"Bo Sample","email":"bo@example.com"}]', false)::text ~ 'REQ-99', 'A past applicant names the job, by its old number');
select t_ok(import_rows('past_applicants', '[{"job":"REQ-77","name":"Ana Sample","email":"ana@example.com","status":"Submitted","applied_on":"2026-11-01"}]', true) ->> 'status' = 'Committed' and import_rows('past_applicants', '[{"job":"REQ-77","name":"Ana Sample","email":"ana@example.com","years":"4","status":"Submitted","applied_on":"2026-11-01"}]', true) ->> 'status' = 'Committed', 'and loading it twice');
select t_ok((select count(*) = 1 and max(snapshot ->> 'years_experience') = '4' from applications a join job_postings j on j.id = a.posting where j.old_number = 'REQ-77'), 'keeps one application, brought up to date');
