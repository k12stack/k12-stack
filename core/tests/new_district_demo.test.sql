-- A district that signs up where the demo is loaded copies its settings, never its answers (0352). A seed file that answers a
-- new setting for the demo fails here until the setting is added to _settings_start_unanswered().
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
create temp table before_demo as select key, value from settings where org_id = 'a0000000-0000-0000-0000-000000000001';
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
\i supabase/seed/demo_everyday_grading.sql
\i supabase/seed/demo_groups_and_behind.sql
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
\i supabase/seed/demo_contracts.sql
\i supabase/seed/demo_time_off.sql
\i supabase/seed/demo_time_pay.sql
\i supabase/seed/demo_leaving.sql
\i supabase/seed/demo_architects.sql
\i supabase/seed/demo_help_desk.sql
\i supabase/seed/demo_board_desk.sql
\i supabase/seed/demo_attendance_follow_up.sql
\i supabase/seed/demo_assets_checks.sql
\i supabase/seed/demo_records_release.sql
\i supabase/seed/demo_counsel.sql

create temp table demo_was as select key, value from settings where org_id = 'a0000000-0000-0000-0000-000000000001';
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values ('10000000-0000-0000-0000-0000000000a1', 'gina@smalltown-isd.example', now(), false);
select set_config('k12.org', '', false), set_config('request.jwt.claims', '{"sub":"10000000-0000-0000-0000-0000000000a1","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"gina@smalltown-isd.example","user_metadata":{"full_name":"Gina Ortiz"}}', false);
set role authenticated;
select t_ok(t_allowed(create_organization('Smalltown ISD', '{campus,hr,business_office,governance}', true)), 'A district signs up beside the demo');
select t_ok(t_allowed(name_cfo('Fay Chief', 'cfo@smalltown-isd.example')), 'and names its CFO');
reset role;
select t_ok(coalesce(string_agg(s.key, ', '), '') = '', 'Its settings start as the migrations wrote them, not as the demo answered them: ' || coalesce(string_agg(s.key, ', '), 'none differ'))
  from settings s join before_demo b on b.key = s.key join organizations o on o.id = s.org_id
 where o.slug = 'smalltown-isd' and s.value is distinct from b.value and s.key not in ('district_name', 'district_short', 'demo_mode', 'departments');
select t_ok(not exists (select 1 from settings s join demo_was d on d.key = s.key where s.org_id = 'a0000000-0000-0000-0000-000000000001' and s.value is distinct from d.value),
  'and signing up changes nothing in another district: its name and its demo logins stay');
select t_ok((select count(*) from settings s join organizations o on o.id = s.org_id where s.key = 'district_name' and s.value = '"Smalltown ISD"') = 1, 'Only the new district takes the new name');
