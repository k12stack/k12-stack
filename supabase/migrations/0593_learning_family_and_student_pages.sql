-- What a student and a family see of all this, on the website and the phone (2026-12-23). These screens are described here
-- once and drawn by both (0553). The student's own work page is each one's own.
-- Work order: docs/work-orders/2026-12-23-everyday-grading.md

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'everyday grading: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

select pg_temp.swap('_fs_state(text)', $x$when 'not_graded' then array['Not graded yet', null]$x$, $x$when 'not_graded' then array['Not graded yet', null] when 'not_open' then array['Not open yet', null]$x$);

-- "18 of 20", or "14 of 20 after 20% off for lateness", and whether it is one of the scores left out
create function _fs_score(p_score numeric, p_points numeric, p_counts numeric, p_late numeric) returns text language sql stable set search_path = public as $$
  select _fs_num(case when coalesce(p_late, 0) > 0 then p_counts else p_score end) || case when p_points is not null then ' of ' || _fs_num(p_points) else '' end
$$;
create function _fs_late(p_score numeric, p_late numeric) returns text language sql stable set search_path = public as $$
  select case when p_late > 0 then format('%s before %s%% off for lateness', _fs_num(p_score), _fs_num(p_late)) end
$$;
select pg_temp.swap('_fs_work(jsonb,boolean)', $x$_fs_num((w ->> 'score')::numeric) || case when w ->> 'points' is not null then ' of ' || _fs_num((w ->> 'points')::numeric) else '' end end$x$,
  $x$_fs_score((w ->> 'score')::numeric, (w ->> 'points')::numeric, (w ->> 'counts')::numeric, (w ->> 'late_percent')::numeric) end$x$);
select pg_temp.swap('_fs_work(jsonb,boolean)', $x$else 'No due date' end),$x$, $x$else 'No due date' end, _fs_late((w ->> 'score')::numeric, (w ->> 'late_percent')::numeric), case when (w ->> 'dropped')::boolean then 'Left out of the average' end),$x$);

select pg_temp.swap('_fs_classes(jsonb,numeric)', $x$coalesce(_fs_num((c ->> 'average')::numeric), 'None yet')$x$, $x$coalesce(_fs_num((c ->> 'average')::numeric) || coalesce(' ' || (c ->> 'letter'), ''), 'None yet')$x$);

select pg_temp.swap('_fs_work_page(jsonb)', $x$else _fs_num((g ->> 'score')::numeric) || coalesce(' of ' || _fs_num((a ->> 'points')::numeric), '') end,$x$,
  $x$else _fs_score((g ->> 'score')::numeric, (a ->> 'points')::numeric, (g ->> 'counts')::numeric, (g ->> 'late_percent')::numeric) end,
      'facts', jsonb_build_array(jsonb_build_array('Before lateness', case when (g ->> 'late_percent')::numeric > 0 then _fs_late((g ->> 'score')::numeric, (g ->> 'late_percent')::numeric) end), jsonb_build_array('In the average', case when (g ->> 'dropped')::boolean then 'Left out, as one of the lowest' end)),$x$);
select pg_temp.swap('_fs_work_page(jsonb)', $x$'detail', _fs_time((c ->> 'at')::timestamptz), 'body', c ->> 'body'))$x$,
  $x$'detail', _fs_time((c ->> 'at')::timestamptz), 'body', c ->> 'body', 'files', case when c -> 'audio' is not null and c -> 'audio' <> 'null'::jsonb then
      _fs_files(jsonb_build_array((c -> 'audio') || jsonb_build_object('name', format('Listen, %s:%s', (c ->> 'seconds')::int / 60, lpad(((c ->> 'seconds')::int % 60)::text, 2, '0')) || '.' || (c -> 'audio' ->> 'ext')))) end))$x$);
-- A family opens the pages the teacher marked in a page of their own, drawn over the student's file
select pg_temp.swap('_fs_work_page(jsonb)', $x$  return jsonb_build_object('title', a ->> 'title',$x$, $x$  if d ->> 'viewer' = 'family' and (jsonb_array_length(coalesce(d -> 'marks', '[]')) > 0 or exists (select 1 from jsonb_array_elements(coalesce(d -> 'comments', '[]')) c where c ->> 'x' is not null)) then
    s := s || jsonb_build_array(_gc_sec('On the page', jsonb_build_array(_gc_row(jsonb_build_object('id', 'marks', 'title', 'See what the teacher marked', 'detail', 'The pages, with the teacher''s drawing and comments on them', 'open', jsonb_build_object('screen', 'Marked work', 'ref', a ->> 'id'))))));
  end if;
  return jsonb_build_object('title', a ->> 'title',$x$);

-- A class page says what waits, and why. Its work opens (it never did: the row looked for the work's id in the wrong place)
select pg_temp.swap('_fs_class_page(jsonb,jsonb)', $x$        'open', case when i ->> 'kind' in ('work', 'quiz') and i ->> 'assignment' is not null then jsonb_build_object('screen', 'Work', 'ref', i ->> 'assignment') end))$x$,
  $x$        'status', case when i -> 'waits' <> 'null'::jsonb then 'Not open yet' when (i ->> 'done')::boolean then 'Done' when i ->> 'kind' = 'work' then (_fs_state(i -> 'work' ->> 'state'))[1] end,
        'tone', case when i -> 'waits' <> 'null'::jsonb then null when (i ->> 'done')::boolean then 'ok' when i ->> 'kind' = 'work' then (_fs_state(i -> 'work' ->> 'state'))[2] end, 'detail', i -> 'waits' ->> 'reason',
        'actions', case when d ->> 'viewer' = 'student' and i ->> 'kind' in ('page', 'material') and i -> 'waits' = 'null'::jsonb then
            jsonb_build_array(_gc_a('done', case when (i ->> 'done')::boolean then 'Not done yet' else 'Mark as done' end, 'mark_item_done', jsonb_build_object('p_item', i ->> 'id', 'p_done', not (i ->> 'done')::boolean), '[]', jsonb_build_object('done', case when (i ->> 'done')::boolean then 'Changed.' else 'Marked as done.' end))) end,
        'open', case when i ->> 'kind' = 'work' and i -> 'waits' = 'null'::jsonb then jsonb_build_object('screen', 'Work', 'ref', i -> 'work' ->> 'id') end))$x$);
select pg_temp.swap('_fs_class_page(jsonb,jsonb)', $x$_gc_tile('Average', coalesce(_fs_num((c ->> 'average')::numeric), 'None yet'))$x$, $x$_gc_tile('Average', coalesce(_fs_num((c ->> 'average')::numeric) || coalesce(' ' || (c ->> 'letter'), ''), 'None yet'))$x$);
select pg_temp.swap('_fs_class_page(jsonb,jsonb)', $x$'No work yet.'));$x$, $x$'No work yet.', jsonb_strip_nulls(jsonb_build_object('footer', (select 'The average leaves out the lowest: ' || string_agg((k ->> 'count') || ' in ' || (k ->> 'category'), ', ') || '.' from jsonb_array_elements(case when jsonb_typeof(c -> 'leaves_out') = 'array' then c -> 'leaves_out' else '[]' end) k)))));$x$);

revoke all on function _fs_score(numeric, numeric, numeric, numeric), _fs_late(numeric, numeric) from public, anon, authenticated;
select _hand_functions_to_app();
