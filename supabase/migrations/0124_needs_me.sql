-- 0124 UX-02: what needs me today.
--
-- needs_me() lists, for the signed-in person, what in Business and Finance is waiting on them: decisions they are
-- allowed to make (approvals, transfers, postings, releases, verifications, coding), exceptions they can resolve,
-- and unpaid invoices nearing the prompt-payment day. Each item says why and, where there is one, when it is due.
--
-- Every decision item passes check_authority for this person, with the same people barred as the decision itself
-- (whoever entered, requested, approved or created it), so nobody is shown work they may not decide. check_authority
-- writes nothing, so listing is not logged as a refusal.
--
-- The prompt-payment day comes from the district's prompt_pay_days setting (Tex. Gov't Code § 2251.021, as the
-- setting's basis records it: the district states whether 30 or 45 days applies to it). An invoice is due that many
-- days after the later of the invoice date and the date it was received.
--
-- finance_chief() says whether to keep the tile-first Overview: the chief over Accounts Payable or Purchasing, and
-- the superintendent, keep the tiles and get this list above them; everyone else gets the list.

create or replace function needs_me()
returns table (kind text, id text, title text, why text, due date, days_left int, link text)
language plpgsql stable security definer set search_path = public as $$
#variable_conflict use_column
declare me uuid := current_person_id(); ap text := dept_for('accounts_payable'); pu text := dept_for('purchasing');
        pp int := coalesce(setting_num('prompt_pay_days'), 30)::int;
begin
  if me is null then return; end if;
  return query
  select * from (
    -- Requisitions waiting for approval
    select 'Approve a requisition'::text, q.id, q.title,
           format('%s for %s. It passed the contract, procurement and budget checks.', to_char(q.amount, 'FM$999,999,990.00'), coalesce(v.name, 'no vendor')),
           null::date, null::int, 'requisitions'::text
      from requisitions q left join records v on v.id = q.vendor
     where q.status = 'Pending approval'
       and check_authority(me, 'procurement.po.approve', case when q.dept_approved_by is not null then 'purchasing' else q.department end, q.amount,
                           array_remove(array[q.requested_by, q.dept_approved_by], null)) is null
    union all
    -- Requisitions no coding rule covers
    select 'Code a requisition', q.id, q.title,
           format('No coding rule covers %s%s. Choose the account, and make it the rule if it should be.', coalesce(q.buy_category, 'it'),
                  case when q.buy_organization is null then '' else ' for ' || q.buy_organization end), null, null, 'requisitions'
      from requisitions q
     where q.status = 'Needs coding' and check_authority(me, 'finance.coding.save', ap, null, array[q.requested_by]) is null
    union all
    -- Invoices to approve, first or second
    select case i.status when 'Needs second approval' then 'Second approval' else 'Approve an invoice' end, i.id,
           format('%s invoice %s', v.name, i.invoice_no),
           format('%s. %s', to_char(coalesce(i.pay_amount, i.amount), 'FM$999,999,990.00'),
                  case i.status when 'Needs second approval' then 'It is at or over the amount that needs a second approver.' else 'The three-way match passed.' end),
           greatest(i.invoice_date, coalesce(i.received, i.invoice_date)) + pp, (greatest(i.invoice_date, coalesce(i.received, i.invoice_date)) + pp - current_date)::int,
           'accounts-payable'
      from invoices i join records v on v.id = i.vendor
     where (i.status = 'Ready for approval' and check_authority(me, 'finance.invoice.approve', ap, null, array_remove(array[i.entered_by], null)) is null)
        or (i.status = 'Needs second approval' and check_authority(me, 'finance.invoice.second_approve', ap, null, array_remove(array[i.entered_by, i.approved_by], null)) is null)
    union all
    -- Exceptions to resolve
    select 'Resolve an exception', i.id, format('%s invoice %s', v.name, i.invoice_no), coalesce(nullif(i.note, ''), i.status || '.'),
           greatest(i.invoice_date, coalesce(i.received, i.invoice_date)) + pp, (greatest(i.invoice_date, coalesce(i.received, i.invoice_date)) + pp - current_date)::int,
           'accounts-payable'
      from invoices i join records v on v.id = i.vendor
     where i.status in ('Match exception', 'Possible duplicate')
       and check_authority(me, 'finance.match.resolve', ap, null, array_remove(array[i.entered_by], null)) is null
    union all
    -- Unpaid invoices within ten days of the prompt-payment day, for whoever builds payment runs
    select 'Pay before it is late', i.id, format('%s invoice %s', v.name, i.invoice_no),
           format('Ready to pay and not in a run. Payment is due by %s under the district''s prompt-payment day.',
                  to_char(greatest(i.invoice_date, coalesce(i.received, i.invoice_date)) + pp, 'FMMonth FMDD')),
           greatest(i.invoice_date, coalesce(i.received, i.invoice_date)) + pp, (greatest(i.invoice_date, coalesce(i.received, i.invoice_date)) + pp - current_date)::int,
           'payment-runs'
      from invoices i join records v on v.id = i.vendor
     where i.status = 'Ready to pay' and i.run is null
       and greatest(i.invoice_date, coalesce(i.received, i.invoice_date)) + pp - current_date <= 10
       and check_authority(me, 'finance.payment_run.create', ap) is null
    union all
    -- Payment runs to release
    select 'Release a payment run', r.id, format('Payment run %s', r.id),
           format('%s to pay. Releasing it posts the payments.', to_char(r.total, 'FM$999,999,990.00')), r.run_date, (r.run_date - current_date)::int, 'payment-runs'
      from payment_runs r
     where r.status = 'Draft'
       and check_authority(me, 'finance.payment.release', ap, null, coalesce((
             select array_agg(distinct x) filter (where x is not null) from (
               select vv.created_by x from invoices iv join records vv on vv.id = iv.vendor where iv.run = r.id
               union select entered_by from invoices where run = r.id
               union select approved_by from invoices where run = r.id
               union select second_approved_by from invoices where run = r.id
               union select r.created_by) s), '{}')) is null
    union all
    -- Budget transfers to decide
    select 'Decide a budget transfer', b.id, format('Move %s', to_char(b.amount, 'FM$999,999,990.00')), coalesce(b.reason, ''), null, null, 'budget'
      from budget_transfers b
     where b.status = 'Requested' and check_authority(me, 'finance.budget.transfer', ap, b.amount, array[b.requested_by]) is null
    union all
    -- Journal entries to post
    select 'Post a journal entry', e.id, e.description, 'A draft entry waiting to be posted. You did not write it.', null, null, 'journal'
      from journal_entries e
     where e.status = 'Draft' and check_authority(me, 'finance.journal.post', ap, null, array_remove(array[e.created_by], null)) is null
    union all
    -- Vendor bank details to verify
    select 'Verify bank details', v.key, v.name,
           'New bank details are holding this vendor''s payments. Call the vendor at the number already on file to confirm them.', null, null, 'vendors'
      from vendor_bank_details d join records v on v.id = d.vendor
     where d.status = 'Entered'
       and check_authority(me, 'procurement.vendor.bank.verify', pu, null, array_remove(array[d.entered_by, v.created_by], null)) is null
  ) x (kind, id, title, why, due, days_left, link)
  order by x.days_left nulls last, x.kind, x.id;
end $$;
grant execute on function needs_me() to authenticated;

create or replace function finance_chief() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(current_level(), 0) = 5
      or current_person_id() in (chief_head_over(dept_for('accounts_payable')), chief_head_over(dept_for('purchasing')))
$$;
grant execute on function finance_chief() to authenticated;

select _hand_functions_to_app();
