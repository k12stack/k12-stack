-- BF-19 Budget amendments (0130). Law: Tex. Educ. Code § 44.006 (TEC-44/SOURCE.md). The district's CE(LOCAL) is not
-- supplied, so whether an amendment needs the board is marked by whoever prepares it.
-- Run: core/tests/run.sh stacks/finance/tests/budget-amendments.test.sql
--
-- Ana: Accounts Payable, Clerk. Tess: Manager. Ray: Specialist. The CFO is the chief over Accounts Payable.
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select fiscal_year() as fy \gset

set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('199-00-5749.00-999', 'Other local revenue', '199', '00', '5749', '999', '11', '00')), 'A revenue account');
select t_ok(t_allowed(save_account_code('199-11-6399.00-999', 'Instructional supplies', '199', '11', '6399', '999', '11', '00')), 'and an instructional supplies account');
reset role;
insert into budget_lines (account, fiscal_year, amount)
  select id, :fy, x.a from records r join (values ('199-00-5749.00-999', 10000), ('199-11-6399.00-999', 8000)) x(k, a) on r.key = x.k;
select (select amount from budget_lines b join records r on r.id = b.account where r.key = 'SUP' and b.fiscal_year = :fy) as sup0,
       (select amount from budget_lines b join records r on r.id = b.account where r.key = 'LEGAL' and b.fiscal_year = :fy) as legal0 \gset
set role authenticated;

-- ===== The setting is there and empty =====
select t_ok((select value from settings where key = 'amendment_needs_board') = 'null'::jsonb, 'amendment_needs_board is unset');

-- ===== A revenue-supported increase that needs the board =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(not t_allowed(prepare_budget_amendment(:fy, 'Amendment', 'Grant from the education foundation', true,
  '[{"account": "199-11-6399.00-999", "change": 2500}, {"account": "199-00-5749.00-999", "change": 2500}]')), 'A clerk cannot prepare an amendment');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(prepare_budget_amendment(:fy, 'Amendment', 'Grant', null, '[{"account": "SUP", "change": 1}]')),
  'Whoever prepares it says whether it needs the board');
select t_ok((prepare_budget_amendment(:fy, 'Amendment', 'Grant', true, '[{"account": "NOPE", "change": 1}]') ->> 'reason') like 'There is no account NOPE%',
  'An unknown account is refused');
select t_ok(not exists (select 1 from budget_amendments), 'and nothing is left behind');
select prepare_budget_amendment(:fy, 'Amendment', 'Grant from the education foundation for reading materials', true,
  '[{"account": "199-11-6399.00-999", "change": 2500}, {"account": "199-00-5749.00-999", "change": 2500}]') as p1 \gset
select :'p1'::jsonb ->> 'id' as a1 \gset
select t_ok(t_allowed(:'p1'::jsonb), 'Finance prepares an amendment marked as needing the board');
select t_ok((budget_amendment_effect(:'a1') ->> 'revenue_supported')::boolean and (budget_amendment_effect(:'a1') ->> 'from_fund_balance')::numeric = 0,
  'The increase is supported by revenue and takes nothing from fund balance');

select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(record_budget_amendment(:'a1', 'MIN item 4', current_date)), 'A manager cannot record it');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok((record_budget_amendment(:'a1') ->> 'reason') like '%moves no budget until the action is recorded%', 'Without the board action it is refused');
select t_ok((select amount from budget_lines b join records r on r.id = b.account where r.key = '199-11-6399.00-999' and b.fiscal_year = :fy) = 8000,
  'and the budget has not moved');
select t_ok(not t_allowed(record_budget_amendment(:'a1', 'MIN item 4', current_date + 1)), 'The board action is not in the future');
select t_ok(t_allowed(record_budget_amendment(:'a1', 'MIN item 4', current_date)), 'With the board action it is recorded');
select t_ok((select amount from budget_lines b join records r on r.id = b.account where r.key = '199-11-6399.00-999' and b.fiscal_year = :fy) = 10500
        and (select amount from budget_lines b join records r on r.id = b.account where r.key = '199-00-5749.00-999' and b.fiscal_year = :fy) = 12500,
  'and the budget moves by exactly the amendment');
select t_ok(not t_allowed(record_budget_amendment(:'a1', 'MIN item 4', current_date)), 'An amendment is recorded once');
select t_ok(exists (select 1 from events where name = 'finance.budget.amended' and payload ->> 'amendment' = :'a1'), 'It is announced');

-- ===== Not needing the board, and not by whoever prepared it =====
reset role;
insert into role_assignments (person_id, department_id, role, supervisor)
  select '00000000-0000-0000-0000-000000000013', department_id, 'Director', supervisor from role_assignments
   where person_id = '00000000-0000-0000-0000-000000000013' and department_id = dept_for('accounts_payable') limit 1
  on conflict do nothing;
update role_assignments set role = 'Director' where person_id = '00000000-0000-0000-0000-000000000013' and department_id = dept_for('accounts_payable');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select prepare_budget_amendment(:fy, 'Amendment', 'Move supplies money to legal', false,
  '[{"account": "SUP", "change": -100}, {"account": "LEGAL", "change": 100}]') ->> 'id' as a2 \gset
select t_ok((record_budget_amendment(:'a2') ->> 'reason') ilike '%own%', 'Whoever prepared it cannot record it');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(record_budget_amendment(:'a2')), 'One not needing the board is recorded without a board action');
select t_ok((select amount from budget_lines b join records r on r.id = b.account where r.key = 'SUP' and b.fiscal_year = :fy) = :sup0 - 100
        and (select amount from budget_lines b join records r on r.id = b.account where r.key = 'LEGAL' and b.fiscal_year = :fy) = :legal0 + 100,
  'and moves the budget');

-- ===== A decrease cannot take more than is left =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select prepare_budget_amendment(:fy, 'Amendment', 'Too big a cut', false, '[{"account": "SUP", "change": -999999999}]') ->> 'id' as a3 \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok((record_budget_amendment(:'a3') ->> 'reason') like 'A decrease is more than the line has left%', 'A cut deeper than the line is refused');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(withdraw_budget_amendment(:'a3', 'Entered in error')), 'and can be withdrawn');

-- ===== Within-function transfers behave as today =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select (request_budget_transfer('SUP', 'LEGAL', 50, 'Same function, a small move')) ->> 'id' as bt \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(decide_budget_transfer(:'bt', true, 'Approved')), 'A transfer is still decided by the budget office');
select t_ok((select amount from budget_lines b join records r on r.id = b.account where r.key = 'LEGAL' and b.fiscal_year = :fy) = :legal0 + 150,
  'and moves the budget at once, with no amendment');
reset role;
