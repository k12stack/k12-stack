-- fixture: none
-- Transportation Stack, phase 10 (0247): the State's reports and cost. Worksheets for the Route Services Report and the
-- Operations Report, from the year's records: route days, miles and average daily ridership from the counts a person
-- took; odometer miles in the handbook's four groups; costs from Finance's posted journal on function 34; cost per mile
-- and per rider. Every number a person has not confirmed says Pause and confirm. Due dates a person confirmed come back
-- on the to-do list until the person says the report was filed in the State's system. The system never files.
-- Run: core/tests/run.sh stacks/transportation/tests/reports.test.sql
\i stacks/student/tests/sis_fixture.sql
\set DIRT '00000000-0000-0000-0000-0000000000e1'
\set ROU  '00000000-0000-0000-0000-0000000000e2'
\set DRV  '00000000-0000-0000-0000-0000000000e3'
\set LAST 'f2000000-0000-0000-0000-0000000000a9'
insert into auth.users (id) values (:'DIRT'), (:'ROU'), (:'DRV');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'DIRT', :'DIRT', 'Dana Rhodes', 'Director of Transportation', 3), (:'ROU', :'ROU', 'Rui Ortega', 'Routing Specialist', 2),
  (:'DRV', :'DRV', 'Dev Barton', 'Bus Driver', 1);
insert into org_units (id, name, kind, reports_to, head_person) values ('transportation', 'Transportation', 'department', 'coo', :'DIRT');
insert into department_stacks values ('transportation', 'transportation');
insert into role_assignments (person_id, department_id, role) values (:'DIRT', 'transportation', 'Director'), (:'ROU', 'transportation', 'Specialist'),
  (:'DRV', 'transportation', 'Clerk');
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null;
insert into sis_share_settings (key, enabled) values ('transportation.riders', true);
\set as 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'
insert into school_days (year, day) select :'YEAR', _tr_today() where not exists (select 1 from school_days where day = _tr_today());
select _tr_today() as today \gset
select (select starts_on from school_years where id = :'YEAR') as ystart \gset
-- Last year, for the cap of 180 route days: every weekday of it is a school day. It ends nineteen days before this year starts: the summer.
insert into school_years (id, name, starts_on, ends_on, status) values (:'LAST', 'Last year', :'ystart'::date - 370, :'ystart'::date - 20, 'Closed');
insert into school_days (year, day) select :'LAST', d::date from generate_series(:'ystart'::date - 370, :'ystart'::date - 20, interval '1 day') d where extract(isodow from d) < 6;
-- Three months to count in: two months back, last month and this month.
select (date_trunc('month', :'today'::date) - interval '2 months')::date as m2, (date_trunc('month', :'today'::date) - interval '1 month')::date as m1,
       date_trunc('month', :'today'::date)::date as m0 \gset
-- A weekday ten school days back closed for weather; the waiver comes later.
select max(d)::date as closed from generate_series(:'today'::date - 14, :'today'::date - 8, interval '1 day') d where extract(isodow from d) < 6 \gset
update school_days set kind = 'closure' where day = :'closed' and campus is null;

select t_ok(not exists (select 1 from unnest(array['tr_rider_counts', 'tr_report_days', 'tr_bus_passes', 'tr_mileage_entries', 'tr_report_dates']) t
                         where has_table_privilege('authenticated', t, 'select')),
            'A screen never reads a report table: everything comes through a server function');
select t_ok(exists (select 1 from core_providers where kind = 'todo' and key = 'transportation.reports'),
            'A report date a person confirmed comes back on the to-do list');
select t_ok((select asks like '%180%' and asks like '%August 1%' and asks like '%two%' from tr_requirements where code = 'guide.route_services_report')
        and (select asks like '%December 1%' and asks like '%6100%' and asks ilike '%odometer%' from tr_requirements where code = 'guide.operations_report'),
            'What the handbook asks of the two reports was read again and kept, with its due dates as a person must confirm them');
select t_ok((select confirm is not null from tr_requirements where code = 'guide.rates') and (select asks not like '%$%' from tr_requirements where code = 'guide.rates'),
            'The State''s rates are still not stored');
select t_ok(not exists (select 1 from pg_proc where proname ~ '^tr_' and proname ~ 'report' and proname ~ '(submit|send|upload|file_)'),
            'Nothing here files a report: a person files it in the State''s system');

-- ------------------------------------------------------------------ routes, runs, riders
set role authenticated;
\set WHO :DIRT
:as
select tr_save_driver(null, :'DRV') ->> 'id' as drv \gset
\set WHO :ROU
:as
select tr_save_vehicle(null, jsonb_build_object('number', '21', 'kind', 'School bus', 'capacity', 71)) ->> 'id' as bus21 \gset
select tr_save_vehicle(null, jsonb_build_object('number', '22', 'kind', 'School bus', 'capacity', 47, 'wheelchair_positions', 2)) ->> 'id' as bus22 \gset
select tr_save_vehicle(null, jsonb_build_object('number', 'V3', 'kind', 'Passenger van', 'capacity', 14)) ->> 'id' as van23 \gset
select tr_save_vehicle(null, jsonb_build_object('number', 'A4', 'kind', 'School activity bus', 'capacity', 44)) ->> 'id' as act24 \gset
select tr_save_tier(null, 'Tier 1', '07:30', '15:00', array[:'RBE', :'OAK']::uuid[]) ->> 'id' as tier \gset
select tr_save_stop(null, 'Elm and 3rd', null, 29.610000, -95.610000) ->> 'id' as s1 \gset
select tr_save_stop(null, 'Mill Lane', null, 29.630000, -95.630000) ->> 'id' as s2 \gset
select tr_save_route(null, 'Route 21', :'bus21', :'drv') ->> 'id' as r21 \gset
select tr_save_route(null, 'Route 22', :'bus22', null) ->> 'id' as r22 \gset
select tr_save_route(null, 'Route 23', :'van23', null) ->> 'id' as r23 \gset
select tr_save_run(null, :'r21', 'Riverbend morning', 'To school', :'tier', :'RBE') ->> 'id' as run21a \gset
select tr_save_run(null, :'r21', 'Riverbend afternoon', 'From school', :'tier', :'RBE') ->> 'id' as run21p \gset
select tr_save_run(null, :'r22', 'Riverbend early', 'To school', :'tier', :'RBE') ->> 'id' as run22 \gset
select tr_save_run(null, :'r23', 'Oak morning', 'To school', :'tier', :'OAK') ->> 'id' as run23 \gset
select t_allowed(tr_set_run_stops(:'run21a', jsonb_build_array(jsonb_build_object('stop', :'s1', 'at', '07:05')))) as x1 \gset
select t_allowed(tr_set_run_stops(:'run21p', jsonb_build_array(jsonb_build_object('stop', :'s1', 'at', '15:20')))) as x2 \gset
select t_allowed(tr_set_run_stops(:'run22', jsonb_build_array(jsonb_build_object('stop', :'s2', 'at', '07:00')))) as x3 \gset
select t_allowed(tr_set_run_stops(:'run23', jsonb_build_array(jsonb_build_object('stop', :'s2', 'at', '07:10')))) as x4 \gset
select (tr_sync_riders() ->> 'added')::int as n1 \gset
reset role;
select id as r_ava from tr_riders where student = :'AVA' \gset
select id as r_cal from tr_riders where student = :'CAL' \gset
select id as r_ben from tr_riders where student = :'BEN' \gset
set role authenticated;
:as
-- Ava rides Route 21 both ways. Cal rides Route 22 in the morning and Route 21 home. Ben rides Route 23 alone.
select t_allowed(tr_assign_rider(:'r_ava', :'run21a', :'s1')) and t_allowed(tr_assign_rider(:'r_ava', :'run21p', :'s1'))
   and t_allowed(tr_assign_rider(:'r_cal', :'run22', :'s2')) and t_allowed(tr_assign_rider(:'r_cal', :'run21p', :'s1')) as a1 \gset
select t_allowed(tr_assign_rider(:'r_ben', :'run23', :'s2')) as a2 \gset
reset role;
update tr_assignments set starts_on = :'today'::date - 20 where rider in (:'r_ava', :'r_cal');
update tr_assignments set starts_on = :'ystart'::date - 370 where rider = :'r_ben';
insert into tr_eligibility (rider, category, state, confirmed_by) values (:'r_ava', 'Two or more miles', 'Confirmed', :'ROU'), (:'r_cal', 'Hazardous area', 'Pause and confirm', null);
set role authenticated;
:as
select t_ok(:'x1'::boolean and :'x2'::boolean and :'x3'::boolean and :'x4'::boolean and :'a1'::boolean and :'a2'::boolean,
            'Set up: three routes, four runs, three riders, one of them on two routes');

-- ------------------------------------------------------------------ what a person enters for the reports
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_set_route_report(:'r21', 'Regular', 12.4)), 'A driver does not set what a route reports');
select t_ok(not t_allowed(tr_route_services(:'YEAR')), 'A driver does not open the report worksheets');
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_set_route_report(:'r21', 'Charter', 12.4)), 'A route''s service is Regular, Special, Career and technical, or Private');
select t_ok(not t_allowed(tr_set_route_report(:'r21', 'Regular', 0)) and not t_allowed(tr_set_route_report(:'r21', 'Regular', 600)),
            'Daily miles from the route description are more than 0 and at most 500');
select t_ok(t_allowed(tr_set_route_report(:'r21', 'Regular', 12.4)) and t_allowed(tr_set_route_report(:'r22', 'Special', 30)),
            'The routing specialist sets each route''s service and its daily miles from the route description');
select t_ok(not t_allowed(tr_record_rider_count(:'r21', :'today'::date + 1, 5)), 'A count is taken on a day that has come');
select t_ok(not t_allowed(tr_record_rider_count(:'r21', :'today'::date - 1, -1)), 'A count is a number of riders, 0 or more');
select t_ok(t_allowed(tr_record_rider_count(:'r21', :'m2'::date + 3, 4)) and t_allowed(tr_record_rider_count(:'r21', :'m1'::date + 3, 7))
        and t_allowed(tr_record_rider_count(:'r21', :'m1'::date + 10, 9)) and t_allowed(tr_record_rider_count(:'r22', :'m1'::date + 3, 1)),
            'Official counts are kept by route and day');
select t_ok(t_allowed(tr_record_rider_count(:'r21', :'m1'::date + 10, 9)), 'Entering the same count again keeps one count for that day');
select t_ok(not t_allowed(tr_save_waiver_day(:'closed', 'Missed instructional day', 'ok')), 'A waiver day says what approved it');
select t_ok(not t_allowed(tr_save_waiver_day(:'closed', 'Snow day', 'State Waivers Unit approval, letter of March 3')), 'A waiver day is a missed instructional day or a staff development day');

-- ------------------------------------------------------------------ the Route Services worksheet
-- Today is made a school day above even on a weekend, so it counts on a Saturday or Sunday too.
select (count(*) filter (where (extract(isodow from d) < 6 or d::date = :'today'::date) and d::date <> :'closed'::date))::int as days21
  from generate_series(:'today'::date - 20, :'today'::date, interval '1 day') d \gset
select tr_route_services(:'YEAR') as rs \gset
select t_ok(t_allowed(:'rs'::jsonb), 'The routing specialist opens the Route Services worksheet');
create temp table rs as select x from jsonb_array_elements(:'rs'::jsonb -> 'routes') x;
grant select on rs to authenticated;
select t_ok((select (x ->> 'days')::int from rs where x ->> 'route' = :'r21') = :days21,
            'Route days are the school days a route carried riders this year, leaving out the day closed for weather');
select t_ok((select (x ->> 'miles')::numeric from rs where x ->> 'route' = :'r21') = round(:days21 * 12.4, 1),
            'Miles are the route''s daily miles times its days');
select t_ok((select (x ->> 'adr')::numeric = 6.5 and x ->> 'adr_state' = 'Worked out' from rs where x ->> 'route' = :'r21'),
            'Average daily ridership is the highest count in each of the two highest months, added and halved: 9 and 4');
select t_ok((select x ->> 'adr' is null and x ->> 'adr_state' = 'Pause and confirm' from rs where x ->> 'route' = :'r22'),
            'A route with counts from fewer than two months says Pause and confirm');
select t_ok((select x ->> 'service' is null and x ->> 'service_state' = 'Pause and confirm' and x ->> 'miles' is null from rs where x ->> 'route' = :'r23'),
            'A route nobody has given a service or daily miles says Pause and confirm');
select t_ok((select (x ->> 'riders')::int = 2 and (x ->> 'on_two_routes')::int = 1 from rs where x ->> 'route' = :'r21')
        and (select (x ->> 'on_two_routes')::int = 1 from rs where x ->> 'route' = :'r22'),
            'Cal rides two routes; the handbook counts a student on one route only, so both routes show it');
select t_ok((select (x -> 'eligibility' ->> 'confirmed')::int = 1 and (x -> 'eligibility' ->> 'waiting')::int = 1 from rs where x ->> 'route' = :'r21'),
            'Route 21''s riders: one confirmed two-mile or hazardous rider, one still waiting to be confirmed');
select t_ok((select x -> 'looks' @> '["One rider rides this route. Leave out any day it did not run."]' from rs where x ->> 'route' = :'r23'),
            'A one-rider route asks a person to leave out any day it did not run');
select t_ok(position('Ava' in :'rs') = 0 and position('Cal' in :'rs') = 0, 'The worksheet holds counts, never a student''s name');

\set WHO :ROU
:as
select t_ok(t_allowed(tr_save_waiver_day(:'closed', 'Missed instructional day', 'State Waivers Unit approval, letter of March 3')),
            'A person records the weather day the State Waivers Unit approved');
select t_ok((select (x ->> 'days')::int = :days21 + 1 and (x ->> 'waiver_days')::int = 1 from jsonb_array_elements(tr_route_services(:'YEAR') -> 'routes') x where x ->> 'route' = :'r21'),
            'The approved day counts as a route day for the route that would have run it');
select t_allowed(tr_record_rider_count(:'r21', :'m0'::date, 6)) as c4 \gset
select t_ok(:'c4'::boolean
        and (select (x ->> 'adr')::numeric = 7.5 from jsonb_array_elements(tr_route_services(:'YEAR') -> 'routes') x where x ->> 'route' = :'r21'),
            'With a count this month, the two highest months are 9 and 6');
select tr_route_services(:'LAST') as rsl \gset
select t_ok((select (x ->> 'days')::int = 180 and (x ->> 'days_counted')::int > 180 and x -> 'looks' @> '["The handbook counts no more than 180 route days."]'
               from jsonb_array_elements(:'rsl'::jsonb -> 'routes') x where x ->> 'route' = :'r23'),
            'Last year Route 23 ran more than 180 days; the worksheet stops at 180 and says why');
select t_ok(not t_allowed(tr_save_bus_passes(:'m1', 10, -1)), 'A bus pass costs 0 or more');
select t_allowed(tr_save_bus_passes(:'m1'::date + 4, 10, 35)) and t_allowed(tr_save_bus_passes(:'m1', 12, 35)) as bp \gset
select t_ok(:'bp'::boolean
        and (select jsonb_array_length(tr_route_services(:'YEAR') -> 'bus_passes') = 1
                and (tr_route_services(:'YEAR') -> 'bus_passes' -> 0 ->> 'total')::numeric = 420),
            'Bus passes are kept by month, the count and the cost of each, one row a month');

-- ------------------------------------------------------------------ one route's runs and riders, by name and logged
reset role;
create temp table logs0 as select id from sensitive_access_log;
set role authenticated;
:as
select tr_report_route(:'r21', :'YEAR') as rr \gset
select t_ok(t_allowed(:'rr'::jsonb) and jsonb_array_length(:'rr'::jsonb -> 'runs') = 2
        and :'rr' like '%Ava Sample%' and :'rr' like '%Cal Other%',
            'A number opens its runs and riders by name');
reset role;
select t_ok((select count(*) = 1 and min((detail ->> 'rows')::int) = 2 from sensitive_access_log
               where person = :'ROU' and action = 'share' and id not in (select id from logs0)),
            'Opening the riders by name is logged in Student Records, for the two students asked');
set role authenticated;

-- ------------------------------------------------------------------ the Operations worksheet
reset role;
insert into tr_vehicle_readings (vehicle, day, odometer, source, entered_by) values
  (:'bus21', :'ystart'::date + 1, 10000, 'Entered', :'ROU'), (:'bus21', :'today'::date - 1, 14000, 'Entered', :'ROU'),
  (:'bus22', :'ystart'::date - 10, 49900, 'Entered', :'ROU'),   -- read over the summer, before the first day of school
  (:'bus22', :'ystart'::date + 1, 50000, 'Entered', :'ROU'), (:'bus22', :'today'::date - 1, 52500, 'Entered', :'ROU'),
  (:'van23', :'ystart'::date + 2, 3000, 'Entered', :'ROU'),
  (:'bus21', :'ystart'::date - 30, 9000, 'Entered', :'ROU');
insert into records (kind, key, name, data) values ('account_code', 'TR6119', '199-34-6119.00-999 Bus driver salaries',
  '{"fasrg":{"fund":"199","function":"34","object":"6119","sub":"00","org":"999","pic":"11"}}') returning id as a6119 \gset
insert into records (kind, key, name, data) values ('account_code', 'TR6219', '199-34-6219.00-999 Contracted special transportation',
  '{"fasrg":{"fund":"199","function":"34","object":"6219","sub":"00","org":"999","pic":"23"}}') returning id as a6219 \gset
insert into records (kind, key, name, data) values ('account_code', 'TR6399', '199-34-6399.00-999 Bus supplies',
  '{"fasrg":{"fund":"199","function":"34","object":"6399","sub":"00","org":"999","pic":"99"}}') returning id as a6399 \gset
insert into records (kind, key, name, data) values ('account_code', 'IN6399', '199-11-6399.00-101 Classroom supplies',
  '{"fasrg":{"fund":"199","function":"11","object":"6399","sub":"00","org":"101","pic":"11"}}') returning id as a1199 \gset
insert into records (kind, key, name, data) values ('account_code', 'CASH', '199-00-1110.00-000 Cash',
  '{"fasrg":{"fund":"199","function":"00","object":"1110","sub":"00","org":"000","pic":"99"}}') returning id as cash \gset
select make_date(extract(year from :'ystart'::date)::int - case when extract(month from :'ystart'::date) < 7 then 1 else 0 end, 7, 1) as fy1 \gset
create function _t_je(p_day date, p_status text, p_lines jsonb) returns text language plpgsql as $$
declare id_ text; l jsonb;
begin
  insert into journal_entries (entry_date, period, description, status) values (p_day, date_trunc('month', p_day)::date, 'Test entry', 'Draft') returning id into id_;
  for l in select * from jsonb_array_elements(p_lines) loop
    insert into journal_lines (entry, account, fund, debit, credit) values (id_, (l ->> 'a')::uuid, '199', coalesce((l ->> 'd')::numeric, 0), coalesce((l ->> 'c')::numeric, 0));
  end loop;
  if p_status <> 'Draft' then update journal_entries set status = p_status where id = id_; end if;
  return id_;
end $$;
select _t_je(:'ystart'::date + 5, 'Posted', jsonb_build_array(jsonb_build_object('a', :'a6119', 'd', 1000), jsonb_build_object('a', :'cash', 'c', 1000)));
select _t_je(:'ystart'::date + 6, 'Posted', jsonb_build_array(jsonb_build_object('a', :'a6219', 'd', 500), jsonb_build_object('a', :'cash', 'c', 500)));
select _t_je(:'ystart'::date + 7, 'Posted', jsonb_build_array(jsonb_build_object('a', :'a6399', 'd', 200), jsonb_build_object('a', :'cash', 'c', 200)));
select _t_je(:'ystart'::date + 8, 'Posted', jsonb_build_array(jsonb_build_object('a', :'cash', 'd', 50), jsonb_build_object('a', :'a6399', 'c', 50)));
select _t_je(:'ystart'::date + 9, 'Posted', jsonb_build_array(jsonb_build_object('a', :'a1199', 'd', 700), jsonb_build_object('a', :'cash', 'c', 700)));
select _t_je(:'ystart'::date + 9, 'Draft', jsonb_build_array(jsonb_build_object('a', :'a6119', 'd', 900), jsonb_build_object('a', :'cash', 'c', 900)));
-- A cost posted and then reversed counts as nothing: both entries are in the books.
select _t_je(:'ystart'::date + 10, 'Reversed', jsonb_build_array(jsonb_build_object('a', :'a6119', 'd', 300), jsonb_build_object('a', :'cash', 'c', 300)));
select _t_je(:'ystart'::date + 11, 'Posted', jsonb_build_array(jsonb_build_object('a', :'cash', 'd', 300), jsonb_build_object('a', :'a6119', 'c', 300)));
select _t_je(:'fy1'::date - 10, 'Posted', jsonb_build_array(jsonb_build_object('a', :'a6119', 'd', 800), jsonb_build_object('a', :'cash', 'c', 800)));
-- A completed trip this year, an approved one, and a completed one last year.
insert into tr_trips (campus, kind, purpose, destination, leaves_at, returns_at, students, adults, miles, account, requested_by, status, actual_miles, actual_hours, actual_cost)
values (:'RBE', 'Field trip', 'Museum visit', 'Museum', (:'today'::date - 9) + time '09:00', (:'today'::date - 9) + time '13:00', 40, 4, 120, :'a6119', :'ROU', 'Completed', 120.4, 5, 300),
       (:'RBE', 'Extracurricular', 'Band contest', 'Stadium', (:'today'::date + 9) + time '09:00', (:'today'::date + 9) + time '13:00', 40, 4, 60, :'a6119', :'ROU', 'Approved', null, null, null),
       (:'RBE', 'Field trip', 'Zoo', 'Zoo', (:'ystart'::date - 40) + time '09:00', (:'ystart'::date - 40) + time '13:00', 40, 4, 80, :'a6119', :'ROU', 'Completed', 81, 5, 200);
set role authenticated;
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_save_other_miles(:'YEAR', 'Other use', 79, 'log')), 'Miles a person enters say how they were found');
select t_ok(not t_allowed(tr_save_other_miles(:'YEAR', 'Route-related', 79, 'From the odometer log for each bus')),
            'Route-related miles are worked out, not entered');
select t_ok(t_allowed(tr_save_other_miles(:'YEAR', 'Non-school organizations', 300, 'Odometer before and after each use, from the use log'))
        and t_allowed(tr_save_other_miles(:'YEAR', 'Other use', 79, 'Shop and fuel runs, from the work order log')),
            'Miles for non-school organizations and other use are entered with how they were found');
select t_ok(not t_allowed(tr_set_vehicle_report(:'bus21', 'Type Z', 'Regular')), 'A vehicle''s report type is one the handbook names');
select t_ok(t_allowed(tr_set_vehicle_report(:'bus21', 'Type C', 'Regular')), 'A person says bus 21 is a Type C bus in the regular program');
select tr_operations(:'YEAR') as op \gset
select t_ok(t_allowed(:'op'::jsonb), 'The routing specialist opens the Operations worksheet');
create temp table ov as select x from jsonb_array_elements(:'op'::jsonb -> 'vehicles') x;
grant select on ov to authenticated;
select t_ok((select (x ->> 'miles')::int = 4000 and (x ->> 'begin')::int = 10000 and (x ->> 'end')::int = 14000 from ov where x ->> 'vehicle' = :'bus21'),
            'A bus''s miles are its last reading this year less its first; last year''s reading is left out');
select t_ok((select (x ->> 'begin')::int = 49900 and (x ->> 'miles')::int = 2600 from ov where x ->> 'vehicle' = :'bus22'),
            'A reading taken over the summer, after last year ended, is this year''s first reading');
select t_ok((select x ->> 'miles' is null and x -> 'looks' @> '["Needs a reading at the start of the year and one at the end."]' from ov where x ->> 'vehicle' = :'van23'),
            'A vehicle with one reading says it needs one at each end of the year');
select t_ok((select x ->> 'category' = 'Type C' and x ->> 'category_state' = 'Confirmed' and x ->> 'program' = 'Regular' from ov where x ->> 'vehicle' = :'bus21')
        and (select x ->> 'category' is null and x ->> 'category_state' = 'Pause and confirm' and x ->> 'program' = 'Special' and x ->> 'program_state' = 'Suggested'
               from ov where x ->> 'vehicle' = :'bus22')
        and (select x ->> 'category' = 'Passenger van' and x ->> 'category_state' = 'Suggested' from ov where x ->> 'vehicle' = :'van23')
        and (select x ->> 'category' = 'Motor bus or activity bus' and x ->> 'category_state' = 'Suggested' from ov where x ->> 'vehicle' = :'act24'),
            'A school bus waits for a person to say its type; a van or activity bus is suggested; a special route''s bus is suggested as special');
select t_ok((:'op'::jsonb #>> '{miles,total}')::int = 6600 and (:'op'::jsonb #>> '{miles,trips}')::int = 120
        and (:'op'::jsonb #>> '{miles,non_school}')::int = 300 and (:'op'::jsonb #>> '{miles,other}')::int = 79
        and (:'op'::jsonb #>> '{miles,route_related}')::int = 6101,
            'Miles fall in the handbook''s four groups, whole miles; route-related is the rest of the odometer miles');
select t_ok((:'op'::jsonb #>> '{costs,total}')::numeric = 1650
        and (select (x ->> 'amount')::numeric from jsonb_array_elements(:'op'::jsonb #> '{costs,by_object}') x where x ->> 'code' = '6100') = 1000
        and (select (x ->> 'amount')::numeric from jsonb_array_elements(:'op'::jsonb #> '{costs,by_object}') x where x ->> 'code' = '6200') = 500
        and (select (x ->> 'amount')::numeric from jsonb_array_elements(:'op'::jsonb #> '{costs,by_object}') x where x ->> 'code' = '6300') = 150,
            'Cost is what Finance posted to student transportation this fiscal year, by object: no draft, no other function, no other year');
select t_ok((select (x ->> 'amount')::numeric from jsonb_array_elements(:'op'::jsonb #> '{costs,by_program}') x where x ->> 'pic' = '23') = 500
        and (:'op'::jsonb #>> '{costs,special_suggested}')::numeric = 500,
            'Cost by program intent; special education''s is suggested as the special program''s, for a person to confirm');
select t_ok((:'op'::jsonb ->> 'per_mile')::numeric = 0.25 and (:'op'::jsonb ->> 'per_rider')::numeric = 220.00,
            'Cost per mile and per rider are worked out from the year''s records: 1,650 over 6,500 miles and over 7.5 riders');
select t_ok(:'op'::jsonb ->> 'says' like '%check before using%', 'The worksheet says the figures are to check before using');

-- ------------------------------------------------------------------ due dates a person confirmed, and the reminder
select tr_reports(:'YEAR') as rp \gset
select t_ok(t_allowed(:'rp'::jsonb) and (select bool_and(x ->> 'state' = 'Pause and confirm') and count(*) = 2 from jsonb_array_elements(:'rp'::jsonb -> 'dates') x),
            'Until a person confirms them, the handbook''s two due dates say Pause and confirm');
select t_ok(not t_allowed(tr_confirm_report_date('Route Services Report', :'today'::date + 20, 'ok')), 'A confirmed date says what it rests on');
select tr_confirm_report_date('Route Services Report', :'today'::date + 20, 'Handbook section 4.2, read again this week') ->> 'id' as d1 \gset
select tr_confirm_report_date('Operations Report', :'today'::date + 60, 'Handbook section 4.3, read again this week') ->> 'id' as d2 \gset
select t_ok(:'d1' <> '' and :'d2' <> '', 'The routing specialist confirms both due dates');
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'transportation.reports' and x ->> 'link' = '#/transportation/state-reports'
                      and x ->> 'title' like 'Route Services Report%')
        and not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'transportation.reports' and x ->> 'title' like 'Operations Report%'),
            'Within 30 days of its due date the Route Services Report is on the list; the Operations Report is not yet');
select tr_confirm_report_date('Operations Report', :'today'::date + 50, 'The agency''s notice for this year, read today', 30, :'d2') ->> 'id' as d2b \gset
select t_ok(:'d2b' = :'d2' and (select count(*) = 1 and min(x ->> 'due_on') = (:'today'::date + 50)::text
                                   from jsonb_array_elements(tr_reports(:'YEAR') -> 'dates') x where x ->> 'report' = 'Operations Report'),
            'Confirming a report''s date again corrects the one still waiting to be filed; no second reminder is left behind');
\set WHO :DRV
:as
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'transportation.reports'), 'A driver''s list has no report');
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_mark_report_filed(:'d1'::uuid, :'today'::date + 1, 'Filed in the State system')), 'A report is marked filed on a day that has come');
select t_ok(t_allowed(tr_mark_report_filed(:'d1'::uuid, :'today'::date, 'Filed in the State system by Rui'))
        and not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'transportation.reports'),
            'Once a person says it was filed in the State''s system, the reminder ends');
select t_ok((select x ->> 'filed_by' = 'Rui Ortega' and x ->> 'state' = 'Filed' from jsonb_array_elements(tr_reports(:'YEAR') -> 'dates') x where x ->> 'id' = :'d1'),
            'The worksheet shows who said it was filed, and when');

