-- 0605: ledger work, bills and requests in fewer steps (docs/work-orders/2026-12-23-erp-office-speed.md).
--   * A draft entry can be changed or dropped by whoever wrote it. Before this, a draft that did not balance could only sit there.
--   * A stack of drafts is posted, and a stack of bills approved, in one press. Each one still passes every check it passed alone.
--   * One payment covers all of a vendor's bills in a run, from one fund. The bank sees one check, so the books hold one entry.
--   * A bill with no purchase order can be split between accounts. Bills that come every month are entered from a list.
--   * One page for an account. Requests for next year are written now and sent when that year opens.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0605: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ draft entries
create function _my_draft(p_entry text) returns text language plpgsql stable security definer set search_path = public as $$
declare e journal_entries;
begin
  select * into e from journal_entries where id = p_entry;
  if not found then return format('There is no entry %s. Check the number on the Journal screen.', p_entry); end if;
  if e.status <> 'Draft' then return format('%s is already %s, so it stays as it is. Reverse it on the Journal screen if it is wrong.', p_entry, lower(e.status)); end if;
  if e.created_by is distinct from current_person_id() then return format('%s was written by %s. Only the writer changes a draft, so that whoever posts it is always a second person. Copy it to start your own.', p_entry, coalesce((select full_name from people where id = e.created_by), 'the system')); end if;
  if not (coalesce(e.source, 'Manual') = 'Manual' or exists (select 1 from journal_templates t where t.id = e.source)) then return format('%s was drafted by another screen (%s). Change it there.', p_entry, e.source); end if;
  return null;
end $$;

create function change_journal_draft(p_entry text, p_date date, p_description text, p_lines jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; stop text; missing text; bad text; d date;
begin
  a := authorize('finance.journal.enter', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  perform 1 from journal_entries where id = p_entry for update;
  stop := _my_draft(p_entry);
  if stop is not null then return refuse('finance.journal.enter', stop, p_entry); end if;
  if coalesce(trim(p_description), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'The entry has no description. Say what it is for, so the next person reading the ledger knows.'); end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) < 2 then
    return jsonb_build_object('allowed', false, 'reason', 'An entry needs at least two lines. Add something debited and something credited.'); end if;
  select string_agg(distinct l ->> 'account', ', ') into missing from jsonb_array_elements(p_lines) l where record_maybe('account_code', l ->> 'account') is null;
  if missing is not null then return jsonb_build_object('allowed', false, 'reason', format('There is no account %s. Open it in the chart of accounts first.', missing)); end if;
  select coalesce(p_date, entry_date) into d from journal_entries where id = p_entry;
  update journal_entries set entry_date = d, period = date_trunc('month', d)::date, description = trim(p_description) where id = p_entry;
  delete from journal_lines where entry = p_entry;
  insert into journal_lines (entry, account, fund, debit, credit, memo)
    select p_entry, r.id, r.data -> 'fasrg' ->> 'fund', coalesce((l.v ->> 'debit')::numeric, 0), coalesce((l.v ->> 'credit')::numeric, 0), nullif(l.v ->> 'memo', '')
      from jsonb_array_elements(p_lines) with ordinality l(v, n) join records r on r.id = record_maybe('account_code', l.v ->> 'account') order by l.n;
  bad := journal_unbalanced(p_entry);
  perform write_audit('finance.journal.enter', 'Allowed', format('%s: draft changed', p_entry));
  return a || jsonb_build_object('id', p_entry, 'balanced', bad is null, 'reason_unbalanced', bad, 'period_closed', period_closed_reason(d));
end $$;

create function drop_journal_draft(p_entry text, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; stop text; e journal_entries;
begin
  a := authorize('finance.journal.enter', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from journal_entries where id = p_entry for update;
  stop := _my_draft(p_entry);
  if stop is not null then return refuse('finance.journal.enter', stop, p_entry); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why the draft is not needed. It stays in the audit log.'); end if;
  -- It never reached the books. What it said is kept in the audit log.
  perform write_audit('finance.journal.drop', 'Allowed', format('%s dropped before posting: %s. Why: %s. It held %s', p_entry, e.description, trim(p_reason),
    (select string_agg(format('%s %s %s', r.key, case when l.debit > 0 then 'debit' else 'credit' end, to_char(greatest(l.debit, l.credit), 'FM999,999,999,990.00')), '; ' order by l.id) from (select * from journal_lines where entry = p_entry order by id limit 40) l join records r on r.id = l.account)));
  delete from journal_entries where id = p_entry;
  return a || jsonb_build_object('id', p_entry);
end $$;

-- What a stack of single acts came to: how many went through, and each one that did not, with why.
create function _stack_of(p_ids text[]) returns text language sql immutable set search_path = public as $$
  select case when coalesce(cardinality(p_ids), 0) = 0 then 'Nothing is chosen. Tick at least one and press again.' when cardinality(p_ids) > 500 then 'That is more than 500 at once. Do them in smaller stacks.' end $$;

create function post_journal_entries(p_entries text[]) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '60s' as $$
declare x text; r jsonb; n int := 0; left_ jsonb := '[]'; stop text := _stack_of(p_entries);
begin
  if stop is not null then return jsonb_build_object('allowed', false, 'reason', stop); end if;
  for x in select distinct unnest(p_entries) order by 1 loop
    r := post_journal_entry(x);
    if coalesce((r ->> 'allowed')::boolean, false) then n := n + 1; else left_ := left_ || jsonb_build_object('id', x, 'reason', r ->> 'reason'); end if;
  end loop;
  return jsonb_build_object('allowed', n > 0, 'reason', case when n = 0 then left_ -> 0 ->> 'reason' end, 'done', n, 'left', left_);
end $$;

create function approve_invoices(p_invoices text[]) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '60s' as $$
declare x text; i invoices; r jsonb; n int := 0; second_ int := 0; left_ jsonb := '[]'; stop text := _stack_of(p_invoices);
begin
  if stop is not null then return jsonb_build_object('allowed', false, 'reason', stop); end if;
  for x in select distinct unnest(p_invoices) order by 1 loop
    select * into i from invoices where id = x;
    if not found then left_ := left_ || jsonb_build_object('id', x, 'reason', 'There is no bill with that number. Check it on the Accounts payable screen.'); continue; end if;
    if i.tax > 0 then left_ := left_ || jsonb_build_object('id', x, 'reason', 'Sales tax was billed, so it is not approved in a stack. Open it by itself.'); continue; end if;
    r := approve_invoice(x);
    if coalesce((r ->> 'allowed')::boolean, false) then n := n + 1; if r ->> 'status' = 'Needs second approval' then second_ := second_ + 1; end if;
    else left_ := left_ || jsonb_build_object('id', x, 'reason', r ->> 'reason'); end if;
  end loop;
  return jsonb_build_object('allowed', n > 0, 'reason', case when n = 0 then left_ -> 0 ->> 'reason' end, 'done', n, 'second', second_, 'left', left_);
end $$;

-- ------------------------------------------------------------------ one payment for a vendor's bills
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'one_payment_per_vendor', 'true'::jsonb, 'A district choice. No law sets it.', 'Finance', 'Pay a vendor''s bills together',
       'When on, a payment run sends each vendor one check or ACH for all of its bills in the run that are paid from the same fund, and the stub lists them. When off, every bill gets its own payment.', 'boolean', 'cfo'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'one_payment_per_vendor');

-- Each bill keeps its own row, so what was paid on it is never in doubt. Bills on one check share its number and entry;
-- all but the first point at the first.
alter table payments add column paid_with text;
comment on column payments.paid_with is 'The payment whose check or ACH also covers this bill. Empty for the payment that carries the number.';
drop index payments_number;
create unique index payments_number on payments (org_id, coalesce(bank_account::text, 'none'), number) where paid_with is null;
create index payments_paid_with on payments (org_id, paid_with) where paid_with is not null;

create or replace function finance_on_payment_released(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; g record; i invoices; je text; ba uuid; m text; pid text; lead text; n bigint; to_ text; vname text; run_ text; together boolean := coalesce((_setting('one_payment_per_vendor') #>> '{}')::boolean, true); what text;
begin
  select * into e from events where id = p_event; run_ := e.payload ->> 'run';
  for g in with b as (select x.id, x.vendor, x.invoice_no, x.invoice_date, coalesce(x.account, (select po.account from purchase_orders po where po.id = x.po)) as acct, coalesce(x.pay_amount, x.amount) as amt from invoices x where x.run = run_)
      select b.vendor, r.data -> 'fasrg' ->> 'fund' as fund, array_agg(b.id order by b.id) as ids, array_agg(b.acct order by b.id) as accts, sum(b.amt) as amt, count(*) as bills,
             string_agg(b.invoice_no, ', ' order by b.id) as nos, string_agg(format('%s dated %s: %s', b.invoice_no, to_char(b.invoice_date, 'FMMonth FMDD, YYYY'), to_char(b.amt, 'FM$999,999,999,990.00')), E'\n' order by b.id) as listed
        from b join records r on r.id = b.acct group by b.vendor, 2, case when together then '' else b.id end order by min(b.id) loop
    select name into vname from records where id = g.vendor;
    what := format('%s %s paid in %s', vname, case when length(g.nos) > 200 then format('%s bills', g.bills) else g.nos end, run_);
    if g.bills = 1 and not exists (select 1 from invoice_accounts where invoice = g.ids[1]) then
      je := _post_from_rules('finance.payment.released', p_event, g.ids[1], what, g.accts[1], g.amt);
    else
      je := _post_parts_from_rules('finance.payment.released', p_event, g.ids[1], what,
        (select jsonb_agg(jsonb_build_object('account', y.account, 'amount', y.amount) order by y.amount desc, y.account) from (select p.account, sum(p.amount) as amount from unnest(g.ids) u(id), _invoice_parts(u.id) p group by 1) y));
    end if;
    select coalesce(vp.payment_method, 'check'), vp.remittance_email into m, to_ from vendor_profiles vp where vp.vendor = g.vendor;
    ba := case when je is null then null else _entry_bank_account(je) end;
    n := _next_payment_number(ba); lead := null;
    for i in select * from invoices where id = any (g.ids) order by id loop
      insert into payments (invoice, run, vendor, method, amount, bank_account, number, entry, paid_with)
        values (i.id, run_, i.vendor, coalesce(m, 'check'), coalesce(i.pay_amount, i.amount), ba, n, je, lead) returning id into pid;
      lead := coalesce(lead, pid);
      update payments set reissued_in = pid where invoice = i.id and status = 'Voided' and reissued_in is null;
    end loop;
    if coalesce((_setting('remittance_email') #>> '{}')::boolean, false) and to_ is not null then
      perform _queue_email('remittance', null, to_, vname, format('Payment %s for invoice%s %s', n, case when g.bills > 1 then 's' else '' end, g.nos),
        case when g.bills = 1 then format('%s has paid invoice %s, by %s, payment number %s.', (select name from organizations where id = current_org()), g.listed, case coalesce(m, 'check') when 'ach' then 'ACH' else coalesce(m, 'check') end, n)
          else format(E'%s has sent %s, by %s, payment number %s. It pays:\n\n%s', (select name from organizations where id = current_org()), to_char(g.amt, 'FM$999,999,999,990.00'), case coalesce(m, 'check') when 'ach' then 'ACH' else coalesce(m, 'check') end, n, g.listed) end);
    end if;
  end loop;
end $$;

-- A check is one piece of paper: voiding any bill on it voids it all, and every bill goes back to ready.
create function _payment_group(p_payment text) returns setof payments language sql stable security definer set search_path = public as $$
  select q.* from payments p join payments q on q.id = coalesce(p.paid_with, p.id) or q.paid_with = coalesce(p.paid_with, p.id) where p.id = p_payment order by q.paid_with nulls first, q.invoice $$;

create or replace function void_payment(p_payment text, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; p payments; q payments; i invoices; r payment_runs; e journal_entries; when_ date; je text; signed text; po purchase_orders; open_ numeric; total numeric; bills text[];
begin
  select * into p from payments where id = p_payment for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no payment %s. Check the number on the Payment runs screen.', p_payment)); end if;
  select sum(amount), array_agg(invoice order by invoice) into total, bills from _payment_group(p_payment);
  select * into r from payment_runs where id = p.run;
  a := authorize('finance.payment.void', dept_for('accounts_payable'), total, array_remove(array[r.released_by], null));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p.status = 'Voided' then return jsonb_build_object('allowed', false, 'reason', format('%s is already voided. Reissue it from the Payment runs screen if the vendor still needs paying.', p_payment)); end if;
  if coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say why the payment is being voided. It stays on the record and on the reversing entry.');
  end if;

  -- Cleared on a reconciliation someone signed: voiding would make that reconciliation stop agreeing with the books.
  select b.statement into signed from bank_lines b join reconciliations rc on rc.statement = b.statement where b.matched_entry = p.entry limit 1;
  if signed is not null then
    return refuse('finance.payment.void', format('%s cleared the bank on statement %s, and that reconciliation is signed. Voiding it would make the signed reconciliation stop agreeing with the books. Record a correcting entry on the Journal screen instead, with the reason.', p_payment, signed), p_payment);
  end if;

  -- The reversal goes in today if this month is open, otherwise the first open month after today.
  if p.entry is not null then
    select * into e from journal_entries where id = p.entry;
    when_ := case when period_is_closed(current_date) then first_open_month(current_date) else current_date end;
    if when_ is null then return refuse('finance.payment.void', 'Every month up to now is closed, so the reversal has nowhere to go. Reopen this month first.', p_payment); end if;
  end if;
  -- Cleared on a statement nobody has signed yet: take the match off, so the line asks a person again.
  update bank_lines set matched_entry = null, match_kind = null, matched_by = null, matched_at = null, note = format('Was matched to %s, which was voided: %s', p_payment, trim(p_reason)) where matched_entry = p.entry;
  if p.entry is not null then
    insert into journal_entries (entry_date, period, source, description, reverses, created_by)
      values (when_, date_trunc('month', when_)::date, coalesce(p.paid_with, p.id), format('Void of %s (%s): %s', coalesce(p.paid_with, p.id), e.description, trim(p_reason)), e.id, null) returning id into je;
    insert into journal_lines (entry, account, fund, debit, credit, memo)
      select je, l.account, l.fund, l.credit, l.debit, format('Void of %s', coalesce(p.paid_with, p.id)) from journal_lines l where l.entry = e.id;
    update journal_entries set status = 'Posted', posted_by = current_person_id(), posted_at = now() where id = je;
    update journal_entries set status = 'Reversed', reversed_by = je where id = e.id;
  end if;

  for q in select * from _payment_group(p_payment) loop
    select * into i from invoices where id = q.invoice for update;
    update invoices set status = 'Ready to pay', run = null where id = i.id;
    if exists (select 1 from invoice_accounts where invoice = i.id) or exists (select 1 from purchase_orders o where o.id = i.po and o.lined) then
      insert into ledger (account, fiscal_year, kind, amount, source) select x.account, fiscal_year(coalesce(when_, current_date)), 'expense', -x.amount, q.id from _invoice_parts(i.id) x;
      update purchase_orders set status = 'Received' where id = i.po and status = 'Closed';
      -- Set aside again what this payment used, in each account, never more than the order still has to pay there.
      insert into ledger (account, fiscal_year, kind, amount, source)
        select x.account, fiscal_year(coalesce(when_, current_date)), 'encumbrance', z.back, i.po
          from _invoice_parts(i.id) x join _po_accounts(i.po) o on o.account = x.account
          cross join lateral (select least(x.amount, o.amount - coalesce((select w.amount from _po_open(i.po) w where w.account = x.account), 0)
                 - coalesce((select sum(y.amount) from invoices v, _invoice_parts(v.id) y where v.po = i.po and v.id <> i.id and v.status = 'Paid' and y.account = x.account), 0)) back) z
         where z.back > 0;
    else
      insert into ledger (account, fiscal_year, kind, amount, source)
        values (coalesce(i.account, (select account from purchase_orders where id = i.po)), fiscal_year(coalesce(when_, current_date)), 'expense', -q.amount, q.id);
      if i.po is not null then
        select * into po from purchase_orders where id = i.po for update;
        if po.status = 'Closed' then
          select coalesce(sum(case kind when 'encumbrance' then amount when 'liquidation' then -amount end), 0) into open_ from ledger where source = po.id;
          update purchase_orders set status = 'Received' where id = po.id;
          insert into ledger (account, fiscal_year, kind, amount, source)
            values (po.account, fiscal_year(coalesce(when_, current_date)), 'encumbrance', least(q.amount, greatest(po.amount - open_, 0)), po.id);
        end if;
      end if;
    end if;
    update payments set status = 'Voided', voided_by = current_person_id(), voided_at = now(), void_reason = trim(p_reason), void_entry = je where id = q.id;
    perform _publish('finance.payment.voided', jsonb_build_object('payment', q.id, 'invoice', q.invoice, 'number', q.number, 'amount', q.amount, 'reason', trim(p_reason), 'entry', je), null);
  end loop;
  perform write_audit('finance.payment.void', 'Allowed', format('%s (number %s, %s%s) voided: %s', p.id, p.number, to_char(total, 'FM$999,999,999,990.00'), case when cardinality(bills) > 1 then format(', %s bills', cardinality(bills)) else '' end, trim(p_reason)));
  return a || jsonb_build_object('payment', p.id, 'status', 'Voided', 'entry', je, 'invoice', p.invoice, 'invoices', to_jsonb(bills));
end $$;

create or replace function check_for(p_payment text) returns jsonb language sql stable security definer set search_path = public as $$
  with g as (select q.*, i.invoice_no, i.invoice_date from _payment_group(p_payment) q join invoices i on i.id = q.invoice), t as (select sum(amount) as amount, count(*) as n from g)
  select jsonb_build_object('payment', p.id, 'number', p.number::text, 'date', p.paid_on, 'amount', t.amount, 'amount_words', amount_in_words(t.amount), 'payee', v.name, 'vendor_key', v.key,
           'memo', case when t.n = 1 then format('Invoice %s dated %s', p.invoice_no, to_char(p.invoice_date, 'FMMM/FMDD/YYYY')) else format('%s invoices, listed on the stub', t.n) end,
           'lines', (select jsonb_agg(jsonb_build_object('invoice_no', g.invoice_no, 'date', g.invoice_date, 'amount', g.amount) order by g.invoice_date, g.invoice_no) from g),
           'district', (select name from organizations where id = current_org()), 'bank', (select name from records where id = p.bank_account), 'status', p.status)
    from g p join records v on v.id = p.vendor cross join t where p.paid_with is null and p.method = 'check' and finance_staff() $$;

create or replace function remittance_for(p_payment text) returns jsonb language sql stable security definer set search_path = public as $$
  with g as (select q.*, i.invoice_no, i.invoice_date from _payment_group(p_payment) q join invoices i on i.id = q.invoice)
  select jsonb_build_object('payment', p.id, 'number', p.number::text, 'method', p.method, 'paid_on', p.paid_on, 'amount', (select sum(amount) from g), 'status', p.status, 'vendor', v.name, 'vendor_key', v.key,
           'invoice', p.invoice, 'invoice_no', p.invoice_no, 'invoice_date', p.invoice_date,
           'lines', (select jsonb_agg(jsonb_build_object('invoice_no', g.invoice_no, 'date', g.invoice_date, 'amount', g.amount) order by g.invoice_date, g.invoice_no) from g),
           'district', (select name from organizations where id = current_org()))
    from g p join records v on v.id = p.vendor where p.paid_with is null and finance_staff() $$;

do $do$ begin
  perform pg_temp.swap('_open_checks()', 'null::uuid, p.amount, p.paid_on', 'null::uuid, p.amount + coalesce((select sum(q.amount) from payments q where q.paid_with = p.id), 0), p.paid_on');
  perform pg_temp.swap('_open_checks()', 'where p.method = ''check'' and not exists', 'where p.method = ''check'' and p.paid_with is null and not exists');
  perform pg_temp.swap('vendor_payments_by_year(integer)', 'count(*)::int', '(count(*) filter (where p.paid_with is null))::int');
  -- A bill with no order, split between accounts, is charged to each of them.
  perform pg_temp.swap('release_payment_run(text)', '    if i.po is not null then
      select * into po', '    if i.po is null and exists (select 1 from invoice_accounts where invoice = i.id) then
      insert into ledger (account, fiscal_year, kind, amount, source) select x.account, fiscal_year(), ''expense'', x.amount, i.id from _invoice_parts(i.id) x;
      update invoices set status = ''Paid'' where id = i.id;
      continue;
    end if;
    if i.po is not null then
      select * into po');
  -- A bill brought over from the old system, or put back after a voided check, has no matched amount of its own. The run
  -- left it out of its total and then could not be released. It is paid what the bill says.
  perform pg_temp.swap('create_payment_run(date)', 'set status = ''In payment run'', run = rid', 'set status = ''In payment run'', run = rid, pay_amount = coalesce(pay_amount, amount)');
  perform pg_temp.swap('release_payment_run(text)', '''expense'', i.pay_amount, i.id', '''expense'', coalesce(i.pay_amount, i.amount), i.id');
  perform pg_temp.swap('release_payment_run(text)', 'least(enc_left, i.pay_amount)', 'least(enc_left, coalesce(i.pay_amount, i.amount))');
end $do$;

-- ------------------------------------------------------------------ bills split between accounts, and bills that repeat
-- [{account: key, amount}] checked: every account exists, one fund, and the parts add up to the bill.
create function _bill_split(p_accounts jsonb, p_amount numeric) returns text language plpgsql stable security definer set search_path = public as $$
declare missing text; funds int; total numeric;
begin
  if p_accounts is null or jsonb_typeof(p_accounts) <> 'array' or jsonb_array_length(p_accounts) = 0 then return 'The bill has no account. Choose the account it is paid from.'; end if;
  if jsonb_array_length(p_accounts) > 100 then return 'That is more than 100 accounts. Enter it as two bills.'; end if;
  select string_agg(distinct x ->> 'account', ', ') filter (where r.id is null), count(distinct r.data -> 'fasrg' ->> 'fund'), sum((x ->> 'amount')::numeric) into missing, funds, total
    from jsonb_array_elements(p_accounts) x left join records r on r.id = record_maybe('account_code', x ->> 'account');
  if missing is not null then return format('There is no account %s. Open it in the chart of accounts first.', missing); end if;
  if exists (select 1 from jsonb_array_elements(p_accounts) x where coalesce((x ->> 'amount')::numeric, 0) <= 0) then return 'An account has no share. Every account needs a share above zero.'; end if;
  if (select count(*) <> count(distinct x ->> 'account') from jsonb_array_elements(p_accounts) x) then return 'An account is listed twice. Give it one share.'; end if;
  if funds > 1 then return 'The accounts are in more than one fund. One bill is paid from one fund, so enter a bill for each.'; end if;
  if total <> p_amount then return format('The shares add up to %s and the bill is %s. Change a share so they agree.', to_char(total, 'FM$999,999,999,990.00'), to_char(p_amount, 'FM$999,999,999,990.00')); end if;
  return null;
end $$;

create function _split_bill(p_invoice text, p_accounts jsonb) returns void language sql security definer set search_path = public as $$
  delete from invoice_accounts where invoice = p_invoice;
  insert into invoice_accounts (invoice, account, amount) select p_invoice, record_id('account_code', x ->> 'account'), (x ->> 'amount')::numeric from jsonb_array_elements(p_accounts) x where jsonb_array_length(p_accounts) > 1;
$$;

create function enter_split_invoice(p_vendor_key text, p_invoice_no text, p_invoice_date date, p_amount numeric, p_tax numeric, p_category text, p_accounts jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare stop text := _bill_split(p_accounts, p_amount); r jsonb; top_ text;
begin
  if stop is not null then return jsonb_build_object('allowed', false, 'reason', stop); end if;
  select x ->> 'account' into top_ from jsonb_array_elements(p_accounts) x order by (x ->> 'amount')::numeric desc limit 1;
  r := enter_invoice(p_vendor_key, p_invoice_no, p_invoice_date, p_amount, p_tax, null, p_category, top_);
  if r ? 'id' then perform _split_bill(r ->> 'id', p_accounts); end if;
  return r;
end $$;

create function code_split_invoice(p_invoice text, p_category text, p_accounts jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare i invoices; stop text; r jsonb; top_ text;
begin
  select * into i from invoices where id = p_invoice for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no bill %s. Check the number on the Accounts payable screen.', p_invoice)); end if;
  stop := _bill_split(p_accounts, i.amount);
  if stop is not null then return jsonb_build_object('allowed', false, 'reason', stop); end if;
  select x ->> 'account' into top_ from jsonb_array_elements(p_accounts) x order by (x ->> 'amount')::numeric desc limit 1;
  r := code_invoice(p_invoice, p_category, top_);
  if (r ->> 'allowed')::boolean then perform _split_bill(p_invoice, p_accounts); end if;
  return r;
end $$;

create sequence rb_seq; grant usage on sequence rb_seq to k12_app;
create table repeating_bills (
  id text not null default ('RB-' || nextval('rb_seq')), name text not null, vendor uuid not null references records(id), category text not null, amount numeric(14,2) not null check (amount > 0),
  accounts jsonb not null, day_of_month int not null default 1 check (day_of_month between 1 and 31), months int[] not null default '{1,2,3,4,5,6,7,8,9,10,11,12}', ends date, active boolean not null default true,
  created_by uuid references people(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now());
select _org_table('repeating_bills');
alter table repeating_bills add primary key (org_id, id);
create unique index on repeating_bills (org_id, lower(name));
create policy finance_reads on repeating_bills for select to authenticated using ((select finance_staff()));
grant select on repeating_bills to authenticated;
create trigger legal_hold_guard before delete on repeating_bills for each row execute function _legal_hold_guard();
alter table invoices add column repeats text;
create index invoices_repeats on invoices (org_id, repeats, invoice_date) where repeats is not null;

create function _ap_clerk(p_what text) returns text language sql stable security definer set search_path = public as $$
  select case when current_person_id() is null or person_rank(current_person_id(), dept_for('accounts_payable')) < 1 then format('Only Accounts Payable staff can %s. Ask Accounts Payable to do it.', p_what) end $$;

create function save_repeating_bill(p_name text, p_vendor_key text, p_category text, p_accounts jsonb, p_day int, p_months int[] default null, p_ends date default null, p_id text default null, p_active boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare stop text := _ap_clerk('set up a repeating bill'); total numeric := (select sum((x ->> 'amount')::numeric) from jsonb_array_elements(p_accounts) x); id_ text;
begin
  if stop is not null then return refuse('finance.invoice.enter', stop, p_name); end if;
  if coalesce(trim(p_name), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'The bill has no name. Give it one, like "Copier lease".'); end if;
  if p_day is null or p_day not between 1 and 31 then return jsonb_build_object('allowed', false, 'reason', 'The day of the month is a number from 1 to 31. In a shorter month the bill is dated the last day.'); end if;
  if p_months is not null and (cardinality(p_months) = 0 or exists (select 1 from unnest(p_months) m where m not between 1 and 12)) then return jsonb_build_object('allowed', false, 'reason', 'No month is chosen. Tick at least one month the bill comes in.'); end if;
  if not exists (select 1 from settings, jsonb_array_elements_text(value) c where key = 'ap_nonpo_categories' and c = p_category) then
    return refuse('finance.invoice.enter', format('%s needs a purchase order (CH(LOCAL)). A blanket order fits a bill like that.', p_category), p_name); end if;
  stop := _bill_split(p_accounts, total);
  if stop is not null then return jsonb_build_object('allowed', false, 'reason', stop); end if;
  if p_id is null then
    if exists (select 1 from repeating_bills where lower(name) = lower(trim(p_name))) then return jsonb_build_object('allowed', false, 'reason', format('There is already a repeating bill called %s. Change that one, or use another name.', trim(p_name))); end if;
    insert into repeating_bills (name, vendor, category, amount, accounts, day_of_month, months, ends, active, created_by)
      values (trim(p_name), record_id('vendor', p_vendor_key), p_category, total, p_accounts, p_day, coalesce(p_months, '{1,2,3,4,5,6,7,8,9,10,11,12}'), p_ends, coalesce(p_active, true), current_person_id()) returning id into id_;
  else
    update repeating_bills set name = trim(p_name), vendor = record_id('vendor', p_vendor_key), category = p_category, amount = total, accounts = p_accounts, day_of_month = p_day, months = coalesce(p_months, months), ends = p_ends, active = coalesce(p_active, true), updated_at = now() where id = p_id returning id into id_;
    if id_ is null then return jsonb_build_object('allowed', false, 'reason', format('There is no repeating bill %s. Check the list on the Accounts payable screen.', p_id)); end if;
  end if;
  perform write_audit('finance.repeating_bill.save', 'Allowed', format('%s: %s, %s', id_, trim(p_name), to_char(total, 'FM$999,999,990.00')));
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- Every repeating bill, with the month's bill if it is in.
create function repeating_bills_for(p_month date default current_date) returns jsonb language sql stable security definer set search_path = public as $$
  select case when not finance_staff() then jsonb_build_object('month', date_trunc('month', p_month)::date, 'bills', '[]'::jsonb) else jsonb_build_object('month', date_trunc('month', p_month)::date, 'bills', coalesce(jsonb_agg(jsonb_build_object(
      'id', b.id, 'name', b.name, 'vendor', v.name, 'vendor_key', v.key, 'category', b.category, 'amount', b.amount, 'accounts', b.accounts, 'day', b.day_of_month, 'months', b.months, 'ends', b.ends, 'active', b.active,
      'due', b.active and extract(month from p_month)::int = any (b.months) and (b.ends is null or b.ends >= date_trunc('month', p_month)::date) and i.id is null, 'invoice', i.id, 'status', i.status,
      'last', (select jsonb_build_object('amount', l.amount, 'on', l.invoice_date) from invoices l where l.repeats = b.id and l.invoice_date < date_trunc('month', p_month)::date order by l.invoice_date desc limit 1)) order by b.name), '[]')) end
    from repeating_bills b join records v on v.id = b.vendor
    left join lateral (select x.id, x.status from invoices x where x.repeats = b.id and x.invoice_date >= date_trunc('month', p_month)::date and x.invoice_date < (date_trunc('month', p_month) + interval '1 month')::date order by x.id limit 1) i on true $$;

-- p_bills: [{id, amount?, invoice_no?}]. An amount that differs from the usual is shared out in the usual proportions.
create function enter_repeating_bills(p_month date, p_bills jsonb) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '60s' as $$
declare stop text := _ap_clerk('enter bills'); m date := date_trunc('month', p_month)::date; z date := (date_trunc('month', p_month) + interval '1 month - 1 day')::date; x jsonb; b repeating_bills; amt numeric; parts jsonb; r jsonb; no_ text; n int := 0; made jsonb := '[]'; left_ jsonb := '[]'; st text;
begin
  if stop is not null then return refuse('finance.invoice.enter', stop); end if;
  if p_bills is null or jsonb_typeof(p_bills) <> 'array' or jsonb_array_length(p_bills) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Nothing is chosen. Tick at least one bill and press again.'); end if;
  for x in select value from jsonb_array_elements(p_bills) loop
    select * into b from repeating_bills where id = x ->> 'id' for update;
    if not found or not b.active then left_ := left_ || jsonb_build_object('id', x ->> 'id', 'reason', 'It is switched off. Switch it on to enter its bill.'); continue; end if;
    if exists (select 1 from invoices i where i.repeats = b.id and i.invoice_date between m and z) then left_ := left_ || jsonb_build_object('id', b.id, 'name', b.name, 'reason', 'This month''s bill is already in. Look for it on the Accounts payable screen.'); continue; end if;
    amt := coalesce(nullif(x ->> 'amount', '')::numeric, b.amount);
    if amt <= 0 then left_ := left_ || jsonb_build_object('id', b.id, 'name', b.name, 'reason', 'The amount is zero or less. Enter what the bill says.'); continue; end if;
    select jsonb_agg(jsonb_build_object('account', a.key, 'amount', s.amount)) into parts from _split_amount(amt, (select jsonb_agg(jsonb_build_object('account', record_id('account_code', y ->> 'account'), 'amount', y ->> 'amount')) from jsonb_array_elements(b.accounts) y)) s join records a on a.id = s.account where s.amount > 0;
    no_ := coalesce(nullif(trim(x ->> 'invoice_no'), ''), format('%s %s', b.name, to_char(m, 'YYYY-MM')));
    r := enter_split_invoice((select key from records where id = b.vendor), no_, least(m + (b.day_of_month - 1), z), amt, 0, b.category, parts);
    if not (r ? 'id') then left_ := left_ || jsonb_build_object('id', b.id, 'name', b.name, 'reason', r ->> 'reason'); continue; end if;
    update invoices set repeats = b.id where id = r ->> 'id';
    st := r ->> 'status';
    -- The same amount from the same vendor is what a repeating bill is. It is a duplicate only of a bill entered some other way.
    if st = 'Possible duplicate' and not exists (select 1 from invoices i where i.vendor = b.vendor and i.id <> r ->> 'id' and i.repeats is distinct from b.id and i.status <> 'On hold' and i.invoice_date between m - 45 and z + 45
         and (i.amount = amt or (invoice_digits(i.invoice_no) <> '' and invoice_digits(i.invoice_no) = invoice_digits(no_)))) then
      update invoices set status = 'Needs coding', note = null where id = r ->> 'id'; st := match_invoice(r ->> 'id');
    end if;
    n := n + 1; made := made || jsonb_build_object('id', r ->> 'id', 'name', b.name, 'status', st);
  end loop;
  return jsonb_build_object('allowed', n > 0, 'reason', case when n = 0 then left_ -> 0 ->> 'reason' end, 'done', n, 'bills', made, 'left', left_);
end $$;

-- ------------------------------------------------------------------ one page for an account
create function account_page(p_account text, p_year int default null) returns jsonb language sql stable security definer set search_path = public as $$
  with y as (select coalesce(p_year, fiscal_year()) as fy), r as (select * from records where kind = 'account_code' and key = p_account and finance_staff()),
    j as (select l.account, date_trunc('month', e.entry_date)::date as m, sum(l.debit) as debit, sum(l.credit) as credit from r join journal_lines l on l.account = r.id join journal_entries e on e.id = l.entry, y
           where journal_in_books(e.status) and not journal_is_closing(e.source) and fiscal_year(e.entry_date) in (y.fy, y.fy - 1) group by 1, 2)
  select jsonb_build_object('key', r.key, 'name', r.name, 'segments', r.data -> 'fasrg', 'year', y.fy, 'class', fasrg_class(r.data -> 'fasrg'),
    'budget', (select jsonb_build_object('budget', b.budget, 'encumbered', b.encumbered, 'spent', b.spent, 'available', b.available, 'grant', b.is_grant) from budget_status b where b.account = r.id and b.fiscal_year = y.fy),
    'before', (select jsonb_build_object('budget', b.budget, 'spent', b.spent) from budget_status b where b.account = r.id and b.fiscal_year = y.fy - 1),
    'months', coalesce((select jsonb_agg(jsonb_build_object('month', j.m, 'debit', j.debit, 'credit', j.credit) order by j.m) from j where fiscal_year(j.m) = y.fy), '[]'),
    'months_before', coalesce((select jsonb_agg(jsonb_build_object('month', j.m, 'debit', j.debit, 'credit', j.credit) order by j.m) from j where fiscal_year(j.m) = y.fy - 1), '[]')) from r, y $$;

-- ------------------------------------------------------------------ requests for next year
create sequence ny_seq; grant usage on sequence ny_seq to k12_app;
create table next_year_requests (
  id text not null default ('NY-' || nextval('ny_seq')), fiscal_year int not null, title text not null, department text not null, category text, organization text, funding text, vendor uuid not null references records(id), amount numeric(14,2) not null check (amount > 0),
  requested_by uuid not null references people(id), status text not null default 'Waiting' check (status in ('Waiting', 'Sent', 'Removed')), requisition text references requisitions(id), note text, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
select _org_table('next_year_requests');
alter table next_year_requests add primary key (org_id, id);
create policy asker_or_buyer on next_year_requests for select to authenticated using (requested_by = (select current_person_id()) or (select finance_staff()));
grant select on next_year_requests to authenticated;
create trigger legal_hold_guard before delete on next_year_requests for each row execute function _legal_hold_guard();

create function save_next_year_request(p_title text, p_department text, p_category text, p_organization text, p_funding text, p_vendor_key text, p_amount numeric, p_id text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); id_ text; q next_year_requests; yr int := fiscal_year() + 1;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 or person_rank(me) < 1 then return refuse('procurement.requisition.submit', 'You need a department role to request a purchase. Ask whoever staffs your department to add you.', p_title); end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'The request has no title. Say what it is for.'); end if;
  if coalesce(p_amount, 0) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'The amount is zero or less. Enter what the purchase will cost.'); end if;
  if p_id is not null then
    select * into q from next_year_requests where id = p_id for update;
    if not found or q.requested_by <> me or q.status <> 'Waiting' then return refuse('procurement.requisition.submit', 'Only the person who wrote it changes it, and only while it waits. Write a new one instead.', p_id); end if;
    update next_year_requests set title = trim(p_title), department = p_department, category = p_category, organization = nullif(p_organization, ''), funding = p_funding, vendor = record_id('vendor', p_vendor_key), amount = p_amount, updated_at = now() where id = p_id;
    return jsonb_build_object('allowed', true, 'id', p_id, 'year', q.fiscal_year);
  end if;
  insert into next_year_requests (fiscal_year, title, department, category, organization, funding, vendor, amount, requested_by)
    values (yr, trim(p_title), p_department, p_category, nullif(p_organization, ''), p_funding, record_id('vendor', p_vendor_key), p_amount, me) returning id into id_;
  return jsonb_build_object('allowed', true, 'id', id_, 'year', yr);
end $$;

create function remove_next_year_request(p_id text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  update next_year_requests set status = 'Removed', updated_at = now() where id = p_id and status = 'Waiting' and requested_by = current_person_id();
  if not found then return refuse('procurement.requisition.submit', 'Only the person who wrote it removes it, and only while it waits. Ask them to.', p_id); end if;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

-- From the first day of that year. Each one runs the contract, procurement and budget checks then, against that year's budget.
create function send_next_year_requests(p_ids text[]) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '60s' as $$
declare me uuid := current_person_id(); q next_year_requests; r jsonb; n int := 0; held int := 0; left_ jsonb := '[]'; stop text := _stack_of(p_ids); buyer boolean := dept_staff(dept_for('purchasing'));
begin
  if stop is not null then return jsonb_build_object('allowed', false, 'reason', stop); end if;
  for q in select * from next_year_requests where id = any (p_ids) and status = 'Waiting' order by created_at, id for update loop
    if q.requested_by <> me and not buyer then left_ := left_ || jsonb_build_object('id', q.id, 'reason', 'Only the person who wrote it, or Purchasing, sends it. Ask them to.'); continue; end if;
    if q.fiscal_year > fiscal_year() then left_ := left_ || jsonb_build_object('id', q.id, 'reason', format('Fiscal year %s has not started. Orders for it go out from its first day.', q.fiscal_year)); continue; end if;
    r := submit_purchase_request(q.title, q.department, q.category, q.organization, q.funding, (select key from records where id = q.vendor), q.amount);
    if not (r ? 'id') then left_ := left_ || jsonb_build_object('id', q.id, 'reason', r ->> 'reason'); continue; end if;
    if q.requested_by <> me and exists (select 1 from people p where p.id = q.requested_by and p.active) then update requisitions set requested_by = q.requested_by where id = r ->> 'id'; end if;
    update next_year_requests set status = 'Sent', requisition = r ->> 'id', updated_at = now() where id = q.id;
    n := n + 1; if r ->> 'status' <> 'Pending approval' then held := held + 1; end if;
  end loop;
  return jsonb_build_object('allowed', n > 0, 'reason', case when n = 0 then coalesce(left_ -> 0 ->> 'reason', 'Nothing was waiting.') end, 'done', n, 'held', held, 'left', left_);
end $$;

-- What a printed purchase order says.
create function order_paper(p_po text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', o.id, 'title', q.title, 'issued', o.issued_at::date, 'amount', o.amount, 'status', o.status, 'district', (select name from organizations where id = current_org()), 'vendor', v.name, 'vendor_key', v.key,
      'department', coalesce((select u.name from org_units u where u.id = o.department), o.department), 'issued_by', (select full_name from people where id = o.issued_by), 'contract', (select format('%s, %s', c.key, c.name) from records c where c.id = o.contract),
      'account', case when not o.lined then (select key from records where id = o.account) end, 'lined', o.lined)
    from purchase_orders o left join requisitions q on q.id = o.requisition join records v on v.id = o.vendor
   where o.id = p_po and (finance_staff() or dept_staff(dept_for('purchasing')) or dept_staff(o.department) or q.requested_by = current_person_id()) $$;

select _hand_functions_to_app();
