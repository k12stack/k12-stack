-- 0254: Business and Finance on the phone, so nothing on its to-do list sends the person to the website
-- (Thomas, Dec 16: "Every module should not rely on going to the web.").
--
-- Two read functions give the phone what it needs for the two asks that take more than a yes or no:
--   requisition_coding_card(p_req)   Accounts Payable codes a requisition no rule covers: each account, with what
--                                    Finance's contract, procurement and budget checks would say if it were chosen.
--   invoice_exception_card(p_invoice) An invoice that failed the three-way match or looks like a duplicate: the
--                                    numbers side by side, the ways it can be resolved and what each one pays.
-- And finance_needs_review (0227) gets a card for three more asks: deciding a budget transfer, posting a journal entry
-- and building a payment run for invoices close to their prompt-payment day.
--
-- Every change still runs Finance's own function (code_requisition, resolve_invoice, decide_budget_transfer,
-- post_journal_entry, create_payment_run), each with its own authority check and separation of duties. These read
-- functions only answer whether the person could, so the phone shows the right buttons. Verifying a vendor's bank
-- details stays on the website by the owner's choice (Dec 16), and so does voiding a payment run.

-- ---------------------------------------------------------------- Coding a requisition
create or replace function requisition_coding_card(p_req text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); q requisitions; ap text := dept_for('accounts_payable'); may boolean;
        accounts jsonb; prop jsonb; suggested text; ven text; checks jsonb; rec jsonb;
begin
  if me is null or coalesce(current_level(), 6) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.');
  end if;
  select * into q from requisitions where id = p_req and org_id = current_org();
  if not found then
    return jsonb_build_object('allowed', false, 'reason', format('No requisition %s that you can code.', p_req));
  end if;
  may := check_authority(me, 'finance.coding.save', ap, null, array[q.requested_by]) is null;
  if not may then
    return jsonb_build_object('allowed', false, 'reason', format('No requisition %s that you can code.', p_req));
  end if;
  prop := propose_account(q.buy_category, q.buy_organization, q.buy_funding);
  -- The account other requisitions of the same kind were coded to most often, as a starting point.
  select a.key into suggested
    from requisitions o join records a on a.id = o.account
   where o.org_id = q.org_id and o.id <> q.id and o.account is not null
     and lower(coalesce(o.buy_category, '')) = lower(coalesce(q.buy_category, '-'))
   group by a.key order by count(*) desc, a.key limit 1;
  suggested := coalesce(prop ->> 'account', suggested);
  select coalesce(jsonb_agg(x order by (x ->> 'suggested')::boolean desc, (x ->> 'goes_on')::boolean desc, x ->> 'name'), '[]')
    into accounts
    from (select jsonb_build_object('key', a.key, 'name', a.name, 'status', c.status, 'note', c.note,
                   'goes_on', c.status = 'Pending approval',
                   'suggested', a.key is not distinct from suggested,
                   'state_ok', jsonb_array_length(coalesce(fasrg_check(a.data -> 'fasrg') -> 'refusals', '[]')) = 0) as x
            from records a cross join lateral requisition_checks(q.vendor, a.id, q.amount) c
           where a.kind = 'account_code' and a.org_id = q.org_id) s;
  ven := (select name from records where id = q.vendor);
  checks := jsonb_build_array(
    jsonb_build_object('name', 'Coding rule', 'ok', null, 'text', prop ->> 'why',
                       'fix', 'Choose the account. Make it the rule if the next one like it should go there too.'),
    case when q.status = 'Needs coding'
         then jsonb_build_object('name', 'Waiting', 'ok', null,
                'text', format('Asked for %s by %s. It waits on Accounts Payable until it has an account.',
                               to_char(q.created_at, 'FMMon FMDD'), coalesce((select full_name from people where id = q.requested_by), 'someone')))
         else jsonb_build_object('name', 'Status', 'ok', true, 'text', format('%s already has an account and is %s. You can still correct it before it is approved.', q.id, lower(q.status))) end,
    case when exists (select 1 from jsonb_array_elements(accounts) x where (x ->> 'goes_on')::boolean)
         then jsonb_build_object('name', 'Checks', 'ok', true, 'text', 'At least one account passes the contract, procurement and budget checks.')
         else jsonb_build_object('name', 'Checks', 'ok', false, 'text', 'No account passes the contract, procurement and budget checks for this vendor and amount.',
                                 'fix', 'Code it anyway to record the account. Purchasing or the budget owner has to clear what stops it.') end);
  rec := _review_rec(checks, 'Code it', 'Choose the account', 'Code it, and it will stay held');
  return jsonb_build_object('allowed', true, 'id', q.id, 'title', q.title, 'amount', q.amount, 'vendor', ven,
    'department', q.department, 'category', q.buy_category, 'organization', q.buy_organization, 'funding', q.buy_funding,
    'status', q.status, 'note', q.note,
    'requested_by', (select full_name from people where id = q.requested_by),
    'may_make_rule', q.buy_category is not null,
    'suggested', suggested,
    'accounts', accounts,
    'next', case when q.status = 'Needs coding'
              then jsonb_build_object('who', 'Accounts Payable', 'mine', true,
                     'text', 'Choose the account. The contract, procurement and budget checks run on it, and then it goes to its approver.')
              else jsonb_build_object('who', case when q.status = 'Pending approval' then 'Its approver' else 'Purchasing' end, 'mine', false,
                     'text', format('Coded to %s. It is %s.', coalesce((select name from records where id = q.account), 'an account'), lower(q.status))) end,
    'review', jsonb_build_object(
      'facts', jsonb_build_array(jsonb_build_array('Requisition', q.id), jsonb_build_array('Amount', money_text(q.amount)),
                                 jsonb_build_array('Vendor', coalesce(ven, 'None')),
                                 jsonb_build_array('What it buys', coalesce(q.buy_category, 'Not given')),
                                 jsonb_build_array('For', coalesce(q.buy_organization, q.department, 'Not given'))),
      'rec', rec));
end $$;
revoke all on function requisition_coding_card(text) from public, anon;
grant execute on function requisition_coding_card(text) to authenticated;

-- ---------------------------------------------------------------- Resolving an invoice exception
create or replace function invoice_exception_card(p_invoice text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); i invoices; p purchase_orders; ap text := dept_for('accounts_payable');
        ven text; dup invoices; net numeric; diff numeric; ways jsonb; checks jsonb; facts jsonb; rec jsonb; pick text;
        same_digits boolean;
begin
  if me is null or coalesce(current_level(), 6) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.');
  end if;
  select * into i from invoices where id = p_invoice and org_id = current_org();
  if not found or check_authority(me, 'finance.match.resolve', ap, null, array_remove(array[i.entered_by], null)) is not null then
    return jsonb_build_object('allowed', false, 'reason', format('No invoice %s that you can resolve.', p_invoice));
  end if;
  ven := (select name from records where id = i.vendor);
  if i.po is not null then select * into p from purchase_orders where id = i.po; end if;
  net := i.amount - coalesce(i.tax, 0);
  diff := net - p.amount;

  if i.status = 'Match exception' then
    ways := jsonb_build_array(
      jsonb_build_object('how', 'pay_po_price', 'label', 'Pay the PO price', 'amount', p.amount,
        'effect', format('Pays %s, the purchase order price. It goes to approval.', money_text(p.amount))),
      jsonb_build_object('how', 'accept_variance', 'label', 'Pay the invoice amount', 'amount', i.amount,
        'effect', format('Pays %s, what the vendor billed. It goes to approval.', money_text(i.amount))));
    pick := case when coalesce(i.tax, 0) > 0 or diff > 0 then 'pay_po_price' else 'accept_variance' end;
    checks := jsonb_build_array(
      jsonb_build_object('name', 'Three-way match', 'ok', null, 'text', coalesce(i.note, 'The invoice does not match its purchase order.'),
        'fix', case when coalesce(i.tax, 0) > 0 then 'Pay the PO price. The district does not pay sales tax.'
                    when diff > 0 then 'Pay the PO price, unless the vendor sent a change the district agreed to.'
                    else 'Pay the invoice amount. It is less than the order.' end),
      jsonb_build_object('name', 'Received', 'ok', p.status <> 'Issued',
        'text', case when p.status = 'Issued' then 'The order has not been received yet.'
                     else format('Received %s.', coalesce(to_char(p.received_at, 'FMMon FMDD'), 'on file')) end));
    facts := jsonb_build_array(jsonb_build_array('Invoice', ven || ' ' || i.invoice_no), jsonb_build_array('Billed', money_text(i.amount)),
                               jsonb_build_array('Order ' || i.po, money_text(p.amount)),
                               jsonb_build_array('Difference', money_text(abs(diff)) || case when diff > 0 then ' over' when diff < 0 then ' under' else '' end));
    if coalesce(i.tax, 0) > 0 then facts := facts || jsonb_build_array(jsonb_build_array('Sales tax', money_text(i.tax))); end if;
  elsif i.status = 'Possible duplicate' then
    select d.* into dup from invoices d
     where d.org_id = i.org_id and d.vendor = i.vendor and d.id <> i.id
       and (invoice_digits(d.invoice_no) = invoice_digits(i.invoice_no) or (d.amount = i.amount and d.invoice_date = i.invoice_date))
     order by (invoice_digits(d.invoice_no) = invoice_digits(i.invoice_no)) desc, d.created_at limit 1;
    same_digits := dup.id is not null and invoice_digits(dup.invoice_no) = invoice_digits(i.invoice_no);
    ways := jsonb_build_array(
      jsonb_build_object('how', 'not_duplicate', 'label', 'It is not a duplicate', 'amount', i.amount,
        'effect', 'Sends it through the three-way match like any new invoice.'));
    pick := case when same_digits and dup.amount = i.amount then 'hold' else 'not_duplicate' end;
    checks := jsonb_build_array(
      jsonb_build_object('name', 'Duplicate', 'ok', case when pick = 'hold' then false else null end,
        'text', case when dup.id is null then coalesce(i.note, 'It looks like another invoice from the same vendor.')
                     else format('%s is invoice %s for %s, dated %s, and is %s.', dup.id, dup.invoice_no, money_text(dup.amount),
                                 to_char(dup.invoice_date, 'FMMon FMDD'), lower(dup.status)) end,
        'fix', case when pick = 'hold' then 'Hold it as a duplicate so it is not paid twice.'
                    else 'Check with the vendor. If it is a separate bill, say it is not a duplicate.' end));
    facts := jsonb_build_array(jsonb_build_array('Invoice', ven || ' ' || i.invoice_no), jsonb_build_array('Billed', money_text(i.amount)),
                               jsonb_build_array('Dated', to_char(i.invoice_date, 'FMMon FMDD, YYYY')));
    if dup.id is not null then
      facts := facts || jsonb_build_array(jsonb_build_array('Looks like', dup.id || ' (' || dup.invoice_no || ', ' || money_text(dup.amount) || ')'));
    end if;
  else
    return jsonb_build_object('allowed', false, 'reason', format('%s is %s, so there is nothing to resolve.', p_invoice, lower(i.status)));
  end if;
  rec := _review_rec(checks, 'Resolve it', 'Resolve it', 'Resolve it');
  return jsonb_build_object('allowed', true, 'id', i.id, 'status', i.status, 'vendor', ven, 'invoice_no', i.invoice_no,
    'amount', i.amount, 'po', i.po, 'po_amount', p.amount, 'note', i.note, 'ways', ways, 'recommend', pick,
    'next', jsonb_build_object('who', 'Accounts Payable', 'mine', true,
              'text', case when i.status = 'Possible duplicate' then 'Decide whether it is a separate bill or the same one twice.'
                           else 'Decide what to pay. Then it goes to approval and into the next payment run.' end),
    'review', jsonb_build_object('facts', facts,
      'rec', rec || jsonb_build_object('verdict', case when pick = 'hold' then 'Hold it as a duplicate'
                                                       else (select w ->> 'label' from jsonb_array_elements(ways) w where w ->> 'how' = pick) end,
                                       'recommend', case when pick = 'hold' then 'hold' else 'approve' end)));
end $$;
revoke all on function invoice_exception_card(text) from public, anon;
grant execute on function invoice_exception_card(text) to authenticated;

-- ---------------------------------------------------------------- Three more cards behind a finance to-do
-- The 0227 card stays as it was for requisitions and invoices; this adds budget transfers, journal entries and the
-- prompt-payment nudge, and passes everything else to it.
alter function finance_needs_review(jsonb) rename to _finance_needs_review_0227;
revoke all on function _finance_needs_review_0227(jsonb) from public, anon, authenticated;

create or replace function finance_needs_review(p_args jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k text := p_args ->> 'key'; v_kind text; v_id text; b budget_transfers; e journal_entries; reasons jsonb; rec jsonb;
        avail numeric; fromn text; ton text; bad text; shut text; debits numeric; credits numeric; nlines int; ready int; total numeric;
        pp int := coalesce(setting_num('prompt_pay_days'), 30)::int; soonest date;
begin
  v_kind := split_part(k, ':', 1);
  v_id := substr(k, length(v_kind) + 2);
  if v_kind = 'Decide a budget transfer' then
    select * into b from budget_transfers where id = v_id;
    if not found then return null; end if;
    avail := budget_available(b.from_account, b.fiscal_year);
    fromn := (select name from records where id = b.from_account); ton := (select name from records where id = b.to_account);
    reasons := jsonb_build_array(
      case when b.amount > avail then jsonb_build_object('name', 'Budget', 'ok', false,
                  'text', format('%s has %s available, less than the %s asked for.', fromn, money_text(avail), money_text(b.amount)),
                  'fix', 'Deny it, or ask the requester to ask for less.')
           else jsonb_build_object('name', 'Budget', 'ok', true,
                  'text', format('%s has %s available. %s would be left after the move.', fromn, money_text(avail), money_text(avail - b.amount))) end,
      jsonb_build_object('name', 'Reason', 'ok', case when nullif(trim(b.reason), '') is null then null else true end,
                         'text', coalesce(nullif(trim(b.reason), ''), 'No reason was given.')));
    rec := _review_rec(reasons, 'Approve', 'Review, then decide', 'Deny it');
    return jsonb_build_object(
      'facts', jsonb_build_array(jsonb_build_array('Transfer', b.id), jsonb_build_array('Amount', money_text(b.amount)),
                                 jsonb_build_array('From', coalesce(fromn, '?')), jsonb_build_array('To', coalesce(ton, '?')),
                                 jsonb_build_array('Requested by', coalesce((select full_name from people where id = b.requested_by), 'Unknown'))),
      'rec', rec || jsonb_build_object('recommend', case when (rec ->> 'tone') = 'bad' then 'decline' else 'approve' end));
  elsif v_kind = 'Post a journal entry' then
    select * into e from journal_entries where id = v_id;
    if not found then return null; end if;
    select coalesce(sum(debit), 0), coalesce(sum(credit), 0), count(*) into debits, credits, nlines from journal_lines where entry = e.id;
    bad := journal_unbalanced(e.id);
    shut := case when e.adjusting then null else period_closed_reason(e.entry_date) end;
    reasons := jsonb_build_array(
      case when bad is null then jsonb_build_object('name', 'Balanced', 'ok', true, 'text', format('Debits and credits are both %s, and each fund balances.', money_text(debits)))
           else jsonb_build_object('name', 'Balanced', 'ok', false, 'text', bad, 'fix', 'Send it back to whoever wrote it to fix.') end,
      case when shut is null then jsonb_build_object('name', 'Period', 'ok', true, 'text', format('%s is in an open month.', to_char(e.entry_date, 'FMMon FMDD, YYYY')))
           else jsonb_build_object('name', 'Period', 'ok', false, 'text', shut) end,
      jsonb_build_object('name', 'Written by', 'ok', true,
                         'text', format('%s wrote it, so you are not posting your own entry.', coalesce((select full_name from people where id = e.created_by), 'Someone else'))));
    rec := _review_rec(reasons, 'Post it', 'Review, then post', 'Do not post it');
    return jsonb_build_object(
      'facts', jsonb_build_array(jsonb_build_array('Entry', e.id), jsonb_build_array('What', e.description),
                                 jsonb_build_array('Dated', to_char(e.entry_date, 'FMMon FMDD, YYYY')),
                                 jsonb_build_array('Lines', nlines::text), jsonb_build_array('Debits', money_text(debits)),
                                 jsonb_build_array('Credits', money_text(credits))),
      'rec', rec || jsonb_build_object('recommend', case when (rec ->> 'tone') = 'bad' then 'hold' else 'approve' end));
  elsif v_kind = 'Pay before it is late' then
    select count(*), coalesce(sum(coalesce(pay_amount, amount)), 0), min(greatest(invoice_date, coalesce(received, invoice_date)) + pp)
      into ready, total, soonest
      from invoices where org_id = current_org() and status = 'Ready to pay' and run is null;
    reasons := jsonb_build_array(
      case when ready = 0 then jsonb_build_object('name', 'Prompt payment', 'ok', true,
             'text', 'Every approved invoice is already in a payment run.')
           else jsonb_build_object('name', 'Prompt payment', 'ok', case when soonest < current_date then false else null end,
             'text', format('The soonest is due %s. Texas law gives the district 30 days to pay (Gov. Code 2251.021).', to_char(soonest, 'FMMon FMDD')),
             'fix', 'Build the run today, so it can be released in time.') end,
      jsonb_build_object('name', 'Ready to pay', 'ok', true,
        'text', format('%s approved invoice(s) totaling %s are ready and not in a run.', ready, money_text(total))));
    rec := _review_rec(reasons, 'Build the run', 'Build the run', 'Build the run today');
    return jsonb_build_object(
      'facts', jsonb_build_array(jsonb_build_array('Invoice', v_id), jsonb_build_array('Ready to pay', ready::text),
                                 jsonb_build_array('Total', money_text(total))),
      'rec', rec || jsonb_build_object('recommend', 'approve'));
  end if;
  return _finance_needs_review_0227(p_args);
end $$;
revoke all on function finance_needs_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'finance.needs_me', 'finance', 'finance_needs_review(jsonb)', 'Deciding a Business and Finance to-do');

select _hand_functions_to_app();
