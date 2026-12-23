-- 0564: lists on a screen leave the app one way, and a file's column names are said in our own words (2026-12-23).
--
-- 1. The start-up wizard put its own "Save the lists on this screen as a file" under every list (0543), beside the Download
--    button that was there before (0368). It wrote the file whether the record was kept or not, and it did so on lists that
--    name students and staff. It is gone. One way is left: log_list_download, which refuses every screen nobody cleared, and
--    makes no file without its line in the audit log. A list that names people goes out through export_list, with a reason.
-- 2. match_file is told what a file's columns are called and the pattern of what is under them. A file with no line of column
--    names has a person's row there. So the app now asks which names we know (known_headers), and sends those, or "column 7".

drop function note_screen_export(text, text, int);   -- its past lines in export_log stay

-- The column names K12 Stack knows, from our own sheets and other programs' exports: the same for every district, and
-- nobody's data. `parts` are our own columns' names long enough to be looked for inside a longer one.
create function known_headers() returns jsonb language sql stable security definer set search_path = public as $$
  with ours as (select distinct _norm_header(c ->> 'name') n from import_kinds, jsonb_array_elements(columns) c)
  select jsonb_build_object('names', (select jsonb_agg(n order by n) from (select n from ours union select _norm_header(header) from setup_aliases
      union select unnest(array['name', 'full name', 'first name', 'last name', 'student', 'student name'])) x where n <> ''),
    'parts', (select jsonb_agg(n order by length(n) desc, n) from ours where length(n) >= 5))
$$;
revoke all on function known_headers() from public, anon;
grant execute on function known_headers() to authenticated;
select _hand_functions_to_app();
