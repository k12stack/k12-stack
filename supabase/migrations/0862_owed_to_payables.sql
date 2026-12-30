-- 0862: what payroll withheld for others reaches Accounts Payable as a bill to pay.
-- Before this, Payroll could only write down that a payment had already gone. Now a Payroll Manager sends one payee's amount to Accounts
-- Payable, with the day it is due and what to put with it. It waits there like any bill: someone else approves it, and it goes out in a payment run. Nothing is
-- paid by itself, and nothing here sends a payment.
--
-- The books: a pay run already put this money in accounts payable, so the bill is charged to that same account, fund by fund. Approving it
-- changes nothing, and paying it clears it. It is not spending, so it does not touch a budget.
--
-- Payroll and Finance talk by events: payroll.owed.sent makes the bills; a payment run or a voided payment tells Payroll what became of them.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0862: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

alter table payroll_remittances drop constraint payroll_remittances_status_check;
alter table payroll_remittances add constraint payroll_remittances_status_check check (status in ('Paid', 'Undone', 'Sent'));
alter table payroll_remittances add column bills text[], add column due date;
comment on column payroll_remittances.bills is 'The Accounts Payable bills it was sent as (0862), one for each fund. Status Sent until they are paid.';
alter table payroll_liabilities drop constraint payroll_liabilities_status_check;
alter table payroll_liabilities add constraint payroll_liabilities_status_check check (status in ('Open', 'Paid', 'Voided', 'Sent'));

-- the account every pay run put this money in
create function _is_payable_account(p uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from records where id = p and kind = 'account_code' and data -> 'fasrg' ->> 'object' = control_object('ap')) $$;

create function send_owed_to_payables(p_runs text[], p_payee text, p_vendor_key text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; v uuid; total numeric; run_ text; one jsonb; funds_ jsonb := '{}'; id_ text; due_ date; lowest numeric; ev bigint;
begin
  a := authorize('payroll.owed.record', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _stack_on('finance') then return refuse('payroll.owed.record', 'Accounts Payable is not turned on here. Pay it your usual way, then record it.'); end if;
  perform 1 from pay_runs where id = any (p_runs) order by id for update;
  select sum(l.amount) into total from payroll_liabilities l where l.run = any (p_runs) and l.payee = p_payee and l.status = 'Open';
  if total is null then return refuse('payroll.owed.record', 'Nothing is owed to them for those runs. It may have been sent or recorded already.'); end if;
  if total <= 0 then return refuse('payroll.owed.record', format('%s already holds a credit that covers this. Tick it together with a later run.', p_payee)); end if;
  if exists (select 1 from pay_runs where id = any (p_runs) and entry is null) then return refuse('payroll.owed.record', 'One of those runs has not posted to the books yet. Finance looks at its entry first.'); end if;
  if nullif(trim(p_vendor_key), '') is not null then v := (select id from records where kind = 'vendor' and key = trim(p_vendor_key));
    if v is null then return refuse('payroll.owed.record', format('There is no vendor %s.', trim(p_vendor_key))); end if;
  else
    select distinct coalesce(o.vendor, d.payee) into v from payroll_liabilities l join paychecks c on c.id = l.paycheck join pay_run_lines x on x.run = l.run and x.person = c.person and x.code = l.code and (not x.inputs ? 'order' or x.inputs ->> 'payee' = l.payee)
      left join withholding_orders o on o.id = (x.inputs ->> 'order')::uuid left join deduction_codes d on d.code = l.code where l.run = any (p_runs) and l.payee = p_payee and l.status = 'Open' and coalesce(o.vendor, d.payee) is not null limit 1;
    v := coalesce(v, (select id from records where kind = 'vendor' and lower(name) = lower(p_payee) limit 1));
    if v is null then return refuse('payroll.owed.record', format('Accounts Payable pays vendors, and %s is not matched to one. Choose the vendor. If there is none, Purchasing adds it first.', p_payee)) || '{"ask": "vendor"}'; end if;
  end if;
  for run_ in select distinct x from unnest(p_runs) x order by 1 loop
    select jsonb_object_agg(x.fund, jsonb_build_array(x.amount)) into one from _payroll_payee_funds(run_, p_payee) x;
    funds_ := funds_ || jsonb_build_object(run_, coalesce(one, '{}'));
  end loop;
  select min(z.v) into lowest from (select sum((e.value ->> 0)::numeric) as v from jsonb_each(funds_) r, jsonb_each(r.value) e group by e.key) z;
  if lowest is null or lowest < 0 then return refuse('payroll.owed.record', 'A credit from a voided check leaves one fund below zero, so a bill can''t carry it. Pay it your usual way, then record it.'); end if;
  select min(coalesce(_order_due(l.code, r.pay_date), r.pay_date)) into due_ from payroll_liabilities l join pay_runs r on r.id = l.run where l.run = any (p_runs) and l.payee = p_payee and l.status = 'Open';
  insert into payroll_remittances (payee, amount, runs, paid_on, method, reference, funds, recorded_by, status, due)
    values (p_payee, total, p_runs, due_, 'Check', 'Accounts Payable', funds_, current_person_id(), 'Sent', due_) returning id into id_;
  update payroll_liabilities set status = 'Sent', remittance = id_ where run = any (p_runs) and payee = p_payee and status = 'Open';
  ev := _publish('payroll.owed.sent', jsonb_build_object('remittance', id_, 'vendor', v, 'payee', p_payee, 'amount', total, 'due', due_, 'runs', to_jsonb(p_runs), 'sent_by', current_person_id(),
    'funds', (select jsonb_object_agg(k, s) from (select e.key as k, sum((e.value ->> 0)::numeric) as s from jsonb_each(funds_) r, jsonb_each(r.value) e group by e.key having sum((e.value ->> 0)::numeric) > 0) y)), null);
  perform write_audit('payroll.owed.record', 'Allowed', format('%s, %s to %s sent to Accounts Payable, due %s', id_, total, p_payee, due_));
  return a || jsonb_build_object('id', id_, 'amount', total, 'due', due_, 'bills', (select to_jsonb(bills) from payroll_remittances where id = id_));
end $$;

do $do$ begin
  perform pg_temp.swap('finance_on_payroll_owed(bigint)', $x$declare e events; p jsonb; je text;$x$, $x$declare e events; p jsonb; je text; f record; b text; bs text[]; n int;$x$);
  perform pg_temp.swap('finance_on_payroll_owed(bigint)', $x$  if e.name = 'payroll.owed.paid' then$x$, $x$  if e.name = 'payroll.owed.sent' then
    n := (select count(*) from jsonb_object_keys(p -> 'funds'));
    for f in select key as fund, value::numeric as amount from jsonb_each_text(p -> 'funds') order by key loop
      insert into invoices (vendor, invoice_no, invoice_date, received, amount, pay_amount, account, category, status, note, entered_by, trace)
        values ((p ->> 'vendor')::uuid, (p ->> 'remittance') || case when n > 1 then '-' || f.fund else '' end, least((p ->> 'due')::date, current_date), current_date, f.amount, f.amount, control_account('ap', f.fund), 'Withheld from pay', 'Ready for approval',
                format('Withheld from pay for %s in %s. Due %s. Payroll has the list to send with it.', p ->> 'payee', (select string_agg(x, ', ') from jsonb_array_elements_text(p -> 'runs') x), to_char((p ->> 'due')::date, 'FMMon FMDD, YYYY')),
                (p ->> 'sent_by')::uuid, p_event) returning id into b;
      bs := bs || b;
    end loop;
    update payroll_remittances set bills = bs, reference = array_to_string(bs, ', ') where id = p ->> 'remittance';
  elsif e.name = 'payroll.owed.paid' then$x$);
  -- a credit is made for a check voided after its money was sent on
  perform pg_temp.swap('void_paycheck(text,text,text)', $x$where paycheck = p_paycheck and status = 'Paid' and amount > 0;$x$, $x$where paycheck = p_paycheck and status in ('Paid', 'Sent') and amount > 0;$x$);
  perform pg_temp.swap('_payroll_owed_funds(text)', $x$where m.status = 'Paid' and m.runs @> array[p_run]$x$, $x$where m.status in ('Paid', 'Sent') and m.runs @> array[p_run]$x$);
  -- taking it back: only while the bill is still waiting for approval; a paid one is undone by voiding the payment
  perform pg_temp.swap('undo_payroll_owed(text,text)', $x$  if m.status <> 'Paid' then return refuse('payroll.owed.record', 'It is already undone.', p_id); end if;$x$,
    $x$  if m.status = 'Undone' then return refuse('payroll.owed.record', 'It is already undone.', p_id); end if;
  if m.bills is not null and exists (select 1 from invoices i where i.id = any (m.bills) and i.status not in ('Ready for approval', 'On hold')) then
    return refuse('payroll.owed.record', 'Accounts Payable has approved or paid it. Ask them to hold the bill, or to void the payment, first.', p_id); end if;$x$);
  perform pg_temp.swap('undo_payroll_owed(text,text)', $x$  perform _publish('payroll.owed.undone', jsonb_build_object('remittance', p_id, 'payee', m.payee, 'amount', m.amount, 'reason', trim(p_reason), 'lines', _payroll_owed_entry(m.funds, 'Undone: ' || m.payee, true)), null);$x$,
    $x$  if m.bills is not null then perform _publish('payroll.owed.taken_back', jsonb_build_object('remittance', p_id, 'bills', to_jsonb(m.bills), 'reason', trim(p_reason)), null);
  else perform _publish('payroll.owed.undone', jsonb_build_object('remittance', p_id, 'payee', m.payee, 'amount', m.amount, 'reason', trim(p_reason), 'lines', _payroll_owed_entry(m.funds, 'Undone: ' || m.payee, true)), null); end if;$x$);
  perform pg_temp.swap('release_invoice_hold(text,text)', $x$  a := authorize('finance.match.resolve'$x$, $x$  if i.note like 'Payroll took this back%' then return refuse('finance.match.resolve', 'Payroll took this bill back, so there is nothing to pay on it. Payroll sends a new one.', i.id); end if;
  a := authorize('finance.match.resolve'$x$);
  -- it was never spending, so it leaves no mark on a budget
  perform pg_temp.swap('release_payment_run(text)', $x$    insert into ledger (account, fiscal_year, kind, amount, source) values (i.account, fiscal_year(), 'expense', coalesce(i.pay_amount, i.amount), i.id);$x$,
    $x$    if not _is_payable_account(i.account) then insert into ledger (account, fiscal_year, kind, amount, source) values (i.account, fiscal_year(), 'expense', coalesce(i.pay_amount, i.amount), i.id); end if;$x$);
  perform pg_temp.swap('void_payment(text,text,text)', $x$      insert into ledger (account, fiscal_year, kind, amount, source)
        values (coalesce(i.account, (select account from purchase_orders where id = i.po)), fiscal_year(coalesce(when_, current_date)), 'expense', -q.amount, q.id);$x$,
    $x$      if i.po is not null or not _is_payable_account(i.account) then insert into ledger (account, fiscal_year, kind, amount, source)
        values (coalesce(i.account, (select account from purchase_orders where id = i.po)), fiscal_year(coalesce(when_, current_date)), 'expense', -q.amount, q.id); end if;$x$);
end $do$;

create function finance_on_payroll_taken_back(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  update invoices set status = 'On hold', note = format('Payroll took this back: %s', e.payload ->> 'reason') where id in (select jsonb_array_elements_text(e.payload -> 'bills')) and status in ('Ready for approval', 'On hold');
end $$;

-- What became of the bills
create function payroll_on_bill_paid(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; m record; ids text[];
begin
  select * into e from events where id = p_event;
  ids := case when e.name = 'finance.payment.voided' then array[e.payload ->> 'invoice'] else (select array_agg(id) from invoices where run = e.payload ->> 'run') end;
  for m in select r.* from payroll_remittances r where r.bills && coalesce(ids, '{}') and r.status in ('Sent', 'Paid') for update loop
    if not exists (select 1 from unnest(m.bills) b join invoices i on i.id = b where i.status <> 'Paid') then
      update payroll_remittances set status = 'Paid', paid_on = current_date, reference = array_to_string(m.bills, ', ') || coalesce(', ' || (select string_agg(distinct run, ', ') from invoices where id = any (m.bills)), '') where id = m.id;
      update payroll_liabilities set status = 'Paid' where remittance = m.id and status = 'Sent';
    elsif m.status = 'Paid' then
      update payroll_remittances set status = 'Sent', paid_on = coalesce(due, paid_on), reference = array_to_string(m.bills, ', ') where id = m.id;
      update payroll_liabilities set status = 'Sent' where remittance = m.id and status = 'Paid';
    end if;
  end loop;
end $$;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('finance', 'payroll.owed.sent', 'Finance: a bill for what payroll withheld, waiting for approval', 'finance_on_payroll_owed'),
  ('finance', 'payroll.owed.taken_back', 'Finance: hold a bill that Payroll took back', 'finance_on_payroll_taken_back'),
  ('payroll', 'finance.payment.released', 'Payroll: mark what was withheld as paid when its bill is', 'payroll_on_bill_paid'),
  ('payroll', 'finance.payment.voided', 'Payroll: it is owed again when that payment is voided', 'payroll_on_bill_paid')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- The list on Pay runs: when each is due, and for an order, who and which case (Payroll Managers), as 158.203(c) asks to be sent with it
do $do$ begin
  perform pg_temp.swap('payroll_owed()', $x$select l.run, r.pay_date, r.pay_group, l.payee, sum(l.amount) as amount, count(distinct l.paycheck) as people,$x$,
    $x$select l.run, r.pay_date, r.pay_group, l.payee, sum(l.amount) as amount, count(distinct l.paycheck) as people, min(_order_due(l.code, r.pay_date)) as due,
               case when payroll_manager() then (select jsonb_agg(jsonb_build_object('person', _payroll_name(x.person), 'case_no', x.inputs ->> 'case', 'amount', x.amount, 'withheld_on', r.pay_date) order by _payroll_name(x.person)) from pay_run_lines x
                  where x.run = l.run and x.inputs ? 'order' and x.inputs ->> 'payee' = l.payee and not exists (select 1 from paychecks c where c.run = x.run and c.person = x.person and c.status = 'Voided')) end as orders,$x$);
  perform pg_temp.swap('payroll_owed()', $x$'status', m.status, 'by', _payroll_name(m.recorded_by),$x$, $x$'status', m.status, 'due', m.due, 'bills', to_jsonb(m.bills), 'by', _payroll_name(m.recorded_by),$x$);
  perform pg_temp.swap('payroll_owed()', $x$'may_record', check_authority(current_person_id(), 'payroll.owed.record', 'payroll') is null,$x$, $x$'may_record', check_authority(current_person_id(), 'payroll.owed.record', 'payroll') is null, 'payables', _stack_on('finance'),$x$);
end $do$;

revoke all on function _is_payable_account(uuid), send_owed_to_payables(text[], text, text), finance_on_payroll_taken_back(bigint), payroll_on_bill_paid(bigint) from public, anon, authenticated;
grant execute on function send_owed_to_payables(text[], text, text) to authenticated;
select _hand_functions_to_app();
