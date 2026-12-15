-- 0228 More answers a person can ask for, and a technology request by voice
-- (docs/work-orders/2026-12-15-more-shortcuts.md; docs/design/voice.md).
--
-- 0226 brought the first two answers (stock and a budget account). These are the questions district staff ask most,
-- each owned by the stack that holds its records and each held to the read rule those records already have (0217),
-- so a person is only ever offered an answer about records they could open on a screen:
--
--   procurement.approvals      requisitions waiting for my approval        the people check_authority says may approve
--   facilities.work_orders     how many maintenance work orders are open   Work Order staff (who read work_orders)
--   technology.tickets         how many technology tickets are open        Technology staff (who read it_tickets)
--   facilities.close_time      mean time to resolution, average close      Work Order staff
--   technology.close_time      average time to resolve a ticket            Technology staff
--   facilities.cleanliness     how clean the campuses are                  Work Order staff (who read inspections)
--   capital.contractor_pay     average days to pay a contractor            Projects and Business and Finance staff
--   finance.old_invoices       unpaid invoices more than 40 days old       Business and Finance and Projects staff
--   core.measures              my dashboard numbers (my KPIs)              anyone with a dashboard
--   people.leave_balance       how much leave I have                       every employee, for their own leave
--   core.my_requests           where my work orders and tickets stand      every employee, for their own requests
--
-- Because an answer is only offered to the people who read its records, "how many work orders" answers Maintenance
-- with maintenance work orders and Technology with technology tickets: each hears the one their department reads.
--
-- Where a measure needs a period, it is the current school year (calendar_year_for, 0161): what was completed, closed
-- or paid between the first day of the school year and today. Where no school year covers today nothing is counted,
-- and the answer says so.
--
-- And a process (0211): technology.request, a technology problem reported by voice, the twin of facilities.request.
-- Any staff member may open a ticket for themselves (create_it_ticket, 0025), so any staff member may start it.

-- ---------------------------------------------------------------- Shared wording
-- A length of time as a person says it: "5 hours", "2.4 days".
create or replace function _span_words(p_hours numeric) returns text language sql immutable set search_path = public as $$
  select case when p_hours is null then null
              when p_hours < 1 then 'under an hour'
              when p_hours < 47.5 then round(p_hours)::int || case when round(p_hours) = 1 then ' hour' else ' hours' end
              else trim_scale(round(p_hours / 24, 1))::text || ' days' end
$$;

-- "1 work order", "3 work orders".
create or replace function _n_words(p_n bigint, p_one text, p_many text) returns text language sql immutable set search_path = public as $$
  select p_n || ' ' || case when p_n = 1 then p_one else p_many end
$$;

-- "a, b and c".
create or replace function _and_list(p_parts text[]) returns text language sql immutable set search_path = public as $$
  select case coalesce(cardinality(p_parts), 0)
              when 0 then '' when 1 then p_parts[1]
              else array_to_string(p_parts[1:cardinality(p_parts) - 1], ', ') || ' and ' || p_parts[cardinality(p_parts)] end
$$;

-- The school year that covers today: {name, starts_on, ends_on}, or null.
create or replace function _answer_year() returns jsonb language sql stable set search_path = public as $$
  select calendar_year_for(current_date, current_date)
$$;

-- Staff who may ask anything at all: signed in, levels 1 to 5.
create or replace function _answer_staff() returns boolean language sql stable set search_path = public as $$
  select current_person_id() is not null and coalesce(current_level(), -1) between 1 and 5
$$;

-- ---------------------------------------------------------------- Procurement: requisitions waiting for my approval
-- The rows of needs_me() (0124) a person may approve: the same check_authority rule the Approve button runs.
create or replace function procurement_approvals_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff(); n int; total numeric; rows jsonb; names text[];
  money constant text := 'FM$999,999,990.00';
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Requisitions waiting for my approval', 'app', 'business_office', 'can', can, 'private', true,
      'say', jsonb_build_array('requisition', 'requisitions', 'approve', 'approval', 'my approval', 'need my approval', 'to approve', 'purchase requests'),
      'facts', '[]'::jsonb);
  end if;
  if not can or op <> 'answer' then return case when op = 'choices' and can then '[]'::jsonb end; end if;
  with w as (
    select n.id, n.title, q.amount, coalesce(v.name, 'no vendor') as vendor, row_number() over (order by q.amount desc, n.id) as k
      from needs_me() n join requisitions q on q.id = n.id left join records v on v.id = q.vendor
     where n.kind = 'Approve a requisition')
  select count(*), coalesce(sum(amount), 0),
         coalesce(jsonb_agg(jsonb_build_object('label', title, 'value', to_char(amount, money), 'detail', id || '. ' || vendor || '.', 'tone', 'warn')
                            order by k) filter (where k <= 12), '[]'),
         array_agg(title order by k) filter (where k <= 3)
    into n, total, rows, names from w;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', true, 'count', n, 'rows', rows,
    'link', '#/business_office/requisitions',
    'say', case when n = 0 then 'No requisitions are waiting for your approval.'
                when n = 1 then format('1 requisition is waiting for your approval: %s, for %s.', names[1], to_char(total, money))
                else format('%s requisitions are waiting for your approval, %s in all. %s: %s.', n, to_char(total, money),
                            case when n > 3 then 'The largest 3 are' else 'They are' end, _and_list(names)) end,
    'quiet', case when n = 0 then 'No requisitions are waiting for your approval.'
                  when n = 1 then format('1 requisition is waiting for your approval: %s. The amount is on your screen.', names[1])
                  else format('%s requisitions are waiting for your approval. %s: %s. The amounts are on your screen.', n,
                              case when n > 3 then 'The largest 3 are' else 'They are' end, _and_list(names)) end);
end $$;
revoke all on function procurement_approvals_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'procurement.approvals', 'procurement', 'procurement_approvals_answer(jsonb)', 'Requisitions waiting for my approval');

-- ---------------------------------------------------------------- Work Orders: how many are open
-- Open is every work order not Completed. Past deadline is the SLA rule the dashboard uses (work_order_sla, 'Breached').
create or replace function facilities_work_orders_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}');
  can boolean := _answer_staff() and app_staff('work_orders'); loc records; place text; y jsonb := _answer_year();
  n int; late int; urgent int; made int; parts text[]; rows jsonb;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Maintenance work orders', 'app', 'work_orders', 'can', can, 'private', false,
      'say', jsonb_build_array('work orders', 'maintenance work orders', 'how many work orders', 'open work orders', 'in the system', 'backlog', 'maintenance'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'location_key', 'label', 'Campus or building', 'ask', 'Which campus or building?', 'kind', 'choice', 'optional', true)));
  end if;
  if not can then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact'
      when 'location_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', r.key, 'label', r.name) order by r.name), '[]')
                                  from records r where r.kind = 'location' and exists (select 1 from work_orders w where w.location = r.id))
      else '[]'::jsonb end;
  elsif op <> 'answer' then
    return null;
  end if;
  select * into loc from records where kind = 'location' and key = f ->> 'location_key';
  place := case when loc.id is not null then ' at ' || loc.name else '' end;
  with o as (select w.status, w.priority, s.sla from work_orders w join work_order_sla s on s.work_order = w.id
              where w.status <> 'Completed' and (loc.id is null or w.location = loc.id))
  select count(*), count(*) filter (where sla = 'Breached'), count(*) filter (where priority in ('Emergency', 'High'))
    into n, late, urgent from o;
  select array_agg(c || ' ' || lower(s) order by k), coalesce(jsonb_agg(jsonb_build_object('label', s, 'value', c::text, 'detail', '', 'tone', '') order by k), '[]')
    into parts, rows
    from (select w.status as s, count(*) as c, array_position(array['Open', 'Dispatched', 'In progress', 'On hold'], w.status) as k
            from work_orders w where w.status <> 'Completed' and (loc.id is null or w.location = loc.id) group by w.status) x;
  select count(*) into made from work_orders w
   where y is not null and (w.created_at at time zone _tz())::date between (y ->> 'starts_on')::date and current_date
     and (loc.id is null or w.location = loc.id);
  rows := coalesce(rows, '[]') || jsonb_build_array(
    jsonb_build_object('label', 'Past their deadline', 'value', late::text, 'detail', 'Corrective repairs past the response time for their priority.', 'tone', case when late > 0 then 'bad' else 'ok' end),
    jsonb_build_object('label', 'Emergency and high priority', 'value', urgent::text, 'detail', '', 'tone', case when urgent > 0 then 'warn' else '' end));
  if y is not null then
    rows := rows || jsonb_build_object('label', 'Opened this school year', 'value', made::text, 'detail', 'Since ' || to_char((y ->> 'starts_on')::date, 'FMMonth FMDD, YYYY') || '.', 'tone', '');
  end if;
  f := jsonb_strip_nulls(jsonb_build_object('location_key', loc.key));
  return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows, 'link', '#/work_orders/work-orders',
    'say', case when n = 0 then format('No maintenance work orders are open%s.', place)
                else format('%s open%s: %s.', case when n = 1 then '1 maintenance work order is' else n || ' maintenance work orders are' end, place, _and_list(parts))
                     || case when late = 0 then ' None is past its deadline.' when late = 1 then ' 1 is past its deadline.' else format(' %s are past their deadline.', late) end
           end
           || case when y is null then '' else format(' %s opened this school year.', case when made = 1 then '1 was' else made || ' were' end) end);
end $$;
revoke all on function facilities_work_orders_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'facilities.work_orders', 'facilities', 'facilities_work_orders_answer(jsonb)', 'Maintenance work orders');

-- ---------------------------------------------------------------- Technology: how many tickets are open
-- Open is every ticket not Resolved or Closed. Past deadline is past its due time (set from the priority, 0025).
create or replace function technology_tickets_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}');
  can boolean := _answer_staff() and app_staff('technology'); loc records; place text; y jsonb := _answer_year();
  n int; late int; urgent int; made int; parts text[]; rows jsonb;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Technology tickets', 'app', 'technology', 'can', can, 'private', false,
      'say', jsonb_build_array('work orders', 'technology work orders', 'tickets', 'technology tickets', 'help desk', 'it tickets', 'it work orders', 'technology', 'in the system', 'backlog'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'location_key', 'label', 'Campus or building', 'ask', 'Which campus or building?', 'kind', 'choice', 'optional', true)));
  end if;
  if not can then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact'
      when 'location_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', r.key, 'label', r.name) order by r.name), '[]')
                                  from records r where r.kind = 'location' and exists (select 1 from it_tickets t where t.location = r.id))
      else '[]'::jsonb end;
  elsif op <> 'answer' then
    return null;
  end if;
  select * into loc from records where kind = 'location' and key = f ->> 'location_key';
  place := case when loc.id is not null then ' at ' || loc.name else '' end;
  select count(*), count(*) filter (where t.due_at < now()), count(*) filter (where t.priority in ('Critical', 'High'))
    into n, late, urgent
    from it_tickets t where t.status not in ('Resolved', 'Closed') and (loc.id is null or t.location = loc.id);
  select array_agg(c || ' ' || lower(s) order by k), coalesce(jsonb_agg(jsonb_build_object('label', s, 'value', c::text, 'detail', '', 'tone', '') order by k), '[]')
    into parts, rows
    from (select t.status as s, count(*) as c,
                 array_position(array['New', 'Assigned', 'In progress', 'Waiting on parts', 'Waiting on requester'], t.status) as k
            from it_tickets t where t.status not in ('Resolved', 'Closed') and (loc.id is null or t.location = loc.id) group by t.status) x;
  select count(*) into made from it_tickets t
   where y is not null and (t.created_at at time zone _tz())::date between (y ->> 'starts_on')::date and current_date
     and (loc.id is null or t.location = loc.id);
  rows := coalesce(rows, '[]') || jsonb_build_array(
    jsonb_build_object('label', 'Past their deadline', 'value', late::text, 'detail', 'Past the response time for their priority.', 'tone', case when late > 0 then 'bad' else 'ok' end),
    jsonb_build_object('label', 'Critical and high priority', 'value', urgent::text, 'detail', '', 'tone', case when urgent > 0 then 'warn' else '' end));
  if y is not null then
    rows := rows || jsonb_build_object('label', 'Opened this school year', 'value', made::text, 'detail', 'Since ' || to_char((y ->> 'starts_on')::date, 'FMMonth FMDD, YYYY') || '.', 'tone', '');
  end if;
  f := jsonb_strip_nulls(jsonb_build_object('location_key', loc.key));
  return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows, 'link', '#/technology/tickets',
    'say', case when n = 0 then format('No technology tickets are open%s.', place)
                else format('%s open%s: %s.', case when n = 1 then '1 technology ticket is' else n || ' technology tickets are' end, place, _and_list(parts))
                     || case when late = 0 then ' None is past its deadline.' when late = 1 then ' 1 is past its deadline.' else format(' %s are past their deadline.', late) end
           end
           || case when y is null then '' else format(' %s opened this school year.', case when made = 1 then '1 was' else made || ' were' end) end);
end $$;
revoke all on function technology_tickets_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'technology.tickets', 'technology', 'technology_tickets_answer(jsonb)', 'Technology tickets');

-- ---------------------------------------------------------------- Work Orders: how long work takes
-- Mean time to resolution: the average time from opening to completion of the corrective repairs (kind 'Corrective',
-- the work orders a deadline applies to) completed this school year. Average time to close: the same over every kind
-- of work order completed this school year (repairs, preventive work, inspection follow-ups, event setups).
-- Both are calendar time, as a person waiting for a repair lives it, not working hours.
create or replace function facilities_close_time_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff() and app_staff('work_orders'); y jsonb := _answer_year();
  mttr numeric; n_fix int; avg_all numeric; n_all int; met int; tracked int; rows jsonb; yname text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Time to close maintenance work orders', 'app', 'work_orders', 'can', can, 'private', false,
      'say', jsonb_build_array('mean time to resolution', 'time to resolution', 'resolution time', 'resolve', 'time to close', 'average time', 'how long', 'close a work order', 'turnaround', 'mttr'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  if y is null then
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', 0, 'rows', '[]'::jsonb,
      'link', '#/work_orders/work-orders', 'say', 'No school year covers today, so there is no time to close to count.');
  end if;
  yname := y ->> 'name';
  with c as (select w.kind, extract(epoch from w.completed_at - w.created_at) / 3600 as h, s.sla
               from work_orders w join work_order_sla s on s.work_order = w.id
              where w.status = 'Completed' and w.completed_at is not null
                and (w.completed_at at time zone _tz())::date between (y ->> 'starts_on')::date and current_date)
  select avg(h) filter (where kind = 'Corrective'), count(*) filter (where kind = 'Corrective'), avg(h), count(*),
         count(*) filter (where sla = 'Met'), count(*) filter (where sla in ('Met', 'Missed')),
         (select coalesce(jsonb_agg(jsonb_build_object('label', k.kind, 'value', _span_words(k.a), 'detail', _n_words(k.c, 'completed', 'completed') || ' this school year.', 'tone', '') order by k.c desc, k.kind), '[]')
            from (select kind, avg(h) as a, count(*) as c from c group by kind) k)
    into mttr, n_fix, avg_all, n_all, met, tracked, rows from c;
  if n_all = 0 then
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', 0, 'rows', '[]'::jsonb,
      'link', '#/work_orders/work-orders', 'say', format('No maintenance work orders have been completed in the %s school year yet.', yname));
  end if;
  rows := jsonb_build_array(
      jsonb_build_object('label', 'Mean time to resolution', 'value', coalesce(_span_words(mttr), 'None yet'),
                         'detail', 'Corrective repairs, opened to completed. ' || _n_words(n_fix, 'repair', 'repairs') || ' this school year.', 'tone', ''),
      jsonb_build_object('label', 'Average time to close', 'value', _span_words(avg_all),
                         'detail', 'Every kind of work order. ' || _n_words(n_all, 'work order', 'work orders') || ' this school year.', 'tone', ''))
    || case when tracked > 0 then jsonb_build_array(jsonb_build_object('label', 'Repairs that met their deadline', 'value', met || ' of ' || tracked, 'detail', '',
                                   'tone', case when met = tracked then 'ok' when met * 4 >= tracked * 3 then 'warn' else 'bad' end)) else '[]'::jsonb end
    || rows;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n_all, 'rows', rows, 'link', '#/work_orders/work-orders',
    'say', case when n_fix > 0
                then format('The mean time to resolution this school year is %s, across %s. ', _span_words(mttr), _n_words(n_fix, 'completed repair', 'completed repairs'))
                else 'No corrective repairs have been completed this school year. ' end
           || format('The average time to close any maintenance work order is %s, across %s.', _span_words(avg_all), _n_words(n_all, 'work order', 'work orders'))
           || case when tracked > 0 then format(' %s of %s repairs met their deadline.', met, tracked) else '' end);
end $$;
revoke all on function facilities_close_time_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'facilities.close_time', 'facilities', 'facilities_close_time_answer(jsonb)', 'Time to close maintenance work orders');

-- ---------------------------------------------------------------- Technology: how long tickets take
-- A ticket keeps one date for being done (resolved_at), so the time to resolve and the time to close are the same
-- number: opened to resolved, for tickets resolved this school year.
create or replace function technology_close_time_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff() and app_staff('technology'); y jsonb := _answer_year();
  a numeric; n int; rows jsonb;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Time to resolve technology tickets', 'app', 'technology', 'can', can, 'private', false,
      'say', jsonb_build_array('mean time to resolution', 'time to resolution', 'resolution time', 'resolve', 'time to close', 'average time', 'how long', 'close a ticket', 'turnaround', 'mttr', 'tickets', 'technology'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  if y is null then
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', 0, 'rows', '[]'::jsonb,
      'link', '#/technology/tickets', 'say', 'No school year covers today, so there is no time to resolve to count.');
  end if;
  with c as (select t.priority, extract(epoch from t.resolved_at - t.created_at) / 3600 as h from it_tickets t
              where t.resolved_at is not null and (t.resolved_at at time zone _tz())::date between (y ->> 'starts_on')::date and current_date)
  select avg(h), count(*),
         (select coalesce(jsonb_agg(jsonb_build_object('label', k.priority || ' priority', 'value', _span_words(k.a), 'detail', _n_words(k.c, 'ticket', 'tickets') || ' resolved this school year.', 'tone', '')
                   order by array_position(array['Critical', 'High', 'Medium', 'Low'], k.priority)), '[]')
            from (select priority, avg(h) as a, count(*) as c from c group by priority) k)
    into a, n, rows from c;
  if n = 0 then
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', 0, 'rows', '[]'::jsonb,
      'link', '#/technology/tickets', 'say', format('No technology tickets have been resolved in the %s school year yet.', y ->> 'name'));
  end if;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'link', '#/technology/tickets',
    'rows', jsonb_build_array(jsonb_build_object('label', 'Average time to resolve', 'value', _span_words(a),
                              'detail', 'Opened to resolved. ' || _n_words(n, 'ticket', 'tickets') || ' this school year.', 'tone', '')) || rows,
    'say', format('Technology tickets took %s on average to resolve this school year, across %s.', _span_words(a), _n_words(n, 'resolved ticket', 'resolved tickets')));
end $$;
revoke all on function technology_close_time_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'technology.close_time', 'technology', 'technology_close_time_answer(jsonb)', 'Time to resolve technology tickets');

-- ---------------------------------------------------------------- Work Orders: how clean the campuses are
-- Clean is what the custodial walkthroughs found: the share of inspections on a 'Custodial' checklist that passed this
-- school year, by campus, beside the custodial work orders still open there. A district with no custodial checklist,
-- or none recorded yet, hears that, and the open custodial work.
create or replace function facilities_cleanliness_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff() and app_staff('work_orders'); y jsonb := _answer_year();
  camp jsonb; n_insp int; n_pass int; n_wo int; low record; most record; rows jsonb; say text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'How clean the campuses are', 'app', 'work_orders', 'can', can, 'private', false,
      'say', jsonb_build_array('clean', 'cleanliness', 'custodial', 'custodians', 'janitorial', 'dirty', 'walkthrough', 'walkthroughs'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  with i as (select p.location, i.status from inspections i join inspection_points p on p.id = i.point
               join inspection_templates t on t.id = p.template
              where t.category = 'Custodial' and y is not null
                and (i.performed_at at time zone _tz())::date between (y ->> 'starts_on')::date and current_date),
       w as (select w.location from work_orders w where w.category = 'Custodial' and w.status <> 'Completed')
  select coalesce(jsonb_agg(jsonb_build_object('name', r.name,
           'insp', (select count(*) from i where i.location = r.id),
           'pass', (select count(*) from i where i.location = r.id and i.status = 'Pass'),
           'wo', (select count(*) from w where w.location = r.id))), '[]')
    into camp
    from records r where r.kind = 'location' and (exists (select 1 from i where i.location = r.id) or exists (select 1 from w where w.location = r.id));
  select coalesce(sum(insp), 0), coalesce(sum(pass), 0), coalesce(sum(wo), 0),
         coalesce(jsonb_agg(jsonb_build_object('label', name,
           'value', case when insp = 0 then 'No walkthroughs' else round(100.0 * pass / insp) || '% passed' end,
           'detail', concat_ws(' ', case when insp > 0 then pass || ' of ' || _n_words(insp, 'walkthrough', 'walkthroughs') || ' passed.' end,
                               _n_words(wo, 'custodial work order', 'custodial work orders') || ' open.'),
           'tone', case when insp = 0 then '' when pass * 10 >= insp * 9 then 'ok' when pass * 4 >= insp * 3 then 'warn' else 'bad' end)
           order by case when insp = 0 then 1 else 0 end, pass::numeric / nullif(insp, 0), wo desc, name), '[]')
    into n_insp, n_pass, n_wo, rows
    from jsonb_to_recordset(camp) as c (name text, insp int, pass int, wo int);
  select * into low from jsonb_to_recordset(camp) as c (name text, insp int, pass int, wo int)
   where insp > 0 and pass < insp order by pass::numeric / insp, name limit 1;
  select * into most from jsonb_to_recordset(camp) as c (name text, insp int, pass int, wo int)
   where wo > 0 order by wo desc, name limit 1;
  say := case when y is null then 'No school year covers today, so no walkthroughs are counted.'
              when n_insp = 0 then 'No custodial walkthroughs are recorded this school year.'
              else format('Custodial walkthroughs passed %s of %s times this school year, %s%%.', n_pass, n_insp, round(100.0 * n_pass / n_insp))
                   || case when low.name is not null and (select count(*) from jsonb_to_recordset(camp) as c (insp int) where insp > 0) > 1
                           then format(' The lowest is %s, %s of %s.', low.name, low.pass, low.insp) else '' end end
         || case when n_wo = 0 then ' No custodial work orders are open.'
                 when n_wo = 1 then format(' 1 custodial work order is open, at %s.', most.name)
                 else format(' %s custodial work orders are open, the most at %s, %s.', n_wo, most.name, most.wo) end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n_insp, 'rows', rows,
    'link', case when n_insp > 0 then '#/work_orders/inspections' else '#/work_orders/work-orders' end, 'say', say);
end $$;
revoke all on function facilities_cleanliness_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'facilities.cleanliness', 'facilities', 'facilities_cleanliness_answer(jsonb)', 'How clean the campuses are');

-- ---------------------------------------------------------------- Projects: how long contractors wait to be paid
-- From the day a contractor submits a pay application to the day the district issues the payment on its invoice, for
-- pay applications paid this school year, against the district's prompt-payment day (prompt_pay_days, the same setting
-- the Accounts payable to-dos use). Pay applications approved or certified and not yet paid are counted as waiting.
create or replace function capital_contractor_pay_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff() and app_staff('projects', 'business_office'); y jsonb := _answer_year();
  pp int := coalesce(setting_num('prompt_pay_days'), 30)::int; a numeric; n int; late int; wait int; oldest int; rows jsonb; say text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Time to pay contractors', 'app', 'projects', 'can', can, 'private', false,
      'say', jsonb_build_array('contractor', 'contractors', 'pay my contractors', 'pay application', 'pay applications', 'pay apps', 'time to pay', 'prompt pay', 'how long to pay'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  with p as (select pa.id, pa.status, (pa.submitted_at at time zone _tz())::date as sub, v.name as vendor,
                    (select min(m.paid_on) from payments m where m.invoice = pa.invoice and m.status = 'Issued') as paid_on
               from pay_apps pa join construction_contracts c on c.id = pa.cc left join records v on v.id = c.vendor
              where pa.submitted_at is not null),
       d as (select vendor, paid_on - sub as days from p
              where y is not null and paid_on between (y ->> 'starts_on')::date and current_date)
  select (select avg(days) from d), (select count(*) from d), (select count(*) from d where days > pp),
         (select count(*) from p where paid_on is null and status in ('Submitted', 'Certified', 'Approved')),
         (select max(current_date - sub) from p where paid_on is null and status in ('Submitted', 'Certified', 'Approved')),
         (select coalesce(jsonb_agg(jsonb_build_object('label', coalesce(vendor, 'Contractor'), 'value', trim_scale(round(da, 1)) || ' days',
                    'detail', _n_words(c, 'pay application', 'pay applications') || ' paid this school year.',
                    'tone', case when mx > pp then 'bad' else 'ok' end) order by da desc, vendor), '[]')
            from (select vendor, avg(days) as da, max(days) as mx, count(*) as c from d group by vendor) x)
    into a, n, late, wait, oldest, rows;
  say := case when y is null then 'No school year covers today, so no payments are counted.'
              when n = 0 then 'No contractor pay applications have been paid this school year yet.'
              else format('This school year the district paid contractors %s days on average after they submitted a pay application, across %s.',
                          trim_scale(round(a, 1)), _n_words(n, 'paid pay application', 'paid pay applications'))
                   || case when late = 0 then format(' None was later than the district''s %s-day prompt-payment day.', pp)
                           when late = 1 then format(' 1 was later than the district''s %s-day prompt-payment day.', pp)
                           else format(' %s were later than the district''s %s-day prompt-payment day.', late, pp) end end
         || case when wait = 0 then ''
                 when wait = 1 then format(' 1 pay application is waiting to be paid, submitted %s.', _n_words(oldest, 'day ago', 'days ago'))
                 else format(' %s pay applications are waiting to be paid, the oldest submitted %s.', wait, _n_words(oldest, 'day ago', 'days ago')) end;
  rows := case when n > 0 then jsonb_build_array(jsonb_build_object('label', 'Average days to pay', 'value', trim_scale(round(a, 1))::text,
                 'detail', format('Submitted to paid. The district''s prompt-payment day is %s days.', pp), 'tone', case when late > 0 then 'warn' else 'ok' end))
               else '[]'::jsonb end
          || coalesce(rows, '[]')
          || case when wait > 0 then jsonb_build_array(jsonb_build_object('label', 'Waiting to be paid', 'value', wait::text,
                   'detail', 'The oldest was submitted ' || _n_words(oldest, 'day ago.', 'days ago.'), 'tone', case when oldest > pp then 'bad' else '' end))
                  else '[]'::jsonb end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows,
    'link', '#/projects/pay-applications', 'say', ltrim(say));
end $$;
revoke all on function capital_contractor_pay_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'capital.contractor_pay', 'capital', 'capital_contractor_pay_answer(jsonb)', 'Time to pay contractors');

-- ---------------------------------------------------------------- Finance: unpaid invoices older than N days
-- Unpaid is every invoice not Paid. Its age is counted from the invoice date, the vendor's own date on it. The person
-- may name the number of days ("over 60 days"); 40 when they do not.
create or replace function finance_old_invoices_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}');
  can boolean := _answer_staff() and app_staff('business_office', 'projects');
  days int; n int; total numeric; rows jsonb; first record; money constant text := 'FM$999,999,990.00';
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Unpaid invoices over 40 days old', 'app', 'business_office', 'can', can, 'private', true,
      'say', jsonb_build_array('invoice', 'invoices', 'days old', 'old invoices', 'unpaid', 'past due', 'overdue', 'aging', 'over 40 days'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'days', 'label', 'Older than (days)', 'ask', 'Older than how many days?', 'kind', 'text', 'optional', true)));
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  days := coalesce(nullif(substring(f ->> 'days' from '([0-9]{1,3})'), '')::int, 40);
  if days < 1 or days > 365 then days := 40; end if;
  with o as (select i.id, i.invoice_no, i.status, coalesce(i.pay_amount, i.amount) as amt, current_date - i.invoice_date as age, v.name as vendor,
                    row_number() over (order by i.invoice_date, i.id) as k
               from invoices i join records v on v.id = i.vendor
              where i.status <> 'Paid' and current_date - i.invoice_date > days)
  select count(*), coalesce(sum(amt), 0),
         coalesce(jsonb_agg(jsonb_build_object('label', vendor || ' invoice ' || invoice_no, 'value', to_char(amt, money),
                    'detail', age || ' days old. ' || status || '.', 'tone', case when age > 60 then 'bad' else 'warn' end) order by k) filter (where k <= 12), '[]')
    into n, total, rows from o;
  select v.name as vendor, i.invoice_no, current_date - i.invoice_date as age into first
    from invoices i join records v on v.id = i.vendor
   where i.status <> 'Paid' and current_date - i.invoice_date > days order by i.invoice_date, i.id limit 1;
  return jsonb_build_object('facts', jsonb_build_object('days', days::text), 'missing', '[]'::jsonb, 'private', true, 'count', n, 'rows', rows,
    'link', '#/business_office/accounts-payable',
    'say', case when n = 0 then format('No unpaid invoices are more than %s days old.', days)
                else format('%s more than %s days old, %s in all. The oldest is %s invoice %s, %s days old.',
                            case when n = 1 then '1 unpaid invoice is' else n || ' unpaid invoices are' end, days, to_char(total, money),
                            first.vendor, first.invoice_no, first.age) end,
    'quiet', case when n = 0 then format('No unpaid invoices are more than %s days old.', days)
                  else format('%s more than %s days old. The oldest is %s invoice %s, %s days old. The amounts are on your screen.',
                              case when n = 1 then '1 unpaid invoice is' else n || ' unpaid invoices are' end, days, first.vendor, first.invoice_no, first.age) end);
end $$;
revoke all on function finance_old_invoices_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'finance.old_invoices', 'finance', 'finance_old_invoices_answer(jsonb)', 'Unpaid invoices over 40 days old');

-- ---------------------------------------------------------------- Core: my dashboard numbers
-- The measures the person's Home screen shows (my_measures, 0209), read out. Nothing is counted here.
create or replace function core_measures_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff(); m jsonb; n int; rows jsonb; said text[]; quiet text[]; money boolean;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'My dashboard numbers', 'app', 'core', 'can', can, 'private', true,
      'say', jsonb_build_array('kpi', 'kpis', 'my kpis', 'measures', 'my measures', 'dashboard', 'my numbers', 'metrics', 'scorecard', 'how are we doing'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  m := my_measures();
  if not coalesce((m ->> 'allowed')::boolean, false) then
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', 0, 'rows', '[]'::jsonb,
      'link', '#/', 'say', coalesce(m ->> 'reason', 'Your dashboard is not available.'));
  end if;
  select count(*),
         coalesce(jsonb_agg(jsonb_build_object('label', x ->> 'label', 'value', x ->> 'value', 'detail', coalesce(x ->> 'group', ''), 'tone', coalesce(x ->> 'tone', ''))), '[]'),
         array_agg((x ->> 'label') || ', ' || (x ->> 'value')),
         array_agg((x ->> 'label') || case when (x ->> 'value') ~ '\$' then ', on your screen' else ', ' || (x ->> 'value') end),
         coalesce(bool_or((x ->> 'value') ~ '\$'), false)
    into n, rows, said, quiet, money
    from jsonb_array_elements(m -> 'items') x where coalesce((x ->> 'shown')::boolean, false);
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', money, 'count', n, 'rows', rows, 'link', '#/',
    'say', case when n = 0 then 'Your dashboard has no measures yet. Choose them on the Home screen in K12 Stack.'
                else format('Your dashboard shows %s. %s.', _n_words(n, 'measure', 'measures'), array_to_string(said, '. ')) end)
    || case when money then jsonb_build_object('quiet', format('Your dashboard shows %s. %s.', _n_words(n, 'measure', 'measures'), array_to_string(quiet, '. ')))
            else '{}'::jsonb end;
end $$;
revoke all on function core_measures_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'core.measures', 'core', 'core_measures_answer(jsonb)', 'My dashboard numbers');

-- ---------------------------------------------------------------- Human Resource: how much leave I have
-- The person's own balances, by leave_balance (0019), for the kinds of leave that keep a balance.
create or replace function people_leave_balance_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff(); me uuid := current_person_id(); n int; rows jsonb; parts text[];
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'My leave balance', 'app', 'hr', 'can', can, 'private', false,
      'say', jsonb_build_array('leave', 'leave balance', 'sick days', 'sick leave', 'personal days', 'personal leave', 'vacation days', 'days off', 'time off left'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  with b as (select t.name, t.sort, leave_balance(me, t.id) as bal, case t.counts when 'workdays' then 'day' when 'calendar_days' then 'day' when 'hours' then 'hour' else 'day' end as unit
               from leave_types t
              where t.balance and t.active and exists (select 1 from leave_ledger l where l.person = me and l.leave_type = t.id))
  select count(*),
         coalesce(jsonb_agg(jsonb_build_object('label', name, 'value', trim_scale(bal) || ' ' || unit || case when bal = 1 then '' else 's' end,
                    'detail', '', 'tone', case when bal <= 0 then 'warn' else '' end) order by sort), '[]'),
         array_agg(trim_scale(bal) || ' ' || unit || case when bal = 1 then '' else 's' end || ' of ' || name order by sort)
    into n, rows, parts from b;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows, 'link', '#/hr/my-hr',
    'say', case when n = 0 then 'No leave balance is on file for you yet.' else format('You have %s.', _and_list(parts)) end);
end $$;
revoke all on function people_leave_balance_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'people.leave_balance', 'people', 'people_leave_balance_answer(jsonb)', 'My leave balance');

-- ---------------------------------------------------------------- Core: where my requests stand
-- The work orders this person submitted and the technology tickets they asked for, still open.
create or replace function core_my_requests_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff(); me uuid := current_person_id(); n int; n_wo int; rows jsonb; parts text[];
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Where my requests stand', 'app', 'core', 'can', can, 'private', false,
      'say', jsonb_build_array('my requests', 'my work order', 'my work orders', 'my ticket', 'my tickets', 'status of my', 'where is my', 'what happened to my', 'did anyone fix'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  with r as (
    select w.id, w.title, w.status, w.created_at, 'Work order' as kind, (select l.name from records l where l.id = w.location) as place
      from work_orders w where w.created_by = me and w.status <> 'Completed'
    union all
    select t.id, t.title, t.status, t.created_at, 'Technology ticket', (select l.name from records l where l.id = t.location)
      from it_tickets t where (t.requester_person = me or t.created_by = me) and t.status not in ('Resolved', 'Closed')),
       o as (select r.*, row_number() over (order by created_at desc, id) as k from r)
  select count(*), count(*) filter (where kind = 'Work order'),
         coalesce(jsonb_agg(jsonb_build_object('label', id || ': ' || title, 'value', status,
                    'detail', concat_ws('. ', kind, place, 'Sent ' || to_char(created_at at time zone _tz(), 'FMMon FMDD')) || '.', 'tone', '') order by k) filter (where k <= 12), '[]'),
         array_agg(format('%s, %s, is %s', id, title, lower(status)) order by k) filter (where k <= 3)
    into n, n_wo, rows, parts from o;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows,
    'link', case when n > 0 and n_wo = 0 then '#/technology/tickets' else '#/work_orders/requests' end,
    'say', case when n = 0 then 'You have no open work orders or technology tickets.'
                else format('You have %s. %s.', _n_words(n, 'open request', 'open requests'), array_to_string(parts, '. '))
                     || case when n > 3 then format(' %s more are on the card.', n - 3) else '' end end);
end $$;
revoke all on function core_my_requests_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'core.my_requests', 'core', 'core_my_requests_answer(jsonb)', 'Where my requests stand');

-- ---------------------------------------------------------------- Technology: report a technology problem
-- The twin of facilities.request (0211). Any staff member may open a ticket for themselves (create_it_ticket, 0025):
-- the ticket is theirs, unassigned, for the help desk to dispatch.
create or replace function technology_request_process(p_args jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); me uuid := current_person_id();
  loc records; miss text[] := '{}'; reasons jsonb; dup record; cat text; pri text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Report a technology problem', 'app', 'technology',
      'can', _answer_staff(),
      'say', jsonb_build_array('technology', 'technology work order', 'it work order', 'ticket', 'help desk', 'computer', 'laptop', 'chromebook',
                               'printer', 'projector', 'wifi', 'internet', 'password', 'log in', 'email', 'smart board'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'title', 'label', 'Problem', 'ask', 'What is the problem?', 'kind', 'text'),
        jsonb_build_object('key', 'location_key', 'label', 'Campus or building', 'ask', 'Which campus or building is it in?', 'kind', 'choice'),
        jsonb_build_object('key', 'room', 'label', 'Room or area', 'ask', 'Which room or area?', 'kind', 'text'),
        jsonb_build_object('key', 'category', 'label', 'Kind of problem', 'ask', 'What kind of problem is it?', 'kind', 'choice', 'optional', true),
        jsonb_build_object('key', 'priority', 'label', 'Priority', 'ask', 'How urgent is it?', 'kind', 'choice', 'optional', true)));
  elsif op = 'choices' then
    return case p_args ->> 'fact'
      when 'location_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', name) order by name), '[]') from records where kind = 'location')
      when 'category' then (select coalesce(jsonb_agg(jsonb_build_object('value', c, 'label', c)), '[]') from settings, jsonb_array_elements_text(value) c where key = 'it_categories')
      when 'priority' then '[{"value":"Low","label":"Low"},{"value":"Medium","label":"Medium"},{"value":"High","label":"High"},{"value":"Critical","label":"Critical"}]'::jsonb
      else '[]'::jsonb end;
  end if;
  select * into loc from records where kind = 'location' and key = f ->> 'location_key';
  cat := (select c from settings, jsonb_array_elements_text(value) c where key = 'it_categories' and c = f ->> 'category');
  pri := case when f ->> 'priority' in ('Low', 'Medium', 'High', 'Critical') then f ->> 'priority' else 'Medium' end;
  if nullif(trim(f ->> 'title'), '') is null then miss := miss || 'title'::text; end if;
  if loc.id is null then miss := miss || 'location_key'::text; end if;
  if nullif(trim(f ->> 'room'), '') is null then miss := miss || 'room'::text; end if;
  f := jsonb_strip_nulls(jsonb_build_object('title', left(trim(f ->> 'title'), 120), 'location_key', loc.key, 'room', left(trim(f ->> 'room'), 80), 'category', cat, 'priority', pri));
  if op = 'preview' then
    select t.id, t.title into dup from it_tickets t
     where t.location = loc.id and t.status not in ('Resolved', 'Closed') and t.created_at > now() - interval '7 days'
       and (t.requester_person = me or t.created_by = me) and (cat is null or t.category is not distinct from cat)
     order by t.created_at desc limit 1;
    reasons := jsonb_build_array(
      case when loc.id is not null and not ('room' = any (miss)) then jsonb_build_object('name', 'Where it is', 'ok', true, 'text', loc.name || ', ' || (f ->> 'room') || '.')
           when loc.id is not null then jsonb_build_object('name', 'Where it is', 'ok', null, 'text', loc.name || ', with no room or area.', 'fix', 'Add the room so the technician can find it.')
           else jsonb_build_object('name', 'Where it is', 'ok', false, 'text', 'No campus or building chosen.', 'fix', 'Choose the campus or building.') end,
      case when 'title' = any (miss) then jsonb_build_object('name', 'The problem', 'ok', false, 'text', 'Nothing describes the problem yet.', 'fix', 'Say what is wrong in a few words.')
           else jsonb_build_object('name', 'The problem', 'ok', true, 'text', (f ->> 'title') || case when cat is null then '.' else '. Kind of problem: ' || cat || '.' end) end,
      case when dup.id is null then jsonb_build_object('name', 'Already reported', 'ok', true, 'text', 'You have no open ticket like this at that building from the last 7 days.')
           else jsonb_build_object('name', 'Already reported', 'ok', null, 'text', format('Your ticket %s is already open there: %s.', dup.id, dup.title),
                  'fix', 'If it is the same problem, do not send another. If it is a different one, go ahead.') end);
    return jsonb_build_object('facts', f, 'missing', to_jsonb(miss),
      'review', jsonb_build_object('facts', jsonb_build_array(jsonb_build_array('Priority', pri)),
                                   'rec', _review_rec(reasons, 'Ready to send', 'Review, then send', 'Not ready to send')));
  elsif op = 'submit' then
    if cardinality(miss) > 0 then
      return jsonb_build_object('allowed', false, 'reason', 'Say what the problem is and where it is first.');
    end if;
    return create_it_ticket(f ->> 'title', nullif(trim(p_args ->> 'said'), ''), coalesce(cat, 'Device'), pri, loc.key, f ->> 'room',
                            null, null, 'Assistant', null) || jsonb_build_object('status', 'New');
  end if;
  return null;
end $$;
revoke all on function technology_request_process(jsonb) from public, anon, authenticated;
select _register_provider('process', 'technology.request', 'technology', 'technology_request_process(jsonb)', 'Report a technology problem');

comment on function _span_words(numeric) is 'A length of time in hours, said the way a person says it: "5 hours", "2.4 days" (0228).';

select _hand_functions_to_app();
