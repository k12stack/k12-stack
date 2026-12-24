-- Form 1095-C: each month's offer, price and reason, corrections by hand, the finished forms and Payroll's file (0618).
-- Run: core/tests/run.sh stacks/people/tests/health_coverage_forms.test.sql
\i stacks/people/tests/hr_group_setup.sql
reset role;
select extract(year from current_date)::int - 1 as py \gset
select make_date(:py, 1, 1) as j1, make_date(:py, 12, 31) as d31 \gset
insert into affordable_shares values (2020, 9.02, 'for this test') on conflict do nothing;
insert into benefit_years (id, name, starts, ends, sign_up_from, sign_up_to, days_to_choose, words, opened_at, changed_by) values ('11111111-0000-0000-0000-000000000001', 'Last year', :'j1', :'d31', :'j1', :'j1', 31, 'Words', now(), :'SPEC');
insert into benefit_plans (id, year, kind, name, offered_to, minimum_value) values ('22222222-0000-0000-0000-000000000001', '11111111-0000-0000-0000-000000000001', 'Medical', 'Health HD', 'Full time', null), ('22222222-0000-0000-0000-000000000002', '11111111-0000-0000-0000-000000000001', 'Medical', 'Health Plus', 'Full time', true);
insert into benefit_prices (plan, covers, total, employee) values ('22222222-0000-0000-0000-000000000001', 'Employee only', 500, 100), ('22222222-0000-0000-0000-000000000001', 'Employee and children', 900, 400), ('22222222-0000-0000-0000-000000000002', 'Employee only', 800, 300);
update hr_employees set employment_type = 'Full time', hire_date = make_date(:py - 3, 8, 1), first_hired = make_date(:py - 3, 8, 1);
update hr_employees set hire_date = make_date(:py, 3, 15), first_hired = make_date(:py, 3, 15) where person = :'NED';
update hr_employees set employment_type = 'Part time' where person = :'OTTO';
update hr_employees set last_day = make_date(:py, 9, 10), status = 'Terminated' where person = :'PRIN';
insert into timesheets (person, week_start, status, regular_hours) select :'OTTO', g::date, 'Approved', 31 from generate_series(make_date(:py, 1, 1), make_date(:py, 12, 31), interval '1 day') g where extract(dow from g) = 0 and extract(month from g + interval '6 days') = 6 and extract(year from g + interval '6 days') = :py;
insert into benefit_choices (id, person, year, why, starts, status, decided_at) values ('33333333-0000-0000-0000-000000000001', :'TINA', '11111111-0000-0000-0000-000000000001', 'Sign-up', :'j1', 'Accepted', now()), ('33333333-0000-0000-0000-000000000002', :'PRIN', '11111111-0000-0000-0000-000000000001', 'Sign-up', :'j1', 'Accepted', now());
insert into benefit_family (id, person, name, relation, born) values ('44444444-0000-0000-0000-000000000001', :'TINA', 'Kit Teacher', 'Child', '2015-04-02');
insert into benefit_choice_lines (choice, kind, plan, covers, family, employee, district) values ('33333333-0000-0000-0000-000000000001', 'Medical', '22222222-0000-0000-0000-000000000001', 'Employee and children', '{44444444-0000-0000-0000-000000000001}', 400, 500), ('33333333-0000-0000-0000-000000000002', 'Medical', '22222222-0000-0000-0000-000000000001', 'Employee only', '{}', 100, 400);
-- A job that changes today doesn't change last year: the records say these people have always been what they are now
select string_agg(employment_type || ' ' || coalesce(ends::text, 'now'), ', ' order by starts) = format('Full time %s, Part time now', current_date - 1) as kept from hr_job_spells where person = :'OTTO' \gset
delete from hr_job_spells; insert into hr_job_spells (person, starts, ends, employment_type) select person, hire_date, last_day, employment_type from hr_employees;
create function pg_temp.form(p uuid, y int) returns text language sql as $$ select string_agg(concat_ws(' ', x ->> 'l14', x ->> 'l15', x ->> 'l16'), ', ' order by n) from _health_people(y, p) h, jsonb_array_elements(h.months) with ordinality q(x, n) $$;

select t_ok(:'kept', 'A change to part time today keeps the full-time stretch before it');
-- ===== the codes, month by month =====
select t_ok(pg_temp.form(:'TINA', :py) = repeat('1B 300.00 2C, ', 11) || '1B 300.00 2C', 'A plan that has not said it meets minimum value is not counted as the offer');
update benefit_plans set minimum_value = true where name = 'Health HD';
select t_ok(pg_temp.form(:'TINA', :py) = repeat('1C 100.00 2C, ', 11) || '1C 100.00 2C', 'Offered for herself and her children all year; line 15 is the lowest price for one, not what she pays; and she had it');
select t_ok(pg_temp.form(:'NED', :py) = '1H 2A, 1H 2A, 1H 2D, ' || repeat('1C 100.00, ', 8) || '1C 100.00', 'Hired March 15: not here, not here, waiting, then offered');
select t_ok((select gaps from _health_people(:py, :'NED'))::text ~ 'Turned it down, and no safe harbor' and (select gaps from _health_people(:py, :'NED'))::text ~ 'Apr, May', 'He turned it down, and with no safe harbor those months are named');
select t_ok(pg_temp.form(:'PRIN', :py) = repeat('1C 100.00 2C, ', 9) || '1H 2A, 1H 2A, 1H 2A', 'Pat left September 10 and was covered through the end of the month');
update benefit_years set cover_ends = 'The last day worked';
select t_ok(pg_temp.form(:'PRIN', :py) = repeat('1C 100.00 2C, ', 8) || '1H 2B, 1H 2A, 1H 2A, 1H 2A', 'If coverage stops the day someone leaves, that month is no offer');
update benefit_years set cover_ends = 'The end of that month';
select t_ok(pg_temp.form(:'OTTO', :py) = '1H 2B, 1H 2B, 1H 2B, 1H 2B, 1H 2B, 1H, ' || repeat('1H 2B, ', 5) || '1H 2B' and (select gaps from _health_people(:py, :'OTTO'))::text ~ 'by the hours worked.*Jun|Jun.*by the hours worked', 'Part time, but 31 hours a week in June makes that month full time, and it is named');
select t_ok((select count(*) from _health_people(:py - 4)) = 0, 'No one worked here before');
-- a plan the district insures itself: an employee who is not full time but covered
update benefit_plans set self_insured = true, offered_to = 'Everyone' where name = 'Health HD'; delete from timesheets where person = :'OTTO';
insert into benefit_choices (id, person, year, why, starts, status, decided_at) values ('33333333-0000-0000-0000-000000000003', :'OTTO', '11111111-0000-0000-0000-000000000001', 'Sign-up', :'j1', 'Accepted', now());
insert into benefit_choice_lines (choice, kind, plan, covers, employee, district) values ('33333333-0000-0000-0000-000000000003', 'Medical', '22222222-0000-0000-0000-000000000001', 'Employee only', 100, 400);
select t_ok(pg_temp.form(:'OTTO', :py) = repeat('1G, ', 11) || '1G' and (select covered from _health_people(:py, :'TINA')) = '[{"name": "Tina Teacher", "self": true, "months": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]}, {"name": "Kit Teacher", "born": "2015-04-02", "months": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]}]', 'Self-insured: code 1G for him, and Tina''s form lists her and her child');
delete from benefit_choices where person = :'OTTO'; update benefit_plans set self_insured = false, offered_to = 'Full time' where name = 'Health HD';
select t_ok(not exists (select 1 from _health_people(:py, :'OTTO')), 'Part time and not covered: no form');

-- ===== safe harbors =====
set role authenticated;
select pg_temp.as_(:'SPEC');
select t_ok(not t_allowed(save_health_form_year(:py, 'None')), 'A specialist does not choose the safe harbor');
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(save_health_form_year(:py, 'Poverty line')) and t_allowed(save_health_form_year(:py, 'Poverty line', 14000)), 'The poverty line is typed from its source');
reset role;
select t_ok(pg_temp.form(:'NED', :py) = '1H 2A, 1H 2A, 1H 2D, ' || repeat('1C 100.00 2G, ', 8) || '1C 100.00 2G', '1,200 a year is under 9.02 percent of 14,000, so 2G');
update health_form_years set poverty_line = 13000;
select t_ok(pg_temp.form(:'NED', :py) ~ '1C 100.00, 1C 100.00$', 'and not under 9.02 percent of 13,000');
update health_form_years set harbor = 'Rate of pay'; update pay_rates set effective = :'j1' where person = :'NED';
select t_ok(pg_temp.form(:'NED', :py) ~ '1C 100.00 2H, 1C 100.00 2H$', 'His own pay covers it: 2H');
insert into benefit_prices (plan, covers, total, employee) values ('22222222-0000-0000-0000-000000000001', 'Employee and family', 1500, 900);
update health_form_years set harbor = 'Poverty line', poverty_line = 14000;
select t_ok(pg_temp.form(:'NED', :py) = '1H 2A, 1H 2A, 1H 2D, ' || repeat('1A, ', 8) || '1A', 'Spouse and children offered at that price: a qualifying offer, with lines 15 and 16 empty');
update health_form_years set harbor = 'None';

-- ===== by hand, the screen, and finishing =====
set role authenticated;
select pg_temp.as_(:'SPEC');
select t_ok(not t_allowed(fix_health_months(:'NED', :py, 4, 12, '1E', null, null, 'Paper waiver')) and not t_allowed(fix_health_months(:'NED', :py, 4, 12, '1H', 5, null, 'Paper waiver')) and not t_allowed(fix_health_months(:'NED', :py, 4, 3, '1H', null, null, 'Paper waiver')) and not t_allowed(fix_health_months(:'SPEC', :py, 1, 12, '1H', null, null, 'Mine')), 'A correction has to make sense, and is never your own');
select t_ok(t_allowed(fix_health_months(:'NED', :py, 4, 12, '1E', 100, '2F', 'W-2 safe harbor worked out by our adviser')), 'Months are set by hand with a reason');
reset role; select t_ok(pg_temp.form(:'NED', :py) = '1H 2A, 1H 2A, 1H 2D, ' || repeat('1E 100.00 2F, ', 8) || '1E 100.00 2F' and (select gaps from _health_people(:py, :'NED')) is null, 'and those months stop asking'); set role authenticated;
select pg_temp.as_(:'SPEC');
select shared_screen('hr', 'Health coverage forms', :'py') as v \gset
select t_ok(:'v'::jsonb -> 'tiles' -> 0 ->> 'value' = '3' and :'v'::jsonb::text ~ 'For Form 1094-C' and :'v'::jsonb -> 'sections' -> 2 -> 'table' -> 'rows' -> 0 = '["Jan", "2", "2", "3"]', 'Three forms, and the counts for the 1094-C');
select t_ok(shared_screen('hr', 'Health coverage forms', :'py' || ':' || :'NED')::text ~ 'worked out by our adviser' and shared_screen('hr', 'Health coverage forms', :'py', 'tina')::text ~ 'Tina Teacher', 'One person''s months, and finding someone by name');
select t_ok(not t_allowed(finish_health_forms(:py)), 'A specialist does not finish them');
select pg_temp.as_(:'DIR');
select t_ok(finish_health_forms(:py + 1) ->> 'reason' ~ 'isn''t over', 'A year that is not over is not finished');
select t_ok(finish_health_forms(:py) ->> 'say' ~ '^3 forms for', 'The director finishes the year');
select pg_temp.as_(:'TINA');
select t_ok(t_allowed(health_form_paper(:'TINA', :py)) and not t_allowed(health_form_paper(:'NED', :py)) and shared_screen('campus', 'My benefits')::text ~ 'Print my 1095-C figures' and not t_allowed(shared_screen('hr', 'Health coverage forms')), 'Each person prints their own and no one else''s');
select pg_temp.as_(:'SPEC');
select undo_health_fixes(:'NED', :py) ->> 'allowed' as undone;
select pg_temp.as_(:'DIR');
select t_ok(finish_health_forms(:py) ->> 'say' ~ '3 forms for .*, 1 corrected', 'After a change, only the form that changed is replaced');
reset role;
select t_ok((select count(*) from health_forms) = 4 and (select count(*) from health_forms where replaced_at is null and corrected) = 1, 'and the old one is kept');

-- ===== Payroll's file =====
set role authenticated;
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(make_1095c_file(:py)) and not t_allowed(health_form_file(:py)), 'Human Resources does not make the file with full numbers');
