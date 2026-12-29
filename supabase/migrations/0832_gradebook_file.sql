-- 0832: a teacher downloads the class's gradebook as a spreadsheet file (rivals audit, December 2026).
-- One row for each student: the name, the student number, the average, the letter when the district uses letters, the missing work, then one
-- column for each posted assignment. A score is what counts, after the late rule. Work with no grade yet says what is happening, never zero.
-- For the class's own teachers and for the campus leaders who may read the gradebook already; a substitute reads it on the screen only.
-- The district's switch for downloading lists turns this off too, and each file is written to the audit log and the export log.
-- Space: one line in the export log for each file. No table, no column, no timed job.
-- Checks: stacks/learning/tests/gradebook_file.test.sql.
create function gradebook_file(p_class uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare g jsonb; me uuid := current_person_id(); letters boolean; head text; lines text[]; n int; tz text := _tz();
begin
  if not coalesce((_setting('list_downloads_on') #>> '{}')::boolean, false) then return refuse('learning.gradebook.file', 'Your district has turned off downloading lists.', p_class::text); end if;
  if _teaches(p_class) and not exists (select 1 from class_staff s where s.class = p_class and s.person = me and s.role in ('teacher', 'co_teacher') and s.starts_on <= current_date and (s.ends_on is null or s.ends_on >= current_date)) then
    return refuse('learning.gradebook.file', 'A substitute reads the gradebook on the screen. The class''s own teacher downloads it.', p_class::text); end if;
  g := _class_gradebook_body(p_class);
  if not (g ->> 'allowed')::boolean then return refuse('learning.gradebook.file', g ->> 'reason', p_class::text); end if;
  n := jsonb_array_length(g -> 'students');
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'Nobody is in this class yet.'); end if;
  letters := g ->> 'letters' is not null;
  head := 'Student,Student number,Average' || case when letters then ',Letter' else '' end || ',Missing work' || coalesce((select string_agg(',' || _cell_text((a ->> 'title') || ' (' || concat_ws(', ', a ->> 'category',
      case when a ->> 'points' is null then 'not scored' else trim_scale((a ->> 'points')::numeric) || ' points' end, 'due ' || to_char((a ->> 'due_at')::timestamptz at time zone tz, 'FMMon FMDD')) || ')'), '' order by o)
    from jsonb_array_elements(g -> 'assignments') with ordinality z(a, o) where a ->> 'status' <> 'draft'), '');
  select array_agg(concat_ws(',', _cell_text(s ->> 'name'), _cell_text(coalesce(s ->> 'local_id', '')), coalesce(s ->> 'average', '')) || case when letters then ',' || _cell_text(coalesce(s ->> 'letter', '')) else '' end || ',' || coalesce(s ->> 'missing', '0')
      || coalesce((select string_agg(',' || case when w is null then case when (a ->> 'only_some')::boolean then 'Not for them' else '' end
          when w ->> 'state' = 'graded' and w ->> 'score' is not null then trim_scale(coalesce(w ->> 'counts', w ->> 'score')::numeric)::text
          else case w ->> 'state' when 'graded' then 'Graded' when 'excused' then 'Excused' when 'missing' then 'Missing' when 'submitted' then 'Turned in' when 'submitted_late' then 'Turned in late'
            when 'returned' then 'Returned' when 'not_graded' then 'Not graded yet' else '' end end, '' order by o)
        from jsonb_array_elements(g -> 'assignments') with ordinality z(a, o) cross join lateral (select s -> 'work' -> (a ->> 'id') as w) x where a ->> 'status' <> 'draft'), '') order by so)
    into lines from jsonb_array_elements(g -> 'students') with ordinality y(s, so);
  insert into export_log (feed, title, by_, rows_, private_columns) values ('screen', 'Teaching and Learning: Gradebook', me, n, '{names students}');
  perform write_audit('learning.gradebook.file', 'Allowed', format('class %s: %s students, as a file', p_class, n));
  return jsonb_build_object('allowed', true, 'rows', n, 'name', regexp_replace(lower('gradebook-' || _hire_strip(g -> 'class' ->> 'name') || '-' || to_char(_access_today(), 'YYYY-MM-DD')), '[^a-z0-9]+', '-', 'g') || '.csv',
    'text', chr(65279) || _csv_file(head, lines));   -- the mark that has a spreadsheet read accents right
end $$;
revoke all on function gradebook_file(uuid) from public, anon, authenticated;
grant execute on function gradebook_file(uuid) to authenticated;
select _hand_functions_to_app();
