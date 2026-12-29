-- The calendar of planned work (0823).
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAUL '00000000-0000-0000-0000-000000000010'
create function pg_temp.cal(r text, w boolean default false) returns jsonb language sql as $$ select shared_screen('work_orders', 'Calendar', r, null, w) $$;
create function pg_temp.today() returns date language sql as $$ select (now() at time zone _tz())::date $$;
grant execute on function _tz() to authenticated;
insert into role_assignments (person_id, role, department_id) select '00000000-0000-0000-0000-000000000011', 'Clerk', 'maintenance' where not exists (select 1 from role_assignments where person_id = '00000000-0000-0000-0000-000000000011' and department_id = 'maintenance');
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select create_work_order('Paint the hall', null, 'RBE', null, 'Low', null, 'Web form', :'TOM', 'General', 'Hall A') ->> 'id' as a \gset
select create_work_order('Fix the gate', null, 'RBE', null, 'Low') ->> 'id' as b \gset
select t_ok(t_allowed(plan_work_order(:'a', ((pg_temp.today() + 1)::timestamp + interval '9 hours') at time zone _tz())), 'A job is planned for tomorrow at nine (1)');
select save_asset('RTU-1', 'Rooftop unit 1', 'RBE', null, null, null, 'Imported', 'HVAC', null, null, null, 30, pg_temp.today() + 2, null);
select save_inspection_point('aed', 'RBE', 'Gym'); select save_inspection_point('aed', 'RBE', 'Office');

create temp table m as select pg_temp.cal('month:' || (pg_temp.today() + 1) || ':all', true) -> 'grid' g;
select t_ok((select i ->> 'time' = '9:00 AM' and i ->> 'place' = 'Riverbend Elementary, Hall A' and i ->> 'day' = (pg_temp.today() + 1)::text from m, jsonb_array_elements(g -> 'items') i where i ->> 'ref' = :'a'), 'A job is on its day at its time, in the district''s own clock');
select t_ok(pg_temp.cal('week:' || (pg_temp.today() + 2) || ':all')::text ~ 'Rooftop unit 1: Preventive maintenance', 'Upkeep coming is there before its job is opened');
select t_ok(pg_temp.cal(null)::text ~ 'AED, 2 places' and pg_temp.cal(null) ->> 'ref' ~ '^week:.*:all$', 'Inspections due are counted by campus; a manager opens on everyone''s week');
select t_ok((select jsonb_array_length(pg_temp.cal(null) -> 'sections') >= 7) and not (pg_temp.cal(null) ? 'grid'), 'The phone gets a list for each day');
select t_ok(pg_temp.cal(null)::text ~ 'plan_work_order' and pg_temp.cal(null)::text ~ 'update_work_order', 'with a time or a person a manager can set');
select t_ok(pg_temp.cal('week:' || (pg_temp.today() + 7) || ':none')::text !~ 'Paint the hall' and pg_temp.cal('week:not a day:nobody') -> 'pick' ->> 'ref' = 'week:' || pg_temp.today() || ':all', 'A nonsense address opens this week');

select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(pg_temp.cal(null) ->> 'ref' ~ (':' || :'TOM' || '$') and pg_temp.cal(null)::text !~ 'Fix the gate|AED|update_work_order', 'A technician opens on their own week: their jobs, and no one else''s');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(pg_temp.cal(null)), 'Someone outside Maintenance doesn''t see it');
reset role; update work_orders set due_at = now() - interval '2 days' where id = :'b'; set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select s ->> 'title' = 'Past due with no time set' and s::text ~ 'Fix the gate' from jsonb_array_elements(pg_temp.cal(null, true) -> 'sections') s limit 1), 'What is past due with no time set waits below, to be planned first');
select t_ok(t_allowed(update_work_order(:'a', 'Completed', null, 'Painted')) , 'It is done (1)');
select t_ok((select i ->> 'status' = 'Done' from jsonb_array_elements(pg_temp.cal('month:' || (pg_temp.today() + 1) || ':all', true) -> 'grid' -> 'items') i where i ->> 'ref' = :'a'), 'A finished job stays on its day');
