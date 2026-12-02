-- 0116 BF-09: how each vendor is paid, a number on every payment, remittance, and voiding a payment.
--
-- Until now a released run marked its invoices paid and posted one journal entry per invoice, and that was all.
-- There was no record of the payment itself: no number to put on a check or match on a statement, no way to say
-- a check was lost, and no way to undo a payment except by hand in the journal. A payment is now a row of its
-- own, numbered from its bank account's own sequence when the run is released.
--
-- No law is claimed. Prompt payment (Tex. Gov't Code ch. 2251) is about when an invoice is paid, which this does
-- not change. Voiding is ordinary accounting control: the person who released a payment does not void it, and
-- a payment the bank has already cleared on a signed reconciliation is not voided at all -- a correcting entry
-- is, because the reconciliation would otherwise stop agreeing with the books.
--
-- Retention: a payment record is part of the disbursement trail, GR1025-26a ("Claims, invoices, statements,
-- copies of checks and purchase orders, expenditure authorizations, and similar records that serve to document
-- disbursements"), FE of date of final payment + 5 years for school districts (Local Schedule GR, Revised Fifth
-- Edition, 13 TAC §7.126; full text read in TSLAC's Word edition 2026-12-02). That this table is those records is
-- this stack's reading, for the district's records management officer to confirm. Legal-hold guard on.

-- ---------------------------------------------------------------- 1. how a vendor is paid

alter table vendor_profiles add column if not exists payment_method text not null default 'check'
  check (payment_method in ('check', 'ach', 'card'));
alter table vendor_profiles add column if not exists remittance_email text;

insert into authority_rules (action, role_min, note, org_id)
select x.action, x.role_min, x.note, o.id
  from organizations o,
       (values ('finance.vendor.payment_method', 'Specialist', 'Finance: how a vendor is paid, and where its remittance goes'),
               ('finance.payment.void', 'Manager', 'Finance: void a released payment')) x(action, role_min, note)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.action);

-- Bank details for ACH are not here. They are BF-10, with a second person to verify them.
create or replace function set_vendor_payment_method(p_vendor_key text, p_method text, p_remittance_email text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; v uuid;
begin
  a := authorize('finance.vendor.payment_method', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into v from records where kind = 'vendor' and key = p_vendor_key;
  if v is null then return jsonb_build_object('allowed', false, 'reason', format('There is no vendor %s.', p_vendor_key)); end if;
  if p_method is null or p_method not in ('check', 'ach', 'card') then
    return jsonb_build_object('allowed', false, 'reason', 'A vendor is paid by check, ACH or card.');
  end if;
  if nullif(trim(p_remittance_email), '') is not null and trim(p_remittance_email) !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    return jsonb_build_object('allowed', false, 'reason', 'That remittance address is not an email address.');
  end if;
  insert into vendor_profiles (vendor, payment_method, remittance_email) values (v, p_method, nullif(lower(trim(p_remittance_email)), ''))
  on conflict (vendor) do update set payment_method = excluded.payment_method, remittance_email = excluded.remittance_email;
  perform write_audit('finance.vendor.payment_method', 'Allowed', format('%s paid by %s', p_vendor_key, p_method));
  return a || jsonb_build_object('vendor', p_vendor_key, 'method', p_method);
end $$;

-- ---------------------------------------------------------------- 2. payments and their numbers

create sequence if not exists pay_seq start 1;

create table payments (
  id           text primary key default 'PMT-' || nextval('pay_seq'),
  invoice      text not null,
  run          text not null,
  vendor       uuid not null references records(id),
  method       text not null check (method in ('check', 'ach', 'card')),
  amount       numeric(14,2) not null,
  bank_account uuid references records(id),      -- null when the cash account it came from is in no bank account
  number       bigint not null,
  paid_on      date not null default current_date,
  entry        text,                               -- the journal entry that paid it
  status       text not null default 'Issued' check (status in ('Issued', 'Voided')),
  voided_by    uuid references people(id),
  voided_at    timestamptz,
  void_reason  text,
  void_entry   text,
  reissued_in  text,
  created_at   timestamptz not null default now()
);
select _org_table('payments');
select _legal_hold_guard_on('payments');
alter table payments drop constraint payments_pkey;
alter table payments add primary key (org_id, id);
-- A number is never used twice within a bank account. A voided payment keeps its number.
create unique index payments_number on payments (org_id, coalesce(bank_account::text, 'none'), number);
create index payments_invoice on payments (org_id, invoice);
create policy payments_staff on payments for select to authenticated using ((select finance_staff()));

-- The next number for each bank account. A district starts its check numbers where its check stock does.
create table payment_numbers (
  bank_account text not null,                      -- a bank account's id, or 'none'
  next_number  bigint not null default 1 check (next_number > 0)
);
select _org_table('payment_numbers');
alter table payment_numbers add primary key (org_id, bank_account);
create policy payment_numbers_staff on payment_numbers for select to authenticated using ((select finance_staff()));

create or replace function _next_payment_number(p_bank_account uuid) returns bigint
language plpgsql security definer set search_path = public as $$
declare k text := coalesce(p_bank_account::text, 'none'); n bigint;
begin
  insert into payment_numbers (bank_account, next_number)
    values (k, coalesce((select max(number) + 1 from payments where coalesce(bank_account::text, 'none') = k), 1))
  on conflict (org_id, bank_account) do nothing;
  update payment_numbers set next_number = next_number + 1 where bank_account = k returning next_number - 1 into n;
  return n;
end $$;
revoke all on function _next_payment_number(uuid) from public, anon, authenticated;

-- Which bank account a journal entry's cash came out of.
create or replace function _entry_bank_account(p_entry text) returns uuid
language sql stable security definer set search_path = public as $$
  select m.bank_account from journal_lines l join bank_cash_accounts m on m.account = l.account
   where l.entry = p_entry and l.credit > 0 order by l.id limit 1
$$;
revoke all on function _entry_bank_account(text) from public, anon, authenticated;

-- ---------------------------------------------------------------- 3. remittance

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'remittance_email', 'false'::jsonb, 'A district choice. No law sets it.',
       'Finance', 'Email remittance advice when a payment is released',
       'When on, each vendor with a remittance address gets an email for each payment: which invoice, how much, the payment number and how it was sent.',
       'boolean', 'cfo'
  from organizations o
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'remittance_email');

create or replace function remittance_for(p_payment text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('payment', p.id, 'number', p.number::text, 'method', p.method, 'paid_on', p.paid_on, 'amount', p.amount,
           'status', p.status, 'vendor', v.name, 'vendor_key', v.key, 'invoice', i.id, 'invoice_no', i.invoice_no,
           'invoice_date', i.invoice_date, 'district', (select name from organizations where id = current_org()))
    from payments p join invoices i on i.id = p.invoice join records v on v.id = p.vendor
   where p.id = p_payment and finance_staff()
$$;

-- ---------------------------------------------------------------- 4. release records each payment

-- As 0091 wrote it, plus one row per payment, numbered from its bank account, and the remittance email.
create or replace function finance_on_payment_released(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; i invoices; acct uuid; je text; ba uuid; m text; pid text; n bigint; to_ text; amt numeric;
begin
  select * into e from events where id = p_event;
  for i in select * from invoices where run = e.payload ->> 'run' order by id loop
    acct := coalesce(i.account, (select po.account from purchase_orders po where po.id = i.po));
    continue when acct is null;
    amt := coalesce(i.pay_amount, i.amount);
    je := _post_from_rules('finance.payment.released', p_event, i.id,
            format('%s %s paid in %s', (select name from records where id = i.vendor), i.invoice_no, e.payload ->> 'run'),
            acct, amt);
    select coalesce(vp.payment_method, 'check'), vp.remittance_email into m, to_ from vendor_profiles vp where vp.vendor = i.vendor;
    ba := case when je is null then null else _entry_bank_account(je) end;
    n := _next_payment_number(ba);
    insert into payments (invoice, run, vendor, method, amount, bank_account, number, entry)
      values (i.id, e.payload ->> 'run', i.vendor, coalesce(m, 'check'), amt, ba, n, je) returning id into pid;
    update payments set reissued_in = pid where invoice = i.id and status = 'Voided' and reissued_in is null;
    if coalesce((_setting('remittance_email') #>> '{}')::boolean, false) and to_ is not null then
      perform _queue_email('remittance', null, to_, (select name from records where id = i.vendor),
        format('Payment %s for invoice %s', n, i.invoice_no),
        format('%s has paid invoice %s dated %s: %s, by %s, payment number %s.',
               (select name from organizations where id = current_org()), i.invoice_no, to_char(i.invoice_date, 'FMMonth FMDD, YYYY'),
               to_char(amt, 'FM$999,999,999,990.00'), case coalesce(m, 'check') when 'ach' then 'ACH' else coalesce(m, 'check') end, n));
    end if;
  end loop;
end $$;

-- Payments already released before this migration get their rows and numbers, in the order they were paid.
do $$ declare o record; je record; k text; n bigint;
begin
  for o in select id from organizations loop
    perform set_config('k12.org', o.id::text, true);
    for je in select e.id as entry, e.source as invoice, e.entry_date, i.run, i.vendor, coalesce(i.pay_amount, i.amount) as amount
                from journal_entries e join invoices i on i.id = e.source and i.org_id = e.org_id
               where e.org_id = o.id and e.description like '% paid in RUN-%' and i.run is not null
                 and not exists (select 1 from payments p where p.org_id = o.id and p.entry = e.id)
               order by e.entry_date, e.posted_at, length(e.id), e.id loop
      insert into payments (org_id, invoice, run, vendor, method, amount, bank_account, number, paid_on, entry)
      values (o.id, je.invoice, je.run, je.vendor,
              coalesce((select payment_method from vendor_profiles where org_id = o.id and vendor = je.vendor), 'check'),
              je.amount, _entry_bank_account(je.entry), _next_payment_number(_entry_bank_account(je.entry)), je.entry_date, je.entry);
    end loop;
  end loop;
  perform set_config('k12.org', '', true);
end $$;

-- ---------------------------------------------------------------- 5. voiding and reissuing

create or replace function void_payment(p_payment text, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; p payments; i invoices; r payment_runs; e journal_entries; when_ date; je text; signed text; po purchase_orders; open_ numeric;
begin
  select * into p from payments where id = p_payment for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no payment %s.', p_payment)); end if;
  select * into r from payment_runs where id = p.run;
  a := authorize('finance.payment.void', dept_for('accounts_payable'), p.amount, array_remove(array[r.released_by], null));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p.status = 'Voided' then return jsonb_build_object('allowed', false, 'reason', format('%s is already voided.', p_payment)); end if;
  if coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say why the payment is being voided. It stays on the record and on the reversing entry.');
  end if;

  -- Cleared on a reconciliation someone signed: voiding would make that reconciliation stop agreeing with the books.
  select b.statement into signed from bank_lines b join reconciliations rc on rc.statement = b.statement
   where b.matched_entry = p.entry limit 1;
  if signed is not null then
    return refuse('finance.payment.void', format('%s cleared the bank on statement %s, and that reconciliation is signed. Voiding it would make the signed reconciliation stop agreeing with the books. Record a correcting entry on the Journal screen instead, with the reason.', p_payment, signed), p_payment);
  end if;

  -- Cleared on a statement nobody has signed yet: take the match off, so the line asks a person again.
  update bank_lines set matched_entry = null, match_kind = null, matched_by = null, matched_at = null,
         note = format('Was matched to %s, which was voided: %s', p_payment, trim(p_reason))
   where matched_entry = p.entry;

  -- The reversal goes in today if this month is open, otherwise the first open month after today.
  if p.entry is not null then
    select * into e from journal_entries where id = p.entry;
    when_ := case when period_is_closed(current_date) then first_open_month(current_date) else current_date end;
    if when_ is null then
      return refuse('finance.payment.void', 'Every month up to now is closed, so the reversal has nowhere to go. Reopen this month first.', p_payment);
    end if;
    insert into journal_entries (entry_date, period, source, description, reverses, created_by)
      values (when_, date_trunc('month', when_)::date, p.id, format('Void of %s (%s): %s', p.id, e.description, trim(p_reason)), e.id, null)
      returning id into je;
    insert into journal_lines (entry, account, fund, debit, credit, memo)
      select je, l.account, l.fund, l.credit, l.debit, format('Void of %s', p.id) from journal_lines l where l.entry = e.id;
    update journal_entries set status = 'Posted', posted_by = current_person_id(), posted_at = now() where id = je;
    update journal_entries set status = 'Reversed', reversed_by = je where id = e.id;
  end if;

  select * into i from invoices where id = p.invoice for update;
  update invoices set status = 'Ready to pay', run = null where id = i.id;
  insert into ledger (account, fiscal_year, kind, amount, source)
    values (coalesce(i.account, (select account from purchase_orders where id = i.po)), fiscal_year(coalesce(when_, current_date)), 'expense', -p.amount, p.id);
  if i.po is not null then
    select * into po from purchase_orders where id = i.po for update;
    if po.status = 'Closed' then
      select coalesce(sum(case kind when 'encumbrance' then amount when 'liquidation' then -amount end), 0) into open_ from ledger where source = po.id;
      update purchase_orders set status = 'Received' where id = po.id;
      insert into ledger (account, fiscal_year, kind, amount, source)
        values (po.account, fiscal_year(coalesce(when_, current_date)), 'encumbrance', least(p.amount, greatest(po.amount - open_, 0)), po.id);
    end if;
  end if;

  update payments set status = 'Voided', voided_by = current_person_id(), voided_at = now(), void_reason = trim(p_reason), void_entry = je
   where id = p.id;
  perform write_audit('finance.payment.void', 'Allowed', format('%s (number %s, %s) voided: %s', p.id, p.number, to_char(p.amount, 'FM$999,999,999,990.00'), trim(p_reason)));
  perform _publish('finance.payment.voided', jsonb_build_object('payment', p.id, 'invoice', p.invoice, 'number', p.number,
                   'amount', p.amount, 'reason', trim(p_reason), 'entry', je), null);
  return a || jsonb_build_object('payment', p.id, 'status', 'Voided', 'entry', je, 'invoice', p.invoice);
end $$;

-- A voided payment's invoice is ready to pay again, so the next run picks it up on its own. If a run is being
-- built right now, it goes into that one.
create or replace function reissue_payment(p_payment text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; p payments; rid text;
begin
  a := authorize('finance.payment_run.create', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into p from payments where id = p_payment;
  if not found or p.status <> 'Voided' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not a voided payment.', p_payment));
  end if;
  if not exists (select 1 from invoices where id = p.invoice and status = 'Ready to pay') then
    return jsonb_build_object('allowed', false, 'reason', format('Invoice %s is not waiting to be paid.', p.invoice));
  end if;
  select id into rid from payment_runs where status = 'Draft' order by run_date desc, id desc limit 1;
  if rid is not null then
    update invoices set status = 'In payment run', run = rid where id = p.invoice;
    update payment_runs set total = coalesce((select sum(coalesce(pay_amount, amount)) from invoices where run = rid), 0) where id = rid;
  end if;
  perform write_audit('finance.payment.reissue', 'Allowed', format('%s: invoice %s %s', p.id, p.invoice,
                      case when rid is null then 'waits for the next run' else 'added to ' || rid end));
  return a || jsonb_build_object('payment', p.id, 'invoice', p.invoice, 'run', rid);
end $$;

select _hand_functions_to_app();
