-- What a second reader found in the lists and reports (0614). Each check here failed before 0614.
-- Run: core/tests/run.sh stacks/finance/tests/lists_second_read.test.sql
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set CFO  '00000000-0000-0000-0000-000000000003'
create function pg_temp.r(p text, p_off int default 0, p_lim int default 50) returns jsonb language plpgsql as $$ begin return run_report(p::jsonb, p_off, p_lim); exception when others then return jsonb_build_object('allowed', false, 'reason', 'ERROR ' || sqlerrm); end $$;
create function pg_temp.sources() returns table (source text) language sql as $$ select distinct source from report_columns() $$;
grant execute on function pg_temp.r(text, int, int), pg_temp.sources() to authenticated;

-- ===== every list opens, plain and added up, by any of its columns =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok((select count(*) from pg_temp.sources()) >= 13 and not exists (select 1 from pg_temp.sources() s where not t_allowed(pg_temp.r(jsonb_build_object('source', s.source, 'sums', true)::text))), 'Every list opens');
select t_ok(jsonb_array_length(pg_temp.r('{"source":"accounts"}') -> 'rows') > 3, 'the chart of accounts among them');
select t_ok(not exists (select 1 from report_columns() c where not t_allowed(pg_temp.r(jsonb_build_object('source', c.source, 'sums', true, 'sort', jsonb_build_object('k', c.k, 'desc', true))::text))), 'and sorts by any column');
select t_ok(not exists (select 1 from report_columns() c where c.t <> 'money' and not t_allowed(pg_temp.r(jsonb_build_object('source', c.source, 'group', jsonb_build_array(c.k), 'sort', jsonb_build_object('k', 'rows_', 'desc', true))::text))), 'and adds up by any column');

-- ===== a bill, an order or a request on more than one account =====
select enter_split_invoice('V-COASTAL', 'SR-1', current_date, 100, 0, 'Utilities', '[{"account":"SUP","amount":60},{"account":"LEGAL","amount":40}]') ->> 'id' as b1 \gset
select enter_invoice('V-COASTAL', 'SR-2', current_date, 25, 0, null, 'Legal services', 'LEGAL') ->> 'id' as b2 \gset
select t_ok((select jsonb_object_agg(r ->> 'account', r ->> 'amount') from jsonb_array_elements(pg_temp.r('{"source":"invoices","q":"SR-","group":["account"],"columns":["amount"]}') -> 'rows') r) = '{"SUP":"60.00","LEGAL":"65.00"}', 'Bills added up by account give each account its own part');
select t_ok(pg_temp.r('{"source":"invoices","q":"SR-","columns":["id","amount"],"filters":[{"k":"account","op":"is","v":"SUP"}],"sums":true}') #>> '{sums,amount}' = '60.00', 'Bills on one account show that account''s part');
select t_ok(pg_temp.r('{"source":"invoices","q":"SR-","columns":["id","amount"],"sums":true}') #>> '{sums,amount}' = '125.00' and (pg_temp.r('{"source":"invoices","q":"SR-"}') ->> 'total')::int = 2, 'The plain list still counts each bill once');
select current_setting('request.jwt.claim.sub') as me_ \gset
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000018', false) \g /dev/null
select t_ok((select count(*) = 1 and bool_and(account is null) and sum(amount) = 100 from rep_invoice_accounts where id = :'b1'), 'Someone who can read bills but not how they are split sees that one with no account, not whole on its first');
select set_config('request.jwt.claim.sub', :'me_', false) \g /dev/null
select t_ok((select r ->> 'account' from jsonb_array_elements(pg_temp.r('{"source":"invoices","q":"SR-1"}') -> 'rows') r) = 'LEGAL, SUP', 'and names every account it is on');
select t_ok((select sum(amount) from rep_invoices) = (select sum(amount) from rep_invoice_accounts) and (select sum(amount) from rep_orders) is not distinct from (select sum(amount) from rep_order_accounts)
  and (select sum(amount) from rep_requests) is not distinct from (select sum(amount) from rep_request_accounts), 'By account or not, the totals agree');

-- ===== pages =====
reset role;
insert into payments (id, invoice, vendor, amount, method, paid_on, number, run, status, paid_with)
  select 'SR-PAY-' || g, :'b2', (select vendor from invoices where id = :'b2'), 1, 'check', current_date, 777001, 'SR', 'Issued', case when g > 1 then 'SR-PAY-1' end from generate_series(1, 160) g order by md5(g::text);
insert into budget_lines (account, fiscal_year, amount) select id, y, 10 from records, generate_series(2031, 2034) y where kind = 'account_code' on conflict do nothing;
set role authenticated;
select t_ok((select count(distinct r ->> 'key_') from generate_series(0, 15) p, jsonb_array_elements(pg_temp.r('{"source":"payments","filters":[{"k":"number","op":"is","v":"777001"}],"sort":{"k":"method","desc":false}}', p * 10, 10) -> 'rows') r) = 160, 'A hundred and sixty bills on one check are that many rows, whatever the page');
select t_ok((select count(*) = count(distinct r) from generate_series(0, 9) p, jsonb_array_elements(pg_temp.r('{"source":"budget","columns":["account","fiscal_year"]}', p * 3, 3) -> 'rows') r), 'An account with a budget in five years is five rows, none twice');

-- ===== a year said in words, and too many filters =====
select t_ok((select bool_and((r ->> 'fiscal_year')::int = fiscal_year()) from jsonb_array_elements(pg_temp.r('{"source":"budget","columns":["account","fiscal_year"],"filters":[{"k":"fiscal_year","op":"is","v":"this_year"}]}') -> 'rows') r), 'A saved list can say this fiscal year');
select t_ok(not t_allowed(pg_temp.r(jsonb_build_object('source', 'invoices', 'filters', (select jsonb_agg('{"k":"id","op":"has","v":""}'::jsonb) from generate_series(1, 20)) || '[{"k":"id","op":"is","v":"nothing"}]'::jsonb)::text)), 'A twenty-first filter is refused, never ignored');

-- ===== saving =====
select t_ok(t_allowed(save_report('Mine', '{"source":"invoices"}')), 'Ana saves a report');
select t_ok(save_report('mine', '{"source":"payments"}') ->> 'reason' like 'You already have one called%', 'A second one of the same name is refused in words, and the first is kept');
select t_ok(my_reports() #>> '{reports,0,spec,source}' = 'invoices', 'as it was');
select save_report('Other', '{"source":"payments"}') ->> 'id' as other \gset
select t_ok(save_report('Mine', '{"source":"payments"}', null, false, null, :'other') ->> 'reason' like 'You already have one called%', 'and so is renaming one to it');
select t_ok(t_allowed(save_report('Other', '{"source":"invoices"}', null, false, null, :'other')), 'Changing one under its own name works');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(save_report('Open this first', '{"source":"invoices"}', null, true)), 'Someone outside the business office puts nothing in front of it');

-- ===== an account's page, and an order brought over =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(account_page('SUP') ->> 'starts' = fiscal_year_start(fiscal_year())::text and account_page('SUP') ->> 'ends' = (fiscal_year_start(fiscal_year() + 1) - 1)::text, 'An account''s page says when its year starts and ends');
reset role;
select set_config('request.jwt.claim.sub', :'CFO', false);
create temp table brought as select import_open_po('SR-0001', 'V-COASTAL', 'SUP', 'maintenance', 1250, make_date(extract(year from current_date)::int - 1, 7, 1)) ->> 'id' as id;
select t_ok((select (issued_at at time zone 'America/Chicago')::time = '12:00' and issued_at::date = make_date(extract(year from current_date)::int - 1, 7, 1) and (issued_at at time zone 'UTC')::date = issued_at::date from purchase_orders where id = (select id from brought)), 'An order brought over keeps its day, on any clock');
