-- 0821: a district writes its own inspection checklists, adds and retires what gets inspected on screen, and an inspection starts blank.
-- Checklists   inspection_templates were written once, when a district was set up. Changing one keeps the mark of every line that stays the same; a
--              line that is reworded is a new line, and the old one moves to past_items, so an old result still says what was checked that day.
-- Places       save_inspection_point had no button. The Checklists screen adds a place, retires it, and brings it back.
-- Blank start  Both screens opened with Pass chosen on every line, so one press passed an extinguisher nobody looked at. A district setting,
--              on from the start, opens each line with no answer. The server has refused a line without pass or fail since 0004.
-- Space: a few hundred bytes a checklist. No timer. Checks: stacks/facilities/tests/inspection_checklists.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0821: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'wo_inspections_start_blank', 'true', 'District practice.', 'Facilities', 'Inspection items start unanswered',
       'Each item on a checklist starts with no answer, and an inspection can be recorded once every item has one. Off starts each item at Pass.', 'boolean', 'department:facilities' from organizations o on conflict do nothing;

alter table inspection_templates add column past_items jsonb not null default '[]';
comment on column inspection_templates.past_items is 'Lines taken off or reworded, kept so older results can be read (0821).';

-- p_checks and p_written: one line each, answered Pass or Fail, or in words
create function save_inspection_checklist(p_id text default null, p_name text default null, p_category text default null, p_frequency_days int default null, p_checks text default null, p_written text default null, p_basis text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; t inspection_templates; nm text := nullif(btrim(p_name), ''); known jsonb; n int; line record; hit jsonb; items_ jsonb := '[]'; slug text; k int := 1;
begin
  a := authorize('facilities.inspection_point.save', dept_for('facilities'));
  if not (a ->> 'allowed')::boolean then return refuse('facilities.inspection_checklist.save', 'A Maintenance manager writes the checklists.', p_name); end if;
  if p_id is not null then
    select * into t from inspection_templates where id = p_id for update;
    if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'That checklist is not on file.'); end if;
  end if;
  if nm is null or length(nm) not between 3 and 80 then return jsonb_build_object('allowed', false, 'reason', 'Name the checklist in 3 to 80 letters.'); end if;
  if exists (select 1 from inspection_templates x where lower(x.name) = lower(nm) and x.id is distinct from p_id) then return jsonb_build_object('allowed', false, 'reason', 'There is already a checklist named ' || nm || '.'); end if;
  if coalesce(p_frequency_days, 0) not between 1 and 7300 then return jsonb_build_object('allowed', false, 'reason', 'Say how many days between inspections, from 1 to 7,300.'); end if;
  if p_category is null or not (coalesce(_setting('wo_categories'), '[]') ? p_category) then return jsonb_build_object('allowed', false, 'reason', 'Choose the kind of work a failed item opens.'); end if;
  if cardinality(_step_lines(p_checks)) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Write at least one item to pass or fail.'); end if;
  if cardinality(_step_lines(p_checks)) + cardinality(_step_lines(p_written)) > 60 then return jsonb_build_object('allowed', false, 'reason', 'Up to 60 items on one checklist.'); end if;
  known := coalesce(t.items, '[]') || coalesce(t.past_items, '[]');
  select coalesce(max(substr(x ->> 'id', 2)::int), 0) into n from jsonb_array_elements(known) x where x ->> 'id' ~ '^q[0-9]{1,6}$';
  for line in select x, 'pass_fail' as kind, 1 as g, o from unnest(_step_lines(p_checks)) with ordinality u(x, o) union all select x, 'text', 2, o from unnest(_step_lines(p_written)) with ordinality u(x, o) order by 3, 4 loop
    if exists (select 1 from jsonb_array_elements(items_) i where lower(i ->> 'label') = lower(line.x)) then return jsonb_build_object('allowed', false, 'reason', 'This item is there twice: ' || line.x); end if;
    select i into hit from jsonb_array_elements(known) i where lower(i ->> 'label') = lower(line.x) and i ->> 'type' = line.kind limit 1;
    if hit is null then n := n + 1; hit := jsonb_build_object('id', 'q' || n, 'type', line.kind, 'label', line.x);
    else hit := hit || jsonb_build_object('label', line.x); end if;
    items_ := items_ || hit;
  end loop;
  if t.id is null then
    slug := left(coalesce(nullif(btrim(regexp_replace(lower(nm), '[^a-z0-9]+', '_', 'g'), '_'), ''), 'checklist'), 60); p_id := slug;
    while exists (select 1 from inspection_templates where id = p_id) loop k := k + 1; p_id := slug || '_' || k; end loop;
    insert into inspection_templates (id, name, category, frequency_days, items, basis) values (p_id, nm, p_category, p_frequency_days, items_, coalesce(btrim(p_basis), ''));
  else
    update inspection_templates set name = nm, category = p_category, frequency_days = p_frequency_days, items = items_, basis = coalesce(btrim(p_basis), ''), active = true,
      past_items = (select coalesce(jsonb_agg(x), '[]') from jsonb_array_elements(known) x where not exists (select 1 from jsonb_array_elements(items_) i where i ->> 'id' = x ->> 'id')) where id = p_id;
  end if;
  perform write_audit('facilities.inspection_checklist.save', 'Allowed', concat_ws('; ', p_id, nm, jsonb_array_length(items_) || ' items'));
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

create function set_inspection_checklist_use(p_id text, p_in_use boolean) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not (authorize('facilities.inspection_point.save', dept_for('facilities')) ->> 'allowed')::boolean then return refuse('facilities.inspection_checklist.save', 'A Maintenance manager writes the checklists.', p_id); end if;
  update inspection_templates set active = coalesce(p_in_use, true) where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That checklist is not on file.'); end if;
  perform write_audit('facilities.inspection_checklist.save', 'Allowed', p_id || case when coalesce(p_in_use, true) then ' in use' else ' put away' end);
  return jsonb_build_object('allowed', true);
end $$;

create function set_inspection_point_use(p_point uuid, p_in_use boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare p inspection_points;
begin
  if not (authorize('facilities.inspection_point.save', dept_for('facilities')) ->> 'allowed')::boolean then return refuse('facilities.inspection_point.save', 'A Maintenance manager decides what gets inspected.', p_point::text); end if;
  update inspection_points set active = coalesce(p_in_use, true) where id = p_point returning * into p;
  if p.id is null then return jsonb_build_object('allowed', false, 'reason', 'That place is not on file.'); end if;
  perform write_audit('facilities.inspection_point.save', 'Allowed', concat_ws('; ', p.template, p.area, case when p.active then 'back in use' else 'retired' end));
  return jsonb_build_object('allowed', true);
end $$;

-- The Checklists screen, for the website and the phone (shared_screen)
create function facilities_checklists_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare may boolean := _facilities_manager(current_person_id()); t inspection_templates; f jsonb; q text := '%' || lower(coalesce(p_args ->> 'q', '')) || '%'; cats jsonb := coalesce(_setting('wo_categories'), '[]');
begin
  if not _wo3_staff() then return null; end if;
  if p_args ->> 'ref' is not null then
    select * into t from inspection_templates where id = p_args ->> 'ref';
    if t.id is null then return null; end if;
  end if;
  f := jsonb_build_array(_gc_f('p_name', 'Name', 'text', true, t.name, '{"help":"Such as Boiler room, weekly."}'), _gc_f('p_frequency_days', 'Days between inspections', 'number', true, t.frequency_days::text, '{"as":"int"}'),
    _gc_f('p_category', 'Kind of work a failed item opens', 'choice', true, t.category, jsonb_build_object('options', cats)),
    _gc_f('p_checks', 'Items to pass or fail, one on each line', 'long', true, (select string_agg(x ->> 'label', E'\n' order by o) from jsonb_array_elements(t.items) with ordinality u(x, o) where x ->> 'type' = 'pass_fail')),
    _gc_f('p_written', 'Items answered in words, one on each line', 'long', false, (select string_agg(x ->> 'label', E'\n' order by o) from jsonb_array_elements(t.items) with ordinality u(x, o) where x ->> 'type' <> 'pass_fail')),
    _gc_f('p_basis', 'The rule or practice it follows', 'long', false, nullif(t.basis, ''), '{"help":"Shown to whoever does the inspection."}'));
  if t.id is not null then
    return jsonb_build_object('title', t.name, 'back', jsonb_build_object('screen', 'Checklists', 'label', 'Checklists'), 'intro', nullif(concat_ws(' ', initcap(left(_every_words(t.frequency_days), 1)) || substr(_every_words(t.frequency_days), 2) || '.', nullif(t.basis, '')), ''),
      'note', case when not t.active then 'Put away. Nothing is due from it.' end, 'search', jsonb_build_object('prompt', 'Find a place', 'q', p_args ->> 'q'),
      'actions', case when not may then '[]'::jsonb else jsonb_build_array(
          _gc_a('place', 'Add a place to inspect', 'save_inspection_point', jsonb_build_object('p_template', t.id), jsonb_build_array(
            _gc_f('p_location_key', 'Campus', 'choice', true, null, jsonb_build_object('options', (select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', _wo3_place(name)) order by name), '[]') from records where kind = 'location'))),
            _gc_f('p_area', 'Where it is', 'text', true, null, '{"help":"Such as B-hall by room 204."}'), _gc_f('p_asset_key', 'Asset tag', 'text', false)), '{"style":"primary","submit":"Add","done":"Added. It is due now, because nobody has inspected it yet."}'),
          _gc_a('edit', 'Change the checklist', 'save_inspection_checklist', jsonb_build_object('p_id', t.id), f, '{"submit":"Save","done":"Saved. Past results still show the items as they were."}'),
          case when t.active then _gc_a('away', 'Put away', 'set_inspection_checklist_use', jsonb_build_object('p_id', t.id, 'p_in_use', false), '[]', '{"style":"destructive","confirm":"Stop asking for this inspection everywhere? Past results stay.","done":"Put away."}')
            else _gc_a('back', 'Use it again', 'set_inspection_checklist_use', jsonb_build_object('p_id', t.id, 'p_in_use', true), '[]', '{"done":"In use again."}') end) end,
      'sections', jsonb_build_array(
        _gc_sec('Items', (select jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', x ->> 'label', 'detail', case when x ->> 'type' = 'pass_fail' then 'Pass or fail' else 'Answered in words' end)) order by o) from jsonb_array_elements(t.items) with ordinality u(x, o))),
        _gc_sec('Places inspected', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.area, 'detail', concat_ws(' · ', x.campus, x.asset_name, 'last ' || lower(coalesce(_gc_day(x.last_done::date), 'never'))), 'status', x.state, 'tone', case x.state when 'Current' then 'ok' when 'Due this week' then 'warn' else 'bad' end,
            'actions', case when may then jsonb_build_array(_gc_a('retire', 'Retire', 'set_inspection_point_use', jsonb_build_object('p_point', x.id, 'p_in_use', false), '[]', jsonb_build_object('style', 'destructive', 'confirm', format('Stop inspecting %s at %s? Past results stay, and you can bring it back.', x.area, x.campus), 'done', 'Retired.'))) else '[]'::jsonb end)) order by x.campus, x.area)
          from (select p.id, p.area, _wo3_place(l.name) as campus, r.name as asset_name, d.last_done, coalesce(d.state, 'Not asked for') as state from inspection_points p join records l on l.id = p.location left join records r on r.id = p.asset left join inspections_due d on d.point = p.id
                 where p.template = t.id and p.active and lower(concat_ws(' ', p.area, l.name, l.key, r.name)) like q order by l.name, p.area limit 300) x), 'No place yet. Add one, or load many in Import, under Inspection points.'))
      || case when may and exists (select 1 from inspection_points where template = t.id and not active) then jsonb_build_array(_gc_sec('Retired places', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.area, 'detail', x.campus,
            'actions', jsonb_build_array(_gc_a('return', 'Bring back', 'set_inspection_point_use', jsonb_build_object('p_point', x.id, 'p_in_use', true), '[]', '{"done":"Back in use."}')))) order by x.campus, x.area)
          from (select p.id, p.area, _wo3_place(l.name) as campus from inspection_points p join records l on l.id = p.location where p.template = t.id and not p.active order by l.name, p.area limit 100) x))) else '[]'::jsonb end);
  end if;
  return jsonb_build_object('title', 'Checklists', 'intro', 'What gets inspected, how often, and where. What is due today is on Inspections.',
    'actions', case when may then jsonb_build_array(_gc_a('add', 'Write a checklist', 'save_inspection_checklist', '{}', f, '{"style":"primary","submit":"Save","done":"Saved. Open it to add the places to inspect."}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('In use', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.name, 'detail', concat_ws(' · ', _every_words(x.frequency_days), _n_words(jsonb_array_length(x.items), 'item', 'items'), _n_words(x.places, 'place', 'places')),
            'status', case when x.places = 0 then 'No place yet' when x.due > 0 then x.due || ' due' else 'Current' end, 'tone', case when x.places = 0 then 'warn' when x.due > 0 then 'bad' else 'ok' end, 'open', jsonb_build_object('screen', 'Checklists', 'ref', x.id))) order by x.name)
          from (select i.*, (select count(*) from inspection_points p where p.template = i.id and p.active) as places, (select count(*) from inspections_due d where d.template = i.id and d.state in ('Overdue', 'Never inspected')) as due from inspection_templates i where i.active) x), 'None yet. Write the first one.'))
      || case when may and exists (select 1 from inspection_templates where not active) then jsonb_build_array(_gc_sec('Put away', (select jsonb_agg(_gc_row(jsonb_build_object('id', id, 'title', name, 'open', jsonb_build_object('screen', 'Checklists', 'ref', id))) order by name) from inspection_templates where not active))) else '[]'::jsonb end);
end $$;
select _register_provider('screen', 'facilities.checklists', 'facilities', 'facilities_checklists_screen(jsonb)', 'work_orders/Checklists');
insert into app_menu_screens (stack, screen, needs) values
  ('work_orders', 'Checklists', array['part:staff']::text[]);
select _register_app_screen('work_orders', 'Checklists', 'Maintenance', 'Checklists', 'checklist.checked', '_app_menu_may(text,text)', 35);

create function facilities_checklist_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare nm text := _cell(p_args, 'name');
begin
  perform _ok(save_inspection_checklist((select id from inspection_templates where lower(name) = lower(nm)), nm, _cell(p_args, 'category'), _cell(p_args, 'frequency_days')::int, _cell(p_args, 'items'), _cell(p_args, 'written_items'), _cell(p_args, 'basis')));
  return jsonb_build_object('allowed', true, 'said', 'Saved ' || nm);
end $$;
select _register_provider('import_row', 'facilities.inspection_checklists', 'facilities', 'facilities_checklist_row(jsonb)', 'inspection_checklists');
insert into app_stack_imports (stack, kind) values ('work_orders', 'inspection_checklists');
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('inspection_checklists', 'Inspection checklists', 'Your own checklists, one row each. A row with a name already on file replaces its items. Load Inspection points after it to say where.', 'Maintenance managers', '[{"name": "name", "required": true, "type": "text", "help": "", "example": "Boiler room, weekly"}, {"name": "category", "required": true, "type": "work order category", "help": "The kind of work a failed item opens.", "example": "HVAC"}, {"name": "frequency_days", "required": true, "type": "whole number", "help": "Days between inspections.", "example": "7"}, {"name": "items", "required": true, "type": "text", "help": "Answered Pass or Fail. Put | between items.", "example": "No leaks at the pump | Relief valve clear | Gauge in range"}, {"name": "written_items", "required": false, "type": "text", "help": "Answered in words. Put | between items.", "example": "Pressure reading"}, {"name": "basis", "required": false, "type": "text", "help": "The rule or practice it follows.", "example": "District practice."}]'::jsonb, 185);

update import_kinds set columns = jsonb_set(columns, '{0}', '{"name": "template", "required": true, "type": "text", "help": "The name of the checklist to use, as it is on Checklists.", "example": "fire_extinguisher"}') where kind = 'inspection_points' and columns -> 0 ->> 'name' = 'template';

do $do$ begin
  -- A result from before a change still names what failed; the screens know whether to start blank
  perform pg_temp.swap('wo_app_inspections()', $x$from jsonb_array_elements(t.items) x
                             where x ->> 'id' = any (i.failed_items)$x$, $x$from jsonb_array_elements(t.items || t.past_items) x
                             where x ->> 'id' = any (i.failed_items)$x$);
  perform pg_temp.swap('wo_app_inspections()', $x$    'allowed', true,$x$, $x$    'allowed', true, 'start_blank', coalesce((_setting('wo_inspections_start_blank') #>> '{}')::boolean, true),$x$);
  -- A kind of work the district has since taken off its list no longer stops the follow-up from opening
  perform pg_temp.swap('record_inspection(uuid,jsonb,text)', $x$'Inspection follow-up', t.category, pt.area, null, null, ev)$x$, $x$'Inspection follow-up', case when coalesce(_setting('wo_categories'), '[]') ? t.category then t.category end, pt.area, null, null, ev)$x$);
end $do$;

revoke all on function save_inspection_checklist(text, text, text, int, text, text, text), set_inspection_checklist_use(text, boolean), set_inspection_point_use(uuid, boolean), facilities_checklists_screen(jsonb), facilities_checklist_row(jsonb) from public, anon, authenticated;
grant execute on function save_inspection_checklist(text, text, text, int, text, text, text), set_inspection_checklist_use(text, boolean), set_inspection_point_use(uuid, boolean) to authenticated;
select _hand_functions_to_app();
