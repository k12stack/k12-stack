-- Upkeep with steps (0820): several schedules on one asset, the steps each job opens with, marking them, and procedures a district writes.
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAUL '00000000-0000-0000-0000-000000000010'
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.look(q text) returns text language plpgsql security definer as $$ declare x text; begin execute q into x; return x; end $$;
set role authenticated;

-- ===== The asset's own columns and its schedules agree =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(save_asset('RTU-1', 'Rooftop unit 1', 'RBE', 40000, current_date - 2000, 20, 'Imported', 'HVAC', 'Trane', 'V', 'SN-1', 30, current_date + 3, 50000)), 'An asset is saved the old way');
select t_ok(pg_temp.look($q$select every_days || '|' || (next_on = current_date + 3) || '|' || main from asset_schedules$q$) = '30|true|true', 'and it has its main schedule');
select t_ok(t_allowed(save_asset('RTU-1', 'Rooftop unit 1')), 'Saved again with only its name (1)');
select t_ok((select pm_interval_days = 30 and serial = 'SN-1' and replacement_cost = 50000 from asset_details where asset = t_rec('asset', 'RTU-1')), 'Saved again with only its name, it keeps what was on file');

-- ===== Procedures =====
select t_ok(pg_temp.said(save_work_procedure(null, 'work_orders', 'Clean the coil', '')) like 'Write at least one step%', 'A procedure needs a step');
select save_work_procedure(null, 'work_orders', 'Clean the coil', E'1. Turn off the disconnect\n- Remove the panel\n\nRinse the coil from the inside', 'Lock out the disconnect', 'coil, cleaning') ->> 'id' as pr \gset
select t_ok(pg_temp.look('select array_to_string(steps, ''/'') from work_procedures where id = ' || quote_literal(:'pr')) = 'Turn off the disconnect/Remove the panel/Rinse the coil from the inside', 'Steps are read one a line, without the numbers typed in front');
select t_ok(pg_temp.said(save_work_procedure(null, 'work_orders', 'clean the COIL', 'x')) like 'There is already%', 'Two procedures never share a name');
select t_ok(not t_allowed(save_work_procedure(null, 'technology', 'Reset a switch', 'x')), 'Maintenance doesn''t write Technology''s procedures');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(save_work_procedure(null, 'work_orders', 'Mine', 'x')) and not t_allowed(save_asset_schedule('RTU-1', null, 'Mine', 5)), 'A technician doesn''t write procedures or schedules');
select t_ok(shared_screen('work_orders', 'Procedures')::text ~ 'Clean the coil' and shared_screen('work_orders', 'Procedures')::text !~ 'save_work_procedure', 'but reads them, with nothing to press');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(shared_screen('work_orders', 'Procedures')), 'Someone outside Maintenance is not shown the screen');

-- ===== A second schedule =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(pg_temp.said(save_asset_schedule('RTU-1', null, 'Coil')) like 'Say how often%', 'A schedule says how often, or a day');
select t_ok(pg_temp.said(save_asset_schedule('RTU-1', null, 'Coil', 365, null, :'pr', 'Also this')) like '%not both.', 'Steps come from one place');
select save_asset_schedule('RTU-1', null, 'Clean the coil', 365, current_date + 1, :'pr') ->> 'id' as s2 \gset
select t_ok(pg_temp.said(save_asset_schedule('RTU-1', null, 'clean the coil', 30)) like '%already has a schedule named%', 'Two schedules never share a name');
select t_ok((select next_pm = current_date + 1 and pm_interval_days = 30 from asset_details where asset = t_rec('asset', 'RTU-1')), 'The asset''s next date is whichever comes first');
select t_ok(t_allowed(save_asset_schedule('RTU-1', (pg_temp.look('select id from asset_schedules where main'))::uuid, 'Change the filters', 30, current_date + 3, null, E'Take out the old filters\nPut in new ones')), 'The main schedule gets its own steps');
select t_ok(pg_temp.said(set_work_procedure_use(:'pr', false)) like '1 schedule uses it%', 'A procedure on a schedule can''t be put away');

-- ===== The sweep opens one job for each, with its steps =====
reset role; select set_config('request.jwt.claim.sub', '', false);
select t_ok(((sweep_all_organizations() -> 'district') ->> 'preventive_opened')::int = 2, 'Two schedules due open two jobs');
select t_ok(((sweep_all_organizations() -> 'district') ->> 'preventive_opened')::int = 0, 'and not a second one while they are open');
select id as coil from work_orders where title = 'PM: Rooftop unit 1: Clean the coil' \gset
select id as filt from work_orders where title = 'PM: Rooftop unit 1: Change the filters' \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select update_work_order(:'coil', null, :'TOM');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select c -> 'checklist' ->> 'left' = '3' and (c -> 'checklist' ->> 'may_answer')::boolean and c -> 'checklist' -> 'safety' ->> 0 = 'Lock out the disconnect' and jsonb_array_length(c -> 'checklist' -> 'steps') = 3 from work_order_card(:'coil') c), 'The technician opens it and sees three steps and the safety reminder');
select t_ok(pg_temp.said(update_work_order(:'coil', 'Completed', null, 'Done')) like '3 steps are not answered%', 'It can''t be closed with steps unanswered');
select t_ok((set_work_order_step(:'coil', 1, 'Done', now() - interval '2 hours') ->> 'left')::int = 2, 'A step is marked, from a phone that had no signal for two hours');
select t_ok((set_work_order_step(:'coil', 1, 'Done') ->> 'repeat')::boolean, 'Sending it again changes nothing');
select t_ok((select (x ->> 'at')::timestamptz >= w.created_at and x ->> 'state' = 'Done' and x ->> 'by' is not null from work_order_card(:'coil') c, work_orders w, jsonb_array_elements(c -> 'checklist' -> 'steps') x where w.id = :'coil' and x ->> 'n' = '1'), 'It says who and when, never before the job was opened');
select t_ok(t_allowed(set_work_order_step(:'coil', 2, 'Does not apply')) and t_allowed(set_work_order_step(:'coil', 3, 'Done')) and t_allowed(set_work_order_step(:'coil', 3, 'Not done')) and (set_work_order_step(:'coil', 3, 'Done') ->> 'left')::int = 0, 'A step can be Does not apply, and can be taken back');
select t_ok(not t_allowed(set_work_order_step(:'coil', 4, 'Done')) and not t_allowed(set_work_order_step(:'coil', 1, 'Maybe')) and not t_allowed(set_work_order_step(:'filt', 1, 'Done')), 'No such step, no such answer, and not on someone else''s job');
select t_ok(pg_temp.said(put_work_order_steps(:'coil', :'pr')) like 'Someone already marked%', 'Steps someone answered are not swapped');
select t_ok(t_allowed(update_work_order(:'coil', 'Completed', null, 'Coil cleaned')), 'With every step answered it closes');
select t_ok(pg_temp.look('select (next_on = current_date + 365)::text || (last_done = current_date)::text from asset_schedules where id = ' || quote_literal(:'s2')) = 'truetrue', 'and only its own schedule moves on a year');
select t_ok((select next_pm = current_date + 3 and last_pm = current_date from asset_details where asset = t_rec('asset', 'RTU-1')), 'The filters are still due in three days');

-- ===== Steps on any job, and changing a procedure =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select create_work_order('Unit 1 is loud', null, 'RBE', 'RTU-1', 'Medium') ->> 'id' as wo \gset
select t_ok(jsonb_array_length(work_order_card(:'wo') -> 'procedures') = 1 and t_allowed(put_work_order_steps(:'wo', :'pr')), 'A procedure goes on any open job');
select t_ok(t_allowed(save_work_procedure(:'pr', 'work_orders', 'Clean the coil', 'One step now')), 'The procedure is changed (1)');
select t_ok(jsonb_array_length(work_order_card(:'wo') -> 'checklist' -> 'steps') = 3, 'The procedure is changed, and the open job keeps the steps it had');
select t_ok(t_allowed(end_asset_schedule(:'s2')) and t_allowed(set_work_procedure_use(:'pr', false)), 'The schedule ends and the procedure is put away (1)');
select t_ok(work_order_card(:'wo') -> 'procedures' = '[]'::jsonb, 'The schedule ends and the procedure is put away, so nobody is offered it');
reset role; update settings set value = 'false' where key = 'wo_steps_required'; set role authenticated;
select t_ok(t_allowed(update_work_order(:'wo', 'Completed', null, 'Tightened a panel')), 'A district that turned the rule off closes a job with steps left');

-- ===== Work due once, and old jobs =====
select t_ok(t_allowed(save_asset('GEN-9', 'Generator', 'RBE')) and t_allowed(save_asset_schedule('GEN-9', null, 'First load test', null, current_date)), 'Work can be due once');
reset role; select set_config('request.jwt.claim.sub', '', false); select sweep_all_organizations();
select id as once from work_orders where title like 'PM: Generator%' \gset
set role authenticated; select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(update_work_order(:'once', 'Completed', null, 'Tested')), 'It is done (1)');
reset role; select set_config('request.jwt.claim.sub', '', false);
select t_ok(((sweep_all_organizations() -> 'district') ->> 'preventive_opened')::int = 0 and (select next_pm is null from asset_details where asset = t_rec('asset', 'GEN-9')), 'It is done, and never opens again');
update work_orders set schedule = null where id = :'filt'; update settings set value = 'false' where key = 'wo_steps_required';
set role authenticated; select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(update_work_order(:'filt', 'Completed', null, 'Changed')), 'A job from before schedules had numbers closes (1)');
select t_ok((select next_pm = current_date + 30 from asset_details where asset = t_rec('asset', 'RTU-1')), 'A job from before schedules had numbers closes, and the main schedule moves on');

-- ===== From a sheet =====
select t_ok((import_rows('procedures', '[{"title": "Test the generator", "department": "Maintenance", "steps": "Start it | Let it run 30 minutes | Write the hours", "safety": "Wear ear protection"}]', true) ->> 'errors')::int = 0, 'Procedures load from a sheet');
select t_ok((import_rows('upkeep_schedules', '[{"asset_key": "GEN-9", "name": "Monthly run", "every_days": "30", "procedure": "Test the generator"}, {"asset_key": "GEN-9", "name": "Yearly service", "every_days": "365"}]', true) ->> 'errors')::int = 0, 'and so do schedules, by the procedure''s name');
select t_ok((select pm_interval_days is not null and next_pm = current_date + 30 from asset_details where asset = t_rec('asset', 'GEN-9')), 'and the asset shows the first one due');
