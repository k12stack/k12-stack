-- 0134 BF-22: receivables and billing.
--
-- No source needed. A receivable is money an outside party owes the district: billed by finance, or arriving from
-- Facility Rental as an event (never by reading its tables). Finance's own bills post receivable and revenue in the
-- same fund; collecting one is a BF-21 receipt coded to the receivable account, applied to the receivable.
-- A rental charge is tracked, not posted: Finance already books rental money as revenue when Facility Rental reports
-- the payment (0006, finance_on_rental_money), so the receivable is cleared by those reports and nothing is counted twice. A write-off goes
-- through decide() with the basis the district records, and never by whoever billed it.
--
--   _post_two_line(...)          one balanced entry of two lines in one fund, dated into the first open month (the
--                                rule _post_from_rules follows). Shared by later finance tasks.
--   rentals.charge.billed        published by Facility Rental when a reservation is approved: who, how much, when
--   receivables / _applications  the bill and the receipts applied to it
--   bill_receivable              finance.receivable.bill (Specialist)
--   apply_receipt_to_receivable  the receipt's account must be the receivable's account
--   write_off_receivable         finance.receivable.writeoff (Manager), never the person who billed it
--   receivables_aging()          open balances by age from the due date

-- ------------------------------------------------------------------ a shared posting helper
create or replace function _post_two_line(p_source text, p_description text, p_debit uuid, p_credit uuid, p_amount numeric,
                                          p_date date default current_date, p_trace bigint default null)
returns text language plpgsql security definer set search_path = public as $$
declare fd text; fc text; landed date; d date := coalesce(p_date, current_date); je text;
begin
  if p_amount is null or p_amount <= 0 or p_debit is null or p_credit is null then return null; end if;
  select data -> 'fasrg' ->> 'fund' into fd from records where id = p_debit;
  select data -> 'fasrg' ->> 'fund' into fc from records where id = p_credit;
  if fd is null or fd is distinct from fc then
    perform write_audit('finance.journal.auto', 'Denied', format('%s: the two accounts are not in one fund, so nothing was posted', p_source));
    return null;
  end if;
  landed := first_open_month(d);
  if landed is null then landed := date_trunc('month', d)::date;
  elsif landed <> date_trunc('month', d)::date then d := landed; end if;
  insert into journal_entries (entry_date, period, source, description, created_by, trace)
    values (d, landed, p_source, p_description, current_person_id(), p_trace) returning id into je;
  insert into journal_lines (entry, account, fund, debit, credit) values (je, p_debit, fd, p_amount, 0), (je, p_credit, fd, 0, p_amount);
  if not period_is_closed(d) then
    update journal_entries set status = 'Posted', posted_at = now() where id = je;
  end if;
  perform write_audit('finance.journal.auto', 'Allowed', format('%s posted from %s', je, p_source));
  return je;
end $$;

-- ------------------------------------------------------------------ Facility Rental publishes the charge
create or replace function _rentals_charge_billed() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'Approved' and old.status is distinct from 'Approved' then
    perform _publish('rentals.charge.billed', jsonb_build_object(
      'reservation', new.id, 'customer', (select name from rental_orgs where id = new.org),
      'amount', coalesce((new.quote ->> 'total')::numeric, 0) - coalesce(new.waived, 0),
      'event_name', new.event_name, 'due', lower(new.during)::date, 'approved_by', new.decided_by), new.trace);
  end if;
  return new;
end $$;
create trigger reservations_charge_billed after update of status on reservations
  for each row execute function _rentals_charge_billed();

-- ------------------------------------------------------------------ receivables
create sequence if not exists receivable_seq start 1;
create table receivables (
  id              text not null default 'AR-' || nextval('receivable_seq'),
  customer        text not null check (length(trim(customer)) > 0),
  source          text not null default 'finance' check (source in ('finance', 'facility_rental')),
  source_ref      text,
  description     text not null check (length(trim(description)) > 0),
  billed_on       date not null default current_date,
  due_on          date not null,
  amount          numeric(14,2) not null check (amount > 0),
  ar_account      uuid references records(id),
  revenue_account uuid references records(id),
  status          text not null default 'Open' check (status in ('Open', 'Paid', 'Written off', 'Cancelled')),
  reported_paid   numeric(14,2) not null default 0,     -- what Facility Rental says it took in, for the clerk to receipt
  billed_by       uuid references people(id),
  journal_entry   text,
  write_off_basis text,
  written_off_by  uuid references people(id),
  written_off_at  timestamptz,
  trace           bigint,
  created_at      timestamptz not null default now()
);
select _org_table('receivables');
select _legal_hold_guard_on('receivables');
alter table receivables add primary key (org_id, id);
create unique index receivables_once on receivables (org_id, source, source_ref) where source_ref is not null;
create policy receivables_staff on receivables for select to authenticated using ((select finance_staff()));
grant usage on sequence receivable_seq to k12_app;

create table receivable_applications (
  receivable text not null,
  receipt    text not null,
  amount     numeric(14,2) not null check (amount > 0),
  applied_by uuid references people(id),
  applied_at timestamptz not null default now()
);
select _org_table('receivable_applications');
select _legal_hold_guard_on('receivable_applications');
alter table receivable_applications add primary key (org_id, receivable, receipt);
alter table receivable_applications add foreign key (org_id, receivable) references receivables (org_id, id);
create policy receivable_applications_staff on receivable_applications for select to authenticated using ((select finance_staff()));

insert into authority_rules (action, role_min, note, org_id)
select x.a, x.r, x.n, o.id from organizations o, (values
  ('finance.receivable.bill', 'Specialist', 'Accounts Payable: bill an outside party and apply receipts'),
  ('finance.receivable.writeoff', 'Manager', 'Accounts Payable: write off a receivable someone else billed')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

create or replace function receivable_balance(p_id text) returns numeric
language sql stable security definer set search_path = public as $$
  select greatest(r.amount - r.reported_paid - coalesce((select sum(amount) from receivable_applications a where a.receivable = r.id), 0), 0)
    from receivables r where r.id = p_id
$$;

-- Post billing when both accounts are known and in one fund.
create or replace function _post_receivable(p_id text)
returns text language plpgsql security definer set search_path = public as $$
declare r receivables; je text;
begin
  select * into r from receivables where id = p_id;
  if r.journal_entry is not null or r.ar_account is null or r.revenue_account is null then return r.journal_entry; end if;
  je := _post_two_line(r.id, format('Billed %s: %s', r.customer, r.description), r.ar_account, r.revenue_account, r.amount, r.billed_on, r.trace);
  update receivables set journal_entry = je where id = p_id;
  return je;
end $$;

create or replace function _receivable_accounts_ok(p_ar uuid, p_rev uuid) returns text
language plpgsql stable security definer set search_path = public as $$
begin
  if fasrg_class((select data -> 'fasrg' from records where id = p_ar)) <> 'asset' then
    return 'The receivable account is not an asset (1xxx) account. Choose the receivable account from the chart.';
  end if;
  if fasrg_class((select data -> 'fasrg' from records where id = p_rev)) not in ('revenue', 'other_source') then
    return 'The revenue account is not a revenue (5xxx) account. Choose what the district earns this in.';
  end if;
  if (select data -> 'fasrg' ->> 'fund' from records where id = p_ar) is distinct from (select data -> 'fasrg' ->> 'fund' from records where id = p_rev) then
    return 'The two accounts are in different funds. Choose a receivable and a revenue account in the same fund.';
  end if;
  return null;
end $$;

create or replace function bill_receivable(p_customer text, p_description text, p_amount numeric, p_due_on date, p_ar_key text, p_revenue_key text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; ar uuid; rev uuid; bad text; rid text;
begin
  a := authorize('finance.receivable.bill', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_customer), '') = '' or coalesce(trim(p_description), '') = '' or coalesce(p_amount, 0) <= 0 or p_due_on is null then
    return jsonb_build_object('allowed', false, 'reason', 'A bill needs who owes it, what it is for, the amount and a due date. Fill in each one.');
  end if;
  select id into ar from records where kind = 'account_code' and key = p_ar_key;
  select id into rev from records where kind = 'account_code' and key = p_revenue_key;
  if ar is null or rev is null then return jsonb_build_object('allowed', false, 'reason', 'One of the accounts is not in the chart. Choose both from the chart of accounts.'); end if;
  bad := _receivable_accounts_ok(ar, rev);
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad); end if;
  insert into receivables (customer, description, due_on, amount, ar_account, revenue_account, billed_by)
    values (trim(p_customer), trim(p_description), p_due_on, p_amount, ar, rev, current_person_id()) returning id into rid;
  perform _post_receivable(rid);
  perform _publish('finance.receivable.billed', jsonb_build_object('receivable', rid, 'amount', p_amount), null);
  perform write_audit('finance.receivable.bill', 'Allowed', format('%s to %s: %s', rid, trim(p_customer), p_amount));
  return a || jsonb_build_object('id', rid);
end $$;

-- A rental charge: one receivable per reservation, however many times the event arrives.
create or replace function finance_on_rental_charge(p_event bigint)
returns void language plpgsql security definer set search_path = public as $$
declare e events; amt numeric;
begin
  select * into e from events where id = p_event;
  amt := (e.payload ->> 'amount')::numeric;
  if coalesce(amt, 0) <= 0 then return; end if;
  insert into receivables (customer, source, source_ref, description, due_on, amount, billed_by, trace)
    values (coalesce(e.payload ->> 'customer', 'Facility renter'), 'facility_rental', e.payload ->> 'reservation',
            coalesce(e.payload ->> 'event_name', 'Facility rental'), coalesce((e.payload ->> 'due')::date, current_date), amt,
            (e.payload ->> 'approved_by')::uuid, p_event)
  on conflict (org_id, source, source_ref) where source_ref is not null do nothing;
end $$;

-- Finance already books the rental money (0006); this also clears the receivable by what was reported.
create or replace function finance_on_rental_payment(p_event bigint)
returns void language plpgsql security definer set search_path = public as $$
declare e events; rid text;
begin
  perform finance_on_rental_money(p_event);
  select * into e from events where id = p_event;
  update receivables set reported_paid = reported_paid + coalesce((e.payload ->> 'amount')::numeric, 0)
   where source = 'facility_rental' and source_ref = e.payload ->> 'reservation' returning id into rid;
  if rid is not null and receivable_balance(rid) = 0 then
    update receivables set status = 'Paid' where id = rid and status = 'Open';
  end if;
end $$;

create or replace function finance_on_rental_cancelled(p_event bigint)
returns void language plpgsql security definer set search_path = public as $$
declare e events; r receivables;
begin
  select * into e from events where id = p_event;
  select * into r from receivables where source = 'facility_rental' and source_ref = e.payload ->> 'reservation';
  if found and r.status = 'Open' and r.reported_paid = 0 then
    update receivables set status = 'Cancelled' where id = r.id;
  end if;
end $$;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('finance', 'rentals.charge.billed', 'Bill an approved rental as a receivable', 'finance_on_rental_charge'),
  ('finance', 'rentals.payment.received', 'Post rental revenue, and clear the rental receivable by what was paid', 'finance_on_rental_payment'),
  ('finance', 'rentals.reservation.cancelled', 'Cancel an unpaid rental receivable', 'finance_on_rental_cancelled')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

create or replace function apply_receipt_to_receivable(p_receivable text, p_receipt text, p_amount numeric default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r receivables; rc receipts; left_r numeric; left_rc numeric; amt numeric;
begin
  a := authorize('finance.receivable.bill', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from receivables where id = p_receivable for update;
  if not found or r.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not open. Only an open receivable takes a receipt.', p_receivable));
  end if;
  select * into rc from receipts where id = p_receipt;
  if not found or rc.voided_at is not null then
    return jsonb_build_object('allowed', false, 'reason', format('There is no receipt %s, or it was voided. Record the receipt first.', p_receipt));
  end if;
  if r.ar_account is null or rc.account <> r.ar_account then
    return jsonb_build_object('allowed', false, 'reason', 'The receipt is not coded to this receivable''s account. Code the receipt to the receivable account, then apply it.');
  end if;
  left_r := receivable_balance(r.id);
  left_rc := rc.amount - coalesce((select sum(amount) from receivable_applications where receipt = rc.id), 0);
  amt := coalesce(p_amount, least(left_r, left_rc));
  if amt <= 0 or amt > left_r or amt > left_rc then
    return jsonb_build_object('allowed', false, 'reason', format('Apply no more than the receivable''s $%s or the receipt''s $%s that is left. Enter a smaller amount.',
      to_char(left_r, 'FM999,999,990.00'), to_char(left_rc, 'FM999,999,990.00')));
  end if;
  insert into receivable_applications (receivable, receipt, amount, applied_by) values (r.id, rc.id, amt, current_person_id())
  on conflict (org_id, receivable, receipt) do update set amount = receivable_applications.amount + excluded.amount;
  if receivable_balance(r.id) = 0 then update receivables set status = 'Paid' where id = r.id; end if;
  perform write_audit('finance.receivable.bill', 'Allowed', format('%s applied to %s: %s', rc.id, r.id, amt));
  return a || jsonb_build_object('id', r.id, 'applied', amt, 'balance', receivable_balance(r.id));
end $$;

create or replace function write_off_receivable(p_id text, p_basis text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r receivables; bal numeric;
begin
  select * into r from receivables where id = p_id for update;
  if not found or r.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not open. Only an open receivable is written off.', p_id));
  end if;
  bal := receivable_balance(r.id);
  a := authorize('finance.receivable.writeoff', dept_for('accounts_payable'), bal, array[r.billed_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_basis), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A write-off needs its basis: the district rule or board action that allows it. Enter it.');
  end if;
  update receivables set status = 'Written off', write_off_basis = trim(p_basis), written_off_by = current_person_id(), written_off_at = now() where id = r.id;
  if r.journal_entry is not null then
    perform _post_two_line(r.id || '-writeoff', format('Written off %s: %s', r.customer, trim(p_basis)), r.revenue_account, r.ar_account, bal, current_date, r.trace);
  end if;
  perform _publish('finance.receivable.written_off', jsonb_build_object('receivable', r.id, 'amount', bal), r.trace);
  perform write_audit('finance.receivable.writeoff', 'Allowed', format('%s written off: %s (%s)', r.id, bal, trim(p_basis)));
  return a || jsonb_build_object('id', r.id, 'amount', bal);
end $$;

create or replace function receivables_aging()
returns table (receivable text, customer text, due_on date, balance numeric, bucket text)
language sql stable security definer set search_path = public as $$
  select r.id, r.customer, r.due_on, receivable_balance(r.id),
         case when current_date - r.due_on <= 0 then 'Not yet due' when current_date - r.due_on <= 30 then '1 to 30 days'
              when current_date - r.due_on <= 60 then '31 to 60 days' when current_date - r.due_on <= 90 then '61 to 90 days' else 'Over 90 days' end
    from receivables r where r.status = 'Open' and finance_staff()
$$;
grant execute on function receivables_aging() to authenticated;

select _hand_functions_to_app();
