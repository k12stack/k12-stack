-- BF-21 Receipts and deposits: money coming in (Business and Finance work order, rev. 2). MONEY.
--
-- The ledger has had money going out since BF-02 and nothing coming in, so cash reads negative in the demo and
-- half of BF-06's reconciliation screen -- deposits in transit, and every positive bank line -- can never
-- exercise. This is the other side.
--
-- THE SHAPE, and why it is two tables rather than one. A receipt is one payment arriving: a parent pays a lunch
-- balance, a booster club hands over gate money, a vendor refunds an overcharge. A deposit is a trip to the bank
-- carrying many receipts, and the bank shows it as ONE credit. If receipts posted to the ledger one by one,
-- nothing in the books would ever equal the bank line, and every reconciliation would be a manual pile. So the
-- deposit is the posting unit and the receipt is what it is made of. That is also how a business office already
-- works on paper, which matters more.
--
-- WHAT A RECEIPT MAY BE FOR. Incoming money is not always revenue. BF-01 already classifies every object code,
-- so this names what the account is instead of forcing 5xxx:
--   5xxx revenue, 7xxx other resources   the ordinary cases
--   6xxx expenditure                     a refund of something already spent -- it reduces the expenditure, and
--                                        the screen says so rather than calling it revenue
--   2xxx liability                       money held for someone else (activity funds, deposits held)
--   1xxx asset                           collecting a receivable -- except cash itself, refused below
--   4xxx clearing                        money not yet sorted
-- Refused: a cash control account (cash to cash is not a receipt) and 3xxx fund balance (that is a closing
-- entry, BF-20's job, and a receipt must never reach fund balance directly). Everything else is allowed and
-- named, which is BF-01's posture: classify and explain, refuse only what is actually wrong.
--
-- A CLOSED MONTH IS REFUSED HERE, NOT REDATED, and this is the inverse of BF-03 on purpose. BF-03 redates an
-- automatic posting because an approved invoice or a released payment has already happened with nobody at a
-- screen: refusing would leave the money moved and nothing in the ledger. Recording a deposit is different --
-- a person is standing there and can be told. If a deposit belongs in a month that is closed, then that month's
-- trial balance is wrong and closing it was premature; the honest answer is "reopen it", not a December entry
-- for November cash. Redating would also break reconciliation, because BF-06 matches on the entry date against
-- the bank's posting date, and the bank is not going to move its date.
--
-- WHOEVER BANKS THE MONEY DOES NOT RECONCILE IT. BF-06 already refuses the person who released the payments a
-- statement covers. Collecting cash and then reconciling the account it went into is the same control failure
-- wearing the other hand, and the better known one, so sign_reconciliation() now refuses that person too, under
-- the same bank_rec_small_office escape and recorded the same way.
--
-- RETENTION. The receipt journal this creates is GR1025-30c, "Receipt, disbursement, general, or subsidiary
-- journals", FE + 5 years, VERIFIED (13 TAC §7.126; TSLAC GR schedule, Revised Fifth Edition, read 2026-11-29).
-- Journal vouchers and entry documentation are GR1025-30d, FE + 5 years. The retention of the individual
-- cash-receipt document and the deposit slip is **UNVERIFIED -- LEGAL REVIEW REQUIRED**: the TSLAC series text
-- in the knowledge base is truncated at source ("Bank statements, credit card statements, canceled check…" for
-- GR1025-28 BANKING RECORDS), so neither can be read as covering a deposit slip. Like BF-02's journal tables,
-- these get the legal-hold guard now and wait for the verified series before classify_record().
--
-- WHEN MONEY MUST BE BANKED is a district setting with no state rule claimed. 0093 read Tex. Educ. Code ch. 45,
-- subch. G (§§ 45.201-45.209) for BF-05: it governs choosing a depository, the contract term and the bond, and
-- says nothing about how soon collected money must be deposited. Nothing else has been verified, so
-- deposit_within_days is district procedure and its basis says exactly that.

-- ---------------------------------------------------------------- 1. the one district choice

insert into settings (key, value, basis, category, label, description, value_type, owner, org_id)
select * from (values
  ('deposit_within_days', '3'::jsonb,
   'District procedure. No state rule has been verified: Tex. Educ. Code ch. 45, subch. G governs the depository contract and bond, not how soon money must be banked. UNVERIFIED -- LEGAL REVIEW REQUIRED if a district wants this enforced as law rather than as its own rule.',
   'Finance', 'Days money collected may be held before it is banked',
   'How long after a receipt is written the money should reach the bank. Undeposited receipts past this are listed as waiting, which is a cash-handling risk worth seeing. It is not refused, because the money is already in a drawer and hiding it would be worse.',
   'number')
) v(key, value, basis, category, label, description, value_type)
cross join (select 'board' as owner) t
cross join (select id as org_id from organizations) o
where not exists (select 1 from settings x where x.org_id = o.org_id and x.key = v.key);

-- ---------------------------------------------------------------- 2. the two tables

create sequence if not exists rcpt_seq start 1;
create sequence if not exists dep_seq start 1;

create table deposits (
  id            text primary key default 'DEP-' || lpad(nextval('dep_seq')::text, 4, '0'),
  bank_account  uuid not null references records(id),
  deposit_date  date not null,
  slip_reference text,                       -- the deposit slip number; BF-06 matches it against the bank line's reference
  status        text not null default 'Draft' check (status in ('Draft', 'Recorded')),
  entry         text references journal_entries(id),
  note          text,
  opened_by     uuid references people(id),
  recorded_by   uuid references people(id),
  recorded_at   timestamptz,
  created_at    timestamptz not null default now()
);
select _org_table('deposits');
select _legal_hold_guard_on('deposits');
create policy deposits_staff on deposits for select to authenticated using ((select finance_staff()));
grant select on deposits to authenticated;
create index deposits_bank_account on deposits (bank_account, deposit_date);

create table receipts (
  id            text primary key default 'RC-' || lpad(nextval('rcpt_seq')::text, 5, '0'),
  received_on   date not null,
  payer         text not null,
  method        text not null check (method in ('Cash', 'Check', 'Money order', 'ACH', 'Wire', 'Card', 'Other')),
  reference     text,                        -- check number, confirmation number, terminal batch
  amount        numeric(14,2) not null check (amount > 0),
  account       uuid not null references records(id),   -- what the money is FOR
  description   text not null,
  campus        uuid references records(id),            -- a location record, for money collected at a campus
  deposit       text references deposits(id),
  received_by   uuid references people(id),
  voided_at     timestamptz,
  void_reason   text,
  created_at    timestamptz not null default now()
);
select _org_table('receipts');
select _legal_hold_guard_on('receipts');
create policy receipts_staff on receipts for select to authenticated using ((select finance_staff()));
grant select on receipts to authenticated;
create index receipts_deposit on receipts (deposit);
create index receipts_open on receipts (received_on) where deposit is null and voided_at is null;

-- A receipt in a recorded deposit is settled: it has posted to the ledger, and the ledger does not change.
-- Same rule as a posted journal entry (0091), enforced at the table so no path gets around it.
create or replace function _receipt_settled_guard() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if not exists (select 1 from organizations where id = coalesce(new.org_id, old.org_id)) then
    return coalesce(new, old);
  end if;
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return coalesce(new, old); end if;
  if old.deposit is not null and exists (select 1 from deposits d where d.id = old.deposit and d.status = 'Recorded') then
    raise exception 'Receipt % is in deposit %, which has been recorded and posted. Correct it with a reversing entry, not by changing the receipt.',
      old.id, old.deposit using errcode = 'insufficient_privilege';
  end if;
  return coalesce(new, old);
end $$;

create trigger receipts_settled before update or delete on receipts
  for each row execute function _receipt_settled_guard();

-- ---------------------------------------------------------------- 3. what a receipt may be coded to

-- One place that decides, and names what it decided, so the screen and the server say the same thing. Returns
-- allowed plus the sentence a person reads. BF-01's fasrg_class() does the classifying; this only says what
-- each class means for money arriving.
create or replace function receipt_account_check(p_account uuid) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare r records; cls text; obj text;
begin
  select * into r from records where id = p_account and kind = 'account_code';
  if not found then
    return jsonb_build_object('allowed', false, 'reason', 'That is not an account code.');
  end if;
  obj := r.data -> 'fasrg' ->> 'object';
  cls := fasrg_class(r.data -> 'fasrg');
  if obj = control_object('cash') then
    return jsonb_build_object('allowed', false, 'class', cls, 'reason',
      format('%s is a cash account. A receipt already debits cash, so coding it to cash as well records nothing. Code it to what the money was for.', fasrg_code(r.data -> 'fasrg')));
  end if;
  if cls = 'fund_balance' then
    return jsonb_build_object('allowed', false, 'class', cls, 'reason',
      format('%s is a fund balance account. Fund balance is reached by closing the year (BF-20), never by a receipt.', fasrg_code(r.data -> 'fasrg')));
  end if;
  if cls = 'other_use' then
    return jsonb_build_object('allowed', false, 'class', cls, 'reason',
      format('%s records money leaving the district, so money arriving cannot be coded to it.', fasrg_code(r.data -> 'fasrg')));
  end if;
  return jsonb_build_object('allowed', true, 'class', cls, 'note',
    case cls
      when 'revenue'      then 'Revenue of the district.'
      when 'other_source' then 'An other resource rather than ordinary revenue (FASRG object class 7xxx).'
      when 'expenditure'  then 'This reduces an expenditure rather than recording revenue. Use it for a refund of something the district already paid for.'
      when 'liability'    then 'This is money the district holds for someone else, not its own revenue.'
      when 'asset'        then 'This collects an amount already owed to the district rather than recording new revenue.'
      when 'clearing'     then 'A clearing account: the money is parked here until it is sorted, and it should not stay.'
      else 'Coded to an account whose class could not be read. Pause and confirm.' end);
end $$;

-- ---------------------------------------------------------------- 4. writing a receipt

create or replace function save_receipt(p_received_on date, p_payer text, p_method text, p_amount numeric,
  p_account_code text, p_description text, p_reference text default null, p_campus_key text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; acct uuid; chk jsonb; loc uuid; rid text;
begin
  a := authorize('finance.receipt.save', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;

  if coalesce(trim(p_payer), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say who the money came from.');
  end if;
  if coalesce(trim(p_description), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say what the money was for.');
  end if;
  if p_amount is null or p_amount <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'A receipt is for an amount above zero. A refund going out is a payment, not a receipt.');
  end if;
  if p_received_on is null or p_received_on > current_date then
    return jsonb_build_object('allowed', false, 'reason', 'A receipt cannot be dated in the future.');
  end if;

  select r.id into acct from records r where r.kind = 'account_code' and r.key = p_account_code;
  if acct is null then
    return jsonb_build_object('allowed', false, 'reason',
      format('There is no account code %s. Open it on Chart of accounts first.', p_account_code));
  end if;
  chk := receipt_account_check(acct);
  if not (chk ->> 'allowed')::boolean then
    return refuse('finance.receipt.save', chk ->> 'reason', p_account_code);
  end if;

  if p_campus_key is not null then
    select id into loc from records where kind = 'location' and key = p_campus_key;
    if loc is null then
      return jsonb_build_object('allowed', false, 'reason', format('There is no location %s.', p_campus_key));
    end if;
  end if;

  insert into receipts (received_on, payer, method, reference, amount, account, description, campus, received_by)
    values (p_received_on, trim(p_payer), p_method, nullif(trim(p_reference), ''), p_amount, acct,
            trim(p_description), loc, current_person_id())
    returning id into rid;

  perform write_audit('finance.receipt.save', 'Allowed',
    format('%s: %s from %s, %s', rid, to_char(p_amount, 'FM999,999,990.00'), trim(p_payer), p_account_code));
  return a || jsonb_build_object('id', rid, 'class', chk ->> 'class', 'note', chk ->> 'note');
end $$;

-- A receipt that has not been banked yet can be voided with a reason; one that has is settled and is corrected
-- with a reversing entry instead. The row stays either way -- a voided receipt number is evidence that a number
-- was issued and cancelled, which is the point of a numbered receipt book.
create or replace function void_receipt(p_receipt text, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r receipts;
begin
  a := authorize('finance.receipt.void', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from receipts where id = p_receipt;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no receipt %s.', p_receipt)); end if;
  if r.voided_at is not null then return jsonb_build_object('allowed', false, 'reason', format('%s was already voided.', p_receipt)); end if;
  if coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say why the receipt is being voided.');
  end if;
  if r.deposit is not null and exists (select 1 from deposits d where d.id = r.deposit and d.status = 'Recorded') then
    return refuse('finance.receipt.void',
      format('%s is in deposit %s, which has been banked and posted. Reverse the entry instead.', p_receipt, r.deposit), p_receipt);
  end if;
  update receipts set voided_at = now(), void_reason = trim(p_reason), deposit = null where id = p_receipt;
  perform write_audit('finance.receipt.void', 'Allowed', format('%s voided: %s', p_receipt, trim(p_reason)));
  return a || jsonb_build_object('id', p_receipt);
end $$;

-- ---------------------------------------------------------------- 5. the trip to the bank

create or replace function open_deposit(p_bank_account text, p_deposit_date date, p_slip_reference text default null,
  p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; acct uuid; did text;
begin
  a := authorize('finance.deposit.open', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  acct := record_maybe('bank_account', p_bank_account);
  if acct is null then
    return jsonb_build_object('allowed', false, 'reason',
      format('There is no bank account %s. Record it on Bank accounts first.', p_bank_account));
  end if;
  if not exists (select 1 from bank_cash_accounts b where b.bank_account = acct) then
    return jsonb_build_object('allowed', false, 'reason',
      format('%s holds no fund cash accounts yet, so a deposit into it could not post. Link its cash accounts on Bank accounts first.', p_bank_account));
  end if;
  if p_deposit_date is null then
    return jsonb_build_object('allowed', false, 'reason', 'Say the date the money goes to the bank.');
  end if;
  insert into deposits (bank_account, deposit_date, slip_reference, note, opened_by)
    values (acct, p_deposit_date, nullif(trim(p_slip_reference), ''), nullif(trim(p_note), ''), current_person_id())
    returning id into did;
  perform write_audit('finance.deposit.open', 'Allowed', format('%s opened for %s on %s', did, p_bank_account, p_deposit_date));
  return a || jsonb_build_object('id', did);
end $$;

create or replace function add_to_deposit(p_receipt text, p_deposit text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r receipts; d deposits;
begin
  a := authorize('finance.deposit.open', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from receipts where id = p_receipt;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no receipt %s.', p_receipt)); end if;
  select * into d from deposits where id = p_deposit;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no deposit %s.', p_deposit)); end if;
  if d.status <> 'Draft' then
    return jsonb_build_object('allowed', false, 'reason', format('%s has already been banked. Open a new deposit.', p_deposit));
  end if;
  if r.voided_at is not null then
    return jsonb_build_object('allowed', false, 'reason', format('%s was voided and cannot be banked.', p_receipt));
  end if;
  if r.deposit is not null and r.deposit <> p_deposit then
    return jsonb_build_object('allowed', false, 'reason', format('%s is already in deposit %s.', p_receipt, r.deposit));
  end if;
  update receipts set deposit = p_deposit where id = p_receipt;
  return a || jsonb_build_object('id', p_receipt, 'deposit', p_deposit);
end $$;

create or replace function remove_from_deposit(p_receipt text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r receipts;
begin
  a := authorize('finance.deposit.open', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from receipts where id = p_receipt;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no receipt %s.', p_receipt)); end if;
  if r.deposit is null then return a || jsonb_build_object('id', p_receipt); end if;
  if exists (select 1 from deposits d where d.id = r.deposit and d.status = 'Recorded') then
    return jsonb_build_object('allowed', false, 'reason',
      format('%s is in deposit %s, which has been banked and posted.', p_receipt, r.deposit));
  end if;
  update receipts set deposit = null where id = p_receipt;
  return a || jsonb_build_object('id', p_receipt);
end $$;

-- A fund's cash account if it already exists, WITHOUT opening one. control_account() opens a missing account,
-- which is right when something is posting and wrong when a screen is only looking: reading a deposit must not
-- create accounts as a side effect.
create or replace function _cash_account_maybe(p_fund text) returns uuid
language sql stable security definer set search_path = public, pg_temp as $$
  select r.id from records r
   where r.kind = 'account_code' and r.data -> 'fasrg' ->> 'fund' = p_fund
     and r.data -> 'fasrg' ->> 'object' = control_object('cash')
   order by r.created_at limit 1
$$;

-- What the deposit screen reads, and what record_deposit checks before it lets anything post.
create or replace function deposit_state(p_deposit text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare d deposits;
begin
  select * into d from deposits where id = p_deposit;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no deposit %s.', p_deposit)); end if;
  return jsonb_build_object(
    'allowed', true, 'id', d.id, 'status', d.status, 'deposit_date', d.deposit_date,
    'bank_account', (select name from records where id = d.bank_account),
    'bank_account_key', (select key from records where id = d.bank_account),
    'slip_reference', d.slip_reference, 'entry', d.entry, 'note', d.note,
    'recorded_by', (select full_name from people where id = d.recorded_by),
    'total', coalesce((select sum(amount) from receipts where deposit = d.id and voided_at is null), 0),
    'count', (select count(*) from receipts where deposit = d.id and voided_at is null),
    'period_closed', period_is_closed(d.deposit_date),
    'period_reason', period_closed_reason(d.deposit_date),
    -- Cash the deposit would post into a fund whose cash account this bank account does not hold: the money
    -- would land in the ledger somewhere the bank cannot see, so it could never be reconciled.
    'funds_not_in_this_bank_account', coalesce((select jsonb_agg(distinct f) from (
        select r.data -> 'fasrg' ->> 'fund' as f from receipts rc
          join records r on r.id = rc.account
         where rc.deposit = d.id and rc.voided_at is null
           and not exists (select 1 from bank_cash_accounts b
                            where b.bank_account = d.bank_account
                              and b.account = _cash_account_maybe(r.data -> 'fasrg' ->> 'fund'))) x), '[]'),
    'receipts', coalesce((select jsonb_agg(jsonb_build_object(
        'id', rc.id, 'received_on', rc.received_on, 'payer', rc.payer, 'method', rc.method,
        'reference', rc.reference, 'amount', rc.amount, 'description', rc.description,
        'account', (select key from records where id = rc.account),
        'account_name', (select name from records where id = rc.account),
        'fund', (select r2.data -> 'fasrg' ->> 'fund' from records r2 where r2.id = rc.account),
        'class', (select fasrg_class(r2.data -> 'fasrg') from records r2 where r2.id = rc.account),
        'campus', (select key from records where id = rc.campus))
        order by rc.received_on, rc.id)
      from receipts rc where rc.deposit = d.id and rc.voided_at is null), '[]'));
end $$;

-- ---------------------------------------------------------------- 6. who may do what

insert into authority_rules (action, role_min, note, org_id)
select * from (values
  ('finance.receipt.save',   'Clerk',      'Accounts Payable: write a receipt for money received. A clerk enters records (authority model).'),
  ('finance.receipt.void',   'Specialist', 'Accounts Payable: void a receipt that has not been banked, with a reason. A specialist corrects anyone''s entries.'),
  ('finance.deposit.open',   'Clerk',      'Accounts Payable: open a deposit and put receipts in it.'),
  ('finance.deposit.record', 'Manager',    'Accounts Payable: record that the money reached the bank, which posts it to the ledger. Not whoever reconciles the account afterwards.')
) v(action, role_min, note)
cross join (select id as org_id from organizations) o
where not exists (select 1 from authority_rules r where r.org_id = o.org_id and r.action = v.action);

-- ---------------------------------------------------------------- 7. posting, as data

-- Same vocabulary BF-02 established, read the other way round: cash arrives, and the account the receipt is
-- coded to is credited. One rule row per line, so turning receipt posting off stays a data change.
insert into posting_rules (event, line_no, side, account_rule, memo, active, note, org_id)
select * from (values
  ('finance.deposit.recorded', 1, 'debit',  'control:cash', 'Deposit banked', true,
   'Money reaching the bank is cash arriving in that fund.'),
  ('finance.deposit.recorded', 2, 'credit', 'source',       'Deposit banked', true,
   'The other side of the deposit: the account each receipt in it was coded to.')
) v(event, line_no, side, account_rule, memo, active, note)
cross join (select id as org_id from organizations) o
where not exists (select 1 from posting_rules p where p.org_id = o.org_id and p.event = v.event and p.line_no = v.line_no);

-- One journal entry for the whole deposit, because the bank shows one credit. Two lines per receipt, applied
-- from the rule rows above, so every fund in the entry balances on its own (0091's rule) even when a single
-- deposit carries general fund and food service money.
--
-- _post_from_rules() cannot do this: it takes one source account and one amount. The rule rows are read here
-- rather than reimplemented, so a district that deactivates the deposit rules stops this posting too.
create or replace function _post_deposit_from_rules(p_deposit text, p_trace bigint) returns text
language plpgsql security definer set search_path = public as $$
declare d deposits; rcp record; r posting_rules; je text; acct uuid; bad text; n int := 0;
begin
  select * into d from deposits where id = p_deposit;
  if not found then return null; end if;
  if not exists (select 1 from posting_rules where event = 'finance.deposit.recorded' and active) then
    perform write_audit('finance.journal.auto', 'Denied',
      format('finance.deposit.recorded: no active posting rule, %s was not posted', p_deposit));
    return null;
  end if;

  insert into journal_entries (entry_date, period, source, description, created_by, trace)
    values (d.deposit_date, date_trunc('month', d.deposit_date)::date, d.id,
            format('Deposit %s to %s%s', d.id, (select name from records where id = d.bank_account),
                   case when d.slip_reference is null then '' else ', slip ' || d.slip_reference end),
            null, p_trace)
    returning id into je;

  for rcp in select x.id, x.amount, x.account, x.payer,
                    (select r2.data -> 'fasrg' ->> 'fund' from records r2 where r2.id = x.account) as fund
               from receipts x where x.deposit = d.id and x.voided_at is null
              order by x.received_on, x.id loop
    continue when rcp.fund is null;
    for r in select * from posting_rules where event = 'finance.deposit.recorded' and active order by line_no loop
      acct := case r.account_rule
                when 'source' then rcp.account
                when 'control:cash' then control_account('cash', rcp.fund)
                when 'control:ap' then control_account('ap', rcp.fund)
                when 'control:accrual' then control_account('accrual', rcp.fund) end;
      insert into journal_lines (entry, account, fund, debit, credit, memo)
        values (je, acct, rcp.fund,
                case r.side when 'debit' then rcp.amount else 0 end,
                case r.side when 'credit' then rcp.amount else 0 end,
                format('%s %s from %s', r.memo, rcp.id, rcp.payer));
      n := n + 1;
    end loop;
  end loop;

  if n = 0 then
    delete from journal_entries where id = je;
    perform write_audit('finance.journal.auto', 'Denied',
      format('finance.deposit.recorded: %s had nothing to post', p_deposit));
    return null;
  end if;

  bad := journal_unbalanced(je);
  if bad is not null then
    perform write_audit('finance.journal.auto', 'Denied', format('finance.deposit.recorded left %s unbalanced: %s', je, bad));
    return je;
  end if;
  update journal_entries set status = 'Posted', posted_at = now() where id = je;
  perform write_audit('finance.journal.auto', 'Allowed', format('finance.deposit.recorded posted %s from %s', je, p_deposit));
  return je;
end $$;

create or replace function finance_on_deposit_recorded(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; je text;
begin
  select * into e from events where id = p_event;
  if not found then return; end if;
  je := _post_deposit_from_rules(e.payload ->> 'deposit', p_event);
  if je is not null then
    update deposits set entry = je where id = e.payload ->> 'deposit';
  end if;
end $$;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('finance', 'finance.deposit.recorded', 'Post the deposit to the general ledger: cash in, the coded accounts credited', 'finance_on_deposit_recorded')
on conflict do nothing;
update subscriptions set handler = 'finance_on_deposit_recorded'
 where stack = 'finance' and pattern = 'finance.deposit.recorded';

-- ---------------------------------------------------------------- 8. the official action

create or replace function record_deposit(p_deposit text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; d deposits; st jsonb; ev bigint;
begin
  select * into d from deposits where id = p_deposit;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no deposit %s.', p_deposit)); end if;
  a := authorize('finance.deposit.record', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if d.status = 'Recorded' then
    return jsonb_build_object('allowed', false, 'reason',
      format('%s was banked on %s and posted as %s.', p_deposit, to_char(d.deposit_date, 'FMMonth FMDD, YYYY'), coalesce(d.entry, 'a draft entry')));
  end if;

  st := deposit_state(p_deposit);
  if (st ->> 'count')::int = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'The deposit has no receipts in it.');
  end if;
  -- BF-03, the person rule. A person is standing here and can be told, so this is refused rather than redated:
  -- see the note at the top of this migration for why the automatic-posting answer is the other way round.
  if period_is_closed(d.deposit_date) then
    return refuse('finance.deposit.record',
      format('Reopen the month first. %s', period_closed_reason(d.deposit_date)), p_deposit);
  end if;
  -- Cash that would land in a fund this bank account does not hold could never be reconciled against it.
  if jsonb_array_length(st -> 'funds_not_in_this_bank_account') > 0 then
    return refuse('finance.deposit.record',
      format('%s does not hold the cash account for fund %s, so this money could not be reconciled against it. Link it on Bank accounts, or bank it somewhere else.',
             st ->> 'bank_account_key',
             (select string_agg(value #>> '{}', ', ') from jsonb_array_elements(st -> 'funds_not_in_this_bank_account'))),
      p_deposit);
  end if;

  update deposits set status = 'Recorded', recorded_by = current_person_id(), recorded_at = now() where id = p_deposit;
  perform write_audit('finance.deposit.record', 'Allowed',
    format('%s: %s receipts, %s to %s', p_deposit, st ->> 'count',
           to_char((st ->> 'total')::numeric, 'FM999,999,990.00'), st ->> 'bank_account_key'));
  ev := _publish('finance.deposit.recorded',
          jsonb_build_object('deposit', p_deposit, 'bank_account', st ->> 'bank_account_key',
                             'total', (st ->> 'total')::numeric, 'receipts', (st ->> 'count')::int), null);
  return a || jsonb_build_object('id', p_deposit, 'total', (st ->> 'total')::numeric,
                                 'entry', (select entry from deposits where id = p_deposit));
end $$;

-- ---------------------------------------------------------------- 9. the control report

-- Money collected that is not at the bank yet, oldest first, with how long it has been held against the
-- district's own rule. Cash sitting in a drawer is the risk this screen exists to make visible.
create or replace function undeposited_receipts() returns table (
  id text, received_on date, days_held int, past_district_rule boolean, payer text, method text,
  amount numeric, account text, fund text, description text, deposit text, deposit_status text)
language sql stable security definer set search_path = public, pg_temp as $$
  select rc.id, rc.received_on, (current_date - rc.received_on)::int as days_held,
         (current_date - rc.received_on) > coalesce(setting_num('deposit_within_days'), 3) as past_district_rule,
         rc.payer, rc.method, rc.amount,
         (select key from records where id = rc.account) as account,
         (select r2.data -> 'fasrg' ->> 'fund' from records r2 where r2.id = rc.account) as fund,
         rc.description, rc.deposit, (select d.status from deposits d where d.id = rc.deposit) as deposit_status
    from receipts rc
   where rc.voided_at is null
     and (rc.deposit is null or exists (select 1 from deposits d where d.id = rc.deposit and d.status = 'Draft'))
   order by rc.received_on, rc.id
$$;

-- ---------------------------------------------------------------- 10. whoever banked it does not reconcile it

-- bank_cash_movements already names whoever released a payment. This names whoever recorded a deposit, read the
-- same way: from the event that caused the entry.
create or replace view bank_cash_movements with (security_invoker = true) as
select m.bank_account,
       e.id as entry, e.entry_date, e.description, e.source, e.status,
       sum(l.debit) - sum(l.credit) as amount,        -- + into the account, - out of it: same sign as a bank line
       (select bl.id from bank_lines bl where bl.matched_entry = e.id limit 1) as matched_line,
       (select pr.released_by from events ev
          join payment_runs pr on pr.id = ev.payload ->> 'run'
         where ev.id = e.trace) as released_by,
       (select dp.recorded_by from events ev
          join deposits dp on dp.id = ev.payload ->> 'deposit'
         where ev.id = e.trace) as deposited_by
  from journal_lines l
  join journal_entries e on e.id = l.entry
  join bank_cash_accounts m on m.account = l.account
 where e.status = 'Posted'
 group by m.bank_account, e.id, e.entry_date, e.description, e.source, e.status, e.trace;

alter table reconciliations add column if not exists deposited_by uuid[];

-- Anything that is not a JSON array reads as an empty one. jsonb_array_elements_text raises "cannot extract
-- elements from a scalar" on JSON null, and JSON null is what jsonb_build_object writes for a SQL NULL array.
create or replace function _json_array(p jsonb) returns jsonb
language sql immutable set search_path = public, pg_temp as $$
  select case when jsonb_typeof(p) = 'array' then p else '[]'::jsonb end
$$;

create or replace function reconciliation_state(p_statement text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare s bank_statements; oc numeric; dt numeric; book numeric; adj numeric; rel uuid[]; dep uuid[];
begin
  select * into s from bank_statements where id = p_statement;
  if not found then return jsonb_build_object('error', format('There is no statement %s.', p_statement)); end if;

  select coalesce(sum(amount), 0) into oc from outstanding_checks(s.bank_account, s.statement_date);
  select coalesce(sum(amount), 0) into dt from deposits_in_transit(s.bank_account, s.statement_date);
  select coalesce(sum(c.balance), 0) into book from cash_by_fund c
    join bank_cash_accounts m on m.account = c.account where m.bank_account = s.bank_account;

  -- The bank's closing balance, brought to what the books should say: add back what the bank has not paid out
  -- yet (outstanding checks are negative, so adding them subtracts), and add what it has not received yet.
  adj := s.closing_balance + oc + dt;

  select array_agg(distinct c.released_by) into rel from bank_cash_movements c
    join bank_lines bl on bl.matched_entry = c.entry
   where bl.statement = p_statement and c.released_by is not null;
  select array_agg(distinct c.deposited_by) into dep from bank_cash_movements c
    join bank_lines bl on bl.matched_entry = c.entry
   where bl.statement = p_statement and c.deposited_by is not null;

  return jsonb_build_object(
    'statement', s.id, 'bank_account', s.bank_account, 'statement_date', s.statement_date,
    'statement_balance', s.closing_balance,
    'outstanding_checks', oc, 'outstanding_check_count', (select count(*) from outstanding_checks(s.bank_account, s.statement_date)),
    'deposits_in_transit', dt, 'deposits_in_transit_count', (select count(*) from deposits_in_transit(s.bank_account, s.statement_date)),
    'adjusted_balance', adj, 'book_balance', book, 'difference', adj - book,
    'lines', (select count(*) from bank_lines where statement = p_statement),
    'matched', (select count(*) from bank_lines where statement = p_statement and matched_entry is not null),
    'unmatched', (select count(*) from bank_lines where statement = p_statement and matched_entry is null),
    -- to_jsonb of an empty array, not the bare variable: array_agg over no rows is SQL NULL, and
    -- jsonb_build_object turns that into JSON null, which jsonb_array_elements_text cannot read. That is why
    -- a statement with no payments on it could never be signed before this (see 0094).
    'released_by', to_jsonb(coalesce(rel, '{}'::uuid[])), 'deposited_by', to_jsonb(coalesce(dep, '{}'::uuid[])),
    'signed', exists (select 1 from reconciliations where statement = p_statement),
    'small_office', coalesce((select (value #>> '{}')::boolean from settings
                               where key = 'bank_rec_small_office'
                               order by (org_id is distinct from current_org()) limit 1), false));
end $$;

-- Unchanged except for the second half of the separation rule: whoever banked the money on this statement
-- cannot sign it either. Collecting cash and then reconciling the account it went into is the same control
-- failure as reconciling your own disbursements, and the better known one.
create or replace function sign_reconciliation(p_statement text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; st jsonb; me uuid := current_person_id(); rel uuid[]; dep uuid[]; small boolean; own boolean;
begin
  st := reconciliation_state(p_statement);
  if st ? 'error' then return jsonb_build_object('allowed', false, 'reason', st ->> 'error'); end if;
  if (st ->> 'signed')::boolean then
    return jsonb_build_object('allowed', false, 'reason', format('%s has already been reconciled and signed.', p_statement));
  end if;

  a := authorize('finance.bank.reconcile', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;

  if (st ->> 'unmatched')::int > 0 then
    return refuse('finance.bank.reconcile',
      format('%s statement %s not matched to anything yet. Every line has to be accounted for before the reconciliation can be signed.',
             st ->> 'unmatched', case when (st ->> 'unmatched')::int = 1 then 'line is' else 'lines are' end),
      p_statement);
  end if;

  if (st ->> 'difference')::numeric <> 0 then
    return refuse('finance.bank.reconcile',
      format('The bank and the books differ by %s. A reconciliation cannot be signed while they disagree: the adjusted bank balance is %s and the books say %s.',
             to_char(abs((st ->> 'difference')::numeric), 'FM999,999,990.00'),
             to_char((st ->> 'adjusted_balance')::numeric, 'FM999,999,990.00'),
             to_char((st ->> 'book_balance')::numeric, 'FM999,999,990.00')),
      p_statement);
  end if;

  rel := coalesce((select array_agg(x)::uuid[] from jsonb_array_elements_text(_json_array(st -> 'released_by')) x), '{}');
  dep := coalesce((select array_agg(x)::uuid[] from jsonb_array_elements_text(_json_array(st -> 'deposited_by')) x), '{}');
  small := (st ->> 'small_office')::boolean;
  own := me = any(rel) or me = any(dep);
  if own and not small then
    return refuse('finance.bank.reconcile',
      case when me = any(rel) and me = any(dep)
             then 'You released payments and banked money on this statement, so you cannot sign its reconciliation.'
           when me = any(rel)
             then 'You released payments on this statement, so you cannot sign its reconciliation.'
           else 'You banked money on this statement, so you cannot sign its reconciliation.' end
      || ' Someone else signs it. If this office is too small to separate the two jobs, the district can turn that on in settings, and the reconciliation will record that it was waived.',
      p_statement);
  end if;

  insert into reconciliations (statement, bank_account, statement_balance, outstanding_checks,
    deposits_in_transit, adjusted_balance, book_balance, difference, signed_by, released_by, deposited_by, small_office)
  values (p_statement, (st ->> 'bank_account')::uuid, (st ->> 'statement_balance')::numeric,
          (st ->> 'outstanding_checks')::numeric, (st ->> 'deposits_in_transit')::numeric,
          (st ->> 'adjusted_balance')::numeric, (st ->> 'book_balance')::numeric,
          (st ->> 'difference')::numeric, me, rel, dep, small and own);

  perform write_audit('finance.bank.reconcile', 'Allowed',
    format('%s reconciled and signed%s', p_statement,
           case when small and own then ' (separation of duties waived: small office)' else '' end));
  return a || jsonb_build_object('statement', p_statement, 'difference', 0, 'separation_waived', small and own);
end $$;

select _hand_functions_to_app();
