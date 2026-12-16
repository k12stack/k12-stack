-- The iPhone app's scanner (0234): a tag or a plate's serial number finds the asset and its work orders.
-- Run: core/tests/run.sh stacks/facilities/tests/app_scan.test.sql
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAUL '00000000-0000-0000-0000-000000000010'
update asset_details set serial = 'SN-4471-AB', model = 'RTU-48' where asset = (select id from records where kind = 'asset' and key = 'RTU-3');
set role authenticated;

select set_config('request.jwt.claim.sub', :'MIKE', false);
select (create_work_order('No cooling in 104', null, 'RBE', 'RTU-3', 'High', null, 'Web form', :'TOM')) ->> 'id' as wo \gset

select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((asset_by_code('RTU-3') -> 'asset' ->> 'name') = 'RTU-3 rooftop unit (rooms 101-118)', 'A tag finds its asset');
select t_ok((asset_by_code('  rtu-3 ') ->> 'found')::boolean, 'in any case, with spaces around it');
select t_ok((asset_by_code('sn-4471-ab') -> 'asset' ->> 'key') = 'RTU-3', 'The serial number from the plate finds it too');
select t_ok((asset_by_code('RTU-3') -> 'campus' ->> 'key') = 'RBE', 'It says which campus');
select t_ok((asset_by_code('RTU-3') -> 'history' -> 0 ->> 'id') = :'wo', 'and lists its work orders, newest first');
select t_ok((asset_by_code('RTU-3') ->> 'open')::int = 1, 'and how many are open');
select t_ok(t_allowed(asset_by_code('NOPE-1')) and not (asset_by_code('NOPE-1') ->> 'found')::boolean, 'An unknown code is simply not found');
select t_ok(not (asset_by_code('') ->> 'found')::boolean and not (asset_by_code(repeat('x', 121)) ->> 'found')::boolean,
            'An empty or overlong code finds nothing');

select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok((asset_by_code('RTU-3') ->> 'found')::boolean, 'Staff outside Facilities can look equipment up');

select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000ff', false);
select t_ok(not t_allowed(asset_by_code('RTU-3')), 'Someone who is not on staff can''t');
reset role;
