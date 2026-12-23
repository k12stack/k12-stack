-- 0547: the phone's screens catch up with stacks used on their own (0532 to 0534). The phone draws the Board, Communications
-- and Public Information screens from these readers, so the words and fields the website gained are added here.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'phone screens: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- Who a message can go to here: a class's families only where there are classes
create function _gc_kinds_here() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(k order by n), '[]') from jsonb_array_elements(_gc_kinds()) with ordinality x(k, n)
   where k ->> 'value' <> 'guardians_class' or _stack_on('learning') or exists (select 1 from classes) $$;
create function _gc_families_say() returns text language sql stable security definer set search_path = public as $$
  -- (the Superintendent reads families only after the record notice, so nothing is said to them about an empty list)
  select case when coalesce(current_level(), 0) <> 5 and not exists (select 1 from student_guardians where active) then
    ' No family is on file yet. A principal or campus office loads Students, then Parents and guardians, on Import. It is the one list every stack uses, so it is never loaded twice.' else '' end $$;
revoke all on function _gc_kinds_here(), _gc_families_say() from public, anon, authenticated;

do $do$
begin
  -- An agenda item that came from another program keeps its name and number, and the Board's answer goes out with it
  perform pg_temp.swap('_gc_item_fields(jsonb)', $x$'{"arg": "p_fields.background", "blank": "empty"}'))$x$, $x$'{"arg": "p_fields.background", "blank": "empty"}'))
    || case when coalesce(i ->> 'source_kind', 'outside') <> 'outside' then '[]'::jsonb else jsonb_build_array(
      _gc_f('their_program', 'Program it came from', 'text', false, i ->> 'source_program', '{"arg": "p_fields.their_program", "blank": "empty", "help": "Leave blank if it started here."}'),
      _gc_f('their_reference', 'That program''s number', 'text', false, i ->> 'source_ref', '{"arg": "p_fields.their_reference", "blank": "empty", "help": "The Board''s answer goes out with it."}')) end$x$);
  perform pg_temp.swap('_gc_item(jsonb,jsonb,boolean,jsonb,jsonb)', $x$when 'budget_amendment' then 'From Finance' end;$x$, $x$when 'budget_amendment' then 'From Finance'
                                  when 'outside' then 'From ' || coalesce(i ->> 'source_program', 'another program') || ' (' || coalesce(i ->> 'source_ref', '') || ')' end;$x$);

  perform pg_temp.swap('_gc_g_meetings(text)', $x$when mn ->> 'status' = 'Draft' then 'DRAFT'$x$, $x$when (mn ->> 'behind')::boolean then 'DRAFT. A motion was recorded after this draft was made, so the draft does not have it. Press Rebuild from the record.'
                      when mn ->> 'status' = 'Draft' then 'DRAFT'$x$);
  perform pg_temp.swap('_gc_compose_action()', '_gc_kinds()', '_gc_kinds_here()');
  perform pg_temp.swap('_gc_c_compose()', '_gc_kinds()', '_gc_kinds_here()');
  perform pg_temp.swap('_gc_c_alerts()', '_gc_kinds()', '_gc_kinds_here()');
  perform pg_temp.swap('_gc_c_compose()', $x$'Write the message, pick who it goes to, then send it from Messages.'$x$, $x$'Write the message, pick who it goes to, then send it from Messages.' || _gc_families_say()$x$);
  perform pg_temp.swap('_gc_c_overview()', $x$this stack never reads a student record.'$x$, $x$this stack never reads a student record.' || _gc_families_say()$x$);

  perform pg_temp.swap('_pp_pi_request(jsonb)', $x$'Closing records what happened. It releases nothing and sends nothing.'$x$, $x$'Closing records what happened. It releases nothing and sends nothing.'
              || case when not coalesce((r ->> 'made_available')::boolean, true) then ' If records were released, first record the step Made available, with the day.' else '' end$x$);
  perform pg_temp.swap('_pp_pi_request(jsonb)', $x$'Entered late', r ->> 'late_entry_reason')))),$x$, $x$'Number in the old log', r ->> 'old_reference', 'Entered late', r ->> 'late_entry_reason')))),$x$);
end $do$;

select _hand_functions_to_app();
