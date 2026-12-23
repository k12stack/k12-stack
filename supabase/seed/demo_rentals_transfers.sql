-- Demo district: rentals that are over and wait to be closed out, transfer requests, and teams (0373, 0374).
-- Synthetic only; never run in a real district. Run after demo.sql, demo_campus.sql, demo_students.sql and demo_sis.sql.
--   Three events are over: a soccer awards night, paid; a craft market nobody paid for; and a choir festival already
--   closed out, whose deposit waits for Accounts Payable.
-- It only adds rows, and each only once.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  clerk uuid := 'd0000000-0000-0000-0000-00000000000c'; boss uuid := 'd0000000-0000-0000-0000-000000000007';
  x record; v uuid; r reservations; s timestamptz; ev bigint; sums jsonb;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_proc where proname = 'close_out_rental') or not exists (select 1 from people where org_id = t and id = clerk) then
    raise notice 'Load demo.sql on a database with 0373 first; skipping close-outs.'; return;
  end if;
  for x in select * from (values
      ('Main gym', 'RBE', 'd0000000-0000-0000-0000-0000000000a1'::uuid, 'Soccer awards night', 90, 3, 18, 2, true, false),
      ('Cafeteria', 'RBE', 'd0000000-0000-0000-0000-0000000000a2'::uuid, 'Holiday craft market', 150, 5, 9, 4, false, false),
      ('Auditorium', 'FHS', 'd0000000-0000-0000-0000-0000000000a4'::uuid, 'Regional choir festival', 500, 12, 10, 5, true, true))
      q(venue, loc, org, ev, att, ago, hr, hrs, paid, closed) loop
    continue when exists (select 1 from reservations where org_id = t and event_name = x.ev);
    select n.id into v from venues n join records l on l.id = n.location where n.org_id = t and n.name = x.venue and l.key = x.loc;
    continue when v is null;
    s := ((now() at time zone _rentals_app_tz())::date - x.ago + make_time(x.hr, 0, 0)) at time zone _rentals_app_tz();
    insert into reservations (org, venue, event_name, attendance, during, quote, requested_by_staff, created_at, org_id)
      values (x.org, v, x.ev, x.att, tstzrange(s, s + make_interval(hours => x.hrs)), rental_quote(v, x.org, tstzrange(s, s + make_interval(hours => x.hrs))), clerk, s - interval '25 days', t) returning * into r;
    update reservations set status = 'Approved', decided_by = boss, decided_at = s - interval '20 days' where id = r.id returning * into r;
    if x.paid then
      insert into rental_payments (reservation, amount, method, reference, received_by, received_at, org_id) values (r.id, (r.quote ->> 'total')::numeric, 'Check', 'Demo check', clerk, s - interval '10 days', t);
      perform _publish('rentals.payment.received', jsonb_build_object('reservation', r.id, 'amount', (r.quote ->> 'total')::numeric), null);
    end if;
    if x.closed then
      sums := _rental_close_sum(r, 0, 1);
      update reservations set status = 'Completed', condition = 'Needs cleaning', damage = 0, extra_hours = 1, extra_charge = (sums ->> 'extra_charge')::numeric, final_amount = (sums ->> 'final_amount')::numeric,
        status_reason = format('Left: needs cleaning. 1 extra hour, %s. %s goes back to you once Finance approves it.', money_text((sums ->> 'extra_charge')::numeric), money_text((sums ->> 'back')::numeric)),
        closed_by = clerk, closed_at = s + interval '1 day' where id = r.id;
      perform _publish('rentals.reservation.completed', jsonb_build_object('reservation', r.id, 'event_name', x.ev, 'customer', (select name from rental_orgs where id = x.org),
        'deposit_refund', (sums ->> 'back')::numeric, 'still_owed', (sums ->> 'owed')::numeric, 'final_amount', (sums ->> 'final_amount')::numeric, 'damage', 0,
        'extra_charge', (sums ->> 'extra_charge')::numeric, 'closed_by', clerk), null);
    end if;
  end loop;
end $seed$;
