-- 0244 Transportation Stack, phase 7: drivers and the fleet (docs/work-orders/2026-12-12-transportation.md,
-- docs/design/transportation.md).
--
-- What holds, by construction:
--   * Whether a driver may be put on a route is read from Human Resource's records, on the day it is asked. The
--     district names in a setting which of Human Resource's credential types a driver must hold. A driver missing
--     one, or holding one that has expired, is not put on a route or on a day's coverage. One expiring within the
--     district's days, or not yet verified by Human Resource, is shown and does not hold the driver back. Nothing is
--     copied: no number, no document. Whether a background check is on file as cleared is shown, and nothing else
--     of it. With no credential named, nothing is checked, and the screens say so.
--   * A driver who is off for the day (an approved absence in Human Resource) leaves the route needing a driver;
--     one asked for and not decided shows as asked off. Why a driver is off is never shown. A Specialist puts
--     another driver on the route for that day, who passes the same check, is not off, and is not driving another
--     route that day.
--   * Each bus gets a pre-trip and a post-trip inspection on the district's own checklist, as a to-do in the App of
--     whoever drives it that day (the post-trip once the pre-trip is in). Every item is answered; a failed item says
--     what is wrong. The checklist is the district's: no rule on inspections was read in phase 1, and no screen
--     says a bus is safe.
--   * A failed item raises transportation.inspection.failed with the inspection, the bus, the kind and the counts.
--     Work Order hears it and opens a repair, high priority when an item the district marked critical failed. A
--     failed critical item takes the bus out of service; a person puts it back.
--   * Odometer and fuel readings are kept with the bus. An odometer never reads less than the last reading unless
--     office staff say why. The handbook asks for the odometer at the start and end of the year (guide.records);
--     the fleet shows the first reading since the year began and the last.
--   * Nothing here leaves the district: no reading, inspection or check is sent to any outside service.
-- Not here: parts and repairs on the bus itself (Work Order keeps those), fuel cards, a driver's hours, a driver's
-- tablet, trips (phase 8).

-- ------------------------------------------------------------------ settings
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options, min_value, max_value)
select o.id, x.k, x.v, x.b, 'Transportation', x.l, x.d, x.t, 'department:transportation', null, x.lo, x.hi
  from organizations o,
  (values
    ('transportation_driver_credentials', '[]'::jsonb,
     'A district choice. What a driver needs is on What the rules ask (Drivers); the district names the Human Resource records that show it.',
     'Credentials a driver must hold',
     'The codes of Human Resource''s credential types a driver must hold, such as the school bus driver certificate and the medical examiner''s certificate. A driver missing one, or holding one that has expired, is not put on a route or a day''s coverage. Empty: nothing is checked.',
     'list', null::numeric, null::numeric),
    ('transportation_credential_warning_days', '30'::jsonb, 'A district choice. No law sets it.', 'Days before a credential expires that it shows as expiring',
     'A driver''s credential that expires within this many days is shown as expiring. From 0 to 180.', 'number', 0, 180)
  ) x(k, v, b, l, d, t, lo, hi)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

-- ------------------------------------------------------------------ tables
create table tr_coverage (
  id uuid primary key default gen_random_uuid(), route uuid not null references tr_routes(id) on delete cascade, day date not null,
  driver uuid not null references tr_drivers(id),                  -- who drives the route that day
  regular uuid references tr_drivers(id),                          -- who it stood in for, when the coverage was set
  note text, assigned_by uuid references people(id), assigned_at timestamptz not null default now()
);
create table tr_inspection_items (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('Pre-trip', 'Post-trip')),
  label text not null check (length(trim(label)) between 3 and 200),
  critical boolean not null default false,                         -- a failure takes the bus out of service
  sort int not null default 100, active boolean not null default true,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table tr_inspections (
  id uuid primary key default gen_random_uuid(), vehicle uuid not null references tr_vehicles(id),
  kind text not null check (kind in ('Pre-trip', 'Post-trip')), day date not null,
  driver uuid references tr_drivers(id),                           -- the driver who did it; null when office staff did
  route uuid references tr_routes(id), odometer int check (odometer between 0 and 10000000),
  result text not null check (result in ('Passed', 'Failed')), note text,
  event bigint references events(id),
  submitted_by uuid references people(id), submitted_at timestamptz not null default clock_timestamp(),
  sample boolean not null default false
);
create table tr_inspection_answers (
  id uuid primary key default gen_random_uuid(), inspection uuid not null references tr_inspections(id) on delete cascade,
  item uuid references tr_inspection_items(id) on delete set null,
  label text not null, critical boolean not null,                  -- as the checklist read that day
  ok boolean not null, note text,
  check (ok or length(trim(coalesce(note, ''))) >= 3)
);
create table tr_vehicle_readings (
  id uuid primary key default gen_random_uuid(), vehicle uuid not null references tr_vehicles(id) on delete cascade,
  day date not null, at timestamptz not null default clock_timestamp(),
  odometer int check (odometer between 0 and 10000000), gallons numeric(6,1) check (gallons > 0 and gallons <= 500),
  source text not null check (source in ('Inspection', 'Entered')), inspection uuid references tr_inspections(id) on delete set null,
  correction boolean not null default false, note text,
  entered_by uuid references people(id), sample boolean not null default false,
  check (odometer is not null or gallons is not null), check (not correction or length(trim(coalesce(note, ''))) >= 5)
);
select _org_table(t) from unnest(array['tr_coverage', 'tr_inspection_items', 'tr_inspections', 'tr_inspection_answers', 'tr_vehicle_readings']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['tr_coverage', 'tr_inspection_items', 'tr_inspections', 'tr_inspection_answers', 'tr_vehicle_readings']::regclass[]) t;
create unique index tr_coverage_day on tr_coverage (route, day);
create index on tr_coverage (driver, day);
create unique index tr_inspection_items_label on tr_inspection_items (org_id, kind, lower(label));
create index on tr_inspections (vehicle, day); create index on tr_inspection_answers (inspection); create index on tr_vehicle_readings (vehicle, at);
revoke select on tr_coverage, tr_inspection_items, tr_inspections, tr_inspection_answers, tr_vehicle_readings from authenticated;

-- ------------------------------------------------------------------ helpers
-- Who drives a route on a day: the day's coverage, else the route's driver.
create or replace function _tr_driver_of(p_route uuid, p_day date) returns uuid language sql stable security definer set search_path = public as $$
  select coalesce((select c.driver from tr_coverage c where c.route = p_route and c.day = p_day), (select r.driver from tr_routes r where r.id = p_route))
$$;

-- A new district's settings are copied from the demo's (0014). The demo names its own made-up credential codes, which a
-- new district's Human Resource does not have: copied, they would hold every driver back. The setting arrives empty.
create or replace function _settings_no_demo_credentials() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.key = 'transportation_driver_credentials' and coalesce(current_setting('k12.cloning', true), '') <> 'on' then
    new.value := '[]'::jsonb;
  end if;
  return new;
end $$;
revoke all on function _settings_no_demo_credentials() from public, anon, authenticated;
drop trigger if exists settings_no_demo_credentials on settings;
create trigger settings_no_demo_credentials before insert on settings
  for each row execute function _settings_no_demo_credentials();

-- Whether a person is off on a day, from Human Resource's absences: Absent (approved), Asked off (requested), or null.
-- Never the leave type.
create or replace function _tr_absence(p_person uuid, p_day date) returns text language sql stable security definer set search_path = public as $$
  select case when bool_or(a.status = 'Approved') then 'Absent' when bool_or(a.status = 'Requested') then 'Asked off' end
    from absences a where a.person = p_person and p_day between a.starts and a.ends and a.status in ('Approved', 'Requested')
$$;

-- The check of one driver on one day, from Human Resource's records. Names, states and expiry dates; never a number.
create or replace function _tr_driver_check(p_driver uuid, p_on date) returns jsonb language sql stable security definer set search_path = public as $$
  with d as (select dr.id, dr.person, dr.status, p.full_name from tr_drivers dr join people p on p.id = dr.person where dr.id = p_driver),
  req as (select t, ord from jsonb_array_elements_text(coalesce(_setting('transportation_driver_credentials'), '[]'::jsonb)) with ordinality q(t, ord)),
  w as (select coalesce((_setting('transportation_credential_warning_days') #>> '{}')::int, 30) days),
  items as (
    select q.t, q.ord, ct.name, c.expires,
           case when ct.id is null then 'Not in Human Resource''s list'
                when c.id is null then 'Missing'
                when c.expires is not null and c.expires < p_on then 'Expired'
                when c.expires is not null and c.expires <= p_on + w.days then 'Expiring'
                when c.verified_at is null then 'Not verified'
                else 'Valid' end state
      from req q cross join w left join credential_types ct on ct.id = q.t
      left join lateral (select e.id, e.expires, e.verified_at from employee_credentials e, d
                          where e.person = d.person and e.credential_type = q.t
                          order by e.expires desc nulls first, e.verified_at desc nulls last limit 1) c on true)
  select jsonb_build_object('allowed', true, 'driver', d.id, 'name', d.full_name, 'day', p_on, 'inactive', d.status <> 'Active',
    'none_required', not exists (select 1 from req),
    'items', (select coalesce(jsonb_agg(jsonb_build_object('type', i.t, 'name', coalesce(i.name, i.t), 'state', i.state, 'expires', i.expires) order by i.ord), '[]') from items i),
    'ready', d.status = 'Active' and not exists (select 1 from items i where i.state in ('Missing', 'Expired', 'Not in Human Resource''s list')),
    'cleared', coalesce((select b.result = 'Cleared' from background_checks b where b.person = d.person order by b.checked_on desc limit 1), false),
    'absence', _tr_absence(d.person, p_on))
    from d
$$;

-- What holds a driver back, in a few words: "Medical examiner's certificate expired; no CPR card on file".
create or replace function _tr_check_why(c jsonb) returns text language sql immutable set search_path = public as $$
  select concat_ws('; ', case when (c ->> 'inactive')::boolean then 'the driver is inactive' end,
    (select string_agg(case i ->> 'state' when 'Missing' then 'no ' || (i ->> 'name') || ' on file'
                                          when 'Expired' then (i ->> 'name') || ' expired'
                                          else (i ->> 'name') || ' is not in Human Resource''s list of credentials' end, '; ')
       from jsonb_array_elements(c -> 'items') i where i ->> 'state' in ('Missing', 'Expired', 'Not in Human Resource''s list')))
$$;

-- The odometer as last read: the latest reading by time, so a corrected odometer is the one compared against.
create or replace function _tr_last_odometer(p_vehicle uuid) returns int language sql stable security definer set search_path = public as $$
  select r.odometer from tr_vehicle_readings r where r.vehicle = p_vehicle and r.odometer is not null order by r.at desc limit 1
$$;

-- The day the school year began, for the odometer at the start of the year (the district's fiscal year).
create or replace function _tr_year_start(p_day date) returns date language sql stable security definer set search_path = public as $$
  select make_date(extract(year from p_day)::int - case when extract(month from p_day) >= m then 0 else 1 end, m, 1)
    from (select coalesce(setting_num('fiscal_year_start_month')::int, 7) m) s
$$;

-- The signed-in person's driver row, when active.
create or replace function _tr_me_driver() returns uuid language sql stable security definer set search_path = public as $$
  select d.id from tr_drivers d where d.person = current_person_id() and d.status = 'Active'
$$;

-- ------------------------------------------------------------------ the driver check, read
create or replace function tr_driver_check(p_driver uuid, p_on date default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c jsonb;
begin
  if not (_tr_can('transportation.view') or coalesce(p_driver = _tr_me_driver(), false)) then
    return jsonb_build_object('allowed', false, 'reason', 'A driver''s check is for Transportation office staff and the driver.'); end if;
  c := _tr_driver_check(p_driver, coalesce(p_on, _tr_today()));
  if c is null then return jsonb_build_object('allowed', false, 'reason', 'No such driver.'); end if;
  return c;
end $$;

-- ------------------------------------------------------------------ a route's driver is checked when named
create or replace function tr_save_route(p_id uuid, p_name text, p_vehicle uuid default null, p_driver uuid default null, p_depot uuid default null, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); id_ uuid; other text; chk jsonb; oday date;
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
    -- Phase 7: a driver newly named on a route passes the check on Human Resource's records.
    if p_id is null or p_driver is distinct from (select driver from tr_routes where id = p_id) then
      chk := _tr_driver_check(p_driver, _tr_today());
      if not (chk ->> 'ready')::boolean then
        return refuse('transportation.route.manage', format('%s is not put on a route: %s. Human Resource keeps these records.', chk ->> 'name', _tr_check_why(chk))); end if;
      -- Nor one who covers another route on a day ahead, unless this route has its own cover that day: two routes at once.
      select rt.name, c.day into other, oday from tr_coverage c join tr_routes rt on rt.id = c.route
       where c.driver = p_driver and c.day >= _tr_today() and c.route is distinct from p_id
         and not exists (select 1 from tr_coverage c2 where c2.route = p_id and c2.day = c.day)
       order by c.day limit 1;
      if other is not null then
        return refuse('transportation.route.manage', format('%s covers %s on %s. Take that cover off first, or choose someone else.',
          chk ->> 'name', other, to_char(oday, 'FMMon FMDD'))); end if;
    end if;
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

-- ------------------------------------------------------------------ coverage
create or replace function tr_coverage(p_day date default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare d date := coalesce(p_day, _tr_today());
begin
  if not _tr_can('transportation.view') then return jsonb_build_object('allowed', false, 'reason', 'Coverage is for Transportation office staff.'); end if;
  return jsonb_build_object('allowed', true, 'day', d, 'school_day', is_school_day(d, null), 'can_cover', _tr_can('transportation.route.manage'),
    'routes', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'name', q.name, 'driver', q.driver, 'driver_name', q.driver_name,
                  -- A cover is read again each time: its driver may since be off, or no longer ready.
                  'state', case when q.cov is not null then case when q.cchk ->> 'absence' = 'Absent' then 'Cover is off'
                                                                 when not (q.cchk ->> 'ready')::boolean then 'Cover not ready' else 'Covered' end
                                when q.driver is null then 'No driver' when q.chk ->> 'absence' = 'Absent' then 'Absent'
                                when not (q.chk ->> 'ready')::boolean then 'Not ready' when q.chk ->> 'absence' = 'Asked off' then 'Asked off' else 'Driving' end,
                  'why', case when q.cov is not null then case when (q.cchk ->> 'ready')::boolean then null else _tr_check_why(q.cchk) end
                              when q.driver is not null and not (q.chk ->> 'ready')::boolean then _tr_check_why(q.chk) end,
                  'covering', q.cov, 'covering_name', q.cov_name, 'note', q.note) order by q.name), '[]')
                 from (select r.id, r.name, r.driver, p.full_name driver_name, case when r.driver is not null then _tr_driver_check(r.driver, d) end chk,
                              c.driver cov, case when c.driver is not null then _tr_driver_check(c.driver, d) end cchk, (select pp.full_name from tr_drivers x join people pp on pp.id = x.person where x.id = c.driver) cov_name, c.note
                         from tr_routes r left join tr_drivers dr on dr.id = r.driver left join people p on p.id = dr.person
                         left join tr_coverage c on c.route = r.id and c.day = d
                        where r.active) q),
    'drivers', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'name', q.full_name, 'ready', (q.chk ->> 'ready')::boolean, 'absence', q.chk ->> 'absence',
                  'route', q.route, 'covering', q.covering) order by q.full_name), '[]')
                  from (select dr.id, p.full_name, _tr_driver_check(dr.id, d) chk,
                               (select r.name from tr_routes r where r.driver = dr.id and r.active limit 1) route,
                               (select r.name from tr_coverage c join tr_routes r on r.id = c.route where c.driver = dr.id and c.day = d limit 1) covering
                          from tr_drivers dr join people p on p.id = dr.person where dr.status = 'Active') q));
end $$;

create or replace function tr_cover_route(p_route uuid, p_day date, p_driver uuid, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); r tr_routes; chk jsonb; own text; busy text; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from tr_routes where id = p_route and active;
  if r.id is null then return refuse('transportation.route.manage', 'No such route in use.'); end if;
  if p_day is null or p_day < _tr_today() then return refuse('transportation.route.manage', 'Coverage is for today or a day ahead.'); end if;
  if p_driver is null then
    -- The route's own driver may be covering another route that day; taking this cover off would put them on two.
    if r.driver is not null then
      select rt.name into busy from tr_coverage c join tr_routes rt on rt.id = c.route where c.driver = r.driver and c.day = p_day and c.route <> p_route limit 1;
      if busy is not null then
        return refuse('transportation.route.manage', format('%s covers %s that day, so %s keeps its cover. Take that cover off first.',
          (select p.full_name from tr_drivers x join people p on p.id = x.person where x.id = r.driver), busy, r.name)); end if;
    end if;
    delete from tr_coverage where route = p_route and day = p_day;
    return a;
  end if;
  if not exists (select 1 from tr_drivers where id = p_driver and status = 'Active') then return refuse('transportation.route.manage', 'Choose an active driver.'); end if;
  if p_driver = r.driver then return refuse('transportation.route.manage', 'That is the route''s own driver. Choose someone else to cover it.'); end if;
  chk := _tr_driver_check(p_driver, p_day);
  if chk ->> 'absence' = 'Absent' then return refuse('transportation.route.manage', format('%s is off that day.', chk ->> 'name')); end if;
  if not (chk ->> 'ready')::boolean then
    return refuse('transportation.route.manage', format('%s does not cover a route: %s. Human Resource keeps these records.', chk ->> 'name', _tr_check_why(chk))); end if;
  select rt.name into busy from tr_coverage c join tr_routes rt on rt.id = c.route where c.driver = p_driver and c.day = p_day and c.route <> p_route limit 1;
  if busy is not null then return refuse('transportation.route.manage', format('%s already covers %s that day.', chk ->> 'name', busy)); end if;
  select rt.name into own from tr_routes rt where rt.driver = p_driver and rt.active and rt.id <> p_route
     and not exists (select 1 from tr_coverage c where c.route = rt.id and c.day = p_day) limit 1;
  if own is not null then
    return refuse('transportation.route.manage', format('%s drives %s that day. Cover %s first, or choose someone else.', chk ->> 'name', own, own)); end if;
  insert into tr_coverage (route, day, driver, regular, note, assigned_by) values (p_route, p_day, p_driver, r.driver, nullif(trim(p_note), ''), current_person_id())
    on conflict (route, day) do update set driver = excluded.driver, regular = excluded.regular, note = excluded.note, assigned_by = excluded.assigned_by, assigned_at = now()
    returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

-- ------------------------------------------------------------------ the checklist
create or replace function tr_save_inspection_item(p_id uuid, p_kind text, p_label text, p_critical boolean default false, p_sort int default null, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.fleet.manage', 'transportation'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind is null or p_kind not in ('Pre-trip', 'Post-trip') then return refuse('transportation.fleet.manage', 'An inspection is a Pre-trip or a Post-trip.'); end if;
  if length(trim(coalesce(p_label, ''))) not between 3 and 200 then return refuse('transportation.fleet.manage', 'Say what is checked, in 3 to 200 characters.'); end if;
  if exists (select 1 from tr_inspection_items where kind = p_kind and lower(label) = lower(trim(p_label)) and id is distinct from p_id) then
    return refuse('transportation.fleet.manage', 'That item is already on the checklist.'); end if;
  if p_id is null then
    insert into tr_inspection_items (kind, label, critical, sort, active, created_by)
      values (p_kind, trim(p_label), coalesce(p_critical, false), coalesce(p_sort, 100), coalesce(p_active, true), current_person_id()) returning id into id_;
  else
    update tr_inspection_items set kind = p_kind, label = trim(p_label), critical = coalesce(p_critical, false), sort = coalesce(p_sort, sort), active = coalesce(p_active, true)
     where id = p_id returning id into id_;
    if id_ is null then return refuse('transportation.fleet.manage', 'No such item.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

-- ------------------------------------------------------------------ the driver's day: My bus, and the App's to-do
-- The buses the signed-in driver drives on a day, through the routes they drive that day.
create or replace function _tr_my_buses(p_day date) returns table (route uuid, route_name text, covering boolean, vehicle uuid, number text, status text)
language sql stable security definer set search_path = public as $$
  select r.id, r.name, r.driver is distinct from _tr_me_driver(), v.id, v.number, v.status
    from tr_routes r join tr_vehicles v on v.id = r.vehicle
   where r.active and _tr_me_driver() is not null and _tr_driver_of(r.id, p_day) = _tr_me_driver()
$$;

create or replace function transportation_inspection_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  with t as (select _tr_today() d),
  b as (select m.*, t.d from t, _tr_my_buses(t.d) m
         where is_school_day(t.d, null) and coalesce(_tr_absence(current_person_id(), t.d), '') <> 'Absent' and m.status <> 'Retired')
  select 'tr-inspection:' || b.vehicle || ':' || b.d || ':' || k.kind, k.kind || ' inspection: bus ' || b.number,
         b.route_name || case when b.covering then ', covering' else '' end, b.d, '#/transportation/my-bus'
    from b cross join (values ('Pre-trip', 1), ('Post-trip', 2)) k(kind, ord)
   where exists (select 1 from tr_inspection_items i where i.kind = k.kind and i.active)
     and not exists (select 1 from tr_inspections i where i.vehicle = b.vehicle and i.day = b.d and i.kind = k.kind)
     and (k.kind = 'Pre-trip' or exists (select 1 from tr_inspections i where i.vehicle = b.vehicle and i.day = b.d and i.kind = 'Pre-trip'))
   order by b.number, k.ord
$$;
revoke all on function transportation_inspection_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'transportation.inspections', 'transportation', 'transportation_inspection_todo(jsonb)', 'Bus inspections waiting on you');

create or replace function tr_my_bus() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := _tr_me_driver(); d date := _tr_today();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'My bus is for a driver named in Transportation.'); end if;
  return jsonb_build_object('allowed', true, 'day', d, 'school_day', is_school_day(d, null), 'check', _tr_driver_check(me, d),
    'buses', (select coalesce(jsonb_agg(jsonb_build_object('route', b.route, 'route_name', b.route_name, 'covering', b.covering, 'vehicle', b.vehicle, 'number', b.number, 'status', b.status,
                 'odometer', _tr_last_odometer(b.vehicle),
                 'done', (select coalesce(jsonb_object_agg(i.kind, i.result), '{}') from (select distinct on (kind) kind, result from tr_inspections
                            where vehicle = b.vehicle and day = d order by kind, submitted_at desc) i)) order by b.number), '[]') from _tr_my_buses(d) b),
    'checklist', jsonb_build_object(
      'Pre-trip', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'label', i.label, 'critical', i.critical) order by i.sort, i.label), '[]') from tr_inspection_items i where i.kind = 'Pre-trip' and i.active),
      'Post-trip', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'label', i.label, 'critical', i.critical) order by i.sort, i.label), '[]') from tr_inspection_items i where i.kind = 'Post-trip' and i.active)));
end $$;

-- ------------------------------------------------------------------ an inspection
create or replace function tr_submit_inspection(p_vehicle uuid, p_kind text, p_answers jsonb, p_odometer int default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); drv uuid := _tr_me_driver(); d date := _tr_today(); office boolean := _tr_can('transportation.fleet.manage');
  v tr_vehicles; rt uuid; ins uuid; nfail int; crit boolean; last_ int; ev bigint; out_ boolean := false; act text := 'transportation.inspection.submit';
begin
  select * into v from tr_vehicles where id = p_vehicle;
  if v.id is null then return refuse(act, 'No such vehicle.'); end if;
  select b.route into rt from _tr_my_buses(d) b where b.vehicle = p_vehicle limit 1;
  if rt is null and not office then return refuse(act, 'Only the driver of this bus today, or Transportation office staff, record its inspection.'); end if;
  if p_kind is null or p_kind not in ('Pre-trip', 'Post-trip') then return refuse(act, 'An inspection is a Pre-trip or a Post-trip.'); end if;
  -- The driver records one of each a day for the bus, so a second tap on a slow phone records nothing twice and opens no
  -- second repair. Office staff may record another, after a repair. A post-trip follows the day's pre-trip.
  if not office and exists (select 1 from tr_inspections where vehicle = p_vehicle and day = d and kind = p_kind) then
    return refuse(act, format('The %s inspection of bus %s is already recorded today. Transportation office staff record another after a repair.', lower(p_kind), v.number)); end if;
  if p_kind = 'Post-trip' and not exists (select 1 from tr_inspections where vehicle = p_vehicle and day = d and kind = 'Pre-trip') then
    return refuse(act, format('Record the pre-trip inspection of bus %s first. The post-trip follows it.', v.number)); end if;
  if not exists (select 1 from tr_inspection_items where kind = p_kind and active) then
    return refuse(act, format('There is no %s checklist yet. Transportation office staff add its items on Fleet.', lower(p_kind))); end if;
  if jsonb_typeof(p_answers) is distinct from 'array' then return refuse(act, 'Answer every item on the checklist.'); end if;
  if exists (select 1 from jsonb_array_elements(p_answers) x where not exists (select 1 from tr_inspection_items i where i.id::text = x ->> 'item' and i.kind = p_kind and i.active)) then
    return refuse(act, 'An answer is for an item that is not on this checklist.'); end if;
  if exists (select 1 from tr_inspection_items i where i.kind = p_kind and i.active and (select count(*) from jsonb_array_elements(p_answers) x where x ->> 'item' = i.id::text) <> 1) then
    return refuse(act, 'Answer every item on the checklist, once.'); end if;
  if exists (select 1 from jsonb_array_elements(p_answers) x where _tr_bool(x ->> 'ok') is null) then return refuse(act, 'Each item passed or failed.'); end if;
  if exists (select 1 from jsonb_array_elements(p_answers) x where not _tr_bool(x ->> 'ok') and length(trim(coalesce(x ->> 'note', ''))) < 3) then
    return refuse(act, 'Say what is wrong with each item that failed.'); end if;
  if p_odometer is not null then
    if p_odometer not between 0 and 10000000 then return refuse(act, 'The odometer is a whole number of miles.'); end if;
    last_ := _tr_last_odometer(p_vehicle);
    if p_odometer < last_ then
      return refuse(act, format('The odometer reads less than the last reading, %s. Check the number; Transportation office staff correct a reading.', last_)); end if;
  end if;
  select count(*) filter (where not _tr_bool(x ->> 'ok')), coalesce(bool_or(i.critical and not _tr_bool(x ->> 'ok')), false) into nfail, crit
    from jsonb_array_elements(p_answers) x join tr_inspection_items i on i.id::text = x ->> 'item';
  insert into tr_inspections (vehicle, kind, day, driver, route, odometer, result, note, submitted_by)
    values (p_vehicle, p_kind, d, case when rt is not null then drv end, rt, p_odometer, case when nfail > 0 then 'Failed' else 'Passed' end, nullif(trim(p_note), ''), me)
    returning id into ins;
  insert into tr_inspection_answers (inspection, item, label, critical, ok, note)
    select ins, i.id, i.label, i.critical, _tr_bool(x ->> 'ok'), nullif(trim(x ->> 'note'), '')
      from jsonb_array_elements(p_answers) x join tr_inspection_items i on i.id::text = x ->> 'item';
  if p_odometer is not null then
    insert into tr_vehicle_readings (vehicle, day, odometer, source, inspection, entered_by) values (p_vehicle, d, p_odometer, 'Inspection', ins, me);
  end if;
  if nfail > 0 then
    if crit and v.status = 'In service' then update tr_vehicles set status = 'Out of service' where id = p_vehicle; out_ := true; end if;
    ev := _publish('transportation.inspection.failed', jsonb_build_object('inspection', ins, 'vehicle', p_vehicle, 'kind', p_kind, 'failed', nfail, 'critical', crit), null);
    update tr_inspections set event = ev where id = ins;
  end if;
  perform write_audit(act, 'Allowed', ins::text);
  return jsonb_build_object('allowed', true, 'id', ins, 'result', case when nfail > 0 then 'Failed' else 'Passed' end, 'failed', nfail, 'out_of_service', out_);
end $$;

-- Work Order hears a failed inspection and opens the repair. The driver's words say what is wrong.
create or replace function facilities_on_inspection_failed(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; i tr_inspections; num text; what text;
begin
  select * into e from events where id = p_event;
  select * into i from tr_inspections where id = (e.payload ->> 'inspection')::uuid;
  if i.id is null then raise exception 'No such inspection'; end if;
  select number into num from tr_vehicles where id = i.vehicle;
  select string_agg(a.label || ': ' || a.note, '; ' order by a.critical desc, a.label) into what from tr_inspection_answers a where a.inspection = i.id and not a.ok;
  perform _open_work_order(format('Bus %s: %s inspection failed', num, lower(i.kind)),
    format('Failed on the %s inspection of %s: %s.', lower(i.kind), to_char(i.day, 'FMMonth FMDD'), what),
    null, null, case when (e.payload ->> 'critical')::boolean then 'High' else 'Medium' end, 'Transportation', 'Inspection', null,
    'Inspection follow-up', null, null, 'tr-inspection:' || i.id, null, p_event, null);
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('facilities', 'transportation.inspection.failed', 'Open a repair for the bus', 'facilities_on_inspection_failed')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- ------------------------------------------------------------------ readings
create or replace function tr_record_reading(p_vehicle uuid, p_odometer int default null, p_gallons numeric default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare office boolean := _tr_can('transportation.fleet.manage'); act text := 'transportation.reading.record'; last_ int; corr boolean := false; id_ uuid;
begin
  if not exists (select 1 from tr_vehicles where id = p_vehicle) then return refuse(act, 'No such vehicle.'); end if;
  if not office and not exists (select 1 from _tr_my_buses(_tr_today()) b where b.vehicle = p_vehicle) then
    return refuse(act, 'Only the driver of this bus today, or Transportation office staff, record its readings.'); end if;
  if p_odometer is null and p_gallons is null then return refuse(act, 'Enter the odometer, the fuel, or both.'); end if;
  if p_gallons is not null and (p_gallons <= 0 or p_gallons > 500) then return refuse(act, 'Fuel is gallons put in, more than 0 and at most 500.'); end if;
  if p_odometer is not null then
    if p_odometer not between 0 and 10000000 then return refuse(act, 'The odometer is a whole number of miles.'); end if;
    last_ := _tr_last_odometer(p_vehicle);
    if p_odometer < last_ then
      if not office then return refuse(act, format('The odometer reads less than the last reading, %s. Check the number; Transportation office staff correct a reading.', last_)); end if;
      if length(trim(coalesce(p_note, ''))) < 5 then
        return refuse(act, format('That is less than the last reading, %s. Say why in a few words, such as that the odometer was replaced.', last_)); end if;
      corr := true;
    end if;
  end if;
  insert into tr_vehicle_readings (vehicle, day, odometer, gallons, source, correction, note, entered_by)
    values (p_vehicle, _tr_today(), p_odometer, p_gallons, 'Entered', corr, nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  perform write_audit(act, 'Allowed', id_::text);
  return jsonb_build_object('allowed', true, 'id', id_, 'correction', corr);
end $$;

-- ------------------------------------------------------------------ the screens' reads, with phase 7 added
create or replace function tr_fleet() returns jsonb language sql stable security definer set search_path = public as $$
  with t as (select _tr_today() d, _tr_year_start(_tr_today()) y)
  select jsonb_build_object('allowed', true, 'can_fleet', _tr_can('transportation.fleet.manage'),
    'sample', exists (select 1 from tr_vehicles where sample),
    'kinds', jsonb_build_array('School bus', 'School activity bus', 'Multifunction school activity bus', 'Motor bus', 'Passenger van', 'Passenger car', 'Other'),
    'rule', _tr_rule('bus.three_point'), 'kinds_rule', _tr_rule('vehicle.kinds'), 'records_rule', _tr_rule('guide.records'),
    'day', t.d, 'year_from', t.y,
    'depots', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name, 'address', d.address, 'lat', d.lat, 'lng', d.lng, 'active', d.active,
                 'vehicles', (select count(*) from tr_vehicles v where v.depot = d.id and v.status <> 'Retired')) order by d.name), '[]') from tr_depots d),
    'vehicles', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'number', v.number, 'kind', v.kind, 'capacity', v.capacity, 'wheelchair_positions', v.wheelchair_positions,
                 'three_point_belts', v.three_point_belts, 'model_year', v.model_year, 'make', v.make, 'plate', v.plate, 'depot', v.depot, 'depot_name', (select name from tr_depots where id = v.depot),
                 'status', v.status, 'note', v.note, 'route', (select name from tr_routes where vehicle = v.id and active limit 1),
                 'odometer', _tr_last_odometer(v.id),
                 'odometer_on', (select r.day from tr_vehicle_readings r where r.vehicle = v.id and r.odometer is not null order by r.at desc limit 1),
                 'year_start_odometer', (select r.odometer from tr_vehicle_readings r where r.vehicle = v.id and r.odometer is not null and r.day >= t.y order by r.at limit 1),
                 'gallons_this_year', (select coalesce(sum(r.gallons), 0) from tr_vehicle_readings r where r.vehicle = v.id and r.day >= t.y),
                 'today', (select coalesce(jsonb_object_agg(i.kind, i.result), '{}') from (select distinct on (kind) kind, result from tr_inspections
                             where vehicle = v.id and day = t.d order by kind, submitted_at desc) i))
                 order by (v.status = 'Retired'), length(v.number), v.number), '[]') from tr_vehicles v),
    'checklist', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'kind', i.kind, 'label', i.label, 'critical', i.critical, 'sort', i.sort, 'active', i.active)
                   order by i.kind desc, not i.active, i.sort, i.label), '[]') from tr_inspection_items i),
    'failed', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'vehicle', i.vehicle, 'number', v.number, 'kind', i.kind, 'day', i.day,
                 'items', (select string_agg(a.label || ': ' || a.note, '; ' order by a.critical desc, a.label) from tr_inspection_answers a where a.inspection = i.id and not a.ok),
                 'critical', exists (select 1 from tr_inspection_answers a where a.inspection = i.id and not a.ok and a.critical),
                 'by', _tr_person(i.submitted_by),
                 'work_order', w.id, 'work_order_status', w.status) order by i.day desc, i.submitted_at desc), '[]')
                 from tr_inspections i join tr_vehicles v on v.id = i.vehicle
                 left join lateral (select w.id, w.status from work_orders w where w.client_ref = 'tr-inspection:' || i.id limit 1) w on true
                where i.result = 'Failed' and i.day > t.d - 30))
    from t
   where _tr_can('transportation.view')
$$;

create or replace function tr_drivers() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_drivers', _tr_can('transportation.driver.manage'), 'can_cover', _tr_can('transportation.route.manage'),
    'sample', exists (select 1 from tr_drivers where sample),
    'required', (select coalesce(jsonb_agg(jsonb_build_object('type', q.t, 'name', coalesce(ct.name, q.t)) order by q.ord), '[]')
                   from jsonb_array_elements_text(coalesce(_setting('transportation_driver_credentials'), '[]'::jsonb)) with ordinality q(t, ord)
                   left join credential_types ct on ct.id = q.t),
    'depots', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name) order by d.name), '[]') from tr_depots d where d.active),
    'rules', (select coalesce(jsonb_agg(_tr_rule(q.code) order by q.sort), '[]') from tr_requirements q where q.topic = 'Drivers'),
    'drivers', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'person', d.person, 'name', p.full_name, 'title', p.title, 'depot', d.depot, 'depot_name', (select name from tr_depots where id = d.depot),
                 'status', d.status, 'note', d.note, 'route', (select name from tr_routes where driver = d.id and active limit 1),
                 'check', _tr_driver_check(d.id, _tr_today()) - 'allowed') order by (d.status = 'Inactive'), p.full_name), '[]')
                  from tr_drivers d join people p on p.id = d.person),
    -- who may be named: people who work in the department and are not drivers yet
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title) order by p.full_name), '[]')
                 from people p where p.active and exists (select 1 from role_assignments ra where ra.person_id = p.id and ra.department_id = 'transportation' and assignment_active(ra))
                  and not exists (select 1 from tr_drivers d where d.person = p.id)))
   where _tr_can('transportation.view')
$$;

create or replace function tr_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with runs as (select r.id, (select count(*) from tr_assignments x where x.run = r.id and x.ends_on is null) riders,
                       (select v.capacity from tr_routes rt join tr_vehicles v on v.id = rt.vehicle where rt.id = r.route) seats
                  from tr_runs r where r.active),
  riders as (select r.*, exists (select 1 from tr_assignments x where x.rider = r.id and x.ends_on is null) has_run from tr_riders r where r.enrolled),
  drv as (select d.id, _tr_driver_check(d.id, _tr_today()) c from tr_drivers d where d.status = 'Active')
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
    -- phase 7
    'drivers_not_ready', (select count(*) from drv where not (c ->> 'ready')::boolean),
    -- A route to cover: its driver is off or not ready and nobody covers it, or its cover's driver is off or not ready.
    'routes_to_cover', (select count(*) from tr_routes r join drv on drv.id = r.driver
                          left join tr_coverage c on c.route = r.id and c.day = _tr_today()
                          left join drv cd on cd.id = c.driver
                         where r.active and case when c.id is null then drv.c ->> 'absence' = 'Absent' or not (drv.c ->> 'ready')::boolean
                                                 else coalesce(cd.c ->> 'absence' = 'Absent' or not (cd.c ->> 'ready')::boolean, true) end),
    'inspections_failed_today', (select count(*) from tr_inspections where day = _tr_today() and result = 'Failed'),
    'capacity_rule', _tr_rule('road.door_capacity'))
   where _tr_can('transportation.view')
$$;

revoke all on function _tr_driver_of(uuid, date), _tr_absence(uuid, date), _tr_driver_check(uuid, date), _tr_check_why(jsonb), _tr_last_odometer(uuid),
  _tr_year_start(date), _tr_me_driver(), _tr_my_buses(date), facilities_on_inspection_failed(bigint) from public, anon, authenticated;

select _hand_functions_to_app();
