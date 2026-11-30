-- BF-03 Refuse posting into a closed period (Business and Finance work order, rev. 2).
--
-- Closing a month was a record and a checklist, and nothing stopped a later entry landing inside it. Revision 2
-- moved this ahead of bank reconciliation for a reason: once BF-02 posts automatically from events, a closed
-- month can be written into without anyone touching a screen, and a month that silently changes after it closed
-- is a month nobody can reconcile or report on.
--
-- A month is closed when fiscal_periods holds a row for it with status 'Closed'. Reopening sets that row to
-- 'Reopened' (0086), so one check covers both.
--
-- Two cases, and they are not the same.
--
--   A PERSON posting into a closed month is refused, in those words, with the name of whoever closed it and
--   when, so they know who to talk to. They can reopen the month and post, which is already an audited action.
--
--   AN EVENT that already happened cannot be refused. The invoice was approved; the payment went out. Refusing
--   the posting would leave the money moved and nothing in the ledger, which is worse than any dating problem:
--   the books would be quietly short a transaction and no one would be told. So automatic posting lands in the
--   earliest open month instead, and says on the entry that it was redated and which closed month it came from.
--   That is the ordinary accounting answer, and it leaves a trail either way. If every month from the source
--   date onward is closed, there is nowhere honest to put it: the entry stays a Draft on the Journal screen,
--   and the audit log says why.
--
-- The budget subledger is checked too, as the work order asks. `ledger` rows carry no date of their own -- they
-- are dated by created_at -- so a row always lands in the current month, and the check is on that. Closing the
-- month you are still working in therefore stops new encumbrances, which is the point of closing it.
--
-- Year-end adjusting periods (period 13) are BF-20's work and deliberately not here. Until then, a district
-- that needs an audit adjustment into a closed year reopens the month, which is recorded.

-- ---------------------------------------------------------------- 1. is this month closed, and who closed it

create or replace function period_status(p_date date default current_date) returns jsonb
language sql stable set search_path = public, pg_temp as $$
  select coalesce(
    (select jsonb_build_object(
              'month', f.month_start, 'closed', f.status = 'Closed', 'status', f.status,
              'closed_by', f.closed_by, 'closed_by_name', (select p.full_name from people p where p.id = f.closed_by),
              'closed_at', f.closed_at, 'note', f.note,
              'reopened_by_name', (select p.full_name from people p where p.id = f.reopened_by),
              'reopen_reason', f.reopen_reason)
       from fiscal_periods f where f.month_start = date_trunc('month', p_date)::date),
    jsonb_build_object('month', date_trunc('month', p_date)::date, 'closed', false, 'status', 'Open'))
$$;

create or replace function period_is_closed(p_date date default current_date) returns boolean
language sql stable set search_path = public, pg_temp as $$
  select exists (select 1 from fiscal_periods f
                  where f.month_start = date_trunc('month', p_date)::date and f.status = 'Closed')
$$;

-- The same sentence everywhere a closed month refuses something, so a person reads it once and knows it.
create or replace function period_closed_reason(p_date date) returns text
language sql stable set search_path = public, pg_temp as $$
  select case when not period_is_closed(p_date) then null else
    format('%s is closed. Reopen the month first.%s',
           to_char(date_trunc('month', p_date), 'FMMonth YYYY'),
           coalesce((select format(' %s closed it on %s.', p.full_name, to_char(f.closed_at, 'FMMonth FMDD, YYYY'))
                       from fiscal_periods f left join people p on p.id = f.closed_by
                      where f.month_start = date_trunc('month', p_date)::date), '')) end
$$;

-- The earliest month on or after a date that is not closed. Null when they all are.
create or replace function first_open_month(p_from date) returns date
language sql stable set search_path = public, pg_temp as $$
  select m::date from generate_series(date_trunc('month', p_from),
                                      greatest(date_trunc('month', p_from), date_trunc('month', current_date)), interval '1 month') m
   where not period_is_closed(m::date)
   order by m limit 1
$$;

-- ---------------------------------------------------------------- 2. a person cannot post into a closed month

create or replace function post_journal_entry(p_entry text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e journal_entries; a jsonb; bad text; shut text;
begin
  select * into e from journal_entries where id = p_entry for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no entry %s.', p_entry)); end if;
  if e.status <> 'Draft' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is already %s.', p_entry, lower(e.status)));
  end if;
  a := authorize('finance.journal.post', dept_for('accounts_payable'), null, array[e.created_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;

  -- BF-03: the month the entry is dated into has to be open.
  shut := period_closed_reason(e.entry_date);
  if shut is not null then return refuse('finance.journal.post', shut, p_entry); end if;

  bad := journal_unbalanced(p_entry);
  if bad is not null then return refuse('finance.journal.post', bad, p_entry); end if;

  update journal_entries set status = 'Posted', posted_by = current_person_id(), posted_at = now() where id = p_entry;
  perform write_audit('finance.journal.post', 'Allowed', format('%s posted: %s', p_entry, e.description));
  return a || jsonb_build_object('id', p_entry, 'status', 'Posted');
end $$;

-- A reversal is dated today, so today's month is the one that has to be open. Reversing an entry that was
-- posted in a month since closed is fine and normal: the correction belongs to the month you are in.
create or replace function reverse_journal_entry(p_entry text, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e journal_entries; a jsonb; je text; shut text;
begin
  select * into e from journal_entries where id = p_entry for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no entry %s.', p_entry)); end if;
  if e.status <> 'Posted' then
    return jsonb_build_object('allowed', false, 'reason',
      case e.status when 'Draft' then format('%s was never posted. Change the draft instead.', p_entry)
                    else format('%s was already reversed by %s.', p_entry, e.reversed_by) end);
  end if;
  if coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say why it is being reversed. It stays on the entry for good.');
  end if;
  a := authorize('finance.journal.post', dept_for('accounts_payable'), null, array[e.created_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  shut := period_closed_reason(current_date);
  if shut is not null then return refuse('finance.journal.reverse', shut, p_entry); end if;

  insert into journal_entries (entry_date, period, source, description, reverses, created_by, trace)
    values (current_date, date_trunc('month', current_date)::date, e.source,
            format('Reverses %s: %s', p_entry, trim(p_reason)), p_entry, current_person_id(), e.trace)
    returning id into je;
  insert into journal_lines (entry, account, fund, debit, credit, memo)
    select je, l.account, l.fund, l.credit, l.debit, format('Reversal of %s', p_entry) from journal_lines l where l.entry = p_entry;
  update journal_entries set status = 'Posted', posted_by = current_person_id(), posted_at = now() where id = je;
  update journal_entries set status = 'Reversed', reversed_by = je where id = p_entry;
  perform write_audit('finance.journal.reverse', 'Allowed', format('%s reversed by %s: %s', p_entry, je, trim(p_reason)));
  return a || jsonb_build_object('id', je, 'reverses', p_entry);
end $$;

-- A draft can be written against any date -- that is how you prepare an entry for a month you are about to
-- reopen -- but it says so when the month is closed, rather than letting someone find out at posting.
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

  insert into journal_entries (entry_date, period, source, description, created_by, trace)
    values (coalesce(p_date, current_date), date_trunc('month', coalesce(p_date, current_date))::date,
            p_source, trim(p_description), current_person_id(), p_caused_by)
    returning id into je;

  for l in select value from jsonb_array_elements(p_lines) loop
    acct := record_id('account_code', l ->> 'account');
    if acct is null then
      raise exception 'There is no account %. Open it in the chart of accounts first.', l ->> 'account';
    end if;
    select r.data -> 'fasrg' ->> 'fund' into f from records r where r.id = acct;
    insert into journal_lines (entry, account, fund, debit, credit, memo)
      values (je, acct, f, coalesce((l ->> 'debit')::numeric, 0), coalesce((l ->> 'credit')::numeric, 0), l ->> 'memo');
  end loop;

  bad := journal_unbalanced(je);
  return jsonb_build_object('allowed', true, 'id', je, 'balanced', bad is null, 'reason_unbalanced', bad,
                            'period_closed', period_closed_reason(coalesce(p_date, current_date)));
end $$;

-- ---------------------------------------------------------------- 3. an event is never refused, only redated

create or replace function _post_from_rules(p_event_name text, p_trace bigint, p_source text,
  p_description text, p_source_account uuid, p_amount numeric, p_date date default current_date)
returns text language plpgsql security definer set search_path = public as $$
declare r posting_rules; je text; f text; acct uuid; bad text; n int := 0;
        d date := coalesce(p_date, current_date); landed date; note text := '';
begin
  if p_amount is null or p_amount = 0 then return null; end if;
  select data -> 'fasrg' ->> 'fund' into f from records where id = p_source_account;
  if f is null then
    perform write_audit('finance.journal.auto', 'Denied',
      format('%s: the account has no fund, so nothing could be posted', p_event_name));
    return null;
  end if;

  -- BF-03. The event happened; it is going in the books either way. If its own month is closed, it lands in the
  -- earliest open month and carries the reason on its face.
  landed := first_open_month(d);
  if landed is null then
    -- Every month from the source date to now is closed. Posting it anywhere would be a guess, so it waits as a
    -- draft where a person can see it, dated where it belongs.
    landed := date_trunc('month', d)::date;
    note := format(' Waiting: %s is closed, and so is every month since. Reopen a month and post it.',
                   to_char(date_trunc('month', d), 'FMMonth YYYY'));
  elsif landed <> date_trunc('month', d)::date then
    note := format(' Dated into %s because %s was already closed.',
                   to_char(landed, 'FMMonth YYYY'), to_char(date_trunc('month', d), 'FMMonth YYYY'));
    d := greatest(landed, least(d, (landed + interval '1 month - 1 day')::date));
    if date_trunc('month', d)::date <> landed then d := landed; end if;
  end if;

  insert into journal_entries (entry_date, period, source, description, created_by, trace)
    values (d, landed, p_source, p_description || note, null, p_trace)
    returning id into je;

  for r in select * from posting_rules where event = p_event_name and active order by line_no loop
    acct := case r.account_rule
              when 'source' then p_source_account
              when 'control:ap' then control_account('ap', f)
              when 'control:cash' then control_account('cash', f)
              when 'control:accrual' then control_account('accrual', f) end;
    insert into journal_lines (entry, account, fund, debit, credit, memo)
      values (je, acct, f, case r.side when 'debit' then p_amount else 0 end,
              case r.side when 'credit' then p_amount else 0 end, r.memo);
    n := n + 1;
  end loop;

  if n = 0 then
    delete from journal_entries where id = je;
    perform write_audit('finance.journal.auto', 'Denied', format('%s: no active posting rule, nothing posted', p_event_name));
    return null;
  end if;

  bad := journal_unbalanced(je);
  if bad is not null then
    perform write_audit('finance.journal.auto', 'Denied', format('%s left %s unbalanced: %s', p_event_name, je, bad));
    return je;
  end if;
  if note <> '' and period_is_closed(d) then
    -- the waiting case: leave it as a draft, and say so plainly in the log
    perform write_audit('finance.journal.auto', 'Denied',
      format('%s: %s held as a draft because %s is closed', p_event_name, je, to_char(d, 'FMMonth YYYY')));
    return je;
  end if;
  update journal_entries set status = 'Posted', posted_at = now() where id = je;
  perform write_audit('finance.journal.auto', 'Allowed',
    format('%s posted %s from %s%s', p_event_name, je, p_source, note));
  return je;
end $$;

revoke all on function _post_from_rules(text, bigint, text, text, uuid, numeric, date) from public, anon, authenticated;

-- ---------------------------------------------------------------- 4. the budget subledger

-- `ledger` rows are dated by created_at, so a row always lands in the current month. One trigger covers all five
-- places that write to it (purchasing, accounts payable and facility rentals) without touching their code.
create or replace function _ledger_period_guard() returns trigger
language plpgsql set search_path = public, pg_temp as $$
declare shut text;
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  shut := period_closed_reason(coalesce(new.created_at::date, current_date));
  if shut is not null then
    raise exception 'That would post to the budget ledger in a closed month. %', shut
      using errcode = 'check_violation';
  end if;
  return new;
end $$;

create trigger ledger_period_guard before insert on ledger
  for each row execute function _ledger_period_guard();

-- ---------------------------------------------------------------- 5. the month-end checklist sees it

-- BF-08 extends this properly. For now the checklist gains the two facts BF-03 makes true, and nothing else is
-- touched: every original key keeps its name, its meaning and its date window, because close_period() stores
-- this object as the month's `carried` record and the General ledger screen reads it key by key.
create or replace function period_checklist(p_month date)
returns jsonb language sql stable security definer set search_path = public as $$
  with m as (select date_trunc('month', p_month)::date a, (date_trunc('month', p_month) + interval '1 month')::date b)
  select jsonb_build_object(
    'month', (select a from m),
    'ended', (select b from m) <= current_date,
    'closed', exists (select 1 from fiscal_periods p, m where p.month_start = m.a and p.status = 'Closed'),
    'draft_runs', (select count(*) from payment_runs r, m where r.status = 'Draft' and r.run_date >= m.a and r.run_date < m.b),
    'ready_unpaid', (select count(*) from invoices i, m where i.status = 'Ready to pay' and i.received >= m.a and i.received < m.b),
    'invoices_open', (select count(*) from invoices i, m where i.status not in ('Paid', 'Ready to pay') and i.received >= m.a and i.received < m.b),
    'transfers_waiting', (select count(*) from budget_transfers t, m where t.status = 'Requested' and t.created_at >= m.a and t.created_at < m.b),
    'pos_not_received', (select count(*) from purchase_orders o, m where o.status = 'Issued' and o.issued_at >= m.a and o.issued_at < m.b),
    'ledger_entries', (select count(*) from ledger l, m where l.created_at >= m.a and l.created_at < m.b),
    'expense_total', (select coalesce(sum(amount), 0) from ledger l, m where l.kind = 'expense' and l.created_at >= m.a and l.created_at < m.b),
    -- BF-03: an entry that never posted is not in the trial balance, so a month cannot honestly be called done
    -- with one sitting in it. BF-08 turns these into ticks that have to be clear before the month closes.
    'journal_drafts', (select count(*) from journal_entries e, m where e.period = m.a and e.status = 'Draft'),
    'funds_out_of_balance', (select count(*) from trial_balance_check((select a from m)) where difference <> 0))
$$;

select _hand_functions_to_app();
