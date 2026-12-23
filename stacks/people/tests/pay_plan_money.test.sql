-- Pay plans and service years, to the cent and to the person (0570, 0571, 0573): nobody who wrote on a plan or a job description approves
-- it; last year's stipends aren't paid twice; a step doesn't follow someone to another pay grade; whoever starts late is paid for the
-- days that are left; hourly pay stays hourly; and a year of service counts once, for every position held in it.
\i stacks/people/tests/hr_group_setup.sql
\set LATE '00000000-0000-0000-0000-000000000030'
\set HANA '00000000-0000-0000-0000-000000000031'
\set DUO '00000000-0000-0000-0000-000000000032'
reset role;
insert into auth.users (id) values (:'LATE'), (:'HANA'), (:'DUO');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values (:'LATE', :'LATE', 'Lara Late', 'Teacher', 1, 'E-30'), (:'HANA', :'HANA', 'Hana Hourly', 'Aide', 1, 'E-31'), (:'DUO', :'DUO', 'Dee Duo', 'Teacher', 1, 'E-32');
set role authenticated;
select pg_temp.as_(:'DIR');
select save_position('T-5', 'Teacher', 'RBE', null, '187SEP', 0.5, null, null, 'Teacher scale', null, 'P-1'), save_position('A-1', 'Aide', 'RBE', null, '187SEP', 0.5, null, null, 'Aide 1', null, 'P-1'), save_position('T-6', 'Teacher', 'RBE', null, '187SEP', 0.5, null, null, 'Other scale', null, 'P-1');
select save_position('T-7', 'Teacher', 'RBE', null, '187SEP', 0.5, null, null, 'Other scale', null, 'P-1');
select pg_temp.as_(:'SPEC');
select record_background_check(p, '2026-07-01', 'Cleared'), record_registry_check(p, '2026-07-01', 'Not listed') from unnest(array[:'LATE', :'HANA', :'DUO']::uuid[]) p;
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(hire_employee(:'LATE', 'T-5', '2027-01-04')) and t_allowed(hire_employee(:'HANA', 'A-1', '2026-08-10')) and t_allowed(hire_employee(:'DUO', 'T-6', '2026-08-10')), 'One starts in January, one is paid by the hour, one will hold two halves');

-- ===== Everyone who wrote on it =====
select pg_temp.as_(:'SPEC');
select set_config('my.p', save_pay_plan(null, 'Teachers', '2026-2027', 'Steps', 'Yearly', 187, false) ->> 'id', false) <> '' as made;
select bool_and(t_allowed(save_pay_plan_line(current_setting('my.p')::uuid, g, s, 58000 + 500 * s))) from generate_series(0, 12) s, unnest(array['Teacher scale', 'Counselor scale']) g;
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(save_pay_stipend(current_setting('my.p')::uuid, 'Bilingual', 4000)), 'The director adds a stipend to the specialist''s plan');
select pg_temp.as_(:'SPEC');
select place_people(current_setting('my.p')::uuid) ->> 'placed' = '3' as placed;
select place_person(current_setting('my.p')::uuid, :'TINA', 'Teacher scale', 8, null, null, 'Eight years out of state'), place_person(current_setting('my.p')::uuid, :'NED', 'Teacher scale', 8, null, null, 'Eight years out of state');
select t_ok(t_allowed(submit_pay_plan(current_setting('my.p')::uuid)), 'The specialist sends it');
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(approve_pay_plan(current_setting('my.p')::uuid, current_date, '9.A')) and not (shared_screen('hr', 'Pay plans', current_setting('my.p')) -> 'actions')::text ~ 'approve_pay_plan', 'so the director doesn''t approve it, though someone else sent it');
select pg_temp.as_(:'CHRO');
select t_ok(t_allowed(approve_pay_plan(current_setting('my.p')::uuid, current_date, '9.A')), 'The chief, who wrote none of it, does');
select pg_temp.as_(:'SPEC');
select set_config('my.jd', save_job_description(null, '{"code":"JD-Z","title":"Aide","category":"Paraprofessional","duties":"Help.","qualifications":"A diploma."}') ->> 'id', false) <> '' as made;
select pg_temp.as_(:'MONA'); select save_job_description(current_setting('my.jd')::uuid, '{"code":"JD-Z","title":"Aide","category":"Paraprofessional","duties":"Help in class.","qualifications":"A diploma."}');
select pg_temp.as_(:'SPEC'); select save_job_description(current_setting('my.jd')::uuid, '{"code":"JD-Z","title":"Aide","category":"Paraprofessional","duties":"Help in class, and at lunch.","qualifications":"A diploma."}');
select pg_temp.as_(:'MONA');
select t_ok(not t_allowed(approve_job_description(current_setting('my.jd')::uuid)) and not (shared_screen('hr', 'Job descriptions', current_setting('my.jd')) -> 'actions')::text ~ 'approve_job_description', 'A manager who changed a draft doesn''t approve it, though someone changed it again after');
select pg_temp.as_(:'DIR'); select t_ok(t_allowed(approve_job_description(current_setting('my.jd')::uuid)), 'Someone who wrote none of it does');
select pg_temp.as_(:'SPEC'); select save_job_description(current_setting('my.jd')::uuid, '{"code":"JD-Z","title":"Aide","category":"Paraprofessional","duties":"Help in class.","qualifications":"A diploma."}');
select pg_temp.as_(:'MONA'); select t_ok(t_allowed(approve_job_description(current_setting('my.jd')::uuid)), 'and writing on version 1 doesn''t keep anyone from approving version 2');

-- ===== Starting in January =====
select set_config('my.a', apply_pay_plan(current_setting('my.p')::uuid) ->> 'file', false) <> '' as made;
select t_ok(look($q$select r.effective = '2027-01-04' and r.annual_rate = 29000 and r.days_paid < r.contract_days and r.contract_amount < 29000 and (m ->> 'contract_amount')::numeric = r.contract_amount and (m ->> 'days_paid')::int = r.days_paid and (m ->> 'checks')::int = r.checks
  and (m ->> 'check_amount')::numeric = r.check_amount and (m ->> 'last_check')::numeric = r.last_check and (m ->> 'first_check')::date = r.first_check and (m ->> 'daily_rate')::numeric = r.daily_rate
  from pay_rates r, lateral _hr_pay_math(r.calendar, r.effective, 'Salaried', r.annual_rate, null, 8) m where r.person = '00000000-0000-0000-0000-000000000030'$q$) = 'true', 'Half a job from January 4 is paid for the days that are left, the same as a rate entered by hand');

-- ===== Next year's steps =====
select pg_temp.as_(:'DIR'); select save_position('T-1', 'Counselor', 'RBE', null, '187SEP', 1, null, null, 'Counselor scale', null, 'P-1');
select set_config('my.n', copy_pay_plan(current_setting('my.p')::uuid, '2027-2028', 2, 0) ->> 'id', false) <> '' as made;
select t_ok(t_allowed(place_people(current_setting('my.n')::uuid)), 'Next year is placed');
select t_ok(look(format('select step from pay_placements where plan = %L and person = %L', current_setting('my.n'), :'NED')) = '9', 'The same pay grade: one step more');
select t_ok(look(format('select step from pay_placements where plan = %L and person = %L', current_setting('my.n'), :'TINA')) = '1', 'Another pay grade: by the years on their record, not the old step');
select t_ok(look(format('select step = 0 and why ~ ''Same step'' from pay_placements where plan = %L and person = %L', current_setting('my.n'), :'LATE')) = 'true', 'Half days since January don''t make a year, so the step holds and says why');

select set_config('my.n2', copy_pay_plan(current_setting('my.p')::uuid, '2028-2029', 0, 0) ->> 'id', false) <> '' as made; select place_people(current_setting('my.n2')::uuid);
select t_ok(look(format('select step from pay_placements where plan = %L and person = %L', current_setting('my.n2'), :'NED')) = '8', 'When a year was skipped, nobody drops below the step they had');
select submit_pay_plan(current_setting('my.n2')::uuid); select pg_temp.as_(:'CHRO'); select approve_pay_plan(current_setting('my.n2')::uuid, current_date, '9.A'); select pg_temp.as_(:'DIR');
select set_config('my.n3', copy_pay_plan(current_setting('my.n2')::uuid, '2029-2030', 0, 0) ->> 'id', false) <> '' as made; select place_people(current_setting('my.n3')::uuid);
select t_ok(look(format('select step = 9 and why ~ ''no work calendar'' from pay_placements where plan = %L and person = %L', current_setting('my.n3'), :'NED')) = 'true', 'With no calendar to tell by, a year counts as a full one, and it says so');

-- ===== A range, with a stipend =====
select set_config('my.o', save_pay_plan(null, 'Operations', '2026-2027', 'Ranges', 'Yearly', 187, false, 0, 'Their own pay') ->> 'id', false) <> '' as made;
select save_pay_plan_line(current_setting('my.o')::uuid, 'Auxiliary 2', null, null, 30000, 36000, 44000), save_pay_stipend(current_setting('my.o')::uuid, 'Lead', 1000);
select t_ok(t_allowed(place_person(current_setting('my.o')::uuid, :'OTTO', 'Auxiliary 2', null, 32000, array(select look('select id from pay_stipends where name = ''Lead''')::uuid))), 'A custodian at 32,000 with a stipend of 1,000');
select submit_pay_plan(current_setting('my.o')::uuid); select pg_temp.as_(:'CHRO'); select approve_pay_plan(current_setting('my.o')::uuid, current_date, '9.B');
select pg_temp.as_(:'MONA'); select set_config('my.f', apply_pay_plan(current_setting('my.o')::uuid) ->> 'file', false) <> '' as made;
select pg_temp.as_(:'DIR'); select t_ok(t_allowed(approve_pay_rate_file(current_setting('my.f')::uuid)) and look(format('select annual_rate from pay_rates where person = %L', :'OTTO')) = '33000.00', 'is paid 33,000');
select set_config('my.q', copy_pay_plan(current_setting('my.o')::uuid, '2027-2028', 5, 0) ->> 'id', false) <> '' as made;
select t_ok(t_allowed(place_people(current_setting('my.q')::uuid)) and look(format('select amount || '' '' || new_year from _pay_plan_people(%L)', current_setting('my.q'))) = '33600.00 34600.00', 'Next year the raise is on 32,000, and the stipend is paid once');

-- ===== By the hour =====
select set_config('my.h', save_pay_plan(null, 'Aides', '2026-2027', 'Ranges', 'Hourly') ->> 'id', false) <> '' as made;
select save_pay_plan_line(current_setting('my.h')::uuid, 'Aide 1', null, null, 15, 18, 22), save_pay_stipend(current_setting('my.h')::uuid, 'Lead', 500);
select place_people(current_setting('my.h')::uuid);
select t_ok(look(format('select hours = 4 and new_year = round(15 * 4 * days, 2) from _pay_plan_people(%L)', current_setting('my.h'))) = 'true', 'Half a job is four hours a day, not eight');
select place_person(current_setting('my.h')::uuid, :'HANA', 'Aide 1', null, 16, array(select look(format('select id from pay_stipends where plan = %L', current_setting('my.h')))::uuid));
select t_ok(shared_screen('hr', 'Pay plans', current_setting('my.h'))::text ~ 'Enter their pay by hand', 'Hourly pay with a yearly stipend is marked to enter by hand');
select submit_pay_plan(current_setting('my.h')::uuid); select pg_temp.as_(:'CHRO'); select approve_pay_plan(current_setting('my.h')::uuid, current_date, '9.C');
select pg_temp.as_(:'MONA'); select t_ok(not t_allowed(apply_pay_plan(current_setting('my.h')::uuid)) and look(format('select count(*) from pay_rates where person = %L', :'HANA')) = '0', 'and never turned into a salary');

-- ===== A year of service =====
reset role;
insert into position_assignments (person, position, starts) select :'DUO', id, '2026-08-10' from positions where code = 'T-7';
select t_ok((select pct = 100 and n = (select count(*) from calendar_workdays where calendar = _hr_calendar('187SEP', '2026-2027')) from _year_worked('2026-2027') where person = :'DUO'), 'Two halves at once are a whole day');
update position_assignments set ends = '2026-12-31' where person = :'DUO' and position = (select id from positions where code = 'T-6'); update position_assignments set starts = '2027-01-01' where person = :'DUO' and position = (select id from positions where code = 'T-7');
select t_ok((select pct = 50 and n = (select count(*) from calendar_workdays where calendar = _hr_calendar('187SEP', '2026-2027')) from _year_worked('2026-2027') where person = :'DUO'), 'and one after the other are half a day, all year');
insert into leave_ledger (person, leave_type, school_year, entry_date, days, kind) values (:'NED', 'STPB', '2026-2027', '2026-08-10', 5, 'Grant'), (:'NED', 'STPB', '2026-2027', '2026-09-10', -2, 'Use'), (:'NED', 'STPB', '2026-2027', '2026-09-11', 2, 'Reversal');
set role authenticated;
select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(close_service_year('2026-2027', :'NED')) and look(format('select personal_earned = 5 and personal_used = 0 from service_years where person = %L and source = ''Our own records''', :'NED')) = 'true', 'A cancelled absence isn''t leave used, or leave earned');
select save_service_year(null, :'OTTO', '{"school_year":"2020-2021","employer":"Other ISD","days":"187"}'), save_service_year(null, :'OTTO', '{"school_year":"2020-2021","kind":"Work experience","employer":"A shop","days":"200","decision":"Count","decision_why":"Welding"}');
select pg_temp.as_(:'DIR'); select verify_service_years(null, :'OTTO', null);
select t_ok(look(format('select _years_credited(%L)', :'OTTO')) = '1', 'One school year is one year of service, though they also worked outside a school in it');
select pg_temp.as_(:'CLERK');
select set_config('my.y', look(format('select id from service_years where person = %L and employer = ''Other ISD''', :'OTTO')), false) <> '' as found;
select t_ok(t_allowed(save_service_year(current_setting('my.y')::uuid, :'OTTO', '{"school_year":"2020-2021","employer":"Other ISD","days":"10"}')) and not t_allowed(remove_service_year(current_setting('my.y')::uuid, 'Typed twice')), 'A clerk doesn''t change a checked year and then take it off');
select pg_temp.as_(:'MONA'); select t_ok(t_allowed(remove_service_year(current_setting('my.y')::uuid, 'Typed twice')), 'A manager does, with a reason');
