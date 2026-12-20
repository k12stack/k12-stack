-- Demo district: game and event tickets in the Facility Rental Stack (0280). Synthetic only; never run in a real
-- district. Every event and ticket is flagged sample.
-- Shows: tonight's varsity football game at Fairview High with comp tickets, one already scanned at the gate and one
-- voided; a band concert next week at Lakeview Middle; the Rentals Coordinator hands out tickets and scans.
-- Dates are relative to the day the seed is loaded.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  hs uuid; ms uuid; game uuid; concert uuid; c record;
  coord uuid := 'd0000000-0000-0000-0000-00000000000c';
  holders text[] := array['Garcia family', 'Nguyen family', 'Visiting team staff', 'Booster club', 'Okafor family', 'Patel family'];
  i int;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from ticket_events where org_id = t) then return; end if;   -- run once
  select u.location into hs from org_units u join records r on r.id = u.location
   where u.org_id = t and u.kind = 'campus' and r.name ilike '%high%' order by r.name limit 1;
  select u.location into ms from org_units u join records r on r.id = u.location
   where u.org_id = t and u.kind = 'campus' and r.name ilike '%middle%' order by r.name limit 1;
  if hs is null or ms is null then return; end if;

  insert into ticket_events (title, kind, location, venue, starts_at, price, capacity, note, sample, created_by, org_id)
  values ('Varsity football vs. Riverside', 'Athletics', hs, 'Stadium, home side',
          (((now() at time zone 'America/Chicago')::date) + time '19:00') at time zone 'America/Chicago', 8, 1200, 'Clear bag rule at every gate.', true, coord, t)
  returning id into game;
  insert into ticket_events (title, kind, location, venue, starts_at, price, capacity, sample, created_by, org_id)
  values ('Winter band concert', 'Fine arts', ms, 'Auditorium', (((now() at time zone 'America/Chicago')::date + 7) + time '18:30') at time zone 'America/Chicago',
          5, 400, true, coord, t)
  returning id into concert;

  for i in 1 .. array_length(holders, 1) loop
    insert into event_tickets (event, serial, holder, kind, issued_by, issued_at, sample, org_id)
    values (game, _tk_serial(), holders[i], 'Comp', coord, now() - (i || ' hours')::interval, true, t);
  end loop;
  update event_tickets set scanned_at = now() - interval '5 minutes', scanned_by = coord
   where event = game and holder = 'Garcia family';
  update event_tickets set voided_at = now() - interval '2 hours', voided_by = coord, void_reason = 'Issued twice by mistake'
   where event = game and holder = 'Booster club';
  insert into event_tickets (event, serial, holder, kind, issued_by, sample, org_id)
  values (concert, _tk_serial(), 'Band parents', 'Comp', coord, true, t), (concert, _tk_serial(), 'Band parents', 'Comp', coord, true, t);
end $seed$;
