-- 0562: a copy made ahead of time is made inside its own district (2026-12-23).
--
-- Copying a family leave with no notice day places the HR task for it, as a new leave would. A visitor's copy did that
-- inside the visitor's new district. A copy made ahead of time (0554) has no visitor, so the task belonged to no district
-- and the wall refused it: on the live demo no copy was ever ready, and each visitor's was still made while they waited.
-- The district is now named while its rows are copied, whoever the copy is for.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0562: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
do $do$ begin
  perform pg_temp.swap('ops.copy_demo(uuid,uuid)', $x$declare o uuid;$x$, $x$declare o uuid; was text := coalesce(current_setting('k12.org', true), '');$x$);
  perform pg_temp.swap('ops.copy_demo(uuid,uuid)', $x$  perform _clone_org(p_tpl, o, ops.demo_shift(p_tpl));$x$, $x$  perform set_config('k12.org', o::text, true);
  perform _clone_org(p_tpl, o, ops.demo_shift(p_tpl));
  perform set_config('k12.org', was, true);$x$);
  -- A copy that can't be made was tried again every minute, for seconds of work each time. Now it waits half an hour, and
  -- the reason is in the database's log. A visitor still gets a copy made on the spot, with its own error if it fails.
  perform pg_temp.swap('ops.keep_demo_ready()', $x$  perform ops.copy_demo(tpl.id, null);
  return 'made one';$x$, $x$  begin
    perform ops.copy_demo(tpl.id, null);
  exception when others then
    raise warning 'No demo copy was made ahead of time: % (%)', sqlerrm, sqlstate;
    update organizations set copies_paused_until = now() + interval '30 minutes' where id = tpl.id;
    return 'could not make one';
  end;
  return 'made one';$x$);
end $do$;
