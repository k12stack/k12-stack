-- Start your district (0500, 0540 to 0544): the door, a practice district, every stack alone, any file, taking a load back,
-- work for a stack that is off, and turning one off and on.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_safety.sql
\i supabase/seed/demo_leaving.sql
select set_config('k12.org', '', false);
update signup_doors set mode = 'closed';
create function pg_temp.google(p text) returns void language plpgsql as $$ declare u uuid := md5(p)::uuid; begin
  insert into auth.users (id, email) values (u, p) on conflict do nothing;
  perform set_config('request.jwt.claims', format('{"sub": "%s", "role": "authenticated", "is_anonymous": false, "app_metadata": {"provider": "google"}, "email": "%s"}', u, p), false), set_config('request.jwt.claim.sub', u::text, false); end $$;
create function pg_temp.visitor(p text) returns void language plpgsql as $$ declare u uuid := md5(p)::uuid; begin
  insert into auth.users (id, is_anonymous) values (u, true) on conflict do nothing;
  perform set_config('request.jwt.claims', format('{"sub": "%s", "role": "authenticated", "is_anonymous": true}', u), false), set_config('request.jwt.claim.sub', u::text, false); end $$;

-- ===== The door =====
select pg_temp.google('new@district.example');
select create_organization('New ISD', array['work_orders'], true) as r \gset
select t_ok(not t_allowed(:'r'::jsonb) and (:'r'::jsonb ->> 'closed')::boolean, 'Real sign-ups are closed on the server, whatever the browser sends');
select t_ok((signup_state() ->> 'state') = 'closed', 'and the app is told so');
update signup_doors set mode = 'invited';
insert into signup_invites (email, district, checked_how) values ('new@district.example', 'New ISD', 'Called the number on the state''s district list');
select t_ok(t_allowed(create_organization('New ISD', array['work_orders'], true)), 'Someone the owner invited gets in');
select t_ok((select used_at is not null from signup_invites where email = 'new@district.example'), 'once');
select pg_temp.google('stranger@district.example');
select t_ok(not t_allowed(create_organization('Stranger ISD', array['work_orders'], true)), 'and nobody else does');
select t_ok(not t_allowed(start_practice('Practice', array['work_orders'])), 'A practice district belongs to the demo, not to an account');

-- ===== Every stack alone, in a practice district =====
do $$ declare a text; r jsonb; k record; b jsonb; loaded int; begin
  for a in select app_id from stack_catalog where status = 'live' order by sort loop
    perform pg_temp.visitor('visitor ' || a);
    r := start_practice('Practice ' || a, array[a]);
    if not t_allowed(r) then raise exception 'FAIL - % would not start: %', a, r ->> 'reason'; end if;
    if a = 'business_office' then perform name_cfo(); end if;   -- 0549
    for k in select kind from setup_items where app_id = a and need = 'needs' and not (a = 'elevate' and kind = 'elevate_assignments') order by sort loop
      r := load_sample(k.kind);
      if not t_allowed(r) then raise exception 'FAIL - % alone, %: %', a, k.kind, coalesce(r ->> 'reason', r -> 'results' #>> '{0,message}'); end if;
    end loop;
    b := setup_board();
    if (select count(*) from jsonb_array_elements(b -> 'stacks')) <> 1 then raise exception 'FAIL - % alone shows % stacks', a, jsonb_array_length(b -> 'stacks'); end if;
    if exists (select 1 from jsonb_array_elements(b -> 'stacks' -> 0 -> 'items') i where i ->> 'need' = 'needs' and (i ->> 'have')::int = 0 and i ->> 'kind' <> 'elevate_assignments') then raise exception 'FAIL - %: a sheet that was loaded counts as missing', a; end if;
    r := open_stack(a);
    if not t_allowed(r) and a <> 'elevate' then raise exception 'FAIL - % would not open: %', a, r ->> 'reason'; end if;
  end loop;
  perform t_ok(true, 'Each of the 17 stacks starts alone, from made-up files, and opens');
end $$;
select pg_temp.visitor('visitor work_orders');
select t_ok(whoami() -> 'org' ->> 'practice' = 'true', 'A practice district says that it is one');
select t_ok(not t_allowed(import_rows('places', '[{"key": "ABC", "name": "A real school"}]', true)) and not t_allowed(setup_import('places', '[{"key": "ABC", "name": "A real school"}]', true)) and not t_allowed(start_load('places', 10)),
  'It takes our made-up rows and nobody''s own: a visitor''s file stays on their device');
select t_ok(not exists (select 1 from records where key = 'ABC'), 'and nothing of it was kept');
select t_ok(t_allowed(use_practice(false)) and t_allowed(use_practice(true)), 'A visitor goes back to the demo and returns');

-- ===== Any file =====
select pg_temp.google('new@district.example');
select match_file(array['Request ID', 'Subject', 'Date Submitted', 'Building', 'Requester SSN', 'Craft'], '{"Requester SSN": "999-99-9999"}') as r \gset
select t_ok(:'r'::jsonb -> 'sheets' -> 0 ->> 'kind' = 'work_orders', 'Another program''s work orders are recognized by their column names');
select t_ok(:'r'::jsonb -> 'refused' -> 0 ->> 'header' = 'Requester SSN', 'A Social Security column is refused by name');
select t_ok(match_file(array['Name', 'Number'], '{"Number": "999-99-9999"}') -> 'refused' -> 0 ->> 'header' = 'Number', 'or by what its values look like');
select t_ok(not t_allowed(match_file(array['Name'], '{"Name": "Maria Lopez"}')), 'The server takes the shape of the values and refuses the values themselves');
select t_ok(t_allowed(save_match('work_orders', array['Ref', 'What'], '{"title": {"from": ["What"]}}')), 'A person fixes a match');
select t_ok(match_file(array['Ref', 'What'], '{}', 'work_orders') -> 'sheets' -> 0 ->> 'how' = 'saved', 'and it is kept for the next file like it');
select setup_import('places', '[{"key": "OAK", "name": "Oak Hill Elementary School", "campus_number": "999999101"}, {"key": "CED", "name": "Cedar Middle"}]', true) as r \gset
select t_ok(t_allowed(:'r'::jsonb), 'Schools load: ' || left(:'r', 300));
select t_ok((select count(*) from org_units where kind = 'campus' and org_id = current_org()) = 2, 'One sheet makes each school a place and a campus on the org chart');
set role k12_app;
select t_ok((select key from records where id = _find_place('999999101')) = 'OAK' and (select key from records where id = _find_place('Oak Hill')) = 'OAK' and (select key from records where id = _find_place('cedar middle school')) = 'CED', 'A school is found by its number or the name another program uses'); 
reset role;

select setup_import('work_orders', '[{"title": "Leak", "opened_on": "12/01/2026", "location": "Oak Hill", "status": "Open", "cost": "$1,250.00", "old_number": "A-1"}]', true, 'old.csv') as r \gset
select t_ok(t_allowed(:'r'::jsonb), 'Dates, money and school names load the way other programs write them: ' || coalesce(:'r'::jsonb #>> '{results,0,message}', :'r'::jsonb ->> 'reason'));
select t_ok((select bool_or(h.active) from account_hats h join people p on p.id = h.person_id and p.level = 6 where h.auth_user_id = auth.uid()), 'It loaded as their Director role, and they are the architect again');
select setup_import('work_orders', '[{"title": "Call about 512-44-9876", "opened_on": "2026-12-01", "location": "OAK", "status": "Open"}]', true) as r \gset
select t_ok(not t_allowed(:'r'::jsonb) and :'r'::jsonb #>> '{results,0,message}' like '%Social Security%', 'A Social Security number in a row stops that row');
select t_ok(not exists (select 1 from import_batches b where to_jsonb(b)::text like '%512-44%'), 'and is not kept in the record of the load');

-- ===== The wrong file, taken back =====
select id as bid from import_batches where org_id = current_org() and kind = 'work_orders' and status = 'Committed' order by created_at desc limit 1 \gset
select t_ok(t_allowed(undo_load(:'bid')) and exists (select 1 from work_orders where org_id = current_org() and old_number = 'A-1'), 'What would go is said first');
select t_ok(t_allowed(undo_load(:'bid', true)), 'Yes');
select t_ok(not exists (select 1 from work_orders where org_id = current_org() and old_number = 'A-1'), 'and then the whole load is taken back');
select t_ok(not t_allowed(undo_load(:'bid', true)), 'once');
select id as pid from import_batches where org_id = current_org() and kind = 'places' and status = 'Committed' order by created_at desc limit 1 \gset
select setup_import('work_orders', '[{"old_number": "A-2", "title": "Leak", "opened_on": "12/01/2026", "location": "Oak Hill", "status": "open"}]', true) as r \gset
select t_ok((undo_load(:'pid', true) ->> 'reason') like 'Something has been built on this load%', 'A load that something was built on stays');
select t_ok(not exists (select 1 from import_kinds where no_undo is null and kind ~ '^(open_|opening|payroll|pay_|bank_state)' and kind not in ('payroll_people', 'pay_groups', 'open_postings')), 'Money and pay are corrected with an entry, never taken back');

-- ===== Work for a stack that is off =====
select switch_hat(person_id) from account_hats where auth_user_id = auth.uid() and not active;
select _publish('facilities.part.issued', '{"work_order": "WO-1", "qty": 2}', null) as ev \gset
select t_ok(not exists (select 1 from event_inbox where event_id = :ev and stack = 'procurement'), 'Purchasing is off: nothing runs there');
select t_ok(jsonb_array_length(hand_over_list('work_orders') -> 'items') = 1 and hand_over_list('work_orders') -> 'items' -> 0 -> 'details' ->> 'qty' = '2', 'and the work waits on Maintenance''s list, in words');
select (hand_over_list('work_orders') -> 'items' -> 0 ->> 'id')::bigint as h \gset
select t_ok(t_allowed(mark_handed(array[:h], 'Sent')), 'It is sent');
select t_ok(t_allowed(answer_hand_over('K12-' || :h, 'PO-77', 'Ordered')), 'and the answer comes back with the other program''s number');
select t_ok(hand_over_list('work_orders', true) -> 'items' -> 0 ->> 'their_reference' = 'PO-77', 'on the same line');
select _publish('facilities.part.issued', '{"work_order": "WO-2", "qty": 1}', null);
select switch_hat(person_id) from account_hats where auth_user_id = auth.uid() and not active;
select name_cfo('Fay Chief', 'cfo@district.example');
select t_ok(t_allowed(add_stacks(array['business_office'])), 'The architect adds the business office later');
select t_ok((take_in_hand_overs('business_office') ->> 'taken') = '1', 'and what still waited goes to it');

-- ===== Off and on again =====
select count(*) as n from work_orders where org_id = current_org() \gset
select t_ok((turn_off_stack('work_orders') ->> 'say') like '%Every record%stays%', 'Turning a stack off says what stays');
select turn_off_stack('work_orders', 'Trying another program', false);
select t_ok(not _app_on('work_orders'), 'It is off');
select add_stacks(array['work_orders']);
select t_ok(_app_on('work_orders') and (select count(*) from work_orders where org_id = current_org()) = :n, 'and on again, with every record it had');
