-- 0232 Campus addresses for the iPhone app (docs/work-orders/2026-12-16-app-native-3.md).
--
-- Every campus or building (a location record) may carry its street address, kept in its data as "address" (the
-- substitute jobs screen already reads it there, 0063). The iPhone app shows the address wherever it names a campus,
-- and a tap opens Apple Maps with driving directions. Where the district recorded a map point too, Maps is sent to the
-- point and the address is its label. A Facilities manager or the chief over Facilities sets a campus's address; a
-- Technology manager or the chief over Technology sets it for a building Technology keeps. Each change is audited.
--
--   _work_order_json(...)                the campus on a work order now carries its address
--   my_campuses()                        each campus with its address and map point, and whether I may change it
--   set_campus_address(p_key, p_address) a manager sets or clears a campus's address

create or replace function _work_order_json(w work_orders, me uuid, is_mgr boolean) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', w.id, 'title', w.title, 'detail', coalesce(w.detail, ''), 'room', coalesce(w.room, ''),
    'priority', w.priority, 'status', w.status, 'kind', w.kind, 'category', coalesce(w.category, ''),
    'note', coalesce(w.note, ''), 'requested_by', coalesce(w.requested_by, ''),
    'due_at', w.due_at, 'created_at', w.created_at, 'completed_at', w.completed_at,
    'sla', s.sla, 'hours_left', s.hours_left,
    'campus', case when l.id is null then null else jsonb_build_object('key', l.key, 'name', l.name,
                'lat', (l.data ->> 'lat')::numeric, 'lng', (l.data ->> 'lng')::numeric,
                'address', nullif(btrim(coalesce(l.data ->> 'address', '')), '')) end,
    'asset', case when a.id is null then null else jsonb_build_object('key', a.key, 'name', a.name) end,
    'assigned_to', w.assigned_to, 'assignee', (select p.full_name from people p where p.id = w.assigned_to),
    'mine', coalesce(w.assigned_to = me, false),
    'may_update', w.status <> 'Completed' and (coalesce(is_mgr, false) or coalesce(w.assigned_to = me, false)),
    'may_assign', w.status <> 'Completed' and coalesce(is_mgr, false))
  from (select 1) one
  left join records l on l.id = w.location
  left join records a on a.id = w.asset
  left join work_order_sla s on s.work_order = w.id
$$;
revoke all on function _work_order_json(work_orders, uuid, boolean) from public, anon, authenticated;

-- May this person change this building's address? Facilities keeps the campuses; Technology keeps its own buildings.
create or replace function _campus_address_editor(p uuid, p_owner text) returns boolean
language sql stable security definer set search_path = public as $$
  -- coalesce throughout: a building with no owning stack, or a person with no rank, is a plain no, never a null.
  select coalesce(p is not null and (
    coalesce(_facilities_manager(p), false)
    or (coalesce(p_owner, '') = 'technology'
        and coalesce(person_rank(p, dept_for('technology')) >= 3 or chief_over(p, dept_for('technology')), false))), false)
$$;
revoke all on function _campus_address_editor(uuid, text) from public, anon, authenticated;

create or replace function my_campuses() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or coalesce(current_level(), 6) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see campuses.');
  end if;
  return jsonb_build_object('allowed', true, 'items', (
    select coalesce(jsonb_agg(jsonb_build_object(
             'key', r.key, 'name', r.name,
             'address', nullif(btrim(coalesce(r.data ->> 'address', '')), ''),
             'lat', (r.data ->> 'lat')::numeric, 'lng', (r.data ->> 'lng')::numeric,
             'may_edit', _campus_address_editor(me, r.owner_stack)) order by r.name), '[]')
      from records r where r.kind = 'location' and r.org_id = current_org()));
end $$;
grant execute on function my_campuses() to authenticated;
revoke execute on function my_campuses() from public, anon;

create or replace function set_campus_address(p_key text, p_address text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r records; addr text;
begin
  if me is null or coalesce(current_level(), 6) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to change a campus.');
  end if;
  select * into r from records where kind = 'location' and key = p_key and org_id = current_org();
  if not found then
    return jsonb_build_object('allowed', false, 'reason', 'No campus ' || coalesce(p_key, '') || '.');
  end if;
  if not _campus_address_editor(me, r.owner_stack) then
    perform write_audit('facilities.campus.address', 'Denied', r.key);
    return jsonb_build_object('allowed', false,
      'reason', 'Only a Facilities manager or the chief over Facilities can change a campus''s address.');
  end if;
  addr := btrim(regexp_replace(coalesce(p_address, ''), '\s+', ' ', 'g'));
  if length(addr) > 200 then
    return jsonb_build_object('allowed', false, 'reason', 'That address is too long. Use the street, city, state and ZIP.');
  end if;
  update records set data = case when addr = '' then data - 'address' else data || jsonb_build_object('address', addr) end,
                     updated_by = me, updated_at = now()
   where id = r.id;
  perform write_audit('facilities.campus.address', 'Allowed', r.key);
  return jsonb_build_object('allowed', true, 'key', r.key, 'address', nullif(addr, ''));
end $$;
grant execute on function set_campus_address(text, text) to authenticated;
revoke execute on function set_campus_address(text, text) from public, anon;

select _hand_functions_to_app();
