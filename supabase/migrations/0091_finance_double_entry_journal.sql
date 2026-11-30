-- BF-02 Double-entry journal, with posting from events (Business and Finance work order, rev. 2). MONEY.
--
-- Until now the stack had one ledger: `ledger`, one-sided entries by budget account (encumbrance, liquidation,
-- expense). That answers "how much of this account is left" and nothing else. There is no cash, no payable, no
-- trial balance, and so nothing a bank reconciliation or a fund statement could be built on.
--
-- This adds the real one. `ledger` stays exactly as it is, as the budget subledger, and today's screens keep
-- reading it; `account_activity` shows both by account so nothing on the Budget screen changes.
--
-- Revision 2 merged the old BF-03 into this task, and the reason is in the schema: the posting rules decide
-- whether a journal line carries its own fund. They do. Every rule here posts both sides inside one fund --
-- an invoice coded to fund 199 debits 199's expenditure and credits 199's accounts payable -- so each fund
-- balances on its own, which is what governmental accounting requires and what a fund statement needs. Shipped
-- as two pull requests, this column would have had to be migrated in afterwards.
--
-- ============================ WHAT WAS VERIFIED ============================
-- TEA FASRG Version 20, Module 1 FAR Appendices, read 2026-11-30 (edition recorded in fasrg_editions, 0090):
--   * A.4.1 Asset object codes: 1110 "Cash and Cash Equivalents". The 1101-1109 codes are converted to 1110
--     for financial statement purposes; "Cash in Banks" is a sub-account description in the 1110 series, not a
--     separate printed code.
--   * A.4.2 Liability object codes: 2110 "Accounts Payable", 2160 "Accrued Wages Payable",
--     2210 "Accrued Expenditures or Expenses".
-- These are the control objects this migration posts against, and they are settings with that basis, not
-- constants: a district that uses a different control object changes the setting without a code change.
--
-- ============================ WHAT IS NOT VERIFIED ============================
--   * UNVERIFIED -- LEGAL REVIEW REQUIRED: A.4.3, the fund balance and net position object codes, were not
--     read. Nothing here closes revenue or expenditure to fund balance, which is BF-20's work; the trial
--     balance therefore shows the year's activity, not a closed year.
--   * UNVERIFIED -- LEGAL REVIEW REQUIRED (carried from 0090): the Appendix B account code matrices. Each
--     segment of a control account is valid on its own; whether the combination is allowed is not checked.
--     The Journal screen says so.
--   * Posting into a closed month is NOT blocked here. That is BF-03, the next task, deliberately kept
--     separate and deliberately moved ahead of bank reconciliation.

-- ---------------------------------------------------------------- 1. the control accounts

insert into settings (key, value, basis, category, label, description, value_type, owner, org_id)
select * from (values
  ('cash_control_object', '"1110"'::jsonb,
   'TEA FASRG Version 20, Module 1 FAR Appendices, A.4.1: object 1110 "Cash and Cash Equivalents". Read 2026-11-30.',
   'Finance', 'Cash control object code',
   'The object code every fund''s cash account uses. Payments credit it and receipts debit it.'),
  ('ap_control_object', '"2110"'::jsonb,
   'TEA FASRG Version 20, Module 1 FAR Appendices, A.4.2: object 2110 "Accounts Payable". Read 2026-11-30.',
   'Finance', 'Accounts payable control object code',
   'The object code every fund''s accounts payable account uses. Approving an invoice credits it; paying it debits it.'),
  ('accrual_control_object', '"2210"'::jsonb,
   'TEA FASRG Version 20, Module 1 FAR Appendices, A.4.2: object 2210 "Accrued Expenditures or Expenses". Read 2026-11-30.',
   'Finance', 'Accrued expenditures control object code',
   'The object code used for goods received but not invoiced at year end. Not posted until year-end close (BF-20) turns that rule on.'),
  ('budget_in_ledger', 'false'::jsonb,
   'A district choice: whether the adopted budget is recorded in the general ledger as well as in budget_lines. FASRG allows either. No state rule requires it.',
   'Finance', 'Record the budget in the general ledger',
   'Off by default. The budget always lives in budget_lines; this only decides whether it is also journalised.')
) v(key, value, basis, category, label, description)
cross join (select 'text' as value_type, 'board' as owner) t
cross join (select id as org_id from organizations) o
where not exists (select 1 from settings x where x.org_id = o.org_id and x.key = v.key);

update settings set value_type = 'boolean' where key = 'budget_in_ledger';

create or replace function control_object(p_kind text) returns text
language sql stable set search_path = public, pg_temp as $$
  select coalesce(
    (select s.value #>> '{}' from settings s where s.key = p_kind || '_control_object'
      order by (s.org_id is distinct from current_org()) limit 1),
    case p_kind when 'cash' then '1110' when 'ap' then '2110' when 'accrual' then '2210' end)
$$;

-- A fund's cash or payable account. One per fund, because each fund keeps its own cash and its own payables:
-- that is what lets every entry balance inside one fund.
--
-- If it does not exist yet, it is created here rather than refused. This is bookkeeping mechanics, not a
-- decision anyone should be asked to make -- the fund and the control object determine the account completely --
-- and refusing would mean a payment run failing at release over a missing setup row. It is written to the audit
-- log, and it still goes through BF-01's validator like any other account.
create or replace function control_account(p_kind text, p_fund text) returns uuid
language plpgsql security definer set search_path = public as $$
declare obj text := control_object(p_kind); acct uuid; key text; nm text;
begin
  if p_fund is null or p_fund !~ '^[0-9]{3}$' then
    raise exception 'A % control account needs the fund it belongs to (got %)', p_kind, coalesce(p_fund, 'nothing');
  end if;
  select r.id into acct from records r
   where r.kind = 'account_code' and r.data -> 'fasrg' ->> 'fund' = p_fund
     and r.data -> 'fasrg' ->> 'object' = obj
   order by r.created_at limit 1;
  if acct is not null then return acct; end if;

  key := format('%s-%s', p_fund, obj);
  nm := format('%s-00-%s.00-999 %s', p_fund, obj,
               case p_kind when 'cash' then 'Cash and cash equivalents'
                           when 'ap' then 'Accounts payable'
                           when 'accrual' then 'Accrued expenditures' end);
  insert into records (kind, key, name, data, owner_stack)
    values ('account_code', key, nm,
            jsonb_build_object('fasrg', jsonb_build_object('fund', p_fund, 'function', '00', 'object', obj,
                                                           'sub', '00', 'org', '999', 'pic', '99'),
                               'control', p_kind),
            'finance')
    returning id into acct;
  perform write_audit('finance.journal.control_account', 'Allowed',
                      format('Opened %s for fund %s (object %s, %s)', key, p_fund, obj,
                             case p_kind when 'cash' then 'FASRG v20 A.4.1' else 'FASRG v20 A.4.2' end));
  return acct;
end $$;

-- ---------------------------------------------------------------- 2. the journal

create sequence if not exists je_seq start 1;

create table journal_entries (
  id          text primary key default 'JE-' || nextval('je_seq'),
  entry_date  date not null default current_date,
  period      date not null,                           -- the first of the month the entry falls in
  source      text,                                    -- what it came from: an invoice, a payment run, 'Manual'
  description text not null,
  status      text not null default 'Draft' check (status in ('Draft', 'Posted', 'Reversed')),
  reverses    text references journal_entries(id),     -- set on the correcting entry, pointing at the original
  reversed_by text references journal_entries(id),     -- set on the original, pointing at its correction
  created_by  uuid references people(id),
  posted_by   uuid references people(id),
  posted_at   timestamptz,
  trace       bigint references events(id),            -- the event that caused it, so it clicks through both ways
  created_at  timestamptz not null default now()
);
select _org_table('journal_entries');
select _legal_hold_guard_on('journal_entries');

create table journal_lines (
  id      bigserial primary key,
  entry   text not null references journal_entries(id) on delete cascade,
  account uuid not null references records(id),
  fund    text not null check (fund ~ '^[0-9]{3}$'),   -- from the account's own segments, so a fund can be balanced
  debit   numeric(14,2) not null default 0 check (debit >= 0),
  credit  numeric(14,2) not null default 0 check (credit >= 0),
  memo    text,
  -- one side per line, and never a zero line: a line that does nothing hides a mistake
  constraint journal_lines_one_side check ((debit = 0) <> (credit = 0))
);
select _org_table('journal_lines');
create index journal_lines_entry on journal_lines (entry);
create index journal_lines_account on journal_lines (account);

-- Readable by the same people who can read the budget subledger and the payment runs: Accounts Payable,
-- Purchasing, the chief over them, and the superintendent (0044's finance_staff()). The general ledger is not
-- a screen a campus clerk needs, and it carries every payment the district has made.
create policy journal_entries_staff on journal_entries for select to authenticated using ((select finance_staff()));
create policy journal_lines_staff on journal_lines for select to authenticated using ((select finance_staff()));
grant select on journal_entries, journal_lines to authenticated;

-- Retention: UNVERIFIED -- LEGAL REVIEW REQUIRED. This is work order item V-20, and no retention series has
-- been verified for a journal entry, so none is recorded here: the knowledge base rule is that a series number
-- is never invented. Nothing in this migration depends on one. Deletion is already blocked two ways -- the legal
-- hold guard above, and the posted-entry guard below, which refuses to delete a posted entry at all -- so
-- classifying these records through classify_record() can wait for the verified series without leaving a gap.

-- ---------------------------------------------------------------- 3. balance, and what it means

-- Debits and credits per fund, and the difference. An entry is balanced only when every fund balances: an
-- entry that nets to zero overall while leaving two funds out of balance is the classic way a fund statement
-- stops tying, so it is refused.
create or replace function journal_balance(p_entry text)
returns table (fund text, debits numeric, credits numeric, difference numeric)
language sql stable set search_path = public, pg_temp as $$
  select l.fund, sum(l.debit), sum(l.credit), sum(l.debit) - sum(l.credit)
    from journal_lines l where l.entry = p_entry group by l.fund order by l.fund
$$;

create or replace function journal_unbalanced(p_entry text) returns text
language plpgsql stable set search_path = public, pg_temp as $$
declare b record; n int;
begin
  select count(*) into n from journal_lines where entry = p_entry;
  if n = 0 then return 'This entry has no lines.'; end if;
  if n = 1 then return 'An entry needs at least two lines: something debited and something credited.'; end if;
  for b in select * from journal_balance(p_entry) where difference <> 0 loop
    return format('Fund %s is out of balance by %s: %s debited, %s credited. Every fund has to balance on its own.',
                  b.fund, to_char(abs(b.difference), 'FM999,999,990.00'),
                  to_char(b.debits, 'FM999,999,990.00'), to_char(b.credits, 'FM999,999,990.00'));
  end loop;
  return null;
end $$;

-- ---------------------------------------------------------------- 4. posted entries are never changed

-- A posted entry is the record of what happened. The only change it ever takes is being marked Reversed by its
-- own correcting entry; everything else is refused at the table, so no function, seed or migration can edit one.
create or replace function _journal_posted_guard() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  -- A sandbox clone copies posted entries and their lines into a new organization, and purging one deletes
  -- them. Neither is an edit to the district's ledger, so both pass (the same two flags 0013 uses).
  if current_setting('k12.cloning', true) = 'on' then return coalesce(new, old); end if;
  if tg_op = 'DELETE' and nullif(current_setting('k12.purging', true), '') is not null then return old; end if;

  if tg_table_name = 'journal_entries' then
    if tg_op = 'DELETE' then
      if old.status <> 'Draft' then
        raise exception 'Journal entry % is %, and a posted entry is never deleted. Reverse it instead.', old.id, lower(old.status)
          using errcode = 'check_violation';
      end if;
      return old;
    end if;
    if old.status = 'Draft' then return new; end if;
    -- Posted: only the reversal bookkeeping may change, and only once.
    if old.status = 'Posted' and new.status = 'Reversed'
       and old.reversed_by is null and new.reversed_by is not null
       and (new.id, new.entry_date, new.period, new.source, new.description, new.created_by, new.posted_by, new.trace)
           is not distinct from
           (old.id, old.entry_date, old.period, old.source, old.description, old.created_by, old.posted_by, old.trace)
    then return new; end if;
    raise exception 'Journal entry % is %, and a posted entry is never edited. Post a reversing entry instead.', old.id, lower(old.status)
      using errcode = 'check_violation';
  end if;

  -- journal_lines: nothing is added to, changed in or taken out of an entry once it is posted.
  if (select status from journal_entries where id = coalesce(new.entry, old.entry)) <> 'Draft' then
    raise exception 'The lines of a posted journal entry are never changed. Post a reversing entry instead.'
      using errcode = 'check_violation';
  end if;
  return coalesce(new, old);
end $$;

create trigger journal_entries_posted_guard before update or delete on journal_entries
  for each row execute function _journal_posted_guard();
create trigger journal_lines_posted_guard before insert or update or delete on journal_lines
  for each row execute function _journal_posted_guard();

-- ---------------------------------------------------------------- 5. the official actions

insert into authority_rules (action, role_min, note, org_id)
select * from (values
  ('finance.journal.enter', 'Specialist', 'Accounting: write a journal entry'),
  ('finance.journal.post',  'Manager',    'Accounting: post a journal entry, or reverse one. Never your own.')
) v(action, role_min, note)
cross join (select id as org_id from organizations) o
where not exists (select 1 from authority_rules r where r.org_id = o.org_id and r.action = v.action);

-- Writes a draft. p_lines: [{account, debit, credit, memo}] with the account's own key, one side each.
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
  return jsonb_build_object('allowed', true, 'id', je, 'balanced', bad is null, 'reason_unbalanced', bad);
end $$;

-- Posts a draft. Manager and above, and never the entry's own preparer.
create or replace function post_journal_entry(p_entry text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e journal_entries; a jsonb; bad text;
begin
  select * into e from journal_entries where id = p_entry for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no entry %s.', p_entry)); end if;
  if e.status <> 'Draft' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is already %s.', p_entry, lower(e.status)));
  end if;
  a := authorize('finance.journal.post', dept_for('accounts_payable'), null, array[e.created_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  bad := journal_unbalanced(p_entry);
  if bad is not null then return refuse('finance.journal.post', bad, p_entry); end if;

  update journal_entries set status = 'Posted', posted_by = current_person_id(), posted_at = now() where id = p_entry;
  perform write_audit('finance.journal.post', 'Allowed', format('%s posted: %s', p_entry, e.description));
  return a || jsonb_build_object('id', p_entry, 'status', 'Posted');
end $$;

-- A correction is a new entry with the sides flipped, pointing at the original, and both stay visible.
create or replace function reverse_journal_entry(p_entry text, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e journal_entries; a jsonb; je text;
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

  -- Draft first, then the lines, then posted: the guard below refuses lines added to an entry that is already
  -- posted, and that rule holds for a reversal too.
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

-- ---------------------------------------------------------------- 6. posting rules, as data

-- Rules, not code branches. One row per line the rule posts. account_rule says how to find the account:
--   source       the account the source document is coded to
--   control:ap   that fund's accounts payable account
--   control:cash that fund's cash account
--   control:accrual  that fund's accrued expenditures account
create table posting_rules (
  id          bigserial primary key,
  event       text not null,
  line_no     int not null,
  side        text not null check (side in ('debit', 'credit')),
  account_rule text not null check (account_rule in ('source', 'control:ap', 'control:cash', 'control:accrual')),
  memo        text,
  active      boolean not null default true,
  note        text,                                   -- why this rule exists, in plain language
  unique (event, line_no)
);
select _org_table('posting_rules');
-- One rule per event and line, per district (the same shape 0086 gives fiscal_periods): two districts each keep
-- their own rules, and a sandbox clone copies them without colliding.
alter table posting_rules drop constraint posting_rules_event_line_no_key;
alter table posting_rules add constraint posting_rules_event_line_no_key unique (org_id, event, line_no);
create policy posting_rules_staff on posting_rules for select to authenticated using ((select finance_staff()));
grant select on posting_rules to authenticated;

insert into posting_rules (event, line_no, side, account_rule, memo, active, note, org_id)
select * from (values
  -- An approved invoice is money the district owes: the spending lands on the coded account, the obligation on payables.
  ('finance.invoice.approved', 1, 'debit',  'source',       'Invoice approved',            true,
   'Approving an invoice records the expenditure and what the district now owes. Both sides sit in the account''s own fund.'),
  ('finance.invoice.approved', 2, 'credit', 'control:ap',   'Invoice approved',            true,
   'The other side of the approved invoice: accounts payable for that fund.'),
  -- Releasing a payment run settles the obligation out of cash.
  ('finance.payment.released', 1, 'debit',  'control:ap',   'Payment released',            true,
   'Paying an invoice clears what was owed.'),
  ('finance.payment.released', 2, 'credit', 'control:cash', 'Payment released',            true,
   'The other side of the payment: cash leaves that fund.'),
  -- Goods received and not invoiced at year end. Off until BF-20 turns it on, because nothing before year-end
  -- close knows which receipts are still uninvoiced at the cut-off.
  ('finance.goods.accrued',    1, 'debit',  'source',       'Received, not invoiced',      false,
   'Year-end accrual (BF-20): goods received before the cut-off but not yet invoiced are the year''s expenditure.'),
  ('finance.goods.accrued',    2, 'credit', 'control:accrual', 'Received, not invoiced',   false,
   'The other side of the year-end accrual: accrued expenditures (FASRG v20 A.4.2, object 2210).')
) v(event, line_no, side, account_rule, memo, active, note)
cross join (select id as org_id from organizations) o
where not exists (select 1 from posting_rules p where p.org_id = o.org_id and p.event = v.event and p.line_no = v.line_no);

-- Builds and posts one entry from the rules for an event. The system is the poster, so there is no human
-- authority check here and no approval: nobody is deciding anything, the rule already decided. It is audited,
-- it carries the event's trace, and it is refused if it does not balance -- which would mean a broken rule.
create or replace function _post_from_rules(p_event_name text, p_trace bigint, p_source text,
  p_description text, p_source_account uuid, p_amount numeric, p_date date default current_date)
returns text language plpgsql security definer set search_path = public as $$
declare r posting_rules; je text; f text; acct uuid; bad text; n int := 0;
begin
  if p_amount is null or p_amount = 0 then return null; end if;
  select data -> 'fasrg' ->> 'fund' into f from records where id = p_source_account;
  if f is null then
    perform write_audit('finance.journal.auto', 'Denied',
      format('%s: the account has no fund, so nothing could be posted', p_event_name));
    return null;
  end if;

  insert into journal_entries (entry_date, period, source, description, created_by, trace)
    values (p_date, date_trunc('month', p_date)::date, p_source, p_description, null, p_trace)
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
    -- A rule that does not balance is a bug in the rule, not something to hand a person. Leave it as a draft
    -- so it is visible on the Journal screen, and say so.
    perform write_audit('finance.journal.auto', 'Denied', format('%s left %s unbalanced: %s', p_event_name, je, bad));
    return je;
  end if;
  update journal_entries set status = 'Posted', posted_at = now() where id = je;
  perform write_audit('finance.journal.auto', 'Allowed', format('%s posted %s from %s', p_event_name, je, p_source));
  return je;
end $$;

-- ---------------------------------------------------------------- 7. the handlers

create or replace function finance_on_invoice_approved(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; i invoices; acct uuid;
begin
  select * into e from events where id = p_event;
  select * into i from invoices where id = e.payload ->> 'invoice';
  if not found then return; end if;
  acct := coalesce(i.account, (select po.account from purchase_orders po where po.id = i.po));
  if acct is null then return; end if;
  perform _post_from_rules('finance.invoice.approved', p_event, i.id,
            format('%s %s approved', (select name from records where id = i.vendor), i.invoice_no),
            acct, coalesce(i.pay_amount, i.amount), i.invoice_date);
end $$;

-- The subscription for this event already existed with the purpose "Post to the general ledger (step 4)" and no
-- handler (0003). This is that handler. One entry per invoice in the run, so each clicks through to its invoice.
create or replace function finance_on_payment_released(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; i invoices; acct uuid;
begin
  select * into e from events where id = p_event;
  for i in select * from invoices where run = e.payload ->> 'run' loop
    acct := coalesce(i.account, (select po.account from purchase_orders po where po.id = i.po));
    continue when acct is null;
    perform _post_from_rules('finance.payment.released', p_event, i.id,
              format('%s %s paid in %s', (select name from records where id = i.vendor), i.invoice_no, e.payload ->> 'run'),
              acct, coalesce(i.pay_amount, i.amount));
  end loop;
end $$;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('finance', 'finance.invoice.approved', 'Post the expenditure and the payable to the general ledger', 'finance_on_invoice_approved')
on conflict do nothing;
update subscriptions set handler = 'finance_on_invoice_approved'
 where stack = 'finance' and pattern = 'finance.invoice.approved';
update subscriptions set handler = 'finance_on_payment_released', purpose = 'Post the payment to the general ledger'
 where stack = 'finance' and pattern = 'finance.payment.released';

-- approve_invoice did not publish anything, so there was no event for the ledger to listen to. Same checks,
-- same outcomes, same wording as 0003: the only change is the event when the invoice becomes ready to pay.
create or replace function approve_invoice(p_invoice text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare i invoices; a jsonb; me uuid := current_person_id(); v_second numeric := setting_num('ap_second_approval'); st text; ev bigint;
begin
  select * into i from invoices where id = p_invoice for update;
  if not found then raise exception 'No invoice %', p_invoice; end if;
  if i.status = 'Ready for approval' then
    a := authorize('finance.invoice.approve', dept_for('accounts_payable'), null, array[i.entered_by]);
    if not (a ->> 'allowed')::boolean then return a; end if;
    update invoices set approved_by = me,
      status = case when i.pay_amount >= v_second then 'Needs second approval' else 'Ready to pay' end where id = i.id;
  elsif i.status = 'Needs second approval' then
    a := authorize('finance.invoice.second_approve', dept_for('accounts_payable'), null, array[i.entered_by, i.approved_by]);
    if not (a ->> 'allowed')::boolean then return a; end if;
    update invoices set second_approved_by = me, status = 'Ready to pay' where id = i.id;
  else
    return jsonb_build_object('allowed', false, 'reason', p_invoice || ' is ' || i.status || '.');
  end if;
  select status into st from invoices where id = i.id;
  if st = 'Ready to pay' then
    ev := _publish('finance.invoice.approved',
                   jsonb_build_object('invoice', i.id, 'amount', coalesce(i.pay_amount, i.amount)), i.trace);
  end if;
  return a || jsonb_build_object('status', st, 'event', ev);
end $$;

-- ---------------------------------------------------------------- 8. what it all adds up to

-- The trial balance. Debits and credits by account and fund, from posted entries only.
create or replace view trial_balance with (security_invoker = true) as
select l.fund, r.id as account, r.key, r.name,
       fasrg_class(r.data -> 'fasrg') as class,
       e.period,
       sum(l.debit) as debits, sum(l.credit) as credits,
       sum(l.debit) - sum(l.credit) as balance
  from journal_lines l
  join journal_entries e on e.id = l.entry
  join records r on r.id = l.account
 where e.status = 'Posted'
 group by l.fund, r.id, r.key, r.name, r.data, e.period;

-- Both ledgers side by side, so the Budget screen keeps reading what it always read and a person can see the
-- budget subledger and the general ledger for one account without holding two ideas at once.
create or replace view account_activity with (security_invoker = true) as
select r.id as account, r.key, r.name, r.data -> 'fasrg' ->> 'fund' as fund,
       fasrg_class(r.data -> 'fasrg') as class,
       coalesce((select sum(case b.kind when 'encumbrance' then b.amount when 'liquidation' then -b.amount else 0 end)
                   from ledger b where b.account = r.id), 0) as encumbered,
       coalesce((select sum(b.amount) from ledger b where b.account = r.id and b.kind = 'expense'), 0) as spent_subledger,
       coalesce((select sum(l.debit) from journal_lines l join journal_entries e on e.id = l.entry
                  where l.account = r.id and e.status = 'Posted'), 0) as debits,
       coalesce((select sum(l.credit) from journal_lines l join journal_entries e on e.id = l.entry
                  where l.account = r.id and e.status = 'Posted'), 0) as credits
  from records r where r.kind = 'account_code';

-- Is the whole ledger in balance, and is every fund? One answer, for the Journal screen and for BF-08's checklist.
create or replace function trial_balance_check(p_period date default null)
returns table (fund text, debits numeric, credits numeric, difference numeric)
language sql stable set search_path = public, pg_temp as $$
  select l.fund, sum(l.debit), sum(l.credit), sum(l.debit) - sum(l.credit)
    from journal_lines l join journal_entries e on e.id = l.entry
   where e.status = 'Posted' and (p_period is null or e.period = p_period)
   group by l.fund order by l.fund
$$;

revoke all on function _post_from_rules(text, bigint, text, text, uuid, numeric, date) from public, anon, authenticated;
select _hand_functions_to_app();
