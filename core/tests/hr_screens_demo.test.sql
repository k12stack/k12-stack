-- The Human Resources screens on the phone (migration 0290), on the demo district. Who gets each one in
-- my_app_areas() follows the website's menu (0281), with My HR for everyone and Jobs and My hiring for employees who
-- are not HR staff; each reader returns rows on the demo, refuses someone the website wouldn't show the screen to,
-- and shows no more than the website's own row security gives the same person. Pay rates are shown only.
-- Run from the repo root, on a database with 0290 applied:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/hr_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('hr8' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('hr8' || key)::uuid, key from demo_personas where person is not null;
create function hr8_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('hr8' || p_persona)::uuid::text, false) $$;
-- The person's HR screens, by their website menu name.
create function hr8_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by s ->> 'screen' collate "C"), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
   where s ->> 'stack' = 'hr' $$;
-- What the district holds, counted as the test's owner (nobody signed in reads these tables whole).
create function hr8_count(p_what text) returns bigint language plpgsql security definer as $$
declare n bigint;
begin
  execute format('select count(*) from %s', p_what) into n;
  return n;
end $$;
grant execute on function hr8_as(text), hr8_screens(), hr8_count(text) to authenticated;

create temp table hr8_staff_screens (screen text);
insert into hr8_staff_screens values ('Overview'), ('People'), ('Positions'), ('Hiring'), ('Hiring desk'), ('Job descriptions'), ('New hires'), ('I-9 forms'), ('Personnel files'), ('Contracts'), ('Pay plans'), ('Raise options'), ('Service records'), ('Benefits'), ('Health coverage forms'), ('Credentials'), ('Staff courses'), ('Required training'), ('Clearances'),
  ('Calendars'), ('Pay rates'), ('Leave'), ('Substitutes'), ('Time'), ('Jobs and shifts'), ('Kiosk'), ('Relations'), ('Onboarding');
grant select on hr8_staff_screens to authenticated;

select t_ok((select count(*) from app_screens where stack = 'hr' and area = 'Human Resources' and sort < 900
              and may = '_app_menu_may(text,text)'::regprocedure) = 28,
            'Twenty-eight HR screens are registered in the Human Resources area, following the website''s menu');
select t_ok((select count(*) from app_screens where stack = 'hr' and screen in ('My HR', 'Jobs', 'My hiring')
              and may = '_hr_app_may(text,text)'::regprocedure) = 3,
            'and My HR, Jobs and My hiring follow their own test');
select t_ok((select array_agg(screen order by sort) from app_screens where stack = 'hr' and sort < 900)
              = array['Overview', 'People', 'Positions', 'Hiring', 'Hiring desk', 'Job descriptions', 'New hires', 'I-9 forms', 'Personnel files', 'Contracts', 'Pay plans', 'Raise options', 'Service records', 'Benefits', 'Health coverage forms', 'Credentials', 'Staff courses', 'Required training', 'Clearances', 'Calendars', 'Pay rates', 'Leave',
                      'Substitutes', 'Time', 'Jobs and shifts', 'Kiosk', 'Relations', 'Onboarding', 'My HR', 'Jobs', 'My hiring'],
            'in the website''s menu order, with Settings and Import after them');
select t_ok(not exists (select 1 from pg_proc where proname like 'public\_%' and pronamespace = 'public'::regnamespace
                          and (proname like '%hr\_app%' or proname like '%hr8%')),
            'No new function is a public_ one');
select t_ok(not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
                          and (p.proname like 'hr\_app\_%' or p.proname like '\_hr8\_%' or p.proname = '_hr_app_may')
                          and not coalesce(array_to_string(p.proconfig, ',') like '%search_path=public%', false)),
            'Every new function sets its search path');
set role authenticated;

-- ===================================================================== The Director of Human Resources
select hr8_as('hr_director');
select t_ok(hr8_screens() @> (select array_agg(screen) from hr8_staff_screens) and 'My HR' = any (hr8_screens()),
            'The Director of Human Resources gets every HR screen and My HR');
select t_ok(not ('Jobs' = any (hr8_screens())) and not ('My hiring' = any (hr8_screens())),
            'but not the employee menu''s Jobs and My hiring');

create temp table hr8_ov as select hr_app_overview() r;
select t_ok((select (r ->> 'allowed')::boolean and r ->> 'scope' = 'district' from hr8_ov), 'The overview is the whole district''s');
select t_ok((select (r ->> 'employees')::int = (select count(*) from hr_roster where status <> 'Terminated')
                and (r ->> 'positions')::int = hr8_count('positions') from hr8_ov),
            'counting every employee and position');
select t_ok((select jsonb_array_length(r -> 'attention') between 1 and 10 and jsonb_array_length(r -> 'calendars') = hr8_count('work_calendars')
               from hr8_ov),
            'with the credentials needing attention, ten at most, and the work calendars');

create temp table hr8_pe as select hr_app_people() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'people') = hr8_count('hr_employees') from hr8_pe),
            'People lists every employee');
select t_ok((select bool_and(x ? 'credentials' and x ? 'clearances' and x ? 'contracts' and x ? 'pay') from hr8_pe, jsonb_array_elements(r -> 'people') x),
            'each with their credentials, clearances, contracts and pay');
select t_ok((select (r ->> 'can_edit')::boolean from hr8_pe), 'and the director may record a contract');

create temp table hr8_po as select hr_app_positions() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'positions') = hr8_count('positions')
                and (r ->> 'filled')::int + (r ->> 'vacant')::int <= (r ->> 'count')::int from hr8_po),
            'Positions lists every position, filled and vacant');
select t_ok((select jsonb_array_length(r -> 'people') > 0 and jsonb_array_length(r -> 'campuses') > 0
                and jsonb_array_length(r -> 'calendars') > 0 from hr8_po),
            'with the people, campuses and calendars its forms offer');

create temp table hr8_hi as select hr_app_hiring() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'postings') = hr8_count('job_postings')
                and jsonb_array_length(r -> 'applicants') = hr8_count('applications')
                and jsonb_array_length(r -> 'job_descriptions') = hr8_count('job_descriptions') from hr8_hi),
            'Hiring lists every posting, applicant and job description');
select t_ok((select jsonb_array_length(r -> 'postings') > 0 and jsonb_array_length(r -> 'applicants') > 0 from hr8_hi),
            'and the demo has some of each');
select t_ok((select bool_and(not (x ? 'snapshot') and not (x ? 'answers')) from hr8_hi, jsonb_array_elements(r -> 'applicants') x),
            'giving each applicant''s name and stage, not their whole application');

create temp table hr8_cr as select hr_app_credentials() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'credentials') = hr8_count('employee_credentials')
                and jsonb_array_length(r -> 'types') = hr8_count('credential_types') from hr8_cr),
            'Credentials lists every credential and the catalog');

create temp table hr8_cl as select hr_app_clearances() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'checks') = hr8_count('background_checks')
                and jsonb_array_length(r -> 'registry') = hr8_count('registry_checks') from hr8_cl),
            'Clearances lists every fingerprint and registry check');

create temp table hr8_ca as select hr_app_calendars() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'calendars') = hr8_count('work_calendars') from hr8_ca),
            'Work calendars lists every calendar');
select t_ok((select bool_and(jsonb_array_length(x -> 'pay_dates') = (x ->> 'checks')::int
                             and (select sum((m ->> 'workdays')::int) from jsonb_array_elements(x -> 'months') m) = (x ->> 'contract_days')::int)
               from hr8_ca, jsonb_array_elements(r -> 'calendars') x),
            'each with its paydays and its workdays by month, which add up');

create temp table hr8_pr as select hr_app_pay_rates() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'rates') = hr8_count('pay_rates') from hr8_pr),
            'Pay rates lists every pay rate');
select t_ok((select not (r ? 'can_approve') and not (r ? 'can_enter') and not (r ? 'people') from hr8_pr),
            'and offers nothing to enter or approve: a pay change stays on the website');

create temp table hr8_le as select hr_app_leave() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'absences') = least(hr8_count('absences'), 200)
                and jsonb_array_length(r -> 'types') = hr8_count('leave_types') from hr8_le),
            'Leave lists the absences and the leave types');
select t_ok((select (r ->> 'waiting')::int = (select count(*) from absences where status = 'Requested') from hr8_le),
            'and counts the requests waiting for a decision');

create temp table hr8_ti as select hr_app_time() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'timesheets') = least(hr8_count('timesheets'), 200)
                and jsonb_array_length(r -> 'clocks') = hr8_count('time_clocks') from hr8_ti),
            'Time lists the timesheets and the kiosks');
select t_ok((select jsonb_array_length(r -> 'punches') between 1 and 150 from hr8_ti), 'and the latest punches, 150 at most');

create temp table hr8_ki as select hr_app_kiosk() r;
select t_ok((select (r ->> 'allowed')::boolean and jsonb_array_length(r -> 'clocks') = (select count(*) from time_clocks where active) from hr8_ki),
            'The kiosk lists the active kiosks');
select t_ok((select bool_and(not (x ? 'key_hash') and not (x ? 'key_salt')) from hr8_ki, jsonb_array_elements(r -> 'clocks') x),
            'and never their keys');

create temp table hr8_re as select hr_app_relations() r;
select t_ok((select (r ->> 'allowed')::boolean and (r ->> 'can_act')::boolean
                and jsonb_array_length(r -> 'cases') = hr8_count('er_cases') from hr8_re),
            'Employee relations lists every case for the director');
select t_ok((select sum(jsonb_array_length(x -> 'notes')) = hr8_count('er_notes') from hr8_re, jsonb_array_elements(r -> 'cases') x),
            'with every note');

create temp table hr8_on as select hr_app_onboarding() r;
select t_ok((select (r ->> 'allowed')::boolean
                and (select sum((x ->> 'total')::int) from jsonb_array_elements(r -> 'people') x) = hr8_count('onboarding_items') from hr8_on),
            'Onboarding lists every new hire''s checklist');

select t_ok((hr_subs() ->> 'allowed')::boolean and jsonb_array_length(hr_subs() -> 'subs') > 0,
            'Substitutes reads the website''s own hr_subs, with the demo pool');
select t_ok(not (hr_app_my_hiring() ->> 'allowed')::boolean, 'My hiring is the employee menu''s, not HR''s');

-- ===================================================================== An HR clerk
select hr8_as('hr_clerk');
select t_ok(hr8_screens() @> array['Overview', 'People', 'Leave', 'Time', 'Relations'] and not ('Substitutes' = any (hr8_screens())),
            'An HR clerk gets the HR screens, but not Substitutes, which needs hr.sub.manage');
select t_ok(not (hr_app_relations() ->> 'can_act')::boolean, 'and is not offered employee relations'' changes');

-- ===================================================================== An employee
select hr8_as('hr_employee');
select t_ok(hr8_screens() = array['Jobs', 'My HR', 'My hiring'], 'An employee gets My HR, Jobs and My hiring only');
select t_ok(not (hr_app_overview() ->> 'allowed')::boolean and not (hr_app_people() ->> 'allowed')::boolean
              and not (hr_app_positions() ->> 'allowed')::boolean and not (hr_app_hiring() ->> 'allowed')::boolean
              and not (hr_app_credentials() ->> 'allowed')::boolean and not (hr_app_clearances() ->> 'allowed')::boolean
              and not (hr_app_calendars() ->> 'allowed')::boolean and not (hr_app_pay_rates() ->> 'allowed')::boolean
              and not (hr_app_leave() ->> 'allowed')::boolean and not (hr_app_time() ->> 'allowed')::boolean
              and not (hr_app_kiosk() ->> 'allowed')::boolean and not (hr_app_relations() ->> 'allowed')::boolean
              and not (hr_app_onboarding() ->> 'allowed')::boolean,
            'and every HR reader refuses them');
select t_ok(length(hr_app_pay_rates() ->> 'reason') > 20 and hr_app_leave() ->> 'reason' like '%My HR%',
            'saying why, and where their own is');
create temp table hr8_mh as select hr_app_my_hiring() r;
select t_ok((select (r ->> 'allowed')::boolean from hr8_mh), 'My hiring opens for them');
select t_ok((select jsonb_array_length(r -> 'applicants') <= (select count(*) from applications) from hr8_mh)
              and (select coalesce(bool_and(hiring_access((x ->> 'id')::uuid) is not null), true) from hr8_mh, jsonb_array_elements(r -> 'applicants') x),
            'with only the applicants the website''s row security gives them');
select t_ok((my_hr() ->> 'allowed')::boolean and jsonb_typeof(internal_jobs()) = 'array',
            'My HR and Jobs read the website''s own my_hr and internal_jobs');

-- ===================================================================== The cabinet
select hr8_as('bo_finance_chief');
select t_ok('Overview' = any (hr8_screens()) and 'My HR' = any (hr8_screens()) and not ('Substitutes' = any (hr8_screens())),
            'The CFO, in the cabinet, gets the HR menu and My HR');
create temp table hr8_cfo as select hr_app_overview() r;
select t_ok((select (r ->> 'allowed')::boolean and r ->> 'scope' = 'mine' from hr8_cfo), 'and sees only their own and their staff''s');
select t_ok(jsonb_array_length(hr_app_people() -> 'people') = (select count(*) from hr_roster)
              and jsonb_array_length(hr_app_leave() -> 'absences') = (select count(*) from absences)
              and jsonb_array_length(hr_app_time() -> 'timesheets') = (select count(*) from timesheets)
              and jsonb_array_length(hr_app_relations() -> 'cases') = (select count(*) from er_cases)
              and jsonb_array_length(hr_app_pay_rates() -> 'rates') = (select count(*) from pay_rates)
              and jsonb_array_length(hr_app_credentials() -> 'credentials') = (select count(*) from credential_status),
            'which is what the website''s row security gives them');
select t_ok(jsonb_array_length(hr_app_clearances() -> 'registry') = 0 and jsonb_array_length(hr_app_kiosk() -> 'clocks') = 0,
            'with no registry checks or kiosks, which are HR''s');
select t_ok(not (hr_app_people() ->> 'can_edit')::boolean and jsonb_array_length(hr_app_leave() -> 'people') = 0,
            'and none of HR''s changes');

-- ===================================================================== Outsiders
select hr8_as('wo_director');
select t_ok(hr8_screens() @> array['My HR'] and not ('Overview' = any (hr8_screens())),
            'The Director of Maintenance gets My HR, not the HR menu');
select t_ok(not (hr_app_overview() ->> 'allowed')::boolean and not (hr_app_relations() ->> 'allowed')::boolean,
            'and the readers refuse them');

-- ===================================================================== The superintendent
select hr8_as('supt_hr');
select t_ok(hr8_screens() @> (select array_agg(screen) from hr8_staff_screens), 'The superintendent, who reads everything, gets every HR screen');
select t_ok((hr_app_overview() ->> 'scope') = 'district'
              and jsonb_array_length(hr_app_people() -> 'people') = hr8_count('hr_employees'),
            'and reads the whole district');
select t_ok(not (hr_app_people() ->> 'can_edit')::boolean and not (hr_app_leave() ->> 'can_edit')::boolean
              and not (hr_app_time() ->> 'can_edit')::boolean,
            'but is not offered HR''s own changes');

-- ===================================================================== Not signed in
select set_config('request.jwt.claim.sub', '', false);
select t_ok(not (hr_app_overview() ->> 'allowed')::boolean and not (hr_app_my_hiring() ->> 'allowed')::boolean
              and jsonb_array_length(my_app_areas()) = 0,
            'Nobody signed in reads anything');
reset role;
