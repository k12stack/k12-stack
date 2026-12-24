\i supabase/seed/demo.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_business_screens.sql
\i supabase/seed/demo_office_files.sql
-- The demo's office files, Payroll setup a page at a time, and the office screens on the phone (0609, 0610).
-- Run: core/tests/run.sh core/tests/office_on_the_phone_demo.test.sql
\set RILEY 'db000000-0000-0000-0000-000000000002'
\set AP 'd0000000-0000-0000-0000-000000000004'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'RILEY'), (:'AP') on conflict do nothing;
update people set auth_user_id = id where id in (:'RILEY', :'AP') and auth_user_id is null;
create function pg_temp.me(p uuid) returns void language sql as $$ select set_config('request.jwt.claim.sub', (select auth_user_id::text from people where id = p), false) $$;
grant execute on function pg_temp.me(uuid) to authenticated;

-- ===== the demo has something in every new list =====
select t_ok((select count(*) from locked_numbers) > 30 and (select bool_and(position('66612'::bytea in cipher) = 0 and position('990000'::bytea in cipher) = 0) from locked_numbers), 'The demo has sealed numbers, and none can be read in the table');
select t_ok((select count(*) from pay_runs where pay_group = 'SALARIED' and status = 'Released') = 1 and (select count(*) from paychecks where method = 'direct_deposit') >= 10, 'The last pay day is released, mostly by direct deposit');
select t_ok(exists (select 1 from trs_people) and exists (select 1 from repeating_bills) and exists (select 1 from next_year_requests) and exists (select 1 from saved_reports where shared), 'TRS details, a monthly bill, a request for next year and shared reports are there');
create temp table seen as select (select count(*) from locked_numbers) n, (select count(*) from pay_runs) r, (select count(*) from journal_entries) j, (select count(*) from repeating_bills) b;
\i supabase/seed/demo_office_files.sql
select t_ok((select n = (select count(*) from locked_numbers) and r = (select count(*) from pay_runs) and j = (select count(*) from journal_entries) and b = (select count(*) from repeating_bills) from seen), 'Loading it a second time adds nothing');

-- ===== every file can be made from the demo =====
select pg_temp.me(:'RILEY');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'RILEY', 'aal', 'aal2', 'amr', jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, false);
select make_bank_file((select id from pay_runs where status = 'Released' and pay_group = 'SALARIED')) as f \gset
select t_ok((:'f'::jsonb ->> 'allowed')::boolean and (:'f'::jsonb ->> 'lines')::int >= 10, 'The bank file for the released run: ' || coalesce(:'f'::jsonb ->> 'reason', 'made'));
select make_trs_file('RP', date_trunc('month', (select pay_date from pay_runs where status = 'Released' and pay_group = 'SALARIED'))::date) as f \gset
select t_ok((:'f'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'f'::jsonb -> 'left_out') between 1 and 5, 'The TRS file, with a few people left out and said: ' || coalesce(:'f'::jsonb ->> 'reason', 'made'));
select make_w2_file(extract(year from (select pay_date from pay_runs where status = 'Released' and pay_group = 'SALARIED'))::int) as f \gset
select t_ok((:'f'::jsonb ->> 'allowed')::boolean, 'The W-2 file: ' || coalesce(:'f'::jsonb ->> 'reason', 'made'));

-- ===== Payroll setup, a page at a time =====
set role authenticated;
select payroll_people_page(null, 'all', 0) as p \gset
select t_ok((:'p'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'p'::jsonb -> 'rows') = least((:'p'::jsonb ->> 'total')::int, 50), 'Payroll setup sends 50 people at most');
select t_ok(jsonb_array_length(payroll_people_page('Fisher') -> 'rows') = 1 and jsonb_array_length(payroll_people_page('nobody by that name') -> 'rows') = 0, 'A name finds one person');
select t_ok((payroll_people_page(null, 'check') ->> 'total')::int between 1 and (:'p'::jsonb ->> 'total')::int - 1 and not exists (select 1 from jsonb_array_elements(payroll_people_page(null, 'check') -> 'rows') r where (r ->> 'deposit')::boolean), 'Paid by check lists only people with no verified account');
select t_ok((payroll_people_page(null, 'trs') ->> 'total')::int >= 1, 'and TRS details missing lists who still needs them');

-- ===== on the phone =====
select business_app_screen('Bank and tax files') as s \gset
select t_ok((:'s'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'s'::jsonb -> 'tiles') = 5 and jsonb_array_length(:'s'::jsonb -> 'sections' -> 2 -> 'rows') = 3, 'Bank and tax files reads on the phone, with the three files just made');
select t_ok((:'s'::jsonb)::text !~ '9900000|666[0-9]{6}|5500[0-9]{6}', 'and holds no full number');
select t_ok((select bool_and(s ->> 'share' = 'false') from jsonb_array_elements(:'s'::jsonb -> 'sections') s), 'and nothing on it is shared from the phone');
select payroll_run_app(id) as c from pay_runs where status = 'Submitted' limit 1 \gset
select t_ok(jsonb_array_length(:'c'::jsonb -> 'people') = (:'c'::jsonb -> 'run' ->> 'people')::int and (:'c'::jsonb -> 'glance' ->> 'people')::int = (:'c'::jsonb -> 'run' ->> 'people')::int and :'c'::jsonb ->> 'shown' is null, 'A pay run on the phone shows everyone when they fit, and how it compares');
select t_ok(jsonb_array_length(payroll_run_app(:'c'::jsonb -> 'run' ->> 'id', 'Nair') -> 'people') = 1, 'A search on the phone finds one person in a run');
select t_ok((payroll_setup_app('Nair') ->> 'total')::int = (payroll_setup_app() ->> 'total')::int and jsonb_array_length(payroll_setup_app('Nair') -> 'people') = 1, 'and in Payroll setup');
select pg_temp.me(:'AP');
select t_ok(business_app_screen('Bank and tax files') ->> 'reason' = 'This screen is for Payroll. Ask the Business Office if your work needs it.', 'Accounts Payable does not get Payroll''s files');
select t_ok(business_app_more('Bank and tax files', null, current_date)::text !~ 'PR-|\$[1-9]', 'nor by asking past the screen');
select business_app_screen('Reports') as r \gset
select t_ok(jsonb_array_length(:'r'::jsonb -> 'sections' -> 0 -> 'rows') = 2, 'Saved reports list on the phone');
select business_app_screen('Reports', 'report:' || (:'r'::jsonb -> 'sections' -> 0 -> 'rows' -> 0 ->> 'report')) as o \gset
select t_ok(jsonb_array_length(:'o'::jsonb -> 'sections' -> 0 -> 'rows') >= 1 and :'o'::jsonb -> 'sections' -> 0 -> 'rows' -> 0 ->> 'title' <> '', 'and one opens with its rows');
select t_ok(jsonb_array_length(business_app_screen('Reports', 'report:' || (:'r'::jsonb -> 'sections' -> 0 -> 'rows' -> 0 ->> 'report') || ' zzzz') -> 'sections' -> 0 -> 'rows') = 0, 'A search looks inside the report');
select t_ok(business_app_screen('Reports', 'report:00000000-0000-0000-0000-000000000000') ->> 'intro' like 'That report is gone%', 'A report that is gone says so');
select t_ok(jsonb_array_length(business_app_screen('Vendors', 'coastal') -> 'sections' -> 0 -> 'rows') = 1 and business_app_screen('Vendors', '100%') -> 'sections' -> 0 ->> 'empty' = 'Nothing here matches.', 'A search on a phone list finds one vendor, and a percent sign is only a percent sign');
select business_app_short(jsonb_build_array(jsonb_build_object('title', 'x', 'empty', 'None.', 'rows', (select jsonb_agg(jsonb_build_object('id', i::text, 'title', 'Row ' || i) || case when i = 900 then '{"todo": "t"}' else '{}' end::jsonb) from generate_series(1, 1000) i))), null) as z \gset
select t_ok(jsonb_array_length(:'z'::jsonb -> 0 -> 'rows') = 201 and :'z'::jsonb -> 0 ->> 'footer' = 'Showing 200 of 1,000. Search to find another.', 'A long list sends 200, always the ones waiting on the person, and says how many there are');
select t_ok(exists (select 1 from jsonb_array_elements(business_app_screen('Payments by year') -> 'sections' -> 0 -> 'rows') r where r ->> 'id' like '%:V-ARCH' and r ->> 'status' ilike 'report%' or exists (select 1 from jsonb_array_elements(r -> 'facts') f where f ->> 0 = '1099-NEC' and f ->> 1 is not null)), 'The 1099 list on the phone shows who gets one');
reset role;
select t_ok((select count(*) from app_screens where stack = 'business_office' and screen in ('Reports', 'Bank and tax files')) = 2, 'Both are on the phone''s menu');
