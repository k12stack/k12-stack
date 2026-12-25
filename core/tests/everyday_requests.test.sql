-- Who has this now (0740): one list of everything a person asked for, in one shape, and nobody else's.
-- Run: core/tests/run.sh core/tests/everyday_requests.test.sql
\set MIKE '00000000-0000-0000-0000-000000000006'
\set CARL '00000000-0000-0000-0000-000000000007'
\set TESS '00000000-0000-0000-0000-000000000013'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into org_stacks (org_id, stack_id) select 'a0000000-0000-0000-0000-000000000001', s from unnest(array['facilities', 'people', 'technology', 'rentals', 'transportation', 'procurement', 'employee']) s on conflict do nothing;
create function t_mine(k text) returns jsonb language sql as $$ select x from jsonb_array_elements(my_request_tracker() -> 'items') x where x ->> 'key' = k $$;

-- ===== The shape every stack answers in =====
select t_ok((select count(*) from core_providers where kind = 'request') = 7, 'Seven answers: time off, repairs, tech help, rooms, trips, and purchases from both stacks that buy');
create function t_bad_request(p_args jsonb) returns table (key text, title text) language sql security definer as $$ select 'a', 'b' $$;
do $$ begin
  perform _register_provider('request', 'core.bad', 'core', 't_bad_request(jsonb)', 'Bad');
  perform t_ok(false, 'A request provider with the wrong columns cannot be registered');
exception when others then perform t_ok(sqlerrm like 'Provider core.bad%must be%', 'A request provider with the wrong columns cannot be registered'); end $$;
select t_ok(not exists (select 1 from core_providers c where c.kind = 'request' and has_function_privilege('authenticated', c.fn, 'execute')), 'No browser can call a stack''s own list; only the one that keeps to the signed-in person');
select t_ok(not has_function_privilege('anon', 'my_request_tracker()', 'execute') and has_function_privilege('authenticated', 'my_request_tracker()', 'execute'), 'Signed-in people only');

-- ===== Repairs =====
insert into work_orders (id, title, priority, status, kind, requester, room) values ('WO-Q1', 'Lights out', 'Medium', 'Open', 'Corrective', :'CARL', 'Room 12');
insert into work_orders (id, title, priority, status, kind, requester, assigned_to) values ('WO-Q2', 'Door sticks', 'Low', 'In progress', 'Corrective', :'CARL', :'MIKE');
insert into work_orders (id, title, priority, status, kind, requester, assigned_to, waiting_on) values ('WO-Q3', 'Fan rattles', 'Low', 'On hold', 'Corrective', :'CARL', :'MIKE', 'A part');
insert into work_orders (id, title, priority, status, kind, requester, completed_at, created_at) values ('WO-Q4', 'Fixed last week', 'Low', 'Completed', 'Corrective', :'CARL', now() - interval '6 days', now() - interval '9 days'),
                                                                                                       ('WO-Q5', 'Fixed long ago', 'Low', 'Completed', 'Corrective', :'CARL', now() - interval '30 days', now() - interval '40 days');
insert into work_orders (id, title, priority, status, kind, requester) values ('WO-Q6', 'Somebody else''s', 'Low', 'Open', 'Corrective', :'TESS');
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_allowed(my_request_tracker()), 'A clerk can read what they asked for');
select t_ok(t_mine('WO-Q1') ->> 'state' = 'open' and (t_mine('WO-Q1') ->> 'at')::int = 1 and t_mine('WO-Q1') ->> 'stage' = 'Waiting to be given to someone' and t_mine('WO-Q1') ->> 'who' is not null
  and t_mine('WO-Q1') ->> 'detail' = 'Room 12' and t_mine('WO-Q1') ->> 'submitted' is not null, 'An unassigned repair is with the maintenance office, and says where and since when');
select t_ok((t_mine('WO-Q2') ->> 'at')::int = 2 and t_mine('WO-Q2') ->> 'stage' = 'Being worked on' and t_mine('WO-Q2') ->> 'who' = (select full_name from people where id = :'MIKE'), 'One in progress names who has it');
select t_ok(t_mine('WO-Q3') ->> 'stage' = 'Waiting on a part' and t_mine('WO-Q3') ->> 'state' = 'open', 'One on hold is still open, and says what it waits on');
select t_ok(t_mine('WO-Q4') ->> 'state' = 'done' and (t_mine('WO-Q4') ->> 'at')::int = 4 and t_mine('WO-Q4') ->> 'who' is null and t_mine('WO-Q5') is null, 'Finished ones stay two weeks, then go');
select t_ok(t_mine('WO-Q6') is null, 'Nobody else''s request is ever in the list');
select t_ok((my_request_tracker() -> 'items' -> -1) ->> 'state' in ('done', 'closed', 'stopped') and (my_request_tracker() ->> 'open')::int = 3, 'Open ones first, and counted');
reset role;

-- ===== Tech help: a question for the person who asked is their turn =====
insert into it_tickets (id, title, status, requester_person) values ('IT-Q1', 'Projector', 'New', :'CARL');
insert into it_tickets (id, title, status, requester_person, assigned_to) values ('IT-Q2', 'Sound', 'Waiting on requester', :'CARL', :'MIKE');
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_mine('IT-Q1') ->> 'stage' = 'Waiting to be given to someone', 'A new ticket waits on Technology');
select t_ok(t_mine('IT-Q2') ->> 'state' = 'you' and t_mine('IT-Q2') ->> 'who' = 'You' and (my_request_tracker() -> 'items' -> 0) ->> 'key' = 'IT-Q2', 'One with a question back is your turn, and comes first');
reset role;

-- ===== Time off, with the supervisor's name and the sub =====
select _hr_ensure_leave_types();
insert into positions (id, code, title, status) values ('0b000000-0000-0000-0000-000000000001', 'MGR-1', 'Maintenance Manager', 'Filled');
insert into positions (id, code, title, status, reports_to) values ('0b000000-0000-0000-0000-000000000002', 'CLK-1', 'Maintenance Clerk', 'Filled', '0b000000-0000-0000-0000-000000000001');
insert into position_assignments (position, person, starts) values ('0b000000-0000-0000-0000-000000000001', :'MIKE', current_date - 400), ('0b000000-0000-0000-0000-000000000002', :'CARL', current_date - 400);
insert into absences (id, person, leave_type, starts, ends, workdays, calendar_days, needs_sub)
  values ('0c000000-0000-0000-0000-0000000000a1', :'CARL', (select id from leave_types where balance order by sort limit 1), current_date + 7, current_date + 8, 2, 2, true);
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_mine('0c000000-0000-0000-0000-0000000000a1') ->> 'who' = (select full_name from people where id = :'MIKE') and t_mine('0c000000-0000-0000-0000-0000000000a1') -> 'steps' = '["Sent", "Supervisor", "Sub", "Set"]',
  'A day off waits on the supervisor by name, and a day that needs a sub shows that step');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_mine('0c000000-0000-0000-0000-0000000000a1') is null, 'The supervisor decides it in their own to-dos; it is not in their requests');
reset role;
update absences set status = 'Approved', decided_at = now(), decided_by = :'MIKE' where id = '0c000000-0000-0000-0000-0000000000a1';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_mine('0c000000-0000-0000-0000-0000000000a1') ->> 'stage' = 'Approved. Looking for a sub' and (t_mine('0c000000-0000-0000-0000-0000000000a1') ->> 'at')::int = 2, 'Approved is not the end while no sub has it');
reset role;
insert into sub_jobs (absence, absent_person, title, starts, ends, status, assigned_sub, assigned_at) values ('0c000000-0000-0000-0000-0000000000a1', :'CARL', 'Clerk', current_date + 7, current_date + 8, 'Filled', :'TESS', now());
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_mine('0c000000-0000-0000-0000-0000000000a1') ->> 'state' = 'done' and t_mine('0c000000-0000-0000-0000-0000000000a1') ->> 'stage' like 'Approved. % is covering for you', 'With a sub, it is done and says who');
reset role;

-- ===== A stack that is off, and one that breaks =====
delete from org_stacks where org_id = 'a0000000-0000-0000-0000-000000000001' and stack_id = 'technology';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_mine('IT-Q1') is null and t_mine('WO-Q1') is not null, 'A stack that is off adds nothing');
reset role;
create or replace function rentals_requests(p_args jsonb) returns table (key text, kind text, title text, detail text, steps jsonb, at integer, who text, stage text, state text, submitted timestamptz, updated timestamptz, link text)
  language plpgsql stable security definer set search_path = public as $$ begin raise exception 'broken on purpose'; end $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(my_request_tracker() -> 'unavailable' = '[{"label": "Rooms", "source": "rentals.rooms"}]' and t_mine('WO-Q1') is not null, 'A part that fails is named, and the rest still shows');

-- ===== Not signed in, and the System Architect =====
select set_config('request.jwt.claim.sub', '', false);
select t_ok(not t_allowed(my_request_tracker()), 'Nobody signed in reads nothing');
reset role;

-- ===== Asking for a day off at a campus also asks about a sub, and a yes makes the sub job =====
insert into records (kind, key, name, data) values ('location', 'T40', 'Test Elementary', '{}') on conflict do nothing;
update positions set campus = (select id from records where kind = 'location' and key = 'T40') where id = '0b000000-0000-0000-0000-000000000002';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(exists (select 1 from jsonb_array_elements(my_processes() -> 'items') p, jsonb_array_elements(p -> 'facts') f where p ->> 'key' = 'people.absence' and f ->> 'key' = 'needs_sub'), 'Someone at a campus is asked whether they need a sub');
select t_ok(process_step('people.absence', 'preview', jsonb_build_object('facts', jsonb_build_object('starts', current_date + 40, 'leave_type', (select id from leave_types where balance order by sort limit 1)))) #> '{answer,missing}' = '["needs_sub"]', 'and can''t send it without an answer');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_processes() -> 'items') p, jsonb_array_elements(p -> 'facts') f where p ->> 'key' = 'people.absence' and f ->> 'key' = 'needs_sub'), 'Someone who isn''t at a campus is not asked');
reset role;
