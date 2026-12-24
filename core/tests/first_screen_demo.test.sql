-- 0563: the to-do list at a realistic size, leaving the demo, and the demo staying awake.
-- The limits count pages read, which is the same on any computer. Before 0353 the largest list read over 17,000.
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
\set TPL 'a0000000-0000-0000-0000-000000000001'
insert into auth.users (id, is_anonymous) values ('00000000-0000-0000-0000-0000000000e1', true), ('00000000-0000-0000-0000-0000000000e2', true);
create function pg_temp.visit(p_n int, p_persona text) returns jsonb language plpgsql as $$
begin
  perform set_config('request.jwt.claims', format('{"sub":"00000000-0000-0000-0000-0000000000e%s","is_anonymous":true}', p_n), false);
  return start_demo(p_persona);
end $$;
create function pg_temp.pages(p_call text) returns bigint language plpgsql as $$
declare j json; begin
  execute 'explain (analyze, buffers, timing off, format json) select ' || p_call into j;
  return (j -> 0 -> 'Plan' ->> 'Shared Hit Blocks')::bigint + (j -> 0 -> 'Plan' ->> 'Shared Read Blocks')::bigint;
end $$;

-- ===== The to-do list, with the demo district and seven copies of it in the database =====
select ops.copy_demo(:'TPL') from generate_series(1, 6) \g /dev/null
select ops.reset_demo() \g /dev/null
select pg_temp.visit(1, 'bo_finance_chief') ->> 'sandbox' as box1 \gset
select pg_temp.visit(2, 'bo_finance_chief') \g /dev/null
select set_config('request.jwt.claims', '', false) \g /dev/null
analyze;
select t_ok((select count(*) from organizations) = 8, 'Eight districts are in the database');
create temp table lists (persona text, pages bigint, ms numeric, reply jsonb);
grant all on lists to public;
-- One statement per list, as the website and the app ask for it: the first one also reads the database's own catalog
select format('select pg_temp.visit(1, %L); set role authenticated; insert into lists (persona, reply) select %L, my_work(); update lists set pages = pg_temp.pages(''my_work()'') where persona = %L; reset role;', key, key, key)
  from demo_personas order by key \gexec
select t_ok((select count(*) filter (where (reply ->> 'allowed')::boolean) > 90 from lists)
            and (select array_agg(persona order by persona) from lists where not (reply ->> 'allowed')::boolean) = '{core,family_parent,fr_renter,student_high}', 'Every demo staff person gets a list, and nobody else does');
select t_ok((select max(pages) from lists) < 12000, 'No list reads more than 12,000 pages (the largest: ' || (select persona || ', ' || pages from lists order by pages desc limit 1) || ')');
select t_ok((select avg(pages) from lists) < 5500, 'and they read less than 5,500 on average (now ' || (select round(avg(pages)) from lists) || ')');
select t_ok((select (reply ->> 'count')::int from lists where persona = 'bo_finance_chief') > 10, 'The Finance chief''s list is a long one');

-- ===== Whether access has ended is remembered for one request, and never longer than it is true =====
select id as someone from people where org_id = :'TPL' and active and level = 1 order by full_name limit 1 \gset
create function pg_temp.ended(p uuid) returns text language plpgsql as $$
declare a text; b text; c text; begin
  perform set_config('k12.org', (select org_id::text from people where id = p), true);
  a := _access_state(p);
  update people set active = false where id = p; b := _access_state(p);
  update people set active = true where id = p; c := _access_state(p);
  return concat_ws('|', a is not distinct from c, b is not distinct from _access_state_now(p) or b is distinct from a);
end $$;
select t_ok((select bool_and(_access_state(id) is not distinct from _access_state_now(id)) from people), 'The remembered answer is the rule''s own, for everyone');
select t_ok(pg_temp.ended(:'someone') like 't|%', 'A person switched off and on again inside one request is seen each time');

-- ===== Leaving the demo =====
select pg_temp.visit(1, 'wo_director') ->> 'sandbox' as box \gset
select t_ok(:'box' = :'box1', 'A visitor stays in the same demo while they switch roles');
set role authenticated;
select t_ok(t_allowed(reset_sandbox()), 'A visitor goes back to the list of people');
select t_ok(current_org() is null and current_person_id() is null and not exists (select 1 from people) and not exists (select 1 from organizations), 'They can read nothing of it any more');
select t_ok(not t_allowed(choose_organization(:'box1')), 'or choose it for themselves');
reset role;
select set_config('request.jwt.claims', '', false) \g /dev/null

-- ===== The demo stays awake =====
select count(*) as audit_before from audit_log \gset
select ops.keep_demo_warm() as woke \gset
select t_ok(:'woke' ~ '^read [1-9][0-9]* to-dos$', 'The job reads one list (' || :'woke' || ')');
select t_ok((select count(*) from audit_log) = :audit_before and coalesce(current_setting('k12.org', true), '') = '' and current_person_id() is null, 'It writes nothing and stays signed in as nobody');
set role authenticated;
do $$ declare f text; begin
  foreach f in array array['select ops.keep_demo_warm()', 'select ops.clear_demo_copy()', 'select _access_state_now(null)', 'select _fact_put(''person'', null)'] loop
    begin execute f; raise exception 'FAIL - a visitor ran %', f;
    exception when insufficient_privilege then raise notice 'ok - A visitor can''t run %', f; end;
  end loop;
end $$;
reset role;
update organizations set kind = 'district' where id = :'TPL';
select t_ok(ops.keep_demo_warm() = 'no demo here', 'A server with no demo district does none of this');
