-- The job site, drawings and the contractor sign-in (0460 to 0463) on the demo district: a signed report never changes, the
-- person who fixed an item never closes it, a mark keeps its place, and a contractor sees one contract and nothing else, on
-- terms they accepted, until their last day.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_sites.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('fd' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('fd' || key)::uuid, key from demo_personas where person is not null;
insert into auth.users (id, email, email_confirmed_at) values (md5('c1')::uuid, 'marisol.trent@gulfcoastbuilders.example', now()), (md5('c2')::uuid, 'someone.else@another.example', now()), (md5('c3')::uuid, 'owen.pike@gulfcoastbuilders.example', now());
create function fd_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('fd' || p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5('fd' || p)::uuid, 'role', 'authenticated')::text, false), set_config('k12.org', '', false); select null::void $$;
create function fd_con(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5(p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5(p)::uuid, 'role', 'authenticated', 'email', (select email from auth.users where id = md5(p)::uuid))::text, false), set_config('k12.org', '', false); select null::void $$;
create function fd_s(p_screen text, p_ref text default null) returns jsonb language sql as $$ select shared_screen('projects', p_screen, p_ref, null, true) $$;
create function fd_find(j jsonb, p_title text) returns jsonb language sql as $$ select r from jsonb_array_elements(j -> 'sections') s, jsonb_array_elements(s -> 'rows') r where r ->> 'title' = p_title limit 1 $$;
create function fd_acts(j jsonb) returns text language sql as $$ select string_agg(a ->> 'id', ',' order by a ->> 'id') from jsonb_array_elements(j -> 'actions') a $$;
create function fd_today() returns date language sql security definer as $$ select _gov_today() $$;
alter function fd_con(text) security definer;
create function fd_shut(p_sql text) returns boolean language plpgsql as $$ declare j jsonb; begin execute p_sql into j; return not coalesce((j ->> 'allowed')::boolean, false); exception when others then return true; end $$;
grant execute on function fd_shut(text) to authenticated;
grant execute on function fd_as(text), fd_con(text), fd_s(text, text), fd_find(jsonb, text), fd_acts(jsonb), fd_today() to authenticated;
set role authenticated;

-- ===== 1. Daily reports =====
select fd_as('pm_director');
select save_field_report('CP-DEMO1', fd_today(), '{"work":"Framed the west wall.","crews":"Concrete, 12, 96\nLabor, 4","delay_hours":"2","delays":"Late truck"}') ->> 'id' as r \gset
select t_ok((select crews = '[{"name":"Concrete","count":12,"hours":96},{"name":"Labor","count":4}]'::jsonb from field_reports where id = :'r'), 'Crews are typed one a line and kept as figures');
reset role;
select t_ok(_site_lines(E'Electricians, approx., 8\nPainters, approx. 12, 95F') = '[{"name":"Electricians","hours":8},{"name":"Painters","count":12,"hours":95}]'::jsonb and _site_num('1,250') = 1250 and _site_num('none') is null, 'and words around a number never stop a report or change the figure');
set role authenticated;
select save_field_report('CP-DEMO1', fd_today(), '{"work":"Framed the west and south walls."}');
select t_ok((select count(*) from field_reports where project = 'CP-DEMO1' and cc is null) = 1, 'Saving the same day again changes the one report');
select t_ok(not t_allowed(save_field_report('CP-DEMO1', fd_today() + 1, '{"work":"x"}')) and not t_allowed(save_field_report('CP-DEMO1', fd_today() - 1, '{}')), 'Tomorrow cannot be reported, and a report says what was done');
select t_ok(t_allowed(sign_field_report(:'r')), 'It is signed');
select t_ok(save_field_report('CP-DEMO1', fd_today(), '{"work":"Changed my mind"}') ->> 'reason' like '%is signed%', 'and then it never changes');
select add_field_report_note(:'r', 'The truck came at noon.');
select t_ok((select later_notes -> 0 ->> 'note' from field_reports where id = :'r') = 'The truck came at noon.', 'What is learned later goes under it, with a name');
select t_ok(jsonb_array_length((select s -> 'rows' from jsonb_array_elements(fd_s('Daily reports') -> 'sections') s where s ->> 'title' = 'Work days with no report')) >= 1, 'A work day with no report is listed');
select '11111111-1111-4111-8111-111111111111' as ref \gset
select t_ok((save_field_item('CP-DEMO1', 'Punch item', 'From the phone with no signal', null, null, null, null, false, :'ref') ->> 'id') = (save_field_item('CP-DEMO1', 'Punch item', 'From the phone with no signal', null, null, null, null, false, :'ref') ->> 'id'), 'An item sent twice by a phone that came back online is one item');

-- ===== 2. Found, fixed, closed =====
select save_field_item('CP-DEMO1', 'Issue', 'Loose railing', null, 'Stair 2', 'CC-100', null, true) ->> 'id' as i \gset
select t_ok((select due_on = fd_today() from field_items where id = :'i'), 'Something unsafe is due today');
select t_ok(not t_allowed(close_field_item(:'i', true)), 'An item nobody fixed cannot be closed');
select fix_field_item(:'i', 'Tightened');
select t_ok(close_field_item(:'i', true) ->> 'reason' like '%someone else%', 'Whoever marked it fixed does not close it');
select fd_as('pm_manager');
select t_ok(not t_allowed(close_field_item(:'i', false)) and t_allowed(close_field_item(:'i', false, 'It still moves')), 'Sending it back says why');
select t_ok((select status = 'Open' and sent_back = 1 and fixed_by is null from field_items where id = :'i'), 'and opens it again');
select fix_field_item(:'i', 'New bolts');
select fd_as('pm_director');
select t_ok(t_allowed(close_field_item(:'i', true)), 'and someone else closes it');
select t_ok(my_work()::text like '%marked fixed%', 'The project''s manager has the checks on their to-do list');
select fd_as('wo_tech');
select t_ok(not t_allowed(save_field_item('CP-DEMO1', 'Issue', 'Not mine')) and fd_s('Site items') ->> 'allowed' = 'false' and (select count(*) from field_items) = 0, 'Someone outside Construction adds nothing and sees nothing');
select fd_as('supt_projects');
select t_ok(fd_s('Site items') ->> 'allowed' = 'true' and not jsonb_path_exists(fd_s('Site items'), '$.**.actions[*]') and not jsonb_path_exists(fd_s('Drawings'), '$.**.actions[*]') and not jsonb_path_exists(fd_s('Contractors'), '$.**.actions[*]'), 'The superintendent reads all of it and changes nothing');

-- ===== 3. Meetings and materials =====
select fd_as('pm_director');
select save_site_meeting('CP-DEMO1', 'Safety stand-down', fd_today()) ->> 'id' as m \gset
select t_ok(not t_allowed(save_site_action(:'m', 'Order guard rails')), 'An action item belongs to someone');
select save_site_action(:'m', 'Order guard rails', (select person from demo_personas where key = 'pm_manager'), null, fd_today() + 2);
select fd_as('pm_manager');
select t_ok(my_work()::text like '%Order guard rails%', 'and it is on that person''s to-do list');
select finish_site_action((select id from site_actions where what = 'Order guard rails'));
select t_ok(my_work()::text not like '%Order guard rails%', 'until it is done');
select t_ok(fd_find(fd_s('Materials'), 'Packaged rooftop units') ->> 'status' = 'Comes after it is needed' and fd_find(fd_s('Materials'), 'Door hardware for the secure vestibule') ->> 'status' = 'Order within two weeks', 'A late material and one to order soon say so');

-- ===== 4. Drawings =====
select fd_as('pm_director');
select t_ok(fd_find(fd_s('Drawings'), 'A-101 First floor plan, east wing') ->> 'detail' like 'Addendum 2%', 'The list shows the newest issue of a sheet');
select id as sh from drawing_sheets where number = 'A-101' and current \gset
select id as old from drawing_sheets where number = 'A-101' and not current \gset
select t_ok(jsonb_array_length(fd_s('Drawings', 'sheet:' || :'sh') -> 'drawing' -> 'marks') = 2, 'Pins still open came over to the new issue');
select t_ok(fd_s('Drawings', 'sheet:' || :'old') ->> 'note' like '%older issue%' and fd_s('Drawings', 'sheet:' || :'old') -> 'drawing' ->> 'pin' is null, 'The old issue is kept, marked as old, and takes no new marks');
select t_ok(not t_allowed(add_drawing_mark(:'sh', '[[1.4,0.2]]', 'pin', 'Off the page')) and not t_allowed(add_drawing_mark(:'sh', '[["a",0.2]]', 'pin', 'Not a place')), 'A mark off the page is refused');
select add_drawing_mark(:'sh', '[[0.5,0.5]]', 'pin', 'Is this wall rated?', 'question', 1, 'CC-100') ->> 'id' as q \gset
select t_ok((select question like '%Sheet A-101, Addendum 2%' and cc = 'CC-100' from rfis where id = :'q'), 'A pin opens a question that says which sheet it is on');
select t_ok(not t_allowed(add_drawing_sheet('CP-DEMO1', (select document from drawing_sheets where id = :'sh'), 'a-101', 'Again', 'Architectural', 'Addendum 2', fd_today())), 'The same issue is not added twice');

-- ===== 5. A contractor: one contract, on terms they accepted =====
select t_ok(jsonb_path_exists(public_portals('demo'), '$.portals[*] ? (@.key == "contractor" && @.open == true)'), 'The district''s page lists the contractor sign-in while it is on');
select fd_con('c2');
select t_ok((link_contractor_account('demo') ->> 'linked')::boolean = false and (contractor_home('demo') ->> 'contractor')::boolean = false and not t_allowed(contractor_screen('demo', 'CC-100')), 'Someone who was not invited gets nothing, and is not told why');
select fd_con('c3');
select link_contractor_account('demo');
select t_ok((contractor_home('demo') ->> 'terms_due')::boolean and not t_allowed(contractor_screen('demo', 'CC-100')), 'An invited person sees only the terms until they accept them');
select accept_contractor_terms('demo');
select t_ok(t_allowed(contractor_screen('demo', 'CC-100')), 'and then their contract');
select t_ok(not t_allowed(contractor_screen('demo', 'CC-101')) and not t_allowed(contractor_ask('demo', 'CC-101', 'Hello', 'Can you see me?')), 'and no other contract');
select t_ok((select count(*) from field_items) = 0 and (select count(*) from rfis) = 0 and (select count(*) from people) = 0 and (select count(*) from construction_contracts) = 0 and (select count(*) from contractor_people) = 0, 'They read no table at all');
select t_ok(fd_shut($q$select shared_screen('projects', 'Site items')$q$) and fd_shut($q$select submit_pay_app('CC-100', current_date, '[]')$q$) and fd_shut($q$select close_field_item('FI-100', true)$q$) and fd_shut($q$select _submit_pay_app('CC-100', current_date, '[]', null, null)$q$), 'and none of the staff''s screens or steps');
select contractor_ask('demo', 'CC-100', 'Slab thickness', 'Is it 5 or 6 inches at the dock?') ->> 'id' as cq \gset
select t_ok(t_allowed(contractor_save_report('demo', 'CC-100', fd_today(), '{"work":"Set steel."}')), 'They write their firm''s report');
select fd_as('pm_director');
select id as cr from field_reports where project = 'CP-DEMO1' and cc = 'CC-100' and day = fd_today() \gset
select t_ok((select ball_in_court = 'District' and created_by is null from rfis where id = :'cq') and fd_s('Daily reports')::text like '%Owen Pike%', 'The district sees both, with who sent them');
select t_ok(sign_field_report(:'cr') ->> 'reason' like '%The firm that wrote%', 'and cannot sign the firm''s report for it');
select fd_con('c3');
select t_ok(t_allowed(contractor_sign_report('demo', 'CC-100', :'cr')) and not t_allowed(contractor_save_report('demo', 'CC-100', fd_today(), '{"work":"More"}')), 'The firm signs its own, once');
select save_ from (select contractor_screen('demo', 'CC-100', 'Site items')::text as save_) z \gset
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false); select id as fi from field_items where cc = 'CC-100' and status = 'Open' and title like 'Door does%' \gset
set role authenticated;
select t_ok(t_allowed(contractor_fix_item('demo', 'CC-100', :'fi', 'Adjusted the strike')) and not t_allowed(contractor_fix_item('demo', 'CC-100', 'FI-9999', 'Nothing')), 'They mark their own item fixed');
select fd_as('pm_director');
select t_ok((select status = 'Fixed' and fixed_by is null from field_items where id = :'fi'), 'which waits for the district');
select t_ok(t_allowed(close_field_item(:'fi', true)), 'and the district checks and closes it');

-- A pay application goes through the same checks a construction clerk's does
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false); update pay_apps set status = 'Paid' where cc = 'CC-100'; select id as l1 from sov_lines s where cc = 'CC-100' and scheduled_value > 0 and (select coalesce(sum(this_period), 0) from pay_app_lines l where l.sov_line = s.id) < scheduled_value - 2000 order by line_no limit 1 \gset
select id as other from sov_lines where cc = 'CC-101' limit 1 \gset
set role authenticated; select fd_con('c3');
select t_ok(not t_allowed(contractor_send_pay_app('demo', 'CC-100', fd_today(), jsonb_build_array(jsonb_build_object('sov_line', :l1, 'this_period', '999,999,999')))), 'A line cannot be billed past its value');
select t_ok(not t_allowed(contractor_send_pay_app('demo', 'CC-100', fd_today(), jsonb_build_array(jsonb_build_object('sov_line', :l1, 'this_period', '-5')))), 'or below zero');
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false); insert into sov_lines (cc, line_no, description, cost_code, scheduled_value) select 'CC-100', 990, 'Deduct for the test', cost_code, -5000 from sov_lines where cc = 'CC-100' limit 1 returning id as dl \gset
set role authenticated;
select t_ok(contractor_send_pay_app('demo', 'CC-100', fd_today(), jsonb_build_array(jsonb_build_object('sov_line', :dl, 'this_period', '900000000'))) ->> 'reason' like '%takes money off%', 'and nothing is billed on a line that takes money off');
reset role; delete from sov_lines where id = :dl; set role authenticated;
select contractor_send_pay_app('demo', 'CC-100', fd_today(), jsonb_build_array(jsonb_build_object('sov_line', :l1, 'this_period', '$1,000'), jsonb_build_object('sov_line', :l1, 'stored', '500'))) as pa \gset
select t_ok(t_allowed(:'pa'), 'What they typed on two boxes for one line is one line') ;
select t_ok(not t_allowed(contractor_send_pay_app('demo', 'CC-100', fd_today(), jsonb_build_array(jsonb_build_object('sov_line', :l1, 'this_period', '10')))), 'and only one is open at a time');
select fd_as('pm_manager');
select t_ok((select status = 'Submitted' and submitted_by is null and submitted_by_contact is not null from pay_apps where id = :'pa'::jsonb ->> 'id') and t_allowed(certify_pay_app(:'pa'::jsonb ->> 'id')), 'It waits for a construction manager, who certifies it');

-- Files: only one it said it would send, only on its own records
select fd_con('c3');
select contractor_upload_path('demo', 'CC-100', repeat('ab', 32), 'pdf') as up \gset
select t_ok(:'up' like 'a0000000-0000-0000-0000-000000000001/%.pdf' and contractor_file_ok(:'up', true) and not contractor_file_ok(replace(:'up', 'abab', 'cdcd'), true), 'Storage takes the file the server named, and no other');
select t_ok(contractor_upload_path('demo', 'CC-100', repeat('ab', 32), 'exe') is null and contractor_upload_path('demo', 'CC-101', repeat('ab', 32), 'pdf') is null, 'not a program, and not on another contract');
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false); insert into rfis (project, cc, subject, question) values ('CP-DEMO2', 'CC-101', 'Other firm', 'Private') returning id as oq \gset
-- As on Supabase, signed-in people can read storage.objects; the policies decide which rows
do $$ begin if to_regclass('storage.objects') is not null then grant usage on schema storage to authenticated; grant select on storage.objects to authenticated; execute (select format('insert into storage.objects (bucket_id, name) select %L, %L', 'district-documents', path) from contractor_uploads where path like '%' || repeat('ab', 32) || '.pdf'); end if; end $$;
set role authenticated; select fd_con('c3');
select t_ok(not t_allowed(contractor_add_file('demo', 'CC-100', 'question', :'oq', repeat('ab', 32), 'pdf', 'Detail')), 'A file cannot be put on another firm''s question');
select contractor_add_file('demo', 'CC-100', 'question', :'cq', repeat('ab', 32), 'pdf', 'Detail', 'Dock detail');
reset role; update contractor_uploads set at = now() - interval '2 hours'; set role authenticated;
select t_ok(contractor_file_ok(:'up', false) and not contractor_file_ok(:'up', true) and not contractor_file_ok(replace(:'up', 'abab', 'cdcd'), false), 'On its own question it can, and it reads there from then on; it is not sent again, and no other file reads');
select t_ok(contractor_screen('demo', 'CC-100', 'Questions')::text like '%Dock detail%' and contractor_screen('demo', 'CC-100', 'Questions')::text not like '%Other firm%', 'The question shows its file, and no other firm''s question');
select t_ok(jsonb_array_length(contractor_screen('demo', 'CC-100', 'Drawings', 'sheet:' || :'sh') -> 'drawing' -> 'marks') = 3 and not t_allowed(contractor_screen('demo', 'CC-100', 'Drawings', 'sheet:' || gen_random_uuid())), 'A shared sheet opens with this firm''s own pins');
select t_ok(t_allowed(contractor_add_mark('demo', 'CC-100', :'sh', '[[0.1,0.1]]', 'Column line does not match')) , 'and a pin on it is a question to the district');
select fd_as('pm_director'); select share_drawing_sheet(:'sh', false);
select fd_con('c3');
select t_ok(not t_allowed(contractor_screen('demo', 'CC-100', 'Drawings', 'sheet:' || :'sh')) and not t_allowed(contractor_add_mark('demo', 'CC-100', :'sh', '[[0.1,0.1]]', 'Still here')), 'A sheet that stops being shared is gone for them');
select t_ok(not t_allowed(contractor_save_sub_payment('demo', 'CC-100', fd_today(), 'Small Co', 100, true)) and t_allowed(contractor_save_sub_payment('demo', 'CC-100', fd_today(), 'Small Co', 100, true, 'City, 12')), 'A small business counts only with its certificate');

-- ===== 6. Inviting, and the last day =====
select fd_as('pm_manager');
select t_ok(not t_allowed(invite_contractor('CC-100', 'A Person', (select email from people where id = (select person from demo_personas where key = 'pm_director')), fd_today() + 10)), 'A district employee is not invited as a contractor');
select t_ok(not t_allowed(invite_contractor('CC-100', 'A Person', 'person@firm.example', fd_today() - 1)) and t_allowed(invite_contractor('CC-100', 'A Person', 'Person@Firm.example', fd_today() + 10)), 'A last day is required, and has not passed');
select fd_as('wo_director');
select t_ok(not t_allowed(invite_contractor('CC-100', 'B Person', 'b@firm.example', fd_today() + 10)), 'Only Construction invites');
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select count(*) from email_outbox where kind = 'contractor_invite' and to_email = 'person@firm.example' and link like '%/contractor') = 1, 'The invitation links to the district''s own page and carries no password');
update contractor_people set ends_on = _gov_today() - 1 where email like 'owen%';
set role authenticated; select fd_con('c3');
select t_ok(not (contractor_home('demo') ->> 'contractor')::boolean and not t_allowed(contractor_screen('demo', 'CC-100')) and not contractor_file_ok(:'up', false), 'The day after the last day, everything is closed to them, files too');
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false); update contractor_people set ends_on = _gov_today() + 9 where email like 'owen%'; update construction_contracts set status = 'Final accepted' where id = 'CC-100';
set role authenticated; select fd_con('c3');
select t_ok(not t_allowed(contractor_screen('demo', 'CC-100')), 'and so it is once the work is accepted');
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false); update construction_contracts set status = 'Active' where id = 'CC-100'; update settings set value = to_jsonb('New terms, long enough to count as real terms for a district.'::text) where key = 'contractor_terms' and org_id = 'a0000000-0000-0000-0000-000000000001';
set role authenticated; select fd_con('c3');
select t_ok((contractor_home('demo') ->> 'terms_due')::boolean and not t_allowed(contractor_screen('demo', 'CC-100')), 'When the terms change, they are read and accepted again');
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false); update settings set value = 'false' where key = 'contractor_portal' and org_id = 'a0000000-0000-0000-0000-000000000001';
set role authenticated; select fd_con('c3');
select t_ok(not (contractor_home('demo') ->> 'contractor')::boolean and not jsonb_path_exists(public_portals('demo'), '$.portals[*] ? (@.key == "contractor" && @.open == true)'), 'Turned off, it is closed and off the district''s page');
-- A submittal the contractor sends is a to-do until somebody reviews it (0783)
reset role;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into submittals (project, cc, spec_section, title, due_on, sent_by_contact) select 'CP-DEMO1', 'CC-100', '08 71 00', 'Door hardware from the contractor', _gov_today() + 14, (select id from contractor_people where email like 'owen%') returning id as csub \gset
select set_config('request.jwt.claim.sub', md5('fd' || (select key from demo_personas where person = (select manager from capital_projects where id = 'CP-DEMO1') limit 1))::uuid::text, false);
set role authenticated;
select t_ok((my_work()::text like '%Look at a submittal: Door hardware from the contractor%'), 'The project manager has a to-do for it');
select review_submittal(:'csub', 'Approved') \g /dev/null
select t_ok(not (my_work()::text like '%Look at a submittal: Door hardware from the contractor%'), 'and it goes once it is reviewed');
-- the bucket's rule never moves a staff member to another district
select fd_as('pm_director');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(not contractor_file_ok('b0000000-0000-0000-0000-000000000001/x.pdf', false) and current_setting('k12.org') = 'a0000000-0000-0000-0000-000000000001', 'Asking about another district''s file puts the caller''s own district back');
reset role;
select 'field and contractors: all checks passed';
