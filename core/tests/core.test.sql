-- Core tests. Run with core/tests/run.sh. Each check prints "ok - ..." or stops with "FAIL - ...".
\set ARCH  '00000000-0000-0000-0000-000000000001'
\set SUPT  '00000000-0000-0000-0000-000000000002'
\set CFO   '00000000-0000-0000-0000-000000000003'
\set COO   '00000000-0000-0000-0000-000000000004'
\set DANA  '00000000-0000-0000-0000-000000000005'
\set MIKE  '00000000-0000-0000-0000-000000000006'
\set CARL  '00000000-0000-0000-0000-000000000007'
\set SARA  '00000000-0000-0000-0000-000000000008'
\set TIA   '00000000-0000-0000-0000-000000000009'
\set PAUL  '00000000-0000-0000-0000-000000000010'
\set TOM   '00000000-0000-0000-0000-000000000011'
set client_min_messages = notice;

-- ===== Access =====
set role anon;
do $$ begin
  perform authorize('procurement.po.approve');
  raise exception 'FAIL - signed-out visitor called authorize';
exception when insufficient_privilege then
  raise notice 'ok - Signed-out visitors can''t call Core functions';
end $$;
do $$ begin
  perform count(*) from people;
  raise exception 'FAIL - signed-out visitor read a table';
exception when insufficient_privilege then
  raise notice 'ok - Signed-out visitors can''t read any table';
end $$;
reset role;

-- ===== Authority =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(authorize('procurement.po.approve', 'maintenance', 20000)), 'Manager approves a $20,000 PO within the $25,000 default');
select t_ok(not t_allowed(authorize('procurement.po.approve', 'maintenance', 30000)), 'Manager is refused over the limit');
select t_ok(authorize('procurement.po.approve', 'maintenance', 30000) ->> 'reason' like '%over the approval limit%', 'Refusal says why');
select t_ok(not t_allowed(authorize('procurement.po.approve', 'maintenance', 1000, array[:'MIKE']::uuid[])), 'No one approves their own work');
select t_ok(not t_allowed(authorize('procurement.po.approve', 'purchasing', 1000)), 'A Maintenance manager can''t approve for Purchasing');
select t_ok(not t_allowed(authorize('system.role.assign')), 'Department staff can''t change system structure');
select t_ok(not t_allowed(authorize('lunchroom.menu.approve')), 'An action with no approver list is refused');

select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(t_allowed(authorize('procurement.po.approve', 'maintenance', 49999)), 'Director approves up to the board threshold');
select t_ok(not t_allowed(authorize('procurement.po.approve', 'maintenance', 50000)), '$50,000 or more needs the board');

select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(not t_allowed(authorize('procurement.po.approve', 'maintenance', 100)), 'A clerk is not on the approver list');

select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok(t_allowed(authorize('procurement.po.approve', 'maintenance', 45000)), 'A chief approves in a department they own');
select t_ok(not t_allowed(authorize('procurement.po.approve', 'purchasing', 100)), 'A chief can''t approve in another chief''s department');

select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(authorize('procurement.po.approve', 'maintenance', 1)), 'The System Architect can''t approve anything');
select t_ok(t_allowed(authorize('system.role.assign')), 'The System Architect can change structure');
select t_ok(not t_allowed(assign_role(:'ARCH', 'maintenance', 'Director')), 'The System Architect can''t hold a department role');

select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(not t_allowed(authorize('procurement.po.approve', 'maintenance', 1)), 'A trustee can''t approve district actions');

-- Delegation
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(delegate_authority(:'SARA', current_date + 7, 'procurement.po.approve', 'Vacation') is not null, 'Manager delegates PO approval with an end date');
select set_config('request.jwt.claim.sub', :'SARA', false);
select t_ok(t_allowed(authorize('procurement.po.approve', 'maintenance', 20000)), 'Delegate approves within the delegator''s limit');
select t_ok(not t_allowed(authorize('procurement.po.approve', 'maintenance', 30000)), 'Delegate is held to the delegator''s limit');
select t_ok(not t_allowed(authorize('procurement.po.approve', 'maintenance', 100, array[:'MIKE']::uuid[])), 'Delegate can''t approve the delegator''s own work');
reset role;
update delegations set starts = current_date - 10, ends = current_date - 1;
set role authenticated;
select t_ok(not t_allowed(authorize('procurement.po.approve', 'maintenance', 100)), 'An expired delegation grants nothing');

-- CFO settings
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(set_board_threshold(100000, '')), 'The threshold can''t change without a board action');
select t_ok(not t_allowed(set_board_threshold(150000, 'MIN-2026-11-10 item 7')), 'The threshold can''t exceed $100,000');
select t_ok(not t_allowed(set_role_limit('Manager', 60000)), 'No role limit can exceed the board threshold');
select t_ok(t_allowed(set_role_limit('Manager', 40000)), 'CFO sets the Manager limit');
select t_ok(t_allowed(set_board_threshold(100000, 'MIN-2026-11-10 item 7')), 'CFO raises the threshold with a board action');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(t_allowed(authorize('procurement.po.approve', 'maintenance', 75000)), 'Director limit follows the new threshold');
select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok(not t_allowed(set_board_threshold(50000, 'MIN-2026-11-10 item 7')), 'Only the CFO changes the threshold');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(set_board_threshold(50000, 'MIN-2026-12-08 item 4')), 'CFO lowers it again');
reset role;
select t_ok((select approval_limit from roles where name = 'Manager') = 40000, 'Limits under the threshold are kept');
select t_ok((select count(*) from audit_log where outcome = 'Denied') >= 15, 'Every refusal is in the audit log');
select t_ok(exists (select 1 from events where name = 'finance.board_threshold.changed'), 'Threshold change is announced as an event');

-- ===== Events =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select publish('facilities.part.issued', '{"part":"P-1001","qty":2,"work_order":"WO-55"}') as part_event \gset
select t_ok((select count(*) from event_inbox where event_id = :part_event) = 1, 'Part issued reaches Procurement');   -- Finance's link did nothing and was taken off (0355)
select publish('procurement.stock.low', '{"part":"P-1001"}', :part_event) as low_event \gset
select t_ok((select string_agg(name, ' > ' order by depth desc) from event_trace(:low_event)) = 'facilities.part.issued > procurement.stock.low', 'Trace shows why an event happened');
select ack_event(:part_event, 'procurement', 'Handled', 'Inventory decremented');
select t_ok((select status from event_inbox where event_id = :part_event and stack = 'procurement') = 'Handled', 'A stack marks its inbox item handled');
do $$ begin
  perform publish('Facilities.PartIssued');
  raise exception 'FAIL - bad event name accepted';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - Event names must be stack.thing.happened';
end $$;
do $$ begin
  perform publish('lunchroom.check.cut');
  raise exception 'FAIL - unknown stack accepted';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - Events must come from a known stack';
end $$;
do $$ begin
  insert into events (name, stack) values ('facilities.part.issued', 'facilities');
  raise exception 'FAIL - direct insert into events allowed';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - The app can''t write events directly';
end $$;
do $$ begin
  perform _publish('facilities.part.issued', '{}', null);
  raise exception 'FAIL - internal publisher callable';
exception when insufficient_privilege then
  raise notice 'ok - Server-only helpers can''t be called from the app';
end $$;
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(publish('facilities.part.issued') is null, 'A trustee can''t publish events');
select t_ok((select count(*) from events) = 0, 'A trustee can''t read events');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok((select count(*) from events) = 0, 'The System Architect can''t read events');

-- ===== Records =====
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_allowed(save_record('vendor', 'V-100', 'Gulf Coast Supply', '{"tin_last4":"0000"}', 'procurement')), 'A clerk enters a vendor');
select t_ok((select trace is not null from records where key = 'V-100'), 'The record carries its trace event');
select t_ok(t_allowed(save_record('vendor', 'V-100', 'Gulf Coast Supply Co.')), 'A clerk fixes their own entry');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(save_record('vendor', 'V-100', 'Wrong Name')), 'A clerk can''t change someone else''s entry');
select set_config('request.jwt.claim.sub', :'SARA', false);
select t_ok(t_allowed(save_record('vendor', 'V-100', 'Gulf Coast Supply Company')), 'A specialist corrects anyone''s entry');
-- A chief holds no department role by design, so the old gate refused them and the finance functions went around
-- it, leaving records with no creator at all (0095).
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(save_record('vendor', 'V-200', 'Gulf Coast State Bank', '{}', 'finance')),
            'A chief enters a record, holding no department role');
select t_ok((select created_by from records where key = 'V-200') = :'CFO'::uuid,
            'and the record carries the chief as its creator, so the rule that a creator cannot pay it can see them');
select t_ok(t_allowed(save_record('vendor', 'V-100', 'Gulf Coast Supply Co')),
            'A chief corrects an entry someone else made: they outrank every department role');
select set_config('request.jwt.claim.sub', :'SUPT', false);
select t_ok(not t_allowed(save_record('item', 'P-1002', 'Belt')),
            'The Superintendent still cannot enter records: they read them, they do not keep them');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(save_record('item', 'P-1001', 'Filter')), 'The System Architect can''t enter records');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select count(*) from records where kind = 'vendor' and key = 'V-100') = 1, 'One copy of each vendor');
-- Read as the test itself: this person does not read other people's events (0217, need-to-know reads).
reset role;
select t_ok((select count(*) from events where name in ('core.record.created','core.record.updated')) = 5, 'Record changes are announced');
set role authenticated;

-- ===== Documents =====
select t_ok(not ((file_document('Board minutes 2026-11-10', 'board_minutes', repeat('a', 64), null, '["contract:C-9"]')) ->> 'reused')::boolean, 'A document is filed once');
select t_ok(((file_document('Board minutes (copy)', 'board_minutes', repeat('A', 64), null, '["po:PO-77"]')) ->> 'reused')::boolean, 'The same file is reused, not filed again');
select t_ok((select reuse_count = 1 and jsonb_array_length(links) = 2 from documents), 'Reuse is counted and links are merged');
do $$ begin
  perform file_document('Bad', 'policy', 'not-a-hash');
  raise exception 'FAIL - bad hash accepted';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - Documents need a SHA-256 hash';
end $$;

-- ===== Tasks =====
select set_config('request.jwt.claim.sub', :'COO', false);
select (create_task('public_information', 'PIR 2026-118: HVAC contracts', array[:'DANA', :'PAUL']::uuid[], 'All HVAC contracts since 2024', 'Requestor (synthetic)', current_date + 10)) ->> 'id' as task \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok((select count(*) from tasks) = 1, 'An assignee sees the task');
select id as dana_a from task_assignments where assignee = :'DANA' \gset
select t_ok(t_allowed(delegate_task(:'dana_a', :'MIKE', 'Pull the 2024-25 files')), 'Director delegates down the org chart');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select id as mike_a from task_assignments where assignee = :'MIKE' \gset
select t_ok(not t_allowed(delegate_task(:'mike_a', :'DANA')), 'Delegation can''t go up the org chart');
select t_ok(t_allowed(delegate_task(:'mike_a', :'TOM')), 'Manager delegates again');
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok((select count(*) from tasks) = 0, 'People not on the task can''t see it');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from task_assignments) = 4, 'Everyone on the task sees who has it');
select id as tom_a from task_assignments where assignee = :'TOM' \gset
do $$ declare n int; begin
  update task_assignments set status = 'Done' where assignee = current_person_id();
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FAIL - direct update allowed'; end if;
  raise notice 'ok - Assignments change only through the task functions';
exception when insufficient_privilege then
  raise notice 'ok - Assignments change only through the task functions';
end $$;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(not t_allowed(complete_assignment(:'tom_a', 'Done')), 'You can''t respond for someone else');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(complete_assignment(:'tom_a', 'Records submitted', 3, 'Three contracts')), 'Technician submits records');
select t_ok(not t_allowed(complete_assignment(:'tom_a', 'Done')), 'A finished assignment can''t be answered twice');
reset role;
select t_ok((select count(*) from task_assignments where completed_at is not null) = 3, 'Delegated assignments close when the work below them is done');
select t_ok((select status from tasks) = 'Open', 'The task stays open while Purchasing still has it');
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAUL', false);
select id as paul_a from task_assignments where assignee = :'PAUL' \gset
select t_ok(t_allowed(complete_assignment(:'paul_a', 'Nothing responsive')), 'Purchasing answers nothing responsive');
reset role;
select t_ok((select status from tasks) = 'Complete', 'The task completes when everyone is done');
select t_ok(exists (select 1 from events where name = 'core.task.completed'), 'Completion is announced');
select t_ok((select count(*) from events where name = 'core.task.assigned') = 4, 'Each assignment is announced');

-- ===== Audit =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select count(*) from audit_log) = 0, 'Staff can''t read the audit log');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok((select count(*) from audit_log) > 0, 'The System Architect reads the audit log');
select t_ok((select ok from verify_audit_chain()), 'The audit chain verifies');
select set_config('request.jwt.claim.sub', :'MIKE', false);
do $$ begin
  perform verify_audit_chain();
  raise exception 'FAIL - staff verified the chain';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - Staff can''t run chain verification';
end $$;
reset role;
select set_config('request.jwt.claim.sub', '', false);   -- server context: no signed-in user
do $$ begin
  update audit_log set detail = 'edited' where id = 1;
  raise exception 'FAIL - audit row edited';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - Audit rows can''t be edited';
end $$;
-- A server job (no signed-in user) verifies inside one organization
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set timezone = 'Pacific/Honolulu';
select t_ok((select ok and rows_checked > 0 from verify_audit_chain()), 'The chain verifies in any server time zone');
reset timezone;
-- Simulate tampering by someone with database superuser rights
alter table audit_log disable trigger audit_no_update;
update audit_log set detail = 'tampered' where id = 5;
alter table audit_log enable trigger audit_no_update;
select t_ok((select not ok and first_broken = 5 from verify_audit_chain()), 'Tampering is detected at the exact row');
