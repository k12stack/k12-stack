-- 0782: offers by the hour and the day, a substitute hired from a pool, no job without a clearance, days that count, a campus that
-- stops offers, and who owes which training. Everyone here is made up.
\i stacks/people/tests/hr_group_setup.sql
\set SUE '00000000-0000-0000-0000-000000000031'
reset role;
insert into auth.users (id) values (:'SUE');
insert into people (id, auth_user_id, full_name, title, level, employee_id, email) values (:'SUE', :'SUE', 'Sue Bell', 'Substitute', 1, 'E-31', 'sue@example.com');
insert into org_units (id, name, kind, reports_to, location) values ('campus_rbe', 'Riverbend Elementary', 'campus', 'cao', t_rec('location', 'RBE')) on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PRIN', 'campus_rbe', 'Principal');
update settings set value = '0' where org_id = :'A' and key = 'hr_min_references';
select (now() at time zone _tz())::date as today \gset

-- ===== Offers =====
insert into job_postings (id, org_id, job_no, title, category, status, salary_min, salary_max, openings) values ('00000000-0000-0000-0000-0000000000f1', :'A', 'J-HR', 'Custodian', 'Auxiliary', 'Open', 15.50, 18.25, 3);
insert into job_postings (id, org_id, job_no, title, category, employment_type, status, openings) values ('00000000-0000-0000-0000-0000000000f2', :'A', 'J-SUB', 'Substitute teacher pool', 'Substitute', 'Substitute', 'Open', 40);
insert into applications (id, org_id, app_no, posting, snapshot, status, meets_minimum) values
  ('00000000-0000-0000-0000-0000000000a1', :'A', 'A-1', '00000000-0000-0000-0000-0000000000f1', '{"full_name":"Olga Hall","email":"olga@example.com"}', 'Recommended', true),
  ('00000000-0000-0000-0000-0000000000a2', :'A', 'A-2', '00000000-0000-0000-0000-0000000000f2', '{"full_name":"Remy Stone","email":"Remy@example.com","phone":"281-555-0100"}', 'Recommended', true);
insert into application_affidavits (application, answers, signed_name, reviewed_by, reviewed_at) select id, '{}', app_no, :'SPEC', now() from applications where app_no in ('A-1', 'A-2');
\set A1 '00000000-0000-0000-0000-0000000000a1'
\set A2 '00000000-0000-0000-0000-0000000000a2'
set role authenticated;
select pg_temp.as_(:'MONA');
select t_ok(not t_allowed(make_offer(:'A1', 58000, :'today'::date + 30, :'today'::date + 7, null, 'hour')) and not t_allowed(make_offer(:'A1', 17, :'today'::date + 30, :'today'::date + 7, null, 'week')), 'An hourly offer of a year''s pay is caught, and so is pay for a week');
select t_ok(make_offer(:'A1', 17.25, :'today'::date + 30, :'today'::date + 7, null, 'hour') ->> 'waiting' is null, 'An hourly offer inside the posted pay goes to the candidate');
select t_ok((select offer ->> 'pay' = '$17.25 an hour' and offer ->> 'per' = 'hour' and status = 'Offer' from applications where id = :'A1'), 'and says it is by the hour');
select t_ok((select body like 'Offer made: $17.25 an hour starting %' from application_events where application = :'A1' and kind = 'Offer'), 'in the candidate''s own list too');
select make_offer(:'A2', 110, :'today'::date + 3, :'today'::date + 7, null, 'day');
select t_ok((select offer ->> 'pay' = '$110.00 a day' from applications where id = :'A2'), 'A substitute is offered a day''s pay');
select ensure_hiring_defaults();
select t_ok((select body like '%at {{offer.pay}}, subject%' and body not like '%annual salary%' from doc_templates where org_id = :'A' and key = 'offer_letter'), 'The letter takes the pay as it was offered');

-- ===== Hiring into the pool =====
reset role; update applications set offer = offer || '{"response":"Accepted"}' where id in (:'A1', :'A2'); set role authenticated; select pg_temp.as_(:'DIR');
select t_ok(hire_applicant(:'A1', :'today'::date + 3, null, 'Seasonal') ->> 'reason' ~ 'Temporary' and hire_applicant(:'A1', :'today'::date + 3, null, 'Full time', 'Daily') ->> 'reason' ~ 'Hourly', 'A choice the record can''t hold is refused in words');
select t_ok(hire_applicant(:'A1', :'today'::date + 3) ->> 'reason' ~ 'pool posting', 'Anyone else hired from a pool still takes a position');
select t_ok(r ->> 'reason' ~ 'fingerprint' and r ->> 'next' ~ 'Registry', 'A substitute needs a cleared check first, and the note names both checks') from hire_applicant(:'A2', :'today'::date + 3, null, 'Substitute', 'Hourly', 'Nonexempt', array['Teacher', 'Office'], true) r;
select id as remy from people where email = 'Remy@example.com' \gset
select record_background_check(:'remy', :'today'::date - 5, 'Cleared');
select t_ok(hire_applicant(:'A2', :'today'::date + 3, null, 'Substitute') ->> 'reason' ~ 'Do Not Hire Registry', 'and the registry check');
select record_registry_check(:'remy', :'today'::date - 5, 'Not listed');
select t_ok(t_allowed(hire_applicant(:'A2', :'today'::date + 3, null, 'Substitute', 'Hourly', 'Nonexempt', array['Teacher', 'Office'], true)), 'Then the substitute is hired with no position');
reset role;
select t_ok((select kinds = array['Teacher', 'Office'] and certified and status = 'Active' and phone = '281-555-0100' and cleared_on = :'today'::date - 5 from sub_profiles where person = :'remy'), 'and is in the substitute pool, cleared');
select t_ok((select status = 'Hired' from applications where id = :'A2') and (select status = 'Open' from job_postings where job_no = 'J-SUB'), 'while the pool stays open for more');

-- ===== Interviews this week =====
insert into interviews (org_id, application, starts_at, panel, status) values (:'A', :'A1', now() - interval '20 days', array[:'PRIN']::uuid[], 'Scheduled'), (:'A', :'A1', now() + interval '2 days', array[:'PRIN']::uuid[], 'Scheduled');
set role authenticated; select pg_temp.as_(:'DIR');
select t_ok(hr_app_hiring() ->> 'interviews_this_week' = '1', 'An interview three weeks old is not this week''s');

-- ===== No clearance, no job =====
reset role;
insert into school_years (id, org_id, name, starts_on, ends_on) values ('00000000-0000-0000-0000-0000000000b1', :'A', 'Now', :'today'::date - 300, :'today'::date + 60);
insert into sub_jobs (id, job_no, campus, kind, title, starts, ends, status) values ('00000000-0000-0000-0000-0000000000c1', 'SJ-1', t_rec('location', 'RBE'), 'Teacher', 'Grade 3', :'today'::date + 5, :'today'::date + 5, 'Open');
\set J1 '00000000-0000-0000-0000-0000000000c1'
set role authenticated; select pg_temp.as_(:'DIR');
select t_ok(r ->> 'note' ~ 'No cleared fingerprint check', 'HR adds a substitute with no date, and is told no job is offered yet') from save_substitute('sue@example.com', 'Sue Bell', '281-555-0101', array['Teacher']) r;
select t_ok(jsonb_path_exists(hr_subs(), '$.subs[*] ? (@.name == "Sue Bell" && @.hold like_regex "No cleared")'), 'The pool says so beside the name');
select t_ok(look($$_sub_why_not((select j from sub_jobs j where job_no = 'SJ-1'), '00000000-0000-0000-0000-000000000031')$$) ~ 'No cleared fingerprint check', 'She isn''t offered a job');
select pg_temp.as_(:'SUE');
select t_ok(my_sub_home() ->> 'hold' ~ 'Human Resources' and my_sub_home() -> 'open_jobs' = '[]', 'Her own page says why there are none');
select t_ok(sub_accept(:'J1') ->> 'reason' ~ 'No cleared fingerprint check', 'and she can''t accept one');
select pg_temp.as_(:'DIR');
select save_substitute('sue@example.com', 'Sue Bell', null, array['Teacher'], false, 'Active', :'today'::date + 20);
select t_ok(look($$_sub_why_not((select j from sub_jobs j where job_no = 'SJ-1'), '00000000-0000-0000-0000-000000000031')$$) ~ 'after this job starts', 'A check that clears after the job starts doesn''t count');
select t_ok(save_substitute('sue@example.com', 'Sue Bell', null, array['Teacher'], false, 'Active', :'today'::date - 400) ->> 'note' is null, 'With a date on file nothing holds her');
reset role; update settings set value = '365' where org_id = :'A' and key = 'hr_clearance_valid_days'; set role authenticated; select pg_temp.as_(:'DIR');
select t_ok(look($$_sub_why_not((select j from sub_jobs j where job_no = 'SJ-1'), '00000000-0000-0000-0000-000000000031')$$) ~ 'from the last 365 days', 'unless the district asks for a newer one');
reset role; update settings set value = '0' where org_id = :'A' and key = 'hr_clearance_valid_days'; set role authenticated;

-- ===== A campus that stops offers =====
select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(sub_keep_away(:'J1', :'SUE', true, 'Left early twice')), 'A teacher doesn''t decide who the campus is offered');
select pg_temp.as_(:'PRIN');
select t_ok(not t_allowed(sub_keep_away(:'J1', :'SUE', true, ' ')) and sub_keep_away(:'J1', :'SUE', true, 'Left early twice') ->> 'say' ~ 'won''t be offered', 'The office does, and says why');
select t_ok(jsonb_path_exists(campus_job_subs(:'J1'), '$.subs[*] ? (@.name == "Sue Bell" && @.kept_away == true && @.kept_away_why == "Left early twice" && @.why_not like_regex "asked not to use")'), 'The call list keeps the reason');
select pg_temp.as_(:'SUE');
select t_ok(not t_allowed(sub_accept(:'J1')) and my_sub_home()::text !~ 'Left early', 'She can''t take the job, and isn''t shown the reason');
select pg_temp.as_(:'PRIN');
select t_ok(t_allowed(sub_keep_away(:'J1', :'SUE', false)), 'The office undoes it');
select pg_temp.as_(:'SUE');
select t_ok(t_allowed(sub_accept(:'J1')), 'and she takes the job');

-- ===== The days that count =====
reset role;
select d::date as wed from generate_series(:'today'::date - 95, :'today'::date - 89, interval '1 day') d where extract(isodow from d) = 3 \gset
insert into sub_jobs (id, job_no, campus, kind, title, starts, ends, status, assigned_sub, pay_rate) values ('00000000-0000-0000-0000-0000000000c2', 'SJ-LONG', t_rec('location', 'RBE'), 'Teacher', 'Grade 4, long term', :'wed'::date - 2, :'wed'::date + 9, 'Filled', :'SUE', 100);
insert into school_days (org_id, year, day, kind) values (:'A', '00000000-0000-0000-0000-0000000000b1', :'wed'::date + 1, 'holiday'), (:'A', '00000000-0000-0000-0000-0000000000b1', :'wed'::date + 2, 'staff_day');
set role authenticated; select pg_temp.as_(:'PRIN');
select t_ok((select count(*) = 9 and bool_and((x ->> 'day')::date <> :'wed'::date + 1) from jsonb_array_elements(sub_days_app() -> 'waiting') x where x ->> 'job_no' = 'SJ-LONG'), 'Days still show after 60 days, without the holiday and with the staff day');
select t_ok(t_allowed(confirm_sub_day('00000000-0000-0000-0000-0000000000c2', :'wed'::date, false, null, 'Did not come')), 'One day was not worked');
reset role;
select t_ok((select w.days = 8 and w.amount = 800 from sub_jobs j cross join lateral _sub_job_worked(j) w where j.job_no = 'SJ-LONG'), 'and what the job came to leaves out that day and the holiday');
set role authenticated;

-- ===== Training =====
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(save_training_requirement(p_id => null, p_title => ' ', p_basis => null, p_audience => 'All staff', p_due_month => 10, p_due_day => 1, p_renews => 'Yearly')), 'A training has a name');
select t_ok(t_allowed(save_training_requirement(p_id => null, p_title => 'Bleeding control', p_basis => 'District policy', p_audience => 'All staff', p_due_month => extract(month from :'today'::date - 40)::int, p_due_day => 1, p_renews => 'Yearly')), 'HR adds one on the screen');
reset role;
select id as req from training_requirements where org_id = :'A' and title = 'Bleeding control' \gset
update hr_employees set hire_date = :'today'::date - 5 where person = :'NED';
set role authenticated;
select pg_temp.as_(:'NED');
select t_ok((select (x ->> 'due')::date >= :'today'::date + 25 and x ->> 'status' <> 'Overdue' from jsonb_array_elements(my_training()) x where x ->> 'title' = 'Bleeding control'), 'Someone hired this week has 30 days from the first day');
select pg_temp.as_(:'TINA');
select t_ok((select (x ->> 'due')::date <= :'today'::date or extract(month from :'today'::date) = 8 or extract(month from :'today'::date) = 9 from jsonb_array_elements(my_training()) x where x ->> 'title' = 'Bleeding control'), 'and everyone else keeps the date everyone has');
select t_ok(not t_allowed(shared_screen('hr', 'Required training')), 'The list is for Human Resources');
select pg_temp.as_(:'CLERK');
select t_ok(shared_screen('hr', 'Required training')::text ~ 'Tina Teacher' and shared_screen('hr', 'Required training')::text ~ 'Record a finish' and shared_screen('hr', 'Required training')::text !~ 'Add a required training', 'A clerk sees who owes what and records a finish, and doesn''t change what is asked');
select t_ok(not t_allowed(record_training(:'TINA', :'req', :'today'::date + 1)) and t_allowed(record_training(:'TINA', :'req', :'today', 'Sample Valley hospital')), 'The finish is recorded');
select t_ok(not shared_screen('hr', 'Required training', :'req')::text ~ 'Tina Teacher' and shared_screen('hr', 'Required training', :'req', 'tina')::text ~ 'Done ', 'She leaves the list, and is found by name');
select pg_temp.as_(:'DIR');
select t_ok((select r ->> 'title' = 'Required training still due' and r::text ~ 'Bleeding control' and r::text ~ 'Otto Other' and r::text !~ 'Tina Teacher' from export_list('training_due', true, 'For the training program') r), 'The sheet for another program lists what is due and for whom');
reset role;
select t_ok((select feed = 'training_due' from setup_edges where goes_out = 'Training still due'), 'and it is the one Start hands out');
set role authenticated; select pg_temp.as_(:'DIR');
select save_staff_course(null, jsonb_build_object('title', 'Stop the bleed', 'requirement', :'req', 'pass_mark', 80, 'steps', '[{"kind":"read","title":"Read this","body":"Press hard."}]'::jsonb)) ->> 'id' as course \gset
select set_staff_course_status(:'course', 'Open');
select t_ok((select r ->> 'not_started' = (select count(*)::text from jsonb_array_elements(r -> 'people') x where x ->> 'status' = 'Not started') and r::text ~ 'Otto Other' and r::text !~ 'Tina Teacher' from staff_course_people(:'course') r), 'The course lists who hasn''t started it, without those who are done');
