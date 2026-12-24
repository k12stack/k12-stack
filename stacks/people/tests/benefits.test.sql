-- Benefits sign-up: a plan year, choices with family, the second person, and the deductions that follow (0617).
-- Run: core/tests/run.sh stacks/people/tests/benefits.test.sql
\i stacks/people/tests/hr_group_setup.sql
reset role;
insert into deduction_codes (code, name, side) values ('MED', 'Medical', 'employee'), ('MED_D', 'Medical, district', 'employer'), ('DENTAL', 'Dental', 'employee'), ('FSA', 'Flexible spending', 'employee'), ('UNION', 'Dues', 'employee') on conflict do nothing;
insert into pay_groups (id, name, frequency) values ('SEMI', 'Twice a month', 'semimonthly') on conflict do nothing;
update payroll_people set pay_group = 'SEMI' where person in (:'TINA', :'NED', :'PRIN');
insert into person_deductions (person, code, amount, starts) values (:'TINA', 'MED', 40, date '2026-01-01'), (:'TINA', 'UNION', 12, date '2026-01-01');
-- Everyone has been here a while, but Ned started ten days ago
update hr_employees set hire_date = current_date - 200 where person in (:'TINA', :'OTTO', :'PRIN');
update hr_employees set hire_date = current_date - 10 where person = :'NED';
-- The year began in the past, so today is inside it, and sign-up is open until tomorrow
select (date_trunc('month', current_date) - interval '2 months')::date as y1, (date_trunc('month', current_date) + interval '10 months')::date - 1 as y2, (date_trunc('month', current_date) + interval '1 month')::date as nx \gset
set role authenticated;

-- ===== a plan year =====
select pg_temp.as_(:'CLERK');
select t_ok(not t_allowed(save_benefit_year(null, 'This year', :'y1', :'y2', current_date - 5, current_date + 1, 31)), 'A clerk does not set up a year');
select pg_temp.as_(:'SPEC');
select t_ok(shared_screen('hr', 'Benefits')::text ~ 'No plan year yet', 'It starts empty and says what to do');
select set_config('my.y', save_benefit_year(null, 'This year', :'y1', :'y2', current_date - 5, current_date + 1, 31, 'The first of the next month', 'The end of that month', 'Keep what they have', null) ->> 'id', false) <> '' as made;
select t_ok(not t_allowed(save_benefit_year(null, 'Overlap', :'y1'::date + 30, :'y2'::date + 30, current_date, current_date, 31)) and not t_allowed(save_benefit_year(null, 'Backward', '2030-02-01', '2030-01-01', '2029-01-01', '2029-02-01', 31)) and not t_allowed(save_benefit_year(null, 'No days', '2030-01-01', '2030-12-31', '2029-01-01', '2029-02-01', 0)), 'Two years do not overlap, dates run forward, and the days to choose are the district''s to say');
select set_config('my.med', save_benefit_plan(null, current_setting('my.y')::uuid, '{"kind":"Medical","name":"Health HD","code":"med","district_code":"MED_D","minimum_value":true,"prices":{"Employee only":{"total":500,"employee":100},"Employee and children":{"total":900,"employee":400},"Employee and family":{"total":1500,"employee":1000},"Employee and spouse":{"total":null,"employee":null}}}') ->> 'id', false) <> '' as made;
select set_config('my.den', save_benefit_plan(null, current_setting('my.y')::uuid, '{"kind":"Dental","name":"Dental One","code":"DENTAL","offered_to":"Everyone","prices":{"Employee only":{"employee":24.5}}}') ->> 'id', false) <> '' as made;
select set_config('my.fsa', save_benefit_plan(null, current_setting('my.y')::uuid, '{"kind":"Flexible spending","name":"Spending account","most_yearly":3000}') ->> 'id', false) <> '' as made;
select t_ok(look('select count(*) from benefit_prices') = '4', 'A level with no price is not offered');
select t_ok(not t_allowed(save_benefit_plan(null, current_setting('my.y')::uuid, '{"kind":"Medical","name":"Upside down","prices":{"Employee only":{"total":50,"employee":100}}}')) and not t_allowed(save_benefit_plan(null, current_setting('my.y')::uuid, '{"kind":"Medical","name":"Free","prices":{}}')) and not t_allowed(save_benefit_plan(null, current_setting('my.y')::uuid, '{"kind":"Vision","name":"dental one","prices":{"Employee only":{"employee":5}}}')) and not t_allowed(save_benefit_plan(null, current_setting('my.y')::uuid, '{"kind":"Flexible spending","name":"Both","most_yearly":10,"prices":{"Employee only":{"employee":5}}}')), 'An employee never pays more than it costs, every plan has a price, and names are used once');
select pg_temp.as_(:'TINA');
select t_ok(not (shared_screen('campus', 'My benefits')::text ~ 'Health HD'), 'Employees do not see a year being set up');
select pg_temp.as_(:'DIR');
select t_ok(open_benefit_year(current_setting('my.y')::uuid) ->> 'reason' ~ 'no words', 'It does not open with nothing to agree to');
select pg_temp.as_(:'SPEC');
select save_benefit_year(current_setting('my.y')::uuid, 'This year', :'y1', :'y2', current_date - 5, current_date + 1, 31, null, null, null, 'I agree to these deductions. Test words.') ->> 'allowed' as words;
select t_ok(not t_allowed(open_benefit_year(current_setting('my.y')::uuid)), 'A specialist does not open it');
select pg_temp.as_(:'DIR');
select t_ok(open_benefit_year(current_setting('my.y')::uuid) ->> 'reason' ~ 'Spending account', 'A plan that costs people something needs a deduction code first');
select save_benefit_plan(current_setting('my.fsa')::uuid, null, '{"kind":"Flexible spending","name":"Spending account","most_yearly":3000,"code":"FSA"}') ->> 'allowed' as fixed;
select t_ok(open_benefit_year(current_setting('my.y')::uuid) ->> 'reason' ~ 'You set up or changed some of these plans', 'Whoever changed a plan does not open it');
select pg_temp.as_(:'CHRO');
select t_ok(t_allowed(open_benefit_year(current_setting('my.y')::uuid)) and not t_allowed(open_benefit_year(current_setting('my.y')::uuid)), 'The chief opens it, once');
select pg_temp.as_(:'SPEC');
select t_ok(not t_allowed(save_benefit_plan(current_setting('my.den')::uuid, null, '{"kind":"Dental","name":"Dental One","prices":{"Employee only":{"employee":30}}}')) and not t_allowed(take_out_benefit_plan(current_setting('my.den')::uuid)), 'A price does not move while people are choosing');

-- ===== Tina chooses =====
select pg_temp.as_(:'TINA');
select t_ok(shared_screen('campus', 'My benefits')::text ~ 'Health HD, employee and children: \$400.00 a month', 'She sees each plan and what it takes from her pay');
select t_ok(choose_my_benefit(current_setting('my.y')::uuid, 'Medical', current_setting('my.med'), 'Employee and children') ->> 'reason' ~ 'a child on your family list', 'Covering children needs a child');
select t_ok(not t_allowed(save_my_family(null, 'Kit 123-45-6789', 'Child', '2015-04-02')), 'A Social Security number does not go on the family list');
select set_config('my.kit', save_my_family(null, 'Kit Teacher', 'Child', '2015-04-02') ->> 'id', false) <> '', set_config('my.sam', save_my_family(null, 'Sam Teacher', 'Child', '2018-04-02') ->> 'id', false) <> '';
select t_ok(t_allowed(choose_my_benefit(current_setting('my.y')::uuid, 'Medical', current_setting('my.med'), 'Employee and children', array[current_setting('my.sam')::uuid])), 'With one, it is one step, and Sam is left out');
select t_ok(look('select count(*) from benefit_choice_lines where family = array[(select id from benefit_family where name = ''Kit Teacher'')] and employee = 400 and district = 500') = '1', 'at the price and the district''s part on file');
select look('select id from benefit_choices where status = ''Started''') as tc \gset
select t_ok(send_my_benefits(:'tc', 'Tina Teacher') ->> 'reason' ~ 'Dental, Flexible spending', 'Nothing is left out by mistake: it names what is still to choose');
select t_ok(not t_allowed(choose_my_benefit(current_setting('my.y')::uuid, 'Flexible spending', current_setting('my.fsa'), null, null, 4000)), 'No more than the most a person can set aside');
select t_ok(t_allowed(choose_my_benefit(current_setting('my.y')::uuid, 'Flexible spending', current_setting('my.fsa'), null, null, 1200)) and t_allowed(choose_my_benefit(current_setting('my.y')::uuid, 'Dental', 'none')), 'An amount for the year, and a plan turned down');
select t_ok(not t_allowed(send_my_benefits(:'tc', 'Someone Else')) and t_allowed(send_my_benefits(:'tc', 'tina  teacher')), 'She agrees by typing her own name');
select t_ok(not t_allowed(take_off_my_family(current_setting('my.kit')::uuid)) and t_allowed(take_off_my_family(current_setting('my.sam')::uuid)), 'A child who is covered stays on the list');
select t_ok(not t_allowed(check_benefits(:'tc', true)), 'She does not accept her own');
select pg_temp.as_(:'OTTO');
select t_ok(not t_allowed(send_my_benefits(:'tc', 'Otto Other')) and not t_allowed(drop_my_choices(:'tc')) and not (shared_screen('campus', 'My benefits')::text ~ 'Kit'), 'No one else sees or touches hers');
select t_allowed(choose_my_benefit(current_setting('my.y')::uuid, 'Medical', current_setting('my.med'), 'Employee only')), t_allowed(choose_my_benefit(current_setting('my.y')::uuid, 'Dental', current_setting('my.den'), 'Employee only')), t_allowed(choose_my_benefit(current_setting('my.y')::uuid, 'Flexible spending', 'none'));
select look('select id from benefit_choices where status = ''Started''') as oc \gset
select send_my_benefits(:'oc', 'Otto Other') ->> 'allowed' as sent;

-- ===== the second person, and Payroll =====
select pg_temp.as_(:'SPEC');
select t_ok(shared_screen('hr', 'Benefits')::text ~ 'Paper needed' and shared_screen('hr', 'Benefits')::text ~ '2 of 4', 'Human Resources sees who sent, who has not, and which needs a paper');
select t_ok(check_benefits(:'tc', true) ->> 'reason' ~ 'Kit Teacher' and not t_allowed(check_benefits(:'tc', true, null, 'certificate 123456789')), 'A new child needs a paper that someone saw, without its number');
select t_ok(accept_plain_benefits(current_setting('my.y')::uuid) ->> 'say' ~ '^1 person''s choices accepted. 1 still', 'The ones that need no paper go together');
select t_ok(t_allowed(check_benefits(:'tc', true, null, 'Birth certificate')), 'Tina''s is accepted on its own');
select t_ok(look(format('select string_agg(code || '' '' || amount || '' '' || starts || coalesce('' '' || ends, ''''), '', '' order by code, starts) from person_deductions where person = %L', :'TINA')) = format('FSA 50.00 %s %s, MED 40.00 2026-01-01 %s, MED 200.00 %s %s, MED_D 250.00 %s %s, UNION 12.00 2026-01-01', :'y1', :'y2', :'y1'::date - 1, :'y1', :'y2', :'y1', :'y2'), 'Payroll ends the old deduction, starts the new ones by the check, and leaves her dues alone');
select t_ok(look(format('select string_agg(what || '' '' || code, '', '' order by code) from benefit_pay_notes where person = %L', :'OTTO')) = 'No pay group DENTAL, No pay group MED, No pay group MED_D', 'Otto has no pay group, so Payroll is told');
reset role;
insert into role_assignments (person_id, department_id, role) values (:'PRIN', 'payroll', 'Specialist');
set role authenticated;
select pg_temp.as_(:'PRIN');
select look('select min(id) from benefit_pay_notes') as nid \gset
select t_ok(shared_screen('business_office', 'Benefit deductions', null, null, true)::text ~ 'settle_benefit_note' and not shared_screen('business_office', 'Benefit deductions')::text ~ 'settle_benefit_note', 'Payroll settles it on the website; the phone shows it');
select t_ok(settle_benefit_note(:'nid') ->> 'reason' ~ 'still has no pay group', 'and not before there is a pay group');
reset role; update payroll_people set pay_group = 'SEMI' where person = :'OTTO'; set role authenticated;
select t_ok(look(format('select count(*) || '' '' || sum(amount) from person_deductions where person = %L', :'OTTO')) = '3 262.25' and look('select count(*) from benefit_pay_notes where done_at is null') = '0', 'With a pay group they start by themselves: half of 100, 24.50 and 400');

-- ===== a new employee, and a life event =====
select pg_temp.as_(:'NED');
reset role; update benefit_years set sign_up_to = current_date - 1 where true; set role authenticated;
select t_ok(shared_screen('campus', 'My benefits')::text ~ ('It starts ' || look(format('select _gc_day(%L)', :'nx'))) or (date_trunc('month', current_date - 10) <> date_trunc('month', current_date)), 'Someone hired ten days ago still chooses, and it starts the first of the next month');
select t_allowed(choose_my_benefit(current_setting('my.y')::uuid, 'Medical', current_setting('my.med'), 'Employee only')) as ned;
select pg_temp.as_(:'PRIN');
select t_ok(not t_allowed(choose_my_benefit(current_setting('my.y')::uuid, 'Medical', current_setting('my.med'), 'Employee only')), 'Someone who has been here does not choose after sign-up ends');
select t_ok(not t_allowed(start_my_life_event('Marriage', current_date - 60)), 'nor long after a change');
select pg_temp.as_(:'TINA');
select t_ok(t_allowed(start_my_life_event('Birth or adoption', current_date - 3)) and not t_allowed(start_my_life_event('Marriage', current_date)), 'A new child opens them again, one change at a time');
select look('select id from benefit_choices where status = ''Started'' and event is not null') as te \gset
select t_ok(look(format('select string_agg(kind || '' '' || employee, '', '' order by kind) from benefit_choice_lines where choice = %L', :'te')) = 'Dental 0.00, Flexible spending 100.00, Medical 400.00', 'It starts from what she has');
select save_my_family(null, 'Bo Teacher', 'Child', current_date - 3) ->> 'allowed' as bo;
select t_ok(t_allowed(choose_my_benefit(current_setting('my.y')::uuid, 'Medical', current_setting('my.med'), 'Employee and children')) and t_allowed(send_my_benefits(:'te', 'Tina Teacher')), 'She adds Bo and sends it');
select pg_temp.as_(:'SPEC');
select t_ok(not t_allowed(accept_plain_benefits(current_setting('my.y')::uuid)), 'A life event is never accepted in a group');
select t_ok(t_allowed(check_benefits(:'te', false, null, null, 'Bring the birth certificate')), 'It can go back');
select pg_temp.as_(:'TINA');
select t_ok(shared_screen('campus', 'My benefits') ->> 'note' ~ 'Bring the birth certificate' and t_allowed(send_my_benefits(:'te', 'Tina Teacher')), 'with words she sees, and she sends it again');
select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(check_benefits(:'te', true, null, 'Birth certificate')), 'Accepted');
select t_ok(look(format('select string_agg(code || '' '' || starts || '' '' || ends, '', '' order by starts) from person_deductions where person = %L and code = ''MED'' and amount = 200', :'TINA')) = format('MED %s %s, MED %s %s', :'y1', current_date - 4, current_date - 3, :'y2'), 'The deductions change on the day it starts');
select t_ok(look(format('select cardinality(l.family) from benefit_choice_lines l where l.choice = _benefits_on(%L, current_date) and l.kind = ''Medical''', :'TINA')) = '2', 'and both children are covered');

-- ===== checks already paid at the old amount =====
reset role;
insert into pay_runs (id, pay_group, pay_date, status) values ('PR-B1', 'SEMI', current_date - 1, 'Released');
insert into pay_run_lines (run, person, kind, code, amount, explanation) values ('PR-B1', :'TINA', 'earning', 'REG', 2000, ''), ('PR-B1', :'TINA', 'deduction', 'MED', 40, '');
select payroll_on_benefits(max(id)) from events where name = 'people.benefits.accepted';
select t_ok((select amount = 160 and checks = 1 from benefit_pay_notes where person = :'TINA' and code = 'MED' and what = 'Checks already paid'), 'A check that took too little is named, with the amount');
select payroll_on_benefits(max(id)) from events where name = 'people.benefits.accepted';
select t_ok((select count(*) = 1 from benefit_pay_notes where person = :'TINA' and code = 'MED' and done_at is null), 'and it is named once');
update benefit_pay_notes set done_at = now() where person = :'TINA' and what = 'Checks already paid';
select payroll_on_benefits(max(id)) from events where name = 'people.benefits.accepted'; select payroll_on_benefits(min(id)) from events where name = 'people.benefits.accepted' and payload::text ~ :'TINA';
select t_ok((select count(*) = 0 from benefit_pay_notes where person = :'TINA' and done_at is null and code = 'MED') and (select count(*) = 2 from person_deductions where person = :'TINA' and code = 'MED' and amount = 200), 'Once settled it is not named again, and hearing an old event again changes nothing');
-- a code Payroll did not have yet: added later, and the later choice still wins
delete from person_deductions where code = 'FSA'; delete from deduction_codes where code = 'FSA'; delete from benefit_pay_notes;
select payroll_on_benefits(max(id)) from events where name = 'people.benefits.accepted';
set role authenticated;
select pg_temp.as_(:'PRIN');
select look('select id from benefit_pay_notes where what = ''No code''') as nc \gset
select t_ok(not t_allowed(settle_benefit_note(:'nc')), 'A missing code is not settled until it is there');
reset role; insert into deduction_codes (code, name, side) values ('FSA', 'Flexible spending', 'employee'); set role authenticated;
select t_ok(t_allowed(settle_benefit_note(:'nc')) and look(format('select string_agg(amount || '' '' || starts || '' '' || ends, '', '' order by starts) from person_deductions where person = %L and code = ''FSA''', :'TINA')) = format('50.00 %s %s, 50.00 %s %s', :'y1', current_date - 4, current_date - 3, :'y2') and look(format('select count(*) from person_deductions where person = %L and code = ''MED'' and amount = 200', :'TINA')) = '2', 'Then the deduction is written for every choice that had it');

-- ===== the next year, and those who do not answer =====
set role authenticated;
select pg_temp.as_(:'SPEC');
select set_config('my.n', save_benefit_year(null, 'Next year', :'y2'::date + 1, (:'y2'::date + interval '1 year')::date, current_date - 3, current_date + 1, 31, null, null, null, 'Words') ->> 'id', false) <> '' as made;
select t_ok(look(format('select count(*) from benefit_prices b join benefit_plans p on p.id = b.plan where p.year = %L', current_setting('my.n'))) = '4', 'Last year''s plans and prices come along');
select look(format('select id from benefit_plans where year = %L and name = ''Health HD''', current_setting('my.n'))) as med2 \gset
select t_allowed(save_benefit_plan(:'med2', null, '{"kind":"Medical","name":"Health HD","code":"MED","district_code":"MED_D","minimum_value":true,"prices":{"Employee only":{"total":520,"employee":110},"Employee and children":{"total":950,"employee":430}}}')) as raised;
select pg_temp.as_(:'CHRO');
select t_allowed(open_benefit_year(current_setting('my.n')::uuid)) as opened;
select t_ok(not t_allowed(close_benefit_sign_up(current_setting('my.n')::uuid)), 'Sign-up is not finished while it runs');
reset role; update benefit_years set sign_up_to = current_date - 1 where id = current_setting('my.n')::uuid; set role authenticated;
select t_ok(close_benefit_sign_up(current_setting('my.n')::uuid) ->> 'say' = '2 people kept what they had. 2 people are with nothing.', 'Those who had something keep it, and the rest are counted');
select t_ok(look(format('select string_agg(code || '' '' || amount, '', '' order by code) from person_deductions where person = %L and starts = %L', :'TINA', :'y2'::date + 1)) = 'FSA 50.00, MED 215.00, MED_D 260.00', 'at the new year''s price, from its first day');
select t_ok(not (shared_screen('campus', 'My benefits')::text ~ 'Tina'), 'The chief''s own screen is the chief''s');

-- ===== from the old system =====
reset role; delete from benefit_choices where person = :'PRIN'; set role authenticated;
select pg_temp.as_(:'SPEC');
reset role;
select t_ok((people_benefit_family_row('{"employee_id":"E-24","name":"Lee Principal","relation":"Child","born":"2012-01-01"}') ->> 'allowed')::boolean and not (people_benefit_family_row('{"employee_id":"E-24","name":"Lee 123456789","relation":"Child","born":"2012-01-01"}') ->> 'allowed')::boolean, 'Family members load, with no long number');
select t_ok((people_benefit_choice_row('{"employee_id":"E-24","plan_year":"This year","plan":"Health HD","covers":"Employee and children"}') ->> 'allowed')::boolean and not (people_benefit_choice_row('{"employee_id":"E-24","plan_year":"This year","plan":"Nope"}') ->> 'allowed')::boolean, 'and what people have');
select t_ok((select status = 'Sent' and why = 'From a file' from benefit_choices where person = :'PRIN'), 'waiting for a second person');
set role authenticated;
select pg_temp.as_(:'SPEC');
select t_ok(not t_allowed(accept_plain_benefits(current_setting('my.y')::uuid)) and not t_allowed(check_benefits(look(format('select id from benefit_choices where person = %L', :'PRIN'))::uuid, true)), 'who is not the one who loaded it');
select pg_temp.as_(:'DIR');
select t_ok(accept_plain_benefits(current_setting('my.y')::uuid) ->> 'say' ~ '^1 person', 'who accepts the file in one step');
