-- Applied to the dev project on 2026-11-28 as migration 20261128184112_it_stack_functions.

create or replace function geo_miles(a_lat double precision, a_lng double precision, b_lat double precision, b_lng double precision)
returns numeric language sql immutable as $$
  select case when a_lat is null or b_lat is null then null else
    round((3958.8 * 2 * asin(sqrt(power(sin(radians(b_lat - a_lat) / 2), 2)
      + cos(radians(a_lat)) * cos(radians(b_lat)) * power(sin(radians(b_lng - a_lng) / 2), 2))))::numeric, 2) end
$$;

create or replace function app_departments(p_app text) returns text[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(department_id), '{}') from catalog_departments where app_id = p_app
$$;

create or replace function has_capability(p_person uuid, p_cap text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare app text; eff text;
begin
  select app_id into app from capabilities where key = p_cap;
  if app is null or p_person is null then return false; end if;
  if not exists (select 1 from people where id = p_person and active and level between 1 and 5) then return false; end if;
  select effect into eff from person_capabilities
   where person_id = p_person and capability = p_cap and (ends is null or ends >= current_date);
  if eff = 'deny' then return false; end if;
  if eff = 'grant' then return true; end if;
  return exists (select 1 from role_assignments a join roles r on r.name = a.role
                   join role_capabilities rc on rc.base = r.base and rc.capability = p_cap
                  where a.person_id = p_person and assignment_active(a) and a.department_id = any (app_departments(app)))
      or exists (select 1 from unnest(app_departments(app)) d(id)
                  where chief_over(p_person, d.id)
                    and exists (select 1 from role_capabilities rc where rc.base = 'Director' and rc.capability = p_cap));
end $$;

create or replace function my_capabilities(p_app text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(key order by sort), '[]') from capabilities
   where app_id = p_app and has_capability(current_person_id(), key)
$$;

create or replace function capability_matrix(p_person uuid, p_app text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); lvl int := current_level(); out jsonb;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if p_person <> me and coalesce(lvl, 0) <> 6 and not has_capability(me, p_app || '.team.manage') then
    return jsonb_build_object('allowed', false, 'reason', 'Only the System Architect or someone who manages this team can see another person''s access.');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'key', c.key, 'area', c.area, 'label', c.label, 'description', c.description, 'sensitive', c.sensitive,
      'from_role', exists (select 1 from role_assignments a join roles r on r.name = a.role
                             join role_capabilities rc on rc.base = r.base and rc.capability = c.key
                            where a.person_id = p_person and assignment_active(a) and a.department_id = any (app_departments(p_app)))
                   or exists (select 1 from unnest(app_departments(p_app)) d(id) where chief_over(p_person, d.id)
                                and exists (select 1 from role_capabilities rc where rc.base = 'Director' and rc.capability = c.key)),
      'override', pc.effect, 'reason', pc.reason, 'by', (select full_name from people where id = pc.granted_by),
      'effective', has_capability(p_person, c.key)) order by c.sort), '[]')
    into out
  from capabilities c
  left join person_capabilities pc on pc.person_id = p_person and pc.capability = c.key and (pc.ends is null or pc.ends >= current_date)
  where c.app_id = p_app;
  return jsonb_build_object('allowed', true, 'person', p_person,
    'roles', (select coalesce(jsonb_agg(jsonb_build_object('department', a.department_id, 'role', a.role, 'base', r.base)), '[]')
                from role_assignments a join roles r on r.name = a.role where a.person_id = p_person and assignment_active(a)),
    'capabilities', out);
end $$;

create or replace function set_person_capability(p_person uuid, p_capability text, p_effect text, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); lvl int := current_level(); c capabilities; depts text[]; mine int; theirs int; ok boolean := false;
begin
  select * into c from capabilities where key = p_capability;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such permission.'); end if;
  if p_effect is not null and p_effect not in ('grant', 'deny') then return jsonb_build_object('allowed', false, 'reason', 'Choose grant, deny or default.'); end if;
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if p_person = me then return refuse('core.access.set', 'You can''t change your own permissions.', p_capability); end if;
  if (select level from people where id = p_person) = 6 then return refuse('core.access.set', 'The System Architect sets things up and holds no stack permissions.', p_capability); end if;
  depts := app_departments(c.app_id);
  if lvl = 6 then ok := true;
  elsif has_capability(me, c.app_id || '.team.manage') then
    select max(person_rank(me, d)), max(person_rank(p_person, d)) into mine, theirs from unnest(depts) d;
    ok := exists (select 1 from unnest(depts) d where chief_over(me, d)) or (coalesce(theirs, 0) > 0 and mine > theirs);
  end if;
  if not ok then
    return refuse('core.access.set', 'Only the System Architect, or someone who manages this team and ranks above the person, can change their access.', p_capability);
  end if;
  if c.sensitive and p_effect = 'grant' and coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', format('"%s" is a sensitive permission. Say why the person needs it.', c.label));
  end if;
  if p_effect is null then
    delete from person_capabilities where person_id = p_person and capability = p_capability;
  else
    insert into person_capabilities (person_id, capability, effect, reason, granted_by)
      values (p_person, p_capability, p_effect, nullif(trim(p_reason), ''), me)
      on conflict (org_id, person_id, capability) do update set effect = excluded.effect, reason = excluded.reason,
        granted_by = excluded.granted_by, granted_at = now(), ends = null;
  end if;
  perform write_audit('core.access.set', 'Allowed', format('%s %s %s; %s', p_person, coalesce(p_effect, 'default'), p_capability, coalesce(p_reason, '')));
  perform _publish('core.access.changed', jsonb_build_object('person', p_person, 'capability', p_capability, 'effect', p_effect), null);
  return jsonb_build_object('allowed', true, 'effective', has_capability(p_person, p_capability));
end $$;

create or replace function set_role_capability(p_base text, p_capability text, p_on boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('system.access.defaults', 'Only the System Architect sets role defaults.', p_capability); end if;
  if role_rank(p_base) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Unknown base role.'); end if;
  if p_on then insert into role_capabilities (base, capability) values (p_base, p_capability) on conflict do nothing;
  else delete from role_capabilities where base = p_base and capability = p_capability; end if;
  perform write_audit('system.access.defaults', 'Allowed', format('%s %s %s', p_base, p_capability, p_on));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function it_setting(p_key text, p_default jsonb) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce((select value from settings where key = p_key), p_default)
$$;

create or replace function it_response_hours(p_priority text) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce((it_setting('it_response_hours', '{"Critical":4,"High":8,"Medium":24,"Low":72}') ->> p_priority)::numeric, 24)
$$;

create or replace function campus_point(p_location uuid, out lat double precision, out lng double precision)
language sql stable security definer set search_path = public as $$
  select (data ->> 'lat')::double precision, (data ->> 'lng')::double precision from records where id = p_location
$$;

create or replace function create_it_ticket(p_title text, p_detail text default null, p_category text default 'Device', p_priority text default 'Medium',
  p_location_key text default null, p_room text default null, p_device_key text default null, p_requester text default null,
  p_channel text default 'Web form', p_assign_to uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); lvl int := current_level(); tid text; ev bigint; loc uuid; dev uuid;
begin
  if me is null or coalesce(lvl, 0) not between 1 and 5 then return refuse('technology.ticket.create', 'Sign in as district staff to open a ticket.', p_title); end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say what the problem is.'); end if;
  if p_priority not in ('Low', 'Medium', 'High', 'Critical') then return jsonb_build_object('allowed', false, 'reason', 'Priority is Low, Medium, High or Critical.'); end if;
  if p_requester is not null and not has_capability(me, 'technology.ticket.create') then
    return refuse('technology.ticket.create', 'You can open tickets for yourself. Opening them for others needs "Open tickets for others".', p_title);
  end if;
  if p_assign_to is not null and not has_capability(me, 'technology.ticket.assign') then
    return refuse('technology.ticket.assign', 'You don''t have "Assign and reassign tickets". Leave it unassigned and the help desk will dispatch it.', p_title);
  end if;
  if p_assign_to is not null and not has_capability(p_assign_to, 'technology.ticket.work') then
    return jsonb_build_object('allowed', false, 'reason', 'That person can''t work tickets.');
  end if;
  loc := record_id('location', p_location_key);
  dev := case when p_device_key is null then null else record_id('device', p_device_key) end;
  if loc is null and dev is not null then loc := record_id('location', (select data ->> 'location' from records where id = dev)); end if;
  insert into it_tickets (title, detail, category, priority, status, location, room, device, requester, requester_person, assigned_to, channel, created_by, due_at)
    values (trim(p_title), p_detail, coalesce(p_category, 'Device'), p_priority, case when p_assign_to is null then 'New' else 'Assigned' end,
            loc, p_room, dev, coalesce(p_requester, (select full_name from people where id = me)),
            case when p_requester is null then me end, p_assign_to, p_channel, me, now() + make_interval(hours => it_response_hours(p_priority)::int))
    returning id into tid;
  ev := _publish('technology.ticket.opened', jsonb_build_object('ticket', tid, 'priority', p_priority, 'location', loc, 'assigned_to', p_assign_to), null);
  update it_tickets set trace = ev where id = tid;
  perform write_audit('technology.ticket.create', 'Allowed', tid);
  return jsonb_build_object('allowed', true, 'id', tid, 'event', ev);
end $$;

create or replace function update_it_ticket(p_id text, p_status text default null, p_priority text default null, p_assign_to uuid default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t it_tickets; ev bigint;
begin
  select * into t from it_tickets where id = p_id for update;
  if not found then raise exception 'No ticket %', p_id; end if;
  if t.status = 'Closed' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is closed.'); end if;
  if p_assign_to is not null and p_assign_to is distinct from t.assigned_to then
    if not (has_capability(me, 'technology.ticket.assign') or (p_assign_to = me and has_capability(me, 'technology.ticket.work'))) then
      return refuse('technology.ticket.assign', 'You can take a ticket yourself, but assigning it to someone else needs "Assign and reassign tickets".', p_id);
    end if;
    if not has_capability(p_assign_to, 'technology.ticket.work') then return jsonb_build_object('allowed', false, 'reason', 'That person can''t work tickets.'); end if;
  end if;
  if p_priority is not null and p_priority <> t.priority and not has_capability(me, 'technology.ticket.assign') then
    return refuse('technology.ticket.assign', 'Changing priority needs "Assign and reassign tickets".', p_id);
  end if;
  if p_status in ('Resolved', 'Closed') and not has_capability(me, 'technology.ticket.close') then
    return refuse('technology.ticket.close', 'Resolving needs "Resolve and close tickets".', p_id);
  end if;
  if p_status in ('Resolved', 'Closed') and coalesce(trim(p_note), '') = '' and t.resolution is null then
    return jsonb_build_object('allowed', false, 'reason', 'Add a note saying what fixed it.');
  end if;
  if p_status is not null and p_status not in ('Resolved', 'Closed') and p_status <> t.status and not has_capability(me, 'technology.ticket.work') then
    return refuse('technology.ticket.work', 'Changing status needs "Work tickets".', p_id);
  end if;
  update it_tickets set
    assigned_to = coalesce(p_assign_to, assigned_to),
    status = coalesce(p_status, case when p_assign_to is not null and t.status = 'New' then 'Assigned' else status end),
    priority = coalesce(p_priority, priority),
    due_at = case when p_priority is not null and p_priority <> t.priority then created_at + make_interval(hours => it_response_hours(p_priority)::int) else due_at end,
    resolved_at = case when p_status in ('Resolved', 'Closed') then coalesce(resolved_at, now()) when p_status is not null then null else resolved_at end,
    resolution = case when p_status in ('Resolved', 'Closed') then coalesce(nullif(trim(p_note), ''), resolution) else resolution end,
    note = coalesce(nullif(trim(p_note), ''), note)
  where id = p_id;
  if p_status in ('Resolved', 'Closed') then
    update it_time_entries set ended_at = now(), minutes = greatest(1, round(extract(epoch from now() - started_at) / 60))
     where ticket = p_id and ended_at is null;
  end if;
  ev := _publish('technology.ticket.updated', jsonb_build_object('ticket', p_id, 'status', coalesce(p_status, t.status), 'assigned_to', coalesce(p_assign_to, t.assigned_to)), t.trace);
  perform write_audit('technology.ticket.update', 'Allowed', concat_ws('; ', p_id, p_status, p_priority, p_assign_to::text));
  return jsonb_build_object('allowed', true, 'event', ev);
end $$;

create or replace function it_labor_rate(p_person uuid) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce(_hr_regular_rate(p_person, current_date), (it_setting('it_labor_rate', '32') #>> '{}')::numeric, 32)
$$;

create or replace function start_it_timer(p_ticket text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t it_tickets;
begin
  if not has_capability(me, 'technology.ticket.work') then return refuse('technology.ticket.work', 'Logging time needs "Work tickets".', p_ticket); end if;
  select * into t from it_tickets where id = p_ticket;
  if not found then raise exception 'No ticket %', p_ticket; end if;
  if t.status in ('Resolved', 'Closed') then return jsonb_build_object('allowed', false, 'reason', p_ticket || ' is ' || lower(t.status) || '.'); end if;
  update it_time_entries set ended_at = now(), minutes = greatest(1, round(extract(epoch from now() - started_at) / 60))
   where person_id = me and ended_at is null;
  insert into it_time_entries (ticket, person_id, rate) values (p_ticket, me, it_labor_rate(me));
  if t.status in ('New', 'Assigned') then
    update it_tickets set status = 'In progress', assigned_to = coalesce(assigned_to, me) where id = p_ticket;
  end if;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function stop_it_timer(p_ticket text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); m numeric;
begin
  update it_time_entries set ended_at = now(), minutes = greatest(1, round(extract(epoch from now() - started_at) / 60)), note = coalesce(p_note, note)
   where person_id = me and ticket = p_ticket and ended_at is null returning minutes into m;
  if m is null then return jsonb_build_object('allowed', false, 'reason', 'No timer is running on ' || p_ticket || '.'); end if;
  return jsonb_build_object('allowed', true, 'minutes', m);
end $$;

create or replace function log_it_time(p_ticket text, p_minutes numeric, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not has_capability(me, 'technology.ticket.work') then return refuse('technology.ticket.work', 'Logging time needs "Work tickets".', p_ticket); end if;
  if p_minutes is null or p_minutes <= 0 or p_minutes > 720 then return jsonb_build_object('allowed', false, 'reason', 'Enter 1 to 720 minutes.'); end if;
  if not exists (select 1 from it_tickets where id = p_ticket and status <> 'Closed') then return jsonb_build_object('allowed', false, 'reason', 'No open ticket ' || p_ticket || '.'); end if;
  insert into it_time_entries (ticket, person_id, started_at, ended_at, minutes, rate, note)
    values (p_ticket, me, now() - make_interval(mins => p_minutes::int), now(), p_minutes, it_labor_rate(me), p_note);
  perform write_audit('technology.time.log', 'Allowed', format('%s %s min', p_ticket, p_minutes));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function use_it_supply(p_ticket text, p_item_key text, p_qty numeric) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t it_tickets; it uuid := record_id('item', p_item_key); inv inventory; ev bigint; sid bigint; rq text;
begin
  if not has_capability(me, 'technology.supply.use') then return refuse('technology.supply.use', 'Using supplies needs "Use supplies on tickets".', p_ticket); end if;
  select * into t from it_tickets where id = p_ticket;
  if not found then raise exception 'No ticket %', p_ticket; end if;
  if t.status in ('Resolved', 'Closed') then return jsonb_build_object('allowed', false, 'reason', p_ticket || ' is ' || lower(t.status) || '.'); end if;
  if p_qty is null or p_qty <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter a quantity.'); end if;
  select * into inv from inventory where item = it order by on_hand desc limit 1;
  if not found or inv.on_hand < p_qty then
    return refuse('technology.supply.use', format('Only %s on hand.', coalesce(inv.on_hand, 0)), p_item_key);
  end if;
  insert into it_ticket_supplies (ticket, item, location, qty, unit_cost, used_by) values (p_ticket, it, inv.location, p_qty, inv.unit_cost, me) returning id into sid;
  ev := _publish('technology.supply.used', jsonb_build_object('ticket', p_ticket, 'item', it, 'location', inv.location, 'qty', p_qty, 'unit_cost', inv.unit_cost, 'device', t.device), t.trace);
  update it_ticket_supplies set trace = ev where id = sid;
  perform write_audit('technology.supply.use', 'Allowed', format('%s x%s on %s', p_item_key, p_qty, p_ticket));
  select l.requisition into rq from requisition_lines l join requisitions r on r.id = l.requisition
   where l.item = it and r.status = 'Awaiting department approval' and r.source = 'Auto reorder' order by l.id desc limit 1;
  return jsonb_build_object('allowed', true, 'event', ev,
    'on_hand', (select on_hand from inventory where item = it and location = inv.location),
    'reorder_point', inv.reorder_point,
    'requisition', case when exists (select 1 from events e where e.caused_by = ev and e.name = 'procurement.stock.low') then rq end);
end $$;

create or replace function save_device(p_key text, p_name text, p_category text, p_location_key text, p_model text default null, p_serial text default null,
  p_assigned text default null, p_purchased date default null, p_warranty_ends date default null, p_cost numeric default null,
  p_replacement_cost numeric default null, p_life_years int default 4, p_status text default 'In service')
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); d jsonb;
begin
  if not has_capability(me, 'technology.device.manage') then return refuse('technology.device.manage', 'Adding devices needs "Add and edit devices".', p_key); end if;
  if coalesce(trim(p_key), '') = '' or coalesce(trim(p_name), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Enter an asset tag and a name.'); end if;
  perform record_id('location', p_location_key);
  d := jsonb_strip_nulls(jsonb_build_object('category', p_category, 'location', p_location_key, 'model', p_model, 'serial', p_serial, 'assigned', p_assigned,
        'purchased', p_purchased, 'warranty_ends', p_warranty_ends, 'cost', p_cost, 'replacement_cost', p_replacement_cost, 'life_years', p_life_years, 'status', p_status));
  insert into records (kind, key, name, data, owner_stack, created_by, updated_by)
    values ('device', trim(p_key), trim(p_name), d, 'technology', me, me)
    on conflict (org_id, kind, key) do update set name = excluded.name, data = excluded.data, updated_by = me, updated_at = now();
  perform write_audit('technology.device.save', 'Allowed', p_key);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function adjust_it_stock(p_item_key text, p_on_hand numeric, p_reorder_point numeric, p_reorder_qty numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); it uuid := record_id('item', p_item_key);
begin
  if not has_capability(me, 'technology.inventory.adjust') then return refuse('technology.inventory.adjust', 'Changing stock needs "Adjust stock and reorder points".', p_item_key); end if;
  if (select data ->> 'department' from records where id = it) is distinct from 'technology' then
    return jsonb_build_object('allowed', false, 'reason', 'That item isn''t an IT supply.');
  end if;
  update inventory set on_hand = coalesce(p_on_hand, on_hand), reorder_point = coalesce(p_reorder_point, reorder_point), reorder_qty = coalesce(p_reorder_qty, reorder_qty)
   where item = it;
  perform write_audit('technology.inventory.adjust', 'Allowed', format('%s on hand %s, reorder at %s, order %s', p_item_key, p_on_hand, p_reorder_point, p_reorder_qty));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function _save_recommendation(p_kind text, p_id text, p_stage text, p_verdict text, p_tone text, p_summary text, p_reasons jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  insert into recommendations (subject_kind, subject_id, stage, verdict, tone, summary, reasons, computed_at)
    values (p_kind, p_id, p_stage, p_verdict, p_tone, p_summary, p_reasons, now())
    on conflict (org_id, subject_kind, subject_id, stage) do update set verdict = excluded.verdict, tone = excluded.tone,
      summary = excluded.summary, reasons = excluded.reasons, computed_at = now()
    where recommendations.decided_at is null;
  return jsonb_build_object('kind', p_kind, 'id', p_id, 'stage', p_stage, 'verdict', p_verdict, 'tone', p_tone, 'summary', p_summary, 'reasons', p_reasons);
end $$;

create or replace function _record_decision(p_kind text, p_id text, p_stage text, p_decision text, p_note text)
returns void language sql security definer set search_path = public as $$
  update recommendations set decided_by = current_person_id(), decided_at = now(), decision = p_decision, decision_note = p_note,
    followed = (verdict in ('Approve', 'Place the order') and p_decision in ('Approved', 'Ordered'))
            or (verdict = 'Do not approve' and p_decision = 'Returned')
  where subject_kind = p_kind and subject_id = p_id and stage = p_stage
$$;

create or replace function recommend_requisition(p_req text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare q requisitions; p purchase_orders; k contract_terms; vp vendor_profiles; c record;
  l_item uuid; l_qty numeric; l_cost numeric; l_name text;
  reasons jsonb := '[]'; avail numeric; budget numeric; spent_pct numeric; year_pct numeric; fy int := fiscal_year();
  start_m int := coalesce(setting_num('fiscal_year_start_month', null)::int, 7); fy_start date; used90 numeric; monthly numeric; cover numeric;
  bad int := 0; warn int := 0; verdict text; tone text; summary text; stage text; acct text; ven text; thr numeric := board_threshold();
  dup text; first_bad text;
begin
  select * into q from requisitions where id = p_req;
  if not found then raise exception 'No requisition %', p_req; end if;
  select * into p from purchase_orders where requisition = q.id;
  acct := (select name from records where id = q.account); ven := (select name from records where id = q.vendor);
  stage := case when q.status = 'Awaiting department approval' then 'department'
                when p.id is not null and p.ordered_at is null and p.status = 'Issued' then 'order'
                when p.id is null and q.status <> 'Returned' then 'finance' else null end;
  if stage is null then
    return jsonb_build_object('kind', 'requisition', 'id', p_req, 'stage', 'done', 'verdict', 'Nothing to decide', 'tone', 'ok',
      'summary', case when q.status = 'Returned' then 'This request was returned.' else 'This purchase has already been ordered.' end, 'reasons', '[]');
  end if;
  avail := budget_available(q.account); budget := coalesce((select amount from budget_lines where account = q.account and fiscal_year = fy), 0);
  select l.item, l.qty, l.unit_cost, (select name from records where id = l.item) into l_item, l_qty, l_cost, l_name
    from requisition_lines l where l.requisition = q.id order by l.id limit 1;

  if stage = 'department' then
    if q.amount > avail then
      bad := bad + 1; first_bad := coalesce(first_bad, 'budget');
      reasons := reasons || jsonb_build_object('ok', false, 'text', format('Budget: %s available in %s, less than this request (%s). A budget transfer is needed first.', money_text(avail), acct, money_text(q.amount)));
    else
      reasons := reasons || jsonb_build_object('ok', true, 'text', format('Budget: %s available in %s; %s left after this request.', money_text(avail), acct, money_text(avail - q.amount)));
    end if;
    fy_start := make_date(fy - 1, start_m, 1);
    year_pct := least(100, greatest(0, round((current_date - fy_start) / 3.65)));
    if budget > 0 then
      spent_pct := round((budget - avail) / budget * 100);
      if spent_pct > year_pct + 15 then
        warn := warn + 1;
        reasons := reasons || jsonb_build_object('ok', null, 'text', format('Pace: %s%% of the year''s budget is used and %s%% of the year has passed. Spending is running ahead.', spent_pct, year_pct));
      else
        reasons := reasons || jsonb_build_object('ok', true, 'text', format('Pace: %s%% of the year''s budget is used and %s%% of the year has passed.', spent_pct, year_pct));
      end if;
    end if;
    if l_item is not null then
      select coalesce(sum(qty), 0) into used90 from (
        select s.qty from it_ticket_supplies s where s.item = l_item and s.used_at > now() - interval '90 days'
        union all select w.qty from work_order_parts w where w.item = l_item and w.issued_at > now() - interval '90 days') u;
      monthly := round(used90 / 3.0, 1);
      if monthly > 0 then
        cover := round(l_qty / monthly, 1);
        if cover > 12 then
          warn := warn + 1;
          reasons := reasons || jsonb_build_object('ok', null, 'text', format('Quantity: %s of %s is about %s months of use at %s a month. Consider a smaller order.', l_qty, l_name, cover, monthly));
        else
          reasons := reasons || jsonb_build_object('ok', true, 'text', format('Quantity: %s covers about %s months at the current %s a month (%s used in the last 90 days).', l_qty, cover, monthly, used90));
        end if;
      end if;
      select r.id into dup from requisition_lines l join requisitions r on r.id = l.requisition left join purchase_orders o on o.requisition = r.id
       where l.item = l_item and r.id <> q.id and r.status in ('Awaiting department approval', 'Pending approval', 'PO issued')
         and coalesce(o.status, 'Issued') = 'Issued' limit 1;
      if dup is not null then
        bad := bad + 1; first_bad := coalesce(first_bad, 'duplicate order');
        reasons := reasons || jsonb_build_object('ok', false, 'text', format('Duplicate: %s is already on order in %s.', l_name, dup));
      else
        reasons := reasons || jsonb_build_object('ok', true, 'text', format('Not a duplicate: no other open order for %s.', l_name));
      end if;
    end if;
    reasons := reasons || jsonb_build_object('ok', true, 'text', coalesce(q.note, 'Requested by ' || coalesce((select full_name from people where id = q.requested_by), 'the department') || '.') ||
      ' After you approve, Finance checks it against contracts and procurement law before a purchase order is issued.');
    verdict := case when bad > 0 then 'Do not approve' when warn > 0 then 'Review' else 'Approve' end;
    summary := case when bad > 0 then 'Don''t approve yet: there''s a ' || first_bad || ' problem.'
                    when warn > 0 then 'Approve if you agree with the note below. The budget is there.'
                    else format('Approve. %s fits the budget and matches recent use.', money_text(q.amount)) end;

  elsif stage = 'finance' then
    select * into c from requisition_checks(q.vendor, q.account, q.amount);
    if c.status = 'Pending approval' then
      reasons := reasons || jsonb_build_object('ok', true, 'text', 'Procurement: ' || coalesce(c.note, 'No contract needed; spending with this vendor stays under the competitive threshold (TEC 44.031).'));
    else
      bad := bad + 1;
      reasons := reasons || jsonb_build_object('ok', false, 'text', c.status || ': ' || c.note);
    end if;
    select * into k from contract_terms t where t.vendor = q.vendor and t.starts <= current_date order by t.ends desc limit 1;
    if found and k.ends between current_date and current_date + 60 then
      warn := warn + 1;
      reasons := reasons || jsonb_build_object('ok', null, 'text', format('Contract ends %s. Start the renewal or rebid now.', to_char(k.ends, 'Mon DD, YYYY')));
    end if;
    select * into vp from vendor_profiles where vendor = q.vendor;
    if not coalesce(vp.w9_on_file, false) then
      bad := bad + 1; reasons := reasons || jsonb_build_object('ok', false, 'text', format('Vendor: no W-9 on file for %s. It can''t be paid until one is.', ven));
    elsif not coalesce(vp.ciq_on_file, false) and not coalesce(vp.exempt, false) then
      warn := warn + 1; reasons := reasons || jsonb_build_object('ok', null, 'text', format('Vendor: no conflict of interest questionnaire (Form CIQ, Local Gov''t Code ch. 176) on file for %s. Ask for one before the next order.', ven));
    else
      reasons := reasons || jsonb_build_object('ok', true, 'text', format('Vendor: W-9 and conflict of interest questionnaire on file for %s.', ven));
    end if;
    if q.amount >= thr then
      bad := bad + 1; reasons := reasons || jsonb_build_object('ok', false, 'text', format('Approval: %s is at or over the %s board threshold. It needs board approval.', money_text(q.amount), money_text(thr)));
    else
      reasons := reasons || jsonb_build_object('ok', true, 'text', format('Approval: under the %s board threshold; a Purchasing Manager or above can approve (default limit %s).', money_text(thr),
        money_text(coalesce((select (value ->> 'Manager')::numeric from settings where key = 'default_limits'), 0))));
    end if;
    if q.dept_approved_by is not null then
      reasons := reasons || jsonb_build_object('ok', true, 'text', format('Department: approved by %s on %s%s.', (select full_name from people where id = q.dept_approved_by),
        to_char(q.dept_approved_at, 'Mon DD'), coalesce(' ("' || q.dept_note || '")', '')));
    end if;
    verdict := case when bad > 0 then 'Do not approve' when warn > 0 then 'Review' else 'Approve' end;
    summary := case when bad > 0 then 'Don''t issue a purchase order: a procurement rule isn''t met.'
                    when warn > 0 then 'Issue the purchase order, and handle the note below.'
                    else format('Issue the purchase order. %s with %s passes every procurement check.', money_text(q.amount), ven) end;

  else
    reasons := reasons || jsonb_build_object('ok', true, 'text', format('%s for %s is approved and the money is set aside (encumbered) in %s.', p.id, money_text(p.amount), acct));
    select * into k from contract_terms t where t.contract = p.contract;
    if found then
      reasons := reasons || jsonb_build_object('ok', true, 'text', format('Order from %s under %s (%s). Quote %s on the order so the invoice matches.', ven, k.method, k.board_action, p.id));
    else
      reasons := reasons || jsonb_build_object('ok', true, 'text', format('Order from %s. No contract applies; it''s under the competitive threshold. Quote %s on the order.', ven, p.id));
    end if;
    if l_item is not null then
      reasons := reasons || jsonb_build_object('ok', true, 'text', format('Order %s of %s at %s each. A different price needs a change to the purchase order first.', l_qty, l_name, money_text(l_cost)));
    end if;
    reasons := reasons || jsonb_build_object('ok', true, 'text', 'Ship to the technology depot. Receive it here when it arrives: stock restocks automatically and Accounts Payable can match the invoice.');
    verdict := 'Place the order'; summary := format('Place the order with %s and enter the vendor''s confirmation number.', ven);
  end if;
  tone := case verdict when 'Do not approve' then 'bad' when 'Review' then 'warn' else 'ok' end;
  return _save_recommendation('requisition', p_req, stage, verdict, tone, summary, reasons);
end $$;

create or replace function recommend_assignee(p_ticket text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t it_tickets; tp record; best record; reasons jsonb := '[]'; others text;
begin
  select * into t from it_tickets where id = p_ticket;
  if not found then raise exception 'No ticket %', p_ticket; end if;
  select * into tp from campus_point(t.location);
  with cand as (
    select p.id, p.full_name,
      (select count(*) from it_tickets x where x.assigned_to = p.id and x.status not in ('Resolved', 'Closed')) as open_n,
      (select count(*) from it_tickets x where x.assigned_to = p.id and x.status not in ('Resolved', 'Closed') and x.location = t.location and x.id <> t.id) as here_n,
      case when s.sharing and s.sharing_until > now() and s.updated_at > now() - interval '3 hours' then geo_miles(s.lat, s.lng, tp.lat, tp.lng) end as miles
    from people p join role_assignments a on a.person_id = p.id and assignment_active(a) and a.department_id = any (app_departments('technology'))
    left join staff_locations s on s.person_id = p.id
    where p.active and p.level between 1 and 5 and has_capability(p.id, 'technology.ticket.work')
  )
  select *, open_n * 1.0 - here_n * 1.5 + coalesce(miles, 4) * 0.4 as score into best from cand order by 6, open_n, full_name limit 1;
  if best.id is null then
    return jsonb_build_object('verdict', 'No one available', 'tone', 'warn', 'summary', 'No one in the department can work tickets.', 'reasons', '[]');
  end if;
  reasons := reasons || jsonb_build_object('ok', true, 'text', format('Workload: %s open ticket%s.', best.open_n, case when best.open_n = 1 then '' else 's' end));
  if best.here_n > 0 then
    reasons := reasons || jsonb_build_object('ok', true, 'text', format('Already has %s open ticket%s at this campus, so one trip covers both.', best.here_n, case when best.here_n = 1 then '' else 's' end));
  end if;
  if best.miles is not null then
    reasons := reasons || jsonb_build_object('ok', true, 'text', format('About %s miles away (shared location).', best.miles));
  else
    reasons := reasons || jsonb_build_object('ok', null, 'text', 'Location not shared, so distance wasn''t counted.');
  end if;
  select string_agg(p.full_name || ': ' || (select count(*) from it_tickets x where x.assigned_to = p.id and x.status not in ('Resolved', 'Closed')) || ' open', '; ' order by p.full_name)
    into others
    from people p join role_assignments a on a.person_id = p.id and assignment_active(a) and a.department_id = any (app_departments('technology'))
   where p.id <> best.id and p.active and p.level between 1 and 5 and has_capability(p.id, 'technology.ticket.work');
  if others is not null then reasons := reasons || jsonb_build_object('ok', true, 'text', 'Others: ' || others || '.'); end if;
  return jsonb_build_object('verdict', 'Assign to ' || best.full_name, 'person', best.id, 'tone', 'ok',
    'summary', format('Assign to %s.', best.full_name), 'reasons', reasons);
end $$;

create or replace function recommend_device_action(p_ticket text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t it_tickets; d records; age numeric; life numeric; rep numeric; spent numeric; prior int; warranty date; reasons jsonb := '[]'; score int := 0;
begin
  select * into t from it_tickets where id = p_ticket;
  if t.device is null then return null; end if;
  select * into d from records where id = t.device;
  life := coalesce((d.data ->> 'life_years')::numeric, 4);
  age := round(((current_date - (d.data ->> 'purchased')::date) / 365.25)::numeric, 1);
  rep := coalesce((d.data ->> 'replacement_cost')::numeric, (d.data ->> 'cost')::numeric, 0);
  warranty := (d.data ->> 'warranty_ends')::date;
  select coalesce((select sum(s.qty * s.unit_cost) from it_ticket_supplies s join it_tickets x on x.id = s.ticket where x.device = t.device), 0)
       + coalesce((select sum(e.minutes / 60.0 * coalesce(e.rate, 32)) from it_time_entries e join it_tickets x on x.id = e.ticket where x.device = t.device and e.minutes is not null), 0)
    into spent;
  select count(*) into prior from it_tickets where device = t.device and id <> t.id and created_at > now() - interval '12 months';
  if warranty >= current_date then
    reasons := reasons || jsonb_build_object('ok', true, 'text', format('Under warranty until %s. Send it to the manufacturer before using district parts.', to_char(warranty, 'Mon DD, YYYY')));
    return jsonb_build_object('verdict', 'Warranty repair', 'tone', 'ok', 'summary', 'Use the warranty.', 'reasons', reasons);
  end if;
  if age is not null then
    if age >= life then score := score + 2; reasons := reasons || jsonb_build_object('ok', false, 'text', format('Age: %s years old, past its expected life of %s years.', age, life));
    else reasons := reasons || jsonb_build_object('ok', true, 'text', format('Age: %s of %s expected years.', age, life)); end if;
  end if;
  if rep > 0 then
    if spent >= rep * 0.5 then score := score + 2; reasons := reasons || jsonb_build_object('ok', false, 'text', format('Cost: %s spent on repairs so far, half or more of the %s replacement cost.', money_text(spent), money_text(rep)));
    else reasons := reasons || jsonb_build_object('ok', true, 'text', format('Cost: %s spent on repairs so far against a %s replacement.', money_text(spent), money_text(rep))); end if;
  end if;
  if prior >= 2 then score := score + 1; reasons := reasons || jsonb_build_object('ok', null, 'text', format('History: %s other tickets on this device in the last 12 months.', prior)); end if;
  return case when score >= 3 then jsonb_build_object('verdict', 'Replace', 'tone', 'warn', 'summary', 'Replace the device rather than repair it.', 'reasons', reasons)
              else jsonb_build_object('verdict', 'Repair', 'tone', 'ok', 'summary', 'Repair it. It''s worth fixing.', 'reasons', reasons) end;
end $$;

create or replace function approve_department_requisition(p_req text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare q requisitions; me uuid := current_person_id(); a jsonb; r jsonb; c record; ev bigint; app text;
begin
  select * into q from requisitions where id = p_req for update;
  if not found then raise exception 'No requisition %', p_req; end if;
  if q.status <> 'Awaiting department approval' then return jsonb_build_object('allowed', false, 'reason', p_req || ' is ' || q.status || '.'); end if;
  select app_id into app from catalog_departments where department_id = q.department limit 1;
  if not has_capability(me, app || '.requisition.approve') then
    return refuse(app || '.requisition.approve', 'Approving department purchases needs "Approve department purchases".', p_req);
  end if;
  a := authorize(app || '.requisition.approve', q.department, q.amount, array[q.requested_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  r := recommend_requisition(p_req);
  if r ->> 'verdict' = 'Do not approve' and coalesce(trim(p_note), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'The recommendation is not to approve. To approve anyway, add a note saying why.');
  end if;
  select * into c from requisition_checks(q.vendor, q.account, q.amount);
  update requisitions set dept_approved_by = me, dept_approved_at = now(), dept_note = nullif(trim(p_note), ''),
    status = c.status, note = c.note, contract = c.contract where id = q.id;
  perform _record_decision('requisition', p_req, 'department', 'Approved', p_note);
  ev := _publish(case when app = 'technology' then 'technology.requisition.approved' else 'procurement.requisition.submitted' end,
    jsonb_build_object('requisition', q.id, 'status', c.status, 'amount', q.amount), q.trace);
  perform recommend_requisition(p_req);
  return jsonb_build_object('allowed', true, 'status', c.status, 'note', c.note, 'event', ev);
end $$;

create or replace function return_department_requisition(p_req text, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare q requisitions; me uuid := current_person_id(); app text;
begin
  select * into q from requisitions where id = p_req for update;
  if not found then raise exception 'No requisition %', p_req; end if;
  if q.status <> 'Awaiting department approval' then return jsonb_build_object('allowed', false, 'reason', p_req || ' is ' || q.status || '.'); end if;
  select app_id into app from catalog_departments where department_id = q.department limit 1;
  if not has_capability(me, app || '.requisition.approve') then
    return refuse(app || '.requisition.approve', 'Returning department purchases needs "Approve department purchases".', p_req);
  end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why you''re returning it.'); end if;
  update requisitions set status = 'Returned', note = p_reason, dept_approved_by = me, dept_approved_at = now(), dept_note = p_reason where id = q.id;
  perform _record_decision('requisition', p_req, 'department', 'Returned', p_reason);
  perform write_audit(app || '.requisition.return', 'Allowed', concat_ws('; ', p_req, p_reason));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function approve_requisition(p_req text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare q requisitions; a jsonb; c record; po_id text; ev bigint;
begin
  select * into q from requisitions where id = p_req for update;
  if not found then raise exception 'No requisition %', p_req; end if;
  if q.status <> 'Pending approval' then
    return jsonb_build_object('allowed', false, 'reason', p_req || ' is ' || q.status || '.');
  end if;
  if q.dept_approved_by is not null then
    a := authorize('procurement.po.approve', 'purchasing', q.amount, array[q.requested_by, q.dept_approved_by]);
  else
    a := authorize('procurement.po.approve', q.department, q.amount, array[q.requested_by]);
  end if;
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from requisition_checks(q.vendor, q.account, q.amount);
  if c.status <> 'Pending approval' then
    update requisitions set status = c.status, note = c.note where id = q.id;
    return refuse('procurement.po.approve', c.note, p_req);
  end if;
  insert into purchase_orders (requisition, department, account, vendor, contract, amount, issued_by)
    values (q.id, q.department, q.account, q.vendor, c.contract, q.amount, current_person_id()) returning id into po_id;
  update requisitions set status = 'PO issued', approved_by = current_person_id(), contract = c.contract, note = c.note where id = q.id;
  perform _record_decision('requisition', p_req, 'finance', 'Approved', null);
  ev := _publish('procurement.po.released', jsonb_build_object('po', po_id, 'requisition', q.id, 'amount', q.amount), q.trace);
  update purchase_orders set trace = ev where id = po_id;
  return jsonb_build_object('allowed', true, 'po', po_id, 'event', ev);
end $$;

create or replace function place_purchase_order(p_po text, p_confirmation text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p purchase_orders; me uuid := current_person_id(); app text; ev bigint;
begin
  select * into p from purchase_orders where id = p_po for update;
  if not found then raise exception 'No purchase order %', p_po; end if;
  select app_id into app from catalog_departments where department_id = p.department limit 1;
  if not has_capability(me, coalesce(app, '-') || '.purchase.place') then
    return refuse('technology.purchase.place', 'Placing orders needs IT purchasing rights.', p_po);
  end if;
  if p.status <> 'Issued' then return jsonb_build_object('allowed', false, 'reason', p_po || ' is ' || lower(p.status) || '.'); end if;
  if p.ordered_at is not null then return jsonb_build_object('allowed', false, 'reason', p_po || ' was already ordered.'); end if;
  if me = p.issued_by then return refuse('technology.purchase.place', 'The person who approved the purchase order can''t also place it.', p_po); end if;
  if coalesce(trim(p_confirmation), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Enter the vendor''s order confirmation number.'); end if;
  update purchase_orders set ordered_by = me, ordered_at = now(), order_confirmation = trim(p_confirmation) where id = p.id;
  perform _record_decision('requisition', p.requisition, 'order', 'Ordered', p_note);
  ev := _publish('technology.order.placed', jsonb_build_object('po', p.id, 'confirmation', trim(p_confirmation)), p.trace);
  perform write_audit('technology.purchase.place', 'Allowed', format('%s confirmation %s', p_po, p_confirmation));
  return jsonb_build_object('allowed', true, 'event', ev);
end $$;

create or replace function receive_po(p_po text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare p purchase_orders; me uuid := current_person_id(); ev bigint; app text;
begin
  select * into p from purchase_orders where id = p_po for update;
  if not found then raise exception 'No purchase order %', p_po; end if;
  if p.status <> 'Issued' then return jsonb_build_object('allowed', false, 'reason', p_po || ' is ' || lower(p.status) || '.'); end if;
  if me is null or person_rank(me, p.department) < 1 then
    return refuse('procurement.goods.receive', 'Only staff in the requesting department can receive this order.', p_po);
  end if;
  select app_id into app from catalog_departments where department_id = p.department limit 1;
  if exists (select 1 from capabilities where key = app || '.purchase.receive') and not has_capability(me, app || '.purchase.receive') then
    return refuse('procurement.goods.receive', 'Receiving needs "Receive deliveries".', p_po);
  end if;
  if me = p.issued_by then
    return refuse('procurement.goods.receive', 'The person who approved the order can''t also receive it.', p_po);
  end if;
  update purchase_orders set status = 'Received', received_by = me, received_at = now() where id = p.id;
  ev := _publish('procurement.goods.received', jsonb_build_object('po', p.id, 'note', p_note), p.trace);
  perform write_audit('procurement.goods.receive', 'Allowed', p_po);
  return jsonb_build_object('allowed', true, 'event', ev);
end $$;

create or replace function procurement_on_stock_low(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; d jsonb; it uuid; loc uuid; inv inventory; ven uuid; acct uuid; rid text; ev bigint; nm text; dept text;
begin
  select * into e from events where id = p_event;
  it := (e.payload ->> 'item')::uuid; loc := (e.payload ->> 'location')::uuid;
  select data, name into d, nm from records where id = it;
  dept := d ->> 'department';
  if dept is null then return; end if;
  if exists (select 1 from requisition_lines l join requisitions r on r.id = l.requisition left join purchase_orders o on o.requisition = r.id
              where l.item = it and r.status in ('Awaiting department approval', 'Pending approval', 'PO issued') and coalesce(o.status, 'Issued') = 'Issued') then
    return;
  end if;
  select * into inv from inventory where item = it and location = loc;
  ven := record_id('vendor', d ->> 'vendor'); acct := record_id('account_code', d ->> 'account');
  insert into requisitions (title, department, account, vendor, amount, status, note, requested_by, source)
    values (format('Restock: %s x%s', nm, inv.reorder_qty), dept, acct, ven, inv.reorder_qty * inv.unit_cost, 'Awaiting department approval',
            format('Drafted automatically when stock fell to %s (reorder point %s).', inv.on_hand, inv.reorder_point), e.actor, 'Auto reorder')
    returning id into rid;
  insert into requisition_lines (requisition, item, location, qty, unit_cost) values (rid, it, loc, inv.reorder_qty, inv.unit_cost);
  ev := _publish('procurement.requisition.drafted', jsonb_build_object('requisition', rid, 'item', it, 'qty', inv.reorder_qty, 'department', dept), p_event);
  update requisitions set trace = ev where id = rid;
  perform recommend_requisition(rid);
end $$;

create or replace function procurement_on_goods_received(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; p purchase_orders; l record;
begin
  select * into e from events where id = p_event;
  select * into p from purchase_orders where id = e.payload ->> 'po';
  for l in select * from requisition_lines where requisition = p.requisition and received_qty < qty loop
    update inventory set on_hand = on_hand + (l.qty - l.received_qty), unit_cost = l.unit_cost where item = l.item and location = l.location;
    update requisition_lines set received_qty = qty where id = l.id;
  end loop;
end $$;

create or replace function nearby_it_tickets(p_lat double precision, p_lng double precision, p_miles numeric default null, p_except text default null)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x order by (x ->> 'miles')::numeric), '[]') from (
    select jsonb_build_object('id', t.id, 'title', t.title, 'priority', t.priority, 'status', t.status, 'room', t.room,
             'campus', l.name, 'assigned_to', t.assigned_to, 'miles', geo_miles(p_lat, p_lng, (l.data ->> 'lat')::float8, (l.data ->> 'lng')::float8)) as x
    from it_tickets t join records l on l.id = t.location
    where t.status not in ('Resolved', 'Closed') and t.id is distinct from p_except
      and (t.assigned_to is null or t.assigned_to = current_person_id())
      and geo_miles(p_lat, p_lng, (l.data ->> 'lat')::float8, (l.data ->> 'lng')::float8)
          <= coalesce(p_miles, (it_setting('it_nearby_miles', '2') #>> '{}')::numeric)) n
$$;

create or replace function set_location_sharing(p_on boolean, p_hours numeric default 8) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or coalesce(current_level(), 0) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Sign in as district staff.'); end if;
  if p_on then
    insert into staff_locations (person_id, sharing, sharing_until) values (me, true, now() + make_interval(mins => (least(greatest(coalesce(p_hours, 8), 0.5), 12) * 60)::int))
      on conflict (person_id) do update set sharing = true, sharing_until = excluded.sharing_until;
  else
    insert into staff_locations (person_id, sharing) values (me, false)
      on conflict (person_id) do update set sharing = false, sharing_until = null, lat = null, lng = null, accuracy_m = null, source = null, updated_at = now();
  end if;
  perform write_audit('technology.location.sharing', 'Allowed', case when p_on then 'on for ' || coalesce(p_hours, 8) || ' h' else 'off' end);
  return jsonb_build_object('allowed', true, 'sharing', p_on, 'until', (select sharing_until from staff_locations where person_id = me));
end $$;

create or replace function report_location(p_lat double precision, p_lng double precision, p_accuracy numeric default null, p_source text default 'device')
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); s staff_locations; near jsonb; c_name text; c_miles numeric;
begin
  select * into s from staff_locations where person_id = me;
  if not found or not s.sharing or s.sharing_until < now() then
    update staff_locations set sharing = false, lat = null, lng = null where person_id = me and sharing;
    return jsonb_build_object('allowed', false, 'reason', 'Location sharing is off. Turn it on to send your location.');
  end if;
  if p_lat not between -90 and 90 or p_lng not between -180 and 180 then return jsonb_build_object('allowed', false, 'reason', 'That isn''t a valid location.'); end if;
  if p_source = 'simulated' and not exists (select 1 from organizations where id = current_org() and kind in ('demo', 'sandbox')) then
    return jsonb_build_object('allowed', false, 'reason', 'Simulated locations are for the demo only.');
  end if;
  update staff_locations set lat = p_lat, lng = p_lng, accuracy_m = p_accuracy, source = p_source, updated_at = now() where person_id = me;
  select r.name, geo_miles(p_lat, p_lng, (r.data ->> 'lat')::float8, (r.data ->> 'lng')::float8) into c_name, c_miles
    from records r where r.kind = 'location' and r.data ? 'lat' order by 2 limit 1;
  near := nearby_it_tickets(p_lat, p_lng);
  return jsonb_build_object('allowed', true, 'nearest_campus', c_name, 'campus_miles', c_miles, 'nearby', near);
end $$;

create or replace function simulate_location_at(p_campus_key text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r records;
begin
  select * into r from records where kind = 'location' and key = p_campus_key;
  if not found or not r.data ? 'lat' then return jsonb_build_object('allowed', false, 'reason', 'That campus has no map point.'); end if;
  return report_location((r.data ->> 'lat')::float8 + 0.0008, (r.data ->> 'lng')::float8 - 0.0006, 15, 'simulated');
end $$;

create or replace function team_locations(p_app text default 'technology') returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); out jsonb;
begin
  if not has_capability(me, p_app || '.location.view') then
    return refuse(p_app || '.location.view', 'Seeing the team''s locations needs "See where the team is".', p_app);
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'person', p.id, 'name', p.full_name, 'title', p.title, 'role', a.role,
      'sharing', coalesce(s.sharing and s.sharing_until > now() and s.lat is not null, false),
      'lat', case when s.sharing and s.sharing_until > now() then s.lat end,
      'lng', case when s.sharing and s.sharing_until > now() then s.lng end,
      'updated_at', case when s.sharing and s.sharing_until > now() then s.updated_at end,
      'source', case when s.sharing and s.sharing_until > now() then s.source end,
      'open', (select count(*) from it_tickets x where x.assigned_to = p.id and x.status not in ('Resolved', 'Closed')),
      'working_on', (select x.id || ' ' || x.title from it_tickets x join it_time_entries e on e.ticket = x.id and e.ended_at is null and e.person_id = p.id limit 1)
    ) order by p.full_name), '[]') into out
  from people p
  join role_assignments a on a.person_id = p.id and assignment_active(a) and a.department_id = any (app_departments(p_app))
  left join staff_locations s on s.person_id = p.id
  where p.id <> me and p.active
    and (exists (select 1 from unnest(app_departments(p_app)) d where chief_over(me, d))
         or person_rank(me, a.department_id) > person_rank(p.id, a.department_id));
  perform write_audit(p_app || '.location.view', 'Allowed', 'team map');
  return jsonb_build_object('allowed', true, 'team', out,
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'name', r.name, 'lat', (r.data ->> 'lat')::float8, 'lng', (r.data ->> 'lng')::float8,
                   'open', (select count(*) from it_tickets t where t.location = r.id and t.status not in ('Resolved', 'Closed')))), '[]')
                 from records r where r.kind = 'location' and r.data ? 'lat'));
end $$;

create or replace view it_ticket_costs with (security_invoker = true) as
  select t.id as ticket,
    round(coalesce((select sum(coalesce(e.minutes, extract(epoch from now() - e.started_at) / 60)) from it_time_entries e where e.ticket = t.id), 0)) as minutes,
    round(coalesce((select sum(coalesce(e.minutes, extract(epoch from now() - e.started_at) / 60) / 60.0 * coalesce(e.rate, 32)) from it_time_entries e where e.ticket = t.id), 0)::numeric, 2) as labor_cost,
    round(coalesce((select sum(s.qty * s.unit_cost) from it_ticket_supplies s where s.ticket = t.id), 0)::numeric, 2) as supply_cost
  from it_tickets t;
grant select on it_ticket_costs to authenticated;

create or replace view it_ticket_sla with (security_invoker = true) as
  select t.id as ticket,
    case when t.status in ('Resolved', 'Closed') then case when t.resolved_at <= t.due_at then 'Met' else 'Missed' end
         when t.due_at < now() then 'Breached'
         when t.due_at < now() + interval '4 hours' then 'At risk' else 'On track' end as sla,
    round((extract(epoch from t.due_at - now()) / 3600)::numeric, 1) as hours_left
  from it_tickets t;
grant select on it_ticket_sla to authenticated;

insert into subscriptions (stack, pattern, purpose, handler)
  select 'procurement', 'technology.supply.used', 'Decrement inventory', 'procurement_on_part_issued'
  where not exists (select 1 from subscriptions where stack = 'procurement' and pattern = 'technology.supply.used');
update subscriptions set handler = 'procurement_on_stock_low', purpose = 'Draft a restock request for the department''s Director, with a recommendation'
  where stack = 'procurement' and pattern = 'procurement.stock.low';
update subscriptions set handler = 'procurement_on_goods_received', purpose = 'Restock inventory'
  where stack = 'procurement' and pattern = 'procurement.goods.received';
insert into subscriptions (stack, pattern, purpose, handler)
  select 'finance', 'technology.supply.used', 'Post supply cost to the ticket and device', null
  where not exists (select 1 from subscriptions where stack = 'finance' and pattern = 'technology.supply.used');
insert into subscriptions (stack, pattern, purpose, handler)
  select 'technology', 'procurement.po.released', 'Send the open purchase order to whoever has IT purchasing rights', null
  where not exists (select 1 from subscriptions where stack = 'technology' and pattern = 'procurement.po.released');

do $$
declare f text;
begin
  foreach f in array array['geo_miles(double precision,double precision,double precision,double precision)', 'app_departments(text)', 'has_capability(uuid,text)',
    'my_capabilities(text)', 'capability_matrix(uuid,text)', 'set_person_capability(uuid,text,text,text)', 'set_role_capability(text,text,boolean)',
    'create_it_ticket(text,text,text,text,text,text,text,text,text,uuid)', 'update_it_ticket(text,text,text,uuid,text)', 'start_it_timer(text)',
    'stop_it_timer(text,text)', 'log_it_time(text,numeric,text)', 'use_it_supply(text,text,numeric)', 'save_device(text,text,text,text,text,text,text,date,date,numeric,numeric,integer,text)',
    'adjust_it_stock(text,numeric,numeric,numeric)', 'recommend_requisition(text)', 'recommend_assignee(text)', 'recommend_device_action(text)',
    'approve_department_requisition(text,text)', 'return_department_requisition(text,text)', 'place_purchase_order(text,text,text)',
    'set_location_sharing(boolean,numeric)', 'report_location(double precision,double precision,numeric,text)', 'simulate_location_at(text)',
    'team_locations(text)', 'nearby_it_tickets(double precision,double precision,numeric,text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated, service_role', f);
  end loop;
  foreach f in array array['_save_recommendation(text,text,text,text,text,text,jsonb)', '_record_decision(text,text,text,text,text)',
    'procurement_on_stock_low(bigint)', 'procurement_on_goods_received(bigint)', 'it_setting(text,jsonb)', 'it_response_hours(text)',
    'it_labor_rate(uuid)', 'campus_point(uuid)'] loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to service_role', f);
  end loop;
end $$;
select _hand_functions_to_app();
