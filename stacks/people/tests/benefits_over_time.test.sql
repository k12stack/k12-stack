-- Benefits when things happen out of order: leaving and coming back, two changes at once, amounts for the year, a new pay group, papers and late answers (0617).
-- Run: core/tests/run.sh stacks/people/tests/benefits_over_time.test.sql
\i stacks/people/tests/hr_group_setup.sql
reset role;
insert into deduction_codes (code, name, side) values ('MED', 'Medical', 'employee'), ('MED_D', 'Medical, district', 'employer'), ('FSA', 'Flexible spending', 'employee') on conflict do nothing;
insert into pay_groups (id, name, frequency) values ('SEMI', 'Twice a month', 'semimonthly'), ('MON', 'Once a month', 'monthly') on conflict do nothing;
update payroll_people set pay_group = 'SEMI' where person in (:'TINA', :'NED', :'PRIN', :'OTTO');
update hr_employees set hire_date = current_date - 300, first_hired = current_date - 300;
-- A year that began five months ago
select (date_trunc('month', current_date) - interval '5 months')::date as y1, (date_trunc('month', current_date) + interval '7 months')::date - 1 as y2, (date_trunc('month', current_date) + interval '1 month')::date as nx, (date_trunc('month', current_date) + interval '2 months')::date as nx2, (date_trunc('month', current_date) + interval '1 month')::date - 1 as eom \gset
insert into benefit_years (id, name, starts, ends, sign_up_from, sign_up_to, days_to_choose, words, opened_at, kept_at, changed_by) values ('11111111-0000-0000-0000-000000000001', 'This year', :'y1', :'y2', :'y1'::date - 40, :'y1'::date - 10, 31, 'Words', now(), now(), :'SPEC');
insert into benefit_plans (id, year, kind, name, offered_to, minimum_value, code, district_code, most_yearly) values ('22222222-0000-0000-0000-000000000001', '11111111-0000-0000-0000-000000000001', 'Medical', 'Health HD', 'Full time', true, 'MED', 'MED_D', null), ('22222222-0000-0000-0000-000000000002', '11111111-0000-0000-0000-000000000001', 'Flexible spending', 'Spending account', 'Everyone', null, 'FSA', null, 3000);
insert into benefit_prices (plan, covers, total, employee) values ('22222222-0000-0000-0000-000000000001', 'Employee only', 500, 100), ('22222222-0000-0000-0000-000000000001', 'Employee and children', 900, 400);
insert into benefit_family (id, person, name, relation, born, seen, checked_by, checked_at) values ('44444444-0000-0000-0000-000000000001', :'TINA', 'Kit Teacher', 'Child', '2015-04-02', 'Birth certificate', :'SPEC', now());
create function pg_temp.has(p uuid, c uuid, d date, cov text, amt numeric, y numeric) returns void language sql as $$
  insert into benefit_choices (id, person, year, why, starts, status, decided_at) values (c, p, '11111111-0000-0000-0000-000000000001', 'Sign-up', d, 'Accepted', clock_timestamp());
  insert into benefit_choice_lines (choice, kind, plan, covers, employee, district) values (c, 'Medical', '22222222-0000-0000-0000-000000000001', cov, amt, 400);
  insert into benefit_choice_lines (choice, kind, plan, yearly) select c, 'Flexible spending', '22222222-0000-0000-0000-000000000002', y where y is not null;
  select _benefit_spread(c); select _publish_benefits(array[p]) $$;
create function pg_temp.ded(p uuid, c text) returns text language sql as $$ select string_agg(amount || ' ' || starts || ' ' || ends, ', ' order by starts) from person_deductions where person = p and code = c $$;
select pg_temp.has(:'TINA', '33333333-0000-0000-0000-000000000001', :'y1', 'Employee and children', 400, 1200), pg_temp.has(:'OTTO', '33333333-0000-0000-0000-000000000002', :'y1', 'Employee only', 100, null), pg_temp.has(:'PRIN', '33333333-0000-0000-0000-000000000003', :'y1', 'Employee only', 100, null);
update benefit_choice_lines set family = '{44444444-0000-0000-0000-000000000001}' where choice = '33333333-0000-0000-0000-000000000001' and kind = 'Medical';
select t_ok(pg_temp.ded(:'TINA', 'MED') = format('200.00 %s %s', :'y1', :'y2') and pg_temp.ded(:'TINA', 'FSA') = format('50.00 %s %s', :'y1', :'y2'), 'Tina pays 400 a month and sets 1,200 aside, half from each check');

-- ===== a change that comes second but starts first =====
select pg_temp.has(:'TINA', '33333333-0000-0000-0000-000000000011', :'nx2', 'Employee only', 100, 1200);
select t_ok(_benefits_on(:'TINA', :'nx2') = '33333333-0000-0000-0000-000000000011' and _benefits_on(:'TINA', :'eom') = '33333333-0000-0000-0000-000000000001', 'A change for later leaves today alone');
select pg_temp.has(:'TINA', '33333333-0000-0000-0000-000000000012', :'nx', 'Employee and children', 400, 1200);
select t_ok((select string_agg(right(choice::text, 2) || ' ' || first_ || ' ' || last_, ', ' order by first_) from _benefit_spans(:'TINA')) = format('01 %s %s, 12 %s %s', :'y1', :'eom', :'nx', :'y2'), 'The one decided last wins from the day it starts, and nothing has a gap');
select t_ok(pg_temp.ded(:'TINA', 'MED') = format('200.00 %s %s, 200.00 %s %s', :'y1', :'eom', :'nx', :'y2'), 'and Payroll says the same');
delete from benefit_choices where id in ('33333333-0000-0000-0000-000000000011', '33333333-0000-0000-0000-000000000012'); select _publish_benefits(array[:'TINA'::uuid]);

-- ===== an amount for the year, changed partway =====
select pg_temp.has(:'TINA', '33333333-0000-0000-0000-000000000013', :'nx', 'Employee and children', 400, 2400);
select t_ok((select employee from benefit_choice_lines where choice = '33333333-0000-0000-0000-000000000013' and yearly is not null) = 300 and 6 * 100 + 6 * 300 = 2400, 'Six months at 100 are set aside already, so 2,400 takes 300 a month for the six left');
insert into benefit_choices (id, person, year, why, event, event_on, starts) values ('33333333-0000-0000-0000-000000000014', :'TINA', '11111111-0000-0000-0000-000000000001', 'Life event', 'Something else', current_date, :'nx2');
select t_ok(_benefit_pick('33333333-0000-0000-0000-000000000014', 'Flexible spending', '22222222-0000-0000-0000-000000000002', null, null, 500) ~ 'came from your pay already', 'and an amount below what was set aside is turned down');
delete from benefit_choices where id in ('33333333-0000-0000-0000-000000000013', '33333333-0000-0000-0000-000000000014'); select _publish_benefits(array[:'TINA'::uuid]);

-- ===== a new pay group =====
insert into pay_runs (id, pay_group, pay_date, status) values ('PR-B1', 'SEMI', current_date - 1, 'Released');
insert into pay_run_lines (run, person, kind, code, amount, explanation) select 'PR-B1', :'OTTO', k, c, m, '' from (values ('earning', 'REG', 2000), ('deduction', 'MED', 50)) v(k, c, m);
update payroll_people set pay_group = 'MON' where person = :'OTTO';
select t_ok(pg_temp.ded(:'OTTO', 'MED') = format('50.00 %s %s, 100.00 %s %s', :'y1', current_date - 1, current_date, :'y2') and not exists (select 1 from benefit_pay_notes where person = :'OTTO'), 'Paid once a month from now on: the whole 100 from each check, and the checks already paid stay right');
-- the same check, stopped and paid again
insert into paychecks (run, person, pay_date, gross, net, status) values ('PR-B1', :'OTTO', current_date - 1, 2000, 1950, 'Voided');
insert into pay_runs (id, pay_group, pay_date, status, kind, only_person, reissue_of) select 'PR-B2', 'SEMI', current_date - 1, 'Released', 'off_cycle', :'OTTO', id from paychecks where run = 'PR-B1';
insert into pay_run_lines (run, person, kind, code, amount, explanation) select 'PR-B2', :'OTTO', k, c, m, '' from (values ('earning', 'REG', 2000), ('deduction', 'MED', 50)) v(k, c, m);
select _benefit_deductions(array[:'OTTO'::uuid]);
select t_ok(not exists (select 1 from benefit_pay_notes where person = :'OTTO'), 'A check stopped and paid again took what it should');

-- ===== a run with no pay for someone =====
insert into pay_runs (id, pay_group, pay_date) values ('PR-B3', 'MON', :'eom');
update payroll_people set pay_type = 'Hourly', hourly_rate = 15, check_amount = null where person = :'OTTO';
select _payroll_build('PR-B3');
select t_ok(not exists (select 1 from pay_run_lines where run = 'PR-B3' and person = :'OTTO' and code in ('MED', 'MED_D')) and (select count(*) from pay_run_exceptions where run = 'PR-B3' and person = :'OTTO' and kind = 'no_pay' and not blocking and message ~ 'MED') = 2 and not exists (select 1 from pay_run_exceptions where run = 'PR-B3' and person = :'OTTO' and kind = 'negative_net'), 'No hours, so nothing is taken, the run says so, and it isn''t held up');

-- ===== someone leaves, and comes back =====
insert into benefit_choices (id, person, year, why, event, event_on, starts, status, sent_at) values ('33333333-0000-0000-0000-000000000021', :'PRIN', '11111111-0000-0000-0000-000000000001', 'Life event', 'Marriage', current_date, :'nx', 'Sent', now());
update hr_employees set status = 'Terminated', last_day = current_date where person = :'PRIN';
select t_ok(pg_temp.ded(:'PRIN', 'MED') = format('50.00 %s %s', :'y1', :'eom') and (select status from benefit_choices where id = '33333333-0000-0000-0000-000000000021') = 'Dropped', 'When someone leaves, their deductions end with the month, and what they had not finished is dropped');
select t_ok((select count(*) from _benefit_windows(:'PRIN')) = 0, 'They choose nothing');
update hr_employees set status = 'Active', last_day = null, hire_date = :'nx' where person = :'PRIN';
select t_ok(_benefits_on(:'PRIN', :'nx2') is null and pg_temp.ded(:'PRIN', 'MED') = format('50.00 %s %s', :'y1', :'eom'), 'Hired again, the old choice stays ended');
select t_ok((select why from _benefit_windows(:'PRIN')) = 'New hire', 'and they choose as a new employee');
update benefit_years set cover_ends = 'The last day worked';
update hr_employees set status = 'Terminated', last_day = current_date - 2 where person = :'OTTO';
select t_ok(pg_temp.ded(:'OTTO', 'MED') = format('50.00 %s %s', :'y1', current_date - 2) and _benefits_on(:'OTTO', current_date) is null, 'or on the last day, where the plan says that');
select t_ok(exists (select 1 from benefit_pay_notes where person = :'OTTO' and what = 'Checks already paid' and amount = -50), 'and a check paid after that day took too much, so Payroll is told');

-- ===== a covered child's name =====
set role authenticated;
select pg_temp.as_(:'TINA');
select t_ok(save_my_family('44444444-0000-0000-0000-000000000001', 'Kit B. Teacher', 'Child', '2015-04-02') ->> 'say' ~ 'look at a paper' and look('select name from benefit_family') = 'Kit Teacher', 'A covered child''s name doesn''t change until someone sees a paper');
select t_ok(not t_allowed(save_my_family('44444444-0000-0000-0000-000000000001', 'Kit Teacher', 'Spouse', '2015-04-02')) and not t_allowed(take_off_my_family('44444444-0000-0000-0000-000000000001')), 'and a child never becomes a spouse, or comes off, while covered');
select t_ok(shared_screen('campus', 'My benefits')::text ~ 'Being checked' and not t_allowed(check_family_change('44444444-0000-0000-0000-000000000001', true, 'Paper')), 'She sees it is being checked, and does not check it herself');
select pg_temp.as_(:'SPEC');
select t_ok(shared_screen('hr', 'Benefits')::text ~ 'should be Kit B. Teacher' and not t_allowed(check_family_change('44444444-0000-0000-0000-000000000001', true)) and t_allowed(check_family_change('44444444-0000-0000-0000-000000000001', false, null, 'Bring the court order')), 'Human Resources needs a paper, or says what to bring');
select pg_temp.as_(:'TINA');
select t_ok(shared_screen('campus', 'My benefits')::text ~ 'Bring the court order' and t_allowed(save_my_family('44444444-0000-0000-0000-000000000001', 'Kit B. Teacher', 'Child', '2015-04-02')), 'She sees why, and asks again');
select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(check_family_change('44444444-0000-0000-0000-000000000001', true, 'Court order')) and look('select name || '', '' || seen from benefit_family') = 'Kit B. Teacher, Court order', 'With the paper, it changes');

-- ===== sent back late, and a part-time job =====
reset role;
insert into benefit_years (id, name, starts, ends, sign_up_from, sign_up_to, days_to_choose, words, opened_at, changed_by) values ('11111111-0000-0000-0000-000000000002', 'Next year', :'y2'::date + 1, (:'y2'::date + interval '1 year')::date, current_date - 30, current_date - 1, 31, 'Words', now(), :'SPEC');
insert into benefit_plans (id, year, kind, name, offered_to, code, follows) values ('22222222-0000-0000-0000-000000000003', '11111111-0000-0000-0000-000000000002', 'Medical', 'Health HD', 'Full time', 'MED', '22222222-0000-0000-0000-000000000001');
insert into benefit_prices (plan, covers, total, employee) values ('22222222-0000-0000-0000-000000000003', 'Employee only', 500, 110), ('22222222-0000-0000-0000-000000000003', 'Employee and children', 900, 420);
insert into benefit_choices (id, person, year, why, starts, status, sent_at, decided_at, decided_why) values ('33333333-0000-0000-0000-000000000031', :'TINA', '11111111-0000-0000-0000-000000000002', 'Sign-up', :'y2'::date + 1, 'Sent back', now(), now(), 'Bring a paper');
insert into benefit_choice_lines (choice, kind, plan, covers, employee) values ('33333333-0000-0000-0000-000000000031', 'Medical', '22222222-0000-0000-0000-000000000003', 'Employee only', 110);
select pg_temp.has(:'NED', '33333333-0000-0000-0000-000000000032', :'y1', 'Employee only', 100, null);
update hr_employees set employment_type = 'Part time' where person = :'NED';
set role authenticated;
select pg_temp.as_(:'CHRO');
select t_ok(close_benefit_sign_up('11111111-0000-0000-0000-000000000002') ->> 'say' ~ '^0 people kept', 'Finishing keeps no full-time plan for someone who is part time now, and leaves the one sent back');
select t_ok(look(format('select count(*) from benefit_choice_lines l join benefit_choices c on c.id = l.choice where c.person = %L and c.year = %L', :'NED', '11111111-0000-0000-0000-000000000002')) = '0', 'Ned has no plan for next year');
select pg_temp.as_(:'TINA');
select t_ok(t_allowed(send_my_benefits('33333333-0000-0000-0000-000000000031', 'Tina Teacher')), 'Sent back on the last day, she still has two weeks to answer');
reset role; update benefit_choices set status = 'Sent back', decided_at = now() - interval '20 days' where id = '33333333-0000-0000-0000-000000000031'; set role authenticated;
select t_ok(not t_allowed(send_my_benefits('33333333-0000-0000-0000-000000000031', 'Tina Teacher')), 'and no longer');
select pg_temp.as_(:'CHRO');
select t_ok(shared_screen('hr', 'Benefits', '11111111-0000-0000-0000-000000000002')::text ~ 'Finish sign-up' and close_benefit_sign_up('11111111-0000-0000-0000-000000000002') ->> 'say' ~ '^1 person kept', 'Then sign-up is finished again, and she keeps what she had');
