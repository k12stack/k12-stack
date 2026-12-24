-- The made-up class list shows someone who leaves, every time (2026-12-24)
--
-- "Try it with a made-up list" (0690) takes one student out of a class and puts them in a new club, which is a copy of the first class. It took
-- whoever came first by id, and ids are random. When that student's class was the same course as the club, it was rightly shown as a move, so
-- about one list in eight had nobody leaving. It now takes someone from another course. Only the sample list changes; a real list is read as before.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'sample class list: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

select pg_temp.swap('try_sample_class_lists()', $x$and e.data ->> 'role' = 'student' order by e.source_id limit 1;$x$,
  $x$and e.data ->> 'role' = 'student'
    and not exists (select 1 from roster_rows c where c.pull = p and c.kind = 'class' and c.source_id = e.data ->> 'classSourcedId' and c.data ->> 'courseSourcedId' = k.data ->> 'courseSourcedId') order by e.source_id limit 1;$x$);

select _hand_functions_to_app();
