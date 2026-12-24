-- 0621: the three longest runs of one-at-a-time presses in buying, done in a stack (docs/work-orders/2026-12-24-vendors.md): approving
-- requests, receiving orders that came in whole, and entering the invoices that wait in the inbox. As 0605 does for bills and journal
-- drafts: each one goes through the same function it always has, with every check, and the ones that need a look are left with the reason.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0621: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
-- A chief may approve for a department without holding a role in it, and was not told about other orders to the same vendor (0379)
select pg_temp.swap('purchase_split_note(text)', 'person_rank(me, q.department) >= 1 or', 'person_rank(me, q.department) >= 1 or chief_over(me, q.department) or');
create function approve_requisitions(p_reqs text[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare x text; r jsonb; n int := 0; left_ jsonb := '[]'; stop text := _stack_of(p_reqs);
begin
  if stop is not null then return jsonb_build_object('allowed', false, 'reason', stop); end if;
  for x in select distinct unnest(p_reqs) order by 1 loop
    if not exists (select 1 from requisitions where org_id = current_org() and id = x) then left_ := left_ || jsonb_build_object('id', x, 'reason', 'There is no request with that number. Open the list again.'); continue; end if;
    -- Several orders to one vendor close together is for a person to read, so it never goes through in a stack
    if coalesce((purchase_split_note(x) ->> 'show')::boolean, false) then left_ := left_ || jsonb_build_object('id', x, 'reason', 'There are other recent orders to this vendor. Open it by itself and read them first.'); continue; end if;
    r := approve_requisition(x);
    if coalesce((r ->> 'allowed')::boolean, false) then n := n + 1; else left_ := left_ || jsonb_build_object('id', x, 'reason', r ->> 'reason'); end if;
  end loop;
  return jsonb_build_object('allowed', n > 0, 'reason', case when n = 0 then left_ -> 0 ->> 'reason' end, 'done', n, 'left', left_);
end $$;
create function receive_orders(p_pos text[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare x text; r jsonb; n int := 0; left_ jsonb := '[]'; stop text := _stack_of(p_pos); p purchase_orders;
begin
  if stop is not null then return jsonb_build_object('allowed', false, 'reason', stop); end if;
  for x in select distinct unnest(p_pos) order by 1 loop
    select * into p from purchase_orders where org_id = current_org() and id = x;
    if p.id is null then left_ := left_ || jsonb_build_object('id', x, 'reason', 'There is no order with that number. Open the list again.'); continue; end if;
    if p.blanket then left_ := left_ || jsonb_build_object('id', x, 'reason', 'An open order is used a little at a time, so it is not received whole. Release against it instead.'); continue; end if;
    r := receive_po(x, 'All here');
    if coalesce((r ->> 'allowed')::boolean, false) then n := n + 1; else left_ := left_ || jsonb_build_object('id', x, 'reason', r ->> 'reason'); end if;
  end loop;
  return jsonb_build_object('allowed', n > 0, 'reason', case when n = 0 then left_ -> 0 ->> 'reason' end, 'done', n, 'left', left_);
end $$;

-- What waits in the inbox, and why one should be opened by itself
create function _inbox_look(x invoice_inbox) returns text language sql stable security definer set search_path = public as $$
  select case when x.document is null then 'No paper came with it.' when x.po is null then 'It names no order.' when coalesce(x.tax, 0) > 0 then 'Sales tax was billed.'
              when p.id is null or p.vendor <> x.vendor then 'The order is not this vendor''s.' when p.status not in ('Issued', 'Received') then format('The order is %s.', lower(p.status))
              when x.amount > p.amount - coalesce((select sum(i.amount - i.tax) from invoices i where i.po = p.id and i.status not in ('Voided', 'Possible duplicate')), 0) then 'It is more than what is left on the order.' end
    from (select 1) one left join purchase_orders p on p.id = x.po $$;
create function inbox_invoices() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not coalesce(finance_staff(), false) then return '[]'::jsonb; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'vendor', v.name, 'invoice_no', x.invoice_no, 'invoice_date', x.invoice_date, 'amount', x.amount, 'po', x.po, 'from', _inbox_sender(x), 'sent', (x.sent_at at time zone _tz())::date, 'look', _inbox_look(x),
      'path', (select d.storage_path from documents d where d.id = x.document)) order by x.sent_at), '[]') from (select * from invoice_inbox where org_id = current_org() and status = 'Waiting on Accounts Payable' and sent_by is distinct from current_person_id() order by sent_at limit 500) x join records v on v.id = x.vendor);
end $$;
create function enter_inbox_invoices(p_ids text[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare i text; x invoice_inbox; r jsonb; n int := 0; fit int := 0; left_ jsonb := '[]'; stop text := _stack_of(p_ids); why text;
begin
  if stop is not null then return jsonb_build_object('allowed', false, 'reason', stop); end if;
  if not coalesce(finance_staff(), false) then return refuse('finance.invoice.enter', 'Only Accounts Payable enters an invoice. Send it to them instead.'); end if;
  for i in select distinct unnest(p_ids) order by 1 loop
    select * into x from invoice_inbox where org_id = current_org() and id = i;
    why := case when x.id is null then 'That invoice is not in the inbox. Open the list again.' when x.sent_by = current_person_id() then 'You sent this one, so someone else enters it.' else _inbox_look(x) || ' Open it by itself.' end;
    if why is not null then left_ := left_ || jsonb_build_object('id', i, 'name', coalesce(x.invoice_no, i), 'reason', why); continue; end if;
    r := enter_inbox_invoice(i);
    if coalesce((r ->> 'allowed')::boolean, false) then n := n + 1; if r ->> 'status' in ('Ready for approval', 'Needs second approval') then fit := fit + 1; end if; else left_ := left_ || jsonb_build_object('id', i, 'name', x.invoice_no, 'reason', r ->> 'reason'); end if;
  end loop;
  return jsonb_build_object('allowed', n > 0, 'reason', case when n = 0 then left_ -> 0 ->> 'reason' end, 'done', n, 'fit', fit, 'left', left_);
end $$;
select _hand_functions_to_app();
