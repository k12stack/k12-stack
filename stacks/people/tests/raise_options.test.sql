-- Raise options side by side, one of them made into next year's plans, and its cost sent to next year's budget (0616).
-- Run: core/tests/run.sh stacks/people/tests/raise_options.test.sql
\i stacks/people/tests/hr_group_setup.sql
\set CFO '00000000-0000-0000-0000-000000000003'
reset role;
insert into records (kind, key, name, data) values ('account_code', 'PAY-11', 'Teachers', '{"fasrg":{"fund":"199","function":"11","object":"6119","org":"001","sub":"00","pic":"11"}}'), ('account_code', 'MED-11', 'Teachers, Medicare', '{"fasrg":{"fund":"199","function":"11","object":"6141","org":"001","sub":"00","pic":"11"}}'),
  ('account_code', 'PAY-51', 'Custodians', '{"fasrg":{"fund":"199","function":"51","object":"6129","org":"001","sub":"00","pic":"99"}}'), ('account_code', 'OTHER', 'Benefits', '{"fasrg":{"fund":"199","function":"41","object":"6149","org":"750","sub":"00","pic":"99"}}');
update positions set account = t_rec('account_code', case when code = 'X-1' then 'PAY-51' else 'PAY-11' end) where code in ('T-1', 'T-3', 'X-1');
create function pg_temp.notice() returns uuid language sql as $$ select look('select id from raise_notices order by received_at desc limit 1')::uuid $$;
set role authenticated;
select pg_temp.as_(:'SPEC');
select t_ok(not t_allowed(save_raise_option(null, '3 percent', '2027-2028', 3)) and shared_screen('hr', 'Raise options', '2027-2028')::text ~ 'No pay plan is adopted', 'With no adopted plan there is nothing to raise, and the screen says so');
-- this year: Tina on step 3, Ned on the last step, Otto in the range with a stipend
select set_config('my.t', save_pay_plan(null, 'Teachers', '2026-2027', 'Steps', 'Yearly', 187, false) ->> 'id', false) <> '' as made;
select bool_and(t_allowed(save_pay_plan_line(current_setting('my.t')::uuid, 'Teacher scale', s, 60000 + 500 * s))) as lines from generate_series(0, 12) s;
select set_config('my.o', save_pay_plan(null, 'Operations', '2026-2027', 'Ranges', 'Yearly', 187) ->> 'id', false) <> '' as made;
select t_allowed(save_pay_plan_line(current_setting('my.o')::uuid, 'Auxiliary 2', null, null, 30000, 36000, 44000)) and t_allowed(save_pay_stipend(current_setting('my.o')::uuid, 'Lead', 1000)) as lines;
select place_person(current_setting('my.t')::uuid, :'TINA', 'Teacher scale', 3, null, null, 'Three years elsewhere'), place_person(current_setting('my.t')::uuid, :'NED', 'Teacher scale', 12, null, null, 'Twelve years elsewhere');
select place_person(current_setting('my.o')::uuid, :'OTTO', 'Auxiliary 2', null, 35000, (select array[look('select id from pay_stipends where name = ''Lead''')::uuid]));
select submit_pay_plan(current_setting('my.t')::uuid), submit_pay_plan(current_setting('my.o')::uuid);
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(approve_pay_plan(current_setting('my.t')::uuid, current_date, '9.A')) and t_allowed(approve_pay_plan(current_setting('my.o')::uuid, current_date, '9.A')), 'This year''s two plans are adopted');

-- ===== three options =====
select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(save_raise_option(null, 'More for me', '2027-2028', 50)) and not t_allowed(shared_screen('hr', 'Raise options')), 'A teacher does not open it');
select pg_temp.as_(:'SPEC');
select set_config('my.a', save_raise_option(null, '3 percent', '2027-2028', 3, 0, 0, 0, true, 10) ->> 'id', false) <> '' as made;
select set_config('my.b', save_raise_option(null, '1,500 each', '2027-2028', 0, 1500, 0, 0, false) ->> 'id', false) <> '' as made;
select set_config('my.c', save_raise_option(null, 'Steps only', '2027-2028') ->> 'id', false) <> '' as made;
select t_ok(not t_allowed(save_raise_option(null, '3 PERCENT', '2027-2028', 1)) and not t_allowed(save_raise_option(null, 'Down', '2027-2028', -1)) and not t_allowed(save_raise_option(null, 'x', '2027-2028', 1)) and not t_allowed(save_raise_option(null, 'Next year', '2027', 1)) and not t_allowed(save_raise_option(null, 'Far off', '2031-2032', 1)), 'No two by one name, no cut, no blank name, a real year, and only where plans are adopted');
create function pg_temp.cost(p text) returns text language sql as $$ select look(format('select string_agg(q.full_name || '' '' || trim_scale(x.now_ - x.was), '', '' order by q.full_name) from _raise_people(''2027-2028'', %L) x join people q on q.id = x.person', p)) $$;
select t_ok(pg_temp.cost(current_setting('my.a')) = 'Ned Newhire 1980, Otto Other 1080, Tina Teacher 2360', '3 percent: Tina moves to step 4 and gets 3 percent of it, Ned is on the last step, and Otto gets 3 percent of the middle of his range');
select t_ok(pg_temp.cost(current_setting('my.b')) = 'Ned Newhire 1500, Otto Other 1500, Tina Teacher 1500', 'A flat 1,500 is 1,500 for each');
select t_ok(pg_temp.cost(current_setting('my.c')) = 'Ned Newhire 0, Otto Other 0, Tina Teacher 500', 'Steps only: Tina''s step');
select shared_screen('hr', 'Raise options', '2027-2028', null, true) as v \gset
select t_ok(:'v'::jsonb -> 'sections' -> 0 -> 'table' -> 'cols' = '["Each option", "3 percent", "1,500 each", "Steps only"]' and jsonb_path_query_array(:'v'::jsonb, '$.sections[0].table.rows[*]') @> '[["More pay", "$5,420", "$4,500", "$500"]]' and jsonb_path_query_array(:'v'::jsonb, '$.sections[0].table.rows[*]') @> '[["District''s share on it", "$542", "Not counted", "Not counted"], ["In all", "$5,962", "$4,500", "$500"], ["Smallest raise", "$1,080", "$1,500", "$0"]]', 'The three stand side by side');
select t_ok(:'v'::jsonb -> 'sections' -> 1 -> 'rows' @> '[{"title":"Teacher scale, step 5","facts":[["3 percent","$64,890"],["1,500 each","$64,000"],["Steps only","$63,000"]]}]', 'and what a teacher on step 5 would earn under each');
select t_ok(:'v'::jsonb -> 'tiles' -> 1 ->> 'value' = '1', 'Pat is on no adopted plan, and it says no option counts them');
select t_ok(t_allowed(set_raise_for_plan(current_setting('my.a')::uuid, current_setting('my.o')::uuid, 5, 100)) and not t_allowed(set_raise_for_plan(current_setting('my.a')::uuid, gen_random_uuid(), 5)), 'One plan can get a different raise');
select t_ok(pg_temp.cost(current_setting('my.a')) = 'Ned Newhire 1980, Otto Other 1900, Tina Teacher 2360', 'Otto: 5 percent of the middle and 100');
select set_raise_for_plan(current_setting('my.a')::uuid, current_setting('my.o')::uuid, 3);
select t_ok(t_allowed(save_raise_option(current_setting('my.a')::uuid, '3 percent', '2020-2021', 3, 0, 0, 0, true, 10)) and look(format('select school_year from raise_options where id = %L', current_setting('my.a'))) = '2027-2028', 'Changing one keeps its year');
select t_ok(t_allowed(take_out_raise_option(current_setting('my.c')::uuid)) and not t_allowed(take_out_raise_option(current_setting('my.c')::uuid)), 'One comes off the list once');

-- ===== to Finance, with no names =====
select t_ok(not t_allowed(share_raise_option(current_setting('my.a')::uuid)), 'A specialist does not send it');
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(share_raise_option(current_setting('my.a')::uuid)), 'The director does');
reset role;
select t_ok((select count(*) = 1 and bool_and(pay = 5420 and share = 542 and people = 3 and no_account = 0 and fiscal_year = 2028 and jsonb_array_length(lines) = 2) from raise_notices), 'Finance has the totals');
select t_ok(not exists (select 1 from events where name = 'people.raise_option.shared' and payload::text ~ 'Tina|Ned|Otto|person'), 'No one''s name goes with it');
set role authenticated;
select pg_temp.as_(:'CFO');
select t_ok(not t_allowed(add_raise_to_budget(pg_temp.notice())), 'With no working budget there is nowhere to add it');
select start_budget(2028, 'zero') ->> 'id' as bv \gset
select save_budget_request(:'bv', 'PAY-11', 100000, 'Teachers');
reset role;
update budget_version_lines set amount = 100000, decided = 100000 where version = :'bv' and account = record_id('account_code', 'PAY-11');   -- someone else's decision (0840)
set role authenticated;
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(add_raise_to_budget(pg_temp.notice())), 'Human Resources does not touch the budget');
select pg_temp.as_(:'CFO');
select t_ok(shared_screen('business_office', 'Forecast', null, null, true)::text ~ 'add_raise_to_budget' and not shared_screen('business_office', 'Forecast')::text ~ 'add_raise_to_budget' and shared_screen('business_office', 'Forecast')::text ~ 'Raises Human Resources sent', 'Finance sees it with no forecast started; adding it is on the website');
select add_raise_to_budget(pg_temp.notice()) as r \gset
select t_ok(t_allowed(:'r'::jsonb) and (:'r'::jsonb ->> 'left')::numeric = 108, 'It is added, and 108 of the share has no account beside the custodians''');
reset role;
select t_ok((select jsonb_object_agg(r.key, l.amount) from budget_version_lines l join records r on r.id = l.account where l.version = :'bv' and r.key in ('PAY-11', 'PAY-51', 'MED-11')) = '{"PAY-11": 104340.00, "PAY-51": 1080.00, "MED-11": 434.00}', 'Pay goes on the accounts that pay them, and the share on the benefit account beside it');
set role authenticated;
select pg_temp.as_(:'CFO');
select t_ok(not t_allowed(add_raise_to_budget(pg_temp.notice())), 'It is added once');
select t_ok(t_allowed(take_raise_from_budget(pg_temp.notice())) and not t_allowed(take_raise_from_budget(pg_temp.notice())), 'and comes out once');
reset role;
select t_ok((select amount = 100000 and justification = 'Teachers' from budget_version_lines l join records r on r.id = l.account where l.version = :'bv' and r.key = 'PAY-11') and (select sum(amount) = 0 from budget_version_lines l join records r on r.id = l.account where l.version = :'bv' and r.key in ('PAY-51', 'MED-11')), 'The budget is as it was');
select t_ok(not exists (select 1 from budget_version_lines where version = :'bv' and includes is not null), 'and no line still says it holds a raise');
set role authenticated;
select pg_temp.as_(:'CFO');
select add_raise_to_budget(pg_temp.notice(), 'OTHER') as r \gset
select t_ok((:'r'::jsonb ->> 'left')::numeric = 0 and not t_allowed(add_raise_to_budget(pg_temp.notice(), 'NOPE')), 'Finance can name an account for the rest');
-- Human Resources changes it after sending it
select pg_temp.as_(:'SPEC');
select t_allowed(set_raise_for_plan(current_setting('my.a')::uuid, current_setting('my.o')::uuid, 9)) as changed;
select pg_temp.as_(:'CFO');
select t_ok(shared_screen('business_office', 'Forecast')::text ~ 'Human Resources changed it after sending it' and t_allowed(take_raise_from_budget(pg_temp.notice())) and add_raise_to_budget(pg_temp.notice()) ->> 'reason' ~ 'these figures are old', 'Finance sees it is out of date: it comes out, and does not go back in');
select pg_temp.as_(:'SPEC'); select t_allowed(set_raise_for_plan(current_setting('my.a')::uuid, current_setting('my.o')::uuid, 3)) as back;
select pg_temp.as_(:'DIR'); select t_allowed(share_raise_option(current_setting('my.a')::uuid)) as again;
select pg_temp.as_(:'CFO');
select t_ok(t_allowed(add_raise_to_budget(pg_temp.notice(), 'OTHER')), 'Sent again, it goes in');
-- That budget is proposed, and Finance starts another one
reset role; update budget_versions set status = 'Locked' where id = :'bv'; set role authenticated;
select pg_temp.as_(:'CFO');
select start_budget(2028, 'zero') ->> 'id' as bv2 \gset
select t_ok(shared_screen('business_office', 'Forecast', null, null, true)::text ~ 'add_raise_to_budget' and t_allowed(add_raise_to_budget(pg_temp.notice(), 'OTHER')) and not t_allowed(add_raise_to_budget(pg_temp.notice(), 'OTHER')), 'The raise goes into the new working budget too, once');

-- ===== next year's plans =====
select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(choose_raise_option(current_setting('my.a')::uuid)), 'The option becomes next year''s draft plans');
select t_ok(look('select string_agg(q.full_name || '' '' || trim_scale(x.new_year), '', '' order by q.full_name) from pay_plans p cross join lateral _pay_plan_people(p.id) x join people q on q.id = x.person where p.school_year = ''2027-2028'' and p.status = ''Draft''') = 'Ned Newhire 67980, Otto Other 37080, Tina Teacher 63860', 'and each person is placed at the pay the comparison said');
select t_ok(not t_allowed(choose_raise_option(current_setting('my.b')::uuid)) and not t_allowed(save_raise_option(current_setting('my.a')::uuid, 'Later', '2027-2028', 9)), 'There is one plan a year, and a chosen option stays as it was');
select pg_temp.as_(:'DIR');
select t_ok((select bool_and(t_allowed(put_away_pay_plan(i::uuid))) from regexp_split_to_table(look('select string_agg(id::text, '','') from pay_plans where school_year = ''2027-2028'''), ',') i), 'Put away,');
select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(choose_raise_option(current_setting('my.b')::uuid)), 'the other option can be made instead');
select t_ok(look('select string_agg(q.full_name || '' '' || trim_scale(x.new_year), '', '' order by q.full_name) from pay_plans p cross join lateral _pay_plan_people(p.id) x join people q on q.id = x.person where p.school_year = ''2027-2028'' and p.status = ''Draft''') = 'Ned Newhire 67500, Otto Other 37500, Tina Teacher 63000', 'with the same steps and 1,500 for each');
reset role;
