-- 0840: filled, vacant and approved new positions go into next year's budget with benefits and retirement, the person sees what
-- changes first, and pressing it again never counts anyone twice.
-- Run: core/tests/run.sh stacks/finance/tests/positions_in_the_budget_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fc', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql security definer as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fc", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fc', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.acct(p text) returns uuid language sql security definer as $$ select id from records where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'account_code' and key = p $$;
create function pg_temp.line(p text) returns numeric language sql security definer as $$ select amount from budget_version_lines where version = current_setting('my.v') and account = pg_temp.acct(p) $$;
create function pg_temp.row_(j jsonb, p text) returns jsonb language sql as $$ select x from jsonb_array_elements(j -> 'rows') x where x ->> 'account' = p $$;
select set_config('my.v', (select id from budget_versions where kind = 'Working'), false);
select sum(amount) as total0 from budget_version_lines where version = current_setting('my.v') \gset

-- A person on the health plan: Human Resources holds 375 a month from the district for one of them, and 425 for another, who has children covered
insert into benefit_years (id, name, starts, ends, sign_up_from, sign_up_to, days_to_choose, words, opened_at) values
  ('be000000-0000-0000-0000-000000000001', 'This year', current_date - 100, current_date + 200, current_date - 150, current_date - 101, 30, 'I agree.', now()),
  ('be000000-0000-0000-0000-000000000002', 'Next year', current_date + 201, current_date + 565, current_date + 150, current_date + 180, 30, 'I agree.', null);
insert into benefit_plans (id, year, kind, name, follows) values ('be000000-0000-0000-0000-000000000011', 'be000000-0000-0000-0000-000000000001', 'Medical', 'Copay plan', null), ('be000000-0000-0000-0000-000000000012', 'be000000-0000-0000-0000-000000000002', 'Medical', 'Copay plan', 'be000000-0000-0000-0000-000000000011');
insert into benefit_prices (plan, covers, total, employee) values ('be000000-0000-0000-0000-000000000011', 'Employee only', 500, 125), ('be000000-0000-0000-0000-000000000011', 'Employee and children', 900, 475), ('be000000-0000-0000-0000-000000000012', 'Employee only', 550, 150), ('be000000-0000-0000-0000-000000000012', 'Employee and children', 950, 500);
create temp table picked as select x.person, row_number() over (order by p.code) as n from position_assignments x join positions p on p.id = x.position where p.code in ('T-RBE-102', 'T-RBE-103') and x.ends is null;
insert into benefit_choices (id, person, year, why, starts, status, decided_at) select ('be000000-0000-0000-0000-0000000001' || lpad(n::text, 2, '0'))::uuid, person, 'be000000-0000-0000-0000-000000000001', 'Sign-up', current_date - 100, 'Accepted', now() from picked;
insert into benefit_choice_lines (choice, kind, plan, covers, employee, district) values ('be000000-0000-0000-0000-000000000101', 'Medical', 'be000000-0000-0000-0000-000000000011', 'Employee only', 125, 375), ('be000000-0000-0000-0000-000000000102', 'Medical', 'be000000-0000-0000-0000-000000000011', 'Employee and children', 475, 425);
-- Everyone else in that pay account has no choice yet, and the fiscal year starts inside one of those plan years
select case when fiscal_year_start(fiscal_year() + 1) > current_date + 200 then 2 else 1 end as which \gset
select case :which when 2 then 4800 else 4500 end as one_, case :which when 2 then 5400 else 5100 end as kids \gset

-- ===== Who may =====
set role authenticated;
select pg_temp.as_('bo_ap_clerk');
select t_ok(not t_allowed(look_at_positions_in_budget(current_setting('my.v'))), 'A clerk does not put positions into the budget');
select pg_temp.as_('hr_director');
select t_ok(not t_allowed(look_at_positions_in_budget(current_setting('my.v'))) and (select count(*) = 0 from budget_position_lines), 'nor does Human Resources');

-- ===== Looking changes nothing =====
select pg_temp.as_('bo_ap_manager');
select look_at_positions_in_budget(current_setting('my.v')) as look \gset
select t_ok(t_allowed(:'look'::jsonb) and :'look'::jsonb ->> 'basis' = 'flat', 'Finance looks, and Human Resources answers with flat benefit costs in the same press');
reset role;
select t_ok((select sum(amount) from budget_version_lines where version = current_setting('my.v')) = :total0 and not exists (select 1 from budget_position_lines), 'Looking moves nothing');
select t_ok((select count(*) = 1 from events where name = 'people.position_costs.sent') and not exists (select 1 from events e, people p where e.name = 'people.position_costs.sent' and e.payload::text like '%' || p.full_name || '%'), 'No one''s name goes to Finance');
select t_ok((select status = 'Handled' from event_inbox i join events e on e.id = i.event_id where e.name = 'people.position_costs.sent' and i.stack = 'finance'), 'The answer was taken in');
select t_ok((select each_ = round((:one_ + :kids) / 2.0, 2) and chose = 2 and jsonb_array_length(plans) = 1 from benefit_cost_notices), 'The average is worked out from what the district pays for each person, at the price of the plan year the budget starts in');
select t_ok((:'look'::jsonb ->> 'new_waiting')::int = 1 and (pg_temp.row_(:'look', 'SAL-TCH') ->> 'new')::int = 0, 'A position finance only proposed waits for a decision, so it is not counted');
select t_ok((pg_temp.row_(:'look', 'SAL-TCH') ->> 'pay')::numeric = (select sum(annual_rate) from position_budget where account = pg_temp.acct('SAL-TCH') and status in ('Filled', 'Vacant')), 'Pay is each position''s yearly rate');
select t_ok((pg_temp.row_(:'look', 'BEN-TCH') ->> 'retirement')::numeric = round((pg_temp.row_(:'look', 'SAL-TCH') ->> 'pay')::numeric * 0.08, 2), 'Retirement is the district''s own percent, on the benefit account beside the pay');
-- The two who chose, the average for each full-time person who has not, and the average for each empty full-time position
select t_ok((pg_temp.row_(:'look', 'BEN-TCH') ->> 'benefits')::numeric = :one_ + :kids + round((:one_ + :kids) / 2.0, 2) * ((select count(*) from position_budget where account = pg_temp.acct('SAL-TCH') and status in ('Filled', 'Vacant') and fte = 1) - 2), 'Benefits are flat amounts for people, not a share of pay');

-- ===== The proposal is decided by someone else =====
set role authenticated;
select pg_temp.as_('bo_ap_manager');
select position as prop from position_budget where status = 'Proposed' \gset
select t_ok(not t_allowed(decide_position_proposal(:'prop', true)), 'The manager who proposed a position does not approve it');
select pg_temp.as_('bo_finance_chief');
select t_ok(not t_allowed(decide_position_proposal(:'prop', false)) and t_allowed(decide_position_proposal(:'prop', true)), 'The finance chief does, and a no needs a reason');

-- ===== What was shown is what goes in =====
select pg_temp.as_('bo_ap_manager');
select t_ok((put_positions_in_budget(current_setting('my.v'), 'flat', null, '{}', :'look'::jsonb ->> 'mark') ->> 'reason') like '%changed since you looked%', 'An approval since then means looking again');
select look_at_positions_in_budget(current_setting('my.v')) as look \gset
select t_ok((pg_temp.row_(:'look', 'SAL-TCH') ->> 'new')::int = 1, 'The approved position is counted now');
select put_positions_in_budget(current_setting('my.v'), 'flat', null, '{}', :'look'::jsonb ->> 'mark') as r \gset
select t_ok(t_allowed(:'r'::jsonb) and (:'r'::jsonb ->> 'changed')::int >= 4, 'Accepted, and it says how many lines changed');
reset role;
select t_ok(pg_temp.line('SAL-TCH') = (pg_temp.row_(:'look', 'SAL-TCH') ->> 'after')::numeric and (select sum(amount) from budget_version_lines where version = current_setting('my.v')) = :total0 + (:'look'::jsonb ->> 'after')::numeric - (:'look'::jsonb ->> 'before')::numeric, 'The lines hold what was shown, and nothing else moved');
select pg_temp.line('SAL-TCH') as teachers, pg_temp.line('BEN-TCH') as bens \gset

-- ===== Again, and again after a change =====
set role authenticated;
select pg_temp.as_('bo_ap_manager');
select look_at_positions_in_budget(current_setting('my.v')) as look \gset
select t_ok((:'look'::jsonb ->> 'before')::numeric = (:'look'::jsonb ->> 'after')::numeric, 'Looking again shows no difference');
select t_ok((put_positions_in_budget(current_setting('my.v'), 'flat', null, '{}', :'look'::jsonb ->> 'mark') ->> 'changed')::int = 0 and pg_temp.line('SAL-TCH') = :teachers and pg_temp.line('BEN-TCH') = :bens, 'and putting them in again counts no one twice');
select t_ok(t_allowed(estimate_position_cost('T-RBE-105', 60000)), 'A vacancy gets an estimate');
select look_at_positions_in_budget(current_setting('my.v')) as look \gset
select t_ok(t_allowed(put_positions_in_budget(current_setting('my.v'), 'flat', null, '{}', :'look'::jsonb ->> 'mark')) and pg_temp.line('SAL-TCH') = :teachers + 60000 and pg_temp.line('BEN-TCH') = :bens + 4800, 'Only the difference goes in, with its retirement');

-- ===== A change of hand stays on top =====
select pg_temp.as_('bo_finance_chief');
select t_ok(t_allowed(decide_budget_lines(current_setting('my.v'), jsonb_build_array(jsonb_build_object('account', 'SAL-TCH', 'as', 'amount', 'amount', :teachers + 60000 + 5000, 'note', 'Stipends')))), 'The chief adds stipends to the line by hand');
select pg_temp.as_('bo_ap_manager');
select look_at_positions_in_budget(current_setting('my.v')) as look \gset
select t_ok((pg_temp.row_(:'look', 'SAL-TCH') ->> 'after')::numeric = :teachers + 65000, 'and putting positions in again keeps them');

-- ===== A line carried over from this year =====
reset role;
update budget_version_lines set starting = 400000, amount = 400000 where version = current_setting('my.v') and account = pg_temp.acct('CONTR');
update position_budget set account = pg_temp.acct('CONTR') where position in ('T-LMS-201', 'T-LMS-202');
update position_budget set annual_rate = null, rate_source = null where position = 'T-LMS-202';
set role authenticated;
select pg_temp.as_('bo_ap_manager');
select look_at_positions_in_budget(current_setting('my.v'), null, null, '{}', false) as look \gset
select t_ok(pg_temp.row_(:'look', 'CONTR') ->> 'how' = 'leave' and pg_temp.row_(:'look', 'CONTR') ->> 'note' like '%no yearly pay yet%', 'A line whose pay is not all known is left alone unless Finance says otherwise');
select look_at_positions_in_budget(current_setting('my.v'), null, null, '{"CONTR": "replace"}', false) as repl, look_at_positions_in_budget(current_setting('my.v'), null, null, '{"CONTR": "beside"}', false) as bes \gset
select t_ok((pg_temp.row_(:'repl', 'CONTR') ->> 'after')::numeric = 67900 and (pg_temp.row_(:'bes', 'CONTR') ->> 'after')::numeric = 467900, 'Positions take the place of what was carried over, or go beside it, line by line');
select t_ok(t_allowed(put_positions_in_budget(current_setting('my.v'), null, null, '{"CONTR": "replace"}', :'repl'::jsonb ->> 'mark')) and pg_temp.line('CONTR') = 67900, 'as Finance chose');

-- ===== Proposed: it goes along and still counts once =====
select propose_budget(current_setting('my.v')) ->> 'id' as p \gset
select set_config('my.old', current_setting('my.v'), false), set_config('my.v', :'p', false);
select look_at_positions_in_budget(:'p', null, null, '{}', false) as look \gset
select t_ok((:'look'::jsonb ->> 'before')::numeric = (:'look'::jsonb ->> 'after')::numeric, 'In the proposed budget the positions are already there');
select t_ok(not t_allowed(look_at_positions_in_budget(current_setting('my.old'))), 'and the locked version takes no more');
select t_ok(t_allowed(take_positions_out_of_budget(:'p')) and pg_temp.line('CONTR') = 400000 and pg_temp.line('BEN-TCH') = 0 and pg_temp.line('SAL-TCH') = 5000, 'They can all come out again, leaving what was changed by hand');
select t_ok(not t_allowed(take_positions_out_of_budget(:'p')), 'once');

-- ===== A percent, when the district wants it =====
reset role;
update settings set value = '10' where key = 'position_benefit_rate';
set role authenticated;
select pg_temp.as_('bo_ap_manager');
select look_at_positions_in_budget(:'p', 'percent', null, '{}', false) as pc, look_at_positions_in_budget(:'p', 'both', null, '{}', false) as bo, look_at_positions_in_budget(:'p', 'flat', null, '{}', false) as fl \gset
select t_ok((pg_temp.row_(:'pc', 'BEN-TCH') ->> 'benefits')::numeric = round((pg_temp.row_(:'pc', 'SAL-TCH') ->> 'pay')::numeric * 0.10, 2) and (pg_temp.row_(:'bo', 'BEN-TCH') ->> 'benefits')::numeric = (pg_temp.row_(:'pc', 'BEN-TCH') ->> 'benefits')::numeric + (pg_temp.row_(:'fl', 'BEN-TCH') ->> 'benefits')::numeric, 'By percent, by flat amounts, or both');
select t_ok(t_allowed(close_position_proposal(:'prop')) and not t_allowed(close_position_proposal(:'prop')), 'When Human Resources makes the position, the proposal steps aside once');
select look_at_positions_in_budget(:'p', 'flat', null, '{}', false) as look \gset
select t_ok((pg_temp.row_(:'look', 'SAL-TCH') ->> 'new')::int = 0, 'and is not paid for twice');
reset role;

-- ===== Human Resources is off =====
delete from org_stacks where org_id = 'a0000000-0000-0000-0000-000000000001' and stack_id = 'people';
delete from benefit_cost_notices;
set role authenticated;
select pg_temp.as_('bo_ap_manager');
select look_at_positions_in_budget(:'p') as look \gset
select t_ok(t_allowed(:'look'::jsonb) and :'look'::jsonb ->> 'basis' = 'percent', 'With Human Resources off it still works, with the district''s percent');
select t_ok(not exists (select 1 from budget_position_lines where version = :'p') and not t_allowed(put_positions_in_budget(:'p', 'none', null, '{}', 'x')), 'A made-up mark puts nothing in');
reset role;
