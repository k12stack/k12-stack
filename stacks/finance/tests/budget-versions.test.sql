-- BF-16 Budget versions and development (0127).
-- Run: core/tests/run.sh stacks/finance/tests/budget-versions.test.sql
--
-- Pat is the principal at Riverbend. Ana: Accounts Payable, Clerk. Tess: Manager. Ray: Specialist. The CFO is the chief.
\set PAT  'b0000000-0000-0000-0000-0000000000a1'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select fiscal_year() as fy \gset

-- A campus with a principal, and two accounts in Riverbend's organization (101) beside the district's (999) ones.
insert into auth.users (id) values (:'PAT');
insert into people (id, auth_user_id, full_name, title, level) values (:'PAT', :'PAT', 'Pat Principal', 'Principal', 3);
insert into org_units (id, name, kind, reports_to, head_person, location)
  select 'campus_rbe', 'Riverbend Elementary', 'campus', 'supt', :'PAT', id from records where kind = 'location' and key = 'RBE';
insert into role_assignments (person_id, department_id, role, supervisor) values (:'PAT', 'campus_rbe', 'Principal', '00000000-0000-0000-0000-000000000003');

set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('199-11-6399.00-101', 'Riverbend instructional supplies', '199', '11', '6399', '101', '11', '00')), 'Riverbend has an instructional supplies line');
select t_ok(t_allowed(save_account_code('199-11-6411.00-101', 'Riverbend staff travel', '199', '11', '6411', '101', '11', '00')), 'and a travel line');
reset role;
insert into budget_lines (account, fiscal_year, amount)
  select id, :fy, x.a from records r join (values ('199-11-6399.00-101', 12000), ('199-11-6411.00-101', 3000)) x(k, a) on r.key = x.k;
set role authenticated;

-- ===== The organization map =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(save_budget_organization('101', 'Riverbend Elementary', 'RBE', null)), 'A specialist cannot map organizations');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(save_budget_organization('101', 'Riverbend Elementary', 'RBE', null)), 'A manager maps organization 101 to Riverbend');
select t_ok(not t_allowed(save_budget_organization('10', 'Bad', null, null)), 'An organization code is three digits');

-- ===== Starting a version =====
select start_budget(:fy + 1, 'adopted') as v1 \gset
select t_ok(t_allowed(:'v1'::jsonb), 'Finance starts next year''s budget from this year''s adopted budget');
select :'v1'::jsonb ->> 'id' as ver \gset
select t_ok((select sum(amount) from budget_version_lines where version = :'ver') = (select sum(amount) from budget_lines where fiscal_year = :fy),
  'Every adopted line is carried into the new version');
select t_ok(not t_allowed(start_budget(:fy + 1, 'adopted')), 'There is one working budget a year');
select t_ok(not t_allowed(start_budget(:fy + 2, 'guess')), 'A version starts from adopted, actuals or zero, nothing else');
select t_ok((select count(*) from budget_lines where fiscal_year = :fy + 1) = 0, 'Starting a version does not touch the adopted budget');

-- ===== A campus sees only its organization =====
reset role;
select count(*) as n101, sum(amount) filter (where account <> (select id from records where key = '199-11-6399.00-101')) as rest101
  from budget_version_lines where version = :'ver' and organization = '101' \gset
-- The adopted budget is counted by the test itself: a principal does not read budget_lines (0217).
select count(*) as nbl from budget_lines where fiscal_year = :fy \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select t_ok((select count(*) from budget_version_lines where version = :'ver') = :n101 and :n101 < :nbl
        and not exists (select 1 from budget_version_lines where version = :'ver' and organization <> '101'), 'The principal sees only Riverbend''s lines');
select t_ok(t_allowed(save_budget_request(:'ver', '199-11-6399.00-101', 14500, 'Two new reading intervention groups need leveled books')),
  'and asks for more on one of them, saying why');
select t_ok(not t_allowed(save_budget_request(:'ver', '199-11-6411.00-101', 3200, '  ')), 'A request needs a justification');
select t_ok(not t_allowed(save_budget_request(:'ver', 'LEGAL', 99999, 'More please')), 'A campus cannot ask for another organization''s line');
-- 0840: the ask used to write over the figure. It sits beside it now, and only a decision moves the budget.
select t_ok((select sum(amount) from budget_rollup(:'ver') where level = 'total') = 12000 + :rest101, 'The principal''s roll-up is Riverbend''s alone, and the ask has not moved it');
select t_ok((select starting = 12000 and asked = 14500 and amount = 12000 and requested_by = :'PAT' and requested_at is not null from budget_version_lines bl join records r on r.id = bl.account where bl.version = :'ver' and r.key = '199-11-6399.00-101'),
  'The line keeps where it started and what was asked, with who and when');
select t_ok(not t_allowed(recommend_budget_line(:'ver', '199-11-6399.00-101', 14500)) and not t_allowed(decide_budget_lines(:'ver', '[{"account": "199-11-6399.00-101", "as": "asked"}]')), 'A principal neither recommends nor decides');

-- ===== Recommended, then decided =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(recommend_budget_line(:'ver', '199-11-6399.00-101', 13500, 'One group this year')), 'Finance recommends an amount');
select t_ok((select amount = 12000 and recommended = 13500 and recommended_by = :'TESS' from budget_version_lines bl join records r on r.id = bl.account where bl.version = :'ver' and r.key = '199-11-6399.00-101'), 'which does not move the figure either');
select t_ok(not t_allowed(decide_budget_lines(:'ver', '[{"account": "199-11-6399.00-101", "as": "recommended"}]')), 'A manager does not decide');
select t_ok(not t_allowed(recommend_budget_line(:'ver', 'NOPE', 1)) and not t_allowed(recommend_budget_line(:'ver', '199-11-6399.00-101', -1)), 'A line that is not there, or an amount below zero, is refused');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok((decide_budget_lines(:'ver', '[{"account": "199-11-6399.00-101", "as": "recommended"}, {"account": "199-11-6411.00-101", "as": "asked"}]') ->> 'reason') like '%Nothing was decided%'
  and (select decided is null from budget_version_lines bl join records r on r.id = bl.account where bl.version = :'ver' and r.key = '199-11-6399.00-101'), 'One bad line, and none is decided');
select t_ok(t_allowed(decide_budget_lines(:'ver', '[{"account": "199-11-6399.00-101", "as": "recommended", "note": "Agreed"}, {"account": "199-11-6411.00-101", "as": "starting"}]')), 'The chief decides both');
select t_ok((select starting = 12000 and asked = 14500 and recommended = 13500 and decided = 13500 and amount = 13500 and decided_by = :'CFO' and decide_note = 'Agreed' from budget_version_lines bl join records r on r.id = bl.account where bl.version = :'ver' and r.key = '199-11-6399.00-101'), 'All four figures are kept, and the budget adds up the decision');
select t_ok(t_allowed(save_budget_request(:'ver', '199-11-6411.00-101', 5000, 'A second conference')) and not t_allowed(decide_budget_lines(:'ver', '[{"account": "199-11-6411.00-101", "as": "asked"}]')), 'The chief can ask too, and does not decide that one');

-- ===== Roll-up =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((select justification from budget_version_lines bl join records r on r.id = bl.account where bl.version = :'ver' and r.key = '199-11-6399.00-101') like 'Two new reading%',
  'Finance sees the request and its justification');
select t_ok(not exists (select 1 from (select level, sum(amount) s from budget_rollup(:'ver') where level <> 'total' group by level) x
                         where x.s <> (select amount from budget_rollup(:'ver') where level = 'total')),
  'Totals by fund, by function and by organization each equal the whole');
select t_ok((select amount from budget_rollup(:'ver') where level = 'total') = (select sum(amount) from budget_version_lines where version = :'ver'),
  'and the whole equals the lines');
select t_ok((select name from budget_rollup(:'ver') where level = 'organization' and key = '101') = 'Riverbend Elementary', 'Organizations roll up under their names');

-- ===== From actuals =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'BV-1', current_date - 2, 640, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as inv \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(approve_invoice(:'inv')), 'Something is spent this year');
-- Next year's working budget is locked, so another can be built for it from this year's actuals.
reset role;
update budget_versions set status = 'Locked' where id = :'ver';
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select start_budget(:fy + 1, 'actuals') ->> 'id' as ver3 \gset
select t_ok((select coalesce(sum(amount), 0) from budget_version_lines where version = :'ver3')
          = (select coalesce(sum(s.amount), 0) from (select distinct fund from journal_lines where fund is not null) f,
                    fund_operating_statement(f.fund, fiscal_year_start(:fy), fiscal_year_start(:fy + 1) - 1) s where s.account_key is not null),
  'Built from actuals, the version equals the operating statement for the year');
select t_ok((select amount from budget_version_lines bl join records r on r.id = bl.account where bl.version = :'ver3' and r.key = 'LEGAL') = 640,
  'line by line');
select t_ok(not t_allowed(save_budget_request(:'ver', 'LEGAL', 1, 'Late change')), 'A locked version takes no more requests');
reset role;
