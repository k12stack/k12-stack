-- Public Information Stack, phase 2 (0174): the request record, the original that is never changed, the history that only
-- grows, the request's task and legal hold, and who may do what.
-- Run: core/tests/run.sh stacks/public_information/tests/requests.test.sql
-- fixture: none
\set DIR '00000000-0000-0000-0000-0000000000e1'
\set SPC '00000000-0000-0000-0000-0000000000e2'
\set CLK '00000000-0000-0000-0000-0000000000e3'
\set MGR '00000000-0000-0000-0000-0000000000e4'
\set OUT '00000000-0000-0000-0000-0000000000e5'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'CLK'), (:'MGR'), (:'OUT');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Pia Okafor', 'Public Information Officer', 3, 'pia@district.example'), (:'SPC', :'SPC', 'Sol Reyes', 'Records Specialist', 2, 'sol@district.example'),
  (:'CLK', :'CLK', 'Cam Ito', 'Records Clerk', 1, 'cam@district.example'), (:'MGR', :'MGR', 'Mae Dunn', 'Records Manager', 2, 'mae@district.example'),
  (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('public_information_office', 'Public Information Office', 'department', 'supt', :'DIR');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'public_information_office', 'Director'), (:'SPC', 'public_information_office', 'Specialist'),
  (:'CLK', 'public_information_office', 'Clerk'), (:'MGR', 'public_information_office', 'Manager');
update authority_rules set department = 'public_information_office' where action like 'pir.%' and role_min is not null;
-- The emails to the requestor add a line to the history (0812, notices.test.sql). Off here, so the history below holds only what staff did.
update settings set value = 'false' where key = 'pir_notices_on';

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;
create function pg_temp.req(extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('request_text', 'All invoices paid to the roofing contractor for the gym roof, 2025 to today.', 'channel', 'Email', 'received_at', now() - interval '2 hours') || extra
$$;

select t_ok((select status = 'live' and default_chief = 'cos' from stack_catalog where app_id = 'public_information')
        and (select stack_id = 'public_information' from catalog_departments where department_id = 'public_information_office'), 'The stack is in the catalog with one department and one module of its own');
set role authenticated;

-- ===== who may enter a request, and what a request needs =====
select pg_temp.as_user(:'OUT');
select t_ok(not t_allowed(pir_intake(pg_temp.req())) and pir_overview() is null and pir_request_list() is null, 'Staff outside the Public Information Office neither enter nor read requests');
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(pir_intake(pg_temp.req('{"request_text":"short"}'))) and not t_allowed(pir_intake(pg_temp.req('{"channel":"Carrier pigeon"}'))) and not t_allowed(pir_intake(pg_temp.req() - 'received_at')),
            'A request needs its own words, how it arrived and when it was received');
select t_ok(not t_allowed(pir_intake(pg_temp.req(jsonb_build_object('received_at', now() + interval '2 hours'))))
        and pir_intake(pg_temp.req(jsonb_build_object('received_at', now() - interval '3 days'))) ->> 'reason' like '%more than a day ago%',
            'It cannot be received in the future, and one entered days late needs the reason');
select t_ok(not t_allowed(pir_intake(pg_temp.req('{"requestor_email":"not an email"}'))) and not t_allowed(pir_intake(pg_temp.req('{"date_from":"2026-05-01","date_to":"2026-01-01"}'))), 'A bad email or a date range that ends before it starts is refused');
reset role;
select t_ok((select count(*) = 0 from pir_requests) and (select count(*) = 0 from pir_counters), 'A refused entry uses no tracking number');
set role authenticated;

-- ===== a request arrives =====
select pir_intake(pg_temp.req('{"requestor_name":"Jordan Lee","requestor_email":"Jordan@Example.org","delivery":"Electronic copies"}')) as i1 \gset
select (:'i1'::jsonb ->> 'id') as r1 \gset
select t_ok((:'i1'::jsonb ->> 'allowed')::boolean and :'i1'::jsonb ->> 'tracking_no' = 'PIR-' || extract(year from now() at time zone 'America/Chicago')::int || '-0001', 'Cam enters a request and it gets the year''s first tracking number');
select pir_intake(pg_temp.req('{"channel":"In person"}')) ->> 'id' as r2 \gset
reset role;
select t_ok((select tracking_no like 'PIR-%-0002' and requestor_name is null and requestor_email is null from pir_requests where id = :'r2'), 'A requestor who gives no name or contact is accepted, and gets the next number');
select t_ok((select original_sha256 ~ '^[0-9a-f]{64}$' and requestor_email = 'jordan@example.org' and coordinator = :'DIR' and entered_by = :'CLK' and status = 'Received' from pir_requests where id = :'r1'),
            'The original is sealed with a fingerprint; the office head is the coordinator until someone else is named');
select t_ok((select kind = 'Received' and detail like 'Received by email on %' and by = :'CLK' from pir_events where request = :'r1') and (select count(*) = 1 from pir_events where request = :'r1'), 'Its history starts with how and when it was received');
select t_ok((select t.kind = 'public_information' and t.title like 'PIR-%-0001: All invoices%' and t.requestor = 'Jordan Lee' and exists (select 1 from task_assignments x where x.task_id = t.id and x.assignee = :'DIR')
               from tasks t where t.id = (select task from pir_requests where id = :'r1')), 'It owns a task in the core engine, assigned to the coordinator');
select t_ok(exists (select 1 from legal_holds h where h.source_task = (select task from pir_requests where id = :'r1') and h.status = 'active' and h.matter_type = 'public_information_request'), 'The core places its legal hold, as it does on any public information task');
select t_ok(exists (select 1 from events where name = 'public_information.request.received' and payload ->> 'tracking_no' like 'PIR-%-0001'), 'The arrival is announced');

-- ===== the original is never changed =====
do $$ begin
  begin update pir_requests set request_text = 'Something else entirely, edited later.' where tracking_no like 'PIR-%-0001'; raise exception 'the original was edited';
  exception when check_violation then null; end;
  begin update pir_requests set received_at = now() - interval '9 days' where tracking_no like 'PIR-%-0001'; raise exception 'the received time was edited';
  exception when check_violation then null; end;
  begin update pir_events set detail = 'rewritten'; raise exception 'the history was edited';
  exception when check_violation then null; end;
  begin delete from pir_events; raise exception 'the history was removed';
  exception when check_violation then null; end;
end $$;
select t_ok((select request_text like 'All invoices paid%' from pir_requests where id = :'r1') and (select count(*) = 2 from pir_events), 'Not even the database owner edits the original, the received time or the history');
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok(pir_update(:'r1', '{"request_text":"A narrower request, as staff would prefer it."}') ->> 'reason' like '%never changed%', 'The working details do not include the original');

-- ===== working details, each change kept =====
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(pir_update(:'r1', '{"summary":"Roof invoices"}')), 'A Clerk does not change the working details');
select pg_temp.as_user(:'SPC');
select t_ok((pir_update(:'r1', jsonb_build_object('summary', 'Roof invoices, gym, 2025 on', 'category', 'Finance', 'coordinator', :'SPC', 'date_from', '2025-01-01')) ->> 'changed')::int = 4, 'Sol writes a summary, a category and a date range, and takes the request');
select t_ok((pir_update(:'r1', '{"category":"Finance"}') ->> 'changed')::int = 0, 'Saving the same thing again changes nothing');
reset role;
select t_ok((select count(*) filter (where kind = 'Coordinator named') = 1 and count(*) filter (where kind = 'Details changed' and detail = 'Changed: date from, category, summary.' and data -> 'was' ->> 'category' is null) = 1 and count(*) = 3
               from pir_events where request = :'r1'), 'The history gains one entry for the coordinator and one for the details, with what they were before, and none for the no-op');
select t_ok(exists (select 1 from task_assignments x where x.assignee = :'SPC' and x.task_id = (select task from pir_requests where id = :'r1')), 'The new coordinator is on the task');
set role authenticated;

-- ===== the scan of the original =====
reset role;
insert into documents (id, title, kind, sha256, created_by) values ('d1000000-0000-0000-0000-000000000001', 'Email from J. Lee', 'public_information_request', repeat('ab', 32), :'CLK'),
  ('d1000000-0000-0000-0000-000000000002', 'A different file', 'public_information_request', repeat('cd', 32), :'CLK');
set role authenticated;
select pg_temp.as_user(:'CLK');
select t_ok(t_allowed(pir_attach_original(:'r1', 'd1000000-0000-0000-0000-000000000001')), 'Cam attaches the file of the original');
select t_ok(pir_attach_original(:'r1', 'd1000000-0000-0000-0000-000000000002') ->> 'reason' like '%not replaced%' and pir_request(:'r1') -> 'original' ->> 'title' = 'Email from J. Lee', 'It is attached once and never replaced');
select t_ok(t_allowed(pir_note(:'r1', 'Called the requestor to confirm the campus.')) and not t_allowed(pir_note(:'r1', '')), 'Anyone in the office adds a note; an empty one is refused');

-- ===== moving a request along =====
select t_ok(not t_allowed(pir_set_status(:'r1', 'In progress')), 'A Clerk does not move a request');
select pg_temp.as_user(:'SPC');
select t_ok(t_allowed(pir_set_status(:'r1', 'In progress')) and not t_allowed(pir_set_status(:'r1', 'Awaiting requestor')), 'Sol starts work; waiting on the requestor needs to say for what');
select t_ok(t_allowed(pir_set_status(:'r1', 'Awaiting requestor', 'Asked which campus is meant.')) and t_allowed(pir_set_status(:'r1', 'In progress', 'The requestor answered: the high school gym.')), 'It goes to the requestor and comes back');
select t_ok(not t_allowed(pir_set_status(:'r1', 'Closed', 'Sent the invoices.', 'Released in full')) and not t_allowed(pir_set_status(:'r1', 'Released')), 'A Specialist does not close a request, and there is no status this phase cannot honour');
select pg_temp.as_user(:'MGR');
select t_ok(not t_allowed(pir_set_status(:'r1', 'Closed', 'Sent the invoices.', 'Because')) and not t_allowed(pir_set_status(:'r1', 'Closed', '', 'Released in full')), 'Closing needs one of the listed outcomes and a note');
select t_ok(not t_allowed(pir_set_status(:'r1', 'Closed', 'Sent 14 invoices by email.', 'Released in full')) and t_allowed(pir_search_records(:'r1', 'roofing invoices')),
            'It is not closed as released while the records in K12 Stack are neither searched nor explained (phase 5)');
select t_ok(t_allowed(pir_set_status(:'r1', 'Closed', 'Sent 14 invoices by email.', 'Released in full')), 'Mae closes it');
reset role;
select t_ok((select status = 'Closed' and close_reason = 'Released in full' and closed_by = :'MGR' from pir_requests where id = :'r1') and (select status = 'Complete' from tasks where id = (select task from pir_requests where id = :'r1'))
        and exists (select 1 from events where name = 'public_information.request.closed' and payload ->> 'reason' = 'Released in full')
        and exists (select 1 from legal_holds h where h.source_task = (select task from pir_requests where id = :'r1') and h.status = 'active'), 'The request and its task are closed and announced; the legal hold is left for a person to release');
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok(pir_update(:'r1', '{"summary":"Changed after closing"}') ->> 'reason' like '%closed%' and not t_allowed(pir_set_status(:'r1', 'In progress', 'More invoices found.')), 'A closed request is not changed, and a Specialist does not reopen it');
select pg_temp.as_user(:'MGR');
select t_ok(not t_allowed(pir_set_status(:'r1', 'In progress')) and t_allowed(pir_set_status(:'r1', 'In progress', 'Two more invoices were found.')), 'Mae reopens it, with the reason');
select t_ok(not t_allowed(pir_set_status(:'r2', 'Withdrawn', 'ok')) and t_allowed(pir_set_status(:'r2', 'Withdrawn', 'The requestor wrote on the counter form that the request is withdrawn.')), 'A withdrawal says how the requestor withdrew it');

-- ===== the year and the prefix are the district's =====
reset role;
update settings set value = '"o.r.r"'::jsonb where key = 'pir_tracking_prefix';
set role authenticated;
select pg_temp.as_user(:'CLK');
select pir_intake(pg_temp.req(jsonb_build_object('received_at', '2026-01-01T03:30:00Z', 'channel', 'Mail', 'late_entry_reason', 'Found in the mail room after the break.'))) ->> 'tracking_no' as t3 \gset
select t_ok(:'t3' = 'ORR-2025-0001', 'A letter received at 9:30 pm on December 31, district time, is numbered in that year, with the district''s own prefix');

-- ===== the screens =====
select pg_temp.as_user(:'DIR');
select t_ok((pir_overview() -> 'counts' ->> 'open')::int = 2 and (pir_overview() -> 'counts' ->> 'in_progress')::int = 1 and (pir_overview() -> 'ages' ->> 'd15')::int = 1 and (pir_overview() -> 'ages' ->> 'd0_3')::int = 1
        and pir_overview() ->> 'deadlines' like '%not legal advice%' and pir_overview() -> 'oldest' -> 0 ->> 'tracking_no' = 'ORR-2025-0001',
            'The overview counts two open requests by age in calendar days, the one whose date comes first on top, and says the dates are not legal advice');
select t_ok(jsonb_array_length(pir_request_list() -> 'requests') = 2 and jsonb_array_length(pir_request_list('closed') -> 'requests') = 1 and jsonb_array_length(pir_request_list('all') -> 'requests') = 3
        and jsonb_array_length(pir_request_list('all', 'jordan') -> 'requests') = 1 and jsonb_array_length(pir_request_list('all', '0002') -> 'requests') = 1
        and (select r ->> 'requestor' = 'No name given' from jsonb_array_elements(pir_request_list('all') -> 'requests') r where r ->> 'tracking_no' like '%-0002'),
            'The list filters by open and closed and searches the number, the words and the name');
select t_ok(pir_request(:'r1') ->> 'request_text' like 'All invoices paid%' and pir_request(:'r1') -> 'hold' ->> 'status' = 'active' and pir_request(:'r1') -> 'history' -> 0 ->> 'kind' = 'Reopened'
        and jsonb_array_length(pir_request(:'r1') -> 'history') = 11 and jsonb_array_length(pir_request(:'r1') -> 'people') = 4 and not (pir_request(gen_random_uuid()) ->> 'allowed')::boolean,
            'A request shows its original, its hold and its whole history, newest first');
reset role;
select t_ok(not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name like 'pir_%' and column_name ~ '(purpose|reason_for_request|why_wanted)'), 'Nothing records why a requestor wants the records');
