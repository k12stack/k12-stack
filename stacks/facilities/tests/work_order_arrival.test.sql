-- "Your technician is on site" (0235): who hears, when, and that nothing about where the technician is is kept.
-- Run: core/tests/run.sh stacks/facilities/tests/work_order_arrival.test.sql
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAUL '00000000-0000-0000-0000-000000000010'

-- Work hours: Monday to Friday, 6 AM to 6 PM where the district is (Central by default).
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(_arrival_in_work_hours('2026-12-16 15:00+00') and not _arrival_in_work_hours('2026-12-16 02:00+00')
            and not _arrival_in_work_hours('2026-12-19 16:00+00'), 'Only weekday working hours count');
-- The rest of the test runs as if it were a working hour.
create or replace function _arrival_in_work_hours(p_at timestamptz default now()) returns boolean
language sql stable set search_path = public as $$ select true $$;

set role authenticated;
-- Paul reports a leak; Mike assigns it to Tom.
select set_config('request.jwt.claim.sub', :'PAUL', false);
select (create_work_order('Water on the floor in the library', null, 'RBE')) ->> 'id' as wo \gset
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(update_work_order(:'wo', 'Dispatched', :'TOM')), 'Mike assigns it to Tom');

select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(arrival_notices()) and not (arrival_notices() ->> 'on')::boolean, 'Arrival notices start off');
select t_ok(arrival_notices() ->> 'explain' ~ 'person who opened it', 'and say who is told');
select t_ok(not t_allowed(work_order_arrived(:'wo')), 'Nothing is sent while they are off');
select t_ok(t_allowed(set_arrival_notices(true)), 'Tom turns them on');
select t_ok((work_order_arrived(:'wo') ->> 'sent')::boolean, 'Arriving tells the person who opened it');
select t_ok(not (work_order_arrived(:'wo') ->> 'sent')::boolean, 'once a day');

select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(work_order_arrived(:'wo')), 'Someone it is not assigned to sends nothing');

reset role;
select t_ok((select count(*) = 1 from notifications where person = :'PAUL' and topic = 'facilities.technician_arrived'), 'Paul has one notice');
select t_ok(not exists (select 1 from notifications where person = :'TOM' and topic = 'facilities.technician_arrived'), 'Tom is not told about himself');
select t_ok((select body from notifications where person = :'PAUL' and topic = 'facilities.technician_arrived') !~* 'water|library|tom',
            'The notice says only which work order, not what or who');
select t_ok((select label from notification_topics where topic = 'facilities.technician_arrived') = 'Your technician is on site',
            'On a Lock Screen it reads only that the technician is on site');
select t_ok(not exists (select 1 from information_schema.columns where table_name = 'work_order_arrivals' and column_name ~ 'lat|lng|lon|place|where'),
            'No location is kept');

set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(set_arrival_notices(false)), 'Tom turns them off');
select t_ok(not (arrival_notices() ->> 'on')::boolean, 'Turning it off stops it');
select t_ok(not t_allowed(work_order_arrived(:'wo')), 'and nothing more is sent');
reset role;
select t_ok(not has_table_privilege('authenticated', 'work_order_arrivals', 'select')
            and not has_table_privilege('authenticated', 'arrival_notice_consent', 'select'), 'The tables are read only through the functions');
