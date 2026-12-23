-- 0360: work orders for a whole district (docs/work-orders/2026-12-23-work-orders-district.md).
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - the campus form and the iPhone offered "Critical", which the database refuses, so an emergency request failed with an
--     error and no work order was made;
--   - the form promised updates by email, and nothing told the person who asked anything but that a technician had arrived;
--   - a finished job could not be reopened, and nobody could write back;
--   - a job's cost was its parts. No hours, no vendor work, and Finance's approved invoice never reached the work order;
--   - parts came from one place, WH-MAIN, on every screen. Nothing moved stock to a truck and nobody could count it, and
--     taking the last of an item with no reorder amount drafted an order for none of it, which failed;
--   - the list on the website read every work order in the district into the browser and showed the newest 500.
--
-- What is built:
--   1. An emergency under either word, and the managers hear at once.
--   2. Updates to the person who asked (assigned, scheduled, waiting, done), replies both ways, and reopening within the
--      district's number of days. A notice never carries typed words, so it can't carry a student's name.
--   3. Labor on a work order at a trade's or the district's rate, never anyone's pay. It is a cost record and not a
--      timesheet: nothing here reaches the time clock or payroll.
--   4. Vendor work under a purchase order or a contract. Finance's approved invoice arrives by event. No payment step here.
--   5. Stock places (a stockroom, a truck), moves between them, and counts that a second person approves.
--   6. A list that pages on the server, with saved filters.
-- The rule kept: Procurement owns the stock numbers. A move or a count is an event it handles.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'work orders: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, x.k, x.v::jsonb, 'District practice.', 'Facilities', x.l, x.d, x.t, 'department:facilities', x.lo, x.hi
  from organizations o, (values
    ('wo_reopen_days', '14', 'Days a finished work order can be reopened', 'The person who asked, or a manager, can reopen a finished work order for this many days. After that they send a new one. 0 turns reopening off.', 'number', 0, 90),
    ('wo_labor_rate', 'null', 'Labor rate for a work order ($ per hour)', 'Used to cost the hours on a work order when the person''s trade has no rate of its own. It is a rate for the work, not anyone''s pay. Until it is set, hours are counted and not costed.', 'number', 0, 500),
    ('wo_trade_rates', '{}', 'Labor rates by trade ($ per hour)', 'A rate for each trade, by the same names as the work order categories (for example HVAC). It is a rate for the work, not anyone''s pay.', 'object', null, null)) x(k, v, l, d, t, lo, hi)
on conflict do nothing;

-- A new district starts from the first district's settings. In the demo these two hold made-up rates, so they start empty.
create function _settings_no_demo_labor() returns trigger language plpgsql set search_path = public as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return new; end if;
  new.value := case new.key when 'wo_labor_rate' then 'null'::jsonb else '{}'::jsonb end;
  return new;
end $$;
create trigger settings_no_demo_labor before insert on settings for each row when (new.key in ('wo_labor_rate', 'wo_trade_rates')) execute function _settings_no_demo_labor();

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('facilities.request_update', 'facilities', 'An update on a work order you asked for', false, '{inapp,email}',
   'Work order {work_order}: {what}', 'Your request at {place} is {detail}. Open it to read more or to write back.', '#/campus/my-requests'),
  ('facilities.request_message', 'facilities', 'Maintenance wrote to you about a work order', false, '{inapp,email}',
   'A message about work order {work_order}', 'Maintenance wrote to you about your request at {place}. Open it to read it and answer.', '#/campus/my-requests'),
  ('facilities.request_reply', 'facilities', 'The person who asked for a work order wrote back', false, '{inapp,email}',
   'A reply on work order {work_order}', 'The person who asked for the work at {place} wrote back. Open the work order to read it.', '#/work_orders/work-orders'),
  ('facilities.request_reopened', 'facilities', 'A finished work order was reopened', false, '{inapp,email}',
   'Work order {work_order} was reopened', 'The work at {place} was reopened. Open the work order to see why.', '#/work_orders/work-orders'),
  ('facilities.emergency_opened', 'facilities', 'An emergency work order was opened', false, '{inapp,email}',
   'Emergency at {place}', 'Emergency work order {work_order} was just opened. Open it to assign it.', '#/work_orders/work-orders')
on conflict (topic) do nothing;

-- ================================================================== 1. An emergency is an emergency under either word
create function _wo_priority(p text) returns text language sql immutable set search_path = public as $$
  select case when lower(trim(p)) in ('critical', 'emergency') then 'Emergency' else p end $$;

do $$ begin
  perform pg_temp.swap('create_work_order(text,text,text,text,text,text,text,uuid,text,text,text,numeric)', $x$  return _open_work_order($x$,
  $x$  p_priority := coalesce(_wo_priority(p_priority), 'Medium');
  if p_priority not in ('Low', 'Medium', 'High', 'Emergency') then
    return refuse('facilities.work_order.create', 'Choose how urgent it is: Low, Medium, High or Emergency.', p_title);
  end if;
  return _open_work_order($x$);
  perform pg_temp.swap('update_work_order(text,text,uuid,text,text,numeric)', $x$  if w.status = 'Completed' then
$x$, $x$  p_priority := _wo_priority(p_priority);
  if w.status = 'Completed' then
$x$);
  perform pg_temp.swap('save_wo_draft(text,jsonb,text)', $x$  if p_suggestion ->> 'priority' in$x$, $x$  p_suggestion := p_suggestion || jsonb_strip_nulls(jsonb_build_object('priority', _wo_priority(p_suggestion ->> 'priority')));
  if p_suggestion ->> 'priority' in$x$);
end $$;

-- ================================================================== 2. The person who asked
alter table work_orders add column requester uuid references people(id) deferrable,
  add column scheduled_for timestamptz,
  add column waiting_on text check (waiting_on in ('A part', 'A vendor', 'Access to the room', 'Something else')),
  add column reopened int not null default 0;
comment on column work_orders.requester is 'The person on staff who hears about this work order: who opened it, or whoever the front office named by district email (0360).';
update work_orders set requester = created_by where kind = 'Corrective';

create index work_orders_open_due on work_orders (org_id, due_at) where status <> 'Completed';
create index work_orders_newest on work_orders (org_id, created_at desc);
create index work_orders_done on work_orders (org_id, completed_at desc) where status = 'Completed';
create index work_orders_assigned on work_orders (assigned_to) where assigned_to is not null;
create index work_orders_requester on work_orders (requester) where requester is not null;
create index work_orders_location on work_orders (location) where status <> 'Completed';
create index work_orders_asset on work_orders (asset) where asset is not null;
create index work_order_parts_work_order on work_order_parts (work_order);

drop policy work_orders_staff on work_orders;
create policy work_orders_staff on work_orders for select to authenticated
  using ((select current_level()) between 1 and 5
     and ((select app_staff('work_orders')) or created_by = (select current_person_id()) or assigned_to = (select current_person_id()) or requester = (select current_person_id())));

create table work_order_updates (
  id uuid primary key default gen_random_uuid(),
  work_order text not null references work_orders(id) deferrable,
  kind text not null check (kind in ('Step', 'Message', 'Reopened')),
  body text not null check (length(trim(body)) between 1 and 2000),
  by_person uuid references people(id) deferrable,
  from_requester boolean not null default false,
  created_at timestamptz not null default clock_timestamp()
);
select _org_table('work_order_updates');
create index work_order_updates_one on work_order_updates (work_order, created_at);
select _legal_hold_guard_on('work_order_updates');
revoke all on work_order_updates from anon, authenticated;   -- read through work_order_job() and my_requests()

create function _wo_place(w work_orders) returns text language sql stable security definer set search_path = public as $$
  select coalesce(_wo3_place((select name from records where id = w.location)), 'your building') $$;
create function _wo_time_words(p timestamptz) returns text language sql stable security definer set search_path = public as $$
  select to_char(p at time zone _tz(), 'FMDy, FMMon FMDD') || ' at ' || to_char(p at time zone _tz(), 'FMHH12:MI AM') $$;
create function _wo_managers() returns setof uuid language sql stable security definer set search_path = public as $$
  select distinct r.person_id from role_assignments r join people p on p.id = r.person_id
   where r.department_id = dept_for('facilities') and assignment_active(r) and p.active and _facilities_manager(r.person_id) $$;

-- Who asked: "Requested by" may hold a coworker's district email, so a request taken by phone reaches the right person
create function _wo_before() returns trigger language plpgsql security definer set search_path = public as $$
declare p people;
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return new; end if;
  if tg_op = 'INSERT' then
    if new.requester is null and new.requested_by like '%@%' then
      select * into p from people where lower(email) = lower(trim(new.requested_by)) and active and level between 1 and 5;
      if p.id is not null then new.requester := p.id; new.requested_by := p.full_name; end if;
    end if;
    if new.requester is null and new.kind = 'Corrective' then new.requester := new.created_by; end if;
  elsif new.status <> 'On hold' then new.waiting_on := null;
  end if;
  return new;
end $$;
create trigger work_orders_before before insert or update of status, waiting_on on work_orders for each row execute function _wo_before();

create function _wo_step(w work_orders, p_line text, p_what text, p_detail text) returns void language plpgsql security definer set search_path = public as $$
begin
  insert into work_order_updates (work_order, kind, body, by_person) values (w.id, 'Step', p_line, current_person_id());
  if w.requester is not null and w.requester is distinct from current_person_id() then
    perform notify(w.requester, 'facilities.request_update', jsonb_build_object('work_order', w.id, 'what', p_what, 'place', _wo_place(w), 'detail', p_detail), w.trace);
  end if;
end $$;
create function _wo_told() returns trigger language plpgsql security definer set search_path = public as $$
declare who text;
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return null; end if;
  if tg_op = 'INSERT' then
    if new.priority = 'Emergency' and new.kind = 'Corrective' then
      perform notify(m, 'facilities.emergency_opened', jsonb_build_object('work_order', new.id, 'place', _wo_place(new)), new.trace)
        from _wo_managers() m where m is distinct from current_person_id();
    end if;
    if new.kind = 'Corrective' and new.requester is distinct from current_person_id() and new.requester is not null then
      perform _wo_step(new, 'Sent to Maintenance', 'opened', 'with Maintenance');   -- someone else typed it in for them
    end if;
    return null;
  end if;
  if new.assigned_to is distinct from old.assigned_to and new.assigned_to is not null and new.status <> 'Completed' then
    select full_name into who from people where id = new.assigned_to;
    perform _wo_step(new, 'Assigned to ' || who, 'assigned', 'assigned to a technician');
  end if;
  if new.scheduled_for is distinct from old.scheduled_for and new.scheduled_for is not null then
    perform _wo_step(new, 'Scheduled for ' || _wo_time_words(new.scheduled_for), 'scheduled', 'scheduled for ' || _wo_time_words(new.scheduled_for));
  end if;
  if new.status = 'On hold' and (old.status <> 'On hold' or new.waiting_on is distinct from old.waiting_on) then
    perform _wo_step(new, coalesce('Waiting on ' || lower(new.waiting_on), 'On hold'), coalesce('waiting on ' || lower(new.waiting_on), 'on hold'),
      coalesce('waiting on ' || lower(new.waiting_on), 'on hold for now'));
  elsif old.status = 'On hold' and new.status in ('Open', 'Dispatched', 'In progress') then
    perform _wo_step(new, 'Moving again', 'moving again', 'moving again');
  end if;
  if new.status = 'Completed' and old.status <> 'Completed' then
    perform _wo_step(new, 'Done', 'done', 'done' || case when _wo_reopen_until(new) is null then '' else format('. If it is not fixed, you can reopen it until %s', to_char(_wo_reopen_until(new) at time zone _tz(), 'FMMonth FMDD')) end);
  end if;
  return null;
end $$;
-- The last moment a finished work order can be reopened; null when it can't be
create function _wo_reopen_until(w work_orders) returns timestamptz language sql stable security definer set search_path = public as $$
  select case when w.status = 'Completed' and w.kind = 'Corrective' and coalesce(setting_num('wo_reopen_days'), 14) > 0
              then w.completed_at + make_interval(days => coalesce(setting_num('wo_reopen_days'), 14)::int) end $$;
create trigger work_orders_told after insert or update on work_orders for each row execute function _wo_told();

-- When it will be done, and what it waits on. The person it is assigned to, or a manager.
create function plan_work_order(p_id text, p_scheduled_for timestamptz default null, p_waiting_on text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id();
begin
  select * into w from work_orders where id = p_id for update;
  if w.id is null then return jsonb_build_object('allowed', false, 'reason', 'No work order ' || coalesce(p_id, '') || '.'); end if;
  if me is null or not (coalesce(w.assigned_to = me, false) or _facilities_manager(me)) then
    return refuse('facilities.work_order.plan', 'Only the person it is assigned to or a Maintenance manager can plan this work order.', p_id); end if;
  if w.status = 'Completed' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is completed.'); end if;
  if p_waiting_on is not null and p_waiting_on not in ('A part', 'A vendor', 'Access to the room', 'Something else', 'Nothing') then
    return jsonb_build_object('allowed', false, 'reason', 'Choose what it is waiting on.'); end if;
  if p_scheduled_for is not null and p_scheduled_for < now() - interval '1 hour' then
    return jsonb_build_object('allowed', false, 'reason', 'Choose a time that has not passed.'); end if;
  if p_scheduled_for is null and p_waiting_on is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a time, or what it is waiting on.'); end if;
  update work_orders set scheduled_for = coalesce(p_scheduled_for, scheduled_for),
      status = case when p_waiting_on = 'Nothing' and status = 'On hold' then 'In progress' when p_waiting_on is not null and p_waiting_on <> 'Nothing' then 'On hold' else status end,
      waiting_on = case when p_waiting_on is null then waiting_on else nullif(p_waiting_on, 'Nothing') end where id = p_id;
  perform write_audit('facilities.work_order.plan', 'Allowed', concat_ws('; ', p_id, p_scheduled_for::text, p_waiting_on));
  return jsonb_build_object('allowed', true);
end $$;

create function reply_work_order(p_id text, p_body text) returns jsonb language plpgsql security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id(); asker boolean; staff boolean; t text := trim(coalesce(p_body, ''));
begin
  select * into w from work_orders where id = p_id;
  asker := me is not null and coalesce(me in (w.requester, w.created_by), false);
  staff := me is not null and (person_rank(me, dept_for('facilities')) >= 1 or chief_over(me, dept_for('facilities')));
  if w.id is null or not (asker or staff) then return refuse('facilities.work_order.reply', 'Only the person who asked and Maintenance staff can write on this work order.', p_id); end if;
  if length(t) not between 1 and 2000 then return jsonb_build_object('allowed', false, 'reason', 'Write a message of up to 2,000 letters.'); end if;
  asker := coalesce(me = w.requester, false) or (asker and not staff);
  if not asker and w.requester is null then return jsonb_build_object('allowed', false, 'reason', 'No one on staff asked for this work order, so there is no one to write to. Add a note instead.'); end if;
  insert into work_order_updates (work_order, kind, body, by_person, from_requester) values (w.id, 'Message', t, me, asker);
  if asker then
    perform notify(x, 'facilities.request_reply', jsonb_build_object('work_order', w.id, 'place', _wo_place(w)), w.trace)
      from (select w.assigned_to as x where w.assigned_to is not null union select m from _wo_managers() m where w.assigned_to is null) q where x is distinct from me;
  else
    perform notify(w.requester, 'facilities.request_message', jsonb_build_object('work_order', w.id, 'place', _wo_place(w)), w.trace);
  end if;
  perform write_audit('facilities.work_order.reply', 'Allowed', p_id);
  return jsonb_build_object('allowed', true);
end $$;

create function reopen_work_order(p_id text, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id(); t text := trim(coalesce(p_reason, '')); lim timestamptz;
begin
  select * into w from work_orders where id = p_id for update;
  if w.id is null or me is null or not (coalesce(me in (w.requester, w.created_by), false) or _facilities_manager(me)) then
    return refuse('facilities.work_order.reopen', 'Only the person who asked or a Maintenance manager can reopen this work order.', p_id); end if;
  if w.status <> 'Completed' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is still open.'); end if;
  lim := _wo_reopen_until(w);
  if lim is null or lim < now() then
    return refuse('facilities.work_order.reopen', case when w.kind <> 'Corrective' then 'Only a repair request can be reopened. Open a new work order.' else 'The time to reopen it has passed. Send a new request, and say it is the same problem.' end, p_id); end if;
  if length(t) not between 3 and 1000 then return jsonb_build_object('allowed', false, 'reason', 'Say what is still wrong.'); end if;
  if nullif(trim(w.note), '') is not null then
    insert into work_order_updates (work_order, kind, body, by_person) values (w.id, 'Step', left('It was closed with this note: ' || w.note, 2000), w.assigned_to); end if;
  -- the note is cleared so closing it again needs a new one that says what was done
  update work_orders set status = case when assigned_to is null then 'Open' else 'Dispatched' end, completed_at = null, note = null, scheduled_for = null, reopened = reopened + 1,
      due_at = now() + make_interval(hours => wo_response_hours(priority)) where id = p_id;
  insert into work_order_updates (work_order, kind, body, by_person, from_requester) values (w.id, 'Reopened', t, me, me = w.requester);
  perform _publish('facilities.work_order.reopened', jsonb_build_object('work_order', p_id, 'kind', w.kind), w.trace);
  perform notify(x, 'facilities.request_reopened', jsonb_build_object('work_order', w.id, 'place', _wo_place(w)), w.trace)
    from (select w.assigned_to as x union select m from _wo_managers() m) q where x is not null and x is distinct from me;
  perform write_audit('facilities.work_order.reopen', 'Allowed', p_id);
  return jsonb_build_object('allowed', true);
end $$;

-- ================================================================== 3. Labor: what the job cost, not what anyone is paid
create table maintenance_trades (
  person uuid primary key references people(id) on delete cascade deferrable,
  trade text not null, set_by uuid references people(id) deferrable, set_at timestamptz not null default now()
);
select _org_table('maintenance_trades');
create table work_order_labor (
  id uuid primary key default gen_random_uuid(),
  work_order text not null references work_orders(id) deferrable,
  person uuid not null references people(id) deferrable,
  worked_on date not null,
  minutes int not null check (minutes between 1 and 1440),
  rate numeric(10,2) check (rate >= 0),               -- as it was that day; null until the district sets one
  rate_from text not null,                            -- the trade it came from, or 'District rate'
  note text,
  client_ref text,
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now(),
  removed_by uuid references people(id) deferrable, removed_at timestamptz
);
comment on table work_order_labor is 'Hours that cost a job (0360). Not a timesheet: the time clock (0320) pays people, and nothing here is sent to it.';
select _org_table('work_order_labor');
create index work_order_labor_one on work_order_labor (work_order);
create index work_order_labor_person on work_order_labor (person, worked_on);
create unique index work_order_labor_once on work_order_labor (entered_by, client_ref) where client_ref is not null;
create policy work_order_labor_staff on work_order_labor for select to authenticated using ((select current_level()) between 1 and 5 and (select app_staff('work_orders')));
create policy superintendent_reads on work_order_labor for select to authenticated using ((select reads_all()));
grant select on work_order_labor to authenticated;
select _legal_hold_guard_on('work_order_labor');
revoke all on maintenance_trades from anon, authenticated;

create function _wo_labor_rate(p_person uuid, out rate numeric, out rate_from text) language plpgsql stable security definer set search_path = public as $$
declare t text;
begin
  select trade into t from maintenance_trades where person = p_person;
  rate := (_setting('wo_trade_rates') ->> t)::numeric; rate_from := t;
  if rate is null then rate := setting_num('wo_labor_rate'); rate_from := 'District rate'; end if;
end $$;
create function set_person_trade(p_person uuid, p_trade text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not _facilities_manager(me) then return refuse('facilities.trade.set', 'Only a Maintenance manager sets a person''s trade.'); end if;
  if not exists (select 1 from jsonb_array_elements(_maintenance_team()) x where (x ->> 'id')::uuid = p_person) then return jsonb_build_object('allowed', false, 'reason', 'Choose someone on the Maintenance team.'); end if;
  if nullif(trim(p_trade), '') is null then delete from maintenance_trades where person = p_person;
  else
    if not exists (select 1 from jsonb_array_elements_text(_setting('wo_categories')) c where c = p_trade) then return jsonb_build_object('allowed', false, 'reason', 'Choose a trade from the list.'); end if;
    insert into maintenance_trades (person, trade, set_by) values (p_person, p_trade, me) on conflict (person) do update set trade = excluded.trade, set_by = me, set_at = now();
  end if;
  perform write_audit('facilities.trade.set', 'Allowed', concat_ws(' ', p_person::text, p_trade));
  return jsonb_build_object('allowed', true);
end $$;

create function log_work_order_labor(p_id text, p_minutes int, p_worked_on date default null, p_person uuid default null, p_note text default null, p_client_ref text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id(); who uuid := coalesce(p_person, current_person_id()); r record; mgr boolean; today date := (now() at time zone _tz())::date; d date; new_id uuid; tot int;
begin
  select * into w from work_orders where id = p_id;
  mgr := _facilities_manager(me); d := coalesce(p_worked_on, today);
  if w.id is null or me is null or not (mgr or coalesce(w.assigned_to = me, false) or person_rank(me, dept_for('facilities')) >= 1) then
    return refuse('facilities.labor.log', 'Only Maintenance staff record hours on a work order.', p_id); end if;
  if who <> me and not mgr then return refuse('facilities.labor.log', 'You can record your own hours. A Maintenance manager records someone else''s.', p_id); end if;
  if who <> me and not exists (select 1 from jsonb_array_elements(_maintenance_team()) x where (x ->> 'id')::uuid = who) then return jsonb_build_object('allowed', false, 'reason', 'Choose someone on the Maintenance team.'); end if;
  if p_client_ref is not null then
    select id into new_id from work_order_labor where entered_by = me and client_ref = p_client_ref;
    if new_id is not null then return jsonb_build_object('allowed', true, 'id', new_id, 'repeat', true); end if;
  end if;
  if w.status = 'Completed' and w.completed_at < now() - interval '30 days' then return jsonb_build_object('allowed', false, 'reason', p_id || ' was finished over 30 days ago, so its cost is settled.'); end if;
  if coalesce(p_minutes, 0) not between 1 and 1440 then return jsonb_build_object('allowed', false, 'reason', 'Enter how long it took, up to 24 hours for one day.'); end if;
  if d > today or d < (w.created_at at time zone _tz())::date then return jsonb_build_object('allowed', false, 'reason', 'Choose a day from when the work order was opened to today.'); end if;
  perform pg_advisory_xact_lock(hashtext('wo-labor:' || who::text));
  select coalesce(sum(minutes), 0) into tot from work_order_labor where person = who and worked_on = d and removed_at is null;
  if tot + p_minutes > 1440 then return jsonb_build_object('allowed', false, 'reason', format('That makes more than 24 hours on work orders for %s.', to_char(d, 'FMMonth FMDD'))); end if;
  select * into r from _wo_labor_rate(who);
  insert into work_order_labor (work_order, person, worked_on, minutes, rate, rate_from, note, client_ref, entered_by)
    values (p_id, who, d, p_minutes, r.rate, r.rate_from, nullif(left(trim(p_note), 300), ''), p_client_ref, me) returning id into new_id;
  perform write_audit('facilities.labor.log', 'Allowed', format('%s: %s minutes', p_id, p_minutes));
  return jsonb_build_object('allowed', true, 'id', new_id);
end $$;
create function remove_work_order_labor(p_labor uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare l work_order_labor; me uuid := current_person_id();
begin
  select * into l from work_order_labor where id = p_labor for update;
  if l.id is null or me is null or not (me in (l.entered_by, l.person) or _facilities_manager(me)) then return refuse('facilities.labor.remove', 'Only the person whose hours they are, or a Maintenance manager, can take them off.', p_labor::text); end if;
  if l.removed_at is not null then return jsonb_build_object('allowed', false, 'reason', 'Those hours are already off this work order.'); end if;
  update work_order_labor set removed_by = me, removed_at = now() where id = p_labor;
  perform write_audit('facilities.labor.remove', 'Allowed', format('%s: %s minutes', l.work_order, l.minutes));
  return jsonb_build_object('allowed', true);
end $$;

-- ================================================================== 4. Vendor work
create table work_order_vendor_jobs (
  id uuid primary key default gen_random_uuid(),
  work_order text not null references work_orders(id) deferrable,
  vendor uuid not null references records(id) deferrable,
  po text references purchase_orders(id) deferrable,
  contract uuid references records(id) deferrable,
  what text not null check (length(trim(what)) between 3 and 1000),
  status text not null default 'Sent' check (status in ('Sent', 'Done', 'Cancelled')),
  sent_by uuid references people(id) deferrable, sent_at timestamptz not null default now(),
  closed_by uuid references people(id) deferrable, closed_at timestamptz, note text,
  check (po is not null or contract is not null)
);
select _org_table('work_order_vendor_jobs');
create index work_order_vendor_jobs_one on work_order_vendor_jobs (work_order);
create index work_order_vendor_jobs_po on work_order_vendor_jobs (po) where po is not null;
create table work_order_vendor_invoices (
  id uuid primary key default gen_random_uuid(),
  invoice text not null references invoices(id) deferrable,
  invoice_no text, vendor uuid not null references records(id) deferrable, po text references purchase_orders(id) deferrable,
  amount numeric(14,2) not null, approved_at timestamptz not null default now(),
  job uuid references work_order_vendor_jobs(id) deferrable,
  matched_by uuid references people(id) deferrable, trace bigint references events(id) deferrable
);
select _org_table('work_order_vendor_invoices');
create unique index work_order_vendor_invoices_once on work_order_vendor_invoices (invoice);
create index work_order_vendor_invoices_job on work_order_vendor_invoices (job);
create policy work_order_vendor_invoices_staff on work_order_vendor_invoices for select to authenticated using ((select current_level()) between 1 and 5 and (select app_staff('work_orders')));
create policy work_order_vendor_jobs_staff on work_order_vendor_jobs for select to authenticated using ((select current_level()) between 1 and 5 and (select app_staff('work_orders')));
create policy superintendent_reads on work_order_vendor_invoices for select to authenticated using ((select reads_all()));
create policy superintendent_reads on work_order_vendor_jobs for select to authenticated using ((select reads_all()));
grant select on work_order_vendor_jobs, work_order_vendor_invoices to authenticated;
select _legal_hold_guard_on(t) from unnest(array['work_order_vendor_jobs', 'work_order_vendor_invoices']::regclass[]) t;

-- What work can go under: Maintenance's own open orders, and contracts in force today. Purchasing keeps both.
create function _wo_vendor_choices() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'orders', (select coalesce(jsonb_agg(jsonb_build_object('po', p.id, 'vendor', _wo3_place(v.name), 'amount', p.amount, 'status', p.status, 'title', coalesce(q.title, '')) order by p.issued_at desc), '[]')
                 from purchase_orders p join records v on v.id = p.vendor left join requisitions q on q.id = p.requisition
                where p.status in ('Issued', 'Received') and p.department = any (app_departments('work_orders'))),
    'contracts', (select coalesce(jsonb_agg(jsonb_build_object('key', k.key, 'vendor', _wo3_place(v.name), 'what', t.what, 'ends', t.ends) order by v.name), '[]')
                    from contract_terms t join records k on k.id = t.contract join records v on v.id = t.vendor where current_date between t.starts and t.ends)) $$;
-- Said on every vendor's job sheet and work order for the building. 0361 answers it from the asbestos register.
create function _wo_building_notes(p_location uuid) returns jsonb language sql stable security definer set search_path = public as $$ select '[]'::jsonb $$;

create function send_work_to_vendor(p_id text, p_po text, p_contract_key text, p_what text) returns jsonb language plpgsql security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id(); p purchase_orders; t contract_terms; ven uuid; k uuid; new_id uuid;
begin
  select * into w from work_orders where id = p_id for update;
  if w.id is null or not _facilities_manager(me) then return refuse('facilities.vendor.send', 'Only a Maintenance manager sends work to a vendor.', p_id); end if;
  if w.status = 'Completed' then return jsonb_build_object('allowed', false, 'reason', p_id || ' is completed.'); end if;
  if length(trim(coalesce(p_what, ''))) not between 3 and 1000 then return jsonb_build_object('allowed', false, 'reason', 'Say what the vendor should do.'); end if;
  if nullif(p_po, '') is not null then
    select * into p from purchase_orders where id = p_po and status in ('Issued', 'Received') and department = any (app_departments('work_orders'));
    if p.id is null then return refuse('facilities.vendor.send', 'Choose one of Maintenance''s open purchase orders.', p_po); end if;
    ven := p.vendor; k := p.contract;
  elsif nullif(p_contract_key, '') is not null then
    select ct.* into t from contract_terms ct join records r on r.id = ct.contract where r.key = p_contract_key and current_date between ct.starts and ct.ends;
    if t.contract is null then return refuse('facilities.vendor.send', 'Choose a contract that is in force today.', p_contract_key); end if;
    ven := t.vendor; k := t.contract;
  else return refuse('facilities.vendor.send', 'Vendor work goes under a purchase order or a contract. Ask Purchasing for one first.', p_id); end if;
  insert into work_order_vendor_jobs (work_order, vendor, po, contract, what, sent_by) values (p_id, ven, nullif(p_po, ''), k, trim(p_what), me) returning id into new_id;
  update work_orders set status = 'On hold', waiting_on = 'A vendor' where id = p_id;
  perform write_audit('facilities.vendor.send', 'Allowed', concat_ws('; ', p_id, p_po, p_contract_key));
  return jsonb_build_object('allowed', true, 'id', new_id);
end $$;
create function close_vendor_job(p_job uuid, p_status text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare j work_order_vendor_jobs; w work_orders; me uuid := current_person_id();
begin
  select * into j from work_order_vendor_jobs where id = p_job for update;
  select * into w from work_orders where id = j.work_order for update;
  if j.id is null or me is null or not (_facilities_manager(me) or coalesce(w.assigned_to = me, false)) then return refuse('facilities.vendor.close', 'Only the person it is assigned to or a Maintenance manager can say the vendor is done.', p_job::text); end if;
  if j.status <> 'Sent' or coalesce(p_status, '') not in ('Done', 'Cancelled') then return jsonb_build_object('allowed', false, 'reason', 'This vendor job is already ' || lower(coalesce(j.status, 'closed')) || '.'); end if;
  if p_status = 'Cancelled' and exists (select 1 from work_order_vendor_invoices where job = p_job) then return jsonb_build_object('allowed', false, 'reason', 'Finance has approved an invoice for this work, so it can''t be cancelled.'); end if;
  update work_order_vendor_jobs set status = p_status, closed_by = me, closed_at = now(), note = nullif(left(trim(p_note), 500), '') where id = p_job;
  if w.status = 'On hold' and w.waiting_on = 'A vendor' and not exists (select 1 from work_order_vendor_jobs where work_order = w.id and status = 'Sent') then
    update work_orders set status = case when assigned_to is null then 'Open' else 'In progress' end where id = w.id;
  end if;
  perform write_audit('facilities.vendor.close', 'Allowed', format('%s %s', w.id, p_status));
  return jsonb_build_object('allowed', true);
end $$;

-- Finance says what it approved, and for which order and vendor, so nobody has to read its invoices
do $$ begin
  perform pg_temp.swap('approve_invoice(text)', $x$jsonb_build_object('invoice', i.id, 'amount', coalesce(i.pay_amount, i.amount))$x$,
    $x$jsonb_build_object('invoice', i.id, 'amount', coalesce(i.pay_amount, i.amount), 'po', i.po, 'vendor', i.vendor, 'invoice_no', i.invoice_no)$x$);
end $$;
create function facilities_on_invoice_approved(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb; js uuid[]; v uuid;
begin
  select payload into e from events where id = p_event;
  v := (e ->> 'vendor')::uuid;
  if v is null or (e ->> 'amount') is null then return; end if;
  if e ->> 'po' is not null then select array_agg(id) into js from work_order_vendor_jobs j where j.po = e ->> 'po' and j.status <> 'Cancelled';
  else select array_agg(id) into js from work_order_vendor_jobs j where j.vendor = v and j.po is null and j.status <> 'Cancelled'; end if;
  if js is null then return; end if;
  -- One job on that order is certain. Anything else waits for a manager to say which job it was.
  insert into work_order_vendor_invoices (invoice, invoice_no, vendor, po, amount, job, trace)
    values (e ->> 'invoice', e ->> 'invoice_no', v, e ->> 'po', (e ->> 'amount')::numeric, case when e ->> 'po' is not null and cardinality(js) = 1 then js[1] end, p_event)
    on conflict (invoice) do nothing;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('facilities', 'finance.invoice.approved', 'Put a vendor''s approved invoice on the work order it was for', 'facilities_on_invoice_approved');
create function match_vendor_invoice(p_invoice uuid, p_job uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare i work_order_vendor_invoices; j work_order_vendor_jobs; me uuid := current_person_id();
begin
  if not _facilities_manager(me) then return refuse('facilities.vendor.match', 'Only a Maintenance manager says which work order an invoice was for.'); end if;
  select * into i from work_order_vendor_invoices where id = p_invoice for update;
  select * into j from work_order_vendor_jobs where id = p_job and status <> 'Cancelled';
  if i.id is null or j.id is null or i.vendor <> j.vendor or (i.po is not null and i.po is distinct from j.po) then
    return refuse('facilities.vendor.match', 'That invoice is for another vendor or another purchase order.', p_invoice::text); end if;
  update work_order_vendor_invoices set job = p_job, matched_by = me where id = p_invoice;
  perform write_audit('facilities.vendor.match', 'Allowed', format('%s on %s', i.invoice, j.work_order));
  return jsonb_build_object('allowed', true);
end $$;

-- A job's cost is its labor, its parts and its vendors
create or replace view work_order_costs with (security_invoker = true) as
  select w.id as work_order, w.asset, coalesce(p.cost, 0::numeric) as parts_cost, coalesce(p.n, 0::bigint) as part_lines,
         coalesce(l.cost, 0::numeric) as labor_cost, coalesce(l.minutes, 0::bigint) as labor_minutes, coalesce(l.unpriced, 0::bigint) as unpriced_minutes,
         coalesce(v.cost, 0::numeric) as vendor_cost, coalesce(p.cost, 0) + coalesce(l.cost, 0) + coalesce(v.cost, 0) as total_cost
    from work_orders w
    left join lateral (select sum(x.qty * x.unit_cost) cost, count(*) n from work_order_parts x where x.work_order = w.id) p on true
    left join lateral (select round(sum(x.minutes / 60.0 * x.rate), 2) cost, sum(x.minutes) minutes, sum(x.minutes) filter (where x.rate is null) unpriced from work_order_labor x where x.work_order = w.id and x.removed_at is null) l on true
    left join lateral (select sum(i.amount) cost from work_order_vendor_jobs j join work_order_vendor_invoices i on i.job = j.id where j.work_order = w.id) v on true;

-- ================================================================== 5. Stock in more than one place
alter table records drop constraint records_kind_check;
alter table records add constraint records_kind_check check (kind in ('vendor', 'item', 'contract', 'account_code', 'asset', 'location', 'device', 'bank_account', 'stock_place'));
-- A place that only holds stock is a record of its own kind, so a truck never shows up in a list of campuses
create table stock_places (
  place uuid primary key references records(id) deferrable,
  kind text not null check (kind in ('Warehouse', 'Stockroom', 'Truck')),
  campus uuid references records(id) deferrable,
  holder uuid references people(id) deferrable,
  active boolean not null default true,
  saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
create table part_moves (
  id uuid primary key default gen_random_uuid(),
  item uuid not null references records(id) deferrable,
  from_place uuid not null references records(id) deferrable, to_place uuid not null references records(id) deferrable,
  qty numeric(12,2) not null check (qty > 0), unit_cost numeric(12,2) not null default 0,
  note text, moved_by uuid references people(id) deferrable, moved_at timestamptz not null default now(),
  trace bigint references events(id) deferrable, check (from_place <> to_place)
);
create table stock_counts (
  id uuid primary key default gen_random_uuid(),
  place uuid not null references records(id) deferrable,
  status text not null default 'Waiting' check (status in ('Waiting', 'Approved', 'Sent back')),
  note text, counted_by uuid not null references people(id) deferrable, counted_at timestamptz not null default now(),
  decided_by uuid references people(id) deferrable, decided_at timestamptz, decision_note text,
  trace bigint references events(id) deferrable, check (decided_by is distinct from counted_by)
);
create table stock_count_lines (
  id uuid primary key default gen_random_uuid(),
  count_id uuid not null references stock_counts(id) on delete cascade deferrable,
  item uuid not null references records(id) deferrable,
  expected numeric(12,2) not null, counted numeric(12,2) not null check (counted >= 0), unit_cost numeric(12,2) not null default 0,
  unique (count_id, item)
);
select _org_table(t) from unnest(array['stock_places', 'part_moves', 'stock_counts', 'stock_count_lines']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['part_moves', 'stock_counts', 'stock_count_lines']::regclass[]) t;
create index part_moves_newest on part_moves (org_id, moved_at desc);
create index stock_counts_newest on stock_counts (org_id, counted_at desc);
revoke all on stock_places, part_moves, stock_counts, stock_count_lines from anon, authenticated;   -- read through stock_app()

create function _stock_place(p_key text) returns uuid language sql stable security definer set search_path = public as $$
  select id from records where key = p_key and kind in ('location', 'stock_place') order by kind = 'location' desc limit 1 $$;
-- Maintenance's own parts. Technology keeps its own stock.
create function _wo_item(p_item uuid) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select coalesce(data ->> 'department', dept_for('facilities')) = any (app_departments('work_orders')) from records where id = p_item and kind = 'item'), false) $$;

do $$ begin
  perform pg_temp.swap('issue_part(text,text,text,numeric)', $x$loc uuid := record_id('location', p_location_key);$x$, $x$loc uuid := _stock_place(p_location_key);$x$);
  perform pg_temp.swap('issue_part(text,text,text,numeric)', $x$  select * into inv from inventory where item = it and location = loc;$x$,
  $x$  if coalesce(p_qty, 0) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter how many.'); end if;
  if loc is null then return jsonb_build_object('allowed', false, 'reason', 'Choose where the part comes from.'); end if;
  select * into inv from inventory where item = it and location = loc for update;$x$);
  perform pg_temp.swap('set_inventory(text,text,numeric,numeric,numeric,numeric)', $x$record_id('location', p_location_key)$x$, $x$coalesce(_stock_place(p_location_key), record_id('location', p_location_key))$x$);
  perform pg_temp.swap('procurement_on_part_issued(bigint)', $x$  if i.on_hand <= i.reorder_point then$x$, $x$  if i.on_hand <= i.reorder_point and (i.reorder_point > 0 or i.reorder_qty > 0) then$x$);
  perform pg_temp.swap('procurement_on_stock_low(bigint)', $x$  if dept is null then return; end if;$x$, $x$  if dept is null or coalesce((e.payload ->> 'reorder_qty')::numeric, 0) <= 0 then return; end if;   -- nothing to order$x$);
end $$;

create function save_stock_place(p_key text, p_name text, p_kind text, p_campus_key text default null, p_holder uuid default null, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); pl uuid; r jsonb; k text := upper(trim(coalesce(p_key, '')));
begin
  if not _facilities_manager(me) then return refuse('facilities.stock_place.save', 'Only a Maintenance manager sets up a place for parts.', p_key); end if;
  if k !~ '^[A-Z0-9][A-Z0-9-]{1,29}$' then return jsonb_build_object('allowed', false, 'reason', 'Give it a short code, like TRUCK-12: letters, numbers and dashes.'); end if;
  if length(trim(coalesce(p_name, ''))) not between 2 and 80 then return jsonb_build_object('allowed', false, 'reason', 'Give the place a name.'); end if;
  if p_kind is null or p_kind not in ('Warehouse', 'Stockroom', 'Truck') then return jsonb_build_object('allowed', false, 'reason', 'Choose a warehouse, a stockroom or a truck.'); end if;
  if p_holder is not null and not exists (select 1 from jsonb_array_elements(_maintenance_team()) x where (x ->> 'id')::uuid = p_holder) then return jsonb_build_object('allowed', false, 'reason', 'Choose someone on the Maintenance team to answer for it.'); end if;
  pl := _stock_place(k);
  if pl is not null and (select kind from records where id = pl) = 'location' and not exists (select 1 from inventory i where i.location = pl and _wo_item(i.item)) then
    return jsonb_build_object('allowed', false, 'reason', 'That code belongs to a campus or building. Give the stockroom a code of its own.'); end if;
  if not coalesce(p_active, true) and exists (select 1 from inventory where location = pl and on_hand > 0) then return jsonb_build_object('allowed', false, 'reason', 'Move or count out what it holds first.'); end if;
  if pl is null or (select kind from records where id = pl) = 'stock_place' then
    r := save_record('stock_place', k, trim(p_name), '{}', 'facilities');
    if not (r ->> 'allowed')::boolean then return r; end if;
    pl := (r ->> 'id')::uuid;
  end if;
  insert into stock_places (place, kind, campus, holder, active, saved_by) values (pl, p_kind, case when nullif(p_campus_key, '') is not null then record_id('location', p_campus_key) end, p_holder, coalesce(p_active, true), me)
    on conflict (place) do update set kind = excluded.kind, campus = excluded.campus, holder = excluded.holder, active = excluded.active, saved_by = me, saved_at = now();
  perform write_audit('facilities.stock_place.save', 'Allowed', k);
  return jsonb_build_object('allowed', true, 'key', k);
end $$;

create function move_parts(p_from_key text, p_to_key text, p_lines jsonb, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a uuid := _stock_place(p_from_key); b uuid := _stock_place(p_to_key); x jsonb; it records; inv inventory; q numeric; ev bigint; n int := 0;
begin
  if me is null or not (person_rank(me, dept_for('facilities')) >= 1 or chief_over(me, dept_for('facilities'))) then return refuse('facilities.part.move', 'Only Maintenance staff move parts.', p_from_key); end if;
  if a is null or b is null or a = b then return jsonb_build_object('allowed', false, 'reason', 'Choose two different places.'); end if;
  if exists (select 1 from stock_places where place in (a, b) and not active) then return jsonb_build_object('allowed', false, 'reason', 'One of those places is closed.'); end if;
  if (select kind from records where id = b) = 'location' and not exists (select 1 from inventory i where i.location = b and _wo_item(i.item)) then return jsonb_build_object('allowed', false, 'reason', 'Parts go to a stockroom, a truck or the warehouse. Set the place up first.'); end if;
  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) not between 1 and 100 then return jsonb_build_object('allowed', false, 'reason', 'Choose what to move.'); end if;
  if (select count(*) <> count(distinct e ->> 'item') from jsonb_array_elements(p_lines) e) then return jsonb_build_object('allowed', false, 'reason', 'The same part is there twice. Put one number on each.'); end if;
  -- Everything is checked before anything moves
  for x in select * from jsonb_array_elements(p_lines) loop
    select * into it from records where kind = 'item' and key = x ->> 'item';
    if it.id is null or not _wo_item(it.id) then return refuse('facilities.part.move', 'One of those parts is not Maintenance''s to move.', x ->> 'item'); end if;
    if coalesce(x ->> 'qty', '') !~ '^[0-9]{1,9}(\.[0-9]{1,2})?$' or (x ->> 'qty')::numeric = 0 then return jsonb_build_object('allowed', false, 'reason', format('Enter how many of %s to move.', it.name)); end if;
    select * into inv from inventory where item = it.id and location = a for update;
    if inv.item is null or inv.on_hand < (x ->> 'qty')::numeric then return jsonb_build_object('allowed', false, 'reason', format('%s: only %s on hand there.', it.name, trim_scale(coalesce(inv.on_hand, 0)))); end if;
  end loop;
  for x in select * from jsonb_array_elements(p_lines) loop
    select * into it from records where kind = 'item' and key = x ->> 'item'; q := (x ->> 'qty')::numeric;
    select * into inv from inventory where item = it.id and location = a;
    ev := _publish('facilities.part.moved', jsonb_build_object('item', it.id, 'from', a, 'to', b, 'qty', q, 'unit_cost', inv.unit_cost), null);
    if exists (select 1 from event_inbox where event_id = ev and stack = 'procurement' and status = 'Failed') then raise exception 'The stock did not move. Try again.'; end if;
    insert into part_moves (item, from_place, to_place, qty, unit_cost, note, moved_by, trace) values (it.id, a, b, q, inv.unit_cost, nullif(left(trim(p_note), 300), ''), me, ev);
    n := n + 1;
  end loop;
  perform write_audit('facilities.part.move', 'Allowed', format('%s to %s, %s part(s)', p_from_key, p_to_key, n));
  return jsonb_build_object('allowed', true, 'moved', n);
end $$;

-- Nobody's count changes the stock on their own word: when it differs, a second person looks
create function record_stock_count(p_place_key text, p_lines jsonb, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); pl uuid := _stock_place(p_place_key); x jsonb; inv inventory; it uuid; cid uuid; off_ int := 0; n int := 0;
begin
  if me is null or not (person_rank(me, dept_for('facilities')) >= 1 or chief_over(me, dept_for('facilities'))) then return refuse('facilities.stock.count', 'Only Maintenance staff count parts.', p_place_key); end if;
  if pl is null then return jsonb_build_object('allowed', false, 'reason', 'Choose the place you counted.'); end if;
  if exists (select 1 from stock_counts where place = pl and status = 'Waiting') then return jsonb_build_object('allowed', false, 'reason', 'A count of this place is waiting for a second person. That one is decided first.'); end if;
  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) not between 1 and 2000 then return jsonb_build_object('allowed', false, 'reason', 'Count at least one part.'); end if;
  if (select count(*) <> count(distinct e ->> 'item') from jsonb_array_elements(p_lines) e) then return jsonb_build_object('allowed', false, 'reason', 'The same part is there twice. Put one count on each.'); end if;
  for x in select * from jsonb_array_elements(p_lines) loop
    select r.id into it from records r join inventory i on i.item = r.id and i.location = pl where r.kind = 'item' and r.key = x ->> 'item';
    if it is null or not _wo_item(it) then return refuse('facilities.stock.count', 'One of those parts is not kept there.', x ->> 'item'); end if;
    if coalesce(x ->> 'counted', '') !~ '^[0-9]{1,9}(\.[0-9]{1,2})?$' then return jsonb_build_object('allowed', false, 'reason', 'Each count is a number, zero or more.'); end if;
  end loop;
  insert into stock_counts (place, note, counted_by) values (pl, nullif(left(trim(p_note), 500), ''), me) returning id into cid;
  for x in select * from jsonb_array_elements(p_lines) loop
    select id into it from records where kind = 'item' and key = x ->> 'item';
    select * into inv from inventory where item = it and location = pl;
    insert into stock_count_lines (count_id, item, expected, counted, unit_cost) values (cid, it, inv.on_hand, (x ->> 'counted')::numeric, inv.unit_cost);
    n := n + 1; if inv.on_hand <> (x ->> 'counted')::numeric then off_ := off_ + 1; end if;
  end loop;
  if off_ = 0 then update stock_counts set status = 'Approved', decided_at = now(), decision_note = 'It matched, so nothing changed.' where id = cid; end if;
  perform write_audit('facilities.stock.count', 'Allowed', format('%s: %s counted, %s different', p_place_key, n, off_));
  return jsonb_build_object('allowed', true, 'id', cid, 'different', off_, 'waiting', off_ > 0);
end $$;
create function _may_decide_count(p_counter uuid) returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and current_person_id() is distinct from p_counter
     and (_facilities_manager(current_person_id()) or check_authority(current_person_id(), 'procurement.inventory.adjust', dept_for('purchasing'), null, '{}') is null) $$;
create function decide_stock_count(p_count uuid, p_approve boolean, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare c stock_counts; me uuid := current_person_id(); ev bigint;
begin
  select * into c from stock_counts where id = p_count for update;
  if c.id is null or not _may_decide_count(c.counted_by) then return refuse('facilities.stock.decide', 'A Maintenance manager or Purchasing who did not do the count decides it.', p_count::text); end if;
  if c.status <> 'Waiting' then return jsonb_build_object('allowed', false, 'reason', 'This count is already decided.'); end if;
  if not coalesce(p_approve, false) and nullif(trim(p_note), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Say why it goes back.'); end if;
  if p_approve then
    ev := _publish('facilities.stock.counted', jsonb_build_object('count', c.id, 'place', c.place, 'lines',
      (select jsonb_agg(jsonb_build_object('item', item, 'change', counted - expected)) from stock_count_lines where count_id = c.id and counted <> expected)), null);
    if exists (select 1 from event_inbox where event_id = ev and stack = 'procurement' and status = 'Failed') then raise exception 'The stock did not change. Parts may have been used since the count. Count again.'; end if;
  end if;
  update stock_counts set status = case when p_approve then 'Approved' else 'Sent back' end, decided_by = me, decided_at = now(), decision_note = nullif(left(trim(p_note), 500), ''), trace = ev where id = c.id;
  perform write_audit('facilities.stock.decide', 'Allowed', format('%s %s', c.id, case when p_approve then 'approved' else 'sent back' end));
  return jsonb_build_object('allowed', true);
end $$;

-- Procurement's side: it owns the numbers
create function procurement_on_part_moved(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb; i inventory; q numeric; c numeric;
begin
  select payload into e from events where id = p_event;
  q := (e ->> 'qty')::numeric; c := (e ->> 'unit_cost')::numeric;
  update inventory set on_hand = on_hand - q where item = (e ->> 'item')::uuid and location = (e ->> 'from')::uuid and on_hand >= q returning * into i;
  if not found then raise exception 'Not enough on hand to move'; end if;
  insert into inventory (item, location, on_hand, unit_cost) values (i.item, (e ->> 'to')::uuid, q, c)
    on conflict (item, location) do update set unit_cost = case when inventory.on_hand + q > 0 then round((inventory.on_hand * inventory.unit_cost + q * c) / (inventory.on_hand + q), 2) else c end, on_hand = inventory.on_hand + q;
  if i.on_hand <= i.reorder_point and i.reorder_qty > 0 then
    perform _publish('procurement.stock.low', jsonb_build_object('item', i.item, 'location', i.location, 'on_hand', i.on_hand, 'reorder_point', i.reorder_point, 'reorder_qty', i.reorder_qty), p_event);
  end if;
end $$;
create function procurement_on_stock_counted(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb; x jsonb;
begin
  select payload into e from events where id = p_event;
  -- by the difference and not the count, so a part used since the count stays used
  for x in select * from jsonb_array_elements(coalesce(e -> 'lines', '[]')) loop
    update inventory set on_hand = on_hand + (x ->> 'change')::numeric where item = (x ->> 'item')::uuid and location = (e ->> 'place')::uuid and on_hand + (x ->> 'change')::numeric >= 0;
    if not found then raise exception 'The count no longer fits what is on hand'; end if;
  end loop;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('procurement', 'facilities.part.moved', 'Move the stock between the two places', 'procurement_on_part_moved'),
  ('procurement', 'facilities.stock.counted', 'Correct the stock to an approved count', 'procurement_on_stock_counted');

create function stock_app(p_place_key text default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); pl uuid := _stock_place(p_place_key); mgr boolean := _facilities_manager(current_person_id()); works boolean;
begin
  if not _wo3_staff() then return _wo3_refuse('Parts are for Maintenance staff. Ask the Maintenance director if you need them.'); end if;
  works := person_rank(me, dept_for('facilities')) >= 1 or chief_over(me, dept_for('facilities'));
  return jsonb_build_object('allowed', true, 'may_move', works, 'may_count', works, 'may_manage', mgr,
    'places', (select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'name', _wo3_place(r.name), 'kind', coalesce(s.kind, 'Warehouse'), 'active', coalesce(s.active, true),
                  'campus', _wo3_place(c.name), 'campus_key', c.key, 'holder', s.holder, 'holder_name', p.full_name, 'mine', coalesce(s.holder = me, false),
                  'parts', v.n, 'low', v.low, 'value', v.value, 'counted_at', (select max(counted_at) from stock_counts k where k.place = r.id and k.status = 'Approved'))
                  order by coalesce(s.kind, 'Warehouse') = 'Truck', coalesce(s.kind, 'Warehouse') = 'Stockroom', r.name), '[]')
                 from records r left join stock_places s on s.place = r.id left join records c on c.id = s.campus left join people p on p.id = s.holder
                 cross join lateral (select count(*) n, count(*) filter (where i.on_hand <= i.reorder_point and i.reorder_point > 0) low, coalesce(sum(i.on_hand * i.unit_cost), 0) value from inventory i where i.location = r.id and _wo_item(i.item)) v
                where s.place is not null or (r.kind = 'location' and v.n > 0)),
    'stock', (select coalesce(jsonb_agg(jsonb_build_object('item', r.key, 'name', r.name, 'place_key', l.key, 'place', _wo3_place(l.name), 'on_hand', i.on_hand, 'reorder_point', i.reorder_point, 'unit_cost', i.unit_cost,
                  'low', i.on_hand <= i.reorder_point and i.reorder_point > 0) order by r.name, l.name), '[]')
                from (select * from inventory v where (p_place_key is null or v.location = pl) and _wo_item(v.item) limit 3000) i join records r on r.id = i.item join records l on l.id = i.location),
    'moves', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'name', r.name, 'qty', m.qty, 'from', _wo3_place(a.name), 'to', _wo3_place(b.name), 'by', p.full_name, 'at', m.moved_at, 'note', coalesce(m.note, '')) order by m.moved_at desc), '[]')
                from (select * from part_moves where p_place_key is null or pl in (from_place, to_place) order by moved_at desc limit 50) m join records r on r.id = m.item join records a on a.id = m.from_place join records b on b.id = m.to_place left join people p on p.id = m.moved_by),
    'counts', (select coalesce(jsonb_agg(jsonb_build_object('id', k.id, 'place', _wo3_place(l.name), 'status', k.status, 'by', p.full_name, 'at', k.counted_at, 'decided_by', d.full_name, 'note', coalesce(k.note, ''), 'decision_note', coalesce(k.decision_note, ''),
                  'may_decide', k.status = 'Waiting' and _may_decide_count(k.counted_by), 'counted', (select count(*) from stock_count_lines x where x.count_id = k.id),
                  'lines', (select coalesce(jsonb_agg(jsonb_build_object('name', r.name, 'expected', x.expected, 'counted', x.counted, 'value', round((x.counted - x.expected) * x.unit_cost, 2)) order by r.name), '[]')
                              from stock_count_lines x join records r on r.id = x.item where x.count_id = k.id and x.counted <> x.expected)) order by k.status = 'Waiting' desc, k.counted_at desc), '[]')
                from (select * from stock_counts where p_place_key is null or place = pl order by counted_at desc limit 30) k join records l on l.id = k.place left join people p on p.id = k.counted_by left join people d on d.id = k.decided_by),
    'team', case when mgr then _maintenance_team() else '[]'::jsonb end,
    'campuses', case when mgr then (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', _wo3_place(name)) order by name), '[]') from records where kind = 'location') else '[]'::jsonb end);
end $$;

-- ================================================================== One work order, with everything on it
create function work_order_job(p_id text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare w work_orders; me uuid := current_person_id(); mgr boolean; staff boolean; works boolean; asker boolean; mine boolean; open_ boolean; c work_order_costs; lim timestamptz;
begin
  if me is null then return _wo3_refuse('Sign in with your own staff account to see work orders.'); end if;
  select * into w from work_orders where id = p_id;
  mgr := _facilities_manager(me); staff := _wo3_staff(); works := person_rank(me, dept_for('facilities')) >= 1 or mgr;
  asker := coalesce(me in (w.requester, w.created_by), false); mine := coalesce(w.assigned_to = me, false); open_ := w.status <> 'Completed';
  if w.id is null or not (staff or asker or mine) then return _wo3_refuse('This work order is not one you asked for. Maintenance can tell you about it.'); end if;
  lim := _wo_reopen_until(w);
  if staff or mine then select * into c from work_order_costs where work_order = w.id; end if;
  return jsonb_build_object('allowed', true, 'id', w.id, 'title', w.title, 'detail', coalesce(w.detail, ''), 'status', w.status, 'priority', w.priority, 'place', _wo3_place((select name from records where id = w.location)), 'room', coalesce(w.room, ''),
      'created_at', w.created_at, 'completed_at', w.completed_at, 'note', coalesce(w.note, ''), 'scheduled_for', w.scheduled_for, 'waiting_on', w.waiting_on, 'reopened', w.reopened,
      'assignee', (select full_name from people where id = w.assigned_to), 'requester', (select full_name from people where id = w.requester), 'asked_by_me', asker,
      'may_reply', (asker or works) and (asker or w.requester is not null), 'may_plan', open_ and (mine or mgr), 'may_reopen', not open_ and lim > now() and (asker or mgr), 'reopen_until', lim,
      'waits', jsonb_build_array('A part', 'A vendor', 'Access to the room', 'Something else'),
      'updates', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'kind', u.kind, 'body', u.body, 'by', p.full_name, 'from_requester', u.from_requester, 'mine', coalesce(u.by_person = me, false), 'at', u.created_at) order by u.created_at), '[]')
                    from work_order_updates u left join people p on p.id = u.by_person where u.work_order = w.id))
    || case when not (staff or mine) then '{}'::jsonb else jsonb_build_object('building_notes', _wo_building_notes(w.location),
      'costs', jsonb_build_object('parts', c.parts_cost, 'labor', c.labor_cost, 'vendor', c.vendor_cost, 'total', c.total_cost, 'minutes', c.labor_minutes, 'unpriced_minutes', c.unpriced_minutes),
      'may_log', works or mine, 'may_log_others', mgr, 'labor_about', 'Hours here show what the job cost. They do not pay anyone: pay comes from the time clock, and the rate is for the trade, not the person.',
      'labor', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'person', p.full_name, 'worked_on', l.worked_on, 'minutes', l.minutes, 'rate', l.rate, 'rate_from', l.rate_from, 'cost', round(l.minutes / 60.0 * l.rate, 2), 'note', coalesce(l.note, ''),
                    'may_remove', coalesce(me in (l.person, l.entered_by), false) or mgr) order by l.worked_on, l.entered_at), '[]') from work_order_labor l join people p on p.id = l.person where l.work_order = w.id and l.removed_at is null),
      'may_send_vendor', mgr and open_, 'vendor_choices', case when mgr and open_ then _wo_vendor_choices() end,
      'vendor_jobs', (select coalesce(jsonb_agg(jsonb_build_object('id', j.id, 'vendor', _wo3_place(v.name), 'po', j.po, 'contract', k.key, 'what', j.what, 'status', j.status, 'sent_at', j.sent_at, 'closed_at', j.closed_at, 'note', coalesce(j.note, ''),
                    'may_close', j.status = 'Sent' and (mgr or mine),
                    'invoices', (select coalesce(jsonb_agg(jsonb_build_object('invoice', i.invoice, 'invoice_no', i.invoice_no, 'amount', i.amount, 'approved_at', i.approved_at) order by i.approved_at), '[]') from work_order_vendor_invoices i where i.job = j.id),
                    'unmatched', case when mgr then (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'invoice', i.invoice, 'invoice_no', i.invoice_no, 'amount', i.amount) order by i.approved_at), '[]') from work_order_vendor_invoices i where i.job is null and i.vendor = j.vendor and (i.po is null or i.po = j.po)) else '[]'::jsonb end,
                    'sheet', concat_ws(E'\n', 'Work order ' || w.id, coalesce('Purchase order ' || j.po, 'Contract ' || k.key),
                       concat_ws(', ', _wo3_place((select name from records where id = w.location)), nullif(w.room, '')), (select nullif(btrim(data ->> 'address'), '') from records where id = w.location), 'What to do: ' || j.what,
                       (select string_agg(n ->> 'words', E'\n') from jsonb_array_elements(_wo_building_notes(w.location)) n), 'Sign in at the front office. Put the order or contract number on the invoice.')) order by j.sent_at), '[]')
                    from work_order_vendor_jobs j join records v on v.id = j.vendor left join records k on k.id = j.contract where j.work_order = w.id),
      'stock', case when works and open_ then (select coalesce(jsonb_agg(jsonb_build_object('item', r.key, 'name', r.name, 'place_key', l.key, 'place', _wo3_place(l.name), 'on_hand', i.on_hand, 'mine', coalesce(s.holder = me, false)) order by coalesce(s.holder = me, false) desc, r.name, l.name), '[]')
                    from inventory i join records r on r.id = i.item join records l on l.id = i.location left join stock_places s on s.place = i.location where i.on_hand > 0 and _wo_item(i.item) and coalesce(s.active, true)) else '[]'::jsonb end,
      'team', case when mgr then (select coalesce(jsonb_agg(t || jsonb_build_object('trade', m.trade) order by t ->> 'name'), '[]') from jsonb_array_elements(_maintenance_team()) t left join maintenance_trades m on m.person = (t ->> 'id')::uuid) else '[]'::jsonb end,
      'trades', case when mgr then coalesce(_setting('wo_categories'), '[]'::jsonb) else '[]'::jsonb end) end;
end $$;

-- The requests a person sent, wherever they work
create function my_requests() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or coalesce(current_level(), 6) = 6 then return _wo3_refuse('Sign in with your own staff account to see what you asked for.'); end if;
  return jsonb_build_object('allowed', true, 'reopen_days', coalesce(setting_num('wo_reopen_days'), 14), 'requests',
    (select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'title', w.title, 'place', _wo3_place(l.name), 'room', coalesce(w.room, ''), 'priority', w.priority, 'status', w.status,
        'stage', case when w.status = 'Completed' then 'Done' when w.status = 'On hold' then coalesce('Waiting on ' || lower(w.waiting_on), 'On hold') when w.scheduled_for > now() then 'Scheduled for ' || _wo_time_words(w.scheduled_for)
                      when w.status = 'In progress' then 'In progress' when w.assigned_to is not null then 'Assigned' else 'Sent, not assigned yet' end,
        'assignee', p.full_name, 'created_at', w.created_at, 'completed_at', w.completed_at, 'may_reopen', coalesce(_wo_reopen_until(w) > now(), false),
        'last', (select jsonb_build_object('body', u.body, 'at', u.created_at, 'kind', u.kind) from work_order_updates u where u.work_order = w.id order by u.created_at desc limit 1))
        order by w.status = 'Completed', w.created_at desc), '[]')
       from (select * from work_orders x where (x.requester = me or (x.created_by = me and x.requester is null and x.kind = 'Corrective')) and (x.status <> 'Completed' or x.completed_at > now() - interval '90 days') order by x.status = 'Completed', x.created_at desc limit 200) w
       left join records l on l.id = w.location left join people p on p.id = w.assigned_to));
end $$;
do $$ begin
  perform pg_temp.swap('core_my_requests_answer(jsonb)', $x$from work_orders w where w.created_by = me and w.status$x$, $x$from work_orders w where me in (w.created_by, w.requester) and w.status$x$);
  perform pg_temp.swap('core_my_requests_answer(jsonb)', $x$'#/work_orders/requests'$x$, $x$'#/campus/my-requests'$x$);
  perform pg_temp.swap('wo_app_overview()', $x$or o.created_by = me or$x$, $x$or o.created_by = me or o.requester = me or$x$);
end $$;

-- ================================================================== 6. The district's list, a page at a time
create table work_order_views (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  name text not null check (length(trim(name)) between 1 and 60),
  filter jsonb not null default '{}', saved_at timestamptz not null default now(), unique (person, name)
);
select _org_table('work_order_views');
revoke all on work_order_views from anon, authenticated;

create function _wo_filter(p jsonb) returns jsonb language sql immutable set search_path = public as $$
  select coalesce(jsonb_object_agg(k, left(v, 80)), '{}') from jsonb_each_text(case when jsonb_typeof(p) = 'object' then p else '{}' end) x(k, v)
   where k in ('tab', 'campus', 'category', 'priority', 'assigned', 'q', 'sort') and nullif(trim(v), '') is not null $$;
create function work_orders_list(p_filter jsonb default '{}', p_page int default 1, p_size int default 50) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); whole boolean; f jsonb := _wo_filter(p_filter); tab text; loc uuid; q text; who uuid; cond text; ord text; rows_ jsonb; total bigint; sz int := least(greatest(coalesce(p_size, 50), 10), 200); pg int := greatest(coalesce(p_page, 1), 1);
begin
  if me is null or coalesce(current_level(), 6) = 6 then return _wo3_refuse('Sign in with your own staff account to see work orders.'); end if;
  whole := _wo3_staff(); tab := coalesce(f ->> 'tab', 'Open');
  if f ? 'campus' then select id into loc from records where kind = 'location' and key = f ->> 'campus'; end if;
  if f ->> 'assigned' = 'me' then who := me; elsif f ->> 'assigned' ~ '^[0-9a-f-]{36}$' then who := (f ->> 'assigned')::uuid; end if;
  q := '%' || replace(replace(replace(lower(trim(f ->> 'q')), '\', '\\'), '%', '\%'), '_', '\_') || '%';
  cond := case tab when 'All' then 'true' when 'Completed' then 'w.status = ''Completed''' when 'Unassigned' then 'w.status <> ''Completed'' and w.assigned_to is null'
      when 'Past deadline' then 'w.status <> ''Completed'' and w.kind = ''Corrective'' and w.due_at < now()' when 'Waiting' then 'w.status = ''On hold''' else 'w.status <> ''Completed''' end
    || case when whole then '' else ' and $1 in (w.created_by, w.assigned_to, w.requester)' end
    || case when f ? 'campus' then ' and w.location = $2' else '' end || case when f ? 'category' then ' and w.category = $3' else '' end || case when f ->> 'priority' = 'Emergency and high' then ' and w.priority in (''Emergency'', ''High'')' when f ? 'priority' then ' and w.priority = $4' else '' end
    || case when f ? 'assigned' then ' and w.assigned_to = $5' else '' end || case when f ? 'q' then ' and (lower(w.title) like $6 or lower(w.id) like $6 or lower(w.room) like $6)' else '' end;
  ord := case when tab = 'Completed' then 'w.completed_at desc' when f ->> 'sort' = 'Newest' or tab = 'All' then 'w.created_at desc' else 'w.due_at nulls last' end;
  execute format('select count(*) from work_orders w where %s', cond) into total using me, loc, f ->> 'category', f ->> 'priority', who, q;
  execute format($q$select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'title', x.title, 'priority', x.priority, 'status', x.status, 'kind', x.kind, 'category', coalesce(x.category, ''), 'room', coalesce(x.room, ''), 'place', _wo3_place(l.name),
      'assignee', p.full_name, 'created_at', x.created_at, 'due_at', x.due_at, 'waiting_on', x.waiting_on, 'scheduled_for', x.scheduled_for, 'sla', s.sla) order by x.n), '[]')
    from (select w.*, row_number() over (order by %s, w.id) n from work_orders w where %s order by %s, w.id limit %s offset %s) x
    left join records l on l.id = x.location left join people p on p.id = x.assigned_to left join work_order_sla s on s.work_order = x.id$q$, ord, cond, ord, sz, (pg - 1) * sz)
    into rows_ using me, loc, f ->> 'category', f ->> 'priority', who, q;
  return jsonb_build_object('allowed', true, 'whole', whole, 'filter', f, 'rows', rows_, 'total', total, 'page', pg, 'size', sz, 'pages', greatest(ceil(total::numeric / sz)::int, 1),
    'tabs', jsonb_build_array('Open', 'Past deadline', 'Unassigned', 'Waiting', 'Completed', 'All'), 'may_assign', _facilities_manager(me),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', _wo3_place(name)) order by name), '[]') from records where kind = 'location'),
    'categories', coalesce(_setting('wo_categories'), '[]'::jsonb), 'priorities', '["Emergency and high", "Emergency", "High", "Medium", "Low"]'::jsonb, 'team', case when whole then _maintenance_team() else '[]'::jsonb end,
    'views', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'filter', filter) order by name), '[]') from work_order_views where person = me));
end $$;
-- The phone's own list, and the to-do for each new one, sent a manager every unassigned work order in the district: with
-- 50,000 on file that was 9 MB and over a second. Each now sends the hundred due first; the list above has the rest.
do $$ begin
  perform pg_temp.swap('my_work_orders()', $x$                                     from work_orders w where w.status = 'Open' and w.assigned_to is null)$x$,
  $x$                                     from (select * from work_orders x where x.status = 'Open' and x.assigned_to is null order by x.due_at nulls last limit 100) w)$x$);
  perform pg_temp.swap('my_work_orders()', $x$    'mine', ($x$, $x$    'waiting_total', case when mgr then (select count(*) from work_orders where status = 'Open' and assigned_to is null) else 0 end,
    'mine', ($x$);
  perform pg_temp.swap('my_work_orders()', $x$               from work_orders w
              where w.assigned_to = me and (w.status <> 'Completed' or w.completed_at > now() - interval '7 days')),$x$,
  $x$               from (select * from work_orders x
              where x.assigned_to = me and (x.status <> 'Completed' or x.completed_at > now() - interval '7 days') order by (x.status = 'Completed'), x.due_at nulls last limit 200) w),$x$);
  perform pg_temp.swap('facilities_assign_todo(jsonb)', $x$chief_over(current_person_id(), dept_for('facilities')))$x$, $x$chief_over(current_person_id(), dept_for('facilities')))
   order by w.due_at nulls last limit 100$x$);
end $$;
create function save_work_order_view(p_name text, p_filter jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or coalesce(current_level(), 6) = 6 then return _wo3_refuse('Sign in with your own staff account to save a filter.'); end if;
  if length(trim(coalesce(p_name, ''))) not between 1 and 60 then return _wo3_refuse('Give the filter a name.'); end if;
  if (select count(*) from work_order_views where person = me and name <> trim(p_name)) >= 20 then return _wo3_refuse('You have twenty saved filters. Remove one first.'); end if;
  insert into work_order_views (person, name, filter) values (me, trim(p_name), _wo_filter(p_filter)) on conflict (person, name) do update set filter = excluded.filter, saved_at = now();
  return jsonb_build_object('allowed', true);
end $$;
create function delete_work_order_view(p_view uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  delete from work_order_views where id = p_view and person = current_person_id();
  return jsonb_build_object('allowed', found, 'reason', case when not found then 'That filter is not one of yours.' end);
end $$;

-- ================================================================== To-dos
create function facilities_stock_count_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language sql stable security definer set search_path = public as $$
  select c.id::text, 'Check the count of ' || _wo3_place(l.name), format('%s of %s parts differ. Counted by %s', (select count(*) from stock_count_lines x where x.count_id = c.id and x.counted <> x.expected), (select count(*) from stock_count_lines x where x.count_id = c.id), p.full_name), null::date, '#/work_orders/parts'
    from stock_counts c join records l on l.id = c.place join people p on p.id = c.counted_by
   where c.status = 'Waiting' and c.counted_by is distinct from current_person_id() and _facilities_manager(current_person_id()) $$;
create function facilities_vendor_invoice_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language sql stable security definer set search_path = public as $$
  select i.id::text, format('Say which work order %s was for', i.invoice), concat_ws(' · ', _wo3_place(v.name), money_text(i.amount), 'Open ' || (select string_agg(j.work_order, ' or ' order by j.sent_at) from work_order_vendor_jobs j where j.vendor = i.vendor and j.status <> 'Cancelled' and (i.po is null or j.po = i.po))), null::date, '#/work_orders/work-orders'
    from work_order_vendor_invoices i join records v on v.id = i.vendor where i.job is null and _facilities_manager(current_person_id()) $$;
revoke all on function facilities_stock_count_todo(jsonb), facilities_vendor_invoice_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'facilities.counts', 'facilities', 'facilities_stock_count_todo(jsonb)', 'Stock counts waiting for a second person');
select _register_provider('todo', 'facilities.vendor_invoices', 'facilities', 'facilities_vendor_invoice_todo(jsonb)', 'Vendor invoices with no work order');

-- ================================================================== The screens on the phone and in the menu
insert into app_menu_screens (stack, screen, needs) values
  ('campus', 'My requests', array[]::text[])
on conflict do nothing;
do $$ begin
  perform pg_temp.swap('_campus_app_may(text,text)', $x$in ('My day', 'My HR', 'Absences',$x$, $x$in ('My day', 'My requests', 'My HR', 'Absences',$x$);
end $$;
select _register_app_screen('campus', 'My requests', 'Employee', 'My requests', 'wrench.and.screwdriver', '_campus_app_may(text,text)', 15);

select _hand_functions_to_app();
