-- What a second reader found on the phone's office screens (0614). Each check here failed before 0614.
-- Run: core/tests/run.sh core/tests/lists_second_read_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_business_screens.sql
\i supabase/seed/demo_office_files.sql
\set RILEY 'db000000-0000-0000-0000-000000000002'
\set AP 'd0000000-0000-0000-0000-000000000004'
\set CFO 'd0000000-0000-0000-0000-000000000002'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'RILEY'), (:'AP'), (:'CFO') on conflict do nothing;
update people set auth_user_id = id where id in (:'RILEY', :'AP', :'CFO') and auth_user_id is null;
create function pg_temp.me(p uuid) returns void language sql as $$ select set_config('request.jwt.claim.sub', (select auth_user_id::text from people where id = p), false) $$;
create function pg_temp.has(p jsonb, p_id text, p_text text) returns boolean language sql as $$ select exists (select 1 from jsonb_array_elements(p -> 'sections') s, jsonb_array_elements(s -> 'rows') r where r::text like '%' || p_id || '%' and r::text like '%' || p_text || '%') $$;
grant execute on function pg_temp.me(uuid), pg_temp.has(jsonb, text, text) to authenticated;

-- ===== 8 PM on December 23 is December 23 =====
select id as po from purchase_orders where status = 'Issued' order by id limit 1 \gset
update purchase_orders set issued_at = '2026-12-23 20:00:00-06' where id = :'po';
select pg_temp.me(:'CFO');
set role authenticated;
select t_ok(pg_temp.has(business_app_screen('Purchase orders', :'po'), :'po', 'Dec 23, 2026'), 'An order issued at 8 PM shows that day on the phone, as on the website');

-- ===== receipts are not shared from the phone =====
select t_ok((select bool_and(s ->> 'share' = 'false') from jsonb_array_elements(business_app_screen('Receipts') -> 'sections') s where s ->> 'title' in ('Waiting to be deposited', 'Deposits')), 'Receipts name families, so the phone does not share them');
select save_report('Money in', '{"source":"receipts","columns":["id","payer"]}') ->> 'id' as rec \gset
select business_app_screen('Reports', 'report:' || :'rec') as o \gset
select t_ok((:'o'::jsonb -> 'sections' -> 0 ->> 'share') = 'false', 'nor a report made from them');
select save_report('Who is paid how', '{"source":"vendors","columns":["name","payment_method","bank"]}') ->> 'id' as ven \gset
select t_ok(business_app_screen('Reports', 'report:' || :'ven') -> 'sections' -> 0 -> 'rows' -> 0 ->> 'detail' <> '', 'A report with no amount on it still shows its other columns');

-- ===== a long pay run =====
reset role;
select id as run from pay_runs where status = 'Released' and pay_group = 'SALARIED' limit 1 \gset
delete from pay_run_exceptions where run = :'run';
insert into pay_run_exceptions (run, person, kind, blocking, message) select :'run', :'RILEY', 'new', false, 'Look at line ' || g from generate_series(1, 230) g;
select pg_temp.me(:'RILEY');
set role authenticated;
select t_ok(payroll_run_app(:'run')::text like '%230 to review, none blocking.%', 'A run with 230 things to look at says 230');
select t_ok(jsonb_array_length(payroll_run_app(:'run', 'nobody by that name') -> 'paychecks') = 0 and jsonb_array_length(payroll_run_app(:'run') -> 'paychecks') > 5, 'A search in a released run searches its paychecks');
