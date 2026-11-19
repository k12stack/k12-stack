-- K12 Stack build step 3a: Procurement, Finance and Facilities stacks
-- Ported from the prototype's ERP (requisitions, contract tracker, AP queue, payment runs)
-- and service desk (work orders, assets).
--
-- Pattern: shared things (vendors, contracts, items, accounts, assets, locations) live once in
-- Core `records`. A stack adds a detail table keyed by the record id; it never copies the record.
-- Every official action calls authorize(). Stacks talk through events, never direct calls.

-- ===========================================================================
-- 0. Core addition: event handlers
-- ===========================================================================
-- A subscription can name a server function that handles the event right away, in the same
-- transaction. If the handler fails, the event still stands and the inbox row is marked Failed.
alter table subscriptions add column handler text;

create or replace function event_fanout() returns trigger language plpgsql security definer set search_path = public as $$
declare s record;
begin
  for s in select stack, handler from subscriptions where new.name like replace(pattern, '*', '%') order by stack loop
    insert into event_inbox (event_id, stack) values (new.id, s.stack) on conflict do nothing;
    if s.handler is not null then
      begin
        execute format('select %s($1)', s.handler::regproc) using new.id;
        update event_inbox set status = 'Handled', handled_at = now(), note = s.handler
          where event_id = new.id and stack = s.stack;
      exception when others then
        update event_inbox set status = 'Failed', handled_at = now(), note = left(s.handler || ': ' || sqlerrm, 500)
          where event_id = new.id and stack = s.stack;
      end;
    end if;
  end loop;
  perform pg_notify('k12_events', json_build_object('id', new.id, 'name', new.name)::text);
  return new;
end $$;

-- Find a shared record by kind and key, or stop with a plain message
create or replace function record_id(p_kind text, p_key text) returns uuid
language plpgsql stable security definer set search_path = public as $$
declare v uuid;
begin
  if p_key is null then return null; end if;
  select id into v from records where kind = p_kind and key = p_key;
  if v is null then raise exception 'No % with number %', replace(p_kind, '_', ' '), p_key; end if;
  return v;
end $$;

-- Which org unit does each kind of work. Districts change these to match their org chart.
insert into settings (key, value, basis) values
  ('departments', '{"purchasing":"purchasing","accounts_payable":"accounts_payable","facilities":"maintenance"}',
   'Which departments do purchasing, accounts payable and facilities work. Set by the System Architect.'),
  ('fiscal_year_start_month', '7', 'Fiscal year starts July 1 (district budget calendar).'),
  ('ap_match_tolerance', '{"dollars":50,"percent":2}', 'Invoice may differ from the PO by no more than $50 and 2%. Set by the CFO.'),
  ('ap_second_approval', '25000', 'Invoices at or above this amount need a second approval. Set by the CFO.'),
  ('ap_nonpo_categories', '["Utilities","Legal services","Refunds","Employee reimbursements","Dues and memberships","Postage"]',
   'Payments allowed without a purchase order. CH(LOCAL).');

create or replace function dept_for(p_work text) returns text
language sql stable security definer set search_path = public as $$
  select value ->> p_work from settings where key = 'departments'
$$;

create or replace function setting_num(p_key text, p_path text default null) returns numeric
language sql stable security definer set search_path = public as $$
  select (case when p_path is null then value #>> '{}' else value ->> p_path end)::numeric from settings where key = p_key
$$;

create or replace function fiscal_year(p_date date default current_date) returns int
language sql stable security definer set search_path = public as $$
  select extract(year from p_date)::int + case when extract(month from p_date) >= setting_num('fiscal_year_start_month') then 1 else 0 end
$$;

-- Small helper: a refusal result, logged
create or replace function refuse(p_action text, p_reason text, p_detail text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform write_audit(p_action, 'Denied', concat_ws('; ', p_reason, p_detail));
  return jsonb_build_object('allowed', false, 'reason', p_reason);
end $$;

-- ===========================================================================
-- 1. Procurement: vendors, contracts, requisitions, purchase orders, receiving, inventory
-- ===========================================================================
create table vendor_profiles (
  vendor uuid primary key references records(id) on delete cascade,
  w9_on_file boolean not null default false,
  ciq_on_file boolean not null default false,       -- conflict of interest questionnaire (Local Gov't Code 176)
  basis text not null default 'None on file',       -- how the district buys from them
  exempt boolean not null default false              -- e.g. utilities: exempt from competitive procurement
);

create table contract_terms (
  contract uuid primary key references records(id) on delete cascade,
  vendor uuid not null references records(id),
  what text not null,
  method text not null,                              -- 'Cooperative contract', 'Invitation for bids', ...
  nte numeric(14,2) not null check (nte > 0),         -- board-approved not-to-exceed
  spent_before numeric(14,2) not null default 0,     -- spending imported from the old system
  starts date not null,
  ends date not null,
  board_action text not null,                        -- e.g. 'MIN-2022-01-13 item 9'
  check (ends >= starts)
);

create sequence req_seq start 1000;
create sequence po_seq start 2300;

create table requisitions (
  id text primary key default 'REQ-' || nextval('req_seq'),
  title text not null,
  department text not null references org_units(id),
  account uuid not null references records(id),
  vendor uuid not null references records(id),
  amount numeric(14,2) not null check (amount > 0),
  status text not null check (status in ('Pending approval','PO issued','Returned',
          'Stopped: over budget','Stopped: contract expired','Stopped: over contract limit','Held: procurement needed')),
  contract uuid references records(id),
  note text,
  requested_by uuid references people(id),
  approved_by uuid references people(id),
  trace bigint references events(id),
  created_at timestamptz not null default now()
);

create table purchase_orders (
  id text primary key default 'PO-' || nextval('po_seq'),
  requisition text unique references requisitions(id),
  department text not null references org_units(id),
  account uuid not null references records(id),
  vendor uuid not null references records(id),
  contract uuid references records(id),
  amount numeric(14,2) not null check (amount > 0),
  status text not null default 'Issued' check (status in ('Issued','Received','Closed','Cancelled')),
  issued_by uuid references people(id),
  issued_at timestamptz not null default now(),
  received_by uuid references people(id),
  received_at timestamptz,
  trace bigint references events(id)
);

create table inventory (
  item uuid not null references records(id),
  location uuid not null references records(id),
  on_hand numeric(12,2) not null default 0,
  reorder_point numeric(12,2) not null default 0,
  reorder_qty numeric(12,2) not null default 0,
  unit_cost numeric(12,2) not null default 0,
  primary key (item, location)
);

-- Contract money left: board NTE less imported spend less POs issued under it
create or replace function contract_left(p_contract uuid) returns numeric
language sql stable security definer set search_path = public as $$
  select t.nte - t.spent_before - coalesce((select sum(amount) from purchase_orders p
                                            where p.contract = t.contract and p.status <> 'Cancelled'), 0)
  from contract_terms t where t.contract = p_contract
$$;

-- Spending with a vendor over the last 12 months (TEC 44.031 aggregate)
create or replace function vendor_12mo(p_vendor uuid) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce(sum(amount), 0) from purchase_orders
  where vendor = p_vendor and status <> 'Cancelled' and issued_at > now() - interval '12 months'
$$;

-- ===========================================================================
-- 2. Finance: budget, ledger, AP queue, payment runs
-- ===========================================================================
create table budget_lines (
  account uuid not null references records(id),
  fiscal_year int not null,
  amount numeric(14,2) not null check (amount >= 0),
  is_grant boolean not null default false,   -- grant accounts warn and route to Federal Programs instead of stopping
  primary key (account, fiscal_year)
);

create table ledger (
  id bigserial primary key,
  account uuid not null references records(id),
  fiscal_year int not null,
  kind text not null check (kind in ('encumbrance','liquidation','expense')),
  amount numeric(14,2) not null,
  source text not null,                       -- PO or invoice id
  trace bigint references events(id),
  created_at timestamptz not null default now()
);
create index on ledger (account, fiscal_year);

create or replace function budget_available(p_account uuid, p_fy int default null) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce((select amount from budget_lines where account = p_account and fiscal_year = coalesce(p_fy, fiscal_year())), 0)
       - coalesce((select sum(case kind when 'expense' then amount when 'encumbrance' then amount when 'liquidation' then -amount end)
                   from ledger where account = p_account and fiscal_year = coalesce(p_fy, fiscal_year())), 0)
$$;

create sequence ap_seq start 7100;
create sequence run_seq start 1120;

create table invoices (
  id text primary key default 'AP-' || nextval('ap_seq'),
  vendor uuid not null references records(id),
  invoice_no text not null,
  invoice_date date not null,
  received date not null default current_date,
  amount numeric(14,2) not null check (amount > 0),     -- total billed, tax included
  tax numeric(14,2) not null default 0,
  po text references purchase_orders(id),
  category text,                                        -- non-PO category from ap_nonpo_categories
  account uuid references records(id),                  -- non-PO coding
  status text not null check (status in ('Needs coding','Waiting on receiving','Match exception','Possible duplicate',
          'Ready for approval','Needs second approval','Ready to pay','In payment run','Paid','On hold')),
  pay_amount numeric(14,2),                             -- what will be paid (e.g. at PO price)
  note text,
  entered_by uuid references people(id),
  approved_by uuid references people(id),
  second_approved_by uuid references people(id),
  run text,
  trace bigint references events(id),
  created_at timestamptz not null default now()
);

create table payment_runs (
  id text primary key default 'RUN-' || nextval('run_seq'),
  run_date date not null,
  status text not null default 'Draft' check (status in ('Draft','Released')),
  total numeric(14,2) not null default 0,
  created_by uuid references people(id),
  released_by uuid references people(id),
  released_at timestamptz
);
alter table invoices add constraint invoices_run_fk foreign key (run) references payment_runs(id);

-- ===========================================================================
-- 3. Facilities: work orders, parts used, assets
-- ===========================================================================
create sequence wo_seq start 1040;

create table work_orders (
  id text primary key default 'WO-' || nextval('wo_seq'),
  title text not null,
  detail text,
  location uuid references records(id),
  asset uuid references records(id),
  priority text not null default 'Medium' check (priority in ('Low','Medium','High','Emergency')),
  status text not null default 'Open' check (status in ('Open','Dispatched','In progress','On hold','Completed')),
  assigned_to uuid references people(id),
  requested_by text,
  channel text,                                        -- 'Sensor', 'Web form', 'Email', ...
  created_by uuid references people(id),
  created_at timestamptz not null default now(),
  completed_at timestamptz,
  note text
);

create table work_order_parts (
  id bigserial primary key,
  work_order text not null references work_orders(id) on delete cascade,
  item uuid not null references records(id),
  location uuid not null references records(id),
  qty numeric(12,2) not null check (qty > 0),
  unit_cost numeric(12,2) not null default 0,
  issued_by uuid references people(id),
  issued_at timestamptz not null default now(),
  trace bigint references events(id)
);

create table asset_details (
  asset uuid primary key references records(id) on delete cascade,
  location uuid references records(id),
  cost numeric(14,2),
  acquired date,
  life_years int,
  source text                                          -- 'Imported' or the PO that bought it
);

-- ===========================================================================
-- 4. Read access: district staff (levels 1-5). Trustees and the System Architect see none of it.
-- ===========================================================================
do $$ declare t text; begin
  foreach t in array array['vendor_profiles','contract_terms','requisitions','purchase_orders','inventory',
                           'budget_lines','ledger','invoices','payment_runs','work_orders','work_order_parts','asset_details'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (current_level() between 1 and 5)', t || '_staff', t);
  end loop;
end $$;

-- ===========================================================================
-- 5. Procurement functions
-- ===========================================================================
create or replace function save_vendor(p_key text, p_name text, p_w9 boolean default false, p_ciq boolean default false,
                                       p_basis text default 'None on file', p_exempt boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb; v uuid;
begin
  r := save_record('vendor', p_key, p_name, '{}', 'procurement');
  if not (r ->> 'allowed')::boolean then return r; end if;
  v := (r ->> 'id')::uuid;
  insert into vendor_profiles (vendor, w9_on_file, ciq_on_file, basis, exempt) values (v, p_w9, p_ciq, p_basis, p_exempt)
    on conflict (vendor) do update set w9_on_file = excluded.w9_on_file, ciq_on_file = excluded.ciq_on_file,
      basis = excluded.basis, exempt = excluded.exempt;
  return r;
end $$;

create or replace function save_contract(p_key text, p_vendor_key text, p_what text, p_method text, p_nte numeric,
                                         p_starts date, p_ends date, p_board_action text, p_spent_before numeric default 0)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r jsonb; c uuid; v uuid := record_id('vendor', p_vendor_key);
begin
  a := authorize('procurement.contract.save', dept_for('purchasing'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_board_action), '') = '' then
    return refuse('procurement.contract.save', 'A contract''s not-to-exceed amount needs the board action that approved it.', p_key);
  end if;
  r := save_record('contract', p_key, p_what, jsonb_build_object('vendor', p_vendor_key), 'procurement');
  if not (r ->> 'allowed')::boolean then return r; end if;
  c := (r ->> 'id')::uuid;
  insert into contract_terms (contract, vendor, what, method, nte, spent_before, starts, ends, board_action)
    values (c, v, p_what, p_method, p_nte, coalesce(p_spent_before, 0), p_starts, p_ends, p_board_action)
    on conflict (contract) do update set vendor = excluded.vendor, what = excluded.what, method = excluded.method,
      nte = excluded.nte, spent_before = excluded.spent_before, starts = excluded.starts, ends = excluded.ends,
      board_action = excluded.board_action;
  return r;
end $$;

-- The checks a requisition must pass, in the prototype's order: contract, competitive procurement, budget.
create or replace function requisition_checks(p_vendor uuid, p_account uuid, p_amount numeric,
  out status text, out note text, out contract uuid)
language plpgsql stable security definer set search_path = public as $$
declare k contract_terms; left_amt numeric; avail numeric; grant_acct boolean; exempt boolean; thr numeric := board_threshold();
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
    if not coalesce(exempt, false) and vendor_12mo(p_vendor) + p_amount >= thr then
      status := 'Held: procurement needed';
      note := format('No contract on file, and spending with this vendor would reach $%s in 12 months, at or over the $%s threshold (TEC 44.031). Purchasing must run a competitive procurement first.',
                     to_char(vendor_12mo(p_vendor) + p_amount, 'FM999,999,990.00'), to_char(thr, 'FM999,999,990'));
      return;
    end if;
  end if;

  avail := budget_available(p_account);
  select b.is_grant into grant_acct from budget_lines b where b.account = p_account and b.fiscal_year = fiscal_year();
  if p_amount > avail then
    if coalesce(grant_acct, false) then
      note := concat_ws(' ', note, format('Over the grant budget by $%s. Routed to Federal Programs for review.', to_char(p_amount - avail, 'FM999,999,990.00')));
    else
      status := 'Stopped: over budget';
      note := format('$%s available in this account. Request a budget transfer.', to_char(avail, 'FM999,999,990.00'));
      return;
    end if;
  end if;
  status := 'Pending approval';
end $$;

create or replace function submit_requisition(p_title text, p_department text, p_account_key text, p_vendor_key text, p_amount numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); acct uuid := record_id('account_code', p_account_key);
        ven uuid := record_id('vendor', p_vendor_key); c record; rid text; ev bigint;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 or person_rank(me) < 1 then
    return refuse('procurement.requisition.submit', 'You need a department role to request a purchase.', p_title);
  end if;
  select * into c from requisition_checks(ven, acct, p_amount);
  insert into requisitions (title, department, account, vendor, amount, status, contract, note, requested_by)
    values (p_title, p_department, acct, ven, p_amount, c.status, c.contract, c.note, me) returning id into rid;
  ev := _publish('procurement.requisition.submitted', jsonb_build_object('requisition', rid, 'status', c.status, 'amount', p_amount), null);
  update requisitions set trace = ev where id = rid;
  perform write_audit('procurement.requisition.submit', case when c.status = 'Pending approval' then 'Allowed' else 'Denied' end,
                      concat_ws('; ', rid, c.status, c.note));
  return jsonb_build_object('allowed', c.status = 'Pending approval', 'id', rid, 'status', c.status, 'note', c.note);
end $$;

-- Approving a requisition issues the PO, which reserves the budget (Finance encumbers on the event).
create or replace function approve_requisition(p_req text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare q requisitions; a jsonb; c record; po_id text; ev bigint;
begin
  select * into q from requisitions where id = p_req for update;
  if not found then raise exception 'No requisition %', p_req; end if;
  if q.status <> 'Pending approval' then
    return jsonb_build_object('allowed', false, 'reason', p_req || ' is ' || q.status || '.');
  end if;
  a := authorize('procurement.po.approve', q.department, q.amount, array[q.requested_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  -- Re-check: budget or contract room may have changed since it was submitted
  select * into c from requisition_checks(q.vendor, q.account, q.amount);
  if c.status <> 'Pending approval' then
    update requisitions set status = c.status, note = c.note where id = q.id;
    return refuse('procurement.po.approve', c.note, p_req);
  end if;
  insert into purchase_orders (requisition, department, account, vendor, contract, amount, issued_by)
    values (q.id, q.department, q.account, q.vendor, c.contract, q.amount, current_person_id()) returning id into po_id;
  update requisitions set status = 'PO issued', approved_by = current_person_id(), contract = c.contract, note = c.note where id = q.id;
  ev := _publish('procurement.po.released', jsonb_build_object('po', po_id, 'requisition', q.id, 'amount', q.amount), q.trace);
  update purchase_orders set trace = ev where id = po_id;
  return jsonb_build_object('allowed', true, 'po', po_id, 'event', ev);
end $$;

-- Receiving: anyone with a role in the requesting department, except the person who approved the PO.
create or replace function receive_po(p_po text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare p purchase_orders; me uuid := current_person_id(); ev bigint;
begin
  select * into p from purchase_orders where id = p_po for update;
  if not found then raise exception 'No purchase order %', p_po; end if;
  if p.status <> 'Issued' then return jsonb_build_object('allowed', false, 'reason', p_po || ' is ' || lower(p.status) || '.'); end if;
  if me is null or person_rank(me, p.department) < 1 then
    return refuse('procurement.goods.receive', 'Only staff in the requesting department can receive this order.', p_po);
  end if;
  if me = p.issued_by then
    return refuse('procurement.goods.receive', 'The person who approved the order can''t also receive it.', p_po);
  end if;
  update purchase_orders set status = 'Received', received_by = me, received_at = now() where id = p.id;
  ev := _publish('procurement.goods.received', jsonb_build_object('po', p.id, 'note', p_note), p.trace);
  perform write_audit('procurement.goods.receive', 'Allowed', p_po);
  return jsonb_build_object('allowed', true, 'event', ev);
end $$;

create or replace function set_inventory(p_item_key text, p_location_key text, p_on_hand numeric,
                                         p_reorder_point numeric default 0, p_reorder_qty numeric default 0, p_unit_cost numeric default 0)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('procurement.inventory.adjust', dept_for('purchasing'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  insert into inventory (item, location, on_hand, reorder_point, reorder_qty, unit_cost)
    values (record_id('item', p_item_key), record_id('location', p_location_key), p_on_hand, p_reorder_point, p_reorder_qty, p_unit_cost)
    on conflict (item, location) do update set on_hand = excluded.on_hand, reorder_point = excluded.reorder_point,
      reorder_qty = excluded.reorder_qty, unit_cost = excluded.unit_cost;
  return a;
end $$;

-- Event handler: a part was issued on a work order. Take it out of stock; announce low stock.
create or replace function procurement_on_part_issued(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; i inventory;
begin
  select * into e from events where id = p_event;
  update inventory set on_hand = on_hand - (e.payload ->> 'qty')::numeric
    where item = (e.payload ->> 'item')::uuid and location = (e.payload ->> 'location')::uuid
    returning * into i;
  if not found then raise exception 'Item is not stocked at that location'; end if;
  if i.on_hand <= i.reorder_point then
    perform _publish('procurement.stock.low',
      jsonb_build_object('item', i.item, 'location', i.location, 'on_hand', i.on_hand,
                         'reorder_point', i.reorder_point, 'reorder_qty', i.reorder_qty), p_event);
  end if;
end $$;

-- ===========================================================================
-- 6. Finance functions
-- ===========================================================================
create or replace function set_budget(p_account_key text, p_amount numeric, p_is_grant boolean default false, p_fy int default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('finance.budget.set', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  insert into budget_lines (account, fiscal_year, amount, is_grant)
    values (record_id('account_code', p_account_key), coalesce(p_fy, fiscal_year()), p_amount, p_is_grant)
    on conflict (account, fiscal_year) do update set amount = excluded.amount, is_grant = excluded.is_grant;
  return a;
end $$;

-- Event handler: a PO was released. Reserve the budget.
create or replace function finance_on_po_released(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; p purchase_orders;
begin
  select * into e from events where id = p_event;
  select * into p from purchase_orders where id = e.payload ->> 'po';
  insert into ledger (account, fiscal_year, kind, amount, source, trace)
    values (p.account, fiscal_year(p.issued_at::date), 'encumbrance', p.amount, p.id, p_event);
end $$;

-- Normalized invoice number for duplicate checks: digits only
create or replace function invoice_digits(p text) returns text language sql immutable as $$
  select regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g')
$$;

-- Three-way match: PO, receipt and invoice. Sets status and note; returns the status.
create or replace function match_invoice(p_invoice text) returns text
language plpgsql security definer set search_path = public as $$
declare i invoices; p purchase_orders; net numeric; diff numeric; tol_d numeric := setting_num('ap_match_tolerance','dollars');
        tol_p numeric := setting_num('ap_match_tolerance','percent'); st text; nt text;
begin
  select * into i from invoices where id = p_invoice for update;
  if i.status not in ('Waiting on receiving','Match exception','Needs coding') then return i.status; end if;
  if i.po is null then
    if i.category is null or i.account is null then st := 'Needs coding'; nt := 'Non-PO invoice: choose the category and account.';
    else st := 'Ready for approval'; nt := 'Non-PO: ' || i.category || ' (CH(LOCAL)).'; end if;
  else
    select * into p from purchase_orders where id = i.po;
    net := i.amount - i.tax;
    diff := net - p.amount;
    if p.status = 'Issued' then
      st := 'Waiting on receiving'; nt := 'The order has not been received yet.';
    elsif i.tax > 0 then
      st := 'Match exception'; nt := format('Sales tax of $%s was charged. The district is exempt (Tax Code 151.309). Pay at PO price or ask the vendor for a corrected invoice.', to_char(i.tax, 'FM999,990.00'));
    elsif abs(diff) > tol_d or abs(diff) > p.amount * tol_p / 100 then
      st := 'Match exception'; nt := format('Invoice is $%s %s the PO ($%s). Tolerance is $%s and %s%%.',
              to_char(abs(diff), 'FM999,990.00'), case when diff > 0 then 'over' else 'under' end,
              to_char(p.amount, 'FM999,999,990.00'), tol_d, tol_p);
    else
      st := 'Ready for approval'; nt := 'Three-way match passed: PO, receipt and invoice agree.';
    end if;
  end if;
  update invoices set status = st, note = nt, pay_amount = case when st = 'Ready for approval' then coalesce(pay_amount, amount) else pay_amount end
    where id = i.id;
  if st = 'Ready for approval' then
    perform _publish('finance.invoice.matched', jsonb_build_object('invoice', i.id, 'po', i.po), i.trace);
  end if;
  return st;
end $$;

-- Event handler: goods were received. Re-run the match for invoices waiting on that PO.
create or replace function finance_on_goods_received(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; inv text;
begin
  select * into e from events where id = p_event;
  for inv in select id from invoices where po = e.payload ->> 'po' and status = 'Waiting on receiving' loop
    perform match_invoice(inv);
  end loop;
end $$;

create or replace function enter_invoice(p_vendor_key text, p_invoice_no text, p_invoice_date date, p_amount numeric,
                                         p_tax numeric default 0, p_po text default null,
                                         p_category text default null, p_account_key text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); ven uuid := record_id('vendor', p_vendor_key); dup invoices; iid text; st text; ev bigint;
begin
  if me is null or person_rank(me, dept_for('accounts_payable')) < 1 then
    return refuse('finance.invoice.enter', 'Only Accounts Payable staff can enter invoices.', p_invoice_no);
  end if;
  if p_po is not null and not exists (select 1 from purchase_orders where id = p_po and vendor = ven) then
    return refuse('finance.invoice.enter', 'That PO is not with this vendor.', p_po);
  end if;
  if p_po is null and p_category is not null
     and not exists (select 1 from settings, jsonb_array_elements_text(value) c where key = 'ap_nonpo_categories' and c = p_category) then
    return refuse('finance.invoice.enter', p_category || ' needs a purchase order (CH(LOCAL)).', p_invoice_no);
  end if;
  ev := _publish('finance.invoice.received', jsonb_build_object('vendor', p_vendor_key, 'invoice_no', p_invoice_no, 'amount', p_amount),
                 (select trace from purchase_orders where id = p_po));
  insert into invoices (vendor, invoice_no, invoice_date, amount, tax, po, category, account, status, entered_by, trace)
    values (ven, p_invoice_no, p_invoice_date, p_amount, coalesce(p_tax, 0), p_po, p_category,
            case when p_account_key is null then (select account from purchase_orders where id = p_po) else record_id('account_code', p_account_key) end,
            'Needs coding', me, ev)
    returning id into iid;
  -- Duplicate check: same vendor and amount, or an invoice number that differs only by letters, dashes or spaces
  select * into dup from invoices
    where vendor = ven and id <> iid and status <> 'On hold'
      and (amount = p_amount or (invoice_digits(invoice_no) <> '' and invoice_digits(invoice_no) = invoice_digits(p_invoice_no)))
    limit 1;
  if found then
    update invoices set status = 'Possible duplicate',
      note = format('Possible duplicate of %s (invoice %s, $%s).', dup.id, dup.invoice_no, to_char(dup.amount, 'FM999,999,990.00'))
      where id = iid;
    st := 'Possible duplicate';
  else
    st := match_invoice(iid);
  end if;
  perform write_audit('finance.invoice.enter', 'Allowed', iid || '; ' || st);
  return jsonb_build_object('allowed', true, 'id', iid, 'status', st, 'note', (select note from invoices where id = iid));
end $$;

-- Clear an exception: pay at the PO price, accept the variance, or release a suspected duplicate.
create or replace function resolve_invoice(p_invoice text, p_how text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare i invoices; a jsonb; p purchase_orders;
begin
  select * into i from invoices where id = p_invoice for update;
  if not found then raise exception 'No invoice %', p_invoice; end if;
  if p_how not in ('pay_po_price','accept_variance','not_duplicate','hold') then
    raise exception 'Choose pay_po_price, accept_variance, not_duplicate or hold';
  end if;
  a := authorize('finance.match.resolve', dept_for('accounts_payable'), null, array[i.entered_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_how = 'hold' then
    update invoices set status = 'On hold', note = coalesce(p_note, 'On hold') where id = i.id;
  elsif p_how = 'not_duplicate' and i.status = 'Possible duplicate' then
    update invoices set status = 'Needs coding', note = null where id = i.id;
    perform match_invoice(i.id);
  elsif i.status = 'Match exception' then
    select * into p from purchase_orders where id = i.po;
    update invoices set status = 'Ready for approval',
      pay_amount = case when p_how = 'pay_po_price' then p.amount else i.amount end,
      note = case when p_how = 'pay_po_price' then 'Paying at PO price.' else 'Variance accepted.' end || coalesce(' ' || p_note, '')
      where id = i.id;
    perform _publish('finance.invoice.matched', jsonb_build_object('invoice', i.id, 'po', i.po, 'resolved', p_how), i.trace);
  else
    return jsonb_build_object('allowed', false, 'reason', p_invoice || ' is ' || i.status || '.');
  end if;
  return a;
end $$;

-- Code a non-PO invoice: category (from ap_nonpo_categories) and account
create or replace function code_invoice(p_invoice text, p_category text, p_account_key text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare i invoices; me uuid := current_person_id();
begin
  select * into i from invoices where id = p_invoice for update;
  if not found then raise exception 'No invoice %', p_invoice; end if;
  if me is null or person_rank(me, dept_for('accounts_payable')) < 1 then
    return refuse('finance.invoice.code', 'Only Accounts Payable staff can code invoices.', p_invoice);
  end if;
  if i.po is not null or i.status <> 'Needs coding' then
    return jsonb_build_object('allowed', false, 'reason', p_invoice || ' doesn''t need coding.');
  end if;
  if not exists (select 1 from settings, jsonb_array_elements_text(value) c where key = 'ap_nonpo_categories' and c = p_category) then
    return refuse('finance.invoice.code', p_category || ' needs a purchase order (CH(LOCAL)).', p_invoice);
  end if;
  update invoices set category = p_category, account = record_id('account_code', p_account_key) where id = i.id;
  perform write_audit('finance.invoice.code', 'Allowed', p_invoice);
  return jsonb_build_object('allowed', true, 'status', match_invoice(i.id));
end $$;

-- Approve an invoice for payment. At or above the second-approval amount, a second, different approver is needed.
create or replace function approve_invoice(p_invoice text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare i invoices; a jsonb; me uuid := current_person_id(); v_second numeric := setting_num('ap_second_approval');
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
  return a || jsonb_build_object('status', (select status from invoices where id = i.id));
end $$;

create or replace function create_payment_run(p_run_date date default current_date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; rid text; n int;
begin
  a := authorize('finance.payment_run.create', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  insert into payment_runs (run_date, created_by) values (p_run_date, current_person_id()) returning id into rid;
  update invoices set status = 'In payment run', run = rid where status = 'Ready to pay';
  get diagnostics n = row_count;
  update payment_runs set total = coalesce((select sum(pay_amount) from invoices where run = rid), 0) where id = rid;
  return a || jsonb_build_object('id', rid, 'invoices', n);
end $$;

-- Release a run. Refused if the releaser created any vendor in the run, entered or approved any invoice in it,
-- or built the run.
create or replace function release_payment_run(p_run text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r payment_runs; a jsonb; creators uuid[]; i invoices; po purchase_orders; enc_left numeric; ev bigint;
begin
  select * into r from payment_runs where id = p_run for update;
  if not found then raise exception 'No payment run %', p_run; end if;
  if r.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', p_run || ' was already released.'); end if;
  select array_agg(distinct x) filter (where x is not null) into creators from (
    select v.created_by x from invoices iv join records v on v.id = iv.vendor where iv.run = p_run
    union select entered_by from invoices where run = p_run
    union select approved_by from invoices where run = p_run
    union select second_approved_by from invoices where run = p_run
    union select r.created_by) s;
  a := authorize('finance.payment.release', dept_for('accounts_payable'), null, coalesce(creators, '{}'));
  if not (a ->> 'allowed')::boolean then return a; end if;

  for i in select * from invoices where run = p_run loop
    if i.po is not null then
      select * into po from purchase_orders where id = i.po;
      select coalesce(sum(case kind when 'encumbrance' then amount else -amount end), 0) into enc_left
        from ledger where source = po.id and kind in ('encumbrance','liquidation');
      if enc_left > 0 then
        insert into ledger (account, fiscal_year, kind, amount, source)
          values (po.account, fiscal_year(), 'liquidation', least(enc_left, i.pay_amount), po.id);
      end if;
      update purchase_orders set status = 'Closed' where id = po.id;
    end if;
    insert into ledger (account, fiscal_year, kind, amount, source) values (i.account, fiscal_year(), 'expense', i.pay_amount, i.id);
    update invoices set status = 'Paid' where id = i.id;
  end loop;
  update payment_runs set status = 'Released', released_by = current_person_id(), released_at = now() where id = p_run;
  ev := _publish('finance.payment.released', jsonb_build_object('run', p_run, 'total', r.total), null);
  return a || jsonb_build_object('event', ev, 'total', r.total);
end $$;

-- ===========================================================================
-- 7. Facilities functions
-- ===========================================================================
create or replace function save_asset(p_key text, p_name text, p_location_key text default null, p_cost numeric default null,
                                      p_acquired date default null, p_life_years int default null, p_source text default 'Imported')
returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb; a uuid;
begin
  r := save_record('asset', p_key, p_name, '{}', 'facilities');
  if not (r ->> 'allowed')::boolean then return r; end if;
  a := (r ->> 'id')::uuid;
  insert into asset_details (asset, location, cost, acquired, life_years, source)
    values (a, record_id('location', p_location_key), p_cost, p_acquired, p_life_years, p_source)
    on conflict (asset) do update set location = excluded.location, cost = excluded.cost, acquired = excluded.acquired,
      life_years = excluded.life_years, source = excluded.source;
  return r;
end $$;

create or replace function create_work_order(p_title text, p_detail text default null, p_location_key text default null,
                                             p_asset_key text default null, p_priority text default 'Medium',
                                             p_requested_by text default null, p_channel text default 'Web form',
                                             p_assign_to uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); wid text; ev bigint;
begin
  if coalesce(current_level(), -1) not between 1 and 5 then
    return refuse('facilities.work_order.create', 'Only district staff can open work orders.', p_title);
  end if;
  insert into work_orders (title, detail, location, asset, priority, requested_by, channel, assigned_to, created_by,
                           status)
    values (p_title, p_detail, record_id('location', p_location_key), record_id('asset', p_asset_key), p_priority,
            p_requested_by, p_channel, p_assign_to, me, case when p_assign_to is null then 'Open' else 'Dispatched' end)
    returning id into wid;
  ev := _publish('facilities.work_order.opened', jsonb_build_object('work_order', wid, 'priority', p_priority), null);
  perform write_audit('facilities.work_order.create', 'Allowed', wid);
  return jsonb_build_object('allowed', true, 'id', wid, 'event', ev);
end $$;

-- The assignee moves their own work order. Facilities managers and up can reassign or change any.
create or replace function update_work_order(p_id text, p_status text default null, p_assign_to uuid default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id(); is_mgr boolean;
begin
  select * into w from work_orders where id = p_id for update;
  if not found then raise exception 'No work order %', p_id; end if;
  is_mgr := person_rank(me, dept_for('facilities')) >= 3 or chief_over(me, dept_for('facilities'));
  if not is_mgr and (w.assigned_to is distinct from me or p_assign_to is not null) then
    return refuse('facilities.work_order.update', 'Only the assignee or a Facilities manager can change this work order.', p_id);
  end if;
  update work_orders set
    status = coalesce(p_status, case when p_assign_to is not null and w.status = 'Open' then 'Dispatched' else w.status end),
    assigned_to = coalesce(p_assign_to, w.assigned_to),
    note = coalesce(p_note, w.note),
    completed_at = case when p_status = 'Completed' then now() else w.completed_at end
    where id = p_id;
  if p_status = 'Completed' then
    perform _publish('facilities.work_order.completed', jsonb_build_object('work_order', p_id), null);
  end if;
  perform write_audit('facilities.work_order.update', 'Allowed', concat_ws('; ', p_id, p_status, p_assign_to::text));
  return jsonb_build_object('allowed', true);
end $$;

-- Issue a part from stock to a work order. Procurement takes it out of inventory on the event.
create or replace function issue_part(p_work_order text, p_item_key text, p_location_key text, p_qty numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id(); it uuid := record_id('item', p_item_key);
        loc uuid := record_id('location', p_location_key); inv inventory; ev bigint; pid bigint;
begin
  select * into w from work_orders where id = p_work_order;
  if not found then raise exception 'No work order %', p_work_order; end if;
  if w.status = 'Completed' then return jsonb_build_object('allowed', false, 'reason', p_work_order || ' is completed.'); end if;
  if me is null or person_rank(me, dept_for('facilities')) < 1 then
    return refuse('facilities.part.issue', 'Only Facilities staff can issue parts.', p_work_order);
  end if;
  select * into inv from inventory where item = it and location = loc;
  if not found or inv.on_hand < p_qty then
    return refuse('facilities.part.issue', format('Only %s on hand.', coalesce(inv.on_hand, 0)), p_item_key);
  end if;
  insert into work_order_parts (work_order, item, location, qty, unit_cost, issued_by)
    values (p_work_order, it, loc, p_qty, inv.unit_cost, me) returning id into pid;
  ev := _publish('facilities.part.issued',
    jsonb_build_object('work_order', p_work_order, 'item', it, 'location', loc, 'qty', p_qty,
                       'unit_cost', inv.unit_cost, 'asset', w.asset), null);
  update work_order_parts set trace = ev where id = pid;
  perform write_audit('facilities.part.issue', 'Allowed', format('%s x%s on %s', p_item_key, p_qty, p_work_order));
  return jsonb_build_object('allowed', true, 'event', ev,
    'inventory', (select status from event_inbox where event_id = ev and stack = 'procurement'));
end $$;

-- Work order cost for dashboards (click through to work_order_parts)
create or replace view work_order_costs with (security_invoker = true) as
  select w.id as work_order, w.asset, coalesce(sum(p.qty * p.unit_cost), 0) as parts_cost, count(p.id) as part_lines
  from work_orders w left join work_order_parts p on p.work_order = w.id group by w.id, w.asset;

-- ===========================================================================
-- 8. Wiring: handlers, approver lists, function access
-- ===========================================================================
update subscriptions set handler = 'procurement_on_part_issued' where stack = 'procurement' and pattern = 'facilities.part.issued';
update subscriptions set handler = 'finance_on_po_released'     where stack = 'finance'     and pattern = 'procurement.po.released';
update subscriptions set handler = 'finance_on_goods_received'  where stack = 'finance'     and pattern = 'procurement.goods.received';
insert into subscriptions (stack, pattern, purpose) values
  ('facilities', 'procurement.stock.low', 'Show low stock on the technician''s parts list'),
  ('finance', 'finance.payment.released', 'Post to the general ledger (step 4)')
on conflict do nothing;

insert into authority_rules (action, role_min, note) values
  ('procurement.contract.save', 'Specialist', 'Purchasing'),
  ('procurement.inventory.adjust', 'Specialist', 'Purchasing / warehouse'),
  ('finance.budget.set', 'Director', 'Budget office'),
  ('finance.match.resolve', 'Manager', 'Accounts Payable'),
  ('finance.payment_run.create', 'Specialist', 'Accounts Payable');
insert into authority_rules (action, level_min, note) values
  ('finance.invoice.second_approve', 4, 'Chiefs and the Superintendent: invoices at or above ap_second_approval');

do $$ begin
  execute 'revoke execute on all functions in schema public from public';
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke execute on all functions in schema public from anon';
  end if;
end $$;
grant execute on function current_person_id(), current_level(), on_task(uuid) to authenticated;
grant execute on function
  -- Core (from 0002; the blanket revoke above clears them, so grant again)
  authorize(text, text, numeric, uuid[]), delegate_authority(uuid, date, text, text), set_board_threshold(numeric, text),
  set_role_limit(text, numeric), assign_role(uuid, text, text, uuid, date), add_authority_rule(text, uuid, text, int, text),
  publish(text, jsonb, bigint), ack_event(bigint, text, text, text), event_trace(bigint),
  save_record(text, text, text, jsonb, text, bigint), file_document(text, text, text, text, jsonb),
  create_task(text, text, uuid[], text, text, date), delegate_task(uuid, uuid, text), complete_assignment(uuid, text, int, text),
  verify_audit_chain(),
  -- Read helpers for dashboards
  contract_left(uuid), vendor_12mo(uuid), budget_available(uuid, int), fiscal_year(date),
  -- Procurement
  save_vendor(text, text, boolean, boolean, text, boolean),
  save_contract(text, text, text, text, numeric, date, date, text, numeric),
  submit_requisition(text, text, text, text, numeric), approve_requisition(text), receive_po(text, text),
  set_inventory(text, text, numeric, numeric, numeric, numeric),
  -- Finance
  set_budget(text, numeric, boolean, int), enter_invoice(text, text, date, numeric, numeric, text, text, text),
  code_invoice(text, text, text), resolve_invoice(text, text, text), approve_invoice(text), create_payment_run(date), release_payment_run(text),
  -- Facilities
  save_asset(text, text, text, numeric, date, int, text),
  create_work_order(text, text, text, text, text, text, text, uuid), update_work_order(text, text, uuid, text),
  issue_part(text, text, text, numeric)
to authenticated;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'grant execute on all functions in schema public to service_role';
  end if;
end $$;
