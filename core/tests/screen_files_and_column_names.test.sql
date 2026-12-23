-- 0564: a screen's list leaves only through log_list_download or export_list, and the app is told which column names we know.
-- Run: core/tests/run.sh core/tests/screen_files_and_column_names.test.sql
select t_ok(to_regprocedure('note_screen_export(text, text, int)') is null, 'The wizard''s own way out of a screen is gone');

-- A screen nobody cleared is refused, one that does not exist yet included, and nothing is written for it
select t_ok(not _list_download_offered(s, v), s || '/' || v || ' is refused')
  from (values ('student_records', 'Students'), ('hr', 'People'), ('campus', 'Staff'), ('learning', 'Gradebook'), ('student_records', 'A screen added later'), ('a_new_stack', 'Overview'), (null, 'Work orders')) x(s, v);

select t_ok(has_function_privilege('authenticated', 'known_headers()', 'execute') and not has_function_privilege('anon', 'known_headers()', 'execute'),
  'Someone signed in may ask which column names K12 Stack knows');
select known_headers() as k \gset
select t_ok(jsonb_array_length(:'k'::jsonb -> 'names') > 900 and :'k'::jsonb -> 'names' ? 'room number' and :'k'::jsonb -> 'names' ? 'student name', 'It lists our own names and other programs''');
select t_ok(not exists (select 1 from jsonb_array_elements_text(:'k'::jsonb -> 'names') n where n <> _norm_header(n) or n ~ '\d{4}' and n !~ '^railroad'), 'Each is words, as match_file reads them');
select t_ok(not exists (select 1 from jsonb_array_elements_text(:'k'::jsonb -> 'parts') p where not :'k'::jsonb -> 'names' ? p), 'and each part is one of the names');
-- It reads our own lists only, never a district's saved matches
select t_ok(prosrc !~ 'setup_matches|current_', 'It gives nothing of a district''s') from pg_proc where oid = 'known_headers()'::regprocedure;
