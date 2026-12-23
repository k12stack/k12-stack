-- 0510: Work Order by itself.
--
-- What stopped a district from starting with Work Order alone, each seen by running it that way:
--   - no sheet loaded a work order, open or closed, so every job from the old program was typed again;
--   - parts could be counted only by Purchasing, a department this district does not have, so every part showed 0 on hand;
--   - issuing a part always took it from a place called WH-MAIN, which a new district has not got;
--   - a wrong checklist name on Inspection points showed a raw database error.
--
-- 1. _find_place, _find_person: a sheet from another program names a school or a person its own way. Used by 0510 to 0514.
-- 2. The Work orders sheet: open and closed work from any program, by its old number.
-- 3. Parts kept by Maintenance while Purchasing is off.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'work orders alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------- 1. names as another program writes them ----------
-- A school or building by its key, its name or one of its other names. Null for a blank cell; a clear error otherwise
create function _find_place(p text) returns uuid language plpgsql stable set search_path = public as $$
declare v uuid; n int; t text := lower(regexp_replace(trim(p), '\s+', ' ', 'g'));
begin
  if nullif(t, '') is null then return null; end if;
  select id into v from records where kind = 'location' and key = trim(p);
  if v is not null then return v; end if;
  select count(*), min(id::text)::uuid into n, v from records r where kind = 'location'
     and (lower(key) = t or lower(name) = t or exists (select 1 from jsonb_array_elements_text(case when jsonb_typeof(data -> 'aliases') = 'array' then data -> 'aliases' else '[]' end) a where lower(a) = t));
  if n = 0 then raise exception 'There is no school or building called "%". Load it on Schools and buildings first, or use its key.', trim(p); end if;
  if n > 1 then raise exception 'More than one place is called "%". Use its key.', trim(p); end if;
  return v;
end $$;
-- Active staff by email, employee number or full name. Null when nobody, or more than one person, fits
create function _find_person(p text) returns uuid language sql stable set search_path = public as $$
  select case when count(*) = 1 then min(id::text)::uuid end from people
   where active and level between 1 and 5 and nullif(trim(p), '') is not null and lower(trim(p)) in (lower(email), lower(employee_id), lower(full_name))
$$;

-- ---------- 2. work from the old program ----------
alter table work_orders add column old_number text;
create unique index work_orders_old_number on work_orders (org_id, old_number) where old_number is not null;
grant select (old_number) on work_orders to authenticated;

insert into authority_rules (org_id, action, role_min, note)
  select id, 'facilities.work_order.load', 'Manager', 'Maintenance: load open and closed work orders from another program' from organizations;

-- One row. The old program's words are matched to ours; what does not fit is kept in the details, so nothing is lost.
-- Old work is a fact, not news: no event, no notice, and an open job gets a fresh deadline so a backlog is not all late at once
create function _load_work_order(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare no text := _cell(r, 'old_number'); s0 text := lower(coalesce(_cell(r, 'status'), '')); p0 text := lower(coalesce(_cell(r, 'priority'), '')); k0 text := lower(coalesce(_cell(r, 'kind'), ''));
        tz text := _tz(); opened timestamptz; closed timestamptz; due timestamptz; st text; pr text; cat text; loc uuid; ast uuid; who uuid; w work_orders; extra text[] := '{}'; said text[] := '{}'; did text := _cell(r, 'what_was_done');
begin
  if check_authority(current_person_id(), 'facilities.work_order.load', dept_for('facilities')) is not null then
    raise exception 'Loading work orders is for a Maintenance Manager or above.'; end if;
  st := case when s0 ~ '(incomplete|not complete|not started|unassigned)' then 'Open'
             when s0 ~ '(cancel|void|declin|reject|duplicate|denied|deleted)' then 'Left out'
             when s0 ~ '(complet|closed|^close$|done|finish|resolved|finaliz)' then 'Completed'
             when s0 ~ '(hold|wait|parts|defer|pending|paused|outsourc)' then 'On hold'
             when s0 ~ '(progress|started|working|underway|reopen)' then 'In progress'
             when s0 ~ '(open|new|submit|request|accept|approv|assign|dispatch|schedul|ready|overdue|to do)' then 'Open' end;
  if st is null and s0 <> '' then raise exception 'Status "%" is not one we know. Use Open, In progress, On hold or Completed.', _cell(r, 'status'); end if;
  if st = 'Left out' then return no || ' was canceled in the old program, so it is left out'; end if;
  opened := _cell(r, 'opened_on')::timestamp at time zone tz; closed := _cell(r, 'completed_on')::timestamp at time zone tz;
  st := coalesce(st, case when closed is null then 'Open' else 'Completed' end);
  if _cell(r, 'cost')::numeric < 0 then raise exception 'The cost can''t be less than zero.'; end if;
  if opened > now() then raise exception 'opened_on is in the future.'; end if;
  if st = 'Completed' and closed is null then raise exception 'This one is finished, so give the day it was completed.'; end if;
  if st <> 'Completed' and closed is not null then raise exception 'It has a completed day and the status "%". Fix one of them.', _cell(r, 'status'); end if;
  if closed < date_trunc('day', opened) or closed > now() then raise exception 'The completed day is before the day it was opened, or in the future.'; end if;
  pr := case when p0 = '' or p0 ~ '(medium|normal|routine|standard|moderate|none|average)' then 'Medium' when p0 ~ '(emergency|urgent|critical|safety|immediate)' then 'Emergency'
             when p0 ~ 'high' then 'High' when p0 ~ '(low|minor|schedul|planned|when)' then 'Low' end;
  if pr is null then raise exception 'Priority "%" is not one we know. Use Low, Medium, High or Emergency.', _cell(r, 'priority'); end if;

  select * into w from work_orders where old_number = no;
  if found then
    if w.status = 'Completed' or st <> 'Completed' then return format('%s is already here as %s', no, w.id); end if;
    update work_orders set status = 'Completed', completed_at = greatest(closed, created_at), note = coalesce(did, note, 'Completed in the old program.'),
      estimated_cost = coalesce(_cell(r, 'cost')::numeric, estimated_cost) where id = w.id;
    return format('%s closed as %s', no, w.id);
  end if;

  loc := _find_place(_cell(r, 'location'));
  if _cell(r, 'category') is not null then
    select c into cat from settings, jsonb_array_elements_text(value) c where key = 'wo_categories' and lower(c) = lower(_cell(r, 'category'));
    if cat is null then
      select c into cat from settings, jsonb_array_elements_text(value) c where key = 'wo_categories' and c = 'General';
      extra := extra || ('Kind of work: ' || _cell(r, 'category'));
    end if;
  end if;
  if _cell(r, 'asset') is not null then
    select case when count(*) = 1 then min(a.id::text)::uuid end into ast from records a where a.kind = 'asset' and lower(_cell(r, 'asset')) in (lower(a.key), lower(a.name));
    if ast is null then extra := extra || ('Equipment: ' || _cell(r, 'asset')); end if;
  end if;
  if _cell(r, 'assigned_to') is not null then
    who := _find_person(_cell(r, 'assigned_to'));
    if who is null then
      extra := extra || ('Was assigned to: ' || _cell(r, 'assigned_to'));
      if st <> 'Completed' then said := said || (_cell(r, 'assigned_to') || ' is not on staff here, so no one is assigned yet'); end if;
    end if;
  end if;
  due := _cell(r, 'due_on')::timestamp at time zone tz;
  if st <> 'Completed' and coalesce(due, opened) < now() then
    if due is not null then extra := extra || ('Was due: ' || to_char(due at time zone tz, 'FMMon FMDD, YYYY')); end if;
    due := now() + make_interval(hours => wo_response_hours(pr));
  end if;
  insert into work_orders (title, detail, location, asset, priority, status, assigned_to, requested_by, channel, created_by, created_at, completed_at, note, kind, category, room, due_at, estimated_cost, old_number)
    values (left(_cell(r, 'title'), 300), nullif(concat_ws(E'\n', _cell(r, 'detail'), array_to_string(extra, E'\n')), ''), loc, ast, pr,
            case when st = 'Open' and who is not null then 'Dispatched' else st end, who, _cell(r, 'requested_by'), 'Old program', current_person_id(), opened,
            case when st = 'Completed' then greatest(closed, opened) end, coalesce(did, case when st = 'Completed' then 'Completed in the old program.' end),
            case when k0 ~ '(prevent|^pm|planned|recurr)' then 'Preventive' else 'Corrective' end, cat, _cell(r, 'room'), due, _cell(r, 'cost')::numeric, no)
    returning * into w;
  return array_to_string(format('%s is %s', no, w.id) || said, '. ');
end $$;

-- ---------- 3. parts, when Purchasing is off ----------
-- With Purchasing on, the warehouse stays theirs. With it off there is no such department, so the people who use the parts
-- count them: a Maintenance Specialist or above. Turning Purchasing on hands the counting back to it.
insert into authority_rules (org_id, action, role_min, note)
  select id, 'facilities.parts.stock', 'Specialist', 'Maintenance: count parts on the shelf while the Purchasing stack is off' from organizations;
create function _may_stock_parts(p_person uuid) returns text language sql stable set search_path = public as $$
  select case when _stack_on('procurement') then check_authority(p_person, 'procurement.inventory.adjust', dept_for('purchasing'))
              else check_authority(p_person, 'facilities.parts.stock', dept_for('facilities')) end
$$;
do $do$
begin
  perform pg_temp.swap('set_inventory(text,text,numeric,numeric,numeric,numeric)', $x$  a := authorize('procurement.inventory.adjust', dept_for('purchasing'));$x$,
    $x$  a := case when _stack_on('procurement') then authorize('procurement.inventory.adjust', dept_for('purchasing'))
            else authorize('facilities.parts.stock', dept_for('facilities')) end;   -- 0510: Purchasing is off, so Maintenance counts its own shelf$x$);
  -- No place given, or the app's usual WH-MAIN in a district without one: take it from wherever has the most
  perform pg_temp.swap('issue_part(text,text,text,numeric)', $x$  if loc is null then return$x$,
    $x$  if loc is null and (p_location_key is null or p_location_key = 'WH-MAIN') then select v.location into loc from inventory v where v.item = it order by v.on_hand desc limit 1; end if;
  if loc is null then return$x$);
  -- Purchasing takes the part off the shelf when it hears of it. With Purchasing off there is nobody to hear, so do it here
  perform pg_temp.swap('issue_part(text,text,text,numeric)', $x$coalesce(inv.on_hand, 0))$x$, $x$trim_scale(coalesce(inv.on_hand, 0)))$x$);
  perform pg_temp.swap('issue_part(text,text,text,numeric)', $x$  ev := _publish('facilities.part.issued',$x$, $x$  if not _stack_on('procurement') then
    update inventory set on_hand = on_hand - p_qty where item = it and location = loc;
    perform write_audit('facilities.part.issue', 'Allowed', format('%s x%s on %s', p_item_key, p_qty, p_work_order));
    return jsonb_build_object('allowed', true, 'left', inv.on_hand - p_qty, 'reorder', inv.on_hand - p_qty <= inv.reorder_point);
  end if;
  ev := _publish('facilities.part.issued',$x$);
  -- The same for moving parts between places, and for a count a second person approved (0360)
  perform pg_temp.swap('move_parts(text,text,jsonb,text)', $x$    if exists (select 1 from event_inbox where event_id = ev and stack = 'procurement' and status = 'Failed')$x$,
    $x$    if not _stack_on('procurement') then perform procurement_on_part_moved(ev); end if;
    if exists (select 1 from event_inbox where event_id = ev and stack = 'procurement' and status = 'Failed')$x$);
  perform pg_temp.swap('decide_stock_count(uuid,boolean,text)', $x$    if exists (select 1 from event_inbox where event_id = ev and stack = 'procurement' and status = 'Failed')$x$,
    $x$    if not _stack_on('procurement') then perform procurement_on_stock_counted(ev); end if;
    if exists (select 1 from event_inbox where event_id = ev and stack = 'procurement' and status = 'Failed')$x$);
  perform pg_temp.swap('work_order_card(text)', $x$and l.key = 'WH-MAIN' and v.on_hand > 0)$x$,
    $x$and v.on_hand > 0
                   and (l.key = 'WH-MAIN' or (record_maybe('location', 'WH-MAIN') is null and v.location = (select z.location from inventory z where z.item = v.item order by z.on_hand desc limit 1))))$x$);
  perform pg_temp.swap('save_inspection_point(text,text,text,text)', $x$  insert into inspection_points (template, location, area, asset, created_by)
    values (p_template, $x$, $x$  select id into p_template from inspection_templates where active and lower(p_template) in (lower(id), lower(name));
  if p_template is null then
    return refuse('facilities.inspection_point.save', 'That is not one of the checklists. Use one of: ' || (select string_agg(id, ', ' order by name) from inspection_templates where active) || '.', p_area); end if;
  insert into inspection_points (template, location, area, asset, created_by)
    values (p_template, $x$);
end $do$;

-- Count one part, and add it to the parts list when it is new. The Parts screen's button and the Parts on hand sheet
create function count_part(p_item_key text, p_name text, p_location text, p_on_hand numeric, p_reorder_point numeric default 0, p_reorder_qty numeric default 0, p_unit_cost numeric default 0)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); no text := _may_stock_parts(me); k text := trim(coalesce(p_item_key, '')); loc uuid;
begin
  if no is not null then return refuse('facilities.parts.stock', no, p_item_key); end if;
  if k = '' then return refuse('facilities.parts.stock', 'Give the part a number.', null); end if;
  if coalesce(p_on_hand, -1) < 0 or coalesce(p_reorder_point, 0) < 0 or coalesce(p_reorder_qty, 0) < 0 or coalesce(p_unit_cost, 0) < 0 then return refuse('facilities.parts.stock', 'Counts and costs are zero or more.', k); end if;
  begin loc := coalesce(_stock_place(p_location), _find_place(p_location)); exception when raise_exception then return refuse('facilities.parts.stock', sqlerrm, k); end;
  if loc is null then return refuse('facilities.parts.stock', 'Say where the part is kept.', k); end if;
  if record_maybe('item', k) is null then
    if nullif(trim(p_name), '') is null then return refuse('facilities.parts.stock', format('Part %s is not on the list yet. Give its name too.', k), k); end if;
    perform _ok(save_record('item', k, trim(p_name)));
  end if;
  return set_inventory(k, (select key from records where id = loc), p_on_hand, coalesce(p_reorder_point, 0), coalesce(p_reorder_qty, 0), coalesce(p_unit_cost, 0));
end $$;
-- What the Parts screen needs to know: who counts the shelf here, and why this person may not
create function parts_desk() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('kept_by', case when _stack_on('procurement') then 'Purchasing' else 'Maintenance' end, 'may', _may_stock_parts(current_person_id()) is null)
$$;

do $do$
begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  when 'mfa_rules' then$x$, $x$  when 'work_orders' then return _load_work_order(r);
  when 'mfa_rules' then$x$);
  perform pg_temp.swap('_import_row(text,jsonb)', $x$    perform _ok(set_inventory(_cell(r,'item_key'), _cell(r,'location_key'), _cell(r,'on_hand')::numeric, coalesce(_cell(r,'reorder_point')::numeric, 0),
                              coalesce(_cell(r,'reorder_qty')::numeric, 0), coalesce(_cell(r,'unit_cost')::numeric, 0)));$x$,
    $x$    perform _ok(count_part(_cell(r,'item_key'), _cell(r,'item_name'), _cell(r,'location_key'), _cell(r,'on_hand')::numeric, _cell(r,'reorder_point')::numeric,
                           _cell(r,'reorder_qty')::numeric, _cell(r,'unit_cost')::numeric));$x$);
end $do$;

-- The sheets, as scripts/import_spec.py has them: work_orders inventory
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('work_orders', 'Work orders', 'Open and past work orders from the program you use now, or from a list. Load schools first. Each one gets a new number and keeps its old one. Open work gets a fresh deadline from the day it loads. A canceled one is left out. Load the sheet again to close work that has since been finished.', 'Maintenance (Manager and above)', '[{"name": "old_number", "required": true, "type": "text", "help": "Its number in the old program.", "example": "18204"}, {"name": "title", "required": true, "type": "text", "help": "", "example": "Room 118 too warm"}, {"name": "opened_on", "required": true, "type": "date YYYY-MM-DD", "help": "A time may follow the date.", "example": "2026-10-02"}, {"name": "location", "required": false, "type": "location key or name", "help": "The school or building.", "example": "RBE"}, {"name": "status", "required": false, "type": "Open | In progress | On hold | Completed", "help": "The old program''s own words are read too, such as New, Pending, Closed. Blank means Completed when there is a completed day, and Open when there is not.", "example": "Open"}, {"name": "priority", "required": false, "type": "Low | Medium | High | Emergency", "help": "Blank means Medium. Urgent and Critical are read as Emergency.", "example": "High"}, {"name": "category", "required": false, "type": "text", "help": "One from the setting Work order categories. Any other is kept in the details.", "example": "HVAC"}, {"name": "detail", "required": false, "type": "text", "help": "", "example": "Teacher says 80 degrees by noon"}, {"name": "room", "required": false, "type": "text", "help": "", "example": "118"}, {"name": "due_on", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": ""}, {"name": "assigned_to", "required": false, "type": "email, employee id or name", "help": "Someone on staff here. Any other name is kept in the details.", "example": ""}, {"name": "requested_by", "required": false, "type": "text", "help": "", "example": "Front office"}, {"name": "asset", "required": false, "type": "asset tag or name", "help": "", "example": ""}, {"name": "completed_on", "required": false, "type": "date YYYY-MM-DD", "help": "Required when it is finished.", "example": ""}, {"name": "what_was_done", "required": false, "type": "text", "help": "", "example": ""}, {"name": "cost", "required": false, "type": "money", "help": "What it cost, or the estimate while it is open.", "example": ""}, {"name": "kind", "required": false, "type": "Corrective | Preventive", "help": "Blank means Corrective, a repair.", "example": ""}]'::jsonb, 96),
  ('inventory', 'Parts on hand', 'Parts and supplies on the shelf, by item and place. Loading a part again replaces its count.', 'Purchasing (Specialist and above). Where Purchasing is off, Maintenance (Specialist and above)', '[{"name": "item_key", "required": true, "type": "item key", "help": "The part number.", "example": "P-FILTER"}, {"name": "location_key", "required": true, "type": "location key or name", "help": "Where it is kept.", "example": "WH-MAIN"}, {"name": "on_hand", "required": true, "type": "number", "help": "", "example": "10"}, {"name": "reorder_point", "required": false, "type": "number", "help": "", "example": "4"}, {"name": "reorder_qty", "required": false, "type": "number", "help": "", "example": "20"}, {"name": "unit_cost", "required": false, "type": "number", "help": "", "example": "12.50"}, {"name": "item_name", "required": false, "type": "text", "help": "Only for a part that is not on the list yet.", "example": ""}]'::jsonb, 16)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('work_orders', 'work_orders'), ('work_orders', 'inventory') on conflict do nothing;
update import_kinds set in_pieces = true where kind in ('work_orders', 'inventory');

select _hand_functions_to_app();
