-- Finance: the gaps a CFO found on first use (customer review 2026-11-29, C-01, C-02, C-04, C-09, C-10).
--   1. A requisition could only be approved. Now it can be returned to the requester (who fixes and resubmits) or denied.
--   2. An invoice put on hold had no way back. Now it can be released, and the match runs again.
--   3. Budget transfers: the over-budget message said "request a budget transfer" and there was no such thing.
--   4. Month-end close: a recorded close with a checklist and a sign-off, and a reopen that needs a reason.
--   5. Demo account codes: HVAC repair parts were coded to object 6249, which FASRG defines as contracted maintenance
--      and repair. Parts the district buys and installs itself are supplies for maintenance and operations (6319).
--      Source: TEA FASRG Module 1, FAR Appendices, A.4.6 expenditure object codes (6240-6249; 6315-6319). VERIFIED 2026-11-29.
-- Not here: bank reconciliation. The ledger holds encumbrances and expenses by budget account. It has no cash account,
-- so there is nothing honest to reconcile against a bank statement yet. See docs/design/finance-ledger.md.

-- ---------- 1. Return and deny a requisition ----------
alter table requisitions drop constraint if exists requisitions_status_check;
alter table requisitions add constraint requisitions_status_check
  check (status in ('Awaiting department approval','Pending approval','PO issued','Returned','Denied',
          'Stopped: over budget','Stopped: contract expired','Stopped: over contract limit','Held: procurement needed'));

create or replace function decide_requisition(p_req text, p_decision text, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare q requisitions; a jsonb;
begin
  select * into q from requisitions where id = p_req for update;
  if not found then raise exception 'No requisition %', p_req; end if;
  if p_decision not in ('Returned', 'Denied') then raise exception 'Choose Returned or Denied'; end if;
  if q.status <> 'Pending approval' then
    return jsonb_build_object('allowed', false, 'reason', p_req || ' is ' || q.status || '.');
  end if;
  -- the same authority as approving it: within your limit, and never your own request
  a := authorize('procurement.po.approve', q.department, q.amount, array[q.requested_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say why, so the requester knows what to change.');
  end if;
  update requisitions set status = p_decision, note = p_reason, approved_by = null where id = q.id;
  perform _publish('procurement.requisition.' || lower(p_decision), jsonb_build_object('requisition', q.id, 'reason', p_reason), q.trace);
  perform write_audit('procurement.requisition.' || lower(p_decision), 'Allowed', concat_ws('; ', p_req, p_reason));
  return a || jsonb_build_object('status', p_decision);
end $$;

-- The requester fixes a returned request and sends it again. The three checks run again from the start.
create or replace function resubmit_requisition(p_req text, p_amount numeric default null, p_title text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare q requisitions; me uuid := current_person_id(); c record;
begin
  select * into q from requisitions where id = p_req for update;
  if not found then raise exception 'No requisition %', p_req; end if;
  if q.status <> 'Returned' then return jsonb_build_object('allowed', false, 'reason', p_req || ' is ' || q.status || '.'); end if;
  if me is distinct from q.requested_by then
    return refuse('procurement.requisition.submit', 'Only the person who asked for it can send it again.', p_req);
  end if;
  if coalesce(p_amount, q.amount) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'The amount must be more than zero.'); end if;
  select * into c from requisition_checks(q.vendor, q.account, coalesce(p_amount, q.amount));
  update requisitions set amount = coalesce(p_amount, q.amount), title = coalesce(nullif(trim(p_title), ''), q.title),
         status = c.status, contract = c.contract, note = c.note where id = q.id;
  perform write_audit('procurement.requisition.submit', case when c.status = 'Pending approval' then 'Allowed' else 'Denied' end,
                      concat_ws('; ', p_req, 'resubmitted', c.status, c.note));
  return jsonb_build_object('allowed', c.status = 'Pending approval', 'id', p_req, 'status', c.status, 'note', c.note);
end $$;

-- ---------- 2. Release an invoice from hold ----------
create or replace function release_invoice_hold(p_invoice text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare i invoices; a jsonb;
begin
  select * into i from invoices where id = p_invoice for update;
  if not found then raise exception 'No invoice %', p_invoice; end if;
  if i.status <> 'On hold' then return jsonb_build_object('allowed', false, 'reason', p_invoice || ' is ' || i.status || '.'); end if;
  a := authorize('finance.match.resolve', dept_for('accounts_payable'), null, array[i.entered_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update invoices set status = 'Needs coding', note = null where id = i.id;
  perform write_audit('finance.invoice.release_hold', 'Allowed', concat_ws('; ', p_invoice, p_note));
  -- back through the match, exactly as when it was first entered
  return a || jsonb_build_object('status', match_invoice(i.id));
end $$;

-- ---------- 3. Budget transfers ----------
create sequence if not exists budget_transfer_seq start 1;
create table budget_transfers (
  id text primary key default 'BT-' || nextval('budget_transfer_seq'),
  fiscal_year int not null,
  from_account uuid not null references records(id),
  to_account uuid not null references records(id),
  amount numeric(14,2) not null check (amount > 0),
  reason text not null,
  status text not null default 'Requested' check (status in ('Requested', 'Approved', 'Denied')),
  requested_by uuid references people(id),
  decided_by uuid references people(id),
  decided_at timestamptz,
  decision_note text,
  created_at timestamptz not null default now(),
  check (from_account <> to_account)
);
select _org_table('budget_transfers');
create policy budget_transfers_staff on budget_transfers for select to authenticated using ((select finance_staff()) or requested_by = (select current_person_id()));
grant select on budget_transfers to authenticated;
grant usage on sequence budget_transfer_seq to k12_app;

insert into authority_rules (action, role_min, note, org_id)
select 'finance.budget.transfer', 'Director', 'Budget office: approve a transfer between accounts', o.id from organizations o
where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.budget.transfer');
insert into authority_rules (action, role_min, note, org_id)
select 'finance.period.close', 'Director', 'Budget office: close or reopen a month', o.id from organizations o
where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.period.close');

create or replace function request_budget_transfer(p_from_key text, p_to_key text, p_amount numeric, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); f uuid := record_id('account_code', p_from_key); t uuid := record_id('account_code', p_to_key); bid text;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 or person_rank(me) < 1 then
    return refuse('finance.budget.transfer', 'You need a department role to ask for a budget transfer.', p_from_key);
  end if;
  if f is null or t is null or f = t then return jsonb_build_object('allowed', false, 'reason', 'Choose two different accounts.'); end if;
  if coalesce(p_amount, 0) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'The amount must be more than zero.'); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why the money is needed.'); end if;
  if p_amount > budget_available(f) then
    return jsonb_build_object('allowed', false, 'reason', format('Only $%s is available in the account you are moving from.', to_char(budget_available(f), 'FM999,999,990.00')));
  end if;
  insert into budget_transfers (fiscal_year, from_account, to_account, amount, reason, requested_by)
    values (fiscal_year(), f, t, p_amount, trim(p_reason), me) returning id into bid;
  perform write_audit('finance.budget.transfer.request', 'Allowed', concat_ws('; ', bid, p_from_key || ' to ' || p_to_key, p_amount::text));
  return jsonb_build_object('allowed', true, 'id', bid);
end $$;

create or replace function decide_budget_transfer(p_id text, p_approve boolean, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare b budget_transfers; a jsonb;
begin
  select * into b from budget_transfers where id = p_id for update;
  if not found then raise exception 'No transfer %', p_id; end if;
  if b.status <> 'Requested' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is ' || b.status || '.'); end if;
  a := authorize('finance.budget.transfer', dept_for('accounts_payable'), b.amount, array[b.requested_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not p_approve then
    if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why it is denied.'); end if;
    update budget_transfers set status = 'Denied', decided_by = current_person_id(), decided_at = now(), decision_note = p_note where id = b.id;
    perform write_audit('finance.budget.transfer', 'Denied', concat_ws('; ', p_id, p_note));
    return a || jsonb_build_object('status', 'Denied');
  end if;
  if b.amount > budget_available(b.from_account, b.fiscal_year) then
    return jsonb_build_object('allowed', false, 'reason', 'The account it comes from no longer has that much available.');
  end if;
  update budget_lines set amount = amount - b.amount where account = b.from_account and fiscal_year = b.fiscal_year;
  insert into budget_lines (account, fiscal_year, amount) values (b.to_account, b.fiscal_year, b.amount)
    on conflict (account, fiscal_year) do update set amount = budget_lines.amount + excluded.amount;
  update budget_transfers set status = 'Approved', decided_by = current_person_id(), decided_at = now(), decision_note = p_note where id = b.id;
  perform _publish('finance.budget.transferred', jsonb_build_object('transfer', b.id, 'amount', b.amount), null);
  perform write_audit('finance.budget.transfer', 'Allowed', concat_ws('; ', p_id, b.amount::text, p_note));
  return a || jsonb_build_object('status', 'Approved');
end $$;

-- ---------- 4. Month-end close ----------
create table fiscal_periods (
  fiscal_year int not null,
  month_start date not null,
  status text not null default 'Closed' check (status in ('Closed', 'Reopened')),
  closed_by uuid references people(id),
  closed_at timestamptz not null default now(),
  note text,
  carried jsonb not null default '{}',      -- what was still open when it closed, by name and count
  reopened_by uuid references people(id),
  reopened_at timestamptz,
  reopen_reason text,
  primary key (month_start)
);
select _org_table('fiscal_periods');
alter table fiscal_periods drop constraint fiscal_periods_pkey;
alter table fiscal_periods add primary key (org_id, month_start);
create policy fiscal_periods_staff on fiscal_periods for select to authenticated using ((select finance_staff()));
grant select on fiscal_periods to authenticated;

-- What stands between a month and its close. "blocks" must be zero; the rest is carried forward and recorded.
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
    'expense_total', (select coalesce(sum(amount), 0) from ledger l, m where l.kind = 'expense' and l.created_at >= m.a and l.created_at < m.b))
$$;

create or replace function close_period(p_month date, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare c jsonb := period_checklist(p_month); a jsonb; m date := date_trunc('month', p_month)::date;
begin
  a := authorize('finance.period.close', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not (c ->> 'ended')::boolean then return jsonb_build_object('allowed', false, 'reason', 'That month has not ended yet.'); end if;
  if (c ->> 'closed')::boolean then return jsonb_build_object('allowed', false, 'reason', 'That month is already closed.'); end if;
  if (c ->> 'draft_runs')::int > 0 or (c ->> 'transfers_waiting')::int > 0 then
    return refuse('finance.period.close', 'Release or cancel the draft payment runs and decide the waiting budget transfers first.', m::text);
  end if;
  insert into fiscal_periods (fiscal_year, month_start, status, closed_by, note, carried)
    values (fiscal_year(m), m, 'Closed', current_person_id(), p_note, c - 'month' - 'ended' - 'closed')
  on conflict (org_id, month_start) do update set status = 'Closed', closed_by = excluded.closed_by, closed_at = now(), note = excluded.note, carried = excluded.carried;
  perform write_audit('finance.period.close', 'Allowed', concat_ws('; ', to_char(m, 'Mon YYYY'), p_note));
  return a || jsonb_build_object('status', 'Closed');
end $$;

create or replace function reopen_period(p_month date, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; m date := date_trunc('month', p_month)::date;
begin
  a := authorize('finance.period.close', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why it is being reopened.'); end if;
  update fiscal_periods set status = 'Reopened', reopened_by = current_person_id(), reopened_at = now(), reopen_reason = p_reason
   where month_start = m and status = 'Closed';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That month is not closed.'); end if;
  perform write_audit('finance.period.reopen', 'Allowed', concat_ws('; ', to_char(m, 'Mon YYYY'), p_reason));
  return a || jsonb_build_object('status', 'Reopened');
end $$;

-- ---------- 5. Demo account codes ----------
-- Only the synthetic demo district and its copies, and only the one line that still carries its original name.
update records r set name = '199-51-6319 HVAC repair parts (demo)'
  from organizations o
 where o.id = r.org_id and o.kind in ('demo', 'sandbox') and r.kind = 'account_code' and r.key = 'HVACP'
   and r.name = '199-51-6249 HVAC repair parts (demo)';
-- Custodial supplies were coded to 6399 (general supplies); FASRG puts custodial supplies with supplies for maintenance and operations.
update records r set name = '199-51-6319 Custodial supplies (demo)'
  from organizations o
 where o.id = r.org_id and o.kind in ('demo', 'sandbox') and r.kind = 'account_code' and r.key = 'CUST'
   and r.name = '199-51-6399 Custodial supplies (demo)';
-- The rest of the state account code for the demo accounts, so screens can show all of it. Organization 999 and
-- program intent 99 are the "undistributed" codes; the sub-object is the district's own. The fiscal-year digit comes
-- from the budget year when it is shown. Source: TEA FASRG Module 1, FAR Appendices, A.1 and A.8. VERIFIED 2026-11-29.
update records r set data = coalesce(r.data, '{}'::jsonb) || jsonb_build_object('fasrg', jsonb_build_object(
         'fund', v.fund, 'function', v.fn, 'object', v.obj, 'sub', v.sub, 'org', '999', 'pic', '99'))
  from organizations o, (values ('SUP','199','51','6319','00'), ('HVACP','199','51','6319','01'), ('CUST','199','51','6319','02'),
       ('CONTR','199','51','6299','00'), ('UTIL','199','51','6259','00'), ('INSTR','199','11','6399','00'), ('TECH','199','53','6399','00')) v(k, fund, fn, obj, sub)
 where o.id = r.org_id and o.kind in ('demo', 'sandbox') and r.kind = 'account_code' and r.key = v.k;

revoke all on function decide_requisition(text, text, text), resubmit_requisition(text, numeric, text), release_invoice_hold(text, text),
  request_budget_transfer(text, text, numeric, text), decide_budget_transfer(text, boolean, text), period_checklist(date),
  close_period(date, text), reopen_period(date, text) from public, anon;
grant execute on function decide_requisition(text, text, text), resubmit_requisition(text, numeric, text), release_invoice_hold(text, text),
  request_budget_transfer(text, text, numeric, text), decide_budget_transfer(text, boolean, text), period_checklist(date),
  close_period(date, text), reopen_period(date, text) to authenticated;
select _hand_functions_to_app();
