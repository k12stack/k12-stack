-- The Facility Rental Stack's screens on the phone (migration 0283), on the demo district: who is given each screen,
-- what each reader returns, that a reader shows no more than the website would, and that a renter sees only their
-- own group's bookings.
-- Run from the repo root, on a database with 0283 applied:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/rentals_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_facility_rentals_screens.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('fr' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('fr' || key)::uuid, key from demo_personas where person is not null;
-- A person signed in for the demo soccer club, the way start_demo signs in the Outside renter.
insert into auth.users (id, is_anonymous) values (md5('fr-renter')::uuid, true);
insert into renter_accounts (auth_user_id, org, name, email, demo, org_id)
values (md5('fr-renter')::uuid, 'd0000000-0000-0000-0000-0000000000a1', 'Demo renter', 'demo-renter@example.org', true,
        'a0000000-0000-0000-0000-000000000001');
insert into auth.users (id, is_anonymous) values (md5('fr-nobody')::uuid, true);

create function fr_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('fr' || p_persona)::uuid::text, false) $$;
-- The person's Facility Rentals phone screens, by their website menu names.
create function fr_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by s ->> 'screen' collate "C"), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
   where s ->> 'stack' = 'facility_rentals' and s ->> 'screen' not in ('Settings', 'Import', 'Signatures', 'Game tickets') $$;
-- Counts read as the test's owner, to compare with what a reader gives a person.
create function fr_count(p_sql text) returns bigint language plpgsql security definer as $$
declare n bigint; begin execute p_sql into n; return n; end $$;
-- The menu rule as the phone's area list reads it, for the renter, who has no staff record.
create function fr_may(p_screen text) returns boolean language sql security definer as $$
  select _app_menu_may('facility_rentals', p_screen) $$;
create function fr_library_request() returns text language sql security definer as $$
  select id from reservations where event_name = 'Coaches certification class' $$;
grant execute on function fr_as(text), fr_screens(), fr_count(text), fr_may(text), fr_library_request() to authenticated;

select t_ok((select count(*) from app_screens where stack = 'facility_rentals' and may = '_app_menu_may(text,text)'::regprocedure) = 9,
            'Nine Facility Rentals screens are registered with the website''s menu rule');
select t_ok((select count(*) from rental_blackouts) = 4, 'The demo has four blackout dates');
\i supabase/seed/demo_facility_rentals_screens.sql
select t_ok((select count(*) from rental_blackouts) = 4, 'and loading the seed again adds none');
select t_ok((select count(*) from rental_blackouts b join reservations r on r.during && b.during
               join venues v on v.id = r.venue
              where r.status in ('Requested', 'Approved')
                and (r.venue = b.venue or (b.venue is null and (b.location = v.location or b.location is null)))) = 0,
            'No demo blackout lands on a demo booking, so the demo''s requests can still be approved');
set role authenticated;

-- ===================================================================== who gets which screen
select fr_as('fr_director');
select t_ok(fr_screens() = array['Blackouts', 'Calendar', 'Organizations', 'Overview', 'Payments', 'Requests', 'Venues'],
            'The Director of Facility Rentals gets the seven staff screens, and not the renter''s two');
select fr_as('fr_coordinator');
select t_ok(fr_screens() = array['Blackouts', 'Calendar', 'Organizations', 'Overview', 'Payments', 'Requests', 'Venues'],
            'The Rentals Coordinator gets the same seven');
select fr_as('supt_facility_rentals');
select t_ok(fr_screens() @> array['Overview', 'Requests', 'Calendar', 'Payments'], 'The superintendent gets them to read');
select fr_as('wo_chief');
select t_ok(fr_screens() @> array['Overview', 'Requests'], 'The operations chief over Facility Rentals gets them');
select fr_as('campus_teacher');
select t_ok(fr_screens() = '{}', 'A teacher gets none of them');
select fr_as('wo_tech');
select t_ok(fr_screens() = '{}', 'A Maintenance technician gets none of them');
select set_config('request.jwt.claim.sub', md5('fr-renter')::uuid::text, false);
select t_ok(fr_may('Book a venue') and fr_may('My bookings'), 'A renter''s menu gives them Book a venue and My bookings');
select t_ok(not fr_may('Requests') and not fr_may('Payments'), 'and none of the staff screens');

-- ===================================================================== each reader, for Facility Rentals staff
select fr_as('fr_coordinator');
select t_ok((rentals_app_overview() ->> 'allowed')::boolean
              and (rentals_app_overview() ->> 'waiting')::int = fr_count('select count(*) from reservations where status = ''Requested''')
              and (rentals_app_overview() ->> 'waiting')::int > 0
              and jsonb_array_length(rentals_app_overview() -> 'next') between 1 and 8,
            'Overview: what waits for a decision and what is next, as on the website');
select t_ok(jsonb_array_length(rentals_app_requests('Requested') -> 'requests') = fr_count('select count(*) from reservations where status = ''Requested''')
              and jsonb_array_length(rentals_app_requests('All') -> 'requests') = fr_count('select count(*) from reservations'),
            'Requests: every booking for staff, by status');
select t_ok((select bool_and(x -> 'checks' is not null and x -> 'checks' ->> 'problem' is null)
               from jsonb_array_elements(rentals_app_requests('Requested') -> 'requests') x),
            'Each waiting request carries the checks approval runs, and the demo''s pass them');
select t_ok((rentals_app_requests('Requested') ->> 'can_decide')::boolean and not (rentals_app_requests('Requested') ->> 'can_waive')::boolean,
            'The coordinator may decide requests but not waive fees (a Director''s step)');
select t_ok(not (rentals_app_requests('Sometime') ->> 'allowed')::boolean, 'A list that isn''t one is refused');
select t_ok((select count(*) from jsonb_array_elements(rentals_app_calendar() -> 'items') x where x ->> 'kind' = 'blackout') = 3
              and (select count(*) from jsonb_array_elements(rentals_app_calendar() -> 'items') x where x ->> 'kind' = 'booking') > 0,
            'Calendar: upcoming bookings and the three blackouts still ahead');
select t_ok(jsonb_array_length(rentals_app_payments() -> 'received') = fr_count('select count(*) from rental_payments')
              and jsonb_array_length(rentals_app_payments() -> 'due') > 0 and (rentals_app_payments() ->> 'can_record')::boolean,
            'Payments: balances due and payments received, and the coordinator records payments');
select t_ok(jsonb_array_length(rentals_app_organizations() -> 'orgs') = fr_count('select count(*) from rental_orgs')
              and (rentals_app_organizations() ->> 'can_verify')::boolean,
            'Organizations: every renter group, and the coordinator verifies them');
select t_ok(not (rentals_app_organizations()::text ~ 'demo-renter@example.org'), 'with no renter''s contact details');
select t_ok(jsonb_array_length(rentals_app_venues() -> 'venues') = fr_count('select count(*) from venues')
              and jsonb_array_length(rentals_app_venues() -> 'campuses') > 0 and not (rentals_app_venues() ->> 'can_save')::boolean,
            'Venues: every venue, and only a Manager or above changes rates');
select t_ok(jsonb_array_length(rentals_app_blackouts() -> 'blackouts') = 4 and (rentals_app_blackouts() ->> 'can_save')::boolean,
            'Blackouts: the four demo dates, and the coordinator adds them');
select fr_as('fr_director');
select t_ok((rentals_app_requests('Requested') ->> 'can_waive')::boolean and (rentals_app_venues() ->> 'can_save')::boolean,
            'The Director may waive fees and change venues');

-- A blackout over a waiting request shows on its card, and approval is refused as the website refuses it.
select t_ok((save_blackout((select (x -> 'slot' ->> 'starts')::timestamptz - interval '1 hour' from jsonb_array_elements(rentals_app_requests('Requested') -> 'requests') x where x ->> 'id' = fr_library_request()),
                           (select (x -> 'slot' ->> 'ends')::timestamptz + interval '1 hour' from jsonb_array_elements(rentals_app_requests('Requested') -> 'requests') x where x ->> 'id' = fr_library_request()),
                           'Band rehearsal', 'OPM') ->> 'allowed')::boolean,
            'The director adds a blackout over the library request');
select t_ok((select x -> 'checks' ->> 'problem' like 'District use: Band rehearsal%' from jsonb_array_elements(rentals_app_requests('Requested') -> 'requests') x
              where x ->> 'id' = fr_library_request()),
            'and the request''s card says the date is now taken for district use');
select t_ok(not (approve_reservation(fr_library_request()) ->> 'allowed')::boolean, 'and approving it is refused');

-- ===================================================================== no more than the website shows
select fr_as('wo_director');
select t_ok((request_reservation((select v.id from venues v where v.name = 'Cafeteria' limit 1), 'Maintenance team lunch',
               date_trunc('day', now()) + interval '70 days 17 hours', date_trunc('day', now()) + interval '70 days 19 hours', 20,
               'As is', 0, 0, '{}', null, 'once', 1, 'd0000000-0000-0000-0000-0000000000a2') ->> 'allowed')::boolean,
            'The Director of Maintenance books the cafeteria for a group');
select t_ok((rentals_app_requests('All') ->> 'allowed')::boolean and not (rentals_app_requests('All') ->> 'staff')::boolean
              and jsonb_array_length(rentals_app_requests('All') -> 'requests') = 1
              and rentals_app_requests('All') -> 'requests' -> 0 ->> 'event' = 'Maintenance team lunch',
            'and sees only that booking, as the website shows them');
select t_ok(not (rentals_app_overview() ->> 'allowed')::boolean and not (rentals_app_payments() ->> 'allowed')::boolean
              and not (rentals_app_organizations() ->> 'allowed')::boolean and not (rentals_app_calendar() ->> 'allowed')::boolean,
            'but none of the staff screens');
select fr_as('campus_teacher');
select t_ok(not (rentals_app_overview() ->> 'allowed')::boolean and not (rentals_app_requests('All') ->> 'allowed')::boolean
              and not (rentals_app_calendar() ->> 'allowed')::boolean and not (rentals_app_payments() ->> 'allowed')::boolean
              and not (rentals_app_organizations() ->> 'allowed')::boolean and not (rentals_app_venues() ->> 'allowed')::boolean
              and not (rentals_app_blackouts() ->> 'allowed')::boolean,
            'A teacher is refused every staff reader');
select t_ok(not (rentals_app_book() ->> 'allowed')::boolean and not (rentals_app_my_bookings() ->> 'allowed')::boolean,
            'and the renter''s two');
select t_ok(length(rentals_app_overview() ->> 'reason') > 20, 'with a reason that says what to do');
select set_config('request.jwt.claim.sub', md5('fr-nobody')::uuid::text, false);
select t_ok(not (rentals_app_requests('All') ->> 'allowed')::boolean and not (rentals_app_blackouts() ->> 'allowed')::boolean
              and not (rentals_app_my_bookings() ->> 'allowed')::boolean,
            'Someone signed in with no staff record and no rental group is refused');

-- ===================================================================== the renter
select set_config('request.jwt.claim.sub', md5('fr-renter')::uuid::text, false);
select t_ok((rentals_app_book() ->> 'allowed')::boolean and rentals_app_book() -> 'org' ->> 'name' like 'Demo Soccer Club%'
              and jsonb_array_length(rentals_app_book() -> 'venues') = fr_count('select count(*) from venues where active'),
            'Book a venue: the renter''s own group and the venues it can book');
select t_ok((select bool_and((x ->> 'hourly')::numeric >= 0) from jsonb_array_elements(rentals_app_book() -> 'venues') x)
              and (select (x ->> 'hourly')::numeric = 50 from jsonb_array_elements(rentals_app_book() -> 'venues') x where x ->> 'name' = 'Main gym'),
            'each priced at the group''s own rate class (Nonprofit)');
select t_ok(jsonb_array_length(rentals_app_my_bookings() -> 'bookings') = fr_count('select count(*) from reservations where org = ''d0000000-0000-0000-0000-0000000000a1''')
              and jsonb_array_length(rentals_app_my_bookings() -> 'bookings') > 0,
            'My bookings: every booking of the renter''s group');
select t_ok(not (rentals_app_my_bookings()::text ~ 'Maintenance team lunch|Club volleyball|PTA fall'), 'and no other group''s');
select t_ok(not (rentals_app_overview() ->> 'allowed')::boolean and not (rentals_app_requests('All') ->> 'allowed')::boolean
              and not (rentals_app_payments() ->> 'allowed')::boolean and not (rentals_app_venues() ->> 'allowed')::boolean,
            'A renter is refused the staff readers');
select t_ok((rental_quote((select (x ->> 'id')::uuid from jsonb_array_elements(rentals_app_book() -> 'venues') x where x ->> 'name' = 'Main gym'),
               'd0000000-0000-0000-0000-0000000000a1',
               tstzrange(date_trunc('day', now()) + interval '20 days 23 hours', date_trunc('day', now()) + interval '21 days 1 hour')) ->> 'total')::numeric > 0,
            'The renter can price a date for their own group');
