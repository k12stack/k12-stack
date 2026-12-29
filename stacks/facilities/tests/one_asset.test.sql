-- One asset (0822): its page, changing it, retiring it and bringing it back.
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAUL '00000000-0000-0000-0000-000000000010'
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.page(k text) returns text language sql as $$ select shared_screen('work_orders', 'Assets and PM', k)::text $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select save_asset('RTU-1', 'Rooftop unit 1', 'RBE', 40000, current_date - 365 * 5, 20, 'Imported', 'HVAC', 'Trane', 'V', 'SN-1', 30, current_date - 1, 50000);
select save_inspection_point('hvac_filter', 'RBE', 'Roof', 'RTU-1');
select create_work_order('Unit is loud', null, 'RBE', 'RTU-1', 'High', null, 'Web form', :'TOM', 'HVAC') ->> 'id' as wo \gset
select t_ok((select pm_overdue = 1 and fci = 0 from campus_health where key = 'RBE'), 'It counts toward its campus');

select t_ok(t_allowed(change_asset('RTU-1', '{"warranty_ends": "2099-01-31", "cost": "41000", "model": "Voyager", "life_years": "20"}')), 'A manager changes it (1)');
select t_ok((select d.cost = 41000 and d.model = 'Voyager' and d.serial = 'SN-1' from asset_details d where asset = t_rec('asset', 'RTU-1')) and pg_temp.page('RTU-1') ~ 'Under warranty until Jan 31, 2099', 'A manager changes it, only what was given, and its page says it is under warranty');
select t_ok((change_asset('RTU-1', '{"cost": "41000.00"}') ->> 'changed') = '0', 'The same again is no change');
select t_ok(pg_temp.said(change_asset('RTU-1', '{"acquired": "last May"}')) like 'Write the dates%' and pg_temp.said(change_asset('RTU-1', '{"location": "NOWHERE"}')) like 'Choose the campus%' and pg_temp.said(change_asset('RTU-1', '{"colour": "red"}')) like 'An asset has no field%' and pg_temp.said(change_asset('RTU-1', '{"name": ""}')) like 'An asset needs a name%', 'A bad date, campus, field or blank name is refused in plain words');
select t_ok(t_allowed(save_asset('RTU-1', 'Rooftop unit 1')) and pg_temp.page('RTU-1') ~ 'Under warranty', 'Loading it again from the sheet keeps its warranty');

select t_ok(pg_temp.page('RTU-1') ~ 'Unit is loud' and pg_temp.page('RTU-1') ~ 'HVAC filter' and pg_temp.page('RTU-1') ~ 'Preventive maintenance' and pg_temp.page('RTU-1') ~ 'retire_asset', 'Its page shows the work, the inspection and the upkeep, with the steps a manager may take');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(log_work_order_labor(:'wo', 60)) and pg_temp.page('RTU-1') !~ 'retire_asset|change_asset|save_asset_schedule' and pg_temp.page('RTU-1') ~ 'create_work_order', 'A technician reads it and can open a job on it, no more');
select t_ok(not t_allowed(change_asset('RTU-1', '{"cost": "1"}')) and not t_allowed(retire_asset('RTU-1', 'x')) and not t_allowed(return_asset('RTU-1')), 'and is refused the rest');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(shared_screen('work_orders', 'Assets and PM', 'RTU-1')), 'Someone outside Maintenance doesn''t see it');

select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(pg_temp.said(retire_asset('RTU-1', ' ')) like 'Say why%', 'Retiring it needs a reason');
select t_ok(retire_asset('RTU-1', 'Replaced') ->> 'said' = 'Retired. Its upkeep stopped. Its inspections stopped.', 'It is retired');
select t_ok(not exists (select 1 from asset_status where key = 'RTU-1') and (select pm_overdue = 0 and fci is null from campus_health where key = 'RBE') and (select next_pm is null from asset_details where asset = t_rec('asset', 'RTU-1')), 'and leaves the list, the upkeep due and the campus''s numbers');
select t_ok(pg_temp.page('RTU-1') ~ 'Retired .*Replaced' and pg_temp.page('RTU-1') ~ 'Unit is loud' and pg_temp.page(null) ~ 'Replaced', 'Its page and its history stay');
select t_ok(pg_temp.said(save_asset_schedule('RTU-1', null, 'Filters', 30)) like '%is retired%', 'No upkeep is set on it');
reset role; select set_config('request.jwt.claim.sub', '', false);
select t_ok(((sweep_all_organizations() -> 'district') ->> 'preventive_opened')::int = 0, 'and none opens');
set role authenticated; select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(return_asset('RTU-1')) and not t_allowed(return_asset('RTU-1')), 'It comes back, once (1)');
select t_ok(exists (select 1 from asset_status where key = 'RTU-1' and next_pm is null), 'It comes back, with no upkeep until someone sets it');
select t_ok(asset_by_code('SN-1') -> 'asset' ->> 'warranty_ends' = '2099-01-31' and (asset_by_code('SN-1') ->> 'may_open')::boolean, 'Scanning its serial number finds it with its warranty');
