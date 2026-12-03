-- 0141 Phase 9, switching over: UX-09 guided setup, MG-01 import from the current system, MG-02 parallel run,
-- MG-03 cut-over checklist.
--
-- UX-09. A setup checklist on the stack's Overview until it is complete. Each step reads what is already in the
-- database (accounts, vendors, budget, bank accounts linked to cash, the board threshold and its basis, approvers, the
-- district's own investment policy, the opening balances) and says what it unlocks. It adds no settings of its own.
-- The investment step is there because the investment rules (BF-24) rest on the district's own adopted policy, which
-- only the district can load: nothing is invested until it is uploaded and attested.
--
-- MG-01. No sample export from another system (MG/) has been supplied, so the district's data comes in through this
-- stack's own templates only. Four import kinds: open purchase orders, open invoices, opening balances and history
-- summaries. The import engine's check run is the preview, naming every row that will not load and why.
--   * An open purchase order is issued here with its open amount encumbered in this fiscal year.
--   * An open invoice arrives on hold. Its liability is already in the opening balance, so nothing posts; a second
--     person confirms it before it can be paid.
--   * Opening balances build one draft journal entry per fund (source opening_balance). A second person posts it, and
--     posting refuses a fund that does not balance. Opening cash is the starting book balance in the bank
--     reconciliation: it is in the bank already, so it is never a deposit in transit.
--   * History summaries keep prior years' budget and actual by account, for comparison. They never post.
--
-- MG-02. The old system's trial balance (and budget, if given) for a month, loaded with this stack's template, and
-- the differences by account with the entries behind them.
--
-- MG-03. A dated cut-over checklist: freeze, final import, tie-out, and sign-off by the chief over finance. Signing
-- archives it as a sealed document.

insert into authority_rules (action, role_min, note, org_id)
select x.a, x.r, x.n, o.id from organizations o, (values
  ('finance.migration.import', 'Specialist', 'Accounts Payable: bring open orders, open invoices, opening balances and history in from the current system'),
  ('finance.migration.confirm', 'Manager', 'Accounts Payable: confirm a carried-over invoice so it can be paid (never whoever imported it)'),
  ('finance.cutover.manage', 'Specialist', 'Accounts Payable: keep the cut-over checklist')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

-- ------------------------------------------------------------------ MG-01 carried-over orders and invoices
create table carried_over (
  kind         text not null check (kind in ('purchase_order', 'invoice')),
  external_no  text not null check (length(trim(external_no)) > 0),   -- the number in the old system
  ref          text not null,                                        -- the PO or invoice id here
  imported_by  uuid references people(id),
  imported_at  timestamptz not null default now(),
  confirmed_by uuid references people(id),
  confirmed_at timestamptz
);
select _org_table('carried_over');
select _legal_hold_guard_on('carried_over');
alter table carried_over add primary key (org_id, kind, external_no);
create policy carried_over_staff on carried_over for select to authenticated using ((select finance_staff()));

create or replace function import_open_po(p_number text, p_vendor_key text, p_account_key text, p_department text, p_amount numeric,
                                          p_issued_on date default null, p_contract_key text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; v uuid; acct uuid; k uuid; po text; me uuid := current_person_id();
begin
  a := authorize('finance.migration.import', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_number), '') = '' or coalesce(p_amount, 0) <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'An open order needs its number in the old system and the amount still open. Fill in both.');
  end if;
  if exists (select 1 from carried_over where kind = 'purchase_order' and external_no = trim(p_number)) then
    return jsonb_build_object('allowed', false, 'reason', format('Order %s was already brought over. Leave it out of this file.', trim(p_number)));
  end if;
  v := (select id from records where kind = 'vendor' and key = p_vendor_key);
  if v is null then return jsonb_build_object('allowed', false, 'reason', format('There is no vendor %s. Load vendors first.', p_vendor_key)); end if;
  acct := record_maybe('account_code', p_account_key);
  if acct is null then return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Load the chart of accounts first.', p_account_key)); end if;
  if not exists (select 1 from org_units where id = p_department) then
    return jsonb_build_object('allowed', false, 'reason', format('There is no department %s. Use the department id from the org chart.', p_department));
  end if;
  if p_contract_key is not null then
    k := (select id from records where kind = 'contract' and key = p_contract_key);
    if k is null then return jsonb_build_object('allowed', false, 'reason', format('There is no contract %s. Load contracts first, or leave the column empty.', p_contract_key)); end if;
  end if;
  insert into purchase_orders (department, account, vendor, contract, amount, status, issued_by, issued_at)
    values (p_department, acct, v, k, p_amount, 'Issued', me, coalesce(p_issued_on, current_date)::timestamptz)
    returning id into po;
  insert into ledger (account, fiscal_year, kind, amount, source) values (acct, fiscal_year(), 'encumbrance', p_amount, po);
  insert into carried_over (kind, external_no, ref, imported_by) values ('purchase_order', trim(p_number), po, me);
  perform write_audit('finance.migration.import', 'Allowed', format('Open order %s carried over as %s, %s open', trim(p_number), po, p_amount));
  return a || jsonb_build_object('id', po);
end $$;

create or replace function import_open_invoice(p_vendor_key text, p_invoice_no text, p_invoice_date date, p_amount numeric, p_account_key text,
                                               p_po_number text default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; v uuid; acct uuid; po text; inv text; me uuid := current_person_id();
begin
  a := authorize('finance.migration.import', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_invoice_no), '') = '' or p_invoice_date is null or coalesce(p_amount, 0) <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'An open invoice needs its number, date and the amount still owed. Fill in each one.');
  end if;
  v := (select id from records where kind = 'vendor' and key = p_vendor_key);
  if v is null then return jsonb_build_object('allowed', false, 'reason', format('There is no vendor %s. Load vendors first.', p_vendor_key)); end if;
  acct := record_maybe('account_code', p_account_key);
  if acct is null then return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Load the chart of accounts first.', p_account_key)); end if;
  if exists (select 1 from invoices where vendor = v and invoice_no = trim(p_invoice_no)) then
    return jsonb_build_object('allowed', false, 'reason', format('Invoice %s from %s is already here. Leave it out of this file.', trim(p_invoice_no), p_vendor_key));
  end if;
  if p_po_number is not null then
    po := (select ref from carried_over where kind = 'purchase_order' and external_no = trim(p_po_number));
    if po is null then return jsonb_build_object('allowed', false, 'reason', format('Order %s has not been brought over. Load open orders first, or leave the column empty.', trim(p_po_number))); end if;
  end if;
  insert into invoices (vendor, invoice_no, invoice_date, amount, po, account, status, note, entered_by)
    values (v, trim(p_invoice_no), p_invoice_date, p_amount, po, acct, 'On hold',
            trim(concat_ws(' ', 'Carried over from the previous system. A second person confirms it before it can be paid.', nullif(trim(p_note), ''))), me)
    returning id into inv;
  insert into carried_over (kind, external_no, ref, imported_by) values ('invoice', p_vendor_key || ':' || trim(p_invoice_no), inv, me);
  perform write_audit('finance.migration.import', 'Allowed', format('Open invoice %s from %s carried over as %s', trim(p_invoice_no), p_vendor_key, inv));
  return a || jsonb_build_object('id', inv);
end $$;

-- The liability is already in the opening balance, so confirming posts nothing: it only lets the invoice be paid.
create or replace function confirm_carried_invoice(p_invoice text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c carried_over; i invoices;
begin
  select * into c from carried_over where kind = 'invoice' and ref = p_invoice for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('%s was not carried over from the previous system. Approve it on Accounts payable instead.', p_invoice)); end if;
  select * into i from invoices where id = p_invoice;
  a := authorize('finance.migration.confirm', dept_for('accounts_payable'), i.amount, array[c.imported_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.confirmed_by is not null or i.status <> 'On hold' then
    return refuse('finance.migration.confirm', format('%s is %s, so there is nothing to confirm. Look it up on Accounts payable.', p_invoice, lower(i.status)), p_invoice);
  end if;
  update invoices set status = 'Ready to pay' where id = p_invoice;
  update carried_over set confirmed_by = current_person_id(), confirmed_at = now() where kind = 'invoice' and ref = p_invoice;
  perform write_audit('finance.migration.confirm', 'Allowed', format('Carried-over invoice %s confirmed for payment', p_invoice));
  return a || jsonb_build_object('id', p_invoice, 'status', 'Ready to pay');
end $$;

-- ------------------------------------------------------------------ MG-01 opening balances, one draft entry per fund
create table opening_balances (
  fund      text not null check (fund ~ '^\d{3}$'),
  entry     text not null references journal_entries(id),
  as_of     date not null,
  saved_by  uuid references people(id),
  saved_at  timestamptz not null default now()
);
select _org_table('opening_balances');
select _legal_hold_guard_on('opening_balances');
alter table opening_balances add primary key (org_id, fund);
create policy opening_balances_staff on opening_balances for select to authenticated using ((select finance_staff()));

create or replace function add_opening_balance_line(p_as_of date, p_account_key text, p_debit numeric, p_credit numeric, p_memo text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; acct uuid; f text; ob opening_balances; je text; st text; b record;
begin
  a := authorize('finance.migration.import', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_as_of is null or coalesce(p_debit, 0) < 0 or coalesce(p_credit, 0) < 0 or (coalesce(p_debit, 0) = 0) = (coalesce(p_credit, 0) = 0) then
    return jsonb_build_object('allowed', false, 'reason', 'Each line needs the date of the opening balance and either a debit or a credit, not both. Fix the row.');
  end if;
  acct := record_maybe('account_code', p_account_key);
  if acct is null then return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Load the chart of accounts first.', p_account_key)); end if;
  f := (select r.data -> 'fasrg' ->> 'fund' from records r where r.id = acct);
  select * into ob from opening_balances where fund = f for update;
  if found then
    select status into st from journal_entries where id = ob.entry;
    if st <> 'Draft' then
      return jsonb_build_object('allowed', false, 'reason', format('Fund %s''s opening balance is already posted (%s). Correct it with a journal entry instead.', f, ob.entry));
    end if;
    if ob.as_of <> p_as_of then
      return jsonb_build_object('allowed', false, 'reason', format('Fund %s''s opening balance is dated %s. Use the same date on every line of a fund.', f, ob.as_of));
    end if;
    je := ob.entry;
  else
    insert into journal_entries (entry_date, period, source, description, created_by)
      values (p_as_of, date_trunc('month', p_as_of)::date, 'opening_balance', format('Opening balance, fund %s', f), current_person_id())
      returning id into je;
    insert into opening_balances (fund, entry, as_of, saved_by) values (f, je, p_as_of, current_person_id());
  end if;
  insert into journal_lines (entry, account, fund, debit, credit, memo)
    values (je, acct, f, coalesce(p_debit, 0), coalesce(p_credit, 0), nullif(trim(p_memo), ''));
  select * into b from journal_balance(je) where fund = f;
  return a || jsonb_build_object('entry', je, 'fund', f, 'debits', b.debits, 'credits', b.credits, 'difference', b.difference);
end $$;

-- A second person posts it; post_journal_entry refuses a fund that does not balance and the person who loaded it.
create or replace function post_opening_balance(p_fund text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare ob opening_balances; r jsonb;
begin
  select * into ob from opening_balances where fund = p_fund;
  if not found then
    return jsonb_build_object('allowed', false, 'reason', format('Fund %s has no opening balance loaded. Load it on Import first.', p_fund));
  end if;
  r := post_journal_entry(ob.entry);
  if (r ->> 'allowed')::boolean then
    perform _publish('finance.opening_balance.posted', jsonb_build_object('fund', p_fund, 'entry', ob.entry, 'as_of', ob.as_of), null);
  end if;
  return r;
end $$;

create or replace function opening_balance_status()
returns table (fund text, entry text, as_of date, status text, debits numeric, credits numeric, difference numeric, lines int, saved_by uuid)
language sql stable security definer set search_path = public as $$
  select o.fund, o.entry, o.as_of, e.status, coalesce(b.debits, 0), coalesce(b.credits, 0), coalesce(b.difference, 0),
         (select count(*)::int from journal_lines l where l.entry = o.entry), o.saved_by
    from opening_balances o join journal_entries e on e.id = o.entry
    left join lateral (select * from journal_balance(o.entry) x where x.fund = o.fund) b on true
   where finance_staff()
   order by o.fund
$$;
grant execute on function opening_balance_status() to authenticated;

-- Opening cash is already in the bank: it is the starting book balance, never a deposit in transit or an
-- outstanding check.
do $$ declare d text; begin
  d := pg_get_viewdef('bank_cash_movements'::regclass);
  if position('opening_balance' in d) = 0 then
    d := replace(d, 'WHERE journal_in_books(e.status)', 'WHERE journal_in_books(e.status) AND e.source IS DISTINCT FROM ''opening_balance''::text');
    if position('opening_balance' in d) = 0 then raise exception 'bank_cash_movements did not take the opening balance rule'; end if;
    execute 'create or replace view bank_cash_movements with (security_invoker = true) as ' || d;
  end if;
end $$;

-- ------------------------------------------------------------------ MG-01 history summaries (never posted)
create table finance_history (
  fiscal_year int not null check (fiscal_year between 1990 and 2100),
  account     uuid not null references records(id),
  budget      numeric(14,2),
  actual      numeric(14,2),
  saved_by    uuid references people(id),
  saved_at    timestamptz not null default now()
);
select _org_table('finance_history');
select _legal_hold_guard_on('finance_history');
alter table finance_history add primary key (org_id, fiscal_year, account);
create policy finance_history_staff on finance_history for select to authenticated using ((select finance_staff()));

create or replace function save_history_summary(p_fiscal_year int, p_account_key text, p_budget numeric, p_actual numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; acct uuid;
begin
  a := authorize('finance.migration.import', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_fiscal_year is null or p_fiscal_year >= fiscal_year() or (p_budget is null and p_actual is null) then
    return jsonb_build_object('allowed', false, 'reason', 'A history line is for a year before this one, with its budget, its actual or both. Fix the row.');
  end if;
  acct := record_maybe('account_code', p_account_key);
  if acct is null then return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Load the chart of accounts first.', p_account_key)); end if;
  insert into finance_history (fiscal_year, account, budget, actual, saved_by) values (p_fiscal_year, acct, p_budget, p_actual, current_person_id())
  on conflict (org_id, fiscal_year, account) do update set budget = excluded.budget, actual = excluded.actual, saved_by = excluded.saved_by, saved_at = now();
  return a || jsonb_build_object('fiscal_year', p_fiscal_year, 'account', p_account_key);
end $$;

-- ------------------------------------------------------------------ MG-02 parallel run
create table parallel_run_lines (
  month      date not null check (month = date_trunc('month', month)::date),
  account    uuid not null references records(id),
  balance    numeric(14,2) not null,                 -- the old system's balance at month end, debits positive
  budget     numeric(14,2),
  loaded_by  uuid references people(id),
  loaded_at  timestamptz not null default now()
);
select _org_table('parallel_run_lines');
select _legal_hold_guard_on('parallel_run_lines');
alter table parallel_run_lines add primary key (org_id, month, account);
create policy parallel_run_lines_staff on parallel_run_lines for select to authenticated using ((select finance_staff()));

create or replace function load_old_trial_balance_line(p_month date, p_account_key text, p_balance numeric, p_budget numeric default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; acct uuid;
begin
  a := authorize('finance.migration.import', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_month is null or p_balance is null then
    return jsonb_build_object('allowed', false, 'reason', 'Each line needs the month and the old system''s balance for the account. Fill in both.');
  end if;
  acct := record_maybe('account_code', p_account_key);
  if acct is null then return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Add it to the chart of accounts, or the two systems will never agree.', p_account_key)); end if;
  insert into parallel_run_lines (month, account, balance, budget, loaded_by) values (date_trunc('month', p_month)::date, acct, p_balance, p_budget, current_person_id())
  on conflict (org_id, month, account) do update set balance = excluded.balance, budget = excluded.budget, loaded_by = excluded.loaded_by, loaded_at = now();
  return a || jsonb_build_object('month', date_trunc('month', p_month)::date, 'account', p_account_key);
end $$;

-- Our posted balance at month end beside theirs, by account, with the month's entries behind each difference.
create or replace function parallel_run_diff(p_month date)
returns table (account_key text, account_name text, ours numeric, theirs numeric, difference numeric,
               budget_ours numeric, budget_theirs numeric, budget_difference numeric, entries text[])
language sql stable security definer set search_path = public as $$
  with m as (select date_trunc('month', p_month)::date as m0, (date_trunc('month', p_month) + interval '1 month - 1 day')::date as m1),
       ours as (select l.account, sum(l.debit - l.credit) as bal
                  from journal_lines l join journal_entries e on e.id = l.entry, m
                 where journal_in_books(e.status) and e.entry_date <= m.m1 group by l.account),
       theirs as (select p.account, p.balance, p.budget from parallel_run_lines p, m where p.month = m.m0),
       accts as (select account from ours union select account from theirs),
       x as (select a.account, coalesce(o.bal, 0) as ours, coalesce(t.balance, 0) as theirs,
                    (select b.amount from budget_lines b, m where b.account = a.account and b.fiscal_year = fiscal_year(m.m1)) as budget_ours, t.budget as budget_theirs
               from accts a left join ours o on o.account = a.account left join theirs t on t.account = a.account)
  select r.key, r.name, x.ours, x.theirs, x.ours - x.theirs,
         x.budget_ours, x.budget_theirs, case when x.budget_theirs is null then null else coalesce(x.budget_ours, 0) - x.budget_theirs end,
         (select array_agg(distinct e.id order by e.id) from journal_lines l join journal_entries e on e.id = l.entry, m
           where l.account = x.account and journal_in_books(e.status) and e.entry_date between m.m0 and m.m1)
    from x join records r on r.id = x.account
   where finance_staff()
     and (x.ours <> x.theirs or (x.budget_theirs is not null and coalesce(x.budget_ours, 0) <> x.budget_theirs))
   order by r.key
$$;
grant execute on function parallel_run_diff(date) to authenticated;

-- ------------------------------------------------------------------ MG-03 cut-over checklist
create sequence if not exists cutover_seq start 1;
create table cutover_plans (
  id          text not null default 'CO-' || nextval('cutover_seq'),
  cutover_on  date not null,
  status      text not null default 'Open' check (status in ('Open', 'Signed')),
  created_by  uuid references people(id),
  created_at  timestamptz not null default now(),
  signed_by   uuid references people(id),
  signed_at   timestamptz,
  snapshot    jsonb,
  sha256      text check (sha256 ~ '^[0-9a-f]{64}$'),
  document    uuid references documents(id)
);
select _org_table('cutover_plans');
select _legal_hold_guard_on('cutover_plans');
alter table cutover_plans add primary key (org_id, id);
create policy cutover_plans_staff on cutover_plans for select to authenticated using ((select finance_staff()));

create table cutover_steps (
  plan      text not null,
  n         int not null check (n between 1 and 4),
  step      text not null,
  due_on    date not null,
  done_by   uuid references people(id),
  done_at   timestamptz,
  note      text
);
select _org_table('cutover_steps');
select _legal_hold_guard_on('cutover_steps');
alter table cutover_steps add primary key (org_id, plan, n);
alter table cutover_steps add foreign key (org_id, plan) references cutover_plans(org_id, id);
create policy cutover_steps_staff on cutover_steps for select to authenticated using ((select finance_staff()));

create or replace function start_cutover(p_on date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; pid text;
begin
  a := authorize('finance.cutover.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_on is null then return jsonb_build_object('allowed', false, 'reason', 'Choose the cut-over date. The checklist is dated from it.'); end if;
  if exists (select 1 from cutover_plans where status = 'Open') then
    return jsonb_build_object('allowed', false, 'reason', 'A cut-over checklist is already open. Finish it, or keep working in that one.');
  end if;
  insert into cutover_plans (cutover_on, created_by) values (p_on, current_person_id()) returning id into pid;
  insert into cutover_steps (plan, n, step, due_on) values
    (pid, 1, 'Freeze entry in the old system', p_on - 1),
    (pid, 2, 'Final import: open orders, open invoices and opening balances, posted', p_on),
    (pid, 3, 'Tie-out: the parallel run for the last month shows no differences', p_on),
    (pid, 4, 'Sign-off by the chief over finance', p_on + 1);
  perform write_audit('finance.cutover.manage', 'Allowed', format('Cut-over checklist %s started for %s', pid, p_on));
  return a || jsonb_build_object('id', pid);
end $$;

create or replace function complete_cutover_step(p_plan text, p_n int, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c cutover_plans; tie date; diffs int;
begin
  a := authorize('finance.cutover.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from cutover_plans where id = p_plan for update;
  if not found or c.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('There is no open checklist %s. Start one on Switching over.', p_plan));
  end if;
  if p_n not between 1 and 3 then
    return refuse('finance.cutover.manage', 'The last step is the sign-off by the chief over finance. Use Sign off for it.', p_plan);
  end if;
  if exists (select 1 from cutover_steps where plan = p_plan and n < p_n and done_at is null) then
    return refuse('finance.cutover.manage', 'The steps go in order. Finish the step before this one first.', p_plan);
  end if;
  if p_n = 1 and coalesce(trim(p_note), '') = '' then
    return refuse('finance.cutover.manage', 'Say how entry in the old system was frozen and from when. The note is kept with the checklist.', p_plan);
  end if;
  if p_n = 2 then
    if not exists (select 1 from opening_balances o join journal_entries e on e.id = o.entry where e.status = 'Posted') then
      return refuse('finance.cutover.manage', 'No opening balance has been posted yet. Load and post them on Switching over first.', p_plan);
    end if;
    if exists (select 1 from opening_balances o join journal_entries e on e.id = o.entry where e.status = 'Draft') then
      return refuse('finance.cutover.manage', 'An opening balance is loaded but not posted. Post every fund first.', p_plan);
    end if;
  end if;
  if p_n = 3 then
    tie := (date_trunc('month', c.cutover_on) - interval '1 month')::date;
    if not exists (select 1 from parallel_run_lines where month = tie) then
      return refuse('finance.cutover.manage', format('The old system''s trial balance for %s has not been loaded. Load it on Import, then check the differences.', to_char(tie, 'FMMonth YYYY')), p_plan);
    end if;
    select count(*) into diffs from parallel_run_diff(tie);
    if diffs > 0 then
      return refuse('finance.cutover.manage', format('The parallel run for %s still shows %s differences. Clear them before the tie-out is done.', to_char(tie, 'FMMonth YYYY'), diffs), p_plan);
    end if;
  end if;
  update cutover_steps set done_by = current_person_id(), done_at = now(), note = nullif(trim(p_note), '') where plan = p_plan and n = p_n and done_at is null;
  perform write_audit('finance.cutover.manage', 'Allowed', format('Cut-over %s step %s done', p_plan, p_n));
  return a || jsonb_build_object('plan', p_plan, 'step', p_n);
end $$;

-- The chief over finance signs. Signing archives the checklist as a sealed document.
create or replace function sign_cutover(p_plan text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); c cutover_plans; snap jsonb; sha text; f jsonb;
begin
  if me is null or not chief_over(me, dept_for('accounts_payable')) then
    return refuse('finance.cutover.sign', 'Only the chief over finance signs off a cut-over. Ask the CFO.', p_plan);
  end if;
  select * into c from cutover_plans where id = p_plan for update;
  if not found or c.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('There is no open checklist %s. Look it up on Switching over.', p_plan));
  end if;
  if exists (select 1 from cutover_steps where plan = p_plan and n < 4 and done_at is null) then
    return refuse('finance.cutover.sign', 'Freeze, final import and tie-out all have to be done before sign-off. Finish them first.', p_plan);
  end if;
  update cutover_steps set done_by = me, done_at = now() where plan = p_plan and n = 4;
  select jsonb_build_object('plan', c.id, 'cutover_on', c.cutover_on, 'signed_by', me, 'signed_at', now(),
           'steps', (select jsonb_agg(jsonb_build_object('n', s.n, 'step', s.step, 'due_on', s.due_on, 'done_by', s.done_by, 'done_at', s.done_at, 'note', s.note) order by s.n)
                       from cutover_steps s where s.plan = p_plan),
           'opening_balances', (select jsonb_agg(to_jsonb(o)) from opening_balance_status() o))
    into snap;
  sha := encode(sha256(convert_to(snap::text, 'UTF8')), 'hex');
  f := file_document(format('Cut-over checklist %s, %s', c.id, c.cutover_on), 'cutover', sha, null, jsonb_build_array(jsonb_build_object('kind', 'cutover', 'id', c.id)));
  update cutover_plans set status = 'Signed', signed_by = me, signed_at = now(), snapshot = snap, sha256 = sha, document = (f ->> 'id')::uuid where id = p_plan;
  perform write_audit('finance.cutover.sign', 'Allowed', format('Cut-over %s signed off', p_plan));
  perform _publish('finance.cutover.signed', jsonb_build_object('plan', p_plan, 'cutover_on', c.cutover_on, 'sha256', sha), null);
  return jsonb_build_object('allowed', true, 'id', p_plan, 'sha256', sha);
end $$;

-- ------------------------------------------------------------------ UX-09 guided setup
create or replace function finance_setup_checklist()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare s jsonb := '[]'; n int; m int; bt settings;
begin
  if not finance_staff() then return jsonb_build_object('allowed', false, 'reason', 'Only finance staff see the setup checklist. Ask finance.'); end if;

  n := (select count(*) from records where kind = 'account_code');
  s := s || jsonb_build_object('key', 'accounts', 'title', 'Import the chart of accounts', 'done', n > 0, 'detail', format('%s accounts', n),
    'unlocks', 'Coding, budgets and the journal', 'page', 'import', 'how', 'Use the Chart of accounts template on Import.');
  n := (select count(*) from records where kind = 'vendor');
  s := s || jsonb_build_object('key', 'vendors', 'title', 'Import vendors', 'done', n > 0, 'detail', format('%s vendors', n),
    'unlocks', 'Purchase orders and invoices', 'page', 'import', 'how', 'Use the Vendors template on Import.');
  n := (select count(*) from budget_lines where fiscal_year = fiscal_year());
  s := s || jsonb_build_object('key', 'budget', 'title', 'Load this year''s budget', 'done', n > 0, 'detail', format('%s budget lines', n),
    'unlocks', 'Budget checks on every requisition', 'page', 'import', 'how', 'Use the Budgets template on Import.');
  n := (select count(*) from bank_cash_accounts);
  m := (select count(*) from cash_by_fund where bank_account is null);
  s := s || jsonb_build_object('key', 'bank', 'title', 'Link bank accounts to cash', 'done', n > 0 and m = 0,
    'detail', case when m > 0 then format('%s cash accounts are not in a bank account', m) else format('%s cash accounts linked', n) end,
    'unlocks', 'Deposits, payment runs and bank reconciliation', 'page', 'bank-accounts', 'how', 'Say which cash account each bank account holds on Bank accounts.');
  select * into bt from settings where key = 'board_threshold' order by (org_id is distinct from current_org()) limit 1;
  s := s || jsonb_build_object('key', 'thresholds', 'title', 'Set the purchasing thresholds and their policy basis',
    'done', bt.set_by is not null and coalesce(trim(bt.board_action), '') <> '',
    'detail', case when bt.set_by is null then 'Not set by the district yet' else format('Set under %s', coalesce(bt.board_action, 'no board action recorded')) end,
    'unlocks', 'The board approval check on contracts and purchases', 'page', 'settings', 'how', 'Set the board threshold with the board action that adopted it on Settings.');
  n := (select count(distinct ra.person_id) from role_assignments ra where ra.department_id = dept_for('accounts_payable') and (ra.ends is null or ra.ends >= current_date));
  m := (select count(distinct ra.person_id) from role_assignments ra where ra.department_id in (dept_for('accounts_payable'), dept_for('purchasing'))
          and (ra.ends is null or ra.ends >= current_date) and person_rank(ra.person_id, ra.department_id) >= role_rank('Manager'));
  s := s || jsonb_build_object('key', 'approvers', 'title', 'Name the approvers', 'done', n >= 2 and m >= 1,
    'detail', format('%s people in Accounts Payable, %s managers or above', n, m),
    'unlocks', 'Two-person approval: no one approves their own work', 'page', 'settings', 'how', 'The System Architect assigns roles in Core; load them with the Staff and accounts template.');
  n := (select count(*) from investment_policies where status = 'Attested' and next_review_on >= current_date);
  s := s || jsonb_build_object('key', 'investment_policy', 'title', 'Load the district''s investment policy', 'done', n > 0,
    'detail', case when n > 0 then 'Uploaded and attested' else 'Not loaded: nothing can be invested until it is' end,
    'unlocks', 'Investments, checked against the district''s own adopted policy', 'page', 'investments',
    'how', 'The chief over finance uploads the board-adopted policy and attests it on Investments.');
  n := (select count(*) from opening_balances o join journal_entries e on e.id = o.entry where e.status = 'Posted');
  m := (select count(*) from opening_balances o join journal_entries e on e.id = o.entry where e.status = 'Draft');
  s := s || jsonb_build_object('key', 'opening_balances', 'title', 'Bring over the opening balances', 'done', n > 0 and m = 0,
    'detail', format('%s funds posted, %s waiting to be posted', n, m),
    'unlocks', 'Cash, fund balance and the bank reconciliation''s starting book balance', 'page', 'switching-over', 'how', 'Load them with the Opening balances template; a second person posts each fund.');

  return jsonb_build_object('allowed', true, 'steps', s,
    'done', (select count(*) from jsonb_array_elements(s) x where (x ->> 'done')::boolean), 'total', jsonb_array_length(s),
    'complete', not exists (select 1 from jsonb_array_elements(s) x where not (x ->> 'done')::boolean));
end $$;
grant execute on function finance_setup_checklist() to authenticated;

-- ------------------------------------------------------------------ import kinds
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''open_purchase_orders''' in d) = 0 then
    d := replace(d, $x$  when 'account_codes' then$x$, $x$  when 'open_purchase_orders' then
    perform _ok(import_open_po(_cell(r,'number'), _cell(r,'vendor_key'), _cell(r,'account_key'), _cell(r,'department'), _cell(r,'open_amount')::numeric,
                               _cell(r,'issued_on')::date, _cell(r,'contract_key')));
    return 'Open order ' || _cell(r,'number') || ': ' || _cell(r,'open_amount');
  when 'open_invoices' then
    perform _ok(import_open_invoice(_cell(r,'vendor_key'), _cell(r,'invoice_no'), _cell(r,'invoice_date')::date, _cell(r,'amount_owed')::numeric,
                                    _cell(r,'account_key'), _cell(r,'po_number'), _cell(r,'note')));
    return 'Open invoice ' || _cell(r,'invoice_no') || ' from ' || _cell(r,'vendor_key') || ', on hold until a second person confirms it';
  when 'opening_balances' then
    res := _ok(add_opening_balance_line(_cell(r,'as_of')::date, _cell(r,'account_key'), _cell(r,'debit')::numeric, _cell(r,'credit')::numeric, _cell(r,'memo')));
    return format('Fund %s so far: debits %s, credits %s%s', res ->> 'fund', res ->> 'debits', res ->> 'credits',
                  case when (res ->> 'difference')::numeric = 0 then ' (balanced)' else format(' (out by %s)', abs((res ->> 'difference')::numeric)) end);
  when 'history_summaries' then
    perform _ok(save_history_summary(_cell(r,'fiscal_year')::int, _cell(r,'account_key'), _cell(r,'budget')::numeric, _cell(r,'actual')::numeric));
    return 'History ' || _cell(r,'fiscal_year') || ' ' || _cell(r,'account_key');
  when 'old_trial_balance' then
    perform _ok(load_old_trial_balance_line(_cell(r,'month')::date, _cell(r,'account_key'), _cell(r,'balance')::numeric, _cell(r,'budget')::numeric));
    return 'Old trial balance ' || _cell(r,'month') || ' ' || _cell(r,'account_key');
  when 'account_codes' then$x$);
    if position('when ''open_purchase_orders''' in d) = 0 then raise exception '_import_row did not take the switching-over kinds'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
('open_purchase_orders', 'Open purchase orders', 'Orders still open in the system the district is leaving, with the amount still open. Each is issued here and encumbered in this fiscal year. Load vendors, the chart of accounts and contracts first.', 'Accounts Payable (Specialist and above)', '[{"name": "number", "required": true, "type": "text", "help": "The order number in the old system. Kept, so it is never brought over twice.", "example": "P2026-01188"}, {"name": "vendor_key", "required": true, "type": "vendor number", "help": "", "example": "V-1001"}, {"name": "account_key", "required": true, "type": "account key", "help": "", "example": "SUP"}, {"name": "department", "required": true, "type": "org unit id", "help": "The department that placed the order.", "example": "maintenance"}, {"name": "open_amount", "required": true, "type": "number", "help": "What is still open on it, not the original amount.", "example": "1250.00"}, {"name": "issued_on", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2026-05-04"}, {"name": "contract_key", "required": false, "type": "contract number", "help": "", "example": ""}]'::jsonb, 43),
('open_invoices', 'Open invoices', 'Invoices owed but not yet paid in the old system. Each arrives on hold, posts nothing (the liability is in the opening balance), and is paid only after a second person confirms it.', 'Accounts Payable (Specialist and above)', '[{"name": "vendor_key", "required": true, "type": "vendor number", "help": "", "example": "V-1001"}, {"name": "invoice_no", "required": true, "type": "text", "help": "The vendor''s invoice number.", "example": "INV-55120"}, {"name": "invoice_date", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-06-20"}, {"name": "amount_owed", "required": true, "type": "number", "help": "What is still owed.", "example": "840.00"}, {"name": "account_key", "required": true, "type": "account key", "help": "", "example": "SUP"}, {"name": "po_number", "required": false, "type": "text", "help": "The old system''s order number, if the order was brought over too.", "example": ""}, {"name": "note", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 44),
('opening_balances', 'Opening balances', 'The balance of every account on the day the district switches over, one line per account, debits and credits. Each fund becomes one journal entry; a second person posts it, and a fund that does not balance is refused.', 'Accounts Payable (Specialist and above)', '[{"name": "as_of", "required": true, "type": "date YYYY-MM-DD", "help": "The switch-over date. The same on every line of a fund.", "example": "2026-07-01"}, {"name": "account_key", "required": true, "type": "account key", "help": "", "example": "CASH-199"}, {"name": "debit", "required": false, "type": "number", "help": "Use debit or credit, not both.", "example": "250000.00"}, {"name": "credit", "required": false, "type": "number", "help": "", "example": ""}, {"name": "memo", "required": false, "type": "text", "help": "", "example": "Operating account"}]'::jsonb, 45),
('history_summaries', 'History summaries', 'Budget and actual by account for years before this one, for comparison. They are never posted.', 'Accounts Payable (Specialist and above)', '[{"name": "fiscal_year", "required": true, "type": "year", "help": "By its ending year.", "example": "2025"}, {"name": "account_key", "required": true, "type": "account key", "help": "", "example": "SUP"}, {"name": "budget", "required": false, "type": "number", "help": "", "example": "150000"}, {"name": "actual", "required": false, "type": "number", "help": "", "example": "142310.55"}]'::jsonb, 46),
('old_trial_balance', 'Old system trial balance', 'The old system''s trial balance (and budget, if you have it) at the end of a month, for the parallel run. Debits positive, credits negative.', 'Accounts Payable (Specialist and above)', '[{"name": "month", "required": true, "type": "date YYYY-MM-DD", "help": "Any day in the month.", "example": "2026-06-30"}, {"name": "account_key", "required": true, "type": "account key", "help": "", "example": "SUP"}, {"name": "balance", "required": true, "type": "number", "help": "Debits positive, credits negative.", "example": "142310.55"}, {"name": "budget", "required": false, "type": "number", "help": "", "example": "150000"}]'::jsonb, 47)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
