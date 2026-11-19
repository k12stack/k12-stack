-- K12 Stack build step 3c: Facility Rentals stack (community use of facilities), ported from FacilityLink.
-- Board policy GKD (LOCAL), nonschool use of facilities. District use comes first (blackouts), every booking
-- needs a verified organization with current insurance, and fees can be waived only with a public purpose
-- (Tex. Const. art. III, sec. 52 bars gifts of public property).
--
-- Renters are outside people. They get accounts of their own (renter_accounts), not staff records, so every
-- staff policy (current_level() between 1 and 5) already shuts them out. Renters see only their own
-- organization's bookings, quotes, payments and comments, and other bookings only as busy times.

create extension if not exists btree_gist with schema extensions;

-- ===========================================================================
-- 0. Wiring into Core, Facilities and Finance
-- ===========================================================================
insert into stacks (id, name) values ('rentals', 'Facility Rentals');

update settings set value = value || '{"rentals":"facility_rentals"}' where key = 'departments';
insert into settings (key, value, basis) values
  ('rental_min_notice_days', '7', 'Requests must come at least this many days ahead. Default; set to match GKD (LOCAL).'),
  ('rental_hvac_lead_minutes', '60', 'HVAC starts this many minutes before an event and stops at its end (FacilityLink default).'),
  ('rental_setup_lead_minutes', '60', 'Setup work is due this many minutes before an event starts.'),
  ('rental_layouts', '["Banquet","Theater","Classroom","Reception","Boardroom","As is"]', 'Room layouts renters can ask for.'),
  ('rental_layout_rates', '{"table":3,"chair":0.5}', 'Per table and per chair set up (FacilityLink default).'),
  ('rental_revenue_account', 'null', 'Account code key (Core record) that rental fees post to. Set by the CFO.'),
  ('district_timezone', '"America/Chicago"', 'Time zone for times shown in work orders and notices.');

-- Work orders: a kind for event setup
alter table work_orders drop constraint work_orders_kind_check;
alter table work_orders add constraint work_orders_kind_check
  check (kind in ('Corrective','Preventive','Inspection follow-up','Event setup'));

-- Ledger: rental money in and deposits back out
alter table ledger drop constraint ledger_kind_check;
alter table ledger add constraint ledger_kind_check
  check (kind in ('encumbrance','liquidation','expense','revenue','refund'));

-- Core fix: check_authority treated a null in the creator list as excluding every approver.
create or replace function check_authority(
  p_person uuid, p_action text, p_department text default null,
  p_amount numeric default null, p_creators uuid[] default '{}')
returns text language plpgsql stable security definer set search_path = public as $$
declare lvl int; via uuid; thr numeric := board_threshold(); lim numeric;
begin
  -- A creator list may hold nulls (e.g. work a renter started): drop them, or "<> all" excludes every approver
  p_creators := array_remove(coalesce(p_creators, '{}'), null);
  select level into lvl from people where id = p_person and active;
  if lvl is null then return 'You are not an active user.'; end if;

  if p_action like 'system.%' then
    if lvl = 6 then return null; end if;
    return 'Only the System Architect can change system structure.';
  end if;
  if lvl = 6 then return 'The System Architect can''t approve district actions.'; end if;

  if p_person = any(coalesce(p_creators, '{}')) then
    return 'No one approves their own work, and whoever creates a vendor or employee record can''t pay it.';
  end if;

  if not exists (select 1 from authority_rules where action = p_action) then
    return format('No approver list is set for %s.', p_action);
  end if;

  -- The person, or someone who delegated this action to them (delegator must also qualify)
  select c.who into via
  from (
    select p_person as who, 0 as pref
    union all
    select d.from_person, 1 from delegations d
    where d.to_person = p_person and (d.action is null or d.action = p_action)
      and current_date between d.starts and d.ends
  ) c
  join people pp on pp.id = c.who and pp.active and pp.level < 6
  where c.who <> all(coalesce(p_creators, '{}'))
    and exists (
      select 1 from authority_rules r
      where r.action = p_action and (
           r.person_id = c.who
        or (r.level_min is not null and pp.level >= r.level_min)
        or (r.role_min is not null and (chief_over(c.who, p_department)
              or person_rank(c.who, p_department) >= role_rank((select base from roles where name = r.role_min))))))
  order by c.pref
  limit 1;

  if via is null then return format('You are not on the approver list for %s.', p_action); end if;

  if p_amount is not null then
    if p_amount >= thr then
      return format('Amounts of $%s or more need board approval (CH(LOCAL)).', to_char(thr, 'FM999,999,999,990'));
    end if;
    lim := approval_limit(via, p_department);
    if p_amount > lim then
      return format('$%s is over the approval limit of $%s.', to_char(p_amount, 'FM999,999,999,990.00'), to_char(lim, 'FM999,999,999,990.00'));
    end if;
  end if;
  return null;
end $$;

-- ===========================================================================
-- 1. Renters and organizations
-- ===========================================================================
create table rental_orgs (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  status text not null default 'Pending' check (status in ('Pending','Verified','Suspended')),
  rate_class text not null default 'Nonprofit' check (rate_class in ('District partner','Nonprofit','Commercial')),
  insurance_expires date,
  insurance_doc uuid references documents(id),
  verified_by uuid references people(id),
  verified_at timestamptz,
  note text,
  created_at timestamptz not null default now()
);

create table renter_accounts (
  auth_user_id uuid primary key references auth.users(id) on delete cascade,
  org uuid not null references rental_orgs(id),
  name text not null,
  email text not null,
  phone text,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create or replace function current_renter_org() returns uuid
language sql stable security definer set search_path = public as $$
  select org from renter_accounts where auth_user_id = auth.uid() and active
$$;

-- ===========================================================================
-- 2. Venues, equipment, blackouts
-- ===========================================================================
create table venues (
  id uuid primary key default gen_random_uuid(),
  location uuid not null references records(id),      -- the campus (Core location record)
  name text not null,                                  -- 'Main gym'
  kind text not null,                                  -- Gym, Cafeteria, Auditorium, Field, Classroom, Library
  capacity int not null check (capacity > 0),
  rates jsonb not null,                                -- per hour by rate class: {"District partner":0,"Nonprofit":50,"Commercial":120}
  deposit numeric(10,2) not null default 100,
  custodial_rate numeric(10,2) not null default 40,    -- per hour, event time plus one hour
  hvac_zone text,                                      -- building automation (WebCTRL) zone id
  active boolean not null default true,
  unique (location, name)
);

create table rental_equipment (
  id text primary key,
  name text not null,
  rate numeric(10,2) not null check (rate >= 0),
  unit text not null check (unit in ('flat','hour'))
);
insert into rental_equipment (id, name, rate, unit) values
  ('projector','Projector',25,'flat'), ('mic','Microphone',20,'flat'), ('pa','PA system',50,'flat'),
  ('podium','Podium',10,'flat'), ('stage','Stage riser',75,'flat');

-- District use comes first: testing days, school events, closures
create table rental_blackouts (
  id uuid primary key default gen_random_uuid(),
  venue uuid references venues(id),                    -- null = every venue at the location (or district-wide)
  location uuid references records(id),                -- null with venue null = district-wide
  during tstzrange not null,
  reason text not null,
  created_by uuid references people(id)
);
create index on rental_blackouts using gist (during);

-- ===========================================================================
-- 3. Reservations, payments, comments
-- ===========================================================================
create sequence res_seq start 5000;

create table reservations (
  id text primary key default 'RES-' || nextval('res_seq'),
  org uuid not null references rental_orgs(id),
  venue uuid not null references venues(id),
  series uuid,                                         -- shared by the dates of a recurring request
  event_name text not null,
  description text,
  attendance int not null check (attendance > 0),
  during tstzrange not null check (not isempty(during)),
  layout text not null default 'As is',
  tables_needed int not null default 0 check (tables_needed >= 0),
  chairs_needed int not null default 0 check (chairs_needed >= 0),
  equipment jsonb not null default '{}',               -- {"projector":1,"mic":2}
  quote jsonb not null,                                -- {"rent":…,"equipment":…,"layout":…,"custodial":…,"deposit":…,"total":…}
  waived numeric(10,2) not null default 0,
  waiver_reason text,
  status text not null default 'Requested'
    check (status in ('Requested','Approved','Denied','Cancelled','Completed')),
  status_reason text,
  requested_by_renter uuid references auth.users(id),
  requested_by_staff uuid references people(id),
  decided_by uuid references people(id),
  decided_at timestamptz,
  damage numeric(10,2),
  trace bigint references events(id),
  created_at timestamptz not null default now(),
  -- No two approved bookings of a venue overlap
  constraint reservations_no_overlap exclude using gist (venue with =, during with &&) where (status = 'Approved')
);
create index on reservations (org);

create table rental_payments (
  id bigserial primary key,
  reservation text not null references reservations(id),
  amount numeric(10,2) not null check (amount > 0),
  method text not null check (method in ('Check','ACH','Card (processor)','Cash','Purchase order')),
  reference text,                                       -- check number or processor receipt id. Never card numbers.
  received_by uuid references people(id),
  received_at timestamptz not null default now()
);

create table reservation_comments (
  id bigserial primary key,
  reservation text not null references reservations(id),
  author_staff uuid references people(id),
  author_renter uuid references auth.users(id),
  body text not null check (length(body) between 1 and 2000),
  created_at timestamptz not null default now(),
  check ((author_staff is null) <> (author_renter is null))
);

-- Facilities: HVAC run times for building automation (WebCTRL) to pick up
create table hvac_schedule (
  id bigserial primary key,
  reservation text references reservations(id),
  zone text not null,
  on_at timestamptz not null,
  off_at timestamptz not null,
  status text not null default 'Scheduled' check (status in ('Scheduled','Sent','Cancelled')),
  check (off_at > on_at)
);

-- Money owed and paid per booking
create or replace view reservation_balances with (security_invoker = true) as
  select r.id as reservation, r.org, (r.quote ->> 'total')::numeric - r.waived as due,
         coalesce((select sum(amount) from rental_payments p where p.reservation = r.id), 0) as paid,
         (r.quote ->> 'total')::numeric - r.waived - coalesce((select sum(amount) from rental_payments p where p.reservation = r.id), 0) as balance
  from reservations r;

create or replace view rental_revenue with (security_invoker = true) as
  select v.location, v.name as venue, date_trunc('month', lower(r.during))::date as month,
         count(*) as bookings, sum((r.quote ->> 'total')::numeric - r.waived) as billed,
         sum(extract(epoch from upper(r.during) - lower(r.during)) / 3600)::numeric(10,1) as hours
  from reservations r join venues v on v.id = r.venue
  where r.status in ('Approved','Completed') group by 1, 2, 3;

-- ===========================================================================
-- 4. Read access
-- ===========================================================================
alter table rental_orgs enable row level security;
alter table renter_accounts enable row level security;
alter table venues enable row level security;
alter table rental_equipment enable row level security;
alter table rental_blackouts enable row level security;
alter table reservations enable row level security;
alter table rental_payments enable row level security;
alter table reservation_comments enable row level security;
alter table hvac_schedule enable row level security;

create policy orgs_staff on rental_orgs for select to authenticated using (current_level() between 1 and 5);
create policy orgs_own on rental_orgs for select to authenticated using (id = current_renter_org());
create policy renters_staff on renter_accounts for select to authenticated using (current_level() between 1 and 5);
create policy renters_self on renter_accounts for select to authenticated using (auth_user_id = auth.uid());
-- Venues and the equipment list are public information for anyone signed in
create policy venues_read on venues for select to authenticated using (active or current_level() between 1 and 5);
create policy equipment_read on rental_equipment for select to authenticated using (true);
create policy blackouts_staff on rental_blackouts for select to authenticated using (current_level() between 1 and 5);
create policy reservations_staff on reservations for select to authenticated using (current_level() between 1 and 5);
create policy reservations_own on reservations for select to authenticated using (org = current_renter_org());
create policy payments_staff on rental_payments for select to authenticated using (current_level() between 1 and 5);
create policy payments_own on rental_payments for select to authenticated
  using (exists (select 1 from reservations r where r.id = reservation and r.org = current_renter_org()));
create policy comments_staff on reservation_comments for select to authenticated using (current_level() between 1 and 5);
create policy comments_own on reservation_comments for select to authenticated
  using (exists (select 1 from reservations r where r.id = reservation and r.org = current_renter_org()));
create policy hvac_staff on hvac_schedule for select to authenticated using (current_level() between 1 and 5);

-- ===========================================================================
-- 5. Functions: renters
-- ===========================================================================
-- After signing up with Supabase Auth, an outside person registers their organization.
-- Staff verify it (insurance, rate class) before any booking can be approved.
create or replace function register_renter(p_org_name text, p_contact_name text, p_email text, p_phone text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare oid uuid;
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign up first.'); end if;
  if exists (select 1 from people where auth_user_id = auth.uid()) then
    return jsonb_build_object('allowed', false, 'reason', 'District staff book through their staff account.');
  end if;
  if exists (select 1 from renter_accounts where auth_user_id = auth.uid()) then
    return jsonb_build_object('allowed', false, 'reason', 'You already have a renter account.');
  end if;
  if coalesce(trim(p_org_name), '') = '' or coalesce(trim(p_contact_name), '') = '' or p_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    return jsonb_build_object('allowed', false, 'reason', 'Organization, contact name and a valid email are required.');
  end if;
  insert into rental_orgs (name) values (left(trim(p_org_name), 120)) returning id into oid;
  insert into renter_accounts (auth_user_id, org, name, email, phone)
    values (auth.uid(), oid, left(trim(p_contact_name), 120), lower(trim(p_email)), left(p_phone, 30));
  perform _publish('rentals.org.registered', jsonb_build_object('org', oid), null);
  return jsonb_build_object('allowed', true, 'org', oid, 'status', 'Pending');
end $$;

-- Busy times for a venue: no names, no details. For renters and staff.
create or replace function venue_availability(p_venue uuid, p_from date, p_to date)
returns table (starts timestamptz, ends timestamptz, kind text)
language sql stable security definer set search_path = public as $$
  select lower(r.during), upper(r.during), 'Booked' from reservations r
    where (current_level() between 1 and 5 or current_renter_org() is not null)
      and r.venue = p_venue and r.status = 'Approved'
      and r.during && tstzrange(p_from::timestamptz, (p_to + 1)::timestamptz)
  union all
  select lower(b.during), upper(b.during), 'Unavailable' from rental_blackouts b join venues v on v.id = p_venue
    where (current_level() between 1 and 5 or current_renter_org() is not null)
      and (b.venue = p_venue or (b.venue is null and (b.location = v.location or b.location is null)))
      and b.during && tstzrange(p_from::timestamptz, (p_to + 1)::timestamptz)
  order by 1
$$;

-- Price a booking. Same formula for the quote a renter sees and the amount billed.
create or replace function rental_quote(p_venue uuid, p_org uuid, p_during tstzrange, p_tables int default 0,
                                        p_chairs int default 0, p_equipment jsonb default '{}')
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v venues; cls text; hrs numeric; rate numeric; eq numeric := 0; lay numeric; k text; q numeric; e rental_equipment;
begin
  if not (coalesce(current_level(), -1) between 1 and 5 or auth.uid() is null or coalesce(p_org = current_renter_org(), false)) then
    raise exception 'You can price bookings only for your own organization.';
  end if;
  select * into v from venues where id = p_venue;
  if not found then raise exception 'No such venue.'; end if;
  select rate_class into cls from rental_orgs where id = p_org;
  hrs := extract(epoch from upper(p_during) - lower(p_during)) / 3600;
  rate := coalesce((v.rates ->> coalesce(cls, 'Commercial'))::numeric, (v.rates ->> 'Commercial')::numeric, 0);
  for k, q in select key, value::numeric from jsonb_each_text(coalesce(p_equipment, '{}')) loop
    select * into e from rental_equipment where id = k;
    if not found then raise exception 'Unknown equipment: %', k; end if;
    if q < 0 or q > 50 then raise exception 'Equipment quantity must be 0 to 50.'; end if;
    eq := eq + e.rate * q * case when e.unit = 'hour' then hrs else 1 end;
  end loop;
  lay := coalesce(p_tables, 0) * setting_num('rental_layout_rates', 'table') + coalesce(p_chairs, 0) * setting_num('rental_layout_rates', 'chair');
  return jsonb_build_object('hours', round(hrs, 2), 'rate_class', coalesce(cls, 'Commercial'), 'hourly', rate,
    'rent', round(rate * hrs, 2), 'equipment', round(eq, 2), 'layout', round(lay, 2),
    'custodial', round(v.custodial_rate * (hrs + 1), 2), 'deposit', v.deposit,
    'total', round(rate * hrs + eq + lay + v.custodial_rate * (hrs + 1) + v.deposit, 2));
end $$;

-- One date's checks. Returns null when it can be requested, or the reason it can't.
create or replace function reservation_problem(p_venue uuid, p_during tstzrange, p_attendance int, p_staff boolean)
returns text language plpgsql stable security definer set search_path = public as $$
declare v venues; b rental_blackouts;
begin
  select * into v from venues where id = p_venue and active;
  if not found then return 'That venue is not available for rent.'; end if;
  if isempty(p_during) or upper(p_during) <= lower(p_during) then return 'The end time must be after the start.'; end if;
  if upper(p_during) - lower(p_during) > interval '16 hours' then return 'One booking can be at most 16 hours.'; end if;
  if p_attendance > v.capacity then return format('Attendance %s is over the venue''s capacity of %s.', p_attendance, v.capacity); end if;
  if not p_staff and lower(p_during) < now() + make_interval(days => setting_num('rental_min_notice_days')::int) then
    return format('Requests need %s days'' notice.', setting_num('rental_min_notice_days')::int);
  end if;
  select * into b from rental_blackouts x
    where x.during && p_during and (x.venue = p_venue or (x.venue is null and (x.location = v.location or x.location is null))) limit 1;
  if found then return 'District use: ' || b.reason || '.'; end if;
  if exists (select 1 from reservations r where r.venue = p_venue and r.status = 'Approved' and r.during && p_during) then
    return 'Already booked at that time.';
  end if;
  return null;
end $$;

-- Request one date or a series. Renters book for their own organization; staff may book for any.
-- Each date is checked on its own; dates that fail are reported and not created.
create or replace function request_reservation(p_venue uuid, p_event_name text, p_starts timestamptz, p_ends timestamptz,
  p_attendance int, p_layout text default 'As is', p_tables int default 0, p_chairs int default 0,
  p_equipment jsonb default '{}', p_description text default null, p_repeat text default 'once',
  p_count int default 1, p_org uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me_staff uuid := current_person_id(); renter_org uuid := current_renter_org(); org_id uuid;
        step interval; n int; i int; s timestamptz; dur interval := p_ends - p_starts; why text; rid text;
        series_id uuid := case when p_repeat = 'once' then null else gen_random_uuid() end; v_out jsonb := '[]'; ev bigint;
        is_staff boolean := coalesce(current_level(), -1) between 1 and 5;
begin
  if renter_org is not null then org_id := renter_org;
  elsif is_staff and p_org is not null then org_id := p_org;
  else return jsonb_build_object('allowed', false, 'reason', 'Register as a renter, or (staff) choose the organization.');
  end if;
  if (select status from rental_orgs where id = org_id) = 'Suspended' then
    return jsonb_build_object('allowed', false, 'reason', 'This organization is suspended from booking.');
  end if;
  if coalesce(trim(p_event_name), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Name the event.'); end if;
  if not exists (select 1 from settings, jsonb_array_elements_text(value) l where key = 'rental_layouts' and l = p_layout) then
    return jsonb_build_object('allowed', false, 'reason', 'Unknown layout: ' || p_layout);
  end if;
  step := case p_repeat when 'once' then interval '0' when 'weekly' then interval '7 days'
                        when 'biweekly' then interval '14 days' when 'monthly' then interval '1 month' end;
  if step is null then return jsonb_build_object('allowed', false, 'reason', 'Repeat must be once, weekly, biweekly or monthly.'); end if;
  n := case when p_repeat = 'once' then 1 else least(greatest(coalesce(p_count, 1), 1), 52) end;

  for i in 0 .. n - 1 loop
    s := p_starts + step * i;
    why := reservation_problem(p_venue, tstzrange(s, s + dur), p_attendance, is_staff);
    if why is not null then
      v_out := v_out || jsonb_build_object('starts', s, 'created', false, 'reason', why);
      continue;
    end if;
    insert into reservations (org, venue, series, event_name, description, attendance, during, layout, tables_needed,
                              chairs_needed, equipment, quote, requested_by_renter, requested_by_staff)
      values (org_id, p_venue, series_id, left(trim(p_event_name), 120), left(p_description, 2000), p_attendance,
              tstzrange(s, s + dur), p_layout, coalesce(p_tables, 0), coalesce(p_chairs, 0), coalesce(p_equipment, '{}'),
              rental_quote(p_venue, org_id, tstzrange(s, s + dur), p_tables, p_chairs, p_equipment),
              case when renter_org is not null then auth.uid() end, case when renter_org is null then me_staff end)
      returning id into rid;
    ev := _publish('rentals.reservation.requested', jsonb_build_object('reservation', rid, 'org', org_id), null);
    update reservations set trace = ev where id = rid;
    v_out := v_out || jsonb_build_object('starts', s, 'created', true, 'id', rid,
                                     'total', (select quote ->> 'total' from reservations where id = rid));
  end loop;
  return jsonb_build_object('allowed', true, 'series', series_id, 'dates', v_out);
end $$;

-- Cancel: the renting organization or staff. Facilities stops setup and HVAC on the event.
create or replace function cancel_reservation(p_id text, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r reservations; is_staff boolean := coalesce(current_level(), -1) between 1 and 5;
begin
  select * into r from reservations where id = p_id for update;
  if not found or not (is_staff or r.org = current_renter_org()) then
    return jsonb_build_object('allowed', false, 'reason', 'No such reservation.');
  end if;
  if r.status not in ('Requested','Approved') then
    return jsonb_build_object('allowed', false, 'reason', p_id || ' is ' || lower(r.status) || '.');
  end if;
  update reservations set status = 'Cancelled', status_reason = p_reason where id = p_id;
  perform _publish('rentals.reservation.cancelled', jsonb_build_object('reservation', p_id, 'was', r.status), r.trace);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function add_reservation_comment(p_id text, p_body text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r reservations; is_staff boolean := coalesce(current_level(), -1) between 1 and 5;
begin
  select * into r from reservations where id = p_id;
  if not found or not (is_staff or r.org = current_renter_org()) then
    return jsonb_build_object('allowed', false, 'reason', 'No such reservation.');
  end if;
  insert into reservation_comments (reservation, author_staff, author_renter, body)
    values (p_id, case when is_staff then current_person_id() end, case when not is_staff then auth.uid() end, left(p_body, 2000));
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 6. Functions: staff
-- ===========================================================================
create or replace function save_venue(p_location_key text, p_name text, p_kind text, p_capacity int, p_rates jsonb,
  p_deposit numeric default 100, p_custodial_rate numeric default 40, p_hvac_zone text default null, p_active boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; vid uuid;
begin
  a := authorize('rentals.venue.save', dept_for('rentals'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if jsonb_typeof(p_rates) <> 'object' or not (p_rates ? 'Commercial') then
    return jsonb_build_object('allowed', false, 'reason', 'Rates need at least a Commercial hourly rate.');
  end if;
  insert into venues (location, name, kind, capacity, rates, deposit, custodial_rate, hvac_zone, active)
    values (record_id('location', p_location_key), p_name, p_kind, p_capacity, p_rates, p_deposit, p_custodial_rate, p_hvac_zone, p_active)
    on conflict (location, name) do update set kind = excluded.kind, capacity = excluded.capacity, rates = excluded.rates,
      deposit = excluded.deposit, custodial_rate = excluded.custodial_rate, hvac_zone = excluded.hvac_zone, active = excluded.active
    returning id into vid;
  return a || jsonb_build_object('id', vid);
end $$;

create or replace function save_blackout(p_starts timestamptz, p_ends timestamptz, p_reason text,
                                         p_location_key text default null, p_venue uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; bid uuid;
begin
  a := authorize('rentals.blackout.save', dept_for('rentals'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  insert into rental_blackouts (venue, location, during, reason, created_by)
    values (p_venue, record_id('location', p_location_key), tstzrange(p_starts, p_ends), p_reason, current_person_id())
    returning id into bid;
  return a || jsonb_build_object('id', bid);
end $$;

-- Verify an organization: rate class and insurance. The certificate is filed as a Core document first.
create or replace function verify_rental_org(p_org uuid, p_rate_class text, p_insurance_expires date,
                                             p_insurance_doc uuid default null, p_status text default 'Verified')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('rentals.org.verify', dept_for('rentals'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_status = 'Verified' and (p_insurance_expires is null or p_insurance_expires < current_date) then
    return refuse('rentals.org.verify', 'A verified organization needs a current certificate of insurance.', p_org::text);
  end if;
  update rental_orgs set rate_class = p_rate_class, insurance_expires = p_insurance_expires,
    insurance_doc = coalesce(p_insurance_doc, insurance_doc), status = p_status,
    verified_by = current_person_id(), verified_at = now() where id = p_org;
  if not found then raise exception 'No such organization.'; end if;
  perform _publish('rentals.org.verified', jsonb_build_object('org', p_org, 'status', p_status), null);
  return a;
end $$;

create or replace function approve_reservation(p_id text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r reservations; o rental_orgs; a jsonb; why text; ev bigint;
begin
  select * into r from reservations where id = p_id for update;
  if not found then raise exception 'No reservation %', p_id; end if;
  if r.status <> 'Requested' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is ' || lower(r.status) || '.'); end if;
  a := authorize('rentals.reservation.approve', dept_for('rentals'), null, array[r.requested_by_staff]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from rental_orgs where id = r.org;
  if o.status <> 'Verified' then
    return refuse('rentals.reservation.approve', 'The organization isn''t verified yet (insurance and rate class).', p_id);
  end if;
  if o.insurance_expires is null or o.insurance_expires < upper(r.during)::date then
    return refuse('rentals.reservation.approve', 'The organization''s insurance expires before the event (GKD (LOCAL)).', p_id);
  end if;
  why := reservation_problem(r.venue, r.during, r.attendance, true);
  if why is not null then return refuse('rentals.reservation.approve', why, p_id); end if;
  update reservations set status = 'Approved', decided_by = current_person_id(), decided_at = now(),
    quote = rental_quote(r.venue, r.org, r.during, r.tables_needed, r.chairs_needed, r.equipment) where id = p_id;
  ev := _publish('rentals.reservation.approved', jsonb_build_object('reservation', p_id), r.trace);
  return a || jsonb_build_object('event', ev);
end $$;

create or replace function deny_reservation(p_id text, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r reservations; a jsonb;
begin
  select * into r from reservations where id = p_id for update;
  if not found then raise exception 'No reservation %', p_id; end if;
  if r.status <> 'Requested' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is ' || lower(r.status) || '.'); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give the renter a reason.'); end if;
  a := authorize('rentals.reservation.approve', dept_for('rentals'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  update reservations set status = 'Denied', status_reason = p_reason, decided_by = current_person_id(), decided_at = now() where id = p_id;
  perform _publish('rentals.reservation.denied', jsonb_build_object('reservation', p_id), r.trace);
  return a;
end $$;

-- Waive part or all of a fee. Needs a public purpose (Tex. Const. art. III, sec. 52) and a Director-level approver.
create or replace function waive_rental_fee(p_id text, p_amount numeric, p_public_purpose text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r reservations; a jsonb;
begin
  select * into r from reservations where id = p_id for update;
  if not found then raise exception 'No reservation %', p_id; end if;
  if coalesce(trim(p_public_purpose), '') = '' then
    return refuse('rentals.fee.waive', 'A waiver needs the public purpose it serves (Tex. Const. art. III, sec. 52).', p_id);
  end if;
  if p_amount <= 0 or p_amount > (r.quote ->> 'total')::numeric - (r.quote ->> 'deposit')::numeric then
    return jsonb_build_object('allowed', false, 'reason', 'A waiver can cover fees, not the deposit, and must be more than $0.');
  end if;
  a := authorize('rentals.fee.waive', dept_for('rentals'), p_amount, array[r.requested_by_staff]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update reservations set waived = p_amount, waiver_reason = p_public_purpose where id = p_id;
  return a;
end $$;

-- Record a payment. Only a reference is kept (check number, processor receipt); never card details.
create or replace function record_rental_payment(p_id text, p_amount numeric, p_method text, p_reference text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r reservations; ev bigint;
begin
  if me is null or person_rank(me, dept_for('rentals')) < 1 then
    return refuse('rentals.payment.record', 'Only Facility Rentals staff record payments.', p_id);
  end if;
  if p_reference ~ '\d{13,19}' then
    return refuse('rentals.payment.record', 'That reference looks like a card number. Record the processor''s receipt id instead.', p_id);
  end if;
  select * into r from reservations where id = p_id;
  if not found then raise exception 'No reservation %', p_id; end if;
  insert into rental_payments (reservation, amount, method, reference, received_by) values (p_id, p_amount, p_method, p_reference, me);
  ev := _publish('rentals.payment.received', jsonb_build_object('reservation', p_id, 'amount', p_amount), r.trace);
  perform write_audit('rentals.payment.record', 'Allowed', format('%s $%s %s', p_id, p_amount, p_method));
  return jsonb_build_object('allowed', true, 'event', ev,
    'balance', (select balance from reservation_balances where reservation = p_id));
end $$;

-- After the event: record any damage. The deposit pays for damage first; the rest is refunded.
create or replace function complete_reservation(p_id text, p_damage numeric default 0, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r reservations; dep numeric; refund numeric; paid numeric;
begin
  if me is null or person_rank(me, dept_for('rentals')) < 1 then
    return refuse('rentals.reservation.complete', 'Only Facility Rentals staff close out events.', p_id);
  end if;
  select * into r from reservations where id = p_id for update;
  if not found then raise exception 'No reservation %', p_id; end if;
  if r.status <> 'Approved' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is ' || lower(r.status) || '.'); end if;
  if upper(r.during) > now() then return jsonb_build_object('allowed', false, 'reason', 'The event hasn''t ended yet.'); end if;
  if coalesce(p_damage, 0) > 0 and coalesce(trim(p_note), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Describe the damage.');
  end if;
  dep := (r.quote ->> 'deposit')::numeric;
  -- Only a deposit actually paid can be refunded: payments cover fees first, the deposit last
  select coalesce(sum(amount), 0) into paid from rental_payments where reservation = p_id;
  refund := greatest(least(dep, paid - ((r.quote ->> 'total')::numeric - r.waived - dep)) - coalesce(p_damage, 0), 0);
  update reservations set status = 'Completed', damage = coalesce(p_damage, 0), status_reason = p_note where id = p_id;
  perform _publish('rentals.reservation.completed',
    jsonb_build_object('reservation', p_id, 'deposit_refund', refund, 'damage_over_deposit', greatest(coalesce(p_damage, 0) - dep, 0)), r.trace);
  return jsonb_build_object('allowed', true, 'deposit_refund', refund, 'still_owed', greatest(coalesce(p_damage, 0) - dep, 0));
end $$;

-- ===========================================================================
-- 7. Event handlers: Facilities sets up and runs HVAC; Finance books the money
-- ===========================================================================
create or replace function facilities_on_reservation_approved(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; r reservations; v venues; lead int := setting_num('rental_setup_lead_minutes')::int; hv int := setting_num('rental_hvac_lead_minutes')::int;
begin
  select * into e from events where id = p_event;
  select * into r from reservations where id = e.payload ->> 'reservation';
  select * into v from venues where id = r.venue;
  perform _open_work_order(
    format('Event setup: %s, %s', v.name, to_char(lower(r.during) at time zone (select value #>> '{}' from settings where key = 'district_timezone'), 'Mon DD HH12:MI AM')),
    format('%s. Layout: %s (%s tables, %s chairs). Equipment: %s. Attendance %s. Reset after the event ends %s.',
           r.event_name, r.layout, r.tables_needed, r.chairs_needed, r.equipment::text, r.attendance,
           to_char(upper(r.during) at time zone (select value #>> '{}' from settings where key = 'district_timezone'), 'HH12:MI AM')),
    v.location, null, 'Low', 'Facility Rentals', 'Rental', null, 'Event setup', 'Custodial', v.name, 'res:' || r.id, null,
    p_event, lower(r.during) - make_interval(mins => lead));
  if v.hvac_zone is not null then
    insert into hvac_schedule (reservation, zone, on_at, off_at)
      values (r.id, v.hvac_zone, lower(r.during) - make_interval(mins => hv), upper(r.during));
  end if;
end $$;

create or replace function facilities_on_reservation_cancelled(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; rid text;
begin
  select * into e from events where id = p_event;
  rid := e.payload ->> 'reservation';
  update hvac_schedule set status = 'Cancelled' where reservation = rid and status = 'Scheduled';
  update work_orders set status = 'Completed', completed_at = now(), note = 'Event cancelled; no setup needed.'
    where kind = 'Event setup' and client_ref = 'res:' || rid and status <> 'Completed';
end $$;

create or replace function finance_on_rental_money(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; acct uuid;
begin
  select * into e from events where id = p_event;
  select id into acct from records where kind = 'account_code' and key = (select value #>> '{}' from settings where key = 'rental_revenue_account');
  if acct is null then raise exception 'Set settings.rental_revenue_account to post rental money.'; end if;
  if e.name = 'rentals.payment.received' then
    insert into ledger (account, fiscal_year, kind, amount, source, trace)
      values (acct, fiscal_year(), 'revenue', (e.payload ->> 'amount')::numeric, e.payload ->> 'reservation', p_event);
  elsif e.name = 'rentals.reservation.completed' and (e.payload ->> 'deposit_refund')::numeric > 0 then
    insert into ledger (account, fiscal_year, kind, amount, source, trace)
      values (acct, fiscal_year(), 'refund', (e.payload ->> 'deposit_refund')::numeric, e.payload ->> 'reservation', p_event);
  end if;
end $$;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('facilities', 'rentals.reservation.approved', 'Open setup work and schedule HVAC', 'facilities_on_reservation_approved'),
  ('facilities', 'rentals.reservation.cancelled', 'Cancel setup work and HVAC', 'facilities_on_reservation_cancelled'),
  ('finance', 'rentals.payment.received', 'Post rental revenue', 'finance_on_rental_money'),
  ('finance', 'rentals.reservation.completed', 'Refund the deposit', 'finance_on_rental_money'),
  ('rentals', 'rentals.org.registered', 'Queue the organization for verification', null);

insert into authority_rules (action, role_min, note) values
  ('rentals.reservation.approve', 'Specialist', 'Facility Rentals'),
  ('rentals.org.verify', 'Specialist', 'Facility Rentals: insurance and rate class'),
  ('rentals.blackout.save', 'Specialist', 'Facility Rentals: district use first'),
  ('rentals.venue.save', 'Manager', 'Facility Rentals: venues and rates'),
  ('rentals.fee.waive', 'Director', 'Public purpose required (Tex. Const. art. III, sec. 52)');

-- ===========================================================================
-- 8. Function access
-- ===========================================================================
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname = any(array['current_renter_org','register_renter','venue_availability',
             'rental_quote','reservation_problem','request_reservation','cancel_reservation','add_reservation_comment',
             'save_venue','save_blackout','verify_rental_org','approve_reservation','deny_reservation','waive_rental_fee',
             'record_rental_payment','complete_reservation','facilities_on_reservation_approved',
             'facilities_on_reservation_cancelled','finance_on_rental_money']) loop
    execute format('revoke execute on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke execute on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('revoke execute on function %s from authenticated', f); end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then execute format('grant execute on function %s to service_role', f); end if;
  end loop;
end $$;
grant execute on function
  current_renter_org(),                                 -- used by row-level security
  register_renter(text, text, text, text), venue_availability(uuid, date, date),
  rental_quote(uuid, uuid, tstzrange, int, int, jsonb),
  request_reservation(uuid, text, timestamptz, timestamptz, int, text, int, int, jsonb, text, text, int, uuid),
  cancel_reservation(text, text), add_reservation_comment(text, text),
  save_venue(text, text, text, int, jsonb, numeric, numeric, text, boolean),
  save_blackout(timestamptz, timestamptz, text, text, uuid), verify_rental_org(uuid, text, date, uuid, text),
  approve_reservation(text), deny_reservation(text, text), waive_rental_fee(text, numeric, text),
  record_rental_payment(text, numeric, text, text), complete_reservation(text, numeric, text)
to authenticated;
