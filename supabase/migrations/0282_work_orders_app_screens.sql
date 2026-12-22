-- 0282: the Maintenance (Work Order Stack) screens on the phone (batch 3 of the native rebuild plan, 2026-12-21).
-- The website's Overview, Assets and PM, Inspections, Campus health and Parts screens (app/pages/workorders.js) read
-- their tables directly; the phone can only call server functions, so each screen gets one reader here. Each reader
-- returns what the same person sees on the website, by the same tests the tables' row security uses:
--   work_orders:                      Maintenance staff (app_staff('work_orders')), or the person who asked for or
--                                     is assigned the work order, or the superintendent reading (reads_all()).
--   inspections, inspection_points,
--   inspection_templates,
--   work_order_parts, asset_details:  Maintenance staff, or the superintendent reading.
-- The Overview's menu also opens for the cabinet (0281). A cabinet member who isn't Maintenance staff sees only the
-- work orders they asked for or are assigned, as the website's row security gives them; the campus health, PM and
-- inspection counts are Maintenance staff's. Every change goes through the website's own functions (save_asset,
-- record_inspection), which check again who may. Nothing here sends money out.

-- The work order's priority as a number, most urgent first.
create or replace function _wo3_priority_rank(p text) returns int
language sql immutable set search_path = public as $$
  select case p when 'Emergency' then 4 when 'High' then 3 when 'Medium' then 2 else 1 end
$$;

-- A campus name as the website shows it (it drops the demo marker).
create or replace function _wo3_place(p_name text) returns text
language sql immutable set search_path = public as $$
  select replace(coalesce(p_name, ''), ' (demo)', '')
$$;

-- Health 80 and up is good, 65 to 79 is watch, under 65 is poor (the website's healthTone).
create or replace function _wo3_health_tone(p int) returns text
language sql immutable set search_path = public as $$
  select case when p >= 80 then 'ok' when p >= 65 then 'warn' else 'bad' end
$$;

-- FCI bands follow common practice: under 5% good, 5-10% fair, over 10% poor (the website's Campus health screen).
create or replace function _wo3_fci_band(p numeric) returns text
language sql immutable set search_path = public as $$
  select case when p is null then null when p > 0.1 then 'Poor' when p > 0.05 then 'Fair' else 'Good' end
$$;

-- Maintenance staff, or the superintendent reading: the test the stack's tables use for their rows.
create or replace function _wo3_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and (coalesce(app_staff('work_orders'), false) or coalesce(reads_all(), false))
$$;

create or replace function _wo3_refuse(p_reason text) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('allowed', false, 'reason', p_reason)
$$;

-- ------------------------------------------------------------------------------------------------ Overview
create or replace function wo_app_overview() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); whole boolean; out jsonb;
begin
  if me is null then return _wo3_refuse('Sign in to see the Maintenance overview. It shows open work and campus condition.'); end if;
  whole := _wo3_staff();
  if not whole and not coalesce(_app_menu_may('work_orders', 'Overview'), false) then
    return _wo3_refuse('The Maintenance overview is for Maintenance staff and the cabinet. Your own work orders are under Work orders.');
  end if;

  with w as (
    select o.id, o.title, o.priority, o.status, o.kind, o.category, o.location, o.assigned_to, o.created_at, o.due_at,
           s.sla
      from work_orders o left join work_order_sla s on s.work_order = o.id
     where whole or o.created_by = me or o.assigned_to = me
  ), op as (select * from w where status <> 'Completed')
  select jsonb_build_object(
    'allowed', true,
    'scope', case when whole then 'district' else 'mine' end,
    'open', (select count(*) from op),
    'not_corrective', (select count(*) from op where kind <> 'Corrective'),
    'urgent_count', (select count(*) from op where priority in ('Emergency', 'High')),
    'breached', (select count(*) from op where sla = 'Breached'),
    'at_risk', (select count(*) from op where sla = 'At risk'),
    'completed', (select count(*) from w where status = 'Completed'),
    'unassigned', (select count(*) from op where assigned_to is null),
    'inspections_overdue', case when whole then (select count(*) from inspections_due where state in ('Overdue', 'Never inspected')) end,
    'pm_overdue', case when whole then (select count(*) from asset_status where pm_state = 'PM overdue') end,
    'by_category', (select coalesce(jsonb_agg(jsonb_build_object('category', c, 'open', n) order by n desc, c), '[]')
                      from (select coalesce(category, 'Other') c, count(*) n from op group by 1) x),
    'urgent', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'title', title, 'priority', priority, 'status', status,
                                                            'sla', sla, 'campus', campus, 'assignee', assignee)
                                         order by rk desc, due_at nulls last), '[]')
                 from (select op.id, op.title, op.priority, op.status, op.sla, op.due_at, _wo3_priority_rank(op.priority) rk,
                              _wo3_place(l.name) campus, p.full_name assignee
                         from op left join records l on l.id = op.location left join people p on p.id = op.assigned_to
                        where op.sla = 'Breached' or op.priority = 'Emergency'
                        order by _wo3_priority_rank(op.priority) desc, op.due_at nulls last limit 8) u),
    'campuses', case when whole then
                  (select coalesce(jsonb_agg(jsonb_build_object('id', h.location, 'key', h.key, 'name', _wo3_place(h.name),
                                                                'health', h.health, 'tone', _wo3_health_tone(h.health),
                                                                'fci', h.fci, 'emergency', h.open_emergency, 'late', h.breached)
                                             order by h.health), '[]')
                     from campus_health h where h.zone is not null)
                else '[]'::jsonb end
  ) into out;
  return out;
end $$;

-- ------------------------------------------------------------------------------------------------ Assets and PM
create or replace function wo_app_assets() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not _wo3_staff() then
    return _wo3_refuse('Assets and preventive maintenance are for Maintenance staff. Ask the Maintenance director if you need them.');
  end if;
  return jsonb_build_object(
    'allowed', true,
    'can_add', coalesce(current_level(), -1) between 1 and 5 and (person_rank(me) >= 1 or chief_over(me)),
    'count', (select count(*) from asset_status),
    'pm_overdue', (select count(*) from asset_status where pm_state = 'PM overdue'),
    'pm_due_soon', (select count(*) from asset_status where pm_state = 'PM due soon'),
    'past_life', (select count(*) from asset_status where life_used_pct >= 100),
    'replacement_value', (select coalesce(sum(replacement_cost), 0) from asset_status),
    'categories', coalesce((select value from settings where key = 'wo_categories'),
                           '["HVAC", "Electrical", "Plumbing", "General"]'::jsonb),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', name) order by name), '[]')
                   from records where kind = 'location'),
    'assets', (select coalesce(jsonb_agg(jsonb_build_object(
                 'key', a.key, 'name', a.name, 'make', a.make, 'model', a.model, 'campus', _wo3_place(a.location),
                 'campus_key', a.location_key, 'category', a.category, 'cost', a.cost, 'acquired', a.acquired,
                 'life_years', a.life_years, 'life_used_pct', a.life_used_pct, 'pm_interval_days', a.pm_interval_days,
                 'next_pm', a.next_pm, 'pm_state', a.pm_state, 'open_work', a.open_work,
                 'replacement_cost', a.replacement_cost,
                 'open_orders', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'title', o.title, 'priority', o.priority,
                                                                              'status', o.status) order by o.created_at desc), '[]')
                                   from (select * from work_orders w where w.asset = a.asset and w.status <> 'Completed'
                                          order by w.created_at desc limit 5) o))
                 order by a.next_pm nulls last, a.key), '[]')
                 from (select * from asset_status order by next_pm nulls last, key limit 300) a));
end $$;

-- ------------------------------------------------------------------------------------------------ Inspections
create or replace function wo_app_inspections() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not _wo3_staff() then
    return _wo3_refuse('Inspections are for Maintenance staff. Ask the Maintenance director if you need them.');
  end if;
  return jsonb_build_object(
    'allowed', true,
    'can_record', me is not null and person_rank(me, dept_for('facilities')) >= 1,
    'counts', (select jsonb_build_object('Overdue', count(*) filter (where state = 'Overdue'),
                                         'Never inspected', count(*) filter (where state = 'Never inspected'),
                                         'Due this week', count(*) filter (where state = 'Due this week'),
                                         'Current', count(*) filter (where state = 'Current'))
                 from inspections_due),
    'due', (select coalesce(jsonb_agg(jsonb_build_object(
              'point', d.point, 'template', d.template, 'name', d.name, 'category', t.category, 'basis', t.basis,
              'frequency_days', t.frequency_days, 'campus', _wo3_place(l.name), 'area', d.area, 'last_done', d.last_done,
              'last_status', d.last_status, 'due_on', d.due_on, 'state', d.state, 'items', t.items)
              order by d.due_on, d.name, d.area), '[]')
              from (select * from inspections_due order by due_on, name, area limit 200) d
              join inspection_templates t on t.id = d.template
              left join records l on l.id = d.location),
    'recent', (select coalesce(jsonb_agg(jsonb_build_object(
                 'id', i.id, 'performed_at', i.performed_at, 'name', t.name, 'area', p.area, 'campus', _wo3_place(l.name),
                 'inspector', pe.full_name, 'status', i.status, 'follow_up', i.follow_up, 'notes', i.notes,
                 'failed', (select coalesce(jsonb_agg(x ->> 'label'), '[]') from jsonb_array_elements(t.items) x
                             where x ->> 'id' = any (i.failed_items)))
                 order by i.performed_at desc), '[]')
                 from (select * from inspections order by performed_at desc limit 30) i
                 join inspection_points p on p.id = i.point
                 join inspection_templates t on t.id = p.template
                 left join records l on l.id = p.location
                 left join people pe on pe.id = i.inspector));
end $$;

-- ------------------------------------------------------------------------------------------------ Campus health
create or replace function wo_app_campus_health() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _wo3_staff() then
    return _wo3_refuse('Campus health is for Maintenance staff. Ask the Maintenance director if you need it.');
  end if;
  return jsonb_build_object(
    'allowed', true,
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object(
                   'id', h.location, 'key', h.key, 'name', _wo3_place(h.name), 'zone', h.zone,
                   'baseline', coalesce((l.data ->> 'condition')::numeric, 75), 'health', h.health,
                   'tone', _wo3_health_tone(h.health), 'emergency', h.open_emergency, 'high', h.open_high,
                   'medium', h.open_medium, 'late', h.breached, 'failing_inspections', h.failing_inspections,
                   'pm_overdue', h.pm_overdue, 'fci', h.fci, 'fci_band', _wo3_fci_band(h.fci),
                   'open_orders', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'title', o.title, 'priority', o.priority,
                                                                                'status', o.status, 'sla', o.sla)
                                                             order by _wo3_priority_rank(o.priority) desc, o.due_at nulls last), '[]')
                                     from (select w.id, w.title, w.priority, w.status, w.due_at, s.sla
                                             from work_orders w left join work_order_sla s on s.work_order = w.id
                                            where w.location = h.location and w.status <> 'Completed' and w.kind <> 'Preventive'
                                            order by _wo3_priority_rank(w.priority) desc, w.due_at nulls last limit 8) o),
                   'failing', (select coalesce(jsonb_agg(d.name || ': ' || d.area order by d.name, d.area), '[]')
                                 from inspections_due d where d.location = h.location and d.last_status = 'Fail'))
                   order by h.health, h.name), '[]')
                   from campus_health h join records l on l.id = h.location
                  where h.zone is not null));
end $$;

-- ------------------------------------------------------------------------------------------------ Parts
create or replace function wo_app_parts() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _wo3_staff() then
    return _wo3_refuse('Parts are for Maintenance staff. Ask the Maintenance director if you need them.');
  end if;
  return jsonb_build_object(
    'allowed', true,
    'stock', (select coalesce(jsonb_agg(jsonb_build_object(
                'item', s.item_key, 'name', s.item_name, 'place', s.place, 'on_hand', s.on_hand,
                'reorder_point', s.reorder_point, 'reorder_qty', s.reorder_qty, 'unit_cost', s.unit_cost,
                'reorder', s.on_hand <= s.reorder_point)
                order by (s.on_hand <= s.reorder_point) desc, s.item_name), '[]')
                from (select it.key item_key, it.name item_name, _wo3_place(l.name) place, v.on_hand, v.reorder_point,
                             v.reorder_qty, v.unit_cost
                        from inventory v join records it on it.id = v.item left join records l on l.id = v.location
                       order by (v.on_hand <= v.reorder_point) desc, it.name limit 300) s),
    'used', (select coalesce(jsonb_agg(jsonb_build_object(
               'id', u.id, 'work_order', u.work_order, 'title', w.title, 'item', it.key, 'name', it.name, 'qty', u.qty,
               'unit_cost', u.unit_cost, 'cost', round(u.qty * u.unit_cost, 2), 'issued_at', u.issued_at,
               'issued_by', p.full_name)
               order by u.issued_at desc), '[]')
               from (select * from work_order_parts order by issued_at desc limit 50) u
               join records it on it.id = u.item
               left join work_orders w on w.id = u.work_order
               left join people p on p.id = u.issued_by));
end $$;

revoke all on function _wo3_priority_rank(text), _wo3_place(text), _wo3_health_tone(int), _wo3_fci_band(numeric),
                       _wo3_staff(), _wo3_refuse(text) from public, anon, authenticated;
-- The readers run as k12_app, which owns only the SECURITY DEFINER ones (_hand_functions_to_app).
grant execute on function _wo3_priority_rank(text), _wo3_place(text), _wo3_health_tone(int), _wo3_fci_band(numeric),
                          _wo3_refuse(text) to k12_app;
grant execute on function wo_app_overview(), wo_app_assets(), wo_app_inspections(), wo_app_campus_health(), wo_app_parts()
  to authenticated;
revoke execute on function wo_app_overview(), wo_app_assets(), wo_app_inspections(), wo_app_campus_health(), wo_app_parts()
  from public, anon;

-- ------------------------------------------------------------------------------------------------ the phone's screens
-- Who sees each one follows the website's menu (0281): Overview for Maintenance staff and the cabinet, the rest for
-- Maintenance staff. Cleanliness (0274) is 50, between Campus health and Parts as on the website's menu.
select _register_app_screen('work_orders', 'Overview', 'Maintenance', 'Overview', 'gauge.with.dots.needle.33percent', '_app_menu_may(text,text)', 10);
select _register_app_screen('work_orders', 'Assets and PM', 'Maintenance', 'Assets and PM', 'shippingbox', '_app_menu_may(text,text)', 20);
select _register_app_screen('work_orders', 'Inspections', 'Maintenance', 'Inspections', 'checklist', '_app_menu_may(text,text)', 30);
select _register_app_screen('work_orders', 'Campus health', 'Maintenance', 'Campus health', 'building.2', '_app_menu_may(text,text)', 40);
select _register_app_screen('work_orders', 'Parts', 'Maintenance', 'Parts', 'wrench.and.screwdriver', '_app_menu_may(text,text)', 60);

select _hand_functions_to_app();
