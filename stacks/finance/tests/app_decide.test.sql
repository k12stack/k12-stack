-- The phone's decision card for finance asks (0227): a requisition's and an invoice's checks, and what they recommend.
-- Run: core/tests/run.sh stacks/finance/tests/app_decide.test.sql
\set DANA '00000000-0000-0000-0000-000000000005'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
set role authenticated;

-- A requisition waiting on Dana
select set_config('request.jwt.claim.sub', :'TOM', false);
select (submit_requisition('Condenser fan motors', 'maintenance', 'SUP', 'V-COASTAL', 12480)) ->> 'id' as ra \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select my_work_review('finance.needs_me', 'Approve a requisition:' || :'ra') as r \gset
select t_ok((:'r'::jsonb ->> 'allowed')::boolean, 'A requisition waiting on the approver opens its card');
select t_ok(jsonb_array_length(:'r'::jsonb #> '{review,rec,reasons}') >= 3, 'The card carries the stack''s own checks');
select t_ok(not exists (select 1 from jsonb_array_elements(:'r'::jsonb #> '{review,rec,reasons}') x where coalesce(x ->> 'name', '') = '' or coalesce(x ->> 'text', '') = ''),
            'Each check has a name and a sentence');
select t_ok(:'r'::jsonb #>> '{review,rec,recommend}' in ('approve', 'hold', 'decline'), 'The card says which decision the checks point to');
select t_ok(exists (select 1 from jsonb_array_elements(:'r'::jsonb #> '{review,facts}') f where f ->> 0 = 'Requisition' and f ->> 1 = :'ra'), 'The facts name the requisition');

-- The requester has no card: it is not waiting on him
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(my_work_review('finance.needs_me', 'Approve a requisition:' || :'ra')), 'The requester does not get the approver''s card');

-- Approving it runs the stack's own function, and the ask leaves the list
select set_config('request.jwt.claim.sub', :'DANA', false);
select (approve_requisition(:'ra')) ->> 'po' as po_a \gset
select t_ok(not t_allowed(my_work_review('finance.needs_me', 'Approve a requisition:' || :'ra')), 'Once approved, the card is gone');

-- An invoice ready for approval
select set_config('request.jwt.claim.sub', :'TOM', false);
select receive_po(:'po_a');
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-COASTAL', 'CH-5519', current_date - 10, 12480, 0, :'po_a')) ->> 'id' as inv \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select my_work_review('finance.needs_me', 'Approve an invoice:' || :'inv') as r \gset
select t_ok((:'r'::jsonb ->> 'allowed')::boolean and (:'r'::jsonb -> 'review') <> 'null'::jsonb, 'An invoice waiting on the manager opens its card');
select t_ok(exists (select 1 from jsonb_array_elements(:'r'::jsonb #> '{review,rec,reasons}') x where x ->> 'name' = 'Three-way match' and (x ->> 'ok')::boolean),
            'The invoice card shows the three-way match');
select t_ok(:'r'::jsonb #>> '{review,rec,recommend}' = 'approve', 'A clean invoice is recommended for approval');

-- An ask with no card yet still opens, with no checks
reset role;
select t_ok(finance_needs_review('{"key": "Code a requisition:REQ-NONE"}') is null, 'Other finance asks have no card yet');
select t_ok(finance_needs_review('{"key": "Approve a requisition:REQ-NONE"}') is null, 'A missing requisition has no card');
