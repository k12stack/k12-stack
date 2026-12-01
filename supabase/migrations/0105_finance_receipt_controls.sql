-- BF-21 follow-up: three controls the CFO asked for on the judgment calls in 0104. MONEY.
--
-- 1. A REFUND OF AN EXPENDITURE HAS TO RESTORE THE BUDGET. This was a defect, not a preference. 0104 let a
--    receipt be coded back to the 6xxx account the money was paid from and credited it in the journal, but never
--    touched `ledger` -- which is what budget_available() reads. So the campus that got a $120 refund still had
--    $120 counted as spent and could not re-spend it, and nothing on any screen said why. Coding a refund there
--    accomplished nothing, which is worse than refusing the coding outright.
--
--    So a refund now writes a negative `expense` row to the ledger for the current fiscal year, and the budget
--    restores. Two guards come with it:
--      - Refused if it would drive that account's current-year expense below zero. You cannot refund more than
--        was spent; a negative expenditure in an account is an audit finding, and this is arithmetic, not
--        interpretation.
--      - Flagged, not refused, when the receipt falls in a different fiscal year from the spending it reduces.
--        Restoring a closed year's budget is wrong, and the usual governmental-accounting answer is to treat a
--        prior-year refund as revenue instead. That treatment is **UNVERIFIED -- LEGAL REVIEW REQUIRED**: no
--        FASRG section has been read for it, so this names the problem on screen and refuses nothing. A district
--        and its auditor decide.
--
-- 2. THE CLOSED-MONTH REFUSAL STAYS, and gains a number. 0104's reasoning holds -- a person is standing there
--    and can be told, and if a deposit belongs in a closed month then closing it was premature. But "reopen the
--    month first" said nothing about exposure. stranded_deposits() totals the money that cannot post because the
--    month it belongs to is closed, so it is one figure on the screen instead of one refusal at a time.
--
-- 3. THE SEPARATION OF DUTIES WIDENS TO WHOEVER WROTE THE RECEIPT. 0104 caught whoever recorded the deposit.
--    The person who matters more is whoever wrote the receipts in it: they are the only one who knows what was
--    actually collected. Write receipts for 1,000, bank 800, reconcile the account yourself, and nothing ever
--    disagrees. finance.receipt.save is Clerk and above while finance.bank.reconcile is Manager, so one manager
--    could do both legs today. Now sign_reconciliation() refuses the receipt writer too, under the same
--    bank_rec_small_office escape, and the reconciliation records it in `received_by`.

-- ---------------------------------------------------------------- 1. the refund of an expenditure

-- 0104's guard stops a settled receipt being changed, which is right, but it also stopped the poster writing
-- back WHERE the receipt posted: by the time the ledger row exists the deposit is already Recorded. Stamping
-- ledger_entry is the system recording where the money went, not a change to what the receipt says, so a change
-- that touches nothing but that column is allowed. Anything else about a posted receipt is still refused.
create or replace function _receipt_settled_guard() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if not exists (select 1 from organizations where id = coalesce(new.org_id, old.org_id)) then
    return coalesce(new, old);
  end if;
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return coalesce(new, old); end if;
  if old.deposit is not null and exists (select 1 from deposits d where d.id = old.deposit and d.status = 'Recorded') then
    if tg_op = 'UPDATE'
       and to_jsonb(new) - 'ledger_entry' = to_jsonb(old) - 'ledger_entry'
       and old.ledger_entry is null then
      return new;
    end if;
    raise exception 'Receipt % is in deposit %, which has been recorded and posted. Correct it with a reversing entry, not by changing the receipt.',
      old.id, old.deposit using errcode = 'insufficient_privilege';
  end if;
  return coalesce(new, old);
end $$;


alter table receipts add column if not exists ledger_entry bigint references ledger(id);
alter table reconciliations add column if not exists received_by uuid[];

-- What a 6xxx-coded receipt would do to that account's budget, as arithmetic. Used by the screen before anyone
-- writes the receipt and by record_deposit before anything posts, so both say the same thing.
create or replace function refund_effect(p_account uuid, p_amount numeric, p_received_on date default null)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare spent numeric; fy int; r_fy int; code text;
begin
  select fasrg_code(r.data -> 'fasrg') into code from records r where r.id = p_account;
  fy := fiscal_year();
  r_fy := fiscal_year(coalesce(p_received_on, current_date));
  -- Only `expense` rows. A liquidation is the release of an encumbrance when the invoice posts, not a reduction
  -- of spending -- budget_available() subtracts it because the encumbrance is still on the books, which is a
  -- different question from "how much has actually been spent". Counting it here made a 2,500.00 expense with
  -- its matching 2,500.00 liquidation read as nothing spent, and refused a legitimate refund. A refund that is
  -- itself a negative expense row does reduce the total, which is right: you cannot refund the same money twice.
  select coalesce(sum(amount), 0) into spent
    from ledger where account = p_account and fiscal_year = fy and kind = 'expense';
  return jsonb_build_object(
    'spent_this_year', spent, 'refund', p_amount, 'left_after', spent - p_amount,
    'fiscal_year', fy, 'receipt_fiscal_year', r_fy,
    'would_go_negative', p_amount > spent,
    'different_fiscal_year', r_fy <> fy,
    'reason', case
      when p_amount > spent then format(
        'Only %s has been spent from %s this year, so a refund of %s would leave the account showing a negative expenditure. Code the rest to revenue instead, or check the amount.',
        to_char(spent, 'FM999,999,990.00'), coalesce(code, 'that account'), to_char(p_amount, 'FM999,999,990.00'))
      when r_fy <> fy then format(
        'This receipt falls in fiscal year %s and the spending it reduces is in %s. Restoring a closed year''s budget is not right, and a prior-year refund is usually recorded as revenue instead -- but that treatment is unverified here, so pause and confirm it with your auditor.',
        r_fy, fy)
      else null end);
end $$;

-- Drop the one-argument form from 0104 first: `create or replace` with new defaulted arguments leaves the old
-- overload in place, and every call then fails as ambiguous. (The same trap 0098 hit with _ensure_chiefs.)
drop function if exists receipt_account_check(uuid);

create or replace function receipt_account_check(p_account uuid, p_amount numeric default null,
  p_received_on date default null) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare r records; cls text; obj text; eff jsonb;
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

  -- A refund restores the budget, so it has to be arithmetically possible.
  if cls = 'expenditure' and p_amount is not null then
    eff := refund_effect(p_account, p_amount, p_received_on);
    if (eff ->> 'would_go_negative')::boolean then
      return jsonb_build_object('allowed', false, 'class', cls, 'effect', eff, 'reason', eff ->> 'reason');
    end if;
    return jsonb_build_object('allowed', true, 'class', cls, 'effect', eff,
      'confirm', case when (eff ->> 'different_fiscal_year')::boolean then eff ->> 'reason' end,
      'note', format('This reduces an expenditure rather than recording revenue, and restores %s to the budget for %s. Use it for a refund of something the district already paid for.',
        to_char(p_amount, 'FM999,999,990.00'), fasrg_code(r.data -> 'fasrg')));
  end if;

  return jsonb_build_object('allowed', true, 'class', cls, 'note',
    case cls
      when 'revenue'      then 'Revenue of the district.'
      when 'other_source' then 'An other resource rather than ordinary revenue (FASRG object class 7xxx).'
      when 'expenditure'  then 'This reduces an expenditure rather than recording revenue. Use it for a refund of something the district already paid for.'
      when 'liability'    then 'This is money the district holds for someone else, not its own revenue.'
      when 'asset'        then 'This collects an amount already owed to the district rather than recording new revenue.'
      when 'clearing'     then 'A clearing account: the money is parked here until it is sorted, and it should not stay. It is listed on Receipts until it is moved.'
      else 'Coded to an account whose class could not be read. Pause and confirm.' end);
end $$;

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
  chk := receipt_account_check(acct, p_amount, p_received_on);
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
  return a || jsonb_build_object('id', rid, 'class', chk ->> 'class', 'note', chk ->> 'note',
                                 'confirm', chk ->> 'confirm', 'effect', chk -> 'effect');
end $$;

-- Posting a deposit now does the budget half too: a refund of an expenditure writes a negative expense row for
-- the current fiscal year, which is what budget_available() reads, so the money the refund restores is money the
-- campus can actually spend again. Everything else posts exactly as 0104 left it.
create or replace function _post_deposit_from_rules(p_deposit text, p_trace bigint) returns text
language plpgsql security definer set search_path = public as $$
declare d deposits; rcp record; r posting_rules; je text; acct uuid; bad text; n int := 0; lid bigint;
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

  for rcp in select x.id, x.amount, x.account, x.payer, x.received_on,
                    (select r2.data -> 'fasrg' ->> 'fund' from records r2 where r2.id = x.account) as fund,
                    (select fasrg_class(r2.data -> 'fasrg') from records r2 where r2.id = x.account) as cls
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
    -- The budget half. Only a refund of an expenditure moves the budget; revenue against a budgeted revenue
    -- line is BF-20's business, and the ledger's `revenue` kind is waiting for it.
    if rcp.cls = 'expenditure' then
      insert into ledger (account, fiscal_year, kind, amount, source, trace)
        values (rcp.account, fiscal_year(), 'expense', -rcp.amount, rcp.id, p_trace)
        returning id into lid;
      update receipts set ledger_entry = lid where id = rcp.id;
    end if;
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

-- record_deposit re-checks every refund in the deposit at the moment it posts. The amounts could have changed,
-- or another refund could have been banked first, since the receipt was written.
create or replace function record_deposit(p_deposit text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; d deposits; st jsonb; ev bigint; bad record;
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
  if period_is_closed(d.deposit_date) then
    return refuse('finance.deposit.record',
      format('Reopen the month first. %s', period_closed_reason(d.deposit_date)), p_deposit);
  end if;
  if jsonb_array_length(st -> 'funds_not_in_this_bank_account') > 0 then
    return refuse('finance.deposit.record',
      format('%s does not hold the cash account for fund %s, so this money could not be reconciled against it. Link it on Bank accounts, or bank it somewhere else.',
             st ->> 'bank_account_key',
             (select string_agg(value #>> '{}', ', ') from jsonb_array_elements(st -> 'funds_not_in_this_bank_account'))),
      p_deposit);
  end if;
  -- Every refund of an expenditure in this deposit, re-checked now rather than when the receipt was written.
  for bad in select x.id, x.amount, refund_effect(x.account, x.amount, x.received_on) as eff
               from receipts x join records r on r.id = x.account
              where x.deposit = p_deposit and x.voided_at is null
                and fasrg_class(r.data -> 'fasrg') = 'expenditure' loop
    if (bad.eff ->> 'would_go_negative')::boolean then
      return refuse('finance.deposit.record', format('%s cannot post. %s', bad.id, bad.eff ->> 'reason'), p_deposit);
    end if;
  end loop;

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

-- ---------------------------------------------------------------- 2. the cash a closed month is holding up

-- Money that cannot reach the ledger because the month it belongs to is closed. The refusal in record_deposit is
-- unchanged and still right: a person is standing there and can be told. This is the exposure that refusal
-- creates, as one figure, because "reopen the month first" one deposit at a time never adds up to a number.
create or replace function stranded_deposits() returns table (
  id text, deposit_date date, period date, period_reason text, bank_account text, receipts int, amount numeric)
language sql stable security definer set search_path = public, pg_temp as $$
  select d.id, d.deposit_date, date_trunc('month', d.deposit_date)::date,
         period_closed_reason(d.deposit_date),
         (select key from records where id = d.bank_account),
         (select count(*)::int from receipts x where x.deposit = d.id and x.voided_at is null),
         coalesce((select sum(x.amount) from receipts x where x.deposit = d.id and x.voided_at is null), 0)
    from deposits d
   where d.status = 'Draft' and period_is_closed(d.deposit_date)
   order by d.deposit_date
$$;

-- Receipts coded to a clearing account and not yet moved out of it. Money parked in 4xxx is where audit findings
-- come from, so it is listed rather than left to be noticed at year end.
create or replace function clearing_receipts() returns table (
  id text, received_on date, days_held int, payer text, amount numeric, account text, fund text,
  description text, deposit text, deposit_status text)
language sql stable security definer set search_path = public, pg_temp as $$
  select rc.id, rc.received_on, (current_date - rc.received_on)::int,
         rc.payer, rc.amount,
         (select key from records where id = rc.account),
         (select r.data -> 'fasrg' ->> 'fund' from records r where r.id = rc.account),
         rc.description, rc.deposit, (select d.status from deposits d where d.id = rc.deposit)
    from receipts rc join records r on r.id = rc.account
   where rc.voided_at is null and fasrg_class(r.data -> 'fasrg') = 'clearing'
   order by rc.received_on, rc.id
$$;

-- ---------------------------------------------------------------- 3. whoever wrote the receipt

create or replace function reconciliation_state(p_statement text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare s bank_statements; oc numeric; dt numeric; book numeric; adj numeric; rel uuid[]; dep uuid[]; wrote uuid[];
begin
  select * into s from bank_statements where id = p_statement;
  if not found then return jsonb_build_object('error', format('There is no statement %s.', p_statement)); end if;

  select coalesce(sum(amount), 0) into oc from outstanding_checks(s.bank_account, s.statement_date);
  select coalesce(sum(amount), 0) into dt from deposits_in_transit(s.bank_account, s.statement_date);
  select coalesce(sum(c.balance), 0) into book from cash_by_fund c
    join bank_cash_accounts m on m.account = c.account where m.bank_account = s.bank_account;

  adj := s.closing_balance + oc + dt;

  select array_agg(distinct c.released_by) into rel from bank_cash_movements c
    join bank_lines bl on bl.matched_entry = c.entry
   where bl.statement = p_statement and c.released_by is not null;
  select array_agg(distinct c.deposited_by) into dep from bank_cash_movements c
    join bank_lines bl on bl.matched_entry = c.entry
   where bl.statement = p_statement and c.deposited_by is not null;
  -- Whoever wrote any receipt in a deposit this statement covers. They are the only person who knows what was
  -- actually collected, which is why this matters more than who carried it to the bank.
  select array_agg(distinct x.received_by) into wrote
    from bank_lines bl
    join deposits d on d.entry = bl.matched_entry
    join receipts x on x.deposit = d.id and x.voided_at is null
   where bl.statement = p_statement and x.received_by is not null;

  return jsonb_build_object(
    'statement', s.id, 'bank_account', s.bank_account, 'statement_date', s.statement_date,
    'statement_balance', s.closing_balance,
    'outstanding_checks', oc, 'outstanding_check_count', (select count(*) from outstanding_checks(s.bank_account, s.statement_date)),
    'deposits_in_transit', dt, 'deposits_in_transit_count', (select count(*) from deposits_in_transit(s.bank_account, s.statement_date)),
    'adjusted_balance', adj, 'book_balance', book, 'difference', adj - book,
    'lines', (select count(*) from bank_lines where statement = p_statement),
    'matched', (select count(*) from bank_lines where statement = p_statement and matched_entry is not null),
    'unmatched', (select count(*) from bank_lines where statement = p_statement and matched_entry is null),
    'released_by', to_jsonb(coalesce(rel, '{}'::uuid[])),
    'deposited_by', to_jsonb(coalesce(dep, '{}'::uuid[])),
    'received_by', to_jsonb(coalesce(wrote, '{}'::uuid[])),
    'signed', exists (select 1 from reconciliations where statement = p_statement),
    'small_office', coalesce((select (value #>> '{}')::boolean from settings
                               where key = 'bank_rec_small_office'
                               order by (org_id is distinct from current_org()) limit 1), false));
end $$;

create or replace function sign_reconciliation(p_statement text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; st jsonb; me uuid := current_person_id();
  rel uuid[]; dep uuid[]; wrote uuid[]; small boolean; own boolean; why text;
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

  rel   := coalesce((select array_agg(x)::uuid[] from jsonb_array_elements_text(_json_array(st -> 'released_by')) x), '{}');
  dep   := coalesce((select array_agg(x)::uuid[] from jsonb_array_elements_text(_json_array(st -> 'deposited_by')) x), '{}');
  wrote := coalesce((select array_agg(x)::uuid[] from jsonb_array_elements_text(_json_array(st -> 'received_by')) x), '{}');
  small := (st ->> 'small_office')::boolean;
  own := me = any(rel) or me = any(dep) or me = any(wrote);

  if own and not small then
    -- Say every hand the person had in it, worst first: writing the receipt is the one that hides a shortage.
    why := array_to_string(array_remove(array[
      case when me = any(wrote) then 'wrote receipts that this statement covers' end,
      case when me = any(dep)   then 'banked money on it' end,
      case when me = any(rel)   then 'released payments on it' end], null), ' and ');
    return refuse('finance.bank.reconcile',
      format('You %s, so you cannot sign its reconciliation. Someone else signs it. If this office is too small to separate the two jobs, the district can turn that on in settings, and the reconciliation will record that it was waived.', why),
      p_statement);
  end if;

  insert into reconciliations (statement, bank_account, statement_balance, outstanding_checks,
    deposits_in_transit, adjusted_balance, book_balance, difference, signed_by,
    released_by, deposited_by, received_by, small_office)
  values (p_statement, (st ->> 'bank_account')::uuid, (st ->> 'statement_balance')::numeric,
          (st ->> 'outstanding_checks')::numeric, (st ->> 'deposits_in_transit')::numeric,
          (st ->> 'adjusted_balance')::numeric, (st ->> 'book_balance')::numeric,
          (st ->> 'difference')::numeric, me, rel, dep, wrote, small and own);

  perform write_audit('finance.bank.reconcile', 'Allowed',
    format('%s reconciled and signed%s', p_statement,
           case when small and own then ' (separation of duties waived: small office)' else '' end));
  return a || jsonb_build_object('statement', p_statement, 'difference', 0, 'separation_waived', small and own);
end $$;

select _hand_functions_to_app();
