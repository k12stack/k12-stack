-- The Employee Stack screens on the phone (migration 0291), on the demo district: My day, My HR, Absences, Subs, Staff,
-- Access, Sub jobs, My schedule and My profile. Who gets each one in my_app_areas() follows the website's menu (a
-- substitute gets the sub screens only; Subs, Staff and Access by capability); the three new readers return what the
-- website reads from tables, refuse someone the website wouldn't show them to, and the website's own readers the phone
-- reuses still answer only for the person's own work.
-- Run from the repo root, on a database with 0291 applied:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/campus_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('cp4' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('cp4' || key)::uuid, key from demo_personas where person is not null;
create function cp4_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('cp4' || p_persona)::uuid::text, false) $$;
-- The person's Employee Stack screens (this migration's nine), by their website menu name, in menu order.
create function cp4_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by (s ->> 'sort')::int), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
   where s ->> 'stack' = 'campus' and s ->> 'screen' <> 'Signatures' $$;
-- What the district holds, counted as the test's owner.
create function cp4_count(p_sql text) returns bigint language plpgsql security definer as $$
declare n bigint;
begin
  execute 'select count(*) from (' || p_sql || ') x' into n;
  return n;
end $$;
grant execute on function cp4_as(text), cp4_screens(), cp4_count(text) to authenticated;

-- ===================================================================== registration
select t_ok((select count(*) from app_screens where stack = 'campus' and area = 'Employee'
              and may = '_campus_app_may(text,text)'::regprocedure) = 25,
            'Twenty-five Employee Stack screens are registered, in the Employee area, following the website''s menu');
select t_ok((select array_agg(screen order by sort) from app_screens where stack = 'campus' and sort < 900)
              = array['My day', 'My requests', 'My HR', 'My papers', 'My job', 'My benefits', 'Shop', 'My courses', 'Training', 'Absences', 'My team', 'My tickets', 'How-to guides', 'Directory', 'Forms', 'Subs', 'Staffing', 'Staff', 'Access', 'District policies', 'Grievances', 'Legal holds', 'Sub jobs', 'My schedule', 'My profile'],
            'in the website''s menu order, the substitute''s screens last');
select t_ok((select bool_and(p.prosecdef and 'search_path=public' = any (p.proconfig)) from pg_proc p
              where p.proname in ('_campus_app_is_sub', '_campus_app_may', 'campus_app_leave_types', 'campus_app_request_options',
                                  'campus_app_access')
                and p.pronamespace = 'public'::regnamespace),
            'Every function the migration adds runs as its owner with its search path set');
select t_ok(not has_function_privilege('anon', 'campus_app_access()', 'execute')
              and not has_function_privilege('anon', 'campus_app_leave_types()', 'execute')
              and not has_function_privilege('anon', 'campus_app_request_options()', 'execute')
              and has_function_privilege('authenticated', 'campus_app_access()', 'execute')
              and not has_function_privilege('authenticated', '_campus_app_may(text,text)', 'execute'),
            'The readers are for signed-in people only, and the menu test is internal');
select t_ok(not exists (select 1 from pg_proc where proname like 'public\_campus%'), 'and nothing is opened to the public');
set role authenticated;

-- ===================================================================== who gets which screen
select cp4_as('campus_teacher');
select t_ok(cp4_screens() = array['My day', 'My requests', 'My HR', 'My papers', 'My job', 'My benefits', 'Shop', 'My courses', 'Training', 'Absences', 'My tickets', 'How-to guides', 'Directory', 'Forms', 'Staff', 'District policies'],
            'A teacher gets My day, My requests, My HR, Absences and Staff, as on the website');
select cp4_as('campus_custodian');
select t_ok(cp4_screens() = array['My day', 'My requests', 'My HR', 'My papers', 'My job', 'My benefits', 'My courses', 'Training', 'Absences', 'My tickets', 'How-to guides', 'Directory', 'Forms', 'District policies'], 'An hourly custodian gets My day, My requests, My HR, Absences, and the help every employee has');
select cp4_as('campus_secretary');
select t_ok(cp4_screens() = array['My day', 'My requests', 'My HR', 'My papers', 'My job', 'My benefits', 'Shop', 'My courses', 'Training', 'Absences', 'My tickets', 'How-to guides', 'Directory', 'Forms', 'Subs', 'Staff', 'District policies'],
            'The campus office fills sub jobs but does not manage access');
select cp4_as('campus_principal');
select t_ok(cp4_screens() = array['My day', 'My requests', 'My HR', 'My papers', 'My job', 'My benefits', 'Shop', 'My courses', 'Training', 'Absences', 'My team', 'My tickets', 'How-to guides', 'Directory', 'Forms', 'Subs', 'Staffing', 'Staff', 'Access', 'District policies'],
            'The principal gets every campus screen and none of the substitute''s');
select cp4_as('campus_sub');
select t_ok(cp4_screens() = array['My papers', 'My courses', 'Training', 'Forms', 'Sub jobs', 'My schedule', 'My profile'], 'A substitute gets the substitute''s screens, My papers, My courses, Training and the forms sent to them');
select cp4_as('wo_tech');
select t_ok(cp4_screens() = array['My day', 'My requests', 'My HR', 'My papers', 'My job', 'My benefits', 'Shop', 'My courses', 'Training', 'Absences', 'My tickets', 'How-to guides', 'Directory', 'Forms', 'District policies'], 'Any other employee gets their own My day, My requests, My HR and Absences, and the help every employee has');
select cp4_as('supt_campus');
select t_ok(cp4_screens() = array['My day', 'My requests', 'My HR', 'My papers', 'My job', 'My benefits', 'Shop', 'My courses', 'Training', 'Absences', 'My team', 'My tickets', 'How-to guides', 'Directory', 'Forms', 'Subs', 'Staffing', 'Staff', 'Access', 'District policies', 'Grievances', 'Legal holds'],
            'The superintendent, who reads everything, gets the campus screens');

-- ===================================================================== an employee
select cp4_as('campus_teacher');
create temp table cp4_day as select my_day() r;
select t_ok((select (r ->> 'allowed')::boolean and r -> 'person' ->> 'name' = 'Demo Teacher' and r -> 'leader' = 'null'::jsonb from cp4_day),
            'My day is the teacher''s own, with no campus leader panel');
select t_ok((select jsonb_array_length(r -> 'stubs') > 0 and jsonb_array_length(r -> 'training') > 0
                and jsonb_array_length(r -> 'absences') > 0 from cp4_day),
            'with paychecks, training and absences to show on the demo');
create temp table cp4_types as select campus_app_leave_types() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'types') = cp4_count('select 1 from leave_types where active')
               from cp4_types),
            'The leave request form lists every active leave type');
select t_ok((select bool_and(x ? 'id' and x ? 'name') from cp4_types, jsonb_array_elements(r -> 'types') x), 'each with its id and name');
create temp table cp4_opts as select campus_app_request_options() r;
select t_ok((select (r ->> 'allowed')::boolean
                and jsonb_array_length(r -> 'campuses') > 0
                and jsonb_array_length(r -> 'campuses') = cp4_count('select 1 from records r where kind = ''location'' and (data ->> ''lat'' is not null
                      or exists (select 1 from org_units u where u.kind = ''campus'' and u.location = r.id))')
                and jsonb_array_length(r -> 'wo_categories') > 0 and jsonb_array_length(r -> 'it_categories') > 0 from cp4_opts),
            'My day''s work order and tech ticket forms get the campuses and the district''s categories');
select t_ok((select bool_and(position('(demo)' in x ->> 'name') = 0) from cp4_opts, jsonb_array_elements(r -> 'campuses') x),
            'with campus names as the website shows them');
select t_ok(not (campus_app_access() ->> 'allowed')::boolean, 'A teacher does not manage campus access');
select t_ok(length(campus_app_access() ->> 'reason') > 20, 'and is told why');
select t_ok(not (campus_fill_board(current_date, current_date + 14) ->> 'allowed')::boolean
              and not (campus_absences(current_date - 7, current_date + 14) ->> 'allowed')::boolean,
            'The website''s fill board and campus absences, which the phone reuses, still refuse a teacher');
select t_ok(not (my_sub_home(null) ->> 'allowed')::boolean, 'and so does a substitute''s home');

-- ===================================================================== the principal
select cp4_as('campus_principal');
create temp table cp4_lead as select my_day() r;
select t_ok((select (r -> 'leader' ->> 'may_approve')::boolean and jsonb_array_length(r -> 'leader' -> 'pending') > 0 from cp4_lead),
            'The principal''s My day has leave requests waiting for approval');
create temp table cp4_acc as select campus_app_access() r;
select t_ok((select (r ->> 'allowed')::boolean and (r ->> 'can_manage')::boolean and (r ->> 'can_add')::boolean
                and r ->> 'department' = 'campus_rbe' and r ->> 'department_name' = 'Riverbend Elementary' from cp4_acc),
            'Campus access is the principal''s own campus team, which they manage');
select t_ok((select jsonb_array_length(r -> 'team') = cp4_count(format(
                 'select distinct a.person_id from role_assignments a join people p on p.id = a.person_id
                   where a.department_id = %L and assignment_active(a) and p.active and a.person_id <> %L',
                 'campus_rbe', (select person from demo_personas where key = 'campus_principal')))
               from cp4_acc),
            'listing everyone with a job title at Riverbend, but not the principal');
select t_ok((select bool_and(jsonb_array_length(x -> 'roles') > 0) from cp4_acc, jsonb_array_elements(r -> 'team') x),
            'each with their job title there');
select t_ok((select not exists (select 1 from jsonb_array_elements(r -> 'candidates') c, jsonb_array_elements(r -> 'team') t
                                 where c ->> 'id' = t ->> 'id')
                and jsonb_array_length(r -> 'candidates') > 0 and jsonb_array_length(r -> 'roles') > 0 from cp4_acc),
            'with the staff who could be added, none already on the team, and the campus job titles');
select t_ok((select (capability_matrix((r -> 'team' -> 0 ->> 'id')::uuid, 'campus') ->> 'allowed')::boolean from cp4_acc),
            'and each person on the team opens in the website''s access matrix');
select t_ok((campus_fill_board(current_date, current_date + 14) ->> 'allowed')::boolean
              and (campus_absences(current_date - 7, current_date + 14) ->> 'allowed')::boolean
              and (campus_staff_list() ->> 'allowed')::boolean,
            'The principal reads the fill board, campus absences and the staff list');

-- ===================================================================== the campus office
select cp4_as('campus_secretary');
select t_ok(not (campus_app_access() ->> 'allowed')::boolean, 'The campus office does not manage access');
select t_ok((campus_fill_board(current_date, current_date + 14) ->> 'allowed')::boolean, 'but fills sub jobs');

-- ===================================================================== a substitute
select cp4_as('campus_sub');
create temp table cp4_sub as select my_sub_home(null) r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'days') >= 28 and jsonb_array_length(r -> 'history') > 0
                and jsonb_array_length(r -> 'campuses') > 0 from cp4_sub),
            'A substitute''s home has the month''s calendar, the jobs worked and the campuses for the profile');
select t_ok((select jsonb_array_length(r -> 'open_jobs') > 0 from cp4_sub), 'and open jobs to take on the demo');
select t_ok(not (campus_app_access() ->> 'allowed')::boolean and not (campus_fill_board(current_date, current_date + 14) ->> 'allowed')::boolean,
            'A substitute manages no access and fills no sub jobs');

-- ===================================================================== the superintendent
select cp4_as('supt_campus');
create temp table cp4_supt as select campus_app_access() r;
select t_ok((select (r ->> 'allowed')::boolean and not (r ->> 'can_manage')::boolean and not (r ->> 'can_add')::boolean
                and jsonb_array_length(r -> 'candidates') = 0 and jsonb_array_length(r -> 'team') > 0 from cp4_supt),
            'The superintendent reads the staff in Campus access but is offered no changes');
select t_ok((campus_app_leave_types() ->> 'allowed')::boolean, 'and reads the leave types');

-- ===================================================================== nobody signed in
select set_config('request.jwt.claim.sub', '', false);
select t_ok(coalesce(array_length(cp4_screens(), 1), 0) = 0, 'Nobody signed in gets any screen');
select t_ok(not (campus_app_access() ->> 'allowed')::boolean and not (campus_app_leave_types() ->> 'allowed')::boolean
              and not (campus_app_request_options() ->> 'allowed')::boolean,
            'and every reader refuses them');
reset role;
