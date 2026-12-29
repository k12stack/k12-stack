-- 0804: a renter hears by email. One email when a request comes in (one for a whole series), when it is approved, turned down or
-- cancelled, before a balance is due, and when the booking is settled after the event or after a cancellation.
-- Only for dates still ahead, except the settling, and only from the moment of the act: nothing goes out for what already happened
-- when this arrives. Each notice leaves a small row (rental_notices), so it is never sent twice and staff see what became of it.
-- The email goes to the person who asked, or to the organization's contact. With no address on file, staff see that.
-- Checks: stacks/rentals/tests/rental_notices.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0804: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, s.k, s.v, 'District choice.', 'Facility Rentals', s.l, s.d, s.t, 'department:rentals', s.lo, s.hi from organizations o, (values
  ('rental_notices_on', 'true'::jsonb, 'Email renters about their bookings', 'A renter gets an email when a request comes in, when it is approved, turned down or cancelled, before a balance is due, and when the booking is settled. No sends none of them.', 'boolean', null::numeric, null::numeric),
  ('rental_balance_days', '7', 'Remind a renter of a balance (days before)', 'How many days before the event a renter who still owes gets one reminder. Weekday mornings only.', 'number', 1, 60)) s(k, v, l, d, t, lo, hi)
on conflict do nothing;

create table rental_notices (
  id bigserial primary key, reservation text not null references reservations(id) on delete cascade deferrable,
  what text not null check (what in ('requested', 'approved', 'denied', 'cancelled', 'balance', 'closed', 'refund')),
  mark text not null default '',   -- which one, where a booking can have more than one: the due date, or the refund
  to_email text, email uuid references email_outbox(id) on delete set null, at timestamptz not null default now());
comment on table rental_notices is 'Each notice a renter was sent about a booking, once (0804). No address means nobody could be told.';
select _org_table('rental_notices');
create unique index rental_notices_once on rental_notices (org_id, reservation, what, mark);
create index rental_notices_email on rental_notices (email);
select _legal_hold_guard_on('rental_notices');
-- Read only through the functions below; no policy lets a screen read it

create function _rental_day(p_during tstzrange) returns text language sql stable security definer set search_path = public as $$
  select to_char(lower(p_during) at time zone z, 'FMDay, FMMonth FMDD, YYYY, FMHH12:MI AM') || ' to ' || to_char(upper(p_during) at time zone z, 'FMHH12:MI AM') from (select _rentals_app_tz() z) t $$;
create function _rental_place(p_venue uuid) returns text language sql stable security definer set search_path = public as $$
  select concat_ws(', ', v.name, _rentals_app_place(v.location)) from venues v where v.id = p_venue $$;
-- Who hears about a booking: the person who asked for it, then the organization's contact, then anyone with its sign-in.
-- "signs_in" is whether anyone there can open the renter's own page.
create function _rental_contact(p_org uuid, p_asked uuid, out email text, out name text, out signs_in boolean) language sql stable security definer set search_path = public as $$
  select x.email, x.name, exists (select 1 from renter_accounts a where a.org = p_org and a.active)
    from (select null) one left join lateral (
      select a.email, a.name, 1 as n, a.created_at from renter_accounts a where a.org = p_org and a.active and a.auth_user_id = p_asked
      union all select o.contact_email, o.contact_name, 2, o.created_at from rental_orgs o where o.id = p_org and nullif(trim(o.contact_email), '') is not null
      union all select a.email, a.name, 3, a.created_at from renter_accounts a where a.org = p_org and a.active
      order by 3, 4 limit 1) x on true $$;

-- One email about one or more bookings of one renter. A booking already told about this is left out; with none left, nothing goes.
create function _rental_tell(p_ids text[], p_what text, p_mark text, p_subject text, p_body text) returns uuid language plpgsql security definer set search_path = public as $$
declare r reservations; c record; fresh text[]; mail uuid;
begin
  if not coalesce((_setting('rental_notices_on') #>> '{}')::boolean, true) then return null; end if;
  with put as (insert into rental_notices (reservation, what, mark) select x, p_what, coalesce(p_mark, '') from unnest(p_ids) x on conflict (org_id, reservation, what, mark) do nothing returning reservation)
    select array_agg(reservation) into fresh from put;
  if fresh is null then return null; end if;
  select * into r from reservations where id = fresh[1];
  select * into c from _rental_contact(r.org, r.requested_by_renter);
  mail := _queue_email('rentals:' || p_what, null, c.email, c.name, p_subject,
    format(E'Hello%s,\n\n%s\n\n%s\n%s', coalesce(' ' || nullif(split_part(trim(c.name), ' ', 1), ''), ''), p_body, _district_display(), 'Facility Rentals'),
    case when c.signs_in then _portal_link('rentals') end, case when c.signs_in then 'Open your bookings' end);
  update rental_notices set email = mail, to_email = case when mail is not null then lower(trim(c.email)) end where reservation = any (fresh) and what = p_what and mark = coalesce(p_mark, '');
  return mail;
end $$;

-- What became of the last email about a booking, for staff
create function _rental_told(p_id text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('what', n.what, 'on', (n.at at time zone _rentals_app_tz())::date, 'ok', coalesce(e.status in ('Queued', 'Sending', 'Sent'), false),
      'words', case when n.to_email is null then format('Not emailed (%s): no address on file for this renter.', w.word)
        when e.status = 'Failed' then format('The email (%s) to %s didn''t go through. Call them.', w.word, n.to_email)
        when e.status = 'Skipped' then format('Not emailed (%s): %s', w.word, coalesce(e.error, 'the email was skipped.'))
        else format('Emailed %s on %s (%s)', n.to_email, to_char(n.at at time zone _rentals_app_tz(), 'FMMon FMDD'), w.word) end)
    from (select * from rental_notices where reservation = p_id order by at desc, id desc limit 1) n left join email_outbox e on e.id = n.email
      cross join lateral (select case n.what when 'requested' then 'request received' when 'approved' then 'approved' when 'denied' then 'turned down' when 'cancelled' then 'cancelled'
        when 'balance' then 'balance due' when 'closed' then 'closed out' else 'money back' end word) w $$;
create function rental_told_list() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); staff boolean := coalesce(_rentals_app_staff(), false);   -- anyone else on staff: only the bookings they asked for, as on Requests
begin
  if me is null and not staff then return jsonb_build_object('allowed', false, 'reason', 'This list is for district staff. A renter sees each booking on My bookings.'); end if;
  return jsonb_build_object('allowed', true, 'told', (select coalesce(jsonb_object_agg(x.reservation, _rental_told(x.reservation)), '{}') from (select n.reservation from rental_notices n join reservations r on r.id = n.reservation
    where staff or r.requested_by_staff = me group by n.reservation order by max(n.at) desc limit 500) x));
end $$;

-- ---------------------------------------------------------------- the notices
create function rentals_tell_renter(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare ev events; r reservations; head text; owed numeric; f rental_refunds; pay date;
begin
  select * into ev from events where id = p_event;
  select * into r from reservations where id = ev.payload ->> 'reservation';
  if r.id is null then return; end if;
  head := format(E'%s\n%s\n%s', r.event_name, _rental_day(r.during), _rental_place(r.venue));
  if ev.name in ('rentals.reservation.approved', 'rentals.reservation.denied', 'rentals.reservation.cancelled') and lower(r.during) <= now() then return; end if;
  if ev.name = 'rentals.reservation.approved' then
    owed := coalesce((select balance from reservation_balances where reservation = r.id), 0); pay := (lower(r.during) at time zone _rentals_app_tz())::date;
    perform _rental_tell(array[r.id], 'approved', '', format('Approved: %s', r.event_name), format(E'Your booking is approved.\n\n%s\n\n%s\n\nIf your plans change, cancel as soon as you can so another group can use the space.', head,
      case when owed > 0 then format('%s is due by %s. Pay the district before the event.', money_text(owed), to_char(pay, 'FMMonth FMDD, YYYY')) else 'Nothing is due.' end));
  elsif ev.name = 'rentals.reservation.denied' then
    perform _rental_tell(array[r.id], 'denied', '', format('Not approved: %s', r.event_name), format(E'The district could not approve your request.\n\n%s\n\nWhy: %s\n\nYou can ask for another date or space.', head, r.status_reason));
  elsif ev.name = 'rentals.reservation.cancelled' then
    perform _rental_tell(array[r.id], 'cancelled', '', format('Cancelled: %s', r.event_name), format(E'This booking is cancelled. The space is no longer held for you.\n\n%s%s%s', head, case when nullif(trim(r.status_reason), '') is not null then E'\n\nWhy: ' || trim(r.status_reason) else '' end,
      case when exists (select 1 from rental_payments p where p.reservation = r.id and p.amount > 0) then E'\n\nThe district decides what part of your payment goes back, and we email you when it does.' else '' end));
  elsif ev.name = 'rentals.reservation.completed' then
    -- Money going back waits for Finance's answer, and that is the email. Without Finance here, nobody else will say it
    if coalesce((ev.payload ->> 'deposit_refund')::numeric, 0) > 0 and _stack_on('finance') then return; end if;
    owed := coalesce((ev.payload ->> 'still_owed')::numeric, 0);
    perform _rental_tell(array[r.id], 'closed', coalesce(extract(epoch from r.closed_at)::text, ''), format('Closed out: %s', r.event_name), format(E'The district has closed out your booking.\n\n%s\n\n%s\n\nThe final amount is %s.%s', head, r.status_reason, money_text(coalesce(r.final_amount, 0)),
      case when owed > 0 then format(' You still owe %s. Pay the district, or call Facility Rentals if you think it is wrong.', money_text(owed)) else ' You owe nothing.' end));
  elsif ev.name = 'finance.rental_refund.decided' and ev.payload ->> 'status' = 'Approved' and ev.payload ->> 'kind' = 'Return' then
    perform _rental_tell(array[r.id], 'refund', coalesce(ev.payload ->> 'refund', ''), format('Money back: %s', r.event_name), format(E'%s goes back to you.\n\n%s\n\nThe final amount for this booking is %s. The district sends the rest of what you paid. Call Facility Rentals with any question.',
      money_text((ev.payload ->> 'amount')::numeric), head, money_text(coalesce(r.final_amount, 0))));
  end if;
end $$;
insert into subscriptions (stack, pattern, purpose, handler)
select 'rentals', p, 'Email the renter', 'rentals_tell_renter' from unnest(array['rentals.reservation.approved', 'rentals.reservation.denied', 'rentals.reservation.cancelled', 'rentals.reservation.completed']) p;
-- One stack acts once on an event, and this one already listens for Finance's answer
do $$ begin perform pg_temp.swap('rentals_on_refund(bigint)', $x$  if r.id is null or st = 'Waiting' or r.closed_by is null then return; end if;$x$, $x$  if r.id is not null and st = 'Approved' then perform rentals_tell_renter(p_event); end if;
  if r.id is null or st = 'Waiting' or r.closed_by is null then return; end if;$x$); end $$;

-- A request: one email for all the dates that were taken, after the last one is in
create function _rental_tell_requested(p_ids text[]) returns void language plpgsql security definer set search_path = public as $$
declare r reservations; n int := cardinality(p_ids); days text;
begin
  select * into r from reservations where id = p_ids[1];
  if r.id is null or lower(r.during) <= now() then return; end if;
  select string_agg(_rental_day(x.during), E'\n' order by x.during) into days from (select during from reservations where id = any (p_ids) order by during limit 12) x;
  if n > 12 then days := days || format(E'\nand %s more', n - 12); end if;
  perform _rental_tell(p_ids, 'requested', '', format('We have your request: %s', r.event_name), format(E'The district has your request. It is not approved yet, so don''t invite people until you hear from us.\n\n%s\n%s\n%s\n\nEstimated total: %s%s. Facility Rentals checks your insurance and the dates, then emails you an answer.',
    r.event_name, days, _rental_place(r.venue), money_text((r.quote ->> 'total')::numeric), case when n > 1 then ' for each date' else '' end));
end $$;
do $$ begin
  perform pg_temp.swap('request_reservation(uuid,text,timestamptz,timestamptz,int,text,int,int,jsonb,text,text,int,uuid)', $x$  return jsonb_build_object('allowed', true, 'series', series_id, 'dates', v_out);$x$,
    $x$  if jsonb_path_exists(v_out, '$[*].id') then perform _rental_tell_requested(array(select d ->> 'id' from jsonb_array_elements(v_out) d where d ? 'id')); end if;
  return jsonb_build_object('allowed', true, 'series', series_id, 'dates', v_out);$x$);
  -- After a cancellation, what goes back is Finance's answer. When nothing does, or Finance isn't here, this is the answer
  perform pg_temp.swap('propose_cancel_refund(text,numeric,text)', $x$  return jsonb_build_object('allowed', true, 'id', p_id, 'back', round(p_amount, 2), 'kept', paid_ - round(p_amount, 2));$x$,
    $x$  if p_amount = 0 or not _stack_on('finance') then
    perform _rental_tell(array[p_id], 'closed', 'cancelled', format('About your payment: %s', r.event_name), format(E'You paid %s for %s, which was cancelled. %s\n\nCall Facility Rentals with any question.', money_text(paid_), r.event_name,
      case when p_amount = 0 then 'The district is keeping it.' else format('%s goes back to you.', money_text(round(p_amount, 2))) end));
  end if;
  return jsonb_build_object('allowed', true, 'id', p_id, 'back', round(p_amount, 2), 'kept', paid_ - round(p_amount, 2));$x$);
  -- Staff see on the phone what the website shows
  perform pg_temp.swap('_rentals_app_request(reservations)', $x$    'past', upper(r.during) < now(),$x$, $x$    'past', upper(r.during) < now(), 'told', _rental_told(r.id),$x$);
end $$;

-- Called each weekday morning with a district chosen. One email a renter, whatever they owe on; each booking is named once.
-- A booking approved in the last two days just had an email with the same amount and date in it.
create function _daily_rental_notices() returns int language plpgsql security definer set search_path = public as $$
declare o record; n int := 0; today date := (now() at time zone _rentals_app_tz())::date; days int := coalesce(setting_num('rental_balance_days'), 7)::int;
begin
  if not _stack_on('rentals') or not coalesce((_setting('rental_notices_on') #>> '{}')::boolean, true) then return 0; end if;
  for o in select x.org, x.asked, array_agg(x.id order by x.during) ids, sum(x.balance) owed, min(x.on_) first_, count(*) c,
        string_agg(format(E'%s\n%s\n%s\nDue by %s: %s', x.event_name, _rental_day(x.during), _rental_place(x.venue), to_char(x.on_, 'FMMonth FMDD, YYYY'), money_text(x.balance)), E'\n\n' order by x.during) lines
      from (select r.id, r.org, r.requested_by_renter asked, r.event_name, r.during, r.venue, b.balance, (lower(r.during) at time zone _rentals_app_tz())::date on_ from reservations r join reservation_balances b on b.reservation = r.id
             where r.org_id = current_org() and r.status = 'Approved' and b.balance > 0 and lower(r.during) > now() and coalesce(r.decided_at, r.created_at) < now() - interval '2 days'
               and not exists (select 1 from rental_notices k where k.reservation = r.id and k.what = 'balance')) x
     where x.on_ > today and x.on_ <= today + days group by x.org, x.asked loop
    if _rental_tell(o.ids, 'balance', '', format('%s due by %s', money_text(o.owed), to_char(o.first_, 'FMMonth FMDD')), format(E'You still have a balance on %s. Pay the district by the date shown.\n\n%s', case when o.c = 1 then 'your booking' else o.c || ' bookings' end, o.lines)) is not null then n := n + 1; end if;
  end loop;
  return n;
end $$;

do $$ declare f text; begin
  foreach f in array array['_rental_day(tstzrange)', '_rental_place(uuid)', '_rental_contact(uuid, uuid)', '_rental_tell(text[], text, text, text, text)', '_rental_told(text)', 'rental_told_list()', 'rentals_tell_renter(bigint)', '_rental_tell_requested(text[])', '_daily_rental_notices()'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
end $$;
grant execute on function rental_told_list() to authenticated;
select _hand_functions_to_app();
