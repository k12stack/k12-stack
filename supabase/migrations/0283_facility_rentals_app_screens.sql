-- 0283: the Facility Rental Stack's website screens on the phone (batch 3 of the native rebuild plan, 2026-12-21).
-- Thomas, Dec 19: "I never want anything to be available on the web and not the app." Every screen on the stack's
-- website menu now has a native phone screen: Overview, Requests, Calendar, Payments, Organizations, Venues and
-- Blackouts for district staff, and Book a venue and My bookings for a person signed in for a rental group. Game tickets
-- came in 0280.
--
-- The website reads these tables directly under row security (0006, 0217). The phone calls functions only, so each
-- screen gets one reader here that applies the same test the tables' policies apply: Facility Rentals staff
-- (current_level() 1 to 5 and app_staff('facility_rentals')) or the superintendent's read-everything (reads_all());
-- a reservation a staff member booked themselves; a renter's own organization only. Changes go through the stack's
-- own functions (approve_reservation, deny_reservation, waive_rental_fee, record_rental_payment, verify_rental_org,
-- save_venue, save_blackout, rental_quote, request_reservation, cancel_reservation), which check again who may.
-- Money: a payment recorded here is money coming in. Deposit refunds send money out and are not on these screens.
-- Renters' contact details (renter_accounts) are never read here.

-- ------------------------------------------------------------------------------------------------ helpers
-- Facility Rentals staff, as the tables' staff policies read them, or the superintendent reading everything.
create or replace function _rentals_app_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select (coalesce(current_level(), -1) between 1 and 5 and app_staff('facility_rentals')) or reads_all()
$$;
-- Whether this person is on the approver list for a Facility Rentals action (the same test authorize() runs).
create or replace function _rentals_app_can(p_action text) returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and check_authority(current_person_id(), p_action, dept_for('rentals')) is null
$$;
create or replace function _rentals_app_tz() returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select value #>> '{}' from settings where key = 'district_timezone'), 'America/Chicago')
$$;
-- A booking's time in the district's own time zone, in words the phone shows as they are.
create or replace function _rentals_app_slot(p_during tstzrange) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('starts', lower(p_during), 'ends', upper(p_during),
    'day', to_char(lower(p_during) at time zone z, 'YYYY-MM-DD'),
    'day_words', to_char(lower(p_during) at time zone z, 'FMDay, FMMonth FMDD'),
    'time', to_char(lower(p_during) at time zone z, 'FMHH12:MI AM'),
    'when', to_char(lower(p_during) at time zone z, 'Dy, Mon FMDD, FMHH12:MI AM') || ' to '
            || to_char(upper(p_during) at time zone z, 'FMHH12:MI AM'),
    'hours', round((extract(epoch from upper(p_during) - lower(p_during)) / 3600)::numeric, 1))
    from (select _rentals_app_tz() z) t
$$;
-- A campus or location record's name.
create or replace function _rentals_app_place(p_location uuid) returns text
language sql stable security definer set search_path = public as $$
  select name from records where id = p_location
$$;
-- One reservation as the phone shows it on Requests and its card. The checks are the ones approve_reservation runs.
create or replace function _rentals_app_request(r reservations) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', r.id, 'event', r.event_name, 'description', r.description,
    'org', r.org, 'org_name', o.name, 'org_status', o.status, 'rate_class', o.rate_class,
    'insurance_expires', o.insurance_expires,
    'venue', r.venue, 'venue_name', v.name, 'campus', _rentals_app_place(v.location), 'capacity', v.capacity,
    'attendance', r.attendance, 'layout', r.layout, 'series', r.series is not null,
    'slot', _rentals_app_slot(r.during),
    'total', (r.quote ->> 'total')::numeric, 'deposit', (r.quote ->> 'deposit')::numeric,
    'rent', (r.quote ->> 'rent')::numeric, 'custodial', (r.quote ->> 'custodial')::numeric,
    'waived', r.waived, 'waiver_reason', r.waiver_reason,
    'max_waive', greatest((r.quote ->> 'total')::numeric - (r.quote ->> 'deposit')::numeric, 0),
    'balance', (select b.balance from reservation_balances b where b.reservation = r.id),
    'paid', (select b.paid from reservation_balances b where b.reservation = r.id),
    'status', r.status, 'status_reason', r.status_reason, 'requested_at', r.created_at, 'decided_at', r.decided_at,
    'past', upper(r.during) < now(),
    'checks', case when r.status = 'Requested' then jsonb_build_object(
        'verified', o.status = 'Verified',
        'insured', o.insurance_expires is not null and o.insurance_expires >= upper(r.during)::date,
        'problem', reservation_problem(r.venue, r.during, r.attendance, true)) end)
    from rental_orgs o, venues v where o.id = r.org and v.id = r.venue
$$;
revoke all on function _rentals_app_staff(), _rentals_app_can(text), _rentals_app_tz(), _rentals_app_slot(tstzrange),
  _rentals_app_place(uuid), _rentals_app_request(reservations) from public, anon, authenticated;

-- ------------------------------------------------------------------------------------------------ Overview
create or replace function rentals_app_overview() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _rentals_app_staff() then
    return jsonb_build_object('allowed', false, 'reason',
      'The rentals overview is for Facility Rentals staff. Ask the Director of Facility Rentals if you should have it.');
  end if;
  return jsonb_build_object('allowed', true,
    'waiting', (select count(*) from reservations where status = 'Requested'),
    'upcoming', (select count(*) from reservations where status = 'Approved' and lower(during) > now()),
    'billed', (select coalesce(sum(billed), 0) from rental_revenue),
    'balance_due', (select coalesce(sum(b.balance), 0) from reservation_balances b join reservations r on r.id = b.reservation
                     where r.status = 'Approved' and b.balance > 0),
    'owing', (select count(*) from reservation_balances b join reservations r on r.id = b.reservation
               where r.status = 'Approved' and b.balance > 0),
    'waived', (select coalesce(sum(waived), 0) from reservations),
    'orgs_pending', (select count(*) from rental_orgs where status = 'Pending'),
    'can_decide', _rentals_app_can('rentals.reservation.approve'),
    'next', (select coalesce(jsonb_agg(x.j order by x.s), '[]') from (
               select _rentals_app_request(r) j, lower(r.during) s from reservations r
                where r.status = 'Approved' and lower(r.during) > now() order by lower(r.during) limit 8) x),
    'revenue', (select coalesce(jsonb_agg(jsonb_build_object('venue', x.venue, 'campus', _rentals_app_place(x.location),
                   'month', x.month, 'month_words', to_char(x.month, 'Mon YYYY'), 'bookings', x.bookings, 'hours', x.hours,
                   'billed', x.billed) order by x.month desc, x.venue), '[]')
                  from (select * from rental_revenue order by month desc, venue limit 24) x));
end $$;

-- ------------------------------------------------------------------------------------------------ Requests
-- Newest first, by status (Requested, Approved, Denied, Cancelled, Completed or All). Staff see every booking; anyone
-- else at the district sees the bookings they made themselves, as on the website.
create or replace function rentals_app_requests(p_status text default 'Requested') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); staff boolean := _rentals_app_staff(); st text := coalesce(nullif(p_status, ''), 'Requested');
begin
  if me is null and not staff then
    return jsonb_build_object('allowed', false, 'reason',
      'Booking requests are for Facility Rentals staff. A renter sees their own bookings on My bookings.');
  end if;
  if not staff and not exists (select 1 from reservations where requested_by_staff = me) then
    return jsonb_build_object('allowed', false, 'reason',
      'Booking requests are for Facility Rentals staff. Ask the Director of Facility Rentals if you should have them.');
  end if;
  if st not in ('Requested', 'Approved', 'Denied', 'Cancelled', 'Completed', 'All') then
    return jsonb_build_object('allowed', false, 'reason', 'That list is not one of the booking lists. Choose Requested, Approved, Denied, Cancelled or All.');
  end if;
  return jsonb_build_object('allowed', true, 'status', st, 'staff', staff,
    'can_decide', _rentals_app_can('rentals.reservation.approve'),
    'can_waive', _rentals_app_can('rentals.fee.waive'),
    'can_book', staff and coalesce(current_level(), -1) between 1 and 4,
    'counts', (select coalesce(jsonb_object_agg(s, n), '{}') from (
                 select status s, count(*) n from reservations where staff or requested_by_staff = me group by status) c),
    'requests', (select coalesce(jsonb_agg(x.j order by x.c desc), '[]') from (
                   select _rentals_app_request(r) j, r.created_at c from reservations r
                    where (staff or r.requested_by_staff = me) and (st = 'All' or r.status = st)
                    order by r.created_at desc limit 100) x),
    -- For a staff booking: the organizations and the venues that can be booked.
    'orgs', case when staff then (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'name', o.name, 'status', o.status,
                   'rate_class', o.rate_class) order by o.name), '[]') from (select * from rental_orgs order by name limit 300) o)
                 else '[]'::jsonb end,
    'venues', case when staff then (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'name', v.name, 'campus', _rentals_app_place(v.location),
                   'kind', v.kind, 'capacity', v.capacity) order by v.name), '[]') from (select * from venues where active order by name limit 300) v)
                 else '[]'::jsonb end,
    'layouts', (select coalesce(value, '[]') from settings where key = 'rental_layouts'));
end $$;

-- ------------------------------------------------------------------------------------------------ Calendar
-- Approved and requested bookings and the district's blackout dates, by day, from yesterday on (120 days at most).
create or replace function rentals_app_calendar() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare z text := _rentals_app_tz();
begin
  if not _rentals_app_staff() then
    return jsonb_build_object('allowed', false, 'reason',
      'The rentals calendar is for Facility Rentals staff. Ask the Director of Facility Rentals if you should have it.');
  end if;
  return jsonb_build_object('allowed', true, 'through', to_char((now() + interval '120 days') at time zone z, 'YYYY-MM-DD'),
    'items', (select coalesce(jsonb_agg(i.j order by i.s, i.k), '[]') from (
      select * from (
        select lower(r.during) s, 1 k, jsonb_build_object('kind', 'booking', 'id', r.id, 'title', r.event_name,
                 'org_name', o.name, 'venue_name', v.name, 'campus', _rentals_app_place(v.location), 'status', r.status,
                 'slot', _rentals_app_slot(r.during)) j
          from reservations r join rental_orgs o on o.id = r.org join venues v on v.id = r.venue
         where r.status in ('Approved', 'Requested') and lower(r.during) > now() - interval '1 day'
           and lower(r.during) < now() + interval '120 days'
        union all
        select lower(b.during), 0, jsonb_build_object('kind', 'blackout', 'id', b.id, 'title', b.reason,
                 'where', case when b.venue is not null then (select v.name || ', ' || _rentals_app_place(v.location) from venues v where v.id = b.venue)
                               when b.location is not null then _rentals_app_place(b.location) else 'District-wide' end,
                 'slot', _rentals_app_slot(b.during),
                 'through_words', to_char((upper(b.during) - interval '1 second') at time zone z, 'FMDay, FMMonth FMDD'))
          from rental_blackouts b
         where upper(b.during) > now() - interval '1 day' and lower(b.during) < now() + interval '120 days') u
      order by s limit 300) i));
end $$;

-- ------------------------------------------------------------------------------------------------ Payments
-- Balances on approved bookings, and the payments received. Recording a payment is money coming in.
create or replace function rentals_app_payments() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not _rentals_app_staff() then
    return jsonb_build_object('allowed', false, 'reason',
      'Rental payments are for Facility Rentals staff. A renter sees what they owe on My bookings.');
  end if;
  return jsonb_build_object('allowed', true,
    'can_record', me is not null and person_rank(me, dept_for('rentals')) >= 1,
    'methods', jsonb_build_array('Check', 'ACH', 'Card (processor)', 'Cash', 'Purchase order'),
    'due', (select coalesce(jsonb_agg(x.j order by x.s), '[]') from (
              select _rentals_app_request(r) j, lower(r.during) s from reservations r
                join reservation_balances b on b.reservation = r.id
               where r.status = 'Approved' and b.balance > 0 order by lower(r.during) limit 100) x),
    'received', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'reservation', p.reservation, 'event', r.event_name,
                   'org_name', o.name, 'amount', p.amount, 'method', p.method, 'reference', p.reference,
                   'received_at', p.received_at, 'received_words', to_char(p.received_at at time zone _rentals_app_tz(), 'Mon FMDD, YYYY'))
                   order by p.received_at desc), '[]')
                   from (select * from rental_payments order by received_at desc limit 50) p
                   join reservations r on r.id = p.reservation join rental_orgs o on o.id = r.org));
end $$;

-- ------------------------------------------------------------------------------------------------ Organizations
create or replace function rentals_app_organizations() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _rentals_app_staff() then
    return jsonb_build_object('allowed', false, 'reason',
      'Renter organizations are for Facility Rentals staff. Ask the Director of Facility Rentals if you should have them.');
  end if;
  return jsonb_build_object('allowed', true, 'can_verify', _rentals_app_can('rentals.org.verify'),
    'today', to_char(now() at time zone _rentals_app_tz(), 'YYYY-MM-DD'),
    'rate_classes', jsonb_build_array('Nonprofit', 'Commercial', 'District partner'),
    'statuses', jsonb_build_array('Verified', 'Pending', 'Suspended'),
    'orgs', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'name', o.name, 'status', o.status, 'rate_class', o.rate_class,
               'insurance_expires', o.insurance_expires, 'verified_at', o.verified_at, 'note', o.note,
               'bookings', (select count(*) from reservations r where r.org = o.id),
               'waiting', (select count(*) from reservations r where r.org = o.id and r.status = 'Requested'),
               'next_event', (select max(upper(r.during))::date from reservations r where r.org = o.id and r.status in ('Requested', 'Approved')))
               order by o.name), '[]')
               from (select * from rental_orgs order by name limit 300) o));
end $$;

-- ------------------------------------------------------------------------------------------------ Venues
create or replace function rentals_app_venues() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _rentals_app_staff() then
    return jsonb_build_object('allowed', false, 'reason',
      'Venues and rates are kept by Facility Rentals staff. A renter sees the venues on Book a venue.');
  end if;
  return jsonb_build_object('allowed', true, 'can_save', _rentals_app_can('rentals.venue.save'),
    'kinds', jsonb_build_array('Gym', 'Cafeteria', 'Auditorium', 'Field', 'Classroom', 'Library'),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('key', l.key, 'name', l.name) order by l.name), '[]')
                   from (select key, name from records where kind = 'location' order by name limit 300) l),
    'venues', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'name', v.name, 'kind', v.kind, 'capacity', v.capacity,
                 'rates', v.rates, 'deposit', v.deposit, 'custodial_rate', v.custodial_rate, 'hvac_zone', v.hvac_zone,
                 'active', v.active, 'campus', l.name, 'campus_key', l.key,
                 'upcoming', (select count(*) from reservations r where r.venue = v.id and r.status = 'Approved' and lower(r.during) > now()))
                 order by l.name, v.name), '[]')
                 from (select * from venues order by name limit 300) v join records l on l.id = v.location));
end $$;

-- ------------------------------------------------------------------------------------------------ Blackouts
create or replace function rentals_app_blackouts() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare z text := _rentals_app_tz();
begin
  if not _rentals_app_staff() then
    return jsonb_build_object('allowed', false, 'reason',
      'Blackout dates are kept by Facility Rentals staff. Ask the Director of Facility Rentals if you should have them.');
  end if;
  return jsonb_build_object('allowed', true, 'can_save', _rentals_app_can('rentals.blackout.save'),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('key', l.key, 'name', l.name) order by l.name), '[]')
                   from (select key, name from records where kind = 'location' order by name limit 300) l),
    'blackouts', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'reason', b.reason,
                    'where', case when b.venue is not null then (select v.name || ', ' || _rentals_app_place(v.location) from venues v where v.id = b.venue)
                                  when b.location is not null then _rentals_app_place(b.location) else 'District-wide' end,
                    'starts', lower(b.during), 'ends', upper(b.during),
                    'from_words', to_char(lower(b.during) at time zone z, 'Dy, Mon FMDD, YYYY'),
                    'through_words', to_char((upper(b.during) - interval '1 second') at time zone z, 'Dy, Mon FMDD, YYYY'),
                    'past', upper(b.during) < now(),
                    'blocked', (select count(*) from reservations r join venues v on v.id = r.venue
                                 where r.status in ('Requested', 'Approved') and r.during && b.during
                                   and (r.venue = b.venue or (b.venue is null and (b.location = v.location or b.location is null)))))
                    order by lower(b.during)), '[]')
                    from (select * from rental_blackouts where upper(during) > now() - interval '180 days'
                           order by lower(during) desc limit 150) b));
end $$;

-- ------------------------------------------------------------------------------------------------ the renter's menu
-- Book a venue: the renter's own organization, and the venues with the price for its rate class.
create or replace function rentals_app_book() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare o rental_orgs;
begin
  select * into o from rental_orgs where id = current_renter_org();
  if not found then
    return jsonb_build_object('allowed', false, 'reason',
      'Book a venue is for a person signed in for a rental group. District staff book for a group from Requests.');
  end if;
  return jsonb_build_object('allowed', true,
    'org', jsonb_build_object('id', o.id, 'name', o.name, 'status', o.status, 'rate_class', o.rate_class,
                              'insurance_expires', o.insurance_expires),
    'notice_days', setting_num('rental_min_notice_days')::int,
    'layouts', (select coalesce(value, '[]') from settings where key = 'rental_layouts'),
    'venues', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'name', v.name, 'campus', _rentals_app_place(v.location),
                 'kind', v.kind, 'capacity', v.capacity,
                 'hourly', coalesce((v.rates ->> o.rate_class)::numeric, (v.rates ->> 'Commercial')::numeric, 0),
                 'custodial_rate', v.custodial_rate, 'deposit', v.deposit) order by v.name), '[]')
                 from (select * from venues where active order by name limit 300) v));
end $$;

-- My bookings: the renter's own organization's bookings and what it owes. Never another group's.
create or replace function rentals_app_my_bookings() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare oid uuid := current_renter_org();
begin
  if oid is null then
    return jsonb_build_object('allowed', false, 'reason',
      'My bookings is for a person signed in for a rental group. District staff see every booking on Requests.');
  end if;
  return jsonb_build_object('allowed', true,
    'org_name', (select name from rental_orgs where id = oid),
    'bookings', (select coalesce(jsonb_agg(x.j order by x.c desc), '[]') from (
                   select jsonb_build_object('id', r.id, 'event', r.event_name, 'venue_name', v.name, 'campus', _rentals_app_place(v.location),
                            'attendance', r.attendance, 'layout', r.layout, 'slot', _rentals_app_slot(r.during),
                            'total', (r.quote ->> 'total')::numeric, 'deposit', (r.quote ->> 'deposit')::numeric, 'waived', r.waived,
                            'balance', b.balance, 'paid', b.paid, 'status', r.status, 'status_reason', r.status_reason,
                            'can_cancel', r.status in ('Requested', 'Approved') and lower(r.during) > now()) j, r.created_at c
                     from reservations r join venues v on v.id = r.venue left join reservation_balances b on b.reservation = r.id
                    where r.org = oid order by r.created_at desc limit 100) x));
end $$;

grant execute on function rentals_app_overview(), rentals_app_requests(text), rentals_app_calendar(), rentals_app_payments(),
  rentals_app_organizations(), rentals_app_venues(), rentals_app_blackouts(), rentals_app_book(), rentals_app_my_bookings()
  to authenticated;
revoke execute on function rentals_app_overview(), rentals_app_requests(text), rentals_app_calendar(), rentals_app_payments(),
  rentals_app_organizations(), rentals_app_venues(), rentals_app_blackouts(), rentals_app_book(), rentals_app_my_bookings()
  from public, anon;

-- ------------------------------------------------------------------------------------------------ on the phone
-- Each screen shows to the same people as the website's menu (0281). Book a venue and My bookings are the renter's
-- menu (menu:renter).
select _register_app_screen('facility_rentals', 'Overview', 'Facility Rentals', 'Rentals overview', 'chart.bar.doc.horizontal', '_app_menu_may(text,text)', 10);
select _register_app_screen('facility_rentals', 'Requests', 'Facility Rentals', 'Booking requests', 'tray.full', '_app_menu_may(text,text)', 20);
select _register_app_screen('facility_rentals', 'Calendar', 'Facility Rentals', 'Rentals calendar', 'calendar', '_app_menu_may(text,text)', 30);
select _register_app_screen('facility_rentals', 'Payments', 'Facility Rentals', 'Rental payments', 'banknote', '_app_menu_may(text,text)', 40);
select _register_app_screen('facility_rentals', 'Organizations', 'Facility Rentals', 'Renter organizations', 'person.3', '_app_menu_may(text,text)', 50);
select _register_app_screen('facility_rentals', 'Venues', 'Facility Rentals', 'Venues and rates', 'building.2', '_app_menu_may(text,text)', 70);
select _register_app_screen('facility_rentals', 'Blackouts', 'Facility Rentals', 'Blackout dates', 'calendar.badge.minus', '_app_menu_may(text,text)', 80);
select _register_app_screen('facility_rentals', 'Book a venue', 'Facility Rentals', 'Book a venue', 'calendar.badge.plus', '_app_menu_may(text,text)', 90);
select _register_app_screen('facility_rentals', 'My bookings', 'Facility Rentals', 'My bookings', 'list.bullet.clipboard', '_app_menu_may(text,text)', 95);

select _hand_functions_to_app();
