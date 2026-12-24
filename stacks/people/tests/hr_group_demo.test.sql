-- The demo district's hiring, contracts, pay plans, service records and job descriptions (0570 to 0575): each person's screen opens with
-- something on it, on the website and the phone, and a visitor's own copy has all of it.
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
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_business_screens.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_elevate_screens.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_grants_plans.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_signature_todos.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_safety.sql
\i supabase/seed/demo_cleanliness.sql
\i supabase/seed/demo_procedures.sql
\i supabase/seed/demo_work_orders.sql
\i supabase/seed/demo_tickets.sql
\i supabase/seed/demo_facility_rentals_screens.sql
\i supabase/seed/demo_rentals_transfers.sql
\i supabase/seed/demo_forms.sql
\i supabase/seed/demo_checkout.sql
\i supabase/seed/demo_order_lines.sql
\i supabase/seed/demo_time_off.sql
\i supabase/seed/demo_contracts.sql
\i supabase/seed/demo_time_pay.sql
\i supabase/seed/demo_leaving.sql
\i supabase/seed/demo_architects.sql
\i supabase/seed/demo_help_desk.sql
\i supabase/seed/demo_board_desk.sql
\i supabase/seed/demo_attendance_follow_up.sql
\i supabase/seed/demo_assets_checks.sql
\i supabase/seed/demo_records_release.sql
\i supabase/seed/demo_counsel.sql
\i supabase/seed/demo_goals.sql
\i supabase/seed/demo_forecast.sql
\i supabase/seed/demo_sites.sql
\i supabase/seed/demo_capital.sql
\i supabase/seed/demo_areas.sql
\i supabase/seed/demo_bids.sql
\i supabase/seed/demo_family.sql
\i supabase/seed/demo_hr_group.sql
insert into auth.users (id, is_anonymous) values ('00000000-0000-0000-0000-0000000000e1', true);
create function pg_temp.as_(p text) returns text language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","is_anonymous":true}', false);
  return start_demo(p) ->> 'sandbox';
end $$;
create function look(p text) returns text language plpgsql security definer set search_path = public as $$ declare r text; begin execute 'select (' || p || ')::text' into r; return r; end $$;
grant execute on function look(text) to authenticated;
create function pg_temp.opens(p_persona text, p_stack text, p_screen text) returns boolean language sql as $$
  select pg_temp.as_(p_persona) is not null and t_allowed(shared_screen(p_stack, p_screen, null, null, true)) and jsonb_path_exists(shared_screen(p_stack, p_screen), '$.sections[*].rows[*]') $$;
select t_ok(pg_temp.opens(p, s, n), p || ' opens ' || n || ' with something on it') from (values ('hr_director', 'hr', 'Hiring desk'), ('hr_director', 'hr', 'Job descriptions'), ('hr_director', 'hr', 'Contracts'), ('hr_director', 'hr', 'Pay plans'), ('hr_director', 'hr', 'Service records'), ('hr_specialist', 'hr', 'Hiring desk'), ('hr_clerk', 'hr', 'Service records'), ('campus_teacher', 'campus', 'My job'), ('campus_custodian', 'campus', 'My job'), ('campus_principal', 'campus', 'Staffing'), ('bo_ap_manager', 'business_office', 'Positions to fund')) x(p, s, n);
select t_ok(not t_allowed(shared_screen('hr', 'Contracts')) and not t_allowed(shared_screen('hr', 'Pay plans')), 'The business office does not open Human Resources'' screens');

-- ===== In a visitor's own copy =====
select pg_temp.as_('hr_director') as box \gset
set role authenticated;
select t_ok(:'box' <> 'a0000000-0000-0000-0000-000000000001' and shared_screen('hr', 'Hiring desk')::text ~ 'Nadia Farrow', 'A visitor has their own copy, with the offer that waits');
select t_ok(t_allowed(answer_offer_request(look('select id from applications where org_id = current_org() and offer_waiting is not null')::uuid, true)), 'The director approves it');
select t_ok(t_allowed(approve_job_description(look('select id from job_descriptions where org_id = current_org() and code = ''JD-CUST''')::uuid)), 'and the rewritten custodian description');
select t_ok(look('select count(*) = count(distinct (job_description, version)) and bool_and(exists (select 1 from job_descriptions d where d.id = v.job_description and d.org_id = v.org_id)) from job_description_versions v where org_id = current_org()') = 'true', 'Each copy keeps its own versions');
select t_ok(look('select bool_and(exists (select 1 from pay_stipends s where s.id = any (p.stipends) and s.org_id = p.org_id)) from pay_placements p where p.org_id = current_org() and cardinality(p.stipends) > 0') = 'true', 'and its own stipends');
reset role;
select pg_temp.as_('campus_teacher') as box2 \gset
set role authenticated;
select t_ok(jsonb_path_exists(shared_screen('campus', 'My job'), '$.actions[*] ? (@.call == "answer_my_contract")'), 'The teacher''s contract waits for a signature');
select t_ok(t_allowed(answer_my_contract(look('select id from contract_choices where org_id = current_org() and person = current_person_id()')::uuid, 'Demo Teacher')), 'and is signed');
reset role;
select pg_temp.as_('bo_ap_manager') as box3 \gset
set role authenticated;
select t_ok(jsonb_path_exists(shared_screen('business_office', 'Positions to fund', null, null, true), '$.sections[*].rows[*].actions[*]') and not jsonb_path_exists(shared_screen('business_office', 'Positions to fund'), '$.sections[*].rows[*].actions[*]'), 'The money is answered for on the website; the phone shows it');
reset role;
