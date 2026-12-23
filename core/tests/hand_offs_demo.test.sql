-- Every hand-off between stacks does something (0355): the Board's yes releases a purchase, a contract's limit goes to the
-- Board and back, Technology hears who starts and leaves, and an absence reaches the family when the district wants it to.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_safety.sql
\i supabase/seed/demo_leaving.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fc', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fc", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fc', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.who(p text) returns uuid language sql as $$ select person from demo_personas where key = p $$;
-- The Board votes yes on an item, through the same event record_motion raises
create function pg_temp.board_yes(p_kind text, p_ref text, p_amount numeric default null) returns bigint language sql as $$
  select _publish('governance.item.approved', jsonb_build_object('item', i.id, 'source', i.source_kind, 'ref', i.source_ref, 'amount', coalesce(p_amount, i.amount), 'board_action', 'Board action of January 12, 2027'), i.source_event)
    from agenda_items i where i.source_kind = p_kind and i.source_ref like p_ref $$;

-- ===== The list =====
select t_ok(not exists (select 1 from subscriptions s where to_regprocedure(s.handler || '(bigint)') is null), 'Every listed link has its function');
do $$ begin insert into subscriptions (stack, pattern, purpose) values ('finance', 'core.thing.happened', 'Someday'); raise exception 'no';
exception when not_null_violation then perform t_ok(true, 'and a link can''t be listed without one'); end $$;
select t_ok(not exists (select 1 from subscriptions s, regexp_split_to_table(s.pattern, ',') p where p not like '%*%' and p not in ('employee.withholding.submitted', 'employee.deposit.submitted') and not exists (  -- the employee's own forms, still to come (docs/backlog.md)
    select 1 from pg_proc f where f.pronamespace = 'public'::regnamespace and position('''' || split_part(p, '.', 1) || '.' || split_part(p, '.', 2) in f.prosrc) > 0)), 'and something raises each event listened for');
select t_ok(not exists (select 1 from event_inbox where status <> 'Handled'), 'Loading the demo leaves no hand-off failed or waiting');

-- ===== A purchase the Board decides =====
insert into requisitions (id, title, department, account, vendor, amount, status, requested_by)
  select 'REQ-BIG', 'Electric service, spring', q.department, q.account, (select id from records where name = 'Texas Gridline Energy (demo)'), 60000, 'Returned', pg_temp.who('pur_requester') from requisitions q where q.status = 'Pending approval' order by q.id limit 1;
update budget_lines set amount = amount + 500000 where account = (select account from requisitions where id = 'REQ-BIG');
update requisitions set status = 'Pending approval' where id = 'REQ-BIG';
select t_ok(exists (select 1 from agenda_items where source_kind = 'requisition' and source_ref = 'REQ-BIG' and status = 'Proposed' and amount = 60000), 'A $60,000 purchase is proposed to the Board when it is ready for approval');
select pg_temp.as_('wo_chief');
select approve_requisition('REQ-BIG') as r \gset
select t_ok(pg_temp.said(:'r') like '$60,000.00 is at or over the Board''s $50,000.00 threshold, so the Board approves it first. It is proposed to Board Services%', 'Before the vote, the chief is told where it stands');
select t_ok(not exists (select 1 from needs_me() where id = 'REQ-BIG'), 'and it isn''t on their list yet');
select t_ok(recommend_requisition('REQ-BIG') ->> 'verdict' = 'Do not approve', 'The recommendation says the Board comes first');
select pg_temp.board_yes('requisition', 'REQ-BIG') as ev \gset
select t_ok((select string_agg(stack || ' ' || status, ', ' order by stack) from event_inbox where event_id = :ev) = 'capital Handled, procurement Handled', 'The Board''s yes is heard');
select t_ok((select board_amount = 60000 and board_action = 'Board action of January 12, 2027' from requisitions where id = 'REQ-BIG'), 'and is on the purchase');
select t_ok(exists (select 1 from notifications where person = pg_temp.who('pur_requester') and topic = 'procurement.board_decided'), 'Whoever asked for it is told');
select t_ok(exists (select 1 from needs_me() where id = 'REQ-BIG'), 'and it is on the chief''s list');
select pg_temp.as_('wo_tech');
select t_ok(not t_allowed(approve_requisition('REQ-BIG')), 'The Board''s yes gives nobody new authority: a technician still can''t');
select pg_temp.as_('wo_chief');
update requisitions set amount = 61000 where id = 'REQ-BIG';
select t_ok(not t_allowed(approve_requisition('REQ-BIG')), 'More than the Board approved needs a new vote');
update requisitions set amount = 60000 where id = 'REQ-BIG';
select approve_requisition('REQ-BIG') as r \gset
select t_ok(t_allowed(:'r') and (select amount = 60000 from purchase_orders where requisition = 'REQ-BIG'), 'Then the purchase order is issued');

-- ===== A contract at its limit =====
select 'x' from agenda_items limit 0;
select vendor as v, contract as k, nte, contract_left(contract) as lft, (select key from records where id = contract) as kk from contract_terms where contract = (select id from records where key = 'K-JAN-1') \gset
insert into requisitions (id, title, department, account, vendor, amount, status, requested_by) select 'REQ-LIM', 'Floor machines', department, account, :'v', :lft + 1000, 'Returned', pg_temp.who('pur_requester') from requisitions where id = 'REQ-BIG';
update requisitions set status = c.status, note = c.note from requisition_checks(:'v', (select account from requisitions where id = 'REQ-LIM'), :lft + 1000) c where id = 'REQ-LIM';
select t_ok((select status from requisitions where id = 'REQ-LIM') = 'Stopped: over contract limit', 'A purchase past the contract''s limit stops');
select t_ok((select amount = :nte + 1000 and title like 'Raise the limit on contract K-JAN-1%' from agenda_items where source_kind = 'contract_limit' and source_ref like :'k' || '%'), 'and the smallest limit that covers it is proposed to the Board');
select t_ok(pg_temp.board_yes('contract_limit', :'k' || '%', :nte + 50000) is not null, 'The Board approves a higher limit');
select t_ok((select nte = :nte + 50000 and first_nte = :nte and board_action like 'Board action%' from contract_terms where contract = :'k'), 'The contract takes the limit the Board approved');
select t_ok((select status = 'Pending approval' and contract = :'k' from requisitions where id = 'REQ-LIM'), 'and the purchase moves on by itself');
update contract_terms set nte = 2000000, first_nte = 2000000, spent_before = 1990000 where contract = :'k';
insert into requisitions (id, title, department, account, vendor, amount, status, requested_by) select 'REQ-25', 'Too much', department, account, :'v', 600000, 'Stopped: over contract limit', pg_temp.who('pur_requester') from requisitions where id = 'REQ-BIG';
select t_ok((select note like '%more than 25 percent. Purchasing rebids it.' from requisitions where id = 'REQ-25') and not exists (select 1 from agenda_items where source_kind = 'contract_limit' and source_ref like :'k' || ':2000000%'),
  'A $1 million contract isn''t proposed past 25 percent: it is rebid');

-- ===== Someone starts, someone leaves =====
select t_ok(exists (select 1 from it_tickets where about = 'd1000000-0000-0000-0000-000000000017' and about_what = 'Leaving') is false, 'Luis leaves in three weeks, so Technology isn''t told yet');
select pg_temp.as_('hr_director');
select t_ok(t_allowed(change_last_day('d1000000-0000-0000-0000-000000000017', _access_today() + 3)), 'His last day moves to this week');
select t_ok((select title = 'Close accounts and collect equipment: ' || (select full_name from people where id = about) and status = 'New' and detail not like '%esign%' from it_tickets where about = 'd1000000-0000-0000-0000-000000000017'), 'and Technology has a ticket that gives no reason');
select t_ok(exists (select 1 from notifications where topic = 'technology.account_work' and person = pg_temp.who('it_director')), 'The Director of Technology is told');
select change_last_day('d1000000-0000-0000-0000-000000000017', _access_today() + 5) as r \gset
select t_ok(t_allowed(:'r') and (select count(*) = 1 and bool_and((due_at at time zone _tz())::date = _access_today() + 5) from it_tickets where about = 'd1000000-0000-0000-0000-000000000017'), 'A new last day moves the same ticket');
select cancel_notice('d1000000-0000-0000-0000-000000000017') as r \gset
select t_ok(t_allowed(:'r') and (select status = 'Closed' from it_tickets where about = 'd1000000-0000-0000-0000-000000000017'), 'He stays, and the ticket closes');
select end_access_now('d1000000-0000-0000-0000-000000000005', 'Termination') as r \gset
select t_ok(t_allowed(:'r') and (select priority = 'High' from it_tickets where about = 'd1000000-0000-0000-0000-000000000005' and about_what = 'Leaving'), 'A dismissal tells Technology at once');
select x #> '{checklist}' as c from jsonb_array_elements(people_leaving() -> 'left') x where x ->> 'person' = 'd1000000-0000-0000-0000-000000000005' \gset
select t_ok(jsonb_array_length(:'c'::jsonb -> 'items') = 7, 'The checklist has the retirement and health plan lines');
select t_ok(not t_allowed(tick_departure_item((:'c'::jsonb ->> 'id')::uuid, 9, true)) and t_allowed(tick_departure_item((:'c'::jsonb ->> 'id')::uuid, 0, true, 'Phone returned')), 'A line is ticked');
select t_ok((select x #>> '{checklist,items,0,done}' = 'true' and x #>> '{checklist,items,0,note}' = 'Phone returned' and x #>> '{checklist,items,0,done_by}' is not null from jsonb_array_elements(people_leaving() -> 'left') x where x ->> 'person' = 'd1000000-0000-0000-0000-000000000005'), 'with who did it');
select count(tick_departure_item((:'c'::jsonb ->> 'id')::uuid, n, true)) from generate_series(1, 6) n \gset
select t_ok((select status = 'complete' from departure_checklists where id = (:'c'::jsonb ->> 'id')::uuid), 'and the last one finishes it');
select pg_temp.as_('it_tech');
select t_ok(not t_allowed(tick_departure_item((:'c'::jsonb ->> 'id')::uuid, 0, false)), 'Only Human Resources ticks it');
select pg_temp.as_('hr_director');
select hire_employee('e5000000-0000-0000-0000-000000000003', 'T-FHS-303', _access_today() + 10) as r \gset
select t_ok(t_allowed(:'r') and (select title like 'Set up accounts and equipment: Iris Fontaine%' and detail like 'Starts %' from it_tickets where about = 'e5000000-0000-0000-0000-000000000003' and about_what = 'Starting'), 'A new hire''s accounts are a ticket');

-- ===== An absence =====
insert into org_stacks (org_id, stack_id) values ('a0000000-0000-0000-0000-000000000001', 'communications') on conflict do nothing;   -- messages go out only where that stack is on (0500)
select s.id as stu from students s where s.status = 'enrolled' and exists (select 1 from student_guardians_audience(jsonb_build_object('students', jsonb_build_array(s.id)))) and not exists (select 1 from attendance a where a.student = s.id and a.day = _access_today()) order by s.id limit 1 \gset
select code as unx from attendance_codes where kind = 'absent' and not excused order by code limit 1 \gset
select code as pres from attendance_codes where kind = 'present' order by code limit 1 \gset
select _att_set(:'stu', _access_today(), null, :'unx', null, null, 'office', null);
select t_ok(not exists (select 1 from absence_notices), 'Off until the district turns it on: an absence emails no one');
update settings set value = 'true' where key = 'absence_email_on'; update settings set value = '0' where key = 'absence_email_hour';
select _att_set(:'stu', _access_today(), null, null, null, null, 'office', null); select _att_set(:'stu', _access_today(), null, :'unx', null, null, 'office', null);
select t_ok((select count(*) from absence_notices where status = 'Waiting') = 1, 'On, an unexcused absence today waits for the hour');
create temp table mail0 as select id from email_outbox;
select absence_notice_sweep() as n \gset
select t_ok(:n > 0 and (select count(*) = :n and bool_and(kind = 'family:absence' and position((select split_part(first_name, ' ', 1) from students where id = :'stu') in body) = 0) from email_outbox where id not in (select id from mail0)), 'Then each adult who may know is emailed, and the email names no student');
select t_ok(absence_notice_sweep() = 0, 'once');
delete from absence_notices; select _att_set(:'stu', _access_today(), null, null, null, null, 'office', null); select _att_set(:'stu', _access_today(), null, :'unx', null, null, 'office', null); select _att_set(:'stu', _access_today(), null, :'pres', null, null, 'office', null);
select absence_notice_sweep() as n \gset
select t_ok(:n = 0 and (select status from absence_notices) = 'Not needed', 'A roll corrected before the hour sends nothing');

-- ===== The rest, and what fails =====
select _publish('transportation.incident.reported', jsonb_build_object('incident', gen_random_uuid(), 'kind', 'Injury', 'at', now(), 'students', jsonb_build_array(jsonb_build_object('student', :'stu', 'campus', (select location from org_units u where kind = 'campus' and location is not null and exists (select 1 from _campus_leaders(u.location)) limit 1)))), null) as ev \gset
select t_ok(exists (select 1 from notifications where trace = :ev and topic = 'transportation.bus_incident'), 'A bus incident reaches the campus''s leaders');
select _publish('safety.incident.notice_due', jsonb_build_object('campus', (select location from org_units u where kind = 'campus' and location is not null and exists (select 1 from _campus_leaders(u.location)) limit 1), 'audience', 'Parents'), null) as ev \gset
select t_ok(exists (select 1 from notifications where trace = :ev and topic = 'safety.notice_to_send'), 'A safety notice to send reaches the campus''s leaders');
insert into rental_orgs (id, name) values ('ab000000-0000-0000-0000-0000000000aa', 'Riverside Choir (synthetic)');
select _publish('rentals.org.registered', '{"org": "ab000000-0000-0000-0000-0000000000aa"}', null) as ev \gset
select t_ok(exists (select 1 from notifications where trace = :ev and body like 'Riverside Choir%'), 'An organization waiting to be verified reaches whoever verifies');
select _publish('rentals.org.registered', '{"org": "not an id"}', null) as ev \gset
select pg_temp.as_('core');
select t_ok((select x ->> 'name' = 'rentals.org.registered' from jsonb_array_elements(failed_hand_offs() -> 'failed') x where (x ->> 'event')::bigint = :ev), 'A hand-off that fails is on the System Architect''s screen');
select t_ok(retry_hand_off(:ev, 'rentals') ->> 'worked' = 'false', 'Trying again says what still stops it');
alter table events disable trigger user; update events set payload = '{"org": "ab000000-0000-0000-0000-0000000000aa"}' where id = :ev; alter table events enable trigger user;
select retry_hand_off(:ev, 'rentals') as r \gset
select t_ok(:'r'::jsonb ->> 'worked' = 'true' and jsonb_array_length(failed_hand_offs() -> 'failed') = 0, 'and once it is fixed, it goes through');
select pg_temp.as_('hr_director');
select t_ok(not t_allowed(failed_hand_offs()) and not t_allowed(retry_hand_off(:ev, 'rentals')), 'Nobody else sees or retries them');
