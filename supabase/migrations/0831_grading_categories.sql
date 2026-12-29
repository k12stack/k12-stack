-- 0831: a class's grading categories and weights, on screen (rivals audit, December 2026).
-- Every class was made with Daily work 40 and Assessments 60 and nothing could change them, though 0076 said the teacher could. A class made
-- from a published schedule had none at all, so none of its grades were in any average.
-- Teacher    names the categories, sets the weights (they add up to 100), and takes one out by saying where its work goes. The averages, the
--            grading period's grade, report cards, eligibility, Falling behind and what goes to a student system all read these rows already.
--            Grades already posted stay until the teacher posts again.
-- District   the categories a new class starts with, and a switch that makes them everyone's: then a teacher can only take the district's.
-- Copies     a class with no work of its own takes the whole set of the class it is copied from, so the weights still add up to 100.
-- Space: two settings for each district. No new table, no timed job.
-- For counsel or the board: a grading policy may set these by campus or grade; this holds one set for the district.
-- Checks: stacks/learning/tests/grading_categories.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0831: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, s.k, s.v::jsonb, 'District grading policy (local policy EIA/EIE).', 'Teaching and Learning', s.l, s.d, s.t, 'department:curriculum_instruction', null, null
  from organizations o cross join (values
  ('lms_categories', '"Daily work 40, Assessments 60"', 'Grading categories a new class starts with', 'Write each category and its percent of the average, adding up to 100: Daily work 40, Assessments 60. Classes that already exist keep theirs.', 'text'),
  ('lms_categories_locked', 'false', 'Every class uses the district''s categories', 'Yes means a teacher can''t change the names or the percents. A class that has its own keeps them until its teacher presses Use the district''s categories.', 'boolean')
  ) s(k, v, l, d, t) on conflict do nothing;

-- 'Daily work 40, Assessments 60' as [{name, weight}]. Null when it can't be read or doesn't add up to 100.
create function _category_list(p text) returns jsonb language sql immutable set search_path = public, pg_temp as $$
  with x as (select n, regexp_match(trim(part), '^(.*\S)\s+([0-9]{1,3}(?:\.[0-9]{1,2})?)\s*%?$') m from regexp_split_to_table(coalesce(p, ''), '\s*,\s*') with ordinality e(part, n))
  select case when count(*) between 1 and 12 and bool_and(m is not null and length(m[1]) <= 60) and sum(m[2]::numeric) = 100 and count(distinct lower(m[1])) = count(*)
              then jsonb_agg(jsonb_build_object('name', m[1], 'weight', m[2]::numeric) order by n) end from x $$;
create function _district_categories() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(_category_list(_setting('lms_categories') #>> '{}'), '[{"name": "Daily work", "weight": 40}, {"name": "Assessments", "weight": 60}]') $$;
-- What a class starts with. A class that has any category keeps what it has.
create function _start_categories(p_class uuid) returns void language sql security definer set search_path = public as $$
  insert into grading_categories (class, name, weight) select p_class, k ->> 'name', (k ->> 'weight')::numeric from jsonb_array_elements(_district_categories()) k
   where not exists (select 1 from grading_categories g where g.class = p_class) on conflict do nothing $$;

do $do$ begin
  perform pg_temp.swap('set_setting(text,jsonb)', $x$  if why is null and p_key = 'lms_letter_scale' then$x$, $x$  if why is null and p_key = 'lms_categories' then
    p_value := to_jsonb(trim(p_value #>> '{}'));
    if _category_list(p_value #>> '{}') is null then why := 'Write each category and its percent, adding up to 100. For example: Daily work 40, Assessments 60.'; end if;
  end if;
  if why is null and p_key = 'lms_letter_scale' then$x$);
  perform pg_temp.swap('save_class(text,text,text,text,text,text,text)', $x$  insert into grading_categories (class, name, weight) values (cid, 'Daily work', 40), (cid, 'Assessments', 60) on conflict do nothing;$x$, $x$  perform _start_categories(cid);$x$);
  perform pg_temp.swap('learning_on_schedule_published(bigint)', $x$    update class_staff set ends_on = current_date where class = cls and role = 'teacher'$x$, $x$    perform _start_categories(cls);
    update class_staff set ends_on = current_date where class = cls and role = 'teacher'$x$);
end $do$;
-- The same in the class lists a student system sends (two places in one statement, so both change at once)
do $do$
declare def text := replace(pg_get_functiondef('_roster_apply(uuid)'::regprocedure), E'\r', ''); was text := def;
begin
  def := replace(def, 'insert into grading_categories (class, name, weight) select c.class, k.n, k.w from (', 'perform _start_categories(c.class) from (');
  def := replace(def, $x$) c,
    (values ('Daily work', 40), ('Assessments', 60)) k(n, w) on conflict do nothing;$x$, ') c;');
  if def ~ 'grading_categories' or def = was then raise exception '0831: _roster_apply changed; update this migration'; end if;
  execute def;
end $do$;
-- Classes made from a schedule before today
insert into grading_categories (org_id, class, name, weight) select c.org_id, c.id, k.n, k.w from classes c cross join (values ('Daily work', 40), ('Assessments', 60)) k(n, w)
 where not exists (select 1 from grading_categories g where g.class = c.id) on conflict do nothing;

-- ---------------------------------------------------------------- the teacher's screen
create function class_categories(p_class uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare locked boolean := coalesce((_setting('lms_categories_locked') #>> '{}')::boolean, false) and not exists (select 1 from classes where id = p_class and status = 'district'); mine jsonb; theirs jsonb := _district_categories();
begin
  if not _teaches(p_class) then return refuse('learning.category.save', 'Only the class''s teachers change how it is graded.', p_class::text); end if;
  select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name, 'weight', trim_scale(g.weight), 'drop', g.drop_lowest, 'work', (select count(*) from assignments a where a.category = g.id)) order by g.weight desc, g.name), '[]')
    into mine from grading_categories g where g.class = p_class;
  return jsonb_build_object('allowed', true, 'locked', locked, 'categories', mine, 'district', theirs, 'total', (select coalesce(trim_scale(sum((x ->> 'weight')::numeric)), 0) from jsonb_array_elements(mine) x),
    'same', (select coalesce(jsonb_agg(jsonb_build_object('n', lower(x ->> 'name'), 'w', (x ->> 'weight')::numeric) order by lower(x ->> 'name')), '[]') from jsonb_array_elements(mine) x)
          = (select jsonb_agg(jsonb_build_object('n', lower(x ->> 'name'), 'w', (x ->> 'weight')::numeric) order by lower(x ->> 'name')) from jsonb_array_elements(theirs) x),
    'no_category', (select count(*) from assignments where class = p_class and category is null and points > 0));
end $$;

-- The whole set at once: [{id?, name, weight, drop?}]. A category left out is taken away, and its work goes to p_move_to, one of the new
-- names. No set at all means the district's own, which is the only change a teacher makes while the district holds them.
create function save_categories(p_class uuid, p_categories jsonb default null, p_move_to text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare now_ jsonb := class_categories(p_class); want jsonb; k jsonb; total numeric; gone record; to_ uuid; before_ jsonb; n int; name_ text;
begin
  if not (now_ ->> 'allowed')::boolean then return now_; end if;
  if p_categories is null then
    want := (select jsonb_agg(d || jsonb_strip_nulls(jsonb_build_object('id', m ->> 'id', 'drop', m -> 'drop')) order by o)
               from jsonb_array_elements(now_ -> 'district') with ordinality z(d, o) left join lateral (select x m from jsonb_array_elements(now_ -> 'categories') x where lower(x ->> 'name') = lower(d ->> 'name') limit 1) y on true);
  elsif (now_ ->> 'locked')::boolean then return refuse('learning.category.save', 'Your district sets the categories and their percents for every class.', p_class::text);
  else want := p_categories; end if;
  if jsonb_typeof(want) is distinct from 'array' or jsonb_array_length(want) not between 1 and 12 then return jsonb_build_object('allowed', false, 'reason', 'A class has 1 to 12 categories.'); end if;
  for k in select * from jsonb_array_elements(want) loop
    name_ := trim(coalesce(k ->> 'name', ''));
    if name_ = '' or length(name_) > 60 then return jsonb_build_object('allowed', false, 'reason', 'Give each category a name of up to 60 letters.'); end if;
    if coalesce(k ->> 'weight', '') !~ '^[0-9]{1,3}(\.[0-9]{1,2})?$' then return jsonb_build_object('allowed', false, 'reason', format('Give %s a percent from 0 to 100.', name_)); end if;
    if coalesce(k ->> 'drop', '0') !~ '^([0-9]|10)$' then return jsonb_build_object('allowed', false, 'reason', 'Leave out 0 to 10 scores.'); end if;
    if k ->> 'id' is not null and not exists (select 1 from jsonb_array_elements(now_ -> 'categories') x where x ->> 'id' = k ->> 'id') then return jsonb_build_object('allowed', false, 'reason', 'That category isn''t in this class any more. Open the list again.'); end if;
  end loop;
  select sum((x ->> 'weight')::numeric), count(distinct lower(trim(x ->> 'name'))) into total, n from jsonb_array_elements(want) x;
  if n <> jsonb_array_length(want) then return jsonb_build_object('allowed', false, 'reason', 'Two categories have the same name.'); end if;
  if total <> 100 then return jsonb_build_object('allowed', false, 'reason', format('The percents add up to %s. Make them add up to 100.', trim_scale(total))); end if;
  select string_agg(x ->> 'name', ', ') as names, sum((x ->> 'work')::int) as work into gone from jsonb_array_elements(now_ -> 'categories') x
   where not exists (select 1 from jsonb_array_elements(want) w where w ->> 'id' = x ->> 'id');
  if gone.work > 0 and not exists (select 1 from jsonb_array_elements(want) w where lower(trim(w ->> 'name')) = lower(trim(p_move_to))) then
    return jsonb_build_object('allowed', false, 'choose', true, 'names', gone.names, 'reason', format('%s has work in it. Choose the category that work goes to.', gone.names)); end if;
  before_ := (select jsonb_object_agg(e.student, coalesce(_class_average(p_class, e.student, false), -1)) from class_enrollments e where e.class = p_class);
  update grading_categories set name = id::text where class = p_class;   -- so two can trade names
  for k in select * from jsonb_array_elements(want) loop
    if k ->> 'id' is null then insert into grading_categories (class, name, weight, drop_lowest) values (p_class, trim(k ->> 'name'), (k ->> 'weight')::numeric, coalesce((k ->> 'drop')::int, 0));
    else update grading_categories set name = trim(k ->> 'name'), weight = (k ->> 'weight')::numeric, drop_lowest = coalesce((k ->> 'drop')::int, drop_lowest) where id = (k ->> 'id')::uuid and class = p_class; end if;
  end loop;
  if gone.names is not null then
    select id into to_ from grading_categories where class = p_class and lower(name) = lower(trim(p_move_to));
    update assignments set category = to_ where class = p_class and category in (select id from grading_categories where class = p_class and name = id::text);
    delete from grading_categories where class = p_class and name = id::text;
  end if;
  select count(*) into n from class_enrollments e where e.class = p_class and coalesce((before_ ->> e.student::text)::numeric, -1) <> coalesce(_class_average(p_class, e.student, false), -1);
  perform write_audit('learning.category.save', 'Allowed', format('class %s: %s, was %s; %s averages changed', p_class,
    (select string_agg(format('%s %s', name, trim_scale(weight)), ', ' order by weight desc, name) from grading_categories where class = p_class),
    (select string_agg(format('%s %s', x ->> 'name', x ->> 'weight'), ', ') from jsonb_array_elements(now_ -> 'categories') x), n));
  return jsonb_build_object('allowed', true, 'changed', n);
exception when sqlstate 'P0001' then return refuse('learning.category.save', sqlerrm, p_class::text);
end $$;

-- ---------------------------------------------------------------- copying keeps the weights at 100
-- A class with no work of its own takes the other class's whole set. Otherwise a copied piece goes to the category of the same name, or to
-- none, which the teacher is told: one more category would push everyone else's weight down.
create function _take_categories(p_from uuid, p_to uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from assignments where class = p_to) or not exists (select 1 from grading_categories where class = p_from) then return; end if;
  if coalesce((_setting('lms_categories_locked') #>> '{}')::boolean, false) then
    update grading_categories t set drop_lowest = f.drop_lowest from grading_categories f where f.class = p_from and t.class = p_to and lower(t.name) = lower(f.name); return; end if;
  delete from grading_categories where class = p_to;
  insert into grading_categories (class, name, weight, drop_lowest) select p_to, name, weight, drop_lowest from grading_categories where class = p_from;
end $$;
create or replace function _category_for_copy(p_from uuid, p_to uuid) returns uuid language sql security definer set search_path = public as $$
  select _category_like(p_to, g.name) from grading_categories g where g.id = p_from $$;
do $do$ begin
  perform pg_temp.swap('copy_class(uuid,uuid,integer)', $x$  update classes set intro = coalesce(intro, src.intro) where id = p_to;$x$, $x$  update classes set intro = coalesce(intro, src.intro) where id = p_to;
  perform _take_categories(p_from, p_to);$x$);
  perform pg_temp.swap('copy_class(uuid,uuid,integer)', $x$'left_out', lost, 'off_days'$x$, $x$'left_out', lost, 'no_category', (select count(*) from assignments n join assignments o on n.source_id = 'copy:' || o.id where n.class = p_to and n.created_at = now() and n.category is null and o.category is not null), 'off_days'$x$);
end $do$;

revoke all on function _category_list(text), _district_categories(), _start_categories(uuid), _take_categories(uuid, uuid), _category_for_copy(uuid, uuid), class_categories(uuid), save_categories(uuid, jsonb, text) from public, anon, authenticated;
grant execute on function class_categories(uuid), save_categories(uuid, jsonb, text) to authenticated;
select _hand_functions_to_app();
