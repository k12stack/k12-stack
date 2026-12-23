-- 0523: the Planning and Funding Stack, used by itself (work order 2026-12-23, start a district; findings in
-- alone/planning_funding.json).
--
-- What was wrong: a plan already written in a document, the money behind it and the results for each objective could only be
-- typed one line at a time, and an account code was refused with "ask Business and Finance to add it" in a district that does
-- not have Business and Finance here. An approved plan could not leave the screen; printing and downloading one are on the
-- web page itself, from what the person can already read (app/pages/planning.js).
--
-- What is built: four sheets, each row through the function its own screen uses, as the person who sent the file.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'planning alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- With no chart of accounts here, a code is kept with the note as it was typed and marked not checked. With Business and
-- Finance on, nothing changes: a code that is not in the chart is refused.
do $do$ begin
  perform pg_temp.swap('pf_save_funding(uuid,text,numeric,int,text,text,text)', $x$    if acct is null then return refuse($x$, $x$    if acct is null and not _stack_on('finance') then p_note := concat_ws('. ', format('Account %s, as typed, not checked', left(trim(p_account_key), 60)), nullif(trim(p_note), ''));
    elsif acct is null then return refuse($x$);
end $do$;

-- For the sheets a person downloads: the school year of each objective, and the note on each planned amount
do $do$ begin
  perform pg_temp.swap('pf_progress_overview()', $x$'plan_title', p.title, 'unit_name',$x$, $x$'plan_title', p.title, 'school_year', p.school_year, 'unit_name',$x$);
  perform pg_temp.swap('pf_funding_overview()', $x$'fiscal_year', fiscal_year, 'planned', planned) order by plan_title$x$, $x$'fiscal_year', fiscal_year, 'planned', planned, 'note', note) order by plan_title$x$);
end $do$;

-- "2026-2027" and "2026-27" are the same year
create function _pf_year(p_text text) returns text language sql immutable set search_path = public as $$
  select case when trim(p_text) ~ '^[0-9]{4}-[0-9]{4}$' then left(trim(p_text), 5) || right(trim(p_text), 2) else trim(p_text) end
$$;
-- Which plan a row is about: District, or a campus or department by its id, its place key or its name
create function _pf_row_unit(p_for text, out kind text, out unit text) language plpgsql stable security definer set search_path = public as $$
declare n int;
begin
  if lower(trim(p_for)) in ('district', 'the district') then kind := 'District'; return; end if;
  select count(*), min(case u.kind when 'campus' then 'Campus' else 'Department' end), min(u.id) into n, kind, unit from org_units u left join records l on l.id = u.location
   where u.kind in ('campus', 'department') and lower(trim(p_for)) in (lower(u.id), lower(u.name), lower(l.key));
  if n = 0 then raise exception 'There is no campus or department called "%". Write District, or a name or key from your org chart.', p_for; end if;
  if n > 1 then raise exception 'More than one campus or department matches "%". Use its key.', p_for; end if;
end $$;
create function _pf_row_plan(r jsonb, p_status text[]) returns uuid language plpgsql stable security definer set search_path = public as $$
declare u record; y text := _pf_year(_cell(r, 'school_year'));
begin
  select * into u from _pf_row_unit(_cell(r, 'plan_for'));
  return (select p.id from pf_plans p where p.kind = u.kind and p.unit is not distinct from u.unit and p.school_year = y and p.status = any (p_status) order by p.version desc limit 1);
end $$;
create function _pf_row_person(p_email text) returns uuid language plpgsql stable security definer set search_path = public as $$
declare v uuid;
begin
  if p_email is null then return null; end if;
  select id into v from people where lower(email) = lower(p_email) and active and level < 6 limit 1;
  if v is null then raise exception 'There is no active staff member with the email %.', p_email; end if;
  return v;
end $$;

-- One row is one strategy under its objective and goal. Rows that repeat a goal or an objective add to it. The plan stays a
-- draft: a second person still approves it.
create function _pf_load_line(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare u record; pl uuid; g uuid; o uuid; res jsonb; y text := _pf_year(_cell(r, 'school_year')); own uuid := _pf_row_person(_cell(r, 'owner_email'));
begin
  select * into u from _pf_row_unit(_cell(r, 'plan_for'));
  pl := _pf_row_plan(r, array['Draft', 'Returned']);
  if pl is null then pl := (_ok(pf_create_plan(u.kind, u.unit, y)) ->> 'id')::uuid; end if;
  select id into g from pf_goals where plan = pl and lower(title) = lower(_cell(r, 'goal')) order by seq limit 1;
  if g is null then g := (_ok(pf_save_goal(pl, null, jsonb_build_object('title', _cell(r, 'goal')))) ->> 'id')::uuid; end if;
  select id into o from pf_objectives where goal = g and lower(statement) = lower(_cell(r, 'objective')) order by seq limit 1;
  if o is null then
    res := _ok(pf_save_objective(g, null, jsonb_strip_nulls(jsonb_build_object('statement', _cell(r, 'objective'), 'measure', _cell(r, 'measure'), 'population', _cell(r, 'population'), 'unit', _cell(r, 'unit'),
      'baseline', _cell(r, 'baseline'), 'target', _cell(r, 'target'), 'due_on', _cell(r, 'due_on'), 'owner', own))));
    o := (res ->> 'id')::uuid;
  end if;
  if _cell(r, 'strategy') is null then return 'Objective saved'; end if;
  if exists (select 1 from pf_strategies s where s.objective = o and lower(s.description) = lower(_cell(r, 'strategy'))) then return 'Already in the plan'; end if;
  perform _ok(pf_save_strategy(o, null, jsonb_strip_nulls(jsonb_build_object('description', _cell(r, 'strategy'), 'owner', own, 'starts_on', _cell(r, 'starts_on'), 'ends_on', _cell(r, 'ends_on'), 'monitoring', _cell(r, 'monitoring')))));
  return 'Strategy saved';
end $$;

create function _pf_load_need(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare pl uuid := _pf_row_plan(r, array['Draft', 'Returned']); u record;
begin
  if pl is null then select * into u from _pf_row_unit(_cell(r, 'plan_for')); pl := (_ok(pf_create_plan(u.kind, u.unit, _pf_year(_cell(r, 'school_year')))) ->> 'id')::uuid; end if;
  if exists (select 1 from pf_needs n where n.plan = pl and lower(n.statement) = lower(_cell(r, 'statement'))) then return 'Already in the plan'; end if;
  perform _ok(pf_save_need(pl, null, jsonb_strip_nulls(jsonb_build_object('category', _cell(r, 'category'), 'kind', initcap(coalesce(_cell(r, 'kind'), 'Need')), 'statement', _cell(r, 'statement'), 'data_source', _cell(r, 'data_source'),
    'root_cause', _cell(r, 'root_cause'), 'priority', coalesce(_yes(r, 'priority'), false)))));
  return 'Finding saved';
end $$;

create function _pf_load_money(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare pl uuid := _pf_row_plan(r, array['Draft', 'Returned']); s uuid; n int; amt numeric := _cell(r, 'planned')::numeric; fy int := _cell(r, 'fiscal_year')::int;
begin
  if pl is null then raise exception 'There is no draft plan for % in %. An approved plan is sealed: start a new version first.', _cell(r, 'plan_for'), _cell(r, 'school_year'); end if;
  select count(*), min(x.id::text)::uuid into n, s from pf_strategies x join pf_objectives o on o.id = x.objective join pf_goals g on g.id = o.goal where g.plan = pl and lower(x.description) = lower(_cell(r, 'strategy'));
  if n = 0 then raise exception 'That plan has no strategy worded "%".', left(_cell(r, 'strategy'), 80); end if;
  if n > 1 then raise exception 'That plan has the strategy "%" more than once. Add this money on the plan itself.', left(_cell(r, 'strategy'), 80); end if;
  if exists (select 1 from pf_funding f where f.strategy = s and not f.withdrawn and lower(f.source) = lower(_cell(r, 'source')) and f.fiscal_year = fy and f.planned = round(amt, 2) and f.grant_ref is not distinct from _cell(r, 'grant_ref')) then
    return 'Already in the plan'; end if;
  perform _ok(pf_save_funding(s, _cell(r, 'source'), amt, fy, _cell(r, 'account_key'), _cell(r, 'grant_ref'), _cell(r, 'note')));
  return 'Planned ' || money_text(amt);
end $$;

-- A result goes to the plan in force, or to the draft when none is approved yet
create function _pf_load_result(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare pl uuid := coalesce(_pf_row_plan(r, array['Approved']), _pf_row_plan(r, array['Draft', 'Submitted', 'Returned'])); o uuid; n int; d date := _cell(r, 'measured_on')::date; v numeric := replace(_cell(r, 'value'), '%', '')::numeric; res jsonb;
begin
  if pl is null then raise exception 'There is no plan for % in %.', _cell(r, 'plan_for'), _cell(r, 'school_year'); end if;
  select count(*), min(x.id::text)::uuid into n, o from pf_objectives x join pf_goals g on g.id = x.goal where g.plan = pl and lower(x.statement) = lower(_cell(r, 'objective'));
  if n = 0 then raise exception 'That plan has no objective worded "%". Download Results we need on Progress to get the exact words.', left(_cell(r, 'objective'), 80); end if;
  if n > 1 then raise exception 'That plan has the objective "%" more than once. Record this result on the plan itself.', left(_cell(r, 'objective'), 80); end if;
  if exists (select 1 from pf_measurements m where m.objective = o and m.on_date = d and m.value = v) then return 'Already recorded'; end if;
  res := _ok(pf_record_measurement(o, d, v, _cell(r, 'note')));
  return 'Recorded. ' || coalesce(res #>> '{standing,label}', '');
end $$;

do $do$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  case p_kind
  when 'technology_supplies' then$x$, $x$  case p_kind
  when 'planning_lines' then return _pf_load_line(r);
  when 'planning_needs' then return _pf_load_need(r);
  when 'planning_money' then return _pf_load_money(r);
  when 'planning_results' then return _pf_load_result(r);
  when 'technology_supplies' then$x$);
end $do$;
-- sheets: planning_needs planning_lines planning_money planning_results
insert into import_kinds (kind, title, description, who, columns, sort, in_pieces) values
  ('planning_needs', 'Needs behind a plan', 'What your data review found, before the goals. A plan can''t be submitted without at least one. Every finding names the data it comes from. About groups, never a student''s name.', 'Whoever may write the plan', '[{"name": "school_year", "required": true, "type": "YYYY-YY", "help": "", "example": "2026-27"}, {"name": "plan_for", "required": true, "type": "District, or a campus or department", "help": "", "example": "RBE"}, {"name": "category", "required": true, "type": "text", "help": "Such as Student achievement, School culture or Staff quality.", "example": "Student achievement"}, {"name": "kind", "required": false, "type": "Need | Strength", "help": "Blank means Need.", "example": "Need"}, {"name": "statement", "required": true, "type": "text", "help": "What the data shows.", "example": "Two in five grade 3 students read at Meets"}, {"name": "data_source", "required": true, "type": "text", "help": "The report, test or survey.", "example": "STAAR Reading, spring 2026"}, {"name": "root_cause", "required": false, "type": "text", "help": "If you know it.", "example": ""}, {"name": "priority", "required": false, "type": "yes | no", "help": "", "example": "yes"}]'::jsonb, 103, true),
  ('planning_lines', 'Improvement plan', 'A plan you already wrote, one row for each strategy. Repeat the goal and objective on each of their rows. It loads as a draft, and a second person approves it here. Never name a student.', 'Whoever may write the plan: Planning and Accountability, or the person who leads the campus or department', '[{"name": "school_year", "required": true, "type": "YYYY-YY", "help": "", "example": "2026-27"}, {"name": "plan_for", "required": true, "type": "District, or a campus or department", "help": "The name or key on your org chart.", "example": "RBE"}, {"name": "goal", "required": true, "type": "text", "help": "", "example": "Every student reads on grade level"}, {"name": "objective", "required": true, "type": "text", "help": "One sentence.", "example": "Raise grade 3 reading at Meets from 41 to 50 percent"}, {"name": "measure", "required": false, "type": "text", "help": "How it is measured.", "example": "STAAR Reading, Meets or above"}, {"name": "population", "required": false, "type": "text", "help": "A group, never a person.", "example": "Grade 3"}, {"name": "unit", "required": false, "type": "text", "help": "", "example": "percent"}, {"name": "baseline", "required": false, "type": "number", "help": "", "example": "41"}, {"name": "target", "required": false, "type": "number", "help": "", "example": "50"}, {"name": "due_on", "required": false, "type": "date YYYY-MM-DD", "help": "Reach it by.", "example": "2027-05-28"}, {"name": "strategy", "required": false, "type": "text", "help": "One sentence. Blank loads the objective alone.", "example": "Add a 30 minute small group reading block each day"}, {"name": "owner_email", "required": false, "type": "email", "help": "Who is responsible.", "example": "principal@example.org"}, {"name": "starts_on", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2026-09-08"}, {"name": "ends_on", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2027-05-14"}, {"name": "monitoring", "required": false, "type": "text", "help": "How you will watch it.", "example": "Weekly walk-throughs"}]'::jsonb, 102, true),
  ('planning_money', 'Money planned in a plan', 'The money behind each strategy of a draft plan. Use the strategy''s exact words. This is a plan, not a budget entry: it moves no money.', 'Whoever may write the plan', '[{"name": "school_year", "required": true, "type": "YYYY-YY", "help": "", "example": "2026-27"}, {"name": "plan_for", "required": true, "type": "District, or a campus or department", "help": "", "example": "RBE"}, {"name": "strategy", "required": true, "type": "text", "help": "Worded as in the plan.", "example": "Add a 30 minute small group reading block each day"}, {"name": "source", "required": true, "type": "text", "help": "", "example": "Title I, Part A"}, {"name": "fiscal_year", "required": true, "type": "YYYY", "help": "", "example": "2027"}, {"name": "planned", "required": true, "type": "money", "help": "", "example": "18500"}, {"name": "account_key", "required": false, "type": "account code", "help": "Checked only when Business and Finance is on.", "example": ""}, {"name": "grant_ref", "required": false, "type": "text", "help": "", "example": ""}, {"name": "note", "required": false, "type": "text", "help": "What it pays for.", "example": "Two part-time reading aides"}]'::jsonb, 104, true),
  ('planning_results', 'Results for the plan', 'A new result for each objective, from tests, attendance or surveys. Download Results we need on Progress: it has the exact words, and you fill in the date and the value. Totals only. Never a student''s name.', 'The person responsible for the objective, whoever leads the plan, or Planning and Accountability', '[{"name": "school_year", "required": true, "type": "YYYY-YY", "help": "", "example": "2026-27"}, {"name": "plan_for", "required": true, "type": "District, or a campus or department", "help": "", "example": "RBE"}, {"name": "objective", "required": true, "type": "text", "help": "Worded as in the plan.", "example": "Raise grade 3 reading at Meets from 41 to 50 percent"}, {"name": "measured_on", "required": true, "type": "date YYYY-MM-DD", "help": "Today or earlier.", "example": "2026-12-11"}, {"name": "value", "required": true, "type": "number", "help": "", "example": "44"}, {"name": "note", "required": false, "type": "text", "help": "Where it came from.", "example": "Middle of year screener"}]'::jsonb, 105, true)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort, in_pieces = excluded.in_pieces;
-- end sheets
insert into app_stack_imports (stack, kind) values
  ('planning_funding', 'planning_needs'), ('planning_funding', 'planning_lines'), ('planning_funding', 'planning_money'), ('planning_funding', 'planning_results')
on conflict do nothing;

revoke all on function _pf_year(text), _pf_row_unit(text), _pf_row_plan(jsonb, text[]), _pf_row_person(text), _pf_load_line(jsonb), _pf_load_need(jsonb), _pf_load_money(jsonb), _pf_load_result(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
