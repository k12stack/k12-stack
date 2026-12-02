-- 0122 UX-05: one search box for Business and Finance.
--
-- finance_search(q) finds vendors, purchase orders, requisitions, invoices, payments (by check or payment number),
-- account codes and receipts by id, name, invoice number or an exact amount ("1,250.00" or "$1250"). Each result
-- says what it is, gives the facts a person checks first, and the screen it lives on.
--
-- Who sees what: finance staff (Purchasing, Accounts Payable, their chief, the superintendent; finance_staff()) see
-- everything. Anyone else finds only the requisitions they asked for themselves -- a campus requester cannot find
-- another campus's invoice, or anyone's.

create or replace function finance_search(p_q text)
returns table (kind text, id text, label text, sublabel text, amount numeric, on_date date, status text, link text)
language plpgsql stable security definer set search_path = public as $$
#variable_conflict use_column
declare q text := trim(coalesce(p_q, '')); amt numeric; me uuid := current_person_id(); fin boolean := finance_staff();
        pat text;
begin
  if q = '' or (length(q) < 2 and q !~ '^[0-9]+$') then return; end if;   -- a check number may be short
  if q ~ '^\$?[0-9][0-9,]*(\.[0-9]{1,2})?$' then amt := replace(replace(q, '$', ''), ',', '')::numeric; end if;
  pat := '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%';

  return query
  select * from (
    -- Requisitions: everyone may find their own; finance finds any.
    select 'Requisition'::text, r.id, r.title, coalesce((select name from records where id = r.vendor), 'No vendor yet'),
           r.amount, r.created_at::date, r.status, 'requisitions'::text
      from requisitions r
     where (fin or r.requested_by = me)
       and (r.id ilike pat or r.title ilike pat or r.amount = amt)
    union all
    select 'Purchase order', p.id, coalesce((select title from requisitions where id = p.requisition), p.id), (select name from records where id = p.vendor),
           p.amount, p.issued_at::date, p.status, 'purchase-orders'
      from purchase_orders p where fin and (p.id ilike pat or p.amount = amt)
    union all
    select 'Invoice', i.id, format('Invoice %s', i.invoice_no), v.name, coalesce(i.pay_amount, i.amount), i.invoice_date, i.status, 'accounts-payable'
      from invoices i join records v on v.id = i.vendor
     where fin and (i.id ilike pat or i.invoice_no ilike pat or i.amount = amt or i.pay_amount = amt)
    union all
    select 'Payment', p.id, format('%s %s', case p.method when 'check' then 'Check' when 'ach' then 'ACH payment' else 'Card payment' end, p.number),
           format('%s · invoice %s', v.name, (select invoice_no from invoices where id = p.invoice)), p.amount, p.paid_on, p.status, 'payment-runs'
      from payments p join records v on v.id = p.vendor
     where fin and (p.id ilike pat or p.number::text = q or p.amount = amt)
    union all
    select 'Vendor', v.key, v.name, 'Paid by ' || coalesce(vp.payment_method, 'check'), null::numeric, null::date, case when vp.payment_hold is not null then 'Payments held' else '' end, 'vendors'
      from records v left join vendor_profiles vp on vp.vendor = v.id
     where fin and v.kind = 'vendor' and (v.key ilike pat or v.name ilike pat)
    union all
    select 'Account', a.key, a.name, coalesce(a.data -> 'fasrg' ->> 'fund', ''), null, null, '', 'chart-of-accounts'
      from records a where fin and a.kind = 'account_code' and (a.key ilike pat or a.name ilike pat)
    union all
    select 'Receipt', rc.id, format('%s, %s', rc.payer, rc.description), rc.method, rc.amount, rc.received_on,
           case when rc.voided_at is not null then 'Voided' when rc.deposit is null then 'Not yet banked' else 'In ' || rc.deposit end, 'receipts'
      from receipts rc where fin and (rc.id ilike pat or rc.payer ilike pat or rc.reference = q or rc.amount = amt)
  ) x (kind, id, label, sublabel, amount, on_date, status, link)
  order by array_position(array['Payment', 'Invoice', 'Purchase order', 'Requisition', 'Vendor', 'Account', 'Receipt'], x.kind), x.on_date desc nulls last, x.id
  limit 40;
end $$;
grant execute on function finance_search(text) to authenticated;

select _hand_functions_to_app();
