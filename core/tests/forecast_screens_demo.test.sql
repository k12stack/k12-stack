-- The forecast (0450 to 0455) on the demo district: the arithmetic on a small budget worked out by hand, who may see and
-- change what, what Student Records shares with Finance, a version for the Board that needs a second person, cash by
-- month, similar districts, and one description of each screen for the website and the phone.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_forecast.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('fc' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('fc' || key)::uuid, key from demo_personas where person is not null;
create function fc_as(p_persona text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('fc' || p_persona)::uuid::text, false) $$;
create function fc_s(p_screen text, p_ref text default null, p_web boolean default true, p_stack text default 'business_office') returns jsonb language sql as $$ select shared_screen(p_stack, p_screen, p_ref, null, p_web) $$;
create function fc_line(p_plan text, p_year int, p_grp text) returns numeric language sql security definer as $$ select sum(amount) from _fc_run(p_plan) where fiscal_year = p_year and grp = p_grp $$;
create function fc_year(p_plan text, p_year int) returns record language sql security definer as $$ select y from _fc_years(p_plan) y where fiscal_year = p_year $$;
create function fc_actions(j jsonb) returns int language sql as $$ select count(*)::int from jsonb_path_query(j, '$.**.actions[*]') $$;
grant execute on function fc_as(text), fc_s(text, text, boolean, text), fc_line(text, int, text), fc_year(text, int), fc_actions(jsonb) to authenticated;

-- ===== 1. The arithmetic, on a budget small enough to check by hand =====
-- FY 2020, fund 240: $1,000 of taxes, $2,000 from the State, $100 federal; $1,500 teacher pay, $500 support pay, $400 benefits, $600 supplies
insert into fc_history (fiscal_year, fund, kind, function, grp, amount) values (2020, '240', 'revenue', '00', '571', 1000), (2020, '240', 'revenue', '00', '58', 2000), (2020, '240', 'revenue', '00', '59', 100),
  (2020, '240', 'spending', '11', '611', 1500), (2020, '240', 'spending', '51', '612', 500), (2020, '240', 'spending', '11', '614', 400), (2020, '240', 'spending', '51', '63', 600), (2019, '240', 'balance', '00', '36', 900);
set role authenticated;
select fc_as('bo_ap_manager');
select start_forecast('By hand', 'year:2020', 2, '240') ->> 'id' as h \gset
select t_ok(fc_line(:'h', 2022, '611') = 1500 and fc_line(:'h', 2022, '58') = 2000 and fc_line(:'h', 2022, '63') = 600, 'With nothing entered, every line is held flat');
select t_ok((select count(*) from jsonb_array_elements(fc_s('Forecast', :'h') -> 'sections') s, jsonb_array_elements(s -> 'rows') r where s ->> 'title' = 'What was held flat') = 10, 'and the screen lists the ten assumptions nobody entered that this budget has money for');
select t_ok(bool_and(t_allowed(set_forecast_assumption(:'h', k, y, v, 'Worked by hand'))), 'Assumptions are entered, each with where it is from') from (values ('taxable_value', '2021', 150000::numeric), ('tax_rate', '2021', 0.8), ('collection_rate', '2021', 95),
  ('state_aid', '2021', 2100), ('federal_growth', '2021', -10), ('raise_percent', '2021', 3), ('step_percent', '2021', 1), ('benefits_growth', '2021', 5), ('retirement_rate', '2021', 10), ('price_growth', '2021', 2), ('one_time_out', '2021', 50)) x(k, y, v);
select t_ok(fc_line(:'h', 2021, '571') = 1140, 'Taxes: 150,000 at 0.80 for each 100, 95 percent collected, is 1,140');
select t_ok(fc_line(:'h', 2021, '58') = 2100 and fc_line(:'h', 2021, '59') = 90, 'State aid is the figure typed, and federal money falls 10 percent');
select t_ok(fc_line(:'h', 2021, '611') = 1560 and fc_line(:'h', 2021, '612') = 520, 'Pay grows 4 percent: 3 for the raise and 1 for steps');
select t_ok(fc_line(:'h', 2021, '614') = 428, 'Benefits: 400 and 5 percent, and 10 percent of the 80 of new pay, is 428');
select t_ok(fc_line(:'h', 2021, '63') = 612, 'Supplies grow 2 percent');
reset role;
select t_ok((select money_in = 3330 and money_out = 3120 and once = -50 and net = 160 and balance = 900 + 100 + 160 from _fc_years(:'h') where fiscal_year = 2021), 'The year leaves 160 after 50 of one-time spending, on a balance that began at 900 and grew 100 in the first year');
select t_ok((select money_out = 3120 and once = 0 and balance = 1160 + 210 from _fc_years(:'h') where fiscal_year = 2022), 'One-time spending is not carried into the next year');
select t_ok((select days from _fc_years(:'h') where fiscal_year = 2021) = round(1160 / (3120 / 365.0)), 'Days covered are the balance over a day''s spending');
select t_ok(_fc_gap(:'h') is null, 'No year spends more than it takes in');
set role authenticated;
select fc_as('bo_ap_manager');
select set_forecast_assumption(:'h', 'state_aid', '2022', 1800, 'A cut, worked by hand');
select t_ok(fc_s('Forecast', :'h') -> 'tiles' -> 0 ->> 'value' = 'FY 2022', 'Cut state aid in 2022 and that is the first gap');
select save_forecast_raise(:'h', 'Five percent', 5, null, null);
select t_ok((select r ->> 'value' from jsonb_array_elements(fc_s('Forecast', :'h') -> 'sections') s, jsonb_array_elements(s -> 'rows') r where r ->> 'title' = 'Five percent') = '$110', 'A 5 percent raise on 2,000 of pay costs 100 and 10 percent more in retirement: 110');
select set_forecast_assumption(:'h', 'state_aid', '2022', null, null);
select t_ok(fc_line(:'h', 2022, '58') = 2100, 'A figure taken out is held flat again');
select t_ok(set_forecast_assumption(:'h', 'raise_percent', '2021', 3, '') ->> 'reason' like '%Say where it is from%', 'A figure with no source is refused');
select t_ok(set_forecast_assumption(:'h', 'raise_percent', '2021', 60, 'Typo') ->> 'reason' like '%50 percent%', 'and so is a percent that looks like a typing mistake');

-- ===== 2. Who may do what =====
select fc_as('pur_requester');
select t_ok(fc_s('Forecast') ->> 'allowed' = 'false', 'A requester does not see the forecast');
select t_ok(not t_allowed(start_forecast('Mine', 'year:2020', 2, '240')), 'and cannot start one');
select t_ok((select count(*) from fc_plans) = 0 and (select count(*) from fc_history) = 0, 'and reads none of it from the tables');
select fc_as('supt_business_office');
select t_ok(fc_s('Forecast') ->> 'allowed' = 'true' and fc_actions(fc_s('Forecast')) = 0, 'The superintendent reads it and changes nothing');
select fc_as('bo_ap_manager');
select t_ok(not t_allowed(mark_forecast('FP-1', 'share')), 'Accounting drafts and does not share');
select id as v from fc_versions where status = 'Waiting' \gset
select t_ok(decide_forecast_version(:'v', true) ->> 'reason' like 'No one approves their own work%', 'The person who proposed a Board version cannot seal it');
select fc_as('bo_finance_chief');
select t_ok(my_work()::text like '%Check a forecast version%', 'The version waits on the finance chief''s list');
select t_ok(t_allowed(decide_forecast_version(:'v', true)), 'and a second person seals it');
select t_ok(t_allowed(mark_forecast('FP-1', 'share')), 'The finance chief shares a forecast');
select fc_as('bo_ap_manager');
select t_ok(set_forecast_assumption('FP-1', 'raise_percent', 'all', 1, 'Late change') ->> 'reason' like '%shared%copy%', 'A shared forecast stays as it is; a change goes in a copy');
select t_ok(t_allowed(start_forecast('A copy', 'copy:FP-1', 5)), 'and copying it is allowed');
reset role;
select t_ok((select frozen -> 'years' from fc_versions where id = :'v') is not null and (select encode(sha256(convert_to(frozen::text, 'UTF8')), 'hex') = sha256 from fc_versions where id = :'v'), 'A sealed version keeps its figures, and its fingerprint matches them');

-- ===== 3. The same screen on the website and the phone; money stays on the website =====
set role authenticated;
select fc_as('bo_ap_manager');
select t_ok(fc_actions(fc_s(x)) > 0 and fc_actions(fc_s(x, null, false)) = 0 and (fc_s(x, null, false) ->> 'note') like '%K12 Stack website%', x || ': the phone shows it to read, and says changes are made on the website') from unnest(array['Forecast', 'Cash flow', 'Similar districts']) x;
select t_ok(jsonb_array_length(fc_s(x) -> 'sections') = jsonb_array_length(fc_s(x, null, false) -> 'sections') and fc_s(x) -> 'tiles' = fc_s(x, null, false) -> 'tiles', x || ': the same tiles and sections in both') from unnest(array['Forecast', 'Cash flow', 'Similar districts']) x;
select t_ok(exists (select 1 from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s where s ->> 'screen' = 'Forecast'), 'The phone''s list of stacks has it for Accounting');

-- ===== 4. The enrollment outlook, and what Finance hears =====
select fc_as('student_records_director');
select t_ok(fc_s('Enrollment outlook', null, true, 'student_records') ->> 'allowed' = 'true' and fc_actions(fc_s('Enrollment outlook', null, false, 'student_records')) > 0, 'Student Records opens the outlook, and can work in it from the phone');
select fc_as('student_records_principal');
select t_ok(fc_s('Enrollment outlook', null, true, 'student_records') ->> 'allowed' = 'false' and not t_allowed(share_enrollment_outlook()), 'A principal is not shown the district''s planning');
select t_ok((select count(*) from enrollment_history) = 0, 'and reads no counts from the table');
reset role;
select t_ok(not exists (select 1 from events where name = 'student.enrollment_outlook.shared' and (payload::text ~* 'campus|grade|RBE|student"')), 'What is shared names no campus, grade or student');
select t_ok((select count(*) from fc_enrollment) = 6 and exists (select 1 from subscriptions where pattern = 'student.enrollment_outlook.shared' and handler = 'finance_on_enrollment_outlook'), 'Finance holds six yearly totals, by event');
-- A district with a steady class of 100 that loses one in ten each year, worked by hand
create temp table keep as select * from enrollment_history; delete from enrollment_history; delete from enrollment_births; delete from enrollment_changes;
insert into enrollment_history (fall, campus, grade, students, source) values (2020, 'RBE', '1', 100, 'Hand'), (2020, 'RBE', '2', 90, 'Hand'), (2021, 'RBE', '1', 100, 'Hand'), (2021, 'RBE', '2', 80, 'Hand');
select t_ok(not exists (select 1 from _eo_run(2021, 3, 4)), 'Two falls of counts show no projection');
insert into enrollment_history (fall, campus, grade, students, source) values (2022, 'RBE', '1', 100, 'Hand'), (2022, 'RBE', '2', 100, 'Hand');
select t_ok((select low = 80 and middle = 90 and high = 100 from _eo_run(2022, 1, 4) where grade = '2'), 'With three, grade 2 is grade 1 times the share that came back: 80 to 100 of 100, 90 in the middle');
insert into enrollment_history (fall, campus, grade, students, source) values (2020, 'RBE', 'K', 50, 'Hand'), (2021, 'RBE', 'K', 60, 'Hand'), (2022, 'RBE', 'K', 70, 'Hand');
select t_ok((select middle = 60 from _eo_run(2022, 1, 4) where grade = 'K'), 'Kindergarten with no births on file is held at the average of three falls');
insert into enrollment_births (fall, births, source) values (2020, 100, 'Hand'), (2021, 120, 'Hand'), (2022, 140, 'Hand'), (2023, 200, 'Hand');
select t_ok((select round(middle) = 100 from _eo_run(2022, 1, 4) where grade = 'K'), 'and follows births once they are loaded');
delete from enrollment_history; insert into enrollment_history select * from keep;

-- ===== 5. Cash by month =====
select t_ok((select count(*) = 12 from _cash_ends(fiscal_year())), 'Twelve months');
select t_ok((select abs(sum(amount) - (select sum(amount) from _fc_run((select plan from cash_years where fiscal_year = fiscal_year())) where fiscal_year = fiscal_year() and grp = '58')) < 1
               from _cash_run(fiscal_year()) r where line = 'state' and basis <> 'Happened') is not null, 'State aid follows the forecast''s total');
insert into cash_years (fiscal_year, opening, opening_source, plan) values (2021, 500, 'Hand', :'h');
select t_ok((select sum(amount) = 2100 and bool_and(basis = 'Spread evenly') from _cash_run(2021) where line = 'state'), 'With no past months, a year is spread evenly and says so');
insert into cash_dates (fiscal_year, on_date, line, what, amount, source) values (2021, '2020-09-25', 'state', 'First payment', 700, 'Hand'), (2021, '2021-01-25', 'state', 'Second payment', 1400, 'Hand');
select t_ok((select sum(amount) = 2100 and count(*) filter (where amount > 0) = 2 from _cash_run(2021) where line = 'state'), 'Dated amounts stand for that kind of money');
select t_ok((select round(ends, 2) = 500 + 3330 - 3120 - 50 from _cash_ends(2021) order by month desc limit 1), 'The year ends with the opening cash and what is left over, after the 50 of one-time spending');
set role authenticated;
select fc_as('bo_ap_manager');
select t_ok(save_cash_month((current_date + 40)::date, 'state', 5, 'x') ->> 'reason' like '%month is not over yet%', 'What happened is not entered before it happens');

-- ===== 6. Similar districts =====
select t_ok((fc_s('Similar districts') -> 'tiles' -> 1 ->> 'value') ~ '^\d of \d$', 'The district sees where it stands in its group');
select t_ok(save_peer_group('No reason', 'By hand', null, '999002', '') ->> 'reason' like '%why these%', 'A group picked by hand says why');
select t_ok(save_peer_money('999002', 2026, 'Guess', '11', '6100', 5, null) ->> 'allowed' = 'false', 'A figure is a budget or actual spending, and nothing else');
reset role;
select t_ok((select ours is not null and middle is not null and low <= middle and middle <= high from _peer_compare((select id from peer_groups order by created_at limit 1), fiscal_year() - 1, 'Actual', 'all')), 'The middle district sits between the lowest and the highest');
select t_ok((select count(*) from _peer_compare((select id from peer_groups order by created_at limit 1), fiscal_year() - 1, 'Budget', 'all')) = 0, 'Budgets are not shown where only actual spending was loaded');

-- ===== 7. Loading in bulk, and spoken answers =====
set role authenticated;
select fc_as('bo_ap_manager');
select t_ok((select (import_rows('finance_history', '[{"fiscal_year": "2018", "fund": "199", "function": "11", "object": "6119", "amount": "1000"}]'::jsonb, true)) ->> 'errors') = '0', 'Past years load from the template') ;
select t_ok((select (import_rows('cash_months', '[{"month": "2019-10", "line": "State aid", "amount": "50"}]'::jsonb, true)) ->> 'errors') = '0', 'and past months of cash');
reset role;
select t_ok((select grp = '611' and amount = 1000 from fc_history where fiscal_year = 2018), 'An object code lands in its group');
set role authenticated;
select fc_as('bo_finance_chief');
select t_ok(answer_step(k, 'answer', '{"facts": {}}') -> 'answer' ->> 'say' ~ '\.$', k || ' answers aloud') from unnest(array['finance.forecast', 'finance.cash_flow', 'finance.similar_districts']) k;
select t_ok(answer_step('finance.cash_flow', 'answer', '{"facts": {}}') -> 'answer' ->> 'quiet' not like '%$%', 'and the quiet form says no amount');
select fc_as('pur_requester');
select t_ok(coalesce(answer_step('finance.forecast', 'answer', '{"facts": {}}') -> 'answer' ->> 'say', '') = '', 'A requester gets no answer');
reset role;
