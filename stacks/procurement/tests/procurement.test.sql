-- Procurement stack tests. Run: core/tests/run.sh stacks/procurement/tests/procurement.test.sql
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set PAUL '00000000-0000-0000-0000-000000000010'
set role authenticated;

-- ----- Requisition checks -----
select set_config('request.jwt.claim.sub', :'MIKE', false);
select submit_requisition('Replacement compressor for RTU-3, Riverbend', 'maintenance', 'SUP', 'V-COASTAL', 14850) as r \gset
select t_ok((:'r'::jsonb ->> 'status') = 'Pending approval', 'A purchase with no contract under the threshold goes to approval');
select (:'r'::jsonb ->> 'id') as req_mike \gset

select set_config('request.jwt.claim.sub', :'TOM', false);
select submit_requisition('Filters and belts', 'maintenance', 'SUP', 'V-LONESTAR', 1240) as r \gset
select t_ok((:'r'::jsonb ->> 'status') = 'Pending approval' and (:'r'::jsonb ->> 'note') like 'Under contract%', 'A purchase under a contract reuses the board award');
select (:'r'::jsonb ->> 'id') as req_small \gset
select t_ok((select contract is not null from requisitions where id = :'req_small'), 'The requisition is linked to its contract');

select submit_requisition('Supplies for the year', 'maintenance', 'SUP', 'V-LONESTAR', 60000) as r \gset
select t_ok((:'r'::jsonb ->> 'status') = 'Stopped: over contract limit', 'Over the contract''s remaining limit is stopped');
select t_ok((:'r'::jsonb ->> 'note') like '%$48,000.00 left%', 'The stop says how much is left');

select submit_requisition('Library tables', 'maintenance', 'SUP', 'V-OLDCO', 500) as r \gset
select t_ok((:'r'::jsonb ->> 'status') = 'Stopped: contract expired', 'An expired contract stops the purchase');

select submit_requisition('Classroom paper', 'maintenance', 'INST', 'V-GCPAPER', 5000) as r \gset
select t_ok((:'r'::jsonb ->> 'status') = 'Stopped: over budget', 'A general fund account can''t be overspent');

select submit_requisition('Chromebook carts', 'maintenance', 'T1', 'V-COASTAL', 21600) as r \gset
select t_ok((:'r'::jsonb ->> 'status') = 'Pending approval' and (:'r'::jsonb ->> 'note') like '%Federal Programs%', 'A grant account over budget warns and routes to Federal Programs');

select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(not t_allowed(submit_requisition('x', 'maintenance', 'SUP', 'V-COASTAL', 10)), 'A trustee can''t request purchases');
select t_ok((select count(*) from requisitions) = 0, 'A trustee can''t see requisitions');

-- ----- Approval issues the PO, and Finance reserves the budget -----
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(approve_requisition(:'req_mike')), 'No one approves their own requisition');
select set_config('request.jwt.claim.sub', :'DANA', false);
select approve_requisition(:'req_mike') as a \gset
select t_ok(t_allowed(:'a'::jsonb), 'Director approves; the PO is issued');
select (:'a'::jsonb ->> 'po') as po_mike \gset
select t_ok((select status from requisitions where id = :'req_mike') = 'PO issued', 'Requisition shows PO issued');
reset role;  -- the ledger is finance-only (0044); check what Finance posted as the server
select t_ok((select sum(amount) from ledger where source = :'po_mike' and kind = 'encumbrance') = 14850, 'Finance encumbered the PO from the event');
set role authenticated;
select t_ok((select count(*) from ledger) = 0, 'A director outside finance doesn''t see the general ledger');
select t_ok((select status from event_inbox i join events e on e.id = i.event_id where e.name = 'procurement.po.released' and i.stack = 'finance') = 'Handled', 'Finance''s inbox shows the event handled');
select t_ok(budget_available(t_rec('account_code','SUP')) = 150000 - 14850, 'Available budget drops by the encumbrance');
select t_ok((select string_agg(name, ' > ' order by depth desc) from event_trace((:'a'::jsonb ->> 'event')::bigint)) = 'procurement.requisition.submitted > procurement.po.released', 'The PO traces back to its requisition');

select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(approve_requisition(:'req_small')), 'Manager approves a small purchase under contract');
select t_ok(contract_left(t_rec('contract','K-2240')) = 48000 - 1240, 'The contract''s remaining limit goes down');

select set_config('request.jwt.claim.sub', :'TOM', false);
select (submit_requisition('Spring supplies', 'maintenance', 'SUP', 'V-LONESTAR', 30000)) ->> 'id' as req_big \gset
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(approve_requisition(:'req_big')), 'A $30,000 purchase is over the Manager''s limit');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(t_allowed(approve_requisition(:'req_big')), 'The Director approves it');

-- ----- The 12-month competitive threshold (TEC 44.031) -----
select set_config('request.jwt.claim.sub', :'TOM', false);
select submit_requisition('Second compressor', 'maintenance', 'SUP', 'V-COASTAL', 40000) as r \gset
select t_ok((:'r'::jsonb ->> 'status') = 'Held: procurement needed', 'Spending with a vendor that would reach the threshold in 12 months needs a procurement');
select t_ok((:'r'::jsonb ->> 'note') like '%district''s $50,000 threshold (CH(LOCAL))%' and (:'r'::jsonb ->> 'note') like '%$100,000 (Tex. Educ. Code § 44.031(a))%',
  'The hold names the district policy that applied and the state threshold beside it');
select t_ok((select (value #>> '{}')::numeric from settings where key = 'competitive_threshold') = 100000, 'The state competitive threshold is $100,000 (TEC 44.031(a), since Sept. 1, 2025)');
select t_ok((select basis from settings where key = 'board_threshold') like 'CH(LOCAL), the district%', 'The district threshold cites district policy, not the statute');

-- ----- Receiving -----
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(not t_allowed(receive_po(:'po_mike')), 'Whoever approved the order can''t receive it');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(receive_po(:'po_mike')), 'Staff outside the requesting department can''t receive it');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(receive_po(:'po_mike', 'Delivered to Riverbend')), 'Department staff receive the order');
select t_ok((select status from purchase_orders where id = :'po_mike') = 'Received', 'The PO shows received');
select t_ok(not t_allowed(receive_po(:'po_mike')), 'An order can''t be received twice');

-- ----- Contracts and inventory need Purchasing -----
select t_ok(not t_allowed(save_contract('K-9', 'V-COASTAL', 'HVAC parts', 'Invitation for bids', 100000, current_date, current_date + 365, 'MIN-2026-11-10 item 3')), 'Only Purchasing records contracts');
select t_ok(not t_allowed(set_inventory('P-FILTER', 'WH-MAIN', 99)), 'Only Purchasing adjusts inventory');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not t_allowed(save_contract('K-9', 'V-COASTAL', 'HVAC parts', 'Invitation for bids', 100000, current_date, current_date + 365, '')), 'A contract needs the board action behind its limit');
select t_ok(t_allowed(save_contract('K-9', 'V-COASTAL', 'HVAC parts', 'Invitation for bids', 100000, current_date, current_date + 365, 'MIN-2026-11-10 item 3')), 'The buyer records a board-approved contract');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((submit_requisition('Second compressor', 'maintenance', 'SUP', 'V-COASTAL', 40000)) ->> 'status' = 'Pending approval', 'Once a contract is in place the purchase can go ahead');

-- ----- Returning and denying a request (0086) -----
select (submit_requisition('Belts for the spring PM', 'maintenance', 'SUP', 'V-COASTAL', 900)) ->> 'id' as req_ret \gset
select t_ok(not t_allowed(decide_requisition(:'req_ret', 'Returned', 'Looks fine to me')), 'The requester can''t return or deny their own request');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(not t_allowed(decide_requisition(:'req_ret', 'Returned', '  ')), 'Returning a request needs a reason');
select t_ok(t_allowed(decide_requisition(:'req_ret', 'Returned', 'Quote is for the wrong belt size')), 'The approver returns it with a reason');
select t_ok((select status = 'Returned' and note = 'Quote is for the wrong belt size' from requisitions where id = :'req_ret'), 'The requester sees why');
select t_ok(not t_allowed(approve_requisition(:'req_ret')), 'A returned request can''t be approved until it comes back');
select t_ok(not t_allowed(resubmit_requisition(:'req_ret', 850)), 'Only the requester sends it again');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((resubmit_requisition(:'req_ret', 850)) ->> 'status' = 'Pending approval', 'The requester fixes it and the checks run again');
select t_ok((select amount from requisitions where id = :'req_ret') = 850, 'The corrected amount is saved');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(t_allowed(decide_requisition(:'req_ret', 'Denied', 'Not needed this year')), 'The approver can deny it');
select t_ok((select status from requisitions where id = :'req_ret') = 'Denied', 'It shows as denied');
select t_ok(not t_allowed(resubmit_requisition(:'req_ret')), 'A denied request can''t be sent again');
select t_ok(exists (select 1 from events where name = 'procurement.requisition.returned') and exists (select 1 from events where name = 'procurement.requisition.denied'), 'Returning and denying are announced as events');
