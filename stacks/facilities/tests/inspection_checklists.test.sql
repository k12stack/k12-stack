-- Checklists a district writes, and the places it inspects (0821).
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.items(p text) returns text language sql security definer as $$ select string_agg((x ->> 'id') || ':' || (x ->> 'label'), '/' order by o) from inspection_templates t, jsonb_array_elements(t.items) with ordinality u(x, o) where t.id = p $$;
create function pg_temp.old(p text) returns text language sql security definer as $$ select string_agg(x ->> 'label', '/') from inspection_templates t, jsonb_array_elements(t.past_items) x where t.id = p $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(save_inspection_checklist(null, 'Boiler room', 'HVAC', 7, 'No leaks')) and not t_allowed(set_inspection_checklist_use('aed', false)), 'A technician doesn''t write checklists');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(pg_temp.said(save_inspection_checklist(null, 'Boiler room', 'HVAC', 7, '')) like 'Write at least one item%' and pg_temp.said(save_inspection_checklist(null, 'Boiler room', 'Spells', 7, 'x')) like 'Choose the kind%' and pg_temp.said(save_inspection_checklist(null, 'Boiler room', 'HVAC', 0, 'x')) like 'Say how many days%', 'It needs an item, a kind of work and how often');
select t_ok(pg_temp.said(save_inspection_checklist(null, 'Boiler room', 'HVAC', 7, E'No leaks\nno LEAKS')) like 'This item is there twice%', 'and no item twice');
select save_inspection_checklist(null, 'Boiler room', 'HVAC', 7, E'No leaks at the pump\nRelief valve clear', 'Pressure reading', 'District practice.') ->> 'id' as cl \gset
select t_ok(:'cl' = 'boiler_room' and pg_temp.items('boiler_room') = 'q1:No leaks at the pump/q2:Relief valve clear/q3:Pressure reading', 'A manager writes one');
select t_ok(pg_temp.said(save_inspection_checklist(null, 'boiler ROOM', 'HVAC', 7, 'x')) like 'There is already%', 'Two never share a name');

select save_inspection_point('Boiler room', 'RBE', 'Basement') ->> 'id' as pt \gset
select t_ok(shared_screen('work_orders', 'Checklists', 'boiler_room')::text ~ 'Basement.*Never inspected', 'A place goes on it from the screen, by the checklist''s name');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((wo_app_inspections() ->> 'start_blank')::boolean, 'Items start unanswered');
select t_ok(pg_temp.said(record_inspection(:'pt', '{"q1": "pass", "q3": "12 psi"}')) = 'Answer pass or fail for: Relief valve clear', 'and one left unanswered stops it');
select t_ok(record_inspection(:'pt', '{"q1": "pass", "q2": "fail", "q3": "12 psi"}') ->> 'follow_up' like 'WO-%', 'A failed item opens the work');
select t_ok(shared_screen('work_orders', 'Checklists', 'boiler_room')::text !~ 'set_inspection_point_use', 'A technician reads the screen with nothing to press');

select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(save_inspection_checklist('boiler_room', 'Boiler room', 'HVAC', 14, E'No leaks at the pump\nRelief valve clear and tagged\nFloor dry')), 'It is reworded (1)');
select t_ok(pg_temp.items('boiler_room') = 'q1:No leaks at the pump/q4:Relief valve clear and tagged/q5:Floor dry' and pg_temp.old('boiler_room') = 'Relief valve clear/Pressure reading', 'A line that stays keeps its mark; a reworded one is new, and the old one is kept');
select t_ok((select x -> 'failed' ->> 0 from jsonb_array_elements(wo_app_inspections() -> 'recent') x where x ->> 'name' = 'Boiler room') = 'Relief valve clear', 'so the old result still says what failed that day');
select t_ok(t_allowed(save_inspection_checklist('boiler_room', 'Boiler room', 'HVAC', 14, E'No leaks at the pump\nRelief valve clear')), 'The old words come back (1)');
select t_ok(pg_temp.items('boiler_room') = 'q1:No leaks at the pump/q2:Relief valve clear', 'The old words come back with their old mark');

select t_ok(t_allowed(set_inspection_point_use(:'pt', false)), 'A place is retired (1)');
select t_ok(not exists (select 1 from inspections_due where point = :'pt') and shared_screen('work_orders', 'Checklists', 'boiler_room')::text ~ 'Retired places', 'A place is retired: nothing is due there, and it can be brought back');
do $$ begin perform record_inspection((select id from inspection_points where not active limit 1), '{}'); raise exception 'FAIL - inspected a retired place'; exception when others then if sqlerrm like 'FAIL%' then raise; end if; raise notice 'ok - and nobody records one there'; end $$;
select t_ok(t_allowed(set_inspection_point_use(:'pt', true)), 'It comes back (1)');
select t_ok(exists (select 1 from inspections_due where point = :'pt'), 'It comes back');
select t_ok(t_allowed(set_inspection_checklist_use('boiler_room', false)), 'The whole checklist is put away (1)');
select t_ok(not exists (select 1 from inspections_due where point = :'pt') and not t_allowed(save_inspection_point('Boiler room', 'RBE', 'Attic')), 'The whole checklist is put away, with every place on it');

reset role; update settings set value = '["Plumbing"]' where key = 'wo_categories'; update settings set value = 'false' where key = 'wo_inspections_start_blank'; set role authenticated;
select t_ok(not (wo_app_inspections() ->> 'start_blank')::boolean, 'A district can go back to starting at Pass');
select save_inspection_point('aed', 'RBE', 'Gym') ->> 'id' as aed \gset
select t_ok(record_inspection(:'aed', '{"aed1":"pass","aed2":"pass","aed3":"fail","aed4":"pass","aed5":"pass","aed6":"pass"}') ->> 'follow_up' like 'WO-%', 'A failed item opens work even when its kind left the district''s list');
select t_ok((import_rows('inspection_checklists', '[{"name": "Pump house", "category": "Plumbing", "frequency_days": "30", "items": "Door locked | No water on the floor"}]', true) ->> 'errors')::int = 0 and pg_temp.items('pump_house') = 'q1:Door locked/q2:No water on the floor', 'Checklists load from a sheet');
