-- UX-01 Buy without typing an account code (0123).
-- Run: core/tests/run.sh stacks/finance/tests/coding-rules.test.sql
--
-- Mike requests purchases in Maintenance. Tom: Maintenance, Clerk. Ana: Accounts Payable, Clerk. Ray: Specialist.
-- Tess: Manager.
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
set role authenticated;

-- ===== The rules =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(save_coding_rule('Maintenance supplies', null, null, 'SUP', 'Parts and supplies the maintenance shops use')),
  'A clerk cannot save a coding rule');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(save_coding_rule('Maintenance supplies', null, null, 'SUP', 'x')), 'Nor can someone outside Accounts Payable');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_coding_rule('Maintenance supplies', null, null, 'SUP', 'Parts and supplies the maintenance shops use')),
  'An Accounts Payable specialist saves a rule: maintenance supplies go to SUP');
select t_ok(t_allowed(save_coding_rule('Classroom supplies', 'Riverbend', null, 'INST', 'Riverbend''s instructional supplies')),
  'and one for one campus');
select t_ok(t_allowed(save_coding_rule('Classroom supplies', 'Riverbend', 'Title I', 'T1', 'Title I pays for Riverbend''s supplies when the plan names them')),
  'and a more specific one for a funding source');
select t_ok(not t_allowed(save_coding_rule('Office supplies', null, null, 'SUP', '  ')), 'A rule says why');
select t_ok(not t_allowed(save_coding_rule('Office supplies', null, null, 'NOPE', 'No such account')), 'and names an account that exists');

-- ===== Proposals =====
select t_ok((propose_account('maintenance supplies', 'Oakwood', 'Local')) ->> 'account' = 'SUP', 'A rule for any campus and any funding applies everywhere');
select t_ok((propose_account('Classroom supplies', 'Riverbend', 'Local')) ->> 'account' = 'INST', 'The campus rule applies to that campus');
select t_ok((propose_account('Classroom supplies', 'Riverbend', 'Title I')) ->> 'account' = 'T1', 'and the most specific rule wins');
select t_ok((propose_account('Classroom supplies', 'Riverbend', 'Title I')) ->> 'why' like 'Rule CR-%Title I pays%', 'The proposal says which rule chose it and why');
select t_ok((select bool_and((propose_account(c.category, c.organization, c.funding) ->> 'fasrg_ok')::boolean) from coding_rules c where c.active),
  'Every proposed account passes the state account code check');
select t_ok(not (propose_account('Classroom supplies', 'Oakwood', 'Local') ->> 'found')::boolean, 'A purchase no rule covers gets no account');
select t_ok((propose_account('Classroom supplies', 'Oakwood', 'Local')) ->> 'why' like 'There is no coding rule yet%', 'and says so, rather than guessing');

-- ===== A requester never types a code =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select submit_purchase_request('Filters for the Riverbend air handlers', 'maintenance', 'Maintenance supplies', 'Riverbend', 'Local', 'V-LONESTAR', 380) as r1 \gset
select t_ok(t_allowed(:'r1'::jsonb) and (:'r1'::jsonb ->> 'status') = 'Pending approval' and (:'r1'::jsonb ->> 'account') = 'SUP',
  'A request with a rule is coded by it and runs the usual checks');
select t_ok((select r.key from requisitions q join records r on r.id = q.account where q.id = :'r1'::jsonb ->> 'id') = 'SUP'
        and (select coding_rule from requisitions where id = :'r1'::jsonb ->> 'id') like 'CR-%', 'The requisition keeps the account and the rule that chose it');
select submit_purchase_request('Art paper for Oakwood', 'maintenance', 'Classroom supplies', 'Oakwood', 'Local', 'V-LONESTAR', 120) as r2 \gset
select t_ok((:'r2'::jsonb ->> 'status') = 'Needs coding' and (select account from requisitions where id = :'r2'::jsonb ->> 'id') is null,
  'A request no rule covers goes to finance to code, with no account guessed');
select :'r2'::jsonb ->> 'id' as rq2 \gset

-- ===== Finance codes it, and may make it the rule =====
select t_ok(not t_allowed(code_requisition(:'rq2', 'INST', true, null)), 'The requester cannot code their own request');
select set_config('request.jwt.claim.sub', :'RAY', false);
select code_requisition(:'rq2', 'INST', true, 'Oakwood buys classroom supplies from the instructional supplies line') as c \gset
select t_ok(t_allowed(:'c'::jsonb) and (:'c'::jsonb ->> 'status') = 'Pending approval', 'Accounts Payable codes it, and the checks run');
select t_ok((propose_account('Classroom supplies', 'Oakwood', 'Local')) ->> 'account' = 'INST', 'and Make this the rule means the next one is coded by itself');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((submit_purchase_request('More art paper', 'maintenance', 'Classroom supplies', 'Oakwood', 'Local', 'V-LONESTAR', 60)) ->> 'status' = 'Pending approval',
  'The next Oakwood classroom request is coded without finance');
reset role;
