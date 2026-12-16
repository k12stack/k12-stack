-- 0230 Mileage the iPhone app tracked. MONEY. The phone sends a day's miles only after the person approves the day;
-- the server never receives a location. Run: core/tests/run.sh stacks/finance/tests/tracked-mileage.test.sql
--
-- Tom: HVAC technician, reports to Mike. Rita: Facility Rentals, not his supervisor and not finance. Ray: AP Specialist.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set RITA '00000000-0000-0000-0000-000000000016'
\set CFO  '00000000-0000-0000-0000-000000000003'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select _mileage_today() as today \gset
-- Every district starts at the owner's $0.75 (0232). Here the rate is emptied to show nothing is sent without one.
update settings set value = 'null' where key = 'travel_mileage_rate';
set role authenticated;

select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('199-13-6411.00-999', 'Staff travel', '199', '13', '6411', '999', '11', '00')), 'A travel account');

-- ===== Until the district sets its rate and account, nothing is sent =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select my_mileage() as m \gset
select t_ok((:'m'::jsonb ->> 'allowed')::boolean and not (:'m'::jsonb ->> 'ready')::boolean, 'Tom may track, but the district is not ready');
select t_ok((:'m'::jsonb ->> 'reason') like '%mileage rate or the account that pays tracked mileage%', 'and the phone is told what is missing');
select t_ok(not (:'m'::jsonb ->> 'counts_commute')::boolean and not (:'m'::jsonb ->> 'commute_set')::boolean,
  'An empty commute setting leaves the commute out');
select t_ok((log_tracked_mileage((:'today'::date) - 1, 18.4, 'Campus visits') ->> 'reason') like '%mileage rate%', 'No rate, no claim');
reset role;
-- A new district's settings are copied from the demo's by insert (0014): a rate set there does not come along.
create temp table mileage_rate as select * from settings where key = 'travel_mileage_rate';
delete from settings where key = 'travel_mileage_rate';
insert into settings select * from mileage_rate;
select t_ok((select value from settings where key = 'travel_mileage_rate') = '0.75'::jsonb, 'A copied setting arrives at the owner''s $0.75 a mile');
delete from settings where key = 'travel_mileage_rate';
update mileage_rate set value = '0.7', basis = 'Demo value (synthetic).';
insert into settings select * from mileage_rate;
select t_ok((select value from settings where key = 'travel_mileage_rate') = '0.75'::jsonb
            and (select basis from settings where key = 'travel_mileage_rate') like 'Owner default%',
  'A new district never inherits the demo''s figure: it starts at $0.75');
update settings set value = '0.5' where key = 'travel_mileage_rate';
set role authenticated;
select t_ok((log_tracked_mileage((:'today'::date) - 1, 18.4, 'Campus visits') ->> 'reason') like '%account that pays tracked mileage%', 'No account, no claim');
reset role;
update settings set value = '"199-13-6411.00-999"' where key = 'travel_mileage_account';
set role authenticated;
select t_ok((my_mileage() ->> 'ready')::boolean and (my_mileage() ->> 'account') = 'Staff travel', 'With both set, the phone may send days');

-- ===== What is refused =====
select t_ok(not t_allowed(log_tracked_mileage((:'today'::date) + 1, 10, 'Campus visits')), 'A day that has not happened is refused');
select t_ok(not t_allowed(log_tracked_mileage((:'today'::date) - 1, 0, 'Campus visits')), 'A day with no miles is refused');
select t_ok(not t_allowed(log_tracked_mileage((:'today'::date) - 1, 1200, 'Campus visits')), 'More than 1,000 miles in a day is refused');
select t_ok(not t_allowed(log_tracked_mileage((:'today'::date) - 1, 10, '  ')), 'A day needs what the driving was for');
reset role;
select t_ok(not has_function_privilege('anon', 'my_mileage()', 'execute') and not has_function_privilege('anon', 'log_tracked_mileage(date, numeric, text)', 'execute'),
  'A visitor who is not signed in cannot reach either function');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);

-- ===== A day approved on the phone becomes a line on his month's report =====
select log_tracked_mileage((:'today'::date), 18.44, 'Campus visits (3 trips)') as d \gset
select t_ok(t_allowed(:'d'::jsonb) and (:'d'::jsonb ->> 'miles')::numeric = 18.4 and (:'d'::jsonb ->> 'amount')::numeric = 9.2,
  'Today''s 18.4 miles become $9.20 at the district''s rate');
select :'d'::jsonb ->> 'report' as er \gset
select t_ok(:'er' like 'ER-%', 'on an ordinary expense report');
select t_ok((select mileage_month from expense_reports where id = :'er') = date_trunc('month', (:'today'::date))::date
            and (select status from expense_reports where id = :'er') = 'Draft', 'his draft report for this month');
select log_tracked_mileage((:'today'::date), 20, 'Campus visits (4 trips)') as d2 \gset
select t_ok((:'d2'::jsonb ->> 'replaced')::boolean and (:'d2'::jsonb ->> 'report') = :'er'
            and (select count(*) from expense_lines where report = :'er') = 1
            and (select quantity from expense_lines where report = :'er') = 20, 'Approving the day again puts it in place of the first, not beside it');
select t_ok((select tracked and kind = 'Mileage' from expense_lines where report = :'er'), 'The line says it came from the phone');
select t_ok(jsonb_array_length(my_mileage() -> 'days') = 1 and (my_mileage() -> 'open_report' ->> 'id') = :'er'
            and (my_mileage() -> 'open_report' ->> 'miles')::numeric = 20, 'The phone reads back the day it sent and the month so far');
select t_ok(not exists (select 1 from information_schema.columns
                         where table_name in ('expense_reports', 'expense_lines') and column_name ~ '(lat|lon|lng|location|route|geo)'),
  'No location is stored with the report or its lines');

-- ===== Who reads it: the same people as any expense report =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(exists (select 1 from expense_lines where report = :'er'), 'His supervisor reads the day');
select t_ok((my_mileage() ->> 'allowed')::boolean and jsonb_array_length(my_mileage() -> 'days') = 0, 'and sees only his own days on his own phone');
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok(not exists (select 1 from expense_lines where report = :'er'), 'Someone he does not report to does not read it');

-- ===== Sent for approval, the day is fixed =====
reset role;
insert into hr_employees (person, hire_date, created_by) values (:'TOM', current_date - 400, :'CFO');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(submit_expense_report(:'er')), 'Tom sends the month''s report when he chooses');
select t_ok((log_tracked_mileage((:'today'::date), 25, 'Campus visits') ->> 'reason') like '%already sent for approval%',
  'A day already sent cannot be changed from the phone');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(decide_expense_report(:'er', true)), 'His supervisor approves it as any other report');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((my_mileage() -> 'open_report') = 'null'::jsonb or (my_mileage() -> 'open_report') is null, 'and no open month report is left');
select t_ok(t_allowed(log_tracked_mileage((:'today'::date) - 1, 7.5, 'Warehouse run')) , 'A day not yet sent goes on a new report for the month');
select t_ok((my_mileage() -> 'open_report' ->> 'id') <> :'er', 'which is a new draft, not the approved one');

