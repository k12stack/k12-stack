-- A visitor's own file never stays in the demo (0548), whichever way it is sent. This test closes the door the other tests hold open.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_governance.sql
select set_config('k12.test_door', 'closed', false), set_config('k12.org', '', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fe', true) on conflict do nothing;
create function pg_temp.as_(p text) returns jsonb language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fe", "role": "authenticated", "is_anonymous": true}', false), set_config('k12.org', '', false);
  return start_demo(p); end $$;
create function pg_temp.no(p jsonb) returns boolean language sql as $$ select p ->> 'allowed' = 'false' and p ->> 'made_up_only' = 'true' $$;

select t_ok(t_allowed(pg_temp.as_('core')), 'A visitor has their own copy of the demo');
select t_ok((select kind from organizations where id = current_org()) = 'sandbox', 'which is not a district');

-- ===== Rows =====
select count(*) as was from records \gset
select t_ok(pg_temp.no(import_rows('places', '[{"key": "REAL", "name": "A real school"}]', true)), 'Their own rows are refused');
select t_ok(pg_temp.no(import_rows('places', '[{"key": "REAL", "name": "A real school"}]', false)), 'on a check as well as a load');
select t_ok(pg_temp.no(setup_import('places', '[{"key": "REAL", "name": "A real school"}]', true)), 'and through the setup screens');
select t_ok(pg_temp.no(start_load('devices', 10, 'real.csv')) and pg_temp.no(start_load('devices', 10, 'real.csv', true)), 'and as a large file, now or tonight');
select t_ok(pg_temp.no(import_rows('places', made_up_rows('places') || '[{"key": "REAL", "name": "A real school"}]', true)), 'One real row among ours refuses the file');
select t_ok(pg_temp.no(import_rows('places', (select jsonb_agg(x || '{"note": "Call Pat at 555-0100"}') from jsonb_array_elements(made_up_rows('places')) x), true)), 'and so does a column added to ours');
select t_ok(pg_temp.no(import_rows('places', jsonb_set(made_up_rows('places'), '{0,name}', '"A real school"'), true)), 'or one changed cell');
select t_ok(pg_temp.no(import_rows('places', '["A real school"]', true)) and pg_temp.no(import_rows('places', '[{}]', true)), 'or a row that is no row');
select t_ok((select count(*) from records) = :was and not exists (select 1 from import_batches where results::text like '%real%') and not exists (select 1 from load_jobs where filename = 'real.csv'), 'Nothing of it was kept, not even in the list of loads');
select t_ok(not exists (select 1 from audit_log where detail::text ilike '%real school%'), 'or in the log');
select set_config('k12.sample', '', false);
select t_ok(t_allowed(import_rows('places', made_up_rows('places'), true)), 'Our made-up rows load');
select t_ok(t_allowed(import_rows('places', (select jsonb_agg(x || jsonb_build_object('name', (x ->> 'name') || '  ')) from jsonb_array_elements(made_up_rows('places')) x), false)), 'with a stray space or without');

-- ===== Screens that read a whole file =====
select t_ok(pg_temp.no(load_schedule('CP-101', current_date, repeat('x', 100), 'real.xml')) and pg_temp.no(load_attendance_areas('x', 'High', '{"a": "real areas here"}', 'real.json'))
  and pg_temp.no(load_transcript(gen_random_uuid(), '[{"start": 0, "end": 1, "text": "real"}]')) and pg_temp.no(start_course_import(gen_random_uuid(), 'real.imscc', repeat('a', 64)))
  and pg_temp.no(import_bank_statement('B', current_date, 1, '[{"amount": 1}]')) and pg_temp.no(import_card_statement('C', current_date, '[{"amount": 1}]'))
  and pg_temp.no(preview_sync('students', '[{"key": "1", "name": "Real"}]')) and pg_temp.no(compare_students('[{"student_number": "1"}]')) and pg_temp.no(oneroster_import('{"users.csv": [{"sourcedId": "1"}]}')),
  'A schedule, areas, captions, a course, a bank or card statement, a feed, a student list and a roster are refused');
-- Whatever is added later that takes a file's text or rows has to choose a side here
select coalesce(string_agg(p.proname, ', ' order by p.proname), '') as open_ from pg_proc p where p.pronamespace = 'public'::regnamespace and has_function_privilege('authenticated', p.oid, 'execute')
    and pg_get_function_arguments(p.oid) ~ '\mp_(rows|files|cues|file) ' and p.prosrc not like '%demo_files_closed()%'
    and p.proname not in ('add_load_rows',        -- adds to a load that start_load already refused
      'setup_import', 'stage_roster_pull',        -- call import_rows and oneroster_import
      'load_meter_readings', 'enter_scores',      -- a few lines a person types
      'log_list_download', 'note_export',   -- a count of rows
      'save_work_marks',                          -- a drawing on a page, checked line by line; it names the page's file
      'check_class_words',                        -- names files already stored, to look over what is beside them
      'add_voice_comment', 'post_class_update', 'save_class_item', 'save_draft', 'save_group_work', 'set_assignment_files', 'submit_application', 'submit_work',   -- name files that would have been stored first
      'public_picture_file', 'public_picture_turn_in',   -- name files public_picture_add or a teacher stored first; public_picture_add takes only our own here (0692)
      'add_work_comment', 'add_work_comment_later', 'submit_work_later', 'attach_cloud_file', 'approve_pay_rate_file', 'decide_payroll_people', 'grievance_file', 'my_grievance_file', 'pf_save_review',
      'pir_file_open', 'pir_file_remove', 'pir_file_treat', 'pir_mark_add', 'pir_released_copy', 'public_records_file') \gset
select t_ok(:'open_' = '', 'No other function takes a file''s rows or text ' || :'open_');

-- ===== Files =====
select current_org() as org, person_id_ as me from (select current_person_id() person_id_) x \gset
grant usage on schema storage to authenticated;
grant select, insert on storage.objects to authenticated;   -- as Supabase has it; only the rules stand in the way
create function pg_temp.store(p_bucket text, p_name text) returns text language plpgsql as $$ begin
  set local role authenticated;
  insert into storage.objects (bucket_id, name) values (p_bucket, p_name);
  reset role; return 'stored';
exception when insufficient_privilege then reset role; return case when sqlerrm like '%row-level security%' then 'refused' else sqlerrm end; end $$;
select t_ok(t_allowed(pg_temp.as_('bo_ap_manager')), 'As the Accounts Payable manager');
select t_ok((select bool_and(pg_temp.store(b.id, current_org()::text || '/' || repeat('a', 64) || '.pdf') = 'refused' and pg_temp.store(b.id, 'd0000000-0000-0000-0000-0000000000fe/resume.pdf') = 'refused') from storage.buckets b), 'Nothing is stored for a visitor, in any bucket');
select t_ok(pg_temp.store('district-documents', document_upload_path((select sha256 from made_up_files where file = 'sample-invoice.pdf'), 'pdf')) = 'refused', 'even under the name of one of our papers');
select t_ok(not exists (select 1 from storage.objects where name like current_org()::text || '/%'), 'The store holds nothing of theirs');
select t_ok(not t_allowed(upload_invoice('V-2001', 'REAL-1', current_date, 10, 0, null, jsonb_build_object('sha256', repeat('a', 64), 'ext', 'pdf'))), 'A record that says it has their file is refused');
select t_ok((select _uploaded_doc(jsonb_build_object('sha256', sha256, 'ext', 'pdf'), 'Invoice', 'invoice', '[]') ->> 'allowed' = 'true' from made_up_files where file = 'sample-invoice.pdf'), 'One of our papers goes through without being stored');
select t_ok((select _uploaded_doc(jsonb_build_object('sha256', repeat('b', 64), 'ext', 'pdf'), 'Mine', 'invoice', '[]') ->> 'allowed' = 'false'), 'and no other does');

-- ===== A visitor in a practice district, and with nobody chosen =====
select set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fe", "role": "authenticated", "is_anonymous": true}', false), set_config('k12.org', '', false);
select t_ok(t_allowed(start_practice('Practice', array['work_orders'])), 'A practice district starts');
select t_ok(pg_temp.no(import_rows('places', '[{"key": "REAL", "name": "A real school"}]', true)) and t_allowed(load_sample('places')), 'It keeps the same rule');
select t_ok(pg_temp.no(import_rows('places', '[{"key": "REAL", "name": "A real school"}]', true)), 'and still does after our rows were loaded');

-- ===== A real district =====
update signup_doors set mode = 'open';
insert into auth.users (id, email) values ('d0000000-0000-0000-0000-0000000000aa', 'chief@new.example') on conflict do nothing;
select set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000aa", "role": "authenticated", "is_anonymous": false, "app_metadata": {"provider": "google"}, "email": "chief@new.example"}', false), set_config('k12.org', '', false);
select t_ok(t_allowed(create_organization('New ISD', array['work_orders'], true)), 'A district that signed up');
select t_ok(not demo_files_closed() and t_allowed(import_rows('places', '[{"key": "REAL", "name": "A real school"}]', true)) and t_allowed(start_load('devices', 10)), 'loads its own files as before');
select switch_hat(p.id) from account_hats h join people p on p.id = h.person_id where h.auth_user_id = auth.uid() and p.level = 3;
select t_ok(pg_temp.store('district-documents', document_upload_path(repeat('c', 64), 'pdf')) = 'stored', 'and stores its own documents');

-- ===== The list of our own files is the same for everyone, holds fingerprints and nothing else, and nobody adds to it =====
reset role;
select t_ok((select string_agg(column_name, ',' order by ordinal_position) from information_schema.columns where table_name = 'made_up_files') = 'sha256,file', 'It has a fingerprint and our file''s name, and no place for a district''s words');
select t_ok(not exists (select 1 from unnest(array['anon', 'authenticated', 'k12_app', 'service_role']) r, unnest(array['insert', 'update', 'delete', 'truncate']) x where has_table_privilege(r, 'made_up_files', x)), 'Only a database update changes it');
