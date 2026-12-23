-- The Dashboard with the whole demo district behind it: nobody's is blank, the numbers are the right people's, and a
-- person sees only their own work and totals. Also run with every stack's data taken away, as in a new district.
-- Run: core/tests/run.sh core/tests/goal_dashboards_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_learning_screens.sql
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
\i supabase/seed/demo_contracts.sql
\i supabase/seed/demo_time_off.sql
\i supabase/seed/demo_time_pay.sql
\i supabase/seed/demo_leaving.sql
\i supabase/seed/demo_architects.sql
\i supabase/seed/demo_goals.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

-- Every active employee's Dashboard, read as that person
create table t_dash (person uuid primary key, name text, title text, level int, m jsonb);
do $$
declare p record; u uuid;
begin
  for p in select * from people where active and level between 1 and 6 and org_id = 'a0000000-0000-0000-0000-000000000001' loop
    u := coalesce(p.auth_user_id, gen_random_uuid());
    if p.auth_user_id is null then
      insert into auth.users (id) values (u);
      update people set auth_user_id = u where id = p.id;
    end if;
    perform set_config('request.jwt.claim.sub', u::text, false);
    insert into t_dash values (p.id, p.full_name, p.title, p.level, my_measures());
  end loop;
end $$;
create view t_item as select d.person, d.name, d.title, d.level, x, x ->> 'id' as id, (x ->> 'shown')::boolean as shown from t_dash d cross join lateral jsonb_array_elements(d.m -> 'items') x;
create function t_has(p_title text, p_id text) returns boolean language sql as $$ select exists (select 1 from t_item where title = p_title and id = p_id) $$;

select t_ok((select count(*) from t_dash) >= 85, 'Every active employee of the demo district was asked');
select t_ok(not exists (select 1 from t_dash where jsonb_array_length(m -> 'unavailable') > 0), 'Every stack answered for every one of them');
select t_ok((select min(n) from (select person, count(*) filter (where shown) as n from t_item group by 1) z) >= 3, 'No Dashboard is blank: everyone has at least three measures');
select t_ok((select max(n) from (select person, count(*) filter (where shown) as n from t_item where level in (4, 5) group by 1) z) <= 10
        and (select min(n) from (select person, count(*) filter (where shown) as n from t_item where level in (4, 5) group by 1) z) = 9, 'Each chief and the superintendent start with nine, and never more than ten');
select t_ok(not exists (select 1 from t_item where shown and not exists (select 1 from jsonb_array_elements((select m from t_dash where t_dash.person = t_item.person) -> 'goals') g where g ->> 'key' = x ->> 'goal')), 'Each measure shown serves a goal that is on the same page');
select t_ok(not exists (select 1 from t_item where not (x ->> 'has')::boolean and (x ->> 'value' <> 'None yet' or not x ? 'waiting')), 'A measure with nothing to count says so and never shows a made-up zero');
select t_ok(not exists (select 1 from t_dash where jsonb_array_length(m -> 'goals') = 0), 'Everyone''s page has a goal on it');

-- the right people
select t_ok(t_has('Teacher, Grade 3', 'learning.classes:my_on_time') and not t_has('Teacher, Grade 3', 'learning.campus:on_time'), 'A teacher sees their own grading, not the campus''s');
select t_ok(t_has('Principal, Riverbend Elementary', 'student.attendance:rate') and not t_has('Principal, Riverbend Elementary', 'learning.classes:my_on_time'), 'A principal sees the campus and no teacher''s number');
select t_ok(t_has('Custodian, Lakeview Middle', 'facilities.cleanliness:my_campus'), 'A custodian sees how clean their campus is');
select t_ok(t_has('Bus Driver', 'transportation.buses:my_pretrips') and not t_has('Director of Transportation', 'transportation.buses:my_pretrips'), 'A driver sees their own inspections; the Director does not see one person''s');
select t_ok(t_has('Substitute', 'employee.subs:my_days') and not t_has('Teacher, Grade 3', 'employee.subs:my_days'), 'A substitute sees the days they covered');
select t_ok(t_has('Instructional Coach', 'elevate.growth:my_coached') and not t_has('Instructional Coach', 'elevate.growth:goals'), 'A coach sees their own visits and no appraisal total');
select t_ok(t_has('Superintendent', 'planning.objectives:objective/' || (select id from pf_objectives where statement ~ 'attendance rate' limit 1)), 'The superintendent sees the improvement plan''s objectives');
select t_ok(not exists (select 1 from t_item where title ~ 'System Architect' and id !~ '^core\.setup:'), 'The System Architect sees the setup only');
select t_ok(not exists (select 1 from t_item where id ~ '^finance\.payables' and title ~ 'Teacher|Bus|Custodian|Substitute|Principal'), 'Nobody at a campus is shown Accounts Payable''s totals');

-- nobody can be picked out
select t_ok(not exists (select 1 from t_dash d join people o on o.id <> d.person and o.active and o.org_id = 'a0000000-0000-0000-0000-000000000001'
                         where position(regexp_replace(o.full_name, ' \(synthetic\)', '') in (d.m - 'goals')::text) > 0 and length(o.full_name) > 6), 'No other employee is named on anyone''s Dashboard');
select t_ok(not exists (select 1 from t_dash d, students s where position(s.first_name || ' ' || s.last_name in d.m::text) > 0), 'and no student is');
select t_ok(not exists (select 1 from t_item where x ->> 'scope' = 'me' and x ? 'who'), 'A person''s own number is labeled with no one else''s name');
select t_ok(not exists (select 1 from t_item where id ~ '^(student\.attendance|learning\.campus):(rate|district|on_time|turned_in)$' and x ->> 'value' ~ ' of [0-9]$'), 'A total about students never rests on fewer than ten');

-- the goals and targets of the demo
select t_ok(exists (select 1 from t_item where title = 'Director of Maintenance' and id = 'facilities.work:on_time' and x ->> 'target' = '85%'), 'The Director of Maintenance sees the target the district set');
select t_ok(exists (select 1 from t_dash d, jsonb_array_elements(d.m -> 'goals') g where d.title = 'Director of Maintenance' and g ->> 'key' = 'facilities.ready' and g ->> 'serves' = 'Every day counts'), 'and which district priority the goal carries out');

-- a new district: the same people and stacks, with nothing recorded yet
do $$
declare p record; m jsonb; n int;
begin
  delete from attendance where true; delete from submissions where true; update work_orders set completed_at = null, status = 'Open' where false;
  for p in select * from people where title in ('Teacher, Grade 3', 'Principal, Riverbend Elementary', 'Attendance Clerk, Riverbend Elementary') and active loop
    perform set_config('request.jwt.claim.sub', p.auth_user_id::text, false);
    m := my_measures();
    select count(*) into n from jsonb_array_elements(m -> 'items') x where (x ->> 'shown')::boolean;
    if n < 3 or m -> 'unavailable' <> '[]' then raise exception 'FAIL - %: % shown, %', p.full_name, n, m -> 'unavailable'; end if;
  end loop;
end $$;
select t_ok(true, 'With student work and attendance taken away, the pages still have their measures');
