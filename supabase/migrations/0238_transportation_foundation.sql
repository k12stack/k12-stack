-- 0238 Transportation Stack, phase 2: the foundation (docs/work-orders/2026-12-12-transportation.md; design in
-- docs/design/transportation.md; sources in docs/knowledge-base/transportation/). Module `transportation`,
-- department Transportation.
--
-- What this is: who rides, from which stop, on which run, on which bus, with which driver. Built by hand.
--   depot -> vehicle and driver -> route (a bus's day) -> run (one bus, one direction, one bell) -> stop -> rider
--
-- Rules of the stack, set here:
--   * A rider is a student's id and what is only transportation's. No name, grade or address is copied. Names are
--     read from Student Records at the moment a screen asks, through the share that stack controls
--     ('transportation.riders', 0152). When the share is off the screens say so and show no names.
--   * Riders arrive by event: student.enrollment.started and .ended, and student.court_order.reviewed. A campus
--     change ends the old runs and lists the rider for a person to look at.
--   * A rider's home point and stop are restricted (design rule 6). Lists never show them. A person with the
--     authority opens them with a reason, and each opening is written down. Neither is ever in an event.
--   * Eligibility is a category, its source in what was read (tr_requirements, 0237), the measurement and how it was
--     made. It says "Pause and confirm" until a Manager or above confirms it. An estimate is never enough. No
--     function here says a rider is eligible for funding: it says what the record shows.
--   * Plan-required transportation and school of origin are not recorded yet. They come as restricted records in a
--     later phase, after counsel.
--   * A driver is a person in the Transportation department. Credentials stay in Human Resource; nothing is copied.
--   * A tier's bell times are what Transportation entered. Campus bell schedules are not in the system yet.
--   * More riders than seats is shown on the run with what was read (Transp. Code 545.426). A person reads it.
--   * Screens read server functions, never a tr_ table.
-- Not here: maps, measured distance, scenarios, versions and undo of a route edit, live positions, trips. Phases 3 on.

update stack_catalog set status = 'live' where app_id = 'transportation';

-- ------------------------------------------------------------------ authority
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('transportation.view',               'Specialist', null::int, 'Transportation office staff see riders, routes, drivers and the fleet. A driver holds the Clerk role and opens no office screen'),
  ('transportation.view',               null, 4, 'Chiefs and the superintendent read the Transportation screens. Reading is not leave to open a rider''s home or stop: that takes the role below, or the chief Transportation reports to'),
  ('transportation.fleet.manage',       'Specialist', null, 'Transportation Specialist and above keep depots and vehicles'),
  ('transportation.driver.manage',      'Manager', null, 'Transportation Manager and above name who drives'),
  ('transportation.route.manage',       'Specialist', null, 'Transportation Specialist and above keep tiers, stops, routes and runs, and assign riders'),
  ('transportation.rider.reveal',       'Specialist', null, 'Transportation Specialist and above open a rider''s home point and stop, with a reason that is written down'),
  ('transportation.eligibility.record', 'Specialist', null, 'Transportation Specialist and above record a rider''s category and its measurement'),
  ('transportation.eligibility.confirm','Manager', null, 'Transportation Manager and above confirm a rider''s category')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'transportation');

-- ------------------------------------------------------------------ tables
create table tr_depots (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) >= 2), address text,
  lat numeric(9,6), lng numeric(9,6), active boolean not null default true,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table tr_vehicles (
  id uuid primary key default gen_random_uuid(),
  number text not null check (length(trim(number)) >= 1),          -- the district's number for it
  kind text not null check (kind in ('School bus', 'School activity bus', 'Multifunction school activity bus', 'Motor bus', 'Passenger van', 'Passenger car', 'Other')),
  capacity int not null check (capacity between 1 and 120),        -- passengers the maker designed it for
  wheelchair_positions int not null default 0 check (wheelchair_positions between 0 and 40),
  three_point_belts boolean,                                       -- null: not recorded. Never guessed.
  model_year int check (model_year between 1980 and 2100), make text, plate text,
  depot uuid references tr_depots(id),
  status text not null default 'In service' check (status in ('In service', 'Out of service', 'Retired')), note text,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table tr_drivers (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id),                      -- the person. Name, title and credentials are not copied.
  depot uuid references tr_depots(id),
  status text not null default 'Active' check (status in ('Active', 'Inactive')), note text,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table tr_tiers (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) >= 2),
  morning_bell time, afternoon_bell time,                          -- as Transportation entered them
  campuses uuid[] not null default '{}',                           -- location records of campuses
  note text,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table tr_stops (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) >= 2), description text,
  lat numeric(9,6), lng numeric(9,6), active boolean not null default true,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table tr_routes (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) >= 2),
  vehicle uuid references tr_vehicles(id), driver uuid references tr_drivers(id), depot uuid references tr_depots(id),
  active boolean not null default true,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table tr_runs (
  id uuid primary key default gen_random_uuid(), route uuid not null references tr_routes(id),
  name text not null check (length(trim(name)) >= 2),
  direction text not null check (direction in ('To school', 'From school')),
  tier uuid references tr_tiers(id),
  campus uuid not null references records(id),                     -- the campus's location record, as Student Records keeps it
  active boolean not null default true,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table tr_run_stops (
  id uuid primary key default gen_random_uuid(), run uuid not null references tr_runs(id) on delete cascade,
  stop uuid not null references tr_stops(id), seq int not null check (seq >= 1), at time
);
create table tr_riders (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id),                   -- the id only
  campus uuid references records(id),                              -- from the enrollment event
  enrolled boolean not null default true,
  home_lat numeric(9,6), home_lng numeric(9,6),                    -- restricted: never in a list, an event or a notification
  home_source text check (home_source in ('Entered by a person', 'Imported with the address', 'Made up for the demo')),
  review text,                                                     -- what a person is asked to look at; shown in the list, so it never says why when the why is restricted
  review_detail text,                                              -- the why, when it is restricted (a court order). Opens only with the rider, for a written reason
  review_note text, review_cleared_by uuid references people(id), review_cleared_at timestamptz,
  sample boolean not null default false, created_at timestamptz not null default now(),
  check ((home_lat is null) = (home_lng is null))
);
create table tr_eligibility (
  id uuid primary key default gen_random_uuid(), rider uuid not null references tr_riders(id) on delete cascade,
  category text not null check (category in ('Two or more miles', 'Hazardous area', 'Special transportation in a plan', 'School of origin', 'District choice', 'Not eligible')),
  distance_miles numeric(6,2) check (distance_miles between 0 and 200),
  measured_how text not null default 'Not measured' check (measured_how in ('Not measured', 'Measured on a map by a person', 'Driven and read from the odometer', 'From a routing engine', 'Built-in estimate')),
  note text,
  basis text,                                                      -- what the person confirming rested it on
  state text not null default 'Pause and confirm' check (state in ('Pause and confirm', 'Confirmed')),
  recorded_by uuid references people(id), recorded_at timestamptz not null default now(),
  confirmed_by uuid references people(id), confirmed_at timestamptz,
  current boolean not null default true,
  check ((state = 'Confirmed') = (confirmed_by is not null))
);
create table tr_assignments (
  id uuid primary key default gen_random_uuid(), rider uuid not null references tr_riders(id) on delete cascade,
  run uuid not null references tr_runs(id), stop uuid not null references tr_stops(id),
  direction text not null check (direction in ('To school', 'From school')),
  starts_on date not null, ends_on date, end_reason text,
  assigned_by uuid references people(id), created_at timestamptz not null default now()
);
create table tr_reveals (
  id uuid primary key default gen_random_uuid(), rider uuid not null references tr_riders(id) on delete cascade,
  person uuid not null references people(id), reason text not null check (length(trim(reason)) >= 10), at timestamptz not null default now()
);
select _org_table(t) from unnest(array['tr_depots', 'tr_vehicles', 'tr_drivers', 'tr_tiers', 'tr_stops', 'tr_routes', 'tr_runs', 'tr_run_stops', 'tr_riders', 'tr_eligibility', 'tr_assignments', 'tr_reveals']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['tr_depots', 'tr_vehicles', 'tr_drivers', 'tr_tiers', 'tr_stops', 'tr_routes', 'tr_runs', 'tr_run_stops', 'tr_riders', 'tr_eligibility', 'tr_assignments', 'tr_reveals']::regclass[]) t;
create unique index tr_depots_name on tr_depots (org_id, lower(name));
create unique index tr_vehicles_number on tr_vehicles (org_id, lower(number));
create unique index tr_drivers_person on tr_drivers (org_id, person);
create unique index tr_tiers_name on tr_tiers (org_id, lower(name));
create unique index tr_stops_name on tr_stops (org_id, lower(name));
create unique index tr_routes_name on tr_routes (org_id, lower(name));
create unique index tr_runs_name on tr_runs (route, lower(name));
create unique index tr_run_stops_seq on tr_run_stops (run, seq);
create unique index tr_run_stops_stop on tr_run_stops (run, stop);
create unique index tr_riders_student on tr_riders (org_id, student);
create unique index tr_eligibility_current on tr_eligibility (rider) where current;
create unique index tr_assignments_open on tr_assignments (rider, direction) where ends_on is null;
create index on tr_assignments (run) where ends_on is null; create index on tr_eligibility (rider); create index on tr_runs (route);
create index on tr_riders (campus); create index on tr_reveals (rider, at);
revoke select on tr_depots, tr_vehicles, tr_drivers, tr_tiers, tr_stops, tr_routes, tr_runs, tr_run_stops, tr_riders, tr_eligibility, tr_assignments, tr_reveals from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _tr_today() returns date language sql stable security definer set search_path = public as $$
  select (now() at time zone coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago'))::date
$$;
create or replace function _tr_can(p_action text) returns boolean language sql stable security definer set search_path = public as $$
  select check_authority(current_person_id(), p_action, 'transportation') is null
$$;
create or replace function _tr_person(p uuid) returns text language sql stable security definer set search_path = public as $$
  select full_name from people where id = p
$$;
create or replace function _tr_int(t text) returns int language sql immutable set search_path = public as $$
  select case when t ~ '^\s*-?\d{1,6}\s*$' then trim(t)::int end
$$;
create or replace function _tr_num(t text) returns numeric language sql immutable set search_path = public as $$
  select case when t ~ '^\s*-?\d{1,6}(\.\d{1,8})?\s*$' then trim(t)::numeric end
$$;
create or replace function _tr_bool(t text) returns boolean language sql immutable set search_path = public as $$
  select case lower(trim(coalesce(t, ''))) when 'true' then true when 'yes' then true when 'y' then true when '1' then true
                                            when 'false' then false when 'no' then false when 'n' then false when '0' then false end
$$;
create or replace function _tr_time(t text) returns time language sql immutable set search_path = public as $$
  select case when t ~ '^\s*([01]?\d|2[0-3]):[0-5]\d(:[0-5]\d)?\s*$' then trim(t)::time end
$$;
create or replace function _tr_point_ok(p_lat numeric, p_lng numeric) returns boolean language sql immutable set search_path = public as $$
  select (p_lat is null and p_lng is null) or (p_lat is not null and p_lng is not null and p_lat between -90 and 90 and p_lng between -180 and 180)
$$;
-- A campus, as Student Records and the campus structure know it: the location record of a campus org unit.
create or replace function _tr_campus_ok(p uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from org_units u where u.kind = 'campus' and u.location = p)
$$;
create or replace function _tr_campus_name(p uuid) returns text language sql stable security definer set search_path = public as $$
  select name from records where id = p
$$;
-- The item in what was read (0237) that a category points at. Null where nothing read speaks to it.
create or replace function _tr_category_code(p_category text) returns text language sql immutable set search_path = public as $$
  select case p_category when 'Two or more miles' then 'elig.two_miles' when 'Hazardous area' then 'fund.hazard' when 'Special transportation in a plan' then 'elig.special' end
$$;
-- One item of what was read, with the citation of its source, for a screen to show beside the thing it bears on.
create or replace function _tr_rule(p_code text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('cite', q.cite, 'citation', s.citation, 'label', q.label, 'asks', q.asks, 'confirm', q.confirm)
    from tr_requirements q join tr_sources s on s.id = q.source where q.code = p_code
$$;
revoke all on function _tr_today(), _tr_person(uuid), _tr_campus_ok(uuid), _tr_campus_name(uuid), _tr_rule(text) from public, anon, authenticated;

-- ------------------------------------------------------------------ riders from Student Records
-- A student is enrolled at a campus. New: a rider. A different campus: the old runs end and a person looks.
create or replace function _tr_rider_seen(p_org uuid, p_student uuid, p_campus uuid, p_on date) returns boolean
language plpgsql security definer set search_path = public as $$
declare r tr_riders; d date := coalesce(p_on, _tr_today());
begin
  select * into r from tr_riders where org_id = p_org and student = p_student;
  if not found then
    insert into tr_riders (org_id, student, campus) values (p_org, p_student, p_campus);
    return true;
  end if;
  if r.campus is distinct from p_campus then
    update tr_assignments set ends_on = greatest(starts_on, d - 1), end_reason = 'Changed campus' where rider = r.id and ends_on is null;
    update tr_riders set campus = p_campus, enrolled = true, review = 'Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.',
           review_detail = null, review_note = null, review_cleared_by = null, review_cleared_at = null where id = r.id;
  elsif not r.enrolled then
    update tr_riders set enrolled = true where id = r.id;
  end if;
  return false;
end $$;
create or replace function _tr_rider_gone(p_org uuid, p_student uuid, p_on date) returns void
language plpgsql security definer set search_path = public as $$
declare d date := coalesce(p_on, _tr_today());
begin
  update tr_assignments a set ends_on = greatest(a.starts_on, d), end_reason = 'Enrollment ended'
    from tr_riders r where r.id = a.rider and r.org_id = p_org and r.student = p_student and a.ends_on is null;
  update tr_riders set enrolled = false where org_id = p_org and student = p_student;
end $$;
create or replace function transportation_on_student(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; s uuid;
begin
  select * into e from events where id = p_event;
  s := nullif(e.payload ->> 'student', '')::uuid;
  if s is null or e.org_id is null then return; end if;
  if e.name = 'student.enrollment.started' then
    perform _tr_rider_seen(e.org_id, s, nullif(e.payload ->> 'campus', '')::uuid, nullif(e.payload ->> 'on', '')::date);
  elsif e.name = 'student.enrollment.ended' then
    perform _tr_rider_gone(e.org_id, s, nullif(e.payload ->> 'on', '')::date);
  elsif e.name = 'student.court_order.reviewed' then
    update tr_riders set review = 'Student Records asked for a check of this rider''s stop and who may pick up before the next run. Open the rider to see why.',
           review_detail = 'A court order was reviewed in Student Records. Check this rider''s stop and who may pick up before the next run.',
           review_note = null, review_cleared_by = null, review_cleared_at = null where org_id = e.org_id and student = s;
  end if;
end $$;
revoke all on function _tr_rider_seen(uuid, uuid, uuid, date), _tr_rider_gone(uuid, uuid, date), transportation_on_student(bigint) from public, anon, authenticated;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('transportation', 'student.enrollment.started', 'Add the student as a rider, or move the rider when the campus changed', 'transportation_on_student'),
  ('transportation', 'student.enrollment.ended', 'End the rider''s runs when the student leaves', 'transportation_on_student'),
  ('transportation', 'student.court_order.reviewed', 'List the rider for a person to check the stop and who may pick up', 'transportation_on_student')
on conflict (stack, pattern) do update set handler = excluded.handler, purpose = excluded.purpose;

-- ------------------------------------------------------------------ writes: depots, vehicles, drivers
create or replace function tr_save_depot(p_id uuid, p_name text, p_address text default null, p_lat numeric default null, p_lng numeric default null, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.fleet.manage', 'transportation'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('transportation.fleet.manage', 'Give the depot a name.'); end if;
  if not _tr_point_ok(p_lat, p_lng) then return refuse('transportation.fleet.manage', 'A point is a latitude from -90 to 90 and a longitude from -180 to 180, both or neither.'); end if;
  if exists (select 1 from tr_depots where lower(name) = lower(trim(p_name)) and id is distinct from p_id) then
    return refuse('transportation.fleet.manage', 'There is already a depot with that name.'); end if;
  if p_id is null then
    insert into tr_depots (name, address, lat, lng, active, created_by) values (trim(p_name), nullif(trim(p_address), ''), p_lat, p_lng, coalesce(p_active, true), current_person_id()) returning id into id_;
  else
    update tr_depots set name = trim(p_name), address = nullif(trim(p_address), ''), lat = p_lat, lng = p_lng, active = coalesce(p_active, true) where id = p_id returning id into id_;
    if id_ is null then return refuse('transportation.fleet.manage', 'No such depot.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

-- p_fields: number, kind, capacity, wheelchair_positions, three_point_belts, model_year, make, plate, depot, status, note.
-- Saving replaces every field: what is left out becomes blank.
create or replace function tr_save_vehicle(p_id uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.fleet.manage', 'transportation'); id_ uuid; f jsonb := coalesce(p_fields, '{}');
  n text := nullif(trim(f ->> 'number'), ''); k text := nullif(trim(f ->> 'kind'), ''); cap int := _tr_int(f ->> 'capacity');
  wc int := coalesce(_tr_int(f ->> 'wheelchair_positions'), 0); yr int := _tr_int(f ->> 'model_year'); dep uuid; st text := coalesce(nullif(trim(f ->> 'status'), ''), 'In service');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if n is null then return refuse('transportation.fleet.manage', 'Give the vehicle its number.'); end if;
  if k is null or k not in ('School bus', 'School activity bus', 'Multifunction school activity bus', 'Motor bus', 'Passenger van', 'Passenger car', 'Other') then
    return refuse('transportation.fleet.manage', 'Choose the kind: School bus, School activity bus, Multifunction school activity bus, Motor bus, Passenger van, Passenger car or Other.'); end if;
  if cap is null or cap not between 1 and 120 then return refuse('transportation.fleet.manage', 'Say how many passengers the maker designed it for, from 1 to 120.'); end if;
  if wc not between 0 and 40 then return refuse('transportation.fleet.manage', 'Wheelchair positions is a number from 0 to 40.'); end if;
  if nullif(trim(f ->> 'model_year'), '') is not null and (yr is null or yr not between 1980 and 2100) then return refuse('transportation.fleet.manage', 'The model year is a year, such as 2024.'); end if;
  if nullif(trim(f ->> 'three_point_belts'), '') is not null and _tr_bool(f ->> 'three_point_belts') is null then
    return refuse('transportation.fleet.manage', 'Three-point seat belts is yes or no. Leave it blank when it is not known.'); end if;
  if st not in ('In service', 'Out of service', 'Retired') then return refuse('transportation.fleet.manage', 'The status is In service, Out of service or Retired.'); end if;
  if nullif(trim(f ->> 'depot'), '') is not null then
    select id into dep from tr_depots where id::text = trim(f ->> 'depot');
    if dep is null then return refuse('transportation.fleet.manage', 'No such depot.'); end if;
  end if;
  if exists (select 1 from tr_vehicles where lower(number) = lower(n) and id is distinct from p_id) then
    return refuse('transportation.fleet.manage', 'There is already a vehicle with that number.'); end if;
  if p_id is null then
    insert into tr_vehicles (number, kind, capacity, wheelchair_positions, three_point_belts, model_year, make, plate, depot, status, note, created_by)
      values (n, k, cap, wc, _tr_bool(f ->> 'three_point_belts'), yr, nullif(trim(f ->> 'make'), ''), nullif(trim(f ->> 'plate'), ''), dep, st, nullif(trim(f ->> 'note'), ''), current_person_id()) returning id into id_;
  else
    update tr_vehicles set number = n, kind = k, capacity = cap, wheelchair_positions = wc, three_point_belts = _tr_bool(f ->> 'three_point_belts'), model_year = yr,
           make = nullif(trim(f ->> 'make'), ''), plate = nullif(trim(f ->> 'plate'), ''), depot = dep, status = st, note = nullif(trim(f ->> 'note'), '') where id = p_id returning id into id_;
    if id_ is null then return refuse('transportation.fleet.manage', 'No such vehicle.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_save_driver(p_id uuid, p_person uuid, p_depot uuid default null, p_status text default 'Active', p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.driver.manage', 'transportation'); id_ uuid; st text := coalesce(nullif(trim(p_status), ''), 'Active');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if st not in ('Active', 'Inactive') then return refuse('transportation.driver.manage', 'A driver is Active or Inactive.'); end if;
  if p_depot is not null and not exists (select 1 from tr_depots where id = p_depot) then return refuse('transportation.driver.manage', 'No such depot.'); end if;
  if p_id is null then
    if not exists (select 1 from role_assignments ra join people p on p.id = ra.person_id where ra.person_id = p_person and ra.department_id = 'transportation' and assignment_active(ra) and p.active) then
      return refuse('transportation.driver.manage', 'A driver is a person who works in the Transportation department. Human Resource adds the person; then name them here.'); end if;
    if exists (select 1 from tr_drivers where person = p_person) then return refuse('transportation.driver.manage', 'That person is already a driver.'); end if;
    insert into tr_drivers (person, depot, status, note, created_by) values (p_person, p_depot, st, nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  else
    if st = 'Inactive' and exists (select 1 from tr_routes where driver = p_id and active) then
      return refuse('transportation.driver.manage', 'This driver is on a route. Give the route another driver first.'); end if;
    update tr_drivers set depot = p_depot, status = st, note = nullif(trim(p_note), '') where id = p_id returning id into id_;
    if id_ is null then return refuse('transportation.driver.manage', 'No such driver.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

-- ------------------------------------------------------------------ writes: tiers, stops, routes, runs
create or replace function tr_save_tier(p_id uuid, p_name text, p_morning text default null, p_afternoon text default null, p_campuses uuid[] default '{}', p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); id_ uuid; cs uuid[] := coalesce(p_campuses, '{}');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('transportation.route.manage', 'Give the tier a name.'); end if;
  if (nullif(trim(p_morning), '') is not null and _tr_time(p_morning) is null) or (nullif(trim(p_afternoon), '') is not null and _tr_time(p_afternoon) is null) then
    return refuse('transportation.route.manage', 'A bell time is a 24-hour time such as 07:30.'); end if;
  if _tr_time(p_morning) is null and _tr_time(p_afternoon) is null then return refuse('transportation.route.manage', 'Give the tier a morning or an afternoon bell time.'); end if;
  if exists (select 1 from unnest(cs) c where not _tr_campus_ok(c)) then return refuse('transportation.route.manage', 'A tier names campuses the district has.'); end if;
  if exists (select 1 from tr_tiers where lower(name) = lower(trim(p_name)) and id is distinct from p_id) then
    return refuse('transportation.route.manage', 'There is already a tier with that name.'); end if;
  if p_id is null then
    insert into tr_tiers (name, morning_bell, afternoon_bell, campuses, note, created_by) values (trim(p_name), _tr_time(p_morning), _tr_time(p_afternoon), cs, nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  else
    update tr_tiers set name = trim(p_name), morning_bell = _tr_time(p_morning), afternoon_bell = _tr_time(p_afternoon), campuses = cs, note = nullif(trim(p_note), '') where id = p_id returning id into id_;
    if id_ is null then return refuse('transportation.route.manage', 'No such tier.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_save_stop(p_id uuid, p_name text, p_description text default null, p_lat numeric default null, p_lng numeric default null, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('transportation.route.manage', 'Give the stop a name.'); end if;
  if not _tr_point_ok(p_lat, p_lng) then return refuse('transportation.route.manage', 'A point is a latitude from -90 to 90 and a longitude from -180 to 180, both or neither.'); end if;
  if exists (select 1 from tr_stops where lower(name) = lower(trim(p_name)) and id is distinct from p_id) then
    return refuse('transportation.route.manage', 'There is already a stop with that name.'); end if;
  if p_id is not null and not coalesce(p_active, true) and exists (select 1 from tr_assignments where stop = p_id and ends_on is null) then
    return refuse('transportation.route.manage', 'Riders board at this stop. Move them first.'); end if;
  if p_id is null then
    insert into tr_stops (name, description, lat, lng, active, created_by) values (trim(p_name), nullif(trim(p_description), ''), p_lat, p_lng, coalesce(p_active, true), current_person_id()) returning id into id_;
  else
    update tr_stops set name = trim(p_name), description = nullif(trim(p_description), ''), lat = p_lat, lng = p_lng, active = coalesce(p_active, true) where id = p_id returning id into id_;
    if id_ is null then return refuse('transportation.route.manage', 'No such stop.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_save_route(p_id uuid, p_name text, p_vehicle uuid default null, p_driver uuid default null, p_depot uuid default null, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); id_ uuid; other text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('transportation.route.manage', 'Give the route a name.'); end if;
  if exists (select 1 from tr_routes where lower(name) = lower(trim(p_name)) and id is distinct from p_id) then
    return refuse('transportation.route.manage', 'There is already a route with that name.'); end if;
  if p_vehicle is not null then
    if not exists (select 1 from tr_vehicles where id = p_vehicle and status <> 'Retired') then return refuse('transportation.route.manage', 'Choose a vehicle that is on file and not retired.'); end if;
    select name into other from tr_routes where vehicle = p_vehicle and active and id is distinct from p_id limit 1;
    if other is not null and coalesce(p_active, true) then return refuse('transportation.route.manage', format('That vehicle is already on %s. A route is one vehicle''s day.', other)); end if;
  end if;
  if p_driver is not null then
    if not exists (select 1 from tr_drivers where id = p_driver and status = 'Active') then return refuse('transportation.route.manage', 'Choose an active driver.'); end if;
    select name into other from tr_routes where driver = p_driver and active and id is distinct from p_id limit 1;
    if other is not null and coalesce(p_active, true) then return refuse('transportation.route.manage', format('That driver is already on %s.', other)); end if;
  end if;
  if p_depot is not null and not exists (select 1 from tr_depots where id = p_depot) then return refuse('transportation.route.manage', 'No such depot.'); end if;
  if p_id is not null and not coalesce(p_active, true) and exists (select 1 from tr_assignments x join tr_runs r on r.id = x.run where r.route = p_id and x.ends_on is null) then
    return refuse('transportation.route.manage', 'Riders are assigned to this route''s runs. Move them first.'); end if;
  if p_id is null then
    insert into tr_routes (name, vehicle, driver, depot, active, created_by) values (trim(p_name), p_vehicle, p_driver, p_depot, coalesce(p_active, true), current_person_id()) returning id into id_;
  else
    update tr_routes set name = trim(p_name), vehicle = p_vehicle, driver = p_driver, depot = p_depot, active = coalesce(p_active, true) where id = p_id returning id into id_;
    if id_ is null then return refuse('transportation.route.manage', 'No such route.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_save_run(p_id uuid, p_route uuid, p_name text, p_direction text, p_tier uuid default null, p_campus uuid default null, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from tr_routes where id = p_route) then return refuse('transportation.route.manage', 'No such route.'); end if;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('transportation.route.manage', 'Give the run a name.'); end if;
  if p_direction is null or p_direction not in ('To school', 'From school') then return refuse('transportation.route.manage', 'A run goes To school or From school.'); end if;
  if p_campus is null or not _tr_campus_ok(p_campus) then return refuse('transportation.route.manage', 'Choose the campus the run serves.'); end if;
  if p_tier is not null then
    if not exists (select 1 from tr_tiers where id = p_tier) then return refuse('transportation.route.manage', 'No such tier.'); end if;
    if not exists (select 1 from tr_tiers where id = p_tier and p_campus = any (campuses)) then return refuse('transportation.route.manage', 'That campus is not in that tier.'); end if;
  end if;
  if exists (select 1 from tr_runs where route = p_route and lower(name) = lower(trim(p_name)) and id is distinct from p_id) then
    return refuse('transportation.route.manage', 'This route already has a run with that name.'); end if;
  if p_id is not null and exists (select 1 from tr_assignments where run = p_id and ends_on is null)
     and (not coalesce(p_active, true) or exists (select 1 from tr_runs where id = p_id and (campus <> p_campus or direction <> p_direction or route <> p_route))) then
    return refuse('transportation.route.manage', 'Riders are assigned to this run. Move them before changing its campus, direction or route, or closing it.'); end if;
  if p_id is null then
    insert into tr_runs (route, name, direction, tier, campus, active, created_by) values (p_route, trim(p_name), p_direction, p_tier, p_campus, coalesce(p_active, true), current_person_id()) returning id into id_;
  else
    update tr_runs set route = p_route, name = trim(p_name), direction = p_direction, tier = p_tier, campus = p_campus, active = coalesce(p_active, true) where id = p_id returning id into id_;
    if id_ is null then return refuse('transportation.route.manage', 'No such run.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

-- p_stops: [{"stop": id, "at": "07:05"}, ...] in the order the bus makes them. Replaces the run's stops.
create or replace function tr_set_run_stops(p_run uuid, p_stops jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); s jsonb := coalesce(p_stops, '[]'); left_ text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from tr_runs where id = p_run) then return refuse('transportation.route.manage', 'No such run.'); end if;
  if jsonb_typeof(s) <> 'array' then return refuse('transportation.route.manage', 'Send the stops as a list.'); end if;
  if exists (select 1 from jsonb_array_elements(s) x where not exists (select 1 from tr_stops t where t.id::text = x ->> 'stop' and t.active)) then
    return refuse('transportation.route.manage', 'A run stops only at stops that are on file and in use.'); end if;
  if (select count(*) <> count(distinct x ->> 'stop') from jsonb_array_elements(s) x) then return refuse('transportation.route.manage', 'A run makes each stop once.'); end if;
  if exists (select 1 from jsonb_array_elements(s) x where nullif(trim(x ->> 'at'), '') is not null and _tr_time(x ->> 'at') is null) then
    return refuse('transportation.route.manage', 'A stop time is a 24-hour time such as 07:05.'); end if;
  select t.name into left_ from tr_assignments x join tr_stops t on t.id = x.stop
   where x.run = p_run and x.ends_on is null and not exists (select 1 from jsonb_array_elements(s) y where y ->> 'stop' = x.stop::text) limit 1;
  if left_ is not null then return refuse('transportation.route.manage', format('Riders board at %s on this run. Move them before taking the stop off.', left_)); end if;
  delete from tr_run_stops where run = p_run;
  insert into tr_run_stops (run, stop, seq, at) select p_run, (x.v ->> 'stop')::uuid, x.n, _tr_time(x.v ->> 'at') from jsonb_array_elements(s) with ordinality x(v, n);
  return a || jsonb_build_object('id', p_run, 'stops', jsonb_array_length(s));
end $$;

-- ------------------------------------------------------------------ writes: riders
-- Bring in every enrolled student the share lists, for a district that turns the stack on mid-year. After this,
-- events keep the list in step.
create or replace function tr_sync_riders() returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); sh jsonb; x jsonb; added int := 0; ended int := 0; r record; o uuid := current_org();
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  sh := student_share('transportation.riders', '{}');
  if not (sh ->> 'allowed')::boolean then
    return refuse('transportation.route.manage', (sh ->> 'reason') || ' Student Records turns it on. Until then no student becomes a rider.'); end if;
  for x in select * from jsonb_array_elements(sh -> 'rows') loop
    if _tr_rider_seen(o, (x ->> 'student')::uuid, nullif(x ->> 'campus', '')::uuid, null) then added := added + 1; end if;
  end loop;
  for r in select t.student from tr_riders t where t.enrolled and not exists (select 1 from jsonb_array_elements(sh -> 'rows') y where y ->> 'student' = t.student::text) loop
    perform _tr_rider_gone(o, r.student, null); ended := ended + 1;
  end loop;
  return a || jsonb_build_object('added', added, 'ended', ended);
end $$;

create or replace function tr_set_home_point(p_rider uuid, p_lat numeric, p_lng numeric, p_source text default 'Entered by a person') returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _tr_point_ok(p_lat, p_lng) then return refuse('transportation.route.manage', 'A point is a latitude from -90 to 90 and a longitude from -180 to 180, both or neither.'); end if;
  if p_lat is not null and coalesce(p_source, '') not in ('Entered by a person', 'Imported with the address', 'Made up for the demo') then
    return refuse('transportation.route.manage', 'Say where the point came from: Entered by a person or Imported with the address.'); end if;
  update tr_riders set home_lat = p_lat, home_lng = p_lng, home_source = case when p_lat is null then null else p_source end where id = p_rider returning id into id_;
  if id_ is null then return refuse('transportation.route.manage', 'No such rider.'); end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_clear_review(p_rider uuid, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_note, ''))) < 5 then return refuse('transportation.route.manage', 'Say what you checked.'); end if;
  update tr_riders set review = null, review_detail = null, review_note = trim(p_note), review_cleared_by = current_person_id(), review_cleared_at = now() where id = p_rider and review is not null returning id into id_;
  if id_ is null then return refuse('transportation.route.manage', 'Nothing is waiting on this rider.'); end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_record_eligibility(p_rider uuid, p_category text, p_distance numeric default null, p_measured_how text default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.record', 'transportation'); id_ uuid; how text := coalesce(nullif(trim(p_measured_how), ''), 'Not measured');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from tr_riders where id = p_rider) then return refuse('transportation.eligibility.record', 'No such rider.'); end if;
  if p_category in ('Special transportation in a plan', 'School of origin') then
    return refuse('transportation.eligibility.record', 'Plan-required transportation and school of origin are not recorded here yet. They come as restricted records in a later phase. Nothing about a student''s plan or housing is kept in this list.'); end if;
  if p_category is null or p_category not in ('Two or more miles', 'Hazardous area', 'District choice', 'Not eligible') then
    return refuse('transportation.eligibility.record', 'Choose a category: Two or more miles, Hazardous area, District choice or Not eligible.'); end if;
  if how not in ('Not measured', 'Measured on a map by a person', 'Driven and read from the odometer', 'From a routing engine', 'Built-in estimate') then
    return refuse('transportation.eligibility.record', 'Say how the distance was measured: on a map by a person, driven and read from the odometer, from a routing engine, or a built-in estimate.'); end if;
  if p_distance is not null and (p_distance < 0 or p_distance > 200) then return refuse('transportation.eligibility.record', 'The distance is in miles, from 0 to 200.'); end if;
  if (p_distance is null) <> (how = 'Not measured') then return refuse('transportation.eligibility.record', 'A distance comes with how it was measured, and the other way round.'); end if;
  update tr_eligibility set current = false where rider = p_rider and current;
  insert into tr_eligibility (rider, category, distance_miles, measured_how, note, recorded_by) values (p_rider, p_category, round(p_distance, 2), how, nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  return a || jsonb_build_object('id', id_, 'state', 'Pause and confirm');
end $$;

create or replace function tr_confirm_eligibility(p_rider uuid, p_basis text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.confirm', 'transportation'); e tr_eligibility;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from tr_eligibility where rider = p_rider and current;
  if not found or e.state <> 'Pause and confirm' then return refuse('transportation.eligibility.confirm', 'Nothing is waiting to be confirmed for this rider.'); end if;
  a := authorize('transportation.eligibility.confirm', 'transportation', null, array[e.recorded_by]);   -- no one confirms what they recorded
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.category = 'Two or more miles' then
    if e.distance_miles is null then return refuse('transportation.eligibility.confirm', 'Record the distance and how it was measured first.'); end if;
    if e.measured_how = 'Built-in estimate' then
      return refuse('transportation.eligibility.confirm', 'The distance on record is an estimate. An estimate is never enough to confirm. Measure it and record how.'); end if;
    if e.distance_miles < 2 then
      return refuse('transportation.eligibility.confirm', format('The record shows %s miles. This category is for two or more miles along the shortest route on public roads (Educ. Code 48.151(b)(1), as read). Choose another category or correct the measurement.', e.distance_miles)); end if;
  elsif e.category = 'Hazardous area' and length(trim(coalesce(p_basis, ''))) < 5 then
    return refuse('transportation.eligibility.confirm', 'Name the area in the board''s hazardous-area policy this rests on. The policy itself is not in the system yet.');
  end if;
  update tr_eligibility set state = 'Confirmed', confirmed_by = current_person_id(), confirmed_at = now(), basis = nullif(trim(p_basis), '') where id = e.id;
  return a || jsonb_build_object('id', e.id, 'state', 'Confirmed');
end $$;

create or replace function tr_assign_rider(p_rider uuid, p_run uuid, p_stop uuid, p_starts_on date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); r tr_riders; n tr_runs; d date := coalesce(p_starts_on, _tr_today()); id_ uuid; ev bigint;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from tr_riders where id = p_rider;
  if not found then return refuse('transportation.route.manage', 'No such rider.'); end if;
  if not r.enrolled then return refuse('transportation.route.manage', 'Student Records no longer lists this rider as enrolled.'); end if;
  select * into n from tr_runs where id = p_run and active;
  if not found then return refuse('transportation.route.manage', 'Choose a run that is in use.'); end if;
  if not exists (select 1 from tr_run_stops where run = p_run and stop = p_stop) then return refuse('transportation.route.manage', 'Choose a stop this run makes.'); end if;
  if r.campus is distinct from n.campus then
    return refuse('transportation.route.manage', format('%s serves %s. This rider is enrolled at %s.', n.name, _tr_campus_name(n.campus), coalesce(_tr_campus_name(r.campus), 'no campus on record'))); end if;
  update tr_assignments set ends_on = greatest(starts_on, d - 1), end_reason = 'Reassigned' where rider = p_rider and direction = n.direction and ends_on is null;
  insert into tr_assignments (rider, run, stop, direction, starts_on, assigned_by) values (p_rider, p_run, p_stop, n.direction, d, current_person_id()) returning id into id_;
  -- ids only: never the stop, the home or a name (design rule 6)
  ev := _publish('transportation.rider.assigned', jsonb_build_object('rider', p_rider, 'run', p_run, 'direction', n.direction, 'on', d), null);
  return a || jsonb_build_object('id', id_, 'event', ev);
end $$;

create or replace function tr_end_assignment(p_id uuid, p_on date default null, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); id_ uuid; d date := coalesce(p_on, _tr_today());
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_reason, ''))) < 3 then return refuse('transportation.route.manage', 'Say why the assignment ends.'); end if;
  update tr_assignments set ends_on = greatest(starts_on, d), end_reason = trim(p_reason) where id = p_id and ends_on is null returning id into id_;
  if id_ is null then return refuse('transportation.route.manage', 'That assignment is not open.'); end if;
  return a || jsonb_build_object('id', id_);
end $$;

-- Opens what the lists never show: the home point, the address Student Records may share, and the stops.
create or replace function tr_rider_reveal(p_rider uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.rider.reveal', 'transportation'); r tr_riders; sh jsonb; one jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_reason, ''))) < 10 then
    return refuse('transportation.rider.reveal', 'Say why you are opening this rider''s home and stop, in a few words someone could read later.'); end if;
  select * into r from tr_riders where id = p_rider;
  if not found then return refuse('transportation.rider.reveal', 'No such rider.'); end if;
  sh := student_share('transportation.riders', case when r.campus is null then '{}'::jsonb else jsonb_build_object('campus', r.campus) end);
  if (sh ->> 'allowed')::boolean then select x into one from jsonb_array_elements(sh -> 'rows') x where x ->> 'student' = r.student::text; end if;
  insert into tr_reveals (rider, person, reason) values (r.id, current_person_id(), trim(p_reason));
  return a || jsonb_build_object('id', r.id, 'name', one ->> 'name', 'address', one ->> 'address',
    'address_note', case when not (sh ->> 'allowed')::boolean then sh ->> 'reason' when one is null then 'Student Records does not list this student as enrolled.'
                         when one ->> 'address' is null then 'Student Records holds no address it may share for this student.' end,
    'pickup_adults', coalesce(one -> 'pickup_adults', '[]'),
    'home_lat', r.home_lat, 'home_lng', r.home_lng, 'home_source', r.home_source, 'review_detail', r.review_detail,
    'stops', (select coalesce(jsonb_agg(jsonb_build_object('direction', x.direction, 'run', n.name, 'stop', t.name, 'at', to_char(rs.at, 'HH24:MI')) order by x.direction desc), '[]')
                from tr_assignments x join tr_runs n on n.id = x.run join tr_stops t on t.id = x.stop left join tr_run_stops rs on rs.run = x.run and rs.stop = x.stop
               where x.rider = r.id and x.ends_on is null));
end $$;

-- ------------------------------------------------------------------ reads: one per screen
create or replace function tr_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with runs as (select r.id, (select count(*) from tr_assignments x where x.run = r.id and x.ends_on is null) riders,
                       (select v.capacity from tr_routes rt join tr_vehicles v on v.id = rt.vehicle where rt.id = r.route) seats
                  from tr_runs r where r.active),
  riders as (select r.*, exists (select 1 from tr_assignments x where x.rider = r.id and x.ends_on is null) has_run from tr_riders r where r.enrolled)
  select jsonb_build_object('allowed', true,
    'can_route', _tr_can('transportation.route.manage'), 'can_fleet', _tr_can('transportation.fleet.manage'),
    'can_drivers', _tr_can('transportation.driver.manage'), 'can_confirm', _tr_can('transportation.eligibility.confirm'),
    'sample', exists (select 1 from tr_vehicles where sample) or exists (select 1 from tr_stops where sample),
    'riders', (select count(*) from riders), 'assigned', (select count(*) from riders where has_run), 'unassigned', (select count(*) from riders where not has_run),
    'not_assessed', (select count(*) from riders r where not exists (select 1 from tr_eligibility e where e.rider = r.id and e.current)),
    'to_confirm', (select count(*) from riders r join tr_eligibility e on e.rider = r.id and e.current where e.state = 'Pause and confirm'),
    'to_review', (select count(*) from riders where review is not null),
    'vehicles', (select count(*) from tr_vehicles where status = 'In service'), 'vehicles_out', (select count(*) from tr_vehicles where status = 'Out of service'),
    'belts_unrecorded', (select count(*) from tr_vehicles where status <> 'Retired' and three_point_belts is null),
    'drivers', (select count(*) from tr_drivers where status = 'Active'),
    'routes', (select count(*) from tr_routes where active), 'routes_no_driver', (select count(*) from tr_routes where active and driver is null),
    'routes_no_vehicle', (select count(*) from tr_routes where active and vehicle is null),
    'runs', (select count(*) from runs), 'runs_over', (select count(*) from runs where seats is not null and riders > seats),
    'stops', (select count(*) from tr_stops where active),
    'capacity_rule', _tr_rule('road.door_capacity'))
   where _tr_can('transportation.view')
$$;

create or replace function tr_fleet() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_fleet', _tr_can('transportation.fleet.manage'),
    'sample', exists (select 1 from tr_vehicles where sample),
    'kinds', jsonb_build_array('School bus', 'School activity bus', 'Multifunction school activity bus', 'Motor bus', 'Passenger van', 'Passenger car', 'Other'),
    'rule', _tr_rule('bus.three_point'), 'kinds_rule', _tr_rule('vehicle.kinds'),
    'depots', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name, 'address', d.address, 'lat', d.lat, 'lng', d.lng, 'active', d.active,
                 'vehicles', (select count(*) from tr_vehicles v where v.depot = d.id and v.status <> 'Retired')) order by d.name), '[]') from tr_depots d),
    'vehicles', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'number', v.number, 'kind', v.kind, 'capacity', v.capacity, 'wheelchair_positions', v.wheelchair_positions,
                 'three_point_belts', v.three_point_belts, 'model_year', v.model_year, 'make', v.make, 'plate', v.plate, 'depot', v.depot, 'depot_name', (select name from tr_depots where id = v.depot),
                 'status', v.status, 'note', v.note, 'route', (select name from tr_routes where vehicle = v.id and active limit 1)) order by (v.status = 'Retired'), length(v.number), v.number), '[]') from tr_vehicles v))
   where _tr_can('transportation.view')
$$;

create or replace function tr_drivers() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_drivers', _tr_can('transportation.driver.manage'),
    'sample', exists (select 1 from tr_drivers where sample),
    'depots', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name) order by d.name), '[]') from tr_depots d where d.active),
    'rules', (select coalesce(jsonb_agg(_tr_rule(q.code) order by q.sort), '[]') from tr_requirements q where q.topic = 'Drivers'),
    'drivers', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'person', d.person, 'name', p.full_name, 'title', p.title, 'depot', d.depot, 'depot_name', (select name from tr_depots where id = d.depot),
                 'status', d.status, 'note', d.note, 'route', (select name from tr_routes where driver = d.id and active limit 1)) order by (d.status = 'Inactive'), p.full_name), '[]')
                  from tr_drivers d join people p on p.id = d.person),
    -- who may be named: people who work in the department and are not drivers yet
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title) order by p.full_name), '[]')
                 from people p where p.active and exists (select 1 from role_assignments ra where ra.person_id = p.id and ra.department_id = 'transportation' and assignment_active(ra))
                  and not exists (select 1 from tr_drivers d where d.person = p.id)))
   where _tr_can('transportation.view')
$$;

create or replace function tr_routes() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_route', _tr_can('transportation.route.manage'),
    'sample', exists (select 1 from tr_stops where sample),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.name), '[]') from records c where c.kind = 'location' and _tr_campus_ok(c.id)),
    'vehicles', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'label', v.number || ', ' || v.kind || ', ' || v.capacity || ' seats') order by length(v.number), v.number), '[]') from tr_vehicles v where v.status <> 'Retired'),
    'drivers', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', p.full_name) order by p.full_name), '[]') from tr_drivers d join people p on p.id = d.person where d.status = 'Active'),
    'depots', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name) order by d.name), '[]') from tr_depots d where d.active),
    'tiers', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'morning_bell', to_char(t.morning_bell, 'HH24:MI'), 'afternoon_bell', to_char(t.afternoon_bell, 'HH24:MI'),
                'campuses', t.campuses, 'campus_names', (select coalesce(jsonb_agg(_tr_campus_name(c) order by _tr_campus_name(c)), '[]') from unnest(t.campuses) c), 'note', t.note,
                'bells_from', 'Entered by Transportation. Campus bell schedules are not in the system yet.') order by t.morning_bell nulls last, t.name), '[]') from tr_tiers t),
    'stops', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'description', s.description, 'lat', s.lat, 'lng', s.lng, 'active', s.active,
                'runs', (select count(*) from tr_run_stops rs join tr_runs n on n.id = rs.run where rs.stop = s.id and n.active)) order by s.name), '[]') from tr_stops s),
    'routes', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'name', r.name, 'active', r.active, 'vehicle', r.vehicle, 'vehicle_number', v.number, 'seats', v.capacity,
                'driver', r.driver, 'driver_name', (select p.full_name from tr_drivers d join people p on p.id = d.person where d.id = r.driver), 'depot', r.depot, 'depot_name', (select name from tr_depots where id = r.depot),
                'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'name', n.name, 'direction', n.direction, 'active', n.active, 'tier', n.tier, 'tier_name', (select name from tr_tiers where id = n.tier),
                            'campus', n.campus, 'campus_name', _tr_campus_name(n.campus), 'seats', v.capacity, 'riders', k.riders, 'over', v.capacity is not null and k.riders > v.capacity,
                            'stops', (select coalesce(jsonb_agg(jsonb_build_object('stop', rs.stop, 'name', t.name, 'at', to_char(rs.at, 'HH24:MI')) order by rs.seq), '[]') from tr_run_stops rs join tr_stops t on t.id = rs.stop where rs.run = n.id))
                          order by (n.direction = 'To school') desc, n.name), '[]')
                           from tr_runs n, lateral (select count(*)::int riders from tr_assignments x where x.run = n.id and x.ends_on is null) k where n.route = r.id))
                order by r.active desc, length(r.name), r.name), '[]') from tr_routes r left join tr_vehicles v on v.id = r.vehicle))
   where _tr_can('transportation.view')
$$;

create or replace function tr_run(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_route', _tr_can('transportation.route.manage'), 'id', n.id, 'name', n.name, 'direction', n.direction, 'active', n.active,
    'route', r.name, 'route_id', r.id, 'campus', n.campus, 'campus_name', _tr_campus_name(n.campus), 'tier_name', (select name from tr_tiers where id = n.tier),
    'vehicle_number', v.number, 'seats', v.capacity, 'driver_name', (select p.full_name from tr_drivers d join people p on p.id = d.person where d.id = r.driver),
    'riders', (select count(*) from tr_assignments x where x.run = n.id and x.ends_on is null),
    'capacity_rule', _tr_rule('road.door_capacity'),
    -- how many board at each stop. Who boards where opens rider by rider, with a reason.
    'stops', (select coalesce(jsonb_agg(jsonb_build_object('stop', rs.stop, 'seq', rs.seq, 'name', t.name, 'description', t.description, 'at', to_char(rs.at, 'HH24:MI'),
                'riders', (select count(*) from tr_assignments x where x.run = n.id and x.stop = rs.stop and x.ends_on is null)) order by rs.seq), '[]')
                from tr_run_stops rs join tr_stops t on t.id = rs.stop where rs.run = n.id))
    from tr_runs n join tr_routes r on r.id = n.route left join tr_vehicles v on v.id = r.vehicle
   where n.id = p_id and _tr_can('transportation.view')
$$;

-- Names come from Student Records at this moment, through its share. The share writes its own line in that
-- stack's access log each time. Nothing here returns a home, an address, a stop or who picks up.
create or replace function tr_riders(p_campus uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare sh jsonb; names jsonb := '{}'; out_ jsonb;
begin
  if not _tr_can('transportation.view') then return null; end if;
  sh := student_share('transportation.riders', case when p_campus is null then '{}'::jsonb else jsonb_build_object('campus', p_campus) end);
  if (sh ->> 'allowed')::boolean then
    select coalesce(jsonb_object_agg(x ->> 'student', jsonb_build_object('name', x ->> 'name', 'grade', x ->> 'grade')), '{}') into names from jsonb_array_elements(sh -> 'rows') x;
  end if;
  select jsonb_build_object('allowed', true, 'share_on', (sh ->> 'allowed')::boolean, 'share_note', case when (sh ->> 'allowed')::boolean then null else sh ->> 'reason' end,
    'can_route', _tr_can('transportation.route.manage'), 'can_record', _tr_can('transportation.eligibility.record'),
    'can_confirm', _tr_can('transportation.eligibility.confirm'), 'can_reveal', _tr_can('transportation.rider.reveal'),
    'sample', exists (select 1 from tr_riders where sample),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.name), '[]') from records c where c.kind = 'location' and _tr_campus_ok(c.id)),
    'categories', jsonb_build_array('Two or more miles', 'Hazardous area', 'District choice', 'Not eligible'),
    'measures', jsonb_build_array('Measured on a map by a person', 'Driven and read from the odometer', 'From a routing engine', 'Built-in estimate'),
    'riders', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'name', names #>> array[r.student::text, 'name'], 'grade', names #>> array[r.student::text, 'grade'],
        'campus', r.campus, 'campus_name', _tr_campus_name(r.campus), 'enrolled', r.enrolled, 'has_home', r.home_lat is not null, 'review', r.review,
        'eligibility', (select jsonb_build_object('category', e.category, 'state', e.state, 'distance', e.distance_miles, 'measured_how', e.measured_how, 'note', e.note, 'basis', e.basis,
                          'cite', q.cite, 'citation', (select citation from tr_sources where id = q.source), 'asks', q.asks, 'recorded_by', _tr_person(e.recorded_by), 'recorded_at', e.recorded_at, 'confirmed_by', _tr_person(e.confirmed_by), 'confirmed_at', e.confirmed_at)
                          from tr_eligibility e left join tr_requirements q on q.code = _tr_category_code(e.category) where e.rider = r.id and e.current),
        'to_school', (select jsonb_build_object('assignment', x.id, 'run_id', n.id, 'run', n.name) from tr_assignments x join tr_runs n on n.id = x.run where x.rider = r.id and x.ends_on is null and x.direction = 'To school'),
        'from_school', (select jsonb_build_object('assignment', x.id, 'run_id', n.id, 'run', n.name) from tr_assignments x join tr_runs n on n.id = x.run where x.rider = r.id and x.ends_on is null and x.direction = 'From school'))
        order by (r.review is null), names #>> array[r.student::text, 'name'] nulls last, r.created_at), '[]')
      from tr_riders r where (p_campus is null or r.campus = p_campus)
                         and (r.enrolled or r.review is not null or exists (select 1 from tr_assignments x where x.rider = r.id and x.ends_on is null))))
    into out_;
  return out_;
end $$;

create or replace function tr_rules_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'not_read', (select count(*) from tr_sources where read_on is null),
    'topics', jsonb_build_array('Who rides and funding', 'Reports and records', 'Drivers', 'Buses and equipment', 'On the road', 'Maps and addresses'),
    'sources', (select coalesce(jsonb_agg(to_jsonb(s) order by s.sort, s.id), '[]') from tr_sources s),
    'requirements', (select coalesce(jsonb_agg(jsonb_build_object('code', r.code, 'topic', r.topic, 'cite', r.cite, 'label', r.label, 'asks', r.asks, 'confirm', r.confirm,
                       'source', r.source, 'citation', s.citation, 'kind', s.kind) order by r.sort, r.code), '[]') from tr_requirements r join tr_sources s on s.id = r.source))
   where _tr_can('transportation.view')
$$;

-- ------------------------------------------------------------------ import kinds: vehicles, stops, runs
create or replace function _tr_import_vehicle(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare dep uuid;
begin
  if _cell(r, 'depot') is not null then
    select id into dep from tr_depots where lower(name) = lower(_cell(r, 'depot'));
    if dep is null then raise exception 'There is no depot named "%". Add it on the Fleet screen first.', _cell(r, 'depot'); end if;
  end if;
  perform _ok(tr_save_vehicle((select id from tr_vehicles where lower(number) = lower(_cell(r, 'number'))),
    jsonb_strip_nulls(jsonb_build_object('number', _cell(r, 'number'), 'kind', _cell(r, 'kind'), 'capacity', _cell(r, 'capacity'), 'wheelchair_positions', _cell(r, 'wheelchair_positions'),
      'three_point_belts', _cell(r, 'three_point_belts'), 'model_year', _cell(r, 'model_year'), 'make', _cell(r, 'make'), 'plate', _cell(r, 'plate'), 'depot', dep, 'status', _cell(r, 'status'), 'note', _cell(r, 'note')))));
  return 'Vehicle ' || _cell(r, 'number');
end $$;
create or replace function _tr_import_stop(r jsonb) returns text language plpgsql security definer set search_path = public as $$
begin
  if _cell(r, 'latitude') is null or _cell(r, 'longitude') is null or _tr_num(_cell(r, 'latitude')) is null or _tr_num(_cell(r, 'longitude')) is null then
    raise exception 'A stop needs a latitude and a longitude in decimal degrees.'; end if;
  perform _ok(tr_save_stop((select id from tr_stops where lower(name) = lower(_cell(r, 'name'))), _cell(r, 'name'), _cell(r, 'description'), _tr_num(_cell(r, 'latitude')), _tr_num(_cell(r, 'longitude')), true));
  return 'Stop ' || _cell(r, 'name');
end $$;
create or replace function _tr_import_run(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare route_ uuid; camp uuid; tier_ uuid; run_ uuid; names text[]; times text[]; stops jsonb := '[]'; s uuid; i int;
begin
  select id into camp from records where kind = 'location' and lower(key) = lower(_cell(r, 'campus'));
  if camp is null then raise exception 'There is no location with the key "%".', _cell(r, 'campus'); end if;
  if _cell(r, 'tier') is not null then
    select id into tier_ from tr_tiers where lower(name) = lower(_cell(r, 'tier'));
    if tier_ is null then raise exception 'There is no tier named "%". Add it on the Stops and routes screen first.', _cell(r, 'tier'); end if;
  end if;
  names := array(select trim(x) from unnest(string_to_array(coalesce(_cell(r, 'stops'), ''), ';')) x where trim(x) <> '');
  times := array(select trim(x) from unnest(string_to_array(coalesce(_cell(r, 'times'), ''), ';')) x where trim(x) <> '');
  if coalesce(array_length(names, 1), 0) = 0 then raise exception 'Name the run''s stops in order, separated by semicolons.'; end if;
  if coalesce(array_length(times, 1), 0) not in (0, array_length(names, 1)) then raise exception 'Give one time for each stop, or none.'; end if;
  for i in 1 .. array_length(names, 1) loop
    select id into s from tr_stops where lower(name) = lower(names[i]);
    if s is null then raise exception 'There is no stop named "%". Load the stops first.', names[i]; end if;
    stops := stops || jsonb_build_object('stop', s, 'at', case when coalesce(array_length(times, 1), 0) > 0 then times[i] end);
  end loop;
  select id into route_ from tr_routes where lower(name) = lower(_cell(r, 'route'));
  if route_ is null then route_ := (_ok(tr_save_route(null, _cell(r, 'route'))) ->> 'id')::uuid; end if;
  select id into run_ from tr_runs where route = route_ and lower(name) = lower(_cell(r, 'run'));
  run_ := (_ok(tr_save_run(run_, route_, _cell(r, 'run'), _cell(r, 'direction'), tier_, camp, true)) ->> 'id')::uuid;
  perform _ok(tr_set_run_stops(run_, stops));
  return 'Run ' || _cell(r, 'run');
end $$;
revoke all on function _tr_import_vehicle(jsonb), _tr_import_stop(jsonb), _tr_import_run(jsonb) from public, anon, authenticated;

do $$
declare d text;
begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''transportation_vehicles''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'transportation_vehicles' then
      return _tr_import_vehicle(r);
    when 'transportation_stops' then
      return _tr_import_stop(r);
    when 'transportation_runs' then
      return _tr_import_run(r);
    when 'student_families' then$x$);
    if position('when ''transportation_vehicles''' in d) = 0 then raise exception '_import_row did not take the transportation kinds'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('transportation_vehicles', 'Buses and other vehicles', 'The district''s buses, activity buses, vans and cars that carry students. A row whose number is already on file replaces that vehicle''s details. Leave the seat belt column blank when the answer is not known: blank means not recorded.', 'Transportation (Specialist and above)', '[{"name": "number", "required": true, "type": "text", "help": "The district''s number for the vehicle.", "example": "14"}, {"name": "kind", "required": true, "type": "School bus | School activity bus | Multifunction school activity bus | Motor bus | Passenger van | Passenger car | Other", "help": "", "example": "School bus"}, {"name": "capacity", "required": true, "type": "number", "help": "How many passengers the maker designed it for.", "example": "71"}, {"name": "wheelchair_positions", "required": false, "type": "number", "help": "", "example": "2"}, {"name": "three_point_belts", "required": false, "type": "yes | no", "help": "Does every passenger seat and the driver''s seat have a three-point seat belt? Blank means not recorded.", "example": "yes"}, {"name": "model_year", "required": false, "type": "number", "help": "", "example": "2024"}, {"name": "make", "required": false, "type": "text", "help": "", "example": "Blue Bird"}, {"name": "plate", "required": false, "type": "text", "help": "", "example": "1234567"}, {"name": "depot", "required": false, "type": "text", "help": "The depot''s name, as it is on the Fleet screen.", "example": "North yard"}, {"name": "status", "required": false, "type": "In service | Out of service | Retired", "help": "Blank means In service.", "example": "In service"}, {"name": "note", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 82),
  ('transportation_stops', 'Bus stops', 'Bus stops with the point where the bus stops. A row whose name is already on file replaces that stop''s description and point. Never put a student''s name or a home address in a stop''s name or description.', 'Transportation (Specialist and above)', '[{"name": "name", "required": true, "type": "text", "help": "What drivers and the office call the stop.", "example": "Elm and 3rd"}, {"name": "description", "required": false, "type": "text", "help": "Where exactly, for a driver.", "example": "North-east corner, by the mailbox"}, {"name": "latitude", "required": true, "type": "number", "help": "In decimal degrees.", "example": "29.6101"}, {"name": "longitude", "required": true, "type": "number", "help": "In decimal degrees. West is negative.", "example": "-95.6102"}]'::jsonb, 83),
  ('transportation_runs', 'Runs and their stops', 'One row per run: one bus, one direction, one bell. The route is created if it is not on file. Stops are named in the order the bus makes them and must already be on file. A row whose route and run are already on file replaces that run''s stops.', 'Transportation (Specialist and above)', '[{"name": "route", "required": true, "type": "text", "help": "The route the run belongs to: a bus''s day.", "example": "Route 14"}, {"name": "run", "required": true, "type": "text", "help": "The run''s name.", "example": "Riverbend morning"}, {"name": "direction", "required": true, "type": "To school | From school", "help": "", "example": "To school"}, {"name": "campus", "required": true, "type": "location key", "help": "The campus the run serves.", "example": "RBE"}, {"name": "tier", "required": false, "type": "text", "help": "The tier''s name, as it is on the Stops and routes screen.", "example": "Tier 1"}, {"name": "stops", "required": true, "type": "text", "help": "Stop names in order, separated by semicolons.", "example": "Elm and 3rd; Oak Park gate"}, {"name": "times", "required": false, "type": "text", "help": "The time at each stop, in the same order, as 24-hour HH:MM separated by semicolons.", "example": "07:05; 07:12"}]'::jsonb, 84)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
