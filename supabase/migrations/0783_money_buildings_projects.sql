-- 0783: finance, purchasing, rentals, energy, construction, work orders and planning say and do what is true (rivals audit,
-- December 2026).
-- Finance     Accepting a price difference, or saying a bill is not a duplicate, needs the person's own reason, and it stays on the bill.
--             Words a person reads no longer name a builder's document code, or say a public rule "has not been supplied".
-- Purchasing  The two disclosures cite the sections 0311 checked against the public code site on December 22, 2026.
-- Checks: stacks/finance/tests/plain_reasons.test.sql, stacks/rentals/tests/rentals.test.sql, core/tests/rentals_energy_finish_demo.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0783: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
-- Words only: where the sentence is gone already, there is nothing to do
create or replace function pg_temp.words(p_name text, p_from text, p_to text) returns void language plpgsql as $$
declare f regprocedure;
begin
  for f in select oid from pg_proc where proname = p_name and pronamespace = 'public'::regnamespace and position(p_from in prosrc) > 0 loop
    execute replace(replace(pg_get_functiondef(f), E'\r', ''), p_from, p_to);
  end loop;
end $$;

-- ---------------------------------------------------------------- a bill that didn't match: the reason is the person's own
do $$ begin
  perform pg_temp.swap('resolve_invoice(text,text,text)', $x$  if p_how = 'hold' then
    update$x$, $x$  if p_how in ('accept_variance', 'not_duplicate') and i.status in ('Match exception', 'Possible duplicate') and length(trim(coalesce(p_note, ''))) < 3 then
    return refuse('finance.match.resolve', case p_how when 'accept_variance' then 'Say why the difference is right to pay. An auditor reads it on the bill.'
      else 'Say what you compared and how the two bills differ. An auditor reads it on the bill.' end, i.id);
  end if;
  if p_how = 'hold' then
    update$x$);
  -- The match writes its own note, so the reason goes on after it
  perform pg_temp.swap('resolve_invoice(text,text,text)', $x$    perform match_invoice(i.id);
$x$, $x$    perform match_invoice(i.id);
    update invoices set note = concat_ws(' ', note, 'Not a duplicate: ' || trim(p_note)) where id = i.id;
    perform write_audit('finance.match.resolve', 'Allowed', i.id || ' is not a duplicate: ' || trim(p_note));
$x$);
end $$;

-- ---------------------------------------------------------------- words
do $$ begin
  perform pg_temp.words('receipt_account_check', 'closing the year (BF-20)', 'closing the year');
  perform pg_temp.words('vendor_payments_by_year', '(IRS instructions for information returns, V-14 in the source pack, not yet supplied)', '(the IRS instructions for information returns)');
  perform pg_temp.words('audit_working_papers', 'the AFR data feed specification has not been supplied.', 'K12 Stack has not loaded TEA''''s layout for the annual financial report yet.');
  perform pg_temp.words('check_investment', 'Not encoded: the statute text has not been supplied (UNVERIFIED', 'The system does not check this against the statute (UNVERIFIED');
  perform pg_temp.words('comm_overview', 'the texting rules (C-01) are not supplied', 'the law on school texts has not been checked yet');
  perform pg_temp.words('_gc_compose_action', '(the texting rules, C-01, are not supplied)', '(the law on school texts has not been checked yet)');
  perform pg_temp.words('draft_message', 'directory information policy (C-01) have not been supplied', 'directory information policy have not been checked yet');
  -- Payroll: the sentences only. What a run figures and what it refuses are the same.
  perform pg_temp.words('save_deduction_code', 'comes only from P-01 and P-03.', 'comes only from the IRS and TRS rules.');
  perform pg_temp.words('set_trs_membership', 'comes only from P-03.', 'comes only from the TRS rules.');
  perform pg_temp.words('enter_election_for', 'comes only from IRS Publication 15-T (P-01), which is not supplied. Nothing was saved.', 'comes only from IRS Publication 15-T. Nothing was saved.');
  perform pg_temp.words('record_withholding_order', 'come only from P-06.', 'come only from the law, which has not been read into the system yet.');
  perform pg_temp.words('payroll_period_totals', '(P-03, P-04, P-05) are not supplied', 'have not been loaded');
  perform pg_temp.words('_payroll_build', 'come only from P-06.', 'come only from the law, which has not been read into the system yet.');
  perform pg_temp.words('_payroll_build', 'Pause and confirm (P-01, P-03).', 'Pause and confirm: it comes only from the IRS and TRS rules.');
  -- 0311 read both sections on December 22, 2026. The W-9 instructions are still not read
  perform pg_temp.words('vendor_compliance_gaps', 'have not been read (V-14).', 'have not been checked yet.');
  perform pg_temp.words('vendor_compliance_gaps', 'Pause and confirm: Local Gov''''t Code ch. 176 has not been read (V-07).', 'Tex. Local Gov''''t Code § 176.006, checked December 22, 2026.');
  perform pg_temp.words('vendor_compliance_gaps', 'Pause and confirm: the law on certificates of interested parties has not been read (V-08).', 'Tex. Gov''''t Code § 2252.908, checked December 22, 2026.');
end $$;
-- ---------------------------------------------------------------- end of finance and purchasing

-- ---------------------------------------------------------------- rentals and tickets
-- Rentals     A blackout can be changed or taken away. The setup work order carries the heating and cooling times, which is what the
--             screens promise. Money paid on a booking that is then cancelled goes back through Finance's own two-person refund.
-- Tickets     Graduation is a kind of event, and the gate reads the district's own clock.
alter table ticket_events drop constraint ticket_events_kind_check;
alter table ticket_events add constraint ticket_events_kind_check check (kind in ('Athletics', 'Fine arts', 'Graduation', 'Other'));
do $$ begin perform pg_temp.swap('ticket_scan(text)', $x$'America/Chicago'$x$, '_tz()', 4); end $$;

-- What the heating and cooling should do is told to the person who sets the space up. No building system is told: nothing here can.
create or replace function facilities_on_reservation_approved(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; r reservations; v venues; lead int := setting_num('rental_setup_lead_minutes')::int; hv int := setting_num('rental_hvac_lead_minutes')::int; z text := _rentals_app_tz();
begin
  select * into e from events where id = p_event;
  select * into r from reservations where id = e.payload ->> 'reservation';
  select * into v from venues where id = r.venue;
  perform _open_work_order(
    format('Event setup: %s, %s', v.name, to_char(lower(r.during) at time zone z, 'Mon DD HH12:MI AM')),
    format('%s. Layout: %s (%s tables, %s chairs). Equipment: %s. Attendance %s. Reset after the event ends %s.',
           r.event_name, r.layout, r.tables_needed, r.chairs_needed, r.equipment::text, r.attendance, to_char(upper(r.during) at time zone z, 'HH12:MI AM'))
      || case when v.hvac_zone is null then '' else format(' Heating and cooling for %s: on by %s, off at %s. Set it by hand in the building controls.', v.hvac_zone,
           to_char((lower(r.during) - make_interval(mins => hv)) at time zone z, 'FMHH12:MI AM'), to_char(upper(r.during) at time zone z, 'FMHH12:MI AM')) end,
    v.location, null, 'Low', 'Facility Rentals', 'Rental', null, 'Event setup', 'Custodial', v.name, 'res:' || r.id, null,
    p_event, lower(r.during) - make_interval(mins => lead));
  if v.hvac_zone is not null then
    insert into hvac_schedule (reservation, zone, on_at, off_at) values (r.id, v.hvac_zone, lower(r.during) - make_interval(mins => hv), upper(r.during));
  end if;
end $$;

-- ----- blackouts -----
-- Whole days, on the district's own clock
create function change_blackout(p_id uuid, p_first date, p_last date, p_reason text, p_location_key text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; b rental_blackouts; loc uuid; z text := _rentals_app_tz();
begin
  a := authorize('rentals.blackout.save', dept_for('rentals'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into b from rental_blackouts where id = p_id for update;
  if not found then return refuse('rentals.blackout.save', 'That blackout is not on the list any more. Open the list again.', p_id::text); end if;
  if p_first is null or p_last is null or p_last < p_first then return refuse('rentals.blackout.save', 'The last day can''t be before the first day.', p_id::text); end if;
  if nullif(trim(p_reason), '') is null then return refuse('rentals.blackout.save', 'Say what the blackout is for. A group whose booking it stops reads it.', p_id::text); end if;
  if nullif(p_location_key, '') is not null then
    loc := record_id('location', p_location_key);
    if loc is null then return refuse('rentals.blackout.save', 'That campus is not on the list.', p_id::text); end if;
  end if;
  -- One for a single venue stays with that venue
  update rental_blackouts set during = tstzrange(p_first::timestamp at time zone z, (p_last + 1)::timestamp at time zone z), reason = trim(p_reason), location = case when b.venue is null then loc else b.location end where id = p_id;
  perform write_audit('rentals.blackout.save', 'Allowed', format('%s changed: %s, %s to %s', p_id, trim(p_reason), p_first, p_last));
  return a || jsonb_build_object('id', p_id);
end $$;
create function remove_blackout(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; b rental_blackouts;
begin
  a := authorize('rentals.blackout.save', dept_for('rentals'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  delete from rental_blackouts where id = p_id returning * into b;
  if b.id is null then return refuse('rentals.blackout.save', 'That blackout is not on the list any more. Open the list again.', p_id::text); end if;
  perform write_audit('rentals.blackout.save', 'Allowed', format('%s removed: %s, %s', p_id, b.reason, b.during));
  return a || jsonb_build_object('id', p_id);
end $$;
do $$ begin
  perform pg_temp.swap('rentals_app_blackouts()', $x$'id', b.id, 'reason', b.reason,$x$, $x$'id', b.id, 'reason', b.reason, 'one_venue', b.venue is not null,
                    'campus', (select l.key from records l where l.id = b.location), 'first_day', (lower(b.during) at time zone z)::date,
                    'last_day', ((upper(b.during) - interval '1 second') at time zone z)::date,$x$);
end $$;

-- ----- money on a cancelled booking -----
-- Rentals says how much goes back and why; what is kept is the booking's final amount, so its balance closes. Finance drafts the
-- refund and a second person decides it, exactly as after an event (0373). Nothing here pays.
create function propose_cancel_refund(p_id text, p_amount numeric, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare r reservations; me uuid := current_person_id(); paid_ numeric; why text := nullif(trim(p_reason), '');
begin
  if me is null or coalesce(person_rank(me, dept_for('rentals')), 0) < 1 then return refuse('rentals.refund.propose', 'Facility Rentals staff say what goes back to a renter.', p_id); end if;
  select * into r from reservations where id = p_id for update;
  if not found or r.status <> 'Cancelled' then return refuse('rentals.refund.propose', 'This is for a booking that was cancelled. After an event, close it out instead.', p_id); end if;
  if r.final_amount is not null and r.refund_status is distinct from 'Sent back' then return refuse('rentals.refund.propose', 'This one is settled already. Finance has the refund under Receivables.', p_id); end if;
  select coalesce(sum(amount), 0) into paid_ from rental_payments where reservation = p_id;
  if paid_ <= 0 then return refuse('rentals.refund.propose', 'Nothing was paid on this booking, so nothing goes back.', p_id); end if;
  if p_amount is null or p_amount < 0 or p_amount > paid_ then return refuse('rentals.refund.propose', format('The renter paid %s, so the amount is from $0 to that.', money_text(paid_)), p_id); end if;
  if why is null then return refuse('rentals.refund.propose', 'Say why this amount. Accounts Payable reads it before deciding.', p_id); end if;
  update reservations set final_amount = paid_ - round(p_amount, 2), refund_status = null, closed_by = me, closed_at = now(),
    status_reason = nullif(concat_ws(' ', nullif(regexp_replace(coalesce(status_reason, ''), '\s*\$[0-9,.]+ goes back to you once Finance approves it\.', ''), ''),
      case when p_amount > 0 then format('%s goes back to you once Finance approves it.', money_text(round(p_amount, 2))) end), '') where id = p_id;
  perform write_audit('rentals.refund.propose', 'Allowed', format('%s: %s of %s back. %s', p_id, money_text(p_amount), money_text(paid_), why));
  if p_amount > 0 then
    perform _publish('rentals.reservation.refund_due', jsonb_build_object('reservation', p_id, 'event_name', r.event_name, 'customer', (select name from rental_orgs where id = r.org),
      'amount', round(p_amount, 2), 'paid', paid_, 'reason', why, 'proposed_by', me), r.trace);
  end if;
  return jsonb_build_object('allowed', true, 'id', p_id, 'back', round(p_amount, 2), 'kept', paid_ - round(p_amount, 2));
end $$;

create function finance_on_rental_refund_due(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb; res text; by_ uuid; amt numeric;
begin
  select payload into e from events where id = p_event;
  res := e ->> 'reservation'; by_ := (e ->> 'proposed_by')::uuid; amt := (e ->> 'amount')::numeric;
  insert into rental_refunds (reservation, kind, customer, description, amount, proposed_by, trace)
    values (res, 'Return', coalesce(e ->> 'customer', 'Facility renter'), left(format('%s, cancelled: %s', coalesce(e ->> 'event_name', 'Facility rental'), e ->> 'reason'), 300), amt, by_, p_event)
  on conflict (org_id, reservation, kind) where status = 'Waiting' do update set amount = excluded.amount, description = excluded.description, proposed_by = excluded.proposed_by, proposed_at = now(), trace = excluded.trace;
  perform _publish('finance.rental_refund.waiting', jsonb_build_object('reservation', res), p_event);
  perform notify(w.id, 'finance.rental_refund_waiting', jsonb_build_object('reservation', res, 'what', 'a refund on a cancelled booking', 'amount', money_text(amt)), p_event)
    from _who_may('finance.rental_refund.approve', 'accounts_payable', null, array[by_]) w;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('finance', 'rentals.reservation.refund_due', 'Draft the refund on a cancelled booking for a second person', 'finance_on_rental_refund_due');
update notification_topics set label = 'A rental refund is waiting for a decision', body = 'Facility Rentals proposes {what} of {amount} for {reservation}. Someone other than the person who proposed it decides.' where topic = 'finance.rental_refund_waiting';
update notification_topics set label = 'Finance decided on a rental refund' where topic = 'rentals.refund_decided';

-- The bill of a cancelled booking comes down to what was paid, so nobody chases the rest
create or replace function finance_on_rental_cancelled(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; r receivables; paid_ numeric;
begin
  select * into e from events where id = p_event;
  select * into r from receivables where source = 'facility_rental' and source_ref = e.payload ->> 'reservation';
  if not found or r.status <> 'Open' then return; end if;
  paid_ := r.amount - receivable_balance(r.id);
  if paid_ <= 0 then update receivables set status = 'Cancelled' where id = r.id;
  elsif r.journal_entry is null then
    update receivables set amount = paid_, status = 'Paid', description = left(coalesce(description, 'Facility rental') || ' (cancelled; this is what was paid)', 300) where id = r.id;
  end if;
end $$;
do $$ begin
  perform pg_temp.swap('rentals_on_refund(bigint)', $x$and status = 'Completed' returning$x$, $x$and status in ('Completed', 'Cancelled') returning$x$);
  perform pg_temp.swap('rentals_on_refund(bigint)', $x$else format('Finance sent %s back: %s Close it out again.', r.event_name, e ->> 'note') end$x$,
    $x$else format(case when r.status = 'Cancelled' then 'Finance sent %s back: %s Propose it again on Booking requests.' else 'Finance sent %s back: %s Close it out again.' end, r.event_name, e ->> 'note') end$x$);
  perform pg_temp.swap('rental_closeouts()', $x$    'closed', (select$x$, $x$    -- Paid, then cancelled: someone says what goes back
    'cancelled', (select coalesce(jsonb_agg(x.j order by x.s), '[]') from (select _rental_close_row(r) || jsonb_build_object('kept', r.final_amount, 'why', r.status_reason,
         'can_propose', r.final_amount is null or r.refund_status = 'Sent back') j, lower(r.during) s from reservations r
       where r.status = 'Cancelled' and exists (select 1 from rental_payments p where p.reservation = r.id and p.amount > 0) order by (r.final_amount is null) desc, lower(r.during) desc limit 100) x),
    'closed', (select$x$);
end $$;
do $$ declare f text; begin
  foreach f in array array['change_blackout(uuid, date, date, text, text)', 'remove_blackout(uuid)', 'propose_cancel_refund(text, numeric, text)', 'finance_on_rental_refund_due(bigint)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
end $$;
grant execute on function change_blackout(uuid, date, date, text, text), remove_blackout(uuid), propose_cancel_refund(text, numeric, text) to authenticated;
-- ---------------------------------------------------------------- end of rentals

-- ---------------------------------------------------------------- energy
-- Energy      A submeter is not added on top of the meter above it, a unit is converted when it is known and said to be unknown when
--             it isn't, and a building with no readings has no figure instead of zero.
-- kBtu in one of a meter's units, or null when the unit isn't known. The numbers are ENERGY STAR Portfolio Manager's (Technical
-- Reference: Thermal Energy Conversions, August 2015, U.S. values, read December 28, 2026). A Texas gas bill's Mcf is a thousand cubic feet.
create function _energy_kbtu(p_commodity text, p_unit text) returns numeric language sql immutable set search_path = public, pg_temp as $$
  select case
    when u in ('kbtu', 'kbtus') then 1 when u in ('mmbtu', 'mmbtus') then 1000
    when p_commodity in ('electricity', 'other') and u in ('kwh', 'kwhr', 'kwhrs', 'kilowatthour', 'kilowatthours') then 3.412
    when p_commodity in ('electricity', 'other') and u in ('mwh', 'megawatthour', 'megawatthours') then 3412
    when p_commodity in ('natural_gas', 'steam') and u in ('therm', 'therms', 'thm') then 100
    when p_commodity = 'natural_gas' then case when u in ('dekatherm', 'dekatherms', 'decatherm', 'decatherms', 'dth', 'dt') then 1000 when u in ('cf', 'cuft', 'cubicfoot', 'cubicfeet') then 1.026
      when u in ('ccf', 'hcf') then 102.6 when u in ('mcf', 'kcf') then 1026 when u in ('mmcf') then 1026000 end
    when p_commodity = 'propane' then case when u in ('gal', 'gals', 'gallon', 'gallons') then 92 when u in ('cf', 'cuft', 'cubicfoot', 'cubicfeet') then 2.516 end
    when p_commodity = 'steam' then case when u in ('lb', 'lbs', 'pound', 'pounds') then 1.194 when u in ('klb', 'klbs') then 1194 end
    when p_commodity = 'chilled_water' and u in ('tonhour', 'tonhours', 'tonhr', 'tonhrs') then 12 end
  from (select lower(regexp_replace(coalesce(p_unit, ''), '[^a-zA-Z]', '', 'g')) u) x
$$;
revoke all on function _energy_kbtu(text, text) from public, anon, authenticated;
do $$ begin
  perform pg_temp.swap('energy_command_center()', $x$  with tz as (select _energy_tz() z),$x$, $x$  with recursive tz as (select _energy_tz() z),
       -- Each meter's own readings, once: the last 30 days and the 30 before
       reads as (select r.meter, sum(r.value) filter (where r.at > now() - interval '30 days') v30, count(*) filter (where r.at > now() - interval '30 days') n30,
                   sum(r.value) filter (where r.at <= now() - interval '30 days') p30, count(*) filter (where r.at <= now() - interval '30 days') pn30
                   from meter_readings r where r.at > now() - interval '60 days' group by r.meter),
       -- Every meter above a submeter. What a submeter reads is already in the one above it
       above as (select m.id as meter, m.parent as up, 1 as d from meters m where m.parent is not null
                 union all select k.meter, m.parent, k.d + 1 from above k join meters m on m.id = k.up where m.parent is not null and k.d < 6),$x$);
  perform pg_temp.swap('energy_command_center()', $x$       use30 as (select a.commodity, m.unit, sum(r.value) v, count(*) n from meter_readings r join meters m on m.id = r.meter join utility_accounts a on a.id = m.account where r.at > now() - interval '30 days' group by 1, 2),
       prev30 as (select a.commodity, sum(r.value) v, count(*) n from meter_readings r join meters m on m.id = r.meter join utility_accounts a on a.id = m.account where r.at > now() - interval '60 days' and r.at <= now() - interval '30 days' group by 1),
       site_use as (select ms.site, a.commodity, sum(r.value * ms.share) v from meter_readings r join meters m on m.id = r.meter join utility_accounts a on a.id = m.account join meter_sites ms on ms.meter = m.id
                     where r.at > now() - interval '30 days' group by 1, 2),$x$,
   $x$       use30 as (select a.commodity, m.unit, sum(r.v30) v, sum(r.n30) n from reads r join meters m on m.id = r.meter join utility_accounts a on a.id = m.account where r.n30 > 0
                    and not exists (select 1 from above k join reads u on u.meter = k.up and u.n30 > 0 join meters um on um.id = k.up join utility_accounts ua on ua.id = um.account and ua.commodity = a.commodity where k.meter = m.id) group by 1, 2),
       prev30 as (select a.commodity, m.unit, sum(r.p30) v, sum(r.pn30) n from reads r join meters m on m.id = r.meter join utility_accounts a on a.id = m.account where r.pn30 > 0
                    and not exists (select 1 from above k join reads u on u.meter = k.up and u.pn30 > 0 join meters um on um.id = k.up join utility_accounts ua on ua.id = um.account and ua.commodity = a.commodity where k.meter = m.id) group by 1, 2),
       -- A submeter counts for a building only where no meter above it covers that building
       site_use as (select ms.site, a.commodity, m.unit, sum(r.v30 * ms.share) v, sum(r.v30 * ms.share * _energy_kbtu(a.commodity, m.unit)) kbtu, bool_and(_energy_kbtu(a.commodity, m.unit) is not null) known
                      from reads r join meters m on m.id = r.meter join utility_accounts a on a.id = m.account join meter_sites ms on ms.meter = m.id
                     where r.n30 > 0 and not exists (select 1 from above k join reads u on u.meter = k.up and u.n30 > 0 join meter_sites us on us.meter = k.up and us.site = ms.site where k.meter = m.id) group by 1, 2, 3),
       site_energy as (select site, sum(kbtu) kbtu, string_agg(distinct unit || ' (' || replace(commodity, '_', ' ') || ')', ', ') filter (where not known) unknown from site_use where commodity <> 'water' group by site),$x$);
  perform pg_temp.swap('energy_command_center()', $x$left join prev30 p on p.commodity = u.commodity)$x$, $x$left join prev30 p on p.commodity = u.commodity and p.unit = u.unit)$x$);
  perform pg_temp.swap('energy_command_center()', $x$(select round(v) from site_use u where u.site = s.id and u.commodity = 'electricity')$x$, $x$(select round(sum(u.kbtu) / 3.412) from site_use u where u.site = s.id and u.commodity = 'electricity' and u.known)$x$);
  perform pg_temp.swap('energy_command_center()', $x$'eui', case when s.floor_area_sqft > 0 then round(((select coalesce(sum(case u.commodity when 'electricity' then u.v * 3.412 when 'natural_gas' then u.v * 100 end), 0) from site_use u where u.site = s.id) * 365.0 / 30) / s.floor_area_sqft, 1) end,$x$,
    $x$'eui', case when s.floor_area_sqft > 0 then (select round((u.kbtu * 365.0 / 30) / s.floor_area_sqft, 1) from site_energy u where u.site = s.id and u.unknown is null) end,
                 'eui_why', case when coalesce(s.floor_area_sqft, 0) <= 0 then 'No floor area' else coalesce((select 'Unit not known: ' || u.unknown from site_energy u where u.site = s.id and u.unknown is not null),
                              case when not exists (select 1 from site_energy u where u.site = s.id) then 'No readings in 30 days' end) end,$x$);
  -- The simulator is the demo's own: the form offers it there and nowhere else
  perform pg_temp.swap('energy_equipment_overview()', $x$'read_only', true,$x$, $x$'read_only', true, 'demo', demo_mode(),$x$);
end $$;
-- ---------------------------------------------------------------- end of energy

-- ---------------------------------------------------------------- construction
-- Construction  Files on a question, a submittal and a pay application are read and added by staff. A submittal the contractor sends
--             makes a to-do. A change order may add days and no money. The 25 percent tag counts what co_cap_problem counts.
alter table change_orders drop constraint change_orders_amount_check;
alter table change_orders add constraint change_orders_amount_check check (amount <> 0 or days <> 0);
do $$ begin
  perform pg_temp.swap('submit_change_order(text,text,text,numeric,integer,text,text)', $x$  if coalesce(p_amount, 0) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter the change in contract price (negative for a deduct).'); end if;$x$,
    $x$  p_amount := coalesce(p_amount, 0);
  if p_amount = 0 and coalesce(p_days, 0) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter the change in contract price (negative for a deduct), the days it adds, or both.'); end if;$x$);
  perform pg_temp.swap('submit_change_order(text,text,text,numeric,integer,text,text)', $x$  if p_amount > room then$x$, $x$  if p_amount > 0 and p_amount > room then$x$);
  -- Days only: no budget line moves, nothing is committed and no line is added to bill against
  perform pg_temp.swap('approve_change_order(text,text)', $x$  p_board_action := coalesce(nullif(trim(p_board_action), ''), co.board_action);
$x$, $x$  p_board_action := coalesce(nullif(trim(p_board_action), ''), co.board_action);
  if co.amount = 0 then
    ev := _publish('capital.change_order.approved', jsonb_build_object('change_order', p_id, 'project', co.project, 'amount', 0, 'days', co.days), null);
    update change_orders set status = 'Approved', board_action = nullif(trim(p_board_action), ''), decided_by = current_person_id(), decided_at = now() where id = p_id;
    return a || jsonb_build_object('id', p_id, 'status', 'Approved', 'event', ev);
  end if;
$x$);
end $$;

-- change_pct and cap_applies follow co_cap_problem: from $1 million, every approved change against the original price; under it, only
-- what was approved after the change order that crossed $1 million
create or replace view construction_contract_status with (security_invoker = true) as
 select c.id, c.project, c.contract, k.key as contract_key, v.name as vendor, c.kind, c.status, c.original_amount, c.retainage_pct, c.cost_code, c.funding_source, c.substantial_completion_on,
    c.accepted_on, c.sbe_goal_pct, coalesce(co.approved, 0::numeric) as approved_changes, coalesce(co.pending, 0::numeric) as pending_changes, coalesce(co.pending_count, 0::bigint) as pending_count,
    c.original_amount + coalesce(co.approved, 0::numeric) as revised_amount,
    case when c.original_amount > 0 then round(coalesce(case when c.original_amount >= 1000000 or not coalesce(cap.crossed, false) then co.approved else cap.after end, 0) / c.original_amount * 100, 1) end as change_pct,
    coalesce(b.billed, 0::numeric) as billed_to_date,
    case when c.original_amount + coalesce(co.approved, 0::numeric) > 0 then round(coalesce(b.billed, 0::numeric) / (c.original_amount + coalesce(co.approved, 0::numeric)) * 100, 1) end as pct_complete,
    retainage_held(c.id) as retainage_held,
    coalesce((select sum(p.amount_due) from pay_apps p where p.cc = c.id and p.status = 'Paid'), 0::numeric) as paid_to_date,
    c.original_amount >= 1000000 or coalesce(cap.crossed, false) as cap_applies
   from construction_contracts c
     join records k on k.id = c.contract
     join records v on v.id = c.vendor
     left join (select cc, sum(amount) filter (where status = 'Approved') as approved, sum(amount) filter (where status in ('Pending approval', 'Needs board approval')) as pending,
                  count(*) filter (where status in ('Pending approval', 'Needs board approval')) as pending_count from change_orders group by cc) co on co.cc = c.id
     left join lateral (select bool_or(z.run >= 1000000) as crossed, sum(z.amount) filter (where z.rn > z.first) as after
                          from (select y.*, min(y.rn) filter (where y.run >= 1000000) over () as first
                                  from (select o.amount, row_number() over w as rn, c.original_amount + sum(o.amount) over w as run from change_orders o
                                         where o.cc = c.id and o.status = 'Approved' window w as (order by o.decided_at, o.id rows unbounded preceding)) y) z) cap on true
     left join lateral (select p.work_to_date + p.stored_to_date as billed from pay_apps p where p.cc = c.id and p.kind = 'Progress' and p.status <> 'Returned' order by p.number desc limit 1) b on true;
do $$ begin
  perform pg_temp.swap('_capital_app_contracts(text,boolean)', $x$'cap_applies', s.original_amount >= 1000000 or s.revised_amount >= 1000000,$x$, $x$'cap_applies', s.cap_applies,$x$);
  perform pg_temp.swap('_capital_app_change_orders(text)', $x$'cap_applies', s.original_amount >= 1000000 or s.revised_amount >= 1000000,$x$, $x$'cap_applies', s.cap_applies,$x$);
  -- ----- files -----
  perform pg_temp.swap('_capital_app_rfi_rows(text)', $x$'answered_on', (f.answered_at at time zone _tz())::date)$x$, $x$'answered_on', (f.answered_at at time zone _tz())::date,
      'files', coalesce(_site_files('question', f.id), '[]'), 'may_add', (select capital_staff()))$x$);
  perform pg_temp.swap('_capital_app_submittal_rows(text)', $x$'reviewed_on', (s.reviewed_at at time zone _tz())::date)$x$, $x$'reviewed_on', (s.reviewed_at at time zone _tz())::date,
      'files', coalesce(_site_files('submittal', s.id), '[]'), 'may_add', (select capital_staff()))$x$);
  perform pg_temp.swap('_capital_app_pay_apps(text)', $x$'invoice', pa.invoice,$x$, $x$'invoice', pa.invoice, 'files', coalesce(_site_files('pay_app', pa.id), '[]'), 'may_add', (select capital_staff()),$x$);
  -- The paper sent from the phone with a pay application stands on it, like any other file
  perform pg_temp.swap('submit_pay_app_upload(text,date,jsonb,jsonb)', $x$  s := _pay_app_step(p_cc);$x$, $x$  if d ->> 'id' is not null then perform _add_project_file('pay_app', r ->> 'id', (d ->> 'id')::uuid, null, current_person_id(), null); end if;
  s := _pay_app_step(p_cc);$x$);
  -- ----- a submittal from the contractor is a to-do for the project manager until somebody reviews it -----
  perform pg_temp.swap('capital_site_todo(jsonb)', $x$r.ball_in_court = 'District' and p.manager = current_person_id()$x$, $x$r.ball_in_court = 'District' and p.manager = current_person_id()
  union all
  select 'submittal:' || s.id, 'Look at a submittal: ' || s.title, concat_ws(' · ', s.id, 'spec ' || s.spec_section, p.name), s.due_on, '#/projects/rfis-and-submittals' from submittals s join capital_projects p on p.id = s.project
   where s.org_id = current_org() and s.status = 'Submitted' and s.sent_by_contact is not null and p.manager = current_person_id()$x$);
end $$;
insert into project_files (project, cc, about, ref, document, added_by, added_at, org_id)
  select c.project, c.id, 'pay_app', a.id, d.id, d.created_by, d.created_at, a.org_id
    from documents d cross join lateral jsonb_array_elements(d.links) l join pay_apps a on a.id = l ->> 'id' and a.org_id = d.org_id join construction_contracts c on c.id = a.cc
   where l ->> 'kind' = 'pay_app' on conflict do nothing;
-- The website's lists read their tables themselves, so it asks for the files of all three at once
create function project_paper_files() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not _capital_app_reads() then return jsonb_build_object('allowed', false, 'reason', 'Project files are for Construction staff.'); end if;
  return jsonb_build_object('allowed', true, 'may_add', capital_staff(), 'files', (select coalesce(jsonb_object_agg(x.k, x.f), '{}') from (
    select f.about || ':' || f.ref k, jsonb_agg(jsonb_build_object('title', coalesce(f.caption, d.title), 'path', d.storage_path, 'by', coalesce(p.full_name, 'the contractor')) order by f.added_at) f
      from project_files f join documents d on d.id = f.document left join people p on p.id = f.added_by
     where f.org_id = current_org() and f.about in ('question', 'submittal', 'pay_app') and d.storage_path is not null group by 1) x));
end $$;
revoke all on function project_paper_files() from public, anon, authenticated;
grant execute on function project_paper_files() to authenticated;
-- ---------------------------------------------------------------- end of construction

-- ---------------------------------------------------------------- planning and grants
-- Planning    Planned funding names its grant from the list on Grants, so a typing slip can't break the link. A file may still carry one.
--             The request worksheet says that indirect cost is not in it, and what rate is on file.
create function _pf_grant_choices(p_year text) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('value', coalesce(g.grant_ref, g.name), 'label', concat_ws(', ', g.name, g.school_year, g.grant_ref)) order by g.school_year = p_year desc, g.school_year desc, g.name), '[]')
    from fp_grants g where g.org_id = current_org() and (g.status = 'Active' or g.school_year = p_year)
$$;
revoke all on function _pf_grant_choices(text) from public, anon, authenticated;
do $$ begin
  perform pg_temp.swap('pf_plan(uuid)', $x$    'priorities', (select coalesce$x$, $x$    'grants', _pf_grant_choices(p.school_year),
    'priorities', (select coalesce$x$);
  perform pg_temp.swap('_pp_pf_plan(jsonb)', $x$_pp_f('p_grant_ref', 'Grant id, if there is one'), $x$, $x$_pp_f('p_grant_ref', 'Grant it comes from', 'select', false, '""', '[{"value": "", "label": "No grant"}]'::jsonb || coalesce(p -> 'grants', '[]'), 'From the Grants screen. One that is missing is added there first.'), $x$);
  perform pg_temp.swap('grant_reimbursement(text,date)', $x$'award', g.award_amount,$x$, $x$'award', g.award_amount, 'indirect_rate', g.indirect_rate,$x$);
  perform pg_temp.swap('grant_reimbursement(text,date)', $x$The award''s own terms decide what may be charged.'$x$, $x$The award''s own terms decide what may be charged. '
      || case when g.indirect_rate > 0 then format('Indirect cost is not in these figures. The rate on file is %s percent: work it out from the award''s terms and add it to what you ask the agency for.', trim_scale(g.indirect_rate * 100)) else 'Indirect cost is not in these figures.' end$x$);
end $$;
-- ---------------------------------------------------------------- end of planning

select _hand_functions_to_app();
