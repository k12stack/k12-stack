-- 0820: upkeep work carries its steps, an asset can have more than one schedule, and a district writes its own procedures.
-- Schedules   asset_schedules holds every one (a monthly filter, a yearly coil). The asset's own columns (pm_interval_days, next_pm, last_pm in
--             asset_details) stay, because campus condition, measures and lists read them: next_pm is the schedule due first. Writing them the
--             old way (the Assets sheet, save_asset, a hand-over from Construction) sets the main schedule, so nothing is kept in two places by hand.
-- Steps       Opening a job copies the steps onto it (work_order_checklists, one row a job), so changing a procedure later never changes
--             what someone already did. Each step is Done or Does not apply. A job with a step left unanswered can't be closed while
--             the district's setting is on.
-- Procedures  work_procedures (0277) had no screen and no sheet. The Procedures screen writes them, for Maintenance and for Technology.
-- Space       one row a job with steps, about 1 KB; a schedule is about 200 bytes. No timer of its own: the hourly sweep that opens this work already runs.
-- Checks: stacks/facilities/tests/upkeep_steps.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0820: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'wo_steps_required', 'true', 'District practice.', 'Facilities', 'Every step answered before a job is closed',
       'A job that came with steps can be closed once each one is marked Done or Does not apply. Off lets it close with steps left.', 'boolean', 'department:facilities' from organizations o on conflict do nothing;

create table asset_schedules (
  id uuid primary key default gen_random_uuid(),
  asset uuid not null references records(id) on delete cascade deferrable,
  name text not null check (length(name) between 2 and 80),
  every_days int check (every_days between 1 and 7300),       -- blank: once, on next_on
  next_on date, last_done date,
  procedure uuid references work_procedures(id) deferrable,   -- the steps come from here, or are written on the schedule itself
  steps text[] not null default '{}',
  main boolean not null default false, active boolean not null default true,
  created_by uuid references people(id) deferrable
);
comment on table asset_schedules is 'Upkeep due on one asset, with its steps (0820).';
select _org_table('asset_schedules');
select _legal_hold_guard_on('asset_schedules'::regclass);
create unique index asset_schedules_main on asset_schedules (asset) where main;
create index asset_schedules_asset on asset_schedules (asset);
create index asset_schedules_due on asset_schedules (org_id, next_on) where active;
create index asset_schedules_procedure on asset_schedules (procedure) where procedure is not null;

create table work_order_checklists (
  work_order text primary key references work_orders(id) on delete cascade deferrable,
  procedure uuid references work_procedures(id) deferrable,
  title text not null, safety text[] not null default '{}',
  steps jsonb not null          -- [{"text", "state", "at", "by"}], state blank until answered
);
comment on table work_order_checklists is 'The steps of one work order as they were when it opened, and who answered each (0820).';
select _org_table('work_order_checklists');
select _legal_hold_guard_on('work_order_checklists'::regclass);
create index work_order_checklists_procedure on work_order_checklists (procedure) where procedure is not null;
alter table work_orders add column schedule uuid references asset_schedules(id) deferrable;
create index work_orders_schedule on work_orders (schedule) where schedule is not null;
do $do$ declare t record; begin   -- a loaded sheet can be taken back (0544)
  for t in select * from (values ('asset_schedules', '''id'''), ('work_order_checklists', '''work_order''')) x(tbl, keys) loop
    execute format('create trigger z_load_change after insert or update or delete on %I for each row when (coalesce(current_setting(''k12.load'', true), '''') <> '''') execute function _load_change(%s)', t.tbl, t.keys); end loop;
end $do$;

-- ------------------------------------------------------------------ the asset's own columns and its schedules say the same
create function _asset_pm_in() returns trigger language plpgsql security definer set search_path = public as $$
declare new_every boolean := tg_op = 'INSERT' or new.pm_interval_days is distinct from old.pm_interval_days; new_next boolean := tg_op = 'INSERT' or new.next_pm is distinct from old.next_pm;
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' or coalesce(current_setting('k12.pm_sync', true), '') = 'on' or not (new_every or new_next) then return null; end if;
  if new.pm_interval_days is null and new.next_pm is null then
    update asset_schedules set active = false where asset = new.asset and main and active;
    return null;
  end if;
  insert into asset_schedules (org_id, asset, name, every_days, next_on, last_done, main)
    values (new.org_id, new.asset, 'Preventive maintenance', new.pm_interval_days, coalesce(new.next_pm, current_date + new.pm_interval_days), new.last_pm, true)
    on conflict (asset) where main do update set active = true,
      every_days = case when new_every then excluded.every_days else asset_schedules.every_days end,
      next_on = case when new_next then excluded.next_on else coalesce(asset_schedules.next_on, excluded.next_on) end;
  return null;
end $$;
create function _asset_pm_out() returns trigger language plpgsql security definer set search_path = public as $$
declare a uuid := case when tg_op = 'DELETE' then old.asset else new.asset end;
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return null; end if;
  perform set_config('k12.pm_sync', 'on', true);
  update asset_details d set
      next_pm = (select min(s.next_on) from asset_schedules s where s.asset = a and s.active),
      pm_interval_days = (select s.every_days from asset_schedules s where s.asset = a and s.active order by s.main desc, s.next_on nulls last, s.id limit 1),
      last_pm = greatest(d.last_pm, (select max(s.last_done) from asset_schedules s where s.asset = a))
    where d.asset = a;
  perform set_config('k12.pm_sync', '', true);
  return null;
end $$;
insert into asset_schedules (org_id, asset, name, every_days, next_on, last_done, main)
  select org_id, asset, 'Preventive maintenance', pm_interval_days, coalesce(next_pm, current_date + pm_interval_days), last_pm, true
    from asset_details where pm_interval_days is not null or next_pm is not null;
create trigger asset_details_pm after insert or update of pm_interval_days, next_pm on asset_details for each row execute function _asset_pm_in();
create trigger asset_schedules_pm after insert or update or delete on asset_schedules for each row execute function _asset_pm_out();

-- ------------------------------------------------------------------ steps on a job
-- "One a line" as a list. Numbers and dashes someone typed in front are dropped.
create function _step_lines(p text) returns text[] language sql immutable set search_path = public as $$
  select coalesce(array_agg(left(x, 300) order by o), '{}') from (
    select nullif(btrim(regexp_replace(l, '^\s*(\d{1,2}[.)]|[-*•])\s+', '')), '') x, o from regexp_split_to_table(coalesce(p, ''), '\s*(\r?\n|\|)\s*') with ordinality r(l, o)) z where x is not null $$;

-- Who works this job: whoever it is assigned to, and a Maintenance manager. Work with several people (0828) adds the others here.
create function _wo_works(w work_orders, p uuid) returns boolean language sql stable security definer set search_path = public as $$
  select p is not null and (coalesce(w.assigned_to = p, false) or _facilities_manager(p)) $$;

create function _wo_put_steps(p_id text, p_title text, p_procedure uuid, p_safety text[], p_steps text[]) returns void language plpgsql security definer set search_path = public as $$
begin
  if coalesce(cardinality(p_steps), 0) = 0 then return; end if;
  insert into work_order_checklists (org_id, work_order, procedure, title, safety, steps)
    select w.org_id, w.id, p_procedure, p_title, coalesce(p_safety, '{}'), (select jsonb_agg(jsonb_build_object('text', s) order by o) from unnest(p_steps) with ordinality u(s, o)) from work_orders w where w.id = p_id
    on conflict (work_order) do update set procedure = excluded.procedure, title = excluded.title, safety = excluded.safety, steps = excluded.steps;
end $$;

create function _wo_steps_left(p_id text) returns int language sql stable security definer set search_path = public as $$
  select coalesce((select count(*)::int from work_order_checklists c, jsonb_array_elements(c.steps) s where c.work_order = p_id and s ->> 'state' is null), 0) $$;

create function _wo_steps_json(w work_orders, p_me uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'checklist', (select jsonb_build_object('title', c.title, 'safety', to_jsonb(c.safety), 'left', _wo_steps_left(w.id), 'may_answer', w.status <> 'Completed' and _wo_works(w, p_me),
        'steps', (select jsonb_agg(jsonb_build_object('n', o, 'text', s ->> 'text', 'state', s ->> 'state', 'at', s ->> 'at', 'by', (select p.full_name from people p where p.id = (s ->> 'by')::uuid)) order by o)
                    from jsonb_array_elements(c.steps) with ordinality u(s, o)))
        from work_order_checklists c where c.work_order = w.id),
    'procedures', case when w.status <> 'Completed' and _wo_works(w, p_me) and not exists (select 1 from work_order_checklists c, jsonb_array_elements(c.steps) s where c.work_order = w.id and s ->> 'state' is not null)
      then (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'title', p.title) order by p.title), '[]') from work_procedures p where p.app = 'work_orders' and p.active and cardinality(p.steps) > 0) else '[]'::jsonb end) $$;

-- Marks one step. Sending the same answer twice changes nothing, so the phone can send it again after a lost signal.
create function set_work_order_step(p_id text, p_step int, p_state text, p_at timestamptz default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id(); c work_order_checklists; was text; want text := nullif(p_state, 'Not done');
begin
  select * into w from work_orders where id = p_id;
  if w.id is null or not _wo_works(w, me) then
    return refuse('facilities.work_order.step', 'Only the people working on it or a Maintenance manager can mark its steps.', p_id); end if;
  if w.status = 'Completed' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is completed.'); end if;
  if want is not null and want not in ('Done', 'Does not apply') then return jsonb_build_object('allowed', false, 'reason', 'Mark a step Done or Does not apply.'); end if;
  select * into c from work_order_checklists where work_order = p_id for update;
  if c.work_order is null or p_step is null or p_step not between 1 and jsonb_array_length(c.steps) then return jsonb_build_object('allowed', false, 'reason', 'That step is not on ' || p_id || '.'); end if;
  was := c.steps -> (p_step - 1) ->> 'state';
  if was is not distinct from want then return jsonb_build_object('allowed', true, 'left', _wo_steps_left(p_id), 'repeat', true); end if;
  update work_order_checklists set steps = jsonb_set(steps, array[(p_step - 1)::text], jsonb_strip_nulls(jsonb_build_object('text', steps -> (p_step - 1) ->> 'text', 'state', want,
      'by', case when want is not null then me end,
      -- when it was marked on a phone with no signal, never later than now or before the job
      'at', case when want is not null then greatest(least(coalesce(p_at, now()), now()), w.created_at) end)))
    where work_order = p_id;
  perform write_audit('facilities.work_order.step', 'Allowed', format('%s step %s: %s', p_id, p_step, coalesce(want, 'Not done')));
  return jsonb_build_object('allowed', true, 'left', _wo_steps_left(p_id));
end $$;

create function put_work_order_steps(p_id text, p_procedure uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id(); p work_procedures;
begin
  select * into w from work_orders where id = p_id for update;
  if w.id is null or not _wo_works(w, me) then return refuse('facilities.work_order.step', 'Only the people working on it or a Maintenance manager can put steps on this work order.', p_id); end if;
  if w.status = 'Completed' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is completed.'); end if;
  if exists (select 1 from work_order_checklists c, jsonb_array_elements(c.steps) s where c.work_order = p_id and s ->> 'state' is not null) then
    return jsonb_build_object('allowed', false, 'reason', 'Someone already marked a step on it, so its steps stay as they are.'); end if;
  select * into p from work_procedures where id = p_procedure and app = 'work_orders' and active;
  if p.id is null or cardinality(p.steps) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Choose one of Maintenance''s procedures.'); end if;
  perform _wo_put_steps(p_id, p.title, p.id, p.safety, p.steps);
  perform write_audit('facilities.work_order.step', 'Allowed', format('%s: steps from %s', p_id, p.title));
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ schedules
create function save_asset_schedule(p_asset_key text, p_id uuid default null, p_name text default null, p_every_days int default null, p_next_on date default null, p_procedure uuid default null, p_steps text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a records; s asset_schedules; nm text := nullif(btrim(p_name), ''); st text[] := _step_lines(p_steps); nid uuid;
begin
  if not _facilities_manager(me) then return refuse('facilities.schedule.save', 'A Maintenance manager sets the schedules.', p_asset_key); end if;
  select * into a from records where kind = 'asset' and key = p_asset_key and org_id = current_org();
  if a.id is null then return jsonb_build_object('allowed', false, 'reason', 'No asset ' || coalesce(p_asset_key, '') || '.'); end if;
  if a.data ? 'retired_on' then return jsonb_build_object('allowed', false, 'reason', a.name || ' is retired. Bring it back first.'); end if;
  if p_id is not null then
    select * into s from asset_schedules where id = p_id and asset = a.id for update;
    if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'That schedule is not on this asset.'); end if;
  end if;
  if nm is null or length(nm) not between 2 and 80 then return jsonb_build_object('allowed', false, 'reason', 'Name the work, such as Change the filters.'); end if;
  if p_every_days is not null and p_every_days not between 1 and 7300 then return jsonb_build_object('allowed', false, 'reason', 'Choose from 1 day to 20 years between jobs.'); end if;
  if p_every_days is null and p_next_on is null then return jsonb_build_object('allowed', false, 'reason', 'Say how often, or the one day it is due.'); end if;
  if p_procedure is not null and not exists (select 1 from work_procedures where id = p_procedure and app = 'work_orders' and active) then return jsonb_build_object('allowed', false, 'reason', 'Choose one of Maintenance''s procedures.'); end if;
  if p_procedure is not null and cardinality(st) > 0 then return jsonb_build_object('allowed', false, 'reason', 'Choose a procedure or write steps here, not both.'); end if;
  if cardinality(st) > 40 then return jsonb_build_object('allowed', false, 'reason', 'Up to 40 steps.'); end if;
  if exists (select 1 from asset_schedules x where x.asset = a.id and x.active and lower(x.name) = lower(nm) and x.id is distinct from p_id) then
    return jsonb_build_object('allowed', false, 'reason', a.name || ' already has a schedule named ' || nm || '. Change that one, or use another name.'); end if;
  insert into asset_details (asset, source) values (a.id, 'Entered') on conflict (asset) do nothing;   -- an asset from the shared records sheet has none yet
  if p_id is null then
    insert into asset_schedules (asset, name, every_days, next_on, procedure, steps, main, created_by)
      values (a.id, nm, p_every_days, coalesce(p_next_on, current_date + p_every_days), p_procedure, st, false, me) returning id into nid;
  else
    update asset_schedules set name = nm, every_days = p_every_days, next_on = coalesce(p_next_on, next_on, current_date + p_every_days), procedure = p_procedure, steps = st, active = true where id = p_id returning id into nid;
  end if;
  perform write_audit('facilities.schedule.save', 'Allowed', concat_ws('; ', a.key, nm, p_every_days::text, p_next_on::text));
  return jsonb_build_object('allowed', true, 'id', nid);
end $$;

create function end_asset_schedule(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare s asset_schedules;
begin
  if not _facilities_manager(current_person_id()) then return refuse('facilities.schedule.end', 'A Maintenance manager sets the schedules.', p_id::text); end if;
  update asset_schedules set active = false where id = p_id and active returning * into s;
  if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'That schedule already ended.'); end if;
  perform write_audit('facilities.schedule.end', 'Allowed', concat_ws('; ', (select key from records where id = s.asset), s.name));
  return jsonb_build_object('allowed', true);
end $$;

-- "every 30 days", "every year", "once"
create function _every_words(n int) returns text language sql immutable set search_path = public as $$
  select case when n is null then 'once' when n = 1 then 'every day' when n = 7 then 'every week' when n in (30, 31) then 'every month' when n in (365, 366) then 'every year' else 'every ' || n || ' days' end $$;

-- ------------------------------------------------------------------ the sweep opens the work, and closing it sets the next date
do $do$ begin
  perform pg_temp.swap('facilities_sweep()', $x$  -- Open preventive work orders coming due, one per asset at a time
  for a in select d.asset, d.location, d.next_pm, d.category, r.name from asset_details d join records r on r.id = d.asset
             where d.next_pm is not null and d.next_pm <= current_date + setting_num('pm_lead_days')::int
               and not exists (select 1 from work_orders x where x.asset = d.asset and x.kind = 'Preventive' and x.status <> 'Completed') loop
    perform _open_work_order('PM: ' || a.name, 'Preventive maintenance due ' || to_char(a.next_pm, 'Mon DD, YYYY'),
                             a.location, a.asset, 'Low', 'Preventive maintenance schedule', 'Schedule', null, 'Preventive',
                             case when a.category in (select jsonb_array_elements_text(value) from settings where key = 'wo_categories') then a.category end,
                             null, null, null, null, a.next_pm::timestamptz + interval '1 day');
$x$, $x$  -- Open preventive work orders coming due, one per schedule at a time, each with its steps
  for a in select s.id as schedule, s.asset, d.location, s.next_on as next_pm, d.category, r.name, s.name as what, s.main, s.steps, p.id as procedure, p.title, p.safety, p.steps as p_steps
             from asset_schedules s join records r on r.id = s.asset left join asset_details d on d.asset = s.asset left join work_procedures p on p.id = s.procedure
            where s.active and s.next_on <= current_date + setting_num('pm_lead_days')::int and not (r.data ? 'retired_on')
              and not exists (select 1 from work_orders x where x.asset = s.asset and x.kind = 'Preventive' and x.status <> 'Completed' and (x.schedule = s.id or (x.schedule is null and s.main))) loop
    nxt := _open_work_order('PM: ' || a.name || case when a.main and a.what = 'Preventive maintenance' then '' else ': ' || a.what end, 'Preventive maintenance due ' || to_char(a.next_pm, 'Mon DD, YYYY'),
                             a.location, a.asset, 'Low', 'Preventive maintenance schedule', 'Schedule', null, 'Preventive',
                             case when a.category in (select jsonb_array_elements_text(value) from settings where key = 'wo_categories') then a.category end,
                             null, null, null, null, a.next_pm::timestamptz + interval '1 day') ->> 'id';
    update work_orders set schedule = a.schedule where id = nxt;
    perform _wo_put_steps(nxt, coalesce(a.title, a.what), a.procedure, a.safety, case when a.procedure is not null then a.p_steps else a.steps end);
$x$);
  perform pg_temp.swap('update_work_order(text,text,uuid,text,text,numeric)', $x$  -- Whoever closes it says what was done,$x$, $x$  if p_status = 'Completed' and _wo_steps_left(p_id) > 0 and coalesce((_setting('wo_steps_required') #>> '{}')::boolean, true) then
    return refuse('facilities.work_order.update', case _wo_steps_left(p_id) when 1 then 'One step is' else _wo_steps_left(p_id) || ' steps are' end || ' not answered on ' || p_id || '. Mark each one Done, or Does not apply, and then close it.', p_id);
  end if;
  -- Whoever closes it says what was done,$x$);
  perform pg_temp.swap('update_work_order(text,text,uuid,text,text,numeric)', $x$      update asset_details set last_pm = current_date, next_pm = current_date + pm_interval_days
        where asset = w.asset and pm_interval_days is not null;$x$, $x$      -- the schedule it came from; one from before 0820 is the asset's main one. Work due once is then finished.
      update asset_schedules s set last_done = current_date, next_on = current_date + s.every_days, active = s.every_days is not null
        where s.active and s.asset = w.asset and case when w.schedule is null then s.main else s.id = w.schedule end;$x$);
  perform pg_temp.swap('work_order_card(text)', $x$_work_order_json(w, me, mgr) || jsonb_build_object($x$, $x$_work_order_json(w, me, mgr) || case when staff or coalesce(w.assigned_to = me, false) then _wo_steps_json(w, me) else '{}'::jsonb end || jsonb_build_object($x$);
end $do$;

-- ------------------------------------------------------------------ procedures
create function _procedure_apps() returns text[] language sql stable security definer set search_path = public as $$   -- the ones this person may change
  select array_remove(array[case when _facilities_manager(current_person_id()) then 'work_orders' end,
    case when dept_for('technology') is not null and (person_rank(current_person_id(), dept_for('technology')) >= 3 or chief_over(current_person_id(), dept_for('technology'))) then 'technology' end], null) $$;

create function save_work_procedure(p_id uuid default null, p_app text default 'work_orders', p_title text default null, p_steps text default null, p_safety text default null, p_keywords text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare p work_procedures; t text := nullif(btrim(p_title), ''); st text[] := _step_lines(p_steps); sf text[] := _step_lines(p_safety); ks text[]; nid uuid;
begin
  if p_id is not null then select * into p from work_procedures where id = p_id for update; p_app := p.app; end if;
  if p_app is null or not (p_app = any (_procedure_apps())) then return refuse('core.procedure.save', 'A manager in Maintenance or Technology writes that department''s procedures.', p_title); end if;
  if t is null or length(t) not between 3 and 80 then return jsonb_build_object('allowed', false, 'reason', 'Name the job in 3 to 80 letters.'); end if;
  if cardinality(st) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Write at least one step, one on each line.'); end if;
  if cardinality(st) > 40 or cardinality(sf) > 20 then return jsonb_build_object('allowed', false, 'reason', 'Up to 40 steps and 20 safety reminders.'); end if;
  if exists (select 1 from work_procedures x where x.app = p_app and x.active and lower(x.title) = lower(t) and x.id is distinct from p_id) then
    return jsonb_build_object('allowed', false, 'reason', 'There is already a procedure named ' || t || '. Change that one.'); end if;
  select coalesce(array_agg(distinct lower(btrim(k))) filter (where btrim(k) <> ''), '{}') into ks from unnest(string_to_array(translate(coalesce(p_keywords, ''), E';|\n', ',,,'), ',')) k;
  if p_id is null then
    insert into work_procedures (app, title, steps, safety, keywords) values (p_app, t, st, sf, ks[1:30]) returning id into nid;
  else
    update work_procedures set title = t, steps = st, safety = sf, keywords = ks[1:30], active = true, sample = false, updated_at = now() where id = p_id returning id into nid;
  end if;
  perform write_audit('core.procedure.save', 'Allowed', concat_ws('; ', p_app, t));
  return jsonb_build_object('allowed', true, 'id', nid);
end $$;

create function set_work_procedure_use(p_id uuid, p_on boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare p work_procedures; n int;
begin
  select * into p from work_procedures where id = p_id for update;
  if p.id is null or not (p.app = any (_procedure_apps())) then return refuse('core.procedure.save', 'A manager in Maintenance or Technology writes that department''s procedures.', p_id::text); end if;
  select count(*) into n from asset_schedules where procedure = p_id and active;
  if not coalesce(p_on, true) and n > 0 then return jsonb_build_object('allowed', false, 'reason', _n_words(n, 'schedule uses', 'schedules use') || ' it. Give them another procedure first.'); end if;
  update work_procedures set active = coalesce(p_on, true), updated_at = now() where id = p_id;
  perform write_audit('core.procedure.save', 'Allowed', concat_ws('; ', p.app, p.title, case when coalesce(p_on, true) then 'in use' else 'put away' end));
  return jsonb_build_object('allowed', true);
end $$;

-- The Procedures screen, for the website and the phone (shared_screen, 0450). Maintenance's on one stack, Technology's on the other.
create function _procedures_screen(p_app text, p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare may boolean := p_app = any (_procedure_apps()); f jsonb; p work_procedures; q text := '%' || lower(coalesce(p_args ->> 'q', '')) || '%';
begin
  if not coalesce(app_staff(p_app) or reads_all(), false) then return null; end if;
  if p_args ->> 'ref' is not null then
    select * into p from work_procedures where app = p_app and id::text = p_args ->> 'ref';
    if p.id is null then return null; end if;
  end if;
  f := jsonb_build_array(
    _gc_f('p_title', 'Job', 'text', true, p.title, '{"help":"Such as Change rooftop unit filters."}'),
    _gc_f('p_steps', 'Steps, one on each line', 'long', true, array_to_string(p.steps, E'\n')),
    _gc_f('p_safety', 'Safety reminders, one on each line', 'long', false, array_to_string(p.safety, E'\n'), '{"help":"Read first, before the steps."}'),
    _gc_f('p_keywords', 'Words people use for it', 'text', false, array_to_string(p.keywords, ', '), '{"help":"Separated by commas, so asking for it finds it."}'));
  if p.id is not null then
    return jsonb_build_object('title', p.title, 'back', jsonb_build_object('screen', 'Procedures', 'label', 'Procedures'),
      'note', case when not p.active then 'Put away. Nobody is offered it.' when p.sample then 'A sample. Have your safety officer check it before anyone works from it.' end,
      'actions', case when may then jsonb_build_array(_gc_a('edit', 'Change it', 'save_work_procedure', jsonb_build_object('p_id', p.id, 'p_app', p.app), f, '{"style":"primary","submit":"Save","done":"Saved. Jobs already open keep the steps they had."}'),
          case when p.active then _gc_a('away', 'Put away', 'set_work_procedure_use', jsonb_build_object('p_id', p.id, 'p_on', false), '[]', '{"style":"destructive","confirm":"Stop offering this procedure? Jobs already open keep their steps.","done":"Put away."}')
          else _gc_a('back', 'Use it again', 'set_work_procedure_use', jsonb_build_object('p_id', p.id, 'p_on', true), '[]', '{"done":"In use again."}') end) else '[]'::jsonb end,
      'sections', jsonb_build_array(
        _gc_sec('Safety first', (select jsonb_agg(_gc_row(jsonb_build_object('id', 's' || o, 'title', s)) order by o) from unnest(p.safety) with ordinality u(s, o)), 'No safety reminders written.'),
        _gc_sec('Steps', (select jsonb_agg(_gc_row(jsonb_build_object('id', 't' || o, 'title', o || '. ' || s)) order by o) from unnest(p.steps) with ordinality u(s, o)), 'No steps written.'))
      || case when p_app <> 'work_orders' then '[]'::jsonb else jsonb_build_array(_gc_sec('Upkeep that uses it', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.asset_name, 'detail', concat_ws(' · ', x.name, _every_words(x.every_days)), 'value', _gc_day(x.next_on),
            'open', jsonb_build_object('screen', 'Assets and PM', 'ref', x.key))) order by x.next_on nulls last, x.asset_name)
          from (select s.*, r.key, r.name as asset_name from asset_schedules s join records r on r.id = s.asset where s.procedure = p.id and s.active order by s.next_on nulls last limit 200) x), 'No schedule uses it yet. Open an asset to put it on one.')) end);
  end if;
  return jsonb_build_object('title', 'Procedures', 'intro', 'How your district does each job, safely. ' || case p_app when 'work_orders' then 'Put one on an asset''s schedule and every job opens with its steps to tick.' else 'Technicians are read the safety reminders and then the steps.' end,
    'search', jsonb_build_object('prompt', 'Find a procedure', 'q', p_args ->> 'q'),
    'actions', case when may then jsonb_build_array(_gc_a('add', 'Write a procedure', 'save_work_procedure', jsonb_build_object('p_app', p_app), f, '{"style":"primary","submit":"Save","done":"Saved."}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('In use', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.title, 'detail', concat_ws(' · ', _n_words(cardinality(x.steps), 'step', 'steps'), case when cardinality(x.safety) > 0 then _n_words(cardinality(x.safety), 'safety reminder', 'safety reminders') end,
            case when x.used > 0 then 'on ' || _n_words(x.used, 'schedule', 'schedules') end), 'status', case when x.sample then 'Sample' end, 'tone', case when x.sample then 'warn' end, 'open', jsonb_build_object('screen', 'Procedures', 'ref', x.id))) order by x.title)
          from (select y.*, (select count(*) from asset_schedules s where s.procedure = y.id and s.active) as used from work_procedures y where y.app = p_app and y.active and lower(concat_ws(' ', y.title, array_to_string(y.keywords, ' '), array_to_string(y.steps, ' '))) like q order by y.title limit 300) x),
        case when p_args ->> 'q' is not null then 'No procedure matches.' else 'None yet. Write the first one, or load a sheet of them in Import.' end))
      || case when may and exists (select 1 from work_procedures where app = p_app and not active) then jsonb_build_array(_gc_sec('Put away', (select jsonb_agg(_gc_row(jsonb_build_object('id', id, 'title', title, 'open', jsonb_build_object('screen', 'Procedures', 'ref', id))) order by title) from (select * from work_procedures where app = p_app and not active order by title limit 100) z))) else '[]'::jsonb end);
end $$;
create function facilities_procedures_screen(p_args jsonb) returns jsonb language sql stable security definer set search_path = public as $$ select _procedures_screen('work_orders', p_args) $$;
create function technology_procedures_screen(p_args jsonb) returns jsonb language sql stable security definer set search_path = public as $$ select _procedures_screen('technology', p_args) $$;
select _register_provider('screen', 'facilities.procedures', 'facilities', 'facilities_procedures_screen(jsonb)', 'work_orders/Procedures');
select _register_provider('screen', 'technology.procedures', 'technology', 'technology_procedures_screen(jsonb)', 'technology/Procedures');
insert into app_menu_screens (stack, screen, needs) values
  ('work_orders', 'Procedures', array['part:staff']::text[]), ('technology', 'Procedures', array[]::text[]);
select _register_app_screen('work_orders', 'Procedures', 'Maintenance', 'Procedures', 'list.number', '_app_menu_may(text,text)', 25);
select _register_app_screen('technology', 'Procedures', 'Technology', 'Procedures', 'list.number', '_app_menu_may(text,text)', 105);

-- ------------------------------------------------------------------ loading them from a sheet
create function facilities_procedure_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb := p_args; t text := _cell(r, 'title'); a text := case when lower(coalesce(_cell(r, 'department'), 'Maintenance')) like 'tech%' then 'technology' else 'work_orders' end;
begin
  perform _ok(save_work_procedure((select id from work_procedures where app = a and active and lower(title) = lower(t)), a, t, _cell(r, 'steps'), _cell(r, 'safety'), _cell(r, 'keywords')));
  return jsonb_build_object('allowed', true, 'said', 'Saved ' || t);
end $$;
create function facilities_schedule_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb := p_args; k text := _cell(r, 'asset_key'); nm text := _cell(r, 'name'); pr uuid;
begin
  if _cell(r, 'procedure') is not null then
    select id into pr from work_procedures where app = 'work_orders' and active and lower(title) = lower(_cell(r, 'procedure'));
    if pr is null then raise exception 'No procedure is named %. Load Procedures first.', _cell(r, 'procedure'); end if;
  end if;
  perform _ok(save_asset_schedule(k, (select s.id from asset_schedules s join records a on a.id = s.asset where a.kind = 'asset' and a.key = k and s.active and lower(s.name) = lower(nm)), nm, _cell(r, 'every_days')::int, _cell(r, 'next_on')::date, pr, _cell(r, 'steps')));
  return jsonb_build_object('allowed', true, 'said', 'Saved ' || nm || ' on ' || k);
end $$;
select _register_provider('import_row', 'facilities.procedures', 'facilities', 'facilities_procedure_row(jsonb)', 'procedures');
select _register_provider('import_row', 'facilities.upkeep_schedules', 'facilities', 'facilities_schedule_row(jsonb)', 'upkeep_schedules');
insert into app_stack_imports (stack, kind) values ('work_orders', 'procedures'), ('work_orders', 'upkeep_schedules'), ('technology', 'procedures');
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('procedures', 'Procedures', 'How your district does a job safely, one row each. A row with a name already on file replaces it.', 'Managers in Maintenance and Technology', '[{"name": "title", "required": true, "type": "text", "help": "The job.", "example": "Change rooftop unit filters"}, {"name": "department", "required": false, "type": "Maintenance | Technology", "help": "Blank means Maintenance.", "example": "Maintenance"}, {"name": "steps", "required": true, "type": "text", "help": "Put | between steps, or one on each line.", "example": "Turn off the unit | Take out the old filters | Put in new ones"}, {"name": "safety", "required": false, "type": "text", "help": "Read first. Put | between them.", "example": "Lock out the disconnect | Follow the roof steps"}, {"name": "keywords", "required": false, "type": "text", "help": "Words people use for it, separated by commas.", "example": "filter, rooftop, rtu"}]'::jsonb, 183),
  ('upkeep_schedules', 'Upkeep schedules', 'What each asset needs and how often: an asset can have several. Load Assets first, and Procedures if you use them. A row with a name already on that asset replaces it.', 'Maintenance managers', '[{"name": "asset_key", "required": true, "type": "asset tag", "help": "", "example": "RTU-3"}, {"name": "name", "required": true, "type": "text", "help": "The work.", "example": "Change the filters"}, {"name": "every_days", "required": false, "type": "whole number", "help": "Blank means once, on next_on.", "example": "90"}, {"name": "next_on", "required": false, "type": "date YYYY-MM-DD", "help": "Blank counts from today.", "example": "2027-01-15"}, {"name": "procedure", "required": false, "type": "text", "help": "One from Procedures, by its name. Its steps go on each job.", "example": "Change rooftop unit filters"}, {"name": "steps", "required": false, "type": "text", "help": "Or write steps here. Put | between them.", "example": ""}]'::jsonb, 184);

-- An asset saved again keeps what the sheet leaves blank, and what Construction handed over with it (its warranty and project)
do $do$ begin
  perform pg_temp.swap('save_asset(text,text,text,numeric,date,integer,text,text,text,text,text,integer,date,numeric)', $x$save_record('asset', p_key, p_name, '{}', 'facilities')$x$, $x$save_record('asset', p_key, p_name, coalesce((select data from records where kind = 'asset' and key = p_key), '{}'), 'facilities')$x$);
  perform pg_temp.swap('save_asset(text,text,text,numeric,date,integer,text,text,text,text,text,integer,date,numeric)', $x$do update set location = excluded.location, cost = excluded.cost, acquired = excluded.acquired,
      life_years = excluded.life_years, source = excluded.source, category = excluded.category, make = excluded.make,
      model = excluded.model, serial = excluded.serial, pm_interval_days = excluded.pm_interval_days,
      next_pm = coalesce(p_next_pm, asset_details.next_pm, excluded.next_pm), replacement_cost = excluded.replacement_cost;$x$, $x$do update set location = coalesce(excluded.location, asset_details.location), cost = coalesce(excluded.cost, asset_details.cost), acquired = coalesce(excluded.acquired, asset_details.acquired),
      life_years = coalesce(excluded.life_years, asset_details.life_years), source = excluded.source, category = coalesce(excluded.category, asset_details.category), make = coalesce(excluded.make, asset_details.make),
      model = coalesce(excluded.model, asset_details.model), serial = coalesce(excluded.serial, asset_details.serial), pm_interval_days = coalesce(excluded.pm_interval_days, asset_details.pm_interval_days),
      next_pm = coalesce(p_next_pm, asset_details.next_pm, excluded.next_pm), replacement_cost = coalesce(excluded.replacement_cost, asset_details.replacement_cost);$x$);
end $do$;

revoke all on function _asset_pm_in(), _asset_pm_out(), _step_lines(text), _wo_works(work_orders, uuid), _wo_put_steps(text, text, uuid, text[], text[]), _wo_steps_left(text), _wo_steps_json(work_orders, uuid), _every_words(int), _procedure_apps(), _procedures_screen(text, jsonb),
  facilities_procedures_screen(jsonb), technology_procedures_screen(jsonb), facilities_procedure_row(jsonb), facilities_schedule_row(jsonb),
  set_work_order_step(text, int, text, timestamptz), put_work_order_steps(text, uuid), save_asset_schedule(text, uuid, text, int, date, uuid, text), end_asset_schedule(uuid), save_work_procedure(uuid, text, text, text, text, text), set_work_procedure_use(uuid, boolean) from public, anon, authenticated;
grant execute on function set_work_order_step(text, int, text, timestamptz), put_work_order_steps(text, uuid), save_asset_schedule(text, uuid, text, int, date, uuid, text), end_asset_schedule(uuid), save_work_procedure(uuid, text, text, text, text, text), set_work_procedure_use(uuid, boolean) to authenticated;
select _hand_functions_to_app();
