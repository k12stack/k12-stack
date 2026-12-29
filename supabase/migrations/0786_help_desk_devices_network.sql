-- 0786: the help desk, devices, the network map and cybersecurity say what is true.
-- Help desk: the ticket list read the newest 500 tickets and filtered them on the screen, so an older open ticket was in no list. The
-- server searches, filters and pages now, over the title, the details, the replies and what fixed it.
-- Devices: adding a tag already on file replaced that device, its serial number, cost and a Lost status included. It is refused now, and a
-- device is changed, moved or retired with a line in the audit log. The Devices sheet still updates a tag on file, with only the cells it holds.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0786: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ===================================================================== Tickets
create or replace function _like(p text) returns text language sql immutable set search_path = public as $$
  select '%' || replace(replace(replace(trim(p), '\', '\\'), '%', '\%'), '_', '\_') || '%' $$;

-- One page of the tickets this person may see: the department's staff see all, anyone else the ones they sent, opened or work.
create or replace function it_tickets_page(p_show text default 'Open', p_campus uuid default null, p_q text default null, p_limit int default 50, p_offset int default 0)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); lvl int := coalesce(current_level(), 0); all_ boolean; q text := nullif(trim(coalesce(p_q, '')), ''); w text; res jsonb;
begin
  if me is null or not (lvl between 1 and 5 or reads_all()) then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see tickets.'); end if;
  all_ := reads_all() or app_staff('technology');
  w := _like(q);
  with seen as materialized (
    select t.id, t.status in ('Resolved', 'Closed') as done, t.created_at, t.due_at, t.assigned_to
      from it_tickets t
     where t.org_id = current_org() and (all_ or t.requester_person = me or t.created_by = me or t.assigned_to = me)
       and (p_campus is null or t.location = p_campus)
       and (q is null or concat_ws(' ', t.id, t.old_number, t.title, t.detail, t.resolution, case when all_ then t.note end, t.room, t.requester, t.category) ilike w
            or exists (select 1 from it_ticket_replies r where r.ticket = t.id and r.body ilike w)
            or exists (select 1 from records d where d.id = t.device and concat_ws(' ', d.key, d.data ->> 'serial') ilike w)
            or exists (select 1 from people p where p.id = t.assigned_to and p.full_name ilike w))),
  picked as (
    select s.* from seen s where case p_show when 'All' then true when 'Resolved' then s.done when 'Not dispatched' then not s.done and s.assigned_to is null
      when 'Past due' then not s.done and s.due_at < now() when 'Mine' then not s.done and s.assigned_to = me else not s.done end),
  -- Open lists start with what is due first; the others with the newest
  page as (select k.id, row_number() over (order by case when p_show in ('All', 'Resolved') then null else k.due_at end nulls last, k.created_at desc, k.id) n
             from picked k order by n limit least(greatest(coalesce(p_limit, 50), 1), 200) offset greatest(coalesce(p_offset, 0), 0))
  select jsonb_build_object('allowed', true, 'total', (select count(*) from picked), 'open', (select count(*) from seen where not done),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'name', r.name) order by r.name), '[]') from records r
                  where r.kind = 'location' and r.org_id = current_org() and r.data ? 'lat' and r.key not in ('IT-DEPOT', 'WH-MAIN')),
    'rows', (select coalesce(jsonb_agg(_it_ticket_json(t, me) || jsonb_build_object('note', case when all_ then coalesce(t.note, '') else '' end) order by g.n), '[]')
               from page g join it_tickets t on t.id = g.id)) into res;
  return res;
end $$;

-- ===================================================================== Devices
-- Technology's devices by tag, name, serial number, model, place or who has them. p_show: in use, 'Retired', or 'No purchase date' (those
-- can't be aged, so Equipment doesn't list them).
create or replace function it_find_devices(p_q text default null, p_show text default null, p_limit int default 20, p_offset int default 0)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare q text := nullif(trim(coalesce(p_q, '')), ''); res jsonb;
begin
  if not (reads_all() or (coalesce(current_level(), 0) between 1 and 5 and app_staff('technology', 'business_office'))) then
    return jsonb_build_object('allowed', false, 'reason', 'The device list is for Technology and the Business Office. Type the asset tag on the sticker instead.', 'rows', '[]'::jsonb, 'total', 0);
  end if;
  with d as (
    select r.key as tag, r.name, r.data ->> 'model' as model, r.data ->> 'serial' as serial, coalesce(l.name, r.data ->> 'location') as site, r.data ->> 'assigned' as assigned,
           coalesce(r.data ->> 'status', 'In service') as status, r.data ->> 'retired_on' as retired_on
      from records r left join records l on l.kind = 'location' and l.key = r.data ->> 'location'
     where r.kind = 'device' and r.org_id = current_org()
       and case p_show when 'Retired' then coalesce(r.data ->> 'status', '') in ('Retired', 'Disposed')
             when 'No purchase date' then r.data ->> 'purchased' is null and coalesce(r.data ->> 'status', '') not in ('Retired', 'Disposed')
             else coalesce(r.data ->> 'status', '') not in ('Retired', 'Disposed') end)
  select jsonb_build_object('allowed', true, 'total', count(*),
    'rows', coalesce((select jsonb_agg(to_jsonb(x)) from (select f.* from d f where q is null or concat_ws(' ', f.tag, f.name, f.model, f.serial, f.site, f.assigned) ilike _like(q)
                       order by (lower(f.tag) = lower(q)) desc nulls last, f.tag limit least(greatest(coalesce(p_limit, 20), 1), 100) offset greatest(coalesce(p_offset, 0), 0)) x), '[]'))
    into res from d where q is null or concat_ws(' ', d.tag, d.name, d.model, d.serial, d.site, d.assigned) ilike _like(q);
  return res;
end $$;

-- One device, for the form that changes it
create or replace function it_device(p_tag text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare d records; may boolean := has_capability(current_person_id(), 'technology.device.manage');
begin
  if not _it_can_see_equipment() then return jsonb_build_object('allowed', false, 'reason', 'Seeing equipment needs a technology permission.'); end if;
  select * into d from records where kind = 'device' and org_id = current_org() and lower(key) = lower(trim(p_tag)) order by (key = trim(p_tag)) desc limit 1;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No device has the tag ' || coalesce(p_tag, '') || '.'); end if;
  return jsonb_build_object('allowed', true, 'may_change', may, 'tag', d.key, 'name', d.name, 'category', d.data ->> 'category', 'location', d.data ->> 'location',
    'site', (select l.name from records l where l.kind = 'location' and l.key = d.data ->> 'location' and l.org_id = d.org_id), 'model', d.data ->> 'model', 'serial', d.data ->> 'serial',
    'assigned', d.data ->> 'assigned', 'purchased', d.data ->> 'purchased', 'warranty_ends', d.data ->> 'warranty_ends', 'cost', d.data -> 'cost', 'replacement_cost', d.data -> 'replacement_cost',
    'life_years', coalesce(d.data -> 'life_years', '4'), 'status', coalesce(d.data ->> 'status', 'In service'), 'retired_on', d.data ->> 'retired_on', 'retired_why', d.data ->> 'retired_why',
    'checked_out', exists (select 1 from checkouts c where c.device = d.id and c.closed_on is null),
    'open_tickets', (select count(*) from it_tickets t where t.device = d.id and t.status not in ('Resolved', 'Closed')),
    'locations', case when may then (select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'name', r.name) order by r.name), '[]') from records r where r.kind = 'location' and r.org_id = current_org()) else '[]'::jsonb end);
end $$;

-- Changes only what is sent: a field sent empty is cleared, a field left out stays. Retiring asks why, and a device a student has stays theirs.
create or replace function change_device(p_tag text, p_changes jsonb, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); d records; nu jsonb; nm text; k text; v text; said text[] := '{}'; st text; was text; why text := nullif(trim(coalesce(p_why, '')), '');
begin
  if not has_capability(me, 'technology.device.manage') then return refuse('technology.device.manage', 'Changing a device needs "Add and edit devices".', p_tag); end if;
  select * into d from records where kind = 'device' and org_id = current_org() and key = trim(p_tag) for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No device has the tag ' || coalesce(p_tag, '') || '.'); end if;
  nu := coalesce(d.data, '{}'); nm := d.name; was := coalesce(nu ->> 'status', 'In service');
  for k, v in select key, nullif(trim(value), '') from jsonb_each_text(coalesce(p_changes, '{}')) loop
    if k = 'name' then
      if v is null then return jsonb_build_object('allowed', false, 'reason', 'A device needs a name.'); end if;
      if v is distinct from nm then said := said || format('name: %s, was %s', v, nm); nm := v; end if;
      continue;
    end if;
    if k not in ('category', 'location', 'model', 'serial', 'assigned', 'purchased', 'warranty_ends', 'cost', 'replacement_cost', 'life_years', 'status') then
      return jsonb_build_object('allowed', false, 'reason', 'A device has no field called ' || k || '.'); end if;
    if v is not distinct from nu ->> k or (k = 'status' and v is null) then continue; end if;
    if length(v) > 200 or (k = 'status' and length(v) > 40) then return jsonb_build_object('allowed', false, 'reason', 'Keep each answer short.'); end if;
    if k = 'location' and (v is null or not exists (select 1 from records l where l.kind = 'location' and l.key = v and l.org_id = d.org_id)) then
      return jsonb_build_object('allowed', false, 'reason', 'Choose the campus or building it is at.'); end if;
    if k in ('purchased', 'warranty_ends') and v is not null and not pg_input_is_valid(v, 'date') then return jsonb_build_object('allowed', false, 'reason', 'Write the dates as a day, such as 2026-08-10.'); end if;
    if k in ('cost', 'replacement_cost', 'life_years') and v is not null and (not pg_input_is_valid(v, 'numeric') or v::numeric < 0) then
      return jsonb_build_object('allowed', false, 'reason', 'Costs and years are numbers, zero or more.'); end if;
    if k = 'life_years' and v is not null then
      if v::numeric < 1 or v::numeric > 60 then return jsonb_build_object('allowed', false, 'reason', 'Expected life is 1 to 60 years.'); end if;
      v := round(v::numeric)::text;
    end if;
    if k in ('cost', 'replacement_cost') and v is not null and nu ->> k is not null and v::numeric = (nu ->> k)::numeric then continue; end if;
    said := said || format('%s: %s, was %s', replace(k, '_', ' '), coalesce(v, 'blank'), coalesce(nu ->> k, 'blank'));
    nu := case when v is null then nu - k when k in ('cost', 'replacement_cost', 'life_years') then nu || jsonb_build_object(k, v::numeric) else nu || jsonb_build_object(k, v) end;
  end loop;
  st := coalesce(nu ->> 'status', 'In service');
  if st in ('Retired', 'Disposed') and was not in ('Retired', 'Disposed') then
    if why is null then return jsonb_build_object('allowed', false, 'reason', 'Say why it is retired: broken, sold, recycled or replaced.'); end if;
    if exists (select 1 from checkouts c where c.device = d.id and c.closed_on is null) then
      return refuse('technology.device.manage', d.key || ' is checked out to a student. Take it back on Check-out first.', d.key); end if;
    nu := nu || jsonb_build_object('retired_on', current_date, 'retired_why', why);
  elsif st not in ('Retired', 'Disposed') then nu := nu - 'retired_on' - 'retired_why'; end if;
  if cardinality(said) = 0 then return jsonb_build_object('allowed', true, 'changed', 0); end if;
  update records set name = nm, data = nu, updated_by = me, updated_at = now() where id = d.id;
  perform write_audit('technology.device.change', 'Allowed', concat_ws('; ', d.key, array_to_string(said, '; '), why));
  return jsonb_build_object('allowed', true, 'changed', cardinality(said));
end $$;

do $do$ begin
  perform pg_temp.swap('save_device(text,text,text,text,text,text,text,date,date,numeric,numeric,integer,text)', $x$  perform record_id('location', p_location_key);$x$,
$x$  if exists (select 1 from records r where r.kind = 'device' and r.org_id = current_org() and lower(r.key) = lower(trim(p_key))) then
    return (select jsonb_build_object('allowed', false, 'device', r.key, 'reason', format('%s is already on file: %s, %s. Open it to change it, or use another tag.', r.key, r.name, lower(coalesce(r.data ->> 'status', 'In service'))))
              from records r where r.kind = 'device' and r.org_id = current_org() and lower(r.key) = lower(trim(p_key)) limit 1);
  end if;
  perform record_id('location', p_location_key);$x$);
  perform pg_temp.swap('save_device(text,text,text,text,text,text,text,date,date,numeric,numeric,integer,text)', $x$ values ('device', trim(p_key), trim(p_name), d, 'technology', me, me)
    on conflict (org_id, kind, key) do update set name = excluded.name, data = excluded.data, updated_by = me, updated_at = now();$x$, $x$ values ('device', trim(p_key), trim(p_name), d, 'technology', me, me);$x$);
  -- The Devices sheet: a tag on file takes the cells the row holds, and keeps the rest
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  when 'devices' then
$x$, $x$  when 'devices' then
    if exists (select 1 from records d where d.kind = 'device' and d.org_id = current_org() and d.key = _cell(r,'asset_tag')) then
      perform _ok(change_device(_cell(r,'asset_tag'), jsonb_strip_nulls(jsonb_build_object('name', _cell(r,'name'), 'category', _cell(r,'category'), 'location', _cell(r,'location_key'), 'model', _cell(r,'model'),
        'serial', _cell(r,'serial'), 'assigned', _cell(r,'assigned_to'), 'purchased', _cell(r,'purchased'), 'warranty_ends', _cell(r,'warranty_ends'), 'cost', _cell(r,'cost'), 'replacement_cost', _cell(r,'replacement_cost'),
        'life_years', _cell(r,'life_years'), 'status', _cell(r,'status'))), 'The Devices sheet'));
      return 'Device ' || _cell(r,'asset_tag') || ', already on file. Its row was brought up to date.';
    end if;
$x$);
  -- New ticket on the phone: the device is typed or found on the server, so the whole list isn't sent with every screen
  perform pg_temp.swap('technology_app_overview()', $x$      'devices', (select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'name', r.name) order by r.name), '[]')
                    from records r where r.kind = 'device' and coalesce(current_level(), 0) between 1 and 5
                     and app_staff('technology', 'business_office')),$x$, $x$      'devices', '[]'::jsonb,$x$);
  perform pg_temp.swap('technology_app_automations()', 'Set the response deadline from its priority', 'Set when it is due from its priority');
  perform pg_temp.swap('technology_tickets_answer(jsonb)', 'Past the response time for their priority.', 'Past the time their priority allows for a fix.');
  update import_kinds set description = replace(description, 'A tag already on file is replaced by its row,', 'A tag already on file takes the cells its row holds and keeps the rest,') where kind = 'devices';
  update settings set label = 'Hours to fix an IT ticket, by priority' where key = 'it_response_hours' and label = 'IT response time by priority (hours)';
end $do$;

-- ===================================================================== The network
-- Nothing asks a district's devices whether they are up: the collector finds them, and K12 Stack keeps the list. So a found device is
-- "Not checked", and health, availability and alerts are left empty until something watches. The demo's sample network keeps moving.
alter table net_nodes drop constraint net_nodes_status_check;
alter table net_nodes add constraint net_nodes_status_check check (status in ('Up', 'Down', 'Degraded', 'Unreachable', 'Maintenance', 'Not checked'));
-- A battery unit the collector found reports its runtime, and maybe its load; its size and its battery's date are typed in later
alter table net_ups alter column capacity_va drop not null, alter column rated_runtime_min drop not null, alter column load_pct drop not null, alter column charge_pct drop not null;

create or replace function _net_sample() returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from organizations where id = current_org() and kind in ('demo', 'sandbox')) $$;
-- Is anything telling us whether devices are up?
create or replace function _net_watched() returns boolean language sql stable security definer set search_path = public as $$
  select _net_sample() or exists (select 1 from net_nodes where monitored and status not in ('Not checked', 'Maintenance') and last_poll > now() - interval '1 day') $$;

create or replace function _net_code(s text) returns text language sql immutable set search_path = public as $$
  select case s when 'Up' then 'U' when 'Down' then 'D' when 'Degraded' then 'G' when 'Unreachable' then 'X' when 'Not checked' then 'N' else 'M' end $$;

create or replace function _net_health() returns numeric language sql stable security definer set search_path = public as $$
  select case when sum(criticality * criticality) > 0 then
         greatest(0, round((100 * (1 - coalesce(sum(case when status in ('Down', 'Unreachable') then criticality * criticality when status = 'Degraded' then criticality * criticality * 0.4 else 0 end), 0)
                                 / sum(criticality * criticality))
                     - least(10, 2 * (select count(*) from net_ups where on_battery)))::numeric, 1)) end
    from net_nodes where monitored and status not in ('Maintenance', 'Not checked') $$;

-- The runtime from the unit's size, load and battery age; without those, what the unit itself reports
create or replace function _ups_proj(u net_ups) returns numeric language sql stable security definer set search_path = public as $$
  select case when u.rated_runtime_min is null or u.load_pct is null then round(u.runtime_min) else
         round((u.rated_runtime_min * power(100.0 / greatest(u.load_pct, 5), 1.45)
         * greatest(0.3, 1 - 0.55 * power(least(round(((current_date - coalesce(u.battery_installed, current_date)) / 30.44)::numeric, 0) / nullif(u.battery_life_months, 0), 1.6), 1.6))
         * (coalesce(u.charge_pct, 100) / 100.0))::numeric) end $$;

do $do$ begin
  perform pg_temp.swap('ups_eval(uuid)', $x$round(((current_date - coalesce(u.battery_installed, current_date)) / 30.44)::numeric, 0)$x$, $x$round(((current_date - u.battery_installed) / 30.44)::numeric, 0)$x$);
  perform pg_temp.swap('ups_eval(uuid)', $x$  health := greatest(0.3, 1 - 0.55 * power(least(age / nullif(u.battery_life_months, 0), 1.6), 1.6))::numeric;$x$,
    $x$  health := case when age is not null then greatest(0.3, 1 - 0.55 * power(least(age / nullif(u.battery_life_months, 0), 1.6), 1.6))::numeric end;$x$);
  perform pg_temp.swap('ups_eval(uuid)', $x$bat_cost := case when u.capacity_va <= 1500$x$, $x$bat_cost := case when u.capacity_va is null then null when u.capacity_va <= 1500$x$);
  perform pg_temp.swap('ups_eval(uuid)', $x$'text', format('Load: %s%% of %s VA, powering %s devices.', round(u.load_pct), u.capacity_va, protects));$x$,
    $x$'text', case when u.load_pct is null then 'Load: the unit doesn''t report it.' when u.capacity_va is null then format('Load: %s%%. Enter its size in VA to see what a battery costs.', round(u.load_pct))
      else format('Load: %s%% of %s VA, powering %s devices.', round(u.load_pct), u.capacity_va, protects) end);$x$);
  perform pg_temp.swap('ups_eval(uuid)', $x$'text', format('Battery: %s months old of a %s-month life, about %s%% of new capacity.', age, u.battery_life_months, round(health * 100)));$x$,
    $x$'text', case when age is null then 'Battery: no install date on file.' else format('Battery: %s months old of a %s-month life, about %s%% of new capacity.', age, u.battery_life_months, round(health * 100)) end);$x$);
  perform pg_temp.swap('ups_eval(uuid)', $x$'text', format('Runtime: about %s minutes at this load%s.', proj,
                 case when u.runtime_min is not null then format('; the UPS itself reports %s', round(u.runtime_min)) else '' end));$x$, $x$'text',
                 case when proj is null then 'Runtime: the unit doesn''t report it.' when u.rated_runtime_min is null or u.load_pct is null then format('Runtime: %s minutes, as the unit reported when it was found.', proj)
                      else format('Runtime: about %s minutes at this load%s.', proj, case when u.runtime_min is not null then format('; the UPS itself reports %s', round(u.runtime_min)) else '' end) end);$x$);
  perform pg_temp.swap('ups_eval(uuid)', $x$  elsif u.load_pct > 80 then$x$, $x$  elsif age is null then
    verdict := 'Add the battery date'; tone := 'warn'; summ := 'Enter when its battery was installed and the unit''s size, to plan the next one.';
  elsif u.load_pct > 80 then$x$);

  perform pg_temp.swap('net_overview()', $x$select count(*) into total from net_nodes where monitored;$x$, $x$select count(*) into total from net_nodes where monitored and status <> 'Not checked';$x$);
  perform pg_temp.swap('net_overview()', $x$    'can_manage', has_capability(me, 'technology.network.manage'),$x$, $x$    'watched', _net_watched(), 'last_found', (select max(finished_at) from net_discovery_runs where status = 'Done'),
    'can_manage', has_capability(me, 'technology.network.manage'),$x$);
  perform pg_temp.swap('net_overview()', $x$'availability', round(100 * greatest(0, 1 - down_s / nullif(total * extract(epoch from win), 0)), 3),$x$, $x$'availability', case when total > 0 then round(100 * greatest(0, 1 - down_s / (total * extract(epoch from win))), 3) end,$x$);
  perform pg_temp.swap('net_overview()', $x$'maintenance', count(*) filter (where status = 'Maintenance'),$x$, $x$'maintenance', count(*) filter (where status = 'Maintenance'), 'not_checked', count(*) filter (where status = 'Not checked'),$x$);
  perform pg_temp.swap('net_search(text,uuid,text,text,integer,integer)', $x$(p_status = 'Problems' and status <> 'Up')$x$, $x$(p_status = 'Problems' and status not in ('Up', 'Not checked'))$x$);
  perform pg_temp.swap('net_set_maintenance(uuid,boolean)', $x$update net_nodes set status = 'Up', status_since = now()$x$, $x$update net_nodes set status = case when _net_watched() then 'Up' else 'Not checked' end, status_since = now()$x$);
  perform pg_temp.swap('technology_network_measures(jsonb)', $x$from net_nodes where monitored and app_staff('technology')$x$, $x$from net_nodes where monitored and status <> 'Not checked' and app_staff('technology')$x$);
  perform pg_temp.swap('technology_network_measures(jsonb)', $x$exists (select 1 from net_nodes)$x$, $x$exists (select 1 from net_nodes where status <> 'Not checked')$x$);
  -- The demo's sample network starts moving what a sample discovery added
  perform pg_temp.swap('net_tick()', $x$  update net_links set util_pct$x$, $x$  update net_nodes set status = 'Up', status_since = now(), last_poll = now(), clients = case when kind = 'Access point' then coalesce(clients, 0) end where status = 'Not checked' and monitored;
  update net_links set util_pct$x$);
  perform pg_temp.swap('_net_discovery_state_body()', $x$when c.last_seen > now() - interval '20 minutes' then 'Online' else 'Offline' end)$x$,
    -- A collector reports as often as it scans, with an hour or two for the scan itself; on Manual it checks in every hour
    $x$when c.last_seen > now() - case coalesce(cfg.schedule, 'Daily') when 'Hourly' then interval '3 hours' when 'Daily' then interval '27 hours' when 'Weekly' then interval '7 days 3 hours' else interval '3 hours' end then 'Online' else 'Offline' end)$x$);
  perform pg_temp.swap('_net_discovery_state_body()', $x$    'sites', (select$x$, $x$    'places', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'key', l.key, 'name', l.name, 'campus', l.data ? 'lat', 'center', s.kind = 'Data center', 'on', s.id is not null) order by l.name), '[]')
                 from records l left join net_sites s on s.location = l.id where l.kind = 'location' and l.org_id = current_org()),
    'sites', (select$x$);
  -- The address was the demo project's own. The page sends the address it runs on instead.
  perform pg_temp.swap('net_create_enrollment(text)', $x$, 'expires_at', now() + interval '1 hour',
    'endpoint', 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/net-collector')$x$, $x$, 'expires_at', now() + interval '1 hour')$x$);
end $do$;

-- The places on the network map, from the district's own campuses and buildings. Its code is what a device's name starts with (FHS-IDF3-SW1).
create or replace function net_save_sites(p_locations uuid[], p_center uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare added int;
begin
  if not has_capability(current_person_id(), 'technology.network.manage') then return refuse('technology.network.manage', 'Setting up the network map needs "Manage network devices".', null); end if;
  if p_center is null and coalesce(cardinality(p_locations), 0) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Choose at least one campus or building.'); end if;
  if exists (select 1 from unnest(p_locations || p_center) x where x is not null and not exists (select 1 from records l where l.id = x and l.kind = 'location' and l.org_id = current_org())) then
    return jsonb_build_object('allowed', false, 'reason', 'One of those isn''t a campus or building on file.'); end if;
  insert into net_sites (key, name, kind, level, lat, lng, location)
    select l.key, l.name, case when l.data ? 'lat' or l.name ~* 'elementary|primary|middle|junior|intermediate|high|school|academy' then 'Campus' else 'Admin' end,
           case when l.name ~* 'elementary|primary' then 'Elementary' when l.name ~* 'middle|junior|intermediate' then 'Middle' when l.name ~* 'high' then 'High' else 'Other' end,
           (l.data ->> 'lat')::double precision, (l.data ->> 'lng')::double precision, l.id
      from records l where l.id = any (p_locations || p_center) and not exists (select 1 from net_sites s where s.location = l.id)
    on conflict (org_id, key) do update set location = excluded.location;
  get diagnostics added = row_count;
  if p_center is not null then
    update net_sites s set kind = case when s.location = p_center then 'Data center' when s.lat is not null or s.level <> 'Other' then 'Campus' else 'Admin' end where s.location = p_center or (s.kind = 'Data center' and s.location is not null);
  end if;
  -- Findings waiting for a campus take it from the start of the device's name
  update net_discovered d set site = s.id from net_sites s where d.decision = 'Pending' and d.site is null and d.change = 'New' and upper(split_part(translate(d.hostname, '_.', '--'), '-', 1)) = upper(s.key);
  perform write_audit('technology.network.sites', 'Allowed', format('%s added', added));
  return jsonb_build_object('allowed', true, 'added', added);
end $$;

-- What the review couldn't work out: where a found device is, and what kind it is
create or replace function net_place_discovered(p_ids uuid[], p_site uuid default null, p_kind text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not has_capability(current_person_id(), 'technology.network.manage') then return refuse('technology.network.manage', 'Adding devices needs "Manage network devices".', null); end if;
  if p_site is null and p_kind is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a campus, a kind, or both.'); end if;
  if p_site is not null and not exists (select 1 from net_sites where id = p_site) then return jsonb_build_object('allowed', false, 'reason', 'That campus isn''t on the network map.'); end if;
  if p_kind is not null and p_kind not in ('Core', 'Distribution', 'Access switch', 'Router', 'Firewall', 'Wireless controller', 'Access point', 'UPS', 'Server') then
    return jsonb_build_object('allowed', false, 'reason', 'Choose one of the kinds on the list.'); end if;
  update net_discovered set site = coalesce(p_site, site), kind = coalesce(p_kind, kind) where id = any (p_ids) and decision = 'Pending' and change = 'New';
  get diagnostics n = row_count;
  perform write_audit('technology.network.discovery_place', 'Allowed', format('%s devices', n));
  return jsonb_build_object('allowed', true, 'set', n);
end $$;

create or replace function _net_number(p text) returns numeric language sql immutable set search_path = public as $$ select substring(p from '^\s*(\d+(\.\d+)?)')::numeric $$;

create or replace function net_apply_discovered(p_ids uuid[], p_action text) returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare me uuid := current_person_id(); d net_discovered; nid uuid; added int := 0; updated int := 0; ignored int := 0; skipped int := 0; u jsonb;
begin
  if not has_capability(me, 'technology.network.manage') then return refuse('technology.network.manage', 'Adding devices needs "Manage network devices".', null); end if;
  if p_action not in ('apply', 'ignore') then return jsonb_build_object('allowed', false, 'reason', 'Apply or ignore.'); end if;
  for d in select * from net_discovered where id = any(p_ids) and decision = 'Pending' loop
    if p_action = 'ignore' then
      update net_discovered set decision = 'Ignored', decided_by = me, decided_at = now() where id = d.id; ignored := ignored + 1; continue;
    end if;
    nid := d.matched_node;
    if d.change = 'New' then
      if d.kind is null or d.site is null then skipped := skipped + 1; continue; end if;
      -- Found, not watched: it is Not checked until something asks it
      insert into net_nodes (site, hostname, kind, closet, ip, mac, vendor, model, serial, firmware, parent, status, status_since, last_poll, monitored, notes)
      values (d.site, case when exists (select 1 from net_nodes n where n.hostname = coalesce(d.hostname, d.ip)) then concat_ws(' ', d.hostname, coalesce(d.ip, d.mac)) else coalesce(d.hostname, d.ip, d.mac) end,
              d.kind, d.closet, d.ip, d.mac, d.vendor, d.model, d.serial, d.firmware, d.parent, 'Not checked', now(), null, true,
              'Added from discovery ' || to_char(now(), 'YYYY-MM-DD') || '.')
      on conflict do nothing returning id into nid;
      if nid is null then skipped := skipped + 1; continue; end if;
      if d.parent is not null then
        insert into net_links (a, b, b_port, media, speed_mbps, util_pct, status)
        values (d.parent, nid, d.parent_port, case when d.kind = 'Access point' then 'Copper' else 'Fiber' end, case when d.kind = 'Access point' then 1000 else 10000 end, 0, 'Up');
      end if;
      update net_discovered set decision = 'Added', matched_node = nid, decided_by = me, decided_at = now() where id = d.id; added := added + 1;
    elsif d.change = 'Changed' and nid is not null then
      update net_nodes n set firmware = coalesce(d.firmware, n.firmware), model = coalesce(d.model, n.model), ip = coalesce(d.ip, n.ip),
        serial = coalesce(d.serial, n.serial), parent = coalesce(d.parent, n.parent) where n.id = nid;
      update net_discovered set decision = 'Updated', decided_by = me, decided_at = now() where id = d.id; updated := updated + 1;
    elsif d.change = 'Missing' and nid is not null then
      update net_nodes set monitored = false, notes = coalesce(notes || ' ', '') || 'Didn''t answer discovery ' || to_char(now(), 'YYYY-MM-DD') || '.' where id = nid;
      update net_discovered set decision = 'Updated', decided_by = me, decided_at = now() where id = d.id; updated := updated + 1; continue;
    else skipped := skipped + 1; continue;
    end if;
    -- A battery unit has a row in Power, holding what it said about itself and nothing made up
    u := d.raw -> 'ups';
    if (select kind from net_nodes where id = nid) = 'UPS' then
      insert into net_ups (node, capacity_va, rated_runtime_min, load_pct, charge_pct, runtime_min)
        values (nid, null, null, _net_number(u ->> 'load_pct'), _net_number(u ->> 'charge_pct'), _net_number(u ->> 'runtime_min'))
        on conflict (node) do update set load_pct = coalesce(excluded.load_pct, net_ups.load_pct), charge_pct = coalesce(excluded.charge_pct, net_ups.charge_pct), runtime_min = coalesce(excluded.runtime_min, net_ups.runtime_min);
    end if;
  end loop;
  perform write_audit('technology.network.discovery_apply', 'Allowed', format('%s added, %s updated, %s ignored', added, updated, ignored));
  return jsonb_build_object('allowed', true, 'added', added, 'updated', updated, 'ignored', ignored, 'skipped', skipped);
end $$;

-- What a battery unit can't say about itself: its size and when its battery went in
create or replace function net_save_ups(p_node uuid, p_capacity_va int default null, p_battery_installed date default null, p_battery_life_months int default 48) returns jsonb
language plpgsql security definer set search_path = public as $$
declare h text;
begin
  if not has_capability(current_person_id(), 'technology.network.manage') then return refuse('technology.network.manage', 'Changing a battery unit needs "Manage network devices".', p_node::text); end if;
  select n.hostname into h from net_nodes n join net_ups u on u.node = n.id where n.id = p_node;
  if h is null then return jsonb_build_object('allowed', false, 'reason', 'That isn''t a battery unit on the map.'); end if;
  if p_capacity_va is not null and p_capacity_va not between 100 and 500000 then return jsonb_build_object('allowed', false, 'reason', 'Its size is on the label, such as 1500 VA.'); end if;
  if p_battery_installed > current_date then return jsonb_build_object('allowed', false, 'reason', 'The battery''s install date can''t be in the future.'); end if;
  if coalesce(p_battery_life_months, 0) not between 12 and 180 then return jsonb_build_object('allowed', false, 'reason', 'A battery lasts 12 to 180 months.'); end if;
  update net_ups set capacity_va = p_capacity_va, battery_installed = p_battery_installed, battery_life_months = p_battery_life_months where node = p_node;
  perform write_audit('technology.network.ups', 'Allowed', concat_ws('; ', h, p_capacity_va || ' VA', 'battery ' || p_battery_installed, p_battery_life_months || ' months'));
  return jsonb_build_object('allowed', true);
end $$;

-- ===================================================================== Cybersecurity
-- A requirement with nothing on record says so instead of Met, and a number over four months old no longer counts as today's.
do $do$
declare def text := replace(pg_get_functiondef('_cy_audit(boolean)'::regprocedure), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, $x$st := 'Not met'; det := 'No $x$, ''))) / length($x$st := 'Not met'; det := 'No $x$);
  if n <> 15 then raise exception '0786: _cy_audit changed (found %); update this migration', n; end if;
  execute replace(def, $x$st := 'Not met'; det := 'No $x$, $x$st := 'Not entered'; det := 'No $x$);
  perform pg_temp.swap('_cy_audit(boolean)', $x$st := 'Not met'; det := 'Nothing on record.';$x$, $x$st := 'Not entered'; det := 'Nothing on record.';$x$);
  perform pg_temp.swap('_cy_audit(boolean)', $x$elsif not exists (select 1 from cyber_prohibited) and not exists (select 1 from records where kind = 'device')$x$, $x$elsif e is null and not exists (select 1 from cyber_prohibited) and not exists (select 1 from records where kind = 'device')$x$);
  perform pg_temp.swap('_cy_audit(boolean)', $x$      else det := 'No open findings from device management.'; end if;$x$, $x$      else
        due := greatest(e.effective_on, (select max(cleared_on) from cyber_prohibited));
        if due is null then st := 'Not entered'; det := 'No check of district devices for covered apps is on record. Record the last one, with what it found.';
        else st := case when due < today - 120 then 'At risk' else 'Met' end;
          det := 'No open findings. Last check on record ' || to_char(due, 'FMMon FMDD, YYYY') || '.' || case when due < today - 120 then ' It is more than 4 months old.' else '' end; end if;
        due := null;
      end if;$x$);
  perform pg_temp.swap('_cy_audit(boolean)', $x$      elsif n + m > 0 then st := 'Not met'; det := (n + m)$x$, $x$      elsif x = 0 then st := 'Not entered'; det := 'No approved app on the list is marked as receiving student data. Check that every app in use is listed.';
      elsif n + m > 0 then st := 'Not met'; det := (n + m)$x$);
  perform pg_temp.swap('_cy_audit(boolean)', $x$      else det := 'Every student app that needs consent has it on file.'; end if;$x$, $x$      elsif not exists (select 1 from cyber_apps where status = 'Approved' and used_by <> 'Staff') then st := 'Not entered'; det := 'No approved app on the list is used by students. List the apps students use.';
      else det := 'Every student app on the list that needs consent has it on file.'; end if;$x$);
  -- An incident duty with no incident isn't met, it doesn't come up
  perform pg_temp.swap('_cy_audit(boolean)', $x$      det := coalesce(names, case when m > 0$x$, $x$      if names is null and m = 0 then st := 'N/A'; end if;
      det := coalesce(names, case when m > 0$x$);
  perform pg_temp.swap('_cy_audit(boolean)', $x$else 'Nothing to report in the last 24 months.' end);$x$, $x$else 'No incident logged in the last 24 months called for this.' end);$x$);
  perform pg_temp.swap('_cy_audit(boolean)', $x$    if r.required then
      if st <> 'N/A'$x$, $x$    if st = 'Met' and r.check_key in ('mfa', 'edr', 'local_admin', 'dmarc', 'kev', 'cipa_filter') then
      if v.as_of < today - 120 then st := 'At risk'; det := det || ' This number is more than 4 months old.'; end if; end if;
    if r.required then
      if st <> 'N/A'$x$);
end $do$;

revoke all on function _like(text), _net_sample(), _net_watched(), _net_number(text), net_save_sites(uuid[], uuid), net_place_discovered(uuid[], uuid, text), net_save_ups(uuid, int, date, int), it_tickets_page(text, uuid, text, int, int), it_find_devices(text, text, int, int), it_device(text), change_device(text, jsonb, text) from public, anon, authenticated;
grant execute on function net_save_sites(uuid[], uuid), net_place_discovered(uuid[], uuid, text), net_save_ups(uuid, int, date, int), it_tickets_page(text, uuid, text, int, int), it_find_devices(text, text, int, int), it_device(text), change_device(text, jsonb, text) to authenticated;

select _hand_functions_to_app();
