-- Transportation Stack, phase 8: field and activity trips.
--
-- Any staff member asks for a bus for a field trip or an extracurricular activity, on the Trips screen or by telling the
-- assistant "I need a bus for a field trip" (the process transportation.trip). Transportation puts buses and drivers on
-- the trip. Its check card reads what Education Code 34.003 and the day's records allow, read in full at the source on
-- Dec 16, 2026:
--   * 34.003(b): for a school activity, 15 or more students ride in one vehicle only if it is a school bus or a motor
--     bus; a passenger car or van carries fewer than 15. A car or van with 15 or more students stops the trip. An
--     activity bus, a multifunction activity bus or "Other" with 15 or more is a look: a person confirms it counts.
--   * 34.003(c): a car or van carries no more than it was designed for, each passenger in a seat belt.
--   * the day's records: a bus out of service, more people than seats, fewer wheelchair spots than the trip needs, a bus
--     or driver already on another trip at the same time, a driver who is off that day or not ready (Human Resource's
--     records, phase 7). A route of the same bus or driver near a bell that day is a look, not a stop.
-- The requester's supervisor approves the trip, or the principal of the campus it leaves from, or a chief or the
-- superintendent (transportation.trip.approve). No one approves their own, and nothing that stops the trip is approved. A denial and a cancel say why.
--
-- The cost is an estimate from two dated rates a Transportation manager confirmed (per mile and per driver hour), kept
-- with the trip and apart from home-to-school transportation, as 34.010(b) has the cost of other uses identified in
-- PEIMS. Nothing is set aside in the budget: Finance's ledger reads an encumbrance as a purchase order (year-end carry,
-- 0114; the explain screen, 0121), so the trip raises events instead, with ids and amounts and never a name:
-- transportation.trip.approved, .cancelled (once approved) and .completed (actual miles, driver hours, cost, each
-- driver's id and hours). Nothing listens yet. Whether an approved trip should set its estimate aside in the campus
-- budget is the district's decision to make before Finance hears it.
--
-- Not here: use of buses by organizations outside the district (34.010(a), a board contract), paying drivers for trip
-- hours (Payroll will hear .completed), a parent's permission slip.

-- ------------------------------------------------------------------ the rule, read in full
update tr_requirements set label = 'Other uses of buses, and their cost',
  asks = 'A board, or a county board running a countywide system, may contract with organizations outside the schools for the use of school buses, and may maintain and operate the buses under the contract. The commissioner sees that the cost of using school buses for anything other than taking students to and from school, such as an extracurricular activity, a field trip or carrying members of an organization outside the schools, is identified in the Public Education Information Management System (PEIMS).',
  confirm = null
 where code = 'use.other';

-- ------------------------------------------------------------------ who may do what
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('transportation.trip.schedule', 'Specialist', null::int, 'Transportation Specialist and above put buses and drivers on trips and record how a trip went'),
  ('transportation.trip.rates',    'Manager', null, 'Transportation Manager and above confirm what a trip costs per mile and per driver hour'),
  ('transportation.trip.approve',  null, 4, 'Chiefs and the superintendent approve any trip. A requester''s supervisor approves theirs without this rule. No one approves their own')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'transportation' where action like 'transportation.trip.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'transportation');

-- ------------------------------------------------------------------ settings
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options, min_value, max_value)
select o.id, 'transportation_trip_route_window_minutes', '90'::jsonb, 'A district choice. No law sets it.', 'Transportation',
       'Minutes a route''s bus and driver are busy around a bell',
       'A trip that uses a route''s bus or driver within this many minutes before a morning bell, or after an afternoon bell, on a school day shows on the trip''s card for a look. From 0 to 240.',
       'number', 'department:transportation', null, 0, 240
  from organizations o
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'transportation_trip_route_window_minutes');

-- ------------------------------------------------------------------ tables
create sequence if not exists tr_trip_seq start 1;
create table tr_trip_rates (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('Per mile', 'Driver per hour')),
  amount numeric(8,2) not null check (amount > 0 and amount <= 1000),
  starts_on date not null, note text,
  confirmed_by uuid not null references people(id), confirmed_at timestamptz not null default now(),
  sample boolean not null default false
);
create table tr_trips (
  id text primary key default 'TRIP-' || nextval('tr_trip_seq'),
  campus uuid not null references records(id),                     -- the campus's location record
  kind text not null check (kind in ('Field trip', 'Extracurricular')),
  purpose text not null check (length(trim(purpose)) between 3 and 200),
  destination text not null check (length(trim(destination)) between 2 and 200),
  leaves_at timestamptz not null, returns_at timestamptz not null, check (returns_at > leaves_at),
  students int not null check (students between 0 and 2000), adults int not null default 0 check (adults between 0 and 500),
  check (students + adults >= 1),
  wheelchair int not null default 0 check (wheelchair between 0 and 40),
  miles numeric(7,1) check (miles between 0 and 5000),               -- round trip, as the requester gave it
  account uuid not null references records(id),                     -- the budget account that pays
  status text not null default 'Requested' check (status in ('Requested', 'Approved', 'Denied', 'Cancelled', 'Completed')),
  requested_by uuid not null references people(id), requested_at timestamptz not null default now(),
  estimate numeric(10,2),                                           -- kept at approval
  decided_by uuid references people(id), decided_at timestamptz, decision_note text,
  cancelled_by uuid references people(id), cancelled_at timestamptz, cancel_reason text,
  actual_miles numeric(7,1), actual_hours numeric(6,2), actual_cost numeric(10,2),
  completed_by uuid references people(id), completed_at timestamptz, completion_note text,
  sample boolean not null default false
);
create table tr_trip_vehicles (
  id uuid primary key default gen_random_uuid(),
  trip text not null references tr_trips(id) on delete cascade,
  vehicle uuid not null references tr_vehicles(id), driver uuid references tr_drivers(id),
  students int not null default 0 check (students between 0 and 200), adults int not null default 0 check (adults between 0 and 200),
  assigned_by uuid references people(id), assigned_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['tr_trip_rates', 'tr_trips', 'tr_trip_vehicles']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['tr_trip_rates', 'tr_trips', 'tr_trip_vehicles']::regclass[]) t;
create unique index tr_trip_rates_day on tr_trip_rates (org_id, kind, starts_on);
create unique index tr_trip_vehicles_once on tr_trip_vehicles (trip, vehicle);
create index on tr_trips (status, leaves_at); create index on tr_trips (requested_by); create index on tr_trip_vehicles (vehicle); create index on tr_trip_vehicles (driver);
revoke select on tr_trip_rates, tr_trips, tr_trip_vehicles from authenticated;

-- ------------------------------------------------------------------ helpers
-- A time as people write it: "9:00", "9:00 AM", "2 pm", "14:30".
create or replace function _tr_clock_in(p text) returns time language plpgsql immutable set search_path = public as $$
declare m text[]; h int;
begin
  m := regexp_match(coalesce(p, ''), '^\s*(\d{1,2})(?::([0-5]\d))?\s*([apAP])\.?\s*[mM]?\.?\s*$');
  if m is not null then
    h := m[1]::int;
    if h not between 1 and 12 then return null; end if;
    return make_time((h % 12) + case when lower(m[3]) = 'p' then 12 else 0 end, coalesce(m[2], '0')::int, 0);
  end if;
  return _tr_time(p);
end $$;
create or replace function _tr_money(p numeric) returns text language sql immutable set search_path = public as $$
  select '$' || to_char(p, 'FM999,999,990.00')
$$;
create or replace function _tr_vehicle_label(p_kind text, p_number text) returns text language sql immutable set search_path = public as $$
  select case when p_kind in ('School bus', 'Motor bus') then 'Bus ' || p_number else p_kind || ' ' || p_number end
$$;
create or replace function _tr_when(p timestamptz) returns text language sql stable security definer set search_path = public as $$
  select to_char(p at time zone _tr_tz(), 'FMMon FMDD, FMHH12:MI AM')
$$;
create or replace function _tr_rate(p_kind text, p_day date) returns numeric language sql stable security definer set search_path = public as $$
  select r.amount from tr_trip_rates r where r.kind = p_kind and r.starts_on <= p_day order by r.starts_on desc limit 1
$$;
create or replace function _tr_trip_day(t tr_trips) returns date language sql stable security definer set search_path = public as $$
  select (t.leaves_at at time zone _tr_tz())::date
$$;

-- What a trip should cost: each vehicle at the round-trip miles and the rate per mile, and a driver for each vehicle for
-- the hours the trip is out at the rate per driver hour, from the rates in force on the trip day. Before any vehicle is
-- assigned, it counts the buses it would take, from the largest bus in service.
create or replace function _tr_trip_cost(p_students int, p_adults int, p_miles numeric, p_leaves timestamptz, p_returns timestamptz, p_vehicles int)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare d date := (p_leaves at time zone _tr_tz())::date; hrs numeric := round(extract(epoch from p_returns - p_leaves) / 3600.0, 2);
  mile numeric := _tr_rate('Per mile', d); hour numeric := _tr_rate('Driver per hour', d); n int := p_vehicles; cap int; basis text := 'Buses assigned';
  missing text[] := '{}';
begin
  if coalesce(n, 0) = 0 then
    basis := 'Before buses are assigned';
    select max(capacity) into cap from tr_vehicles where status = 'In service' and kind in ('School bus', 'Motor bus', 'School activity bus');
    n := case when cap > 0 then ceil((p_students + p_adults)::numeric / cap)::int end;
  end if;
  if n is null then missing := missing || 'buses'::text; end if;
  if p_miles is null then missing := missing || 'miles'::text; end if;
  if mile is null then missing := missing || 'mile_rate'::text; end if;
  if hour is null then missing := missing || 'hour_rate'::text; end if;
  -- A trip out more than a day: drivers rest, so the hours away are not driver hours. A person works them out.
  if hrs > 24 then missing := missing || 'overnight'::text; hour := null; end if;
  return jsonb_build_object('basis', basis, 'vehicles', n, 'miles', p_miles, 'hours', hrs, 'per_mile', mile, 'per_hour', hour,
    'mileage', round(n * p_miles * mile, 2), 'driving', round(n * hrs * hour, 2),
    'amount', case when n is not null and (mile is not null or hour is not null)
                   then round(coalesce(n * p_miles * mile, 0) + coalesce(n * hrs * hour, 0), 2) end,
    'missing', to_jsonb(missing));
end $$;
create or replace function _tr_trip_estimate(p_trip text) returns jsonb language sql stable security definer set search_path = public as $$
  select _tr_trip_cost(t.students, t.adults, t.miles, t.leaves_at, t.returns_at, (select count(*)::int from tr_trip_vehicles v where v.trip = t.id))
    from tr_trips t where t.id = p_trip
$$;

-- Every rider has a seat: vehicles are on the trip and their counts add up to the trip's.
create or replace function _tr_trip_seated(p_trip text) returns boolean language sql stable security definer set search_path = public as $$
  select count(v.*) > 0 and coalesce(sum(v.students), 0) = t.students and coalesce(sum(v.adults), 0) = t.adults
    from tr_trips t left join tr_trip_vehicles v on v.trip = t.id where t.id = p_trip group by t.id, t.students, t.adults
$$;

-- The check card of a trip, in the order a person reads it. ok false stops the trip; null asks for a look.
create or replace function _tr_trip_checks(p_trip text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare t tr_trips; n int; s int; ad int; wc int; v record; c jsonb; d date; days date[]; win int; est jsonb; txt text; look text;
  kind_stop text[] := '{}'; kind_look text[] := '{}'; ready_stop text[] := '{}'; drv_stop text[] := '{}'; drv_look text[] := '{}'; belt boolean := false;
  reasons jsonb := '[]'; skip jsonb := jsonb_build_object('ok', null, 'skipped', true, 'text', 'Not checked: no vehicle is on the trip yet.');
begin
  select * into t from tr_trips where id = p_trip;
  if t.id is null then return null; end if;
  days := array(select g::date from generate_series((t.leaves_at at time zone _tr_tz())::date, (t.returns_at at time zone _tr_tz())::date, interval '1 day') g);
  select count(*), coalesce(sum(tv.students), 0), coalesce(sum(tv.adults), 0), coalesce(sum(ve.wheelchair_positions), 0) into n, s, ad, wc
    from tr_trip_vehicles tv join tr_vehicles ve on ve.id = tv.vehicle where tv.trip = t.id;

  -- Seats for everyone
  reasons := reasons || case
    when n = 0 then jsonb_build_object('name', 'Seats for everyone', 'ok', false, 'text', 'No vehicle is on the trip yet.', 'fix', 'Transportation puts a bus and a driver on it.')
    when s < t.students or ad < t.adults then jsonb_build_object('name', 'Seats for everyone', 'ok', false,
      'text', format('%s student(s) and %s adult(s) have no seat yet.', greatest(t.students - s, 0), greatest(t.adults - ad, 0)), 'fix', 'Add a vehicle, or put more on one that has room.')
    when s > t.students or ad > t.adults then jsonb_build_object('name', 'Seats for everyone', 'ok', false,
      'text', format('The vehicles carry %s students and %s adults; the trip has %s and %s.', s, ad, t.students, t.adults), 'fix', 'Match the counts on the vehicles to the trip.')
    else jsonb_build_object('name', 'Seats for everyone', 'ok', true, 'text', format('All %s students and %s adults have a seat, on %s vehicle(s).', t.students, t.adults, n)) end;

  -- Each vehicle: its kind (34.003(b) and (c)), whether it is ready, and its driver
  for v in select tv.*, ve.number, ve.kind, ve.capacity, ve.status as vstatus from tr_trip_vehicles tv join tr_vehicles ve on ve.id = tv.vehicle
            where tv.trip = t.id order by ve.number loop
    if v.kind in ('Passenger van', 'Passenger car') then
      if v.students >= 15 then
        kind_stop := kind_stop || format('%s carries %s students. 15 or more students on a school activity ride only in a school bus or motor bus', _tr_vehicle_label(v.kind, v.number), v.students);
      end if;
      belt := belt or v.students + v.adults > 0;
    elsif v.kind in ('School activity bus', 'Multifunction school activity bus', 'Other') and v.students >= 15 then
      kind_look := kind_look || format('%s is a %s carrying %s students', _tr_vehicle_label(v.kind, v.number), lower(v.kind), v.students);
    end if;
    if v.vstatus <> 'In service' then ready_stop := ready_stop || format('%s is %s', _tr_vehicle_label(v.kind, v.number), lower(v.vstatus)); end if;
    if v.students + v.adults > v.capacity then
      ready_stop := ready_stop || format('%s carries %s people and is built for %s', _tr_vehicle_label(v.kind, v.number), v.students + v.adults, v.capacity);
    end if;
    if v.driver is null then
      drv_stop := drv_stop || format('%s has no driver yet', _tr_vehicle_label(v.kind, v.number));
    else
      foreach d in array days loop
        c := _tr_driver_check(v.driver, d);
        if c ->> 'absence' = 'Absent' then drv_stop := drv_stop || format('%s is off on %s', c ->> 'name', to_char(d, 'FMMon FMDD'));
        elsif c ->> 'absence' = 'Asked off' then drv_look := drv_look || format('%s has asked to be off on %s', c ->> 'name', to_char(d, 'FMMon FMDD'));
        end if;
        if not (c ->> 'ready')::boolean then drv_stop := drv_stop || format('%s does not drive on %s: %s', c ->> 'name', to_char(d, 'FMMon FMDD'), _tr_check_why(c)); end if;
      end loop;
    end if;
  end loop;
  if n > 0 and t.wheelchair > wc then
    ready_stop := ready_stop || format('The trip needs %s wheelchair spot(s) and its vehicles have %s', t.wheelchair, wc);
  end if;

  reasons := reasons || case
    when n = 0 then jsonb_build_object('name', 'The right vehicle') || skip
    when cardinality(kind_stop) > 0 then jsonb_build_object('name', 'The right vehicle', 'ok', false, 'text', array_to_string(kind_stop, '; ') || '.',
      'fix', 'Use a school bus, or split the students so each car or van carries fewer than 15.')
    when cardinality(kind_look) > 0 then jsonb_build_object('name', 'The right vehicle', 'ok', null, 'text', array_to_string(kind_look, '; ') || '.',
      'fix', 'Confirm the vehicle counts as a school bus or motor bus for 15 or more students, or use a school bus.')
    when belt then jsonb_build_object('name', 'The right vehicle', 'ok', true,
      'text', 'Each car or van carries fewer than 15 students. Every passenger in a car or van rides in a seat belt.')
    when exists (select 1 from tr_trip_vehicles tv join tr_vehicles ve on ve.id = tv.vehicle where tv.trip = t.id and tv.students > 0
                  and ve.kind not in ('School bus', 'Motor bus')) then jsonb_build_object('name', 'The right vehicle', 'ok', true,
      'text', 'Each vehicle that is not a school bus or motor bus carries fewer than 15 students.')
    else jsonb_build_object('name', 'The right vehicle', 'ok', true, 'text', 'Students ride in school buses or motor buses.') end;
  reasons := reasons || case
    when n = 0 then jsonb_build_object('name', 'Buses ready') || skip
    when cardinality(ready_stop) > 0 then jsonb_build_object('name', 'Buses ready', 'ok', false, 'text', array_to_string(ready_stop, '; ') || '.',
      'fix', 'Choose a vehicle that is in service and has the seats and wheelchair spots.')
    else jsonb_build_object('name', 'Buses ready', 'ok', true, 'text', 'Every vehicle is in service and has the seats it needs.') end;
  reasons := reasons || case
    when n = 0 then jsonb_build_object('name', 'Drivers ready') || skip
    when cardinality(drv_stop) > 0 then jsonb_build_object('name', 'Drivers ready', 'ok', false, 'text', array_to_string(drv_stop, '; ') || '.',
      'fix', 'Choose another driver. Human Resource keeps a driver''s records.')
    when cardinality(drv_look) > 0 then jsonb_build_object('name', 'Drivers ready', 'ok', null, 'text', array_to_string(drv_look, '; ') || '.',
      'fix', 'Wait for the request to be decided, or choose another driver.')
    else jsonb_build_object('name', 'Drivers ready', 'ok', true, 'text', 'Every driver is ready and at work that day.') end;

  -- The same bus or driver on another trip at the same time
  select string_agg(distinct format('%s is on %s to %s, %s to %s',
           case when o.vehicle = mine.vehicle then _tr_vehicle_label(ve.kind, ve.number) else _tr_person(dr.person) end,
           ot.id, ot.destination, _tr_when(ot.leaves_at), to_char(ot.returns_at at time zone _tr_tz(), 'FMHH12:MI AM')), '; ') into txt
    from tr_trip_vehicles mine
    join tr_trip_vehicles o on o.trip <> mine.trip and (o.vehicle = mine.vehicle or (mine.driver is not null and o.driver = mine.driver))
    join tr_trips ot on ot.id = o.trip and ot.status in ('Requested', 'Approved')
    join tr_vehicles ve on ve.id = mine.vehicle left join tr_drivers dr on dr.id = mine.driver
   where mine.trip = t.id and tstzrange(ot.leaves_at, ot.returns_at) && tstzrange(t.leaves_at, t.returns_at);
  reasons := reasons || case
    when n = 0 then jsonb_build_object('name', 'No double booking') || skip
    when txt is not null then jsonb_build_object('name', 'No double booking', 'ok', false, 'text', txt || '.', 'fix', 'Choose another bus or driver, or change the other trip.')
    else jsonb_build_object('name', 'No double booking', 'ok', true, 'text', 'No bus or driver is on another trip at the same time.') end;

  -- A route of the same bus or driver around a bell that day
  win := coalesce(setting_num('transportation_trip_route_window_minutes')::int, 90);
  select string_agg(distinct format('%s %s %s on %s, %s to %s',
           case when mine.vehicle = r.vehicle then _tr_vehicle_label(ve.kind, ve.number) else _tr_person(dr.person) end,
           case when mine.vehicle = r.vehicle then 'runs' else 'drives' end, r.name, to_char(dd, 'FMMon FMDD'),
           to_char(w.ws at time zone _tr_tz(), 'FMHH12:MI AM'), to_char(w.we at time zone _tr_tz(), 'FMHH12:MI AM')), '; ') into look
    from unnest(days) dd
    join tr_runs ru on ru.active
    join tr_routes r on r.id = ru.route and r.active
    join tr_tiers ti on ti.id = ru.tier
    cross join lateral (select case when ru.direction = 'To school' then ti.morning_bell - make_interval(mins => win) else ti.afternoon_bell end s,
                               case when ru.direction = 'To school' then ti.morning_bell else ti.afternoon_bell + make_interval(mins => win) end e) b
    cross join lateral (select (dd + b.s) at time zone _tr_tz() ws, (dd + b.e) at time zone _tr_tz() we) w
    join tr_trip_vehicles mine on mine.trip = t.id and (mine.vehicle = r.vehicle or (mine.driver is not null and mine.driver = _tr_driver_of(r.id, dd)))
    join tr_vehicles ve on ve.id = mine.vehicle left join tr_drivers dr on dr.id = mine.driver
   where b.s is not null and b.e is not null and is_school_day(dd, ru.campus) and tstzrange(w.ws, w.we) && tstzrange(t.leaves_at, t.returns_at);
  reasons := reasons || case
    when n = 0 then jsonb_build_object('name', 'Routes that day') || skip
    when look is not null then jsonb_build_object('name', 'Routes that day', 'ok', null, 'text', look || '.',
      'fix', 'Cover the route with another driver or bus, or choose another for the trip.')
    else jsonb_build_object('name', 'Routes that day', 'ok', true, 'text', 'No route of these buses or drivers runs near the trip''s times.') end;

  -- The cost, kept apart from home-to-school transportation
  est := _tr_trip_cost(t.students, t.adults, t.miles, t.leaves_at, t.returns_at, n);
  reasons := reasons || case
    when est -> 'missing' ? 'overnight' then jsonb_build_object('name', 'Cost', 'ok', null,
      'text', 'The trip is out overnight, so the estimate leaves driver time out: ' || coalesce(_tr_money((est ->> 'amount')::numeric), 'no amount') || ' for mileage.',
      'fix', 'Transportation works out the drivers'' hours for an overnight trip.')
    when est -> 'missing' ? 'mile_rate' or est -> 'missing' ? 'hour_rate' then jsonb_build_object('name', 'Cost', 'ok', null,
      'text', format('No %s is set for that day, so the estimate leaves it out.', case when est -> 'missing' ? 'mile_rate' and est -> 'missing' ? 'hour_rate' then 'rate'
                                                                                 when est -> 'missing' ? 'mile_rate' then 'rate per mile' else 'rate per driver hour' end),
      'fix', 'A Transportation manager sets the rates on the Trips screen.')
    when est -> 'missing' ? 'miles' then jsonb_build_object('name', 'Cost', 'ok', null,
      'text', 'The request gives no round-trip miles, so the estimate leaves mileage out: ' || coalesce(_tr_money((est ->> 'amount')::numeric), 'no amount') || ' for driver time.',
      'fix', 'Ask the requester for the round-trip miles.')
    else jsonb_build_object('name', 'Cost', 'ok', true,
      'text', format('About %s: %s vehicle(s), %s miles at %s a mile and %s hours at %s an hour. Kept apart from home-to-school costs.',
                     _tr_money((est ->> 'amount')::numeric), est ->> 'vehicles', trim_scale((est ->> 'miles')::numeric), _tr_money((est ->> 'per_mile')::numeric),
                     trim_scale((est ->> 'hours')::numeric), _tr_money((est ->> 'per_hour')::numeric))) end;
  return reasons;
end $$;
create or replace function _tr_trip_stopped(p_trip text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from jsonb_array_elements(_tr_trip_checks(p_trip)) c where c ->> 'ok' = 'false')
$$;

-- What a reader outside Transportation sees of the card: whether a driver, a double booking or a route stands in the way,
-- and not who, why or which other trip. A driver's absences and credentials are Human Resource's, and other trips are
-- other people's.
create or replace function _tr_trip_checks_for_reader(p_checks jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select case when _tr_can('transportation.view') then p_checks else coalesce((select jsonb_agg(case
      when c ->> 'name' = 'Drivers ready' and c ->> 'ok' = 'false' then c || '{"text": "A driver on the trip is not available that day.", "fix": "Transportation chooses another driver."}'
      when c ->> 'name' = 'Drivers ready' and c -> 'ok' = 'null' then c || '{"text": "A driver on the trip may not be available that day.", "fix": "Transportation is checking."}'
      when c ->> 'name' = 'No double booking' and c ->> 'ok' = 'false' then c || '{"text": "A bus or driver on the trip is booked for another trip at the same time.", "fix": "Transportation chooses another bus or driver."}'
      when c ->> 'name' = 'Routes that day' and c -> 'ok' = 'null' then c || '{"text": "A bus or driver on the trip also has a route near these times.", "fix": "Transportation is checking."}'
      else c end order by o) from jsonb_array_elements(p_checks) with ordinality x(c, o)), '[]') end
$$;
-- The head of the campus a trip leaves from, as Core's org chart names it, and only for a requester who works at that
-- campus (a role there, or a position at it): a principal approves their own staff's trips, not every trip that names
-- their campus.
create or replace function _tr_campus_head(p_campus uuid, p_person uuid, p_requester uuid) returns boolean language sql stable security definer set search_path = public as $$
  select p_person is not null and exists (select 1 from org_units u where u.kind = 'campus' and u.location = p_campus and u.head_person = p_person
     and (exists (select 1 from role_assignments ra where ra.person_id = p_requester and ra.department_id = u.id
                    and ra.starts <= current_date and (ra.ends is null or ra.ends >= current_date))
          or campus_of(p_requester) = p_campus))
$$;
-- Who may decide a trip, without writing anything: the requester's supervisor, the principal of the campus it leaves
-- from, or a person the authority rule allows. Never the requester.
create or replace function _tr_trip_may_decide(p_requester uuid, p_campus uuid) returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and current_person_id() <> p_requester
     and (reports_to(p_requester, current_person_id()) or _tr_campus_head(p_campus, current_person_id(), p_requester)
          or check_authority(current_person_id(), 'transportation.trip.approve', 'transportation', null, array[p_requester]) is null)
$$;
-- Who sees a trip: Transportation's office, the requester, and whoever may decide it.
create or replace function _tr_trip_visible(p_requester uuid, p_campus uuid) returns boolean language sql stable security definer set search_path = public as $$
  select _tr_can('transportation.view') or current_person_id() = p_requester or _tr_trip_may_decide(p_requester, p_campus)
$$;

-- ------------------------------------------------------------------ rates
create or replace function tr_save_trip_rate(p_kind text, p_amount numeric, p_starts_on date, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.trip.rates', 'transportation'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind is null or p_kind not in ('Per mile', 'Driver per hour') then return refuse('transportation.trip.rates', 'A rate is Per mile or Driver per hour.'); end if;
  if p_amount is null or p_amount <= 0 or p_amount > 1000 then return refuse('transportation.trip.rates', 'A rate is more than $0 and no more than $1,000.'); end if;
  if p_starts_on is null then return refuse('transportation.trip.rates', 'Say the day the rate starts.'); end if;
  delete from tr_trip_rates where kind = p_kind and starts_on = p_starts_on;
  insert into tr_trip_rates (kind, amount, starts_on, note, confirmed_by) values (p_kind, round(p_amount, 2), p_starts_on, nullif(trim(p_note), ''), current_person_id())
    returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_trip_rates() returns jsonb language sql stable security definer set search_path = public as $$
  select case when not _tr_can('transportation.view') then jsonb_build_object('allowed', false, 'reason', 'The trip rates are for Transportation office staff.')
    else jsonb_build_object('allowed', true, 'can_set', _tr_can('transportation.trip.rates'),
      'in_force', jsonb_build_object('per_mile', _tr_rate('Per mile', _tr_today()), 'per_hour', _tr_rate('Driver per hour', _tr_today())),
      'rates', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'kind', r.kind, 'amount', r.amount, 'starts_on', r.starts_on, 'note', r.note,
                  'confirmed_by', _tr_person(r.confirmed_by), 'confirmed_at', r.confirmed_at) order by r.kind, r.starts_on desc), '[]') from tr_trip_rates r)) end
$$;

-- ------------------------------------------------------------------ asking for a bus
create or replace function tr_request_trip(p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); me uuid := current_person_id(); campus uuid; acct uuid; k text := coalesce(nullif(trim(f ->> 'kind'), ''), 'Field trip');
  d1 date; d2 date; t1 time := _tr_clock_in(f ->> 'leaves'); t2 time := _tr_clock_in(f ->> 'returns'); lv timestamptz; rt timestamptz;
  st int := coalesce(_tr_int(f ->> 'students'), case when nullif(trim(f ->> 'students'), '') is null then 0 end);
  ad int := coalesce(_tr_int(f ->> 'adults'), case when nullif(trim(f ->> 'adults'), '') is null then 0 end);
  wcn int := coalesce(_tr_int(f ->> 'wheelchair'), case when nullif(trim(f ->> 'wheelchair'), '') is null then 0 end);
  mi numeric := _tr_num(f ->> 'miles'); id_ text;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return refuse('transportation.trip.request', 'Only district staff ask for a trip bus. Sign in with your staff account.'); end if;
  select r.id into campus from records r where r.kind = 'location' and r.id::text = trim(f ->> 'campus');
  if campus is null or not _tr_campus_ok(campus) then return refuse('transportation.trip.request', 'Choose the campus the trip leaves from.'); end if;
  if k not in ('Field trip', 'Extracurricular') then return refuse('transportation.trip.request', 'A trip is a Field trip or Extracurricular.'); end if;
  if length(trim(coalesce(f ->> 'purpose', ''))) not between 3 and 200 then return refuse('transportation.trip.request', 'Say what the trip is for, in a few words.'); end if;
  if length(trim(coalesce(f ->> 'destination', ''))) not between 2 and 200 then return refuse('transportation.trip.request', 'Say where the trip goes.'); end if;
  begin d1 := (f ->> 'day')::date; d2 := coalesce(nullif(trim(f ->> 'return_day'), '')::date, d1); exception when others then d1 := null; end;
  if d1 is null then return refuse('transportation.trip.request', 'Say the day of the trip.'); end if;
  if d1 < _tr_today() then return refuse('transportation.trip.request', 'A trip is for today or a day ahead.'); end if;
  if t1 is null or t2 is null then return refuse('transportation.trip.request', 'Give the times it leaves and comes back, such as 9:00 AM and 2:00 PM.'); end if;
  lv := (d1 + t1) at time zone _tr_tz(); rt := (d2 + t2) at time zone _tr_tz();
  if rt <= lv then return refuse('transportation.trip.request', 'The trip comes back after it leaves. Check the times.'); end if;
  if rt - lv > interval '14 days' then return refuse('transportation.trip.request', 'A trip is out 14 days at most. Ask Transportation about a longer one.'); end if;
  if st is null or ad is null or st not between 0 and 2000 or ad not between 0 and 500 or st + ad < 1 then
    return refuse('transportation.trip.request', 'Say how many students and how many adults are going.'); end if;
  if wcn is null or wcn not between 0 and 40 then return refuse('transportation.trip.request', 'Wheelchair spots is a number from 0 to 40.'); end if;
  if nullif(trim(f ->> 'miles'), '') is not null and (mi is null or mi < 0 or mi > 5000) then return refuse('transportation.trip.request', 'Round-trip miles is a number, such as 40.'); end if;
  select r.id into acct from records r where r.kind = 'account_code' and (r.id::text = trim(f ->> 'account') or r.key = trim(f ->> 'account')) limit 1;
  if acct is null then return refuse('transportation.trip.request', 'Choose the budget account that pays for the trip.'); end if;
  insert into tr_trips (campus, kind, purpose, destination, leaves_at, returns_at, students, adults, wheelchair, miles, account, requested_by)
    values (campus, k, trim(f ->> 'purpose'), trim(f ->> 'destination'), lv, rt, st, ad, wcn, mi, acct, me) returning id into id_;
  perform write_audit('transportation.trip.request', 'Allowed', id_);
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- ------------------------------------------------------------------ reading trips
create or replace function _tr_trip_row(t tr_trips) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', t.id, 'status', t.status, 'kind', t.kind, 'purpose', t.purpose, 'destination', t.destination,
    'campus', t.campus, 'campus_name', _tr_campus_name(t.campus), 'account', t.account, 'account_name', (select name from records where id = t.account),
    'leaves_at', t.leaves_at, 'returns_at', t.returns_at, 'students', t.students, 'adults', t.adults, 'wheelchair', t.wheelchair, 'miles', t.miles,
    'requested_by', _tr_person(t.requested_by), 'mine', t.requested_by = current_person_id(), 'requested_at', t.requested_at,
    'estimate', t.estimate, 'decided_by', _tr_person(t.decided_by), 'decided_at', t.decided_at, 'decision_note', t.decision_note,
    'cancelled_by', _tr_person(t.cancelled_by), 'cancel_reason', t.cancel_reason,
    'actual_miles', t.actual_miles, 'actual_hours', t.actual_hours, 'actual_cost', t.actual_cost, 'sample', t.sample,
    'vehicles', (select count(*) from tr_trip_vehicles v where v.trip = t.id), 'seated', coalesce(_tr_trip_seated(t.id), false))
$$;

create or replace function tr_trips(p_status text default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if current_person_id() is null or coalesce(current_level(), -1) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your staff account to see trips.'); end if;
  return jsonb_build_object('allowed', true,
    'can', jsonb_build_object('schedule', _tr_can('transportation.trip.schedule'), 'rates', _tr_can('transportation.trip.rates'), 'office', _tr_can('transportation.view')),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'name', r.name) order by r.name), '[]') from records r where r.kind = 'location' and _tr_campus_ok(r.id)),
    'accounts', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'key', a.key, 'name', a.name) order by a.key), '[]')
                   from (select id, key, name from records where kind = 'account_code' order by key limit 2000) a),
    'rates', jsonb_build_object('per_mile', _tr_rate('Per mile', _tr_today()), 'per_hour', _tr_rate('Driver per hour', _tr_today())),
    'trips', (select coalesce(jsonb_agg(_tr_trip_row(t) order by t.leaves_at desc), '[]') from (
               select * from tr_trips t where (p_status is null or t.status = p_status) and _tr_trip_visible(t.requested_by, t.campus)
                order by t.leaves_at desc limit 300) t));
end $$;

create or replace function tr_trip(p_id text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare t tr_trips; checks jsonb; sched boolean := _tr_can('transportation.trip.schedule');
begin
  select * into t from tr_trips where id = p_id;
  if t.id is null or not _tr_trip_visible(t.requested_by, t.campus) then return jsonb_build_object('allowed', false, 'reason', 'No such trip that you can see.'); end if;
  checks := _tr_trip_checks_for_reader(_tr_trip_checks(t.id));
  return jsonb_build_object('allowed', true, 'trip', _tr_trip_row(t), 'checks', checks,
    'rec', _review_rec(checks, 'Ready to approve', 'Review before approving', 'Not ready: something stops it'),
    'estimate', _tr_trip_estimate(t.id), 'rule', _tr_rule('vehicle.kinds'), 'cost_rule', _tr_rule('use.other'),
    'assigned', (select coalesce(jsonb_agg(jsonb_build_object('vehicle', v.vehicle, 'number', ve.number, 'kind', ve.kind, 'capacity', ve.capacity,
                   'driver', v.driver, 'driver_name', _tr_person(dr.person), 'students', v.students, 'adults', v.adults) order by ve.number), '[]')
                   from tr_trip_vehicles v join tr_vehicles ve on ve.id = v.vehicle left join tr_drivers dr on dr.id = v.driver where v.trip = t.id),
    'can', jsonb_build_object('schedule', sched and t.status in ('Requested', 'Approved') and t.returns_at > now(),
      'decide', t.status = 'Requested' and t.leaves_at > now() and _tr_trip_may_decide(t.requested_by, t.campus),
      'cancel', (t.status = 'Requested' or (t.status = 'Approved' and t.leaves_at > now())) and (t.requested_by = current_person_id() or sched),
      'complete', sched and t.status = 'Approved' and t.leaves_at <= now()),
    'choices', case when sched then jsonb_build_object(
      'vehicles', (select coalesce(jsonb_agg(jsonb_build_object('id', ve.id, 'label', _tr_vehicle_label(ve.kind, ve.number) || format(' (%s seats)', ve.capacity), 'status', ve.status)
                     order by ve.number), '[]') from tr_vehicles ve where ve.status <> 'Retired'),
      'drivers', (select coalesce(jsonb_agg(jsonb_build_object('id', dr.id, 'label', p.full_name) order by p.full_name), '[]')
                    from tr_drivers dr join people p on p.id = dr.person where dr.status = 'Active')) end);
end $$;

-- ------------------------------------------------------------------ Transportation puts buses and drivers on it
create or replace function tr_assign_trip(p_id text, p_vehicles jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.trip.schedule', 'transportation'); t tr_trips; x jsonb; ve uuid; dr uuid; st int; ad int;
  seen_v uuid[] := '{}'; seen_d uuid[] := '{}'; stopped boolean := false; why text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into t from tr_trips where id = p_id for update;
  if t.id is null or t.status not in ('Requested', 'Approved') then
    return refuse('transportation.trip.schedule', 'Only a trip that is waiting or approved takes buses.'); end if;
  if t.returns_at <= now() then return refuse('transportation.trip.schedule', 'The trip is over.'); end if;
  if p_vehicles is null or jsonb_typeof(p_vehicles) <> 'array' then return refuse('transportation.trip.schedule', 'List the vehicles for the trip.'); end if;
  for x in select * from jsonb_array_elements(p_vehicles) loop
    select id into ve from tr_vehicles where id::text = x ->> 'vehicle' and status <> 'Retired';
    if ve is null then return refuse('transportation.trip.schedule', 'Choose vehicles the district keeps in its fleet.'); end if;
    if ve = any (seen_v) then return refuse('transportation.trip.schedule', 'Each vehicle is listed once.'); end if;
    dr := null;
    if nullif(x ->> 'driver', '') is not null then
      select id into dr from tr_drivers where id::text = x ->> 'driver' and status = 'Active';
      if dr is null then return refuse('transportation.trip.schedule', 'Choose an active driver.'); end if;
      if dr = any (seen_d) then return refuse('transportation.trip.schedule', 'One driver drives one bus on a trip.'); end if;
      seen_d := seen_d || dr;
    end if;
    st := _tr_int(x ->> 'students'); ad := coalesce(_tr_int(x ->> 'adults'), case when nullif(x ->> 'adults', '') is null then 0 end);
    if st is null or ad is null or st < 0 or ad < 0 or st > 200 or ad > 200 then return refuse('transportation.trip.schedule', 'A count on a vehicle is a number from 0 to 200.'); end if;
    seen_v := seen_v || ve;
  end loop;
  begin
    delete from tr_trip_vehicles where trip = t.id;
    insert into tr_trip_vehicles (trip, vehicle, driver, students, adults, assigned_by)
      select t.id, (e.v ->> 'vehicle')::uuid, nullif(e.v ->> 'driver', '')::uuid, _tr_int(e.v ->> 'students'), coalesce(_tr_int(e.v ->> 'adults'), 0), current_person_id()
        from jsonb_array_elements(p_vehicles) e(v);
    if t.status = 'Approved' and _tr_trip_stopped(t.id) then
      select string_agg((c ->> 'name') || ': ' || (c ->> 'text'), ' ') into why from jsonb_array_elements(_tr_trip_checks(t.id)) c where c ->> 'ok' = 'false';
      raise exception using errcode = 'P0001', message = 'tr-trip-stopped';
    end if;
  exception when sqlstate 'P0001' then stopped := true;
  end;
  if stopped then
    return refuse('transportation.trip.schedule', 'The trip is approved, and this change would stop it, so it was not saved. ' || coalesce(why, ''));
  end if;
  return a || jsonb_build_object('id', t.id, 'checks', _tr_trip_checks(t.id), 'estimate', _tr_trip_estimate(t.id));
end $$;

-- ------------------------------------------------------------------ approve or deny
create or replace function tr_decide_trip(p_id text, p_approve boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t tr_trips; a jsonb; me uuid := current_person_id(); est jsonb; ev bigint;
begin
  select * into t from tr_trips where id = p_id for update;
  if t.id is null or not _tr_trip_visible(t.requested_by, t.campus) then return jsonb_build_object('allowed', false, 'reason', 'No such trip that you can see.'); end if;
  if t.status <> 'Requested' then return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting for a decision. It is %s.', t.id, lower(t.status))); end if;
  if t.leaves_at <= now() then return jsonb_build_object('allowed', false, 'reason', format('%s has left, so it is no longer approved or denied. The requester or Transportation cancels it.', t.id)); end if;
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'You are not signed in. Sign in and try again.'); end if;
  if me = t.requested_by then
    return refuse('transportation.trip.approve', 'No one approves their own trip. Your supervisor approves it.', t.id); end if;
  if reports_to(t.requested_by, me) then
    perform write_audit('transportation.trip.approve', 'Allowed', 'Supervisor of the requester; ' || t.id);
    a := jsonb_build_object('allowed', true, 'as', 'supervisor');
  elsif _tr_campus_head(t.campus, me, t.requested_by) then
    perform write_audit('transportation.trip.approve', 'Allowed', 'Principal of the campus the trip leaves from; ' || t.id);
    a := jsonb_build_object('allowed', true, 'as', 'principal');
  else
    a := authorize('transportation.trip.approve', 'transportation', null, array[t.requested_by]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  if not coalesce(p_approve, false) then
    if length(trim(coalesce(p_note, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'A denial needs a reason. Say why, so the requester knows.'); end if;
    update tr_trips set status = 'Denied', decided_by = me, decided_at = now(), decision_note = trim(p_note) where id = t.id;
    return a || jsonb_build_object('id', t.id, 'status', 'Denied');
  end if;
  if _tr_trip_stopped(t.id) then
    return jsonb_build_object('allowed', false, 'reason', 'Something on the trip''s card stops it. Transportation fixes that first, then it can be approved.'); end if;
  est := _tr_trip_estimate(t.id);
  update tr_trips set status = 'Approved', decided_by = me, decided_at = now(), decision_note = nullif(trim(p_note), ''), estimate = (est ->> 'amount')::numeric
   where id = t.id;
  ev := _publish('transportation.trip.approved', jsonb_build_object('trip', t.id, 'kind', t.kind, 'campus', t.campus, 'account', t.account,
          'day', _tr_trip_day(t), 'leaves_at', t.leaves_at, 'returns_at', t.returns_at, 'students', t.students, 'adults', t.adults,
          'vehicles', est -> 'vehicles', 'miles', t.miles, 'hours', est -> 'hours', 'estimate', (est ->> 'amount')::numeric), null);
  return a || jsonb_build_object('id', t.id, 'status', 'Approved', 'estimate', (est ->> 'amount')::numeric, 'event', ev);
end $$;

-- ------------------------------------------------------------------ cancel
create or replace function tr_cancel_trip(p_id text, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t tr_trips; me uuid := current_person_id(); a jsonb := jsonb_build_object('allowed', true);
begin
  select * into t from tr_trips where id = p_id for update;
  if t.id is null or not _tr_trip_visible(t.requested_by, t.campus) then return jsonb_build_object('allowed', false, 'reason', 'No such trip that you can see.'); end if;
  if t.requested_by is distinct from me then
    a := authorize('transportation.trip.schedule', 'transportation');
    if not (a ->> 'allowed')::boolean then return refuse('transportation.trip.schedule', 'The requester or Transportation cancels a trip.', t.id); end if;
  end if;
  if t.status not in ('Requested', 'Approved') then return jsonb_build_object('allowed', false, 'reason', format('%s is %s, so it is not cancelled.', t.id, lower(t.status))); end if;
  if t.status = 'Approved' and t.leaves_at <= now() then
    return jsonb_build_object('allowed', false, 'reason', format('%s has left, so it is not cancelled. Transportation records how it went.', t.id)); end if;
  if length(trim(coalesce(p_reason, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say why the trip is cancelled.'); end if;
  update tr_trips set status = 'Cancelled', cancelled_by = me, cancelled_at = now(), cancel_reason = trim(p_reason) where id = t.id;
  if t.status = 'Approved' then
    perform _publish('transportation.trip.cancelled', jsonb_build_object('trip', t.id, 'campus', t.campus, 'account', t.account, 'day', _tr_trip_day(t), 'estimate', t.estimate), null);
  end if;
  return a || jsonb_build_object('id', t.id, 'status', 'Cancelled');
end $$;

-- ------------------------------------------------------------------ the trip happened
create or replace function tr_complete_trip(p_id text, p_miles numeric, p_hours numeric, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.trip.schedule', 'transportation'); t tr_trips; d date; mile numeric; hour numeric; cost numeric; nd int; drivers jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into t from tr_trips where id = p_id for update;
  if t.id is null or t.status <> 'Approved' then return refuse('transportation.trip.schedule', 'Only an approved trip is completed.'); end if;
  if t.leaves_at > now() then return refuse('transportation.trip.schedule', 'The trip has not left yet.'); end if;
  if p_miles is null or p_miles < 0 or p_miles > 5000 then return refuse('transportation.trip.schedule', 'Miles driven is a number from 0 to 5,000, for all vehicles together.'); end if;
  if p_hours is null or p_hours <= 0 or p_hours > 500 then return refuse('transportation.trip.schedule', 'Driver hours is more than 0, for all drivers together.'); end if;
  d := _tr_trip_day(t); mile := _tr_rate('Per mile', d); hour := _tr_rate('Driver per hour', d);
  cost := round(coalesce(p_miles * mile, 0) + coalesce(p_hours * hour, 0), 2);
  select count(distinct driver) into nd from tr_trip_vehicles where trip = t.id and driver is not null;
  select coalesce(jsonb_object_agg(x.driver, round(p_hours / greatest(nd, 1), 2)), '{}') into drivers
    from (select distinct driver from tr_trip_vehicles where trip = t.id and driver is not null) x;
  update tr_trips set status = 'Completed', actual_miles = round(p_miles, 1), actual_hours = round(p_hours, 2), actual_cost = cost,
         completed_by = current_person_id(), completed_at = now(), completion_note = nullif(trim(p_note), '') where id = t.id;
  perform _publish('transportation.trip.completed', jsonb_build_object('trip', t.id, 'kind', t.kind, 'campus', t.campus, 'account', t.account, 'day', d,
          'miles', round(p_miles, 1), 'hours', round(p_hours, 2), 'per_mile', mile, 'per_hour', hour, 'cost', cost, 'estimate', t.estimate, 'drivers', drivers), null);
  return a || jsonb_build_object('id', t.id, 'status', 'Completed', 'cost', cost);
end $$;

-- ------------------------------------------------------------------ to-dos and the check card behind them
create or replace function transportation_trips_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  with t as (select * from tr_trips where status = 'Requested' and returns_at > now())
  select 'tr-trip:' || t.id || ':schedule', 'Find a bus for the trip to ' || t.destination,
         format('%s, %s: %s students and %s adults', _tr_campus_name(t.campus), _tr_when(t.leaves_at), t.students, t.adults),
         (t.leaves_at at time zone _tr_tz())::date, '#/transportation/trips'
    from t where _tr_can('transportation.trip.schedule') and not coalesce(_tr_trip_seated(t.id), false)
  union all
  select 'tr-trip:' || t.id || ':approve', 'Approve the trip to ' || t.destination,
         format('%s, %s. Asked by %s', _tr_campus_name(t.campus), _tr_when(t.leaves_at), _tr_person(t.requested_by)),
         (t.leaves_at at time zone _tr_tz())::date, '#/transportation/trips'
    from t where t.leaves_at > now() and coalesce(_tr_trip_seated(t.id), false) and _tr_trip_may_decide(t.requested_by, t.campus) and not _tr_trip_stopped(t.id)
$$;
revoke all on function transportation_trips_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'transportation.trips', 'transportation', 'transportation_trips_todo(jsonb)', 'Trips waiting on a bus or a decision');

create or replace function transportation_trips_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t tr_trips; checks jsonb; est jsonb; approve boolean := split_part(p_args ->> 'key', ':', 3) = 'approve';
begin
  select * into t from tr_trips where id = split_part(p_args ->> 'key', ':', 2);
  if t.id is null then return null; end if;
  checks := _tr_trip_checks_for_reader(_tr_trip_checks(t.id)); est := _tr_trip_estimate(t.id);
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Trip', t.id || ', ' || t.kind), jsonb_build_array('Where', t.destination),
      jsonb_build_array('When', _tr_when(t.leaves_at) || ' to ' || to_char(t.returns_at at time zone _tr_tz(), 'FMHH12:MI AM')),
      jsonb_build_array('Riders', format('%s students, %s adults', t.students, t.adults)),
      jsonb_build_array('Estimate', coalesce(_tr_money((est ->> 'amount')::numeric), 'Not set'))),
    'rec', case when approve then _review_rec(checks, 'Ready to approve', 'Review before approving', 'Not ready: something stops it')
                else _review_rec(checks, 'Every rider has a seat', 'Review the plan', 'Buses or drivers still needed') end);
end $$;
revoke all on function transportation_trips_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'transportation.trips', 'transportation', 'transportation_trips_review(jsonb)', 'A trip''s check card');

-- ------------------------------------------------------------------ the assistant: "I need a bus for a field trip"
create or replace function transportation_trip_process(p_args jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); me uuid := current_person_id();
  loc records; acct records; k text; d date; t1 time; t2 time; lv timestamptz; rt timestamptz; st int; ad int; wcn int; mi numeric;
  miss text[] := '{}'; reasons jsonb; est jsonb;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Ask for a bus for a trip', 'app', 'transportation',
      'can', me is not null and coalesce(current_level(), -1) between 1 and 5,
      'say', jsonb_build_array('bus for a field trip', 'field trip', 'need a bus', 'trip bus', 'activity bus', 'bus for a game', 'bus for the team', 'bus for a competition'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'purpose', 'label', 'What the trip is for', 'ask', 'What is the trip for?', 'kind', 'text'),
        jsonb_build_object('key', 'destination', 'label', 'Where', 'ask', 'Where is it going?', 'kind', 'text'),
        jsonb_build_object('key', 'campus_key', 'label', 'Campus', 'ask', 'Which campus does it leave from?', 'kind', 'choice'),
        jsonb_build_object('key', 'kind', 'label', 'Kind of trip', 'ask', 'Is it a field trip or an extracurricular activity?', 'kind', 'choice', 'optional', true),
        jsonb_build_object('key', 'day', 'label', 'Day', 'ask', 'What day is the trip?', 'kind', 'date'),
        jsonb_build_object('key', 'leaves', 'label', 'Leaves at', 'ask', 'What time does it leave, such as 9:00 AM?', 'kind', 'text'),
        jsonb_build_object('key', 'returns', 'label', 'Back at', 'ask', 'What time is it back, such as 2:00 PM?', 'kind', 'text'),
        jsonb_build_object('key', 'students', 'label', 'Students', 'ask', 'How many students are going?', 'kind', 'number'),
        jsonb_build_object('key', 'adults', 'label', 'Adults', 'ask', 'How many adults are going with them?', 'kind', 'number', 'optional', true),
        jsonb_build_object('key', 'wheelchair', 'label', 'Wheelchair spots', 'ask', 'How many riders need a wheelchair spot?', 'kind', 'number', 'optional', true),
        jsonb_build_object('key', 'miles', 'label', 'Round-trip miles', 'ask', 'About how many miles is it there and back?', 'kind', 'number', 'optional', true),
        jsonb_build_object('key', 'account_key', 'label', 'Budget account', 'ask', 'Which budget account pays for it?', 'kind', 'choice')));
  elsif op = 'choices' then
    return case p_args ->> 'fact'
      when 'campus_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', r.key, 'label', r.name) order by r.name), '[]')
                                from records r where r.kind = 'location' and _tr_campus_ok(r.id))
      when 'account_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', name) order by name), '[]') from records where kind = 'account_code')
      when 'kind' then '[{"value":"Field trip","label":"Field trip"},{"value":"Extracurricular","label":"Extracurricular activity"}]'::jsonb
      else '[]'::jsonb end;
  end if;
  select * into loc from records r where r.kind = 'location' and r.key = f ->> 'campus_key' and _tr_campus_ok(r.id);
  select * into acct from records where kind = 'account_code' and key = f ->> 'account_key';
  k := case when f ->> 'kind' in ('Field trip', 'Extracurricular') then f ->> 'kind' else 'Field trip' end;
  begin d := (f ->> 'day')::date; exception when others then d := null; end;
  t1 := _tr_clock_in(f ->> 'leaves'); t2 := _tr_clock_in(f ->> 'returns');
  st := _tr_int(f ->> 'students'); ad := coalesce(_tr_int(f ->> 'adults'), 0); wcn := coalesce(_tr_int(f ->> 'wheelchair'), 0); mi := _tr_num(f ->> 'miles');
  if length(trim(coalesce(f ->> 'purpose', ''))) < 3 then miss := miss || 'purpose'::text; end if;
  if length(trim(coalesce(f ->> 'destination', ''))) < 2 then miss := miss || 'destination'::text; end if;
  if loc.id is null then miss := miss || 'campus_key'::text; end if;
  if d is null then miss := miss || 'day'::text; end if;
  if t1 is null then miss := miss || 'leaves'::text; end if;
  if t2 is null then miss := miss || 'returns'::text; end if;
  if st is null or st + ad < 1 then miss := miss || 'students'::text; end if;
  if acct.id is null then miss := miss || 'account_key'::text; end if;
  f := jsonb_strip_nulls(jsonb_build_object('purpose', left(trim(f ->> 'purpose'), 200), 'destination', left(trim(f ->> 'destination'), 200),
         'campus_key', loc.key, 'kind', k, 'day', d, 'leaves', to_char(t1, 'HH24:MI'), 'returns', to_char(t2, 'HH24:MI'),
         'students', st, 'adults', ad, 'wheelchair', wcn, 'miles', mi, 'account_key', acct.key));
  if op = 'preview' then
    if cardinality(miss) > 0 then return jsonb_build_object('facts', f, 'missing', to_jsonb(miss), 'review', null); end if;
    lv := (d + t1) at time zone _tr_tz(); rt := (d + t2) at time zone _tr_tz();
    est := case when rt > lv then _tr_trip_cost(st, ad, mi, lv, rt, null) end;
    reasons := jsonb_build_array(
      case when d < _tr_today() then jsonb_build_object('name', 'When', 'ok', false, 'text', 'That day has passed.', 'fix', 'Choose today or a day ahead.')
           when rt <= lv then jsonb_build_object('name', 'When', 'ok', false, 'text', 'It comes back before it leaves.', 'fix', 'Check the times.')
           else jsonb_build_object('name', 'When', 'ok', true, 'text', to_char(d, 'FMDy, FMMon FMDD') || ', ' || to_char(t1, 'FMHH12:MI AM') || ' to ' || to_char(t2, 'FMHH12:MI AM') || '.') end,
      jsonb_build_object('name', 'Who is going', 'ok', true,
        'text', format('%s students and %s adults from %s', st, ad, loc.name) || case when wcn > 0 then format(', %s needing a wheelchair spot.', wcn) else '.' end
                || case when st >= 15 then ' With 15 or more students, they ride a school bus.' else '' end),
      case when est is null or est ->> 'amount' is null then jsonb_build_object('name', 'Estimated cost', 'ok', null, 'text', 'No estimate yet: the rates are not set.',
                  'fix', 'Transportation sets the rates. The trip can still be asked for.')
           when mi is null then jsonb_build_object('name', 'Estimated cost', 'ok', null, 'text', 'About ' || _tr_money((est ->> 'amount')::numeric) || ' for driver time, without mileage.',
                  'fix', 'Add the round-trip miles for a fuller estimate.')
           else jsonb_build_object('name', 'Estimated cost', 'ok', true,
                  'text', format('About %s for %s bus(es), charged to %s.', _tr_money((est ->> 'amount')::numeric), est ->> 'vehicles', acct.name)) end);
    return jsonb_build_object('facts', f, 'missing', '[]'::jsonb,
      'review', jsonb_build_object('facts', jsonb_build_array(jsonb_build_array('Where', f ->> 'destination'), jsonb_build_array('Budget account', acct.name)),
                                   'rec', _review_rec(reasons, 'Ready to send to Transportation', 'Review, then send', 'Not ready to send')));
  elsif op = 'submit' then
    if cardinality(miss) > 0 then return jsonb_build_object('allowed', false, 'reason', 'Still needed: ' || array_to_string(miss, ', ') || '.'); end if;
    return tr_request_trip(jsonb_build_object('campus', loc.id, 'kind', k, 'purpose', f ->> 'purpose', 'destination', f ->> 'destination', 'day', d,
             'leaves', f ->> 'leaves', 'returns', f ->> 'returns', 'students', st, 'adults', ad, 'wheelchair', wcn, 'miles', mi, 'account', acct.id));
  end if;
  return null;
end $$;
revoke all on function transportation_trip_process(jsonb) from public, anon, authenticated;
select _register_provider('process', 'transportation.trip', 'transportation', 'transportation_trip_process(jsonb)', 'Ask for a bus for a trip');

revoke all on function _tr_clock_in(text), _tr_money(numeric), _tr_vehicle_label(text, text), _tr_when(timestamptz), _tr_rate(text, date),
  _tr_trip_day(tr_trips), _tr_trip_cost(int, int, numeric, timestamptz, timestamptz, int), _tr_trip_estimate(text), _tr_trip_seated(text),
  _tr_trip_checks(text), _tr_trip_checks_for_reader(jsonb), _tr_trip_stopped(text), _tr_campus_head(uuid, uuid, uuid), _tr_trip_may_decide(uuid, uuid), _tr_trip_visible(uuid, uuid), _tr_trip_row(tr_trips) from public, anon, authenticated;

select _hand_functions_to_app();
