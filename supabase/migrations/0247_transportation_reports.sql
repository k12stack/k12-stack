-- Transportation Stack, phase 10: the State's reports and cost.
--
-- Two worksheets from the year's records, for a person to carry into the State's system. The system never files.
--
-- The Route Services Report (handbook section 4.2, due August 1 as read): for each route, its service type, the daily
-- miles on its route description, the days it ran and its average daily ridership, and the bus passes bought each
-- month. Route days are the school days on which a run of the route carried an assigned rider, plus a day a person
-- recorded as approved by the TEA State Waivers Unit (a missed instructional day or a staff development day), and never
-- more than 180 (section 6.4). Average daily ridership is the two official counts, or the two highest, from different
-- months, added and halved (6.5, 6.6); a person enters the counts. A student is counted on one route only, so a rider on
-- two routes shows on both as a look. Hazardous-area riders go with two-or-more-mile riders; the State has no separate
-- field for them.
--
-- The Operations Report (section 4.3, due December 1 as read): miles from each vehicle's odometer readings at the start
-- and the end of the year (6.8) in the four groups, rounded to whole miles. Extracurricular and cocurricular miles are the
-- completed trips' actual miles (phase 8); miles for non-school organizations and other use are entered with how they
-- were found; route-related miles are the rest. Costs are what Finance posted to function 34, Student Transportation,
-- in the fiscal year the school year starts in, by object 6100 to 6500 and by program intent. Vehicles fall in the
-- handbook's categories, regular or special program, as a person says; a van or an activity bus is suggested, a school
-- bus's type waits for a person. Which costs and miles belong to the special program is suggested and waits for a person.
--
-- Cost per mile and per rider are worked out from these records and say so. The State's rates are not stored (house rule).
-- Due dates are a person's to confirm, with what they rest on. A confirmed date comes onto the to-do list of
-- Transportation's report staff from 30 days before (a person may choose the days) until a person says it was filed in
-- the State's system. The handbook was read again on Dec 16, 2026 through quoted excerpts of a stored copy retrieved
-- Nov 5, 2026; everything it says here is guidance a person confirms.
--
-- Nothing here leaves the district. The worksheets hold counts, never a name; a route's riders open by name only one
-- route at a time, through Student Records' share, which logs the opening.

-- ------------------------------------------------------------------ what was read again
update tr_requirements set
  asks = 'The Route Services Report is due August 1. For each route it gives the route service type (regular, special, career and technical, or private), the daily mileage on the route description, the number of days the route operated and the average daily ridership; the State''s system works out total miles from the daily mileage. Hazardous-area service is reported together with two-or-more-mile service. Bus passes are reported by month in the regular program section, with the number bought and the cost of each. Route days are the days the route ran, plus missed instructional days the TEA State Waivers Unit approved while the route was in service and approved staff development days, and never more than 180. A route for a single student leaves out a day it did not run.',
  confirm = 'Guidance, read through quoted excerpts of a stored copy of the handbook. A deadline is a dated value a person confirms. The stack prepares a worksheet; a person files in the State''s system.'
 where code = 'guide.route_services_report';
update tr_requirements set
  asks = 'The Operations Report is due December 1. It gives the actual cost of student transportation by object: 6100 salaries and benefits, 6200 purchased and contracted services, 6300 supplies and materials, 6400 depreciation and other operating expenses, 6500 debt service, with the costs of each program (regular and special). Miles fall into four groups: route-related, extracurricular and cocurricular, non-school organizations, and other use, each rounded to the nearest whole mile and split between the regular and special programs. Odometer readings are taken at the beginning and the end of the year; route-related miles may be found by tracking the other three groups. A reasonable estimate is allowed only in an extraordinary case, with the method kept. Vehicles are counted by type (Type A, B, C or D school bus, passenger car, passenger van, motor bus or activity bus) and by program.',
  confirm = 'Guidance, read through quoted excerpts of a stored copy of the handbook. A deadline is a dated value a person confirms. The stack prepares a worksheet; a person files in the State''s system.'
 where code = 'guide.operations_report';
update tr_requirements set
  asks = 'Official rider counts are taken in at least two months. Average daily ridership for a route is the two counts, or the two highest, from different months, added and divided by two. A student is counted on no more than one route.',
  confirm = 'Guidance, read through quoted excerpts of a stored copy of the handbook. Confirm how counts are taken for the year in hand.'
 where code = 'guide.rider_counts';
update tr_requirements set
  asks = 'For each route the district keeps a turn-by-turn description, and for each eligible route a roster of eligible riders, the two official counts, the hazardous-area policy, odometer readings for the beginning and end of the year, and the records of bus passes bought.',
  confirm = 'Guidance, read through quoted excerpts of a stored copy of the handbook. The handbook names the local retention schedule for how long; that was not checked here.'
 where code = 'guide.records';

-- ------------------------------------------------------------------ who may do what
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('transportation.report.manage', 'Specialist', null::int, 'Transportation Specialist and above keep what the State''s reports need: counts, route days, bus passes, miles, due dates, and that a report was filed')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'transportation' where action = 'transportation.report.manage' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'transportation');

-- ------------------------------------------------------------------ tables
alter table tr_routes add column report_service text check (report_service in ('Regular', 'Special', 'Career and technical', 'Private')),
                      add column report_daily_miles numeric(6,1) check (report_daily_miles > 0 and report_daily_miles <= 500),
                      add column report_set_by uuid references people(id);
alter table tr_vehicles add column report_category text check (report_category in ('Type A', 'Type B', 'Type C', 'Type D', 'Passenger car', 'Passenger van', 'Motor bus or activity bus')),
                        add column report_program text check (report_program in ('Regular', 'Special'));

create table tr_rider_counts (
  id uuid primary key default gen_random_uuid(), route uuid not null references tr_routes(id) on delete cascade,
  counted_on date not null, riders int not null check (riders between 0 and 2000),
  counted_by uuid references people(id), entered_at timestamptz not null default now(), sample boolean not null default false
);
create table tr_report_days (
  id uuid primary key default gen_random_uuid(), day date not null,
  kind text not null check (kind in ('Missed instructional day', 'Staff development day')),
  approval text not null check (length(trim(approval)) >= 10),    -- what approved it: the State Waivers Unit's letter, as a person reads it
  entered_by uuid references people(id), entered_at timestamptz not null default now(), sample boolean not null default false
);
create table tr_bus_passes (
  id uuid primary key default gen_random_uuid(), month date not null check (extract(day from month) = 1),
  passes int not null check (passes between 0 and 100000), cost_each numeric(8,2) not null check (cost_each between 0 and 10000),
  entered_by uuid references people(id), entered_at timestamptz not null default now(), sample boolean not null default false
);
create table tr_mileage_entries (
  id uuid primary key default gen_random_uuid(), year uuid not null references school_years(id),
  grp text not null check (grp in ('Non-school organizations', 'Other use')),
  miles int not null check (miles between 0 and 10000000), method text not null check (length(trim(method)) >= 10),
  entered_by uuid references people(id), entered_at timestamptz not null default now(), sample boolean not null default false
);
create table tr_report_dates (
  id uuid primary key default gen_random_uuid(),
  report text not null check (report in ('Route Services Report', 'Operations Report')),
  due_on date not null, basis text not null check (length(trim(basis)) >= 10),
  remind_days int not null default 30 check (remind_days between 1 and 120),
  confirmed_by uuid references people(id), confirmed_at timestamptz not null default now(),
  filed_on date, filed_by uuid references people(id), filed_note text,
  sample boolean not null default false, check ((filed_on is null) = (filed_by is null))
);
select _org_table(t) from unnest(array['tr_rider_counts', 'tr_report_days', 'tr_bus_passes', 'tr_mileage_entries', 'tr_report_dates']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['tr_rider_counts', 'tr_report_days', 'tr_bus_passes', 'tr_mileage_entries', 'tr_report_dates']::regclass[]) t;
revoke select on tr_rider_counts, tr_report_days, tr_bus_passes, tr_mileage_entries, tr_report_dates from authenticated;
create unique index tr_rider_counts_day on tr_rider_counts (org_id, route, counted_on);
create unique index tr_report_days_day on tr_report_days (org_id, day);
create unique index tr_bus_passes_month on tr_bus_passes (org_id, month);
create unique index tr_mileage_entries_grp on tr_mileage_entries (org_id, year, grp);
create unique index tr_report_dates_due on tr_report_dates (org_id, report, due_on);

-- ------------------------------------------------------------------ helpers
-- The school year asked for, or the current one.
create or replace function _tr_year(p_year uuid) returns school_years language sql stable security definer set search_path = public as $$
  select * from school_years where id = coalesce(p_year, current_school_year())
$$;
create or replace function _tr_year_json(y school_years) returns jsonb language sql stable set search_path = public as $$
  select jsonb_build_object('id', y.id, 'name', y.name, 'starts_on', y.starts_on, 'ends_on', y.ends_on, 'status', y.status)
$$;
-- Each route's days counted, for all routes at once (or one): a day counts when a run of the route carried an assigned rider
-- on a school day of that run's campus. Waiver days add where the district had no school day and none of the route's campuses did.
-- Worked out as sets, not day by day, so a district of hundreds of routes reads in a moment.
create or replace function _tr_route_days(y school_years, p_route uuid default null) returns table (route uuid, counted int, waiver int)
language sql stable security definer set search_path = public as $$
  with lim as (select least(y.ends_on, _tr_today()) upto),
  runs as (select n.id, n.route, n.campus from tr_runs n where p_route is null or n.route = p_route),
  sd as (select distinct on (s.day, s.campus) s.day, s.campus, s.kind from school_days s, lim where s.day between y.starts_on and lim.upto),
  -- the instruction days of each campus a run serves; the campus's own row wins over the district's, as in is_school_day
  inst as (select c.campus, g::date d from (select distinct campus from runs) c cross join lim cross join generate_series(y.starts_on, lim.upto, interval '1 day') g
             left join sd own on own.day = g::date and own.campus = c.campus left join sd dist on dist.day = g::date and dist.campus is null
            where coalesce(own.kind, dist.kind) = 'instruction'),
  -- when each route had an assigned rider, by campus, as one set of date ranges
  cov as (select n.route, n.campus, range_agg(daterange(a.starts_on, a.ends_on, '[]')) dr
            from runs n join tr_assignments a on a.run = n.id, lim where a.starts_on <= lim.upto and (a.ends_on is null or a.ends_on >= y.starts_on)
           group by n.route, n.campus),
  counted as (select c.route, count(distinct i.d)::int c from cov c join inst i on i.campus = c.campus and i.d <@ c.dr group by c.route),
  waiver as (select c.route, count(distinct w.day)::int c from tr_report_days w join cov c on w.day <@ c.dr, lim
              where w.day between y.starts_on and lim.upto and not is_school_day(w.day, null)
                and not exists (select 1 from runs n where n.route = c.route and is_school_day(w.day, n.campus))
              group by c.route)
  select r.id, coalesce(c.c, 0), coalesce(w.c, 0) from tr_routes r left join counted c on c.route = r.id left join waiver w on w.route = r.id
   where p_route is null or r.id = p_route
$$;
-- One route's line on the Route Services worksheet.
create or replace function _tr_route_line(r tr_routes, y school_years, counted int, waiver int) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare upto date := least(y.ends_on, _tr_today()); days_ int; adr numeric; months int; riders_ uuid[]; two int; looks jsonb := '[]';
  conf int; waiting int; other_ int; miles_ numeric;
begin
  days_ := least(counted + waiver, 180);
  select count(*), sum(mx) into months, adr from (
    select max(c.riders) mx from tr_rider_counts c where c.route = r.id and c.counted_on between y.starts_on and y.ends_on
     group by date_trunc('month', c.counted_on) order by 1 desc limit 2) m;
  adr := case when months = 2 then round(adr / 2.0, 1) end;
  select coalesce(array_agg(distinct a.rider), '{}') into riders_ from tr_assignments a join tr_runs n on n.id = a.run
   where n.route = r.id and a.starts_on <= upto and (a.ends_on is null or a.ends_on >= y.starts_on);
  select count(distinct a.rider) into two from tr_assignments a join tr_runs n on n.id = a.run
   where a.rider = any (riders_) and n.route <> r.id and a.starts_on <= upto and (a.ends_on is null or a.ends_on >= y.starts_on);
  select count(*) filter (where e.state = 'Confirmed' and e.category in ('Two or more miles', 'Hazardous area')),
         count(*) filter (where e.id is null or e.state <> 'Confirmed'),
         count(*) filter (where e.state = 'Confirmed' and e.category not in ('Two or more miles', 'Hazardous area'))
    into conf, waiting, other_
    from unnest(riders_) x(rider) left join tr_eligibility e on e.rider = x.rider and e.current;
  miles_ := case when r.report_daily_miles is not null then round(days_ * r.report_daily_miles, 1) end;
  if r.report_service is null then looks := looks || to_jsonb('Say the route''s service: Regular, Special, Career and technical, or Private.'::text); end if;
  if r.report_daily_miles is null then looks := looks || to_jsonb('Enter the daily miles from the route''s turn-by-turn description.'::text); end if;
  if adr is null then looks := looks || to_jsonb('Enter official counts from two different months.'::text); end if;
  if cardinality(riders_) = 1 then looks := looks || to_jsonb('One rider rides this route. Leave out any day it did not run.'::text); end if;
  if counted + waiver > 180 then looks := looks || to_jsonb('The handbook counts no more than 180 route days.'::text); end if;
  if two > 0 then looks := looks || to_jsonb(format('%s %s another route too. The handbook counts a student on one route only.', two,
                                                     case when two = 1 then 'rider rides' else 'riders ride' end)); end if;
  if waiting > 0 then looks := looks || to_jsonb(format('%s %s eligibility is not confirmed yet.', waiting, case when waiting = 1 then 'rider''s' else 'riders''' end)); end if;
  return jsonb_build_object('route', r.id, 'name', r.name, 'active', r.active, 'sample', r.sample,
    'service', r.report_service, 'service_state', case when r.report_service is null then 'Pause and confirm' else 'Confirmed' end,
    'daily_miles', r.report_daily_miles, 'days', days_, 'days_counted', counted + waiver, 'waiver_days', waiver, 'miles', miles_,
    'adr', adr, 'adr_state', case when adr is null then 'Pause and confirm' else 'Worked out' end,
    'counts', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'counted_on', c.counted_on, 'riders', c.riders) order by c.counted_on), '[]')
                 from tr_rider_counts c where c.route = r.id and c.counted_on between y.starts_on and y.ends_on),
    'riders', cardinality(riders_), 'on_two_routes', two,
    'eligibility', jsonb_build_object('confirmed', conf, 'waiting', waiting, 'other', other_), 'looks', looks);
end $$;
create or replace function _tr_route_lines(y school_years) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(_tr_route_line(r, y, d.counted, d.waiver) order by r.name), '[]') from tr_routes r join _tr_route_days(y) d on d.route = r.id
   where r.active or exists (select 1 from tr_runs n join tr_assignments a on a.run = n.id where n.route = r.id and a.starts_on <= y.ends_on and (a.ends_on is null or a.ends_on >= y.starts_on))
$$;
-- The fiscal year the school year starts in.
create or replace function _tr_fiscal(y school_years) returns daterange language sql stable security definer set search_path = public as $$
  with m as (select coalesce(setting_num('fiscal_year_start_month')::int, 7) m)
  select daterange(make_date(extract(year from y.starts_on)::int - case when extract(month from y.starts_on) < m.m then 1 else 0 end, m.m, 1),
                   (make_date(extract(year from y.starts_on)::int - case when extract(month from y.starts_on) < m.m then 1 else 0 end, m.m, 1) + interval '1 year')::date, '[)')
    from m
$$;
create or replace function _tr_suggest_category(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind when 'Passenger car' then 'Passenger car' when 'Passenger van' then 'Passenger van'
                     when 'Motor bus' then 'Motor bus or activity bus' when 'School activity bus' then 'Motor bus or activity bus'
                     when 'Multifunction school activity bus' then 'Motor bus or activity bus' end
$$;
create or replace function _tr_report_says() returns text language sql immutable set search_path = public as $$
  select 'Worksheets from this year''s records, for a person to carry into the State''s system. The system does not file. '
      || 'Every figure here, cost per mile and per rider included, is worked out from the records: check before using. Pause and confirm marks what a person still has to say.'
$$;
revoke all on function _tr_year(uuid), _tr_route_days(school_years, uuid), _tr_route_line(tr_routes, school_years, int, int), _tr_route_lines(school_years),
                       _tr_fiscal(school_years) from public, anon, authenticated;

-- ------------------------------------------------------------------ what a person enters
create or replace function tr_set_route_report(p_route uuid, p_service text, p_daily_miles numeric) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.report.manage', 'transportation'); act text := 'transportation.report.manage';
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from tr_routes where id = p_route) then return refuse(act, 'No such route.'); end if;
  if p_service is not null and p_service not in ('Regular', 'Special', 'Career and technical', 'Private') then
    return refuse(act, 'A route''s service is Regular, Special, Career and technical, or Private.'); end if;
  if p_daily_miles is not null and (p_daily_miles <= 0 or p_daily_miles > 500) then
    return refuse(act, 'Daily miles, from the route''s description, are more than 0 and at most 500.'); end if;
  update tr_routes set report_service = p_service, report_daily_miles = round(p_daily_miles, 1), report_set_by = current_person_id() where id = p_route;
  perform write_audit(act, 'Allowed', p_route::text);
  return a || jsonb_build_object('id', p_route);
end $$;

create or replace function tr_record_rider_count(p_route uuid, p_counted_on date, p_riders int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.report.manage', 'transportation'); act text := 'transportation.report.manage'; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from tr_routes where id = p_route) then return refuse(act, 'No such route.'); end if;
  if p_counted_on is null or p_counted_on > _tr_today() then return refuse(act, 'A count is for a day that has come.'); end if;
  if p_riders is null or p_riders not between 0 and 2000 then return refuse(act, 'A count is the number of riders, 0 or more.'); end if;
  insert into tr_rider_counts (route, counted_on, riders, counted_by) values (p_route, p_counted_on, p_riders, current_person_id())
    on conflict (org_id, route, counted_on) do update set riders = excluded.riders, counted_by = excluded.counted_by, entered_at = now()
    returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_remove_rider_count(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.report.manage', 'transportation');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  delete from tr_rider_counts where id = p_id;
  if not found then return refuse('transportation.report.manage', 'No such count.'); end if;
  return a || jsonb_build_object('id', p_id);
end $$;

create or replace function tr_save_waiver_day(p_day date, p_kind text, p_approval text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.report.manage', 'transportation'); act text := 'transportation.report.manage'; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind is null or p_kind not in ('Missed instructional day', 'Staff development day') then
    return refuse(act, 'A waiver day is a missed instructional day or a staff development day.'); end if;
  if p_day is null then return refuse(act, 'Say the day.'); end if;
  if length(trim(coalesce(p_approval, ''))) < 10 then
    return refuse(act, 'Say what approved it, such as the State Waivers Unit''s letter and its date.'); end if;
  if is_school_day(p_day, null) then return refuse(act, 'That is a school day on the calendar, so it already counts. A waiver day is one the calendar does not hold.'); end if;
  insert into tr_report_days (day, kind, approval, entered_by) values (p_day, p_kind, trim(p_approval), current_person_id())
    on conflict (org_id, day) do update set kind = excluded.kind, approval = excluded.approval, entered_by = excluded.entered_by, entered_at = now()
    returning id into id_;
  perform write_audit(act, 'Allowed', id_::text);
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_remove_waiver_day(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.report.manage', 'transportation');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  delete from tr_report_days where id = p_id;
  if not found then return refuse('transportation.report.manage', 'No such day.'); end if;
  return a || jsonb_build_object('id', p_id);
end $$;

create or replace function tr_save_bus_passes(p_month date, p_passes int, p_cost_each numeric) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.report.manage', 'transportation'); act text := 'transportation.report.manage'; id_ uuid; m date := date_trunc('month', p_month)::date;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if m is null or m > _tr_today() then return refuse(act, 'Bus passes are for a month that has come.'); end if;
  if p_passes is null or p_passes not between 0 and 100000 then return refuse(act, 'Say how many passes were bought, 0 or more.'); end if;
  if p_cost_each is null or p_cost_each < 0 or p_cost_each > 10000 then return refuse(act, 'Say what each pass cost, $0 or more.'); end if;
  insert into tr_bus_passes (month, passes, cost_each, entered_by) values (m, p_passes, round(p_cost_each, 2), current_person_id())
    on conflict (org_id, month) do update set passes = excluded.passes, cost_each = excluded.cost_each, entered_by = excluded.entered_by, entered_at = now()
    returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_save_other_miles(p_year uuid, p_group text, p_miles int, p_method text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.report.manage', 'transportation'); act text := 'transportation.report.manage'; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from school_years where id = p_year) then return refuse(act, 'Choose the school year.'); end if;
  if p_group is null or p_group not in ('Non-school organizations', 'Other use') then
    return refuse(act, 'Miles entered here are for non-school organizations or other use. Route-related miles are worked out from the odometer, and trip miles come from completed trips.'); end if;
  if p_miles is null or p_miles not between 0 and 10000000 then return refuse(act, 'Miles are a whole number, 0 or more.'); end if;
  if length(trim(coalesce(p_method, ''))) < 10 then return refuse(act, 'Say how the miles were found, such as odometer readings before and after each use.'); end if;
  insert into tr_mileage_entries (year, grp, miles, method, entered_by) values (p_year, p_group, p_miles, trim(p_method), current_person_id())
    on conflict (org_id, year, grp) do update set miles = excluded.miles, method = excluded.method, entered_by = excluded.entered_by, entered_at = now()
    returning id into id_;
  perform write_audit(act, 'Allowed', id_::text);
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_set_vehicle_report(p_vehicle uuid, p_category text, p_program text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.report.manage', 'transportation'); act text := 'transportation.report.manage';
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from tr_vehicles where id = p_vehicle) then return refuse(act, 'No such vehicle.'); end if;
  if p_category is not null and p_category not in ('Type A', 'Type B', 'Type C', 'Type D', 'Passenger car', 'Passenger van', 'Motor bus or activity bus') then
    return refuse(act, 'Choose a type the handbook names: Type A, B, C or D, passenger car, passenger van, or motor bus or activity bus.'); end if;
  if p_program is not null and p_program not in ('Regular', 'Special') then return refuse(act, 'A vehicle''s program is Regular or Special.'); end if;
  update tr_vehicles set report_category = p_category, report_program = p_program where id = p_vehicle;
  return a || jsonb_build_object('id', p_vehicle);
end $$;

create or replace function tr_confirm_report_date(p_report text, p_due_on date, p_basis text, p_remind_days int default 30, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.report.manage', 'transportation'); act text := 'transportation.report.manage'; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_report is null or p_report not in ('Route Services Report', 'Operations Report') then return refuse(act, 'Choose the Route Services Report or the Operations Report.'); end if;
  if p_due_on is null then return refuse(act, 'Say the due date.'); end if;
  if length(trim(coalesce(p_basis, ''))) < 10 then return refuse(act, 'Say what the date rests on, such as the handbook for the year or the agency''s notice.'); end if;
  if coalesce(p_remind_days, 30) not between 1 and 120 then return refuse(act, 'Remind from 1 to 120 days before.'); end if;
  if p_id is not null then
    -- A correction: the date still waiting to be filed moves, so no second reminder is left behind.
    if exists (select 1 from tr_report_dates where report = p_report and due_on = p_due_on and id <> p_id) then
      return refuse(act, 'That report already has that date.'); end if;
    update tr_report_dates set due_on = p_due_on, basis = trim(p_basis), remind_days = coalesce(p_remind_days, 30), confirmed_by = current_person_id(), confirmed_at = now(), sample = false
      where id = p_id and report = p_report and filed_on is null returning id into id_;
    if id_ is null then return refuse(act, 'That date is not waiting to be filed.'); end if;
  else
    insert into tr_report_dates (report, due_on, basis, remind_days, confirmed_by) values (p_report, p_due_on, trim(p_basis), coalesce(p_remind_days, 30), current_person_id())
      on conflict (org_id, report, due_on) do update set basis = excluded.basis, remind_days = excluded.remind_days, confirmed_by = excluded.confirmed_by, confirmed_at = now()
      returning id into id_;
  end if;
  perform write_audit(act, 'Allowed', id_::text);
  return a || jsonb_build_object('id', id_);
end $$;

-- A person says the report was filed in the State's system. Nothing is sent from here.
create or replace function tr_mark_report_filed(p_id uuid, p_filed_on date, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.report.manage', 'transportation'); act text := 'transportation.report.manage';
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_filed_on is null or p_filed_on > _tr_today() then return refuse(act, 'Say the day it was filed. It is a day that has come.'); end if;
  update tr_report_dates set filed_on = p_filed_on, filed_by = current_person_id(), filed_note = nullif(trim(p_note), '') where id = p_id and filed_on is null;
  if not found then return refuse(act, 'That date is not waiting to be filed.'); end if;
  perform write_audit(act, 'Allowed', p_id::text);
  return a || jsonb_build_object('id', p_id);
end $$;

-- ------------------------------------------------------------------ the worksheets
create or replace function tr_route_services(p_year uuid default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare y school_years := _tr_year(p_year); lines jsonb;
begin
  if not _tr_can('transportation.view') then return jsonb_build_object('allowed', false, 'reason', 'The State report worksheets are for Transportation office staff.'); end if;
  if y.id is null then return jsonb_build_object('allowed', false, 'reason', 'No school year is set up. Student Records sets the year.'); end if;
  lines := _tr_route_lines(y);
  return jsonb_build_object('allowed', true, 'year', _tr_year_json(y), 'can_manage', _tr_can('transportation.report.manage'),
    'rule', _tr_rule('guide.route_services_report'), 'counts_rule', _tr_rule('guide.rider_counts'), 'says', _tr_report_says(),
    'routes', lines,
    'totals', jsonb_build_object('routes', jsonb_array_length(lines),
      'days', (select coalesce(sum((x ->> 'days')::int), 0) from jsonb_array_elements(lines) x),
      'miles', (select round(sum((x ->> 'miles')::numeric), 1) from jsonb_array_elements(lines) x),
      'adr', (select sum((x ->> 'adr')::numeric) from jsonb_array_elements(lines) x),
      'waiting', (select count(*) from jsonb_array_elements(lines) x where jsonb_array_length(x -> 'looks') > 0)),
    'waiver_days', (select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'day', w.day, 'kind', w.kind, 'approval', w.approval, 'entered_by', _tr_person(w.entered_by)) order by w.day), '[]')
                      from tr_report_days w where w.day between y.starts_on and y.ends_on),
    'bus_passes', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'month', b.month, 'passes', b.passes, 'cost_each', b.cost_each,
                     'total', round(b.passes * b.cost_each, 2)) order by b.month), '[]')
                     from tr_bus_passes b where b.month between date_trunc('month', y.starts_on)::date and y.ends_on));
end $$;

create or replace function tr_operations(p_year uuid default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare y school_years := _tr_year(p_year); upto date; fy daterange; rfrom date; veh jsonb; lines jsonb; total int; trips int; nonschool int; other int; costs jsonb; cost numeric;
  special numeric; adr numeric; special_miles numeric; looks jsonb := '[]';
begin
  if not _tr_can('transportation.view') then return jsonb_build_object('allowed', false, 'reason', 'The State report worksheets are for Transportation office staff.'); end if;
  if y.id is null then return jsonb_build_object('allowed', false, 'reason', 'No school year is set up. Student Records sets the year.'); end if;
  fy := _tr_fiscal(y); lines := _tr_route_lines(y);
  -- A year's odometer readings run over the summers at both ends: from the day after last year ended (the fiscal year's
  -- first day when there is no last year) to the day before next year starts, and no later than today. A summer reading
  -- is both the end of one year and the start of the next, as the odometer is.
  rfrom := coalesce((select max(s.ends_on) + 1 from school_years s where s.ends_on < y.starts_on), least(y.starts_on, lower(fy)));
  upto := least(coalesce((select min(s.starts_on) - 1 from school_years s where s.starts_on > y.ends_on), greatest(y.ends_on, upper(fy) - 1)), _tr_today());
  with rd as (
    select v.*, (select g.id from tr_vehicle_readings g where g.vehicle = v.id and g.odometer is not null and g.day between rfrom and upto order by g.day, g.at limit 1) bid,
           (select g.odometer from tr_vehicle_readings g where g.vehicle = v.id and g.odometer is not null and g.day between rfrom and upto order by g.day, g.at limit 1) bo,
           (select g.id from tr_vehicle_readings g where g.vehicle = v.id and g.odometer is not null and g.day between rfrom and upto order by g.day desc, g.at desc limit 1) eid,
           (select g.odometer from tr_vehicle_readings g where g.vehicle = v.id and g.odometer is not null and g.day between rfrom and upto order by g.day desc, g.at desc limit 1) eo,
           exists (select 1 from tr_vehicle_readings g where g.vehicle = v.id and g.correction and g.day between rfrom and upto) corr,
           (select case when bool_and(r.report_service = 'Special') then 'Special' when bool_or(r.report_service = 'Special') then null else 'Regular' end
              from tr_routes r where r.vehicle = v.id and r.report_service is not null) prog
      from tr_vehicles v),
  vv as (
    select rd.*, case when bid is not null and eid is not null and bid <> eid then eo - bo end miles from rd)
  select coalesce(jsonb_agg(jsonb_build_object('vehicle', id, 'label', _tr_vehicle_label(kind, number), 'kind', kind, 'status', status, 'sample', sample,
           'begin', case when bid is not null and bid <> eid then bo end, 'end', case when eid is not null and bid <> eid then eo end, 'miles', miles,
           'category', coalesce(report_category, _tr_suggest_category(kind)),
           'category_state', case when report_category is not null then 'Confirmed' when _tr_suggest_category(kind) is not null then 'Suggested' else 'Pause and confirm' end,
           'program', coalesce(report_program, prog),
           'program_state', case when report_program is not null then 'Confirmed' when prog is not null then 'Suggested' else 'Pause and confirm' end,
           'looks', (select coalesce(jsonb_agg(l), '[]') from unnest(array[
              case when miles is null then 'Needs a reading at the start of the year and one at the end.' end,
              case when corr then 'A corrected reading falls in the year. Check the miles.' end,
              case when miles < 0 then 'The last reading is less than the first. Check the readings.' end,
              case when report_category is null and _tr_suggest_category(kind) is null then 'Say the bus''s type, A to D.' end]) l where l is not null))
         order by number), '[]'),
         coalesce(sum(miles) filter (where miles > 0), 0)
    into veh, total from vv;
  select coalesce(round(sum(t.actual_miles)), 0) into trips from tr_trips t
   where t.status = 'Completed' and _tr_trip_day(t) between y.starts_on and y.ends_on;
  select coalesce(sum(miles) filter (where grp = 'Non-school organizations'), 0), coalesce(sum(miles) filter (where grp = 'Other use'), 0)
    into nonschool, other from tr_mileage_entries where year = y.id;
  with l as (
    select r.data -> 'fasrg' ->> 'object' obj, r.data -> 'fasrg' ->> 'pic' pic, jl.debit - jl.credit amt
      from journal_lines jl join journal_entries e on e.id = jl.entry join records r on r.id = jl.account
     where journal_in_books(e.status) and fy @> e.entry_date and r.data -> 'fasrg' ->> 'function' = '34' and (r.data -> 'fasrg' ->> 'object') ~ '^6[1-5]')
  select jsonb_build_object(
      'total', coalesce(sum(amt), 0),
      'by_object', (select coalesce(jsonb_agg(jsonb_build_object('code', o.code, 'name', o.name, 'amount', coalesce((select sum(amt) from l where left(l.obj, 2) = left(o.code, 2)), 0)) order by o.code), '[]')
                      from (values ('6100', 'Salaries and benefits'), ('6200', 'Purchased and contracted services'), ('6300', 'Supplies and materials'),
                                   ('6400', 'Depreciation and other operating expenses'), ('6500', 'Debt service')) o(code, name)),
      'by_program', (select coalesce(jsonb_agg(jsonb_build_object('pic', p.pic, 'name', (select i.name from fasrg_program_intents i where p.pic ~ '^\d+$' and p.pic::int between i.low and i.high order by i.edition desc limit 1),
                       'amount', p.amt) order by p.pic), '[]')
                       from (select coalesce(pic, '') pic, sum(amt) amt from l group by 1) p),
      'special_suggested', coalesce(sum(amt) filter (where pic = '23'), 0),
      'from', lower(fy), 'to', upper(fy) - 1)
    into costs from l;
  cost := (costs ->> 'total')::numeric; special := (costs ->> 'special_suggested')::numeric;
  select sum((x ->> 'adr')::numeric), sum((x ->> 'miles')::numeric) filter (where x ->> 'service' = 'Special') into adr, special_miles from jsonb_array_elements(lines) x;
  if total - trips - nonschool - other < 0 then looks := looks || to_jsonb('The other groups add up to more than the odometer miles. Check the readings and the entries.'::text); end if;
  if exists (select 1 from jsonb_array_elements(veh) v where v ->> 'miles' is null) then looks := looks || to_jsonb('Some vehicles have no miles yet: each needs a reading at the start of the year and one at the end.'::text); end if;
  return jsonb_build_object('allowed', true, 'year', _tr_year_json(y), 'can_manage', _tr_can('transportation.report.manage'),
    'rule', _tr_rule('guide.operations_report'), 'says', _tr_report_says(), 'looks', looks,
    'vehicles', veh,
    'fleet', (select coalesce(jsonb_agg(jsonb_build_object('category', c, 'regular', rg, 'special', sp, 'not_said', ns) order by c), '[]') from (
                select coalesce(v ->> 'category', 'Type not said') c, count(*) filter (where v ->> 'program' = 'Regular') rg,
                       count(*) filter (where v ->> 'program' = 'Special') sp, count(*) filter (where v ->> 'program' is null) ns
                  from jsonb_array_elements(veh) v where v ->> 'status' is distinct from 'Retired' group by 1) f),
    'miles', jsonb_build_object('total', total, 'trips', trips, 'non_school', nonschool, 'other', other, 'route_related', total - trips - nonschool - other,
       'entries', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'group', m.grp, 'miles', m.miles, 'method', m.method, 'entered_by', _tr_person(m.entered_by)) order by m.grp), '[]')
                     from tr_mileage_entries m where m.year = y.id),
       'route_description', (select coalesce(jsonb_object_agg(s, mi), '{}') from (select coalesce(x ->> 'service', 'Not said') s, round(sum((x ->> 'miles')::numeric), 1) mi
                               from jsonb_array_elements(lines) x where x ->> 'miles' is not null group by 1) q)),
    'costs', costs,
    'per_mile', case when total > 0 then round(cost / total, 2) end,
    'per_rider', case when adr > 0 then round(cost / adr, 2) end,
    'special_per_mile', case when special_miles > 0 and special > 0 then round(special / special_miles, 2) end);
end $$;

create or replace function tr_reports(p_year uuid default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare y school_years := _tr_year(p_year);
begin
  if not _tr_can('transportation.view') then return jsonb_build_object('allowed', false, 'reason', 'The State report worksheets are for Transportation office staff.'); end if;
  return jsonb_build_object('allowed', true, 'can_manage', _tr_can('transportation.report.manage'), 'says', _tr_report_says(),
    'year', case when y.id is not null then _tr_year_json(y) end,
    'years', (select coalesce(jsonb_agg(_tr_year_json(s) order by s.starts_on desc), '[]') from school_years s),
    'dates', (select coalesce(jsonb_agg(x order by x ->> 'report', x ->> 'due_on'), '[]') from (
       select jsonb_build_object('id', d.id, 'report', d.report, 'due_on', d.due_on, 'basis', d.basis, 'remind_days', d.remind_days,
                'confirmed_by', _tr_person(d.confirmed_by), 'confirmed_at', d.confirmed_at, 'filed_on', d.filed_on, 'filed_by', _tr_person(d.filed_by),
                'filed_note', d.filed_note, 'state', case when d.filed_on is not null then 'Filed' else 'Confirmed' end) x
         from tr_report_dates d where d.filed_on is null or d.filed_on >= _tr_today() - 400
       union all
       select jsonb_build_object('report', h.report, 'due', h.due, 'state', 'Pause and confirm', 'rule', _tr_rule(h.code))
         from (values ('Route Services Report', 'August 1', 'guide.route_services_report'), ('Operations Report', 'December 1', 'guide.operations_report')) h(report, due, code)
        where not exists (select 1 from tr_report_dates d where d.report = h.report and d.filed_on is null)) q));
end $$;

-- One route's runs and riders, by name, through Student Records' share (logged there).
create or replace function tr_report_route(p_route uuid, p_year uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare y school_years := _tr_year(p_year); r tr_routes; upto date; ids uuid[]; names jsonb;
begin
  if not _tr_can('transportation.view') then return jsonb_build_object('allowed', false, 'reason', 'The State report worksheets are for Transportation office staff.'); end if;
  select * into r from tr_routes where id = p_route;
  if r.id is null or y.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such route or school year.'); end if;
  upto := least(y.ends_on, _tr_today());
  select coalesce(array_agg(distinct s.student), '{}') into ids from tr_assignments a join tr_runs n on n.id = a.run join tr_riders s on s.id = a.rider
   where n.route = r.id and a.starts_on <= upto and (a.ends_on is null or a.ends_on >= y.starts_on);
  names := _tr_student_names(ids);
  return jsonb_build_object('allowed', true, 'year', _tr_year_json(y), 'line', (select _tr_route_line(r, y, d.counted, d.waiver) from _tr_route_days(y, r.id) d),
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('run', n.id, 'name', n.name, 'direction', n.direction, 'campus_name', _tr_campus_name(n.campus), 'active', n.active,
               'riders', (select coalesce(jsonb_agg(jsonb_build_object('rider', a.rider, 'name', coalesce(names ->> s.student::text, 'Name not shared'),
                            'starts_on', greatest(a.starts_on, y.starts_on), 'ends_on', a.ends_on) order by names ->> s.student::text, a.starts_on), '[]')
                            from tr_assignments a join tr_riders s on s.id = a.rider
                           where a.run = n.id and a.starts_on <= upto and (a.ends_on is null or a.ends_on >= y.starts_on))) order by n.direction desc, n.name), '[]')
               from tr_runs n where n.route = r.id));
end $$;

-- ------------------------------------------------------------------ the reminder on the to-do list
create or replace function transportation_reports_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'tr-report:' || d.id, d.report || ' due ' || to_char(d.due_on, 'FMMonth FMDD'),
         'The worksheet is on State reports. A person files it in the State''s system, then marks it filed here.',
         d.due_on, '#/transportation/state-reports'
    from tr_report_dates d
   where d.filed_on is null and _tr_today() >= d.due_on - d.remind_days and _tr_can('transportation.report.manage')
$$;
revoke all on function transportation_reports_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'transportation.reports', 'transportation', 'transportation_reports_todo(jsonb)', 'State report due dates a person confirmed');

select _hand_functions_to_app();
