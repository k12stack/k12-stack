-- K12 Stack build step 3b: Facilities operations, ported from MWOS (FacilityOS)
-- Response deadlines and escalation, preventive maintenance, inspections, campus health and FCI,
-- idempotent work orders for offline devices, and AI-assisted intake that only ever drafts.
--
-- Security model (unchanged from Core): every write is a server function that checks the signed-in
-- person. AI runs on the server (supabase/functions/wo-intake) with keys held in Supabase secrets,
-- and its output is a draft a person must confirm. Nothing here needs a key in the browser.

-- ===========================================================================
-- 1. Settings
-- ===========================================================================
insert into settings (key, value, basis) values
  ('wo_response_hours', '{"Emergency":8,"High":24,"Medium":72,"Low":168}',
   'Response deadline by priority. Open corrective work orders past their deadline escalate one level. Set by the chief over Facilities.'),
  ('wo_categories', '["HVAC","Electrical","Plumbing","Roofing","Life safety","Security","Grounds","Custodial","Technology","General"]',
   'Work order categories.'),
  ('pm_lead_days', '7', 'Preventive work orders open this many days before the due date.'),
  ('intake_drafts_per_hour', '30', 'Most AI intake drafts one person can make in an hour.');

create or replace function wo_response_hours(p_priority text) returns int
language sql stable security definer set search_path = public as $$
  select coalesce((value ->> p_priority)::int, 72) from settings where key = 'wo_response_hours'
$$;

-- ===========================================================================
-- 2. Work orders: kind, category, room, deadline, escalation, offline retry key, estimate
-- ===========================================================================
alter table work_orders
  add column kind text not null default 'Corrective' check (kind in ('Corrective','Preventive','Inspection follow-up')),
  add column category text,
  add column room text,
  add column due_at timestamptz,
  add column prev_priority text,
  add column escalated_at timestamptz,
  add column client_ref text,
  add column estimated_cost numeric(12,2) check (estimated_cost >= 0),
  add column trace bigint references events(id);
create unique index work_orders_client_ref on work_orders (created_by, client_ref) where client_ref is not null;

-- Deadline: from creation for new work, from the change when priority changes.
create or replace function work_order_deadline() returns trigger language plpgsql set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    new.due_at := coalesce(new.due_at, new.created_at + make_interval(hours => wo_response_hours(new.priority)));
  elsif new.priority is distinct from old.priority then
    new.due_at := now() + make_interval(hours => wo_response_hours(new.priority));
  end if;
  return new;
end $$;
create trigger work_orders_deadline before insert or update of priority on work_orders
  for each row execute function work_order_deadline();

-- One place that opens a work order, used by people, inspections and the nightly sweep.
-- A repeated client_ref from the same person returns the work order already made (offline retries).
create or replace function _open_work_order(p_title text, p_detail text, p_location uuid, p_asset uuid, p_priority text,
  p_requested_by text, p_channel text, p_assign_to uuid, p_kind text, p_category text, p_room text,
  p_client_ref text, p_estimated_cost numeric, p_caused_by bigint, p_due_at timestamptz default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); wid text; ev bigint;
begin
  if p_client_ref is not null then
    select id into wid from work_orders where created_by is not distinct from me and client_ref = p_client_ref;
    if wid is not null then return jsonb_build_object('allowed', true, 'id', wid, 'repeat', true); end if;
  end if;
  if p_category is not null and not exists (select 1 from settings, jsonb_array_elements_text(value) c
                                            where key = 'wo_categories' and c = p_category) then
    raise exception 'Unknown category: %', p_category;
  end if;
  insert into work_orders (title, detail, location, asset, priority, requested_by, channel, assigned_to, created_by,
                           status, kind, category, room, client_ref, estimated_cost, due_at)
    values (p_title, p_detail, p_location, p_asset, p_priority, p_requested_by, p_channel, p_assign_to, me,
            case when p_assign_to is null then 'Open' else 'Dispatched' end,
            coalesce(p_kind, 'Corrective'), p_category, p_room, p_client_ref, p_estimated_cost, p_due_at)
    returning id into wid;
  ev := _publish('facilities.work_order.opened',
                 jsonb_build_object('work_order', wid, 'priority', p_priority, 'kind', coalesce(p_kind, 'Corrective')), p_caused_by);
  update work_orders set trace = ev where id = wid;
  perform write_audit('facilities.work_order.create', 'Allowed', wid);
  return jsonb_build_object('allowed', true, 'id', wid, 'event', ev);
end $$;

drop function create_work_order(text, text, text, text, text, text, text, uuid);
create function create_work_order(p_title text, p_detail text default null, p_location_key text default null,
  p_asset_key text default null, p_priority text default 'Medium', p_requested_by text default null,
  p_channel text default 'Web form', p_assign_to uuid default null, p_category text default null,
  p_room text default null, p_client_ref text default null, p_estimated_cost numeric default null)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_level(), -1) not between 1 and 5 then
    return refuse('facilities.work_order.create', 'Only district staff can open work orders.', p_title);
  end if;
  return _open_work_order(p_title, p_detail, record_id('location', p_location_key), record_id('asset', p_asset_key),
                          p_priority, p_requested_by, p_channel, p_assign_to, 'Corrective', p_category, p_room,
                          p_client_ref, p_estimated_cost, null);
end $$;

-- Priority changes are a manager's call. Completing preventive work schedules the next one.
drop function update_work_order(text, text, uuid, text);
create function update_work_order(p_id text, p_status text default null, p_assign_to uuid default null,
  p_note text default null, p_priority text default null, p_estimated_cost numeric default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id(); is_mgr boolean;
begin
  select * into w from work_orders where id = p_id for update;
  if not found then raise exception 'No work order %', p_id; end if;
  if w.status = 'Completed' then
    return jsonb_build_object('allowed', false, 'reason', p_id || ' is completed.');
  end if;
  is_mgr := person_rank(me, dept_for('facilities')) >= 3 or chief_over(me, dept_for('facilities'));
  if not is_mgr and (w.assigned_to is distinct from me or p_assign_to is not null or p_priority is not null) then
    return refuse('facilities.work_order.update', 'Only the assignee or a Facilities manager can change this work order. Priority and assignment are a manager''s call.', p_id);
  end if;
  update work_orders set
    status = coalesce(p_status, case when p_assign_to is not null and w.status = 'Open' then 'Dispatched' else w.status end),
    assigned_to = coalesce(p_assign_to, w.assigned_to),
    note = coalesce(p_note, w.note),
    priority = coalesce(p_priority, w.priority),
    prev_priority = case when p_priority is not null and p_priority <> w.priority then w.priority else w.prev_priority end,
    estimated_cost = coalesce(p_estimated_cost, w.estimated_cost),
    completed_at = case when p_status = 'Completed' then now() else w.completed_at end
    where id = p_id;
  if p_status = 'Completed' then
    if w.kind = 'Preventive' and w.asset is not null then
      update asset_details set last_pm = current_date, next_pm = current_date + pm_interval_days
        where asset = w.asset and pm_interval_days is not null;
    end if;
    perform _publish('facilities.work_order.completed', jsonb_build_object('work_order', p_id, 'kind', w.kind), w.trace);
  end if;
  perform write_audit('facilities.work_order.update', 'Allowed', concat_ws('; ', p_id, p_status, p_priority, p_assign_to::text));
  return jsonb_build_object('allowed', true);
end $$;

-- Response status for screens: Met, Missed, On track, At risk (last quarter of the window), Breached
create or replace view work_order_sla with (security_invoker = true) as
  select w.id as work_order, w.kind, w.priority, w.due_at,
    case
      when w.kind <> 'Corrective' then 'Not tracked'
      when w.status = 'Completed' then case when w.completed_at <= w.due_at then 'Met' else 'Missed' end
      when now() > w.due_at then 'Breached'
      when w.due_at - now() < make_interval(hours => wo_response_hours(w.priority)) / 4 then 'At risk'
      else 'On track' end as sla,
    round(extract(epoch from (w.due_at - now())) / 3600, 1) as hours_left
  from work_orders w;

-- ===========================================================================
-- 3. Assets: preventive maintenance and replacement value
-- ===========================================================================
alter table asset_details
  add column category text,
  add column make text,
  add column model text,
  add column serial text,
  add column pm_interval_days int check (pm_interval_days > 0),
  add column last_pm date,
  add column next_pm date,
  add column replacement_cost numeric(14,2) check (replacement_cost >= 0);

drop function save_asset(text, text, text, numeric, date, int, text);
create function save_asset(p_key text, p_name text, p_location_key text default null, p_cost numeric default null,
  p_acquired date default null, p_life_years int default null, p_source text default 'Imported',
  p_category text default null, p_make text default null, p_model text default null, p_serial text default null,
  p_pm_interval_days int default null, p_next_pm date default null, p_replacement_cost numeric default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb; a uuid;
begin
  r := save_record('asset', p_key, p_name, '{}', 'facilities');
  if not (r ->> 'allowed')::boolean then return r; end if;
  a := (r ->> 'id')::uuid;
  insert into asset_details (asset, location, cost, acquired, life_years, source, category, make, model, serial,
                             pm_interval_days, next_pm, replacement_cost)
    values (a, record_id('location', p_location_key), p_cost, p_acquired, p_life_years, p_source, p_category, p_make,
            p_model, p_serial, p_pm_interval_days,
            coalesce(p_next_pm, case when p_pm_interval_days is not null then current_date + p_pm_interval_days end),
            p_replacement_cost)
    on conflict (asset) do update set location = excluded.location, cost = excluded.cost, acquired = excluded.acquired,
      life_years = excluded.life_years, source = excluded.source, category = excluded.category, make = excluded.make,
      model = excluded.model, serial = excluded.serial, pm_interval_days = excluded.pm_interval_days,
      next_pm = coalesce(p_next_pm, asset_details.next_pm, excluded.next_pm), replacement_cost = excluded.replacement_cost;
  return r;
end $$;

-- ===========================================================================
-- 4. Inspections: templates, the things to inspect, results, and what's due
-- ===========================================================================
create table inspection_templates (
  id text primary key,
  name text not null,
  category text not null,                -- category of the follow-up work order
  frequency_days int not null check (frequency_days > 0),
  items jsonb not null,                  -- [{id, label, type: 'pass_fail' | 'text'}]
  basis text not null,
  active boolean not null default true
);

insert into inspection_templates (id, name, category, frequency_days, basis, items) values
 ('fire_extinguisher', 'Fire extinguisher', 'Life safety', 30, 'NFPA 10: monthly inspection.',
  '[{"id":"fe1","label":"Extinguisher accessible and unobstructed","type":"pass_fail"},{"id":"fe2","label":"Pressure gauge in operable range (green zone)","type":"pass_fail"},{"id":"fe3","label":"Safety pin intact and tamper seal unbroken","type":"pass_fail"},{"id":"fe4","label":"No visible damage, corrosion, or leaks","type":"pass_fail"},{"id":"fe5","label":"Annual inspection tag present and current","type":"pass_fail"},{"id":"fe6","label":"Tag updated with today''s date and initials","type":"pass_fail"},{"id":"fe7","label":"Notes / deficiencies","type":"text"}]'),
 ('aed', 'AED', 'Life safety', 30, 'TEC 38.017 requires AEDs at each campus; monthly readiness check per manufacturer.',
  '[{"id":"aed1","label":"AED unit present and unlocked","type":"pass_fail"},{"id":"aed2","label":"Status indicator green / ready","type":"pass_fail"},{"id":"aed3","label":"Pads present and within expiration date","type":"pass_fail"},{"id":"aed4","label":"Battery charge indicator OK","type":"pass_fail"},{"id":"aed5","label":"Rescue kit stocked","type":"pass_fail"},{"id":"aed6","label":"Response instructions posted nearby","type":"pass_fail"},{"id":"aed7","label":"Notes / deficiencies","type":"text"}]'),
 ('exit_lighting', 'Exit sign / emergency lighting', 'Life safety', 30, 'NFPA 101: monthly 30-second functional test.',
  '[{"id":"es1","label":"Exit sign illuminated and legible","type":"pass_fail"},{"id":"es2","label":"Emergency lighting activates on test","type":"pass_fail"},{"id":"es3","label":"No damage to housing or lens","type":"pass_fail"},{"id":"es4","label":"Exit path clear of obstructions","type":"pass_fail"},{"id":"es5","label":"Notes / deficiencies","type":"text"}]'),
 ('playground', 'Playground equipment', 'Grounds', 7, 'District practice; see the CPSC Public Playground Safety Handbook.',
  '[{"id":"pg1","label":"No broken or missing components","type":"pass_fail"},{"id":"pg2","label":"No sharp edges, splinters, or exposed hardware","type":"pass_fail"},{"id":"pg3","label":"Fall zone surface at adequate depth","type":"pass_fail"},{"id":"pg4","label":"Equipment structurally stable","type":"pass_fail"},{"id":"pg5","label":"Entrapment hazards checked","type":"pass_fail"},{"id":"pg6","label":"Age-appropriate signage in place","type":"pass_fail"},{"id":"pg7","label":"Notes / deficiencies","type":"text"}]'),
 ('hvac_filter', 'HVAC filter', 'HVAC', 90, 'District preventive maintenance standard.',
  '[{"id":"hv1","label":"Filter condition acceptable (replace if over 50% loaded)","type":"pass_fail"},{"id":"hv2","label":"Filter replaced today","type":"pass_fail"},{"id":"hv3","label":"Filter size installed","type":"text"},{"id":"hv4","label":"Drain pan clear","type":"pass_fail"},{"id":"hv5","label":"Belt condition OK","type":"pass_fail"},{"id":"hv6","label":"Notes / deficiencies","type":"text"}]'),
 ('roof', 'Roof / gutters', 'Roofing', 180, 'District practice: spring and fall roof inspections.',
  '[{"id":"rf1","label":"No visible ponding or standing water","type":"pass_fail"},{"id":"rf2","label":"Gutters and downspouts clear of debris","type":"pass_fail"},{"id":"rf3","label":"Roof membrane has no visible tears or blisters","type":"pass_fail"},{"id":"rf4","label":"Flashing secure at penetrations and edges","type":"pass_fail"},{"id":"rf5","label":"No water intrusion around HVAC curbs","type":"pass_fail"},{"id":"rf6","label":"Notes / deficiencies","type":"text"}]');

-- Each thing that gets inspected: an extinguisher, an AED, a playground, a roof section
create table inspection_points (
  id uuid primary key default gen_random_uuid(),
  template text not null references inspection_templates(id),
  location uuid not null references records(id),
  area text not null,                    -- 'B-hall by room 204'
  asset uuid references records(id),
  active boolean not null default true,
  created_by uuid references people(id),
  unique (template, location, area)
);

create table inspections (
  id uuid primary key default gen_random_uuid(),
  point uuid not null references inspection_points(id),
  inspector uuid references people(id),
  performed_at timestamptz not null default now(),
  results jsonb not null,                -- {item_id: 'pass' | 'fail' | text}
  failed_items text[] not null default '{}',
  status text not null check (status in ('Pass','Fail')),
  notes text,
  follow_up text references work_orders(id),
  trace bigint references events(id)
);
create index on inspections (point, performed_at desc);

create or replace function save_inspection_point(p_template text, p_location_key text, p_area text, p_asset_key text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; pid uuid;
begin
  a := authorize('facilities.inspection_point.save', dept_for('facilities'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  insert into inspection_points (template, location, area, asset, created_by)
    values (p_template, record_id('location', p_location_key), p_area, record_id('asset', p_asset_key), current_person_id())
    on conflict (template, location, area) do update set asset = excluded.asset, active = true
    returning id into pid;
  return a || jsonb_build_object('id', pid);
end $$;

-- Record an inspection. Every pass/fail item must be answered. Any failure opens a follow-up work order.
create or replace function record_inspection(p_point uuid, p_results jsonb, p_notes text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); pt inspection_points; t inspection_templates; item jsonb; ans text;
        failed text[] := '{}'; labels text[] := '{}'; iid uuid; ev bigint; wo jsonb; extra text;
begin
  if me is null or person_rank(me, dept_for('facilities')) < 1 then
    return refuse('facilities.inspection.record', 'Only Facilities staff record inspections.', p_point::text);
  end if;
  select * into pt from inspection_points where id = p_point and active;
  if not found then raise exception 'No active inspection point %', p_point; end if;
  select * into t from inspection_templates where id = pt.template;
  if jsonb_typeof(p_results) <> 'object' then raise exception 'Results must be an object of item answers.'; end if;
  select string_agg(k, ', ') into extra from jsonb_object_keys(p_results) k
    where not exists (select 1 from jsonb_array_elements(t.items) i where i ->> 'id' = k);
  if extra is not null then raise exception 'Unknown checklist items: %', extra; end if;
  for item in select * from jsonb_array_elements(t.items) loop
    if item ->> 'type' = 'pass_fail' then
      ans := lower(p_results ->> (item ->> 'id'));
      if ans is null or ans not in ('pass','fail') then
        return jsonb_build_object('allowed', false, 'reason', 'Answer pass or fail for: ' || (item ->> 'label'));
      end if;
      if ans = 'fail' then failed := failed || (item ->> 'id'); labels := labels || (item ->> 'label'); end if;
    end if;
  end loop;

  insert into inspections (point, inspector, results, failed_items, status, notes)
    values (pt.id, me, p_results, failed, case when cardinality(failed) = 0 then 'Pass' else 'Fail' end, p_notes)
    returning id into iid;
  ev := _publish(case when cardinality(failed) = 0 then 'facilities.inspection.passed' else 'facilities.inspection.failed' end,
                 jsonb_build_object('inspection', iid, 'template', t.id, 'failed', to_jsonb(failed)), null);
  update inspections set trace = ev where id = iid;

  if cardinality(failed) > 0 then
    wo := _open_work_order(format('Inspection failed: %s, %s', t.name, pt.area),
                           'Failed: ' || array_to_string(labels, '; ') || coalesce('. Notes: ' || p_notes, ''),
                           pt.location, pt.asset, case when t.category = 'Life safety' then 'High' else 'Medium' end,
                           'Inspection', 'Inspection', null, 'Inspection follow-up', t.category, pt.area, null, null, ev);
    update inspections set follow_up = wo ->> 'id' where id = iid;
  end if;
  perform write_audit('facilities.inspection.record', 'Allowed', format('%s %s: %s', t.name, pt.area, case when cardinality(failed) = 0 then 'Pass' else 'Fail' end));
  return jsonb_build_object('allowed', true, 'id', iid, 'status', case when cardinality(failed) = 0 then 'Pass' else 'Fail' end,
                            'follow_up', wo ->> 'id');
end $$;

create or replace view inspections_due with (security_invoker = true) as
  select p.id as point, p.template, t.name, p.location, p.area, p.asset, last.performed_at as last_done, last.status as last_status,
    coalesce(last.performed_at::date + t.frequency_days, current_date) as due_on,
    case when last.performed_at is null then 'Never inspected'
         when last.performed_at::date + t.frequency_days < current_date then 'Overdue'
         when last.performed_at::date + t.frequency_days <= current_date + 7 then 'Due this week'
         else 'Current' end as state
  from inspection_points p join inspection_templates t on t.id = p.template
  left join lateral (select performed_at, status from inspections i where i.point = p.id order by performed_at desc limit 1) last on true
  where p.active and t.active;

-- ===========================================================================
-- 5. Campus health (MWOS score) and the facility condition index
-- ===========================================================================
-- Health: baseline condition (records.data.condition, default 75) less open emergencies x10, high x4,
-- medium x1.5, failing inspection points x6, overdue PMs x3 and response breaches x5. Same weights as MWOS.
-- FCI: deferred maintenance (estimates on open corrective work + replacement cost of assets past their
-- useful life) / replacement value of all assets at the location. Under 5% good, 5-10% fair, over 10% poor.
create or replace view campus_health with (security_invoker = true) as
  with loc as (select id, key, name, coalesce((data ->> 'condition')::numeric, 75) as baseline, data ->> 'zone' as zone
               from records where kind = 'location'),
  wo as (select location,
           count(*) filter (where priority = 'Emergency') as open_emergency,
           count(*) filter (where priority = 'High') as open_high,
           count(*) filter (where priority = 'Medium') as open_medium,
           count(*) filter (where due_at < now()) as breached,
           coalesce(sum(estimated_cost), 0) as open_estimates
         from work_orders where status <> 'Completed' and kind <> 'Preventive' group by location),
  insp as (select p.location, count(*) as failing
           from inspection_points p
           join lateral (select status from inspections i where i.point = p.id order by performed_at desc limit 1) l on true
           where p.active and l.status = 'Fail' group by p.location),
  ast as (select location,
            count(*) filter (where next_pm < current_date) as pm_overdue,
            sum(replacement_cost) as replacement_value,
            coalesce(sum(replacement_cost) filter (where acquired + make_interval(years => life_years) < current_date), 0) as past_life
          from asset_details group by location)
  select loc.id as location, loc.key, loc.name, loc.zone,
    greatest(0, least(100, round(loc.baseline - 10 * coalesce(wo.open_emergency, 0) - 4 * coalesce(wo.open_high, 0)
      - 1.5 * coalesce(wo.open_medium, 0) - 6 * coalesce(insp.failing, 0) - 3 * coalesce(ast.pm_overdue, 0)
      - 5 * coalesce(wo.breached, 0))))::int as health,
    coalesce(wo.open_emergency, 0) as open_emergency, coalesce(wo.open_high, 0) as open_high,
    coalesce(wo.open_medium, 0) as open_medium, coalesce(wo.breached, 0) as breached,
    coalesce(insp.failing, 0) as failing_inspections, coalesce(ast.pm_overdue, 0) as pm_overdue,
    case when coalesce(ast.replacement_value, 0) > 0
         then round((coalesce(wo.open_estimates, 0) + ast.past_life) / ast.replacement_value, 4) end as fci
  from loc left join wo on wo.location = loc.id left join insp on insp.location = loc.id left join ast on ast.location = loc.id;

create table campus_health_history (
  location uuid not null references records(id),
  taken_on date not null,
  health int not null,
  fci numeric(8,4),
  detail jsonb not null,
  primary key (location, taken_on)
);

-- ===========================================================================
-- 6. AI-assisted intake: the model drafts, a person decides
-- ===========================================================================
create table wo_drafts (
  id uuid primary key default gen_random_uuid(),
  transcript text not null check (length(transcript) <= 2000),
  suggestion jsonb not null,             -- validated fields only
  missing text[] not null default '{}',
  model text,
  status text not null default 'Draft' check (status in ('Draft','Confirmed','Discarded')),
  changed_fields text[],                 -- what the person changed from the AI's draft (accuracy tracking)
  work_order text references work_orders(id),
  created_by uuid not null references people(id),
  created_at timestamptz not null default now()
);

-- What the intake function may show the model: location keys, names and aliases, and categories
create or replace function intake_context() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if coalesce(current_level(), -1) not between 1 and 5 then raise exception 'Only district staff can use intake.'; end if;
  return jsonb_build_object(
    'locations', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', name, 'aliases', coalesce(data -> 'aliases', '[]')) order by name), '[]')
                  from records where kind = 'location'),
    'categories', (select value from settings where key = 'wo_categories'),
    'priorities', '["Low","Medium","High","Emergency"]'::jsonb);
end $$;

-- Store a draft. Re-validates every field on the server; anything that doesn't check out is dropped.
create or replace function save_wo_draft(p_transcript text, p_suggestion jsonb, p_model text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); s jsonb := '{}'; miss text[] := '{}'; did uuid; lim int := setting_num('intake_drafts_per_hour');
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return refuse('facilities.intake.draft', 'Only district staff can use intake.');
  end if;
  if (select count(*) from wo_drafts where created_by = me and created_at > now() - interval '1 hour') >= lim then
    return refuse('facilities.intake.draft', format('You''ve reached %s drafts this hour. Enter the work order by hand.', lim));
  end if;
  if exists (select 1 from records where kind = 'location' and key = p_suggestion ->> 'location_key') then
    s := s || jsonb_build_object('location_key', p_suggestion ->> 'location_key');
  else miss := miss || 'location'::text; end if;
  if nullif(trim(p_suggestion ->> 'title'), '') is not null then
    s := s || jsonb_build_object('title', left(trim(p_suggestion ->> 'title'), 120));
  else miss := miss || 'problem'::text; end if;
  if nullif(trim(p_suggestion ->> 'room'), '') is not null then s := s || jsonb_build_object('room', left(trim(p_suggestion ->> 'room'), 80));
  else miss := miss || 'room'::text; end if;
  if exists (select 1 from settings, jsonb_array_elements_text(value) c where key = 'wo_categories' and c = p_suggestion ->> 'category') then
    s := s || jsonb_build_object('category', p_suggestion ->> 'category');
  end if;
  if p_suggestion ->> 'priority' in ('Low','Medium','High','Emergency') then
    s := s || jsonb_build_object('priority', p_suggestion ->> 'priority');
  end if;
  if jsonb_typeof(p_suggestion -> 'confidence') = 'object' then s := s || jsonb_build_object('confidence', p_suggestion -> 'confidence'); end if;
  insert into wo_drafts (transcript, suggestion, missing, model, created_by)
    values (left(p_transcript, 2000), s, miss, p_model, me) returning id into did;
  perform write_audit('facilities.intake.draft', 'Allowed', did::text);
  return jsonb_build_object('allowed', true, 'id', did, 'suggestion', s, 'missing', to_jsonb(miss));
end $$;

-- The person confirms (with any edits). Only now does a work order exist.
create or replace function confirm_wo_draft(p_draft uuid, p_edits jsonb default '{}', p_client_ref text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare d wo_drafts; me uuid := current_person_id(); f jsonb; changed text[]; r jsonb;
begin
  select * into d from wo_drafts where id = p_draft for update;
  if not found or d.created_by is distinct from me then
    return refuse('facilities.intake.confirm', 'You can confirm only your own drafts.', p_draft::text);
  end if;
  if d.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', 'This draft is already ' || lower(d.status) || '.'); end if;
  f := (d.suggestion - 'confidence') || coalesce(p_edits, '{}');
  select array_agg(k) into changed from jsonb_object_keys(coalesce(p_edits, '{}')) k
    where (d.suggestion -> k) is distinct from (p_edits -> k);
  if f ->> 'location_key' is null or f ->> 'title' is null then
    return jsonb_build_object('allowed', false, 'reason', 'A work order needs a location and a description of the problem.');
  end if;
  r := create_work_order(f ->> 'title', d.transcript, f ->> 'location_key', null, coalesce(f ->> 'priority', 'Medium'),
                         null, 'Voice', null, f ->> 'category', f ->> 'room', p_client_ref);
  if (r ->> 'allowed')::boolean then
    update wo_drafts set status = 'Confirmed', work_order = r ->> 'id', changed_fields = coalesce(changed, '{}') where id = d.id;
  end if;
  return r;
end $$;

create or replace function discard_wo_draft(p_draft uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  update wo_drafts set status = 'Discarded' where id = p_draft and created_by = current_person_id() and status = 'Draft';
  return jsonb_build_object('allowed', found);
end $$;

-- ===========================================================================
-- 7. The sweep: escalate, open preventive work, snapshot health. Server only (pg_cron or service role).
-- ===========================================================================
create or replace function facilities_sweep() returns jsonb
language plpgsql security definer set search_path = public as $$
declare w record; a record; n_esc int := 0; n_pm int := 0; n_snap int := 0; nxt text;
begin
  if auth.uid() is not null then raise exception 'The sweep runs on the server only.'; end if;

  -- Escalate open corrective work past its deadline (on-hold work is waiting on something else)
  for w in select * from work_orders where kind = 'Corrective' and status not in ('Completed','On hold')
             and due_at < now() and priority <> 'Emergency' for update loop
    nxt := case w.priority when 'Low' then 'Medium' when 'Medium' then 'High' else 'Emergency' end;
    update work_orders set prev_priority = w.priority, priority = nxt, escalated_at = now() where id = w.id;
    perform _publish('facilities.work_order.escalated',
                     jsonb_build_object('work_order', w.id, 'from', w.priority, 'to', nxt), w.trace);
    perform write_audit('facilities.work_order.escalate', 'Allowed', format('%s %s to %s', w.id, w.priority, nxt));
    n_esc := n_esc + 1;
  end loop;

  -- Open preventive work orders coming due, one per asset at a time
  for a in select d.asset, d.location, d.next_pm, d.category, r.name from asset_details d join records r on r.id = d.asset
             where d.next_pm is not null and d.next_pm <= current_date + setting_num('pm_lead_days')::int
               and not exists (select 1 from work_orders x where x.asset = d.asset and x.kind = 'Preventive' and x.status <> 'Completed') loop
    perform _open_work_order('PM: ' || a.name, 'Preventive maintenance due ' || to_char(a.next_pm, 'Mon DD, YYYY'),
                             a.location, a.asset, 'Low', 'Preventive maintenance schedule', 'Schedule', null, 'Preventive',
                             case when a.category in (select jsonb_array_elements_text(value) from settings where key = 'wo_categories') then a.category end,
                             null, null, null, null, a.next_pm::timestamptz + interval '1 day');
    n_pm := n_pm + 1;
  end loop;

  -- Daily health snapshot for trend lines
  insert into campus_health_history (location, taken_on, health, fci, detail)
    select location, current_date, health, fci,
           jsonb_build_object('open_emergency', open_emergency, 'open_high', open_high, 'open_medium', open_medium,
                              'breached', breached, 'failing_inspections', failing_inspections, 'pm_overdue', pm_overdue)
    from campus_health
    on conflict (location, taken_on) do update set health = excluded.health, fci = excluded.fci, detail = excluded.detail;
  get diagnostics n_snap = row_count;

  return jsonb_build_object('escalated', n_esc, 'preventive_opened', n_pm, 'health_snapshots', n_snap);
end $$;

-- Every hour when pg_cron is available (Supabase: Database > Extensions > pg_cron)
do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    perform cron.schedule('facilities-sweep', '5 * * * *', 'select public.facilities_sweep()');
  end if;
end $$;

-- ===========================================================================
-- 8. Access
-- ===========================================================================
do $$ declare t text; begin
  foreach t in array array['inspection_templates','inspection_points','inspections','campus_health_history'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (current_level() between 1 and 5)', t || '_staff', t);
  end loop;
end $$;
-- Drafts hold what someone said: only its author sees it
alter table wo_drafts enable row level security;
create policy wo_drafts_own on wo_drafts for select to authenticated using (created_by = current_person_id());

insert into authority_rules (action, role_min, note) values
  ('facilities.inspection_point.save', 'Manager', 'Facilities managers decide what gets inspected');

-- New and replaced functions: nobody by default, then signed-in staff for the app's calls
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname = any(array['wo_response_hours','work_order_deadline','_open_work_order',
             'create_work_order','update_work_order','save_asset','save_inspection_point','record_inspection',
             'intake_context','save_wo_draft','confirm_wo_draft','discard_wo_draft','facilities_sweep']) loop
    execute format('revoke execute on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke execute on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('revoke execute on function %s from authenticated', f); end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then execute format('grant execute on function %s to service_role', f); end if;
  end loop;
end $$;
grant execute on function
  wo_response_hours(text),  -- used by the work_order_sla view
  create_work_order(text, text, text, text, text, text, text, uuid, text, text, text, numeric),
  update_work_order(text, text, uuid, text, text, numeric),
  save_asset(text, text, text, numeric, date, int, text, text, text, text, text, int, date, numeric),
  save_inspection_point(text, text, text, text),
  record_inspection(uuid, jsonb, text),
  intake_context(), save_wo_draft(text, jsonb, text), confirm_wo_draft(uuid, jsonb, text), discard_wo_draft(uuid)
to authenticated;
