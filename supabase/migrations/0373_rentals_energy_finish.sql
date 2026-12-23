-- 0373: a rental is closed out after the event and its deposit goes back through Finance; a real district's energy
-- numbers are its own (docs/work-orders/2026-12-23-rentals-energy-transfers-athletics.md).
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - complete_reservation existed and no screen called it, on the website or the phone. A past event stayed Approved;
--   - when it was called, the refund went straight into the ledger. Nobody in Finance had seen it, the person who asked
--     for it was the only one who touched it, and nothing said whether the renter was ever paid;
--   - hours past the booking could not be charged. An unpaid charge or damage over the deposit was reported in the
--     answer and billed to nobody: the receivable stayed at the first quote;
--   - after a close-out the balance on Payments still included a deposit that was no longer owed;
--   - interval readings could be pasted for one meter at a time and could not be loaded from a sheet;
--   - save_energy_connection took a simulator in any district, and a meter, a bill or a day of weather marked simulated
--     would have shown in a real district if one had ever got in.
--
-- What is built. Rentals closes out and proposes; it never pays. Finance hears rentals.reservation.completed and makes a
-- draft that a second person approves: money back to the renter, or a credit on what the renter still owes. Finance says
-- what it decided, and Rentals hears that. Simulated energy data is readable and writable only while the district is a demo.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0373: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('finance.rental_refund_waiting', 'finance', 'A rental deposit is waiting for a decision', false, '{inapp,email}',
   '{what} for {reservation} is waiting', 'Facility Rentals closed out {reservation} and proposes {what} of {amount}. Someone other than the person who closed it decides.', '#/business_office/receivables'),
  ('rentals.refund_decided', 'rentals', 'Finance decided on a rental deposit', false, '{inapp,email}',
   '{reservation}: {decided}', '{words}', '#/facility_rentals/requests')
on conflict (topic) do nothing;

insert into authority_rules (action, role_min, note, org_id)
select x.a, x.r, x.n, o.id from organizations o, (values
  ('finance.rental_refund.approve', 'Manager', 'Accounts Payable: approve a deposit going back, or a credit, that Facility Rentals proposed'),
  ('finance.rental_refund.pay', 'Clerk', 'Accounts Payable: record how an approved deposit was paid back')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

-- ================================================================== Facility Rentals: closing out
alter table reservations add column condition text check (condition in ('Good', 'Needs cleaning', 'Damaged')),
  add column extra_hours numeric(5,2) check (extra_hours between 0 and 24), add column extra_charge numeric(10,2) check (extra_charge >= 0),
  add column final_amount numeric(10,2) check (final_amount >= 0), add column closed_by uuid references people(id), add column closed_at timestamptz,
  add column refund_status text check (refund_status in ('Waiting', 'Approved', 'Sent back', 'Paid'));
comment on column reservations.final_amount is 'What the event cost once it was over: fees less any waiver, extra hours and damage. The deposit is not part of it (0373).';
comment on column reservations.refund_status is 'Where Finance is with the deposit or credit this close-out proposed. Finance decides it; Rentals only hears (0373).';

-- After the close-out the balance is what is still owed, never below zero: what goes back is Finance's draft, not a debt
create or replace view reservation_balances with (security_invoker = true) as
 select b.reservation, b.org, b.due, b.paid, case when b.closed then greatest(b.due - b.paid, 0) else b.due - b.paid end as balance
   from (select r.id as reservation, r.org, r.final_amount is not null as closed, coalesce(r.final_amount, (r.quote ->> 'total')::numeric - r.waived) as due,
                coalesce((select sum(p.amount) from rental_payments p where p.reservation = r.id), 0::numeric) as paid from reservations r) b;
create or replace view rental_revenue with (security_invoker = true) as
 select v.location, v.name as venue, date_trunc('month', lower(r.during))::date as month, count(*) as bookings, sum(coalesce(r.final_amount, (r.quote ->> 'total')::numeric - r.waived)) as billed,
    sum(extract(epoch from upper(r.during) - lower(r.during)) / 3600::numeric)::numeric(10,1) as hours
   from reservations r join venues v on v.id = r.venue where r.status in ('Approved', 'Completed') group by v.location, v.name, date_trunc('month', lower(r.during))::date;

-- What closing out would come to. One place does the sum, so the screen shows the number that is saved. An extra hour costs
-- what an hour of this booking cost: its own hourly rate and the venue's custodial rate.
create function _rental_close_sum(r reservations, p_damage numeric, p_extra_hours numeric) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('fees', fees, 'extra_hour_rate', rate, 'extra_charge', extra, 'damage', dmg, 'paid', paid, 'deposit', dep,
    'final_amount', fees + extra + dmg, 'back', greatest(paid - fees - extra - dmg, 0), 'owed', greatest(fees + extra + dmg - paid, 0))
  from (select f.*, round(f.rate * coalesce(p_extra_hours, 0), 2) extra, coalesce(p_damage, 0) dmg from (
    select (r.quote ->> 'total')::numeric - r.waived - (r.quote ->> 'deposit')::numeric fees, (r.quote ->> 'deposit')::numeric dep,
      coalesce((r.quote ->> 'hourly')::numeric, 0) + coalesce((select v.custodial_rate from venues v where v.id = r.venue), 0) rate,
      coalesce((select sum(p.amount) from rental_payments p where p.reservation = r.id), 0) paid) f) x
$$;

create function close_out_rental(p_id text, p_condition text, p_damage numeric default 0, p_extra_hours numeric default 0, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r reservations; s jsonb; words text; note text := nullif(left(trim(p_note), 1000), '');
begin
  if me is null or person_rank(me, dept_for('rentals')) < 1 then
    return refuse('rentals.reservation.complete', 'Only Facility Rentals staff close out events.', p_id);
  end if;
  select * into r from reservations where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no booking %s.', p_id)); end if;
  if r.status <> 'Approved' and not (r.status = 'Completed' and r.refund_status = 'Sent back') then
    return jsonb_build_object('allowed', false, 'reason', case when r.status = 'Completed' then p_id || ' is closed out already.' else p_id || ' is ' || lower(r.status) || '.' end);
  end if;
  if upper(r.during) > now() then return jsonb_build_object('allowed', false, 'reason', 'The event hasn''t ended yet.'); end if;
  if coalesce(p_condition, '') not in ('Good', 'Needs cleaning', 'Damaged') then
    return jsonb_build_object('allowed', false, 'reason', 'Say how the space was left: Good, Needs cleaning or Damaged.'); end if;
  if coalesce(p_damage, 0) < 0 or coalesce(p_damage, 0) > 1000000 or coalesce(p_extra_hours, 0) not between 0 and 24 then
    return jsonb_build_object('allowed', false, 'reason', 'The damage can''t be below zero, and extra hours are 0 to 24.'); end if;
  if (p_condition = 'Damaged' or coalesce(p_damage, 0) > 0) and note is null then
    return jsonb_build_object('allowed', false, 'reason', 'Describe the damage. The renter reads it.');
  end if;
  s := _rental_close_sum(r, p_damage, p_extra_hours);
  words := concat_ws(' ', 'Left: ' || lower(p_condition) || '.', case when coalesce(p_extra_hours, 0) > 0 then format('%s extra hour%s, %s.', trim_scale(p_extra_hours), case when p_extra_hours = 1 then '' else 's' end, money_text((s ->> 'extra_charge')::numeric)) end,
    case when coalesce(p_damage, 0) > 0 then format('Damage, %s.', money_text(p_damage)) end, note,
    case when (s ->> 'back')::numeric > 0 then format('%s goes back to you once Finance approves it.', money_text((s ->> 'back')::numeric))
         when (s ->> 'owed')::numeric > 0 then format('%s is still owed.', money_text((s ->> 'owed')::numeric)) end);
  update reservations set status = 'Completed', condition = p_condition, damage = coalesce(p_damage, 0), extra_hours = coalesce(p_extra_hours, 0), extra_charge = (s ->> 'extra_charge')::numeric,
    final_amount = (s ->> 'final_amount')::numeric, status_reason = words, closed_by = me, closed_at = now(), refund_status = null where id = p_id;
  perform write_audit('rentals.reservation.complete', 'Allowed', format('%s final %s, back %s, owed %s', p_id, s ->> 'final_amount', s ->> 'back', s ->> 'owed'));
  perform _publish('rentals.reservation.completed', jsonb_build_object('reservation', p_id, 'event_name', r.event_name,
    'customer', (select name from rental_orgs where id = r.org), 'deposit_refund', (s ->> 'back')::numeric, 'still_owed', (s ->> 'owed')::numeric,
    'final_amount', (s ->> 'final_amount')::numeric, 'damage', coalesce(p_damage, 0), 'extra_charge', (s ->> 'extra_charge')::numeric, 'closed_by', me), r.trace);
  return s || jsonb_build_object('allowed', true, 'deposit_refund', (s ->> 'back')::numeric, 'still_owed', (s ->> 'owed')::numeric,
    'refund_status', (select refund_status from reservations where id = p_id));
end $$;

-- The older call keeps working and goes the same way
create or replace function complete_reservation(p_id text, p_damage numeric default 0, p_note text default null) returns jsonb
language sql security definer set search_path = public as $$
  select close_out_rental(p_id, case when coalesce(p_damage, 0) > 0 then 'Damaged' else 'Good' end, p_damage, 0, p_note)
$$;

-- One booking on the close-out list: the request as every screen shows it, and its sums
create function _rental_close_row(r reservations) returns jsonb
language sql stable security definer set search_path = public as $$
  select _rentals_app_request(r) || jsonb_build_object('sum', _rental_close_sum(r, r.damage, r.extra_hours), 'condition', r.condition, 'damage', coalesce(r.damage, 0),
    'extra_hours', coalesce(r.extra_hours, 0), 'refund_status', r.refund_status, 'closed_by', (select full_name from people where id = r.closed_by),
    'closed_words', to_char(r.closed_at at time zone _rentals_app_tz(), 'Mon FMDD, YYYY'))
$$;
create function rental_closeouts() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _rentals_app_staff() then
    return jsonb_build_object('allowed', false, 'reason', 'Closing out events is for Facility Rentals staff. A renter sees how it came out on My bookings.');
  end if;
  return jsonb_build_object('allowed', true, 'can_close', current_person_id() is not null and coalesce(person_rank(current_person_id(), dept_for('rentals')), 0) >= 1,
    'conditions', jsonb_build_array('Good', 'Needs cleaning', 'Damaged'),
    'waiting', (select coalesce(jsonb_agg(x.j order by x.s), '[]') from (select _rental_close_row(r) j, lower(r.during) s from reservations r
       where (r.status = 'Approved' and upper(r.during) <= now()) or (r.status = 'Completed' and r.refund_status = 'Sent back') order by lower(r.during) limit 100) x),
    'closed', (select coalesce(jsonb_agg(x.j order by x.c desc nulls last), '[]') from (select _rental_close_row(r) j, r.closed_at c from reservations r
       where r.status = 'Completed' and r.refund_status is distinct from 'Sent back' order by r.closed_at desc nulls last limit 50) x));
end $$;

do $$ begin
  -- What is owed after the event is still owed: a closed booking with a balance stays on Payments
  perform pg_temp.swap('rentals_app_payments()', $x$where r.status = 'Approved' and b.balance > 0$x$, $x$where r.status in ('Approved', 'Completed') and b.balance > 0$x$);
  perform pg_temp.swap('rentals_app_overview()', $x$where r.status = 'Approved' and b.balance > 0$x$, $x$where r.status in ('Approved', 'Completed') and b.balance > 0$x$, 2);
  perform pg_temp.swap('rentals_app_overview()', $x$    'waived', ($x$, $x$    'to_close', (select count(*) from reservations where (status = 'Approved' and upper(during) <= now()) or (status = 'Completed' and refund_status = 'Sent back')),
    'waived', ($x$);
end $$;

-- ================================================================== Business and Finance: the second person
create sequence rental_refund_seq start 1;
create table rental_refunds (
  id           text not null default 'RF-' || nextval('rental_refund_seq'),
  reservation  text not null,                       -- Facility Rentals' own number, as its event gave it
  kind         text not null check (kind in ('Return', 'Credit')),   -- Return: money back. Credit: taken off what is still owed
  customer     text not null,
  description  text not null,
  amount       numeric(12,2) not null check (amount > 0),
  status       text not null default 'Waiting' check (status in ('Waiting', 'Approved', 'Sent back', 'Paid')),
  proposed_by  uuid references people(id),
  proposed_at  timestamptz not null default now(),
  decided_by   uuid references people(id),
  decided_at   timestamptz,
  note         text,
  paid_by      uuid references people(id),
  paid_at      timestamptz,
  paid_how     text check (paid_how in ('Check', 'ACH', 'Card (processor)', 'Cash')),
  paid_ref     text,
  trace        bigint
);
select _org_table('rental_refunds');
select _legal_hold_guard_on('rental_refunds');
alter table rental_refunds add primary key (org_id, id);
create unique index rental_refunds_waiting on rental_refunds (org_id, reservation, kind) where status = 'Waiting';
revoke all on rental_refunds from anon, authenticated;
grant usage on sequence rental_refund_seq to k12_app;

create or replace function finance_on_rental_money(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; acct uuid;
begin
  select * into e from events where id = p_event;
  if e.name <> 'rentals.payment.received' then return; end if;
  select id into acct from records where kind = 'account_code' and key = (select value #>> '{}' from settings where key = 'rental_revenue_account');
  if acct is null then raise exception 'Set settings.rental_revenue_account to post rental money.'; end if;
  insert into ledger (account, fiscal_year, kind, amount, source, trace)
    values (acct, fiscal_year(), 'revenue', (e.payload ->> 'amount')::numeric, e.payload ->> 'reservation', p_event);
end $$;

create function finance_on_rental_closed(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb; r receivables; res text; owed numeric; bal numeric := 0; back numeric; who text; what text; by_ uuid;
begin
  select payload into e from events where id = p_event;
  res := e ->> 'reservation'; owed := coalesce((e ->> 'still_owed')::numeric, 0); back := coalesce((e ->> 'deposit_refund')::numeric, 0);
  who := coalesce(e ->> 'customer', 'Facility renter'); what := coalesce(e ->> 'event_name', 'Facility rental'); by_ := (e ->> 'closed_by')::uuid;
  select * into r from receivables where source = 'facility_rental' and source_ref = res;
  if found and r.status in ('Open', 'Paid') and r.journal_entry is null then
    bal := case when r.status = 'Open' then receivable_balance(r.id) else 0 end;
    if owed > bal then
      update receivables set amount = amount + owed - bal, status = 'Open', description = left(what || ', with extra hours or damage after the event', 300) where id = r.id;
    end if;
  elsif owed > 0 then
    insert into receivables (customer, source, source_ref, description, due_on, amount, billed_by, trace)
      values (who, 'facility_rental', case when r.id is null then res else res || ':after' end, what || ', after the event', current_date, owed, by_, p_event)
    on conflict (org_id, source, source_ref) where source_ref is not null do nothing;
    bal := owed;
  end if;
  -- Closed out again after Finance sent it back: what was already approved is not asked for twice
  back := back - coalesce((select sum(amount) from rental_refunds where reservation = res and kind = 'Return' and status in ('Approved', 'Paid')), 0);
  insert into rental_refunds (reservation, kind, customer, description, amount, proposed_by, trace)
    select res, x.k, who, what, x.amt, by_, p_event from (values ('Return', back), ('Credit', bal - owed)) x(k, amt) where x.amt > 0
  on conflict (org_id, reservation, kind) where status = 'Waiting' do update set amount = excluded.amount, proposed_by = excluded.proposed_by, proposed_at = now(), trace = excluded.trace;
  if found then
    perform _publish('finance.rental_refund.waiting', jsonb_build_object('reservation', res), p_event);
    perform notify(w.id, 'finance.rental_refund_waiting', jsonb_build_object('reservation', res, 'what', case when back > 0 then 'a deposit back' else 'a credit' end,
        'amount', money_text(case when back > 0 then back else bal - owed end)), p_event)
      from _who_may('finance.rental_refund.approve', 'accounts_payable', null, array[by_]) w;
  end if;
end $$;

create function rental_refund_list() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not (finance_staff() or reads_all()) then
    return jsonb_build_object('allowed', false, 'reason', 'Rental deposits going back are for Business and Finance staff.');
  end if;
  return jsonb_build_object('allowed', true, 'rows', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'reservation', f.reservation, 'kind', f.kind, 'customer', f.customer,
      'description', f.description, 'amount', f.amount, 'status', f.status, 'proposed_by', (select full_name from people where id = f.proposed_by), 'proposed_at', f.proposed_at,
      'decided_by', (select full_name from people where id = f.decided_by), 'decided_at', f.decided_at, 'note', f.note, 'paid_how', f.paid_how, 'paid_ref', f.paid_ref, 'paid_at', f.paid_at,
      'can_decide', f.status = 'Waiting' and me is not null and check_authority(me, 'finance.rental_refund.approve', 'accounts_payable', f.amount, array[f.proposed_by]) is null,
      'can_pay', f.status = 'Approved' and f.kind = 'Return' and me is not null and check_authority(me, 'finance.rental_refund.pay', 'accounts_payable', null, array[f.decided_by]) is null)
      order by f.status = 'Waiting' desc, f.status = 'Approved' and f.kind = 'Return' desc, f.proposed_at desc), '[]')
    from (select * from rental_refunds order by status = 'Waiting' desc, proposed_at desc limit 200) f));
end $$;

create function decide_rental_refund(p_id text, p_approve boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f rental_refunds; a jsonb; acct uuid; r receivables;
begin
  select * into f from rental_refunds where id = p_id for update;
  if not found or f.status <> 'Waiting' then return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting for a decision. Reopen the list to see where it stands.', p_id)); end if;
  a := authorize('finance.rental_refund.approve', 'accounts_payable', f.amount, array[f.proposed_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not coalesce(p_approve, false) and coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why it goes back, for Facility Rentals. They read your words and fix it.'); end if;
  if p_approve and f.kind = 'Return' then
    select id into acct from records where kind = 'account_code' and key = (select value #>> '{}' from settings where key = 'rental_revenue_account');
    if acct is null then return jsonb_build_object('allowed', false, 'reason', 'No account is set for rental money. The CFO sets it under Settings, Facility Rentals.'); end if;
    insert into ledger (account, fiscal_year, kind, amount, source, trace) values (acct, fiscal_year(), 'refund', f.amount, f.reservation, f.trace);
  elsif p_approve then
    select * into r from receivables where source = 'facility_rental' and source_ref = f.reservation for update;
    if r.id is null or r.status <> 'Open' or r.journal_entry is not null or receivable_balance(r.id) < f.amount then
      return jsonb_build_object('allowed', false, 'reason', 'The renter''s bill has changed since this was proposed. Look at it under Receivables, then send this back.'); end if;
    if r.amount > f.amount then
      update receivables set amount = amount - f.amount where id = r.id;
      update receivables set status = 'Paid' where id = r.id and receivable_balance(r.id) = 0;
    else update receivables set status = 'Cancelled' where id = r.id; end if;
  end if;
  update rental_refunds set status = case when p_approve then 'Approved' else 'Sent back' end, decided_by = current_person_id(), decided_at = now(), note = nullif(left(trim(p_note), 500), '') where id = p_id;
  perform _publish('finance.rental_refund.decided', jsonb_build_object('reservation', f.reservation, 'refund', p_id, 'kind', f.kind, 'amount', f.amount,
    'status', case when p_approve then 'Approved' else 'Sent back' end, 'note', nullif(trim(p_note), '')), f.trace);
  return a || jsonb_build_object('id', p_id, 'status', case when p_approve then 'Approved' else 'Sent back' end);
end $$;

-- Paying it is done the way the district pays people. This records that it was done, by someone other than whoever approved it.
create function pay_rental_refund(p_id text, p_how text, p_reference text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f rental_refunds; a jsonb;
begin
  select * into f from rental_refunds where id = p_id for update;
  if not found or f.status <> 'Approved' or f.kind <> 'Return' then return jsonb_build_object('allowed', false, 'reason', format('%s is not waiting to be paid. Reopen the list to see where it stands.', p_id)); end if;
  a := authorize('finance.rental_refund.pay', 'accounts_payable', null, array[f.decided_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(p_how, '') not in ('Check', 'ACH', 'Card (processor)', 'Cash') or coalesce(trim(p_reference), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say how it was paid and the check or receipt number. The record needs both.'); end if;
  if p_reference ~ '\d{13,19}' then return refuse('finance.rental_refund.pay', 'That reference looks like a card number. Record the processor''s receipt id instead.', p_id); end if;
  update rental_refunds set status = 'Paid', paid_by = current_person_id(), paid_at = now(), paid_how = p_how, paid_ref = left(trim(p_reference), 80) where id = p_id;
  perform _publish('finance.rental_refund.decided', jsonb_build_object('reservation', f.reservation, 'refund', p_id, 'kind', f.kind, 'amount', f.amount, 'status', 'Paid'), f.trace);
  return a || jsonb_build_object('id', p_id, 'status', 'Paid');
end $$;

-- Facility Rentals hears both
create function rentals_on_refund(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb; r reservations; st text;
begin
  select payload into e from events where id = p_event;
  st := coalesce(e ->> 'status', 'Waiting');
  update reservations set refund_status = case when refund_status = 'Sent back' and st = 'Approved' then refund_status else st end where id = e ->> 'reservation' and status = 'Completed' returning * into r;
  if r.id is null or st = 'Waiting' or r.closed_by is null then return; end if;
  perform notify(r.closed_by, 'rentals.refund_decided', jsonb_build_object('reservation', r.id, 'decided', lower(st), 'words',
    case st when 'Approved' then format('Finance approved %s for %s.', money_text((e ->> 'amount')::numeric), r.event_name)
            when 'Paid' then format('%s was paid back for %s.', money_text((e ->> 'amount')::numeric), r.event_name)
            else format('Finance sent %s back: %s Close it out again.', r.event_name, e ->> 'note') end), p_event);
end $$;

update subscriptions set purpose = 'Draft the deposit''s return, or a credit, for a second person; bill what is still owed', handler = 'finance_on_rental_closed'
 where stack = 'finance' and pattern = 'rentals.reservation.completed';
insert into subscriptions (stack, pattern, purpose, handler) values
  ('rentals', 'finance.rental_refund.waiting', 'Show that the deposit waits for Finance', 'rentals_on_refund'),
  ('rentals', 'finance.rental_refund.decided', 'Tell whoever closed the event what Finance decided', 'rentals_on_refund')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

do $$ begin
  -- The phone reads the drafts on Receivables. Deciding them is a finance step and stays on the website
  perform pg_temp.swap('business_app_screen(text)', $x$        from receivables r left join receivables_aging() a on a.receivable = r.id), '[]')));$x$,
$x$        from receivables r left join receivables_aging() a on a.receivable = r.id), '[]')),
      jsonb_build_object('title', 'Rental deposits', 'empty', 'No rental deposit is waiting.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', f ->> 'id', 'title', f ->> 'customer', 'detail', concat_ws(' · ', f ->> 'reservation', f ->> 'description'),
            'value', business_app_money((f ->> 'amount')::numeric), 'status', f ->> 'status', 'tone', case f ->> 'status' when 'Waiting' then 'warn' when 'Sent back' then 'bad' else 'ok' end,
            'next', case when f ->> 'status' = 'Waiting' then 'Next step: a second person in Accounts Payable approves it on the K12 Stack website.'
                         when f ->> 'status' = 'Approved' and f ->> 'kind' = 'Return' then 'Next step: Accounts Payable pays it and records the check number on the K12 Stack website.'
                         when f ->> 'status' = 'Sent back' then 'Sent back to Facility Rentals: ' || coalesce(f ->> 'note', '') when f ->> 'status' = 'Paid' then 'Paid.' else 'Taken off the bill.' end,
            'facts', jsonb_build_array(jsonb_build_array('What', case f ->> 'kind' when 'Return' then 'Deposit back to the renter' else 'Credit on what the renter owes' end),
                                       jsonb_build_array('Proposed by', coalesce(f ->> 'proposed_by', 'Facility Rentals')), jsonb_build_array('Decided by', coalesce(f ->> 'decided_by', 'Nobody yet'))))))
          from jsonb_array_elements(rental_refund_list() -> 'rows') f), '[]')));$x$);
end $$;

-- ================================================================== Energy: a real district's own numbers
-- Rows made by the simulator exist only while the district is a demo. The rule sits on the tables, so no screen, answer,
-- detector or later function can show one by mistake, and none can be written. Readings are only ever read through their meter.
create policy real_only on meters as restrictive for all to public using (source <> 'simulated' or (select demo_mode())) with check (source <> 'simulated' or (select demo_mode()));
create policy real_only on utility_bills as restrictive for all to public using (source <> 'simulated' or (select demo_mode())) with check (source <> 'simulated' or (select demo_mode()));
create policy real_only on weather_days as restrictive for all to public using (source <> 'simulated' or (select demo_mode())) with check (source <> 'simulated' or (select demo_mode()));
create policy real_only on energy_connections as restrictive for all to public using (protocol <> 'simulator' or (select demo_mode())) with check (protocol <> 'simulator' or (select demo_mode()));
create policy real_only on energy_exceptions as restrictive for all to public using (not sample or (select demo_mode())) with check (not sample or (select demo_mode()));
create policy real_only on energy_points as restrictive for all to public
  using ((select demo_mode()) or exists (select 1 from energy_connections c where c.id = connection));

do $$ begin
  perform pg_temp.swap('save_energy_connection(text,text,uuid,text,integer,boolean)', $x$  if p_protocol <> 'simulator' and not exists$x$,
  $x$  if p_protocol = 'simulator' and not demo_mode() then return refuse('energy.gateway.manage', 'A simulator is for the demo district only. Pick the gateway that reads this equipment.'); end if;
  if p_protocol <> 'simulator' and not exists$x$);
end $$;

-- Where the numbers come from, and what to load next
create function energy_data_sources() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare d jsonb;
begin
  if not _energy_can('energy.view') then return null; end if;
  select jsonb_build_object('allowed', true, 'demo', demo_mode(),
    'accounts', (select count(*) from utility_accounts where status = 'Active'), 'meters', (select count(*) from meters where source <> 'simulated' and removed_on is null),
    'meters_read', (select count(distinct r.meter) from meters m join lateral (select r.meter from meter_readings r where r.meter = m.id limit 1) r on true where m.source <> 'simulated'),
    'bills', (select count(*) from utility_bills where source <> 'simulated'), 'sample_meters', (select count(*) from meters where source = 'simulated'),
    'sample_bills', (select count(*) from utility_bills where source = 'simulated'),
    'last_reading', (select max(x.at) from meters m join lateral (select r.at from meter_readings r where r.meter = m.id order by r.at desc limit 1) x on true where m.source <> 'simulated'),
    'last_bill', (select max(period_end) from utility_bills where source <> 'simulated'),
    'can_enter', _energy_can('energy.data.enter'), 'can_setup', _energy_can('energy.setup'),
    'account_list', (select coalesce(jsonb_agg(jsonb_build_object('number', a.account_no, 'provider', p.name) order by a.account_no), '[]') from (select * from utility_accounts where status = 'Active' order by account_no limit 500) a join utility_providers p on p.id = a.provider),
    'meter_list', (select coalesce(jsonb_agg(jsonb_build_object('number', m.meter_number, 'name', m.name, 'unit', m.unit, 'sample', m.source = 'simulated') order by m.source = 'simulated', m.meter_number), '[]')
                     from (select * from meters where removed_on is null order by source = 'simulated', meter_number limit 500) m)) into d;
  return d || jsonb_build_object('next', case when (d ->> 'accounts')::int = 0 then 'Load the providers, buildings and utility accounts first.'
    when (d ->> 'meters')::int = 0 then 'Load the meters next, on the Utility meters sheet.'
    when (d ->> 'bills')::int = 0 then 'Load twelve months of bills, so a new bill has something to be compared with.'
    when (d ->> 'meters_read')::int = 0 then 'Load the meters'' interval readings, on the Meter readings sheet. Without them overnight and weekend use can''t be checked.'
    else 'These are the district''s own numbers.' end);
end $$;

-- One row of the Meter readings sheet. A time with no zone is the district's own clock.
create function _load_reading(r jsonb) returns text
language plpgsql security definer set search_path = public as $$
declare t text := _cell(r, 'at'); at_ timestamptz;
begin
  if t is null or _cell(r, 'value') is null then raise exception 'A reading needs its time and its value. A missing reading stays missing.'; end if;
  at_ := case when t ~* '(z|[+-]\d\d:?\d\d)$' then t::timestamptz else t::timestamp at time zone _energy_tz() end;
  perform _ok(load_meter_readings(_cell(r, 'meter_number'), jsonb_build_array(jsonb_build_object('at', at_, 'value', _cell(r, 'value')::numeric, 'demand', _cell(r, 'demand')::numeric,
    'quality', case when coalesce(lower(_cell(r, 'estimated')), '') in ('yes', 'y', 'true') then 'estimated' else 'measured' end))));
  return 'Reading for ' || _cell(r, 'meter_number');
end $$;
do $$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$    when 'energy_equipment' then$x$, $x$    when 'meter_readings' then return _load_reading(r);
    when 'energy_equipment' then$x$);
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('meter_readings', 'Meter readings', 'What each meter measured in each interval, as the utility''s or the meter''s own download gives it. Load the meters first, with their interval. A time already on file is replaced by its row, so the sheet can be loaded again. A missing reading stays missing.', 'Energy Management (Clerk and above)', '[{"name": "meter_number", "required": true, "type": "meter number", "help": "", "example": "M-44817"}, {"name": "at", "required": true, "type": "date and time", "help": "The district''s own clock, 24-hour: 2026-11-01 14:00.", "example": "2026-11-01 14:00"}, {"name": "value", "required": true, "type": "number", "help": "Use in that interval, in the meter''s unit, before its multiplier.", "example": "182.5"}, {"name": "demand", "required": false, "type": "number", "help": "Highest demand in that interval, if the meter gives it.", "example": ""}, {"name": "estimated", "required": false, "type": "yes | no", "help": "Yes when the utility estimated it.", "example": "no"}]'::jsonb, 74)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
update import_kinds set in_pieces = true where kind = 'meter_readings';
insert into app_stack_imports (stack, kind) values ('energy', 'meter_readings') on conflict do nothing;

revoke all on function _rental_close_sum(reservations, numeric, numeric), _rental_close_row(reservations), finance_on_rental_closed(bigint), rentals_on_refund(bigint), _load_reading(jsonb) from public, anon, authenticated;
revoke all on function close_out_rental(text, text, numeric, numeric, text), rental_closeouts(), rental_refund_list(), decide_rental_refund(text, boolean, text), pay_rental_refund(text, text, text), energy_data_sources() from public, anon;
grant execute on function close_out_rental(text, text, numeric, numeric, text), rental_closeouts(), rental_refund_list(), decide_rental_refund(text, boolean, text), pay_rental_refund(text, text, text), energy_data_sources() to authenticated;

select _hand_functions_to_app();
