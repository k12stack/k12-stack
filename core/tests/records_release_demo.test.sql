-- The Release screen on the demo district (0371, 0372): loaded twice it adds nothing more, the Public Information Officer
-- approves what the Specialist prepared, the phone's screen reads, and the public page is open in the demo only.
-- Run: core/tests/run.sh core/tests/records_release_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_records_release.sql
\i supabase/seed/demo_records_release.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('rr' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('rr' || key)::uuid, key from demo_personas where person is not null;
create function rr_as(p_persona text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('rr' || p_persona)::uuid::text, false) $$;
select t_ok((select count(*) = 3 and count(*) filter (where status = 'Approved') = 1 and count(*) filter (where status = 'Waiting for approval') = 1 from pir_sets) and (select bool_and(sample) from pir_sets), 'Three sample sets, once each, however often it is loaded');
select t_ok((select seal = _sig_hash(sealed::text) and sealed::text not like '%Haddad%' and sealed::text not like '%Moreno%' from pir_sets where status = 'Approved'), 'The approved one is sealed, and names no one');
select id as s from pir_sets where status = 'Waiting for approval' \gset
select id as f, request as r from pir_set_files where set_id = :'s' \gset
set role authenticated;
select rr_as('records_specialist');
select t_ok(not t_allowed(pir_set_decide(:'s', true)) and jsonb_array_length(pir_release_overview() -> 'requests') >= 3, 'The Specialist who prepared it cannot approve it');
select rr_as('pio');
select t_ok(pir_app_screen('Release', jsonb_build_object('r', :'r')) -> 'actions' @> '[{"id":"back"}]' and not pir_app_screen('Release', jsonb_build_object('r', :'r')) -> 'actions' @> '[{"id":"approve"}]', 'On the phone, Approve comes only after each file was opened');
select t_ok(pir_file_open(:'f', 'released') ->> 'sample' = 'pir-salary-schedule.pdf', 'The Officer opens it');
select t_ok(pir_app_screen('Release', jsonb_build_object('r', :'r')) -> 'actions' @> '[{"id":"approve"}]' and pir_app_screen('Release', jsonb_build_object('r', :'r')) #> '{sections,0,rows,0,files}' @> '[{"which":"released"}]', 'and Approve appears, with the file to open beside it');
select t_ok(t_allowed(pir_set_decide(:'s', true)), 'Approved');
select t_ok(pir_deliver(:'s') ->> 'demo_link' like '%/#/d/demo/records/delivery/%', 'Sent: the demo shows the link it would have emailed');
select t_ok((pir_app_screen('Release') ->> 'allowed')::boolean and (pir_app_screen('Release', '{"f":"ledger"}') #>> '{sections,0,rows,0,title}') like 'PIR-%', 'The phone''s list and ledger read');
select rr_as('pir_department');
select t_ok(not t_allowed(pir_app_screen('Release')) and pir_release(:'r') is null, 'A department head sees none of it');
reset role;
select t_ok(public_request_page('demo') ->> 'ways' like 'Sample address%' and (public_request_page('demo') ->> 'sample')::boolean, 'The demo''s public page is open and says it is a sample');
