-- 0164 Energy Stack, phase 2: bills to requisitions (docs/work-orders/2026-12-05-energy.md).
--
-- A bill arrives as a document, is keyed or proposed, confirmed by a person, audited by rules, and sent to Business
-- and Finance as a requisition by a person. The watch says which bills should have come and haven't.
--
-- What does NOT happen here:
--   * Nothing is paid. `request_bill_payment` files a requisition through Business and Finance's own function, as the
--     person who pressed the button; that person cannot approve it there.
--   * No software confirms a bill. Fields may be proposed (by a person now, by the agent in phase 5); a person confirms.
--   * A flagged bill is not sent for payment until someone other than the person who entered it has reviewed it.
--   * No late-fee rule, tariff or tax rule is assumed. The audit compares a bill with the account's own history, its
--     own lines and the district's own meter data.

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, null, x.n, o.id from organizations o, (values
  ('energy.bill.review',          'Specialist', 'Energy Management: review a flagged bill someone else entered'),
  ('energy.bill.request_payment', 'Specialist', 'Energy Management: send a bill to Business and Finance as a requisition')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
update authority_rules set department = 'energy' where action in ('energy.bill.review', 'energy.bill.request_payment') and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'energy');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Energy', v.label, 'number', 'department:energy'
  from organizations o, (values
  ('energy_bill_grace_days', '10'::jsonb, 'A district choice. No law sets it. A bill this many days later than its account''s usual cycle is reported missing.', 'Days past the usual cycle before a bill is reported missing'),
  ('energy_rate_change_pct', '15'::jsonb, 'A district choice. No law sets it. A bill whose cost per unit moved this far from the account''s own average is flagged.', 'Change in cost per unit that flags a bill (%)'),
  ('energy_demand_jump_pct', '20'::jsonb, 'A district choice. No law sets it. Billed demand this far above the account''s highest in the year before is flagged.', 'Billed demand above the past year''s highest that flags a bill (%)'),
  ('energy_meter_bill_gap_pct', '10'::jsonb, 'A district choice. No law sets it. A bill whose use differs this much from the district''s own meter data for the same days is flagged.', 'Difference between billed use and the district''s meter data that flags a bill (%)')
  ) v(key, value, basis, label)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ tables
alter table utility_bills add column document uuid references documents(id), add column requisition text references requisitions(id),
  add column reviewed_by uuid references people(id), add column reviewed_at timestamptz, add column review_note text;
alter table utility_bills drop constraint utility_bills_status_check;
alter table utility_bills add constraint utility_bills_status_check check (status in ('Received', 'Flagged', 'Reviewed', 'Payment requested'));

create table utility_bill_lines (
  id uuid primary key default gen_random_uuid(),
  bill uuid not null references utility_bills(id) on delete cascade,
  kind text not null check (kind in ('energy', 'demand', 'delivery', 'fuel', 'tax', 'fee', 'late_fee', 'credit', 'other')),
  description text, amount numeric not null
);
-- A bill document waiting to become a bill. `proposed` holds field values as text and numbers (never ids).
create table utility_bill_intake (
  id uuid primary key default gen_random_uuid(),
  document uuid not null references documents(id), file_name text,
  source text not null default 'upload' check (source in ('upload', 'email', 'utility_feed')),
  status text not null default 'Needs review' check (status in ('Needs review', 'Entered', 'Rejected')),
  proposed jsonb not null default '{}', proposed_by text check (proposed_by in ('person', 'agent')),
  bill uuid references utility_bills(id), received_by uuid references people(id), received_at timestamptz not null default now(),
  decided_by uuid references people(id), decided_at timestamptz, note text
);
select _org_table(t) from unnest(array['utility_bill_lines', 'utility_bill_intake']::regclass[]) t;
select _legal_hold_guard_on('utility_bill_intake');
create unique index utility_bill_intake_doc on utility_bill_intake (org_id, document) where status <> 'Rejected';
create index on utility_bill_lines (bill);
revoke select on utility_bill_lines, utility_bill_intake from authenticated;

-- The smallest-problem limit is for estimates. A charge actually billed (evidence "actual": true) is raised whatever its size.
do $$
declare d text := pg_get_functiondef('_energy_raise(text, uuid, uuid, uuid, uuid, text, text, text, text, text, numeric, numeric, jsonb, boolean)'::regprocedure);
begin
  d := replace(d, $x$if p_cost is not null and p_cost < _energy_num('energy_min_exception_dollars', 50) then return null; end if;$x$,
                  $x$if p_cost is not null and p_cost < _energy_num('energy_min_exception_dollars', 50) and coalesce((p_evidence ->> 'actual')::boolean, false) is not true then return null; end if;$x$);
  if position('''actual''' in d) = 0 then raise exception '_energy_raise did not take the billed-charge rule'; end if;
  execute d;
end $$;

-- ------------------------------------------------------------------ the bill audit
-- Every rule compares the bill with something the district already holds. Each finding is its own exception on the bill.
create or replace function _energy_audit_bill(p_bill uuid) returns int language plpgsql security definer set search_path = public as $$
declare b utility_bills; a utility_accounts; prev utility_bills; n int := 0; id_ uuid; site_ uuid; days int; per_day numeric; x numeric; y numeric; k int; sim boolean;
        rate_pct numeric := _energy_num('energy_rate_change_pct', 15); dem_pct numeric := _energy_num('energy_demand_jump_pct', 20); gap_pct numeric := _energy_num('energy_meter_bill_gap_pct', 10);
        label text; m meters; other utility_bills;
begin
  select * into b from utility_bills where id = p_bill; if not found then return 0; end if;
  select * into a from utility_accounts where id = b.account;
  select ms.site into site_ from meters mm join meter_sites ms on ms.meter = mm.id where mm.account = b.account order by ms.share desc limit 1;
  days := b.period_end - b.period_start + 1; per_day := b.amount / days; sim := b.source = 'simulated';
  label := format('account %s, %s to %s', a.account_number, to_char(b.period_start, 'Mon FMDD'), to_char(b.period_end, 'Mon FMDD'));
  select * into prev from utility_bills where account = b.account and id <> b.id and period_end < b.period_end order by period_end desc limit 1;

  -- the same invoice twice, or the same charge for overlapping days
  select * into other from utility_bills o where o.account = b.account and o.id <> b.id and o.entered_at <= b.entered_at
     and ((b.invoice_number is not null and o.invoice_number = b.invoice_number)
       or (o.amount = b.amount and o.usage is not distinct from b.usage and o.period_start <= b.period_end and o.period_end >= b.period_start)) limit 1;
  if found then
    id_ := _energy_raise('bill_duplicate', site_, b.meter, b.account, b.id, format('Possible duplicate bill: %s', label),
      format('This bill matches one already entered for %s to %s (%s): the same %s.', to_char(other.period_start, 'Mon FMDD'), to_char(other.period_end, 'Mon FMDD'), coalesce('invoice ' || other.invoice_number, 'no invoice number'),
             case when other.invoice_number = b.invoice_number then 'invoice number' else 'amount and use, for overlapping days' end),
      'The provider sent the bill twice, or it was entered twice.', 'Compare the two documents. Keep one; do not request payment on both.', 'High', b.amount, 0.85,
      jsonb_build_object('amount', b.amount, 'other_period_end', other.period_end, 'cost_is', 'the amount of this bill, at risk of being paid twice'), sim);
    if id_ is not null then n := n + 1; end if;
  end if;

  if prev.id is not null then
    -- days billed twice, or days no bill covers
    if b.period_start <= prev.period_end - 2 then
      id_ := _energy_raise('bill_overlap', site_, b.meter, b.account, b.id, format('Bill overlaps the one before it: %s', label),
        format('This bill starts %s. The bill before it runs to %s, so %s days are billed twice.', to_char(b.period_start, 'Mon FMDD'), to_char(prev.period_end, 'Mon FMDD'), prev.period_end - b.period_start + 1),
        'A corrected bill that replaced the earlier one, or a billing error.', 'Ask the provider which bill stands. If this one replaces the other, the other should be credited.', 'Medium',
        per_day * (prev.period_end - b.period_start + 1), 0.7, jsonb_build_object('days_billed_twice', prev.period_end - b.period_start + 1, 'cost_is', 'an estimate: this bill''s cost per day times the days billed twice'), sim);
      if id_ is not null then n := n + 1; end if;
    elsif b.period_start > prev.period_end + 3 then
      id_ := _energy_raise('bill_gap', site_, b.meter, b.account, b.id, format('Days not covered by any bill: account %s', a.account_number),
        format('The bill before this one ends %s and this one starts %s. No bill on file covers the %s days between.', to_char(prev.period_end, 'Mon FMDD'), to_char(b.period_start, 'Mon FMDD'), b.period_start - prev.period_end - 1),
        'A bill was never received or never entered.', 'Find the missing bill. A bill paid late can carry a fee.', 'Medium', null, 0.8,
        jsonb_build_object('days_not_covered', b.period_start - prev.period_end - 1), sim);
      if id_ is not null then n := n + 1; end if;
    end if;
  end if;

  if b.estimated_read then
    select count(*) into k from (select estimated_read from utility_bills where account = b.account and period_end < b.period_end order by period_end desc limit 2) q where estimated_read;
    id_ := _energy_raise('bill_estimated', site_, b.meter, b.account, b.id, format('Estimated reading: %s', label),
      format('The provider estimated this bill''s reading instead of reading the meter.%s', case when k >= 1 then format(' That is %s bills in a row.', k + 1) else '' end),
      'The meter could not be read: access, a failed meter, or a failed communication module.', 'Ask the provider for an actual reading. Check the next bill for a correction.',
      case when k >= 1 then 'Medium' else 'Low' end, null, 0.95, jsonb_build_object('estimated_in_a_row', k + 1), sim);
    if id_ is not null then n := n + 1; end if;
  end if;

  -- the bill's own lines
  if exists (select 1 from utility_bill_lines where bill = b.id) then
    select coalesce(sum(amount), 0), coalesce(sum(amount) filter (where kind = 'late_fee'), 0) into x, y from utility_bill_lines where bill = b.id;
    if abs(x - b.amount) > 0.01 then
      id_ := _energy_raise('bill_math', site_, b.meter, b.account, b.id, format('Bill lines do not add up: %s', label),
        format('The lines on this bill add up to $%s. The amount due is $%s, a difference of $%s.', to_char(x, 'FM999,999,990.00'), to_char(b.amount, 'FM999,999,990.00'), to_char(abs(x - b.amount), 'FM999,999,990.00')),
        'A line was missed when the bill was keyed, the bill carries a prior balance, or the bill is wrong.', 'Check the lines against the document.', 'Medium', abs(x - b.amount), 0.9,
        jsonb_build_object('lines_total', x, 'amount_due', b.amount, 'cost_is', 'the difference between the lines and the amount due'), sim);
      if id_ is not null then n := n + 1; end if;
    end if;
    if y > 0 then
      id_ := _energy_raise('bill_late_fee', site_, b.meter, b.account, b.id, format('Late fee of $%s: %s', to_char(y, 'FM999,990.00'), label),
        format('This bill carries a late fee of $%s.', to_char(y, 'FM999,990.00')), 'An earlier bill was paid after its due date, or was never received.',
        'Find which bill was late and why. Ask the provider whether the fee can be waived.', 'Medium', y, 1,
        jsonb_build_object('late_fee', y, 'actual', true, 'cost_is', 'the fee as billed, not an estimate'), sim);
      if id_ is not null then n := n + 1; end if;
    end if;
  end if;

  -- cost per unit against the account's own year
  if b.usage > 0 then
    select sum(amount) / nullif(sum(usage), 0), count(*) into x, k from utility_bills where account = b.account and period_end < b.period_start and period_end > b.period_start - 400 and usage > 0;
    y := b.amount / b.usage;
    if k >= 3 and x > 0 and abs(y / x - 1) * 100 > rate_pct then
      id_ := _energy_raise('bill_rate', site_, b.meter, b.account, b.id, format('Cost per unit %s %s%%: %s', case when y > x then 'up' else 'down' end, round(abs(y / x - 1) * 100), label),
        format('This bill works out to $%s a unit. Over the %s bills before it the account averaged $%s.', round(y, 4), k, round(x, 4)),
        'A rate or tariff change, a new rider or fee, a demand charge, or a contract that ended.', 'Compare the rate lines with the last bill. Check the account''s rate name and any contract end date.',
        case when y > x * 1.3 then 'High' else 'Medium' end, case when y > x then (y - x) * b.usage / days * 30 end, 0.75,
        jsonb_build_object('per_unit', round(y, 4), 'usual_per_unit', round(x, 4), 'bills_compared', k, 'cost_is', 'an estimate: the change in cost per unit times this bill''s use, scaled to 30 days'), sim);
      if id_ is not null then n := n + 1; end if;
    end if;
  end if;

  -- billed demand against the highest in the year before
  if b.demand > 0 then
    select max(demand), count(*) into x, k from utility_bills where account = b.account and period_end < b.period_start and period_end > b.period_start - 400 and demand > 0;
    if k >= 3 and b.demand > x * (1 + dem_pct / 100.0) then
      id_ := _energy_raise('bill_demand', site_, b.meter, b.account, b.id, format('Billed demand %s%% above the past year''s highest: %s', round((b.demand / x - 1) * 100), label),
        format('This bill''s demand is %s. The highest on the %s bills before it was %s.', round(b.demand), k, round(x)),
        'Several large loads started together: a morning start-up after a break, a chiller and kitchen at once, or a test of equipment.',
        'Find the day and hour of the peak in the meter''s profile. Staggering start-up is the usual fix.', 'Medium', null, 0.75,
        jsonb_build_object('demand', b.demand, 'highest_before', x, 'bills_compared', k, 'note', 'No dollar figure: what demand costs depends on the tariff, which is not on file.'), sim);
      if id_ is not null then n := n + 1; end if;
    end if;
  end if;

  -- billed use against the district's own interval data, when that data is nearly complete for the same days
  if b.usage > 0 then
    select mm.* into m from meters mm where mm.account = b.account and mm.interval_minutes is not null and mm.parent is null and (b.meter is null or mm.id = b.meter) order by (mm.id = b.meter) desc nulls last limit 1;
    if found and (select count(*) from meters mm where mm.account = b.account and mm.parent is null) = 1 then
      select sum(value), count(*) into x, k from meter_readings r where r.meter = m.id
         and r.at >= (b.period_start::timestamp at time zone _energy_tz()) and r.at < ((b.period_end + 1)::timestamp at time zone _energy_tz());
      if k >= days * (1440 / m.interval_minutes) * 0.97 and x > 0 and abs(b.usage / x - 1) * 100 > gap_pct then
        id_ := _energy_raise('bill_meter', site_, m.id, b.account, b.id, format('Billed use differs from the meter data by %s%%: %s', round(abs(b.usage / x - 1) * 100), label),
          format('The bill says %s %s. The district''s own readings from meter %s for the same days add up to %s.', round(b.usage), m.unit, m.meter_number, round(x)),
          'A wrong multiplier on the bill or on the meter record, an estimated reading, or a bill for a different meter.', 'Check the multiplier and the meter number on the bill against the meter record.',
          'Medium', case when b.usage > x then (b.usage - x) * b.amount / b.usage end, 0.8,
          jsonb_build_object('billed', b.usage, 'metered', round(x), 'readings', k, 'cost_is', 'an estimate: the extra use billed times this bill''s cost per unit'), sim);
        if id_ is not null then n := n + 1; end if;
      end if;
    end if;
  end if;

  if n > 0 then update utility_bills set status = 'Flagged' where id = b.id and status = 'Received'; end if;
  return n;
end $$;
revoke all on function _energy_audit_bill(uuid) from public, anon, authenticated;

-- Bills that should have come by now. One open exception per account.
create or replace function _energy_detect_bills() returns int language plpgsql security definer set search_path = public as $$
declare r record; n int := 0; id_ uuid; grace int := _energy_num('energy_bill_grace_days', 10)::int; today date := (now() at time zone _energy_tz())::date; late int; site_ uuid;
begin
  for r in select a.*, p.name provider_name, l.last_end, l.sim from utility_accounts a join utility_providers p on p.id = a.provider
             join lateral (select max(period_end) last_end, bool_or(source = 'simulated') sim from utility_bills b where b.account = a.id) l on l.last_end is not null
            where a.status = 'Active' loop
    late := today - (r.last_end + r.expected_cycle_days + grace);
    if late > 0 then
      select ms.site into site_ from meters m join meter_sites ms on ms.meter = m.id where m.account = r.id order by ms.share desc limit 1;
      id_ := _energy_raise('missing_bill', site_, null, r.id, null, format('No bill yet from %s for account %s', r.provider_name, r.account_number),
        format('The last bill on file ends %s. This account is billed about every %s days, so the next one was expected by %s. It is %s days past that.',
               to_char(r.last_end, 'Mon FMDD'), r.expected_cycle_days, to_char(r.last_end + r.expected_cycle_days + grace, 'Mon FMDD'), late),
        'The bill went to another address or inbox, was not sent, or arrived and was not entered.', 'Check the provider''s portal or call the provider. A bill paid late can carry a fee.',
        case when late > r.expected_cycle_days then 'High' else 'Medium' end, null, 0.85,
        jsonb_build_object('last_bill_ends', r.last_end, 'usual_cycle_days', r.expected_cycle_days, 'grace_days', grace, 'days_late', late), r.sim);
      if id_ is not null then n := n + 1; end if;
    else
      -- the bill came: close the watch item on its own, with a note saying so
      update energy_exceptions set status = 'Resolved', closed_at = now(), note = 'Closed by the system: a bill for this account has been entered.'
       where kind = 'missing_bill' and account = r.id and status in ('Open', 'Acknowledged', 'In progress');
    end if;
  end loop;
  return n;
end $$;
revoke all on function _energy_detect_bills() from public, anon, authenticated;

-- The sweep is now the meter checks, the bill watch, and the audit of recent bills.
alter function _energy_detect() rename to _energy_detect_meters;
create or replace function _energy_detect() returns int language plpgsql security definer set search_path = public as $$
declare n int; b record;
begin
  n := _energy_detect_meters() + _energy_detect_bills();
  for b in select id from utility_bills where entered_at > now() - interval '45 days' loop n := n + _energy_audit_bill(b.id); end loop;
  update energy_exceptions set priority = _energy_priority(est_monthly_cost, severity, first_seen, confidence) where status in ('Open', 'Acknowledged', 'In progress');
  return n;
end $$;
revoke all on function _energy_detect(), _energy_detect_meters() from public, anon, authenticated;

-- ------------------------------------------------------------------ lines, intake, review, payment request
-- p_lines: [{"kind": "energy", "description": "Energy charge", "amount": 812.40}]. Replaces the bill's lines.
create or replace function set_bill_lines(p_bill uuid, p_lines jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.data.enter', 'energy'); b utility_bills;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into b from utility_bills where id = p_bill;
  if not found then return refuse('energy.data.enter', 'No such bill.'); end if;
  if b.status = 'Payment requested' then return refuse('energy.data.enter', 'This bill has already been sent for payment. Its lines can''t change now.'); end if;
  if exists (select 1 from jsonb_array_elements(coalesce(p_lines, '[]')) x where nullif(x ->> 'amount', '') is null
               or coalesce(x ->> 'kind', '') not in ('energy', 'demand', 'delivery', 'fuel', 'tax', 'fee', 'late_fee', 'credit', 'other')) then
    return refuse('energy.data.enter', 'Every line needs an amount and a kind: energy, demand, delivery, fuel, tax, fee, late_fee, credit or other.'); end if;
  delete from utility_bill_lines where bill = p_bill;
  insert into utility_bill_lines (bill, kind, description, amount)
    select p_bill, x ->> 'kind', nullif(trim(x ->> 'description'), ''), (x ->> 'amount')::numeric from jsonb_array_elements(coalesce(p_lines, '[]')) x;
  return a || jsonb_build_object('findings', _energy_audit_bill(p_bill));
end $$;

-- Entering a bill now audits it at once. Same signature and rules as 0163, plus the audit.
do $$
declare d text := pg_get_functiondef('enter_utility_bill(text, date, date, numeric, numeric, numeric, text, date, boolean, text, text)'::regprocedure);
begin
  d := replace(d, $x$  return a || jsonb_build_object('id', id_);$x$, $x$  return a || jsonb_build_object('id', id_, 'findings', _energy_audit_bill(id_));$x$);
  if position('_energy_audit_bill' in d) = 0 then raise exception 'enter_utility_bill did not take the audit'; end if;
  execute d;
end $$;

-- A bill document arrives. The same file twice is the same document, and is refused the second time.
create or replace function receive_bill_document(p_document uuid, p_file_name text default null, p_source text default 'upload') returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.data.enter', 'energy'); id_ uuid; was utility_bill_intake;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from documents where id = p_document) then return refuse('energy.data.enter', 'File the document first.'); end if;
  select * into was from utility_bill_intake where document = p_document and status <> 'Rejected';
  if found then return refuse('energy.data.enter', format('This exact file was already received on %s. It is %s.', to_char(was.received_at, 'Mon FMDD'), lower(was.status))); end if;
  insert into utility_bill_intake (document, file_name, source, received_by) values (p_document, nullif(trim(p_file_name), ''), coalesce(p_source, 'upload'), current_person_id()) returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

-- Proposed field values for a waiting document. A proposal is never a bill: a person confirms it.
-- Fields: account_number, invoice_number, period_start, period_end, amount, usage, demand, due_on, estimated_read, lines.
create or replace function propose_bill_fields(p_intake uuid, p_fields jsonb, p_by text default 'person') returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.data.enter', 'energy');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_by not in ('person', 'agent') then return refuse('energy.data.enter', 'A proposal comes from a person or from the agent.'); end if;
  update utility_bill_intake set proposed = coalesce(p_fields, '{}'), proposed_by = p_by where id = p_intake and status = 'Needs review';
  if not found then return refuse('energy.data.enter', 'That document is not waiting for review.'); end if;
  return a;
end $$;

-- A person confirms the fields. The bill is entered under the same rules as any other, linked to its document, and audited.
create or replace function confirm_bill_intake(p_intake uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.data.enter', 'energy'); i utility_bill_intake; r jsonb; f jsonb := coalesce(p_fields, '{}'); bid uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into i from utility_bill_intake where id = p_intake and status = 'Needs review';
  if not found then return refuse('energy.data.enter', 'That document is not waiting for review.'); end if;
  r := enter_utility_bill(f ->> 'account_number', nullif(f ->> 'period_start', '')::date, nullif(f ->> 'period_end', '')::date, nullif(f ->> 'amount', '')::numeric, nullif(f ->> 'usage', '')::numeric,
         nullif(f ->> 'demand', '')::numeric, f ->> 'invoice_number', nullif(f ->> 'due_on', '')::date, coalesce((f ->> 'estimated_read')::boolean, false), null, i.source);
  if not (r ->> 'allowed')::boolean then return r; end if;
  bid := (r ->> 'id')::uuid;
  update utility_bills set document = i.document where id = bid;
  update utility_bill_intake set status = 'Entered', bill = bid, decided_by = current_person_id(), decided_at = now(), proposed = f where id = p_intake;
  if jsonb_typeof(f -> 'lines') = 'array' and jsonb_array_length(f -> 'lines') > 0 then perform set_bill_lines(bid, f -> 'lines'); end if;
  return a || jsonb_build_object('id', bid, 'findings', (select count(*) from energy_exceptions where bill = bid and status = 'Open'));
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
  return jsonb_build_object('allowed', false, 'reason', 'One of the dates or numbers can''t be read. Check them against the document.');
end $$;

create or replace function reject_bill_intake(p_intake uuid, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.data.enter', 'energy');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(coalesce(trim(p_note), '')) < 5 then return refuse('energy.data.enter', 'Say why this document is not a bill to enter.'); end if;
  update utility_bill_intake set status = 'Rejected', decided_by = current_person_id(), decided_at = now(), note = trim(p_note) where id = p_intake and status = 'Needs review';
  if not found then return refuse('energy.data.enter', 'That document is not waiting for review.'); end if;
  return a;
end $$;

-- A second person clears a flagged bill. The findings stay on the record with what was decided.
create or replace function review_utility_bill(p_bill uuid, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare b utility_bills; a jsonb;
begin
  select * into b from utility_bills where id = p_bill;
  if not found then return refuse('energy.bill.review', 'No such bill.'); end if;
  a := authorize('energy.bill.review', 'energy', null, array[b.entered_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if b.status <> 'Flagged' then return refuse('energy.bill.review', 'Only a flagged bill needs a review.'); end if;
  if length(coalesce(trim(p_note), '')) < 5 then return refuse('energy.bill.review', 'Say what you checked and what you found.'); end if;
  update utility_bills set status = 'Reviewed', reviewed_by = current_person_id(), reviewed_at = now(), review_note = trim(p_note) where id = p_bill;
  update energy_exceptions set status = 'Resolved', closed_by = current_person_id(), closed_at = now(), note = 'Bill reviewed: ' || trim(p_note)
   where bill = p_bill and status in ('Open', 'Acknowledged', 'In progress');
  return a;
end $$;

-- Send the bill to Business and Finance as a requisition, through their own function, as the person asking.
-- Their rules apply from there: budget, contract, approval by someone else, the purchase order, the payment.
create or replace function request_bill_payment(p_bill uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.bill.request_payment', 'energy'); b utility_bills; ac utility_accounts; p utility_providers; r jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into b from utility_bills where id = p_bill;
  if not found then return refuse('energy.bill.request_payment', 'No such bill.'); end if;
  select * into ac from utility_accounts where id = b.account; select * into p from utility_providers where id = ac.provider;
  if b.requisition is not null then return refuse('energy.bill.request_payment', format('This bill was already sent for payment as %s.', b.requisition)); end if;
  if b.status = 'Flagged' then return refuse('energy.bill.request_payment', 'This bill is flagged. Someone other than the person who entered it reviews it first.'); end if;
  if b.source = 'simulated' and not demo_mode() then return refuse('energy.bill.request_payment', 'A simulated bill can''t be sent for payment.'); end if;
  if p.vendor_key is null then return refuse('energy.bill.request_payment', format('%s is not linked to a vendor in Business and Finance. Set the vendor on the provider first.', p.name)); end if;
  if ac.ledger_account is null then return refuse('energy.bill.request_payment', format('Account %s has no account code. Set the budget line these bills are paid from.', ac.account_number)); end if;
  if b.amount <= 0 then return refuse('energy.bill.request_payment', 'Nothing is due on this bill.'); end if;
  r := submit_requisition(format('Utility bill: %s, account %s, %s to %s%s', p.name, ac.account_number, to_char(b.period_start, 'Mon FMDD'), to_char(b.period_end, 'Mon FMDD, YYYY'), coalesce(', invoice ' || b.invoice_number, '')),
                          'energy', ac.ledger_account, p.vendor_key, b.amount);
  if r ? 'id' then
    update utility_bills set requisition = r ->> 'id', status = 'Payment requested' where id = p_bill;
    update requisitions set source = 'energy' where id = r ->> 'id' and source is null;
    perform _publish('energy.bill.payment_requested', jsonb_build_object('bill', p_bill, 'requisition', r ->> 'id', 'amount', b.amount), null);
    return jsonb_build_object('allowed', true, 'requisition', r ->> 'id', 'status', r ->> 'status', 'note', r ->> 'note');
  end if;
  return r;
end $$;

-- Several findings on one bill describe the same dollars. The totals count each bill once, at its largest finding.
do $$
declare d text := pg_get_functiondef('energy_command_center()'::regprocedure); n int := length(d);
begin
  d := replace(d, $x$'est_monthly_at_risk', (select coalesce(sum(est_monthly_cost), 0) from ex)$x$,
                  $x$'est_monthly_at_risk', (select coalesce(sum(c), 0) from (select max(est_monthly_cost) c from ex group by coalesce(bill, id)) q)$x$);
  d := replace(d, $x$'at_risk', (select coalesce(sum(est_monthly_cost), 0) from ex where ex.site = s.id)$x$,
                  $x$'at_risk', (select coalesce(sum(c), 0) from (select max(est_monthly_cost) c from ex where ex.site = s.id group by coalesce(bill, id)) q)$x$);
  if length(d) < n + 100 then raise exception 'energy_command_center did not take the per-bill totals'; end if;
  execute d;
end $$;

-- ------------------------------------------------------------------ what the Bills screen reads
create or replace function energy_bills_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with today as (select (now() at time zone _energy_tz())::date d, _energy_num('energy_bill_grace_days', 10)::int g)
  select jsonb_build_object('allowed', true, 'can_enter', _energy_can('energy.data.enter'), 'can_review', _energy_can('energy.bill.review'), 'can_request', _energy_can('energy.bill.request_payment'),
    'me', current_person_id(),
    'accounts', (select coalesce(jsonb_agg(jsonb_build_object('account_number', a.account_number, 'provider', p.name, 'commodity', a.commodity) order by a.account_number), '[]')
                   from utility_accounts a join utility_providers p on p.id = a.provider where a.status = 'Active'),
    'intake', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'file_name', i.file_name, 'document', d.title, 'storage_path', d.storage_path, 'source', i.source, 'received_at', i.received_at,
                  'received_by', (select full_name from people where id = i.received_by), 'proposed', i.proposed, 'proposed_by', i.proposed_by) order by i.received_at), '[]')
                 from utility_bill_intake i join documents d on d.id = i.document where i.status = 'Needs review'),
    'expected', (select coalesce(jsonb_agg(jsonb_build_object('account_number', a.account_number, 'provider', p.name, 'commodity', a.commodity, 'last_bill_ends', l.last_end, 'cycle_days', a.expected_cycle_days,
                    'expected_by', l.last_end + a.expected_cycle_days + t.g, 'days_late', greatest(t.d - (l.last_end + a.expected_cycle_days + t.g), 0), 'sample', l.sim)
                    order by (l.last_end + a.expected_cycle_days)), '[]')
                   from utility_accounts a join utility_providers p on p.id = a.provider cross join today t
                   join lateral (select max(period_end) last_end, bool_or(source = 'simulated') sim from utility_bills b where b.account = a.id) l on l.last_end is not null
                  where a.status = 'Active'),
    'bills', (select coalesce(jsonb_agg(x order by (x ->> 'period_end') desc, x ->> 'account_number'), '[]') from (
                select jsonb_build_object('id', b.id, 'account_number', a.account_number, 'provider', p.name, 'commodity', a.commodity, 'invoice_number', b.invoice_number,
                  'period_start', b.period_start, 'period_end', b.period_end, 'usage', b.usage, 'demand', b.demand, 'amount', b.amount, 'due_on', b.due_on, 'estimated_read', b.estimated_read,
                  'source', b.source, 'status', b.status, 'entered_by', b.entered_by, 'has_document', b.document is not null, 'requisition', b.requisition, 'review_note', b.review_note,
                  'ready', p.vendor_key is not null and a.ledger_account is not null,
                  'lines', (select coalesce(jsonb_agg(jsonb_build_object('kind', l.kind, 'description', l.description, 'amount', l.amount) order by l.amount desc), '[]') from utility_bill_lines l where l.bill = b.id),
                  'findings', (select coalesce(jsonb_agg(jsonb_build_object('kind', e.kind, 'title', e.title, 'description', e.description, 'status', e.status, 'est', e.est_monthly_cost) order by e.priority desc), '[]')
                                 from energy_exceptions e where e.bill = b.id)) x
                  from (select * from utility_bills order by period_end desc limit 300) b join utility_accounts a on a.id = b.account join utility_providers p on p.id = a.provider) q),
    'month', (select jsonb_build_object('received', count(*), 'flagged', count(*) filter (where status = 'Flagged'), 'requested', count(*) filter (where status = 'Payment requested'),
                'amount', coalesce(sum(amount), 0)) from utility_bills where entered_at > now() - interval '30 days'))
   where _energy_can('energy.view')
$$;

grant execute on function set_bill_lines(uuid, jsonb), receive_bill_document(uuid, text, text), propose_bill_fields(uuid, jsonb, text), confirm_bill_intake(uuid, jsonb), reject_bill_intake(uuid, text),
  review_utility_bill(uuid, text), request_bill_payment(uuid), energy_bills_overview() to authenticated;
select _hand_functions_to_app();
