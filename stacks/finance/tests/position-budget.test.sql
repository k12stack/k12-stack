-- BF-17 Position budgeting (0128): positions reach this stack only as events from Human Resource.
-- Run: core/tests/run.sh stacks/finance/tests/position-budget.test.sql
--
-- Tess: Accounts Payable, Manager. Ray: Specialist. Tom: Maintenance, Clerk.
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set TOM  '00000000-0000-0000-0000-000000000011'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

-- ===== With Human Resource off, nothing arrives and nothing breaks =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((select count(*) from position_projection()) = 0, 'With Human Resource off there are no positions, and the projection still runs');
select t_ok(not exists (select 1 from pg_depend d join pg_proc p on p.oid = d.objid
                         where p.proname in ('position_projection', 'finance_on_position_saved', 'finance_on_pay_rate_approved')
                           and d.refobjid in ('positions'::regclass, 'pay_rates'::regclass)),
  'This stack''s functions do not depend on Human Resource''s tables');
select t_ok(position(' positions ' in (select prosrc from pg_proc where proname = 'position_projection')) = 0
        and position('pay_rates' in (select string_agg(prosrc, ' ') from pg_proc where proname in ('position_projection', 'finance_on_position_saved', 'finance_on_pay_rate_approved'))) = 0,
  'and never read them');
select t_ok(exists (select 1 from stack_relationships where from_app = 'hr' and to_app = 'business_office' and event = 'people.position.saved'),
  'The relationship is on the stack map');

-- ===== Human Resource announces positions; this stack listens =====
reset role;
insert into positions (code, title, fte, account, status) select 'T-1', 'Teacher, Grade 3', 1, id, 'Vacant' from records where key = 'INST';
select t_ok(exists (select 1 from events where name = 'people.position.saved' and payload ->> 'position' = 'T-1'), 'Saving a position in Human Resource announces it');
insert into positions (code, title, fte, account, status) select 'T-2', 'Teacher, Grade 4', 1, id, 'Vacant' from records where key = 'INST';
insert into positions (code, title, fte, account, status) select 'A-1', 'Instructional aide', 0.5, id, 'Vacant' from records where key = 'INST';
update positions set status = 'Filled' where code in ('T-1', 'A-1');
-- Human Resource approves pay rates (as approve_pay_rate announces them).
select _publish('people.pay_rate.approved', jsonb_build_object('position', 'T-1', 'annual_rate', 61500, 'effective', '2026-08-10'), null);
select _publish('people.pay_rate.approved', jsonb_build_object('position', 'A-1', 'contract_amount', 14200, 'effective', '2026-08-10'), null);
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((select status from position_budget where position = 'T-1') = 'Filled' and (select annual_rate from position_budget where position = 'T-1') = 61500,
  'A hire and its approved rate arrive by event');
select t_ok((select status from position_budget where position = 'T-2') = 'Vacant' and (select annual_rate from position_budget where position = 'T-2') is null,
  'A vacancy arrives with no rate');

-- ===== Finance estimates the vacancy and proposes a position =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(estimate_position_cost('T-2', 58000)), 'A specialist cannot estimate a position''s cost');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(estimate_position_cost('T-2', 58000)), 'A manager estimates the vacancy');
select t_ok(not t_allowed(estimate_position_cost('T-1', 1)), 'but not a position with an approved rate');
select save_position_proposal('Reading interventionist', 'INST', 1, 60000, 'Third-grade reading scores at Riverbend', null) as prop \gset
select t_ok(t_allowed(:'prop'::jsonb) and (:'prop'::jsonb ->> 'position') like 'PROP-%', 'and proposes a new position for next year, with a reason');
select t_ok(not t_allowed(save_position_proposal('x', 'INST', 1, 1, 'x', 'T-1')), 'A Human Resource position cannot be overwritten by a proposal');

-- ===== The projection =====
select t_ok((select filled = 2 and vacant = 1 and proposed = 1 and fte = 3.5 from position_projection() where account_key = 'INST'), 'Positions by account: filled, vacant, proposed and FTE');
select t_ok((select salaries from position_projection() where account_key = 'INST') = 61500 + 14200 + 58000 + 60000, 'Salaries are the rate of each position, summed');
select t_ok((select benefits is null and retirement is null and total = salaries and note like '%rate is not set%' from position_projection() where account_key = 'INST'),
  'With no district rate set, benefits and retirement are left out, and it says so');
reset role;
update settings set value = '9.5'::jsonb where key = 'position_benefit_rate';
update settings set value = '8.25'::jsonb where key = 'position_retirement_rate';
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((select benefits = round(193700 * 0.095, 2) and retirement = round(193700 * 0.0825, 2) and total = 193700 + round(193700 * 0.095, 2) + round(193700 * 0.0825, 2)
               from position_projection() where account_key = 'INST'), 'With the district''s rates, the projection is rate times positions, plus each rate');

-- ===== A position that leaves stops counting =====
reset role;
update positions set status = 'Closed' where code = 'A-1';
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((select filled from position_projection() where account_key = 'INST') = 1, 'A closed position drops out of the projection');

select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from position_projection()) = 0 and (select count(*) from position_budget) = 0, 'Someone outside finance sees no salaries');
reset role;
