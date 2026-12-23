-- Lists you shape and your own reports (0604).
-- Run: core/tests/run.sh stacks/finance/tests/reports.test.sql
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
set role authenticated;
select set_config('request.jwt.claim.sub', :'ANA', false);
select enter_invoice('V-COASTAL', 'RP-1', current_date - 3, 900, 0, null, 'Legal services', 'LEGAL') ->> 'id' as i1 \gset
select enter_invoice('V-COASTAL', 'RP-2', current_date - 2, 300, 0, null, 'Legal services', 'LEGAL') ->> 'id' as i2 \gset
select enter_invoice('V-LONESTAR', 'RP-3', current_date - 400, 50.5, 0, null, 'Postage', 'SUP') ->> 'id' as i3 \gset
create function pg_temp.no(p_sql text) returns boolean language plpgsql as $$ declare r jsonb; begin execute p_sql into r; return r ? 'reason' or (r ->> 'allowed') = 'false'; exception when others then return true; end $$;
create function pg_temp.r(p jsonb) returns jsonb language sql as $$ select run_report(p || '{"q":"RP-"}') $$;

select t_ok((pg_temp.r('{"source":"invoices"}') ->> 'total')::int = 3, 'A search finds the three bills');
select t_ok(pg_temp.r('{"source":"invoices","columns":["id","amount"],"sort":{"k":"amount","desc":true}}') #>> '{rows,0,amount}' = '900.00' and jsonb_array_length(pg_temp.r('{"source":"invoices","columns":["id","amount"]}') -> 'columns') = 2, 'sorted by any column, with only the columns asked for');
select t_ok((pg_temp.r('{"source":"invoices","filters":[{"k":"amount","op":"from","v":"300"}]}') ->> 'total')::int = 2, 'An amount filter keeps the two at 300 or more');
select t_ok((pg_temp.r('{"source":"invoices","filters":[{"k":"vendor","op":"starts","v":"coastal"}]}') ->> 'total')::int = 2, 'Text matches whatever the capitals');
select t_ok((pg_temp.r('{"source":"invoices","filters":[{"k":"invoice_date","op":"in","v":"last_7_days"}]}') ->> 'total')::int = 2, '"The last 7 days" means that on the day it is run');
select t_ok((pg_temp.r('{"source":"invoices","filters":[{"k":"po","op":"blank"},{"k":"status","op":"one_of","v":["Ready for approval","Possible duplicate"]}]}') ->> 'total')::int = 3, 'Blank, and one of several, both work');
select t_ok(pg_temp.r('{"source":"invoices","columns":["amount"],"sums":true}') #>> '{sums,amount}' = '1250.50', 'The totals cover every row, not only the page');
select t_ok((select count(*) from jsonb_array_elements(pg_temp.r('{"source":"invoices","group":["vendor"],"columns":["amount"]}') -> 'rows')) = 2, 'Adding up by vendor gives one row for each');
select t_ok(jsonb_array_length(run_report('{"source":"invoices","q":"RP-"}', 2, 2) -> 'rows') = 1, 'The second page holds the rest');
select t_ok((run_report('{"source":"invoices","q":"RP-1'' or ''1''=''1"}') ->> 'total')::int = 0, 'A quote in the search is only text');
select t_ok(pg_temp.no($$select run_report('{"source":"people"}')$$), 'A source that is not on the list is refused');
select t_ok(not (run_report('{"source":"invoices","columns":["id","trace"]}') #> '{rows,0}') ? 'trace', 'and a column that is not on the list is left out');
select t_ok(pg_temp.no($$select run_report('{"source":"invoices","filters":[{"k":"id) or (1","op":"is","v":"1"}]}')$$), 'and a filter on something that is not a column');

-- ===== saved =====
select t_ok(t_allowed(save_report('Big bills', '{"source":"invoices","columns":["id","amount"],"filters":[{"k":"amount","op":"from","v":"500"}]}', 'Accounts payable', false, 'Look at these first')), 'Ana saves a list for herself');
select t_ok(jsonb_array_length(my_reports() -> 'reports') = 1, 'and finds it again');
select my_reports() #>> '{reports,0,id}' as rid \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(jsonb_array_length(my_reports() -> 'reports') = 0, 'Tess does not see a list Ana kept to herself');
select set_config('request.jwt.claim.sub', :'ANA', false);
select t_ok(t_allowed(save_report('Big bills', '{"source":"invoices","columns":["id","amount"]}', 'Accounts payable', true, null, :'rid')), 'Ana shares it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(my_reports() #>> '{reports,0,name}' = 'Big bills' and not (my_reports() #>> '{reports,0,mine}')::boolean, 'and Tess sees it, as Ana''s');
select t_ok(not t_allowed(delete_report(:'rid')), 'but cannot delete it');
select t_ok(not t_allowed(save_report('Bad', '{"source":"people"}')), 'A saved report is checked like one that is run');

-- ===== who sees what =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(coalesce((run_report('{"source":"entries"}') ->> 'total')::int, 0) = 0, 'Someone outside finance gets no journal entries from a report');
select t_ok(coalesce((run_report('{"source":"paychecks"}') ->> 'total')::int, 0) = 0, 'and no paychecks');
select t_ok(coalesce(jsonb_array_length(record_names(array['vendor'])), 0) > 0, 'Names for a drop-down come in one answer');
