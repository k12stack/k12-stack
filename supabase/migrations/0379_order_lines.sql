-- 0379: purchasing with line items (docs/work-orders/2026-12-23-order-lines.md).
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - a request held one amount and one account. Ten chairs and a desk were one number, and nothing said what was ordered;
--   - an order was received whole or not at all, unless every line was a stocked supply;
--   - a vendor's bill for half an order stopped as an exception, the bill for the other half stopped as a duplicate, and
--     paying the first one closed the order;
--   - an approver was not shown other recent orders to the same vendor;
--   - an open order from the old system came over as one amount.
--
-- What is built. requisition_lines (0024) already held stocked items for a restock order; it now holds any line, with its
-- unit, its total and the accounts it is charged to. An order made this way is marked "lined". An order that isn't lined
-- goes through exactly the code it went through before, so nothing already on file changes.
--   The header still holds the order's total, which is always the lines' total. Every rule about the whole order (approval
--   limits, the Board's threshold, the contract limit, twelve months with a vendor) reads that. Every rule about an account
--   (budget, encumbrance, liquidation, expense, the journal, year end) reads _po_accounts or _invoice_parts, which give an
--   amount for each account.
--   One order's accounts are all in one fund. An invoice is one payment from one bank account, and that is what keeps it so.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'order lines: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ================================================================== tables
alter table requisitions add column lined boolean not null default false;
alter table purchase_orders add column lined boolean not null default false;
comment on column purchase_orders.lined is 'The order is made of lines, each with its own accounts (0379). Its amount is always the lines'' total.';

alter table requisition_lines alter column requisition drop not null,
  add column po text references purchase_orders(id) deferrable, add column line_no int, add column description text, add column unit text,
  add column amount numeric(14,2), add column returned_qty numeric not null default 0,
  drop constraint requisition_lines_qty_check, add constraint requisition_lines_qty_check check (qty >= 0),
  add constraint requisition_lines_belongs check (requisition is not null or po is not null);
create unique index requisition_lines_po_line on requisition_lines (org_id, po, line_no) where po is not null;
create index requisition_lines_requisition on requisition_lines (requisition);
comment on column requisition_lines.po is 'Only for an order brought over from another system, which has no request behind it.';

create table requisition_line_accounts (
  id bigserial primary key,
  line bigint not null references requisition_lines(id) on delete cascade,
  account uuid not null references records(id),
  amount numeric(14,2) not null check (amount >= 0),
  unique (line, account)
);
select _org_table('requisition_line_accounts');
select _legal_hold_guard_on('requisition_line_accounts');
comment on table requisition_line_accounts is 'What each order line is charged to. The amounts add up to the line.';

create table invoice_lines (
  id bigserial primary key,
  invoice text not null references invoices(id),
  line bigint not null references requisition_lines(id),
  qty numeric not null check (qty > 0),
  unit_price numeric not null check (unit_price >= 0),
  amount numeric(14,2) not null,
  unique (invoice, line)
);
select _org_table('invoice_lines');
select _legal_hold_guard_on('invoice_lines');

create table invoice_accounts (
  id bigserial primary key,
  invoice text not null references invoices(id),
  account uuid not null references records(id),
  amount numeric(14,2) not null check (amount >= 0),
  unique (invoice, account)
);
select _org_table('invoice_accounts');
select _legal_hold_guard_on('invoice_accounts');
comment on table invoice_accounts is 'How a matched invoice divides between accounts. What is paid is shared in these proportions.';

create policy requisition_line_accounts_staff on requisition_line_accounts for select to authenticated using ((select finance_staff()));
create policy invoice_lines_staff on invoice_lines for select to authenticated using ((select finance_staff()));
create policy invoice_accounts_staff on invoice_accounts for select to authenticated using ((select finance_staff()));
create policy superintendent_reads on requisition_line_accounts for select to authenticated using ((select reads_all()));
create policy superintendent_reads on invoice_lines for select to authenticated using ((select reads_all()));
create policy superintendent_reads on invoice_accounts for select to authenticated using ((select reads_all()));

alter table po_deliveries add column kind text not null default 'delivery' check (kind in ('delivery', 'return')), add column flag text,
  add column credit numeric(14,2);
comment on column po_deliveries.credit is 'On a return: what was already billed for the goods sent back, so the vendor owes it.';
alter table po_change_orders add column lines jsonb, drop constraint po_change_orders_difference_check,
  add constraint po_change_orders_difference_check check (difference <> 0 or lines is not null);

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options, min_value, max_value)
select o.id, x.key, x.value, 'District practice.', 'Finance', x.label, x.descr, x.type, 'cfo', x.options, x.lo, x.hi
  from organizations o, (values
  ('po_over_receipt', '"refuse"'::jsonb, 'More arrives than was ordered',
   'refuse: the count stops at what was ordered. flag: the whole count is saved and the extra is marked on the delivery. Either way, nothing more than the order is paid without a person deciding.',
   'text', '["refuse", "flag"]'::jsonb, null::numeric, null::numeric),
  ('purchase_split_days', '90'::jsonb, 'Days of orders to the same vendor shown to the approver',
   'When a request is under a limit but would pass it together with the orders of these last days, the approver sees the list. It is information only. Empty turns it off.',
   'number', null, 1, 730)) x(key, value, label, descr, type, options, lo, hi)
on conflict do nothing;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('finance.return_credit', 'finance', 'Goods were sent back after they were billed', false, '{inapp,email}',
   'Ask {vendor} for a credit on {po}', 'Goods billed at {amount} were sent back. Ask the vendor for a credit.', '#/business_office/purchase-orders')
on conflict (topic) do nothing;

-- ================================================================== amounts by account
create function _po_lines(p_po text) returns setof requisition_lines
language sql stable security definer set search_path = public as $$
  select l.* from purchase_orders p join requisition_lines l on l.po = p.id or l.requisition = p.requisition where p.id = p_po order by l.id
$$;

-- Shares an amount between accounts in the proportions given. Cents left over by rounding go to the largest, so it always adds up.
create function _split_amount(p_amount numeric, p_weights jsonb) returns table(account uuid, amount numeric)
language sql immutable set search_path = public as $$
  with w as (select (x ->> 'account')::uuid a, sum((x ->> 'amount')::numeric) n from jsonb_array_elements(coalesce(p_weights, '[]')) x group by 1),
       r as (select a, coalesce(round(p_amount * n / nullif((select sum(n) from w), 0), 2), 0) v, row_number() over (order by n desc, a) k from w)
  select a, v + case when k = 1 then p_amount - (select sum(v) from r) else 0 end from r
$$;

create function _line_accounts(p_line bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('account', account, 'amount', amount) order by amount desc, account), '[]') from requisition_line_accounts where line = p_line
$$;

create function _req_accounts(p_req text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('account', x.account, 'amount', x.amount) order by x.amount desc, x.account), '[]')
    from (select a.account, sum(a.amount) amount from requisition_lines l join requisition_line_accounts a on a.line = l.id where l.requisition = p_req group by 1) x
$$;

-- What an order charges to each account. An order with one amount is one row, as it always was.
create function _po_accounts(p_po text) returns table(account uuid, amount numeric)
language sql stable security definer set search_path = public as $$
  select p.account, p.amount from purchase_orders p where p.id = p_po and not p.lined
  union all
  select a.account, sum(a.amount) from purchase_orders p, _po_lines(p.id) l join requisition_line_accounts a on a.line = l.id
   where p.id = p_po and p.lined group by a.account having sum(a.amount) > 0
$$;

-- What is still set aside for an order in each account
create function _po_open(p_po text) returns table(account uuid, amount numeric)
language sql stable security definer set search_path = public as $$
  select l.account, sum(case l.kind when 'encumbrance' then l.amount else -l.amount end) from ledger l
   where l.source = p_po and l.kind in ('encumbrance', 'liquidation') group by l.account
$$;

-- What an invoice charges to each account
create function _invoice_parts(p_invoice text) returns table(account uuid, amount numeric)
language sql stable security definer set search_path = public as $$
  select s.account, s.amount from invoices i, _split_amount(coalesce(i.pay_amount, i.amount),
      (select jsonb_agg(jsonb_build_object('account', a.account, 'amount', a.amount)) from invoice_accounts a where a.invoice = i.id)) s
   where i.id = p_invoice and s.amount <> 0
  union all
  select coalesce(i.account, p.account), coalesce(i.pay_amount, i.amount) from invoices i left join purchase_orders p on p.id = i.po
   where i.id = p_invoice and not exists (select 1 from invoice_accounts a where a.invoice = i.id) and coalesce(i.account, p.account) is not null
$$;

-- An invoice counts against an order once it has passed its match
create function _invoice_counts(p_status text) returns boolean language sql immutable set search_path = public as $$
  select p_status in ('Ready for approval', 'Needs second approval', 'Ready to pay', 'In payment run', 'Paid')
$$;

-- The value of what has been received, never more than was ordered. As of a day, it is counted from the deliveries.
create function _po_received(p_po text, p_as_of date default null) returns table(account uuid, amount numeric)
language sql stable security definer set search_path = public as $$
  with got as (
    select l.id, l.unit_cost, least(l.qty, case when p_as_of is null then l.received_qty else
             coalesce((select sum(case d.kind when 'return' then -1 else 1 end * (e ->> 'qty')::numeric) from po_deliveries d, jsonb_array_elements(d.lines) e
                        where d.po = p_po and (e ->> 'line_no')::int = l.line_no and d.received_at::date <= p_as_of), 0) end) q
      from _po_lines(p_po) l)
  select s.account, sum(s.amount) from got g, _split_amount(round(greatest(g.q, 0) * g.unit_cost, 2), _line_accounts(g.id)) s group by s.account having sum(s.amount) > 0
$$;

-- ================================================================== the three checks, with a budget check for each account
create function _purchase_checks(p_vendor uuid, p_amount numeric, p_parts jsonb, out status text, out note text, out contract uuid)
language plpgsql stable security definer set search_path = public as $$
declare k contract_terms; left_amt numeric; avail numeric; grant_acct boolean; exempt boolean; thr numeric := board_threshold();
        state_thr numeric := competitive_threshold(); total numeric; x record; short text[] := '{}'; many boolean := jsonb_array_length(p_parts) > 1;
begin
  select * into k from contract_terms t where t.vendor = p_vendor and t.starts <= current_date order by t.ends desc limit 1;
  if found then
    left_amt := contract_left(k.contract);
    if k.ends < current_date then
      status := 'Stopped: contract expired';
      note := format('The contract ended %s. A new procurement or board renewal is needed.', to_char(k.ends, 'Mon DD, YYYY'));
      return;
    end if;
    if p_amount > left_amt then
      status := 'Stopped: over contract limit';
      note := format('$%s left of the $%s board-approved limit (%s). The board must raise the limit or the district must rebid.',
                     to_char(left_amt, 'FM999,999,990.00'), to_char(k.nte, 'FM999,999,990'), k.board_action);
      return;
    end if;
    contract := k.contract;
    note := format('Under contract (%s), board-approved %s. $%s left after this purchase.', k.method, k.board_action,
                   to_char(left_amt - p_amount, 'FM999,999,990.00'));
  else
    select vp.exempt into exempt from vendor_profiles vp where vp.vendor = p_vendor;
    total := vendor_12mo(p_vendor) + p_amount;
    if not coalesce(exempt, false) and total >= thr then
      status := 'Held: procurement needed';
      if total >= state_thr then
        note := format('No contract on file, and spending with this vendor would reach $%s in 12 months. State law requires a competitive procurement method at $%s (Tex. Educ. Code § 44.031(a)). Purchasing must run one first.',
                       to_char(total, 'FM999,999,990.00'), to_char(state_thr, 'FM999,999,990'));
      else
        note := format('No contract on file, and spending with this vendor would reach $%s in 12 months, at or over the district''s $%s threshold (CH(LOCAL)). State law requires a competitive method at $%s (Tex. Educ. Code § 44.031(a)); the district''s policy is stricter. Purchasing must run a procurement first.',
                       to_char(total, 'FM999,999,990.00'), to_char(thr, 'FM999,999,990'), to_char(state_thr, 'FM999,999,990'));
      end if;
      return;
    end if;
  end if;

  for x in select (e ->> 'account')::uuid account, (e ->> 'amount')::numeric amount from jsonb_array_elements(p_parts) e loop
    avail := budget_available(x.account);
    grant_acct := (select b.is_grant from budget_lines b where b.account = x.account and b.fiscal_year = fiscal_year());
    if x.amount > avail then
      if coalesce(grant_acct, false) then
        note := concat_ws(' ', note, format('Over the grant budget by $%s. Routed to Federal Programs for review.', to_char(x.amount - avail, 'FM999,999,990.00')));
      else
        short := short || case when many then format('$%s available in %s and this needs $%s from it.', to_char(avail, 'FM999,999,990.00'), (select key from records where id = x.account), to_char(x.amount, 'FM999,999,990.00'))
                               else format('$%s available in this account.', to_char(avail, 'FM999,999,990.00')) end;
      end if;
    end if;
  end loop;
  if cardinality(short) > 0 then
    status := 'Stopped: over budget';
    note := array_to_string(short, ' ') || ' Request a budget transfer.';
    return;
  end if;
  status := 'Pending approval';
end $$;

create or replace function requisition_checks(p_vendor uuid, p_account uuid, p_amount numeric, out status text, out note text, out contract uuid)
language sql stable security definer set search_path = public as $$
  select c.status, c.note, c.contract from _purchase_checks(p_vendor, p_amount, jsonb_build_array(jsonb_build_object('account', p_account, 'amount', p_amount))) c
$$;

create function _req_checks(q requisitions, out status text, out note text, out contract uuid)
language sql stable security definer set search_path = public as $$
  select c.status, c.note, c.contract from _purchase_checks(q.vendor, q.amount,
    case when q.lined then _req_accounts(q.id) else jsonb_build_array(jsonb_build_object('account', q.account, 'amount', q.amount)) end) c
$$;

-- ================================================================== reading and saving lines
create function _account_fund(p_account uuid) returns text language sql stable security definer set search_path = public as $$
  select coalesce(data -> 'fasrg' ->> 'fund', 'no fund') from records where id = p_account
$$;

-- Reads typed or loaded lines. Answers {"error": "..."} with what to fix, or the clean lines and their total.
create function _read_lines(p_lines jsonb, p_account uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare x jsonb; s jsonb; n int := 0; out_ jsonb := '[]'; accts jsonb; acct uuid; it records; loc uuid; q numeric; c numeric; amt numeric; total numeric := 0; part numeric;
        name_ text; uncoded int := 0; funds text[];
begin
  if jsonb_typeof(coalesce(p_lines, 'null')) <> 'array' or jsonb_array_length(p_lines) = 0 then return jsonb_build_object('error', 'Add at least one line. Say what it is, how many and the price of one.'); end if;
  if jsonb_array_length(p_lines) > 200 then return jsonb_build_object('error', 'An order holds up to 200 lines. Split it by delivery or make a second order.'); end if;
  for x in select * from jsonb_array_elements(p_lines) loop
    n := n + 1; it := null; loc := null; acct := null; accts := '[]';
    if nullif(trim(x ->> 'item'), '') is not null then
      select * into it from records where kind = 'item' and key = trim(x ->> 'item');
      if it.id is null then return jsonb_build_object('error', format('Line %s names a stock item that isn''t there: %s. Fix it, or describe the item instead.', n, x ->> 'item')); end if;
    end if;
    name_ := coalesce(nullif(trim(x ->> 'description'), ''), it.name);
    if name_ is null then return jsonb_build_object('error', format('Line %s has no description. Say what it is.', n)); end if;
    if length(name_) > 300 then return jsonb_build_object('error', format('Line %s: the description is over 300 characters. Shorten it.', n)); end if;
    if coalesce(x ->> 'qty', '') !~ '^[0-9]{1,7}(\.[0-9]{1,2})?$' or (x ->> 'qty')::numeric <= 0 then return jsonb_build_object('error', format('Line %s, %s: the number is missing or zero. Enter how many.', n, name_)); end if;
    if coalesce(x ->> 'unit_price', '') !~ '^[0-9]{1,9}(\.[0-9]{1,4})?$' then return jsonb_build_object('error', format('Line %s, %s: the price is missing. Enter the price of one, in dollars.', n, name_)); end if;
    q := (x ->> 'qty')::numeric; c := (x ->> 'unit_price')::numeric; amt := round(q * c, 2); total := total + amt;
    if nullif(trim(x ->> 'deliver_to'), '') is not null then
      select id into loc from records where kind = 'location' and key = trim(x ->> 'deliver_to');
      if loc is null then return jsonb_build_object('error', format('Line %s, %s: there is no place called %s. Choose one from the list.', n, name_, x ->> 'deliver_to')); end if;
    end if;
    if jsonb_typeof(x -> 'split') = 'array' and jsonb_array_length(x -> 'split') > 0 then
      part := 0;
      for s in select * from jsonb_array_elements(x -> 'split') loop
        acct := (select id from records where kind = 'account_code' and key = trim(s ->> 'account'));
        if acct is null then return jsonb_build_object('error', format('Line %s, %s: there is no account %s. Choose one from the chart of accounts.', n, name_, coalesce(s ->> 'account', '(empty)'))); end if;
        if coalesce(s ->> 'amount', '') !~ '^[0-9]{1,10}(\.[0-9]{1,2})?$' or (s ->> 'amount')::numeric <= 0 then return jsonb_build_object('error', format('Line %s, %s: the share is missing or zero. Enter the amount for %s.', n, name_, s ->> 'account')); end if;
        if accts @> jsonb_build_array(jsonb_build_object('account', acct)) then return jsonb_build_object('error', format('Line %s, %s: account %s is there twice. Put its whole share on one.', n, name_, s ->> 'account')); end if;
        part := part + (s ->> 'amount')::numeric;
        accts := accts || jsonb_build_array(jsonb_build_object('account', acct, 'amount', (s ->> 'amount')::numeric));
      end loop;
      if part <> amt then return jsonb_build_object('error', format('Line %s, %s: the accounts add up to %s and the line is %s. Make them agree.', n, name_, money_text(part), money_text(amt))); end if;
    else
      if nullif(trim(x ->> 'account'), '') is not null then
        acct := (select id from records where kind = 'account_code' and key = trim(x ->> 'account'));
        if acct is null then return jsonb_build_object('error', format('Line %s, %s: there is no account %s. Choose one from the chart of accounts.', n, name_, x ->> 'account')); end if;
      end if;
      acct := coalesce(acct, p_account);
      if acct is null then uncoded := uncoded + 1; else accts := jsonb_build_array(jsonb_build_object('account', acct, 'amount', amt)); end if;
    end if;
    out_ := out_ || jsonb_build_array(jsonb_build_object('line_no', n, 'description', name_, 'item', it.id, 'location', loc, 'qty', q, 'unit', coalesce(nullif(left(trim(x ->> 'unit'), 20), ''), 'each'),
                                                         'unit_cost', c, 'amount', amt, 'accounts', accts));
  end loop;
  if total <= 0 then return jsonb_build_object('error', 'The lines add up to nothing. Enter the prices.'); end if;
  funds := array(select distinct _account_fund((a ->> 'account')::uuid) from jsonb_array_elements(out_) l, jsonb_array_elements(l -> 'accounts') a order by 1);
  if cardinality(funds) > 1 then return jsonb_build_object('error', format('The lines use funds %s. One order is paid from one fund, so make an order for each.', array_to_string(funds, ' and '))); end if;
  return jsonb_build_object('lines', out_, 'total', total, 'uncoded', uncoded);
end $$;

create function _save_lines(p_req text, p_lines jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare x jsonb; lid bigint;
begin
  delete from requisition_line_accounts a using requisition_lines l where l.id = a.line and l.requisition = p_req;
  delete from requisition_lines where requisition = p_req;
  for x in select * from jsonb_array_elements(p_lines) loop
    insert into requisition_lines (requisition, line_no, description, item, location, qty, unit, unit_cost, amount)
      values (p_req, (x ->> 'line_no')::int, x ->> 'description', (x ->> 'item')::uuid, (x ->> 'location')::uuid, (x ->> 'qty')::numeric, x ->> 'unit', (x ->> 'unit_cost')::numeric, (x ->> 'amount')::numeric)
      returning id into lid;
    insert into requisition_line_accounts (line, account, amount) select lid, (a ->> 'account')::uuid, (a ->> 'amount')::numeric from jsonb_array_elements(x -> 'accounts') a;
  end loop;
end $$;

-- The account shown on the header: the one with the most on it
create function _lead_account(p_req text) returns uuid language sql stable security definer set search_path = public as $$
  select (_req_accounts(p_req) -> 0 ->> 'account')::uuid
$$;

create function submit_requisition_lines(p_title text, p_department text, p_vendor_key text, p_lines jsonb, p_category text default null, p_organization text default null, p_funding text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); ven uuid; p jsonb; r jsonb; c record; q requisitions; rid text; ev bigint;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 or person_rank(me) < 1 then
    return refuse('procurement.requisition.submit', 'You need a department role to request a purchase. Ask whoever staffs your department to add you.', p_title);
  end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'The request has no title. Say what the purchase is for.'); end if;
  if not exists (select 1 from org_units where id = p_department) then return jsonb_build_object('allowed', false, 'reason', 'No department is chosen. Choose the one that is buying.'); end if;
  ven := (select id from records where kind = 'vendor' and key = p_vendor_key);
  if ven is null then return jsonb_build_object('allowed', false, 'reason', 'Choose the vendor. Purchasing adds a new one first.'); end if;
  -- Lines without an account take the district's rule for the category, as a request with one amount does (0123).
  if nullif(trim(p_category), '') is not null then p := propose_account(p_category, p_organization, p_funding); end if;
  r := _read_lines(p_lines, case when (p ->> 'found')::boolean then (select id from records where kind = 'account_code' and key = p ->> 'account') end);
  if r ? 'error' then return jsonb_build_object('allowed', false, 'reason', r ->> 'error'); end if;
  insert into requisitions (title, department, account, vendor, amount, status, note, requested_by, buy_category, buy_organization, buy_funding, coding_rule, lined)
    values (trim(p_title), p_department, null, ven, (r ->> 'total')::numeric, 'Needs coding', coalesce(p ->> 'why', 'Accounts Payable chooses the account for the lines that have none.'), me,
            nullif(trim(p_category), ''), nullif(trim(p_organization), ''), nullif(trim(p_funding), ''), p ->> 'rule', true) returning id into rid;
  perform _save_lines(rid, r -> 'lines');
  select * into q from requisitions where id = rid;
  if (r ->> 'uncoded')::int = 0 then
    select * into c from _req_checks(q);
    update requisitions set account = _lead_account(rid), status = c.status, contract = c.contract, note = c.note where id = rid returning * into q;
  else
    update requisitions set account = _lead_account(rid) where id = rid;
  end if;
  -- At or over the Board's threshold, reaching Pending approval has already said so (0355)
  ev := coalesce((select max(id) from events where name = 'procurement.requisition.submitted' and payload ->> 'requisition' = rid),
                 _publish('procurement.requisition.submitted', jsonb_build_object('requisition', rid, 'status', q.status, 'amount', q.amount), null));
  update requisitions set trace = ev where id = rid;
  perform write_audit('procurement.requisition.submit', case when q.status in ('Pending approval', 'Needs coding') then 'Allowed' else 'Denied' end,
                      concat_ws('; ', rid, q.status, format('%s lines', jsonb_array_length(r -> 'lines')), q.note));
  return jsonb_build_object('allowed', q.status in ('Pending approval', 'Needs coding'), 'id', rid, 'status', q.status, 'note', q.note, 'amount', q.amount, 'lines', jsonb_array_length(r -> 'lines'));
end $$;

create function resubmit_requisition_lines(p_req text, p_title text, p_lines jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare q requisitions; r jsonb; c record;
begin
  select * into q from requisitions where id = p_req for update;
  if not found or not q.lined then return jsonb_build_object('allowed', false, 'reason', 'That request has no lines to change. Fix its amount instead.'); end if;
  if q.status <> 'Returned' then return jsonb_build_object('allowed', false, 'reason', format('%s is %s, so it cannot be sent again. Only a requisition sent back to you can be.', p_req, q.status)); end if;
  if current_person_id() is distinct from q.requested_by then
    return refuse('procurement.requisition.submit', 'Only the person who asked for it can send it again. Ask them to send it, or start a new requisition.', p_req);
  end if;
  r := _read_lines(p_lines);
  if r ? 'error' then return jsonb_build_object('allowed', false, 'reason', r ->> 'error'); end if;
  perform _save_lines(q.id, r -> 'lines');
  update requisitions set amount = (r ->> 'total')::numeric, title = coalesce(nullif(trim(p_title), ''), title) where id = q.id returning * into q;
  if (r ->> 'uncoded')::int = 0 then select * into c from _req_checks(q);
  else select 'Needs coding' as status, 'Accounts Payable chooses the account for the lines that have none.' as note, null::uuid as contract into c; end if;
  update requisitions set account = _lead_account(q.id), status = c.status, contract = c.contract, note = c.note where id = q.id;
  perform write_audit('procurement.requisition.submit', case when c.status in ('Pending approval', 'Needs coding') then 'Allowed' else 'Denied' end, concat_ws('; ', p_req, 'resubmitted', c.status, c.note));
  return jsonb_build_object('allowed', c.status in ('Pending approval', 'Needs coding'), 'id', p_req, 'status', c.status, 'note', c.note, 'amount', q.amount);
end $$;

-- ================================================================== coding
-- One account for the lines that have none, or for every line when all have one. Answers what stops it, or null when it is saved.
create function _code_lines(p_req text, p_account uuid) returns text
language plpgsql security definer set search_path = public as $$
declare open_ int := (select count(*) from requisition_lines l where l.requisition = p_req and not exists (select 1 from requisition_line_accounts a where a.line = l.id));
begin
  if open_ > 0 and exists (select 1 from jsonb_array_elements(_req_accounts(p_req)) a where _account_fund((a ->> 'account')::uuid) <> _account_fund(p_account)) then
    return 'The other lines are in another fund. One order is paid from one fund: choose an account in it, or send the request back to be split.';
  end if;
  if open_ = 0 then delete from requisition_line_accounts a using requisition_lines l where l.id = a.line and l.requisition = p_req; end if;
  insert into requisition_line_accounts (line, account, amount) select l.id, p_account, l.amount from requisition_lines l
   where l.requisition = p_req and not exists (select 1 from requisition_line_accounts a where a.line = l.id);
  return null;
end $$;

create function code_requisition_lines(p_req text, p_lines jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; q requisitions; c record; r jsonb; again jsonb;
begin
  select * into q from requisitions where id = p_req for update;
  if not found or not q.lined then return jsonb_build_object('allowed', false, 'reason', 'That request has no lines to code. Choose its one account instead.'); end if;
  a := authorize('finance.coding.save', dept_for('accounts_payable'), null, array[q.requested_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if q.status not in ('Needs coding', 'Pending approval') then
    return jsonb_build_object('allowed', false, 'reason', format('%s is %s, so its accounts can no longer be changed here. Ask Purchasing to change the order.', p_req, q.status));
  end if;
  -- The lines as they stand, each with the accounts given for it now or the ones it has.
  select jsonb_agg(jsonb_build_object('description', l.description, 'item', (select key from records where id = l.item), 'deliver_to', (select key from records where id = l.location), 'qty', l.qty, 'unit', l.unit, 'unit_price', l.unit_cost,
           'split', case when g.x -> 'split' is not null and jsonb_typeof(g.x -> 'split') = 'array' then g.x -> 'split'
                         when nullif(trim(g.x ->> 'account'), '') is not null then null
                         else (select jsonb_agg(jsonb_build_object('account', (select key from records where id = la.account), 'amount', la.amount)) from requisition_line_accounts la where la.line = l.id and la.amount > 0) end,
           'account', nullif(trim(g.x ->> 'account'), '')) order by l.line_no)
    into again from requisition_lines l left join lateral (select x from jsonb_array_elements(coalesce(p_lines, '[]')) x where x ->> 'line' = l.id::text limit 1) g on true where l.requisition = p_req;
  r := _read_lines(again);
  if r ? 'error' then return jsonb_build_object('allowed', false, 'reason', r ->> 'error'); end if;
  if (r ->> 'uncoded')::int > 0 then return jsonb_build_object('allowed', false, 'reason', 'A line still has no account. Choose one for every line.'); end if;
  perform _save_lines(p_req, r -> 'lines');
  select * into c from _req_checks(q);
  update requisitions set account = _lead_account(p_req), status = c.status, contract = c.contract, note = c.note, coded_by = current_person_id() where id = p_req;
  perform write_audit('finance.coding.save', 'Allowed', format('%s coded by line: %s', p_req, c.status));
  return a || jsonb_build_object('id', p_req, 'status', c.status, 'note', c.note);
end $$;

do $do$ begin
  perform pg_temp.swap('code_requisition(text,text,boolean,text)', $x$  select * into c from requisition_checks(q.vendor, acct, q.amount);$x$, $x$  if q.lined then
    declare bad text := _code_lines(q.id, acct); begin
      if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad); end if;
    end;
    select * into c from _req_checks(q); acct := _lead_account(q.id);
  else
    select * into c from requisition_checks(q.vendor, acct, q.amount);
  end if;$x$);
  perform pg_temp.swap('resubmit_requisition(text,numeric,text)', $x$  if coalesce(p_amount, q.amount) <= 0 then$x$, $x$  if q.lined and coalesce(p_amount, q.amount) <> q.amount then return jsonb_build_object('allowed', false, 'reason', 'This request is made of lines. Change the lines, and the amount follows.'); end if;
  if q.lined and exists (select 1 from requisition_lines l where l.requisition = q.id and not exists (select 1 from requisition_line_accounts a where a.line = l.id)) then
    return jsonb_build_object('allowed', false, 'reason', 'A line has no account yet. Send the lines again, and Accounts Payable chooses it.'); end if;
  if coalesce(p_amount, q.amount) <= 0 then$x$);
  perform pg_temp.swap('resubmit_requisition(text,numeric,text)', $x$  select * into c from requisition_checks(q.vendor, q.account, coalesce(p_amount, q.amount));$x$,
    $x$  if q.lined then select * into c from _req_checks(q); else select * into c from requisition_checks(q.vendor, q.account, coalesce(p_amount, q.amount)); end if;$x$);
  perform pg_temp.swap('approve_requisition(text)', $x$from requisition_checks(q.vendor, q.account, q.amount);$x$, $x$from _req_checks(q);$x$);
  perform pg_temp.swap('approve_requisition(text)', $x$(requisition, department, account, vendor, contract, amount, issued_by)
    values (q.id, q.department, q.account, q.vendor, c.contract, q.amount, current_person_id())$x$, $x$(requisition, department, account, vendor, contract, amount, issued_by, lined)
    values (q.id, q.department, q.account, q.vendor, c.contract, q.amount, current_person_id(), q.lined)$x$);
  perform pg_temp.swap('approve_department_requisition(text,text)', $x$from requisition_checks(q.vendor, q.account, q.amount);$x$, $x$from _req_checks(q);$x$);
  perform pg_temp.swap('recommend_requisition(text)', $x$from requisition_checks(q.vendor, q.account, q.amount);$x$, $x$from _req_checks(q);$x$);
  -- With several lines, the advice about one supply (how long it lasts, order so many of it) would speak for the whole order.
  perform pg_temp.swap('recommend_requisition(text)', $x$from requisition_lines l where l.requisition = q.id order by l.id limit 1;$x$, $x$from requisition_lines l where l.requisition = q.id and not q.lined order by l.id limit 1;$x$);
  perform pg_temp.swap('make_blanket_po(text,date)', $x$  if p_ends is null or p_ends < current_date then$x$, $x$  if p.lined then return jsonb_build_object('allowed', false, 'reason', format('%s is made of lines and is received by line. A blanket order is one amount that is released in pieces, so ask for it as one amount.', p_po)); end if;
  if p_ends is null or p_ends < current_date then$x$);
end $do$;

-- ================================================================== orders close to a limit
-- For the person who approves. It lists, it does not judge, and it never stops a request.
create function purchase_split_note(p_req text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare q requisitions; n int := setting_num('purchase_split_days'); found_ jsonb; sum_ numeric; lim record; me uuid := current_person_id();
begin
  select * into q from requisitions where id = p_req;
  if q.id is null or me is null or coalesce(current_level(), -1) not between 1 and 5
     or not (finance_staff() or person_rank(me, q.department) >= 1 or q.requested_by = me) then return jsonb_build_object('show', false); end if;
  if n is null or n <= 0 then return jsonb_build_object('show', false); end if;
  select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'title', x.title, 'amount', x.amount, 'on', x.on_, 'department', x.dept, 'status', x.status) order by x.on_ desc, x.id), '[]'), coalesce(sum(x.amount), 0) into found_, sum_
    from (select p.id, coalesce(r.title, 'Brought over from another system') title, p.amount, p.issued_at::date on_, (select name from org_units u where u.id = p.department and u.org_id = p.org_id) dept, p.status
            from purchase_orders p left join requisitions r on r.id = p.requisition
           where p.vendor = q.vendor and p.status <> 'Cancelled' and p.requisition is distinct from q.id and p.issued_at::date > q.created_at::date - n
          union all
          select r.id, r.title, r.amount, r.created_at::date, (select name from org_units u where u.id = r.department and u.org_id = r.org_id), r.status
            from requisitions r where r.vendor = q.vendor and r.id <> q.id and r.created_at::date > q.created_at::date - n
             and r.status in ('Awaiting department approval', 'Needs coding', 'Pending approval')) x;
  -- The lowest limit this request is under and the orders together are not
  select * into lim from (
    select e.key || ' approval limit' as name, e.value::numeric as at from settings s, jsonb_each_text(s.value) e where s.key = 'default_limits' and e.value ~ '^[0-9.]+$'
    union all select 'Board threshold', board_threshold()
    union all select 'State competitive purchasing amount (Tex. Educ. Code § 44.031(a))', competitive_threshold()) l
   where l.at is not null and q.amount < l.at and q.amount + sum_ >= l.at order by l.at limit 1;
  if sum_ = 0 or lim.at is null then return jsonb_build_object('show', false, 'days', n); end if;
  return jsonb_build_object('show', true, 'days', n, 'limit', lim.name, 'limit_at', lim.at, 'amount', q.amount, 'others', sum_, 'total', q.amount + sum_, 'orders', found_,
    'say', format('This request is %s. With the other orders and requests to this vendor in the last %s days it is %s, past the %s of %s. There are ordinary reasons for that. Read the list, then decide.',
                  money_text(q.amount), n, money_text(q.amount + sum_), lower(left(lim.name, 1)) || substr(lim.name, 2), money_text(lim.at)));
end $$;

-- ================================================================== setting the money aside
create or replace function finance_on_po_released(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; p purchase_orders;
begin
  select * into e from events where id = p_event;
  select * into p from purchase_orders where id = e.payload ->> 'po';
  insert into ledger (account, fiscal_year, kind, amount, source, trace)
    select a.account, fiscal_year(p.issued_at::date), 'encumbrance', a.amount, p.id, p_event from _po_accounts(p.id) a;
end $$;

-- An order that is wholly received and billed is closed, and whatever is still set aside for it goes back to its accounts.
-- A bill on hold doesn't keep it open: released later, it is matched against an order that has nothing left to pay.
create function _close_if_done(p_po text, p_force boolean default false) returns boolean
language plpgsql security definer set search_path = public as $$
declare p purchase_orders; paid numeric; tol numeric;
begin
  select * into p from purchase_orders where id = p_po;
  if not p.lined or p.status <> 'Received' or exists (select 1 from invoices where po = p.id and status not in ('Paid', 'On hold')) then return false; end if;
  if not p_force then
    select coalesce(sum(i.amount - i.tax), 0) into paid from invoices i where i.po = p.id and i.status = 'Paid';
    tol := least(coalesce(setting_num('ap_match_tolerance', 'dollars'), 0), p.amount * coalesce(setting_num('ap_match_tolerance', 'percent'), 0) / 100);
    if paid < p.amount - tol and exists (select 1 from _po_lines(p.id) l where l.qty > coalesce((select sum(il.qty) from invoice_lines il join invoices i on i.id = il.invoice where il.line = l.id and i.status = 'Paid'), 0)) then
      return false;
    end if;
  end if;
  update purchase_orders set status = 'Closed' where id = p.id;
  insert into ledger (account, fiscal_year, kind, amount, source) select o.account, fiscal_year(), 'liquidation', o.amount, p.id from _po_open(p.id) o where o.amount > 0;
  return true;
end $$;

-- Every line is in: the order is received, and the same event goes out as when it is received whole.
create function _receive_if_done(p_po text, p_note text) returns boolean
language plpgsql security definer set search_path = public as $$
declare p purchase_orders; who uuid;
begin
  select * into p from purchase_orders where id = p_po;
  if not p.lined or p.status <> 'Issued' or exists (select 1 from _po_lines(p.id) l where l.received_qty < l.qty) then return false; end if;
  select received_by into who from po_deliveries where po = p.id and kind = 'delivery' order by received_at desc limit 1;
  if who is null then return false; end if;
  update purchase_orders set status = 'Received', received_by = who, received_at = now() where id = p.id;
  perform _publish('procurement.goods.received', jsonb_build_object('po', p.id, 'note', p_note), p.trace);
  return true;
end $$;

-- Change an order by its lines. The money set aside moves in each account by what that account's share changes.
create function change_po_lines(p_po text, p_lines jsonb, p_reason text, p_on date default current_date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p purchase_orders; a jsonb; x jsonb; l requisition_lines; q numeric; c numeric; billed numeric; new_total numeric; orig numeric; diff numeric; shut text; fy int; cleft numeric; cid text;
        after_ jsonb; d record; changed jsonb := '[]'; at_ timestamptz; plan jsonb := '[]';
begin
  select * into p from purchase_orders where id = p_po for update;
  if not found or p.status <> 'Issued' or not p.lined then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not an open order with lines, so there are no lines to change. Look it up on Purchase orders.', p_po));
  end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'The reason is missing. Say why the order changes.'); end if;
  if p_on is null or p_on > current_date then return jsonb_build_object('allowed', false, 'reason', 'The change date is missing or in the future. Enter the day it was agreed.'); end if;
  if jsonb_typeof(coalesce(p_lines, 'null')) <> 'array' then return jsonb_build_object('allowed', false, 'reason', 'Nothing is changed yet. Change at least one line.'); end if;
  new_total := p.amount;
  for x in select * from jsonb_array_elements(p_lines) loop
    select * into l from _po_lines(p.id) z where z.id::text = x ->> 'line';
    if not found then return jsonb_build_object('allowed', false, 'reason', 'One of those lines is not on this order. Open the order again.'); end if;
    if plan @> jsonb_build_array(jsonb_build_object('line', l.id)) then return jsonb_build_object('allowed', false, 'reason', 'The same line is there twice. Keep one of them.'); end if;
    if coalesce(x ->> 'qty', '') !~ '^[0-9]{1,7}(\.[0-9]{1,2})?$' or coalesce(x ->> 'unit_price', '') !~ '^[0-9]{1,9}(\.[0-9]{1,4})?$' then
      return jsonb_build_object('allowed', false, 'reason', format('Line %s, %s has a number that can''t be read. Enter how many and the price of one.', l.line_no, l.description)); end if;
    q := (x ->> 'qty')::numeric; c := (x ->> 'unit_price')::numeric;
    continue when q = l.qty and c = l.unit_cost;
    billed := coalesce((select sum(il.qty) from invoice_lines il join invoices i on i.id = il.invoice where il.line = l.id and i.status <> 'On hold'), 0);
    if q < greatest(l.received_qty, billed) then
      return jsonb_build_object('allowed', false, 'reason', format('Line %s, %s: %s already came in or were billed. The line cannot go below that.', l.line_no, l.description, _qty(greatest(l.received_qty, billed)))); end if;
    if c <> l.unit_cost and exists (select 1 from invoices i where i.po = p.id and i.status <> 'On hold') then
      return jsonb_build_object('allowed', false, 'reason', format('Line %s, %s: the order has been billed, so its price stays. Settle the difference on the invoice.', l.line_no, l.description)); end if;
    new_total := new_total - l.amount + round(q * c, 2);
    plan := plan || jsonb_build_array(jsonb_build_object('line', l.id, 'line_no', l.line_no, 'name', l.description, 'qty_was', l.qty, 'qty', q, 'price_was', l.unit_cost, 'price', c, 'was', l.amount, 'amount', round(q * c, 2)));
  end loop;
  if jsonb_array_length(plan) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Nothing is different from the order. Change how many, or the price.'); end if;
  if new_total <= 0 then return jsonb_build_object('allowed', false, 'reason', 'That leaves nothing on the order. Keep at least one line.'); end if;
  a := authorize('procurement.po.change', 'purchasing', new_total);
  if not (a ->> 'allowed')::boolean then return a; end if;
  shut := period_closed_reason(p_on);
  if shut is not null then return refuse('procurement.po.change', format('The change is dated in a closed month. %s', shut), p_po); end if;
  diff := new_total - p.amount;
  orig := coalesce((select old_amount from po_change_orders where po = p.id order by approved_at limit 1), p.amount);
  if orig >= 1000000 and new_total > orig * 1.25 then
    return refuse('procurement.po.change', format('%s started at $%s. Tex. Educ. Code § 44.0411(d) does not allow a contract of $1 million or more to go up by more than 25 percent. Rebid it.', p_po, to_char(orig, 'FM999,999,990')), p_po);
  end if;
  if diff > 0 and p.contract is not null then
    cleft := contract_left(p.contract);
    if diff > cleft then return refuse('procurement.po.change', format('Only $%s is left on the contract. The board raises the limit first.', to_char(cleft, 'FM999,999,990.00')), p_po); end if;
  end if;
  -- What each account gives or takes
  fy := fiscal_year(p.issued_at::date);
  for d in select z.account, sum(z.amount) amount from (
             select s.account, s.amount from jsonb_array_elements(plan) w, _split_amount((w ->> 'amount')::numeric, _line_accounts((w ->> 'line')::bigint)) s
             union all select t.account, -t.amount from jsonb_array_elements(plan) w join requisition_line_accounts t on t.line = (w ->> 'line')::bigint) z group by 1 having sum(z.amount) <> 0 loop
    if d.amount > 0 and d.amount > budget_available(d.account, fy) then
      return refuse('procurement.po.change', format('Only $%s is available in %s for the increase. Tex. Educ. Code § 44.0411(b) allows it only from money that is available; ask for a budget transfer first.',
        to_char(budget_available(d.account, fy), 'FM999,999,990.00'), (select key from records where id = d.account)), p_po);
    end if;
    changed := changed || jsonb_build_array(jsonb_build_object('account', d.account, 'amount', d.amount));
  end loop;
  insert into po_change_orders (po, old_amount, new_amount, difference, reason, effective_on, approved_by, lines) values (p.id, p.amount, new_total, diff, trim(p_reason), p_on, current_person_id(), plan) returning id into cid;
  for x in select * from jsonb_array_elements(plan) loop
    after_ := (select jsonb_agg(jsonb_build_object('account', s.account, 'amount', s.amount)) from _split_amount((x ->> 'amount')::numeric, _line_accounts((x ->> 'line')::bigint)) s);
    update requisition_line_accounts t set amount = (b2 ->> 'amount')::numeric from jsonb_array_elements(after_) b2 where t.line = (x ->> 'line')::bigint and t.account = (b2 ->> 'account')::uuid;
    update requisition_lines set qty = (x ->> 'qty')::numeric, unit_cost = (x ->> 'price')::numeric, amount = (x ->> 'amount')::numeric where id = (x ->> 'line')::bigint;
  end loop;
  update purchase_orders set amount = new_total where id = p.id;
  at_ := case when p_on = current_date then now() else p_on::timestamptz + interval '12 hours' end;
  insert into ledger (account, fiscal_year, kind, amount, source, created_at)
    select (z ->> 'account')::uuid, fy, case when (z ->> 'amount')::numeric > 0 then 'encumbrance' else 'liquidation' end, abs((z ->> 'amount')::numeric), p.id, at_ from jsonb_array_elements(changed) z;
  perform _publish('procurement.po.changed', jsonb_build_object('po', p.id, 'change_order', cid, 'difference', diff), p.trace);
  perform write_audit('procurement.po.change', 'Allowed', format('%s on %s: %s to %s, by line (%s)', cid, p.id, p.amount, new_total, trim(p_reason)));
  -- Taking off what was never going to come can finish the order.
  if _receive_if_done(p.id, 'The rest was taken off the order') then perform _close_if_done(p.id); end if;
  return a || jsonb_build_object('id', cid, 'po', p.id, 'difference', diff, 'amount', new_total, 'status', (select status from purchase_orders where id = p.id));
end $$;

do $do$ begin
  perform pg_temp.swap('change_po_amount(text,numeric,text,date)', $x$  a := authorize('procurement.po.change', 'purchasing', p_new_amount);$x$,
    $x$  if p.lined then return jsonb_build_object('allowed', false, 'reason', format('%s is made of lines. Change the lines, and the amount follows.', p_po)); end if;
  a := authorize('procurement.po.change', 'purchasing', p_new_amount);$x$);
end $do$;

-- What is left on a received order that no one will bill (a price that came in lower, a credit) is let go by a person.
create function close_po_rest(p_po text, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p purchase_orders; a jsonb; let_go numeric;
begin
  select * into p from purchase_orders where id = p_po for update;
  if not found or not p.lined or p.status <> 'Received' then return jsonb_build_object('allowed', false, 'reason', format('%s is not a received order with lines waiting to be closed. Look it up on Purchase orders.', p_po)); end if;
  a := authorize('procurement.po.change', 'purchasing', p.amount);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'The reason is missing. Say why nothing more will be billed.'); end if;
  if exists (select 1 from invoices where po = p.id and status not in ('Paid', 'On hold')) then return jsonb_build_object('allowed', false, 'reason', 'An invoice on this order is not paid yet. Finish it first.'); end if;
  if not exists (select 1 from invoices where po = p.id and status = 'Paid') then return jsonb_build_object('allowed', false, 'reason', 'Nothing on this order has been billed. The goods are here, so the bill is still to come.'); end if;
  let_go := coalesce((select sum(o.amount) from _po_open(p.id) o where o.amount > 0), 0);
  perform _close_if_done(p.id, true);
  perform write_audit('procurement.po.change', 'Allowed', format('%s closed, %s let go (%s)', p.id, let_go, trim(p_reason)));
  return a || jsonb_build_object('po', p.id, 'let_go', let_go);
end $$;

-- ================================================================== receiving by line
do $do$ begin
  perform pg_temp.swap('record_delivery(text,jsonb,jsonb,text,boolean)', $x$v_hand numeric; used record;$x$, $x$v_hand numeric; used record; extra_ok boolean := false; over_ text[] := '{}';$x$);
  perform pg_temp.swap('record_delivery(text,jsonb,jsonb,text,boolean)', $x$has_lines := exists (select 1 from requisition_lines where requisition = po.requisition);$x$, $x$has_lines := exists (select 1 from _po_lines(po.id));
    extra_ok := po.lined and coalesce(_setting('po_over_receipt') #>> '{}', 'refuse') = 'flag';$x$);
  perform pg_temp.swap('record_delivery(text,jsonb,jsonb,text,boolean)', $x$select rl.*, r2.name into l from requisition_lines rl join records r2 on r2.id = rl.item where rl.id = (x ->> 'line')::bigint and po.id is not null and rl.requisition = po.requisition;$x$,
    $x$select rl.*, coalesce(rl.description, r2.name) as name into l from _po_lines(po.id) rl left join records r2 on r2.id = rl.item where rl.id = (x ->> 'line')::bigint;$x$);
  perform pg_temp.swap('record_delivery(text,jsonb,jsonb,text,boolean)', $x$      if q > l.qty - l.received_qty then$x$, $x$      if q > l.qty - l.received_qty and extra_ok then
        over_ := over_ || format('%s: %s more than ordered', l.name, _qty(q - greatest(l.qty - l.received_qty, 0)));
      elsif q > l.qty - l.received_qty then$x$);
  perform pg_temp.swap('record_delivery(text,jsonb,jsonb,text,boolean)', $x$and received_qty + q <= qty returning * into l;$x$, $x$and (extra_ok or received_qty + q <= qty) returning * into l;$x$);
  perform pg_temp.swap('record_delivery(text,jsonb,jsonb,text,boolean)', $x$jsonb_build_object('line', l.id, 'item', (select key from records where id = l.item), 'name', (select name from records where id = l.item), 'location',$x$,
    $x$jsonb_build_object('line', l.id, 'line_no', l.line_no, 'unit', l.unit, 'item', (select key from records where id = l.item), 'name', coalesce(l.description, (select name from records where id = l.item)), 'location',$x$);
  perform pg_temp.swap('record_delivery(text,jsonb,jsonb,text,boolean)', $x$not exists (select 1 from requisition_lines where requisition = po.requisition and received_qty < qty)$x$, $x$not exists (select 1 from _po_lines(po.id) w where w.received_qty < w.qty)$x$);
  perform pg_temp.swap('record_delivery(text,jsonb,jsonb,text,boolean)', $x$insert into po_deliveries (po, lines, note, complete, received_by) values (po.id, got, nullif(left(trim(p_note), 500), ''), whole, me)$x$,
    $x$insert into po_deliveries (po, lines, note, complete, received_by, flag) values (po.id, got, nullif(left(trim(p_note), 500), ''), whole, me, nullif(array_to_string(over_, '; '), ''))$x$);
  perform pg_temp.swap('record_delivery(text,jsonb,jsonb,text,boolean)', $x$format('%s part received on %s', po.id, did));$x$, $x$format('%s part received on %s', po.id, did));
    if po.lined then perform _publish('procurement.goods.part_received', jsonb_build_object('po', po.id, 'delivery', did), po.trace); end if;$x$);
  perform pg_temp.swap('record_delivery(text,jsonb,jsonb,text,boolean)', $x$case when jsonb_array_length(got) > 0 then format('Stock went up$x$, $x$case when cardinality(over_) > 0 then 'More came than was ordered: ' || array_to_string(over_, '; ') || '.' end,
                     case when po.lined then null when jsonb_array_length(got) > 0 then format('Stock went up$x$);
  perform pg_temp.swap('record_delivery(text,jsonb,jsonb,text,boolean)', $x$when po.id is not null then 'The order stays open$x$, $x$when po.lined then 'The order stays open for the rest. What came can be matched to its invoice now.' when po.id is not null then 'The order stays open$x$);

  perform pg_temp.swap('delivery_form(text,text)', $x$jsonb_build_object('line', l.id, 'item', i.key, 'name', i.name, 'location', w.name, 'ordered', l.qty, 'received', l.received_qty,$x$,
    $x$jsonb_build_object('line', l.id, 'line_no', l.line_no, 'unit', l.unit, 'item', coalesce(i.key, 'Line ' || l.line_no), 'name', coalesce(l.description, i.name), 'location', w.name, 'ordered', l.qty, 'received', l.received_qty,$x$);
  perform pg_temp.swap('delivery_form(text,text)', $x$_slip_qty(p_text, i.key, i.name)) order by l.id), '[]')
      into lines from requisition_lines l join records i on i.id = l.item left join records w on w.id = l.location where l.requisition = po.requisition and l.received_qty < l.qty;$x$,
    $x$_slip_qty(p_text, i.key, coalesce(l.description, i.name))) order by l.id), '[]')
      into lines from _po_lines(po.id) l left join records i on i.id = l.item left join records w on w.id = l.location where l.received_qty < l.qty;$x$);
  perform pg_temp.swap('delivery_form(text,text)', $x$jsonb_build_object('allowed', true, 'po', po.id,$x$, $x$jsonb_build_object('allowed', true, 'extra_ok', case when po.lined and coalesce(_setting('po_over_receipt') #>> '{}', 'refuse') = 'flag' then true end, 'po', po.id,$x$);
  perform pg_temp.swap('delivery_form(text,text)', $x$from requisition_lines l where po.id is not null and l.requisition = po.requisition and l.item = s.item$x$, $x$from _po_lines(po.id) l where l.item = s.item$x$);

  -- "Receive" on the whole order counts every line, so the record always says what came.
  perform pg_temp.swap('receive_po(text,text)', $x$  update purchase_orders set status = 'Received', received_by = me, received_at = now() where id = p.id;$x$, $x$  if p.lined and exists (select 1 from _po_lines(p.id) l where l.received_qty < l.qty) then
    return record_delivery(p.id, (select jsonb_agg(jsonb_build_object('line', l.id, 'qty', l.qty - l.received_qty)) from _po_lines(p.id) l where l.received_qty < l.qty), null, p_note);
  end if;
  update purchase_orders set status = 'Received', received_by = me, received_at = now() where id = p.id;$x$);
  -- One asset is proposed for the units that each cost the threshold or more, not for forty chairs that add up to it.
  perform pg_temp.swap('finance_on_goods_received_assets(bigint)', $x$  if p.id is null or th is null$x$, $x$  if p.lined then
    p.amount := coalesce((select sum(l.amount) from _po_lines(p.id) l where l.unit_cost >= th), 0);
    p.account := coalesce((select a.account from _po_lines(p.id) l join requisition_line_accounts a on a.line = l.id where l.unit_cost >= th order by a.amount desc limit 1), p.account);
  end if;
  if p.id is null or th is null$x$);
end $do$;

-- Something goes back to the vendor. The line is short again, so the order waits for a replacement; if none is coming,
-- Purchasing takes it off the order.
create function record_return(p_po text, p_lines jsonb, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p purchase_orders; me uuid := current_person_id(); x jsonb; l requisition_lines; q numeric; got jsonb := '[]'; billed numeric; owed numeric := 0; stop text; did text; hand numeric; opened boolean; ev bigint;
begin
  select * into p from purchase_orders where id = p_po and org_id = current_org() for update;
  if not found or not _po_visible(p) then return jsonb_build_object('allowed', false, 'reason', 'That order is not one you can see. Ask Purchasing for its number.'); end if;
  if not p.lined then return jsonb_build_object('allowed', false, 'reason', format('%s is one amount with no lines, so there is no line to send back. Tell Purchasing.', p_po)); end if;
  if p.status = 'Cancelled' then return jsonb_build_object('allowed', false, 'reason', format('%s is cancelled, so nothing goes back on it. Ask Purchasing.', p_po)); end if;
  p.status := 'Issued'; stop := _receive_stop(p);   -- whoever may receive the order may send it back
  if stop is not null then return refuse('procurement.goods.return', stop, p_po); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'The reason is missing. Say why it goes back.'); end if;
  if jsonb_typeof(coalesce(p_lines, 'null')) <> 'array' then return jsonb_build_object('allowed', false, 'reason', 'Nothing is counted yet. Enter how many of each go back.'); end if;
  for x in select * from jsonb_array_elements(p_lines) loop
    if coalesce(x ->> 'qty', '') !~ '^[0-9]{1,7}(\.[0-9]{1,2})?$' then return jsonb_build_object('allowed', false, 'reason', 'Each count is a number, zero or more. Fix the one that is not.'); end if;
    q := (x ->> 'qty')::numeric; continue when q = 0;
    select * into l from _po_lines(p.id) z where z.id::text = x ->> 'line';
    if not found then return jsonb_build_object('allowed', false, 'reason', 'One of those lines is not on this order. Open the order again.'); end if;
    if got @> jsonb_build_array(jsonb_build_object('line', l.id)) then return jsonb_build_object('allowed', false, 'reason', 'The same line is there twice. Put one count on each.'); end if;
    if q > l.received_qty then return jsonb_build_object('allowed', false, 'reason', format('%s: %s came in, so no more than that can go back. Fix the count.', l.description, _qty(l.received_qty))); end if;
    select on_hand into hand from inventory where item = l.item and location = l.location;
    if found and hand < q then return jsonb_build_object('allowed', false, 'reason', format('%s: only %s are left in stock there. Fix the count, or correct the stock first.', l.description, _qty(hand))); end if;
    billed := coalesce((select sum(il.qty) from invoice_lines il join invoices i on i.id = il.invoice where il.line = l.id and _invoice_counts(i.status)), 0);
    owed := owed + round(greatest(billed - (l.received_qty - q), 0) * l.unit_cost, 2);
    got := got || jsonb_build_array(jsonb_build_object('line', l.id, 'line_no', l.line_no, 'unit', l.unit, 'name', l.description, 'qty', q));
  end loop;
  if jsonb_array_length(got) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Every count is zero. Enter how many of each go back.'); end if;
  -- Billed as one amount, so no line says how much: what was billed over what is still here.
  if exists (select 1 from invoices i where i.po = p.id and _invoice_counts(i.status) and not exists (select 1 from invoice_lines il where il.invoice = i.id)) then
    owed := greatest(owed, least((select sum(round((g ->> 'qty')::numeric * z.unit_cost, 2)) from jsonb_array_elements(got) g join requisition_lines z on z.id = (g ->> 'line')::bigint),
      (select sum(coalesce(i.pay_amount, i.amount)) from invoices i where i.po = p.id and _invoice_counts(i.status))
        - (select coalesce(sum(r.amount), 0) from _po_received(p.id) r) + (select sum(round((g ->> 'qty')::numeric * z.unit_cost, 2)) from jsonb_array_elements(got) g join requisition_lines z on z.id = (g ->> 'line')::bigint)));
  end if;
  for x in select * from jsonb_array_elements(got) loop
    update requisition_lines set received_qty = received_qty - (x ->> 'qty')::numeric, returned_qty = returned_qty + (x ->> 'qty')::numeric where id = (x ->> 'line')::bigint returning * into l;
    update inventory set on_hand = on_hand - (x ->> 'qty')::numeric where item = l.item and location = l.location;
  end loop;
  insert into po_deliveries (po, lines, note, complete, received_by, kind, credit) values (p.id, got, left(trim(p_reason), 500), false, me, 'return', nullif(owed, 0)) returning id into did;
  update purchase_orders set status = 'Issued', received_by = null, received_at = null where id = p.id and status = 'Received' and exists (select 1 from _po_lines(p.id) z where z.received_qty < z.qty);
  opened := found;
  ev := _publish('procurement.goods.returned', jsonb_build_object('po', p.id, 'delivery', did, 'credit', owed), p.trace);
  perform write_audit('procurement.goods.return', 'Allowed', format('%s on %s: %s', did, p.id, trim(p_reason)));
  return jsonb_build_object('allowed', true, 'id', did, 'po', p.id, 'credit', owed, 'open', opened,
    'say', concat_ws(' ', 'The return is recorded.', case when owed > 0 then format('%s of it was already billed, so Accounts Payable asks the vendor for a credit.', money_text(owed)) end),
    'next', case when (select status from purchase_orders where id = p.id) = 'Issued' then 'The order is open for a replacement. If none is coming, Purchasing takes it off the order.' else 'The order was already paid and closed. Accounts Payable settles it with the vendor.' end);
end $$;

-- Finance hears of a return: a bill waiting for approval is matched again, and someone asks for the credit.
create function finance_on_goods_returned(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; p purchase_orders; inv text;
begin
  select * into e from events where id = p_event;
  select * into p from purchase_orders where id = e.payload ->> 'po';
  if p.id is null then return; end if;
  for inv in select id from invoices where po = p.id and status = 'Ready for approval' and approved_by is null order by id loop
    update invoices set status = 'Waiting on receiving', pay_amount = null where id = inv;
  end loop;
  for inv in select id from invoices where po = p.id and status = 'Waiting on receiving' order by id loop perform match_invoice(inv); end loop;
  if coalesce((e.payload ->> 'credit')::numeric, 0) > 0 then
    perform notify(w.id, 'finance.return_credit', jsonb_build_object('po', p.id, 'vendor', (select name from records where id = p.vendor), 'amount', money_text((e.payload ->> 'credit')::numeric)), p_event)
      from _who_may('finance.match.resolve', dept_for('accounts_payable')) w where person_rank(w.id, dept_for('accounts_payable')) >= 1;
  end if;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('finance', 'procurement.goods.part_received', 'Match the invoice for the part of an order that has arrived', 'finance_on_goods_received'),
  ('finance', 'procurement.goods.returned', 'Match a waiting invoice again after a return, and ask the vendor for a credit on what was billed', 'finance_on_goods_returned');
do $do$ begin
  perform pg_temp.swap('procurement_on_goods_received(bigint)', $x$select * from requisition_lines where requisition = p.requisition and received_qty < qty$x$, $x$select * from _po_lines(p.id) w where w.received_qty < w.qty$x$);
  perform pg_temp.swap('finance_on_goods_received(bigint)', $x$status = 'Waiting on receiving' loop$x$, $x$status = 'Waiting on receiving' order by id loop$x$);
end $do$;

-- ================================================================== the match, by line
-- What the order says to pay for an invoice: its own lines at the order's price, or what has come in and isn't billed yet.
create function _order_price(p_invoice text) returns numeric
language sql stable security definer set search_path = public as $$
  -- Never more than what came in less every earlier bill, so an earlier bill entered as one total counts against the lines too.
  select case when not p.lined then p.amount when p.status = 'Closed' then 0 else greatest(least(
      (select coalesce(sum(r.amount), 0) from _po_received(p.id) r) - (select coalesce(sum(coalesce(o.pay_amount, o.amount)), 0) from invoices o where o.po = p.id and o.id <> i.id and _invoice_counts(o.status)),
      (select sum(round(greatest(least(il.qty, least(l.received_qty, l.qty) - coalesce((select sum(o.qty) from invoice_lines o join invoices oi on oi.id = o.invoice
                where o.line = l.id and o.invoice <> i.id and _invoice_counts(oi.status)), 0)), 0) * l.unit_cost, 2)) from invoice_lines il join requisition_lines l on l.id = il.line where il.invoice = i.id)), 0) end
    from invoices i join purchase_orders p on p.id = i.po where i.id = p_invoice
$$;

create function _unit_price(n numeric) returns text language sql immutable set search_path = public as $$
  select to_char(n, case when n = round(n, 2) then 'FM999,999,990.00' else 'FM999,999,990.0000' end)
$$;

create function _match_lines(p_invoice text, out st text, out nt text)
language plpgsql security definer set search_path = public as $$
declare i invoices; p purchase_orders; tol_d numeric := coalesce(setting_num('ap_match_tolerance', 'dollars'), 0); tol_p numeric := coalesce(setting_num('ap_match_tolerance', 'percent'), 0);
        net numeric; d numeric; want numeric := 0; l record; before_ numeric; others numeric; short text[] := '{}'; why text[] := '{}'; by_line boolean; weights jsonb;
begin
  select * into i from invoices where id = p_invoice;
  select * into p from purchase_orders where id = i.po;
  net := i.amount - i.tax;
  others := (select coalesce(sum(coalesce(o.pay_amount, o.amount)), 0) from invoices o where o.po = p.id and o.id <> i.id and _invoice_counts(o.status));
  by_line := exists (select 1 from invoice_lines where invoice = i.id);
  if by_line then
    for l in select il.qty, il.unit_price, il.amount, z.id, z.line_no, coalesce(z.description, 'item') as name, z.qty as ordered, z.received_qty, z.unit_cost from invoice_lines il join requisition_lines z on z.id = il.line where il.invoice = i.id order by z.line_no, z.id loop
      before_ := (select coalesce(sum(o.qty), 0) from invoice_lines o join invoices oi on oi.id = o.invoice where o.line = l.id and o.invoice <> i.id and _invoice_counts(oi.status));
      if l.qty + before_ > l.received_qty and l.qty + before_ <= l.ordered then
        short := short || format('Line %s, %s: %s billed and %s received.', l.line_no, l.name, _qty(l.qty + before_), _qty(l.received_qty));
      elsif l.qty + before_ > l.ordered then
        why := why || format('Line %s, %s: %s billed in all and %s ordered.', l.line_no, l.name, _qty(l.qty + before_), _qty(l.ordered));
      end if;
      d := l.amount - round(l.qty * l.unit_cost, 2); want := want + round(l.qty * l.unit_cost, 2);
      if abs(d) > tol_d or abs(d) > round(l.qty * l.unit_cost, 2) * tol_p / 100 then
        why := why || format('Line %s, %s: billed at $%s each and the order says $%s, %s %s in all.', l.line_no, l.name, _unit_price(l.unit_price), _unit_price(l.unit_cost), money_text(abs(d)), case when d > 0 then 'more' else 'less' end);
      end if;
    end loop;
    d := net - want;
    if why = '{}' and (abs(d) > tol_d or abs(d) > want * tol_p / 100) then why := why || format('The lines together are %s %s the order''s prices.', money_text(abs(d)), case when d > 0 then 'over' else 'under' end); end if;
  else
    want := (select coalesce(sum(r.amount), 0) from _po_received(p.id) r) - others;
    d := net - want;
    if abs(d) > tol_d or abs(d) > greatest(want, 0) * tol_p / 100 then
      if d > 0 and p.status = 'Issued' then short := short || format('Billed %s, and %s has come in that is not billed yet.', money_text(net), money_text(greatest(want, 0)));
      else why := why || format('Invoice is %s %s what came in and is not billed yet (%s). Enter it by line to see which.', money_text(abs(d)), case when d > 0 then 'over' else 'under' end, money_text(greatest(want, 0))); end if;
    end if;
  end if;
  -- However it is billed, the bills together never pass the order without a person.
  if net + others > p.amount + least(tol_d, p.amount * tol_p / 100) then
    why := why || format('With this one, %s is billed on an order of %s.', money_text(net + others), money_text(p.amount));
  end if;
  if by_line then
    select jsonb_agg(jsonb_build_object('account', s.account, 'amount', s.amount)) into weights from invoice_lines il, _split_amount(il.amount, _line_accounts(il.line)) s where il.invoice = i.id;
  else
    select jsonb_agg(jsonb_build_object('account', z.account, 'amount', z.amount)) into weights from (
      select u.account, sum(u.amount) amount from (select r.account, r.amount from _po_received(p.id) r
        union all select s.account, -s.amount from invoices o, _invoice_parts(o.id) s where o.po = p.id and o.id <> i.id and _invoice_counts(o.status)) u group by 1 having sum(u.amount) > 0) z;
  end if;
  if weights is null or (select sum((w ->> 'amount')::numeric) from jsonb_array_elements(weights) w) = 0 then
    select jsonb_agg(jsonb_build_object('account', a.account, 'amount', a.amount)) into weights from _po_accounts(p.id) a;
  end if;
  delete from invoice_accounts where invoice = i.id;
  insert into invoice_accounts (invoice, account, amount) select i.id, s.account, s.amount from _split_amount(i.amount, weights) s;
  if cardinality(short) > 0 then st := 'Waiting on receiving'; nt := array_to_string(short || why, ' ');
  elsif i.tax > 0 then st := 'Match exception'; nt := format('Sales tax of $%s was charged. The district is exempt (Tax Code 151.309). Pay at PO price or ask the vendor for a corrected invoice.', to_char(i.tax, 'FM999,990.00'));
  elsif cardinality(why) > 0 then st := 'Match exception'; nt := array_to_string(why, ' ') || format(' Tolerance is $%s and %s%%.', tol_d, tol_p);
  else st := 'Ready for approval'; nt := case when by_line then 'Matched by line: the order, what came in and the invoice agree.' else 'Three-way match passed: what came in and the invoice agree.' end; end if;
end $$;

do $do$ begin
  perform pg_temp.swap('match_invoice(text)', $x$    if p.status = 'Issued' then
      st := $x$, $x$    if p.lined then select m.st, m.nt into st, nt from _match_lines(i.id) m;
    elsif p.status = 'Issued' then
      st := $x$);
  perform pg_temp.swap('resolve_invoice(text,text,text)', $x$    select * into p from purchase_orders where id = i.po;$x$, $x$    select * into p from purchase_orders where id = i.po;
    if p.lined and p_how = 'pay_po_price' then
      p.amount := _order_price(i.id);
      if p.amount <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Nothing that came in on this order is still unbilled, so there is no order price to pay. Put the invoice on hold and ask the vendor.'); end if;
    end if;$x$);
  perform pg_temp.swap('invoice_exception_card(text)', $x$  net := i.amount - coalesce(i.tax, 0);$x$, $x$  if p.lined then p.amount := _order_price(i.id); end if;
  net := i.amount - coalesce(i.tax, 0);$x$);
  perform pg_temp.swap('invoice_exception_card(text)', $x$'ok', p.status <> 'Issued',
        'text', case when p.status = 'Issued' then$x$, $x$'ok', p.status <> 'Issued' or p.lined,
        'text', case when p.status = 'Issued' and p.lined then 'Part of the order has come in. The order price counts only what came and is not billed yet.' when p.status = 'Issued' then$x$);
end $do$;

-- An invoice entered line by line. Two bills for the same amount on one order are ordinary here (half now, half later), so only
-- the vendor's invoice number is checked for a duplicate; how many were billed is checked line by line.
create function enter_invoice_lines(p_vendor_key text, p_invoice_no text, p_invoice_date date, p_tax numeric, p_po text, p_lines jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); p purchase_orders; dup invoices; iid text; st text; x jsonb; l requisition_lines; total numeric := 0; clean jsonb := '[]'; tax numeric := coalesce(p_tax, 0); ev bigint;
begin
  if me is null or person_rank(me, dept_for('accounts_payable')) < 1 then
    return refuse('finance.invoice.enter', 'Only Accounts Payable staff can enter invoices. Send the invoice to Accounts Payable.', p_invoice_no);
  end if;
  select * into p from purchase_orders where id = p_po for update;
  if not found or not p.lined then return jsonb_build_object('allowed', false, 'reason', 'That order has no lines. Enter the invoice as one amount.'); end if;
  if p.vendor is distinct from (select id from records where kind = 'vendor' and key = p_vendor_key) then
    return refuse('finance.invoice.enter', 'That purchase order is with a different vendor. Check the vendor on the invoice, or choose the right order.', p_po);
  end if;
  if coalesce(trim(p_invoice_no), '') = '' or p_invoice_date is null then return jsonb_build_object('allowed', false, 'reason', 'The invoice number or its date is missing. Copy both from the vendor''s invoice.'); end if;
  if tax < 0 then return jsonb_build_object('allowed', false, 'reason', 'The tax is below zero. Enter zero or more.'); end if;
  if jsonb_typeof(coalesce(p_lines, 'null')) <> 'array' then return jsonb_build_object('allowed', false, 'reason', 'No lines were given. Enter how many of each were billed.'); end if;
  for x in select * from jsonb_array_elements(p_lines) loop
    if coalesce(x ->> 'qty', '') !~ '^[0-9]{1,7}(\.[0-9]{1,2})?$' or coalesce(x ->> 'unit_price', '') !~ '^[0-9]{1,9}(\.[0-9]{1,4})?$' then
      return jsonb_build_object('allowed', false, 'reason', 'A line has a number that can''t be read. Enter how many were billed and the price of one.'); end if;
    continue when (x ->> 'qty')::numeric = 0;
    select * into l from _po_lines(p.id) z where z.id::text = x ->> 'line';
    if not found then return jsonb_build_object('allowed', false, 'reason', 'One of those lines is not on this order. Open the order again.'); end if;
    if clean @> jsonb_build_array(jsonb_build_object('line', l.id)) then return jsonb_build_object('allowed', false, 'reason', 'The same line is there twice. Keep one of them.'); end if;
    clean := clean || jsonb_build_array(jsonb_build_object('line', l.id, 'qty', (x ->> 'qty')::numeric, 'unit_price', (x ->> 'unit_price')::numeric, 'amount', round((x ->> 'qty')::numeric * (x ->> 'unit_price')::numeric, 2)));
    total := total + round((x ->> 'qty')::numeric * (x ->> 'unit_price')::numeric, 2);
  end loop;
  if total <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Nothing is billed yet. Enter how many of each line and the price.'); end if;
  ev := _publish('finance.invoice.received', jsonb_build_object('vendor', p_vendor_key, 'invoice_no', p_invoice_no, 'amount', total + tax), p.trace);
  insert into invoices (vendor, invoice_no, invoice_date, amount, tax, po, account, status, entered_by, trace)
    values (p.vendor, trim(p_invoice_no), p_invoice_date, total + tax, tax, p.id, p.account, 'Needs coding', me, ev) returning id into iid;
  insert into invoice_lines (invoice, line, qty, unit_price, amount) select iid, (c ->> 'line')::bigint, (c ->> 'qty')::numeric, (c ->> 'unit_price')::numeric, (c ->> 'amount')::numeric from jsonb_array_elements(clean) c;
  select * into dup from invoices where vendor = p.vendor and id <> iid and status <> 'On hold' and (trim(invoice_no) = trim(p_invoice_no) or (invoice_digits(invoice_no) <> '' and invoice_digits(invoice_no) = invoice_digits(p_invoice_no))) limit 1;
  if found then
    st := 'Possible duplicate';
    update invoices set status = st, note = format('Possible duplicate of %s (invoice %s, $%s).', dup.id, dup.invoice_no, to_char(dup.amount, 'FM999,999,990.00')) where id = iid;
  else st := match_invoice(iid); end if;
  perform write_audit('finance.invoice.enter', 'Allowed', iid || '; ' || st || '; by line');
  return jsonb_build_object('allowed', true, 'id', iid, 'status', st, 'amount', total + tax, 'note', (select note from invoices where id = iid));
end $$;

-- ================================================================== the books: one entry, a line for each account
do $do$ declare def text := replace(pg_get_functiondef('_post_from_rules(text,bigint,text,text,uuid,numeric,date)'::regprocedure), E'\r', '');
  procedure_ text;
  a text := $x$FUNCTION public._post_from_rules(p_event_name text, p_trace bigint, p_source text, p_description text, p_source_account uuid, p_amount numeric, p_date date DEFAULT CURRENT_DATE)$x$;
  b text := $x$    insert into journal_lines (entry, account, fund, debit, credit, memo)
      values (je, acct, f, case r.side when 'debit' then p_amount else 0 end,
              case r.side when 'credit' then p_amount else 0 end, r.memo);$x$;
  c text := E'\nbegin\n  if p_amount is null';
begin
  if position(a in def) = 0 or position(b in def) = 0 or position(c in def) = 0 then raise exception '0379: _post_from_rules changed; update this migration'; end if;
  procedure_ := replace(replace(replace(def, a, $x$FUNCTION public._post_parts_from_rules(p_event_name text, p_trace bigint, p_source text, p_description text, p_parts jsonb, p_date date DEFAULT CURRENT_DATE)$x$),
    b, $x$    if r.account_rule = 'source' then
      insert into journal_lines (entry, account, fund, debit, credit, memo)
        select je, (z ->> 'account')::uuid, f, case r.side when 'debit' then (z ->> 'amount')::numeric else 0 end, case r.side when 'credit' then (z ->> 'amount')::numeric else 0 end, r.memo
          from jsonb_array_elements(p_parts) z;
    else
      insert into journal_lines (entry, account, fund, debit, credit, memo)
        values (je, acct, f, case r.side when 'debit' then p_amount else 0 end, case r.side when 'credit' then p_amount else 0 end, r.memo);
    end if;$x$),
    c, E'\n        p_source_account uuid := (p_parts -> 0 ->> ''account'')::uuid; p_amount numeric := (select sum((z ->> ''amount'')::numeric) from jsonb_array_elements(p_parts) z);' || c);
  execute procedure_;
end $do$;

create function _invoice_parts_json(p_invoice text) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('account', account, 'amount', amount) order by amount desc, account), '[]') from _invoice_parts(p_invoice)
$$;

-- What a paid invoice takes off what is set aside, in each account, never more than is left there
create function _liquidate_lined(p_invoice text) returns void language sql security definer set search_path = public as $$
  insert into ledger (account, fiscal_year, kind, amount, source)
    select x.account, fiscal_year(), 'liquidation', least(o.amount, x.amount), i.po from invoices i, _invoice_parts(i.id) x join lateral (select z.amount from invoices i2, _po_open(i2.po) z where i2.id = p_invoice and z.account = x.account) o on true
     where i.id = p_invoice and least(o.amount, x.amount) > 0
$$;

do $do$ begin
  perform pg_temp.swap('finance_on_invoice_approved(bigint)', $x$  if acct is null then return; end if;$x$, $x$  if acct is null then return; end if;
  if exists (select 1 from invoice_accounts where invoice = i.id) then
    perform _post_parts_from_rules('finance.invoice.approved', p_event, i.id, format('%s %s approved', (select name from records where id = i.vendor), i.invoice_no), _invoice_parts_json(i.id), i.invoice_date);
    return;
  end if;$x$);
  perform pg_temp.swap('finance_on_payment_released(bigint)', $x$    je := _post_from_rules('finance.payment.released', p_event, i.id,
            format('%s %s paid in %s', (select name from records where id = i.vendor), i.invoice_no, e.payload ->> 'run'),
            acct, amt);$x$, $x$    if exists (select 1 from invoice_accounts where invoice = i.id) then
      je := _post_parts_from_rules('finance.payment.released', p_event, i.id, format('%s %s paid in %s', (select name from records where id = i.vendor), i.invoice_no, e.payload ->> 'run'), _invoice_parts_json(i.id));
    else
    je := _post_from_rules('finance.payment.released', p_event, i.id,
            format('%s %s paid in %s', (select name from records where id = i.vendor), i.invoice_no, e.payload ->> 'run'),
            acct, amt);
    end if;$x$);
  perform pg_temp.swap('release_payment_run(text)', $x$  for i in select * from invoices where run = p_run loop
$x$, $x$  for i in select * from invoices where run = p_run loop
    if exists (select 1 from purchase_orders o where o.id = i.po and o.lined) then
      perform _liquidate_lined(i.id);
      insert into ledger (account, fiscal_year, kind, amount, source) select x.account, fiscal_year(), 'expense', x.amount, i.id from _invoice_parts(i.id) x;
      update invoices set status = 'Paid' where id = i.id;
      perform _close_if_done(i.po);
      continue;
    end if;
$x$);
  perform pg_temp.swap('void_payment(text,text)', $x$  insert into ledger (account, fiscal_year, kind, amount, source)
    values (coalesce(i.account, (select account from purchase_orders where id = i.po)), fiscal_year(coalesce(when_, current_date)), 'expense', -p.amount, p.id);
  if i.po is not null then$x$, $x$  if exists (select 1 from purchase_orders o where o.id = i.po and o.lined) then
    insert into ledger (account, fiscal_year, kind, amount, source) select x.account, fiscal_year(coalesce(when_, current_date)), 'expense', -x.amount, p.id from _invoice_parts(i.id) x;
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
    values (coalesce(i.account, (select account from purchase_orders where id = i.po)), fiscal_year(coalesce(when_, current_date)), 'expense', -p.amount, p.id);
  end if;
  if i.po is not null and not exists (select 1 from purchase_orders o where o.id = i.po and o.lined) then$x$);
end $do$;

-- ================================================================== year end, in each account
create or replace function _open_orders_at_year_end(p_fiscal_year integer) returns table(po text, account uuid, account_key text, vendor text, status text, open_amount numeric)
language sql stable security definer set search_path = public as $$
  select o.id, e.account, r.key, v.name, o.status, e.open
    from purchase_orders o
    join (select l.source, l.account, sum(case l.kind when 'encumbrance' then l.amount when 'liquidation' then -l.amount else 0 end) as open
            from ledger l where l.fiscal_year = p_fiscal_year and l.kind in ('encumbrance', 'liquidation') group by l.source, l.account) e on e.source = o.id
    join records r on r.id = e.account left join records v on v.id = o.vendor
   where o.status in ('Issued', 'Received') and e.open > 0
   order by o.id, r.key
$$;
do $do$ begin
  perform pg_temp.swap('_received_not_invoiced(integer)', $x$   where o.status = 'Received' and o.received_at::date$x$, $x$   where not o.lined and o.status = 'Received' and o.received_at::date$x$);
  perform pg_temp.swap('_received_not_invoiced(integer)', $x$   order by o.id
$x$, $x$  union all
  -- An order with lines: what had come in by the last day, less what was billed and in the books by then, in each account
  select o.id, u.account, r.key, v.name, u.amount, (select max(d.received_at)::date from po_deliveries d where d.po = o.id and d.kind = 'delivery' and d.received_at::date <= z.d)
    from purchase_orders o cross join z
    cross join lateral (select t.account, sum(t.amount) amount from (select g.account, g.amount from _po_received(o.id, z.d) g
        union all select s.account, -s.amount from invoices i, _invoice_parts(i.id) s where i.po = o.id and exists (select 1 from journal_entries e where e.source = i.id and journal_in_books(e.status) and e.entry_date <= z.d)) t
        group by 1 having sum(t.amount) > 0) u
    join records r on r.id = u.account left join records v on v.id = o.vendor
   where o.lined and o.status <> 'Cancelled' and exists (select 1 from po_deliveries d where d.po = o.id and d.received_at::date between z.a and z.d)
     -- Closed, with every bill in the books by then: a cent that came in cheaper is not owed
     and not (o.status = 'Closed' and not exists (select 1 from invoices i where i.po = o.id and i.status <> 'On hold' and not exists (select 1 from journal_entries e where e.source = i.id and journal_in_books(e.status) and e.entry_date <= z.d)))
     and not exists (select 1 from journal_entries e where e.source = 'year_end_accrual:' || p_fiscal_year || ':' || o.id and journal_in_books(e.status))
   order by 1, 3
$x$);
  perform pg_temp.swap('year_end_checklist(integer)', $x$(select count(*) from _received_not_invoiced(p_fiscal_year))$x$, $x$(select count(distinct x.po) from _received_not_invoiced(p_fiscal_year) x)$x$);
  perform pg_temp.swap('year_end_checklist(integer)', $x$(select count(*) from _open_orders_at_year_end(p_fiscal_year))$x$, $x$(select count(distinct x.po) from _open_orders_at_year_end(p_fiscal_year) x)$x$);
  perform pg_temp.swap('roll_open_purchase_orders(integer,boolean)', $x$n int := 0;$x$, $x$n int := 0; last_ text;$x$);
  perform pg_temp.swap('roll_open_purchase_orders(integer,boolean)', $x$    n := n + 1;$x$, $x$    if o.po is distinct from last_ then n := n + 1; last_ := o.po; end if;$x$);
  perform pg_temp.swap('accrue_received_not_invoiced(integer,boolean)', $x$made int := 0;$x$, $x$made int := 0; last_ text;$x$);
  perform pg_temp.swap('accrue_received_not_invoiced(integer,boolean)', $x$    made := made + 1;$x$, $x$    if o.po is distinct from last_ then made := made + 1; last_ := o.po; end if;$x$);
end $do$;

-- ================================================================== open orders from another system, line by line
create function import_order_line(p_number text, p_vendor_key text, p_department text, p_line int, p_description text, p_qty numeric, p_unit text, p_unit_price numeric, p_account_key text, p_deliver_to text, p_received numeric, p_issued_on date, p_contract_key text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r jsonb; x jsonb; me uuid := current_person_id(); v uuid; k uuid; p purchase_orders; no_ text := trim(coalesce(p_number, '')); acct uuid; lid bigint; got numeric := coalesce(p_received, 0);
begin
  a := authorize('finance.migration.import', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if no_ = '' or coalesce(p_line, 0) < 1 then return jsonb_build_object('allowed', false, 'reason', 'A line has no order number or no line number. Give both, as they are in the old system.'); end if;
  r := _read_lines(jsonb_build_array(jsonb_build_object('description', p_description, 'qty', p_qty::text, 'unit', p_unit, 'unit_price', p_unit_price::text, 'account', p_account_key, 'deliver_to', p_deliver_to)));
  if r ? 'error' then return jsonb_build_object('allowed', false, 'reason', format('Order %s line %s. %s', no_, p_line, r ->> 'error')); end if;
  if (r ->> 'uncoded')::int > 0 then return jsonb_build_object('allowed', false, 'reason', format('Order %s line %s has no account. Fill in the account key.', no_, p_line)); end if;
  x := r -> 'lines' -> 0; acct := (x -> 'accounts' -> 0 ->> 'account')::uuid;
  if got < 0 or got > (x ->> 'qty')::numeric then return jsonb_build_object('allowed', false, 'reason', format('Order %s line %s has more received than its quantity, or less than zero. Fix the received column.', no_, p_line)); end if;
  v := (select id from records where kind = 'vendor' and key = p_vendor_key);
  if v is null then return jsonb_build_object('allowed', false, 'reason', format('There is no vendor %s. Load vendors first.', p_vendor_key)); end if;
  select o.* into p from carried_over c join purchase_orders o on o.id = c.ref where c.kind = 'purchase_order' and c.external_no = no_ for update of o;
  if p.id is null then
    if not exists (select 1 from org_units where id = p_department) then return jsonb_build_object('allowed', false, 'reason', format('There is no department %s. Use the department id from the org chart.', p_department)); end if;
    if nullif(trim(p_contract_key), '') is not null then
      k := (select id from records where kind = 'contract' and key = p_contract_key);
      if k is null then return jsonb_build_object('allowed', false, 'reason', format('There is no contract %s. Load contracts first, or leave the column empty.', p_contract_key)); end if;
    end if;
    insert into purchase_orders (department, account, vendor, contract, amount, status, issued_by, issued_at, lined)
      values (p_department, acct, v, k, (x ->> 'amount')::numeric, 'Issued', me, coalesce(p_issued_on, current_date)::timestamptz, true) returning * into p;
    insert into carried_over (kind, external_no, ref, imported_by) values ('purchase_order', no_, p.id, me);
  else
    if not p.lined then return jsonb_build_object('allowed', false, 'reason', format('Order %s was already brought over as one amount. Leave it out of this file.', no_)); end if;
    if exists (select 1 from _po_lines(p.id) l where l.line_no = p_line) then return jsonb_build_object('allowed', false, 'reason', format('Order %s line %s was already brought over. Leave it out of this file.', no_, p_line)); end if;
    if p.vendor <> v or p.department <> p_department then return jsonb_build_object('allowed', false, 'reason', format('Order %s already has another vendor or department on its first line. Every line of an order has the same.', no_)); end if;
    if p.status <> 'Issued' or exists (select 1 from invoices where po = p.id) or exists (select 1 from po_deliveries where po = p.id and note is distinct from 'Received in the old system') then
      return jsonb_build_object('allowed', false, 'reason', format('Order %s is already in use here, so no line can be added by file. Ask Purchasing for a change order.', no_)); end if;
    if exists (select 1 from _po_accounts(p.id) z where _account_fund(z.account) <> _account_fund(acct)) then return jsonb_build_object('allowed', false, 'reason', format('Order %s line %s is in another fund. One order is paid from one fund.', no_, p_line)); end if;
    update purchase_orders set amount = amount + (x ->> 'amount')::numeric where id = p.id returning * into p;
  end if;
  if (x ->> 'amount')::numeric <= 0 then return jsonb_build_object('allowed', false, 'reason', format('Order %s line %s has no value. Fix its quantity or price, or leave it out.', no_, p_line)); end if;
  insert into requisition_lines (po, line_no, description, location, qty, unit, unit_cost, amount, received_qty)
    values (p.id, p_line, x ->> 'description', (x ->> 'location')::uuid, (x ->> 'qty')::numeric, x ->> 'unit', (x ->> 'unit_cost')::numeric, (x ->> 'amount')::numeric, got) returning id into lid;
  insert into requisition_line_accounts (line, account, amount) values (lid, acct, (x ->> 'amount')::numeric);
  if got > 0 then
    insert into po_deliveries (po, lines, note, complete, received_by) values (p.id, jsonb_build_array(jsonb_build_object('line', lid, 'line_no', p_line, 'unit', x ->> 'unit', 'name', x ->> 'description', 'qty', got)), 'Received in the old system', false, me);
  end if;
  insert into ledger (account, fiscal_year, kind, amount, source) values (acct, fiscal_year(), 'encumbrance', (x ->> 'amount')::numeric, p.id);
  perform write_audit('finance.migration.import', 'Allowed', format('Order %s line %s carried over on %s, %s open', no_, p_line, p.id, x ->> 'amount'));
  return a || jsonb_build_object('id', p.id, 'line', p_line);
end $$;
do $do$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  when 'open_invoices' then$x$, $x$  when 'open_order_lines' then
    perform _ok(import_order_line(_cell(r,'number'), _cell(r,'vendor_key'), _cell(r,'department'), _cell(r,'line')::int, _cell(r,'description'), _cell(r,'quantity')::numeric, _cell(r,'unit'), _cell(r,'unit_price')::numeric,
      _cell(r,'account_key'), _cell(r,'deliver_to'), _cell(r,'received')::numeric, _cell(r,'issued_on')::date, _cell(r,'contract_key')));
    return 'Order ' || _cell(r,'number') || ' line ' || _cell(r,'line');
  when 'open_invoices' then$x$);
end $do$;
insert into app_stack_imports (stack, kind) values ('business_office', 'open_order_lines');
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('open_order_lines', 'Open orders, line by line', 'Orders still open in the system the district is leaving, one row for each line. Rows with the same order number make one order, and its amount is what its lines add up to. Give only what is still to be paid for. Each line is set aside in its own account this fiscal year, and one order''s accounts are all in one fund. An order is loaded here or on Open purchase orders, not both. Load vendors, the chart of accounts and contracts first.', 'Accounts Payable (Specialist and above)', '[{"name": "number", "required": true, "type": "text", "help": "The order number in the old system, the same on each of its lines.", "example": "P2026-01190"}, {"name": "line", "required": true, "type": "number", "help": "The line''s number on that order: 1, 2, 3.", "example": "1"}, {"name": "vendor_key", "required": true, "type": "vendor number", "help": "", "example": "V-1001"}, {"name": "department", "required": true, "type": "org unit id", "help": "The department that placed the order.", "example": "maintenance"}, {"name": "description", "required": true, "type": "text", "help": "What it is.", "example": "Air filter 20 x 25 x 2"}, {"name": "quantity", "required": true, "type": "number", "help": "How many are still to be paid for.", "example": "40"}, {"name": "unit", "required": false, "type": "text", "help": "Each, box, case. Blank means each.", "example": "each"}, {"name": "unit_price", "required": true, "type": "number", "help": "The price of one.", "example": "6.25"}, {"name": "account_key", "required": true, "type": "account key", "help": "", "example": "SUP"}, {"name": "deliver_to", "required": false, "type": "location key", "help": "The campus or building it goes to.", "example": "RBE"}, {"name": "received", "required": false, "type": "number", "help": "How many of them have already come in. Blank means none.", "example": "0"}, {"name": "issued_on", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2026-05-04"}, {"name": "contract_key", "required": false, "type": "contract number", "help": "", "example": ""}]'::jsonb, 104)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

-- ================================================================== reading one order or request with its lines
create function order_lines(p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); p purchase_orders; q requisitions; ls jsonb; ap boolean; buyer boolean;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.'); end if;
  select * into p from purchase_orders where id = p_id;
  if p.id is null then select * into q from requisitions where id = p_id; else select * into q from requisitions where id = p.requisition; end if;
  if (p.id is null and q.id is null)
     or not (case when p.id is not null then _po_visible(p) or reads_all() else finance_staff() or person_rank(me, q.department) >= 1 or q.requested_by = me or reads_all() end) then
    return jsonb_build_object('allowed', false, 'reason', format('No order or request %s that you can see.', p_id));
  end if;
  ap := person_rank(me, dept_for('accounts_payable')) >= 1;
  buyer := check_authority(me, 'procurement.po.change', 'purchasing', null) is null;
  select coalesce(jsonb_agg(jsonb_build_object('line', l.id, 'line_no', coalesce(l.line_no, l.n), 'name', coalesce(l.description, i.name), 'item', i.key, 'unit', coalesce(l.unit, 'each'), 'qty', l.qty, 'unit_price', l.unit_cost,
           'amount', coalesce(l.amount, round(l.qty * l.unit_cost, 2)), 'deliver_to', w.name, 'deliver_key', w.key, 'received', l.received_qty, 'returned', l.returned_qty, 'to_come', greatest(l.qty - l.received_qty, 0),
           'billed', coalesce((select sum(il.qty) from invoice_lines il join invoices v on v.id = il.invoice where il.line = l.id and _invoice_counts(v.status)), 0),
           'accounts', (select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'name', r.name, 'amount', a.amount) order by a.amount desc, r.key), '[]') from requisition_line_accounts a join records r on r.id = a.account where a.line = l.id)) order by l.id), '[]')
    into ls from (select z.*, row_number() over (order by z.id) n from requisition_lines z where (p.id is not null and z.po = p.id) or (q.id is not null and z.requisition = q.id)) l
      left join records i on i.id = l.item left join records w on w.id = l.location;
  return jsonb_strip_nulls(jsonb_build_object('allowed', true, 'id', p_id, 'kind', case when p.id is null then 'requisition' else 'order' end, 'lined', coalesce(p.lined, q.lined), 'title', q.title, 'request', q.id,
    'status', coalesce(p.status, q.status), 'vendor', (select name from records where id = coalesce(p.vendor, q.vendor)), 'vendor_key', (select key from records where id = coalesce(p.vendor, q.vendor)), 'amount', coalesce(p.amount, q.amount), 'lines', ls,
    'accounts', (select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'name', r.name, 'amount', z.amount, 'open', (select o.amount from _po_open(p.id) o where o.account = z.account)) order by z.amount desc, r.key), '[]')
                   from (select a.account, a.amount from _po_accounts(p.id) a union all select (e ->> 'account')::uuid, (e ->> 'amount')::numeric from jsonb_array_elements(case when p.id is null then _req_accounts(q.id) else '[]' end) e) z join records r on r.id = z.account),
    'deliveries', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'kind', d.kind, 'on', d.received_at, 'by', (select full_name from people where id = d.received_by), 'lines', d.lines, 'note', d.note, 'flag', d.flag, 'credit', d.credit) order by d.received_at desc, d.id desc), '[]') from po_deliveries d where d.po = p.id),
    'invoices', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'invoice_no', v.invoice_no, 'amount', coalesce(v.pay_amount, v.amount), 'status', v.status, 'note', v.note) order by v.created_at), '[]') from invoices v where v.po = p.id),
    'stop', case when p.id is not null then _receive_stop(p) end,
    'extra_ok', case when p.lined and coalesce(_setting('po_over_receipt') #>> '{}', 'refuse') = 'flag' then true end,
    'can', jsonb_build_object('receive', p.id is not null and _receive_stop(p) is null,
      'return', coalesce(p.lined, false) and p.status <> 'Cancelled' and exists (select 1 from _po_lines(p.id) z where z.received_qty > 0) and _receive_stop(jsonb_populate_record(p, '{"status": "Issued"}')) is null,
      'change', coalesce(p.lined, false) and p.status = 'Issued' and buyer,
      'close', coalesce(p.lined, false) and p.status = 'Received' and buyer and exists (select 1 from invoices v where v.po = p.id and v.status = 'Paid') and not exists (select 1 from invoices v where v.po = p.id and v.status not in ('Paid', 'On hold')),
      'bill', coalesce(p.lined, false) and p.status in ('Issued', 'Received') and ap)));
end $$;

-- The approver's card (the website's Waiting on you and the phone) says the same: the lines, each account's share, and the close orders.
create function _req_line_facts(p_req text) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_array('Line ' || l.line_no, format('%s, %s %s at $%s: %s', l.description, _qty(l.qty), l.unit, _unit_price(l.unit_cost), money_text(l.amount))) order by l.line_no), '[]')
    from (select * from requisition_lines where requisition = p_req and line_no is not null order by line_no limit 20) l
$$;
do $do$ begin
  perform pg_temp.swap('_finance_needs_review_0227(jsonb)', $x$jsonb_build_array('Account', coalesce(acct, 'None')),$x$, $x$jsonb_build_array('Account', case when q.lined
                                   then (select string_agg(format('%s %s', rc.key, money_text((z ->> 'amount')::numeric)), ', ') from jsonb_array_elements(_req_accounts(q.id)) z join records rc on rc.id = (z ->> 'account')::uuid) else coalesce(acct, 'None') end),$x$);
  perform pg_temp.swap('_finance_needs_review_0227(jsonb)', $x$coalesce((select full_name from people where people.id = q.requested_by), 'Unknown'))),$x$, $x$coalesce((select full_name from people where people.id = q.requested_by), 'Unknown'))) || case when q.lined then _req_line_facts(q.id) else '[]'::jsonb end,$x$);
  -- Read, not judged: it does not change what is recommended.
  perform pg_temp.swap('recommend_requisition(text)', $x$    if q.dept_approved_by is not null then
      reasons :=$x$, $x$    if (purchase_split_note(q.id) ->> 'show')::boolean then
      reasons := reasons || jsonb_build_object('ok', null, 'text', format('Other orders: %s They are %s.', purchase_split_note(q.id) ->> 'say',
        (select string_agg(format('%s for %s', o ->> 'id', money_text((o ->> 'amount')::numeric)), ', ') from (select o from jsonb_array_elements(purchase_split_note(q.id) -> 'orders') o limit 5) z)));
    end if;
    if q.dept_approved_by is not null then
      reasons :=$x$);
end $do$;

-- Choosing one account for a request with lines (the card on the website and the phone): each account is tried for the lines
-- that have none, beside what the other lines already use.
create function _coding_checks(q requisitions, p_account uuid, out status text, out note text) language plpgsql stable security definer set search_path = public as $$
declare had jsonb := _req_accounts(q.id); open_ numeric; c record;
begin
  if not q.lined then select * into c from requisition_checks(q.vendor, p_account, q.amount); status := c.status; note := c.note; return; end if;
  open_ := (select coalesce(sum(l.amount), 0) from requisition_lines l where l.requisition = q.id and not exists (select 1 from requisition_line_accounts z where z.line = l.id));
  if open_ = 0 then had := '[]'; open_ := q.amount; end if;
  if exists (select 1 from jsonb_array_elements(had) h where _account_fund((h ->> 'account')::uuid) <> _account_fund(p_account)) then
    status := 'Stopped: another fund'; note := 'The other lines are in another fund, and one order is paid from one fund.'; return;
  end if;
  select * into c from _purchase_checks(q.vendor, q.amount, (select jsonb_agg(x) from (select jsonb_build_object('account', z.account, 'amount', sum(z.amount)) x
    from (select (h ->> 'account')::uuid account, (h ->> 'amount')::numeric amount from jsonb_array_elements(had) h union all select p_account, open_) z group by z.account) y));
  status := c.status; note := c.note;
end $$;
do $do$ begin
  perform pg_temp.swap('requisition_coding_card(text)', $x$cross join lateral requisition_checks(q.vendor, a.id, q.amount) c$x$, $x$cross join lateral _coding_checks(q, a.id) c$x$);
  perform pg_temp.swap('requisition_coding_card(text)', $x$jsonb_build_array('For', coalesce(q.buy_organization, q.department, 'Not given'))),$x$, $x$jsonb_build_array('For', coalesce(q.buy_organization, q.department, 'Not given'))) || case when q.lined then _req_line_facts(q.id) else '[]'::jsonb end,$x$);
end $do$;

-- Technology's screens show the count and price of a restock's one item. For a request with lines, one line is not the whole.
do $do$ begin
  perform pg_temp.swap('technology_app_purchasing()', $x$where x.requisition = q.id order by x.id limit 1) l on true$x$, $x$where x.requisition = q.id and not q.lined order by x.id limit 1) l on true$x$);
  perform pg_temp.swap('technology_requisitions_review(jsonb)', $x$from requisition_lines x where x.requisition = q.id order by x.id limit 1;$x$, $x$from requisition_lines x where x.requisition = q.id and not q.lined order by x.id limit 1;$x$);
  perform pg_temp.swap('technology_requisitions_review(jsonb)', $x$case when l.qty is null then 'Not given'$x$, $x$case when q.lined then (select _n_words(count(*), 'line', 'lines') from requisition_lines z where z.requisition = q.id) when l.qty is null then 'Not given'$x$);
end $do$;

create function app_order_lines(p_id text) returns jsonb language sql stable security definer set search_path = public as $$
  select (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('title', concat(x ->> 'line_no', '. ', x ->> 'name'),
            'detail', concat_ws(' · ', format('%s %s at $%s', _qty((x ->> 'qty')::numeric), x ->> 'unit', _unit_price((x ->> 'unit_price')::numeric)), x ->> 'deliver_to',
              case when o.j ->> 'kind' = 'order' then format('%s received, %s to come', _qty((x ->> 'received')::numeric), _qty((x ->> 'to_come')::numeric)) end,
              (select string_agg(a ->> 'key', ', ') from jsonb_array_elements(x -> 'accounts') a)),
            'value', business_app_money((x ->> 'amount')::numeric))) order by (x ->> 'line_no')::int) from jsonb_array_elements(o.j -> 'lines') x)
    from (select order_lines(p_id) j) o
$$;
-- The same lines on the phone's Purchase orders and Requisitions screens (0297), to read. Receiving is done there too.
do $do$ begin
  perform pg_temp.swap('business_app_screen(text)', $x$jsonb_build_array('Contract', (select key from records where id = q.contract))))) r$x$, $x$jsonb_build_array('Contract', (select key from records where id = q.contract))),
          'lines', case when q.lined then app_order_lines(q.id) end)) r$x$);
  perform pg_temp.swap('business_app_screen(text)', $x$          'lines', (select jsonb_agg(l.j order by l.w) from ($x$, $x$          'receive', case when o.status = 'Issued' or o.lined then o.id end,
          'lines', coalesce(case when o.lined then app_order_lines(o.id) end, '[]') || (select coalesce(jsonb_agg(l.j order by l.w), '[]') from ($x$);
  perform pg_temp.swap('business_app_screen(text)', $x$'Next step: %s receives it on the K12 Stack website, with a photo of the packing slip.'$x$, $x$'Next step: %s receives it, here or on the K12 Stack website.'$x$);
  perform pg_temp.swap('business_app_screen(text)', $x$'Receiving an order, changing its amount and releasing against a blanket order happen on the K12 Stack website.'$x$, $x$'Receive an order here or on the K12 Stack website. Changing it and releasing against a blanket order happen on the website.'$x$);
  perform pg_temp.swap('business_app_screen(text)', $x$'Done: %s is issued. The department that asked receives it on the K12 Stack website.'$x$, $x$'Done: %s is issued. The department that asked receives it, on the phone or on the K12 Stack website.'$x$);
end $do$;

revoke all on function _po_lines(text), _split_amount(numeric, jsonb), _line_accounts(bigint), _req_accounts(text), _po_accounts(text), _po_open(text), _invoice_parts(text), _invoice_parts_json(text), _invoice_counts(text), _po_received(text, date),
  _purchase_checks(uuid, numeric, jsonb), _req_checks(requisitions), _account_fund(uuid), _read_lines(jsonb, uuid), _save_lines(text, jsonb), _lead_account(text), _code_lines(text, uuid), _close_if_done(text, boolean), _receive_if_done(text, text),
  finance_on_goods_returned(bigint), _order_price(text), _unit_price(numeric), _req_line_facts(text), _coding_checks(requisitions, uuid), _match_lines(text), _liquidate_lined(text), _post_parts_from_rules(text, bigint, text, text, jsonb, date),
  import_order_line(text, text, text, int, text, numeric, text, numeric, text, text, numeric, date, text) from public, anon, authenticated;
revoke all on function app_order_lines(text) from public, anon; grant execute on function app_order_lines(text) to authenticated;
revoke all on function submit_requisition_lines(text, text, text, jsonb, text, text, text), resubmit_requisition_lines(text, text, jsonb), code_requisition_lines(text, jsonb), purchase_split_note(text), change_po_lines(text, jsonb, text, date),
  close_po_rest(text, text), record_return(text, jsonb, text), enter_invoice_lines(text, text, date, numeric, text, jsonb), order_lines(text) from public, anon;
grant execute on function submit_requisition_lines(text, text, text, jsonb, text, text, text), resubmit_requisition_lines(text, text, jsonb), code_requisition_lines(text, jsonb), purchase_split_note(text), change_po_lines(text, jsonb, text, date),
  close_po_rest(text, text), record_return(text, jsonb, text), enter_invoice_lines(text, text, date, numeric, text, jsonb), order_lines(text) to authenticated;
select _hand_functions_to_app();
