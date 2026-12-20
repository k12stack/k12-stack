-- 0280: game tickets as Apple Wallet passes, in the Facility Rental Stack (Thomas, 2026-12-20: "I do like the idea of
-- using Wallet passes for game ticketing", then "Yes complete the car play and wallet tickets").
-- An event (a game, a concert) at a campus, and its tickets. Each ticket has a random serial that its Wallet pass
-- shows as a QR code; staff at the gate scan it, and a ticket lets one person in once.
-- Money: tickets sold for money are money coming in, through the district's own payment account, which the district
-- has not chosen yet. Until it does, staff hand out tickets at no charge (comps), and the price is shown for the gate.
-- Refunds send money out, so they are never on the phone (Dec 19 rule) and are not built here.
-- Who: Facility Rentals staff set up events and hand out tickets (rentals.tickets.manage). Facility Rentals staff and
-- the principal of the event's campus scan at the gate. The Wallet pass itself is built and signed by the district's
-- wallet-pass service with the district's pass certificate, which never leaves the server.

insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('rentals.tickets.manage', 'Specialist', null::int, 'Facility Rentals: set up game and event tickets and hand them out'),
  ('rentals.tickets.scan',   'Clerk', null::int, 'Facility Rentals: scan tickets at the gate. The principal of the event''s campus scans too')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
update authority_rules set department = dept_for('rentals')
 where action in ('rentals.tickets.manage', 'rentals.tickets.scan') and department is null;

create table ticket_events (
  id         uuid primary key default gen_random_uuid(),
  title      text not null check (length(trim(title)) between 3 and 80),
  kind       text not null default 'Athletics' check (kind in ('Athletics', 'Fine arts', 'Other')),
  location   uuid not null references records(id),         -- the campus
  venue      text not null check (length(trim(venue)) between 2 and 80),
  starts_at  timestamptz not null,
  price      numeric(8, 2) not null default 0 check (price >= 0 and price <= 1000),
  capacity   int not null check (capacity between 1 and 50000),
  status     text not null default 'Open' check (status in ('Open', 'Closed', 'Cancelled')),
  note       text check (note is null or length(note) <= 500),
  sample     boolean not null default false,                 -- demo data
  created_by uuid references people(id),
  created_at timestamptz not null default now()
);
select _org_table('ticket_events');
create index on ticket_events (starts_at);

create table event_tickets (
  id          uuid primary key default gen_random_uuid(),
  event       uuid not null references ticket_events(id) on delete cascade,
  serial      text not null unique check (serial ~ '^[A-Z2-9]{12}$'),
  holder      text not null check (length(trim(holder)) between 2 and 80),
  kind        text not null default 'Comp' check (kind in ('Comp', 'Sold')),
  issued_by   uuid references people(id),
  issued_at   timestamptz not null default now(),
  scanned_at  timestamptz,
  scanned_by  uuid references people(id),
  voided_at   timestamptz,
  voided_by   uuid references people(id),
  void_reason text,
  sample      boolean not null default false
);
select _org_table('event_tickets');
-- A serial is what the gate reads, so it is unique across every district. A sandbox or demo copy gets its own serials
-- (the pattern of 0102), or the copy would collide with the district it came from.
create or replace function _tk_clone_fresh_serial() returns trigger
language plpgsql set search_path = public, extensions, pg_temp as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then new.serial := _tk_serial(); end if;
  return new;
end $$;
revoke all on function _tk_clone_fresh_serial() from public, anon, authenticated;
create index on event_tickets (event);

-- ------------------------------------------------------------------------------------------------ helpers
create or replace function _tk_can(p_action text) returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and check_authority(current_person_id(), p_action, dept_for('rentals')) is null
$$;
-- The principal of a campus scans at their own campus's events.
create or replace function _tk_heads(p_location uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from org_units u where u.kind = 'campus' and u.location = p_location and u.head_person = current_person_id())
$$;
create or replace function _tk_may_scan(p_event uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select _tk_can('rentals.tickets.scan') or exists (select 1 from ticket_events e where e.id = p_event and _tk_heads(e.location))
$$;
-- Twelve letters and digits a person can read off a screen: no 0, O, 1 or I.
create or replace function _tk_serial() returns text
language sql volatile set search_path = public, extensions as $$
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + (get_byte(b, i) % 32), 1), '' order by i)
    from (select gen_random_bytes(12) b) x, generate_series(0, 11) i
$$;
create or replace function _tk_event_json(e ticket_events) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', e.id, 'title', e.title, 'kind', e.kind, 'campus', e.location, 'campus_name', r.name,
           'address', r.data ->> 'address', 'venue', e.venue, 'starts_at', e.starts_at, 'price', e.price, 'capacity', e.capacity,
           'status', e.status, 'note', e.note, 'sample', e.sample,
           'issued', (select count(*) from event_tickets t where t.event = e.id and t.voided_at is null),
           'scanned', (select count(*) from event_tickets t where t.event = e.id and t.scanned_at is not null and t.voided_at is null))
    from records r where r.id = e.location
$$;
drop trigger if exists event_tickets_fresh_serial on event_tickets;
create trigger event_tickets_fresh_serial before insert on event_tickets for each row execute function _tk_clone_fresh_serial();
revoke all on function _tk_can(text), _tk_heads(uuid), _tk_may_scan(uuid), _tk_serial(), _tk_event_json(ticket_events)
  from public, anon, authenticated;

-- ------------------------------------------------------------------------------------------------ reading
-- The events this person runs or scans: every event for Facility Rentals staff, their own campus's for a principal.
create or replace function ticket_events_list() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare mgr boolean := _tk_can('rentals.tickets.manage'); scan boolean := _tk_can('rentals.tickets.scan');
begin
  if current_person_id() is null then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in to see game tickets. Ask your administrator if you should have access.');
  end if;
  if not mgr and not scan and not exists (select 1 from ticket_events e where _tk_heads(e.location)) then
    return jsonb_build_object('allowed', false, 'reason', 'Game tickets are run by Facility Rentals. A principal scans tickets for their own campus''s events.');
  end if;
  return jsonb_build_object('allowed', true, 'can_manage', mgr,
    'campuses', case when mgr then (select coalesce(jsonb_agg(jsonb_build_object('value', u.location, 'label', r.name) order by r.name), '[]')
                                      from org_units u join records r on r.id = u.location where u.kind = 'campus') else '[]'::jsonb end,
    'events', (select coalesce(jsonb_agg(_tk_event_json(e) order by e.starts_at), '[]') from ticket_events e
                where (mgr or scan or _tk_heads(e.location)) and e.starts_at > now() - interval '30 days'));
end $$;

create or replace function ticket_event(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e ticket_events; mgr boolean := _tk_can('rentals.tickets.manage');
begin
  select * into e from ticket_events where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That event is not here. It may have been removed.'); end if;
  if not (mgr or _tk_may_scan(p_id)) then
    return jsonb_build_object('allowed', false, 'reason', 'This event opens for Facility Rentals and the principal of its campus. Ask Facility Rentals if you should scan at the gate.');
  end if;
  return jsonb_build_object('allowed', true, 'can_manage', mgr, 'can_scan', _tk_may_scan(p_id), 'event', _tk_event_json(e),
    'tickets', case when mgr then (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'holder', t.holder, 'kind', t.kind, 'serial', t.serial,
                       'issued_at', t.issued_at, 'scanned_at', t.scanned_at, 'voided', t.voided_at is not null, 'void_reason', t.void_reason)
                     order by t.issued_at desc), '[]') from event_tickets t where t.event = p_id) else '[]'::jsonb end);
end $$;

-- ------------------------------------------------------------------------------------------------ changing
create or replace function ticket_event_save(p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('rentals.tickets.manage', dept_for('rentals')); f jsonb := coalesce(p_fields, '{}');
  id_ uuid; loc uuid; at_ timestamptz; cap int; price_ numeric;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  begin
    loc := (f ->> 'campus')::uuid; at_ := (f ->> 'starts_at')::timestamptz;
    cap := (f ->> 'capacity')::int; price_ := coalesce(nullif(f ->> 'price', '')::numeric, 0);
  exception when others then
    return refuse('rentals.tickets.manage', 'A date, a number of seats or a price could not be read. Check them and save again.');
  end;
  if loc is null or not exists (select 1 from org_units u where u.kind = 'campus' and u.location = loc) then
    return refuse('rentals.tickets.manage', 'Choose the campus the event is at. Events are held at a district campus.'); end if;
  if at_ is null or at_ < now() - interval '1 day' then
    return refuse('rentals.tickets.manage', 'Choose when the event starts. It can''t be in the past.'); end if;
  if length(trim(coalesce(f ->> 'title', ''))) < 3 or length(trim(coalesce(f ->> 'venue', ''))) < 2 then
    return refuse('rentals.tickets.manage', 'Give the event a title and say where on campus it is. The pass shows both.'); end if;
  if cap is null or cap < 1 then return refuse('rentals.tickets.manage', 'Say how many people the venue holds. Tickets stop there.'); end if;
  id_ := nullif(f ->> 'id', '')::uuid;
  if id_ is null then
    insert into ticket_events (title, kind, location, venue, starts_at, price, capacity, note, created_by)
    values (trim(f ->> 'title'), coalesce(nullif(f ->> 'kind', ''), 'Athletics'), loc, trim(f ->> 'venue'), at_, price_, cap,
            nullif(trim(coalesce(f ->> 'note', '')), ''), current_person_id())
    returning id into id_;
  else
    if exists (select 1 from event_tickets t where t.event = id_ and t.voided_at is null having count(*) > cap) then
      return refuse('rentals.tickets.manage', 'More tickets are out than that many seats. Raise the number, or void tickets first.'); end if;
    update ticket_events set title = trim(f ->> 'title'), kind = coalesce(nullif(f ->> 'kind', ''), kind), location = loc,
           venue = trim(f ->> 'venue'), starts_at = at_, price = price_, capacity = cap,
           status = coalesce(nullif(f ->> 'status', ''), status), note = nullif(trim(coalesce(f ->> 'note', '')), '')
     where id = id_;
    if not found then return refuse('rentals.tickets.manage', 'That event is not here. It may have been removed.'); end if;
  end if;
  perform write_audit('rentals.tickets.event', 'Allowed', id_::text);
  return a || jsonb_build_object('id', id_);
end $$;

-- Tickets at no charge, for a named holder (a family, a guest, a visiting team).
create or replace function ticket_issue(p_event uuid, p_holder text, p_count int default 1) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('rentals.tickets.manage', dept_for('rentals')); e ticket_events; out_ jsonb := '[]'; t event_tickets; i int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from ticket_events where id = p_event for update;
  if not found then return refuse('rentals.tickets.manage', 'That event is not here. It may have been removed.'); end if;
  if e.status <> 'Open' then return refuse('rentals.tickets.manage', format('The event is %s. Open it again to hand out tickets.', lower(e.status))); end if;
  if length(trim(coalesce(p_holder, ''))) < 2 then return refuse('rentals.tickets.manage', 'Write whose tickets these are. The pass shows the name at the gate.'); end if;
  if coalesce(p_count, 0) not between 1 and 20 then return refuse('rentals.tickets.manage', 'Hand out 1 to 20 tickets at a time. Do it again for more.'); end if;
  if (select count(*) from event_tickets x where x.event = p_event and x.voided_at is null) + p_count > e.capacity then
    return refuse('rentals.tickets.manage', 'That would be more tickets than seats. Hand out fewer, or raise the number of seats.'); end if;
  for i in 1 .. p_count loop
    insert into event_tickets (event, serial, holder, kind, issued_by) values (p_event, _tk_serial(), trim(p_holder), 'Comp', current_person_id())
    returning * into t;
    out_ := out_ || jsonb_build_object('id', t.id, 'serial', t.serial, 'holder', t.holder);
  end loop;
  perform write_audit('rentals.tickets.issue', 'Allowed', format('%s x%s', p_event, p_count));
  return a || jsonb_build_object('tickets', out_);
end $$;

create or replace function ticket_void(p_ticket uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('rentals.tickets.manage', dept_for('rentals')); t event_tickets;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into t from event_tickets where id = p_ticket;
  if not found then return refuse('rentals.tickets.manage', 'That ticket is not here. It may have been removed.'); end if;
  if t.voided_at is not null then return refuse('rentals.tickets.manage', 'That ticket is already void. Nothing changed.'); end if;
  if t.kind = 'Sold' then return refuse('rentals.tickets.manage', 'A sold ticket is voided with its refund on the website. Refunds send money out.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 3 then return refuse('rentals.tickets.manage', 'Write why it is being voided. The record keeps it.'); end if;
  update event_tickets set voided_at = now(), voided_by = current_person_id(), void_reason = trim(p_reason) where id = p_ticket;
  perform write_audit('rentals.tickets.void', 'Allowed', p_ticket::text);
  return a;
end $$;

-- At the gate: a ticket lets one person in once. The reply says plainly whether to let them in.
create or replace function ticket_scan(p_serial text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare code text := upper(regexp_replace(coalesce(p_serial, ''), '[^A-Za-z0-9]', '', 'g')); t event_tickets; e ticket_events;
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to scan tickets. Facility Rentals can add you.'); end if;
  select * into t from event_tickets where serial = code;
  if not found then
    if not _tk_can('rentals.tickets.scan') and not exists (select 1 from ticket_events x where _tk_heads(x.location)) then
      return jsonb_build_object('allowed', false, 'reason', 'Scanning is for Facility Rentals and the principal of the event''s campus. Ask Facility Rentals to add you.');
    end if;
    return jsonb_build_object('allowed', true, 'admit', false, 'said', 'Not a ticket for any event here. Don''t let them in on this code.');
  end if;
  select * into e from ticket_events where id = t.event;
  if not _tk_may_scan(e.id) then
    return jsonb_build_object('allowed', false, 'reason', 'This ticket is for another campus''s event. Scanning is for that campus and Facility Rentals.');
  end if;
  if t.voided_at is not null then
    return jsonb_build_object('allowed', true, 'admit', false, 'event', e.title, 'holder', t.holder, 'said', 'This ticket was voided. Don''t let them in on it.');
  end if;
  if e.status = 'Cancelled' then
    return jsonb_build_object('allowed', true, 'admit', false, 'event', e.title, 'holder', t.holder, 'said', 'This event was cancelled.');
  end if;
  if (e.starts_at at time zone 'America/Chicago')::date <> (now() at time zone 'America/Chicago')::date then
    return jsonb_build_object('allowed', true, 'admit', false, 'event', e.title, 'holder', t.holder,
      'said', format('This ticket is for %s on %s, not today.', e.title, to_char(e.starts_at at time zone 'America/Chicago', 'FMMonth FMDD')));
  end if;
  if t.scanned_at is not null then
    return jsonb_build_object('allowed', true, 'admit', false, 'event', e.title, 'holder', t.holder,
      'said', format('Already scanned at %s. Each ticket lets one person in once.', to_char(t.scanned_at at time zone 'America/Chicago', 'FMHH12:MI AM')));
  end if;
  update event_tickets set scanned_at = now(), scanned_by = current_person_id() where id = t.id;
  return jsonb_build_object('allowed', true, 'admit', true, 'event', e.title, 'holder', t.holder, 'said', format('Let them in. %s, %s.', t.holder, e.title));
end $$;

-- What the wallet-pass service puts on a pass, for a person who hands out tickets. The service signs it.
create or replace function ticket_pass_data(p_ticket uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t event_tickets; e ticket_events;
begin
  if not _tk_can('rentals.tickets.manage') then
    return jsonb_build_object('allowed', false, 'reason', 'Wallet passes are made by Facility Rentals staff who hand out tickets. Ask them for the pass.');
  end if;
  select * into t from event_tickets where id = p_ticket;
  if not found or t.voided_at is not null then
    return jsonb_build_object('allowed', false, 'reason', 'That ticket is void or not here. Hand out a new one if they should come.');
  end if;
  select * into e from ticket_events where id = t.event;
  return jsonb_build_object('allowed', true, 'serial', t.serial, 'holder', t.holder, 'kind', t.kind,
    'event', _tk_event_json(e) - 'issued' - 'scanned' - 'capacity',
    'district', (select o.name from organizations o where o.id = current_org()));
end $$;

grant execute on function ticket_events_list(), ticket_event(uuid), ticket_event_save(jsonb), ticket_issue(uuid, text, int),
  ticket_void(uuid, text), ticket_scan(text), ticket_pass_data(uuid) to authenticated;
revoke execute on function ticket_events_list(), ticket_event(uuid), ticket_event_save(jsonb), ticket_issue(uuid, text, int),
  ticket_void(uuid, text), ticket_scan(text), ticket_pass_data(uuid) from public, anon;

-- ------------------------------------------------------------------------------------------------ on the phone
create or replace function _tk_sees() returns boolean
language sql stable security definer set search_path = public as $$
  select _tk_can('rentals.tickets.manage') or _tk_can('rentals.tickets.scan')
      or exists (select 1 from ticket_events e where _tk_heads(e.location))
$$;
revoke all on function _tk_sees() from public, anon, authenticated;
select _register_app_screen('facility_rentals', 'Game tickets', 'Facility Rentals', 'Game tickets', 'ticket', '_tk_sees()', 60);

select _hand_functions_to_app();
