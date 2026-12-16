-- Answers a person can ask for (0226): what is low in stock, and what a budget account has available.
-- Run: core/tests/run.sh core/tests/my_answers.test.sql
\set AVA  '00000000-0000-0000-0000-000000000001'
\set SAM  '00000000-0000-0000-0000-000000000002'
\set CORA '00000000-0000-0000-0000-000000000003'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RITA '00000000-0000-0000-0000-000000000016'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into org_stacks (org_id, stack_id) values
  ('a0000000-0000-0000-0000-000000000001', 'procurement'), ('a0000000-0000-0000-0000-000000000001', 'finance'),
  ('a0000000-0000-0000-0000-000000000001', 'facilities') on conflict do nothing;
-- This file is about the first two answers (0226); the answers 0228 added are in more_answers.test.sql.
create function t_keys(m jsonb) returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'key' order by x ->> 'key'), '{}') from jsonb_array_elements(m -> 'items') x
   where x ->> 'key' in ('finance.account', 'procurement.stock') $$;
create function t_ans(p_key text, p_facts jsonb default '{}') returns jsonb language sql as $$
  select answer_step(p_key, 'answer', jsonb_build_object('facts', p_facts)) -> 'answer' $$;

-- ===== The records the answers read =====
insert into records (kind, key, name, owner_stack) values
  ('location', 'WH-MAIN', 'Central warehouse', 'procurement'), ('location', 'IT-DEPOT', 'Technology depot', 'technology'),
  ('location', 'RBE', 'Riverbend Elementary', 'facilities'),
  ('item', 'P-FILTER', 'Air filter 20x20', 'procurement'), ('item', 'P-BELT', 'Fan belt A42', 'procurement'),
  ('item', 'P-LED', 'LED tube, 4 ft', 'procurement'), ('item', 'P-FLUSH', 'Flush valve kit', 'procurement'),
  ('item', 'P-TONER', 'Toner cartridge', 'technology');
insert into records (kind, key, name, data) values
  ('account_code', 'SUP', '199-51-6319.00-999 Maintenance supplies', '{"fasrg":{"fund":"199","function":"51","object":"6319","sub":"00","org":"999","pic":"99"}}'),
  ('account_code', 'INST', '199-11-6399.00-101 Riverbend instructional supplies', '{"fasrg":{"fund":"199","function":"11","object":"6399","sub":"00","org":"101","pic":"11"}}'),
  ('account_code', 'LEGAL', '199-41-6211.00-701 Legal services', '{"fasrg":{"fund":"199","function":"41","object":"6211","sub":"00","org":"701","pic":"99"}}'),
  ('account_code', 'OLD', '199-51-6249.00-999 Contracted maintenance', '{"fasrg":{"fund":"199","function":"51","object":"6249","sub":"00","org":"999","pic":"99"}}');
insert into inventory (item, location, on_hand, reorder_point, reorder_qty, unit_cost) values
  (t_rec('item', 'P-FILTER'), t_rec('location', 'WH-MAIN'), 2, 4, 20, 12.50),      -- low
  (t_rec('item', 'P-BELT'),   t_rec('location', 'WH-MAIN'), 18, 10, 24, 9.75),
  (t_rec('item', 'P-LED'),    t_rec('location', 'WH-MAIN'), 100, 100, 300, 6.40),  -- at the reorder point: low
  (t_rec('item', 'P-FLUSH'),  t_rec('location', 'WH-MAIN'), 0, 8, 24, 38),         -- out
  (t_rec('item', 'P-TONER'),  t_rec('location', 'IT-DEPOT'), 2.5, 2, 6, 80);
insert into budget_lines (account, fiscal_year, amount) values
  (t_rec('account_code', 'SUP'), fiscal_year(), 150000), (t_rec('account_code', 'INST'), fiscal_year(), 1000),
  (t_rec('account_code', 'LEGAL'), fiscal_year(), 5000), (t_rec('account_code', 'OLD'), fiscal_year() - 1, 9000);
insert into ledger (account, fiscal_year, kind, amount, source) values
  (t_rec('account_code', 'SUP'), fiscal_year(), 'expense', 20000.50, 'test'),
  (t_rec('account_code', 'SUP'), fiscal_year(), 'encumbrance', 9000, 'test'),
  (t_rec('account_code', 'SUP'), fiscal_year(), 'liquidation', 1500, 'test'),
  (t_rec('account_code', 'SUP'), fiscal_year() - 1, 'expense', 77777, 'test'),      -- another year: not counted
  (t_rec('account_code', 'INST'), fiscal_year(), 'expense', 1000, 'test'),
  (t_rec('account_code', 'LEGAL'), fiscal_year(), 'expense', 5600, 'test');

-- ===== The registry takes the new kind, and holds it to the same rules as every provider =====
select t_ok((select count(*) from core_providers where kind = 'answer' and key in ('finance.account', 'procurement.stock')) = 2
        and _provider_shape('answer') = 'jsonb', 'Two answers are registered: stock and a budget account');
select t_ok(not has_function_privilege('authenticated', 'procurement_stock_answer(jsonb)', 'execute')
        and not has_function_privilege('authenticated', 'finance_account_answer(jsonb)', 'execute')
        and not has_function_privilege('anon', 'my_answers()', 'execute')
        and not has_function_privilege('anon', 'answer_step(text, text, jsonb)', 'execute')
        and has_function_privilege('authenticated', 'my_answers()', 'execute')
        and has_function_privilege('authenticated', 'answer_step(text, text, jsonb)', 'execute'),
        'Only my_answers() and answer_step() are callable, and only when signed in');
select t_ok((select provolatile = 's' from pg_proc where proname = 'answer_step')
        and (select provolatile = 's' from pg_proc where proname = 'my_answers')
        and not exists (select 1 from core_providers c join pg_proc p on p.oid = c.fn where c.kind = 'answer' and p.provolatile <> 's'),
        'Every answer function is STABLE, so the API runs it where the database refuses a write');

-- ===== Who is offered which answer: the people who can already read the records =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(t_keys(my_answers()) = array['finance.account', 'procurement.stock'], 'The Purchasing Manager is Business and Finance staff: both answers are offered');
select t_ok(not exists (select 1 from jsonb_array_elements(my_answers() -> 'items') x where x ? 'can')
        and (select bool_and(jsonb_array_length(x -> 'say') > 3 and x ? 'title' and x ? 'facts') from jsonb_array_elements(my_answers() -> 'items') x),
        'Each carries its title, the words people use for it, and the facts it may ask for');
select t_ok((select (x ->> 'private')::boolean from jsonb_array_elements(my_answers() -> 'items') x where x ->> 'key' = 'finance.account')
        and not (select (x ->> 'private')::boolean from jsonb_array_elements(my_answers() -> 'items') x where x ->> 'key' = 'procurement.stock'),
        'The account answer is marked private, because it carries amounts; the stock answer is not');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_keys(my_answers()) = array['procurement.stock'], 'The Maintenance Manager reads stock, and is not offered budget accounts');
select t_ok(not t_allowed(answer_step('finance.account', 'answer', '{"facts":{"account_key":"SUP"}}')), 'Asking for an account anyway is refused');
select t_ok(not t_allowed(answer_step('finance.account', 'choices', '{"fact":"account_key"}')), 'and so is listing the accounts');
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok(t_keys(my_answers()) = '{}', 'A Facility Rentals Specialist reads neither, and is offered neither');
select t_ok(not t_allowed(answer_step('procurement.stock', 'answer', '{}')), 'Her stock question is refused');
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(t_keys(my_answers()) = array['finance.account', 'procurement.stock'], 'The superintendent is offered both');
select set_config('request.jwt.claim.sub', :'AVA', false);
select t_ok(not t_allowed(my_answers()) and not t_allowed(answer_step('procurement.stock', 'answer', '{}')), 'The System Architect reads no records and gets no answers');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(t_keys(my_answers()) = '{}' and not t_allowed(answer_step('procurement.stock', 'answer', '{}')), 'A trustee is not staff: no answers');
select set_config('request.jwt.claim.sub', '', false);
select t_ok(not t_allowed(my_answers()), 'Nobody signed in: no answers');

-- ===== Am I low on any stock =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((t_ans('procurement.stock') ->> 'count')::int = (select count(*) from inventory where on_hand <= reorder_point),
            'Low stock is the count of stock at or below its reorder point, the rule the low-stock event uses');
select t_ok(t_ans('procurement.stock') ->> 'say' = '3 items are at or below their reorder point. They are: Flush valve kit, 0 on hand; Air filter 20x20, 2 on hand; LED tube, 4 ft, 100 on hand.',
            'The answer is a sentence, the furthest below its reorder point first');
select t_ok(jsonb_array_length(t_ans('procurement.stock') -> 'rows') = 3
        and t_ans('procurement.stock') #>> '{rows,0,tone}' = 'bad' and t_ans('procurement.stock') #>> '{rows,1,tone}' = 'warn'
        and t_ans('procurement.stock') #>> '{rows,0,detail}' = 'Central warehouse. Reorder at 8.',
            'The rows behind it say where each is and its reorder point; an item that is out is marked');
select t_ok(t_ans('procurement.stock') ->> 'link' = '#/work_orders/parts', 'A Work Order person is sent to the Parts screen for the records');
select t_ok(not (t_ans('procurement.stock') ->> 'private')::boolean and not t_ans('procurement.stock') ? 'quiet', 'Stock is not a private answer');
select t_ok(t_ans('procurement.stock', '{"location_key":"IT-DEPOT"}') ->> 'say' = 'Nothing is low at Technology depot. The one stock item is above its reorder point.',
            'One location can be asked for; 2.5 on hand is above a reorder point of 2');
select t_ok(t_ans('procurement.stock', '{"location_key":"RBE"}') ->> 'say' = 'There are no stock records at Riverbend Elementary.', 'A place with no stock says so');
select t_ok(t_ans('procurement.stock', '{"location_key":"NOPE"}') ->> 'say' like '3 items are at or below%' and not t_ans('procurement.stock', '{"location_key":"NOPE"}') -> 'facts' ? 'location_key',
            'A location that does not exist is dropped, not guessed');
select t_ok(answer_step('procurement.stock', 'choices', '{"fact":"location_key"}') -> 'answer'
            = '[{"label":"Central warehouse","value":"WH-MAIN"},{"label":"Technology depot","value":"IT-DEPOT"}]'::jsonb, 'The locations offered are the ones that hold stock');

-- ===== How many of one item =====
select t_ok(t_ans('procurement.stock', '{"item":"air filters"}') ->> 'say' = 'Air filter 20x20: 2 on hand at Central warehouse, at or below its reorder point of 4.',
            'Naming an item answers how many are on hand, and says when it is low');
select t_ok(t_ans('procurement.stock', '{"item":"fan belt"}') ->> 'say' = 'Fan belt A42: 18 on hand at Central warehouse.', 'An item above its reorder point is just counted');
select t_ok(t_ans('procurement.stock', '{"item":"toner"}') ->> 'say' = 'Toner cartridge: 2.5 on hand at Technology depot.', 'A part quantity is said as it is');
select t_ok(t_ans('procurement.stock', '{"item":"paper towels"}') ->> 'say' = 'I found no stock item called paper towels.' and (t_ans('procurement.stock', '{"item":"paper towels"}') ->> 'count')::int = 0,
            'An item nobody stocks says so');
select t_ok(t_ans('procurement.stock', '{"item":"it"}') ->> 'say' like '3 items are at or below%', 'A word too short to be an item is not searched for');
select t_ok(t_ans('procurement.stock', $${"item":"x'; drop table inventory; --"}$$) ->> 'say' = 'I found no stock item called x''; drop table inventory; --.'
        and (select count(*) from inventory) = 5, 'What a person says is only ever compared with item names, never run');
select t_ok((t_ans('procurement.stock', '{"item":"filter"}') ->> 'count')::int = 1 and (t_ans('procurement.stock', '{"item":"filter belt"}') ->> 'count')::int = 0,
            'Every word a person names must be in the item''s name');

-- ===== Is there money in this account =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_ans('finance.account') -> 'missing' = '["account_key"]'::jsonb and not t_ans('finance.account') ? 'say', 'With no account named, the answer asks which account');
select t_ok(answer_step('finance.account', 'choices', '{"fact":"account_key"}') -> 'answer' @> '[{"value":"SUP"},{"value":"INST"},{"value":"LEGAL"}]'::jsonb
        and not answer_step('finance.account', 'choices', '{"fact":"account_key"}') -> 'answer' @> '[{"value":"OLD"}]'::jsonb,
            'The accounts offered are the ones with a budget this fiscal year');
select t_ok((regexp_replace(t_ans('finance.account', '{"account_key":"SUP"}') #>> '{rows,0,value}', '[$,]', '', 'g'))::numeric
            = budget_available(t_rec('account_code', 'SUP')) and budget_available(t_rec('account_code', 'SUP')) = 122499.50,
            'Available is budget_available itself: budget, less spent, less what open purchase orders hold');
select t_ok(t_ans('finance.account', '{"account_key":"SUP"}') ->> 'say'
            = format('Maintenance supplies has $122,499.50 available of a $150,000.00 budget for fiscal year %s. $20,000.50 is spent and $7,500.00 is held by open purchase orders.', fiscal_year()),
            'The answer says the account by its name, with the amounts');
select t_ok(t_ans('finance.account', '{"account_key":"SUP"}') ->> 'quiet' = 'Maintenance supplies has money available. The amounts are on your screen.'
        and (t_ans('finance.account', '{"account_key":"SUP"}') ->> 'private')::boolean
        and t_ans('finance.account', '{"account_key":"SUP"}') ->> 'quiet' !~ '[0-9]',
            'The quiet answer, for saying aloud, carries no amount');
select t_ok(t_ans('finance.account', '{"account_key":"SUP"}') ->> 'link' = '#/business_office/budget'
        and t_ans('finance.account', '{"account_key":"SUP"}') #>> '{rows,0,detail}' like '199-51-6319.00-999 Maintenance supplies%',
            'The Budget screen holds the records, and the card keeps the state account code');
select t_ok(t_ans('finance.account', '{"account_key":"INST"}') ->> 'say' like 'Riverbend instructional supplies has nothing available.%'
        and t_ans('finance.account', '{"account_key":"INST"}') #>> '{rows,0,tone}' = 'warn', 'An account that is used up says so');
select t_ok(t_ans('finance.account', '{"account_key":"LEGAL"}') ->> 'say' = format('Legal services is over its budget by $600.00 for fiscal year %s.', fiscal_year())
        and t_ans('finance.account', '{"account_key":"LEGAL"}') ->> 'quiet' = 'Legal services is over its budget. The amounts are on your screen.'
        and t_ans('finance.account', '{"account_key":"LEGAL"}') #>> '{rows,0,tone}' = 'bad', 'An account over its budget says by how much');
select t_ok(t_ans('finance.account', '{"account_key":"OLD"}') ->> 'say' = format('Contracted maintenance has no budget for fiscal year %s.', fiscal_year()), 'An account with no budget this year says so');
select t_ok(t_ans('finance.account', '{"account_key":"NOPE"}') -> 'missing' = '["account_key"]'::jsonb, 'An account that does not exist is asked for again');
select set_config('request.jwt.claim.sub', :'CORA', false);
select t_ok(t_ans('procurement.stock') ->> 'link' = '#/business_office/inventory', 'The Chief Financial Officer is sent to the Inventory screen');

-- ===== An answer only reads =====
select t_ok(not t_allowed(answer_step('procurement.stock', 'submit', '{}')) and not t_allowed(answer_step('procurement.stock', 'describe', '{}')),
            'There is no step that sends or changes anything');
reset role;
begin;
set transaction read only;
set local role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', true);
select t_ok(t_keys(my_answers()) = array['finance.account', 'procurement.stock']
        and t_ans('procurement.stock') ? 'say' and t_ans('finance.account', '{"account_key":"SUP"}') ? 'say',
            'Every answer works in a read-only transaction, which is how the API runs them');
commit;

-- ===== The organization wall holds inside an answer =====
reset role;
select set_config('request.jwt.claim.sub', '', false);
insert into organizations (id, name, slug) values ('a0000000-0000-0000-0000-0000000000b2', 'Other District', 'other-district');
select set_config('k12.org', 'a0000000-0000-0000-0000-0000000000b2', false);
insert into records (kind, key, name) values ('location', 'WH-MAIN', 'Other warehouse'), ('item', 'P-SECRET', 'Other district part');
insert into inventory (item, location, on_hand, reorder_point) values (t_rec('item', 'P-SECRET'), t_rec('location', 'WH-MAIN'), 0, 5);
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok((t_ans('procurement.stock') ->> 'count')::int = 3 and t_ans('procurement.stock') ->> 'say' not like '%Other district%'
        and (t_ans('procurement.stock', '{"item":"other district part"}') ->> 'count')::int = 0,
            'Another district''s stock is not counted, named or found');
reset role;

-- ===== A stack that is turned off answers nothing =====
delete from org_stacks where org_id = 'a0000000-0000-0000-0000-000000000001' and stack_id = 'procurement';
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(t_keys(my_answers()) = array['finance.account'] and not t_allowed(answer_step('procurement.stock', 'answer', '{}')), 'With Procurement off, its answer is not offered or given');
reset role;

-- ===== A provider of this kind is held to the registry's rules =====
create function t_bad_answer(p_args jsonb) returns jsonb language sql stable as $$ select '{}'::jsonb $$;
do $$ begin
  perform _register_provider('answer', 'finance.bad', 'finance', 't_bad_answer(jsonb)', 'Bad');
  raise exception 'FAIL - an answer that is not SECURITY DEFINER was registered';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - An answer provider must be SECURITY DEFINER, like every provider';
end $$;
