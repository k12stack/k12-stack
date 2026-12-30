-- 0873: personnel files. Who sees each kind, that a file can't be read before its opening is written down, that an I-9 or a medical paper stays
-- out, and that nothing is destroyed. Everyone here is made up.
\i stacks/people/tests/hr_group_setup.sql
reset role;
select set_config('k12.sis_key', repeat('k', 40), false);
update organizations set kind = 'district' where id = :'A';
grant select, insert on storage.objects to authenticated;      -- as on Supabase; the policies decide which rows
create function pg_temp.scr(s text, sc text, r text default null) returns text language sql as $$ select shared_screen(s, sc, r)::text $$;
create function pg_temp.why(r jsonb) returns text language sql as $$ select coalesce(r ->> 'reason', 'went') $$;
\set F1 'a0000000-0000-0000-0000-000000000001/00000000-0000-0000-0000-000000000025/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.pdf'
\set F2 'a0000000-0000-0000-0000-000000000001/00000000-0000-0000-0000-000000000025/bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb.jpg'
\set F3 'a0000000-0000-0000-0000-000000000001/00000000-0000-0000-0000-000000000025/cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc.pdf'

-- ===== Kinds =====
set role authenticated; select pg_temp.as_(:'CLERK');
select t_ok(not t_allowed(personnel_kinds_start()) and not t_allowed(personnel_kind_save(null, 'Letter', true, false, false)), 'A clerk doesn''t set who sees what');
select pg_temp.as_(:'MONA');
select t_ok(t_allowed(personnel_kinds_start()) and look('select count(*) from personnel_kinds where keep_years is null') = '6', 'A manager starts with six kinds, and no years are suggested for any of them');
select t_ok(pg_temp.why(personnel_kind_save(null, 'Form I-9', true, false, false)) ~ 'kept apart' and pg_temp.why(personnel_kind_save(null, 'Medical notes', true, false, false)) ~ 'medical file', 'No kind is made for an I-9 or medical papers');
select t_ok(pg_temp.why(personnel_kind_save(null, 'transcript', true, false, false)) ~ 'by that name' and pg_temp.why(personnel_kind_save(null, 'Memo', true, false, false, 200)) ~ '0 to 100', 'A name is used once and the years make sense');
select t_ok(t_allowed(personnel_kind_save(look('select id from personnel_kinds where name = ''Transcript''')::uuid, 'Transcript', true, false, false, 7, 'left')), 'The district sets how long one is kept');
select look('select id from personnel_kinds where name = ''Transcript''') as ktr, look('select id from personnel_kinds where name = ''Letter or award''') as kle, look('select id from personnel_kinds where name = ''Reference''') as kre \gset

-- ===== Putting one in =====
select pg_temp.as_(:'CLERK');
select t_ok(personnel_file_path(:'TINA', repeat('a', 64), 'pdf') ->> 'path' = :'F1' and personnel_file_path(:'TINA', repeat('a', 64), 'pdf') ->> 'bucket' = 'personnel-files', 'The server names the place');
select t_ok(pg_temp.why(personnel_file_path(:'TINA', repeat('a', 64), 'exe')) ~ 'PDF' and not t_allowed(personnel_file_path(:'CLERK', repeat('a', 64), 'pdf')), 'for the files it takes, and never your own file');
select t_ok(pg_temp.why(personnel_file_add(:'TINA', :'ktr', 'College transcript', repeat('a', 64), :'F1', null, true)) ~ 'uploading', 'Nothing is listed until the file is there');
select t_ok(personnel_file_access(:'F1', true), 'The office may put it there');
insert into storage.objects (bucket_id, name, metadata) values ('personnel-files', :'F1', '{"size":204800}');
select pg_temp.as_(:'TINA');
select t_ok(not personnel_file_access(:'F1', true) and not personnel_file_access(:'F1', false), 'and nobody else may');
reset role; insert into storage.objects (bucket_id, name, metadata) values ('personnel-files', :'F2', '{"size":90000}'), ('personnel-files', :'F3', '{"size":5000}'); set role authenticated;
select pg_temp.as_(:'CLERK');
select t_ok(pg_temp.why(personnel_file_add(:'TINA', :'ktr', 'Copy of green card', repeat('a', 64), :'F1', null, true)) ~ 'I-9 forms' and pg_temp.why(personnel_file_add(:'TINA', :'ktr', 'Doctor''s note', repeat('a', 64), :'F1', null, true)) ~ 'medical file', 'A title that reads like an I-9 paper or a medical one is turned away');
select t_ok(pg_temp.why(personnel_file_add(:'TINA', :'ktr', 'College transcript', repeat('a', 64), :'F1', null, false)) ~ 'kept apart', 'and whoever files it says it is neither');
select t_ok(pg_temp.why(personnel_file_add(:'TINA', :'kre', 'Reference letter', repeat('c', 64), :'F3', null, true)) ~ 'managers', 'A clerk doesn''t file what only managers see');
select t_ok(t_allowed(personnel_file_add(:'TINA', :'ktr', 'College transcript', repeat('a', 64), :'F1', '2019-05-20', true)) and pg_temp.why(personnel_file_add(:'TINA', :'ktr', 'Again', repeat('a', 64), :'F1', null, true)) ~ 'already', 'A document goes in once');
select t_ok(t_allowed(personnel_file_add(:'TINA', :'kle', 'Teacher of the month', repeat('b', 64), :'F2', null, true)), 'and a letter');
select pg_temp.as_(:'MONA'); select t_ok(t_allowed(personnel_file_add(:'TINA', :'kre', 'Reference from Sample Valley', repeat('c', 64), :'F3', null, true)), 'A manager files a reference');
select look('select id from personnel_documents where title = ''College transcript''') as d1, look('select id from personnel_documents where title = ''Teacher of the month''') as d2, look('select id from personnel_documents where title like ''Reference%''') as d3 \gset
select t_ok(look('select bytes from personnel_documents where title = ''College transcript''') = '204800', 'Its size is known');

-- ===== Opening one =====
select pg_temp.as_(:'TINA');
select t_ok(pg_temp.scr('campus', 'My papers') ~ 'College transcript' and pg_temp.scr('campus', 'My papers') !~ 'Reference from', 'She sees her own file, without what her district keeps to its managers');
select t_ok(not personnel_file_access(:'F1', false), 'The file can''t be read before the opening is written down');
select t_ok((select count(*) = 0 from storage.objects where bucket_id = 'personnel-files'), 'The store shows her nothing');
select t_ok(personnel_file_open(:'d1') ->> 'path' = :'F1', 'Opening it writes it down');
select t_ok(personnel_file_access(:'F1', false) and (select count(*) = 1 from storage.objects where bucket_id = 'personnel-files'), 'and then it can be read, that one and no other');
select t_ok(not t_allowed(personnel_file_open(:'d3')) and not personnel_file_access(:'F3', false), 'What she may not see doesn''t open');
select pg_temp.as_(:'PRIN');
select t_ok(pg_temp.scr('campus', 'My papers') ~ 'Tina Teacher: Teacher of the month' and pg_temp.scr('campus', 'My papers') !~ 'College transcript', 'Her principal sees only the kinds shown to supervisors');
select t_ok(t_allowed(personnel_file_open(:'d2')) and not t_allowed(personnel_file_open(:'d1')) and not t_allowed(shared_screen('hr', 'Personnel files')), 'and opens only those');
select pg_temp.as_(:'NED');
select t_ok(pg_temp.scr('campus', 'My papers') !~ 'Tina' and not t_allowed(personnel_file_open(:'d2')), 'Another teacher sees nothing');
select pg_temp.as_(:'CLERK');
select t_ok(pg_temp.scr('hr', 'Personnel files', :'TINA') ~ 'College transcript' and pg_temp.scr('hr', 'Personnel files', :'TINA') !~ 'Reference from' and not t_allowed(personnel_file_open(:'d3')), 'A clerk doesn''t see what only managers do');
select t_ok(pg_temp.scr('hr', 'Personnel files', :'TINA') ~ 'Last opened' and pg_temp.scr('hr', 'Personnel files', :'TINA') ~ 'Tina Teacher, ', 'The file says who opened it last');
select t_ok(pg_temp.scr('hr', 'Personnel files', :'CLERK') ~ 'on My papers', 'Your own file isn''t worked on there');
reset role;
select t_ok((select count(*) = 2 from hr_file_opens where what = 'Personnel file' and did = 'Opened') and exists (select 1 from audit_log where action = 'people.file.open' and outcome = 'Allowed'), 'Each opening is in the log');

-- ===== Taking one out, and how long =====
set role authenticated; select pg_temp.as_(:'CLERK');
select t_ok(not t_allowed(personnel_file_take_out(:'d2', 'Wrong person')), 'A clerk doesn''t take one out');
select pg_temp.as_(:'MONA');
select t_ok(pg_temp.why(personnel_file_take_out(:'d2', '')) ~ 'why' and t_allowed(personnel_file_take_out(:'d2', 'It was for someone else')), 'A manager does, with a reason');
select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(personnel_file_open(:'d2')) and pg_temp.scr('campus', 'My papers') !~ 'Teacher of the month', 'Nobody opens it from then on');
reset role;
select t_ok(exists (select 1 from storage.objects where name = :'F2') and (select out_why = 'It was for someone else' from personnel_documents where id = :'d2'), 'and it is not destroyed');
update hr_employees set status = 'Terminated', last_day = '2027-06-30' where person = :'TINA';
select t_ok((select _personnel_keep(d, k) = '2034-06-30' from personnel_documents d join personnel_kinds k on k.id = d.kind where d.id = :'d1') and (select _personnel_keep(d, k) is null from personnel_documents d join personnel_kinds k on k.id = d.kind where d.id = :'d3'), 'The date to keep it until is the district''s own number, or none');
select t_ok(not has_table_privilege('authenticated', 'personnel_documents', 'select'), 'No screen reads the table');
select t_ok((select file_size_limit = 10485760 and not public from storage.buckets where id = 'personnel-files'), 'Files are private and at most 10 MB');
