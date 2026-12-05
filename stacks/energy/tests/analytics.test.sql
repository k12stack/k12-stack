-- Energy Stack, phase 4 (0166): budgets and variance, drift against last year, forecasts with a range, degree days.
-- Run: core/tests/run.sh stacks/energy/tests/analytics.test.sql
\set EVA '00000000-0000-0000-0000-0000000000e1'
\set CLK '00000000-0000-0000-0000-0000000000e3'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'EVA'), (:'CLK');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'EVA', :'EVA', 'Eva Stone', 'Energy Manager', 3, 'eva@district.example'), (:'CLK', :'CLK', 'Clara Kim', 'Energy Clerk', 1, 'clara@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('energy', 'Energy Management', 'department', 'supt', :'EVA');
insert into role_assignments (person_id, department_id, role) values (:'EVA', 'energy', 'Manager'), (:'CLK', 'energy', 'Clerk');
update authority_rules set department = 'energy' where action like 'energy.%' and role_min is not null;
-- the fiscal year started four months ago, whatever today is
update settings set value = to_jsonb(extract(month from current_date - interval '4 months')::int) where key = 'energy_fiscal_start_month';

set role authenticated;
select set_config('request.jwt.claim.sub', :'EVA', false);
select t_ok(t_allowed(save_utility_provider('Gulf Coast Electric', '{electricity}')) and t_allowed(save_energy_site('RBE', 'Main building', 80000)) and t_allowed(save_energy_site('RBE', 'Gym', 20000))
        and t_allowed(save_utility_account('Gulf Coast Electric', 'E-1', 'electricity')) and t_allowed(save_utility_account('Gulf Coast Electric', 'E-2', 'electricity'))
        and t_allowed(save_meter('E-1', 'M-A', 'kWh', '[{"site":"Main building","share":1}]')) and t_allowed(save_meter('E-2', 'M-B', 'kWh', '[{"site":"Gym","share":1}]')), 'Two buildings, each with its own account');

-- 18 monthly bills each. Main building: this year's use is 12% above last year's. Gym: flat.
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok((select bool_and(t_allowed(enter_utility_bill('E-1', current_date - 30 * n - 29, current_date - 30 * n, case when n < 12 then 3360 else 3000 end, case when n < 12 then 33600 else 30000 end, null, 'A-' || n))
                         and t_allowed(enter_utility_bill('E-2', current_date - 30 * n - 29, current_date - 30 * n, 1000, 10000, null, 'B-' || n))) from generate_series(0, 17) n), 'Eighteen months of bills on each');
select t_ok(not t_allowed(save_energy_budget('RBE', 'Main building', 'electricity', current_date, 3000)), 'A Clerk cannot set a budget');
select set_config('request.jwt.claim.sub', :'EVA', false);
select t_ok((select bool_and(t_allowed(save_energy_budget('RBE', 'Main building', 'electricity', (date_trunc('month', current_date) - make_interval(months => n))::date, 3000))
                         and t_allowed(save_energy_budget('RBE', 'Gym', 'electricity', (date_trunc('month', current_date) - make_interval(months => n))::date, 1100))) from generate_series(0, 4) n), 'Budgets by month for both buildings');
select t_ok(not t_allowed(save_energy_budget('RBE', 'Pool', 'electricity', current_date, 10)) and not t_allowed(save_energy_budget('RBE', 'Gym', 'electricity', current_date, -5)), 'A budget needs a real building and an amount of zero or more');

select run_energy_detectors() \g /dev/null
create temp table ex as select x.* from jsonb_to_recordset(energy_command_center() -> 'exceptions') as x(kind text, site text, severity text, est_monthly_cost numeric, description text, evidence jsonb, confidence numeric);
select t_ok((select count(*) from ex where kind = 'over_budget') = 1 and (select site = 'Riverbend Elementary, Main building' and est_monthly_cost between 330 and 480 and (evidence ->> 'actual')::boolean from ex where kind = 'over_budget'),
            'Main building is over budget by about $112 a day against $3,000 a month, from bills spread over the days they cover; the gym, under its budget, is not reported');
select t_ok((select count(*) from ex where kind = 'drift') = 1 and (select site like '%Main building' and description like '%12% higher%' and description like '%not adjusted for weather%' and confidence = 0.6 from ex where kind = 'drift'),
            'Main building''s use has crept up 12% on last year; with no temperatures loaded it says the comparison is not adjusted for weather');

-- the same comparison per degree day: this year was milder, so the real rise is larger
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(load_weather_day('KRBE', current_date + 3, 70)) and not t_allowed(load_weather_day('KRBE', current_date, 400)), 'A temperature from the future or off the scale is refused');
select t_ok((select bool_and(t_allowed(load_weather_day('KRBE', d::date, case when d > current_date - 100 then 75 else 77 end))) from generate_series(current_date - 460, current_date, interval '1 day') d), 'Daily temperatures: 10 degree days a day this year, 12 last year');
select set_config('request.jwt.claim.sub', :'EVA', false);
select t_ok(t_allowed(set_site_weather_station('RBE', 'Main building', 'KRBE')), 'Main building uses that station');
select run_energy_detectors() \g /dev/null
select t_ok((select (x -> 'evidence' ->> 'weather_adjusted')::boolean and x ->> 'description' like '%34% higher, compared per degree day%' and (x ->> 'confidence')::numeric = 0.8
               from jsonb_array_elements(energy_command_center() -> 'exceptions') x where x ->> 'kind' = 'drift'), 'With temperatures loaded the rise is 34% per degree day, and it says how it was compared');

-- ===== forecast =====
select t_ok((select (f ->> 'expected')::numeric = 3763 and (f ->> 'low')::numeric = 3763 and (f ->> 'high')::numeric = 3763 and f ->> 'basis' like 'The bill for the same month last year%'
               from jsonb_array_elements(energy_budget_overview() -> 'forecast') f where f ->> 'account_number' = 'E-1'), 'Next month for E-1: the bill from the same month last year ($3,360) times 112%, with its range and its method in words');
select t_ok(t_allowed(save_utility_account('Gulf Coast Electric', 'E-3', 'electricity')), 'A new account');
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(t_allowed(enter_utility_bill('E-3', current_date - 30, current_date - 1, 500, 5000)), 'with one bill');
select set_config('request.jwt.claim.sub', :'EVA', false);
select t_ok((select f -> 'expected' = 'null'::jsonb from jsonb_array_elements(energy_budget_overview() -> 'forecast') f where f ->> 'account_number' = 'E-3')
        and (energy_budget_overview() -> 'forecast_total' ->> 'without')::int = 1, 'An account with too little history has no forecast, and the total says one account is left out');
select t_ok((select (s ->> 'variance_pct')::numeric between 10 and 17 from jsonb_array_elements(energy_budget_overview() -> 'sites') s where s ->> 'name' = 'Main building')
        and (select (s ->> 'variance_pct')::numeric < 0 from jsonb_array_elements(energy_budget_overview() -> 'sites') s where s ->> 'name' = 'Gym'), 'The screen shows each building against its budget for the year so far');
select t_ok((import_rows('energy_budgets', '[{"location_key":"RBE","site":"Gym","commodity":"water","month":"2026-09-01","amount":"150"}]', true) ->> 'errors')::int = 0
        and (import_rows('weather_days', '[{"station":"KRBE","day":"2026-01-05","avg_temp_f":"48.5"}]', true) ->> 'errors')::int = 0, 'Budgets and temperatures load from a file');
do $$ begin
  begin perform 1 from energy_budgets; raise exception 'FAIL - the browser read energy_budgets'; exception when insufficient_privilege then null; end;
end $$;
reset role;
