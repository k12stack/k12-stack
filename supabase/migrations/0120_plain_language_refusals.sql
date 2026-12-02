-- 0120 UX-10: plain-language refusals.
--
-- Every refusal in the finance and procurement modules now says what happened, why, and what to do next, and, where
-- the action can be undone, how (void, reverse, reopen). Reasons that were built by gluing a status onto a key
-- ("PO-12 is Closed.") are now whole sentences from format().
--
-- No behaviour changes. Each function's current definition is read back, the old wording is replaced with the new,
-- and the function is recreated; a wording that is not found exactly stops the migration, so nothing is silently
-- skipped. stacks/finance/tests/refusals.test.sql checks every reason in both modules is at least two sentences.

do $$
declare r record; d text; f text; o oid;
begin
  create temp table _ux10 (n serial, fn text, old text, new text) on commit drop;
  insert into _ux10 (fn, old, new) values
    ($r$accrue_received_not_invoiced$r$, $r$'Only finance staff can see the year-end accrual.'$r$, $r$'Only finance staff can see the year-end accrual. Ask the business office if you need it.'$r$),
    ($r$close_fiscal_year$r$, $r$'Only finance staff can see what a year-end close would do.'$r$, $r$'Only finance staff can see what a year-end close would do. Ask the business office if you need it.'$r$),
    ($r$close_fiscal_year$r$, $r$'Fiscal year %s does not end until %s.'$r$, $r$'Fiscal year %s does not end until %s. Close it after that day, once every month is closed.'$r$),
    ($r$roll_open_purchase_orders$r$, $r$'Only finance staff can see open purchase orders at year end.'$r$, $r$'Only finance staff can see open purchase orders at year end. Ask the business office if you need it.'$r$),
    ($r$add_to_deposit$r$, $r$'%s is already in deposit %s.'$r$, $r$'%s is already in deposit %s. A receipt is banked once; take it out of that deposit first if it belongs in another.'$r$),
    ($r$add_to_deposit$r$, $r$'There is no receipt %s.'$r$, $r$'There is no receipt %s. Check the number on the Receipts screen.'$r$),
    ($r$add_to_deposit$r$, $r$'There is no deposit %s.'$r$, $r$'There is no deposit %s. Check the number on the Receipts screen.'$r$),
    ($r$add_to_deposit$r$, $r$'%s was voided and cannot be banked.'$r$, $r$'%s was voided, so there is no money to bank. Record a new receipt if the money did come in.'$r$),
    ($r$remove_from_deposit$r$, $r$'There is no receipt %s.'$r$, $r$'There is no receipt %s. Check the number on the Receipts screen.'$r$),
    ($r$remove_from_deposit$r$, $r$'%s is in deposit %s, which has been banked and posted.'$r$, $r$'%s is in deposit %s, which has been banked and posted, so it cannot come out. Reverse the deposit''s entry on the Journal screen if it was banked by mistake.'$r$),
    ($r$void_receipt$r$, $r$'There is no receipt %s.'$r$, $r$'There is no receipt %s. Check the number on the Receipts screen.'$r$),
    ($r$void_receipt$r$, $r$'%s was already voided.'$r$, $r$'%s was already voided. Nothing more is needed.'$r$),
    ($r$void_receipt$r$, $r$'Say why the receipt is being voided.'$r$, $r$'Voiding needs a reason. Say why the receipt is being voided; it stays on the record.'$r$),
    ($r$close_period$r$, $r$'That month is already closed.'$r$, $r$'That month is already closed. Reopen it on the General ledger screen, with the reason, if it has to change.'$r$),
    ($r$close_period$r$, $r$'Release or cancel the draft payment runs and decide the waiting budget transfers first.'$r$, $r$'The month cannot close while work is still waiting in it. Release or cancel the draft payment runs and decide the waiting budget transfers first.'$r$),
    ($r$close_period$r$, $r$'That month has not ended yet.'$r$, $r$'That month has not ended yet. Close it after its last day.'$r$),
    ($r$code_invoice$r$, $r$'Only Accounts Payable staff can code invoices.'$r$, $r$'Only Accounts Payable staff can code invoices. Send it to Accounts Payable to code.'$r$),
    ($r$code_invoice$r$, $r$p_invoice || ' doesn''t need coding.'$r$, $r$format('%s does not need coding. It already has an account, or it is past that step.', p_invoice)$r$),
    ($r$code_invoice$r$, $r$p_category || ' needs a purchase order (CH(LOCAL)).'$r$, $r$format('%s needs a purchase order (CH(LOCAL)). Ask the department to raise a requisition, then match this invoice to the order.', p_category)$r$),
    ($r$enter_invoice$r$, $r$p_category || ' needs a purchase order (CH(LOCAL)).'$r$, $r$format('%s needs a purchase order (CH(LOCAL)). Ask the department to raise a requisition, then match this invoice to the order.', p_category)$r$),
    ($r$enter_invoice$r$, $r$'Only Accounts Payable staff can enter invoices.'$r$, $r$'Only Accounts Payable staff can enter invoices. Send the invoice to Accounts Payable.'$r$),
    ($r$enter_invoice$r$, $r$'That PO is not with this vendor.'$r$, $r$'That purchase order is with a different vendor. Check the vendor on the invoice, or choose the right order.'$r$),
    ($r$create_journal_entry$r$, $r$'Say what the entry is for, so the next person reading the ledger knows.'$r$, $r$'The entry has no description. Say what it is for, so the next person reading the ledger knows.'$r$),
    ($r$create_journal_entry$r$, $r$'An entry needs at least two lines: something debited and something credited.'$r$, $r$'An entry needs at least two lines. Add something debited and something credited.'$r$),
    ($r$journal_unbalanced$r$, $r$'An entry needs at least two lines: something debited and something credited.'$r$, $r$'An entry needs at least two lines. Add something debited and something credited.'$r$),
    ($r$journal_unbalanced$r$, $r$'This entry has no lines.'$r$, $r$'This entry has no lines. Add what it debits and what it credits.'$r$),
    ($r$decide_budget_transfer$r$, $r$p_id || ' is ' || b.status || '.'$r$, $r$format('%s is %s, so it cannot be decided again. Ask for a new transfer if one is still needed.', p_id, b.status)$r$),
    ($r$decide_budget_transfer$r$, $r$'The account it comes from no longer has that much available.'$r$, $r$'The account it comes from no longer has that much available. Deny it, or ask the requester to ask for less.'$r$),
    ($r$decide_budget_transfer$r$, $r$'Say why it is denied.'$r$, $r$'A denial needs a reason. Say why, so the requester knows what to change.'$r$),
    ($r$decide_requisition$r$, $r$p_req || ' is ' || q.status || '.'$r$, $r$format('%s is %s, so there is nothing to decide. It is not waiting on anyone.', p_req, q.status)$r$),
    ($r$decide_requisition$r$, $r$'Say why, so the requester knows what to change.'$r$, $r$'A denial needs a reason. Say why, so the requester knows what to change.'$r$),
    ($r$approve_requisition$r$, $r$p_req || ' is ' || q.status || '.'$r$, $r$format('%s is %s, so it cannot be approved. Only a requisition waiting for approval can be.', p_req, q.status)$r$),
    ($r$approve_invoice$r$, $r$p_invoice || ' is ' || i.status || '.'$r$, $r$format('%s is %s, so it cannot be approved. Only an invoice waiting for approval can be.', p_invoice, i.status)$r$),
    ($r$release_invoice_hold$r$, $r$p_invoice || ' is ' || i.status || '.'$r$, $r$format('%s is %s, so there is no hold to release. Only an invoice on hold can be released.', p_invoice, i.status)$r$),
    ($r$resolve_invoice$r$, $r$p_invoice || ' is ' || i.status || '.'$r$, $r$format('%s is %s, so there is nothing to resolve. Only an invoice with an exception can be resolved.', p_invoice, i.status)$r$),
    ($r$resubmit_requisition$r$, $r$p_req || ' is ' || q.status || '.'$r$, $r$format('%s is %s, so it cannot be sent again. Only a requisition sent back to you can be.', p_req, q.status)$r$),
    ($r$resubmit_requisition$r$, $r$'Only the person who asked for it can send it again.'$r$, $r$'Only the person who asked for it can send it again. Ask them to send it, or start a new requisition.'$r$),
    ($r$resubmit_requisition$r$, $r$'The amount must be more than zero.'$r$, $r$'The amount is zero or less. Enter what the purchase will cost.'$r$),
    ($r$receive_po$r$, $r$p_po || ' is ' || lower(p.status) || '.'$r$, $r$format('%s is %s, so it cannot be received. Only an open order can be.', p_po, lower(p.status))$r$),
    ($r$receive_po$r$, $r$'Receiving needs "Receive deliveries".'$r$, $r$'Receiving needs the "Receive deliveries" permission. Ask whoever staffs your department to give it to you.'$r$),
    ($r$receive_po$r$, $r$'Only staff in the requesting department can receive this order.'$r$, $r$'Only staff in the requesting department can receive this order. Ask someone there to receive it.'$r$),
    ($r$receive_po$r$, $r$'The person who approved the order can''t also receive it.'$r$, $r$'The person who approved the order cannot also receive it. Ask someone else in the department to receive it.'$r$),
    ($r$release_payment_run$r$, $r$p_run || ' was already released.'$r$, $r$format('%s was already released. Void a payment on the Payment runs screen if one has to be taken back.', p_run)$r$),
    ($r$enter_vendor_bank_details$r$, $r$'An account is checking or savings.'$r$, $r$'That account type is not one the system knows. Choose checking or savings.'$r$),
    ($r$enter_vendor_bank_details$r$, $r$'Say which bank.'$r$, $r$'The bank is missing. Say which bank the account is at.'$r$),
    ($r$enter_vendor_bank_details$r$, $r$'There is no vendor %s.'$r$, $r$'There is no vendor %s. Check the number on the Vendors screen.'$r$),
    ($r$save_vendor_compliance$r$, $r$'There is no vendor %s.'$r$, $r$'There is no vendor %s. Check the number on the Vendors screen.'$r$),
    ($r$set_vendor_payment_method$r$, $r$'There is no vendor %s.'$r$, $r$'There is no vendor %s. Check the number on the Vendors screen.'$r$),
    ($r$import_bank_statement$r$, $r$'The statement has no lines.'$r$, $r$'The statement has no lines. Import the file again, or check that it is the right statement.'$r$),
    ($r$import_bank_statement$r$, $r$'%s has already been reconciled and signed for %s.'$r$, $r$'%s has already been reconciled and signed for %s. That statement is final; import the next one instead.'$r$),
    ($r$match_bank_line$r$, $r$'%s is not a cash movement on this bank account.'$r$, $r$'%s is not a cash movement on this bank account. Match the line to an entry that moved cash in this account.'$r$),
    ($r$match_bank_line$r$, $r$'There is no such statement line.'$r$, $r$'There is no such statement line. Open the statement again and choose the line from it.'$r$),
    ($r$match_bank_line$r$, $r$'That line is already matched to %s.'$r$, $r$'That line is already matched to %s. Unmatch it first, with the reason, if the match is wrong.'$r$),
    ($r$open_adjusting_period$r$, $r$'Fiscal year %s has not ended yet.'$r$, $r$'Fiscal year %s has not ended yet. The adjusting period opens after the year''s last day.'$r$),
    ($r$open_deposit$r$, $r$'Say the date the money goes to the bank.'$r$, $r$'The deposit has no date. Say the date the money goes to the bank.'$r$),
    ($r$post_journal_entry$r$, $r$'There is no entry %s.'$r$, $r$'There is no entry %s. Check the number on the Journal screen.'$r$),
    ($r$post_journal_entry$r$, $r$'%s is already %s.'$r$, $r$'%s is already %s, so it cannot be posted again. Reverse it on the Journal screen if it is wrong.'$r$),
    ($r$reverse_journal_entry$r$, $r$'There is no entry %s.'$r$, $r$'There is no entry %s. Check the number on the Journal screen.'$r$),
    ($r$reverse_journal_entry$r$, $r$'%s was already reversed by %s.'$r$, $r$'%s was already reversed by %s. Post a new entry if the books still need to change.'$r$),
    ($r$record_deposit$r$, $r$'The deposit has no receipts in it.'$r$, $r$'The deposit has no receipts in it. Add the receipts being banked first.'$r$),
    ($r$record_deposit$r$, $r$'%s was banked on %s and posted as %s.'$r$, $r$'%s was banked on %s and posted as %s. A deposit is banked once.'$r$),
    ($r$record_deposit$r$, $r$'There is no deposit %s.'$r$, $r$'There is no deposit %s. Check the number on the Receipts screen.'$r$),
    ($r$record_deposit$r$, $r$'%s cannot post. %s'$r$, $r$'%s cannot post, so the deposit cannot either. %s'$r$),
    ($r$reissue_payment$r$, $r$'%s is not a voided payment.'$r$, $r$'%s is not a voided payment. Only a voided payment can be reissued.'$r$),
    ($r$reissue_payment$r$, $r$'Invoice %s is not waiting to be paid.'$r$, $r$'Invoice %s is not waiting to be paid, so there is nothing to reissue. Check it on the Accounts payable screen.'$r$),
    ($r$reopen_fiscal_year$r$, $r$'Fiscal year %s is not closed.'$r$, $r$'Fiscal year %s is not closed. There is nothing to reopen.'$r$),
    ($r$reopen_period$r$, $r$'Say why it is being reopened.'$r$, $r$'Reopening needs a reason. Say why; it stays on the record.'$r$),
    ($r$reopen_period$r$, $r$'That month is not closed.'$r$, $r$'That month is not closed. There is nothing to reopen.'$r$),
    ($r$request_budget_transfer$r$, $r$'Only $%s is available in the account you are moving from.'$r$, $r$'Only $%s is available in the account you are moving from. Ask for that much or less, or move money from another account.'$r$),
    ($r$request_budget_transfer$r$, $r$'You need a department role to ask for a budget transfer.'$r$, $r$'You need a department role to ask for a budget transfer. Ask your department''s budget manager to request it.'$r$),
    ($r$request_budget_transfer$r$, $r$'Choose two different accounts.'$r$, $r$'The money would move from an account to itself. Choose two different accounts.'$r$),
    ($r$request_budget_transfer$r$, $r$'The amount must be more than zero.'$r$, $r$'The amount is zero or less. Enter how much to move.'$r$),
    ($r$request_budget_transfer$r$, $r$'Say why the money is needed.'$r$, $r$'The request has no reason. Say why the money is needed.'$r$),
    ($r$save_account_code$r$, $r$format('%s (%s)', bad ->> 'reason', bad ->> 'rule')$r$, $r$format('%s (%s). Fix the code and save it again.', bad ->> 'reason', bad ->> 'rule')$r$),
    ($r$save_bank_account$r$, $r$'A bank account needs a name and the bank it is at.'$r$, $r$'The account name or the bank is missing. Give the account a name and say which bank it is at.'$r$),
    ($r$save_contract$r$, $r$'A contract''s not-to-exceed amount needs the board action that approved it.'$r$, $r$'A contract''s not-to-exceed amount needs the board action that approved it. Add the board action, or leave the amount blank until the board approves it.'$r$),
    ($r$save_journal_template$r$, $r$'A recurring entry needs at least one line.'$r$, $r$'A recurring entry needs at least one line. Add the accounts it debits and credits.'$r$),
    ($r$save_receipt$r$, $r$'A receipt cannot be dated in the future.'$r$, $r$'A receipt cannot be dated in the future. Date it the day the money came in.'$r$),
    ($r$save_receipt$r$, $r$'Say who the money came from.'$r$, $r$'The receipt does not say who paid. Say who the money came from.'$r$),
    ($r$save_receipt$r$, $r$'There is no location %s.'$r$, $r$'There is no location %s. Choose a campus or department from the list.'$r$),
    ($r$save_receipt$r$, $r$'Say what the money was for.'$r$, $r$'The receipt does not say what the money was for. Say what it paid for.'$r$),
    ($r$save_vendor_compliance$r$, $r$'An item is On file, Missing or Not required.'$r$, $r$'That status is not one the system knows. Choose On file, Missing or Not required.'$r$),
    ($r$save_vendor_compliance$r$, $r$'The file holds four items: w9, insurance, conflict_disclosure and interested_parties.'$r$, $r$'That is not an item in the vendor file. The file holds four items: w9, insurance, conflict_disclosure and interested_parties.'$r$),
    ($r$set_board_threshold$r$, $r$'Changing the threshold changes board policy, so it needs a board action.'$r$, $r$'Changing the threshold changes board policy, so it needs a board action. Enter the board action that set the new amount.'$r$),
    ($r$set_board_threshold$r$, $r$'The threshold must be above $0 and no more than $100,000.'$r$, $r$'The threshold must be above $0 and no more than $100,000. Enter the amount the board adopted.'$r$),
    ($r$set_journal_template_active$r$, $r$'There is no recurring entry %s.'$r$, $r$'There is no recurring entry %s. Check the name under Recurring entries on the Journal screen.'$r$),
    ($r$set_role_limit$r$, $r$'No limit can exceed the board threshold.'$r$, $r$'No limit can exceed the board threshold. Set it at or below the threshold, or ask the board to change the threshold.'$r$),
    ($r$set_vendor_payment_method$r$, $r$'That remittance address is not an email address.'$r$, $r$'That remittance address is not an email address. Enter an address like ap@vendor.example, or leave it blank.'$r$),
    ($r$set_vendor_payment_method$r$, $r$'A vendor is paid by check, ACH or card.'$r$, $r$'That payment method is not one the system knows. Choose check, ACH or card.'$r$),
    ($r$sign_reconciliation$r$, $r$'%s has already been reconciled and signed.'$r$, $r$'%s has already been reconciled and signed. A signed reconciliation is final.'$r$),
    ($r$reconciliation_state$r$, $r$'There is no statement %s.'$r$, $r$'There is no statement %s. Check it on the Bank reconciliation screen.'$r$),
    ($r$submit_requisition$r$, $r$'You need a department role to request a purchase.'$r$, $r$'You need a department role to request a purchase. Ask whoever staffs your department to add you.'$r$),
    ($r$verify_vendor_bank_details$r$, $r$'%s''s bank details are already verified.'$r$, $r$'%s''s bank details are already verified. Nothing more is needed.'$r$),
    ($r$verify_vendor_bank_details$r$, $r$'%s has no bank details on record.'$r$, $r$'%s has no bank details on record. Enter them first; someone else then verifies them.'$r$),
    ($r$verify_vendor_bank_details$r$, $r$'Say how the vendor confirmed the details: who you spoke to, and the number you called from the vendor file.'$r$, $r$'Verifying needs a note. Say how the vendor confirmed the details: who you spoke to, and the number you called from the vendor file.'$r$),
    ($r$verify_vendor_compliance$r$, $r$'%s has no %s on record.'$r$, $r$'%s has no %s on record. Record it first; someone else then verifies it.'$r$),
    ($r$verify_vendor_compliance$r$, $r$'Only an item on file can be verified.'$r$, $r$'That item is not on file, so there is nothing to verify. Record it as on file first.'$r$),
    ($r$void_payment$r$, $r$'%s is already voided.'$r$, $r$'%s is already voided. Reissue it from the Payment runs screen if the vendor still needs paying.'$r$),
    ($r$void_payment$r$, $r$'There is no payment %s.'$r$, $r$'There is no payment %s. Check the number on the Payment runs screen.'$r$),
    ($r$roll_open_purchase_orders$r$, $r$'Fiscal year %s has not ended yet, so its open orders are not carried anywhere.'$r$, $r$'Fiscal year %s has not ended yet, so its open orders are not carried anywhere. Roll them after the year''s last day.'$r$),
    ($r$post_journal_entry$r$, $r$'The adjusting period for fiscal year %s is not open, so this adjusting entry cannot be posted.'$r$, $r$'The adjusting period for fiscal year %s is not open, so this adjusting entry cannot be posted. Open it on the Year end screen, or date the entry in an open month.'$r$)
;
  for f in select distinct x.fn from _ux10 x loop
    for o in select p.oid from pg_proc p join pg_namespace s on s.oid = p.pronamespace where s.nspname = 'public' and p.proname = f loop
      d := pg_get_functiondef(o);
      for r in select * from _ux10 x where x.fn = f order by x.n loop
        if position(r.old in d) = 0 then raise exception '0120: % does not contain %', f, r.old; end if;
        d := replace(d, r.old, r.new);
      end loop;
      execute d;
    end loop;
  end loop;
end $$;

select _hand_functions_to_app();
