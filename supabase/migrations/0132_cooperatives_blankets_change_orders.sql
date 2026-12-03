-- 0132 BF-14: cooperative contracts, blanket purchase orders, and purchase order change orders.
--
-- Source: Tex. Educ. Code ch. 44, supplied 2026-12-02 (docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md).
-- Read: § 44.031(a)(4) (an interlocal contract is one of the allowed methods) and § 44.0411 (change orders: the price
-- goes up only with money approved from what is available; a contract of $1 million or more cannot be raised by more
-- than 25 percent). What a cooperative purchase must document is not in the file and CH(LOCAL) is not supplied, so
-- the documentation checklist is a district setting (cooperative_documentation), empty until the district fills it.
--
--   cooperative_contracts       the cooperative and its contract number on a contract (save_contract keeps the term
--                               and the board action); the checklist items the buyer confirmed
--   purchase_orders.blanket     a blanket order: one ceiling, encumbered once, drawn down by releases
--   po_releases                 each release against a blanket. Releases together cannot exceed the blanket.
--   po_change_orders            a change to an order's amount. The encumbrance moves by exactly the difference, on
--                               the date of the change, and a closed month refuses it (the ledger guard, 0092).

create table cooperative_contracts (
  contract         uuid not null references records(id),
  cooperative      text not null check (length(trim(cooperative)) > 0),
  coop_contract_no text not null check (length(trim(coop_contract_no)) > 0),
  checklist        jsonb not null default '[]',   -- the items of cooperative_documentation the buyer confirmed
  saved_by         uuid references people(id),
  saved_at         timestamptz not null default now()
);
select _org_table('cooperative_contracts');
select _legal_hold_guard_on('cooperative_contracts');
alter table cooperative_contracts add primary key (org_id, contract);
create policy cooperative_contracts_staff on cooperative_contracts for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

alter table purchase_orders add column if not exists blanket boolean not null default false;
alter table purchase_orders add column if not exists blanket_ends date;

create sequence if not exists po_release_seq start 1;
create table po_releases (
  id          text not null default 'REL-' || nextval('po_release_seq'),
  po          text not null references purchase_orders(id),
  amount      numeric(14,2) not null check (amount > 0),
  description text not null check (length(trim(description)) > 0),
  released_by uuid references people(id),
  released_at timestamptz not null default now()
);
select _org_table('po_releases');
select _legal_hold_guard_on('po_releases');
alter table po_releases add primary key (org_id, id);
create policy po_releases_staff on po_releases for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);
grant usage on sequence po_release_seq to k12_app;

create sequence if not exists po_change_seq start 1;
create table po_change_orders (
  id          text not null default 'CO-' || nextval('po_change_seq'),
  po          text not null references purchase_orders(id),
  old_amount  numeric(14,2) not null,
  new_amount  numeric(14,2) not null check (new_amount > 0),
  difference  numeric(14,2) not null check (difference <> 0),
  reason      text not null check (length(trim(reason)) > 0),
  effective_on date not null,
  approved_by uuid references people(id),
  approved_at timestamptz not null default now()
);
select _org_table('po_change_orders');
select _legal_hold_guard_on('po_change_orders');
alter table po_change_orders add primary key (org_id, id);
create policy po_change_orders_staff on po_change_orders for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);
grant usage on sequence po_change_seq to k12_app;

insert into authority_rules (action, role_min, note, org_id)
select x.a, x.r, x.n, o.id from organizations o, (values
  ('procurement.po.change', 'Manager', 'Purchasing: approve a change order on a purchase order, within the approver''s limit (Tex. Educ. Code § 44.0411(c))'),
  ('procurement.po.blanket', 'Specialist', 'Purchasing: make an issued order a blanket order')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'cooperative_documentation', 'null'::jsonb,
       'A district choice from CH(LOCAL) (not uploaded). Tex. Educ. Code § 44.031(a)(4) allows an interlocal contract; what a cooperative purchase must document is not in the supplied law.',
       'Finance', 'What a cooperative purchase must document',
       'The checklist the buyer confirms when recording a cooperative contract, one item per entry. Empty until the district sets it; nothing is required until then.',
       'list', 'cfo'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'cooperative_documentation');

-- A cooperative contract: the contract itself through save_contract (term, limit, board action), and the cooperative.
create or replace function save_cooperative_contract(p_key text, p_vendor_key text, p_what text, p_cooperative text, p_coop_contract_no text,
  p_nte numeric, p_starts date, p_ends date, p_board_action text, p_checklist jsonb default '[]')
returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb; need jsonb := (select case when jsonb_typeof(value) = 'array' then value end from settings where key = 'cooperative_documentation'); missing text;
begin
  if coalesce(trim(p_cooperative), '') = '' or coalesce(trim(p_coop_contract_no), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A cooperative contract needs the cooperative and its contract number. Enter both from the cooperative''s award.');
  end if;
  if need is not null then
    select string_agg(x, ', ') into missing from jsonb_array_elements_text(need) x
     where not coalesce(p_checklist, '[]') ? x;
    if missing is not null then
      return jsonb_build_object('allowed', false, 'reason', format('The district''s checklist for cooperative purchases is not complete: %s. Confirm each item, or ask purchasing.', missing));
    end if;
  end if;
  r := save_contract(p_key, p_vendor_key, p_what, 'Cooperative contract', p_nte, p_starts, p_ends, p_board_action, 0);
  if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
  insert into cooperative_contracts (contract, cooperative, coop_contract_no, checklist, saved_by)
    values ((r ->> 'id')::uuid, trim(p_cooperative), trim(p_coop_contract_no), coalesce(p_checklist, '[]'), current_person_id())
  on conflict (org_id, contract) do update set cooperative = excluded.cooperative, coop_contract_no = excluded.coop_contract_no,
    checklist = excluded.checklist, saved_by = excluded.saved_by, saved_at = now();
  perform write_audit('procurement.contract.save', 'Allowed', format('%s through %s (%s)', p_key, trim(p_cooperative), trim(p_coop_contract_no)));
  return r || jsonb_build_object('cooperative', trim(p_cooperative));
end $$;

-- A blanket order: an issued order becomes a ceiling that releases draw down. It was encumbered in full when issued.
create or replace function make_blanket_po(p_po text, p_ends date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; p purchase_orders;
begin
  a := authorize('procurement.po.blanket', 'purchasing');
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into p from purchase_orders where id = p_po for update;
  if not found or p.status <> 'Issued' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not an issued order. Only an issued order can become a blanket.', p_po));
  end if;
  if p_ends is null or p_ends < current_date then
    return jsonb_build_object('allowed', false, 'reason', 'A blanket order needs an end date that has not passed. Enter when it ends.');
  end if;
  update purchase_orders set blanket = true, blanket_ends = p_ends where id = p_po;
  perform write_audit('procurement.po.blanket', 'Allowed', format('%s is a blanket to %s', p_po, p_ends));
  return a || jsonb_build_object('po', p_po, 'ends', p_ends);
end $$;

create or replace function blanket_left(p_po text) returns numeric
language sql stable security definer set search_path = public as $$
  select p.amount - coalesce((select sum(amount) from po_releases r where r.po = p.id), 0) from purchase_orders p where p.id = p_po
$$;

-- Anyone in the ordering department, or purchasing, releases against the blanket.
create or replace function release_against_blanket(p_po text, p_amount numeric, p_description text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); p purchase_orders; left_amt numeric; rid text;
begin
  select * into p from purchase_orders where id = p_po for update;
  if not found or not p.blanket then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not a blanket order. Releases are made against a blanket.', p_po));
  end if;
  if me is null or not (person_rank(me, p.department) >= 1 or person_rank(me, 'purchasing') >= 1) then
    return refuse('procurement.po.release', format('Only %s staff or purchasing release against %s. Ask that department.', p.department, p_po), p_po);
  end if;
  if p.status <> 'Issued' or p.blanket_ends < current_date then
    return jsonb_build_object('allowed', false, 'reason', format('%s is closed or ended on %s. Ask purchasing for a new order.', p_po, to_char(p.blanket_ends, 'FMMonth FMDD, YYYY')));
  end if;
  if coalesce(p_amount, 0) <= 0 or coalesce(trim(p_description), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A release needs an amount and what it is for. Enter both.');
  end if;
  left_amt := blanket_left(p_po);
  if p_amount > left_amt then
    return refuse('procurement.po.release', format('Only $%s is left on %s. Release less, or ask purchasing for a change order.', to_char(left_amt, 'FM999,999,990.00'), p_po), p_po);
  end if;
  insert into po_releases (po, amount, description, released_by) values (p_po, p_amount, trim(p_description), me) returning id into rid;
  perform _publish('procurement.po.release', jsonb_build_object('po', p_po, 'release', rid, 'amount', p_amount), p.trace);
  perform write_audit('procurement.po.release', 'Allowed', format('%s on %s: %s', rid, p_po, p_amount));
  return jsonb_build_object('allowed', true, 'id', rid, 'left', left_amt - p_amount);
end $$;

-- A change order. § 44.0411(b): the price goes up only with money that is available. § 44.0411(d): a contract of
-- $1 million or more cannot go up by more than 25 percent. The encumbrance moves by the difference on p_on.
create or replace function change_po_amount(p_po text, p_new_amount numeric, p_reason text, p_on date default current_date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; p purchase_orders; diff numeric; orig numeric; shut text; cid text; fy int; avail numeric; cleft numeric; released numeric;
begin
  select * into p from purchase_orders where id = p_po for update;
  if not found or p.status <> 'Issued' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not an open order. Only an issued order can be changed.', p_po));
  end if;
  a := authorize('procurement.po.change', 'purchasing', p_new_amount);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' or p_new_amount is null or p_new_amount <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'A change order needs the new amount and the reason. Enter both.');
  end if;
  diff := p_new_amount - p.amount;
  if diff = 0 then return jsonb_build_object('allowed', false, 'reason', 'The new amount is the same as the order. Enter the amount it changes to.'); end if;
  if p_on is null or p_on > current_date then
    return jsonb_build_object('allowed', false, 'reason', 'The change date is missing or in the future. Enter the day it was agreed.');
  end if;
  shut := period_closed_reason(p_on);
  if shut is not null then
    return refuse('procurement.po.change', format('The change is dated in a closed month. %s', shut), p_po);
  end if;
  fy := fiscal_year(p.issued_at::date);
  orig := coalesce((select old_amount from po_change_orders where po = p.id order by approved_at limit 1), p.amount);
  if orig >= 1000000 and p_new_amount > orig * 1.25 then
    return refuse('procurement.po.change', format('%s started at $%s. Tex. Educ. Code § 44.0411(d) does not allow a contract of $1 million or more to go up by more than 25 percent. Rebid it.', p_po, to_char(orig, 'FM999,999,990')), p_po);
  end if;
  if diff > 0 then
    avail := budget_available(p.account, fy);
    if diff > avail then
      return refuse('procurement.po.change', format('Only $%s is available in the account for the increase. Tex. Educ. Code § 44.0411(b) allows it only from money that is available; ask for a budget transfer first.', to_char(avail, 'FM999,999,990.00')), p_po);
    end if;
    if p.contract is not null then
      cleft := contract_left(p.contract);
      if diff > cleft then
        return refuse('procurement.po.change', format('Only $%s is left on the contract. The board raises the limit first.', to_char(cleft, 'FM999,999,990.00')), p_po);
      end if;
    end if;
  else
    released := coalesce((select sum(amount) from po_releases where po = p.id), 0);
    if p_new_amount < released then
      return jsonb_build_object('allowed', false, 'reason', format('$%s has already been released against %s. The order cannot go below that.', to_char(released, 'FM999,999,990.00'), p_po));
    end if;
  end if;
  insert into po_change_orders (po, old_amount, new_amount, difference, reason, effective_on, approved_by)
    values (p.id, p.amount, p_new_amount, diff, trim(p_reason), p_on, current_person_id()) returning id into cid;
  update purchase_orders set amount = p_new_amount where id = p.id;
  -- The source is the order, so the invoice match (0003) counts what is left on it, change orders included.
  insert into ledger (account, fiscal_year, kind, amount, source, created_at)
    values (p.account, fy, case when diff > 0 then 'encumbrance' else 'liquidation' end, abs(diff), p.id,
            case when p_on = current_date then now() else p_on::timestamptz + interval '12 hours' end);
  perform _publish('procurement.po.changed', jsonb_build_object('po', p.id, 'change_order', cid, 'difference', diff), p.trace);
  perform write_audit('procurement.po.change', 'Allowed', format('%s on %s: %s to %s (%s)', cid, p.id, p.amount, p_new_amount, trim(p_reason)));
  return a || jsonb_build_object('id', cid, 'po', p.id, 'difference', diff);
end $$;

select _hand_functions_to_app();
