-- 0250: upload a pay application, an invoice or a quote from the phone, and be walked through what comes next
-- (2026-12-16).
--
-- Thomas: "If the pay app is PDF or other applicable file we should be able to upload the pay app from the phone."
-- "I should be able to upload it and the system should walk me through adding it to the Purchase Order. Or
-- submitting a quote that helps build the Requisition and then walked through that process."
--
-- The phone reads the document on the device (PDF text, or Live Text on a photo or scan); nothing is sent to an AI.
-- The person checks every number before anything is sent, and the stacks' own functions do the work, with every
-- rule they already have: submit_pay_app (Construction staff), enter_invoice (Accounts Payable only) and
-- submit_requisition (through the requisition process, 0144). The file goes to the district's private
-- district-documents bucket (0125) at document_upload_path, and is filed with file_document, linked to what it backs.
--
-- Someone outside Accounts Payable who uploads an invoice does not enter it: it goes to an invoice inbox, matched to
-- the order they chose, and Accounts Payable enters it from a decision card (Enter, or Send back with a reason).
-- Each reply says what happens next and who it is waiting on.

-- ---------------------------------------------------------------- the uploaded file
-- {"sha256": "<64 hex>", "ext": "pdf"}: the file the phone stored at document_upload_path. Null when there is none.
-- Where the storage schema is there, the file has to be in the bucket, so nothing is filed that never arrived.
create or replace function _uploaded_doc(p_doc jsonb, p_title text, p_kind text, p_links jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare sha text := lower(p_doc ->> 'sha256'); ext text := lower(p_doc ->> 'ext'); path text; there boolean := true; r jsonb;
begin
  if p_doc is null or jsonb_typeof(p_doc) <> 'object' or sha is null then return null; end if;
  if sha !~ '^[0-9a-f]{64}$' or coalesce(ext, '') not in ('pdf', 'png', 'jpg', 'jpeg', 'heic', 'webp') then
    return jsonb_build_object('allowed', false, 'reason', 'That file is not one K12 Stack keeps. Use a PDF or a photo.');
  end if;
  path := document_upload_path(sha, ext);
  if path is null then return jsonb_build_object('allowed', false, 'reason', 'Only district staff can file documents.'); end if;
  if to_regclass('storage.objects') is not null then
    execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into there using 'district-documents', path;
  end if;
  if not there then
    return jsonb_build_object('allowed', false, 'reason', 'The file did not finish uploading. Try again.');
  end if;
  r := file_document(p_title, p_kind, sha, path, p_links);
  return r;
end $$;
revoke all on function _uploaded_doc(jsonb, text, text, jsonb) from public, anon, authenticated;

-- Vendors whose name fits the name read off a document, best first. The phone may send the first few lines of the
-- page, one per line: a vendor fits when one line is its name, holds its name, or starts with the same long word.
create or replace function _vendor_fits(p_name text) returns table (key text, name text)
language sql stable security definer set search_path = public as $$
  with said as (select n, trim(lower(regexp_replace(l, '[^A-Za-z0-9 ]', '', 'g'))) s
                  from regexp_split_to_table(left(coalesce(p_name, ''), 600), '\n') with ordinality x(l, n)),
       v as (select r.key, r.name, trim(regexp_replace(lower(regexp_replace(r.name, '[^A-Za-z0-9 ]', '', 'g')), '\s+demo$', '')) vn
               from records r where r.kind = 'vendor'),
       hit as (select v.key, v.name, min(said.n) first_line, bool_or(v.vn = said.s) exact, bool_or(position(v.vn in said.s) > 0) holds
                 from v, said
                where length(said.s) > 0
                  and (v.vn = said.s
                       or (length(said.s) > 3 and (position(said.s in v.vn) > 0 or position(v.vn in said.s) > 0))
                       or (length(split_part(said.s, ' ', 1)) > 3 and split_part(v.vn, ' ', 1) = split_part(said.s, ' ', 1)))
                group by v.key, v.name)
  select hit.key, hit.name from hit order by hit.exact desc, hit.holds desc, hit.first_line, hit.name limit 5
$$;
revoke all on function _vendor_fits(text) from public, anon, authenticated;

-- "PO 4512", "po-4512", "4512" -> "PO-4512".
create or replace function _po_id(p_text text) returns text language sql immutable set search_path = public as $$
  select case when coalesce(p_text, '') ~* '^\s*(p\.?\s?o\.?\s*[-#:]?\s*)?\d+\s*$' then 'PO-' || regexp_replace(p_text, '\D', '', 'g')
              when coalesce(p_text, '') ~* '^\s*PO-\d+\s*$' then upper(trim(p_text)) end
$$;
revoke all on function _po_id(text) from public, anon, authenticated;

-- Accounts Payable's own staff, for "Waiting on ..." and the inbox's notice.
create or replace function _ap_people() returns table (id uuid, full_name text, title text)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, p.title from people p
   where p.active and p.org_id = current_org() and p.level between 1 and 5 and person_rank(p.id, dept_for('accounts_payable')) >= 1
   order by p.level, p.full_name
$$;
revoke all on function _ap_people() from public, anon, authenticated;

-- ---------------------------------------------------------------- pay application
-- What the phone needs to walk a project manager through one contract's next pay application: the schedule of
-- values, what each line has billed, the retainage and what earlier applications were paid. The phone works out the
-- amount due as the person types, and compares it with the "current payment due" read off the document.
create or replace function pay_app_form(p_cc text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c construction_contracts; last pay_apps; ven text; proj text; lines jsonb; work_before numeric := 0; prev numeric;
begin
  if not capital_staff() then
    return jsonb_build_object('allowed', false, 'reason', 'Only Construction staff enter pay applications.');
  end if;
  select * into c from construction_contracts where id = p_cc and org_id = current_org();
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That contract is not in this district.'); end if;
  ven := coalesce((select name from records where id = c.vendor), 'The contractor');
  proj := (select name from capital_projects where id = c.project);
  select * into last from pay_apps where cc = p_cc and status <> 'Returned' order by number desc limit 1;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', s.id, 'line', s.line_no, 'description', s.description, 'scheduled', s.scheduled_value,
           'billed', b.billed, 'left', greatest(s.scheduled_value - b.billed, 0), 'stored', coalesce(st.stored, 0),
           'deduct', s.scheduled_value < 0) order by s.line_no), '[]'),
         coalesce(sum(case when s.scheduled_value < 0 then s.scheduled_value else b.billed end), 0)
    into lines, work_before
    from sov_lines s
    cross join lateral (select coalesce(sum(l.this_period), 0) billed from pay_app_lines l join pay_apps p on p.id = l.pay_app
                         where l.sov_line = s.id and p.status <> 'Returned') b
    left join lateral (select l.stored_to_date stored from pay_app_lines l where l.pay_app = last.id and l.sov_line = s.id) st on true
   where s.cc = p_cc;
  select coalesce(sum(amount_due), 0) into prev from pay_apps where cc = p_cc and kind = 'Progress' and status <> 'Returned';
  return jsonb_build_object(
    'allowed', true, 'cc', c.id, 'title', concat_ws(' · ', proj, ven), 'contractor', ven,
    'number', coalesce((select max(number) from pay_apps where cc = p_cc), 0) + 1,
    'period_to', to_char((date_trunc('month', current_date) - interval '1 day')::date, 'YYYY-MM-DD'),
    'retainage_pct', c.retainage_pct, 'work_before', work_before, 'previous_due', prev, 'lines', lines,
    'open', case when exists (select 1 from pay_apps where cc = p_cc and status in ('Submitted', 'Certified'))
                 then 'Pay application ' || (select id from pay_apps where cc = p_cc and status in ('Submitted', 'Certified') order by number desc limit 1)
                      || ' is still open. It has to be certified and approved, or sent back, before the next one.' end,
    'closed', case when c.status in ('Final accepted', 'Closed') then 'The work has been accepted; bill retainage with a retainage release.' end);
end $$;

-- Enter the pay application, file the document that came with it, and say who is next.
create or replace function submit_pay_app_upload(p_cc text, p_period_to date, p_lines jsonb, p_doc jsonb default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r jsonb; d jsonb; s jsonb;
begin
  if not capital_staff() then return refuse('capital.pay_app.submit', 'Only Construction staff enter pay applications.', p_cc); end if;
  if not exists (select 1 from construction_contracts where id = p_cc and org_id = current_org()) then
    return jsonb_build_object('allowed', false, 'reason', 'That contract is not in this district.');
  end if;
  -- The file is checked first, so a pay application is never entered with a file that did not arrive.
  if p_doc is not null and lower(p_doc ->> 'sha256') ~ '^[0-9a-f]{64}$' and to_regclass('storage.objects') is not null then
    declare path text := document_upload_path(lower(p_doc ->> 'sha256'), lower(p_doc ->> 'ext')); there boolean;
    begin
      execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into there using 'district-documents', path;
      if not coalesce(there, false) then return jsonb_build_object('allowed', false, 'reason', 'The file did not finish uploading. Try again.'); end if;
    end;
  end if;
  r := submit_pay_app(p_cc, p_period_to, p_lines);
  if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
  d := _uploaded_doc(p_doc, format('Pay application %s, %s', r ->> 'id', p_cc), 'pay_app',
                     jsonb_build_array(jsonb_build_object('kind', 'pay_app', 'id', r ->> 'id'),
                                       jsonb_build_object('kind', 'construction_contract', 'id', p_cc)));
  s := _pay_app_step(p_cc);
  return r || jsonb_build_object(
    'document', d -> 'id',
    'step', s - 'ids' - 'code' - 'period' - 'pay_app',
    'say', format('Pay application %s is in, for %s.', r ->> 'id', money_text((r ->> 'amount_due')::numeric))
           || coalesce(' ' || (s ->> 'step') || ' Waiting on ' || nullif(s ->> 'who', '') || '.', ''));
end $$;

-- ---------------------------------------------------------------- invoice
create sequence invoice_inbox_seq;
create table invoice_inbox (
  id            text primary key default ('IN-' || nextval('invoice_inbox_seq')),
  vendor        uuid not null references records(id),
  invoice_no    text not null,
  invoice_date  date,
  amount        numeric not null check (amount > 0),
  tax           numeric not null default 0,
  po            text references purchase_orders(id),
  document      uuid references documents(id),
  status        text not null default 'Waiting on Accounts Payable'
                check (status in ('Waiting on Accounts Payable', 'Entered', 'Sent back')),
  invoice       text references invoices(id),
  sent_by       uuid not null references people(id),
  sent_at       timestamptz not null default now(),
  decided_by    uuid references people(id),
  decided_at    timestamptz,
  reason        text
);
select _org_table('invoice_inbox');
create index on invoice_inbox (status);
revoke select, insert, update, delete on invoice_inbox from authenticated;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('finance.invoice_inbox', 'finance', 'An invoice was sent to Accounts Payable', false, '{inapp}',
   'An invoice was sent to Accounts Payable',
   '{sender} sent {vendor} invoice {invoice_no} ({amount}) to enter.', '#/business_office/invoices'),
  ('finance.invoice_inbox_answer', 'finance', 'An invoice you sent was entered or sent back', false, '{inapp}',
   'An invoice you sent was entered or sent back',
   '{vendor} invoice {invoice_no}: {status}.', '#/business_office/invoices')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t
 where t.topic in ('finance.invoice_inbox', 'finance.invoice_inbox_answer') on conflict do nothing;

-- Purchase orders the person may see: Accounts Payable, Business and Finance and Construction staff see the
-- vendor's open orders; anyone else, the orders of their own departments and the ones they asked for.
create or replace function _po_visible(p_po purchase_orders) returns boolean
language sql stable security definer set search_path = public as $$
  select person_rank(current_person_id(), dept_for('accounts_payable')) >= 1
      or app_staff('business_office', 'projects')
      or exists (select 1 from role_assignments ra where ra.person_id = current_person_id() and ra.department_id = p_po.department)
      or exists (select 1 from requisitions q where q.id = p_po.requisition and q.requested_by = current_person_id())
$$;
revoke all on function _po_visible(purchase_orders) from public, anon, authenticated;

-- The walk-through for an invoice read on the phone: which vendor it is, that vendor's open orders with what is
-- left on each and whether it has been received, the one that fits best, and who enters it.
create or replace function invoice_upload_form(p_vendor text default null, p_po text default null, p_invoice_no text default null,
                                               p_amount numeric default null, p_tax numeric default 0) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); ap text := dept_for('accounts_payable'); named purchase_orders; ven records;
  fits jsonb; orders jsonb; net numeric := p_amount - coalesce(p_tax, 0); dup text; may_enter boolean; ap_names jsonb; best text;
  tol_d numeric := coalesce(setting_num('ap_match_tolerance', 'dollars'), 0); tol_p numeric := coalesce(setting_num('ap_match_tolerance', 'percent'), 0);
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff can send in invoices.');
  end if;
  may_enter := person_rank(me, ap) >= 1;
  select * into named from purchase_orders where id = _po_id(p_po);
  if found and _po_visible(named) then
    select * into ven from records where id = named.vendor;
  else
    named := null;
    select coalesce(jsonb_agg(jsonb_build_object('key', f.key, 'name', f.name)), '[]') into fits from _vendor_fits(p_vendor) f;
    if jsonb_array_length(fits) = 1 then select * into ven from records where kind = 'vendor' and key = fits -> 0 ->> 'key'; end if;
  end if;
  if ven.id is not null then
    fits := jsonb_build_array(jsonb_build_object('key', ven.key, 'name', ven.name));
    with o as (
      select po.*, coalesce((select sum(i.amount - i.tax) from invoices i where i.po = po.id and i.status not in ('On hold', 'Possible duplicate')), 0)
             + coalesce((select sum(x.amount - x.tax) from invoice_inbox x where x.po = po.id and x.status = 'Waiting on Accounts Payable'), 0) invoiced
        from purchase_orders po
       where po.vendor = ven.id and po.status in ('Issued', 'Received') and _po_visible(po))
    select coalesce(jsonb_agg(jsonb_build_object(
             'id', o.id, 'department', coalesce((select u.name from org_units u where u.id = o.department), o.department),
             'amount', o.amount, 'invoiced', o.invoiced, 'left', o.amount - o.invoiced, 'received', o.status = 'Received',
             'named', o.id = named.id,
             'fit', case when net is null then null
                         when abs(net - (o.amount - o.invoiced)) <= greatest(tol_d, 0) or abs(net - (o.amount - o.invoiced)) <= (o.amount - o.invoiced) * tol_p / 100 then 'matches'
                         when net < o.amount - o.invoiced then 'under'
                         else 'over' end,
             'note', concat_ws(' ',
                       case when o.status = 'Received' then 'Received.' else 'Not received yet, so it waits on receiving.' end,
                       format('%s left of %s.', money_text(o.amount - o.invoiced), money_text(o.amount))))
             order by (o.id = named.id) desc, abs(coalesce(net, 0) - (o.amount - o.invoiced)), o.id), '[]')
      into orders from o;
    best := (select x ->> 'id' from jsonb_array_elements(orders) x
              order by (x ->> 'named')::boolean desc, (x ->> 'fit' = 'matches') desc limit 1);
    if p_invoice_no is not null and invoice_digits(p_invoice_no) <> '' then
      select i.id into dup from invoices i where i.vendor = ven.id and invoice_digits(i.invoice_no) = invoice_digits(p_invoice_no) limit 1;
    end if;
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('name', a.full_name, 'title', a.title)), '[]') into ap_names from _ap_people() a;
  return jsonb_build_object(
    'allowed', true, 'may_enter', may_enter,
    'vendors', coalesce(fits, '[]'), 'vendor_key', ven.key, 'vendor', ven.name,
    'orders', coalesce(orders, '[]'), 'best', best,
    'po_not_found', case when p_po is not null and named.id is null then format('No order %s that you can see.', coalesce(_po_id(p_po), p_po)) end,
    'duplicate', case when dup is not null then format('%s already has an invoice with this number (%s). Check before sending it again.', ven.name, dup) end,
    'next', case when may_enter then 'You enter it. K12 Stack matches it to the order and to what was received.'
                 else 'Accounts Payable enters it: ' || _who_words(ap_names) || '. You''ll see where it stands.' end);
end $$;

-- What comes next for an invoice in this status.
create or replace function _invoice_next(p_status text, p_po text) returns text language sql stable set search_path = public as $$
  select case p_status
    when 'Ready for approval' then 'The order, what was received and the invoice agree. Accounts Payable approves it next, then a payment run pays it.'
    when 'Waiting on receiving' then 'It waits until ' || coalesce(p_po, 'the order') || ' is marked received. Then Accounts Payable approves it.'
    when 'Match exception' then 'It does not match the order. Accounts Payable resolves it with the vendor or the department.'
    when 'Needs coding' then 'Accounts Payable chooses the account it is paid from.'
    when 'Possible duplicate' then 'It looks like one already entered. Accounts Payable checks it before anything is paid.'
    else 'Accounts Payable has it.' end
$$;
revoke all on function _invoice_next(text, text) from public, anon, authenticated;

-- Send in an invoice read on the phone. Accounts Payable staff enter it (enter_invoice, with its duplicate check and
-- three-way match). Anyone else sends it to Accounts Payable's inbox, matched to the order they chose.
create or replace function upload_invoice(p_vendor_key text, p_invoice_no text, p_invoice_date date, p_amount numeric,
                                          p_tax numeric default 0, p_po text default null, p_doc jsonb default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); ven records; po purchase_orders; r jsonb; d jsonb; iid text; ap_names jsonb; who uuid;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff can send in invoices.');
  end if;
  select * into ven from records where kind = 'vendor' and key = p_vendor_key;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Choose the vendor. If it is not in K12 Stack yet, Purchasing adds it first.'); end if;
  if nullif(trim(p_invoice_no), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Add the invoice number.'); end if;
  if coalesce(p_amount, 0) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Add the invoice total.'); end if;
  if p_po is not null then
    select * into po from purchase_orders where id = p_po;
    if not found or not _po_visible(po) then return jsonb_build_object('allowed', false, 'reason', 'That order is not one you can see.'); end if;
    if po.vendor <> ven.id then
      return jsonb_build_object('allowed', false, 'reason', 'That purchase order is with a different vendor. Check the vendor on the invoice, or choose the right order.');
    end if;
  end if;
  if p_doc is not null and lower(p_doc ->> 'sha256') ~ '^[0-9a-f]{64}$' and to_regclass('storage.objects') is not null then
    declare path text := document_upload_path(lower(p_doc ->> 'sha256'), lower(p_doc ->> 'ext')); there boolean;
    begin
      execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into there using 'district-documents', path;
      if not coalesce(there, false) then return jsonb_build_object('allowed', false, 'reason', 'The file did not finish uploading. Try again.'); end if;
    end;
  end if;

  if person_rank(me, dept_for('accounts_payable')) >= 1 then
    r := enter_invoice(ven.key, trim(p_invoice_no), p_invoice_date, p_amount, coalesce(p_tax, 0), p_po);
    if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
    d := _uploaded_doc(p_doc, format('%s invoice %s', ven.name, trim(p_invoice_no)), 'invoice',
                       jsonb_build_array(jsonb_build_object('kind', 'invoice', 'id', r ->> 'id'))
                       || case when p_po is null then '[]'::jsonb else jsonb_build_array(jsonb_build_object('kind', 'purchase_order', 'id', p_po)) end);
    return r || jsonb_build_object('document', d -> 'id', 'next', _invoice_next(r ->> 'status', p_po),
      'say', format('Entered %s invoice %s as %s: %s.', ven.name, trim(p_invoice_no), r ->> 'id', lower(r ->> 'status')));
  end if;

  insert into invoice_inbox (vendor, invoice_no, invoice_date, amount, tax, po, sent_by)
    values (ven.id, trim(p_invoice_no), p_invoice_date, p_amount, coalesce(p_tax, 0), p_po, me) returning id into iid;
  d := _uploaded_doc(p_doc, format('%s invoice %s', ven.name, trim(p_invoice_no)), 'invoice',
                     jsonb_build_array(jsonb_build_object('kind', 'invoice_inbox', 'id', iid))
                     || case when p_po is null then '[]'::jsonb else jsonb_build_array(jsonb_build_object('kind', 'purchase_order', 'id', p_po)) end);
  if d is not null and not coalesce((d ->> 'allowed')::boolean, false) then raise exception '%', d ->> 'reason'; end if;
  update invoice_inbox set document = (d ->> 'id')::uuid where id = iid;
  for who in select a.id from _ap_people() a where a.id <> me loop
    perform notify(who, 'finance.invoice_inbox', jsonb_build_object(
      'sender', (select full_name from people where id = me), 'vendor', ven.name, 'invoice_no', trim(p_invoice_no), 'amount', money_text(p_amount)));
  end loop;
  perform write_audit('finance.invoice.send', 'Allowed', format('%s %s %s', iid, ven.name, trim(p_invoice_no)));
  select coalesce(jsonb_agg(jsonb_build_object('name', a.full_name, 'title', a.title)), '[]') into ap_names from _ap_people() a where a.id <> me;
  return jsonb_build_object('allowed', true, 'id', iid, 'status', 'Sent to Accounts Payable', 'document', d -> 'id',
    'next', 'Waiting on ' || _who_words(ap_names) || ' to enter it' || coalesce(' against ' || p_po, '') || '. It is on their K12 Stack list.',
    'say', format('Sent %s invoice %s to Accounts Payable.', ven.name, trim(p_invoice_no)));
end $$;

-- Accounts Payable enters an invoice from the inbox. enter_invoice runs as them, with its duplicate check and match.
create or replace function enter_inbox_invoice(p_id text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); x invoice_inbox; ven records; r jsonb;
begin
  select * into x from invoice_inbox where id = p_id and org_id = current_org() for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That invoice is not in the inbox. Refresh the list to see what is waiting.'); end if;
  if x.status <> 'Waiting on Accounts Payable' then return jsonb_build_object('allowed', false, 'reason', format('%s was already %s. Nothing more is needed here.', p_id, lower(x.status))); end if;
  select * into ven from records where id = x.vendor;
  r := enter_invoice(ven.key, x.invoice_no, x.invoice_date, x.amount, x.tax, x.po);
  if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
  update invoice_inbox set status = 'Entered', invoice = r ->> 'id', decided_by = me, decided_at = now() where id = p_id;
  if x.document is not null then
    update documents set links = links || jsonb_build_array(jsonb_build_object('kind', 'invoice', 'id', r ->> 'id')) where id = x.document;
  end if;
  perform notify(x.sent_by, 'finance.invoice_inbox_answer', jsonb_build_object(
    'vendor', ven.name, 'invoice_no', x.invoice_no, 'status', 'entered as ' || (r ->> 'id') || ', ' || lower(r ->> 'status')));
  return r || jsonb_build_object('next', _invoice_next(r ->> 'status', x.po));
end $$;

-- Accounts Payable sends one back to whoever sent it, with the reason.
create or replace function return_inbox_invoice(p_id text, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); x invoice_inbox; ven text;
begin
  if me is null or person_rank(me, dept_for('accounts_payable')) < 1 then
    return refuse('finance.invoice.enter', 'Only Accounts Payable staff decide on the invoice inbox. Ask Accounts Payable to look at it.', p_id);
  end if;
  if nullif(trim(p_reason), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Say why it is going back. The sender sees the reason.'); end if;
  select * into x from invoice_inbox where id = p_id and org_id = current_org() for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That invoice is not in the inbox. Refresh the list to see what is waiting.'); end if;
  if x.status <> 'Waiting on Accounts Payable' then return jsonb_build_object('allowed', false, 'reason', format('%s was already %s. Nothing more is needed here.', p_id, lower(x.status))); end if;
  update invoice_inbox set status = 'Sent back', reason = left(trim(p_reason), 500), decided_by = me, decided_at = now() where id = p_id;
  ven := (select name from records where id = x.vendor);
  perform notify(x.sent_by, 'finance.invoice_inbox_answer', jsonb_build_object('vendor', ven, 'invoice_no', x.invoice_no, 'status', 'sent back'));
  perform write_audit('finance.invoice.send_back', 'Allowed', format('%s %s', p_id, left(trim(p_reason), 200)));
  return jsonb_build_object('allowed', true, 'id', p_id, 'status', 'Sent back');
end $$;

-- Accounts Payable's list: invoices sent in to enter. The sender never sees their own here.
create or replace function finance_invoice_inbox_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'Enter:' || x.id, 'Enter an invoice: ' || v.name || ' invoice ' || x.invoice_no,
         concat_ws(' · ', money_text(x.amount), x.po, 'Sent by ' || p.full_name),
         (greatest(coalesce(x.invoice_date, x.sent_at::date), x.sent_at::date) + coalesce(setting_num('prompt_pay_days'), 30)::int),
         '#/business_office/invoices'
    from invoice_inbox x join records v on v.id = x.vendor join people p on p.id = x.sent_by
   where x.org_id = current_org() and x.status = 'Waiting on Accounts Payable' and x.sent_by <> current_person_id()
     and person_rank(current_person_id(), dept_for('accounts_payable')) >= 1
$$;
revoke all on function finance_invoice_inbox_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'finance.invoice_inbox', 'finance', 'finance_invoice_inbox_todo(jsonb)', 'Invoices sent to Accounts Payable');

-- The card behind Enter: the order, what is left on it, whether it was received, and the duplicate check.
create or replace function finance_invoice_inbox_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := p_args ->> 'key'; x invoice_inbox; po purchase_orders; ven text; left_amt numeric; net numeric; dup text; reasons jsonb; rec jsonb;
  tol_d numeric := coalesce(setting_num('ap_match_tolerance', 'dollars'), 0); tol_p numeric := coalesce(setting_num('ap_match_tolerance', 'percent'), 0);
begin
  if split_part(k, ':', 1) <> 'Enter' then return null; end if;
  if person_rank(current_person_id(), dept_for('accounts_payable')) < 1 then return null; end if;
  select * into x from invoice_inbox where id = substr(k, 7) and org_id = current_org();
  if not found or x.status <> 'Waiting on Accounts Payable' or x.sent_by = current_person_id() then return null; end if;
  ven := (select name from records where id = x.vendor);
  net := x.amount - x.tax;
  select i.id into dup from invoices i where i.vendor = x.vendor
     and (i.amount = x.amount or (invoice_digits(i.invoice_no) <> '' and invoice_digits(i.invoice_no) = invoice_digits(x.invoice_no))) limit 1;
  if x.po is not null then
    select * into po from purchase_orders where id = x.po;
    left_amt := po.amount - coalesce((select sum(i.amount - i.tax) from invoices i where i.po = po.id and i.status not in ('On hold', 'Possible duplicate')), 0);
  end if;
  reasons := jsonb_build_array(
    case when x.po is null then jsonb_build_object('name', 'Purchase order', 'ok', null, 'text', 'Sent without an order. It needs coding, or an order, before it can be paid.')
         when abs(net - left_amt) <= tol_d or abs(net - left_amt) <= left_amt * tol_p / 100 or net <= left_amt
           then jsonb_build_object('name', 'Purchase order', 'ok', true, 'text', format('%s has %s left; this invoice is %s.', x.po, money_text(left_amt), money_text(net)))
         else jsonb_build_object('name', 'Purchase order', 'ok', false, 'text', format('%s has %s left; this invoice is %s, more than the order.', x.po, money_text(left_amt), money_text(net)),
                                 'fix', 'Enter it anyway and resolve the exception, or send it back.') end,
    case when x.po is null then jsonb_build_object('name', 'Received', 'ok', null, 'text', 'No order, so nothing to receive against.')
         when po.status = 'Received' then jsonb_build_object('name', 'Received', 'ok', true, 'text', 'The order was marked received.')
         else jsonb_build_object('name', 'Received', 'ok', null, 'text', 'The order is not marked received yet, so the invoice waits on receiving.') end,
    case when x.tax > 0 then jsonb_build_object('name', 'Sales tax', 'ok', false, 'text', format('Sales tax of %s was charged. The district is exempt.', money_text(x.tax)),
                                                'fix', 'Pay at the order price, or ask the vendor for a corrected invoice.')
         else jsonb_build_object('name', 'Sales tax', 'ok', true, 'text', 'No sales tax charged.') end,
    case when dup is not null then jsonb_build_object('name', 'Duplicate', 'ok', false, 'text', format('Looks like %s, already entered for %s.', dup, ven),
                                                      'fix', 'Check it before entering it.')
         else jsonb_build_object('name', 'Duplicate', 'ok', true, 'text', 'No invoice like it from ' || ven || '.') end);
  rec := _review_rec(reasons, 'Enter it', 'Enter it, and mind the note', 'Look before entering it');
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Invoice', ven || ' ' || x.invoice_no), jsonb_build_array('Amount', money_text(x.amount)),
                               jsonb_build_array('Order', coalesce(x.po, 'None')),
                               jsonb_build_array('Sent by', coalesce((select full_name from people where id = x.sent_by), 'Unknown'))),
    'rec', rec || jsonb_build_object('recommend', case when (rec ->> 'tone') = 'bad' then 'hold' else 'approve' end));
end $$;
revoke all on function finance_invoice_inbox_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'finance.invoice_inbox', 'finance', 'finance_invoice_inbox_review(jsonb)', 'An invoice sent to Accounts Payable');

-- ---------------------------------------------------------------- quote
-- The quote's vendor, matched to the district's vendors, before the requisition process opens with it.
create or replace function quote_upload_form(p_vendor text default null, p_amount numeric default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); fits jsonb;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 or person_rank(me) < 1 then
    return jsonb_build_object('allowed', false, 'reason', 'You need a department role to request a purchase. Ask whoever staffs your department to add you.');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('key', f.key, 'name', f.name)), '[]') into fits from _vendor_fits(p_vendor) f;
  return jsonb_build_object('allowed', true, 'vendors', fits,
    'vendor_key', case when jsonb_array_length(fits) = 1 then fits -> 0 ->> 'key' end,
    'next', case when jsonb_array_length(fits) = 0 and nullif(trim(p_vendor), '') is not null
                 then format('%s is not a vendor in K12 Stack yet. Choose another, or ask Purchasing to add it first.', trim(p_vendor))
                 else 'Next you choose the account and department. K12 Stack checks the contract, the competitive threshold and the budget before you send it.' end);
end $$;

-- A requisition built from a quote carries the quote: {"sha256", "ext"} of the file the phone stored. Anything else is dropped.
create or replace function _quote_fact(p_quote jsonb) returns jsonb language sql immutable set search_path = public as $$
  select case when jsonb_typeof(p_quote) = 'object' and lower(p_quote ->> 'sha256') ~ '^[0-9a-f]{64}$'
                   and lower(p_quote ->> 'ext') in ('pdf', 'png', 'jpg', 'jpeg', 'heic', 'webp')
              then jsonb_build_object('sha256', lower(p_quote ->> 'sha256'), 'ext', lower(p_quote ->> 'ext')) end
$$;
revoke all on function _quote_fact(jsonb) from public, anon, authenticated;

-- After submit_requisition: file the quote with the requisition, and say who approves it next.
create or replace function _requisition_sent(p_result jsonb, p_quote jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare q requisitions; d jsonb; names jsonb;
begin
  if p_result ->> 'id' is null then return p_result; end if;
  select * into q from requisitions where id = p_result ->> 'id';
  d := _uploaded_doc(_quote_fact(p_quote), format('Quote for %s, %s', q.id, left(q.title, 80)), 'quote',
                     jsonb_build_array(jsonb_build_object('kind', 'requisition', 'id', q.id)));
  if q.status = 'Pending approval' then
    select coalesce(jsonb_agg(jsonb_build_object('name', w.full_name, 'title', w.title)), '[]') into names
      from _who_may('procurement.po.approve', q.department, q.amount, array[q.requested_by]) w;
  end if;
  return p_result || jsonb_strip_nulls(jsonb_build_object(
    'document', d -> 'id',
    'next', case when q.status = 'Pending approval' then 'Waiting on ' || _who_words(names) || ' to approve it. Approving it issues the purchase order.' end));
end $$;
revoke all on function _requisition_sent(jsonb, jsonb) from public, anon, authenticated;

do $do$
declare def text := pg_get_functiondef('procurement_requisition_process(jsonb)'::regprocedure);
        old_f text := $s$'account_key', acct.key, 'department', dept));$s$;
        old_submit text := $s$return submit_requisition(f ->> 'title', dept, acct.key, ven.key, amt);$s$;
begin
  if position(old_f in def) = 0 or position(old_submit in def) = 0 then
    raise exception '0250: procurement_requisition_process is not the function this migration expects';
  end if;
  def := replace(def, old_f, $s$'account_key', acct.key, 'department', dept))
       || jsonb_strip_nulls(jsonb_build_object('quote', _quote_fact(f -> 'quote')));$s$);
  def := replace(def, old_submit, $s$return _requisition_sent(submit_requisition(f ->> 'title', dept, acct.key, ven.key, amt), f -> 'quote');$s$);
  execute def;
end $do$;

-- ---------------------------------------------------------------- a project manager's own step opens the upload
-- The pay application step that is the person's own ("enter") now carries a Decide that opens the upload screen.
do $do$
declare def text := pg_get_functiondef('_pay_app_step(text)'::regprocedure);
        old_dec text := $s$decide := case when not mine then null$s$;
begin
  if position(old_dec in def) = 0 then raise exception '0250: _pay_app_step is not the function this migration expects'; end if;
  def := replace(def, old_dec, $s$decide := case when not mine then null
                 when code = 'enter' and capital_staff() then jsonb_build_object('source', 'capital.pay_app_entry', 'key', 'Enter:' || c.id,
                        'title', 'Enter the pay application for ' || concat_ws(' · ', proj, ven), 'detail', 'Upload it, check the lines and send it')$s$);
  execute def;
end $do$;
revoke all on function _pay_app_step(text) from public, anon, authenticated;

select _hand_functions_to_app();
