-- 0823: a calendar of planned work by technician, a week or a month at a time, on the website and the phone.
-- What is on it   Jobs with a time (plan_work_order, 0360), open jobs on the day they are due, upkeep that is coming but has no job yet, and
--                 inspections by checklist and campus. A manager gives a job a time or a person from the same screen, with the functions the
--                 job itself uses.
-- One function answers both: the website draws a grid from "grid", the phone a list for each day from "sections".
-- Space: one index. No table, no timer. Checks: stacks/facilities/tests/work_calendar.test.sql.
create index work_orders_scheduled on work_orders (org_id, scheduled_for) where scheduled_for is not null;

-- Is this person on this job. Work with several people (0828) adds the others here.
create function _wo_on_it(w work_orders, p uuid) returns boolean language sql stable security definer set search_path = public as $$ select coalesce(w.assigned_to = p, false) $$;

-- p_who: 'all', 'none' (nobody has it yet) or a person
create function _work_calendar_items(p_from date, p_to date, p_who text) returns table (day date, at timestamptz, what text, ref text, title text, place text, person uuid, who text, status text, tone text, open_ boolean)
language plpgsql stable security definer set search_path = public as $$
declare tz text := _tz(); f timestamptz := p_from::timestamp at time zone _tz(); t timestamptz := (p_to + 1)::timestamp at time zone _tz(); me uuid := case when p_who ~ '^[0-9a-f-]{36}$' then p_who::uuid end;
begin
  return query
    with w as (
      select o.* from work_orders o where o.scheduled_for >= f and o.scheduled_for < t
      union all
      select o.* from work_orders o where o.scheduled_for is null and o.status <> 'Completed' and o.due_at >= f and o.due_at < t)
    select (coalesce(w.scheduled_for, w.due_at) at time zone tz)::date, w.scheduled_for, 'job'::text, w.id, w.title, concat_ws(', ', _wo3_place(l.name), nullif(w.room, '')), w.assigned_to, p.full_name,
           case when w.status = 'Completed' then 'Done' when w.scheduled_for is null then 'Due, no time set' else w.status end,
           case when w.status = 'Completed' then 'ok' when w.priority = 'Emergency' then 'bad' when w.scheduled_for is null or w.priority = 'High' then 'warn' end, w.status <> 'Completed'
      from w left join records l on l.id = w.location left join people p on p.id = w.assigned_to
     where case p_who when 'all' then true when 'none' then w.assigned_to is null else _wo_on_it(w, me) end
     order by 1, 2 nulls last limit 800;
  if me is not null then return; end if;
  return query
    select s.next_on, null::timestamptz, 'upkeep'::text, r.key, r.name || ': ' || s.name, _wo3_place(l.name), null::uuid, null::text, 'Upkeep coming'::text, null::text, false
      from asset_schedules s join records r on r.id = s.asset left join asset_details d on d.asset = s.asset left join records l on l.id = d.location
     where s.active and s.next_on between p_from and p_to
       and not exists (select 1 from work_orders x where x.asset = s.asset and x.kind = 'Preventive' and x.status <> 'Completed' and (x.schedule = s.id or (x.schedule is null and s.main)))
     order by 1 limit 400;
  return query
    select i.due_on, null::timestamptz, 'inspection'::text, i.template, i.name || case when count(*) > 1 then ', ' || count(*) || ' places' else ', ' || min(i.area) end, _wo3_place(l.name), null::uuid, null::text, 'Inspection due'::text, null::text, false
      from inspections_due i left join records l on l.id = i.location where i.due_on between p_from and p_to group by i.due_on, i.template, i.name, l.name order by 1 limit 400;
end $$;

create function facilities_calendar_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); today date := (now() at time zone _tz())::date; parts text[] := string_to_array(coalesce(p_args ->> 'ref', ''), ':'); kind text; d0 date; f date; t date; who text; mgr boolean := _facilities_manager(me); web boolean := coalesce((p_args ->> 'web')::boolean, false);
        team jsonb := _maintenance_team(); items jsonb; give jsonb; late jsonb; n_late int; prev date; next_ date; at_ text;
begin
  if not _wo3_staff() then return null; end if;
  kind := case when parts[1] = 'month' then 'month' else 'week' end;
  d0 := case when pg_input_is_valid(parts[2], 'date') then parts[2]::date else today end;
  if d0 not between today - 1100 and today + 1100 then d0 := today; end if;
  -- a technician opens on their own week, a manager on everyone's
  who := coalesce(nullif(parts[3], ''), case when not mgr and team @> jsonb_build_array(jsonb_build_object('id', me)) then me::text else 'all' end);
  if who not in ('all', 'none') and not (team @> jsonb_build_array(jsonb_build_object('id', who))) then who := 'all'; end if;
  if kind = 'week' then f := d0 - extract(dow from d0)::int; t := f + 6; prev := f - 7; next_ := f + 7;
  else f := date_trunc('month', d0)::date; t := (f + interval '1 month')::date - 1; prev := (f - interval '1 month')::date; next_ := t + 1; end if;
  at_ := kind || ':' || d0 || ':' || who;
  select coalesce(jsonb_agg(jsonb_build_object('day', day, 'time', case when at is not null then to_char(at at time zone _tz(), 'FMHH12:MI AM') end, 'what', what, 'ref', ref, 'title', title, 'place', place, 'person', person, 'who', who_, 'status', status, 'tone', tone, 'open', open_) order by day, at nulls last, title), '[]')
    into items from (select c.day, c.at, c.what, c.ref, c.title, c.place, c.person, c.who as who_, c.status, c.tone, c.open_ from _work_calendar_items(f, t, who) c) z;
  give := jsonb_build_object('options', _gc_opts(team, 'id', 'name'));
  -- Open jobs with no time whose day has passed: the ones to plan first
  select count(*) into n_late from work_orders w where w.status <> 'Completed' and w.scheduled_for is null and (w.due_at is null or w.due_at < now()) and case who when 'all' then true when 'none' then w.assigned_to is null else _wo_on_it(w, who::uuid) end;
  select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.id || ' ' || x.title, 'detail', concat_ws(' · ', _wo3_place(x.place), nullif(x.room, ''), coalesce(x.name, 'nobody has it')), 'value', case when x.due_at is not null then 'due ' || _gc_day((x.due_at at time zone _tz())::date) end, 'status', x.priority, 'tone', case x.priority when 'Emergency' then 'bad' when 'High' then 'warn' end,
      'open', jsonb_build_object('screen', 'Work orders', 'ref', x.id), 'actions', _work_calendar_steps(x.id, x.assigned_to, x.scheduled_for, mgr, me, give))) order by x.due_at nulls last, x.id) into late
    from (select w.*, l.name as place, p.full_name as name from work_orders w left join records l on l.id = w.location left join people p on p.id = w.assigned_to
           where w.status <> 'Completed' and w.scheduled_for is null and (w.due_at is null or w.due_at < now()) and case who when 'all' then true when 'none' then w.assigned_to is null else _wo_on_it(w, who::uuid) end order by w.due_at nulls last, w.id limit 40) x;
  return jsonb_build_object('title', 'Calendar', 'offline', true,
    'intro', case kind when 'week' then format('%s to %s', to_char(f, 'FMMonth FMDD'), to_char(t, 'FMMonth FMDD, YYYY')) else to_char(f, 'FMMonth YYYY') end || '. Planned jobs, jobs due, upkeep coming and inspections.',
    'pick', jsonb_build_object('label', 'Who', 'ref', at_, 'options', jsonb_build_array(jsonb_build_object('value', kind || ':' || d0 || ':all', 'label', 'Everyone'), jsonb_build_object('value', kind || ':' || d0 || ':none', 'label', 'Nobody has it yet'))
        || coalesce((select jsonb_agg(jsonb_build_object('value', kind || ':' || d0 || ':' || (x ->> 'id'), 'label', x ->> 'name') order by x ->> 'name') from jsonb_array_elements(team) x), '[]')))
  || case when web then jsonb_build_object('grid', jsonb_build_object('kind', kind, 'from', f, 'to', t, 'today', today, 'who', who, 'items', items, 'people', case when who = 'all' then team when who = 'none' then '[]'::jsonb else (select coalesce(jsonb_agg(x), '[]') from jsonb_array_elements(team) x where x ->> 'id' = who) end,
        'before', kind || ':' || prev || ':' || who, 'after', kind || ':' || next_ || ':' || who, 'now', kind || ':' || today || ':' || who, 'other', case kind when 'week' then 'month' else 'week' end || ':' || case when kind = 'month' and today between f and t then today else f end || ':' || who))
     else jsonb_build_object('tiles', jsonb_build_array(_gc_tile(case kind when 'week' then 'Week before' else 'Month before' end, to_char(prev, 'FMMon FMDD'), null, null, jsonb_build_object('screen', 'Calendar', 'ref', kind || ':' || prev || ':' || who)),
        _gc_tile(case kind when 'week' then 'Week after' else 'Month after' end, to_char(next_, 'FMMon FMDD'), null, null, jsonb_build_object('screen', 'Calendar', 'ref', kind || ':' || next_ || ':' || who)),
        _gc_tile(case kind when 'week' then 'Whole month' else 'One week' end, case kind when 'week' then to_char(d0, 'FMMonth') else 'Open' end, null, null, jsonb_build_object('screen', 'Calendar', 'ref', case kind when 'week' then 'month' else 'week' end || ':' || case when kind = 'month' and today between f and t then today else d0 end || ':' || who)))) end
  || jsonb_build_object('sections', case when web then '[]'::jsonb else coalesce((select jsonb_agg(_gc_sec(case when x.d = today then 'Today, ' else '' end || to_char(x.d, 'FMDay, FMMonth FMDD'),
          (select jsonb_agg(_gc_row(jsonb_build_object('id', i ->> 'ref' || o, 'title', case when i ->> 'what' = 'job' then (i ->> 'ref') || ' ' else '' end || (i ->> 'title'), 'detail', concat_ws(' · ', i ->> 'place', coalesce(i ->> 'who', case when i ->> 'what' = 'job' then 'nobody has it' end)), 'value', i ->> 'time', 'status', i ->> 'status', 'tone', i ->> 'tone',
              'open', case i ->> 'what' when 'job' then jsonb_build_object('screen', 'Work orders', 'ref', i ->> 'ref') when 'upkeep' then jsonb_build_object('screen', 'Assets and PM', 'ref', i ->> 'ref') else jsonb_build_object('screen', 'Inspections') end,
              'actions', case when i ->> 'what' = 'job' and (i ->> 'open')::boolean then _work_calendar_steps(i ->> 'ref', (i ->> 'person')::uuid, null, mgr, me, give) else '[]'::jsonb end)) order by o)
            from jsonb_array_elements(items) with ordinality u(i, o) where i ->> 'day' = x.d::text), 'Nothing planned.') order by x.d)
        from (select g::date as d from generate_series(f, t, interval '1 day') g) x where kind = 'week' or exists (select 1 from jsonb_array_elements(items) i where i ->> 'day' = x.d::text)), '[]') end
    || case when n_late = 0 then '[]'::jsonb else jsonb_build_array(_gc_sec('Past due with no time set', late, null, jsonb_build_object('footer', case when n_late > 40 then 'The first 40 of ' || n_late || '. The rest are on Work orders.' end))) end);
end $$;

-- What can be done to a job from the calendar: the job's own functions, for those who may
create function _work_calendar_steps(p_id text, p_has uuid, p_time timestamptz, p_mgr boolean, p_me uuid, p_give jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select case when p_mgr or p_has = p_me then jsonb_build_array(_gc_a('plan', 'Set a time', 'plan_work_order', jsonb_build_object('p_id', p_id), jsonb_build_array(_gc_f('p_scheduled_for', 'When', 'datetime', true, null, '{"as":"iso"}')), '{"submit":"Save","done":"Planned. The person who asked has been told."}')) else '[]'::jsonb end
    || case when p_mgr then jsonb_build_array(_gc_a('give', case when p_has is null then 'Give it to' else 'Move to' end, 'update_work_order', jsonb_build_object('p_id', p_id), jsonb_build_array(_gc_f('p_assign_to', 'Who', 'choice', true, p_has::text, p_give)), '{"submit":"Save","done":"{=p_assign_to} has it now."}')) else '[]'::jsonb end $$;

select _register_provider('screen', 'facilities.calendar', 'facilities', 'facilities_calendar_screen(jsonb)', 'work_orders/Calendar');
insert into app_menu_screens (stack, screen, needs) values
  ('work_orders', 'Calendar', array['part:staff']::text[]);
select _register_app_screen('work_orders', 'Calendar', 'Maintenance', 'Calendar', 'calendar', '_app_menu_may(text,text)', 15);
revoke all on function _wo_on_it(work_orders, uuid), _work_calendar_items(date, date, text), facilities_calendar_screen(jsonb), _work_calendar_steps(text, uuid, timestamptz, boolean, uuid, jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
