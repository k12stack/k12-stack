-- Information Technology Stack (0024-0042, 0060): authority, the organization wall, and the director's work.
-- Runs on the demo district, through the same sandbox and personas a visitor uses (work order 2026-12-01, task 5).
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\set V '00000000-0000-0000-0000-0000000000f1'
insert into auth.users (id, is_anonymous) values (:'V', true);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","is_anonymous":true}', false);

select start_demo('it_helpdesk') as s \gset
select t_ok(t_allowed(:'s'::jsonb), 'The help desk clerk opens the Information Technology Stack in a private sandbox');
select :'s'::jsonb ->> 'sandbox' as box \gset
select id as req from requisitions where department = 'technology' and status = 'Awaiting department approval' limit 1 \gset
select t_ok(:'req' is not null, 'An IT requisition is waiting for the department''s approval');

-- 1. A clerk cannot approve, and the refusal is logged
select t_ok(not t_allowed(approve_department_requisition(:'req')), 'The help desk clerk cannot approve it');

-- 2. The wall: only this sandbox's tickets are visible
select t_ok((select count(*) from it_tickets) > 0 and (select count(*) from it_tickets where org_id <> current_org()) = 0,
  'The clerk sees this sandbox''s tickets and no other district''s');

-- 3. The director does the work
select start_demo('it_director') as s2 \gset
select t_ok(t_allowed(create_it_ticket('Projector will not power on', 'Room 112', 'Device', 'Medium')), 'The Director of Technology opens a ticket');
select t_ok(t_allowed(approve_department_requisition(:'req')), 'and approves the department requisition the clerk could not');

-- 4. A technician's tickets are on their work in the App (0225), the same rows as the stack's My work screen
select start_demo('it_tech') as s3 \gset
select t_ok((select count(*) from it_tickets where assigned_to = current_person_id() and status not in ('Resolved', 'Closed')) > 0
        and (select count(*) from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'technology.tickets' and x ->> 'link' = '#/technology/my-work')
          = (select count(*) from it_tickets where assigned_to = current_person_id() and status not in ('Resolved', 'Closed')),
  'The technician''s open tickets are on their work, each with a link to My work');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x join it_tickets t on t.id = x ->> 'key'
                         where x ->> 'source' = 'technology.tickets' and (t.assigned_to <> current_person_id() or t.status in ('Resolved', 'Closed'))),
  'and nobody else''s ticket, and none that is finished');

reset role;
select t_ok(exists (select 1 from audit_log where org_id = :'box' and outcome = 'Denied'), 'The clerk''s refusal is in the sandbox''s audit log');
