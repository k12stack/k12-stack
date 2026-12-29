-- 0785: faults a campus would meet in fees and lunch, teams, classes, materials, coaching and the bus.
-- Fees and lunch (0552): a student who has left and still owes, or whose lunch account is below zero, is found by name; a list of more
-- than 200 says so and goes on; the lunch accounts below zero are a list to open and to download. The office's own campuses only, as
-- before, and every download is written down (0543).
-- Classes: the gradebook tells the teacher whether missing work counts as zero (lms_missing_as_zero) and how many mastery levels the
-- district uses (lms_mastery_levels), so the page can say so and the grade box offers those levels.
-- District materials (0079): the library says who may take a material off the list and who may end a supplemental agreement early, so
-- the screens can offer both. The functions that do it already checked.
-- Coaching (0188): the Overview tells the teacher and the coach whether the district lets the appraiser read a coach's visits, so the
-- screens stop promising what the district's own setting (elevate_coach_visits_to_appraiser) has changed.
-- Functions only: no table, no column, no row, no timed job. Checks: stacks/student/tests/fees_lists.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0785: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ fees and lunch
-- "Showing 201 to 400 of 431", and the row that opens the next 200. A web table and the phone's list both follow a row's link.
create function _fee_more(p_from int, p_shown int, p_total int, p_ref text) returns jsonb language sql immutable security definer set search_path = public as $$
  select case when p_total > p_from + p_shown and p_shown > 0 then jsonb_build_array(_gc_sec('More', jsonb_build_array(_gc_row(jsonb_build_object('id', 'more',
    'title', format('Show the next %s', least(200, p_total - p_from - p_shown)), 'open', jsonb_build_object('screen', 'Fees and lunch', 'ref', p_ref || (p_from + p_shown)))))))
    else '[]'::jsonb end
$$;
create function _fee_shown(p_from int, p_shown int, p_total int) returns text language sql immutable security definer set search_path = public as $$
  select case when p_total > p_shown and p_shown > 0 then format('Showing %s to %s of %s.', p_from + 1, p_from + p_shown, p_total) end
$$;

-- Lunch accounts below zero at the person's own campuses, the most owed first. A student who has left is on it: that is who the office calls.
create function _lunch_below_zero(p_from int) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare scope uuid[] := student_campus_scope(current_person_id()); rows jsonb; n int; owed numeric; shown int;
begin
  select count(*), coalesce(-sum(l.balance), 0) into n, owed from lunch_accounts l join students x on x.id = l.student where l.balance < 0 and x.campus = any (scope);
  select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.last_name || ', ' || z.first_name, 'value', _gc_money(z.balance),
      'detail', concat_ws(' · ', 'Grade ' || z.grade, z.campus, case when z.status <> 'enrolled' then 'No longer enrolled' end, case when z.loaded_as_of is not null then 'Balance sent ' || _gc_when(z.loaded_as_of) end),
      'open', jsonb_build_object('screen', 'Fees and lunch', 'ref', z.id))) order by z.balance, z.last_name, z.first_name, z.id), count(*) into rows, shown
    from (select x.id, x.last_name, x.first_name, x.grade, x.status, r.name campus, l.balance, l.loaded_as_of from lunch_accounts l join students x on x.id = l.student join records r on r.id = x.campus
           where l.balance < 0 and x.campus = any (scope) order by l.balance, x.last_name, x.first_name, x.id offset p_from limit 200) z;
  return jsonb_build_object('title', 'Lunch accounts below zero', 'intro', 'Students at your campuses whose lunch account is below zero, the most owed first. Students who have left are here too.', 'private', true,
    'tiles', jsonb_build_array(_gc_tile('Accounts below zero', n::text), _gc_tile('Owed on them', _gc_money(owed))),
    'actions', case when n > 0 then jsonb_build_array(_gc_a('get', 'Download the list', 'lunch_below_zero_file', '{}', null, '{"kind": "savefile", "done": "The file is ready. It names students, so keep it private."}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('Accounts', rows, 'No lunch account is below zero.', jsonb_build_object('footer',
      concat_ws(' ', _fee_shown(p_from, shown, n), 'K12 Stack doesn''t keep who gets free or reduced-price meals, so a balance here says nothing about it.')))) || _fee_more(p_from, shown, n, 'below-zero/'));
end $$;
revoke all on function _fee_more(int, int, int, text), _fee_shown(int, int, int), _lunch_below_zero(int) from public, anon, authenticated;

-- The same list as a file. It names students, so who took it, when and how many rows is kept with the other lists that go out.
create function lunch_below_zero_file() returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[] := student_campus_scope(current_person_id()); lines text[];
begin
  if not coalesce(has_capability(me, 'sis.fees.manage'), false) then return refuse('sis.fees.list', 'The lunch accounts are kept by the campus office and Student Services.'); end if;
  select array_agg(concat_ws(',', _csv(x.local_id), _csv(x.last_name), _csv(x.first_name), _csv(x.grade), _csv(r.name), case when x.status = 'enrolled' then 'Yes' else 'No' end, l.balance::text,
      coalesce(to_char(l.loaded_as_of at time zone _tz(), 'YYYY-MM-DD HH24:MI'), '')) order by l.balance, x.last_name, x.first_name, x.id) into lines
    from lunch_accounts l join students x on x.id = l.student join records r on r.id = x.campus where l.balance < 0 and x.campus = any (scope);
  if lines is null then return jsonb_build_object('allowed', false, 'reason', 'No lunch account is below zero.'); end if;
  insert into export_log (feed, title, by_, rows_, private_columns) values ('screen', 'Student Records: Lunch accounts below zero', me, cardinality(lines), '{may name people}');
  perform write_audit('core.export', 'Allowed', format('Lunch accounts below zero: %s rows', cardinality(lines)));
  return jsonb_build_object('allowed', true, 'name', 'lunch-accounts-below-zero-' || to_char(_access_today(), 'YYYY-MM-DD') || '.csv',
    'text', _csv_file('student_number,last_name,first_name,grade,campus,enrolled,balance,balance_sent', lines));
end $$;
revoke all on function lunch_below_zero_file() from public, anon;
grant execute on function lunch_below_zero_file() to authenticated;

do $do$ declare f regprocedure := 'student_fees_screen(jsonb)'; begin
  perform pg_temp.swap(f, $x$rows jsonb; done jsonb;$x$, $x$rows jsonb; from_ int := 0; n int; shown int; done jsonb;$x$);
  perform pg_temp.swap(f, $x$  if p_args ->> 'ref' is not null then$x$, $x$  if p_args ->> 'ref' ~ '^below-zero(/[0-9]{1,6})?$' then return _lunch_below_zero(coalesce(nullif(split_part(p_args ->> 'ref', '/', 2), '')::int, 0)); end if;
  if p_args ->> 'ref' ~ '^from/[0-9]{1,6}$' then from_ := case when q = '' then split_part(p_args ->> 'ref', '/', 2)::int else 0 end;
  elsif p_args ->> 'ref' is not null then$x$);
  perform pg_temp.swap(f, $x$'intro', format('Grade %s, %s.', s.grade, (select name from records where id = s.campus))$x$,
    $x$'intro', format('Grade %s, %s.', s.grade, (select name from records where id = s.campus)) || case when s.status <> 'enrolled' then ' No longer enrolled.' else '' end$x$);
  perform pg_temp.swap(f, $x$'detail', format('Grade %s · %s', z.grade, z.campus)$x$,
    $x$'detail', concat_ws(' · ', 'Grade ' || z.grade, z.campus, case when z.status <> 'enrolled' then 'No longer enrolled' end)$x$);
  perform pg_temp.swap(f, $x$'ref', z.id))) order by z.last_name, z.first_name) into rows
    from (select x.id, x.last_name, x.first_name, x.grade, r.name campus,$x$, $x$'ref', z.id))) order by z.last_name, z.first_name, z.id), count(*), max(z.total) into rows, shown, n
    from (select x.id, x.last_name, x.first_name, x.grade, x.status, count(*) over () total, r.name campus,$x$);
  -- someone who has left is found while they owe anything
  perform pg_temp.swap(f, $x$else x.status = 'enrolled' and (lower($x$, $x$else (x.status = 'enrolled' or exists (select 1 from student_charges o where o.student = x.id and o.status = 'Open')
                  or exists (select 1 from lunch_accounts l where l.student = x.id and l.balance < 0)) and (lower($x$);
  perform pg_temp.swap(f, $x$order by x.last_name, x.first_name limit 200) z$x$, $x$order by x.last_name, x.first_name, x.id offset from_ limit 200) z$x$);
  perform pg_temp.swap(f, $x$where l.balance < 0 and x.status = 'enrolled' and x.campus = any (scope))::text, null, 'Find the student to see one')$x$,
    $x$where l.balance < 0 and x.campus = any (scope))::text, null, 'See the list', '{"screen": "Fees and lunch", "ref": "below-zero"}')$x$);
  perform pg_temp.swap(f, $x$else 'No student matches that.' end)));$x$, $x$else 'No student matches that.' end,
      jsonb_build_object('footer', nullif(concat_ws(' ', _fee_shown(from_, shown, n), case when q <> '' and n > shown then 'Type more of the name to find the rest.' end), ''))))
      || case when q = '' then _fee_more(from_, shown, n, 'from/') else '[]'::jsonb end);$x$);
end $do$;

-- ------------------------------------------------------------------ classes
do $do$ begin
  perform pg_temp.swap('_class_gradebook_body(uuid)', $x$    'letters', (select nullif(value$x$,
    $x$    'missing_zero', coalesce((select (value #>> '{}')::boolean from settings where key = 'lms_missing_as_zero'), false),
    'levels', coalesce((select (value #>> '{}')::int from settings where key = 'lms_mastery_levels'), 4),
    'letters', (select nullif(value$x$);
end $do$;

-- ------------------------------------------------------------------ district materials
do $do$ begin
  perform pg_temp.swap('_item_json(curriculum_items)', $x$'can_approve', i.status = 'pending' and _can_approve(i, i.requested_tier))$x$,
    $x$'can_approve', i.status = 'pending' and _can_approve(i, i.requested_tier),
    -- as retire_curriculum_item decides it
    'can_retire', i.status in ('active', 'returned') and case when i.tier = 'personal' then i.owner = current_person_id()
      when i.owner = current_person_id() then has_capability(current_person_id(), 'learning.content.manage') else _can_approve(i, i.tier) end)$x$);
  perform pg_temp.swap('curriculum_library(text,text)', $x$'ends_on', a.ends_on, 'status', a.status,$x$,
    $x$'ends_on', a.ends_on, 'status', a.status, 'can_end', a.status in ('offered', 'active') and a.ends_on >= current_date,$x$);
end $do$;

-- ------------------------------------------------------------------ coaching
do $do$ begin
  perform pg_temp.swap('elevate_home()', $x$'roles', roles, 'target_days', target,$x$,
    $x$'roles', roles, 'target_days', target, 'coach_visits_to_appraiser', coalesce(_setting('elevate_coach_visits_to_appraiser') #>> '{}', 'no') = 'yes',$x$);
end $do$;

select _hand_functions_to_app();
