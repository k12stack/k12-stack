-- Payroll's 1095-C file, from the forms Human Resources finished (0618). Every number here is made up (see full_numbers.test.sql).
-- Run: core/tests/run.sh stacks/payroll/tests/health_form_file.test.sql
\set CFO  '00000000-0000-0000-0000-000000000003'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set E1   '00000000-0000-0000-0000-0000000000e4'
\set E2   '00000000-0000-0000-0000-0000000000e5'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false), set_config('k12.numbers_key', repeat('n', 40), false);
update organizations set kind = 'demo' where id = current_org();
insert into auth.users (id) values (:'PAM'), (:'E1'), (:'E2');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'E1', :'E1', 'Eva Salas', 'Teacher', 1, 'E-1'), (:'E2', :'E2', 'Ed Cole', 'Driver', 1, 'E-3');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager');
update authority_rules set department = 'payroll' where action like 'payroll.%';
insert into payroll_people (person, employee_id, status) values (:'E1', 'E-1', 'Active'), (:'E2', 'E-3', 'Active');
create function pg_temp.me(p text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p, false), set_config('request.jwt.claims', jsonb_build_object('sub', p, 'aal', 'aal2', 'amr', jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, false) $$;
select _keep_number('person', :'E1', 'tax', 'ssn', '{"number":"666123456"}', '{}'), _keep_number('person', :'E1', 'facts', null, '{"first":"Eva","middle":"Quinn","last":"Salas","street":"1 Made Up Ln","city":"Demo","state":"TX","zip":"77000"}', '{}');
update locked_numbers set status = 'Verified', effective = '2026-01-01' where kind <> 'facts';
insert into health_forms (person, year, months, plan_start, covered) values
  (:'E1', 2025, (select jsonb_agg(case when g < 3 then '{"l14":"1H","l16":"2A"}'::jsonb else '{"l14":"1E","l15":100.5,"l16":"2C"}' end order by g) from generate_series(1, 12) g), '09', '[{"name":"Kit, Jr","born":"2015-04-02","months":[3,4]}]'),
  (:'E2', 2025, (select jsonb_agg('{"l14":"1H"}'::jsonb) from generate_series(1, 12) g), '00', '[]');
set role authenticated;
select pg_temp.me(:'CFO');
select save_district_filing('{"legal_name":"Demo Independent School District #1","ein":"00-7654321","street":"100 Practice Way #4","city":"Demo","state":"tx","zip":"770001234","contact_name":"Pam Lee","contact_phone":"555-010-0100","contact_email":"pam@demo.example"}') ->> 'allowed' as filing;
select pg_temp.me(:'E1');
select t_ok(not t_allowed(health_form_file(2025)) and not t_allowed(make_1095c_file(2025)), 'Only Payroll');
select pg_temp.me(:'PAM');
select t_ok(make_1095c_file(2025) ->> 'reason' ~ 'hasn''t finished', 'Nothing is made before Human Resources finishes the year');
reset role; insert into health_form_years (year, finished_at) values (2025, now()); set role authenticated;
select pg_temp.me(:'PAM');
select t_ok(health_form_file(2025) -> 'gaps' @> '[{"name":"Ed Cole"}]' and (health_form_file(2025) ->> 'forms')::int = 2, 'Who has no verified number is named first');
select make_1095c_file(2025) as f \gset
select t_ok(t_allowed(:'f'::jsonb) and (:'f'::jsonb ->> 'lines')::int = 1 and :'f'::jsonb -> 'left_out' @> '[{"name":"Ed Cole","why":"No verified Social Security number."}]', 'The file holds who is ready, and says who is left out');
select t_ok((string_to_array(:'f'::jsonb ->> 'text', chr(13) || chr(10)))[2] = '2025,N,00-7654321,Demo Independent School District #1,100 Practice Way #4,Demo,TX,770001234,5550100100,E-1,666-12-3456,Eva,Quinn,Salas,,1 Made Up Ln,,Demo,TX,77000,09,' || repeat('1H,,2A,', 2) || repeat('1E,100.50,2C,', 10) || '"Kit, Jr",2015-04-02,3 4', 'One row for each form, with each month''s three lines and who was covered');
select t_ok(cardinality(string_to_array((string_to_array(:'f'::jsonb ->> 'text', chr(13) || chr(10)))[1], ',')) = 21 + 36 + 3, 'under one heading each');
select t_ok((make_1095c_file(2025) ->> 'again')::boolean and not t_allowed(make_1095c_file(2025, 'typo 123456789')) and t_allowed(make_1095c_file(2025, 'Lost the first one')), 'A second file needs a reason with no long number');
select t_ok(number_files_home('payroll')::text ~ '1095-c-2025.csv' and not number_files_home('payroll')::text ~ '666123456', 'It is on the list of files made, without the file');
