-- 0822: one page for one asset, on the website and the phone: what it is, its warranty, its upkeep, its inspections, every job done on it and
-- what they cost, with changing, retiring and bringing it back.
-- Retired   A retired asset keeps its history and leaves every count: the asset list, upkeep due, campus condition (FCI) and equipment past its life.
--           Its schedules end and its inspection places are retired with it. Finance's own record of a tagged asset is not touched: disposing of
--           one is Finance's step, with the Board's action.
-- Space: no new table. Warranty and retirement sit in the asset's own record, where Construction's hand-over already put the warranty (0471).
-- Checks: stacks/facilities/tests/one_asset.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0822: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

do $do$
declare d text;
begin
  -- Both views keep reading as the person who asks (security_invoker)
  d := pg_get_viewdef('asset_status'::regclass, true);
  if position('WHERE a.kind = ''asset''::text' in d) = 0 then raise exception '0822: asset_status changed; update this migration'; end if;
  execute 'create or replace view asset_status with (security_invoker = true) as ' || replace(d, 'WHERE a.kind = ''asset''::text', 'WHERE a.kind = ''asset''::text AND NOT (a.data ? ''retired_on'')');
  d := pg_get_viewdef('campus_health'::regclass, true);
  if position('           FROM asset_details
          GROUP BY asset_details.location' in d) = 0 then raise exception '0822: campus_health changed; update this migration'; end if;
  execute 'create or replace view campus_health with (security_invoker = true) as ' || replace(d, '           FROM asset_details
          GROUP BY asset_details.location', '           FROM asset_details
          WHERE NOT EXISTS (SELECT 1 FROM records gone WHERE gone.id = asset_details.asset AND gone.data ? ''retired_on'')
          GROUP BY asset_details.location');
  perform pg_temp.swap((select oid::regprocedure from pg_proc where proname = 'facilities_equipment_past_life' and pronamespace = 'public'::regnamespace), $x$ where d.org_id = current_org() and d.location is not null$x$, $x$ where d.org_id = current_org() and not (r.data ? 'retired_on') and d.location is not null$x$);
  perform pg_temp.swap((select oid::regprocedure from pg_proc where proname = '_asset_lists' and pronamespace = 'public'::regnamespace), $x$d.cost, 'In service'$x$, $x$d.cost, case when r.data ? 'retired_on' then 'Retired' else 'In service' end$x$);
end $do$;

-- Who enters corrects, as everywhere: a Specialist or above in Maintenance, or the chief over it
create function _asset_may_change(p uuid) returns boolean language sql stable security definer set search_path = public as $$
  select p is not null and (_facilities_manager(p) or person_rank(p, dept_for('facilities')) >= 2) $$;

-- p_changes holds only what changes; a blank clears it. Each change is in the audit log with what it was.
create function change_asset(p_key text, p_changes jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a records; d asset_details; nu jsonb; nm text; k text; v text; was text; said text[] := '{}'; loc uuid; kept text := _sync_kept_in((select domain from sync_domains where record_kind = 'asset' limit 1));
begin
  if not _asset_may_change(me) then return refuse('facilities.asset.change', 'A Maintenance Specialist or above changes an asset.', p_key); end if;
  if kept is not null then return refuse('facilities.asset.change', kept, p_key); end if;
  select * into a from records where kind = 'asset' and org_id = current_org() and key = btrim(p_key) for update;
  if a.id is null then return jsonb_build_object('allowed', false, 'reason', 'No asset has the tag ' || coalesce(p_key, '') || '.'); end if;
  insert into asset_details (asset, source) values (a.id, 'Entered') on conflict (asset) do nothing;
  select * into d from asset_details where asset = a.id for update;
  nu := coalesce(a.data, '{}'); nm := a.name;
  for k, v in select key, nullif(btrim(value), '') from jsonb_each_text(coalesce(p_changes, '{}')) loop
    if length(v) > 200 then return jsonb_build_object('allowed', false, 'reason', 'Keep each answer short.'); end if;
    if k in ('acquired', 'warranty_ends') and v is not null and not pg_input_is_valid(v, 'date') then return jsonb_build_object('allowed', false, 'reason', 'Write the dates as a day, such as 2026-08-10.'); end if;
    if k in ('cost', 'replacement_cost', 'life_years') and v is not null and (not pg_input_is_valid(v, 'numeric') or v::numeric < 0 or v::numeric > 999999999) then return jsonb_build_object('allowed', false, 'reason', 'Costs and years are numbers, zero or more.'); end if;
    case k
      when 'name' then
        if v is null then return jsonb_build_object('allowed', false, 'reason', 'An asset needs a name.'); end if;
        was := nm; nm := v;
      when 'warranty_ends' then was := nu ->> 'warranty_ends'; nu := case when v is null then nu - 'warranty_ends' else nu || jsonb_build_object('warranty_ends', v::date) end;
      when 'location' then
        select id into loc from records where kind = 'location' and org_id = a.org_id and key = v;
        if loc is null then return jsonb_build_object('allowed', false, 'reason', 'Choose the campus or building it is at.'); end if;
        was := (select key from records where id = d.location); d.location := loc;
      when 'category' then was := d.category; d.category := v;
      when 'make' then was := d.make; d.make := v;
      when 'model' then was := d.model; d.model := v;
      when 'serial' then was := d.serial; d.serial := v;
      when 'acquired' then was := d.acquired::text; d.acquired := v::date;
      when 'cost' then was := d.cost::text; d.cost := v::numeric;
      when 'replacement_cost' then was := d.replacement_cost::text; d.replacement_cost := v::numeric;
      when 'life_years' then
        if v::numeric not between 1 and 100 then return jsonb_build_object('allowed', false, 'reason', 'Expected life is 1 to 100 years.'); end if;
        was := d.life_years::text; d.life_years := round(v::numeric);
      else return jsonb_build_object('allowed', false, 'reason', 'An asset has no field called ' || k || '.');
    end case;
    if was is distinct from v and not (k in ('cost', 'replacement_cost', 'life_years') and was is not null and v is not null and was::numeric = v::numeric) then said := said || format('%s: %s, was %s', replace(k, '_', ' '), coalesce(v, 'blank'), coalesce(was, 'blank')); end if;
  end loop;
  if cardinality(said) = 0 then return jsonb_build_object('allowed', true, 'changed', 0); end if;
  update records set name = nm, data = nu, updated_by = me, updated_at = now() where id = a.id;
  update asset_details set location = d.location, category = d.category, make = d.make, model = d.model, serial = d.serial, acquired = d.acquired, cost = d.cost, replacement_cost = d.replacement_cost, life_years = d.life_years where asset = a.id;
  perform write_audit('facilities.asset.change', 'Allowed', concat_ws('; ', a.key, array_to_string(said, '; ')));
  return jsonb_build_object('allowed', true, 'changed', cardinality(said));
end $$;

create function retire_asset(p_key text, p_why text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a records; why text := nullif(btrim(p_why), ''); n int; p int;
begin
  if not _facilities_manager(me) then return refuse('facilities.asset.retire', 'A Maintenance manager retires an asset.', p_key); end if;
  select * into a from records where kind = 'asset' and org_id = current_org() and key = btrim(p_key) for update;
  if a.id is null then return jsonb_build_object('allowed', false, 'reason', 'No asset has the tag ' || coalesce(p_key, '') || '.'); end if;
  if a.data ? 'retired_on' then return jsonb_build_object('allowed', false, 'reason', a.name || ' is already retired.'); end if;
  if why is null or length(why) > 200 then return jsonb_build_object('allowed', false, 'reason', 'Say why in a few words: replaced, broken, sold or moved out of the district.'); end if;
  update records set data = coalesce(data, '{}') || jsonb_build_object('retired_on', (now() at time zone _tz())::date, 'retired_why', why), updated_by = me, updated_at = now() where id = a.id;
  update asset_schedules set active = false where asset = a.id and active; get diagnostics n = row_count;
  update inspection_points set active = false where asset = a.id and active; get diagnostics p = row_count;
  perform write_audit('facilities.asset.retire', 'Allowed', concat_ws('; ', a.key, why, _n_words(n, 'schedule ended', 'schedules ended'), _n_words(p, 'inspection place retired', 'inspection places retired')));
  return jsonb_build_object('allowed', true, 'said', 'Retired.' || case when n > 0 then ' Its upkeep stopped.' else '' end || case when p > 0 then ' Its inspections stopped.' else '' end);
end $$;

create function return_asset(p_key text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a records;
begin
  if not _facilities_manager(me) then return refuse('facilities.asset.retire', 'A Maintenance manager brings an asset back.', p_key); end if;
  update records set data = data - 'retired_on' - 'retired_why', updated_by = me, updated_at = now() where kind = 'asset' and org_id = current_org() and key = btrim(p_key) and data ? 'retired_on' returning * into a;
  if a.id is null then return jsonb_build_object('allowed', false, 'reason', 'That asset is not retired.'); end if;
  perform write_audit('facilities.asset.retire', 'Allowed', a.key || '; back in use');
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ the page
create function facilities_asset_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); a records; d asset_details; q text := '%' || lower(coalesce(p_args ->> 'q', '')) || '%'; mgr boolean := _facilities_manager(me); edit boolean := _asset_may_change(me); gone boolean; today date := (now() at time zone _tz())::date;
        cost numeric; jobs int; open_ int; used numeric; warr date; sf jsonb; procs jsonb; places jsonb;
begin
  if not _wo3_staff() then return null; end if;
  if p_args ->> 'ref' is null then
    return jsonb_build_object('title', 'Assets', 'intro', 'Equipment by campus. Open one for its upkeep, its history and what it has cost.', 'search', jsonb_build_object('prompt', 'Find by name, tag, serial or campus', 'q', p_args ->> 'q'),
      'sections', jsonb_build_array(_gc_sec('In use', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.key, 'title', x.name, 'detail', concat_ws(' · ', x.key, _wo3_place(x.location), x.category), 'value', _gc_day(x.next_pm), 'status', x.pm_state, 'tone', case x.pm_state when 'PM overdue' then 'bad' when 'PM due soon' then 'warn' when 'Current' then 'ok' end,
            'open', jsonb_build_object('screen', 'Assets and PM', 'ref', x.key))) order by x.next_pm nulls last, x.key)
          from (select s.* from asset_status s left join asset_details t on t.asset = s.asset where lower(concat_ws(' ', s.key, s.name, s.location, s.make, s.model, t.serial)) like q order by s.next_pm nulls last, s.key limit 200) x), 'No asset matches.', '{"footer":"Up to 200, the next upkeep first. Search to find another."}'),
        _gc_sec('Retired', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.key, 'title', x.name, 'detail', concat_ws(' · ', x.key, x.data ->> 'retired_why'), 'value', _gc_day((x.data ->> 'retired_on')::date), 'open', jsonb_build_object('screen', 'Assets and PM', 'ref', x.key))) order by x.data ->> 'retired_on' desc)
          from (select * from records where kind = 'asset' and data ? 'retired_on' and lower(concat_ws(' ', key, name)) like q order by data ->> 'retired_on' desc limit 100) x), 'None.')));
  end if;
  select * into a from records where kind = 'asset' and org_id = current_org() and key = p_args ->> 'ref';
  if a.id is null then return null; end if;
  select * into d from asset_details where asset = a.id;
  gone := a.data ? 'retired_on'; warr := case when pg_input_is_valid(a.data ->> 'warranty_ends', 'date') then (a.data ->> 'warranty_ends')::date end;
  select coalesce(sum(c.total_cost), 0), count(*), count(*) filter (where w.status <> 'Completed') into cost, jobs, open_ from work_orders w join work_order_costs c on c.work_order = w.id where w.asset = a.id;
  used := (select life_used_pct from asset_status where asset = a.id);
  select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', title) order by title), '[]') into procs from work_procedures where app = 'work_orders' and active;
  select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', _wo3_place(name)) order by name), '[]') into places from records where kind = 'location';
  sf := jsonb_build_array(_gc_f('p_name', 'The work', 'text', true, null, '{"help":"Such as Change the filters."}'), _gc_f('p_every_days', 'Days between jobs', 'number', false, null, '{"as":"int","help":"30 for each month, 365 for each year. Blank for once."}'),
    _gc_f('p_next_on', 'Next due', 'date', false, null, '{"help":"Blank counts from today."}'), _gc_f('p_procedure', 'Steps from a procedure', 'choice', false, null, jsonb_build_object('options', procs)), _gc_f('p_steps', 'Or write the steps here, one on each line', 'long', false));
  return jsonb_build_object('title', a.name, 'offline', true, 'back', jsonb_build_object('screen', 'Assets and PM', 'label', 'Assets'),
    'intro', concat_ws(' · ', a.key, _wo3_place((select name from records where id = d.location)), nullif(concat_ws(' ', d.make, d.model), '')),
    'note', case when gone then format('Retired %s: %s', _gc_day((a.data ->> 'retired_on')::date), a.data ->> 'retired_why') when warr >= today then format('Under warranty until %s. Check the warranty before paying for a repair.', _gc_day(warr)) end,
    'tiles', jsonb_build_array(_gc_tile('Cost to date', _gc_money(cost), null, _n_words(jobs, 'job', 'jobs')), _gc_tile('Open work', open_::text, case when open_ > 0 then 'warn' end),
      _gc_tile('Next upkeep', coalesce(_gc_day(d.next_pm), 'None'), case when d.next_pm < today then 'bad' when d.next_pm <= today + 14 then 'warn' end), _gc_tile('Life used', coalesce(used || '%', 'Not known'), case when used >= 100 then 'warn' end, case when d.life_years is not null then 'of ' || _n_words(d.life_years, 'year', 'years') end)),
    'actions', case when gone then case when mgr then jsonb_build_array(_gc_a('return', 'Bring it back', 'return_asset', jsonb_build_object('p_key', a.key), '[]', '{"confirm":"Put it back on the list? Set its upkeep again after.","done":"Back in use. Set its upkeep again."}')) else '[]'::jsonb end
      else jsonb_build_array(_gc_a('job', 'New work order', 'create_work_order', jsonb_build_object('p_asset_key', a.key, 'p_location_key', (select key from records where id = d.location), 'p_channel', 'Web form', 'p_client_ref', '{new}'),
          jsonb_build_array(_gc_f('p_title', 'Problem', 'text', true), _gc_f('p_detail', 'Details', 'long', false), _gc_f('p_priority', 'How urgent', 'choice', true, 'Medium', '{"options":["Low","Medium","High","Emergency"]}')), '{"style":"primary","submit":"Create work order","done":"{id} created."}'))
        || case when edit then jsonb_build_array(_gc_a('edit', 'Change it', 'change_asset', jsonb_build_object('p_key', a.key), jsonb_build_array(
            _gc_f('name', 'Name', 'text', true, a.name, '{"arg":"p_changes.name"}'), _gc_f('location', 'Campus', 'choice', true, (select key from records where id = d.location), jsonb_build_object('arg', 'p_changes.location', 'options', places)),
            _gc_f('category', 'Kind of work', 'choice', false, d.category, jsonb_build_object('arg', 'p_changes.category', 'blank', 'empty', 'options', coalesce(_setting('wo_categories'), '[]') || case when d.category is not null and not (coalesce(_setting('wo_categories'), '[]') ? d.category) then jsonb_build_array(d.category) else '[]'::jsonb end)),
            _gc_f('make', 'Make', 'text', false, d.make, '{"arg":"p_changes.make","blank":"empty"}'), _gc_f('model', 'Model', 'text', false, d.model, '{"arg":"p_changes.model","blank":"empty"}'), _gc_f('serial', 'Serial number', 'text', false, d.serial, '{"arg":"p_changes.serial","blank":"empty"}'),
            _gc_f('acquired', 'Acquired', 'date', false, d.acquired::text, '{"arg":"p_changes.acquired","blank":"empty"}'), _gc_f('warranty_ends', 'Warranty ends', 'date', false, warr::text, '{"arg":"p_changes.warranty_ends","blank":"empty"}'),
            _gc_f('cost', 'Cost', 'number', false, d.cost::text, '{"arg":"p_changes.cost","blank":"empty"}'), _gc_f('replacement_cost', 'Replacement cost', 'number', false, d.replacement_cost::text, '{"arg":"p_changes.replacement_cost","blank":"empty"}'),
            _gc_f('life_years', 'Expected life in years', 'number', false, d.life_years::text, '{"arg":"p_changes.life_years","blank":"empty"}')), '{"submit":"Save","done":"Saved."}')) else '[]'::jsonb end
        || case when mgr then jsonb_build_array(_gc_a('schedule', 'Add upkeep', 'save_asset_schedule', jsonb_build_object('p_asset_key', a.key), sf, '{"submit":"Save","done":"Saved. Its job opens by itself ahead of the day it is due."}'),
            _gc_a('retire', 'Retire', 'retire_asset', jsonb_build_object('p_key', a.key), jsonb_build_array(_gc_f('p_why', 'Why', 'text', true, null, '{"help":"Replaced, broken, sold."}')), '{"style":"destructive","submit":"Retire it","intro":"Its upkeep and inspections stop, and it leaves every count. Its history stays. Finance''s own record of it does not change.","done":"{said}"}')) else '[]'::jsonb end end,
    'sections', jsonb_build_array(
      _gc_sec('Upkeep', (select jsonb_agg(_gc_row(jsonb_build_object('id', s.id, 'title', s.name, 'detail', concat_ws(' · ', _every_words(s.every_days), case when p.title is not null then 'steps from ' || p.title when cardinality(s.steps) > 0 then _n_words(cardinality(s.steps), 'step', 'steps') else 'no steps' end, 'last ' || lower(coalesce(_gc_day(s.last_done), 'never'))),
            'value', _gc_day(s.next_on), 'status', case when s.next_on < today then 'Overdue' when s.next_on <= today + 14 then 'Due soon' else 'Current' end, 'tone', case when s.next_on < today then 'bad' when s.next_on <= today + 14 then 'warn' else 'ok' end,
            'lines', (select jsonb_agg(jsonb_build_object('title', o || '. ' || x) order by o) from unnest(coalesce(p.steps, s.steps)) with ordinality u(x, o)),
            'actions', case when mgr then jsonb_build_array(_gc_a('change', 'Change', 'save_asset_schedule', jsonb_build_object('p_asset_key', a.key, 'p_id', s.id),
                (select jsonb_agg(f || case f ->> 'name' when 'p_name' then jsonb_build_object('value', s.name) when 'p_every_days' then _gc_strip(jsonb_build_object('value', s.every_days::text)) when 'p_next_on' then _gc_strip(jsonb_build_object('value', s.next_on)) when 'p_procedure' then _gc_strip(jsonb_build_object('value', s.procedure)) else _gc_strip(jsonb_build_object('value', nullif(array_to_string(s.steps, E'\n'), ''))) end order by o) from jsonb_array_elements(sf) with ordinality u(f, o)),
                '{"title":"Change this upkeep","submit":"Save","done":"Saved."}'),
              _gc_a('end', 'Stop', 'end_asset_schedule', jsonb_build_object('p_id', s.id), '[]', jsonb_build_object('style', 'destructive', 'confirm', format('Stop %s? No more jobs open for it. One already open stays.', s.name), 'done', 'Stopped.'))) else '[]'::jsonb end)) order by s.next_on nulls last, s.name)
          from asset_schedules s left join work_procedures p on p.id = s.procedure where s.asset = a.id and s.active), 'No upkeep is set for it.'),
      _gc_sec('Work done and open', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.id || ' ' || x.title, 'detail', concat_ws(' · ', x.kind, _gc_day((x.created_at at time zone _tz())::date), x.who), 'value', case when x.total_cost > 0 then _gc_money(x.total_cost) end, 'status', x.status, 'tone', case when x.status = 'Completed' then 'ok' else 'warn' end,
            'open', jsonb_build_object('screen', 'Work orders', 'ref', x.id))) order by x.status = 'Completed', x.created_at desc)
          from (select w.*, c.total_cost, (select full_name from people where id = w.assigned_to) as who from work_orders w join work_order_costs c on c.work_order = w.id where w.asset = a.id order by w.status = 'Completed', w.created_at desc limit 100) x), 'No work order yet.', case when jobs > 100 then jsonb_build_object('footer', 'The newest 100 of ' || jobs || '.') else '{}'::jsonb end))
      || case when cost > 0 then jsonb_build_array(_gc_sec('Cost by year', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.y, 'title', x.y::text, 'detail', _n_words(x.n, 'job', 'jobs'), 'value', _gc_money(x.c))) order by x.y desc)
          from (select extract(year from coalesce(w.completed_at, w.created_at) at time zone _tz())::int as y, count(*) as n, sum(c.total_cost) as c from work_orders w join work_order_costs c on c.work_order = w.id where w.asset = a.id group by 1 order by 1 desc limit 10) x), null, '{"footer":"Labor at the trade''s rate, parts, and vendor invoices Finance approved."}')) else '[]'::jsonb end
      || case when exists (select 1 from inspection_points where asset = a.id and active) then jsonb_build_array(_gc_sec('Inspections', (select jsonb_agg(_gc_row(jsonb_build_object('id', p.id, 'title', t.name, 'detail', concat_ws(' · ', p.area, 'last ' || lower(coalesce(_gc_day(i.last_done::date), 'never'))), 'value', _gc_day(i.due_on), 'status', i.state, 'tone', case i.state when 'Current' then 'ok' when 'Due this week' then 'warn' else 'bad' end)) order by t.name)
          from inspection_points p join inspection_templates t on t.id = p.template left join inspections_due i on i.point = p.id where p.asset = a.id and p.active))) else '[]'::jsonb end
      || jsonb_build_array(_gc_sec('About it', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'f' || o, 'title', f ->> 0, 'value', f ->> 1)) order by o) from jsonb_array_elements(jsonb_build_array(
            jsonb_build_array('Asset tag', a.key), jsonb_build_array('Kind of work', d.category), jsonb_build_array('Serial number', d.serial), jsonb_build_array('Acquired', _gc_day(d.acquired)), jsonb_build_array('Warranty', case when warr is null then null when warr < today then 'Ended ' || _gc_day(warr) else 'Until ' || _gc_day(warr) end),
            jsonb_build_array('Cost', _gc_money(d.cost)), jsonb_build_array('Replacement cost', _gc_money(d.replacement_cost)), jsonb_build_array('Expected life', _n_words(d.life_years, 'year', 'years')), jsonb_build_array('Where it came from', d.source))) with ordinality u(f, o) where nullif(f ->> 1, '') is not null))));
end $$;
select _register_provider('screen', 'facilities.asset', 'facilities', 'facilities_asset_screen(jsonb)', 'work_orders/Assets and PM');

do $do$ begin
  perform pg_temp.swap('asset_by_code(text)', $x$'last_pm', d.last_pm, 'next_pm', d.next_pm),$x$, $x$'last_pm', d.last_pm, 'next_pm', d.next_pm, 'warranty_ends', a.data ->> 'warranty_ends', 'retired_on', a.data ->> 'retired_on'), 'may_open', _wo3_staff(),$x$);
end $do$;

revoke all on function _asset_may_change(uuid), change_asset(text, jsonb), retire_asset(text, text), return_asset(text), facilities_asset_screen(jsonb) from public, anon, authenticated;
grant execute on function change_asset(text, jsonb), retire_asset(text, text), return_asset(text) to authenticated;
select _hand_functions_to_app();
