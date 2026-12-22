-- Demo district: blackout dates in the Facility Rental Stack, for the phone's Blackouts and Calendar screens (0283).
-- Synthetic only; never run in a real district. The demo had none, so both screens were empty.
-- Shows: a district-wide closure a few days out, STAAR testing at Founders High, the Riverbend Elementary main gym
-- floor being refinished, and a staff development day that has passed. None of them overlaps a demo booking, so the
-- demo's requests can still be approved. Dates are relative to the district's own day when the seed is loaded.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  z text; today date; fhs uuid; opm uuid; gym uuid;
  director uuid := 'd0000000-0000-0000-0000-000000000007';
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from rental_blackouts where org_id = t) then return; end if;   -- run once
  z := coalesce((select value #>> '{}' from settings where key = 'district_timezone' and org_id = t), 'America/Chicago');
  today := (now() at time zone z)::date;
  select id into fhs from records where org_id = t and kind = 'location' and key = 'FHS';
  select id into opm from records where org_id = t and kind = 'location' and key = 'OPM';
  select v.id into gym from venues v join records l on l.id = v.location
   where v.org_id = t and l.key = 'RBE' and v.name = 'Main gym';
  if fhs is null or opm is null or gym is null then return; end if;

  insert into rental_blackouts (venue, location, during, reason, created_by, org_id) values
    (null, null, tstzrange(((today + 3)::timestamp) at time zone z, ((today + 6)::timestamp) at time zone z),
     'Buildings closed for the holiday', director, t),
    (null, fhs, tstzrange(((today + 60)::timestamp) at time zone z, ((today + 62)::timestamp) at time zone z),
     'STAAR testing', director, t),
    (gym, null, tstzrange(((today + 46)::timestamp) at time zone z, ((today + 51)::timestamp) at time zone z),
     'Gym floor refinishing', director, t),
    (null, opm, tstzrange(((today - 20)::timestamp) at time zone z, ((today - 19)::timestamp) at time zone z),
     'Staff development day', director, t);
end $seed$;
