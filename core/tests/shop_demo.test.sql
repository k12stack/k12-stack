-- Shopping on the demo district (0620): agreed prices, a cart, one request for each vendor through the checks a request always has, and a
-- vendor's own site that stays off until the district opens it and only ever adds lines to one person's cart.
\i supabase/seed/demo.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('sh' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('sh' || key)::uuid, key from demo_personas where person is not null;
create function sh_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('sh' || p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5('sh' || p)::uuid, 'role', 'authenticated')::text, false), set_config('k12.org', '', false); select null::void $$;
create function sh_nobody() returns void language sql as $$ select set_config('request.jwt.claim.sub', '', false), set_config('request.jwt.claims', '', false), set_config('k12.org', '', false); select null::void $$;   -- as the server function calls: no person, no district
create function sh_look(p text) returns text language plpgsql security definer set search_path = public as $$ declare r text; begin perform set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', true); execute 'select (' || p || ')::text' into r; return r; end $$;
create function sh_shop(p_q text default null) returns jsonb language sql as $$ select shared_screen('campus', 'Shop', null, p_q, true) $$;
create function sh_no(p_sql text) returns boolean language plpgsql as $$ begin execute p_sql; return false; exception when insufficient_privilege then return true; end $$;
grant execute on function sh_no(text), sh_as(text), sh_look(text), sh_shop(text) to authenticated;
grant execute on function sh_nobody() to authenticated, service_role;
select category as cat from coding_rules where org_id = 'a0000000-0000-0000-0000-000000000001' and active and organization is null and funding is null order by category limit 1 \gset
select id as dept from org_units where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'department' and name ~ 'Maint' order by id limit 1 \gset
set role authenticated;

-- ===== prices =====
select sh_as('pur_requester');
select t_ok(not t_allowed(save_vendor_price('V-LONESTAR', 'P-1', 'Copy paper', 38.5)), 'A requester does not set a price');
select sh_as('pur_buyer');
select t_ok(t_allowed(save_vendor_price('V-LONESTAR', 'P-1', 'Copy paper, white, letter', 38.5, 'case', :'cat', 'RFP 26-1', current_date + 200)) and t_allowed(save_vendor_price('V-CLEANCO', 'X-9', 'Copy paper, blue, letter', 41, 'case')) and t_allowed(save_vendor_price('V-LONESTAR', 'M-2', 'Dry erase markers, 12', 9.25, 'box', :'cat')), 'Purchasing puts agreed prices on file');
select t_ok(not t_allowed(save_vendor_price('V-LONESTAR', 'P-3', 'Old', 4, 'each', null, null, current_date - 1)) and not t_allowed(save_vendor_price('V-LONESTAR', 'P-3', 'Free', 0)) and not t_allowed(save_vendor_price('V-LONESTAR', '', 'No number', 4)), 'A price needs a number, an amount and a day that has not passed');
select t_ok(save_vendor_price('V-LONESTAR', 'p-1', 'Copy paper, white, letter', 39, 'case', :'cat', 'RFP 26-1', current_date + 200) ->> 'was' = '38.5000' and sh_look('select count(*) from vendor_prices') = '3', 'The same item again replaces its price');
select t_ok(shared_screen('business_office', 'Price lists', null, null, true)::text ~ 'Lone Star School Supply' and shared_screen('business_office', 'Price lists', 'V-LONESTAR', null, true)::text ~ 'markers', 'The lists show what is on file');

-- ===== the cart =====
select sh_as('pur_requester');
select t_ok(sh_shop('paper let') -> 'sections' -> 0 -> 'rows' -> 0 ->> 'title' ~ 'white' and jsonb_array_length(sh_shop('paper let') -> 'sections' -> 0 -> 'rows') = 2 and sh_shop('stapler')::text ~ 'No price on file', 'Search takes the start of a word, lowest price first');
select t_ok(sh_shop(''' | & ! :* (') is not null and sh_shop('p-1')::text ~ 'white', 'and any marks typed in are only words');
select vs from (select sh_look('select id from vendor_prices where item_no = ''P-1''') vs) x \gset
select t_ok(t_allowed(add_to_cart(:'vs', 2)) and t_allowed(add_to_cart(:'vs', 1)) and not t_allowed(add_to_cart(:'vs', 0)), 'It goes in the cart, and again adds to it');
select t_allowed(add_to_cart(sh_look('select id from vendor_prices where item_no = ''X-9''')::uuid, 1)) and t_allowed(add_to_cart(sh_look('select id from vendor_prices where item_no = ''M-2''')::uuid, 4)) as more;
select t_ok(sh_shop() -> 'tiles' -> 0 ->> 'value' = '$195.00' and sh_shop() -> 'tiles' -> 0 ->> 'detail' = '3 lines', 'The cart adds up');
select sh_as('pur_manager');
select t_ok((select count(*) from cart_lines) = 0 and not t_allowed(change_cart_line(sh_look('select id from cart_lines limit 1')::uuid, 9)), 'A cart is one person''s own');
select t_allowed(save_vendor_price('V-LONESTAR', 'M-2', 'Dry erase markers, 12', 10, 'box', :'cat')) as up;
select sh_as('pur_requester');
select t_ok(sh_shop() -> 'tiles' -> 0 ->> 'value' = '$198.00', 'It shows today''s price, not the one on the day it was added');
select t_ok(sh_shop()::text ~ 'Was \$9.25' and send_cart('Office restock', :'dept') ->> 'reason' ~ 'Dry erase markers, 12 is now \$10.00 box' and sh_look('select count(*) from requisitions where title = ''Office restock''') = '0', 'A change since it was added is named once, before anything is sent');
select send_cart('Office restock', :'dept') as sent \gset
select t_ok(t_allowed(:'sent'::jsonb) and jsonb_array_length(:'sent'::jsonb -> 'sent') = 2 and sh_look('select count(*) from cart_lines') = '0', 'One press sends one request to each vendor');
select t_ok(sh_look('select string_agg(amount::text, '','' order by amount) from requisitions where title = ''Office restock''') = '41.00,157.00', 'with the prices filled in');
select t_ok(sh_look('select status from requisitions where title = ''Office restock'' and amount = 157') <> 'Needs coding' and sh_look('select status from requisitions where title = ''Office restock'' and amount = 41') = 'Needs coding', 'and the account, where the price list says what kind of thing it is');
select t_ok(sh_look('select count(*) from purchase_orders where requisition in (select id from requisitions where title = ''Office restock'')') = '0', 'Nothing is ordered until it is approved');
select t_ok(not t_allowed(send_cart('Again', :'dept')), 'An empty cart sends nothing');
select t_ok(sh_shop()::text ~ 'Buy again' and t_allowed(buy_again(sh_look('select l.id from requisition_lines l join requisitions r on r.id = l.requisition where r.title = ''Office restock'' and r.amount = 41')::bigint)), 'What was bought before is one press away');
select t_ok(sh_look('select price is not null from cart_lines') = 'true', 'at today''s agreed price');
select sh_as('pur_buyer');
select t_ok(not t_allowed(buy_again(sh_look('select l.id from requisition_lines l join requisitions r on r.id = l.requisition where r.title = ''Office restock'' and r.amount = 41')::bigint)), 'for the person who bought it');
select t_ok((end_vendor_prices('V-CLEANCO') ->> 'ended')::int = 1, 'Purchasing ends a list');
select sh_as('pur_requester');
select t_allowed(add_to_cart(sh_look('select id from vendor_prices where item_no = ''P-1''')::uuid, 1)) as one;
select t_ok((sh_shop('blue') -> 'sections' -> 0)::text !~ 'X-9' and not t_allowed(add_to_cart(sh_look('select id from vendor_prices where item_no = ''X-9''')::uuid, 1)), 'and no one finds it any more');

-- ===== a vendor's own site =====
select sh_as('pur_buyer');
select t_ok(not t_allowed(save_vendor_site('V-LONESTAR', 'https://shop.example/cxml', '111', '222')), 'A buyer does not set one up');
select sh_as('pur_manager');
select t_ok(not t_allowed(save_vendor_site('V-LONESTAR', 'http://shop.example/cxml', '111', '222')) and not t_allowed(save_vendor_site('V-LONESTAR', 'https://box.internal/cxml', '111', '222')) and t_allowed(save_vendor_site('V-LONESTAR', 'https://shop.example/cxml', '111', '222')), 'The Purchasing Manager does, at a secure public address');
select sh_look('select id from vendor_sites') as site \gset
select t_ok(open_vendor_site(:'site', true) ->> 'reason' ~ 'off for the district' and not t_allowed(start_vendor_visit(:'site')), 'It stays shut while the district has it off');
select t_ok(sh_no('select secret_enc from vendor_sites') and sh_no(format('select vendor_visit_details(%L, %L)', :'site', :'site')) and sh_no(format('select vendor_visit_back(%L, %L, ''[]'')', :'site', :'site')), 'No person reads the shared word or puts a cart back by hand');
reset role;
update settings set value = 'true' where key = 'vendor_sites' and org_id = 'a0000000-0000-0000-0000-000000000001';
set role authenticated;
select sh_as('pur_manager');
select t_ok(open_vendor_site(:'site', true) ->> 'reason' ~ 'shared word' and t_allowed(may_set_vendor_site(:'site')), 'and until the vendor''s shared word is in');
select sh_nobody();
set role service_role;
select vendor_site_secret_put('a0000000-0000-0000-0000-000000000001', :'site', 'sealed');
set role authenticated;
select sh_as('pur_manager');
select t_ok(t_allowed(open_vendor_site(:'site', true)), 'Then it opens');
select sh_as('pur_requester');
select t_ok(jsonb_array_length(sh_shop() -> 'sites') = 1, 'and Shop offers it');
select start_vendor_visit(:'site') ->> 'visit' as visit \gset
select sh_nobody();
set role service_role;
select t_ok(vendor_visit_details('a0000000-0000-0000-0000-000000000001', :'visit') ->> 'secret_enc' = 'sealed' and not vendor_visit_details('a0000000-0000-0000-0000-000000000001', :'visit')::text ~* 'person|email|name', 'The vendor is told the district''s number and nobody''s name');
select vendor_visit_back('a0000000-0000-0000-0000-000000000001', :'visit', '[{"item_no":"Z","description":"Chart paper","qty":"3","unit":"EA","price":"12.5"},{"description":"Bad","qty":"-1","price":"2"},{"description":"","qty":"1","price":"2"}]') as back \gset
select t_ok((:'back'::jsonb ->> 'items')::int = 1 and (:'back'::jsonb ->> 'left_out')::int = 2 and not t_allowed(vendor_visit_back('a0000000-0000-0000-0000-000000000001', :'visit', '[{"description":"More","qty":"3","price":"1"}]')), 'A cart comes back once, and a line with a bad figure stays out');
set role authenticated;
select sh_as('pur_requester');
select t_ok(sh_shop()::text ~ 'from the vendor''s site' and sh_look('select count(*) from requisitions where title = ''Chart''') = '0', 'It waits in the cart for the person to read and send');
select sh_as('pur_manager');
select t_ok(t_allowed(save_vendor_site('V-LONESTAR', 'https://other.example/cxml', '111', '222')) and sh_look('select not open and secret_enc is null from vendor_sites') = 'true', 'A new address shuts it and drops the shared word');
