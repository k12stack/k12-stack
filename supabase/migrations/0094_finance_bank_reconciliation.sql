-- BF-06 Bank reconciliation by exception (Business and Finance work order, rev. 2). MONEY.
--
-- The work order calls this the single clearest "easier than the old ERP" moment, and the reason is the shape of
-- the work, not the features. In an old ERP a person ticks every line on the statement. Here the system matches
-- what it can and shows only what it could not, with the three most likely matches and a recommendation for
-- each. A clean month should be three decisions, not three hundred ticks.
--
-- WHAT A BANK LINE MATCHES AGAINST, because it decides whether BF-21 forces a rewrite later. Not payments: a
-- bank statement also carries deposits, and receipts do not exist yet (BF-21). It matches a JOURNAL ENTRY, by
-- that entry's line on the bank account's cash account. A payment is a journal entry with a credit to cash; a
-- receipt will be one with a debit. So the matcher is written once, works for both, and BF-21 adds nothing to
-- it. It also means reconciliation ties the statement to the general ledger itself rather than to a document
-- about the ledger, which is what a reconciliation is supposed to prove.
--
-- SIGN CONVENTION, stated once because every bug in this area comes from leaving it implicit:
--   bank_lines.amount is signed FROM THE BANK'S SIDE -- positive is money arriving in the account, negative is
--   money leaving it. The ledger's cash line is the mirror: a debit to cash is money arriving, a credit is money
--   leaving. So a bank line of -12,480.00 matches an entry whose cash line credits 12,480.00.
--
-- THE SEPARATION RULE AND ITS ESCAPE. Whoever released the payments cannot sign the reconciliation. In a small
-- district that is one person, and an absolute rule would make reconciliation impossible rather than merely
-- risky -- so there is a setting, off by default, and the screen states the risk when it is on. The work order
-- says to word it as BF-21 words it; BF-21 is not built, so the wording is defined HERE and BF-21 should follow
-- it rather than inventing a second phrasing.
--
-- ============================ VERIFIED / NOT VERIFIED ============================
-- Nothing in this migration rests on a legal source. A bank reconciliation is an accounting control, not a
-- statutory form: no citation is claimed and none is needed. The one place law touches it is who may sign, and
-- that is the district's own separation-of-duties policy, which is why it is a setting with its risk on screen
-- and not a rule hard-coded here.
--   * CSV only. The work order allows BAI2 or OFX later if the district's bank offers them; neither format was
--     read, so neither is guessed at. The importer takes rows, and a format adapter is a later, separate change.
--   * UNVERIFIED -- LEGAL REVIEW REQUIRED (carried): the retention series for a reconciliation, as for journal
--     entries (work order V-20). None is invented. Deletion is blocked by the legal hold guard.

-- ---------------------------------------------------------------- 0. a null-safe record lookup
--
-- record_id() RAISES when a key does not exist; it returns null only for a null key. Three functions written in
-- 0091 and 0093 assumed it returned null for a missing key and checked for that, so instead of reporting a bad
-- key they threw out of the function -- the importer lost its row-level message, and save_bank_account could not
-- report an account that is not a cash account because it never got that far. Found while building this task.
-- The two already-merged functions are corrected below rather than left wrong.
create or replace function record_maybe(p_kind text, p_key text) returns uuid
language sql stable security definer set search_path = public as $$
  select id from records where kind = p_kind and key = p_key
$$;

-- ---------------------------------------------------------------- 1. settings: the matching rules

insert into settings (key, value, basis, category, label, description, value_type, owner, org_id)
select * from (values
  ('bank_match_date_window', '5'::jsonb,
   'A district choice. A bank posts a payment a few days after the district releases it, so a match has to allow a window. No law sets it.',
   'Finance', 'Days either side a bank line may match',
   'How many days apart the bank''s posting date and the ledger''s entry date may be and still count as the same transaction.',
   'number'),
  ('bank_match_amount_tolerance', '0'::jsonb,
   'A district choice, normally zero. An amount that does not match exactly is usually two transactions, not one.',
   'Finance', 'Amount difference a match may tolerate',
   'Leave at zero unless the district has a reason. Anything above zero lets the system treat different amounts as the same transaction.',
   'number'),
  ('bank_rec_small_office', 'false'::jsonb,
   'A district choice about separation of duties, and the district''s own policy decides it. Off by default. On in a small office where one person both releases payments and reconciles the bank, because the alternative is that the bank is never reconciled at all. The risk is real and is stated on screen: the person who moved the money is checking their own work.',
   'Finance', 'Let the same person release payments and sign the reconciliation',
   'Turn this on only in an office too small to separate the two jobs. It weakens the main control over payments leaving the district.',
   'boolean')
) v(key, value, basis, category, label, description, value_type)
cross join (select 'board' as owner) t
cross join (select id as org_id from organizations) o
where not exists (select 1 from settings x where x.org_id = o.org_id and x.key = v.key);

-- ---------------------------------------------------------------- 2. the statement

create sequence if not exists bs_seq start 1;
create sequence if not exists rec_seq start 1;

create table bank_statements (
  id              text primary key default 'BS-' || nextval('bs_seq'),
  bank_account    uuid not null references records(id),
  statement_date  date not null,                      -- the closing date the bank printed
  opening_balance numeric(14,2),
  closing_balance numeric(14,2) not null,
  filename        text,
  imported_by     uuid references people(id),
  imported_at     timestamptz not null default now()
);
select _org_table('bank_statements');
select _legal_hold_guard_on('bank_statements');

create table bank_lines (
  id            bigserial primary key,
  statement     text not null references bank_statements(id) on delete cascade,
  bank_account  uuid not null references records(id),
  posted_date   date not null,
  description   text,
  reference     text,                                  -- check number, ACH trace, whatever the bank prints
  amount        numeric(14,2) not null check (amount <> 0),   -- + into the account, - out of it
  matched_entry text references journal_entries(id),
  match_kind    text check (match_kind in ('Automatic', 'By hand')),
  matched_by    uuid references people(id),
  matched_at    timestamptz,
  note          text
);
select _org_table('bank_lines');
create index bank_lines_statement on bank_lines (statement);
create index bank_lines_unmatched on bank_lines (bank_account) where matched_entry is null;

create table reconciliations (
  id                  text primary key default 'REC-' || nextval('rec_seq'),
  statement           text not null references bank_statements(id),
  bank_account        uuid not null references records(id),
  statement_balance   numeric(14,2) not null,
  outstanding_checks  numeric(14,2) not null,
  deposits_in_transit numeric(14,2) not null,
  adjusted_balance    numeric(14,2) not null,
  book_balance        numeric(14,2) not null,
  difference          numeric(14,2) not null,
  signed_by           uuid references people(id),
  signed_at           timestamptz not null default now(),
  released_by         uuid[],                          -- who released the payments it covers, recorded at signing
  small_office        boolean not null default false,   -- whether the separation rule was waived, recorded for good
  unique (statement)
);
select _org_table('reconciliations');
select _legal_hold_guard_on('reconciliations');
alter table reconciliations drop constraint reconciliations_statement_key;
alter table reconciliations add constraint reconciliations_statement_key unique (org_id, statement);

do $$ declare t text; begin
  foreach t in array array['bank_statements', 'bank_lines', 'reconciliations'] loop
    execute format('create policy %I on %I for select to authenticated using ((select finance_staff()))', t || '_staff', t);
    execute format('grant select on %I to authenticated', t);
  end loop;
end $$;

-- A signed reconciliation is the record that the books were checked against the bank on a date. It is never
-- edited, and its lines are never re-matched afterwards.
create or replace function _reconciled_guard() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return coalesce(new, old); end if;
  if tg_op = 'DELETE' and nullif(current_setting('k12.purging', true), '') is not null then return old; end if;
  if tg_table_name = 'reconciliations' then
    raise exception 'A signed reconciliation is never changed or deleted. Import the next statement and reconcile that.'
      using errcode = 'check_violation';
  end if;
  if exists (select 1 from reconciliations r where r.statement = coalesce(new.statement, old.statement)) then
    raise exception 'That statement has been reconciled and signed, so its lines are settled.'
      using errcode = 'check_violation';
  end if;
  return coalesce(new, old);
end $$;

create trigger reconciliations_guard before update or delete on reconciliations
  for each row execute function _reconciled_guard();
create trigger bank_lines_reconciled_guard before update or delete on bank_lines
  for each row execute function _reconciled_guard();

-- ---------------------------------------------------------------- 3. the cash side of the ledger

-- Every ledger movement of this bank account's cash, as one row per journal entry, with whether a bank line has
-- claimed it. This is the other half of the reconciliation and the source of the outstanding lists.
create or replace view bank_cash_movements with (security_invoker = true) as
select m.bank_account,
       e.id as entry, e.entry_date, e.description, e.source, e.status,
       sum(l.debit) - sum(l.credit) as amount,        -- + into the account, - out of it: same sign as a bank line
       (select bl.id from bank_lines bl where bl.matched_entry = e.id limit 1) as matched_line,
       (select pr.released_by from events ev
          join payment_runs pr on pr.id = ev.payload ->> 'run'
         where ev.id = e.trace) as released_by
  from journal_lines l
  join journal_entries e on e.id = l.entry
  join bank_cash_accounts m on m.account = l.account
 where e.status = 'Posted'
 group by m.bank_account, e.id, e.entry_date, e.description, e.source, e.status, e.trace;

-- Outstanding checks: money the ledger says has left, that the bank has not shown by the statement date.
create or replace function outstanding_checks(p_bank_account uuid, p_as_of date)
returns table (entry text, entry_date date, description text, source text, amount numeric)
language sql stable security definer set search_path = public as $$
  select c.entry, c.entry_date, c.description, c.source, c.amount
    from bank_cash_movements c
   where c.bank_account = p_bank_account and c.amount < 0
     and c.matched_line is null and c.entry_date <= p_as_of
   order by c.entry_date, c.entry
$$;

-- Deposits in transit: money the ledger says has arrived, that the bank has not shown yet.
create or replace function deposits_in_transit(p_bank_account uuid, p_as_of date)
returns table (entry text, entry_date date, description text, source text, amount numeric)
language sql stable security definer set search_path = public as $$
  select c.entry, c.entry_date, c.description, c.source, c.amount
    from bank_cash_movements c
   where c.bank_account = p_bank_account and c.amount > 0
     and c.matched_line is null and c.entry_date <= p_as_of
   order by c.entry_date, c.entry
$$;

-- ---------------------------------------------------------------- 4. matching

-- The three most likely matches for one bank line, best first, each with the reason it is a candidate. The
-- reason is the point: a person should not have to work out why the system is suggesting something.
create or replace function bank_line_candidates(p_line bigint)
returns table (entry text, entry_date date, description text, source text, amount numeric,
               days_apart int, reference_matches boolean, score int, reason text)
language sql stable security definer set search_path = public as $$
  with l as (select * from bank_lines where id = p_line),
       w as (select coalesce(setting_num('bank_match_date_window'), 5) d,
                    coalesce(setting_num('bank_match_amount_tolerance'), 0) t)
  select c.entry, c.entry_date, c.description, c.source, c.amount,
         abs(c.entry_date - l.posted_date)::int as days_apart,
         (l.reference is not null and l.reference <> '' and c.source = l.reference) as reference_matches,
         (case when c.amount = l.amount then 50 else 0 end
          + case when l.reference is not null and l.reference <> '' and c.source = l.reference then 30 else 0 end
          + greatest(0, 20 - abs(c.entry_date - l.posted_date)::int * 4))::int as score,
         concat_ws('; ',
           case when c.amount = l.amount then 'same amount' else 'amount differs by ' || to_char(abs(c.amount - l.amount), 'FM999,999,990.00') end,
           case when abs(c.entry_date - l.posted_date) = 0 then 'same day'
                else abs(c.entry_date - l.posted_date)::text || ' days apart' end,
           case when l.reference is not null and l.reference <> '' and c.source = l.reference then 'reference matches ' || l.reference else null end) as reason
    from l, w, bank_cash_movements c
   where c.bank_account = l.bank_account
     and c.matched_line is null
     and sign(c.amount) = sign(l.amount)
     and abs(abs(c.amount) - abs(l.amount)) <= w.t
     and abs(c.entry_date - l.posted_date) <= w.d
   order by score desc, days_apart, c.entry
   limit 3
$$;

-- Matches every line it can be sure about and leaves the rest alone. Sure means: exactly one candidate, same
-- amount. Two candidates with the same amount is the duplicate-payment case, and the whole point of this task
-- is that a person decides that one rather than the system picking.
create or replace function match_bank_lines(p_statement text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l record; n int := 0; amb int := 0; none int := 0; cand record; c int;
begin
  for l in select * from bank_lines where statement = p_statement and matched_entry is null loop
    select count(*) into c from bank_line_candidates(l.id) where amount = l.amount;
    if c = 1 then
      select * into cand from bank_line_candidates(l.id) where amount = l.amount;
      update bank_lines set matched_entry = cand.entry, match_kind = 'Automatic', matched_at = now()
       where id = l.id;
      n := n + 1;
    elsif c > 1 then amb := amb + 1;
    else none := none + 1;
    end if;
  end loop;
  return jsonb_build_object('matched', n, 'several_candidates', amb, 'no_candidate', none);
end $$;

insert into authority_rules (action, role_min, note, org_id)
select * from (values
  ('finance.bank.statement',  'Specialist', 'Accounts Payable: import a bank statement and match its lines'),
  ('finance.bank.reconcile',  'Manager',    'Accounts Payable: sign a bank reconciliation. Not whoever released the payments in it.')
) v(action, role_min, note)
cross join (select id as org_id from organizations) o
where not exists (select 1 from authority_rules r where r.org_id = o.org_id and r.action = v.action);

-- p_lines: [{posted_date, description, reference, amount}] with amount signed from the bank's side.
create or replace function import_bank_statement(p_bank_account text, p_statement_date date,
  p_closing_balance numeric, p_lines jsonb, p_opening_balance numeric default null, p_filename text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; acct uuid; st text; l jsonb; n int := 0; m jsonb;
begin
  a := authorize('finance.bank.statement', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  acct := record_maybe('bank_account', p_bank_account);
  if acct is null then
    return jsonb_build_object('allowed', false, 'reason',
      format('There is no bank account %s. Record it on Bank accounts first.', p_bank_account));
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'The statement has no lines.');
  end if;
  if exists (select 1 from bank_statements s join reconciliations r on r.statement = s.id
              where s.bank_account = acct and s.statement_date = p_statement_date) then
    return jsonb_build_object('allowed', false, 'reason',
      format('%s has already been reconciled and signed for %s.', p_bank_account, to_char(p_statement_date, 'FMMonth FMDD, YYYY')));
  end if;

  insert into bank_statements (bank_account, statement_date, opening_balance, closing_balance, filename, imported_by)
    values (acct, p_statement_date, p_opening_balance, p_closing_balance, p_filename, current_person_id())
    returning id into st;

  for l in select value from jsonb_array_elements(p_lines) loop
    insert into bank_lines (statement, bank_account, posted_date, description, reference, amount)
      values (st, acct, coalesce((l ->> 'posted_date')::date, p_statement_date),
              l ->> 'description', nullif(l ->> 'reference', ''), (l ->> 'amount')::numeric);
    n := n + 1;
  end loop;

  m := match_bank_lines(st);
  perform write_audit('finance.bank.statement', 'Allowed',
    format('%s: %s lines imported, %s matched automatically', st, n, m ->> 'matched'));
  return a || jsonb_build_object('id', st, 'lines', n) || m;
end $$;

create or replace function match_bank_line(p_line bigint, p_entry text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; l bank_lines;
begin
  a := authorize('finance.bank.statement', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into l from bank_lines where id = p_line;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such statement line.'); end if;
  if l.matched_entry is not null then
    return jsonb_build_object('allowed', false, 'reason', format('That line is already matched to %s.', l.matched_entry));
  end if;
  if exists (select 1 from bank_lines where matched_entry = p_entry) then
    return refuse('finance.bank.statement',
      format('%s is already matched to another line on this statement. Two bank lines cannot be the same ledger entry -- if the bank took the money twice, one of them is a duplicate the bank has to reverse.', p_entry),
      p_entry);
  end if;
  if not exists (select 1 from bank_cash_movements c where c.entry = p_entry and c.bank_account = l.bank_account) then
    return refuse('finance.bank.statement',
      format('%s is not a cash movement on this bank account.', p_entry), p_entry);
  end if;
  update bank_lines set matched_entry = p_entry, match_kind = 'By hand',
    matched_by = current_person_id(), matched_at = now() where id = p_line;
  perform write_audit('finance.bank.statement', 'Allowed', format('Statement line %s matched by hand to %s', p_line, p_entry));
  return a || jsonb_build_object('line', p_line, 'entry', p_entry);
end $$;

create or replace function unmatch_bank_line(p_line bigint, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('finance.bank.statement', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say why the match is wrong. It stays on the line.');
  end if;
  update bank_lines set matched_entry = null, match_kind = null, matched_by = null, matched_at = null,
    note = trim(p_reason) where id = p_line;
  perform write_audit('finance.bank.statement', 'Allowed', format('Statement line %s unmatched: %s', p_line, trim(p_reason)));
  return a || jsonb_build_object('line', p_line);
end $$;

-- ---------------------------------------------------------------- 5. where the reconciliation stands

create or replace function reconciliation_state(p_statement text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare s bank_statements; oc numeric; dt numeric; book numeric; adj numeric; rel uuid[];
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

  return jsonb_build_object(
    'statement', s.id, 'bank_account', s.bank_account, 'statement_date', s.statement_date,
    'statement_balance', s.closing_balance,
    'outstanding_checks', oc, 'outstanding_check_count', (select count(*) from outstanding_checks(s.bank_account, s.statement_date)),
    'deposits_in_transit', dt, 'deposits_in_transit_count', (select count(*) from deposits_in_transit(s.bank_account, s.statement_date)),
    'adjusted_balance', adj, 'book_balance', book, 'difference', adj - book,
    'lines', (select count(*) from bank_lines where statement = p_statement),
    'matched', (select count(*) from bank_lines where statement = p_statement and matched_entry is not null),
    'unmatched', (select count(*) from bank_lines where statement = p_statement and matched_entry is null),
    'released_by', rel,
    'signed', exists (select 1 from reconciliations where statement = p_statement),
    'small_office', coalesce((select (value #>> '{}')::boolean from settings
                               where key = 'bank_rec_small_office'
                               order by (org_id is distinct from current_org()) limit 1), false));
end $$;

-- ---------------------------------------------------------------- 6. signing it

create or replace function sign_reconciliation(p_statement text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; st jsonb; me uuid := current_person_id(); rel uuid[]; small boolean;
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

  -- The separation rule: whoever released the payments on this statement cannot sign it.
  rel := coalesce((select array_agg(x)::uuid[] from jsonb_array_elements_text(coalesce(st -> 'released_by', '[]'::jsonb)) x), '{}');
  small := (st ->> 'small_office')::boolean;
  if me = any(rel) and not small then
    return refuse('finance.bank.reconcile',
      'You released payments on this statement, so you cannot sign its reconciliation. Someone else signs it. If this office is too small to separate the two jobs, the district can turn that on in settings, and the reconciliation will record that it was waived.',
      p_statement);
  end if;

  insert into reconciliations (statement, bank_account, statement_balance, outstanding_checks,
    deposits_in_transit, adjusted_balance, book_balance, difference, signed_by, released_by, small_office)
  values (p_statement, (st ->> 'bank_account')::uuid, (st ->> 'statement_balance')::numeric,
          (st ->> 'outstanding_checks')::numeric, (st ->> 'deposits_in_transit')::numeric,
          (st ->> 'adjusted_balance')::numeric, (st ->> 'book_balance')::numeric,
          (st ->> 'difference')::numeric, me, rel, small and me = any(rel));

  perform write_audit('finance.bank.reconcile', 'Allowed',
    format('%s reconciled and signed%s', p_statement,
           case when small and me = any(rel) then ' (separation of duties waived: small office)' else '' end));
  return a || jsonb_build_object('statement', p_statement, 'difference', 0,
    'separation_waived', small and me = any(rel));
end $$;

-- ---------------------------------------------------------------- 7. bulk load

do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''bank_statement_lines''' in d) = 0 then
    d := replace(d, $x$  when 'bank_accounts' then$x$, $x$  when 'bank_statement_lines' then
    declare st text; acct uuid;
    begin
      acct := record_maybe('bank_account', _cell(r,'bank_account'));
      if acct is null then raise exception 'There is no bank account %', _cell(r,'bank_account'); end if;
      select s.id into st from bank_statements s
       where s.bank_account = acct and s.statement_date = _cell(r,'statement_date')::date
         and not exists (select 1 from reconciliations x where x.statement = s.id)
       order by s.imported_at desc limit 1;
      if st is null then
        if not _ok_bool(authorize('finance.bank.statement', dept_for('accounts_payable'))) then
          raise exception 'Importing a bank statement is for Accounts Payable, at Specialist and above.';
        end if;
        insert into bank_statements (bank_account, statement_date, closing_balance, filename, imported_by)
          values (acct, _cell(r,'statement_date')::date, coalesce(nullif(_cell(r,'closing_balance'), '')::numeric, 0),
                  'import', current_person_id())
          returning id into st;
      end if;
      if nullif(_cell(r,'closing_balance'), '') is not null then
        update bank_statements set closing_balance = _cell(r,'closing_balance')::numeric where id = st;
      end if;
      insert into bank_lines (statement, bank_account, posted_date, description, reference, amount)
        values (st, acct, coalesce(nullif(_cell(r,'posted_date'), '')::date, _cell(r,'statement_date')::date),
                _cell(r,'description'), nullif(_cell(r,'reference'), ''), _cell(r,'amount')::numeric);
      return 'Statement line into ' || st;
    end;
  when 'bank_accounts' then$x$);
    execute d;
  end if;
end $$;

-- A tiny helper the import branch above needs, because _ok() raises rather than returning a boolean.
create or replace function _ok_bool(p jsonb) returns boolean
language sql immutable set search_path = public, pg_temp as $$ select coalesce((p ->> 'allowed')::boolean, false) $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('bank_statement_lines', 'Bank statement lines', 'A bank statement as rows, so the district can reconcile from a CSV its bank already gives it. Amounts are signed the way the bank shows them: positive for money arriving in the account, negative for money leaving it. Lines for the same bank account and statement date go onto one statement, and matching runs when you open the reconciliation.', 'Accounts Payable (Specialist+)', '[{"name": "bank_account", "required": true, "type": "text", "help": "The key of the bank account, as on Bank accounts.", "example": "OPER"}, {"name": "statement_date", "required": true, "type": "date", "help": "The closing date the bank printed on the statement.", "example": "2026-11-30"}, {"name": "closing_balance", "required": false, "type": "number", "help": "The closing balance the bank shows. Give it on any one row of the statement.", "example": "184220.55"}, {"name": "posted_date", "required": false, "type": "date", "help": "When the bank posted this line. Defaults to the statement date.", "example": "2026-11-18"}, {"name": "description", "required": false, "type": "text", "help": "What the bank printed.", "example": "ACH DEBIT COASTAL MECHANICAL"}, {"name": "reference", "required": false, "type": "text", "help": "Check number or trace, if the bank gives one. A match on it counts for a lot.", "example": "AP-7104"}, {"name": "amount", "required": true, "type": "number", "help": "Signed from the bank side: negative for money leaving the account.", "example": "-12480.00"}]'::jsonb, 9)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who,
  columns = excluded.columns, sort = excluded.sort;

-- ---------------------------------------------------------------- 8. the two corrections

-- 0093's version called record_id(), which raises on a key that does not exist, so an account key that is not a
-- cash account threw out of the function instead of being reported in accounts_not_cash. Only that lookup changes.
create or replace function save_bank_account(p_key text, p_name text, p_bank text, p_purpose text,
  p_last4 text default null, p_cash_accounts text[] default null,
  p_depository_term_start date default null, p_depository_term_end date default null,
  p_selected_by text default null, p_board_action date default null,
  p_collateral_method text default null, p_surety_bond boolean default null,
  p_caused_by bigint default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; rec uuid; saved jsonb; k text; acct uuid; bad text[] := '{}'; d jsonb;
begin
  a := authorize('finance.bank_account.save', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_name), '') = '' or coalesce(trim(p_bank), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A bank account needs a name and the bank it is at.');
  end if;
  if p_last4 is not null and p_last4 <> '' and p_last4 !~ '^[0-9]{4}$' then
    return refuse('finance.bank_account.save',
      'Enter the last four digits only. The full account and routing numbers are deliberately not stored anywhere in this system.', p_key);
  end if;

  d := jsonb_strip_nulls(jsonb_build_object(
         'bank', trim(p_bank), 'purpose', p_purpose, 'last4', nullif(p_last4, ''),
         'depository_term_start', p_depository_term_start, 'depository_term_end', p_depository_term_end,
         'selected_by', p_selected_by, 'board_action', p_board_action,
         'collateral_method', nullif(trim(p_collateral_method), ''), 'surety_bond', p_surety_bond));

  insert into records (kind, key, name, data, owner_stack, trace)
    values ('bank_account', p_key, trim(p_name), d, 'finance', p_caused_by)
  on conflict (org_id, kind, key) do update set name = excluded.name, data = excluded.data
    returning id into rec;
  saved := jsonb_build_object('allowed', true, 'id', rec, 'key', p_key);

  if p_cash_accounts is not null then
    delete from bank_cash_accounts where bank_account = rec;
    foreach k in array p_cash_accounts loop
      acct := record_maybe('account_code', k);
      if acct is null then
        bad := bad || k;
      elsif (select fasrg_class(data -> 'fasrg') from records where id = acct) <> 'asset' then
        bad := bad || k;
      else
        insert into bank_cash_accounts (bank_account, account) values (rec, acct)
          on conflict (org_id, account) do update set bank_account = excluded.bank_account;
      end if;
    end loop;
  end if;

  perform write_audit('finance.bank_account.save', 'Allowed',
                      format('%s at %s%s', trim(p_name), trim(p_bank),
                             case when p_last4 is null or p_last4 = '' then '' else ' ending ' || p_last4 end));
  return saved || jsonb_build_object(
    'cash_accounts', (select count(*) from bank_cash_accounts where bank_account = rec),
    'accounts_not_cash', case when cardinality(bad) = 0 then null else bad end,
    'term_matches_fiscal_year',
      case when p_depository_term_start is null or p_depository_term_end is null then null
           else extract(month from p_depository_term_start) = setting_num('fiscal_year_start_month')
                and p_depository_term_end = (p_depository_term_start + interval '2 years - 1 day')::date end);
end $$;

-- 0092's version had the same misuse: a journal line against an account that does not exist raised a bare
-- exception instead of the sentence written for it. Only that lookup changes.
create or replace function create_journal_entry(p_date date, p_description text, p_lines jsonb,
  p_source text default 'Manual', p_caused_by bigint default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; je text; l jsonb; acct uuid; f text; bad text;
begin
  a := authorize('finance.journal.enter', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_description), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say what the entry is for, so the next person reading the ledger knows.');
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) < 2 then
    return jsonb_build_object('allowed', false, 'reason', 'An entry needs at least two lines: something debited and something credited.');
  end if;
  -- Every account is checked before anything is written, so a bad key does not leave half an entry behind.
  for l in select value from jsonb_array_elements(p_lines) loop
    if record_maybe('account_code', l ->> 'account') is null then
      return jsonb_build_object('allowed', false, 'reason',
        format('There is no account %s. Open it in the chart of accounts first.', l ->> 'account'));
    end if;
  end loop;

  insert into journal_entries (entry_date, period, source, description, created_by, trace)
    values (coalesce(p_date, current_date), date_trunc('month', coalesce(p_date, current_date))::date,
            p_source, trim(p_description), current_person_id(), p_caused_by)
    returning id into je;

  for l in select value from jsonb_array_elements(p_lines) loop
    acct := record_maybe('account_code', l ->> 'account');
    select r.data -> 'fasrg' ->> 'fund' into f from records r where r.id = acct;
    insert into journal_lines (entry, account, fund, debit, credit, memo)
      values (je, acct, f, coalesce((l ->> 'debit')::numeric, 0), coalesce((l ->> 'credit')::numeric, 0), l ->> 'memo');
  end loop;

  bad := journal_unbalanced(je);
  return jsonb_build_object('allowed', true, 'id', je, 'balanced', bad is null, 'reason_unbalanced', bad,
                            'period_closed', period_closed_reason(coalesce(p_date, current_date)));
end $$;

select _hand_functions_to_app();
