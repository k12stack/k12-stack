-- Game tickets (migration 0280) on the demo district: Facility Rentals sets up events and hands out tickets at no
-- charge; a ticket lets one person in once; a voided ticket and another day's ticket are turned away; the Wallet pass
-- words go only to the staff who hand tickets out; and a teacher or a renter sees none of it.
-- Run from the repo root, on a database with 0280 applied:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/game_tickets_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_tickets.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('tk' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('tk' || key)::uuid, key from demo_personas where person is not null;
create function tk_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('tk' || p_persona)::uuid::text, false) $$;
-- The test reads rows as the test's owner, since nobody signed in reads the ticket tables directly.
create function tk_game() returns uuid language sql security definer as $$ select id from ticket_events where title like 'Varsity football%' $$;
create function tk_ticket(p_holder text) returns event_tickets language sql security definer as $$
  select * from event_tickets where holder = p_holder order by issued_at limit 1 $$;
create function tk_concert_serial() returns text language sql security definer as $$
  select t.serial from event_tickets t join ticket_events e on e.id = t.event where e.title like 'Winter band%' limit 1 $$;
grant execute on function tk_as(text), tk_game(), tk_ticket(text), tk_concert_serial() to authenticated;

select t_ok((select count(*) from ticket_events) = 2 and (select count(*) from event_tickets) = 8,
            'The demo district has tonight''s game and the band concert, with eight tickets out');
select t_ok((select count(*) from app_screens where stack = 'facility_rentals' and screen = 'Game tickets') = 1,
            'Game tickets is a phone screen of Facility Rentals');
set role authenticated;

-- ===================================================================== Facility Rentals
select tk_as('fr_coordinator');
select t_ok((ticket_events_list() ->> 'allowed')::boolean and (ticket_events_list() ->> 'can_manage')::boolean
              and jsonb_array_length(ticket_events_list() -> 'events') = 2,
            'The Facility Rentals coordinator sees both events and can hand out tickets');
select t_ok(jsonb_array_length(ticket_event(tk_game()) -> 'tickets') = 6, 'and sees every ticket for the game');

create temp table tk_new as select ticket_issue(tk_game(), 'Visiting team bus', 2) r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'tickets') = 2 from tk_new), 'Handing out two tickets works');
select t_ok((select bool_and(x ->> 'serial' ~ '^[A-Z2-9]{12}$') from tk_new, jsonb_array_elements(r -> 'tickets') x),
            'each with a twelve-character code a person can read off a screen');
select t_ok(not (ticket_issue(tk_game(), 'Everyone', 21) ->> 'allowed')::boolean, 'More than twenty at a time is refused');
select t_ok(not (ticket_issue(tk_game(), 'x', 1) ->> 'allowed')::boolean, 'A ticket needs a holder''s name');

create temp table tk_code as select x ->> 'serial' s, (x ->> 'id')::uuid id from tk_new, jsonb_array_elements(r -> 'tickets') x limit 1;
select t_ok((ticket_scan((select s from tk_code)) ->> 'admit')::boolean, 'At the gate the new ticket lets them in');
select t_ok(not (ticket_scan((select s from tk_code)) ->> 'admit')::boolean
              and ticket_scan((select s from tk_code)) ->> 'said' like 'Already scanned%',
            'and the same code a second time does not');
select t_ok(not (ticket_scan('ZZZZZZZZZZZZ') ->> 'admit')::boolean, 'A made-up code does not');
select t_ok(not (ticket_scan((tk_ticket('Booster club')).serial) ->> 'admit')::boolean,
            'A voided ticket does not');
select t_ok(not (ticket_scan(tk_concert_serial()) ->> 'admit')::boolean,
            'A ticket for next week''s concert does not get in tonight');

select t_ok(not (ticket_void((select id from tk_code), 'no') ->> 'allowed')::boolean, 'Voiding needs a reason');
select t_ok((ticket_void((select id from tk_code), 'Bus cancelled') ->> 'allowed')::boolean, 'Voiding with a reason works');

select t_ok((ticket_pass_data((tk_ticket('Garcia family')).id) ->> 'allowed')::boolean
              and ticket_pass_data((tk_ticket('Garcia family')).id) ->> 'serial' ~ '^[A-Z2-9]{12}$',
            'The Wallet pass words come back for staff who hand tickets out');
select t_ok(not (ticket_pass_data((select id from tk_code)) ->> 'allowed')::boolean, 'but not for a voided ticket');

select t_ok((ticket_event_save(jsonb_build_object('title', 'JV volleyball', 'kind', 'Athletics',
               'campus', (ticket_events_list() -> 'campuses' -> 0 ->> 'value'), 'venue', 'Main gym',
               'starts_at', (now() + interval '3 days')::text, 'price', '3', 'capacity', '300')) ->> 'allowed')::boolean,
            'The coordinator can set up a new event');
select t_ok((ticket_event_save(jsonb_build_object('title', 'Class of 2027 graduation', 'kind', 'Graduation',
               'campus', (ticket_events_list() -> 'campuses' -> 0 ->> 'value'), 'venue', 'Stadium',
               'starts_at', (now() + interval '9 days')::text, 'price', '0', 'capacity', '4000')) ->> 'allowed')::boolean,
            'and a graduation (0783)');
select t_ok(not (ticket_event_save(jsonb_build_object('title', 'Old game', 'campus', (ticket_events_list() -> 'campuses' -> 0 ->> 'value'),
               'venue', 'Field', 'starts_at', (now() - interval '5 days')::text, 'capacity', '10')) ->> 'allowed')::boolean,
            'but not one in the past');

-- ===================================================================== Everyone else
select tk_as('campus_teacher');
select t_ok(not (ticket_events_list() ->> 'allowed')::boolean, 'A teacher is told game tickets are run by Facility Rentals');
select t_ok(not (ticket_issue(tk_game(), 'My family', 2) ->> 'allowed')::boolean, 'and can''t hand out tickets');
select t_ok(not (ticket_scan((tk_ticket('Garcia family')).serial) ->> 'allowed')::boolean,
            'or scan them');
select t_ok(not (ticket_pass_data((tk_ticket('Garcia family')).id) ->> 'allowed')::boolean,
            'or get a Wallet pass for someone else''s ticket');
select t_ok((select count(*) from event_tickets) = 0, 'and reads no ticket rows directly');

select tk_as('fr_renter');
select t_ok(not (ticket_events_list() ->> 'allowed')::boolean, 'A renter sees no game tickets');
