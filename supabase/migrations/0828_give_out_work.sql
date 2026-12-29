-- 0828 Several people on one job, two requests for one problem, and many jobs at once.
--
--   * A job still has one person who leads it (assigned_to). Others can be on it too: it is in their list, their calendar and
--     their to-dos, and they tick its steps, add photos, plan it and close it as the lead does.
--   * Two requests for one problem are joined: one stays, the other is closed as joined and says which. Whoever sent the
--     other is told so, sees that it isn't finished yet, and is told again when the one that stays is done. Its photos show on
--     the one that stays. A joined request is not counted as a finished job.
--   * A manager gives several jobs to one person, or changes how urgent several are, in one step. Each goes through
--     update_work_order, so every check and every notice is the same as doing them one by one.
-- All three are on one shared screen, Give out work, on the website and the phone.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0828: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create table if not exists work_order_crew (
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  work_order text not null references work_orders(id) on delete cascade,
  person uuid not null references people(id) on delete cascade,
  added_by uuid references people(id) on delete set null,
  added_at timestamptz not null default now(),
  primary key (work_order, person)
);
select _org_table('work_order_crew');
revoke select on work_order_crew from authenticated;
create index if not exists work_order_crew_person on work_order_crew (person);
alter table work_orders add column if not exists joined_into text references work_orders(id) on delete set null;
create index if not exists work_orders_joined on work_orders (joined_into) where joined_into is not null;

create or replace function _wo_on_it(w work_orders, p uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(w.assigned_to = p, false) or (p is not null and exists (select 1 from work_order_crew c where c.work_order = w.id and c.person = p)) $$;
create or replace function _wo_works(w work_orders, p uuid) returns boolean
language sql stable security definer set search_path = public as $$ select p is not null and (_wo_on_it(w, p) or _facilities_manager(p)) $$;
-- The others on a job, not its lead
create or replace function _wo_crew(w work_orders) returns text[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(p.full_name order by p.full_name), '{}') from work_order_crew c join people p on p.id = c.person where c.work_order = w.id and c.person is distinct from w.assigned_to $$;

create or replace function set_work_order_crew(p_id text, p_person uuid, p_on boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); w work_orders;
begin
  select * into w from work_orders where id = p_id and org_id = current_org() for update;
  if w.id is null or not coalesce(_facilities_manager(me), false) then return refuse('facilities.work_order.crew', 'A Maintenance manager says who is on a job.', p_id); end if;
  if w.status = 'Completed' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is completed.'); end if;
  if p_on then
    if w.assigned_to is null then return jsonb_build_object('allowed', false, 'reason', 'Give the job to somebody first. The others join them.'); end if;
    if w.assigned_to = p_person then return jsonb_build_object('allowed', false, 'reason', 'They already lead this job.'); end if;
    if not exists (select 1 from jsonb_array_elements(_maintenance_team()) x where (x ->> 'id')::uuid = p_person) then return jsonb_build_object('allowed', false, 'reason', 'Choose someone on the Maintenance team.'); end if;
    insert into work_order_crew (work_order, person, added_by) values (w.id, p_person, me) on conflict do nothing;
  else
    delete from work_order_crew where work_order = w.id and person = p_person;
  end if;
  perform write_audit('facilities.work_order.crew', 'Allowed', concat_ws('; ', p_id, case when p_on then 'added' else 'taken off' end, p_person::text));
  return jsonb_build_object('allowed', true, 'crew', to_jsonb(_wo_crew(w)));
end $$;

-- Open requests at the same place that may be the same problem: the same asset, the same room, or the same kind of work with a word in common.
create or replace function _wo_alike(w work_orders) returns setof work_orders
language sql stable security definer set search_path = public as $$
  select x.* from work_orders x
   where x.id <> w.id and x.org_id = w.org_id and x.status <> 'Completed' and x.kind = 'Corrective' and w.kind = 'Corrective' and w.status <> 'Completed' and x.location = w.location
     and x.created_at between w.created_at - interval '30 days' and w.created_at + interval '30 days'
     and (x.asset = w.asset or (nullif(lower(trim(x.room)), '') = lower(trim(w.room)) and x.category is not distinct from w.category)
          or (x.category = w.category and exists (select 1 from regexp_split_to_table(lower(x.title), '[^a-z]+') a where length(a) > 3 and a not in ('room', 'with', 'from', 'that', 'this', 'needs', 'need', 'broken', 'work', 'working', 'repair', 'please', 'near', 'hall', 'door', 'office', 'does')
                                                     and a in (select b from regexp_split_to_table(lower(w.title), '[^a-z]+') b))))
   order by x.created_at limit 10 $$;

create or replace function join_work_orders(p_keep text, p_other text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); k work_orders; o work_orders;
begin
  select * into k from work_orders where id = p_keep and org_id = current_org() for update;
  select * into o from work_orders where id = p_other and org_id = current_org() for update;
  if k.id is null or o.id is null or not coalesce(_facilities_manager(me), false) then return refuse('facilities.work_order.join', 'A Maintenance manager joins two requests.', concat_ws('; ', p_keep, p_other)); end if;
  if k.id = o.id then return jsonb_build_object('allowed', false, 'reason', 'Choose two different requests.'); end if;
  if k.status = 'Completed' or o.status = 'Completed' then return jsonb_build_object('allowed', false, 'reason', 'Both requests have to be open.'); end if;
  if k.kind <> 'Corrective' or o.kind <> 'Corrective' then return jsonb_build_object('allowed', false, 'reason', 'Only repair requests are joined. Upkeep has its own schedule.'); end if;
  if k.location is distinct from o.location then return jsonb_build_object('allowed', false, 'reason', 'They are at two different places.'); end if;
  -- What is written against a job stays with it, so the one with work on it is the one to keep
  if exists (select 1 from work_order_parts where work_order = o.id) or exists (select 1 from work_order_labor where work_order = o.id and removed_at is null) or exists (select 1 from work_order_vendor_jobs where work_order = o.id)
     or exists (select 1 from ss_deficiencies where work_order = o.id) or exists (select 1 from inspections where follow_up = o.id) or exists (select 1 from cleanliness_inspections where follow_up = o.id)
     or exists (select 1 from asbestos_checks where work_order = o.id) or exists (select 1 from pest_treatments where work_order = o.id) then
    return jsonb_build_object('allowed', false, 'reason', o.id || ' has hours, parts, a vendor or an inspection behind it. Keep that one, and join the other to it.'); end if;
  update work_orders set joined_into = k.id where joined_into = o.id;
  update work_orders set joined_into = k.id, status = 'Completed', completed_at = now(), note = 'The same problem as ' || k.id || '. Follow that one.' where id = o.id;
  insert into work_order_updates (work_order, kind, body, by_person) values (k.id, 'Step', o.id || ' was joined to this one: ' || o.title, me);
  perform write_audit('facilities.work_order.join', 'Allowed', o.id || ' into ' || k.id);
  return jsonb_build_object('allowed', true, 'id', k.id);
end $$;

create or replace function update_many_work_orders(p_ids text[], p_assign_to uuid default null, p_priority text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i text; r jsonb; n int := 0; why text[] := '{}';
begin
  if not coalesce(_facilities_manager(current_person_id()), false) then return refuse('facilities.work_order.update', 'A Maintenance manager gives out work.', array_to_string(p_ids, ', ')); end if;
  if coalesce(cardinality(p_ids), 0) not between 1 and 100 then return jsonb_build_object('allowed', false, 'reason', 'Choose between 1 and 100 jobs.'); end if;
  if p_assign_to is null and p_priority is null then return jsonb_build_object('allowed', false, 'reason', 'Choose who gets them, or how urgent they are.'); end if;
  if p_assign_to is not null and not exists (select 1 from jsonb_array_elements(_maintenance_team()) x where (x ->> 'id')::uuid = p_assign_to) then return jsonb_build_object('allowed', false, 'reason', 'Choose someone on the Maintenance team.'); end if;
  for i in select distinct u from unnest(p_ids) u order by u loop
    if not exists (select 1 from work_orders where id = i and org_id = current_org()) then why := why || ('No work order ' || i || '.'); continue; end if;
    r := update_work_order(i, null, p_assign_to, null, p_priority);
    if coalesce((r ->> 'allowed')::boolean, false) then n := n + 1; else why := why || (r ->> 'reason'); end if;
  end loop;
  return jsonb_build_object('allowed', n > 0, 'changed', n, 'reason', nullif(array_to_string(why, ' '), ''), 'said', concat_ws(' ', _n_words(n, 'job', 'jobs') || ' changed.', nullif(array_to_string(why, ' '), '')));
end $$;

-- ===== Where the older functions learn about it =====
do $do$ begin
  perform pg_temp.swap('_work_order_json(work_orders,uuid,boolean)', $x$'mine', coalesce(w.assigned_to = me, false),$x$, $x$'mine', _wo_on_it(w, me), 'crew', to_jsonb(_wo_crew(w)), 'lead', coalesce(w.assigned_to = me, false), 'joined_into', w.joined_into,$x$);
  perform pg_temp.swap('_work_order_json(work_orders,uuid,boolean)', $x$(coalesce(is_mgr, false) or coalesce(w.assigned_to = me, false))$x$, $x$(coalesce(is_mgr, false) or _wo_on_it(w, me))$x$);
  perform pg_temp.swap('update_work_order(text,text,uuid,text,text,numeric)', 'not is_mgr and (w.assigned_to is distinct from me or', 'not is_mgr and (not _wo_on_it(w, me) or');
  perform pg_temp.swap('my_work_orders()', 'where x.assigned_to = me and (x.status', 'where (x.assigned_to = me or x.id in (select c.work_order from work_order_crew c where c.person = me)) and x.joined_into is null and (x.status');
  perform pg_temp.swap('work_order_job(text)', 'mine := coalesce(w.assigned_to = me, false);', 'mine := _wo_on_it(w, me);');
  perform pg_temp.swap('work_order_job(text)', $x$'asked_by_me', asker,$x$, $x$'asked_by_me', asker, 'crew', to_jsonb(_wo_crew(w)), 'joined_into', w.joined_into, 'may_give_out', mgr and open_,
      'joined', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'title', x.title, 'by', coalesce((select full_name from people where id = x.requester), x.requested_by)) order by x.created_at), '[]') from work_orders x where x.joined_into = w.id),$x$);
  perform pg_temp.swap('plan_work_order(text,timestamptz,text)', 'coalesce(w.assigned_to = me, false)', '_wo_on_it(w, me)');
  perform pg_temp.swap('close_vendor_job(uuid,text,text)', 'coalesce(w.assigned_to = me, false)', '_wo_on_it(w, me)');
  perform pg_temp.swap('work_order_card(text)', 'coalesce(w.assigned_to = me, false)', '_wo_on_it(w, me)');
  perform pg_temp.swap('_wo_photo_may_add(work_orders)', 'w.assigned_to is not distinct from current_person_id() and w.assigned_to is not null', '_wo_on_it(w, current_person_id())');
  perform pg_temp.swap('work_order_photos(text)', 'from work_order_photos p where p.work_order = w.id', 'from work_order_photos p where p.work_order = w.id or p.work_order in (select x.id from work_orders x where x.joined_into = w.id)');
  perform pg_temp.swap('facilities_mine_todo(jsonb)', 'where w.assigned_to = current_person_id() and', 'where (w.assigned_to = current_person_id() or w.id in (select c.work_order from work_order_crew c where c.person = current_person_id())) and');
  perform pg_temp.swap('work_order_arrived(text)', 'w.assigned_to is distinct from me', 'not _wo_on_it(w, me)');
  perform pg_temp.swap('work_orders_list(jsonb,integer,integer)', $x$' and $1 in (w.created_by, w.assigned_to, w.requester)'$x$, $x$' and ($1 in (w.created_by, w.assigned_to, w.requester) or w.id in (select c.work_order from work_order_crew c where c.person = $1))'$x$);
  perform pg_temp.swap('work_orders_list(jsonb,integer,integer)', $x$' and w.assigned_to = $5'$x$, $x$' and (w.assigned_to = $5 or w.id in (select c.work_order from work_order_crew c where c.person = $5))'$x$);
  perform pg_temp.swap('_work_calendar_items(date,date,text)', 'w.assigned_to, p.full_name,', $x$w.assigned_to, p.full_name || case when cardinality(_wo_crew(w)) > 0 then ' with ' || array_to_string(_wo_crew(w), ', ') else '' end,$x$);
  perform pg_temp.swap('_work_calendar_items(date,date,text)', 'where o.scheduled_for >= f and o.scheduled_for < t', 'where o.scheduled_for >= f and o.scheduled_for < t and o.joined_into is null');
  -- A joined request: its sender is told what became of it, and again when the one that stays is done
  perform pg_temp.swap('_wo_told()', $x$  if new.status = 'Completed' and old.status <> 'Completed' then$x$, $x$  if new.joined_into is not null and old.joined_into is null then
    perform _wo_step(new, 'Joined with ' || new.joined_into || ', the same problem', 'joined with another request', 'joined with ' || new.joined_into || ', a request for the same problem. You are told when it is done');
    return null;
  end if;
  if new.status = 'Completed' and old.status <> 'Completed' then
    perform _wo_step(j, 'Done, with ' || new.id, 'done', 'done') from work_orders j where j.joined_into = new.id;
    update work_orders set completed_at = new.completed_at where joined_into = new.id;$x$);
  perform pg_temp.swap('my_requests()', $x$'stage', case when w.status = 'Completed' then 'Done'$x$, $x$'stage', case when w.joined_into is not null and exists (select 1 from work_orders k where k.id = w.joined_into and k.status <> 'Completed') then 'Joined with ' || w.joined_into || ', the same problem' when w.status = 'Completed' then 'Done'$x$);
  perform pg_temp.swap('reopen_work_order(text,text)', 'completed_at = null, note = null,', 'completed_at = null, note = null, joined_into = null,');
  perform pg_temp.swap('facilities_measures(jsonb)', $x$where o.status = 'Completed' and o.completed_at >= w.t1 and$x$, $x$where o.status = 'Completed' and o.joined_into is null and o.completed_at >= w.t1 and$x$);
  perform pg_temp.swap('facilities_measures(jsonb)', $x$where o.status = 'Completed' and o.kind = 'Corrective' and$x$, $x$where o.status = 'Completed' and o.joined_into is null and o.kind = 'Corrective' and$x$);
end $do$;

-- ===== Give out work, the same on the website and the phone =====
create or replace function facilities_give_out_screen(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); may boolean := coalesce(_facilities_manager(current_person_id()), false); ref_ text := nullif(p_args ->> 'ref', ''); w work_orders; team jsonb; who uuid; jobs jsonb; flags jsonb; n int; alike jsonb;
  urg jsonb := '[{"value": "", "label": "Leave as it is"}, {"value": "Emergency", "label": "Emergency"}, {"value": "High", "label": "High"}, {"value": "Medium", "label": "Medium"}, {"value": "Low", "label": "Low"}]';
begin
  if not (may or coalesce(reads_all(), false)) then return null; end if;
  team := (select coalesce(jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', x ->> 'name') order by x ->> 'name'), '[]') from jsonb_array_elements(_maintenance_team()) x);
  if ref_ is not null and ref_ not like 'who:%' then
    select * into w from work_orders where id = ref_ and org_id = current_org();
    if w.id is null then return null; end if;
    may := may and w.status <> 'Completed';
    return jsonb_build_object('title', w.id, 'intro', w.title, 'back', jsonb_build_object('screen', 'Give out work', 'label', 'Give out work'),
      'note', case when w.joined_into is not null then 'Joined with ' || w.joined_into || ', the same problem.' end,
      'actions', case when may then jsonb_build_array(
          _gc_a('lead', case when w.assigned_to is null then 'Give it to somebody' else 'Change who leads it' end, 'update_work_order', jsonb_build_object('p_id', w.id), jsonb_build_array(_gc_f('p_assign_to', 'Who leads it', 'choice', true, w.assigned_to::text, jsonb_build_object('options', team))), '{"style": "primary", "submit": "Save", "done": "Saved."}'))
        || case when w.assigned_to is null then '[]'::jsonb else jsonb_build_array(_gc_a('crew', 'Add somebody to it', 'set_work_order_crew', jsonb_build_object('p_id', w.id, 'p_on', true), jsonb_build_array(_gc_f('p_person', 'Who', 'choice', true, null, jsonb_build_object('options',
             (select coalesce(jsonb_agg(x), '[]') from jsonb_array_elements(team) x where (x ->> 'value')::uuid is distinct from w.assigned_to and not exists (select 1 from work_order_crew c where c.work_order = w.id and c.person = (x ->> 'value')::uuid))))), '{"submit": "Add", "done": "Added. It is on their list."}')) end else '[]'::jsonb end,
      'sections', jsonb_build_array(
        _gc_sec('Who is on it', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.full_name, 'value', case when z.lead then 'Leads it' end,
              'actions', case when may and not z.lead then jsonb_build_array(_gc_a('off', 'Take off', 'set_work_order_crew', jsonb_build_object('p_id', w.id, 'p_person', z.id, 'p_on', false), '[]', '{"done": "Taken off."}')) end)) order by z.lead desc, z.full_name)
            from (select p.id, p.full_name, p.id = w.assigned_to as lead from people p where p.id = w.assigned_to or p.id in (select c.person from work_order_crew c where c.work_order = w.id)) z), 'Nobody yet.'),
        _gc_sec('May be the same problem', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.id || ' · ' || x.title, 'detail', concat_ws(' · ', nullif(x.room, ''), x.category, 'sent ' || _gc_day((x.created_at at time zone _tz())::date), x.requested_by), 'value', x.status, 'open', jsonb_build_object('screen', 'Give out work', 'ref', x.id),
              'actions', case when may then jsonb_build_array(_gc_a('join', 'Join it to ' || w.id, 'join_work_orders', jsonb_build_object('p_keep', w.id, 'p_other', x.id), '[]',
                jsonb_build_object('confirm', format('Close %s as the same problem as %s? Whoever sent it is told, and told again when %s is done.', x.id, w.id, w.id), 'done', 'Joined.'))) end)) order by x.created_at) from _wo_alike(w) x), 'No other open request looks like this one.'))
        || case when exists (select 1 from work_orders where joined_into = w.id) then jsonb_build_array(_gc_sec('Joined to this one', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.id || ' · ' || x.title, 'detail', x.requested_by)) order by x.created_at) from work_orders x where x.joined_into = w.id))) else '[]'::jsonb end);
  end if;
  if ref_ is not null and pg_input_is_valid(substr(ref_, 5), 'uuid') then who := substr(ref_, 5)::uuid; end if;
  with j as (select o.*, _wo3_place(l.name) as place, count(*) over () as all_ from work_orders o left join records l on l.id = o.location
              where o.org_id = current_org() and o.status <> 'Completed' and case when who is null then o.assigned_to is null else o.assigned_to = who end
              order by array_position(array['Emergency', 'High', 'Medium', 'Low'], o.priority), o.due_at nulls last, o.id limit 40)
  select jsonb_agg(_gc_row(jsonb_build_object('id', id, 'title', id || ' · ' || title, 'detail', concat_ws(' · ', place, nullif(room, ''), category), 'value', case when due_at is not null then 'Due ' || _gc_day((due_at at time zone _tz())::date) end,
             'status', priority, 'tone', case when priority = 'Emergency' then 'bad' when priority = 'High' then 'warn' end, 'open', jsonb_build_object('screen', 'Give out work', 'ref', id))) order by array_position(array['Emergency', 'High', 'Medium', 'Low'], priority), due_at nulls last, id),
         jsonb_agg(_gc_f(id, id || ' · ' || title || coalesce(', ' || place, ''), 'yesno', false, 'no', jsonb_build_object('as', 'flag', 'arg', 'p_ids', 'item', id)) order by array_position(array['Emergency', 'High', 'Medium', 'Low'], priority), due_at nulls last, id), max(all_)
    into jobs, flags, n from j;
  if who is null then
    select jsonb_agg(_gc_row(jsonb_build_object('id', a.id || b.id, 'title', a.id || ' and ' || b.id, 'detail', a.title || ' · ' || b.title, 'value', _wo3_place((select name from records where id = a.location)), 'open', jsonb_build_object('screen', 'Give out work', 'ref', a.id))) order by a.created_at) into alike
      from (select * from work_orders where org_id = current_org() and status <> 'Completed' and kind = 'Corrective' order by created_at desc limit 300) a cross join lateral _wo_alike(a) b where a.id < b.id;
  end if;
  return jsonb_build_object('title', 'Give out work', 'intro', 'Open jobs with nobody on them, or everything one person has. Change several at once, or open one to add people or join it with another request.',
    'pick', jsonb_build_object('label', 'Whose', 'ref', coalesce(ref_, ''), 'options', jsonb_build_array(jsonb_build_object('value', '', 'label', 'Nobody has it yet')) || (select coalesce(jsonb_agg(jsonb_build_object('value', 'who:' || (x ->> 'value'), 'label', x ->> 'label')), '[]') from jsonb_array_elements(team) x)),
    'actions', case when may and jobs is not null then jsonb_build_array(_gc_a('many', 'Change several', 'update_many_work_orders', '{}', jsonb_build_array(
        _gc_f('p_assign_to', 'Give them to', 'choice', false, '', jsonb_build_object('blank', 'omit', 'options', '[{"value": "", "label": "Leave as they are"}]'::jsonb || team)), _gc_f('p_priority', 'How urgent', 'choice', false, '', jsonb_build_object('blank', 'omit', 'options', urg))) || flags, '{"style": "primary", "submit": "Change them", "done": "{said}"}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec(case when who is null then 'Nobody has these yet' else (select full_name from people where id = who) end, jobs, case when who is null then 'Every open job has somebody.' else 'They have no open job.' end,
        case when n > 40 then jsonb_build_object('note', format('The first 40 of %s, the most urgent first.', n)) else '{}'::jsonb end))
      || case when who is null then jsonb_build_array(_gc_sec('May be the same problem', alike, 'No two open requests look alike.')) else '[]'::jsonb end);
end $$;

select _register_provider('screen', 'facilities.give_out', 'facilities', 'facilities_give_out_screen(jsonb)', 'work_orders/Give out work');
insert into app_menu_screens (stack, screen, needs) values
  ('work_orders', 'Give out work', array['part:manager']::text[]);
select _register_app_screen('work_orders', 'Give out work', 'Maintenance', 'Give out work', 'person.2.badge.gearshape', '_app_menu_may(text,text)', 12);
revoke all on function _wo_crew(work_orders), _wo_alike(work_orders), _wo_on_it(work_orders, uuid), _wo_works(work_orders, uuid), facilities_give_out_screen(jsonb), set_work_order_crew(text, uuid, boolean), join_work_orders(text, text), update_many_work_orders(text[], uuid, text)
  from public, anon, authenticated;
grant execute on function set_work_order_crew(text, uuid, boolean), join_work_orders(text, text), update_many_work_orders(text[], uuid, text) to authenticated;
select _hand_functions_to_app();
