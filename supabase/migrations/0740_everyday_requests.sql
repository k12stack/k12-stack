-- 0740: Who has this now? One list of everything a person has asked for, and whose turn it is.
--
-- A teacher asks for a day off, a repair, a tablet, a bus and a room in five different stacks, and had to open each one to
-- learn whether anyone had it. Each stack now answers for its own requests, in one shape, and Core puts them in one list for
-- /me and for the phone. This file only adds: no table changes, no row changes, nothing is removed, and my_requests() (the
-- maintenance list that installed phones read) stays as it was. One question is added to asking for time off: a sub.
--
-- It is read when a person opens their home page and never on a timer. Each part goes straight to that person's rows by an
-- index and leaves finished ones older than 14 days alone, so a district with years of history answers as fast as a new one.
--
--   A provider of kind 'request' returns the signed-in person's OWN requests and nobody else's:
--     key, kind ('Time off'), title, detail, steps (their names, in order), at (the step it is on; the number of steps when it
--     is finished), who (the person or office that has it now), stage (that, in a sentence), state, submitted, updated, link
--   state: open     someone else has it
--          you      it waits on the person who asked
--          stopped  it was turned down
--          done     it is finished
--          closed   the person or the office took it back
--   my_request_tracker()  all of them, open first; finished ones stay for 14 days

alter table core_providers drop constraint core_providers_kind_check;
alter table core_providers add constraint core_providers_kind_check
  check (kind in ('report_feed', 'audience', 'sync_import', 'records_search', 'todo', 'measure', 'review', 'process', 'answer', 'screen', 'import_row', 'request'));

do $do$
declare def text := pg_get_functiondef('_provider_shape(text)'::regprocedure); was text := $s$    when 'import_row'  then 'jsonb' end$s$;
begin
  if position(was in def) = 0 then raise exception '0740: _provider_shape is not the function this migration expects'; end if;
  execute replace(def, was, $s$    when 'import_row'  then 'jsonb'
    when 'request'     then 'TABLE(key text, kind text, title text, detail text, steps jsonb, at integer, who text, stage text, state text, submitted timestamp with time zone, updated timestamp with time zone, link text)' end$s$);
end $do$;

-- One person's own rows, found without reading the whole table (work orders asked for by name, tickets and trips already have one)
create index absences_person on absences (person, ends desc);
create index sub_jobs_absence on sub_jobs (absence) where absence is not null;
create index work_orders_created_by_open on work_orders (created_by) where requester is null and kind = 'Corrective';
create index requisitions_requested_by on requisitions (requested_by) where requested_by is not null;
create index reservations_requested_by_staff on reservations (requested_by_staff) where requested_by_staff is not null;

-- The first and last day of something, in words
create function _request_days(p_from date, p_to date) returns text language sql immutable set search_path = public as $$
  select to_char(p_from, 'Dy, FMMon FMDD') || case when p_to > p_from then ' to ' || to_char(p_to, 'Dy, FMMon FMDD') else '' end
$$;
create function _request_person(p uuid) returns text language sql stable security definer set search_path = public as $$
  select trim(regexp_replace(full_name, ' \(synthetic\)$', '')) from people where id = p
$$;
create function _request_office(p text, p_else text) returns text language sql stable security definer set search_path = public as $$
  select coalesce((select name from org_units where id = p), p_else)
$$;

-- ===== Time off, and the sub it needs =====
create function people_requests(p_args jsonb)
returns table (key text, kind text, title text, detail text, steps jsonb, at integer, who text, stage text, state text, submitted timestamptz, updated timestamptz, link text)
language sql stable security definer set search_path = public as $$
  with a as (
    select x.*, t.name leave_name, coalesce(x.needs_sub, false) or j.id is not null wants_sub, j.status job, j.assigned_sub, j.assigned_at,
           coalesce(_request_person(hr_supervisor(x.person)), 'Your supervisor') boss
      from absences x join leave_types t on t.org_id = x.org_id and t.id = x.leave_type
      left join lateral (select s.id, s.status, s.assigned_sub, s.assigned_at from sub_jobs s where s.absence = x.id order by s.status = 'Cancelled', s.posted_at desc limit 1) j on true
     where x.person = current_person_id() and (x.ends >= _access_today() - 14 or x.status = 'Requested')),
  b as (select a.*, a.status = 'Approved' and (not a.wants_sub or a.job in ('Filled', 'No sub needed', 'Cancelled') or a.ends < _access_today()) finished from a)
  select b.id::text, 'Time off', b.leave_name, _request_days(b.starts, b.ends),
         case when b.wants_sub then '["Sent", "Supervisor", "Sub", "Set"]'::jsonb else '["Sent", "Supervisor", "Approved"]'::jsonb end,
         case when b.finished then case when b.wants_sub then 4 else 3 end when b.status = 'Approved' then 2 else 1 end,
         case when b.status in ('Denied', 'Withdrawn') or b.finished then null when b.status = 'Requested' then b.boss else 'Substitutes' end,
         case when b.status = 'Requested' then 'Waiting for your supervisor to decide'
              when b.status = 'Denied' then 'Not approved' || coalesce(': ' || nullif(trim(b.decision_note), ''), '')
              when b.status = 'Withdrawn' then 'You took this back'
              when b.job = 'Filled' then 'Approved. ' || coalesce(_request_person(b.assigned_sub), 'A sub') || ' is covering for you'
              when b.finished then 'Approved'
              when b.job = 'Unfilled' then 'Approved. No sub has taken it yet'
              else 'Approved. Looking for a sub' end,
         case when b.status = 'Denied' then 'stopped' when b.status = 'Withdrawn' then 'closed' when b.finished then 'done' else 'open' end,
         b.requested_at, greatest(b.requested_at, b.decided_at, b.assigned_at), '#/campus/my-day'
    from b where not (b.status in ('Approved', 'Denied', 'Withdrawn') and b.finished is not false and b.ends < _access_today() - 14)
$$;

-- ===== A repair =====
create function facilities_requests(p_args jsonb)
returns table (key text, kind text, title text, detail text, steps jsonb, at integer, who text, stage text, state text, submitted timestamptz, updated timestamptz, link text)
language sql stable security definer set search_path = public as $$
  select w.id, 'Repair', w.title, nullif(concat_ws(' · ', nullif(_wo3_place(l.name), ''), nullif(trim(w.room), '')), ''),
         '["Sent", "Assigned", "In progress", "Done"]'::jsonb,
         case when w.status = 'Completed' then 4 when w.assigned_to is null then 1 else 2 end,
         case when w.status = 'Completed' then null when w.assigned_to is null then _request_office(dept_for('facilities'), 'Maintenance') else _request_person(w.assigned_to) end,
         case when w.status = 'Completed' then 'Done'
              when w.status = 'On hold' then coalesce('Waiting on ' || lower(nullif(trim(w.waiting_on), '')), 'On hold')
              when w.assigned_to is null then 'Waiting to be given to someone'
              when w.scheduled_for > now() then 'Planned for ' || _wo_time_words(w.scheduled_for)
              when w.status = 'In progress' then 'Being worked on'
              else 'Given to ' || _request_person(w.assigned_to) end,
         case when w.status = 'Completed' then 'done' else 'open' end,
         w.created_at, case when w.status = 'Completed' then w.completed_at else greatest(w.created_at, (select max(u.created_at) from work_order_updates u where u.work_order = w.id)) end, '#/campus/my-requests'
    from work_orders w left join records l on l.id = w.location
   where current_person_id() is not null and (w.requester = current_person_id() or (w.created_by = current_person_id() and w.requester is null and w.kind = 'Corrective'))
     and (w.status <> 'Completed' or coalesce(w.completed_at, w.created_at) > now() - interval '14 days')
$$;

-- ===== Tech help =====
create function technology_requests(p_args jsonb)
returns table (key text, kind text, title text, detail text, steps jsonb, at integer, who text, stage text, state text, submitted timestamptz, updated timestamptz, link text)
language sql stable security definer set search_path = public as $$
  select t.id, 'Tech help', t.title, nullif(concat_ws(' · ', nullif(_wo3_place(l.name), ''), nullif(trim(t.room), '')), ''),
         '["Sent", "Assigned", "In progress", "Fixed"]'::jsonb,
         case when t.status in ('Resolved', 'Closed') then 4 when t.status = 'New' or t.assigned_to is null then 1 else 2 end,
         case when t.status in ('Resolved', 'Closed') then null when t.status = 'Waiting on requester' then 'You'
              when t.assigned_to is null then _request_office('technology', 'Technology') else _request_person(t.assigned_to) end,
         case when t.status in ('Resolved', 'Closed') then 'Fixed'
              when t.status = 'Waiting on requester' then 'Technology has a question for you'
              when t.assigned_to is null then 'Waiting to be given to someone'
              when t.status = 'Waiting on parts' then 'Waiting on parts'
              when t.status = 'In progress' then 'Being worked on'
              else 'Given to ' || _request_person(t.assigned_to) end,
         case when t.status in ('Resolved', 'Closed') then 'done' when t.status = 'Waiting on requester' then 'you' else 'open' end,
         t.created_at, case when t.status in ('Resolved', 'Closed') then t.resolved_at else greatest(t.created_at, (select max(r.at) from it_ticket_replies r where r.ticket = t.id)) end, '#/campus/my-tickets?t=' || t.id
    from it_tickets t left join records l on l.id = t.location
   where t.requester_person = current_person_id() and (t.status not in ('Resolved', 'Closed') or coalesce(t.resolved_at, t.created_at) > now() - interval '14 days')
$$;

-- ===== A room or a field =====
create function rentals_requests(p_args jsonb)
returns table (key text, kind text, title text, detail text, steps jsonb, at integer, who text, stage text, state text, submitted timestamptz, updated timestamptz, link text)
language sql stable security definer set search_path = public as $$
  select r.id, 'Room', r.event_name, concat_ws(' · ', _wo3_place(v.name), to_char(lower(r.during) at time zone _tz(), 'Dy, FMMon FMDD, FMHH12:MI AM')),
         '["Sent", "Facility Rentals", "Booked"]'::jsonb,
         case when r.status in ('Approved', 'Completed') then 3 else 1 end,
         case when r.status = 'Requested' then _request_office(dept_for('rentals'), 'Facility Rentals') end,
         case r.status when 'Requested' then 'Waiting for a decision' when 'Denied' then 'Not approved' || coalesce(': ' || nullif(trim(r.status_reason), ''), '')
                       when 'Cancelled' then 'Cancelled' when 'Completed' then 'It has taken place' else 'Booked' end,
         case r.status when 'Requested' then 'open' when 'Denied' then 'stopped' when 'Cancelled' then 'closed' else 'done' end,
         r.created_at, greatest(r.created_at, r.decided_at), '#/facility_rentals/requests'
    from reservations r left join venues v on v.id = r.venue
   where r.requested_by_staff = current_person_id() and (r.status = 'Requested' or greatest(r.created_at, r.decided_at) > now() - interval '14 days')
$$;

-- ===== A bus =====
create function transportation_requests(p_args jsonb)
returns table (key text, kind text, title text, detail text, steps jsonb, at integer, who text, stage text, state text, submitted timestamptz, updated timestamptz, link text)
language sql stable security definer set search_path = public as $$
  select t.id, 'Bus or trip', 'Trip to ' || t.destination, concat_ws(' · ', _wo3_place(_tr_campus_name(t.campus)), _tr_when(t.leaves_at)),
         '["Sent", "Bus and driver", "Approval", "Approved"]'::jsonb,
         case when t.status in ('Approved', 'Completed') then 4 when t.status = 'Requested' and seated then 2 else 1 end,
         case when t.status <> 'Requested' then null when seated then coalesce(_request_person(hr_supervisor(t.requested_by)), 'Your campus office') else _request_office('transportation', 'Transportation') end,
         case t.status when 'Approved' then 'Approved' when 'Completed' then 'The trip is done'
              when 'Denied' then 'Not approved' || coalesce(': ' || nullif(trim(t.decision_note), ''), '') when 'Cancelled' then 'Cancelled'
              else case when seated then 'A bus is ready. Waiting for approval' else 'Transportation is finding a bus and a driver' end end,
         case t.status when 'Requested' then 'open' when 'Denied' then 'stopped' when 'Cancelled' then 'closed' else 'done' end,
         t.requested_at, greatest(t.requested_at, t.decided_at, t.cancelled_at, t.completed_at), '#/transportation/trips'
    from tr_trips t cross join lateral (select coalesce(_tr_trip_seated(t.id), false) seated) s
   where t.requested_by = current_person_id() and (t.status = 'Requested' or greatest(t.requested_at, t.decided_at, t.cancelled_at, t.completed_at) > now() - interval '14 days')
$$;

-- ===== A purchase =====
-- The steps are the ones a purchase really takes: the department's own approval is a step only where one was asked for, and
-- with Business and Finance off the district's own purchasing office places the order (0522). An order the storeroom made by
-- itself is nobody's request.
create function _purchase_requests() returns table (key text, kind text, title text, detail text, steps jsonb, at integer, who text, stage text, state text, submitted timestamptz, updated timestamptz, link text)
language sql stable security definer set search_path = public as $$
  with q as (
    select r.*, p.id po, p.status po_status, p.ordered_at, p.issued_at, p.received_at,
           (r.status = 'Awaiting department approval' or r.dept_approved_by is not null or r.source is not null) two
      from requisitions r left join purchase_orders p on p.requisition = r.id and p.org_id = r.org_id
     where r.requested_by = current_person_id() and coalesce(r.source, '') <> 'Auto reorder'),
  s as (select q.*, case when q.two then 1 else 0 end extra,
           case when q.po_status in ('Received', 'Closed') then 'received' when q.po_status = 'Cancelled' then 'cancelled'
                when q.po is not null and q.ordered_at is not null then 'ordered' when q.po is not null then 'order'
                when q.status = 'Returned' then 'returned' when q.status = 'Denied' then 'denied'
                when q.status = 'Awaiting department approval' then 'department' else 'finance' end step from q)
  select s.id, 'Purchase', s.title, nullif(concat_ws(' · ', (select _wo3_place(v.name) from records v where v.id = s.vendor), s.po), ''),
         case when s.two then jsonb_build_array('Sent', 'Department') else jsonb_build_array('Sent') end
           || jsonb_build_array(case when s.outside then 'Sent out' else 'Finance' end, 'Ordered', 'Received'),
         case s.step when 'received' then 4 + s.extra when 'ordered' then 3 + s.extra when 'order' then 2 + s.extra when 'cancelled' then 2 + s.extra
                     when 'department' then 1 when 'returned' then 0 else 1 + s.extra end,
         case s.step when 'returned' then 'You' when 'department' then _request_office(s.department, 'Your department')
                     when 'finance' then case when s.status = 'Needs coding' then _request_office(dept_for('accounts_payable'), 'Accounts Payable') when s.status like 'Stopped: over budget%' then 'Business Office'
                                              else _request_office(dept_for('purchasing'), 'Purchasing') end
                     when 'order' then _request_office(dept_for('purchasing'), 'Purchasing') when 'ordered' then 'The vendor' end,
         case s.step when 'received' then 'It has arrived' when 'ordered' then 'Ordered. Waiting for it to arrive' when 'order' then 'Approved. Waiting to be ordered' when 'cancelled' then 'The order was cancelled'
                     when 'returned' then 'Sent back to you to fix' when 'denied' then 'Not approved' when 'department' then 'Waiting for your department head'
                     else case when s.status = 'Needs coding' then 'Waiting for an account to be chosen' when s.status like 'Stopped: over budget%' then 'Over budget. The Business Office is looking at it'
                               when s.status like 'Stopped%' then 'Waiting on the vendor''s contract' when s.status like 'Held%' then 'Waiting for quotes or bids' else 'Waiting for approval' end end,
         case s.step when 'received' then 'done' when 'returned' then 'you' when 'denied' then 'stopped' when 'cancelled' then 'closed' else 'open' end,
         s.created_at, greatest(s.created_at, s.dept_approved_at, s.issued_at, s.ordered_at, s.received_at),
         case when s.department = 'technology' then '#/technology/purchasing' else '#/business_office/requisitions' end
    from s
$$;
create function procurement_requests(p_args jsonb)
returns table (key text, kind text, title text, detail text, steps jsonb, at integer, who text, stage text, state text, submitted timestamptz, updated timestamptz, link text)
language sql stable security definer set search_path = public as $$ select * from _purchase_requests() $$;
-- Technology buys through K12 Stack even where Business and Finance is off; then it answers for its own purchases
create function technology_purchase_requests(p_args jsonb)
returns table (key text, kind text, title text, detail text, steps jsonb, at integer, who text, stage text, state text, submitted timestamptz, updated timestamptz, link text)
language sql stable security definer set search_path = public as $$ select * from _purchase_requests() where not _stack_on('procurement') $$;

select _register_provider('request', 'people.time_off',         'people',         'people_requests(jsonb)',              'Time off');
select _register_provider('request', 'facilities.repairs',      'facilities',     'facilities_requests(jsonb)',          'Repairs');
select _register_provider('request', 'technology.tickets',      'technology',     'technology_requests(jsonb)',          'Tech help');
select _register_provider('request', 'technology.purchases',    'technology',     'technology_purchase_requests(jsonb)', 'Purchases');
select _register_provider('request', 'rentals.rooms',           'rentals',        'rentals_requests(jsonb)',             'Rooms');
select _register_provider('request', 'transportation.trips',    'transportation', 'transportation_requests(jsonb)',      'Buses and trips');
select _register_provider('request', 'procurement.purchases',   'procurement',    'procurement_requests(jsonb)',         'Purchases');

-- Like my_work(): one part that fails is named and the rest still show. A link is given only to a screen this person's own
-- menu has, so nobody is sent to a door that is closed to them.
create function my_request_tracker() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); items jsonb := '[]'; got jsonb; off jsonb := '[]'; p record; keep constant int := 14; mine text[];
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see what you asked for.');
  end if;
  for p in select c.key, c.module, c.label from core_providers c
            where c.kind = 'request' and exists (select 1 from org_stacks o where o.org_id = current_org() and o.stack_id = c.module) order by c.key loop
    begin
      got := call_provider('request', p.key, '{}');
      items := items || coalesce((select jsonb_agg(x || jsonb_build_object('source', p.key, 'stack', p.module)) from jsonb_array_elements(got) x
        where x ->> 'state' in ('open', 'you') or coalesce(x ->> 'updated', x ->> 'submitted')::timestamptz > now() - make_interval(days => keep)), '[]');
    exception when others then off := off || jsonb_build_object('source', p.key, 'label', p.label);
    end;
  end loop;
  -- The few screens these links name are picked out first (materialized), so what the menu allows is asked of them alone
  with l as materialized (select distinct x ->> 'link' link from jsonb_array_elements(items) x),
  s as materialized (select l.link, m.stack, m.screen from l join app_menu_screens m on '#/' || m.stack || '/' || replace(lower(m.screen), ' ', '-') = split_part(l.link, '?', 1))
  select array_agg(distinct s.link) into mine from s where _app_menu_may(s.stack, s.screen);
  return jsonb_build_object('allowed', true, 'done_days', keep, 'unavailable', off, 'time_zone', _tz(),
    'open', (select count(*) from jsonb_array_elements(items) x where x ->> 'state' in ('open', 'you')),
    'items', (select coalesce(jsonb_agg(case when x ->> 'link' = any (mine) then x else x || '{"link": null}' end
                order by array_position(array['you', 'open'], x ->> 'state') nulls last, coalesce(x ->> 'updated', x ->> 'submitted')::timestamptz desc, x ->> 'key'), '[]')
                from jsonb_array_elements(items) x));
end $$;

-- ===== Asking for time off also asks about a sub =====
-- The full form at a campus asks "Do you need a sub?" and the short walk-through (0211) didn't, so a teacher who asked for a
-- day off in their own words got no sub job and nothing said so. Now both ask. Nobody else is asked.
create function _absence_asks_sub(p uuid) returns boolean language sql stable security definer set search_path = public as $$
  select _stack_on('employee') and coalesce(campus_of(p) is not null, false)
$$;
create function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0740: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
do $do$ begin
  perform pg_temp.swap('people_absence_process(jsonb)', $x$'ask', 'Which leave should it use?', 'kind', 'choice')));$x$,
$x$'ask', 'Which leave should it use?', 'kind', 'choice'))
        || case when _absence_asks_sub(me) then jsonb_build_array(jsonb_build_object('key', 'needs_sub', 'label', 'Sub', 'ask', 'Do you need a sub?', 'kind', 'choice')) else '[]'::jsonb end);$x$);
  perform pg_temp.swap('people_absence_process(jsonb)', $x$      else '[]'::jsonb end;
  end if;
  perform _hr_ensure_leave_types();$x$, $x$      when 'needs_sub' then '[{"value": "yes", "label": "Yes, find a sub"}, {"value": "no", "label": "No sub needed"}]'::jsonb
      else '[]'::jsonb end;
  end if;
  perform _hr_ensure_leave_types();$x$);
  perform pg_temp.swap('people_absence_process(jsonb)', $x$  f := jsonb_strip_nulls(jsonb_build_object('starts', d1, 'ends', d2, 'leave_type', t.id));$x$,
$x$  if _absence_asks_sub(me) and coalesce(f ->> 'needs_sub', '') not in ('yes', 'no') and op = 'preview' then miss := miss || 'needs_sub'::text; end if;
  f := jsonb_strip_nulls(jsonb_build_object('starts', d1, 'ends', d2, 'leave_type', t.id, 'needs_sub', case when f ->> 'needs_sub' in ('yes', 'no') then f ->> 'needs_sub' end));$x$);
  perform pg_temp.swap('people_absence_process(jsonb)', $x$    return request_absence(me, t.id, d1, d2);$x$,
$x$    if f ->> 'needs_sub' = 'yes' and _absence_asks_sub(me) then return campus_request_absence(me, t.id, d1, d2, 'Full day', null, true); end if;
    return request_absence(me, t.id, d1, d2);$x$);
end $do$;

revoke all on function _absence_asks_sub(uuid), _request_days(date, date), _request_person(uuid), _request_office(text, text), _purchase_requests(), people_requests(jsonb), facilities_requests(jsonb),
  technology_requests(jsonb), technology_purchase_requests(jsonb), rentals_requests(jsonb), transportation_requests(jsonb), procurement_requests(jsonb) from public, anon, authenticated;
revoke execute on function my_request_tracker() from public, anon;
grant execute on function my_request_tracker() to authenticated;

select _hand_functions_to_app();
