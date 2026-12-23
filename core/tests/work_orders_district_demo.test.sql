-- Work orders for a whole district (0360): an emergency under either word, updates to the person who asked, labor, vendor
-- work, stock in more than one place, and a list that pages. As the demo's own people, with who is refused.
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fd', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fd", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fd', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.who(p text) returns uuid language sql as $$ select person from demo_personas where key = p $$;
create function pg_temp.told(p text, p_topic text) returns bigint language sql as $$ select count(*) from notifications where person = pg_temp.who(p) and topic = p_topic $$;
create function pg_temp.hand(p_item text, p_place text) returns numeric language sql as $$ select on_hand from inventory where item = t_rec('item', p_item) and location = (select id from records where key = p_place and kind in ('location', 'stock_place')) $$;
create temp table n0 as select key, (select count(*) from notifications where person = d.person) n from demo_personas d;

-- ===== 1. An emergency from a campus =====
select pg_temp.as_('campus_teacher');
select create_work_order('Smell of gas by the kitchen', null, 'RBE', null, 'Critical', 'Demo Teacher', 'Web form', null, 'Plumbing', 'Kitchen', 'dist-1') as r \gset
select t_ok(t_allowed(:'r'::jsonb), 'A teacher''s request marked Critical makes a work order');
select :'r'::jsonb ->> 'id' as wo \gset
select t_ok((select priority = 'Emergency' and due_at < created_at + interval '9 hours' and requester = pg_temp.who('campus_teacher') from work_orders where id = :'wo'), 'It is an Emergency, with the emergency deadline, and the teacher is who asked');
select t_ok(t_allowed(create_work_order('Door will not lock', null, 'RBE', null, 'Emergency', null, 'Web form', null, null, 'Gym', 'dist-2')), 'and Emergency works too');
select t_ok(pg_temp.said(create_work_order('x', null, 'RBE', null, 'Urgent')) like 'Choose how urgent%', 'Any other word is refused in plain words, not with an error');
select t_ok(pg_temp.told('wo_director', 'facilities.emergency_opened') = 2, 'The Director of Maintenance hears of each at once');
select t_ok(not exists (select 1 from notifications where topic like 'facilities.%' and body like '%gas%'), 'and the notice repeats nothing anyone typed');
select t_ok(t_allowed(save_wo_draft('gas', '{"location_key": "RBE", "title": "Gas", "priority": "critical"}')), 'A spoken "critical" is an emergency as well (1)');
select t_ok((select suggestion ->> 'priority' = 'Emergency' from wo_drafts order by created_at desc limit 1), 'A spoken "critical" is an emergency as well');

-- ===== 2. The person who asked hears, answers and reopens =====
select t_ok(pg_temp.said(plan_work_order(:'wo', now() + interval '1 day')) like 'Only the person it is assigned to%', 'The teacher can''t schedule it');
select t_ok(not (work_order_job(:'wo') ? 'costs') and (work_order_job(:'wo') ->> 'may_reply')::boolean, 'The teacher sees their request and can write, with no costs on it');
select pg_temp.as_('hr_clerk');
select t_ok(not t_allowed(work_order_job(:'wo')) and not t_allowed(reply_work_order(:'wo', 'hello')), 'Someone who neither asked nor works in Maintenance does not');
select pg_temp.as_('wo_director');
select t_ok(t_allowed(update_work_order(:'wo', null, pg_temp.who('wo_tech'))), 'The director assigns it');
select t_ok(pg_temp.told('campus_teacher', 'facilities.request_update') = 1, 'and the teacher is told');
select t_ok((select body like 'Your request at Riverbend Elementary is assigned to a technician%' from notifications where person = pg_temp.who('campus_teacher') and topic = 'facilities.request_update'), 'in words that name the place and the step');
select t_ok(exists (select 1 from email_outbox where kind = 'notification:facilities.request_update'), 'by email too, as the form says');
select pg_temp.as_('wo_tech');
select t_ok(t_allowed(plan_work_order(:'wo', now() + interval '1 day')) and pg_temp.told('campus_teacher', 'facilities.request_update') = 2, 'Scheduled: told');
select t_ok(pg_temp.said(plan_work_order(:'wo', now() - interval '1 day')) = 'Choose a time that has not passed.', 'A time that has passed is refused');
select t_ok(t_allowed(plan_work_order(:'wo', null, 'A part')), 'Waiting on a part: on hold, and told (1)');
select t_ok((select status = 'On hold' and waiting_on = 'A part' from work_orders where id = :'wo') and pg_temp.told('campus_teacher', 'facilities.request_update') = 3, 'Waiting on a part: on hold, and told');
select t_ok(t_allowed(reply_work_order(:'wo', 'The valve is ordered.')) and pg_temp.told('campus_teacher', 'facilities.request_message') = 1, 'The technician writes to the teacher');
select pg_temp.as_('campus_teacher');
select t_ok((select r ->> 'stage' = 'Waiting on a part' from jsonb_array_elements(my_requests() -> 'requests') r where r ->> 'id' = :'wo'), 'My requests says where it stands');
select t_ok(t_allowed(reply_work_order(:'wo', 'Thank you. The kitchen is closed until then.')) and pg_temp.told('wo_tech', 'facilities.request_reply') = 1, 'The teacher answers and the technician hears');
select pg_temp.as_('wo_tech');
select t_ok(t_allowed(update_work_order(:'wo', 'In progress')), 'Starting again clears what it waited on (1)');
select t_ok((select waiting_on is null from work_orders where id = :'wo'), 'Starting again clears what it waited on');
select t_ok(t_allowed(update_work_order(:'wo', 'Completed', null, 'Replaced the valve')) and pg_temp.told('campus_teacher', 'facilities.request_update') = 5, 'Done: told, with moving again before it');
select pg_temp.as_('hr_clerk');
select t_ok(not t_allowed(reopen_work_order(:'wo', 'Still smells')), 'Someone else can''t reopen it');
select pg_temp.as_('campus_teacher');
select t_ok((work_order_job(:'wo') ->> 'may_reopen')::boolean and not t_allowed(reopen_work_order(:'wo', '')), 'The teacher can, and says why');
select t_ok(t_allowed(reopen_work_order(:'wo', 'It smells again')), 'so it opens again');
select t_ok((select status = 'Dispatched' and completed_at is null and note is null and reopened = 1 and due_at > now() from work_orders where id = :'wo'), 'with the same technician, a new deadline, and a new note needed to close it');
select t_ok(exists (select 1 from work_order_updates where work_order = :'wo' and body like '%Replaced the valve'), 'and the first closing note is kept');
select t_ok(pg_temp.told('wo_tech', 'facilities.request_reopened') = 1 and pg_temp.told('wo_director', 'facilities.request_reopened') = 1, 'The technician and the director hear');
select t_ok(exists (select 1 from events where name = 'facilities.work_order.reopened'), 'and it is announced');
select pg_temp.as_('wo_tech');
select t_ok(not t_allowed(update_work_order(:'wo', 'Completed')), 'Closing it again needs a new note');
select t_ok(t_allowed(update_work_order(:'wo', 'Completed', null, 'Tightened the fitting and tested')), 'With one it closes');
update work_orders set completed_at = now() - interval '15 days' where id = :'wo';
select pg_temp.as_('campus_teacher');
select t_ok(pg_temp.said(reopen_work_order(:'wo', 'Again')) like 'The time to reopen it has passed%', 'After the district''s 14 days it can''t be reopened');
update settings set value = '30' where key = 'wo_reopen_days';
select t_ok(t_allowed(reopen_work_order(:'wo', 'Again')), 'and the number of days is the district''s to set');
-- a request taken by phone, for someone named by email
update people set email = 'g.pham@demo.example' where id = pg_temp.who('campus_secretary');
select pg_temp.as_('wo_director');
select (create_work_order('Lights out in the office', null, 'RBE', null, 'Low', (select email from people where id = pg_temp.who('campus_secretary')), 'Phone')) ->> 'id' as wp \gset
select t_ok((select requester = pg_temp.who('campus_secretary') and requested_by like 'Gloria%' from work_orders where id = :'wp') and pg_temp.told('campus_secretary', 'facilities.request_update') = 1, 'A request taken by phone reaches the person whose email was given');
select t_ok((core_my_requests_answer('{"op": "answer"}') ->> 'link') like '#/%', 'The assistant still answers where requests stand');

-- ===== 3. Labor =====
select pg_temp.as_('wo_tech');
select t_ok(t_allowed(log_work_order_labor(:'wo', 90, null, null, 'Valve', 'lab-1')), 'Hours count before the district sets a rate, and have no cost (1)');
select t_ok((select rate is null from work_order_labor), 'Hours count before the district sets a rate, and have no cost');
select t_ok((log_work_order_labor(:'wo', 90, null, null, 'Valve', 'lab-1') ->> 'repeat')::boolean and (select count(*) = 1 from work_order_labor), 'Sending twice counts once');
update settings set value = '40' where key = 'wo_labor_rate'; update settings set value = '{"HVAC": 52}' where key = 'wo_trade_rates';
select t_ok(t_allowed(log_work_order_labor(:'wo', 60)), 'The district''s rate is used when the trade has none (1)');
select t_ok((select count(*) = 1 from work_order_labor where rate = 40 and rate_from = 'District rate'), 'The district''s rate is used when the trade has none');
select t_ok(not t_allowed(set_person_trade(pg_temp.who('wo_tech'), 'HVAC')), 'A technician doesn''t set their own trade');
select t_ok(not t_allowed(log_work_order_labor(:'wo', 30, null, pg_temp.who('wo_director'))), 'or record someone else''s hours');
select pg_temp.as_('wo_director');
select t_ok(t_allowed(set_person_trade(pg_temp.who('wo_tech'), 'HVAC')) and t_allowed(log_work_order_labor(:'wo', 60, null, pg_temp.who('wo_tech'))), 'The director sets the trade, and its rate is used (1)');
select t_ok(exists (select 1 from work_order_labor where rate = 52 and rate_from = 'HVAC'), 'The director sets the trade, and its rate is used');
select t_ok((select labor_cost = 92 and labor_minutes = 210 and unpriced_minutes = 90 and total_cost = parts_cost + 92 from work_order_costs where work_order = :'wo'), 'A job''s cost is labor plus parts, and says what has no rate yet');
select t_ok(not exists (select 1 from jsonb_array_elements(work_order_job(:'wo') -> 'labor') l where l ? 'pay' or l ? 'pay_rate') and work_order_job(:'wo') ->> 'labor_about' like '%time clock%', 'No one''s pay is shown, and the work order says where pay comes from');
select t_ok(pg_temp.said(log_work_order_labor(:'wo', 1300, null, pg_temp.who('wo_tech'))) like 'That makes more than 24 hours%' and not t_allowed(log_work_order_labor(:'wo', 30, current_date + 2)), 'More than a day in a day, and a day to come, are refused');
select t_ok(t_allowed(remove_work_order_labor((select id from work_order_labor where rate is null))), 'Hours taken off stop counting and stay on record (1)');
select t_ok((select labor_minutes = 120 from work_order_costs where work_order = :'wo') and (select count(*) = 3 from work_order_labor), 'Hours taken off stop counting and stay on record');
select pg_temp.as_('campus_teacher');
select t_ok(not t_allowed(log_work_order_labor(:'wo', 30)), 'The teacher records no hours');
select t_ok(not exists (select 1 from pg_proc where prosrc ~ 'work_order_labor' and proname ~ 'payroll|time_|timesheet|punch'), 'Nothing in payroll or the time clock reads these hours');

-- ===== 4. Vendor work =====
select pg_temp.as_('wo_tech');
select t_ok(not t_allowed(send_work_to_vendor(:'wo', 'PO-2304', null, 'Replace the unit')), 'A technician can''t send work to a vendor');
select pg_temp.as_('wo_director');
select t_ok(pg_temp.said(send_work_to_vendor(:'wo', null, null, 'Replace the unit')) like 'Vendor work goes under%', 'Vendor work needs an order or a contract');
select t_ok(not t_allowed(send_work_to_vendor(:'wo', (select id from purchase_orders where department = 'technology' limit 1), null, 'Replace the unit')), 'and not another department''s order');
select t_ok(t_allowed(send_work_to_vendor(:'wo', 'PO-2304', null, 'Replace the rooftop unit')), 'The director sends it under a purchase order, and the work order waits on the vendor (1)');
select t_ok((select status = 'On hold' and waiting_on = 'A vendor' from work_orders where id = :'wo'), 'The director sends it under a purchase order, and the work order waits on the vendor');
select t_ok((select j ->> 'sheet' like '%PO-2304%Riverbend%What to do: Replace the rooftop unit%' and j ->> 'vendor' = 'Coastal HVAC Supply' from jsonb_array_elements(work_order_job(:'wo') -> 'vendor_jobs') j), 'with a job sheet to hand the vendor');
select t_ok(jsonb_array_length(work_order_job(:'wo') -> 'vendor_choices' -> 'orders') > 0 and jsonb_array_length(work_order_job(:'wo') -> 'vendor_choices' -> 'contracts') > 0, 'Orders and contracts are offered to choose from');
insert into invoices (id, vendor, invoice_no, invoice_date, amount, po, status, pay_amount, entered_by) select 'AP-T1', vendor, 'C-900', current_date, 4100, 'PO-2304', 'Ready for approval', 4100, pg_temp.who('bo_ap_clerk') from purchase_orders where id = 'PO-2304';
select pg_temp.as_('bo_ap_manager');
select t_ok(t_allowed(approve_invoice('AP-T1')), 'Accounts Payable approves the vendor''s invoice, on the website');
select t_ok((select vendor_cost = 4100 and total_cost = 4192 from work_order_costs where work_order = :'wo'), 'and its amount is on the work order by event');
select t_ok((select status from invoices where id = 'AP-T1') = 'Ready to pay', 'Nothing here paid it');
select pg_temp.as_('wo_director');
select t_ok(pg_temp.said(close_vendor_job((select id from work_order_vendor_jobs), 'Cancelled')) like 'Finance has approved%', 'Work with an approved invoice can''t be cancelled');
select t_ok(t_allowed(close_vendor_job((select id from work_order_vendor_jobs), 'Done')), 'The vendor is done, and the work order moves again (1)');
select t_ok((select status = 'In progress' and waiting_on is null from work_orders where id = :'wo'), 'The vendor is done, and the work order moves again');
-- two jobs on one order: a person says which
select t_ok(t_allowed(send_work_to_vendor(:'wp', 'PO-2304', null, 'Check the lights too')), 'A second work order goes under the same order');
insert into invoices (id, vendor, invoice_no, invoice_date, amount, po, status, pay_amount, entered_by) select 'AP-T2', vendor, 'C-901', current_date, 250, 'PO-2304', 'Ready for approval', 250, pg_temp.who('bo_ap_clerk') from purchase_orders where id = 'PO-2304';
select pg_temp.as_('bo_ap_manager'); select approve_invoice('AP-T2');
select t_ok((select job is null from work_order_vendor_invoices where invoice = 'AP-T2'), 'Its next invoice waits, since it could be for either');
select pg_temp.as_('wo_director');
select t_ok((select count(*) = 1 from facilities_vendor_invoice_todo('{}')) and t_allowed(match_vendor_invoice((select id from work_order_vendor_invoices where invoice = 'AP-T2'), (select id from work_order_vendor_jobs where work_order = :'wp'))), 'The director is asked, and says which (1)');
select t_ok((select vendor_cost = 250 from work_order_costs where work_order = :'wp'), 'The director is asked, and says which');
select t_ok(not exists (select 1 from event_inbox where status = 'Failed'), 'No hand-off failed');

-- ===== 5. Stock in more than one place =====
select pg_temp.as_('wo_tech');
select t_ok(not t_allowed(save_stock_place('TRUCK-12', 'Truck 12', 'Truck')), 'A technician can''t set up a place');
select pg_temp.as_('wo_director');
select t_ok(t_allowed(save_stock_place('truck-12', 'Truck 12', 'Truck', null, pg_temp.who('wo_tech'))) and t_allowed(save_stock_place('RBE-SR', 'Riverbend stockroom', 'Stockroom', 'RBE')), 'The director sets up a truck and a campus stockroom');
select t_ok(not exists (select 1 from records where kind = 'location' and key = 'TRUCK-12') and not t_allowed(save_stock_place('RBE', 'Riverbend', 'Stockroom')), 'A truck never joins the list of campuses, and a campus''s code stays the campus''s');
select pg_temp.as_('wo_tech');
create temp table h as select pg_temp.hand('P-FILTER', 'WH-MAIN') f;
select t_ok(t_allowed(move_parts('WH-MAIN', 'TRUCK-12', '[{"item": "P-FILTER", "qty": 10}, {"item": "P-CAP", "qty": 1}]', 'Stock up')) and pg_temp.hand('P-FILTER', 'TRUCK-12') = 10 and pg_temp.hand('P-FILTER', 'WH-MAIN') = (select f - 10 from h), 'Parts move from the warehouse to the truck');
select t_ok((select unit_cost = 12.50 from inventory where location = _stock_place('TRUCK-12') and item = t_rec('item', 'P-FILTER')), 'and keep their cost');
select t_ok(pg_temp.said(move_parts('WH-MAIN', 'TRUCK-12', '[{"item": "P-FILTER", "qty": 9999}]')) like '%on hand there.' and not t_allowed(move_parts('WH-MAIN', 'RBE', '[{"item": "P-FILTER", "qty": 1}]')) and not t_allowed(move_parts('TRUCK-12', 'TRUCK-12', '[{"item": "P-FILTER", "qty": 1}]')), 'Not more than there is, not to a campus with no stockroom, not to itself');
select t_ok(t_allowed(issue_part(:'wo', 'P-FILTER', 'TRUCK-12', 2)) and pg_temp.hand('P-FILTER', 'TRUCK-12') = 8, 'A part used on a job comes off the truck');
select t_ok((select x ->> 'place_key' = 'TRUCK-12' and (x ->> 'mine')::boolean from jsonb_array_elements(work_order_job(:'wo') -> 'stock') with ordinality y(x, n) where n = 1), 'and the technician''s own truck is offered first');
select t_ok(t_allowed(issue_part(:'wo', 'P-CAP', 'TRUCK-12', 1)), 'Taking the last one of a part with no reorder amount orders nothing and fails nothing (1)');
select t_ok(not exists (select 1 from event_inbox where status = 'Failed'), 'Taking the last one of a part with no reorder amount orders nothing and fails nothing');
select t_ok((record_stock_count('TRUCK-12', '[{"item": "P-FILTER", "counted": 6}]', 'Friday') ->> 'waiting')::boolean and pg_temp.hand('P-FILTER', 'TRUCK-12') = 8, 'A count that differs waits, and changes nothing yet');
select t_ok(not t_allowed(decide_stock_count((select id from stock_counts), true)) and not t_allowed(record_stock_count('TRUCK-12', '[{"item": "P-FILTER", "counted": 6}]')), 'The person who counted can''t approve it, or count over it');
select t_ok(t_allowed(issue_part(:'wo', 'P-FILTER', 'TRUCK-12', 1)), 'One more is used meanwhile');
select pg_temp.as_('wo_director');
select t_ok((select count(*) = 1 from facilities_stock_count_todo('{}')) and t_allowed(decide_stock_count((select id from stock_counts), true)) and pg_temp.hand('P-FILTER', 'TRUCK-12') = 5, 'The director approves, and the part used since stays used');
select t_ok((record_stock_count('RBE-SR', '[{"item": "P-FILTER", "counted": 1}]') ->> 'reason') like '%not kept there.' and (record_stock_count('TRUCK-12', '[{"item": "P-FILTER", "counted": 5}]') ->> 'waiting') = 'false', 'A part that isn''t kept there is refused, and a count that matches needs nobody');
select t_ok(pg_temp.said(save_stock_place('TRUCK-12', 'Truck 12', 'Truck', null, null, false)) like 'Move or count out%', 'A truck with parts on it can''t be closed');
select t_ok((select count(*) = 3 from jsonb_array_elements(stock_app() -> 'places')) and (select count(*) = 3 from jsonb_array_elements(stock_app('TRUCK-12') -> 'moves') m) is not true and jsonb_array_length(stock_app('TRUCK-12') -> 'moves') = 2, 'The Parts screen has the three places and each one''s moves');
select pg_temp.as_('campus_teacher');
select t_ok(not t_allowed(stock_app()) and not t_allowed(move_parts('WH-MAIN', 'TRUCK-12', '[{"item": "P-FILTER", "qty": 1}]')) and not t_allowed(record_stock_count('TRUCK-12', '[{"item": "P-FILTER", "counted": 6}]')), 'A teacher has nothing to do with stock');

-- ===== 6. The list =====
select pg_temp.as_('wo_director');
insert into work_orders (title, priority, location, category, created_at, status) select 'Bulk ' || n, (array['Low', 'Medium', 'High'])[1 + n % 3], t_rec('location', 'FHS'), 'Electrical', now() - n * interval '1 minute', 'Open' from generate_series(1, 700) n;
select t_ok((work_orders_list('{"tab": "Open"}') ->> 'total')::int = (select count(*) from work_orders where status <> 'Completed') and jsonb_array_length(work_orders_list() -> 'rows') = 50, 'Every open work order is counted, and a page holds fifty');
select t_ok(jsonb_array_length(my_work_orders() -> 'waiting') = 100 and (my_work_orders() ->> 'waiting_total')::int > 700, 'The phone gets the hundred due first, and is told how many there are');
select t_ok((select count(distinct r ->> 'id') = 700 from generate_series(1, 14) p, jsonb_array_elements(work_orders_list('{"q": "bulk ", "sort": "Newest"}', p) -> 'rows') r), 'The pages together hold each one once, the oldest too');
select t_ok((work_orders_list('{"campus": "FHS", "priority": "High", "category": "Electrical", "q": "Bulk"}') ->> 'total')::int = 233 and (work_orders_list('{"q": "100%"}') ->> 'total')::int = 0, 'Filters narrow it, and a percent sign is only a percent sign');
select t_ok((work_orders_list('{"priority": "Emergency and high"}') ->> 'total')::int = (wo_app_overview() ->> 'urgent_count')::int and (work_orders_list('{"tab": "Past deadline"}') ->> 'total')::int = (wo_app_overview() ->> 'breached')::int, 'Each number on the overview opens as many work orders as it says');
select t_ok(t_allowed(save_work_order_view('Founders, high', '{"campus": "FHS", "priority": "High", "drop": "table"}')), 'A filter is saved by name (1)');
select t_ok((select v -> 'filter' = '{"campus": "FHS", "priority": "High"}' from jsonb_array_elements(work_orders_list() -> 'views') v), 'A filter is saved by name');
select pg_temp.as_('wo_tech');
select t_ok(jsonb_array_length(work_orders_list() -> 'views') = 0 and not t_allowed(delete_work_order_view((select id from work_order_views))), 'and is only that person''s');
select pg_temp.as_('campus_teacher');
select t_ok((work_orders_list('{"tab": "All"}') ->> 'total')::int = (select count(*) from work_orders where pg_temp.who('campus_teacher') in (created_by, assigned_to, requester)) and not (work_orders_list() ->> 'whole')::boolean, 'A teacher''s list holds only their own');
