-- Demo district: times of day in the district's own zone (live check, Dec 24). Synthetic only; never run in a real district.
-- Until Dec 24 the loader ran on a server set to Greenwich time, so a sample written "at 8:00" was stored as 8:00 there,
-- which is 2:00 or 3:00 in the morning in Texas: a volleyball tournament at 2:00 AM, buses inspected at midnight, homework
-- due at 10:00 AM. A load skips what is there already, so those rows never righted themselves. This puts each one at the
-- hour its own seed file gives it. It changes nothing on a district loaded since, and nothing the second time. Histories
-- that only grow (an appraisal's, a records request's, the audit log) are left as they are.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; z text; x record; far boolean; n int; sets text; c text;
begin
  if not exists (select 1 from organizations where id = t and kind = 'demo') then return; end if;
  perform set_config('k12.org', t::text, true);
  perform set_config('k12.cloning', 'on', true);            -- sample rows put right, not somebody's work: no notices, no steps, no history
  z := coalesce(nullif((select value #>> '{}' from settings where org_id = t and key = 'district_timezone'), ''), 'America/Chicago');

  -- One time of day (or a few) that a seed file writes. A row is moved when its Greenwich clock says that time and the
  -- district's does not. together: these hours are close enough to be taken for each other, so the whole set is moved or none.
  for x in select * from (values
      ('assignments', 'due_at', '{16:00}', '{}', $q$instructions like 'Demo assignment (synthetic)%'$q$, false),
      ('submissions', 'submitted_at', '{16:00}', '{}', $q$assignment in (select id from assignments where instructions like 'Demo assignment (synthetic)%')$q$, false),
      ('grades', 'graded_at', '{16:00}', '{}', $q$assignment in (select id from assignments where instructions like 'Demo assignment (synthetic)%')$q$, false),
      ('grades', 'released_at', '{16:00}', '{}', $q$assignment in (select id from assignments where instructions like 'Demo assignment (synthetic)%')$q$, false),
      ('class_units', 'publish_at', '{00:00}', '{}', 'true', false),
      ('attendance_rolls', 'taken_at', '{08:20}', '{}', 'true', false),
      ('tr_vehicle_readings', 'at', '{06:00,15:30}', '{}', 'sample', false),
      ('tr_inspections', 'submitted_at', '{06:05,06:06,06:07,06:08,06:09,06:10,06:11}', '{}', $q$sample and kind = 'Pre-trip'$q$, false),
      ('tr_inspections', 'submitted_at', '{16:20,16:21,16:22,16:23,16:24}', '{}', $q$sample and kind = 'Post-trip'$q$, false),
      ('tr_trips', 'requested_at', '{10:00}', '{}', 'sample', false), ('tr_trips', 'decided_at', '{14:00}', '{}', 'sample', false),
      ('tr_trips', 'completed_at', '{09:00}', '{}', 'sample', false), ('tr_trip_vehicles', 'assigned_at', '{10:00}', '{}', 'true', false),
      ('ss_inspections', 'created_at', '{15:30}', '{}', 'sample', false), ('ss_week_notes', 'noted_at', '{09:00}', '{}', 'sample', false),
      ('ss_deficiencies', 'reported_at', '{15:30,16:00}', '{}', 'sample', false), ('ss_deficiencies', 'fixed_at', '{10:00}', '{}', 'sample', false),
      ('ss_deficiencies', 'rechecked_at', '{08:15}', '{}', 'sample', false),
      ('ss_deficiency_steps', 'at', '{15:30,16:00}', '{}', $q$step in ('Reported', 'Repair opened') and deficiency in (select id from ss_deficiencies where sample)$q$, false),
      ('ss_deficiency_steps', 'at', '{08:15,10:00}', '{}', $q$step like any ('{Fixed%,Re-checked%}') and deficiency in (select id from ss_deficiencies where sample)$q$, false),
      ('ss_drills', 'logged_at', '{16:00}', '{}', 'sample', false), ('ss_drills', 'created_at', '{09:00}', '{}', 'sample', false),
      ('work_orders', 'created_at', '{15:30}', '{}', 'id in (select work_order from ss_deficiencies where sample)', false),
      ('work_orders', 'completed_at', '{10:00}', '{}', 'id in (select work_order from ss_deficiencies where sample)', false),
      ('work_orders', 'created_at', '{08:00,09:00,10:00,11:00,12:00,13:00,14:00}', '{completed_at,due_at}', $q$note = 'Sample history'$q$, true),
      ('it_tickets', 'created_at', '{07:45,08:45,09:45,10:45,11:45,12:45,13:45,14:45}', '{resolved_at,due_at}', $q$note = 'Sample history'$q$, true),
      ('agenda_versions', 'published_at', '{10:00}', '{}', $q$note = 'Sample agenda for the demo.'$q$, false),
      ('board_packets', 'built_at', '{11:00}', '{}', 'sample', false), ('board_packets', 'published_at', '{12:00}', '{}', 'sample', false),
      ('staff_departures', 'recorded_at', '{15:00}', '{}', 'true', false),
      ('capital_assets', 'confirmed_at', '{15:00}', '{}', $q$note = 'Made up for the demo.'$q$, false),
      ('documents', 'created_at', '{15:00}', '{}', $q$id::text like 'b7000000-0000-4000-8000-0000000000e%'$q$, false),
      ('contract_choices', 'signed_at', '{12:00}', '{}', 'true', false),
      -- a day written as a day, which was stored as the evening before
      ('absences', 'requested_at', '{00:00}', '{}', 'true', false), ('absences', 'decided_at', '{00:00}', '{}', 'true', false),
      ('job_postings', 'approved_at', '{00:00}', '{}', 'true', false), ('pay_apps', 'submitted_at', '{00:00}', '{}', 'true', false),
      ('posted_grades', 'posted_at', '{00:00}', '{}', 'true', false), ('utility_bills', 'entered_at', '{00:00}', '{}', 'true', false),
      ('legal_config_versions', 'decided_at', '{00:00}', '{}', 'true', false)
    ) v (tbl, col, hours, with_it, which, together) loop
    if x.together then
      execute format('select coalesce(bool_or((%1$I at time zone $2)::time <> all ($3::time[])) and bool_and((%1$I at time zone ''UTC'')::time = any ($3::time[])), false) from %2$I where org_id = $1 and %3$s', x.col, x.tbl, x.which)
        into far using t, z, x.hours;
      continue when not far;
    end if;
    sets := '';
    foreach c in array array[x.col] || x.with_it::text[] loop   -- what has happened stays in the past
      sets := concat_ws(', ', nullif(sets, ''), format('%1$I = case when %1$I <= now() then least((%1$I at time zone ''UTC'') at time zone $2, now()) else (%1$I at time zone ''UTC'') at time zone $2 end', c));
    end loop;
    execute format('update %I set %s where org_id = $1 and (%s) and (%4$I at time zone ''UTC'')::time = any ($3::time[])%s', x.tbl, sets, x.which, x.col,
                   case when not x.together then format(' and (%I at time zone $2)::time <> all ($3::time[])', x.col) else '' end) using t, z, x.hours;
    get diagnostics n = row_count;
    if n > 0 then raise notice '% rows of %.% are at the hour they say', n, x.tbl, x.col; end if;
  end loop;

  -- Rentals (demo.sql, Part 2): the booking, the heating and cooling for it, and its setup work, whose title names the hour
  create temp table _moved on commit drop as
    select r.id, (lower(r.during) at time zone 'UTC') at time zone z - lower(r.during) as by_
      from reservations r join (values ('U10 soccer indoor practice', time '18:00'), ('PTA fall fundraiser dinner', '17:00'), ('Club volleyball tournament', '08:00'), ('Winter choir concert', '19:00'),
             ('Coaches certification class', '18:00'), ('Adult flag football league', '19:00'), ('Volleyball clinic', '16:00')) v (ev, at_) on v.ev = r.event_name
     where r.org_id = t and (lower(r.during) at time zone 'UTC')::time = v.at_ and (lower(r.during) at time zone z)::time <> v.at_;
  update reservations r set during = tstzrange(lower(r.during) + m.by_, upper(r.during) + m.by_, '[)') from _moved m where m.id = r.id and r.org_id = t;
  get diagnostics n = row_count;
  if n > 0 then raise notice '% rental bookings are at the hour they say', n; end if;
  update hvac_schedule h set on_at = h.on_at + m.by_, off_at = h.off_at + m.by_ from _moved m where m.id = h.reservation and h.org_id = t;
  update work_orders w set due_at = w.due_at + m.by_, title = format('Event setup: %s, %s', v.name, to_char(lower(r.during) at time zone z, 'Mon DD HH12:MI AM'))
    from _moved m join reservations r on r.id = m.id join venues v on v.id = r.venue
   where w.org_id = t and w.kind = 'Event setup' and w.client_ref = 'res:' || m.id;
  drop table _moved;
  perform set_config('k12.cloning', '', true);
end $seed$;
