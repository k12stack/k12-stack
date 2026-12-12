-- Public Information Stack, phase 4 (0177): what the office asks of a department, what the department certifies it
-- searched, the internal due date, sending a certification back, reminders and escalation, and who sees what.
-- Run: core/tests/run.sh stacks/public_information/tests/departments.test.sql
-- fixture: none
\set DIR '00000000-0000-0000-0000-0000000000f1'
\set SPC '00000000-0000-0000-0000-0000000000f2'
\set CLK '00000000-0000-0000-0000-0000000000f3'
\set FIN '00000000-0000-0000-0000-0000000000f4'
\set FST '00000000-0000-0000-0000-0000000000f5'
\set OPS '00000000-0000-0000-0000-0000000000f6'
\set OUT '00000000-0000-0000-0000-0000000000f7'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'CLK'), (:'FIN'), (:'FST'), (:'OPS'), (:'OUT');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Pia Okafor', 'Public Information Officer', 3, 'pia@district.example'), (:'SPC', :'SPC', 'Sol Reyes', 'Records Specialist', 2, 'sol@district.example'),
  (:'CLK', :'CLK', 'Cam Ito', 'Records Clerk', 1, 'cam@district.example'), (:'FIN', :'FIN', 'Fay Brandt', 'Director of Finance', 3, 'fay@district.example'),
  (:'FST', :'FST', 'Finn Adeyemi', 'Accountant', 2, 'finn@district.example'), (:'OPS', :'OPS', 'Omar Lund', 'Operations Manager', 2, 'omar@district.example'),
  (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('public_information_office', 'Public Information Office', 'department', 'supt', :'DIR'),
  ('t_finance', 'Finance (test)', 'department', 'supt', :'FIN'), ('t_ops', 'Operations (test)', 'department', 'supt', null), ('t_empty', 'Empty (test)', 'department', 'supt', null);
insert into role_assignments (person_id, department_id, role, supervisor) values (:'DIR', 'public_information_office', 'Director', null), (:'SPC', 'public_information_office', 'Specialist', :'DIR'),
  (:'CLK', 'public_information_office', 'Clerk', :'DIR'), (:'FIN', 't_finance', 'Director', null), (:'FST', 't_finance', 'Specialist', :'FIN'), (:'OPS', 't_ops', 'Manager', null);
update authority_rules set department = 'public_information_office' where action like 'pir.%' and role_min is not null;

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;
-- A read function sees the data as of the start of its statement; these wrappers are volatile so a check written beside
-- a write reads what the write left (plpgsql, so they are not inlined).
create function pg_temp.rq(p_id uuid) returns jsonb language plpgsql as $$ begin return pir_request(p_id); end $$;
create function pg_temp.asg(p_id uuid) returns jsonb language plpgsql as $$ begin return pir_assignment(p_id); end $$;
create function pg_temp.work(p text default 'mine') returns jsonb language plpgsql as $$ begin return pir_department_work(p); end $$;
-- Tables are closed to a signed-in person; the test reads them through the server's own role.
create function pg_temp.n(q text) returns bigint language plpgsql as $$ declare r bigint; begin execute q into r; return r; end $$;
alter function pg_temp.n(text) owner to k12_app; alter function pg_temp.n(text) security definer;
create function pg_temp.sweep() returns int language sql as $$ select _pir_sweep() $$;
alter function pg_temp.sweep() owner to k12_app; alter function pg_temp.sweep() security definer;
create function pg_temp.bd(d date, k int) returns date language sql as $$ select _pir_add_business_days(d, k) $$;
alter function pg_temp.bd(date, int) owner to k12_app; alter function pg_temp.bd(date, int) security definer;
create function pg_temp.backdate(p_id uuid, p_due date) returns void language sql as $$ update pir_assignments set due = p_due where id = p_id $$;
create temp table ids (name text primary key, id uuid);
grant all on ids to authenticated;

set role authenticated;
select pg_temp.as_user(:'CLK');
insert into ids select 'r', (pir_intake(jsonb_build_object('request_text', 'All invoices paid to the roofing contractor for the gym roof, from Dana Whitfield.', 'channel', 'Email',
   'requestor_name', 'Dana Whitfield', 'requestor_email', 'dana@example.org', 'received_at', now() - interval '1 hour')) ->> 'id')::uuid;
select t_ok((select not t_allowed(pir_assign(id, 't_finance', 'Invoices and payments to the roofing contractor for the gym roof.')) from ids where name = 'r'), 'A Clerk does not ask a department to search');

-- ===== the office asks =====
select pg_temp.as_user(:'SPC');
select t_ok((select not t_allowed(pir_assign(id, 't_finance', 'Invoices')) and not t_allowed(pir_assign(id, 'nowhere', 'Invoices and payments to the roofing contractor.'))
               and not t_allowed(pir_assign(id, 't_empty', 'Invoices and payments to the roofing contractor.'))
               and not t_allowed(pir_assign(id, 't_finance', 'Invoices and payments to the roofing contractor.', null, (now() - interval '3 days')::date))
               and not t_allowed(pir_assign(id, 't_finance', 'Invoices and payments to the roofing contractor.', null, null, '00000000-0000-0000-0000-00000000dead')) from ids where name = 'r'),
            'An assignment needs a real unit, something a department can act on, a person to ask, and a due date that has not passed');
insert into ids select 'a', (pir_assign(id, 't_finance', 'Invoices and payments to the roofing contractor for the gym roof.', 'The accounts payable system and the contract file.') ->> 'id')::uuid from ids where name = 'r';
select t_ok((select pg_temp.asg(id) ->> 'person_name' = 'Fay Brandt' and (pg_temp.asg(id) ->> 'due')::date = pg_temp.bd((now() at time zone 'America/Chicago')::date, 3)
               and pg_temp.asg(id) ->> 'status' = 'Assigned' from ids where name = 'a'),
            'Asked with no person or date, it goes to the head of the unit and is due in the district''s setting of business days');
select t_ok((select pg_temp.rq(id) ->> 'status' = 'In progress' and (pg_temp.rq(id) -> 'search' ->> 'asked')::int = 1 and not (pg_temp.rq(id) -> 'search' ->> 'complete')::boolean
               and exists (select 1 from jsonb_array_elements(pg_temp.rq(id) -> 'history') e where e ->> 'kind' = 'Department asked') from ids where name = 'r'),
            'The request moves to in progress, records the ask in its history, and shows the search as not complete');
select t_ok(pg_temp.n($$select count(*) from task_assignments ta join pir_assignments x on x.task_assignment = ta.id where ta.assignee = '00000000-0000-0000-0000-0000000000f4' and ta.status = 'Assigned'$$) = 1
        and pg_temp.n($$select count(*) from notifications where person = '00000000-0000-0000-0000-0000000000f4' and topic = 'public_information.asked' and body !~* 'roofing|invoice|Dana'$$) = 1,
            'It is an assignment on the request''s task, and the person is told with a tracking number and a date, not what was asked');
select t_ok((select not t_allowed(pir_assign(id, 't_finance', 'The same thing asked a second time over.')) from ids where name = 'r'), 'A unit is asked once on a request; a second ask is refused');
insert into ids select 'b', (pir_assign(id, 't_ops', 'Work orders and inspection reports for the gym roof.', null, pg_temp.bd((now() at time zone 'America/Chicago')::date, 12)) ->> 'id')::uuid from ids where name = 'r';
select t_ok((select pg_temp.asg(id) ->> 'person_name' = 'Omar Lund' and (pg_temp.asg(id) ->> 'late_for_request')::boolean from ids where name = 'b'),
            'A unit with no head is asked through its most senior role holder, and a due date on or after the request''s own next date is flagged');
select t_ok((select t_allowed(pir_update_assignment(id, jsonb_build_object('due', pg_temp.bd((now() at time zone 'America/Chicago')::date, 2), 'where_to_look', 'The work order system.')))
               and not (pg_temp.asg(id) ->> 'late_for_request')::boolean and pg_temp.asg(id) ->> 'where_to_look' = 'The work order system.' from ids where name = 'b'),
            'The office changes the due date and where to look');

-- ===== what a department sees =====
select pg_temp.as_user(:'FIN');
select t_ok(pir_overview() is null and pir_request((select id from ids where name = 'r')) is null and pir_request_list() is null, 'A department head does not read the office''s requests');
select t_ok(jsonb_array_length(pg_temp.work() -> 'mine') = 1 and pg_temp.work() -> 'all' = 'null'::jsonb and pg_temp.work('all') ->> 'scope' = 'mine' and not (pg_temp.work() ->> 'office')::boolean,
            'Department work lists what is asked of them, and only that');
select t_ok((select pg_temp.asg(id) ->> 'asked' ~ 'roofing' and pg_temp.asg(id) ->> 'tracking_no' ~ '^[A-Z]+-\d{4}-\d{4}$' and pg_temp.asg(id)::text !~* 'Dana|whitfield|example\.org'
               and pg_temp.asg(id) -> 'request' = 'null'::jsonb and pg_temp.asg(id) -> 'summary' = 'null'::jsonb from ids where name = 'a'),
            'They see what the office wrote for them and the tracking number, not who asked or the request as it arrived (§552.223)');
select t_ok((select not (pg_temp.asg(id) ->> 'allowed')::boolean from ids where name = 'b'), 'They do not see another department''s assignment');
select t_ok((select not t_allowed(pir_cancel_assignment(id, 'Not needed after all')) and not t_allowed(pir_update_assignment(id, '{"asked": "Something easier to find."}')) from ids where name = 'a'),
            'A department does not change or cancel what it was asked');

-- ===== the certification =====
select t_ok((select not t_allowed(pir_certify(id, '{"places": "AP system", "method": "Vendor search", "found": "Records found", "record_count": 12}')) from ids where name = 'a'), 'A certification must be agreed to');
select t_ok((select not t_allowed(pir_certify(id, '{"places": "", "method": "Vendor search by name", "found": "Records found", "record_count": 12, "agree": true}'))
               and not t_allowed(pir_certify(id, '{"places": "The accounts payable system", "method": "", "found": "Records found", "record_count": 12, "agree": true}'))
               and not t_allowed(pir_certify(id, '{"places": "The accounts payable system", "method": "Vendor search by name", "found": "All of them", "agree": true}'))
               and not t_allowed(pir_certify(id, '{"places": "The accounts payable system", "method": "Vendor search by name", "found": "Records found", "agree": true}'))
               and not t_allowed(pir_certify(id, '{"places": "The accounts payable system", "method": "Vendor search by name", "found": "Nothing responsive", "record_count": 4, "agree": true}')) from ids where name = 'a'),
            'It must say where, how and what was found, with a count that matches');
select pg_temp.as_user(:'OUT');
select t_ok((select not t_allowed(pir_certify(id, '{"places": "The accounts payable system", "method": "Vendor search by name", "found": "Nothing responsive", "agree": true}'))
               and not (pg_temp.asg(id) ->> 'allowed')::boolean from ids where name = 'a') and jsonb_array_length(pg_temp.work() -> 'mine') = 0,
            'Someone it was not asked of cannot certify it or read it');
-- handed down in the task engine
select pg_temp.as_user(:'FIN');
select t_ok((select t_allowed(delegate_task((pg_temp.asg(id) ->> 'task_assignment')::uuid, :'FST', 'Please pull the invoices.')) from ids where name = 'a'), 'The head hands it to someone who reports to them, in the task engine');
select pg_temp.as_user(:'FST');
select t_ok(jsonb_array_length(pg_temp.work() -> 'mine') = 1 and (select (pg_temp.asg(id) ->> 'mine')::boolean and pg_temp.asg(id) ->> 'handed_to' = 'Finn Adeyemi' from ids where name = 'a'), 'The person it was handed to sees it in Department work');
select t_ok((select t_allowed(pir_certify(id, jsonb_build_object('places', 'The accounts payable system; the contract file in the finance office.', 'method', 'Searched the vendor name and the project code, July 2024 to today.',
               'not_searched', 'Paper invoices before 2025 are in off-site storage and were not pulled.', 'found', 'Records found', 'record_count', 37, 'hours', 1.5, 'agree', true))) from ids where name = 'a'),
            'They certify what they searched, how, what they found, and what they did not search');
select t_ok((select pg_temp.asg(id) ->> 'status' = 'Certified' and pg_temp.asg(id) -> 'certification' ->> 'by' = 'Finn Adeyemi' and pg_temp.asg(id) -> 'certification' ->> 'statement' ~ 'did not search'
               and not t_allowed(pir_certify(id, '{"places": "Again, the same", "method": "Again, the same", "found": "Nothing responsive", "agree": true}')) from ids where name = 'a'),
            'The certification names who signed it and keeps the sentence they agreed to; it is not certified twice');
select t_ok(pg_temp.n($$select count(*) from task_assignments ta where ta.task_id = (select task from pir_requests limit 1) and ta.assignee in ('00000000-0000-0000-0000-0000000000f4', '00000000-0000-0000-0000-0000000000f5') and ta.completed_at is null$$) = 0
        and pg_temp.n($$select count(*) from task_assignments ta where ta.assignee = '00000000-0000-0000-0000-0000000000f5' and ta.status = 'Records submitted' and ta.records_found = 37$$) = 0
        and pg_temp.n($$select count(*) from task_assignments ta where ta.assignee = '00000000-0000-0000-0000-0000000000f4' and ta.records_found = 37$$) = 1
        and pg_temp.n($$select count(*) from tasks where status = 'Open'$$) = 1,
            'The task assignments under it are closed with the count, and the request''s task stays open');
reset role;
do $$ begin
  begin update pir_certifications set found = 'Nothing responsive', record_count = null; raise exception 'edited';
  exception when check_violation then null; end;
  begin delete from pir_certifications; raise exception 'deleted';
  exception when check_violation then null; end;
end $$;
select t_ok(true, 'A certification is never edited or removed, even by the database owner');
set role authenticated;

-- ===== the office reads it =====
select pg_temp.as_user(:'SPC');
select t_ok((select (pg_temp.rq(id) -> 'search' ->> 'certified')::int = 1 and (pg_temp.rq(id) -> 'search' ->> 'open')::int = 1 and not (pg_temp.rq(id) -> 'search' ->> 'complete')::boolean
               and (pg_temp.rq(id) -> 'search' ->> 'gaps')::int = 1 from ids where name = 'r'),
            'With one of two departments certified the search is not complete, and the office is shown that a certification lists something not searched');
select pg_temp.as_user(:'DIR');
select t_ok((select not t_allowed(pir_set_status(id, 'Closed', 'Sent the invoices by email.', 'Released in full')) and not t_allowed(pir_set_status(id, 'Closed', 'Nothing was found anywhere.', 'No responsive information'))
               and pg_temp.rq(id) ->> 'status' = 'In progress' from ids where name = 'r'),
            'A request is not closed as released, or as having nothing responsive, while a department has still to certify');
select pg_temp.as_user(:'SPC');
select t_ok((select not t_allowed(pir_send_back(id, 'More')) and t_allowed(pir_send_back(id, 'Please pull the paper invoices from off-site storage as well.')) and pg_temp.asg(id) ->> 'status' = 'Assigned'
               and (pg_temp.asg(id) ->> 'sent_back')::int = 1 and pg_temp.asg(id) -> 'certification' = 'null'::jsonb and jsonb_array_length(pg_temp.asg(id) -> 'earlier') = 1 from ids where name = 'a'),
            'The office sends a certification back with what more is asked; the first certification is kept as an earlier one');
select pg_temp.as_user(:'FIN');
select t_ok((select pg_temp.asg(id) ->> 'sent_back_reason' ~ 'off-site' and t_allowed(pir_certify(id, jsonb_build_object('places', 'The accounts payable system; the contract file; the off-site boxes for 2024.',
               'method', 'Vendor name and project code; pulled both boxes.', 'found', 'Records found', 'record_count', 52, 'agree', true)))
               and jsonb_array_length(pg_temp.asg(id) -> 'earlier') = 1 and (pg_temp.asg(id) -> 'certification' ->> 'record_count')::int = 52 from ids where name = 'a'),
            'The head of the unit reads why and certifies again; both certifications are on record');

-- ===== reminders and escalation =====
reset role;
select pg_temp.backdate((select id from ids where name = 'b'), pg_temp.bd((now() at time zone 'America/Chicago')::date, 1));
select t_ok(pg_temp.sweep() = 1 and pg_temp.sweep() = 0 and pg_temp.n($$select count(*) from notifications where topic = 'public_information.reminder' and person = '00000000-0000-0000-0000-0000000000f6'$$) = 1,
            'A reminder goes to the person once, a business day before the due date');
select pg_temp.backdate((select id from ids where name = 'b'), (now() at time zone 'America/Chicago')::date - 10);
select t_ok(pg_temp.sweep() >= 2 and pg_temp.sweep() = 0
        and pg_temp.n($$select count(*) from notifications where topic = 'public_information.overdue' and person = '00000000-0000-0000-0000-0000000000f6'$$) = 1
        and pg_temp.n($$select count(*) from notifications where topic = 'public_information.escalated' and person = '00000000-0000-0000-0000-0000000000f1'$$) = 1
        and pg_temp.n($$select count(*) from notifications where topic like 'public\_information.%' and (title || body) ~* 'roof|work order|inspection'$$) = 0,
            'Past due, the person is told once, then the request''s coordinator and the office''s Director; no notice says what was asked');
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok((pg_temp.work('all') ->> 'scope') = 'all' and jsonb_array_length(pg_temp.work('all') -> 'all') = 2
        and (select (u ->> 'overdue')::int = 1 from jsonb_array_elements(pg_temp.work('all') -> 'by_unit') u where u ->> 'unit' = 't_ops')
        and (pir_overview() -> 'counts' ->> 'searches_overdue')::int = 1 and (pir_overview() -> 'counts' ->> 'searches_open')::int = 1,
            'The office sees every department''s assignments, and the overview counts the ones past due');

-- ===== closing =====
select t_ok((select t_allowed(pir_explain_sources(id, array['k12'], 'Not searched', 'The invoices are kept in the accounts payable system, which Finance searched.')) from ids where name = 'r'),
            'The office records why the records in K12 Stack were not searched (phase 5)');
select t_ok((select not t_allowed(pir_cancel_assignment(id, 'no')) and t_allowed(pir_cancel_assignment(id, 'Operations holds no records about the roof; confirmed by phone.'))
               and (pg_temp.rq((select id from ids where name = 'r')) -> 'search' ->> 'complete')::boolean from ids where name = 'b'),
            'An assignment that is not needed is cancelled with its reason, and with every remaining department certified the search is complete');
select pg_temp.as_user(:'OPS');
select t_ok(jsonb_array_length(pg_temp.work() -> 'mine') = 0, 'A cancelled assignment leaves the department''s list');
select pg_temp.as_user(:'SPC');
insert into ids select 'c', (pir_assign(id, 't_ops', 'Any warranty correspondence about the gym roof.') ->> 'id')::uuid from ids where name = 'r';
select pg_temp.as_user(:'DIR');
select t_ok((select t_allowed(pir_set_status(id, 'Withdrawn', 'The requestor wrote that the request is withdrawn.')) from ids where name = 'r')
        and (select pg_temp.asg(id) ->> 'status' = 'Cancelled' and pg_temp.asg(id) ->> 'cancelled_reason' ~ 'withdrawn' from ids where name = 'c'),
            'When a request is withdrawn, what was still asked of a department ends with it');
select pg_temp.as_user(:'SPC');
select t_ok((select not t_allowed(pir_assign(id, 't_finance', 'One more thing, after the request was withdrawn.')) from ids where name = 'r'), 'Nothing is asked on a request that is closed or withdrawn');
reset role;
select t_ok((select count(*) >= 8 from audit_log where action in ('pir.manage', 'pir.certify', 'pir.close') and outcome = 'Denied'), 'Refusals are logged');
select t_ok(pg_temp.n('select count(*) from pir_certifications') = 2 and pg_temp.n('select count(*) from pir_assignments') = 3, 'This district has its assignments and certifications');
insert into organizations (id, name, slug) values ('b0000000-0000-0000-0000-00000000000c', 'Other ISD (synthetic)', 'other-pir4');
select set_config('k12.org', 'b0000000-0000-0000-0000-00000000000c', false);
select t_ok(pg_temp.n('select count(*) from pir_certifications') = 0 and pg_temp.n('select count(*) from pir_assignments') = 0, 'Another district sees none of them');
