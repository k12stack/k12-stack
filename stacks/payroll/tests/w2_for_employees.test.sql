-- Each employee's own W-2 figures (0865). Run: core/tests/run.sh stacks/payroll/tests/w2_for_employees.test.sql
-- Every number here is made up (see full_numbers.test.sql).
\set CFO  '00000000-0000-0000-0000-000000000003'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set E1   '00000000-0000-0000-0000-0000000000e4'
\set E2   '00000000-0000-0000-0000-0000000000e5'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false), set_config('k12.numbers_key', repeat('n', 40), false);
update organizations set kind = 'demo' where id = current_org();
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'E1'), (:'E2');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'), (:'E1', :'E1', 'Eva Salas', 'Teacher', 1, 'E-1'), (:'E2', :'E2', 'Eli Hart', 'Custodian', 1, 'E-2');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist');
update authority_rules set department = 'payroll' where action like 'payroll.%';
insert into payroll_people (person, employee_id, status) values (:'E1', 'E-1', 'Active'), (:'E2', 'E-2', 'Active');
insert into pay_groups (id, name, frequency) values ('MON', 'Monthly', 'monthly') on conflict do nothing;
update earning_codes set federal_taxable = true, trs_creditable = true;
insert into deduction_codes (code, name, side, reduces_federal, reduces_medicare, reduces_trs, w2_box) values ('TSA', 'Annuity', 'employee', true, false, false, 'E');
create function pg_temp.me(p text, p_code boolean default true) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p, false),
         set_config('request.jwt.claims', jsonb_build_object('sub', p, 'aal', case when p_code then 'aal2' else 'aal1' end, 'amr', case when p_code then jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)) else '[]'::jsonb end)::text, false) $$;
create function pg_temp.why(p jsonb) returns text language sql as $$ select p ->> 'reason' $$;
create function pg_temp.box(p jsonb, p_label text) returns text language sql as $$ select f ->> 1 from jsonb_array_elements(p -> 'blocks') b, jsonb_array_elements(b -> 'x') f where b ->> 'k' = 'facts' and f ->> 0 like p_label || '%' limit 1 $$;
select _keep_number('person', :'E1', 'tax', 'ssn', '{"number":"666123456"}', '{}'), _keep_number('person', :'E1', 'facts', null, '{"first":"Eva","middle":"Q","last":"Salas","street":"1 Made Up Ln","city":"Demo","state":"TX","zip":"77000"}', '{}'), _keep_number('person', :'E2', 'tax', 'ssn', '{"number":"666223456"}', '{}');
update locked_numbers set status = 'Verified', effective = '2026-01-01' where kind = 'tax';
insert into pay_runs (id, pay_group, pay_date, status, released_at) values ('PR-W', 'MON', '2026-01-30', 'Released', now());
insert into paychecks (id, run, person, gross, net, number, pay_date) values ('PC-W1', 'PR-W', :'E1', 5000, 3500, 1, '2026-01-30'), ('PC-W2', 'PR-W', :'E2', 2000, 1500, 2, '2026-01-30');
insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation) values ('PR-W', :'E1', 'earning', 'REG', 5000, '{}', 't'), ('PR-W', :'E1', 'tax', 'TRS', 412.50, '{"wage":5000}', 't'), ('PR-W', :'E1', 'tax', 'FIT', 400, '{}', 't'), ('PR-W', :'E1', 'tax', 'MED', 72.50, '{"wage":5000}', 't'), ('PR-W', :'E1', 'deduction', 'TSA', 100, '{}', 't'),
  ('PR-W', :'E2', 'earning', 'REG', 2000, '{}', 't'), ('PR-W', :'E2', 'tax', 'MED', 29, '{"wage":2000}', 't');

set role authenticated;
select pg_temp.me(:'E1');
select t_ok(my_w2s() -> 'years' = '[]' and pg_temp.why(w2_paper(null, 2026)) like 'There is no W-2 copy for 2026 yet%', 'Before Payroll gives them there is nothing to see');
select pg_temp.me(:'PAM');
select t_ok(pg_temp.why(give_w2_copies(2026)) like 'The district''s own details%', 'It takes the district''s own details first, like the file');
reset role;
insert into district_filing (legal_name, ein, street, city, state, zip, contact_name, contact_phone, contact_email) values ('Demo Independent School District', '007654321', '100 Practice Way', 'Demo', 'TX', '77000', 'Pam Lee', '5550100100', 'pam@demo.example');
set role authenticated;
select pg_temp.me(:'PAT'); select t_ok(not t_allowed(give_w2_copies(2026)), 'A specialist can''t give them');
select pg_temp.me(:'PAM', false); select t_ok(pg_temp.why(give_w2_copies(2026)) like 'Enter a code%', 'and it takes a fresh code');
select pg_temp.me(:'PAM');
select give_w2_copies(2026) as g \gset
select t_ok((:'g'::jsonb ->> 'given')::int = 1 and :'g'::jsonb -> 'left_out' = '[{"why": "No legal name and address.", "name": "Eli Hart"}]', 'One given; the one it can''t give is named, with why');
select t_ok((w2_copies_status(2026) ->> 'given')::int = 1, 'and counted');

select pg_temp.me(:'E1', false);
select w2_paper(null, 2026) as w \gset
select t_ok(my_w2s() -> 'years' @> '[{"year": 2026, "corrected": false}]' and t_allowed(:'w'::jsonb), 'Eva opens her own');
select t_ok(pg_temp.box(:'w', '1  ') = '$4,487.50' and pg_temp.box(:'w', '2  ') = '$400.00' and pg_temp.box(:'w', '3  ') is null and pg_temp.box(:'w', '5  ') = '$5,000.00' and pg_temp.box(:'w', '6  ') = '$72.50' and pg_temp.box(:'w', '12 E') = '$100.00' and pg_temp.box(:'w', '13  ') = 'Yes' and pg_temp.box(:'w', '14a') = '$412.50',
            'Box 1 is 5,000 less TRS and the 403(b); box 5 is all of it; no Social Security boxes where the district does not take part');
select t_ok(pg_temp.box(:'w', 'a  ') = 'XXX-XX-3456' and pg_temp.box(:'w', 'e  ') = 'Eva Q Salas' and pg_temp.box(:'w', 'b  ') = '00-7654321' and :'w' !~ '666-?12-?3456', 'Whose it is, with the last four digits only');
select t_ok(:'w'::jsonb ->> 'foot' like '%still gives you the form itself on paper%', 'and it says it does not replace the paper one');
select t_ok(not t_allowed(w2_paper(:'E2', 2026)), 'She can''t open anyone else''s');
reset role;
select t_ok(exists (select 1 from notifications where person = :'E1' and topic = 'payroll.w_two') and not exists (select 1 from notifications where person = :'E2' and topic = 'payroll.w_two'), 'She was told, and only she was');
select t_ok(not exists (select 1 from w2_copies where figures::text ~ '666') and not exists (select 1 from audit_log where detail ~ '666123456'), 'No number is kept with the copy or in the log');

-- a correction
insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation) values ('PR-W', :'E1', 'earning', 'ADJ', 100, '{}', 't');
set role authenticated; select pg_temp.me(:'PAM');
select t_ok((give_w2_copies(2026) ->> 'again')::boolean, 'Changed figures ask why first');
select t_ok((give_w2_copies(2026, 'A late adjustment was missed.') ->> 'corrected')::int = 1, 'and make a corrected copy');
select t_ok(t_allowed(w2_paper(:'E1', 2026)), 'Payroll can print one for someone who can''t sign in');
select pg_temp.me(:'PAM', false); select t_ok(pg_temp.why(w2_paper(:'E1', 2026)) like 'Enter a code%', 'with a fresh code');
select pg_temp.me(:'E1');
select t_ok(pg_temp.box(w2_paper(null, 2026), '1  ') = '$4,587.50' and w2_paper(null, 2026) -> 'blocks' @> '[{"k": "note"}]' and jsonb_array_length(my_w2s() -> 'years') = 1, 'Eva sees the new one, marked corrected');
reset role;
select t_ok((select count(*) from w2_copies where person = :'E1') = 2, 'and the first is kept');
-- a real district
update organizations set kind = 'district' where id = current_org();
set role authenticated;
select t_ok(my_w2s() -> 'years' = '[]' and my_w2s() ->> 'stop' like 'Full numbers are off%' and pg_temp.why(w2_paper(null, 2026)) like 'Full numbers are off%', 'In a real district it is off, behind the same lock as the files');
reset role;
