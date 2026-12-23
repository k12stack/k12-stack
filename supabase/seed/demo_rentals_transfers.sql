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
    -- An older load of this demo may have the room booked that day: take the nearest earlier day it was free
    while exists (select 1 from reservations where venue = v and status = 'Approved' and during && tstzrange(s, s + make_interval(hours => x.hrs))) loop
      s := s - interval '1 day';
    end loop;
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

-- A second elementary campus joins the org chart, because a transfer needs somewhere to go.
-- Transfers: the demo district has written rules, opened requests and entered seats. One family waits for a decision, one
-- has an offer to answer, one was told no. Teams: a running club at Riverbend Elementary and a track team at Founders High,
-- with physicals and one form on file for some students, out of date for one and missing for others.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; dir uuid := 'd0000000-0000-0000-0000-000000000041'; office uuid := 'd2000000-0000-0000-0000-000000000003';
  y uuid; y2 uuid; x record; tm uuid; today date := current_date; n int := 0;
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from pg_proc where proname = 'ask_transfer') or not exists (select 1 from students where org_id = t and id = 'd5100000-0000-0000-0000-000000000082') or not exists (select 1 from people where org_id = t and id = dir) then
    raise notice 'Load demo.sql, demo_campus.sql, demo_students.sql and demo_sis.sql first; skipping transfers and teams.'; return;
  end if;
  begin perform sis_encrypt('x'); exception when others then raise notice 'Load demo_sis.sql first, which sets the encryption key; skipping transfers and teams.'; return; end;
  select id into y from school_years where org_id = t and status = 'Current'; select id into y2 from school_years where org_id = t and status = 'Planning' order by starts_on limit 1; y2 := coalesce(y2, y);
  insert into org_units (id, name, kind, reports_to, location, org_id)
    select 'campus_cce', replace(r.name, ' (demo)', ''), 'campus', 'cao', r.id, t from records r where r.org_id = t and r.kind = 'location' and r.key = 'CCE' and not exists (select 1 from org_units u where u.org_id = t and u.location = r.id);
  update settings set value = 'true' where org_id = t and key = 'transfer_requests_open' and value = 'false' and set_by is null;
  update settings set value = to_jsonb('Demo rules, written for this sample district. A family may ask once a year for another campus. Seats go to the campus''s own families first. A transfer lasts one school year.'::text)
   where org_id = t and key = 'transfer_rules_text' and value = '""';
  update settings set value = '365' where org_id = t and key = 'athletics_physical_days' and value = '0' and set_by is null;

  insert into transfer_seats (campus, year, grade, seats, set_by, org_id)
    select r.id, v.yr, v.g, v.n, dir, t from (values ('CCE', y2, '3', 4), ('CCE', y2, 'K', 6), ('CCE', y, '3', 1), ('CCE', y, 'K', 0), ('RBE', y2, '3', 0)) v(k, yr, g, n) join records r on r.kind = 'location' and r.key = v.k and r.org_id = t
  on conflict do nothing;
  for x in select * from (values
      ('d5100000-0000-0000-0000-000000000082'::uuid, 'CCE', y2, 'Our new house is a few minutes from that school. (Demo)', 'Asked', null, null::date, 3),
      ('d5100000-0000-0000-0000-000000000089', 'CCE', y, 'Hugo''s grandmother can pick him up there while we work. (Demo)', 'Offered', 'There is a seat in grade 3, and the request follows the district''s rules.', today + 20, 9),
      ('d5100000-0000-0000-0000-000000000084', 'CCE', y2, 'We would like the dual language classes. (Demo)', 'Asked', null, null, 1),
      ('d5100000-0000-0000-0000-000000000065', 'CCE', y, 'She has friends there. (Demo)', 'Not approved', 'Cypress Creek has no open seats in kindergarten this year. You can ask again for next year.', null, 30)) v(s, k, yr, why, st, said, starts, ago) loop
    continue when exists (select 1 from transfer_requests where student = x.s);
    insert into transfer_requests (student, year, from_campus, to_campus, grade, guardian, asked_at, reason_enc, status, decided_by, decided_at, decision, starts_on, org_id)
      select s.id, x.yr, s.campus, (select id from records where kind = 'location' and key = x.k and org_id = t), s.grade, (select guardian from student_guardians where student = s.id and is_primary), now() - make_interval(days => x.ago), sis_encrypt(x.why),
             x.st, case when x.st <> 'Asked' then dir end, case when x.st <> 'Asked' then now() - make_interval(days => x.ago - 1) end, x.said, x.starts, t from students s where s.id = x.s;
  end loop;

  insert into athletic_forms (key, label, days, org_id) values ('parent_permission', 'Parent permission', 365, t) on conflict do nothing;
  for x in select * from (values ('RBE', 'Running', 'Riverbend running club', '3', 'd0000000-0000-0000-0000-000000000012'::uuid), ('FHS', 'Track and field', 'Founders varsity track', '12', null)) v(k, sport, nm, g, coach) loop
    continue when exists (select 1 from athletic_teams where org_id = t and name = x.nm);
    insert into athletic_teams (campus, year, sport, name, created_by, org_id) select id, y, x.sport, x.nm, dir, t from records where kind = 'location' and key = x.k and org_id = t returning id into tm;
    if x.coach is not null then
      insert into athletic_coaches (team, person, added_by, org_id) values (tm, x.coach, dir, t) on conflict do nothing;
      insert into person_capabilities (person_id, capability, effect, reason, granted_by, org_id) values (x.coach, 'sis.athletics.view', 'grant', 'Coaches a team', dir, t) on conflict do nothing;
    end if;
    insert into athletic_rosters (team, student, joined_on, added_by, org_id)
      select tm, s.id, today - 40, dir, t from (select s.id from students s join records r on r.id = s.campus where s.org_id = t and r.key = x.k and s.grade = x.g and s.status = 'enrolled' order by s.id limit 8) s on conflict do nothing;
    insert into athletic_on_file (student, item, dated, recorded_by, org_id)
      select q.student, i.item, today - case when q.n = 2 then 400 else 50 + q.n::int end, dir, t from (select student, row_number() over (order by student) n from athletic_rosters where team = tm) q, (values ('physical', 5), ('parent_permission', 6)) i(item, upto) where q.n <= i.upto on conflict do nothing;
  end loop;
end $seed$;
