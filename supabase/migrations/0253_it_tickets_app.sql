-- IT tickets on the iPhone (Technology Stack). Until now a ticket on the phone's to-do list only offered
-- "Finish in K12 Stack", because the phone had no way to read one. These two functions give the phone the same facts
-- and the same actions the Technology Stack's own ticket screen has (app/pages/it.js), without the phone reading any
-- table:
--   my_it_tickets()        my tickets (open ones by deadline, then the ones I resolved this week) and, for whoever
--                          may assign, the open tickets nobody has yet
--   it_ticket_card(p_id)   one ticket: its facts, response deadline, job cost, time and supplies, who is on it and
--                          what comes next, and what this person may do
-- The changes themselves still go through the stack's own functions, with their own checks: update_it_ticket (0025),
-- start_it_timer, stop_it_timer, log_it_time and use_it_supply.
--
-- Who may read a ticket is the same rule it_tickets' own policy uses (it_tickets_staff, 0217): Technology staff,
-- whoever asked for it or opened it, whoever it is assigned to, and anyone who reads everything. A requester sees
-- their ticket and who has it, with no actions. Supply names, counts and costs are the department's own; no student
-- or family information is on a ticket card.

-- What may a person do on this ticket? The same capability checks update_it_ticket and the timer functions make.
create or replace function _it_ticket_json(t it_tickets, me uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', t.id, 'title', t.title, 'detail', coalesce(t.detail, ''), 'room', coalesce(t.room, ''),
    'category', coalesce(t.category, ''), 'priority', t.priority, 'status', t.status,
    'requester', coalesce(t.requester, ''), 'channel', coalesce(t.channel, ''),
    'note', coalesce(t.note, ''), 'resolution', coalesce(t.resolution, ''),
    'created_at', t.created_at, 'due_at', t.due_at, 'resolved_at', t.resolved_at,
    'sla', s.sla, 'hours_left', s.hours_left,
    'campus', case when l.id is null then null else jsonb_build_object('key', l.key, 'name', l.name,
                'lat', (l.data ->> 'lat')::numeric, 'lng', (l.data ->> 'lng')::numeric, 'address', l.data ->> 'address') end,
    'device', case when d.id is null then null else jsonb_build_object('key', d.key, 'name', coalesce(d.data ->> 'model', d.name)) end,
    'assigned_to', t.assigned_to, 'assignee', (select p.full_name from people p where p.id = t.assigned_to),
    'mine', coalesce(t.assigned_to = me, false))
  from (select 1) one
  left join records l on l.id = t.location
  left join records d on d.id = t.device
  left join it_ticket_sla s on s.ticket = t.id
$$;
revoke all on function _it_ticket_json(it_tickets, uuid) from public, anon, authenticated;

-- May this person read this ticket? it_tickets_staff (0217), said once for the definer functions below.
create or replace function _it_ticket_visible(t it_tickets, me uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select t.org_id = current_org() and (
           reads_all()
        or (coalesce(current_level(), 6) between 1 and 5
            and (app_staff('technology') or t.requester_person = me or t.created_by = me or t.assigned_to = me)))
$$;
revoke all on function _it_ticket_visible(it_tickets, uuid) from public, anon, authenticated;

-- Who a ticket can go to: the people update_it_ticket accepts (they can work tickets), with how many each has open.
create or replace function _it_team() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'name', x.full_name, 'title', x.title, 'open', x.open_n)
                            order by x.full_name), '[]')
    from (select distinct p.id, p.full_name, coalesce(p.title, '') as title,
                 (select count(*) from it_tickets o where o.assigned_to = p.id and o.status not in ('Resolved', 'Closed')) as open_n
            from people p join role_assignments a on a.person_id = p.id and assignment_active(a)
                          and a.department_id = any (app_departments('technology'))
           where p.active and p.level between 1 and 5 and has_capability(p.id, 'technology.ticket.work')) x
$$;
revoke all on function _it_team() from public, anon, authenticated;

-- Who is on first, in a sentence: what happens next on this ticket and whose move it is.
create or replace function _it_ticket_next(t it_tickets, me uuid, may_assign boolean) returns jsonb
language sql stable security definer set search_path = public as $$
  select case
    when t.status = 'Closed' then jsonb_build_object('who', '', 'mine', false, 'text', 'Closed. Nothing more to do.')
    when t.status = 'Resolved' then jsonb_build_object('who', coalesce(t.requester, ''), 'mine', false,
         'text', 'Resolved. It closes once the requester has what they need.')
    when t.assigned_to is null then jsonb_build_object('who', 'IT dispatch', 'mine', may_assign,
         'text', case when may_assign then 'Nobody has it yet. Assign it, or take it yourself.'
                      else 'Waiting for IT dispatch to assign it to a technician.' end)
    when t.status = 'Waiting on parts' then jsonb_build_object('who', 'Parts', 'mine', t.assigned_to = me,
         'text', 'Waiting on parts. Once they arrive, ' || case when t.assigned_to = me then 'start the timer and finish it.'
                                                              else (select p.full_name from people p where p.id = t.assigned_to) || ' finishes it.' end)
    when t.status = 'Waiting on requester' then jsonb_build_object('who', coalesce(t.requester, 'The requester'), 'mine', false,
         'text', 'Waiting on ' || coalesce(nullif(t.requester, ''), 'the requester') || '. Add a note when they answer.')
    when t.assigned_to = me and t.status in ('New', 'Assigned') then jsonb_build_object('who', 'You', 'mine', true,
         'text', 'It''s yours. Start the timer when you begin, and it moves to In progress.')
    when t.assigned_to = me then jsonb_build_object('who', 'You', 'mine', true,
         'text', 'You''re working it. When it''s fixed, resolve it with a note saying what fixed it.')
    else jsonb_build_object('who', (select p.full_name from people p where p.id = t.assigned_to), 'mine', false,
         'text', (select p.full_name from people p where p.id = t.assigned_to) || ' has it. ' ||
                 case when t.status in ('New', 'Assigned') then 'Work hasn''t started yet.' else 'Work is under way.' end)
  end
$$;
revoke all on function _it_ticket_next(it_tickets, uuid, boolean) from public, anon, authenticated;

-- The phone's ticket list. Mine first (by deadline), then, for whoever may assign, the open ones nobody has.
-- Tickets I resolved this week stay on my list, so a technician can see what they just finished.
create or replace function my_it_tickets() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); assigner boolean; worker boolean;
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see your tickets.');
  end if;
  if not exists (select 1 from org_stacks o where o.org_id = current_org() and o.stack_id = 'technology') then
    return jsonb_build_object('allowed', false, 'reason', 'Your district does not use the Technology Stack.');
  end if;
  assigner := has_capability(me, 'technology.ticket.assign');
  worker := has_capability(me, 'technology.ticket.work');
  if not (assigner or worker or exists (select 1 from it_tickets t where t.assigned_to = me)) then
    return jsonb_build_object('allowed', false, 'reason', 'Technology tickets are for the Technology department.');
  end if;
  return jsonb_build_object('allowed', true, 'may_assign', assigner,
    'mine', (select coalesce(jsonb_agg(_it_ticket_json(t, me)
                      order by (t.status in ('Resolved', 'Closed')), t.due_at nulls last, t.id), '[]')
               from it_tickets t
              where t.org_id = current_org() and t.assigned_to = me
                and (t.status not in ('Resolved', 'Closed') or t.resolved_at > now() - interval '7 days')),
    'waiting', case when assigner then (select coalesce(jsonb_agg(_it_ticket_json(t, me) order by t.due_at nulls last, t.id), '[]')
                                          from it_tickets t
                                         where t.org_id = current_org() and t.assigned_to is null
                                           and t.status not in ('Resolved', 'Closed'))
                    else '[]'::jsonb end);
end $$;
grant execute on function my_it_tickets() to authenticated;
revoke execute on function my_it_tickets() from public, anon;

-- One ticket, with what a technician needs at the job and what a dispatcher needs to assign it.
create or replace function it_ticket_card(p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); t it_tickets; open boolean;
  may_work boolean; may_close boolean; may_assign boolean; may_supply boolean; rec jsonb;
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see tickets.');
  end if;
  select * into t from it_tickets where id = p_id and org_id = current_org();
  if not found or not _it_ticket_visible(t, me) then
    return jsonb_build_object('allowed', false, 'reason', 'No ticket ' || coalesce(p_id, '') || ' that you can see.');
  end if;
  open := t.status not in ('Resolved', 'Closed');
  may_work := open and has_capability(me, 'technology.ticket.work');
  may_close := open and has_capability(me, 'technology.ticket.close');
  may_assign := open and has_capability(me, 'technology.ticket.assign');
  may_supply := open and has_capability(me, 'technology.supply.use');
  if may_assign and t.assigned_to is null then
    begin
      rec := recommend_assignee(t.id);
    exception when others then
      rec := null;
    end;
  end if;
  return jsonb_build_object('allowed', true) || _it_ticket_json(t, me) || jsonb_build_object(
    'next', _it_ticket_next(t, me, may_assign),
    'cost', (select jsonb_build_object('minutes', coalesce(c.minutes, 0), 'labor', coalesce(c.labor_cost, 0),
                                       'supplies', coalesce(c.supply_cost, 0))
               from it_ticket_costs c where c.ticket = t.id),
    'time', (select coalesce(jsonb_agg(jsonb_build_object('who', p.full_name, 'mine', e.person_id = me,
                                                          'started_at', e.started_at, 'minutes', e.minutes,
                                                          'running', e.ended_at is null, 'note', coalesce(e.note, ''))
                                       order by e.started_at), '[]')
               from it_time_entries e left join people p on p.id = e.person_id where e.ticket = t.id),
    'timer_running', exists (select 1 from it_time_entries e where e.ticket = t.id and e.person_id = me and e.ended_at is null),
    'supplies', (select coalesce(jsonb_agg(jsonb_build_object('name', i.name, 'qty', s.qty, 'cost', s.qty * s.unit_cost,
                                                              'who', p.full_name, 'at', s.used_at) order by s.used_at), '[]')
                   from it_ticket_supplies s join records i on i.id = s.item left join people p on p.id = s.used_by
                  where s.ticket = t.id),
    -- use_it_supply takes from whichever stock location has the most, so that is the count shown.
    'stock', case when may_supply then
               (select coalesce(jsonb_agg(jsonb_build_object('item', x.key, 'name', x.name, 'on_hand', x.on_hand) order by x.name), '[]')
                  from (select i.key, i.name, max(v.on_hand) as on_hand
                          from inventory v join records i on i.id = v.item
                         where v.org_id = current_org()
                           and exists (select 1 from inventory d join records dl on dl.id = d.location
                                        where d.item = v.item and dl.key = 'IT-DEPOT')
                         group by i.key, i.name having max(v.on_hand) > 0) x)
             else '[]'::jsonb end,
    -- The statuses update_it_ticket takes from this person: Resolved needs the close capability, and Closed is the
    -- web's to set.
    'statuses', case when may_work or may_close then
                  (select coalesce(jsonb_agg(s order by k), '[]')
                     from unnest(array['New', 'Assigned', 'In progress', 'Waiting on parts', 'Waiting on requester', 'Resolved'])
                          with ordinality as u(s, k)
                    where (s <> 'Resolved' and may_work) or (s = 'Resolved' and may_close) or s = t.status)
                else '[]'::jsonb end,
    'priorities', case when may_assign then '["Critical", "High", "Medium", "Low"]'::jsonb else '[]'::jsonb end,
    'may_work', may_work, 'may_close', may_close, 'may_assign', may_assign, 'may_use_supplies', may_supply,
    'may_take', open and not may_assign and has_capability(me, 'technology.ticket.work') and t.assigned_to is distinct from me,
    -- Taking it is update_it_ticket with the person's own id, so the phone is told that id (its own, no one else's).
    'my_id', case when open and has_capability(me, 'technology.ticket.work') then me end,
    'team', case when may_assign then _it_team() else '[]'::jsonb end,
    'recommendation', rec);
end $$;
grant execute on function it_ticket_card(text) to authenticated;
revoke execute on function it_ticket_card(text) from public, anon;

select _hand_functions_to_app();
