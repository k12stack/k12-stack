-- Transportation by itself (0513): buses, runs and riders with no Student Records, Human Resource or Finance.
\i stacks/tests/alone.sql
set role authenticated;
select pg_temp.district('transportation');
select t_ok(pg_temp.loaded('transportation_vehicles', '[{"number":"12","kind":"School bus","capacity":"72"}]') = 'Committed', 'A bus');
select t_ok(pg_temp.loaded('transportation_stops', '[{"name":"Elm and 3rd","latitude":"29.76","longitude":"-95.37"},{"name":"Oak","latitude":"29.77","longitude":"-95.36"}]') = 'Committed', 'Two stops');
select t_ok(pg_temp.loaded('transportation_runs', '[{"route":"North","run":"North, morning","direction":"To school","campus":"NES","stops":"Elm and 3rd;Oak"}]') = 'Committed', 'A morning run');
select t_ok(pg_temp.loaded('transportation_depots', '[{"name":"North yard","address":"1200 Depot Road"}]') = 'Committed' and pg_temp.loaded('transportation_depots', '[{"name":"North yard","latitude":"29.7","longitude":"-95.3"}]') = 'Committed', 'A depot, loaded twice');
select t_ok((select count(*) = 1 from jsonb_array_elements(tr_drivers() -> 'depots')), 'is one depot');
select t_ok(pg_temp.loaded('transportation_bell_times', '[{"tier":"Elementary","morning_bell":"07:45","afternoon_bell":"15:05","campuses":"Northside Elementary"}]') = 'Committed', 'Bell times');
select t_ok(pg_temp.loaded('transportation_checklist', '[{"kind":"pre-trip","item":"Brakes hold","critical":"yes","order":"10"}]') = 'Committed' and pg_temp.loaded('transportation_checklist', '[{"kind":"Pre-trip","item":"Brakes hold","critical":"yes"}]') = 'Committed', 'The inspection checklist, loaded twice without a second copy');

-- ----- Riders -----
select t_ok(pg_temp.no(tr_sync_riders()) like 'Student Records is off%', 'There is no list to bring in, and it says what to do');
select t_ok(pg_temp.loaded('transportation_riders', '[{"student_id":"S-1","run":"North, morning","stop":"Oak"}]') = 'Give the campus the student goes to.', 'A rider needs a campus');
select t_ok(pg_temp.said('transportation_riders', '[{"student_id":"S-1","first_name":"Leo","last_name":"Sample","grade":"3","campus_key":"NES","run":"North, morning","stop":"Oak"},{"student_id":"S-2","first_name":"Ana","last_name":"Sample","grade":"4","campus_key":"Northside Elementary"}]')
  = 'Student S-1 rides North, morning; Student S-2 is a rider, with no run yet', 'Riders load by number, name, grade and campus. The messages name no student');
select t_ok((select count(*) = 2 and bool_and(r ->> 'name' ~ 'Sample') from jsonb_array_elements(tr_riders() -> 'riders') r) and (tr_riders() ->> 'share_on')::boolean, 'The office reads the riders it loaded');
reset role;
select t_ok((select bool_and(birth_date is null) from students where org_id = (select id from organizations where slug = 'smalltown-isd')), 'No birth date was asked for');
select t_ok(not exists (select 1 from audit_log where org_id = (select id from organizations where slug = 'smalltown-isd') and detail ~ 'Leo|Sample'), 'and no name is in the log');
-- a student someone else put on file is not Transportation's to read
insert into students (org_id, local_id, first_name, last_name, birth_date, status) select id, 'S-9', 'Not', 'Riding', '2015-01-01', 'enrolled' from organizations where slug = 'smalltown-isd';
select t_ok(jsonb_array_length(student_share('transportation.riders') -> 'rows') = 2, 'Only riders are shared, not every student on file');
set role authenticated;
select t_ok(pg_temp.said('transportation_riders', '[{"student_id":"S-2","status":"Withdrawn"}]') = 'Student S-2 no longer rides', 'A student who left');
select t_ok((select count(*) = 1 from jsonb_array_elements(tr_riders() -> 'riders')), 'ends the ride');
select pg_temp.in_('sam@smalltown-isd.example');
select t_ok(pg_temp.no(tr_load_rider('S-3', 'A', 'B', '1', 'NES')) is not null, 'A Specialist does not add students');
select t_ok((select count(*) = 1 from jsonb_array_elements(tr_riders() -> 'riders')), 'and still reads the riders list');
select pg_temp.in_('cal@smalltown-isd.example');
select t_ok(tr_riders() is null, 'A driver''s Clerk role opens no list of students');

-- ----- Drivers and what they hold -----
select pg_temp.in_('mia@smalltown-isd.example');
select t_ok(pg_temp.loaded('transportation_drivers', '[{"employee_id":"E3"}]') = 'Committed', 'A driver');
select t_ok(pg_temp.said('driver_credentials', '[{"employee_id":"E3","credential":"School bus certificate","expires":"2099-05-31"}]') = 'E3: SCHOOL-BUS-CERTIFICATE on file', 'What they hold, in the district''s words');
select t_ok(pg_temp.said('driver_credentials', '[{"employee_id":"E3","credential":"school bus certificate","expires":"2099-05-31"}]') ~ 'already on file', 'once');
select pg_temp.in_('gina@smalltown-isd.example'); select pg_temp.hat('Director');
select set_setting('transportation_driver_credentials', '["SCHOOL-BUS-CERTIFICATE"]');
select t_ok((tr_drivers() #>> '{drivers,0,check,ready}')::boolean, 'Naming it as needed leaves the driver ready');
select set_setting('transportation_driver_credentials', '["DOT-PHYSICAL"]');
select t_ok(tr_drivers() #>> '{drivers,0,check,items,0,state}' = 'Missing', 'and one nobody holds reads Missing, not a fault in Human Resource''s list');

-- ----- A trip, charged to an account written the finance office's way -----
select r ->> 'id' as nes from jsonb_array_elements(tr_trips() -> 'campuses') r \gset
select t_ok(pg_temp.no(tr_request_trip(jsonb_build_object('campus', :'nes', 'purpose', 'Museum', 'destination', 'City museum', 'day', current_date + 20, 'leaves', '09:00', 'returns', '14:00', 'students', '40'))) like 'Give the budget account%', 'A trip still needs its account');
select t_ok(t_allowed(tr_request_trip(jsonb_build_object('campus', :'nes', 'purpose', 'Museum', 'destination', 'City museum', 'day', current_date + 20, 'leaves', '09:00', 'returns', '14:00', 'students', '40', 'account', '199-11-6412 Field trips'))), 'as plain text here');
select t_ok(tr_trips() #>> '{trips,0,account_name}' = '199-11-6412 Field trips', 'and it shows on the trip');

-- ----- When Student Records is turned on, the list is theirs -----
reset role; insert into org_stacks (org_id, stack_id) select id, 'student' from organizations where slug = 'smalltown-isd'; set role authenticated;
select pg_temp.in_('mia@smalltown-isd.example');
select t_ok(pg_temp.no(tr_load_rider('S-3', 'A', 'B', '1', 'NES')) like 'Student Records keeps%', 'Turning Student Records on ends the loading here');
select t_ok(not (tr_riders() ->> 'share_on')::boolean, 'and names wait for its decision to share them');
