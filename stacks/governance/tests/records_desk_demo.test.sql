-- The records officer's desk: classify, what is due, ask, approve, carry out, holds and the certificate (0364). The rules
-- underneath are tested in core/tests/legal_holds.test.sql and legal_disposition.test.sql.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_board_desk.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fc', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fc", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fc', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;

\set D 'b7000000-0000-4000-8000-0000000000e'
\set DEVON 'd9000000-0000-0000-0000-000000000002'
\set TEACHER 'd0000000-0000-0000-0000-000000000012'
create function pg_temp.doc(n int) returns jsonb language sql as $$ select jsonb_build_object('table', 'documents', 'id', 'b7000000-0000-4000-8000-0000000000e' || n) $$;

-- ===== who sees it =====
select pg_temp.as_('campus_teacher');
select t_ok(not (governance_app_screen('Records') ->> 'allowed')::boolean, 'A teacher has no records desk');
select t_ok((select count(*) from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s where s ->> 'screen' = 'Legal holds') = 1, 'but sees Legal holds, because they were asked to keep records');
select t_ok(governance_app_screen('Legal holds')::text like '%Keep these records as they are%' and governance_app_screen('Legal holds')::text not like '%storm damage%', 'which tells them what to keep, and not what the matter is');
select t_ok(governance_app_screen('Legal holds') ->> 'intro' like '%from being deleted. It doesn''t stop a change, so leave each one as it is.', 'and says what the hold does here, a stopped deletion, and what is theirs to do');
select t_ok(exists (select 1 from governance_todo('{}') where title like 'Read legal hold%'), 'and is on their to-do list');
select t_ok((acknowledge_hold((select hold_id from legal_hold_notices where custodian = :'TEACHER')) ->> 'allowed')::boolean, 'They say they read it');
select t_ok(not exists (select 1 from governance_todo('{}') where title like 'Read legal hold%'), 'and it leaves the list');
select pg_temp.as_('campus_custodian');
select t_ok(not (governance_app_screen('Legal holds') ->> 'allowed')::boolean, 'Someone with no notice sees no holds');

-- ===== classify =====
select pg_temp.as_('board_specialist');
select t_ok(pg_temp.said(classify_records('documents', array[:'D' || '1'], 'GR1075-19')) like 'The records officer%', 'A Specialist marks no records here');
select t_ok(pg_temp.said(classify_record('documents', :'D' || '5', array['GR1075-19'], '{"created": "1999-01-01"}')) like 'The records officer changes the date%', 'and can''t move the date a record''s time counts from to make it due');
select pg_temp.as_('board_secretary');
insert into documents (id, title, kind, sha256, created_at) values ('b7000000-0000-4000-8000-0000000000a1', 'Slips, 2022', 'file', repeat('1a', 32), now() - interval '4 years'), ('b7000000-0000-4000-8000-0000000000a2', 'A year-end report', 'file', repeat('1b', 32), now() - interval '9 years'), ('b7000000-0000-4000-8000-0000000000a3', 'Minutes', 'file', repeat('1c', 32), now() - interval '9 years');
select t_ok(governance_app_screen('Records', 'classify:documents', 'slips, 2022')::text like '%Slips, 2022%', 'The records officer finds what isn''t marked');
select t_ok(classify_records('documents', array['b7000000-0000-4000-8000-0000000000a1'], 'gr1075-19') ->> 'say' = '1 record marked GR1075-19.', 'and marks it; the record''s own date stands in for the day it was made');
select t_ok((select trigger_dates ->> 'created' from record_classifications where record_id = 'b7000000-0000-4000-8000-0000000000a1')::date = (now() - interval '4 years')::date, 'as its record says');
select t_ok((classify_records('documents', array['b7000000-0000-4000-8000-0000000000a2'], 'GR1025-07a') ->> 'undated')::int = 1, 'A series that counts from the year end needs that date: nothing is guessed');
select t_ok(classify_records('documents', array['b7000000-0000-4000-8000-0000000000a3'], 'GR1000-03a') ->> 'say' like '%a person decides%', 'A permanent series is never counted');
select t_ok(not (classify_records('documents', array['b7000000-0000-4000-8000-0000000000a3'], 'GR9999-99') ->> 'allowed')::boolean, 'A series that isn''t in the schedules is refused');
select t_ok(not (classify_records('people', array['x'], 'GR1075-19') ->> 'allowed')::boolean, 'and so is a kind of record a hold could not protect');
select t_ok(governance_app_screen('Records', 'series', 'service requests')::text like '%GR1075-19%2 years.%', 'The series can be searched, with its period as the schedule prints it');

-- ===== due =====
select t_ok(jsonb_array_length(eligible_for_disposition(null, 1)) = 1, 'A short list still finds one that is due');
select (governance_app_screen('Records', 'due'))::text as due \gset
select t_ok(:'due' like '%Slips, 2022%' and :'due' like '%fall 2023%', 'What is due is listed');
select t_ok(:'due' not like '%storm damage%', 'a record under a hold is not');
select t_ok(:'due' not like '%year-end report%' and :'due' not like '%Minutes%' and :'due' not like '%Founders High%', 'nor one with no date, a permanent one, or one still running');
select t_ok(:'due' like '%Already in a request%', 'One already asked for says so');
update legal_config_versions set status = 'withdrawn' where setting_key = 'records.schedule_gr.adopted';
select t_ok(jsonb_array_length(eligible_for_disposition()) = 0, 'Nothing is due under a schedule nobody recorded as adopted');
update legal_config_versions set status = 'approved' where setting_key = 'records.schedule_gr.adopted';

-- ===== ask =====
select pg_temp.as_('board_specialist');
select request_destruction(jsonb_build_array(pg_temp.doc(1), pg_temp.doc(2), pg_temp.doc(4), pg_temp.doc(6), '{"table": "documents", "id": "b7000000-0000-4000-8000-0000000000a1"}'::jsonb), 'routine_administrative', 'Their time has passed') as rq \gset
select t_ok((:'rq'::jsonb ->> 'records')::int = 3 and jsonb_array_length(:'rq'::jsonb -> 'refused') = 2, 'A person asks; the one on hold and the one in another request are left out, with the reason');
select (:'rq'::jsonb ->> 'id') as r \gset
select t_ok(not (request_destruction('[{"table": "legal_holds", "id": "x"}]', 'routine_administrative', 'x') ->> 'allowed')::boolean, 'Records of what was done are not destroyed here');
select t_ok(exists (select 1 from notifications where topic = 'governance.destruction_sign' and person = 'd9000000-0000-0000-0000-000000000001'), 'The records officer is told');
select t_ok(pg_temp.said(approve_destruction(:'r', 'department_head')) = 'No one approves their own request.', 'The person who asked doesn''t sign');
select t_ok(governance_app_screen('Records', 'request:' || :'r')::text like '%Still to sign: records management officer, department head%', 'They follow it');
select pg_temp.as_('it_director');
select t_ok(pg_temp.said(approve_destruction(:'r', 'department_head')) like 'The head of Board Services%', 'A director of another department doesn''t sign as its head');
select t_ok(not (governance_app_screen('Records', 'request:' || :'r') ->> 'allowed')::boolean, 'or see what is in it');
select pg_temp.as_('board_secretary');
select t_ok(exists (select 1 from governance_todo('{}') where title like 'Approve or decline: destroy records%'), 'It is on the records officer''s to-do list');
select t_ok(approve_destruction(:'r', 'records_management_officer') ->> 'status' = 'pending_approval', 'One signature is not enough');
select t_ok(not (approve_destruction(:'r', 'department_head') ->> 'allowed')::boolean, 'and one person doesn''t sign twice');
-- the head of Board Services is the records officer in this demo, so another person heads the department for the test
insert into role_assignments (person_id, department_id, role) values ('d0000000-0000-0000-0000-000000000040', 'board_services', 'Director') on conflict do nothing;
select pg_temp.as_('pir_counsel');
select t_ok(approve_destruction(:'r', 'department_head') ->> 'status' = 'approved', 'The second person approves it');

-- ===== carry out =====
select pg_temp.as_('campus_secretary');
select t_ok(pg_temp.said(execute_destruction(:'r', 'cryptographic_erasure')) like 'The person who asked%', 'Someone outside the request can''t carry it out');
insert into agenda_item_documents (item, document) select id, (:'D' || '1')::uuid from agenda_items limit 1;        -- something still points to one
update documents set storage_path = 'a0000000-0000-0000-0000-000000000001/' || repeat('1a', 32) || '.pdf' where id = 'b7000000-0000-4000-8000-0000000000a1';   -- one has a stored file
select _record_copy('documents', :'D' || '2', 'nightly_backup', 'backup');
select pg_temp.as_('board_specialist');
select execute_destruction(:'r', 'cryptographic_erasure') as ex \gset
select t_ok((:'ex'::jsonb ->> 'destroyed')::int = 2 and :'ex'::jsonb -> 'skipped' -> 0 -> 'reasons' ->> 0 like 'Other records still point to it%', 'Two are destroyed; the one something still points to stays, with the reason');
select t_ok(exists (select 1 from documents where id = (:'D' || '1')::uuid) and not exists (select 1 from documents where id = (:'D' || '2')::uuid), 'as it says');
select disposition_certificate(:'r') as ce \gset
select t_ok(not (:'ce'::jsonb ->> 'complete')::boolean and (:'ex'::jsonb ->> 'copies_waiting')::int = 1, 'The certificate isn''t complete while a stored file is still there');
select t_ok(disposed_file_access('district-documents', 'a0000000-0000-0000-0000-000000000001/' || repeat('1a', 32) || '.pdf') and not disposed_file_access('district-documents', 'a0000000-0000-0000-0000-000000000001/' || repeat('ff', 32) || '.pdf'), 'That one file, and no other, may now be removed');
select pg_temp.as_('campus_teacher');
select t_ok(not disposed_file_access('district-documents', 'a0000000-0000-0000-0000-000000000001/' || repeat('1a', 32) || '.pdf') and not (disposition_certificate(:'r') ->> 'allowed')::boolean, 'and by no one else');
select pg_temp.as_('board_specialist');
select t_ok((confirm_copy_destroyed((select id from disposition_copies where request_id = :'r' and path is not null)) ->> 'allowed')::boolean, 'The file is removed and confirmed');
select t_ok(not (disposition_certificate(:'r') ->> 'complete')::boolean, 'A backup still holds one, so it waits');
update disposition_copies set ages_out_on = current_date where request_id = :'r' and kind = 'backup';
select t_ok((disposition_certificate(:'r') ->> 'complete')::boolean and jsonb_array_length(disposition_certificate(:'r') -> 'approvals') = 2, 'and once that has aged out it is complete, with who approved it');
select t_ok(governance_app_screen('Records', 'request:' || :'r')->> 'note' like '%Every copy is gone%', 'on the screen as well');
do $$ begin delete from disposition_copies; raise exception 'no'; exception when raise_exception then perform t_ok(sqlerrm like 'Disposition records are permanent%', 'None of this is ever deleted'); end $$;
select t_ok(pg_temp.said(confirm_copy_destroyed((select c.id from disposition_copies c join disposition_requests q on q.id = c.request_id where c.system like 'Paper%'))) like 'The people on the request%', 'A paper box is confirmed by the people on that request');
select pg_temp.as_('records_specialist');
select t_ok(pg_temp.said(confirm_copy_destroyed((select id from disposition_copies where system like 'Paper%'))) like 'Say how it was destroyed%', 'who say how');

-- ===== decline =====
select id as r2 from disposition_requests where status = 'pending_approval' \gset
select pg_temp.as_('campus_secretary');
select t_ok(not (cancel_destruction(:'r2', 'x') ->> 'allowed')::boolean, 'A stranger doesn''t stop a request');
select pg_temp.as_('board_secretary');
select t_ok((cancel_destruction(:'r2', 'Keep them one more year') ->> 'allowed')::boolean, 'The records officer declines one, with a reason');
select t_ok(not (execute_destruction(:'r2', 'cryptographic_erasure') ->> 'allowed')::boolean, 'and nothing in it is destroyed');

-- ===== holds =====
select t_ok(pg_temp.said(place_hold('Empty', 'audit', '{}', 'x')) like 'Say which records it covers%' and pg_temp.said(place_hold('Empty', 'audit', '{"tables": []}', 'x')) like 'Say which records it covers%', 'A hold that covers nothing is refused');
select place_hold('Audit of work orders', 'audit', '{"series": ["GR1075-19"]}', 'The auditors asked for them', null, array[:'DEVON'::uuid]) as h \gset
select t_ok((:'h'::jsonb ->> 'allowed')::boolean, 'The records officer places a hold');
select t_ok(exists (select 1 from notifications where topic = 'governance.hold_notice' and person = :'DEVON' and concat(title, body) not like '%Audit%'), 'and the person who keeps the records is told, without the matter''s name');
select t_ok(jsonb_array_length(eligible_for_disposition('GR1075-19')) = 0, 'Nothing it covers is due any longer');
select t_ok((add_hold_custodians((:'h'::jsonb ->> 'id')::uuid, array[:'TEACHER'::uuid]) ->> 'told')::int = 1 and (review_hold((:'h'::jsonb ->> 'id')::uuid, 'Still open') ->> 'next_review')::date > current_date, 'They tell one more person and record a review');
select t_ok(pg_temp.said(release_hold((:'h'::jsonb ->> 'id')::uuid, 'done')) like 'Only legal counsel%', 'Ending it is counsel''s');
select t_ok(governance_app_screen('Legal holds', :'h'::jsonb ->> 'id')::text not like '%"End the hold"%', 'so the button isn''t there for them');
select pg_temp.as_('pir_counsel');
select t_ok(governance_app_screen('Legal holds', :'h'::jsonb ->> 'id')::text like '%End the hold%' and (release_hold((:'h'::jsonb ->> 'id')::uuid, 'The audit closed with no findings') ->> 'allowed')::boolean, 'Counsel ends it, with the reason');

-- ===== who holds the roles, and adopting a schedule =====
select pg_temp.as_('supt_governance');
select t_ok(governance_app_screen('Records')::text like '%"call": "end_legal_role"%', 'The superintendent ends a records role from the screen');
select t_ok((end_legal_role('records_management_officer', 'd9000000-0000-0000-0000-000000000001', 'Board minutes') ->> 'allowed')::boolean and (assign_legal_role('records_management_officer', 'd7000000-0000-0000-0000-000000000002', 'Board minutes') ->> 'allowed')::boolean, 'The superintendent changes who the records officer is');
select t_ok((propose_legal_change('records.schedule_sd.adopted', '"yes"', 'The Board adopted this schedule', 'Item 4') ->> 'allowed')::boolean, 'and records that Schedule SD was adopted');
select pg_temp.as_('records_specialist');
select t_ok(governance_app_screen('Records')::text like '%Approve as records management officer%', 'The new records officer approves it from the desk');
select pg_temp.as_('board_secretary');
select t_ok(not (end_legal_role('legal_counsel', 'd0000000-0000-0000-0000-000000000040', 'x') ->> 'allowed')::boolean, 'No one but the superintendent changes the roles');
select t_ok(governance_app_screen('Records')::text not like '%end_legal_role%', 'and no one else is offered it');

-- ===== a visitor's own copy of the demo =====
select t_ok(start_demo('records_specialist') ->> 'sandbox' is not null, 'A visitor opens the demo');
select set_config('k12.org', '', false);
select t_ok(governance_app_screen('Records', 'due')::text like '%fall 2023%', 'and the records in their copy are due there too');
