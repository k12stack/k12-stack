-- Service records and pay plans (0570, 0571): which years count, who enters and who checks, our own year added from the calendars,
-- the paper; a plan's steps and ranges, who approves, a raise copied to next year, and pay rates that wait for a second person.
\i stacks/people/tests/hr_group_setup.sql

-- ===== What counts: the State's rule as the district's settings hold it =====
reset role;
select t_ok(_service_year_counts('2020-2021', 100, 90, 90, 180) and not _service_year_counts('2020-2021', 100, 89, 90, 180), 'Ninety full days count, and eighty-nine do not');
select t_ok(_service_year_counts('2020-2021', 50, 180, 90, 180) and not _service_year_counts('2020-2021', 50, 179, 90, 180), 'Half days count from one hundred and eighty');
select t_ok(_service_year_counts('1990-1991', 100, 85, 90, 180) and _service_year_counts('1975-1976', 100, 187, 90, 180) is null, 'Older years follow the older numbers, and the oldest are a person''s to decide');
set role authenticated;

-- ===== Entering and checking =====
select t_ok(t_allowed(save_service_year(null, :'TINA', '{"school_year":"2023-24","employer":"Sample Valley ISD","days":"187","position":"Teacher"}')), 'A specialist enters a year, and 2023-24 is read as 2023-2024');
select t_ok(t_allowed(save_service_year(null, :'TINA', '{"school_year":"2024-2025","employer":"Sample Valley ISD","days":"187"}')) and t_allowed(save_service_year(null, :'TINA', '{"school_year":"2025-2026","employer":"Sample Valley ISD","days":"60"}')), 'and two more');
select t_ok(not t_allowed(save_service_year(null, :'TINA', '{"school_year":"2024-2025","employer":"sample valley isd","days":"100"}')), 'The same year at the same district is not added twice');
select t_ok(not t_allowed(save_service_year(null, :'TINA', '{"school_year":"2024-2026","employer":"X","days":"100"}')) and not t_allowed(save_service_year(null, :'TINA', '{"school_year":"2024-2025","employer":"X","days":"400"}'))
  and not t_allowed(save_service_year(null, :'TINA', '{"school_year":"2022-2023","employer":"X","days":"many"}')) and not t_allowed(save_service_year(null, :'TINA', '{"school_year":"2022-2023","employer":"X","days":"10","decision":"Count"}')), 'A year that is not one, too many days, a word for a number, and a decision with no reason are refused');
select t_ok(not t_allowed(save_service_year(null, :'SPEC', '{"school_year":"2024-2025","employer":"X","days":"187"}')), 'Nobody enters their own');
select t_ok(shared_screen('hr', 'Service records', :'TINA') #>> '{tiles,0,value}' = '0', 'Nothing counts before a second person checks it');
select t_ok(not t_allowed(verify_service_years(null, :'TINA', null)), 'The one who entered them does not check them');
select pg_temp.as_(:'CLERK');
select t_ok(not t_allowed(verify_service_years(null, :'TINA', null)), 'nor does a clerk');
select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(save_service_year(null, :'TINA', '{"school_year":"2020-2021","employer":"X","days":"187"}')) and not t_allowed(shared_screen('hr', 'Service records', :'NED')) and (select count(*) from service_years) = 0, 'An employee changes nothing, and reads only their own');
select t_ok(jsonb_array_length(service_record_paper(:'TINA') -> 'blocks') > 0 and not t_allowed(service_record_paper(:'NED')), 'and prints their own record and nobody else''s');
select pg_temp.as_(:'NED');
select t_ok((select count(*) from service_years) = 0, 'A colleague sees none of it');
select pg_temp.as_(:'DIR');
select t_ok(verify_service_years(null, :'TINA', null) ->> 'checked' = '3', 'The director checks them');
reset role; select t_ok((select years = 2 and waiting = 0 from _service_credit(:'TINA')), 'and two of the three count: sixty days do not'); set role authenticated;
select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(save_service_year(look($q$select id from service_years where school_year = '2025-2026'$q$)::uuid, :'TINA', '{"school_year":"2025-2026","employer":"Sample Valley ISD","days":"95"}')) and look($q$select verified_at is null and jsonb_array_length(was) = 1 from service_years where school_year = '2025-2026'$q$) = 'true', 'Changing a checked year keeps what it said and asks for another check');
select pg_temp.as_(:'DIR'); select verify_service_years(null, :'TINA', null);
reset role; select t_ok((select years = 3 from _service_credit(:'TINA')), 'after which it counts'); set role authenticated;
select t_ok(not t_allowed(remove_service_year(look($q$select id from service_years where school_year = '2025-2026'$q$)::uuid, ' ')) , 'A year comes off only with a reason');

reset role; begin;
create function pg_temp.differs() returns int language plpgsql as $$
declare y int; p numeric; d numeric; i uuid; n int := 0; begin
  insert into service_years (person, school_year, kind, employer, days, verified_at) values ('00000000-0000-0000-0000-000000000027', '2000-2001', 'Another district', 'Grid', 0, now()) returning id into i;
  foreach y in array array[1970, 1977, 1978, 1997, 1998, 2015] loop foreach p in array array[25, 50, 99, 100] loop foreach d in array array[0, 84, 85, 89, 90, 169, 170, 179, 180, 187] loop
    update service_years set school_year = y || '-' || (y + 1), percent_day = p, days = d where id = i;
    if (select years = 1 from _service_credit('00000000-0000-0000-0000-000000000027')) is distinct from coalesce(_service_year_counts(y || '-' || (y + 1), p, d, 90, 180), false) then n := n + 1; end if;
  end loop; end loop; end loop;
  return n; end $$;
select t_ok(pg_temp.differs() = 0, 'A person''s count and the rule for one year agree on every kind of year');
rollback; set role authenticated;

-- ===== Requests, retirees, and our own year =====
select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(save_service_request(null, :'NED', 'Ask for it', 'Sample Valley ISD')) and jsonb_path_exists(shared_screen('hr', 'Service records'), '$.sections[*].rows[*] ? (@.title == "Ned Newhire")'), 'A record asked for stays on the screen until it comes');
select t_ok(not t_allowed(set_retiree(:'OTTO', current_date + 400)) and not t_allowed(set_retiree(:'SPEC', '2020-05-31')), 'A retiree''s day is not in the future, and nobody marks themselves');
select t_ok(not t_allowed(close_service_year('2027-2028')), 'A year that is not over is not added for everyone');
select t_ok(t_allowed(issue_service_record(:'TINA', 'Sample Valley ISD')) and look('select years = 3 and length(sha256) = 64 from service_records_issued') = 'true', 'A copy given to another district is kept as it was that day');
select t_ok(not exists (select 1 from information_schema.role_table_grants where table_name in ('service_years', 'service_requests', 'service_records_issued', 'pay_plans', 'pay_plan_lines', 'pay_stipends', 'pay_placements', 'pay_raises') and grantee in ('anon', 'authenticated') and privilege_type <> 'SELECT'), 'The tables are written only through their functions');

-- ===== A plan =====
select set_config('my.p', save_pay_plan(null, 'Teachers', '2026-2027', 'Steps', 'Yearly', 187, false) ->> 'id', false) <> '' as made;
select t_ok(bool_and(t_allowed(save_pay_plan_line(current_setting('my.p')::uuid, 'Teacher scale', s, 58000 + 500 * s))), 'Steps go on it') from generate_series(0, 10) s;
select t_ok(not t_allowed(save_pay_plan_line(current_setting('my.p')::uuid, 'Teacher scale', 3, null, 1, 2, 3)) and not t_allowed(save_pay_plan(null, 'teachers', '2026-2027', 'Steps')), 'A range does not go on steps, and a name is used once a year');
select t_ok(t_allowed(save_pay_stipend(current_setting('my.p')::uuid, 'Bilingual', 4000)) and place_people(current_setting('my.p')::uuid) ->> 'placed' = '2', 'Everyone whose position has that pay grade is placed');
select t_ok(look($q$select string_agg(step::text, ',' order by person) from pay_placements$q$) = '3,0', 'by the years a second person checked');
select t_ok(not t_allowed(place_person(current_setting('my.p')::uuid, :'NED', 'Teacher scale', 8)) and t_allowed(place_person(current_setting('my.p')::uuid, :'NED', 'Teacher scale', 8, null, null, 'Eight years out of state, record on its way')), 'A step past their years takes a reason');
select t_ok(t_allowed(submit_pay_plan(current_setting('my.p')::uuid)) and not t_allowed(save_pay_plan_line(current_setting('my.p')::uuid, 'Teacher scale', 0, 99000)), 'A plan that waits does not change');
select t_ok(not t_allowed(approve_pay_plan(current_setting('my.p')::uuid, current_date - 1, '9.A')), 'Its maker does not approve it');
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(approve_pay_plan(current_setting('my.p')::uuid, current_date + 30, '9.A')) and t_allowed(approve_pay_plan(current_setting('my.p')::uuid, current_date - 1, '9.A')), 'The director does, with the day the Board adopted it');
select t_ok((shared_screen('hr', 'Pay plans', current_setting('my.p'), null, true) -> 'actions')::text ~ 'apply_pay_plan' and not (shared_screen('hr', 'Pay plans', current_setting('my.p')) -> 'actions')::text ~ 'apply_pay_plan' and shared_screen('hr', 'Pay plans', current_setting('my.p')) ->> 'note' ~ 'website', 'Pay rates are made from it on the website, and the phone says so');

-- ===== Next year: a raise, then pay rates =====
select set_config('my.n', copy_pay_plan(current_setting('my.p')::uuid, '2027-2028', 3, 0) ->> 'id', false) <> '' as made;
select t_ok(look($q$select amount from pay_plan_lines where plan = current_setting('my.n')::uuid and step = 0$q$)::numeric = 59740, 'Three percent on every step');
select t_ok(t_allowed(place_people(current_setting('my.n')::uuid)) and look($q$select max(step) from pay_placements where plan = current_setting('my.n')::uuid$q$) = '9', 'and each person moves up one');
select t_ok(t_allowed(place_person(current_setting('my.n')::uuid, :'TINA', 'Teacher scale', 0)), 'One is put lower, to see it caught');
select t_ok(not t_allowed(apply_pay_plan(current_setting('my.n')::uuid)), 'A draft makes no pay rates');
select submit_pay_plan(current_setting('my.n')::uuid); select pg_temp.as_(:'CHRO'); select t_ok(t_allowed(approve_pay_plan(current_setting('my.n')::uuid, current_date, '9.B')), 'The chief approves the director''s copy');
select set_config('my.a', apply_pay_plan(current_setting('my.n')::uuid)::text, false) <> '' as made;
select t_ok(current_setting('my.a')::jsonb ->> 'made' = '1' and current_setting('my.a')::jsonb ->> 'left_out' = '1', 'One rate is made, and the person whose pay would go down is left out');
select t_ok((select r.status = 'Pending' and r.annual_rate = round((58000 + 500 * 9) * 1.03, 2) and r.contract_amount = r.annual_rate and abs(r.check_amount * (r.checks - 1) + r.last_check - r.contract_amount) < 0.01 from pay_rates r where r.file = (current_setting('my.a')::jsonb ->> 'file')::uuid), 'It waits, at the plan''s amount, and its checks add up to it');
select t_ok(not t_allowed(approve_pay_rate_file((current_setting('my.a')::jsonb ->> 'file')::uuid)), 'Whoever made it does not approve it');
select t_ok(pay_rate_files()::text ~ 'Teachers 2027-2028', 'and the list says which plan it came from');
select t_ok(not t_allowed(put_away_pay_plan(current_setting('my.n')::uuid)), 'A plan with rates waiting stays');
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(approve_pay_rate_file((current_setting('my.a')::jsonb ->> 'file')::uuid)), 'A second person does');
select t_ok(not t_allowed(apply_pay_plan(current_setting('my.n')::uuid)), 'and nobody gets a second one');
select pg_temp.as_(:'PRIN');
select t_ok((select count(*) from pay_placements) = 0 and not t_allowed(shared_screen('hr', 'Pay plans')), 'A principal sees no one''s pay here');

-- ===== From a sheet =====
select pg_temp.as_(:'SPEC');
select t_ok(import_rows('service_years', '[{"employee_id":"E-26","school_year":"2024-2025","employer":"Other ISD","days":"187"},{"employee_id":"NOBODY","school_year":"2024-2025","employer":"Other ISD","days":"187"}]', false)::text ~ 'NOBODY', 'A sheet of years names the row it cannot read');
select t_ok(import_rows('service_years', '[{"employee_id":"E-26","school_year":"2024-2025","employer":"Other ISD","days":"187"}]', true) ->> 'status' = 'Committed' and look($q$select source = 'From a file' and verified_at is null from service_years where employer = 'Other ISD'$q$) = 'true', 'What loads still waits for a second person');
select t_ok(import_rows('pay_plan_lines', '[{"plan":"Operations","school_year":"2027-2028","basis":"Hourly","grade":"Auxiliary 2","low":"15","middle":"18","high":"22"}]', true) ->> 'status' = 'Committed' and look($q$select kind = 'Ranges' and basis = 'Hourly' and status = 'Draft' from pay_plans where name = 'Operations'$q$) = 'true', 'A sheet of amounts starts a draft plan');
