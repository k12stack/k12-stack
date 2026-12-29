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

revoke all on function _like(text), it_tickets_page(text, uuid, text, int, int), it_find_devices(text, text, int, int), it_device(text), change_device(text, jsonb, text) from public, anon, authenticated;
grant execute on function it_tickets_page(text, uuid, text, int, int), it_find_devices(text, text, int, int), it_device(text), change_device(text, jsonb, text) to authenticated;

select _hand_functions_to_app();
