-- 0232 Mileage, part 2: the month's report goes for approval by itself, at $0.75 a mile, and waits on the supervisor.
-- MONEY. Run: core/tests/run.sh stacks/finance/tests/mileage-monthly.test.sql
--
-- Tom: HVAC technician, reports to Mike. Dana: Mike's director. Rita: not in Tom's line.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set DANA '00000000-0000-0000-0000-000000000005'
\set RITA '00000000-0000-0000-0000-000000000016'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select _mileage_today() as today \gset

-- ===== $0.75 a mile unless the district changes it =====
select t_ok((select value from settings where key = 'travel_mileage_rate') = '0.75'::jsonb
            and (select basis from settings where key = 'travel_mileage_rate') like 'Owner default%',
  'The district starts at the owner''s $0.75 a mile');
select t_ok((select owner = 'cfo' and category = 'Finance' and description like '%IRS business rate%' from settings where key = 'travel_mileage_rate'),
  'Finance changes it in Settings, which says what the IRS rate is');

set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('199-13-6411.00-999', 'Staff travel', '199', '13', '6411', '999', '11', '00')), 'A travel account');
reset role;
update settings set value = '"199-13-6411.00-999"' where key = 'travel_mileage_account';
insert into hr_employees (person, hire_date, created_by) values (:'TOM', current_date - 400, :'CFO');

-- ===== A day approved on the phone, priced at $0.75 =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select log_tracked_mileage((:'today'::date), 20, 'Campus visits') as d \gset
select t_ok((:'d'::jsonb ->> 'amount')::numeric = 15, '20 miles at $0.75 are $15.00');
select :'d'::jsonb ->> 'report' as er \gset
select t_ok((my_mileage() -> 'open_report' ->> 'sends_on')::date = (date_trunc('month', (:'today'::date)) + interval '1 month')::date + 2
            and (my_mileage() ->> 'auto_send')::boolean, 'The phone is told the day the month goes for approval by itself: the 3rd of next month');
reset role;
select t_ok(_tracked_mileage_sends_on('2026-11-01') = '2026-12-03', 'November''s report goes on December 3');

-- ===== The month is not over: nothing goes =====
reset role;
select t_ok(submit_tracked_mileage_all() = 0 and (select status from expense_reports where id = :'er') = 'Draft',
  'This month''s draft waits for the month to end');

-- ===== Last month's draft goes for approval by itself =====
update expense_reports set mileage_month = (date_trunc('month', (:'today'::date)) - interval '1 month')::date where id = :'er';
update expense_lines set on_date = (date_trunc('month', (:'today'::date)) - interval '1 month')::date + 4 where report = :'er';
-- An empty draft for an older month has nothing to send.
insert into expense_reports (traveler, account, mileage_month)
  select :'TOM', account, (date_trunc('month', (:'today'::date)) - interval '2 month')::date from expense_reports where id = :'er'
  returning id as empty \gset
select (case when extract(day from (:'today'::date)) >= 3 then 1 else 0 end) as due \gset
select t_ok(submit_tracked_mileage_all() = :due, 'On or after the 3rd, last month''s report is sent');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
-- The rest of the file needs it sent, whatever today is.
update expense_reports set mileage_month = (date_trunc('month', (:'today'::date)) - interval '2 month')::date where id = :'er';
update expense_lines set on_date = (date_trunc('month', (:'today'::date)) - interval '2 month')::date + 4 where report = :'er';
select submit_tracked_mileage_all() >= 0;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select status = 'Submitted' and submitted_at is not null from expense_reports where id = :'er'), 'It is Submitted, as if Tom had sent it');
select t_ok((select status from expense_reports where id = :'empty') = 'Draft', 'A draft with no days is not sent');
select t_ok(exists (select 1 from audit_log where detail like :'er' || ' sent for approval by itself%' and detail like '%approved by the traveler on the phone%'),
  'The log says it went by itself, on the traveler''s daily approvals');

-- ===== It waits on his supervisor, with its checks =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select x as item from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'finance.expense_reports' and x ->> 'key' = :'er' \gset
select t_ok(:'item'::jsonb ->> 'title' like 'Approve Tom Vu''s % mileage' and :'item'::jsonb ->> 'detail' like '$15.00 · 20 miles · 1 day',
  'Mike, his supervisor, has it on his list');
select my_work_review('finance.expense_reports', :'er') as rv \gset
select t_ok((:'rv'::jsonb -> 'review' -> 'rec' ->> 'tone') = 'ok'
            and (:'rv'::jsonb -> 'review' -> 'rec' -> 'reasons' -> 0 ->> 'text') like 'Tom Vu approved each of the 1 days%',
  'The card says Tom signed off each day on the phone, and recommends approving');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = :'er'),
  'It is not on the list of Mike''s director');
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = :'er'), 'or of anyone outside his line');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = :'er'), 'or on Tom''s own');

select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(decide_expense_report(:'er', true)), 'Mike approves it through the ordinary approval');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = :'er'), 'and it leaves his list');
reset role;
select t_ok((select invoice is not null from expense_reports where id = :'er'), 'It becomes an invoice for the next payment run');

-- ===== A returned report waits for Tom, not the clock =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select log_tracked_mileage((:'today'::date) - 1, 12, 'Warehouse run') ->> 'report' as er2 \gset
reset role;
update expense_reports set mileage_month = (date_trunc('month', (:'today'::date)) - interval '2 month')::date where id = :'er2';
select submit_tracked_mileage_all() >= 0;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(decide_expense_report(:'er2', false, 'The warehouse run was a personal errand.')), 'Mike returns a report with a reason');
reset role;
select submit_tracked_mileage_all() >= 0;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select status from expense_reports where id = :'er2') = 'Returned', 'A returned report is not sent again by itself');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((my_mileage() -> 'open_report' ->> 'status') = 'Returned' and (my_mileage() -> 'open_report' -> 'sends_on') = 'null'::jsonb,
  'Tom sees it returned, with no date it goes by itself');

reset role;
select t_ok(not has_function_privilege('authenticated', 'submit_tracked_mileage_all()', 'execute')
            and not has_function_privilege('authenticated', 'finance_expense_report_todo(jsonb)', 'execute')
            and not has_function_privilege('authenticated', 'finance_expense_report_review(jsonb)', 'execute'),
  'No one signed in can send others'' reports or call the list and checks directly');
