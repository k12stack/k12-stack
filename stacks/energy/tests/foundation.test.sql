-- Energy Stack, phase 1 (0163): setup, bills, interval readings, the first four detectors, the ranked exception list.
-- Run: core/tests/run.sh stacks/energy/tests/foundation.test.sql
\set EVA '00000000-0000-0000-0000-0000000000e1'
\set MAX '00000000-0000-0000-0000-0000000000e2'
\set CLK '00000000-0000-0000-0000-0000000000e3'
\set RAY '00000000-0000-0000-0000-000000000014'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

insert into auth.users (id) values (:'EVA'), (:'MAX'), (:'CLK');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'EVA', :'EVA', 'Eva Stone', 'Energy Manager', 3, 'eva@district.example'),
  (:'MAX', :'MAX', 'Max Reed', 'Energy Specialist', 2, 'max@district.example'),
  (:'CLK', :'CLK', 'Clara Kim', 'Energy Clerk', 1, 'clara@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('energy', 'Energy Management', 'department', 'supt', :'EVA');
insert into role_assignments (person_id, department_id, role) values (:'EVA', 'energy', 'Manager'), (:'MAX', 'energy', 'Specialist'), (:'CLK', 'energy', 'Clerk');
update authority_rules set department = 'energy' where action like 'energy.%' and role_min is not null;
update settings set value = '"America/Chicago"' where key = 'district_timezone';

select t_ok((select status from stack_catalog where app_id = 'energy') = 'live', 'The Energy Stack is live in the catalog');

set role authenticated;
-- ===== setup: Manager and above =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(save_utility_provider('Gulf Coast Electric')), 'A Clerk cannot set up a provider');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(save_utility_provider('Gulf Coast Electric')) and energy_command_center() is null, 'Someone outside Energy Management cannot set up or see the command center');

select set_config('request.jwt.claim.sub', :'EVA', false);
select t_ok(t_allowed(save_utility_provider('Gulf Coast Electric', '{electricity}', 'V-GCELEC')) and t_allowed(save_utility_provider('City Water', '{water}')), 'The Manager adds two providers');
select t_ok(not t_allowed(save_utility_provider('Nope Power', '{}', 'V-NOPE')), 'A provider can''t point at a vendor Business and Finance does not have');
select t_ok(not t_allowed(save_energy_site('NOWHERE', 'Main building')), 'A site needs a real location');
select t_ok(t_allowed(save_energy_site('RBE', 'Main building', 80000, 1998, 600)) and t_allowed(save_energy_site('RBE', 'Gym', 20000)), 'Riverbend gets two buildings');
select t_ok(t_allowed(save_energy_site('RBE', 'Main building', 82000))
            and (select jsonb_array_length(energy_command_center() -> 'sites')) = 2, 'Saving a site again updates it; it is not duplicated');
select t_ok(not t_allowed(save_utility_account('Gulf Coast Electric', 'E-1', 'electricity', null, null, 30, 'NOPE')), 'An account''s ledger code must be in the chart of accounts');
select t_ok(t_allowed(save_utility_account('Gulf Coast Electric', 'E-1', 'electricity', '1 River Rd', 'Large general service', 30, 'SUP'))
        and t_allowed(save_utility_account('Gulf Coast Electric', 'E-2', 'electricity')) and t_allowed(save_utility_account('Gulf Coast Electric', 'E-3', 'electricity'))
        and t_allowed(save_utility_account('City Water', 'W-1', 'water')), 'Four utility accounts');
select t_ok(not t_allowed(save_meter('E-1', 'M-A', 'kWh', '[{"site":"Main building","share":0.8},{"site":"Gym","share":0.4}]', 'Main', 1, 60)), 'A meter''s building shares can''t pass 100%');
select t_ok(not t_allowed(save_meter('E-1', 'M-A', 'kWh', '[{"site":"Pool","share":1}]', 'Main', 1, 60)), 'A meter can''t serve a building that is not set up');
select t_ok(t_allowed(save_meter('E-1', 'M-A', 'kWh', '[{"site":"Main building","share":0.8},{"site":"Gym","share":0.2}]', 'Main service', 1, 60))
        and t_allowed(save_meter('E-2', 'M-B', 'kWh', '[{"site":"Gym","share":1}]', 'Gym service', 1, 60))
        and t_allowed(save_meter('E-3', 'M-C', 'kWh', '[{"site":"Main building","share":1}]', 'Kitchen', 2, 60))
        and t_allowed(save_meter('E-1', 'M-A1', 'kWh', '[]', 'Chiller submeter', 1, 60, 'manual', 'M-A')), 'Three meters and a submeter; one meter serves two buildings');
select t_ok(not t_allowed(save_meter('E-1', 'M-SIM', 'kWh', '[]', 'Sim', 1, 60, 'simulated')), 'A simulated meter is refused outside the demo district');

-- ===== bills: a Clerk enters them =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok((select bool_and(t_allowed(enter_utility_bill('E-1', (current_date - 30 * n - 29), (current_date - 30 * n), 3000, 30000, 120, 'INV-' || n))) from generate_series(2, 5) n), 'The Clerk enters four months of bills');
select t_ok(not t_allowed(enter_utility_bill('E-1', current_date - 149, current_date - 120, 3000, 30000, 120, 'INV-4')), 'The same bill twice is refused');
select t_ok(not t_allowed(enter_utility_bill('E-9', current_date - 30, current_date - 1, 100)), 'A bill for an account not on file is refused');
select t_ok(not t_allowed(enter_utility_bill('E-1', current_date - 10, current_date + 30, 100)), 'A service period that ends in the future is refused');
select t_ok(t_allowed(enter_utility_bill('E-1', current_date - 59, current_date - 31, 5200, 31000, 190, 'INV-1')), 'A bill far above the usual is entered');

-- ===== readings: nothing made up =====
select t_ok(not t_allowed(load_meter_readings('M-A', jsonb_build_array(jsonb_build_object('at', now() - interval '1 hour', 'value', 5), jsonb_build_object('at', now() - interval '2 hours')))),
            'A file with a row that has no value is refused whole: a missing reading stays missing');
reset role;
select t_ok((select count(*) from meter_readings) = 0, 'and nothing was stored');
set role authenticated;

-- 40 days of hourly data, in district time: 100 an hour on weekday days, 20 otherwise.
create temp table shape as
  select h at time zone 'America/Chicago' as at, (h::date) d, extract(hour from h)::int hr, extract(isodow from h)::int dow
    from generate_series(date_trunc('hour', now() at time zone 'America/Chicago') - interval '40 days', date_trunc('hour', now() at time zone 'America/Chicago') - interval '1 hour', interval '1 hour') h;
grant select on shape to authenticated;
-- M-A: the last 7 nights run at 60 instead of 20
select t_ok((load_meter_readings('M-A', (select jsonb_agg(jsonb_build_object('at', at, 'demand', 100, 'value',
          case when hr < 4 and d > (now() at time zone 'America/Chicago')::date - 7 then 60 when dow < 6 and hr between 7 and 16 then 100 else 20 end)) from shape)) ->> 'loaded')::int = 960, 'Main service: 40 days loaded');
-- M-B: weekends run like weekdays
select t_ok(t_allowed(load_meter_readings('M-B', (select jsonb_agg(jsonb_build_object('at', at, 'value', case when hr between 7 and 16 then 100 else 20 end)) from shape))), 'Gym service loaded');
-- M-C: stopped reporting 30 hours ago; multiplier 2
select t_ok(t_allowed(load_meter_readings('M-C', (select jsonb_agg(jsonb_build_object('at', at, 'value', 10)) from shape where at < now() - interval '30 hours'))), 'Kitchen loaded, then silent');
reset role;
select t_ok((select max(value) from meter_readings r join meters m on m.id = r.meter where m.meter_number = 'M-C') = 20, 'The meter''s multiplier is applied on the way in');
set role authenticated;

-- ===== detectors =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(run_energy_detectors()), 'A Clerk cannot run the detectors');
select set_config('request.jwt.claim.sub', :'MAX', false);
select t_ok((run_energy_detectors() ->> 'raised_or_refreshed')::int = 6, 'The detectors raise six exceptions');
create temp table ex as select x.* from jsonb_to_recordset(energy_command_center() -> 'exceptions')
  as x(id uuid, kind text, title text, severity text, est_monthly_cost numeric, priority int, status text, site text, meter text, evidence jsonb, sample boolean, confidence numeric);
select t_ok((select count(*) from ex) = 6 and (select array_agg(kind order by kind) from ex) = '{bill_demand,bill_jump,bill_rate,missing_data,overnight,weekend}', 'Overnight, weekend, silent meter, and three findings on the high bill (0164 added two)');
select t_ok((select meter = 'M-A' and site = 'Riverbend Elementary, Main building' and est_monthly_cost between 400 and 600 and (evidence ->> 'normal_nightly')::numeric = 80
               -- Between 3 and 4 a.m. tonight has three of its four night hours in, which the detector counts as a night (it takes 75%): six nights of 240 and one of 180
               and (evidence ->> 'recent_nightly')::numeric = case when extract(hour from now() at time zone 'America/Chicago') = 3 then 231.4 else 240 end from ex where kind = 'overnight'),
            'Overnight: Main service, 240 a night against a normal 80, costed at the account''s own billed rate');
select t_ok((select evidence ->> 'cost_is' like 'an estimate%' from ex where kind = 'overnight'), 'The dollar figure says it is an estimate, and how it was worked out');
select t_ok((select meter = 'M-B' and est_monthly_cost is null from ex where kind = 'weekend'), 'Weekend: the gym. No bills on that account, so no dollar figure is invented');
select t_ok((select meter = 'M-C' and (evidence ->> 'hours_silent')::int between 29 and 32 and severity = 'Medium' from ex where kind = 'missing_data'), 'Silent meter: the kitchen, about 30 hours');
select t_ok((select est_monthly_cost > 2000 and severity = 'Medium' from ex where kind = 'bill_jump'), 'Bill jump: the $5,200 bill against $100 a day');
select t_ok((select array_agg(kind order by priority desc) from ex) = (select array_agg(kind order by priority desc, kind) from ex)
        and (select kind from ex order by priority desc limit 1) = 'bill_rate', 'The list is ranked: the most money first');
select t_ok(not (select bool_or(sample) from ex) and (energy_command_center() ->> 'sample')::boolean = false, 'None of it is marked sample data, because none of it is simulated');
select t_ok((run_energy_detectors() ->> 'raised_or_refreshed')::int = 6 and jsonb_array_length(energy_command_center() -> 'exceptions') = 6, 'Running again refreshes the same six; no duplicates');

-- ===== the command center =====
select t_ok((energy_command_center() -> 'meters' ->> 'interval')::int = 4 and (energy_command_center() -> 'meters' ->> 'reporting')::int = 2, 'Two of four interval meters are reporting');
select t_ok((energy_command_center() ->> 'cost_12m')::numeric = 17200 and (energy_command_center() -> 'peak_demand' ->> 'value')::numeric = 100, 'Cost and peak demand come from the bills and readings');
select t_ok((select (s ->> 'open')::int = 5 and (s ->> 'eui')::numeric > 0 from jsonb_array_elements(energy_command_center() -> 'sites') s where s ->> 'name' = 'Main building'), 'Main building carries five open exceptions and an energy use intensity');
select t_ok((select count(*) filter (where h ->> 'v' is null) between 29 and 31 from jsonb_array_elements(meter_profile((select meter_id from jsonb_to_recordset(energy_command_center() -> 'exceptions') x(kind text, meter_id uuid) where kind = 'missing_data'), 3) -> 'hours') h),
            'The silent meter''s chart shows its missing hours as missing, not as zero');

-- ===== working an exception =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(work_energy_exception((select id from ex where kind = 'weekend'), 'Acknowledged')), 'A Clerk cannot work an exception');
select set_config('request.jwt.claim.sub', :'MAX', false);
select t_ok(t_allowed(work_energy_exception((select id from ex where kind = 'weekend'), 'Acknowledged', null, :'MAX')), 'The Specialist acknowledges one and takes it');
select t_ok(not t_allowed(work_energy_exception((select id from ex where kind = 'weekend'), 'Resolved')), 'Resolving needs a note');
select t_ok(t_allowed(work_energy_exception((select id from ex where kind = 'weekend'), 'Dismissed', 'Weekend league uses the gym; this is expected.')), 'Dismissed with the reason');
select t_ok((run_energy_detectors() ->> 'raised_or_refreshed')::int = 5 and jsonb_array_length(energy_command_center() -> 'exceptions') = 5, 'A dismissed exception is not raised again the next hour');
select t_ok((energy_command_center() -> 'closed_30' ->> 'dismissed')::int = 1, 'and it is counted as closed');

-- ===== bulk load =====
select set_config('request.jwt.claim.sub', :'EVA', false);
select t_ok((import_rows('utility_providers', '[{"name":"Bayou Gas","commodities":"natural_gas, propane"}]', true) ->> 'errors')::int = 0, 'Providers load from a file');
select t_ok((import_rows('energy_sites', '[{"location_key":"RBE","name":"Annex","floor_area_sqft":"9000"}]', true) ->> 'errors')::int = 0, 'Buildings load from a file');
select t_ok((import_rows('utility_accounts', '[{"provider":"Bayou Gas","account_number":"G-1","commodity":"natural_gas"}]', true) ->> 'errors')::int = 0, 'Accounts load from a file');
select t_ok((import_rows('utility_meters', '[{"account_number":"G-1","meter_number":"M-G","unit":"therm","location_key":"RBE","site":"Main building","share":"0.7"},{"account_number":"G-1","meter_number":"M-G","unit":"therm","location_key":"RBE","site":"Annex","share":"0.3"}]', true) ->> 'errors')::int = 0,
            'A meter that serves two buildings loads as two rows');
select t_ok((import_rows('utility_meters', '[{"account_number":"G-1","meter_number":"M-G","unit":"therm","location_key":"RBE","site":"Gym","share":"0.3"}]', true) ->> 'errors')::int = 1, 'A third building that takes the shares past 100% is refused');
select t_ok((import_rows('utility_bills', '[{"account_number":"G-1","period_start":"2026-01-01","period_end":"2026-01-30","amount":"410.20","usage":"380"},{"account_number":"G-1","period_start":"2026-01-01","period_end":"2026-01-30","amount":"410.20"}]', true) ->> 'errors')::int = 1,
            'A file with the same bill twice is rejected whole, so nothing is counted twice');

-- ===== the browser reads server functions, never the tables =====
do $$ begin
  begin perform 1 from utility_bills; raise exception 'FAIL - the browser read utility_bills'; exception when insufficient_privilege then null; end;
  begin perform 1 from meter_readings; raise exception 'FAIL - the browser read meter_readings'; exception when insufficient_privilege then null; end;
  begin perform _energy_detect(); raise exception 'FAIL - the browser ran the detector directly'; exception when insufficient_privilege then null; end;
end $$;
reset role;
select t_ok(exists (select 1 from events where name = 'energy.exception.raised') and exists (select 1 from events where name = 'energy.bill.received'), 'Exceptions and bills are announced as events');
select t_ok(exists (select 1 from audit_log where action = 'energy.setup' and outcome = 'Denied'), 'Refusals are logged');
-- 0783: a submeter is inside the meter above it, a unit is converted when it is known, and nothing is guessed when it isn't
reset role;
select round(sum(value)) as main_use from meter_readings r join meters m on m.id = r.meter where m.meter_number in ('M-A', 'M-B', 'M-C') and r.at > now() - interval '30 days' \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'EVA', false);
create temp table sub0 as select energy_command_center() as j;
select t_ok(t_allowed(save_meter('E-1', 'M-A1', 'kWh', '[{"site":"Main building","share":1}]', 'Chiller submeter', 1, 60, 'manual', 'M-A')), 'The chiller submeter serves the main building');
select t_ok(t_allowed(load_meter_readings('M-A1', (select jsonb_agg(jsonb_build_object('at', at, 'value', 15)) from shape))), 'and its readings load');
select t_ok((select (u ->> 'last_30')::numeric = :main_use from jsonb_array_elements(energy_command_center() -> 'use') u where u ->> 'commodity' = 'electricity'), 'The district''s use is the same: the submeter is already in the main meter');
select t_ok((select a.v = b.v from (select s ->> 'eui' v from sub0, jsonb_array_elements(j -> 'sites') s where s ->> 'name' = 'Main building') a, (select s ->> 'eui' v from jsonb_array_elements(energy_command_center() -> 'sites') s where s ->> 'name' = 'Main building') b),
  'and so is the building''s energy per square foot');
reset role;
select t_ok(_energy_kbtu('natural_gas', 'Mcf') = 1026 and _energy_kbtu('natural_gas', 'CCF') = 102.6 and _energy_kbtu('natural_gas', 'therms') = 100 and _energy_kbtu('electricity', 'MWh') = 3412 and _energy_kbtu('natural_gas', 'units') is null, 'Gas in therms, Ccf and Mcf is converted, and an unknown unit is unknown');
set role authenticated;
select t_ok(t_allowed(save_utility_account('Gulf Coast Electric', 'G-1', 'natural_gas')) and t_allowed(save_meter('G-1', 'M-G', 'Mcf', '[{"site":"Main building","share":1}]', 'Boiler gas', 1, 60)), 'A gas meter in Mcf');
select t_ok(t_allowed(load_meter_readings('M-G', (select jsonb_agg(jsonb_build_object('at', at, 'value', 0.1)) from shape where at > now() - interval '10 days'))), 'with ten days of readings');
reset role;
select round(((select sum(r.value) from meter_readings r join meters m on m.id = r.meter where m.meter_number = 'M-G') * 1026 * 365.0 / 30) / 82000, 1) as gas_eui \gset
set role authenticated;
select t_ok((select abs((b.v)::numeric - (a.v)::numeric - :gas_eui) <= 0.1 from (select s ->> 'eui' v from sub0, jsonb_array_elements(j -> 'sites') s where s ->> 'name' = 'Main building') a, (select s ->> 'eui' v from jsonb_array_elements(energy_command_center() -> 'sites') s where s ->> 'name' = 'Main building') b),
  'adds 1,026 kBtu for each Mcf, not 100');
select t_ok(t_allowed(save_meter('G-1', 'M-G', 'dials', '[{"site":"Main building","share":1}]', 'Boiler gas', 1, 60)), 'The unit is changed to one nobody knows');
select t_ok((select s ->> 'eui' is null and s ->> 'eui_why' = 'Unit not known: dials (natural gas)' from jsonb_array_elements(energy_command_center() -> 'sites') s where s ->> 'name' = 'Main building'), 'and the building says the unit is not known instead of a wrong figure');
select t_ok((energy_equipment_overview() ->> 'demo')::boolean = false, 'A real district is not offered the simulator');
