-- fixture: none
-- Transportation Stack, phase 8 (0245): field and activity trips. Any staff member asks for a bus, on the Trips screen
-- or by telling the assistant "I need a bus for a field trip". Transportation puts buses and drivers on it, and the check
-- card stops what Education Code 34.003 and the day's records do not allow: 15 or more students in a car or van, more
-- people than seats, a bus out of service, a bus or driver on two trips at once, a driver who is off or not ready. The
-- requester's supervisor (or a chief) approves it only once nothing stops it, never their own. The cost is estimated
-- from rates a manager confirmed, kept apart from home-to-school transportation (34.010(b)), and raised as an event
-- that carries amounts and ids, never a name.
-- Run: core/tests/run.sh stacks/transportation/tests/trips.test.sql
\i stacks/student/tests/sis_fixture.sql
\set DIRT '00000000-0000-0000-0000-0000000000e1'
\set ROU  '00000000-0000-0000-0000-0000000000e2'
\set DRV  '00000000-0000-0000-0000-0000000000e3'
\set KIM  '00000000-0000-0000-0000-0000000000e4'
\set LEE  '00000000-0000-0000-0000-0000000000e5'
insert into auth.users (id) values (:'DIRT'), (:'ROU'), (:'DRV'), (:'KIM'), (:'LEE');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'DIRT', :'DIRT', 'Dana Rhodes', 'Director of Transportation', 3), (:'ROU', :'ROU', 'Rui Ortega', 'Routing Specialist', 2),
  (:'DRV', :'DRV', 'Dev Barton', 'Bus Driver', 1), (:'KIM', :'KIM', 'Kim Alvarez', 'Bus Driver', 1), (:'LEE', :'LEE', 'Lee Moss', 'Bus Driver', 1);
insert into org_units (id, name, kind, reports_to, head_person) values ('transportation', 'Transportation', 'department', 'coo', :'DIRT');
insert into department_stacks values ('transportation', 'transportation');
insert into role_assignments (person_id, department_id, role) values (:'DIRT', 'transportation', 'Director'), (:'ROU', 'transportation', 'Specialist'),
  (:'DRV', 'transportation', 'Clerk'), (:'KIM', 'transportation', 'Clerk'), (:'LEE', 'transportation', 'Clerk');
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null;
\set as 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'
insert into school_days (year, day) select :'YEAR', _tr_today() where not exists (select 1 from school_days where day = _tr_today());
select _tr_today() as today \gset
-- The trip day: the first school day a week or more ahead.
select d::date as tday from generate_series(:'today'::date + 7, :'today'::date + 21, interval '1 day') d where is_school_day(d::date) order by d limit 1 \gset
insert into leave_types (id, name, source, counts, paid, balance, basis) values ('SICKT', 'Sick leave for a trip test', 'Local', 'workdays', true, false, 'Test');
insert into absences (person, leave_type, starts, ends, workdays, calendar_days, status) values (:'LEE', 'SICKT', :'tday', :'tday', 1, 1, 'Approved');
insert into records (kind, key, name, data) values ('account_code', 'TRIPS', '199-11-6494.00-101 Field trips, Riverbend',
  '{"fasrg":{"fund":"199","function":"11","object":"6494","sub":"00","org":"101","pic":"11"}}') returning id as acct \gset
insert into records (kind, key, name) values ('location', 'WAREHOUSE', 'Central warehouse') returning id as wh \gset

select t_ok(not exists (select 1 from unnest(array['tr_trips', 'tr_trip_vehicles', 'tr_trip_rates']) t where has_table_privilege('authenticated', t, 'select')),
            'A screen never reads a trip table: everything comes through a server function');
select t_ok((select confirm is null and asks like '%Public Education Information Management System%' and asks like '%contract%' from tr_requirements where code = 'use.other'),
            'Section 34.010 was read in full: buses may be used by contract, and the cost of other trips is identified apart in PEIMS');
select t_ok((select value #>> '{}' from settings where key = 'transportation_trip_route_window_minutes') = '90',
            'How long before a morning bell and after an afternoon bell a route''s bus and driver are busy is a district setting, 90 minutes to start');
select t_ok(exists (select 1 from core_providers where kind = 'process' and key = 'transportation.trip')
        and exists (select 1 from core_providers where kind = 'todo' and key = 'transportation.trips')
        and exists (select 1 from core_providers where kind = 'review' and key = 'transportation.trips'),
            'The assistant can take a trip request, and approvers and Transportation see trips on their list with a check card');

-- The test reads the trip tables through these, as a screen never could.
create function _t_trip(p text) returns setof tr_trips language sql security definer set search_path = public as $$ select * from tr_trips where id = p $$;
create function _t_trip_vehicles(p text) returns setof tr_trip_vehicles language sql security definer set search_path = public as $$ select * from tr_trip_vehicles where trip = p $$;
grant execute on function _t_trip(text), _t_trip_vehicles(text) to authenticated;

-- ------------------------------------------------------------------ buses, drivers, a route with an afternoon run
set role authenticated;
\set WHO :DIRT
:as
select tr_save_driver(null, :'DRV') ->> 'id' as drv \gset
select tr_save_driver(null, :'KIM') ->> 'id' as kim \gset
select tr_save_driver(null, :'LEE') ->> 'id' as lee \gset
\set WHO :ROU
:as
select tr_save_vehicle(null, jsonb_build_object('number', '101', 'kind', 'School bus', 'capacity', 71)) ->> 'id' as bus101 \gset
select tr_save_vehicle(null, jsonb_build_object('number', '102', 'kind', 'School bus', 'capacity', 47, 'wheelchair_positions', 2)) ->> 'id' as bus102 \gset
select tr_save_vehicle(null, jsonb_build_object('number', 'V1', 'kind', 'Passenger van', 'capacity', 14)) ->> 'id' as van \gset
select tr_save_vehicle(null, jsonb_build_object('number', 'A1', 'kind', 'School activity bus', 'capacity', 44)) ->> 'id' as act \gset
select tr_save_vehicle(null, jsonb_build_object('number', '105', 'kind', 'School bus', 'capacity', 71, 'status', 'Out of service')) ->> 'id' as bus105 \gset
select t_ok(:'bus105' <> '' and :'act' <> '' and :'van' <> '', 'Five vehicles are kept');
select tr_save_tier(null, 'Tier 1', '07:30', '15:00', array[:'RBE']::uuid[]) ->> 'id' as tier \gset
select tr_save_route(null, 'Route 7', :'bus102', :'kim') ->> 'id' as r7 \gset
select tr_save_run(null, :'r7', 'Route 7 afternoon', 'From school', :'tier', :'RBE') ->> 'id' as run7 \gset
select t_ok(:'run7' <> '', 'Route 7 has an afternoon run on bus 102, driven by Kim, from 3:00 PM');

-- ------------------------------------------------------------------ rates, dated and confirmed by a manager
select t_ok(not t_allowed(tr_save_trip_rate('Per mile', 2.50, :'today'::date - 30)), 'A routing specialist does not set what a trip costs');
\set WHO :DIRT
:as
select t_ok(not t_allowed(tr_save_trip_rate('Per mile', 0, :'today'::date - 30)), 'A rate is more than zero');
select t_ok(not t_allowed(tr_save_trip_rate('Per gallon', 1, :'today'::date - 30)), 'A rate is per mile or per driver hour');
select t_ok(t_allowed(tr_save_trip_rate('Per mile', 2.50, :'today'::date - 30)) and t_allowed(tr_save_trip_rate('Driver per hour', 22.00, :'today'::date - 30))
        and t_allowed(tr_save_trip_rate('Per mile', 3.00, :'tday'::date + 1)),
            'The director sets a rate per mile and per driver hour, each from a date, and a new rate from a later date');
reset role;
select t_ok((select count(*) = 3 and bool_and(confirmed_by = :'DIRT') from tr_trip_rates), 'Each rate records who confirmed it');
set role authenticated;
select t_ok((tr_trip_rates() #>> '{rates,0,kind}') is not null, 'The rates can be read back');

-- ------------------------------------------------------------------ a teacher asks for a bus
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_request_trip(jsonb_build_object('campus', :'RBE', 'kind', 'Field trip', 'purpose', 'Museum', 'destination', 'Houston Museum of Natural Science',
          'day', :'today'::date - 1, 'leaves', '09:00', 'returns', '14:00', 'students', 50, 'adults', 6, 'miles', 40, 'account', :'acct'))),
            'A trip is for today or a day ahead');
select t_ok(not t_allowed(tr_request_trip(jsonb_build_object('campus', :'RBE', 'kind', 'Field trip', 'purpose', 'Museum', 'destination', 'Houston Museum of Natural Science',
          'day', :'tday', 'leaves', '14:00', 'returns', '09:00', 'students', 50, 'adults', 6, 'miles', 40, 'account', :'acct'))),
            'A trip comes back after it leaves');
select t_ok(not t_allowed(tr_request_trip(jsonb_build_object('campus', :'RBE', 'kind', 'Field trip', 'purpose', 'Museum', 'destination', 'Houston Museum of Natural Science',
          'day', :'tday', 'leaves', '09:00', 'returns', '14:00', 'students', 0, 'adults', 0, 'miles', 40, 'account', :'acct'))),
            'A trip carries someone');
select t_ok(not t_allowed(tr_request_trip(jsonb_build_object('campus', :'wh', 'kind', 'Field trip', 'purpose', 'Museum', 'destination', 'Houston Museum of Natural Science',
          'day', :'tday', 'leaves', '09:00', 'returns', '14:00', 'students', 50, 'adults', 6, 'miles', 40, 'account', :'acct'))),
            'A trip leaves from a campus');
select t_ok(not t_allowed(tr_request_trip(jsonb_build_object('campus', :'RBE', 'kind', 'Field trip', 'purpose', 'Museum', 'destination', 'Houston Museum of Natural Science',
          'day', :'tday', 'leaves', '09:00', 'returns', '14:00', 'students', 50, 'adults', 6, 'miles', 40, 'account', :'RBE'))),
            'A trip names a budget account');
select tr_request_trip(jsonb_build_object('campus', :'RBE', 'kind', 'Field trip', 'purpose', 'Fourth grade museum visit', 'destination', 'Houston Museum of Natural Science',
          'day', :'tday', 'leaves', '9:00 AM', 'returns', '2:00 PM', 'students', 50, 'adults', 6, 'miles', 40, 'account', :'acct')) as r1 \gset
select :'r1'::jsonb ->> 'id' as t1 \gset
select t_ok(t_allowed(:'r1'::jsonb) and :'t1' like 'TRIP-%', 'A teacher asks for a bus for a field trip, with times as people write them');
select t_ok((select status = 'Requested' and requested_by = :'TCH' and students = 50 and adults = 6
               and to_char(leaves_at at time zone 'America/Chicago', 'HH24:MI') = '09:00' and to_char(returns_at at time zone 'America/Chicago', 'HH24:MI') = '14:00' from _t_trip(:'t1')),
            'The trip waits for a bus, from 9:00 AM to 2:00 PM local time');
-- Before a bus is on it, the estimate counts the buses it will take: 56 people fit on one 71-seat bus.
select t_ok((tr_trip(:'t1') #>> '{estimate,amount}')::numeric = 210 and tr_trip(:'t1') #>> '{estimate,basis}' = 'Before buses are assigned',
            'Before buses are assigned, the estimate is one bus: 40 miles at $2.50 and 5 hours at $22.00, or $210');
select t_ok(not t_allowed(tr_decide_trip(:'t1', true)), 'No one approves their own trip');
reset role;
select t_ok((select count(*) = 0 from events where name like 'transportation.trip.%'), 'Asking raises no event: nothing is spent yet');
set role authenticated;

-- What waits on whom
\set WHO :ROU
:as
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'transportation.trips' and x ->> 'key' = 'tr-trip:' || :'t1' || ':schedule'),
            'Transportation is asked to find a bus for the trip');
\set WHO :PRIN
:as
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'transportation.trips'),
            'The principal is not asked to approve a trip that has no bus yet');
select t_ok(not t_allowed(tr_decide_trip(:'t1', true)), 'A trip with no bus is not approved');

-- ------------------------------------------------------------------ Transportation puts buses on it, and the card checks them
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_assign_trip(:'t1', jsonb_build_array(jsonb_build_object('vehicle', :'bus101', 'driver', :'drv', 'students', 50, 'adults', 6)))),
            'A teacher does not put buses on trips');
\set WHO :ROU
:as
-- A van with 20 students: 34.003(b) allows a car or van for fewer than 15 students, and it holds 14 people.
select tr_assign_trip(:'t1', jsonb_build_array(jsonb_build_object('vehicle', :'van', 'driver', :'drv', 'students', 20, 'adults', 0))) as a1 \gset
select t_ok(t_allowed(:'a1'::jsonb), 'While the trip waits, a partial or wrong plan is saved so the office can work on it');
select t_ok(exists (select 1 from jsonb_array_elements(tr_trip(:'t1') -> 'checks') c where c ->> 'name' = 'The right vehicle' and c ->> 'ok' = 'false' and c ->> 'text' like '%15 or more students%')
        and exists (select 1 from jsonb_array_elements(tr_trip(:'t1') -> 'checks') c where c ->> 'name' = 'Seats for everyone' and c ->> 'ok' = 'false')
        and exists (select 1 from jsonb_array_elements(tr_trip(:'t1') -> 'checks') c where c ->> 'name' = 'Buses ready' and c ->> 'ok' = 'false'),
            'Twenty students in a van stops the trip: the law asks for a bus, the van holds 14, and 36 people have no seat');
select t_ok(tr_trip(:'t1') #>> '{rec,tone}' is not null and (tr_trip(:'t1') -> 'rule') is not null, 'The card carries its verdict and the rule it reads');
-- An out-of-service bus, and a driver who is off that day
select tr_assign_trip(:'t1', jsonb_build_array(jsonb_build_object('vehicle', :'bus105', 'driver', :'lee', 'students', 50, 'adults', 6))) as a2 \gset
select t_ok(exists (select 1 from jsonb_array_elements(tr_trip(:'t1') -> 'checks') c where c ->> 'name' = 'Buses ready' and c ->> 'ok' = 'false' and c ->> 'text' like '%out of service%')
        and exists (select 1 from jsonb_array_elements(tr_trip(:'t1') -> 'checks') c where c ->> 'name' = 'Drivers ready' and c ->> 'ok' = 'false' and c ->> 'text' like '%Lee Moss%off%'),
            'A bus out of service and a driver who is off that day each stop the trip');
select t_ok(tr_trip(:'t1')::text not like '%SICKT%' and tr_trip(:'t1')::text not like '%Sick leave%', 'The card never says what kind of leave a driver is on');
\set WHO :TCH
:as
select t_ok(exists (select 1 from jsonb_array_elements(tr_trip(:'t1') -> 'checks') c where c ->> 'name' = 'Drivers ready' and c ->> 'ok' = 'false')
        and not exists (select 1 from jsonb_array_elements(tr_trip(:'t1') -> 'checks') c where c ->> 'text' like '%Lee Moss%' or c ->> 'text' like '% off %'),
            'The requester sees that a driver is not available that day, and not who is off or why: that stays with Transportation');
\set WHO :ROU
:as
-- The same driver on two buses at once
select t_ok(not t_allowed(tr_assign_trip(:'t1', jsonb_build_array(jsonb_build_object('vehicle', :'bus101', 'driver', :'drv', 'students', 25, 'adults', 3),
                                                            jsonb_build_object('vehicle', :'act', 'driver', :'drv', 'students', 25, 'adults', 3)))),
            'One driver drives one bus on a trip');
select t_ok(not t_allowed(tr_assign_trip(:'t1', jsonb_build_array(jsonb_build_object('vehicle', :'bus101', 'driver', :'drv', 'students', -1, 'adults', 3)))),
            'A count on a bus is zero or more');
-- The plan that works: bus 101, Dev driving, everyone aboard
select t_ok(t_allowed(tr_assign_trip(:'t1', jsonb_build_array(jsonb_build_object('vehicle', :'bus101', 'driver', :'drv', 'students', 50, 'adults', 6)))),
            'Bus 101 with Dev driving carries all 56');
select t_ok(not exists (select 1 from jsonb_array_elements(tr_trip(:'t1') -> 'checks') c where c ->> 'ok' = 'false')
        and tr_trip(:'t1') #>> '{rec,tone}' <> 'bad',
            'Nothing stops the trip now');
select t_ok((tr_trip(:'t1') #>> '{estimate,amount}')::numeric = 210 and tr_trip(:'t1') #>> '{estimate,basis}' = 'Buses assigned'
        and (select count(*) from _t_trip_vehicles(:'t1')) = 1,
            'The estimate is for the bus assigned, from the rates in force on the trip day, not the rate that starts later');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'tr-trip:' || :'t1' || ':schedule'),
            'Once every rider has a seat, Transportation is no longer asked to find a bus');

-- ------------------------------------------------------------------ a second trip the same day, overlapping
\set WHO :TCH2
:as
select tr_request_trip(jsonb_build_object('campus', :'RBE', 'kind', 'Extracurricular', 'purpose', 'Chess tournament', 'destination', 'Oak Middle',
          'day', :'tday', 'leaves', '13:00', 'returns', '15:30', 'students', 10, 'adults', 1, 'account', :'acct')) ->> 'id' as t2 \gset
\set WHO :ROU
:as
select tr_assign_trip(:'t2', jsonb_build_array(jsonb_build_object('vehicle', :'bus101', 'driver', :'drv', 'students', 10, 'adults', 1))) as b1 \gset
select t_ok(exists (select 1 from jsonb_array_elements(tr_trip(:'t2') -> 'checks') c where c ->> 'name' = 'No double booking' and c ->> 'ok' = 'false'
                      and c ->> 'text' like '%' || :'t1' || '%'),
            'Bus 101 and Dev are already on the museum trip from 1:00 to 2:00 PM: the chess trip is stopped and the card names the other trip');
select tr_assign_trip(:'t2', jsonb_build_array(jsonb_build_object('vehicle', :'bus102', 'driver', :'kim', 'students', 10, 'adults', 1))) as b2 \gset
select t_ok(exists (select 1 from jsonb_array_elements(tr_trip(:'t2') -> 'checks') c where c ->> 'name' = 'Routes that day' and c ->> 'ok' is null
                      and c ->> 'text' like '%Route 7%')
        and not exists (select 1 from jsonb_array_elements(tr_trip(:'t2') -> 'checks') c where c ->> 'ok' = 'false'),
            'Bus 102 and Kim run Route 7 from 3:00 PM: the card asks for a look, and does not stop the trip');
select t_ok(exists (select 1 from jsonb_array_elements(tr_trip(:'t2') -> 'checks') c where c ->> 'name' = 'Cost' and c ->> 'ok' is null and c ->> 'text' like '%miles%'),
            'With no miles on the request, the card says the estimate leaves mileage out');
-- 15 or more students on an activity bus is a look, not a stop
\set WHO :TCH
:as
select tr_request_trip(jsonb_build_object('campus', :'RBE', 'kind', 'Extracurricular', 'purpose', 'Choir contest', 'destination', 'Sugar Land',
          'day', :'tday', 'leaves', '08:00', 'returns', '12:00', 'students', 20, 'adults', 2, 'wheelchair', 1, 'miles', 30, 'account', :'acct')) ->> 'id' as t3 \gset
\set WHO :ROU
:as
select tr_assign_trip(:'t3', jsonb_build_array(jsonb_build_object('vehicle', :'act', 'driver', :'kim', 'students', 20, 'adults', 2))) as c1 \gset
select t_ok(exists (select 1 from jsonb_array_elements(tr_trip(:'t3') -> 'checks') c where c ->> 'name' = 'The right vehicle' and c ->> 'ok' is null and c ->> 'text' like '%activity bus%')
        and exists (select 1 from jsonb_array_elements(tr_trip(:'t3') -> 'checks') c where c ->> 'name' = 'Buses ready' and c ->> 'ok' = 'false' and c ->> 'text' like '%wheelchair%'),
            'Twenty students on an activity bus is a look; a trip that needs a wheelchair spot on a bus with none is a stop');
select t_ok(t_allowed(tr_assign_trip(:'t3', jsonb_build_array(jsonb_build_object('vehicle', :'bus102', 'driver', :'kim', 'students', 20, 'adults', 2)))),
            'Bus 102 has wheelchair spots');
select t_ok(not exists (select 1 from jsonb_array_elements(tr_trip(:'t3') -> 'checks') c where c ->> 'ok' = 'false'), 'The choir trip has nothing that stops it');

-- ------------------------------------------------------------------ approval
\set WHO :AP
:as
select t_ok(not t_allowed(tr_decide_trip(:'t1', true)), 'An assistant principal the teacher does not report to does not approve the trip');
\set WHO :PRIN
:as
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'transportation.trips' and x ->> 'key' = 'tr-trip:' || :'t1' || ':approve'),
            'The teacher''s principal is asked to approve the museum trip');
select my_work_review('transportation.trips', 'tr-trip:' || :'t1' || ':approve') as rv \gset
select t_ok(t_allowed(:'rv'::jsonb) and :'rv'::jsonb #>> '{review,rec,tone}' is not null and :'rv'::jsonb::text like '%$210%',
            'The approver opens the check card, with the estimate');
\set WHO :ROU
:as
select tr_assign_trip(:'t2', jsonb_build_array(jsonb_build_object('vehicle', :'bus101', 'driver', :'drv', 'students', 10, 'adults', 1))) as b3 \gset
\set WHO :PRIN
:as
select t_ok(not t_allowed(tr_decide_trip(:'t2', true)), 'With bus 101 on it again, the chess trip is stopped by the double booking, so it is not approved');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'tr-trip:' || :'t2' || ':approve'),
            'The principal is not asked to approve a trip that something stops');
\set WHO :ROU
:as
select tr_assign_trip(:'t2', jsonb_build_array(jsonb_build_object('vehicle', :'bus102', 'driver', :'kim', 'students', 10, 'adults', 1))) as b4 \gset
\set WHO :PRIN
:as
select tr_decide_trip(:'t1', true) as d1 \gset
select t_ok(t_allowed(:'d1'::jsonb) and (select status = 'Approved' and decided_by = :'PRIN' and estimate = 210 from _t_trip(:'t1')),
            'The principal approves the museum trip, and the estimate is kept with it');
select t_ok(not t_allowed(tr_decide_trip(:'t1', true)), 'A trip is decided once');
reset role;
select t_ok((select count(*) = 1 and bool_and(payload ->> 'trip' = :'t1' and (payload ->> 'estimate')::numeric = 210 and payload ->> 'account' = :'acct'
                                             and (payload ->> 'students')::int = 50 and payload::text not like '%Tia%' and payload::text not like '%Dev%')
               from events where name = 'transportation.trip.approved'),
            'Approval raises transportation.trip.approved with the trip, the account and the estimate, and never a name');
set role authenticated;
-- A chief may decide; a denial says why
\set WHO :PRN2
:as
select t_ok(not t_allowed(tr_decide_trip(:'t3', false, 'No')), 'Another campus''s principal does not decide the trip');
\set WHO :SUPT
:as
select t_ok(not t_allowed(tr_decide_trip(:'t3', false)), 'A denial needs a reason');
select t_ok(t_allowed(tr_decide_trip(:'t3', false, 'The contest moved to spring.')) and (select status = 'Denied' from _t_trip(:'t3')),
            'The superintendent denies the choir trip, with a reason');

-- ------------------------------------------------------------------ changes after approval
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_assign_trip(:'t1', jsonb_build_array(jsonb_build_object('vehicle', :'van', 'driver', :'drv', 'students', 50, 'adults', 6)))),
            'Once approved, a change that would stop the trip is not saved');
select t_ok((select vehicle = :'bus101' from _t_trip_vehicles(:'t1')), 'The approved trip keeps bus 101');
select t_ok(not t_allowed(tr_complete_trip(:'t1', 42, 5.5)), 'A trip that has not left is not completed');

-- ------------------------------------------------------------------ who sees which trips
\set WHO :TCH2
:as
select t_ok(not exists (select 1 from jsonb_array_elements(tr_trips() -> 'trips') t where t ->> 'id' = :'t1')
        and exists (select 1 from jsonb_array_elements(tr_trips() -> 'trips') t where t ->> 'id' = :'t2'),
            'A teacher sees their own trips, not a colleague''s');
select t_ok(not t_allowed(tr_trip(:'t1')), 'A teacher does not open a colleague''s trip');
\set WHO :PRIN
:as
select t_ok((select count(*) from jsonb_array_elements(tr_trips() -> 'trips') t where t ->> 'id' in (:'t1', :'t2', :'t3')) = 3,
            'The principal sees the trips of the people who report to them');
\set WHO :ROU
:as
select t_ok((select count(*) from jsonb_array_elements(tr_trips() -> 'trips') t where t ->> 'id' in (:'t1', :'t2', :'t3')) = 3, 'Transportation sees every trip');
\set WHO :DRV
:as
select t_ok(not t_allowed(tr_trip(:'t2')), 'A driver does not open the office''s trip card');

-- ------------------------------------------------------------------ cancel
\set WHO :TCH2
:as
select t_ok(not t_allowed(tr_cancel_trip(:'t2', null)), 'A cancel needs a reason');
select t_ok(t_allowed(tr_cancel_trip(:'t2', 'The tournament was called off.')) and (select status = 'Cancelled' from _t_trip(:'t2')),
            'The teacher cancels their own trip');
reset role;
select t_ok(not exists (select 1 from events where name = 'transportation.trip.cancelled' and payload ->> 'trip' = :'t2'),
            'A trip that was never approved raises nothing when it is cancelled');
set role authenticated;

-- ------------------------------------------------------------------ the trip happens
reset role;
update tr_trips set leaves_at = now() - interval '6 hours', returns_at = now() - interval '1 hour' where id = :'t1';
set role authenticated;
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_complete_trip(:'t1', 42, 5.5)), 'Transportation records how the trip went, not the teacher');
\set WHO :ROU
:as
select t_ok(not t_allowed(tr_complete_trip(:'t1', -1, 5.5)), 'Miles are zero or more');
select tr_complete_trip(:'t1', 42, 5.5) as c \gset
select t_ok(t_allowed(:'c'::jsonb) and (select status = 'Completed' and actual_miles = 42 and actual_hours = 5.5 and actual_cost = 226 from _t_trip(:'t1')),
            'Completed with 42 miles and 5.5 driver hours: $105 plus $121, or $226');
reset role;
select t_ok((select count(*) = 1 and bool_and((payload ->> 'cost')::numeric = 226 and (payload ->> 'hours')::numeric = 5.5 and payload -> 'drivers' ? :'drv'
                                             and payload::text not like '%Dev%')
               from events where name = 'transportation.trip.completed'),
            'Completion raises transportation.trip.completed with the cost and each driver''s id and hours, never a name');
set role authenticated;
\set WHO :TCH
:as
select t_ok(not t_allowed(tr_cancel_trip(:'t1', 'Too late')), 'A completed trip is not cancelled');

-- ------------------------------------------------------------------ an approved trip that is cancelled
select tr_request_trip(jsonb_build_object('campus', :'RBE', 'kind', 'Field trip', 'purpose', 'Zoo', 'destination', 'Houston Zoo',
          'day', :'tday', 'leaves', '09:00', 'returns', '12:00', 'students', 30, 'adults', 4, 'miles', 50, 'account', :'acct')) ->> 'id' as t4 \gset
\set WHO :ROU
:as
select t_ok(t_allowed(tr_assign_trip(:'t4', jsonb_build_array(jsonb_build_object('vehicle', :'bus102', 'driver', :'kim', 'students', 30, 'adults', 4)))), 'Bus 102 goes to the zoo');
\set WHO :PRIN
:as
select t_ok(t_allowed(tr_decide_trip(:'t4', true)), 'The principal approves the zoo trip');
\set WHO :TCH
:as
select t_ok(t_allowed(tr_cancel_trip(:'t4', 'Rain.')), 'The teacher cancels the approved zoo trip');
reset role;
select t_ok((select count(*) = 1 from events where name = 'transportation.trip.cancelled' and payload ->> 'trip' = :'t4' and (payload ->> 'estimate')::numeric > 0),
            'Cancelling an approved trip raises transportation.trip.cancelled with the estimate that no longer stands');
set role authenticated;

-- ------------------------------------------------------------------ the campus principal approves when no supervisor is on record
reset role;
\set NOSUP '00000000-0000-0000-0000-0000000000e6'
insert into auth.users (id) values (:'NOSUP');
insert into people (id, auth_user_id, full_name, title, level) values (:'NOSUP', :'NOSUP', 'Noa Vance', 'Teacher', 1);
insert into role_assignments (person_id, department_id, role) values (:'NOSUP', 'campus_rbe', 'Teacher');
set role authenticated;
\set WHO :NOSUP
:as
select tr_request_trip(jsonb_build_object('campus', :'RBE', 'purpose', 'Library visit', 'destination', 'City library', 'day', :'tday', 'leaves', '09:30', 'returns', '11:00',
          'students', 10, 'adults', 1, 'account', 'TRIPS')) as r5 \gset
select t_ok(t_allowed(:'r5'::jsonb), 'A budget account can be named by its key');
select :'r5'::jsonb ->> 'id' as t5 \gset
\set WHO :ROU
:as
select t_ok(t_allowed(tr_assign_trip(:'t5', jsonb_build_array(jsonb_build_object('vehicle', :'bus101', 'driver', :'drv', 'students', 10, 'adults', 1)))), 'Bus 101 goes to the library');
\set WHO :PRN2
:as
select t_ok(not t_allowed(tr_decide_trip(:'t5', true)), 'Another campus''s principal does not approve it');
\set WHO :PRIN
:as
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'tr-trip:' || :'t5' || ':approve')
        and t_allowed(tr_decide_trip(:'t5', true)),
            'With no supervisor on record for the teacher, the principal of the campus the trip leaves from is asked, and approves it');

-- ------------------------------------------------------------------ the campus is the requester's, and a trip's times are kept
select d::date as tday2 from generate_series(:'tday'::date + 1, :'tday'::date + 21, interval '1 day') d where is_school_day(d::date) order by d limit 1 \gset
\set WHO :NOSUP
:as
select tr_request_trip(jsonb_build_object('campus', :'OAK', 'purpose', 'Band clinic', 'destination', 'Oak Middle band hall', 'day', :'tday2', 'leaves', '09:30', 'returns', '11:00',
          'students', 10, 'adults', 1, 'account', 'TRIPS')) ->> 'id' as t6 \gset
\set WHO :ROU
:as
select t_ok(t_allowed(tr_assign_trip(:'t6', jsonb_build_array(jsonb_build_object('vehicle', :'bus101', 'driver', :'drv', 'students', 10, 'adults', 1)))), 'Bus 101 goes to the band clinic');
\set WHO :PRN2
:as
select t_ok(not t_allowed(tr_decide_trip(:'t6', true))
        and not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'tr-trip:' || :'t6' || ':approve'),
            'A principal approves only trips asked for by staff of their own campus, whichever campus the trip names');
\set WHO :NOSUP
:as
select t_ok(not t_allowed(tr_request_trip(jsonb_build_object('campus', :'RBE', 'purpose', 'Summer camp', 'destination', 'Camp', 'day', :'tday2',
          'return_day', :'tday2'::date + 20, 'leaves', '09:00', 'returns', '15:00', 'students', 10, 'adults', 1, 'account', 'TRIPS'))),
            'A trip is out 14 days at most');
select tr_request_trip(jsonb_build_object('campus', :'RBE', 'purpose', 'Band contest', 'destination', 'Austin', 'day', :'tday2',
          'return_day', :'tday2'::date + 1, 'leaves', '09:00', 'returns', '15:00', 'students', 10, 'adults', 1, 'miles', 300, 'account', 'TRIPS')) ->> 'id' as t8 \gset
select t_ok(tr_trip(:'t8') #> '{estimate,missing}' ? 'overnight'
        and (tr_trip(:'t8') #>> '{estimate,amount}')::numeric = (tr_trip(:'t8') #>> '{estimate,mileage}')::numeric
        and exists (select 1 from jsonb_array_elements(tr_trip(:'t8') -> 'checks') c where c ->> 'name' = 'Cost' and c ->> 'ok' is null and c ->> 'text' like '%overnight%'),
            'An overnight trip is not priced at a driver for every hour away: the estimate leaves driver time for Transportation to work out');
\set WHO :TCH
:as
select tr_request_trip(jsonb_build_object('campus', :'RBE', 'purpose', 'Pumpkin patch', 'destination', 'Farm', 'day', :'tday2', 'leaves', '12:00', 'returns', '13:00',
          'students', 5, 'adults', 1, 'account', 'TRIPS')) ->> 'id' as t7 \gset
reset role;
update tr_trips set leaves_at = now() - interval '2 hours', returns_at = now() + interval '1 hour' where id in (:'t7', :'t5');
set role authenticated;
\set WHO :PRIN
:as
select t_ok(tr_decide_trip(:'t7', true) ->> 'reason' like '%has left%' and tr_decide_trip(:'t7', false, 'Too late') ->> 'reason' like '%has left%'
        and not (tr_trip(:'t7') #>> '{can,decide}')::boolean,
            'A trip that has already left is no longer approved or denied');
\set WHO :NOSUP
:as
select t_ok(tr_cancel_trip(:'t5', 'We stayed home') ->> 'reason' like '%has left%' and not (tr_trip(:'t5') #>> '{can,cancel}')::boolean,
            'An approved trip that has left is not cancelled: Transportation records how it went');

-- ------------------------------------------------------------------ the assistant: "I need a bus for a field trip"
\set WHO :TCH
:as
select t_ok(exists (select 1 from jsonb_array_elements(my_processes() -> 'items') x where x ->> 'key' = 'transportation.trip' and x ->> 'title' = 'Ask for a bus for a trip'),
            'A teacher can ask the assistant for a bus');
select t_ok(exists (select 1 from jsonb_array_elements(process_step('transportation.trip', 'choices', '{"fact":"campus_key"}') -> 'answer') x where x ->> 'value' = 'RBE')
        and not exists (select 1 from jsonb_array_elements(process_step('transportation.trip', 'choices', '{"fact":"campus_key"}') -> 'answer') x where x ->> 'value' = 'WAREHOUSE'),
            'The campus choices are campuses');
select process_step('transportation.trip', 'preview', jsonb_build_object('facts', jsonb_build_object('purpose', 'Science fair', 'campus_key', 'RBE'))) as p1 \gset
select t_ok(:'p1'::jsonb #> '{answer,missing}' ? 'day' and :'p1'::jsonb #> '{answer,missing}' ? 'students' and :'p1'::jsonb #> '{answer,missing}' ? 'account_key',
            'The assistant asks for what is still missing');
select process_step('transportation.trip', 'preview', jsonb_build_object('facts', jsonb_build_object('purpose', 'Science fair', 'destination', 'Lone Star College',
          'campus_key', 'RBE', 'kind', 'Field trip', 'day', :'tday', 'leaves', '8:30 am', 'returns', '1:15 pm', 'students', 12, 'adults', 2, 'miles', 20,
          'account_key', 'TRIPS'))) as p2 \gset
select t_ok(jsonb_array_length(:'p2'::jsonb #> '{answer,missing}') = 0 and :'p2'::jsonb #>> '{answer,review,rec,tone}' is not null,
            'With everything said, the assistant shows the request and its check card before sending');
select process_step('transportation.trip', 'submit', jsonb_build_object('facts', :'p2'::jsonb #> '{answer,facts}')) as s \gset
select t_ok(t_allowed(:'s'::jsonb) and (select status = 'Requested' and students = 12 and purpose = 'Science fair' and to_char(leaves_at at time zone 'America/Chicago', 'HH24:MI') = '08:30'
                                         from _t_trip(:'s'::jsonb ->> 'id')),
            'Sending it asks for the bus, the same as the Trips screen');
reset role;
select t_ok((select count(*) = 0 from events e where e.name like 'transportation.trip.%' and (e.payload::text like '%Tia%' or e.payload::text like '%Teacher%')),
            'No trip event carries a person''s name');
