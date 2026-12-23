-- Devices, books and materials checked out to students (0378), as the demo's own people: the campus office for its campus,
-- Technology only for the campuses someone else named, a guardian for their own student, and a second person for the count.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_checkout.sql

select set_config('k12.sis_key', coalesce(nullif(current_setting('k12.sis_key', true), ''), repeat('k', 40)), false);
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('co' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('co' || key)::uuid, key from demo_personas where person is not null;
create function co_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('co' || p)::uuid::text, false) $$;
create function co_text(p_sql text) returns text language plpgsql security definer as $$ declare n text; begin execute p_sql into n; return n; end $$;
create function co_loc(p text) returns uuid language sql security definer as $$ select id from records where kind = 'location' and key = p $$;
insert into auth.users (id) select md5('co-' || k)::uuid from unnest(array['maria', 'nina']) k;
insert into org_members (auth_user_id, org_id) select md5('co-' || k)::uuid, 'a0000000-0000-0000-0000-000000000001' from unnest(array['maria', 'nina']) k;
insert into user_org (auth_user_id, org_id) select md5('co-' || k)::uuid, 'a0000000-0000-0000-0000-000000000001' from unnest(array['maria', 'nina']) k on conflict do nothing;
update guardians set auth_user_id = md5('co-maria')::uuid where id = 'd6000000-0000-0000-0000-000000000001';
update guardians set auth_user_id = md5('co-nina')::uuid where id = 'd6100000-0000-0000-0000-000000000089';
create function co_fam(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('co-' || p)::uuid::text, false) $$;
grant execute on function co_as(text), co_text(text), co_loc(text), co_fam(text) to authenticated;
\set MIA 'd5000000-0000-0000-0000-000000000001'
\set HUGO 'd5100000-0000-0000-0000-000000000089'
\set THEO 'd5200000-0000-0000-0000-000000000378'
select count(*) as outs from checkouts \gset
\i supabase/seed/demo_checkout.sql
select t_ok((select count(*) from checkouts) = :outs and :outs = 21 and (select count(*) from checkout_counts) = 1, 'The demo has 21 check-outs and one count, and loading it again adds none');
select t_ok(not has_table_privilege('authenticated', 'checkouts', 'select') and not has_table_privilege('authenticated', 'checkout_losses', 'select'), 'No screen reads the tables themselves');
select t_ok((select count(*) from class_enrollments e join classes c on c.id = e.class where c.campus = co_loc('RBE') and e.student = :'HUGO') > 0, 'Hugo is in a class at Riverbend');
set role authenticated;

-- ===================================================================== the campus office
select co_as('campus_secretary');
select t_ok(checkout_overview() ->> 'campus_name' = 'Riverbend Elementary' and jsonb_array_length(checkout_overview() -> 'campuses') = 1 and (checkout_overview() -> 'totals' ->> 'out')::int = jsonb_array_length(checkout_overview() -> 'items'),
  'The office sees its own campus, and the number out is the length of the list');
select t_ok((checkout_overview() -> 'totals' ->> 'overdue')::int = 2 and (checkout_overview() -> 'returns' -> 0 ->> 'name') = 'Theo Marsh' and (checkout_overview() -> 'returns' -> 0 ->> 'items')::int = 2, 'Two are past their date, and the student who left is on the return list with two items');
select t_ok(not t_allowed(checkout_overview(co_loc('FHS'))) and not t_allowed(check_out(co_loc('FHS'), '[{"student": "DEMO-S0301", "code": "CB-FHS-2201"}]')) and not t_allowed(checkout_students(co_loc('FHS'), null, 'an')) and not t_allowed(checkout_student('d5000000-0000-0000-0000-000000000005')),
  'It reads and changes nothing at another campus');
select check_out(co_loc('RBE'), '[{"student": "demo-s0102", "code": "cb-rbe-0514", "accessories": ["Charger", "Anything else"]}, {"student": "DEMO-S0102", "code": "CB-FHS-2201"}, {"student": "DEMO-S0301", "code": "CB-RBE-0513"}, {"student": "DEMO-S0102", "code": "CB-RBE-0501"}, {"student": "DEMO-S0102", "code": "NOPE"}, {"student": "DEMO-S0102", "code": "MT-CALC", "qty": "25"}, {"student": "DEMO-S0102", "code": "MT-CALC", "qty": 2}, {"student": "DEMO-S0102", "code": "BK-0301-0004"}]') as r \gset
select t_ok((:'r'::jsonb ->> 'done')::int = 2 and :'r'::jsonb -> 'results' -> 0 ->> 'ok' = 'true' and :'r'::jsonb -> 'results' -> 1 ->> 'reason' ~ 'on the list at Founders High' and :'r'::jsonb -> 'results' -> 2 ->> 'reason' ~ 'No student enrolled at this campus'
   and :'r'::jsonb -> 'results' -> 3 ->> 'reason' ~ 'another student' and :'r'::jsonb -> 'results' -> 4 ->> 'reason' ~ 'isn''t on the list' and :'r'::jsonb -> 'results' -> 5 ->> 'reason' = 'Only 24 left at this campus.' and :'r'::jsonb -> 'results' -> 7 ->> 'reason' ~ 'lost',
  'A cart goes out in one step: good lines go, and each of the others says why');
select t_ok(co_text($$select accessories::text from checkouts where device = (select id from records where kind = 'device' and key = 'CB-RBE-0514')$$) = '{Charger}', 'Only accessories on the district''s own list are kept');
select t_ok(checkout_item('demo0514') ->> 'holder' = 'Eli Rivera' and (checkout_item('demo0514') ->> 'out')::boolean, 'A serial number finds the device and who has it');
select t_ok(jsonb_array_length(checkout_students(co_loc('RBE'), null, 'riv') -> 'students') = 2 and jsonb_array_length(checkout_students(co_loc('RBE'), null, 'r') -> 'students') = 0, 'A search needs two letters');
select t_ok(jsonb_array_length(checkout_students(co_loc('RBE'), (select (c ->> 'id')::uuid from jsonb_array_elements(checkout_overview() -> 'classes') c where c ->> 'name' like 'Reading%'), null) -> 'students') = 12, 'A whole class comes up at once');

select check_in(co_loc('RBE'), '[{"code": "CB-RBE-0514", "condition": "Damaged", "accessories": []}, {"code": "CB-RBE-0514"}, {"code": "MT-CALC"}]') as r \gset
select t_ok((:'r'::jsonb ->> 'done')::int = 1 and (:'r'::jsonb -> 'results' -> 0 ->> 'damaged')::boolean and :'r'::jsonb -> 'results' -> 0 -> 'not_back' = '["Charger"]' and :'r'::jsonb -> 'results' -> 1 ->> 'reason' ~ 'isn''t checked out' and :'r'::jsonb -> 'results' -> 2 ->> 'reason' ~ 'from the student''s list',
  'It comes back with its condition, and says what did not come with it');
select x ->> 'id' as calc from jsonb_array_elements(checkout_student('d5000000-0000-0000-0000-000000000002') -> 'held') x \gset
select t_ok((check_in(co_loc('RBE'), jsonb_build_array(jsonb_build_object('checkout', :'calc', 'qty', 1))) ->> 'done')::int = 1, 'One of two calculators comes back');
select t_ok((checkout_student('d5000000-0000-0000-0000-000000000002') -> 'held' -> 0 ->> 'qty')::int = 1, 'and the student still has the other');
select check_in(co_loc('RBE'), jsonb_build_array(jsonb_build_object('checkout', :'calc')));
select t_ok(jsonb_array_length(checkout_student('d5000000-0000-0000-0000-000000000002') -> 'past') = 3, 'until that comes back too');

-- ===================================================================== lost and damaged: an amount is proposed, nothing is charged
select x ->> 'id' as line, x ->> 'student' as who from jsonb_array_elements(checkout_overview(null, 'CB-RBE-0505') -> 'items') x \gset
select x ->> 'id' as price from jsonb_array_elements(checkout_overview() -> 'prices') x where x ->> 'name' = 'Chromebook, not returned' \gset
select x ->> 'id' as bookprice from jsonb_array_elements(checkout_overview() -> 'prices') x where x ->> 'name' like 'Book, not returned%' \gset
select t_ok(not t_allowed(record_item_loss(:'line', 'Lost', :'bookprice')), 'A price for a book does not fit a Chromebook');
select record_item_loss(:'line', 'Lost', :'price') as r \gset
select t_ok((:'r'::jsonb ->> 'amount')::numeric = 289 and checkout_item('CB-RBE-0505') ->> 'status' = 'Lost' and not t_allowed(record_item_loss(:'line', 'Lost', :'price')), 'A loss is recorded once, with the amount on the district''s list, and the device is listed as lost');
select t_ok(co_text($$select payload ->> 'proposed_amount' from events where name = 'technology.item.lost' order by id desc limit 1$$) = '289.00' and co_text($$select (payload::text ~* 'name')::text from events where name = 'technology.item.lost' order by id desc limit 1$$) = 'false', 'The event carries the amount and no name');
select t_ok((check_in(co_loc('RBE'), '[{"code": "CB-RBE-0505"}]') -> 'results' -> 0 ->> 'reason') ~ 'listed as lost' and t_allowed(take_back_item_loss((:'r'::jsonb ->> 'id')::uuid)), 'A lost device can''t just be checked in: the loss is taken back');
select t_ok(checkout_item('CB-RBE-0505') ->> 'status' = 'In service' and not t_allowed(take_back_item_loss((:'r'::jsonb ->> 'id')::uuid)), 'When it turns up, the record is taken back and the device is in service again');

-- ===================================================================== a student leaves
reset role;
select t_ok((select title from technology_checkout_todo('{}') where key = 'checkout-returns') = 'Collect devices and books: 1 student is leaving' and not exists (select 1 from technology_checkout_todo('{}') where title || detail ~ 'Theo|Marsh'), 'The office has a to-do, and it names nobody');
set role authenticated;
select t_ok(t_allowed(withdraw_student(:'MIA')), 'Mia leaves the district');

select t_ok(exists (select 1 from jsonb_array_elements(checkout_overview() -> 'returns') x where x ->> 'student' = :'MIA' and (x ->> 'items')::int > 0), 'and a return list is made from the event');
select jsonb_agg(jsonb_build_object('checkout', x ->> 'id')) as lines from jsonb_array_elements(checkout_student(:'MIA') -> 'held') x \gset
select t_ok((check_in(co_loc('RBE'), :'lines') ->> 'done')::int = jsonb_array_length(:'lines'::jsonb), 'Everything Mia had comes back at once');
select t_ok(not exists (select 1 from jsonb_array_elements(checkout_overview() -> 'returns') x where x ->> 'student' = :'MIA'), 'When everything is back the list closes itself');

-- ===================================================================== Technology: only the campuses someone else named
select co_as('it_tech');
select t_ok(jsonb_array_length(checkout_overview() -> 'campuses') = 2 and not (checkout_overview() ->> 'can_setup')::boolean and not t_allowed(set_checkout_campus('d0000000-0000-0000-0000-000000000016', co_loc('LMS'), true)), 'A technician covers the two campuses named for them, and can''t add one');
select t_ok(not t_allowed(checkout_overview(co_loc('LMS'))) and not t_allowed(checkout_student('d5000000-0000-0000-0000-000000000003')), 'and sees no student anywhere else');
select t_ok((check_out(co_loc('FHS'), '[{"student": "DEMO-S0301", "code": "CB-FHS-2201"}, {"student": "DEMO-S0301", "code": "BK-0901-0001"}]') ->> 'done')::int = 2, 'The technician hands out a device and a book at the high school');
select co_as('campus_secretary');
select t_ok(checkout_item('CB-FHS-2201') ->> 'holder' = 'A student at another campus' and checkout_item('CB-FHS-2201') -> 'student' = 'null', 'The elementary office can see that it is out, and not who has it');
select t_ok(check_in(co_loc('RBE'), '[{"code": "CB-FHS-2201"}]') -> 'results' -> 0 @> '{"ok": true, "student": "A student at another campus", "belongs_to": "Founders High"}', 'It can take it back, and is told where it belongs');
select co_as('it_director');
select t_ok((checkout_lists() ->> 'can_setup')::boolean and not t_allowed(set_checkout_campus('d0000000-0000-0000-0000-000000000014', co_loc('FHS'), true)) and t_allowed(set_checkout_campus('d0000000-0000-0000-0000-000000000016', co_loc('LMS'), true)), 'A director names a technician''s campuses, never their own');
select co_as('it_tech'); select t_ok(t_allowed(checkout_overview(co_loc('LMS'))), 'and the technician has that campus from then on');
select co_as('it_director'); select t_ok(t_allowed(set_checkout_campus('d0000000-0000-0000-0000-000000000016', co_loc('LMS'), false)), 'until it is taken away');
select co_as('it_tech'); select t_ok(not t_allowed(checkout_overview(co_loc('LMS'))), 'when the names go too');
select co_as('it_helpdesk'); select t_ok(not t_allowed(checkout_overview()) and not t_allowed(checkout_item('CB-RBE-0501')), 'The help desk clerk has no way in');
select co_as('campus_teacher'); select t_ok(not t_allowed(checkout_overview()) and not t_allowed(check_out(co_loc('RBE'), '[{"student": "DEMO-S0102", "code": "CB-RBE-0513"}]')), 'nor does a teacher');
select co_as('hr_director'); select t_ok(not t_allowed(checkout_overview()) and not t_allowed(checkout_lists()), 'nor Human Resources');
select co_as('core'); select t_ok(not t_allowed(checkout_overview()), 'nor the System Architect');

-- ===================================================================== titles, copies and prices
select co_as('campus_secretary');
select t_ok(not t_allowed(save_material_title(null, 'X-1', 'A book')) and not t_allowed(save_checkout_price(null, 'Case', 12)), 'The campus office does not change the district''s lists');
select x ->> 'id' as math from jsonb_array_elements(checkout_lists() -> 'titles') x where x ->> 'code' = 'BK-0301' \gset
select x ->> 'id' as calcs from jsonb_array_elements(checkout_lists() -> 'titles') x where x ->> 'code' = 'MT-CALC' \gset
select t_ok((save_material_copies(:'math', co_loc('RBE'), null, array['BK-0301-0101', 'BK-0301-0001', 'CB-RBE-0501', 'BK-0901-0002']) @> '{"added": 1, "taken": ["CB-RBE-0501", "BK-0901-0002"]}'), 'It adds copies at its own campus, and a tag already used elsewhere is turned away');
select t_ok(not t_allowed(save_material_copies(:'math', co_loc('FHS'), null, array['ZZ-1'])) and not t_allowed(save_material_copies(:'math', co_loc('RBE'), 5)) and t_allowed(save_material_copies(:'calcs', co_loc('RBE'), 26)), 'not at another campus, and a count only for a title kept by count');
select co_as('it_director');
select t_ok(t_allowed(import_rows('book_titles', '[{"code": "BK-0401", "name": "Grade 4 atlas", "kind": "book", "own_tags": "no"}]', true)) and t_allowed(import_rows('book_copies', '[{"title_code": "BK-0401", "location_key": "RBE", "count": "12"}]', true)) and t_allowed(import_rows('checkout_prices', '[{"label": "Case", "amount": "12.00"}]', true)), 'Titles, copies and prices load from sheets');
select import_rows('student_checkouts', '[{"student_id": "DEMO-S0102", "tag": "BK-0401", "count": "1"}, {"student_id": "DEMO-S0301", "tag": "BK-0401"}]', true) as r \gset
select t_ok(not (:'r'::jsonb ->> 'allowed')::boolean and (:'r'::jsonb -> 'results' -> 0 ->> 'ok')::boolean and :'r'::jsonb -> 'results' -> 1 ->> 'message' ~ 'isn''t part of your role', 'What students already have loads too, only for the campuses of whoever loads it');

-- ===================================================================== the count: a second person closes it
select co_as('campus_attendance');
select x ->> 'id' as cnt from jsonb_array_elements(checkout_overview() -> 'counts') x where x ->> 'status' = 'Open' \gset
select t_ok(not (item_count(:'cnt') ->> 'can_close')::boolean and not t_allowed(close_item_count(:'cnt')), 'Whoever counted can''t close it');
select item_count(:'cnt') as r \gset
select t_ok((select bool_and((x ->> 'result') = w.r) from (values ('CB-LMS-1107', 'Belongs somewhere else'), ('OLD-CART-07', 'Not on the list'), ('CB-RBE-0509', 'Here, still checked out'), ('CB-RBE-0501', 'With a student'), ('CB-RBE-0514', 'Missing'), ('CB-RBE-0412', 'Here')) w(c, r) join jsonb_array_elements(:'r'::jsonb -> 'rows') x on x ->> 'code' = w.c)
   and (select sum((x ->> 'n')::int) from jsonb_array_elements(:'r'::jsonb -> 'totals') x) = jsonb_array_length(:'r'::jsonb -> 'rows') and position('Rivera' in :'r') = 0, 'It says what is here, missing, with a student, from another campus or on no list, and names nobody');
select t_ok(count_items(:'cnt', '[{"code": "CB-RBE-0514"}, {"code": "BK-0301-0001"}]') -> 'results' @> '[{"code": "CB-RBE-0514", "result": "Here"}, {"code": "BK-0301-0001", "ok": false}]', 'A device joins the count, and a book does not');
select t_ok(not t_allowed(start_item_count(co_loc('RBE'), 'Devices')) and t_allowed(start_item_count(co_loc('RBE'), 'Books and materials')), 'One open count for each kind at a campus');
select x ->> 'id' as books from jsonb_array_elements(checkout_overview() -> 'counts') x where x ->> 'kind' = 'Books and materials' \gset
select t_ok(count_items(:'books', '[{"code": "MT-CALC", "qty": 20}, {"code": "BK-0301-0011"}]') -> 'results' @> '[{"code": "MT-CALC", "result": "Short"}]', 'Twenty calculators counted against 26 is short');
select co_as('it_tech');
reset role; select t_ok(exists (select 1 from technology_checkout_todo('{}') where key = 'checkout-counts'), 'The technician who covers the campus has a to-do to check it'); set role authenticated;
select t_ok((item_count(:'cnt') ->> 'can_close')::boolean and t_allowed(close_item_count(:'cnt')), 'and closes it');
select item_count(:'cnt') as r \gset
select t_ok(:'r'::jsonb ->> 'status' = 'Closed' and exists (select 1 from jsonb_array_elements(:'r'::jsonb -> 'rows') x where x ->> 'result' = 'With a student') and not t_allowed(count_items(:'cnt', '[{"code": "CB-RBE-0501"}]')), 'A closed count keeps what it found and takes nothing more');
select co_as('campus_secretary');
select check_in(co_loc('RBE'), '[{"code": "CB-RBE-0501"}]');
select t_ok(checkout_item('CB-RBE-0501') ->> 'out' = 'false' and exists (select 1 from jsonb_array_elements(item_count(:'cnt') -> 'rows') x where x ->> 'code' = 'CB-RBE-0501' and x ->> 'result' = 'With a student'), 'and does not change when an item comes back later');

-- ===================================================================== the family
select co_as('campus_secretary');
select t_ok((check_out(co_loc('RBE'), '[{"student": "DEMO-S0102", "code": "CB-RBE-0513"}]') ->> 'done')::int = 1, 'Eli takes a Chromebook home');
select co_fam('maria');
select t_ok((select count(*) from jsonb_array_elements(my_student_items() -> 'students') x where x ->> 'name' = 'Eli' and x -> 'items' @> '[{"code": "CB-RBE-0513"}]') = 1 and position('Theo' in my_student_items()::text) = 0, 'The parent sees it, and no other child''s');
select t_ok(not t_allowed(checkout_overview()) and not t_allowed(checkout_student(:'MIA')), 'and nothing of the staff side');
select co_fam('nina'); select t_ok(position('CB-RBE-0513' in my_student_items()::text) = 0, 'Another parent does not see it');
reset role;
select t_ok(exists (select 1 from disclosure_log where area = 'devices'), 'What a parent opened is in the disclosure log');
update settings set value = 'false' where key = 'checkout_family_view';
set role authenticated; select co_fam('maria'); select t_ok(my_student_items() -> 'students' = '[]', 'The district can switch it off');
reset role;
select co_as('supt_technology'); set role authenticated;
select t_ok(not t_allowed(checkout_overview(co_loc('RBE'))), 'Before the notice the superintendent sees no student here');
select acknowledge_record_notice('student');
begin read only;
select t_ok(jsonb_array_length(checkout_overview(co_loc('RBE')) -> 'items') > 0, 'After it, the superintendent reads what is out');
commit;
select t_ok(not t_allowed(check_out(co_loc('RBE'), '[{"student": "DEMO-S0102", "code": "CB-RBE-0412"}]')), 'and hands nothing out');
reset role;
