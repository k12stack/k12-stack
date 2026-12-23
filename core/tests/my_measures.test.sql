-- The App: my measures and the goals they serve (0209, second shape 0380 to 0383).
-- Run: core/tests/run.sh core/tests/my_measures.test.sql
\set ARCH '00000000-0000-0000-0000-000000000001'
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set CARL '00000000-0000-0000-0000-000000000007'
\set TESS '00000000-0000-0000-0000-000000000013'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into org_stacks (org_id, stack_id) values ('a0000000-0000-0000-0000-000000000001', 'facilities'), ('a0000000-0000-0000-0000-000000000001', 'people')
  on conflict do nothing;
create function t_shown(m jsonb) returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'id' order by x ->> 'id'), '{}') from jsonb_array_elements(m -> 'items') x where (x ->> 'shown')::boolean $$;
create function t_item(m jsonb, p_id text) returns jsonb language sql as $$
  select x from jsonb_array_elements(m -> 'items') x where x ->> 'id' = p_id $$;
create function t_val(m jsonb, p_id text) returns text language sql as $$ select t_item(m, p_id) ->> 'value' $$;

select t_ok((select value_type = 'number' and owner = 'architect' and min_value = 1 and max_value = 12 from settings where key = 'app_measures_start')
        and (select count(*) = 2 from settings where key in ('app_measures_start_lead', 'app_measures_start_chief') and max_value = 10),
            'How many measures show first is a district setting for staff, leaders and chiefs, never none, and ten at most for a chief');

-- ===== The library: every measure explains itself, and none is one we ruled out =====
select t_ok(not exists (select 1 from measure_library l where not exists (select 1 from core_providers p where p.kind = 'measure' and p.key = split_part(l.id, ':', 1))),
            'Every measure in the library has a stack that publishes it');
select t_ok(not exists (select 1 from measure_library where length(counts) < 25 or counts !~ '\.$'), 'and says in a sentence how it is counted');
select t_ok(not exists (select 1 from measure_library where scope = 'me' and label ~* 'absen|leave|sick|late to work|referral|injur|accident|grievance|rating|score'),
            'No number about a person counts their absences, leave, referrals, injuries, grievances or ratings');
select t_ok(not exists (select 1 from measure_library where better = 'none' and limit_num is not null) and not exists (select 1 from measure_library where kind = 'share' and limit_num > 100), 'A count for information has no limit');
select t_ok((select count(*) from goal_library g where not exists (select 1 from measure_library l where l.goal = g.key)) = 0, 'Every goal has at least one measure');

-- ===== The numbers are the stack's own, and each opens its records =====
insert into work_orders (id, title, priority, status) values ('WO-M1', 'Room 204 is too cold', 'High', 'Open'), ('WO-M2', 'Replace a ceiling tile', 'Low', 'Open');
insert into work_orders (id, title, priority, status, assigned_to, created_at, due_at, completed_at) values
  ('WO-M3', 'Leak in the gym', 'High', 'Completed', :'CARL', now() - interval '2 days', now() + interval '1 day', now());
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(my_measures()), 'A Maintenance Manager can read his measures');
select t_ok(t_val(my_measures(), 'facilities.work:open') = (select count(*)::text from work_orders where status <> 'Completed'), 'Open work orders is the count of work orders not completed');
select t_ok(t_val(my_measures(), 'facilities.work:unassigned') = (select count(*)::text from work_orders where status = 'Open' and assigned_to is null), 'Waiting to be assigned counts open work orders nobody has');
select t_ok(not exists (select 1 from jsonb_array_elements(my_measures() -> 'items') x where coalesce(x ->> 'link', '') !~ '^#/'), 'Every number carries a link to the records behind it');
select t_ok(not exists (select 1 from jsonb_array_elements(my_measures() -> 'items') x where not x ? 'goal' or not x ? 'counts'), 'and the goal it serves, and how it is counted');
select t_ok(not exists (select 1 from jsonb_array_elements(my_measures() -> 'items') x where x ->> 'id' like 'people.hr:%'), 'He is not HR staff, so no Human Resource measure is offered to him');

-- ===== A person sees their own work; nobody else sees it =====
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_val(my_measures(), 'facilities.work:my_done') = '1', 'The technician sees the job he finished');
select t_ok(t_item(my_measures(), 'facilities.work:my_on_time') ->> 'value' = '1 of 1', 'and that it was on time, said as a count because it is a small number');
select t_ok(t_item(my_measures(), 'facilities.work:my_done') ->> 'who' is null and my_measure('facilities.work:my_done') ->> 'private' ~ 'Only you', 'His own number says it is his alone');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(coalesce(t_val(my_measures(), 'facilities.work:my_done'), '0') = '0', 'His manager does not see the technician''s number as anyone''s');
select t_ok(my_measures()::text !~ (select full_name from people where id = '00000000-0000-0000-0000-000000000007'), 'and the technician''s name is nowhere in what the manager is sent');
select t_ok(not exists (select 1 from jsonb_array_elements(my_measures() -> 'items') x where x ->> 'scope' = 'me' and x ->> 'tone' = 'bad'), 'A person''s own number is never red');

-- ===== Compared with the four weeks before, and honest when there is too little =====
reset role;
insert into work_orders (id, title, priority, status, assigned_to, created_at, due_at, completed_at)
  select 'WO-N' || n, 'Now ' || n, 'Low', 'Completed', '00000000-0000-0000-0000-000000000007'::uuid, now() - interval '6 days', now() - interval '1 day', now() - interval '2 days' from generate_series(1, 9) n
  union all select 'WO-P' || n, 'Before ' || n, 'Low', 'Completed', '00000000-0000-0000-0000-000000000007'::uuid, now() - interval '46 days', now() - interval '41 days', now() - interval '41 days' + case when n <= 6 then interval '-1 hour' else interval '1 day' end from generate_series(1, 10) n;
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_item(my_measures(), 'facilities.work:my_on_time') ->> 'move' = 'better' and t_item(my_measures(), 'facilities.work:my_on_time') ->> 'change' = 'Better than the four weeks before: 60%.', 'All ten on time beats six of ten, and it says so');
select t_ok(jsonb_array_length(my_measure('facilities.work:my_on_time') -> 'points') = 6, 'The detail shows six four-week periods');
select t_ok(my_measures() ->> 'says' ~ 'better than the four weeks before', 'The line at the top says what went well');

-- ===== No one's Dashboard is blank =====
select t_ok(not exists (select 1 from people p where p.active and p.level between 1 and 6 and p.auth_user_id is not null
              and (select cardinality(t_shown(my_measures())) from (select set_config('request.jwt.claim.sub', p.auth_user_id::text, false)) s) = 0), 'Everyone who can sign in has at least one measure showing');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_measures() -> 'items') x where x ->> 'stack' = 'facilities'), 'The Accounts Payable manager is offered no Work Order measure');
select t_ok(t_item(my_measures(), 'core.everyone:training') is not null, 'and has the measures every employee has');

-- ===== Before a person chooses, the district's number of suggested measures shows =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(cardinality(t_shown(my_measures())) = 6 and not (my_measures() ->> 'chosen')::boolean, 'Six show for a leader before he chooses (the default setting)');
reset role;
update settings set value = '2' where key = 'app_measures_start_lead';
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(cardinality(t_shown(my_measures())) = 2, 'The district sets it to two, and two show');

-- ===== His own choice is kept, and only measures he can see can be chosen =====
select t_ok(t_allowed(save_my_measures(array['facilities.work:past', 'facilities.work:open', 'facilities.work:unassigned'])), 'He chooses three');
select t_ok(t_shown(my_measures()) = array['facilities.work:open', 'facilities.work:past', 'facilities.work:unassigned'] and (my_measures() ->> 'chosen')::boolean, 'and those three show, whatever the starting number is');
select t_ok((my_measures() -> 'items' -> 0) ->> 'id' = 'facilities.work:past', 'in the order he put them');
select t_ok(not t_allowed(save_my_measures(array['people.hr:leave_waiting'])), 'A measure he cannot see cannot be chosen');
select t_ok(not t_allowed(save_my_measures(array['facilities.work:nothing'])), 'Nor one that does not exist');
select t_ok(not t_allowed(save_my_measures((select array_agg('facilities.work:open'::text) from generate_series(1, 13)))), 'Nor more than twelve');
select t_ok(t_allowed(save_my_measures('{}')) and cardinality(t_shown(my_measures())) = 2 and not (my_measures() ->> 'chosen')::boolean, 'An empty choice goes back to the starting set, never to a blank page');

-- ===== Goals and targets: the Director, the chief and the superintendent set them; everyone may read them =====
select t_ok(t_allowed(goals_board()) and not exists (select 1 from jsonb_array_elements(goals_board() -> 'goals') g where (g ->> 'can_set')::boolean), 'The Manager reads the goals and sets none');
select t_ok(not t_allowed(save_measure_target('facilities.work:on_time', 90)) and not t_allowed(save_goal('facilities.ready', '{"title": "Mine"}')), 'and is refused if he tries');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(t_allowed(save_goal('facilities.ready', jsonb_build_object('title', 'Buildings ready before the first bell', 'owner', :'DANA'))), 'The Director adopts a goal and owns it');
select t_ok((select g ->> 'title' = 'Buildings ready before the first bell' and not (g ->> 'suggested')::boolean from jsonb_array_elements(my_measures() -> 'goals') g where g ->> 'key' = 'facilities.ready'), 'and it shows in her words on the Dashboard');
select t_ok(t_allowed(save_measure_target('facilities.work:on_time', 90, 'Last year was 82%')), 'She sets a target and says why');
select t_ok(t_item(my_measures(), 'facilities.work:on_time') ->> 'target' = '90%' and t_item(my_measures(), 'facilities.work:on_time') ->> 'aim' ~ 'set by your district', 'and it is on the measure');
select t_ok(not t_allowed(save_measure_target('facilities.work:on_time', 120)), 'A share cannot be more than 100%');
select t_ok(not t_allowed(save_measure_target('facilities.work:my_done', 30)), 'A count for information takes no target, so finishing more jobs is never the aim');
select t_ok(not t_allowed(save_measure_target('people.hr:filled', 90)), 'and she sets none for another department');
select t_ok(t_allowed(save_measure_target('facilities.work:unassigned', null, null, false)) and t_item(my_measures(), 'facilities.work:unassigned') is null, 'A measure the district leaves out is offered to no one');
reset role;
select t_ok((select count(*) from audit_log where action in ('core.goal.set', 'core.measure.target') and outcome = 'Allowed') >= 3, 'Each change to a goal or a target is on the audit log');

-- A rule's number can be tightened, never loosened, and what everyone has stays on
insert into org_stacks (org_id, stack_id) values ('a0000000-0000-0000-0000-000000000001', 'public_information') on conflict do nothing;
update people set level = 5 where id = :'DANA';
set role authenticated;
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(not t_allowed(save_measure_target('public_information.requests:on_time', 90)) and t_allowed(save_measure_target('public_information.requests:on_time', 100)), 'A target may not ask for less than the law does');
select t_ok(not t_allowed(save_measure_target('core.everyone:training', null, null, false)), 'The measures every employee has stay on, so no Dashboard goes blank');
select t_ok(not t_allowed(save_measure_target('planning.objectives:objective', 80)), 'An improvement plan''s target is changed in the plan');
select t_ok((my_measures() ->> 'max')::int = 10 and not t_allowed(save_my_measures((select array_agg(x ->> 'id') from (select x from jsonb_array_elements(my_measures() -> 'items') x limit 11) y))), 'Ten is the most a superintendent or chief can show');
reset role;
update people set level = 3 where id = :'DANA';

-- ===== Human Resource's measures are offered to HR staff, with HR's own screens behind them =====
insert into org_units (id, name, kind, reports_to) select 'human_resources', 'Human Resources', 'department', 'supt' where not exists (select 1 from org_units where id = 'human_resources');
delete from role_assignments where person_id = '00000000-0000-0000-0000-000000000014';
insert into role_assignments (person_id, department_id, role) values ('00000000-0000-0000-0000-000000000014', 'human_resources', 'Specialist');
select _hr_ensure_leave_types();
insert into absences (person, leave_type, starts, ends, workdays, calendar_days)
values (:'CARL', (select id from leave_types where balance order by sort limit 1), current_date + 7, current_date + 7, 1, 1);
set role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000014', false);
select t_ok(t_val(my_measures(), 'people.hr:leave_waiting') = '1', 'An HR Specialist sees the leave requests waiting for a decision');
select t_ok(t_item(my_measures(), 'people.hr:credentials') ->> 'link' = '#/hr/credentials', 'and credentials, linked to HR''s Credentials screen');
reset role;

reset role;
-- ===== Quality beside speed: a repair that came back within two weeks did not stay fixed (one too recent to judge is left out) =====
insert into records (id, kind, key, name) values ('e0000000-0000-0000-0000-0000000000a1', 'location', 'C-Q', 'Quality Elementary');
insert into work_orders (id, title, priority, status, assigned_to, created_at, due_at, completed_at, location, room, category) select v.id, 'Sink', 'Medium', v.st, :'CARL', now() - v.made, now() - v.made + interval '5 days', now() - v.done, 'e0000000-0000-0000-0000-0000000000a1'::uuid, v.room, 'Plumbing'
  from (values ('WO-Q1', 'Completed', interval '31 days', interval '30 days', 'Q1'), ('WO-Q2', 'Open', interval '25 days', null, 'Q1'), ('WO-Q3', 'Completed', interval '31 days', interval '30 days', 'Q3'),
               ('WO-Q4', 'Open', interval '10 days', null, 'Q3'), ('WO-Q5', 'Completed', interval '6 days', interval '5 days', 'Q5')) v (id, st, made, done, room);
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_val(my_measures(), 'facilities.work:my_stayed_fixed') = '1 of 2', 'One of his two repairs came back within two weeks; the other lasted, and a new one is not judged yet');
reset role;

-- ===== A stack that is turned off contributes nothing; the System Architect sees setup and no records =====
delete from org_stacks where org_id = 'a0000000-0000-0000-0000-000000000001' and stack_id = 'facilities';
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_measures() -> 'items') x where x ->> 'stack' = 'facilities') and cardinality(t_shown(my_measures())) > 0, 'With the Work Order Stack off, its measures are not offered, and the page is still not blank');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(t_allowed(my_measures()) and not exists (select 1 from jsonb_array_elements(my_measures() -> 'items') x where x ->> 'id' not like 'core.setup:%'), 'The System Architect sees how the system is set up and nothing about anyone''s work');
select t_ok(not t_allowed(goals_board()) and not t_allowed(save_measure_target('people.hr:filled', 90)), 'and neither reads nor sets the district''s goals');
reset role;

-- ===== The providers and the tables cannot be reached from a browser =====
select t_ok(not exists (select 1 from core_providers p where p.kind = 'measure' and (has_function_privilege('authenticated', p.fn::regprocedure, 'execute') or has_function_privilege('anon', p.fn::regprocedure, 'execute')))
        and not has_function_privilege('authenticated', '_measure_rows(date, date, text[])', 'execute') and not has_function_privilege('anon', 'my_measures()', 'execute'),
            'No provider is callable: only the functions of the Dashboard answer, and only when signed in');
select t_ok(not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name in ('person_measures', 'measure_targets', 'district_goals') and column_name in ('value', 'num', 'score', 'result')),
            'A person''s number is worked out when they look and is kept nowhere');
insert into person_measures (org_id, person, ids) values ('a0000000-0000-0000-0000-000000000001', :'MIKE', array['facilities.work:open']) on conflict do nothing;
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select count(*) from person_measures) = 0, 'and a browser cannot read the choices table, not even a person''s own row: only the functions answer');
reset role;
