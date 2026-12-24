-- The demo keeps opening once the second sign-in step (0288) is required and its 14 days are over: every demo login is
-- an anonymous session on made-up data and is never asked for a code, in the original or in the demo everybody shares.
-- 0295 moved current_person_id's body, so this and mfa.test.sql check both halves by asking, not by reading the source.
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
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_signature_todos.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_safety.sql
\i supabase/seed/demo_cleanliness.sql
\i supabase/seed/demo_procedures.sql
\i supabase/seed/demo_tickets.sql
\i supabase/seed/demo_facility_rentals_screens.sql
\i supabase/seed/demo_time_off.sql

\set TPL 'a0000000-0000-0000-0000-000000000001'
select set_config('k12.org', :'TPL', false);
-- Required now, for everyone on staff, with no days left to set it up.
insert into org_mfa (org_id, require_groups, enroll_by) values (:'TPL', array['admin', 'all'], null)
  on conflict (org_id) do update set require_groups = excluded.require_groups, enroll_by = null;

create function md_as(p_user uuid) returns void language sql as $$
  select set_config('request.jwt.claim.sub', '', false),
         set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'is_anonymous', true, 'aal', 'aal1')::text, false) $$;

insert into auth.users (id, is_anonymous) select md5('md' || key)::uuid, true from demo_personas;
insert into demo_sessions (auth_user_id, persona) select md5('md' || key)::uuid, key from demo_personas where person is not null;
create temp table md_out (persona text, person uuid, says jsonb);
do $$
declare p text;
begin
  for p in select key from demo_personas where person is not null order by key loop
    perform md_as(md5('md' || p)::uuid);
    insert into md_out values (p, current_person_id(), check_sign_in());
  end loop;
end $$;
select t_ok((select count(*) from md_out) >= 80, 'Every staff demo login was asked: ' || (select count(*) from md_out));
select t_ok(not exists (select 1 from md_out where person is null or not (says ->> 'allowed')::boolean or says ? 'mfa'),
            'None is asked for a second sign-in step: '
            || coalesce((select string_agg(persona, ', ') from md_out where person is null or not (says ->> 'allowed')::boolean or says ? 'mfa'), 'none stopped'));

-- The way a visitor really opens it: start_demo puts them in today's demo. The strictest rule is copied or not; it doesn't matter.
create temp table md_box (persona text, reply jsonb, person uuid, level int, says jsonb);
grant all on md_box to authenticated;
set role authenticated;
do $$
declare p text; r jsonb; o uuid;
begin
  foreach p in array array['supt_work_orders', 'pay_manager', 'wo_director', 'campus_teacher'] loop
    perform md_as(md5('md' || 'wo_director')::uuid);
    r := start_demo(p);
    insert into md_box values (p, r, current_person_id(), current_level(), check_sign_in());
  end loop;
end $$;
reset role;
select t_ok(_mfa_fresh(), 'A screen that asks real staff for a fresh code opens for a demo visitor');
do $$ begin update org_mfa set require_groups = '{}' where org_id = (select id from organizations where shared); raise exception 'FAIL - a visitor turned it off';
exception when raise_exception then if sqlerrm like 'FAIL%' then raise; end if; raise notice 'ok - and no visitor can change the rule for everybody else'; end $$;
select set_config('request.jwt.claims', '', false) \g /dev/null
update org_mfa set enroll_by = null, require_groups = array['admin', 'all'];
select t_ok((select count(*) from md_box) = 4 and not exists (select 1 from md_box where not (reply ->> 'allowed')::boolean or person is null
              or not (says ->> 'allowed')::boolean or says ? 'mfa'),
            'A visitor opens the demo as a superintendent, a payroll manager, a director and a teacher, one after another, and is never asked for a code');
set role authenticated;
select md_as(md5('md' || 'wo_director')::uuid) \g /dev/null
select t_ok(current_person_id() is not null, 'and stays signed in once every district requires it at once');
reset role;
