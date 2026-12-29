-- The Information Technology Stack's screens on the phone (migration 0298), on the demo district. Who gets each one
-- in my_app_areas() follows the website's menu (0281); the new readers return what the website's row security gives
-- the same person; every change the phone makes goes through the website's own function, which works for whoever may
-- and refuses a teacher and a director outside Technology; and the IT Director's approval of a department purchase is
-- on their list and runs with Face ID, through the same signed challenge as every department approval (0273).
-- Run from the repo root, on a database with 0298 applied and core/tests/helpers.sql loaded:
--   psql -X -q -t -A -v ON_ERROR_STOP=1 -d $db -f core/tests/technology_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('te6' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('te6' || key)::uuid, key from demo_personas where person is not null;
create function te6_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('te6' || p_persona)::uuid::text, false) $$;
-- The person's Technology screens, by their website menu name, sorted byte by byte, without the shared ones (0278).
create function te6_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by s ->> 'screen' collate "C"), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
   where s ->> 'stack' = 'technology' and s ->> 'screen' not in ('Settings', 'Import', 'Signatures') $$;
-- What the district holds, read as the test's owner.
create function te6_one(p_sql text) returns text language plpgsql security definer as $$
declare v text;
begin
  execute p_sql into v;
  return v;
end $$;
create function te6_person(p_persona text) returns uuid language sql security definer as $$
  select person from demo_personas where key = p_persona $$;
create function te6_has(p_key text) returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(my_work() -> 'items') i where i ->> 'source' = 'technology.requisitions' and i ->> 'key' = p_key) $$;
grant execute on function te6_as(text), te6_screens(), te6_one(text), te6_person(text), te6_has(text) to authenticated;

create temp table te6_all (screen text, sort int);
insert into te6_all values ('Overview', 10), ('Equipment', 40), ('Check-out', 45), ('Supplies', 50), ('Replacement plan', 60), ('Purchasing', 70), ('Network', 80),
  ('Cybersecurity', 90), ('Team', 100), ('Automations', 110), ('Links', 115),
  ('Loaners', 46), ('Procedures', 105), ('Ticket rules', 106);   -- 0820, 0825, 0827
grant select on te6_all to authenticated;
create temp table te6_v (k text primary key, v text);
grant select, insert, update on te6_v to authenticated;
-- A made-up public key in the phone's shape: 0x04 and 64 bytes.
\set PUB 'BAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8gISIjJCUmJygpKissLS4vMDEyMzQ1Njc4OTo7PD0+P0A='

-- ===================================================================== Registration
select t_ok((select count(*) from app_screens a join te6_all x on x.screen = a.screen and x.sort = a.sort
              where a.stack = 'technology' and a.area = 'Technology' and a.may = '_app_menu_may(text,text)'::regprocedure) = 14,
            'Fourteen Technology screens are registered, each shown as the website''s menu shows it');
select t_ok((select array_agg(screen order by sort) from app_screens where stack = 'technology')
              = array['Overview', 'Equipment', 'Check-out', 'Loaners', 'Supplies', 'Replacement plan', 'Purchasing', 'Network', 'Cybersecurity', 'Team', 'Procedures', 'Ticket rules', 'Automations',
                      'Links', 'Settings', 'Import'],
            'in the website''s menu order, in the same area as Settings (Signatures is in the work list, 0299)');
select t_ok((select bool_and(exists (select 1 from app_menu_screens m where m.stack = 'technology' and m.screen = x.screen)) from te6_all x),
            'and every one is on the website''s menu (0281)');
select t_ok(not exists (select 1 from app_screens where stack = 'technology' and screen in ('Tickets', 'My work')),
            'Tickets and My work stay on the app''s own ticket screens');
select t_ok(not exists (select 1 from pg_proc where pronamespace = 'public'::regnamespace and proname like 'public\_%' and proname like '%technology%'),
            'No new function is a public_ one');
select t_ok(not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
                          and (p.proname like 'technology\_app\_%' or p.proname like '\_te\_app\_%' or p.proname like 'technology\_requisitions\_%')
                          and not coalesce(array_to_string(p.proconfig, ',') like '%search_path=public%', false)),
            'Every new function sets its search path');
select t_ok((select bool_and(p.prosecdef and pg_get_userbyid(p.proowner) = 'k12_app'
                             and has_function_privilege('authenticated', p.oid, 'execute') and not has_function_privilege('anon', p.oid, 'execute'))
               from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname like 'technology\_app\_%')
              and (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and proname like 'technology\_app\_%') = 7,
            'The seven new readers run as the app, which reads only its own district, and only signed-in people may call them');
select t_ok(not has_function_privilege('authenticated', 'technology_requisitions_todo(jsonb)', 'execute')
              and not has_function_privilege('authenticated', '_te_app_sees_ticket(it_tickets)', 'execute')
              and not has_function_privilege('authenticated', '_face_id_step(text,text)', 'execute'),
            'The helpers and the to-do provider are not called directly');
select t_ok((select array_agg(kind || ':' || fn::text order by kind collate "C") from core_providers where key = 'technology.requisitions')
              = array['review:technology_requisitions_review(jsonb)', 'todo:technology_requisitions_todo(jsonb)'],
            'Department purchases join Waiting on you, with a check card');
select t_ok(not exists (select 1 from core_providers where kind = 'answer' and fn::text like 'technology\_app\_%'),
            'Nothing new is offered to Siri');
select t_ok(_face_id_step('technology.requisitions', 'Approve a department purchase:REQ-1') = 'approve_department_requisition'
              and _face_id_step('finance.needs_me', 'Approve a requisition:REQ-1') = 'approve_requisition'
              and _face_id_step('transportation.trips', 'tr-trip:T-1:approve') = 'tr_decide_trip'
              and _face_id_step('technology.tickets', 'IT-1') is null,
            'The department''s approval takes Face ID, and the earlier department approvals still do');
set role authenticated;

-- ===================================================================== Who sees which screens
select te6_as('it_director');
select t_ok(te6_screens() = (select array_agg(screen order by screen collate "C") from te6_all), 'The Director of Technology gets all fourteen screens');
select te6_as('it_chief');
select t_ok(te6_screens() = (select array_agg(screen order by screen collate "C") from te6_all), 'and so does the Chief Technology Officer');
select te6_as('supt_technology');
select t_ok(te6_screens() = (select array_agg(screen order by screen collate "C") from te6_all), 'and the superintendent, who reads everything');
select te6_as('it_network');
select t_ok(te6_screens() = (select array_agg(screen order by screen collate "C") from te6_all where screen not in ('Cybersecurity', 'Links')),
            'The Network Administrator gets Network, and not Cybersecurity, which the demo hasn''t granted them, or Links, which a manager keeps');
select te6_as('it_tech');
select t_ok(te6_screens() = (select array_agg(screen order by screen collate "C") from te6_all where screen not in ('Network', 'Cybersecurity', 'Links')),
            'The field technician gets the stack''s screens without Network, Cybersecurity and Links');
select te6_as('it_helpdesk');
select t_ok(te6_screens() = (select array_agg(screen order by screen collate "C") from te6_all where screen not in ('Network', 'Cybersecurity', 'Links', 'Check-out')),
            'and so does the help desk clerk, without Check-out, which shows students (0378)');
select te6_as('it_purchaser');
select t_ok(te6_screens() = (select array_agg(screen order by screen collate "C") from te6_all where screen not in ('Network', 'Cybersecurity', 'Links')),
            'and the IT purchaser');
select te6_as('it_finance');
select t_ok(te6_screens() = '{}', 'Purchasing in the Business Office gets none: Finance''s step is on their own list');
select te6_as('learning_teacher');
select t_ok(te6_screens() = '{}', 'A teacher gets none of the stack''s screens');
select te6_as('wo_director');
select t_ok(te6_screens() = '{}', 'and neither does the Director of Maintenance');

-- ===================================================================== Reads: the Director of Technology
select te6_as('it_director');
select t_ok((select t_allowed(r) and (r ->> 'open')::int = te6_one($$select count(*) from it_tickets where status not in ('Resolved', 'Closed')$$)::int
                and (r ->> 'resolved')::int = te6_one($$select count(*) from it_tickets where status in ('Resolved', 'Closed')$$)::int
                and (r ->> 'waiting_director')::int = te6_one($$select count(*) from requisitions where department = 'technology' and status = 'Awaiting department approval'$$)::int
                and jsonb_array_length(r -> 'most_urgent') between 1 and 8 and jsonb_array_length(r -> 'purchases') > 0
                and jsonb_array_length(r -> 'ticket_form' -> 'staff') > 0 and (r -> 'ticket_form' ->> 'can_manage_devices')::boolean
              from (select technology_app_overview() r) x),
            'The Overview counts every ticket and the purchase waiting on the Director, as the website does');
select t_ok(t_allowed(equipment_search(null, null, null, null, 'score', 50, 0)) and (equipment_search(null, null, null, null, 'score', 50, 0) ->> 'total')::int > 0,
            'Equipment lists the district''s equipment');
select t_ok((select t_allowed(r) and jsonb_array_length(r -> 'items') = jsonb_array_length(recommend_supply_actions() -> 'items')
                and jsonb_array_length(r -> 'used') between 1 and 30 and (r ->> 'can_adjust')::boolean
              from (select technology_app_supplies() r) x),
            'Supplies carries every supply''s recommendation and what was used lately');
select t_ok((select t_allowed(r) and (r -> 'forecast' ->> 'current_fy') is not null and (r ->> 'can_build')::boolean and (r ->> 'can_adopt')::boolean
              from (select technology_app_replacement() r) x),
            'The replacement plan carries the forecast, and the Director may build and adopt');
select t_ok((select t_allowed(r) and jsonb_array_length(r -> 'requests')
                    = te6_one($$select count(*) from requisitions where department = 'technology'$$)::int
                and (select array_agg(x ->> 'stage' order by x ->> 'id') from jsonb_array_elements(r -> 'requests') x) = array['department', 'finance', 'order']
              from (select technology_app_purchasing() r) x),
            'Purchasing lists the department''s three purchases, each at its step');
select t_ok((select x ->> 'todo' = 'technology.requisitions|Approve a department purchase:REQ-1010' and x -> 'rec' ->> 'verdict' = 'Approve'
               from jsonb_array_elements(technology_app_purchasing() -> 'requests') x where x ->> 'id' = 'REQ-1010'),
            'with the one waiting on the Director opening their own to-do, and its recommendation');
select t_ok((select x -> 'rec' is null or x -> 'rec' = 'null'::jsonb from jsonb_array_elements(technology_app_purchasing() -> 'requests') x where x ->> 'id' = 'REQ-1011'),
            'and no recommendation for Finance''s step, which isn''t theirs');
select t_ok(te6_has('Approve a department purchase:REQ-1010'), 'REQ-1010 is on the Director''s list');
select t_ok((my_work_review('technology.requisitions', 'Approve a department purchase:REQ-1010') -> 'review' -> 'rec' ->> 'recommend') = 'approve'
              and jsonb_array_length(my_work_review('technology.requisitions', 'Approve a department purchase:REQ-1010') -> 'review' -> 'facts') = 6,
            'with its check card: the facts and the stack''s recommendation');
select t_ok((select t_allowed(r) and (r ->> 'can_manage')::boolean and not (r ->> 'self')::boolean
                and jsonb_array_length(r -> 'team') = te6_one($$select count(distinct person_id) from role_assignments where department_id = 'technology'
                                                                  and person_id <> (select person from demo_personas where key = 'it_director')$$)::int
              from (select technology_app_team() r) x),
            'Team lists everyone else in the department, for the Director to manage');
select t_ok(t_allowed(team_locations('technology')), 'and the map of who shares a location');
select t_ok(t_allowed(capability_matrix(te6_person('it_tech'), 'technology')), 'and each person''s access');
select t_ok((select t_allowed(r) and jsonb_array_length(r -> 'rules') = 9 from (select technology_app_automations() r) x), 'Automations lists the nine rules');
select t_ok(t_allowed(net_overview()) and t_allowed(cyber_overview()), 'The Director sees Network and Cybersecurity');

-- ===================================================================== Reads: the rest of the department
select te6_as('it_tech');
select t_ok((select t_allowed(r) and (r ->> 'self')::boolean and jsonb_array_length(r -> 'team') = 0 and r -> 'me' ->> 'id' = te6_person('it_tech')::text
              from (select technology_app_team() r) x),
            'A technician sees only their own access on Team');
select t_ok(t_allowed(capability_matrix(te6_person('it_tech'), 'technology')), 'which they may read');
select t_ok(not t_allowed(capability_matrix(te6_person('it_helpdesk'), 'technology')), 'and not another person''s');
select t_ok(not t_allowed(team_locations('technology')), 'nor the team''s locations');
select t_ok(not t_allowed(net_overview()) and not t_allowed(cyber_overview()), 'and not Network or Cybersecurity');
select t_ok((select bool_and(x -> 'rec' is null or x -> 'rec' = 'null'::jsonb) and bool_and(x -> 'todo' is null or x -> 'todo' = 'null'::jsonb)
               from jsonb_array_elements(technology_app_purchasing() -> 'requests') x),
            'Purchasing shows them where each request stands, with no decision of theirs');
select t_ok(not te6_has('Approve a department purchase:REQ-1010'), 'and REQ-1010 is not on their list');
select te6_as('it_network');
select t_ok(t_allowed(net_overview()) and (net_overview() ->> 'can_manage')::boolean, 'The Network Administrator sees and manages the network');
select t_ok(not t_allowed(cyber_overview()), 'but not Cybersecurity');
select te6_as('it_finance');
select t_ok(not t_allowed(technology_app_purchasing()), 'Purchasing in the Business Office doesn''t open the department''s screen');
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') i where i ->> 'source' = 'finance.needs_me' and i ->> 'key' = 'Approve a requisition:REQ-1011'),
            'Finance''s approval of REQ-1011 is on their own list, with Face ID (0273)');

-- ===================================================================== Reads refused: a teacher and the Director of Maintenance
select te6_as('learning_teacher');
select t_ok(not t_allowed(technology_app_overview()) and not t_allowed(technology_app_supplies()) and not t_allowed(technology_app_replacement())
              and not t_allowed(technology_app_plan_lines('RP-1')) and not t_allowed(technology_app_purchasing()) and not t_allowed(technology_app_team())
              and not t_allowed(technology_app_automations()),
            'A teacher is refused every new reader');
select t_ok(not t_allowed(equipment_search(null, null, null, null, 'score', 50, 0)) and not t_allowed(recommend_supply_actions())
              and not t_allowed(replacement_forecast(5)) and not t_allowed(net_overview()) and not t_allowed(net_search(null, null, null, null, 50, 0))
              and not t_allowed(net_ups_list(null, null, null)) and not t_allowed(net_discovery_state()) and not t_allowed(cyber_overview())
              and not t_allowed(team_locations('technology')) and not t_allowed(capability_matrix(te6_person('it_tech'), 'technology')),
            'and every website reader the phone calls');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') i where i ->> 'source' = 'technology.requisitions'),
            'and has no department purchase on their list');
select te6_as('wo_director');
select t_ok(not t_allowed(technology_app_overview()) and not t_allowed(technology_app_supplies()) and not t_allowed(technology_app_replacement())
              and not t_allowed(technology_app_purchasing()) and not t_allowed(technology_app_team()) and not t_allowed(technology_app_automations()),
            'The Director of Maintenance is refused every new reader');
select t_ok(not t_allowed(equipment_search(null, null, null, null, 'score', 50, 0)) and not t_allowed(recommend_supply_actions())
              and not t_allowed(replacement_forecast(5)) and not t_allowed(net_overview()) and not t_allowed(cyber_overview())
              and not t_allowed(team_locations('technology')) and not t_allowed(capability_matrix(te6_person('it_tech'), 'technology')),
            'and every website reader the phone calls');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') i where i ->> 'source' = 'technology.requisitions'),
            'and has no Technology purchase on their list');

-- ===================================================================== Tickets
select te6_as('learning_teacher');
select t_ok(t_allowed(create_it_ticket('Projector in Room 12 flickers (demo)', null, 'Classroom AV', 'Medium', 'RBE', '12', null, null, 'iPhone app', null)),
            'Anyone may open a ticket for themselves, a teacher too, as on the website');
select t_ok(not t_allowed(create_it_ticket('For someone else (demo)', null, 'Device', 'Low', 'RBE', null, null, 'Another teacher', 'iPhone app', null))
              and not t_allowed(create_it_ticket('Assigned (demo)', null, 'Device', 'Low', 'RBE', null, null, null, 'iPhone app', te6_person('it_tech'))),
            'but not for someone else, and not assigned to a technician');
select te6_as('it_helpdesk');
select t_ok(t_allowed(create_it_ticket('Lab printer jammed (demo)', null, 'Printing', 'High', 'RBE', 'Lab', null, 'Front office', 'iPhone app', te6_person('it_tech'))),
            'The help desk opens one for someone else and dispatches it');
select t_ok(te6_one($$select count(*) from it_tickets where title = 'Lab printer jammed (demo)' and status = 'Assigned' and channel = 'iPhone app'
                      and assigned_to = (select person from demo_personas where key = 'it_tech')$$) = '1',
            'and it lands as the website''s would: assigned, with its channel');

-- ===================================================================== Equipment
select te6_as('it_director');
select t_ok(t_allowed(save_device('CB-DEMO-900', 'Chromebook (demo)', 'Chromebook', 'RBE', 'Demo 11', 'SN900', 'Cart 3', '2026-08-01', '2029-08-01', 250, 280, 5, 'In service')),
            'The Director adds a device');
select t_ok(te6_one($$select data ->> 'assigned' from records where kind = 'device' and key = 'CB-DEMO-900'$$) = 'Cart 3'
              and (equipment_search('CB-DEMO-900', null, null, null, 'score', 50, 0) ->> 'total')::int = 1,
            'and it is in Equipment');
select te6_as('learning_teacher');
select t_ok(not t_allowed(save_device('CB-DEMO-901', 'Chromebook', 'Chromebook', 'RBE', null, null, null, '2026-08-01', null, null, null, 4, 'In service')),
            'A teacher can''t add a device');
select te6_as('wo_director');
select t_ok(not t_allowed(save_device('CB-DEMO-902', 'Chromebook', 'Chromebook', 'RBE', null, null, null, '2026-08-01', null, null, null, 4, 'In service')),
            'and neither can the Director of Maintenance');

-- ===================================================================== Supplies
select te6_as('it_director');
insert into te6_v select 'item', x ->> 'key' from jsonb_array_elements(recommend_supply_actions() -> 'items') x
 where x ->> 'open_req' is null order by x ->> 'key' limit 1;
select t_ok(t_allowed(adjust_it_stock((select v from te6_v where k = 'item'), 40, 15, 30)), 'The Director adjusts a supply after a count');
select t_ok(te6_one(format($$select i.on_hand::int || '/' || i.reorder_point::int || '/' || i.reorder_qty::int from inventory i join records r on r.id = i.item
                             where r.kind = 'item' and r.key = %L order by i.on_hand limit 1$$, (select v from te6_v where k = 'item'))) = '40/15/30',
            'and the stock reads as entered');
select te6_as('it_tech');
select t_ok(t_allowed(request_restock((select v from te6_v where k = 'item'), 10)), 'A technician requests a restock');
insert into te6_v select 'req', te6_one(format($$select q.id from requisitions q join requisition_lines l on l.requisition = q.id join records r on r.id = l.item
                                                  where r.key = %L and q.status = 'Awaiting department approval'$$, (select v from te6_v where k = 'item')));
select t_ok((select v from te6_v where k = 'req') is not null, 'and it waits for the IT Director');
select t_ok(not te6_has('Approve a department purchase:' || (select v from te6_v where k = 'req')), 'not on the list of whoever asked for it');
select te6_as('learning_teacher');
select t_ok(not t_allowed(adjust_it_stock((select v from te6_v where k = 'item'), 1, 1, 1)) and not t_allowed(request_restock((select v from te6_v where k = 'item'), 1)),
            'A teacher can''t adjust stock or request a restock');
select te6_as('wo_director');
select t_ok(not t_allowed(adjust_it_stock((select v from te6_v where k = 'item'), 1, 1, 1)) and not t_allowed(request_restock((select v from te6_v where k = 'item'), 1)),
            'and neither can the Director of Maintenance');

-- ===================================================================== Purchasing: the Director's decisions on the phone
select te6_as('it_director');
select t_ok(te6_has('Approve a department purchase:' || (select v from te6_v where k = 'req')), 'The new request is on the Director''s list');
select t_ok(t_allowed(return_department_requisition((select v from te6_v where k = 'req'), 'We have enough for this term (demo).')),
            'The Director returns it with a reason, without Face ID');
select t_ok(te6_one(format($$select status from requisitions where id = %L$$, (select v from te6_v where k = 'req'))) = 'Returned'
              and not te6_has('Approve a department purchase:' || (select v from te6_v where k = 'req')),
            'and it is returned and off their list, as on the website');
select t_ok((select x ->> 'stage' from jsonb_array_elements(technology_app_purchasing() -> 'requests') x where x ->> 'id' = (select v from te6_v where k = 'req')) = 'returned',
            'Purchasing shows it returned');

-- Approving takes Face ID: the phone's key signs a challenge, the district checks it, then the stack's own function runs.
select (register_release_key(:'PUB', 'Director iPhone') ->> 'id') as phone \gset
reset role;
update release_keys set usable_from = now() - interval '1 minute' where id = :'phone';
set role authenticated;
select t_ok(approval_challenge('technology.requisitions', 'Approve a department purchase:REQ-1010', null, :'phone'::uuid) ->> 'payload'
              like 'k12stack-approve-v1|%|technology.requisitions|Approve a department purchase:REQ-1010|%',
            'The challenge names the district, the step and the requisition');
select approval_challenge('technology.requisitions', 'Approve a department purchase:REQ-1010', null, :'phone'::uuid) as ch \gset
select t_ok(not (release_payment_run_verified((:'ch'::jsonb ->> 'challenge')::uuid) ->> 'allowed')::boolean
              and te6_one($$select status from requisitions where id = 'REQ-1010'$$) = 'Awaiting department approval',
            'Nothing is approved until the district has checked the signature');
reset role;
select t_ok(_release_mark_verified((:'ch'::jsonb ->> 'challenge')::uuid), 'The service marks the signature checked');
set role authenticated;
select t_ok((release_payment_run_verified((:'ch'::jsonb ->> 'challenge')::uuid) ->> 'face_id')::boolean, 'Then the approval runs, as the Director');
select t_ok(te6_one($$select status from requisitions where id = 'REQ-1010'$$) <> 'Awaiting department approval'
              and te6_one($$select dept_approved_by::text from requisitions where id = 'REQ-1010'$$) = te6_person('it_director')::text,
            'REQ-1010 is approved for the department, by the Director, as on the website');
select t_ok(not te6_has('Approve a department purchase:REQ-1010'), 'and it leaves their list');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'approval.face_id' and detail like '%technology.requisitions%REQ-1010%'),
            'The Face ID approval is in the audit log');
set role authenticated;
select te6_as('learning_teacher');
select t_ok(not (approval_challenge('technology.requisitions', 'Approve a department purchase:REQ-1011', null, :'phone'::uuid) ->> 'allowed')::boolean,
            'No one approves with another person''s phone');
select t_ok(not t_allowed(approve_department_requisition('REQ-1010')) and not t_allowed(return_department_requisition('REQ-1010', 'No')),
            'A teacher can''t approve or return a department purchase');
select te6_as('wo_director');
select t_ok(not t_allowed(approve_department_requisition('REQ-1010')) and not t_allowed(return_department_requisition('REQ-1010', 'No')),
            'and neither can the Director of Maintenance');

-- Receiving: the order is placed on the website by the IT purchaser, then received on the phone.
select te6_as('it_purchaser');
select t_ok(t_allowed(place_purchase_order('PO-2305', 'LS-DEMO-55', null)), 'The IT purchaser places PO-2305 (on the website)');
select te6_as('it_tech');
select t_ok((select x ->> 'stage' from jsonb_array_elements(technology_app_purchasing() -> 'requests') x where x ->> 'po' = 'PO-2305') = 'ordered',
            'The phone shows it on order');
select te6_as('learning_teacher');
select t_ok(not t_allowed(receive_po('PO-2305', null)), 'A teacher can''t receive it');
select te6_as('wo_director');
select t_ok(not t_allowed(receive_po('PO-2305', null)), 'and neither can the Director of Maintenance');
select te6_as('it_tech');
select t_ok(t_allowed(receive_po('PO-2305', 'Arrived complete (demo)')), 'A technician receives it on the phone');
select t_ok(te6_one($$select status from purchase_orders where id = 'PO-2305'$$) = 'Received'
              and te6_one($$select received_by::text from purchase_orders where id = 'PO-2305'$$) = te6_person('it_tech')::text,
            'and the order is received, as on the website');

-- ===================================================================== Replacement plan
select te6_as('it_director');
insert into te6_v values ('plan', technology_app_replacement() ->> 'plans');
select t_ok((create_replacement_plan('FY2027 refresh (demo)', 600000, 3, 'Risk first') ->> 'plan') is not null, 'The Director builds a plan');
update te6_v set v = (select x ->> 'id' from jsonb_array_elements(technology_app_replacement() -> 'plans') x where x ->> 'name' = 'FY2027 refresh (demo)') where k = 'plan';
select t_ok((select v from te6_v where k = 'plan') is not null and te6_one(format($$select status from it_replacement_plans where id = %L$$, (select v from te6_v where k = 'plan'))) = 'Draft',
            'and it is a draft on the screen');
select t_ok((select t_allowed(r) and jsonb_array_length(r -> 'lines') = te6_one(format($$select count(*) from it_replacement_plan_lines where plan = %L$$, (select v from te6_v where k = 'plan')))::int
              from (select technology_app_plan_lines((select v from te6_v where k = 'plan')) r) x),
            'with every line of the plan');
select t_ok(not t_allowed(adopt_replacement_plan((select v from te6_v where k = 'plan'), null)),
            'Adopting an underfunded plan without a reason is refused');
select t_ok(t_allowed(adopt_replacement_plan((select v from te6_v where k = 'plan'), 'The board set this budget (demo).')), 'and with a reason it is adopted');
select t_ok(te6_one(format($$select status from it_replacement_plans where id = %L$$, (select v from te6_v where k = 'plan'))) = 'Adopted', 'and reads Adopted');
select te6_as('learning_teacher');
select t_ok(not t_allowed(create_replacement_plan('Teacher plan', 1, 3, 'Risk first')) and not t_allowed(archive_replacement_plan((select v from te6_v where k = 'plan')))
              and not t_allowed(adopt_replacement_plan((select v from te6_v where k = 'plan'), 'x')),
            'A teacher can''t build, adopt or archive a plan');
select te6_as('wo_director');
select t_ok(not t_allowed(create_replacement_plan('Maintenance plan', 1, 3, 'Risk first')) and not t_allowed(archive_replacement_plan((select v from te6_v where k = 'plan'))),
            'and neither can the Director of Maintenance');
select te6_as('it_director');
select t_ok(t_allowed(archive_replacement_plan((select v from te6_v where k = 'plan'))), 'The Director archives it');
select t_ok(not exists (select 1 from jsonb_array_elements(technology_app_replacement() -> 'plans') x where x ->> 'id' = (select v from te6_v where k = 'plan')),
            'and it leaves the screen');

-- ===================================================================== Network
select te6_as('it_network');
insert into te6_v select 'event', x ->> 'id' from jsonb_array_elements(net_overview() -> 'incidents') x order by x ->> 'started_at' limit 1;
insert into te6_v select 'node', x ->> 'node' from jsonb_array_elements(net_overview() -> 'incidents') x where x ->> 'id' = (select v from te6_v where k = 'event');
select t_ok(t_allowed(net_node((select v from te6_v where k = 'node')::uuid)), 'The Network Administrator opens the alert''s device');
select te6_as('learning_teacher');
select t_ok(not t_allowed(net_ack((select v from te6_v where k = 'event')::uuid)) and not t_allowed(net_open_ticket((select v from te6_v where k = 'event')::uuid))
              and not t_allowed(net_set_maintenance((select v from te6_v where k = 'node')::uuid, true))
              and not t_allowed(net_node((select v from te6_v where k = 'node')::uuid)),
            'A teacher can''t open, acknowledge, ticket or pause a device');
select te6_as('wo_director');
select t_ok(not t_allowed(net_ack((select v from te6_v where k = 'event')::uuid)) and not t_allowed(net_set_maintenance((select v from te6_v where k = 'node')::uuid, true)),
            'and neither can the Director of Maintenance');
select te6_as('it_network');
select t_ok(t_allowed(net_ack((select v from te6_v where k = 'event')::uuid)), 'The Network Administrator acknowledges the alert');
select t_ok((select (x ->> 'acknowledged')::boolean from jsonb_array_elements(net_overview() -> 'incidents') x where x ->> 'id' = (select v from te6_v where k = 'event')),
            'and the alert reads acknowledged');
select t_ok(t_allowed(net_open_ticket((select v from te6_v where k = 'event')::uuid)), 'opens a ticket for it');
select t_ok((select x ->> 'ticket' from jsonb_array_elements(net_overview() -> 'incidents') x where x ->> 'id' = (select v from te6_v where k = 'event')) like 'IT-%',
            'and the alert carries the help desk ticket');
select t_ok(t_allowed(net_set_maintenance((select v from te6_v where k = 'node')::uuid, true)), 'puts the device in maintenance');
select t_ok(net_node((select v from te6_v where k = 'node')::uuid) -> 'node' ->> 'status' = 'Maintenance', 'and the device reads in maintenance');
select t_ok(t_allowed(net_set_maintenance((select v from te6_v where k = 'node')::uuid, false)), 'and takes it out again');
select t_ok(net_node((select v from te6_v where k = 'node')::uuid) -> 'node' ->> 'status' <> 'Maintenance', 'which puts it back in monitoring');
select t_ok(t_allowed(net_save_discovery_config(array['10.20.0.0/16'], array['10.20.99.0/24'], 'v3', 'Weekly'))
              and net_discovery_state() -> 'config' -> 'ranges' = '["10.20.0.0/16"]'::jsonb and net_discovery_state() -> 'config' ->> 'schedule' = 'Weekly',
            'saves what discovery scans');
select t_ok((net_demo_discover() ->> 'new')::int > 0, 'runs a sample discovery in the demo');
insert into te6_v values ('run', net_discovery_state() -> 'last_run' ->> 'id');
insert into te6_v select 'found', x ->> 'id' from jsonb_array_elements(net_discovered_list((select v from te6_v where k = 'run')::uuid, 'Changed', 'Pending', 300, 0) -> 'rows') x limit 1;
select t_ok((net_apply_discovered(array[(select v from te6_v where k = 'found')::uuid], 'ignore') ->> 'ignored')::int = 1, 'and ignores a finding it picked');
select t_ok(not exists (select 1 from jsonb_array_elements(net_discovered_list((select v from te6_v where k = 'run')::uuid, null, 'Pending', 300, 0) -> 'rows') x
                         where x ->> 'id' = (select v from te6_v where k = 'found')),
            'which leaves the review');
select te6_as('learning_teacher');
select t_ok(not t_allowed(net_save_discovery_config(array['10.0.0.0/8'], array[]::text[], 'v3', 'Daily')) and not t_allowed(net_demo_discover())
              and not t_allowed(net_apply_discovered(array[(select v from te6_v where k = 'found')::uuid], 'apply'))
              and not t_allowed(net_revoke_collector(gen_random_uuid())),
            'A teacher can''t change discovery');
select te6_as('wo_director');
select t_ok(not t_allowed(net_save_discovery_config(array['10.0.0.0/8'], array[]::text[], 'v3', 'Daily')) and not t_allowed(net_demo_discover()),
            'and neither can the Director of Maintenance');

-- ===================================================================== Cybersecurity
select te6_as('it_director');
insert into te6_v select 'policy', x ->> 'id' from jsonb_array_elements(cyber_overview() -> 'live' -> 'results') x where x ->> 'check' = 'policy';
insert into te6_v select 'best', x ->> 'id' from jsonb_array_elements(cyber_overview() -> 'live' -> 'results') x
 where not (x ->> 'required')::boolean and (x ->> 'applies')::boolean order by x ->> 'id' limit 1;
insert into te6_v select 'incident', x ->> 'id' from jsonb_array_elements(cyber_overview() -> 'incidents') x where x ->> 'closed_at' is null order by x ->> 'ref' limit 1;
insert into te6_v select 'finding', x ->> 'id' from jsonb_array_elements(cyber_overview() -> 'prohibited') x where x ->> 'cleared_on' is null limit 1;
insert into te6_v select 'app', x ->> 'id' from jsonb_array_elements(cyber_overview() -> 'apps') x order by x ->> 'name' limit 1;
select t_ok(t_allowed(cyber_record_evidence((select v from te6_v where k = 'policy')::uuid, 'Board policy CQB (demo)', current_date, null, null, null)),
            'The Director records evidence for a requirement');
select t_ok((select jsonb_array_length(x -> 'evidence') >= 1 from jsonb_array_elements(cyber_overview() -> 'live' -> 'results') x where x ->> 'id' = (select v from te6_v where k = 'policy')),
            'and the checklist shows it');
select t_ok(t_allowed(cyber_set_applies((select v from te6_v where k = 'best')::uuid, false, 'We have no such systems (demo).'))
              and (select x ->> 'status' from jsonb_array_elements(cyber_overview() -> 'live' -> 'results') x where x ->> 'id' = (select v from te6_v where k = 'best')) = 'N/A',
            'marks a best practice as not applying, with its reason');
select t_ok(t_allowed(cyber_set_applies((select v from te6_v where k = 'best')::uuid, true, null)), 'and back again');
select t_ok((cyber_log_incident('Phishing reported by staff (demo)', 'Phishing or account takeover', now() - interval '2 hours', false, 0, null) ->> 'ref') is not null,
            'logs an incident, which starts its clocks');
select t_ok(t_allowed(cyber_incident_step((select v from te6_v where k = 'incident')::uuid, 'final', now()))
              and (select x ->> 'txcc_final_at' from jsonb_array_elements(cyber_overview() -> 'incidents') x where x ->> 'id' = (select v from te6_v where k = 'incident')) is not null,
            'records an incident''s final report');
select t_ok(t_allowed(cyber_record_training('Trustee', 'Trustee, Place 9: Demo (synthetic)', 'Cybersecurity', current_date, 'Texas Cybersecurity Awareness Training (state certified)', null)),
            'records a trustee''s training');
select t_ok(t_allowed(cyber_update_staff_training(6840, 6500, 'the district training system'))
              and (cyber_overview() -> 'staff_training' ->> 'completed')::int = 6500, 'updates the staff numbers');
select t_ok(t_allowed(cyber_save_settings(te6_person('it_director'), '2024-08-01', 95, 12, true)), 'saves the coordinator and targets');
select t_ok(t_allowed(cyber_save_app(null, 'Reading Buddy (demo)', 'Demo Learning Co', 'Students', true, current_date, current_date + 365, true, false, 'Pending review'))
              and exists (select 1 from jsonb_array_elements(cyber_overview() -> 'apps') x where x ->> 'name' = 'Reading Buddy (demo)'),
            'adds an app with its privacy agreement');
select t_ok(t_allowed(cyber_save_metric('mfa_pct', 97.5, null, current_date, 'email admin console'))
              and (cyber_overview() -> 'metrics' -> 'mfa_pct' ->> 'value')::numeric = 97.5, 'updates a safeguard');
select t_ok(t_allowed(cyber_clear_prohibited((select v from te6_v where k = 'finding')::uuid, 'Removed by device management (demo)'))
              and (select x ->> 'cleared_on' from jsonb_array_elements(cyber_overview() -> 'prohibited') x where x ->> 'id' = (select v from te6_v where k = 'finding')) is not null,
            'marks a covered application removed');
select t_ok(t_allowed(cyber_run_audit()) and jsonb_array_length(cyber_overview() -> 'history') >= 1, 'runs an audit, which is saved');
select t_ok(t_allowed(cyber_audit_run(((cyber_overview() -> 'history' -> -1) ->> 'id')::uuid)), 'and opens the saved audit');
select t_ok(jsonb_array_length(cyber_people_options()) > 0, 'The coordinator can be picked from the district''s people');
select te6_as('learning_teacher');
select t_ok(not t_allowed(cyber_run_audit()) and not t_allowed(cyber_set_applies((select v from te6_v where k = 'best')::uuid, false, 'x'))
              and not t_allowed(cyber_record_evidence((select v from te6_v where k = 'policy')::uuid, 'x', current_date, null, null, null))
              and not t_allowed(cyber_log_incident('x', 'Other', now(), false, 0, null))
              and not t_allowed(cyber_incident_step((select v from te6_v where k = 'incident')::uuid, 'closed', now()))
              and not t_allowed(cyber_record_training('Trustee', 'x', 'AI', current_date, null, null))
              and not t_allowed(cyber_update_staff_training(1, 1, null))
              and not t_allowed(cyber_save_settings(te6_person('learning_teacher'), null, 50, 12, false))
              and not t_allowed(cyber_save_app((select v from te6_v where k = 'app')::uuid, 'x', null, 'Staff', false, null, null, false, false, 'Approved'))
              and not t_allowed(cyber_save_metric('mfa_pct', 1, null, current_date, null))
              and not t_allowed(cyber_clear_prohibited((select v from te6_v where k = 'finding')::uuid, null))
              and not t_allowed(cyber_audit_run(gen_random_uuid())),
            'A teacher can''t change or read any cybersecurity record');
select te6_as('wo_director');
select t_ok(not t_allowed(cyber_run_audit()) and not t_allowed(cyber_log_incident('x', 'Other', now(), false, 0, null))
              and not t_allowed(cyber_save_metric('mfa_pct', 1, null, current_date, null))
              and not t_allowed(cyber_save_app(null, 'x', null, 'Staff', false, null, null, false, false, 'Approved')),
            'and neither can the Director of Maintenance');
select te6_as('it_network');
select t_ok(not t_allowed(cyber_run_audit()) and not t_allowed(cyber_save_metric('mfa_pct', 1, null, current_date, null)),
            'nor the Network Administrator, who hasn''t been granted it in the demo');

-- ===================================================================== Team
select te6_as('it_director');
insert into te6_v select 'candidate', x ->> 'id' from jsonb_array_elements(technology_app_team() -> 'candidates') x order by x ->> 'name' limit 1;
select t_ok(t_allowed(set_person_capability(te6_person('it_helpdesk'), 'technology.supply.use', 'grant', null)),
            'The Director allows a single permission for one person');
select t_ok(exists (select 1 from jsonb_array_elements(capability_matrix(te6_person('it_helpdesk'), 'technology') -> 'capabilities') c
                     where c ->> 'key' = 'technology.supply.use' and (c ->> 'effective')::boolean),
            'and the person''s access shows it');
select t_ok(t_allowed(set_person_capability(te6_person('it_helpdesk'), 'technology.supply.use', null, null)), 'and puts it back to the job title''s default');
select t_ok(t_allowed(staff_department((select v from te6_v where k = 'candidate')::uuid, 'technology', 'Specialist', te6_person('it_director'), null))
              and exists (select 1 from jsonb_array_elements(technology_app_team() -> 'team') x where x ->> 'id' = (select v from te6_v where k = 'candidate')),
            'and adds someone to the team, who is then on Team');
select te6_as('learning_teacher');
select t_ok(not t_allowed(set_person_capability(te6_person('it_helpdesk'), 'technology.supply.use', 'grant', null))
              and not t_allowed(staff_department(te6_person('learning_teacher'), 'technology', 'Specialist', null, null)),
            'A teacher can''t change anyone''s access or the team');
select te6_as('wo_director');
select t_ok(not t_allowed(set_person_capability(te6_person('it_helpdesk'), 'technology.supply.use', 'grant', null))
              and not t_allowed(staff_department(te6_person('wo_director'), 'technology', 'Specialist', null, null)),
            'and neither can the Director of Maintenance');

-- ===================================================================== Not signed in
select set_config('request.jwt.claim.sub', '', false);
select t_ok(not t_allowed(technology_app_overview()) and not t_allowed(technology_app_supplies()) and not t_allowed(technology_app_replacement())
              and not t_allowed(technology_app_plan_lines('RP-1')) and not t_allowed(technology_app_purchasing()) and not t_allowed(technology_app_team())
              and not t_allowed(technology_app_automations()),
            'Nobody signed in reads anything through the phone''s readers');
reset role;
