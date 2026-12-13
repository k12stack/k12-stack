-- Employee Stack (0061-0066, 0096): authority, the organization wall, and a campus employee's day.
-- Runs on the demo district, through the same sandbox and personas a visitor uses (work order 2026-12-01, task 5).
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\set V '00000000-0000-0000-0000-0000000000f1'
insert into auth.users (id, is_anonymous) values (:'V', true);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","is_anonymous":true}', false);

select start_demo('campus_teacher') as s \gset
select t_ok(t_allowed(:'s'::jsonb), 'A teacher opens the Employee Stack in a private sandbox');
select :'s'::jsonb ->> 'sandbox' as box \gset
select t_ok(my_day() is not null, 'My day answers for the teacher');
select t_ok(jsonb_array_length(my_day() -> 'favorites') = 1, 'Her favorite substitute is listed once');
select id as ab from absences where status = 'Requested' limit 1 \gset
select t_ok(:'ab' is not null, 'An absence is waiting for approval');

-- 1. A teacher cannot approve an absence
select t_ok(not t_allowed(approve_absence(:'ab'::uuid)), 'The teacher cannot approve an absence');

-- 2. The wall
select t_ok((select count(*) from absences) > 0 and (select count(*) from absences where org_id <> current_org()) = 0,
  'The teacher sees this sandbox''s absences and no other district''s');

-- 3. The principal does the work
select start_demo('campus_principal') as s2 \gset
select t_ok(campus_overview() is not null, 'The principal''s campus overview answers');

reset role;
select t_ok(exists (select 1 from audit_log where org_id = :'box' and outcome = 'Denied'), 'The teacher''s refusal is in the sandbox''s audit log');

-- A favorite substitute is on a list once (0225), however often the demo district is loaded
\i supabase/seed/demo_campus.sql
select t_ok((select count(*) from sub_favorites where org_id = 'a0000000-0000-0000-0000-000000000001') = 4
        and not exists (select 1 from sub_favorites group by org_id, sub, owner_person, campus having count(*) > 1),
  'Loading the demo district again adds no second copy of a favorite');
do $$ begin
  insert into sub_favorites (sub, owner_person, org_id)
  select sub, owner_person, org_id from sub_favorites where owner_person is not null limit 1;
  perform t_ok(false, 'The same substitute cannot be a person''s favorite twice');
exception when unique_violation then perform t_ok(true, 'The same substitute cannot be a person''s favorite twice'); end $$;

-- The employee file is for every staff member, not only campus roles (role home order, task 7): my day answers a
-- maintenance director, with empty sections where Human Resource holds no record for them
set role authenticated;
select start_demo('wo_director') as s9 \gset
select t_ok(t_allowed(my_day()) and my_day() ? 'stubs' and my_day() ? 'leave' and my_day() ? 'training' and jsonb_array_length(my_day() -> 'roles') = 0,
  'My day answers for someone with no campus role');
reset role;
