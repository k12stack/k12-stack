-- 0298: the Information Technology Stack's screens on the phone (batch 6 of the native rebuild plan, 2026-12-22).
-- Overview, Equipment, Supplies, Replacement plan, Purchasing, Network, Cybersecurity, Team and Automations, each
-- rebuilt for the phone. Tickets and My work were already on the phone through the app's own ticket screens (0253).
--
-- Most of the website's screens already read server functions, and the phone calls those same ones: equipment_search,
-- recommend_supply_actions, replacement_forecast, the network command center (net_overview, net_search, net_ups_list,
-- net_node, net_discovery_state, net_discovered_list), cyber_overview, cyber_audit_run, team_locations and
-- capability_matrix. Each already returns only what the person may see on the website.
--
-- What the website reads straight from tables, the phone can't. So six readers here return the same rows the
-- website's row security gives the same person, and nothing more: the Overview's counts and lists, the supplies used
-- on tickets, the replacement plans and their lines, the department's purchases, the team and its access, and the
-- automations with how often each ran. Each is shown to the same people as the website's menu (0281) and checks again.
--
-- Every change goes through the function the website calls for that screen, which checks again who may: a new
-- ticket, adding a device, requesting a restock and adjusting stock, building, adopting and archiving a replacement
-- plan, receiving an order, acknowledging a network alert, opening a ticket for it, maintenance mode, discovery's
-- ranges, collectors and review, every cybersecurity record, and a person's access in the department.
--
-- Department purchases (Thomas, Dec 19: "Approval from the department should be face ID"): the IT Director's approval
-- of a department purchase joins Waiting on you here (technology.requisitions), with the stack's own checks on the
-- decision card. Approving it takes Face ID on the phone, through the same signed challenge as every other department
-- approval (0273); returning it does not move money and needs no Face ID. Finance's approval was already there
-- (finance.needs_me, Face ID). Kept on the website on purpose: marking an order as placed with the vendor, which
-- releases the order, and making a collector's one-time setup code, which is a secret shown once.
--
-- Nothing here goes to Siri, Spotlight, a widget or a notification: devices assigned to people, the team's locations
-- and the cybersecurity records stay on these screens.

-- ------------------------------------------------------------------------------------------------ shared pieces
-- Where a department purchase stands, as the website's Purchasing screen works it out.
create or replace function _te_app_stage(q requisitions, p purchase_orders) returns text
language sql immutable set search_path = public as $$
  select case
    when q.status = 'Awaiting department approval' then 'department'
    when q.status = 'Returned' then 'returned'
    when p.id is null then case when q.status ~ 'Stopped|Held' then 'stopped' else 'finance' end
    when p.status in ('Received', 'Closed') then 'received'
    when p.ordered_at is not null then 'ordered'
    else 'order' end
$$;

-- The requisitions the website's row security shows this person: Business and Finance, whoever asked, the department.
create or replace function _te_app_sees_requisition(q requisitions) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(current_level(), 0) between 1 and 5
     and (app_staff('business_office') or q.requested_by = current_person_id() or dept_staff(q.department))
$$;

-- The tickets the website's row security shows this person: the stack's staff, or whoever asked, opened or has it.
create or replace function _te_app_sees_ticket(t it_tickets) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(current_level(), 0) between 1 and 5
     and (app_staff('technology') or t.requester_person = current_person_id() or t.created_by = current_person_id()
          or t.assigned_to = current_person_id())
$$;

revoke all on function _te_app_stage(requisitions, purchase_orders), _te_app_sees_requisition(requisitions), _te_app_sees_ticket(it_tickets)
  from public, anon, authenticated;

-- ------------------------------------------------------------------------------------------------ Overview
create or replace function technology_app_overview() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); tickets jsonb; reqs jsonb; low int; assign boolean; caps jsonb;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see the Technology overview.'); end if;
  if not _app_menu_may('technology', 'Overview') then
    return refuse('technology.ticket.view', 'The Technology overview is for the Information Technology department. Ask the IT Director if you need it.', 'phone overview');
  end if;
  caps := coalesce(my_capabilities('technology'), '[]');
  assign := caps ? 'technology.ticket.assign';
  select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'title', t.title, 'priority', t.priority, 'status', t.status,
           'campus', l.name, 'assigned', t.assigned_to is not null, 'closed', t.status in ('Resolved', 'Closed'),
           'sla', s.sla, 'created_at', t.created_at) order by t.created_at desc), '[]')
    into tickets
    from it_tickets t left join it_ticket_sla s on s.ticket = t.id left join records l on l.id = t.location
   where _te_app_sees_ticket(t);
  select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'title', q.title, 'amount', q.amount, 'stage', _te_app_stage(q, p))
           order by q.created_at desc), '[]')
    into reqs
    from requisitions q left join purchase_orders p on p.requisition = q.id
   where q.department = 'technology' and _te_app_sees_requisition(q);
  select count(*) into low
    from inventory i join records r on r.id = i.item and r.kind = 'item' and r.data ->> 'department' = 'technology'
   where coalesce(current_level(), 0) between 1 and 5 and app_staff('business_office', 'work_orders', 'technology')
     and i.on_hand <= i.reorder_point;
  return jsonb_build_object(
    'allowed', true,
    'open', (select count(*) from jsonb_array_elements(tickets) x where not (x ->> 'closed')::boolean),
    'not_dispatched', (select count(*) from jsonb_array_elements(tickets) x where not (x ->> 'closed')::boolean and not (x ->> 'assigned')::boolean),
    'urgent', (select count(*) from jsonb_array_elements(tickets) x where not (x ->> 'closed')::boolean and x ->> 'priority' in ('Critical', 'High')),
    'past_response', (select count(*) from jsonb_array_elements(tickets) x where not (x ->> 'closed')::boolean and x ->> 'sla' = 'Breached'),
    'at_risk', (select count(*) from jsonb_array_elements(tickets) x where not (x ->> 'closed')::boolean and x ->> 'sla' = 'At risk'),
    'resolved', (select count(*) from jsonb_array_elements(tickets) x where (x ->> 'closed')::boolean),
    'waiting_director', (select count(*) from jsonb_array_elements(reqs) x where x ->> 'stage' = 'department'),
    'low_supplies', low,
    'most_urgent', (select coalesce(jsonb_agg(x - 'closed' - 'assigned' - 'created_at'), '[]') from (
                      select x from jsonb_array_elements(tickets) x
                       where not (x ->> 'closed')::boolean and (x ->> 'sla' = 'Breached' or x ->> 'priority' in ('Critical', 'High'))
                       limit 8) y),
    'by_campus', (select coalesce(jsonb_agg(jsonb_build_object('campus', c, 'open', n) order by n desc, c), '[]') from (
                    select x ->> 'campus' c, count(*) n from jsonb_array_elements(tickets) x
                     where not (x ->> 'closed')::boolean and x ->> 'campus' is not null group by 1) z),
    'purchases', (select coalesce(jsonb_agg(x), '[]') from jsonb_array_elements(reqs) x where x ->> 'stage' not in ('received', 'returned')),
    -- The website's New ticket form: anyone may open one for themselves.
    'ticket_form', jsonb_build_object(
      'categories', coalesce((select value from settings where key = 'it_categories'),
                             '["Device", "Network", "Account and access", "Software", "Classroom AV", "Printing"]'::jsonb),
      'priorities', '["Low", "Medium", "High", "Critical"]'::jsonb,
      'campuses', (select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'name', r.name) order by r.name), '[]')
                     from records r where r.kind = 'location' and r.data ? 'lat' and r.key not in ('IT-DEPOT', 'WH-MAIN')),
      -- Every place, for the website's Add a device form (Equipment).
      'locations', (select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'name', r.name) order by r.name), '[]')
                      from records r where r.kind = 'location'),
      'devices', (select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'name', r.name) order by r.name), '[]')
                    from records r where r.kind = 'device' and coalesce(current_level(), 0) between 1 and 5
                     and app_staff('technology', 'business_office')),
      'can_request_for', caps ? 'technology.ticket.create',
      'can_manage_devices', caps ? 'technology.device.manage',
      'staff', case when assign then
                 (select coalesce(jsonb_agg(jsonb_build_object('id', a.person_id, 'name', p.full_name, 'role', a.role) order by p.full_name), '[]')
                    from role_assignments a join people p on p.id = a.person_id
                   where a.department_id = 'technology' and assignment_active(a))
               else '[]'::jsonb end));
end $$;

-- ------------------------------------------------------------------------------------------------ Supplies
-- The recommendations (recommend_supply_actions, which checks who may) and the supplies used lately on tickets.
create or replace function technology_app_supplies() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); rec jsonb; caps jsonb;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see the supplies.'); end if;
  if not _app_menu_may('technology', 'Supplies') then
    return refuse('technology.ticket.view', 'Supplies are for the Information Technology department. Ask the IT Director if you need them.', 'phone supplies');
  end if;
  rec := recommend_supply_actions();
  if not coalesce((rec ->> 'allowed')::boolean, true) then return rec; end if;
  caps := coalesce(my_capabilities('technology'), '[]');
  return jsonb_build_object(
    'allowed', true,
    'items', coalesce(rec -> 'items', '[]'),
    'can_request', caps ? 'technology.requisition.submit' or caps ? 'technology.inventory.adjust',
    'can_adjust', caps ? 'technology.inventory.adjust',
    'used', (select coalesce(jsonb_agg(jsonb_build_object('ticket', u.ticket, 'supply', r.name, 'qty', u.qty, 'unit_cost', u.unit_cost,
                                                          'by', p.full_name, 'at', u.used_at) order by u.used_at desc), '[]')
               from (select * from it_ticket_supplies s
                      where coalesce(current_level(), 0) between 1 and 5 and app_staff('technology')
                      order by s.used_at desc limit 30) u
               left join records r on r.id = u.item left join people p on p.id = u.used_by));
end $$;

-- ------------------------------------------------------------------------------------------------ Replacement plan
create or replace function technology_app_replacement() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); f jsonb; caps jsonb; staff boolean;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see the replacement plan.'); end if;
  if not _app_menu_may('technology', 'Replacement plan') then
    return refuse('technology.ticket.view', 'The replacement plan is for the Information Technology department. Ask the IT Director if you need it.', 'phone replacement');
  end if;
  f := replacement_forecast(5);
  if not coalesce((f ->> 'allowed')::boolean, true) then return f; end if;
  caps := coalesce(my_capabilities('technology'), '[]');
  staff := coalesce(current_level(), 0) between 1 and 5 and app_staff('technology');
  return jsonb_build_object(
    'allowed', true,
    'forecast', f,
    'can_build', caps ? 'technology.plan.manage',
    'can_archive', caps ? 'technology.plan.manage',
    'can_adopt', caps ? 'technology.requisition.approve',
    'plans', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'start_fy', p.start_fy, 'horizon_years', p.horizon_years,
                                                           'annual_budget', p.annual_budget, 'strategy', p.strategy, 'status', p.status,
                                                           'summary', p.summary, 'recommendation', p.recommendation, 'created_at', p.created_at)
                                        order by p.created_at desc), '[]')
                from it_replacement_plans p where staff and p.status <> 'Archived'));
end $$;

-- One plan's lines, in the order the website lists them.
create or replace function technology_app_plan_lines(p_plan text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see the plan.'); end if;
  if not _app_menu_may('technology', 'Replacement plan') or not (coalesce(current_level(), 0) between 1 and 5 and app_staff('technology')) then
    return refuse('technology.ticket.view', 'Replacement plans are for the Information Technology department. Ask the IT Director if you need them.', p_plan);
  end if;
  if not exists (select 1 from it_replacement_plans where id = p_plan) then
    return jsonb_build_object('allowed', false, 'reason', 'That plan no longer exists. It may have been removed.');
  end if;
  return jsonb_build_object('allowed', true, 'plan', p_plan,
    'lines', (select coalesce(jsonb_agg(jsonb_build_object('tag', l.tag, 'name', l.name, 'category', l.category, 'site', l.site,
                                                           'due_fy', l.due_fy, 'fy', l.fy, 'cost', l.cost, 'score', l.score, 'reason', l.reason)
                                        order by l.fy nulls first, l.score desc nulls last, l.tag), '[]')
                from it_replacement_plan_lines l where l.plan = p_plan));
end $$;

-- ------------------------------------------------------------------------------------------------ Purchasing
-- The department's purchases with where each stands and who has the next step. A recommendation comes with each one
-- this person can decide, as on the website. todo names the person's own to-do for it, when it is on their list.
create or replace function technology_app_purchasing() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); caps jsonb; finance boolean; mine jsonb; w jsonb;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see the department''s purchases.'); end if;
  if not _app_menu_may('technology', 'Purchasing') then
    return refuse('technology.ticket.view', 'Purchasing is for the Information Technology department. Ask the IT Director if you need it.', 'phone purchasing');
  end if;
  caps := coalesce(my_capabilities('technology'), '[]');
  w := whoami();
  finance := exists (select 1 from jsonb_array_elements(coalesce(w -> 'roles', '[]')) r
                      where r ->> 'department' = 'purchasing' and r ->> 'base' in ('Manager', 'Assistant Director', 'Director'))
             or coalesce(w -> 'chief_of', '[]') ? 'cfo';
  mine := coalesce((select jsonb_agg(x ->> 'source' || '|' || (x ->> 'key')) from jsonb_array_elements(my_work() -> 'items') x
                     where x ->> 'source' in ('technology.requisitions', 'finance.needs_me')), '[]');
  return jsonb_build_object(
    'allowed', true,
    'can_approve', caps ? 'technology.requisition.approve',
    'finance', finance,
    'can_place', caps ? 'technology.purchase.place',
    'can_receive', caps ? 'technology.purchase.receive',
    'requests', (select coalesce(jsonb_agg(row_to_json(z)::jsonb order by z.created_at desc), '[]') from (
      select q.id, q.title, q.amount, q.status, q.note, q.created_at, _te_app_stage(q, p) as stage,
             v.name as vendor, a.name as account, l.qty, l.unit_cost, rp.full_name as requested_by,
             p.id as po, p.status as po_status, p.order_confirmation as confirmation, p.ordered_at, p.received_at,
             case when (_te_app_stage(q, p) = 'department' and caps ? 'technology.requisition.approve')
                    or (_te_app_stage(q, p) = 'finance' and finance)
                    or (_te_app_stage(q, p) = 'order' and caps ? 'technology.purchase.place')
                  then recommend_requisition(q.id) end as rec,
             case when mine ? ('technology.requisitions|Approve a department purchase:' || q.id) then 'technology.requisitions|Approve a department purchase:' || q.id
                  when mine ? ('finance.needs_me|Approve a requisition:' || q.id) then 'finance.needs_me|Approve a requisition:' || q.id end as todo
        from requisitions q
        left join purchase_orders p on p.requisition = q.id
        left join lateral (select x.qty, x.unit_cost from requisition_lines x where x.requisition = q.id order by x.id limit 1) l on true
        left join records v on v.id = q.vendor left join records a on a.id = q.account left join people rp on rp.id = q.requested_by
       where q.department = 'technology' and _te_app_sees_requisition(q)) z));
end $$;

-- ------------------------------------------------------------------------------------------------ Team
-- Who is in the department, for whoever manages its team (or the System Architect), as the website's Team screen
-- lists them; anyone else sees their own access. The map of who shares a location is team_locations (0026).
create or replace function technology_app_team() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); caps jsonb; manage boolean;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see the team.'); end if;
  if not _app_menu_may('technology', 'Team') then
    return refuse('technology.ticket.view', 'The Technology team screen is for the Information Technology department. Ask the IT Director if you need it.', 'phone team');
  end if;
  caps := coalesce(my_capabilities('technology'), '[]');
  manage := caps ? 'technology.team.manage' or coalesce(current_level(), 0) = 6;
  return jsonb_build_object(
    'allowed', true,
    'can_manage', manage,
    'can_add', manage,
    'self', not manage,
    'me', jsonb_build_object('id', me, 'name', (select full_name from people where id = me), 'title', (select title from people where id = me)),
    'can_see_map', caps ? 'technology.location.view',
    'department', 'technology',
    'department_name', coalesce((select u.name from org_units u where u.id = 'technology'), 'Information Technology'),
    'team', case when manage then
              (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title,
                                                            'roles', (select coalesce(jsonb_agg(distinct a.role), '[]') from role_assignments a
                                                                       where a.person_id = p.id and a.department_id = 'technology')) order by p.full_name), '[]')
                 from people p
                where p.id <> me and exists (select 1 from role_assignments a where a.person_id = p.id and a.department_id = 'technology'))
            else '[]'::jsonb end,
    'candidates', case when manage then
                    (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'name', x.full_name, 'title', x.title) order by x.full_name), '[]')
                       from (select p.id, p.full_name, p.title from people p
                              where p.active and p.level between 1 and 5 and p.id <> me
                                and not exists (select 1 from role_assignments a where a.person_id = p.id and a.department_id = 'technology')
                              order by p.full_name limit 500) x)
                  else '[]'::jsonb end,
    'roles', case when manage then
               (select coalesce(jsonb_agg(jsonb_build_object('name', r.name, 'base', r.base) order by r.base, r.name), '[]') from roles r)
             else '[]'::jsonb end);
end $$;

-- ------------------------------------------------------------------------------------------------ Automations
-- What the system does on its own and where it stops for a person, with how often each ran and when it last did,
-- counted from the events the website's row security shows this person (the latest thousand, as on the website).
create or replace function technology_app_automations() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); counts jsonb;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see the automations.'); end if;
  if not _app_menu_may('technology', 'Automations') then
    return refuse('technology.ticket.view', 'Automations are for the Information Technology department. Ask the IT Director if you need them.', 'phone automations');
  end if;
  select coalesce(jsonb_object_agg(name, jsonb_build_object('runs', n, 'last', last)), '{}') into counts from (
    select e.name, count(*) n, max(e.created_at) last from (
      select e.name, e.created_at from events e
       where e.name in ('technology.ticket.opened', 'technology.supply.used', 'procurement.stock.low', 'procurement.requisition.drafted',
                        'technology.requisition.approved', 'procurement.po.released', 'technology.order.placed', 'procurement.goods.received',
                        'core.access.changed')
         and (coalesce(current_level(), 0) = 5
              or (coalesce(current_level(), 0) between 1 and 4
                  and (e.actor = me or core_admin() or module_staff(e.stack) or dept_staff(e.payload ->> 'department')
                       or exists (select 1 from requisitions q where q.id = e.payload ->> 'requisition' and _te_app_sees_requisition(q))
                       or exists (select 1 from purchase_orders o where o.id = e.payload ->> 'po'
                                    and (app_staff('business_office') or dept_staff(o.department))))))
       order by e.created_at desc limit 1000) e group by e.name) x;
  return jsonb_build_object('allowed', true, 'rules', jsonb_build_array(
    jsonb_build_object('when', 'A ticket is opened', 'does', 'Set the response deadline from its priority; recommend a technician by workload, distance and who is already at that campus.', 'event', 'technology.ticket.opened', 'person', false),
    jsonb_build_object('when', 'A supply is used on a ticket', 'does', 'Take it out of stock and add it to the job cost.', 'event', 'technology.supply.used', 'person', false),
    jsonb_build_object('when', 'Stock reaches its reorder point', 'does', 'Draft a restock request for the department''s Director, with a budget recommendation.', 'event', 'procurement.stock.low', 'person', false),
    jsonb_build_object('when', 'The Director approves', 'does', 'Run the procurement checks and send it to Finance with a recommendation.', 'event', 'technology.requisition.approved', 'person', true),
    jsonb_build_object('when', 'Finance issues the purchase order', 'does', 'Set the money aside in the budget and send the order to whoever has IT purchasing rights.', 'event', 'procurement.po.released', 'person', true),
    jsonb_build_object('when', 'The order is placed', 'does', 'Record the vendor''s confirmation and wait for delivery.', 'event', 'technology.order.placed', 'person', true),
    jsonb_build_object('when', 'The order is received', 'does', 'Restock the supplies and open the invoice for three-way match.', 'event', 'procurement.goods.received', 'person', false),
    jsonb_build_object('when', 'A person''s access changes', 'does', 'Write who changed what, and why, to the audit log.', 'event', 'core.access.changed', 'person', false),
    jsonb_build_object('when', 'A decision needs a person', 'does', 'Recommend approve, review or don''t approve, with every reason behind the (i). Going against a "don''t approve" needs a written reason.', 'event', null, 'person', true)),
    'counts', counts);
end $$;

grant execute on function technology_app_overview(), technology_app_supplies(), technology_app_replacement(), technology_app_plan_lines(text),
                          technology_app_purchasing(), technology_app_team(), technology_app_automations() to authenticated;
revoke execute on function technology_app_overview(), technology_app_supplies(), technology_app_replacement(), technology_app_plan_lines(text),
                           technology_app_purchasing(), technology_app_team(), technology_app_automations() from public, anon;

-- ------------------------------------------------------------------------------------------------ department purchases, waiting on you
-- A department purchase waiting for the department's approval (approve_department_requisition), on the list of whoever
-- may approve it: "Approve department purchases", within their limit, and not the person who asked for it.
create or replace function technology_requisitions_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'Approve a department purchase:' || q.id, 'Approve a department purchase: ' || q.title,
         format('%s for %s. The IT Director approves it before Finance.', money_text(q.amount), coalesce(v.name, 'no vendor')),
         null::date, '#/technology/purchasing'
    from requisitions q join catalog_departments d on d.department_id = q.department and d.app_id = 'technology'
    left join records v on v.id = q.vendor
   where q.status = 'Awaiting department approval'
     and has_capability(current_person_id(), 'technology.requisition.approve')
     and check_authority(current_person_id(), 'technology.requisition.approve', q.department, q.amount, array_remove(array[q.requested_by], null)) is null
$$;

-- The decision card's checks: the stack's own recommendation (recommend_requisition), each reason as a check.
create or replace function technology_requisitions_review(p_args jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k text := p_args ->> 'key'; v_id text := substr(k, position(':' in k) + 1); q requisitions; r jsonb; reasons jsonb; rec jsonb; l record;
begin
  select * into q from requisitions where requisitions.id = v_id;
  if not found then return null; end if;
  r := recommend_requisition(v_id);
  select coalesce(jsonb_agg(case when position(': ' in x ->> 'text') between 2 and 30
           then jsonb_build_object('name', split_part(x ->> 'text', ': ', 1), 'ok', x -> 'ok',
                                   'text', initcap(left(substr(x ->> 'text', position(': ' in x ->> 'text') + 2), 1)) || substr(x ->> 'text', position(': ' in x ->> 'text') + 3))
           else jsonb_build_object('name', 'Note', 'ok', x -> 'ok', 'text', x ->> 'text') end), '[]')
    into reasons from jsonb_array_elements(coalesce(r -> 'reasons', '[]')) x;
  rec := _review_rec(reasons, 'Approve', 'Review, then decide', 'Do not approve');
  select x.qty, x.unit_cost into l from requisition_lines x where x.requisition = q.id order by x.id limit 1;
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Requisition', q.id), jsonb_build_array('Amount', money_text(q.amount)),
                               jsonb_build_array('Vendor', coalesce((select name from records where records.id = q.vendor), 'None')),
                               jsonb_build_array('Account', coalesce((select name from records where records.id = q.account), 'None')),
                               jsonb_build_array('Quantity', case when l.qty is null then 'Not given' else format('%s at %s', trim(to_char(l.qty, 'FM999,999,990.##')), money_text(l.unit_cost)) end),
                               jsonb_build_array('Requested by', coalesce((select full_name from people where people.id = q.requested_by), 'The system, when stock ran low'))),
    'rec', rec || jsonb_build_object('summary', coalesce(r ->> 'summary', rec ->> 'summary'),
                                     'verdict', coalesce(r ->> 'verdict', rec ->> 'verdict'),
                                     'recommend', case when r ->> 'verdict' = 'Do not approve' then 'decline'
                                                       when (rec ->> 'tone') = 'bad' then 'hold' else 'approve' end));
end $$;
revoke all on function technology_requisitions_todo(jsonb), technology_requisitions_review(jsonb) from public, anon, authenticated;

insert into core_providers (kind, key, module, fn, label) values
  ('todo', 'technology.requisitions', 'technology', 'technology_requisitions_todo(jsonb)', 'Department purchases waiting for your approval'),
  ('review', 'technology.requisitions', 'technology', 'technology_requisitions_review(jsonb)', 'A department purchase''s check card')
on conflict (kind, key) do update set module = excluded.module, fn = excluded.fn, label = excluded.label;

-- The department's approval takes Face ID on the phone, like every department approval (0273).
create or replace function _face_id_step(p_source text, p_key text) returns text
language sql immutable set search_path = public as $$
  select case
    when p_source = 'finance.needs_me' and split_part(p_key, ':', 1) = 'Approve a requisition' then 'approve_requisition'
    when p_source = 'finance.expense_reports' then 'decide_expense_report'
    when p_source = 'capital.pay_apps' and split_part(p_key, ':', 1) = 'Certify' then 'certify_pay_app'
    when p_source = 'capital.pay_apps' and split_part(p_key, ':', 1) = 'Approve' then 'approve_pay_app'
    when p_source = 'transportation.trips' and p_key like 'tr-trip:%:approve' then 'tr_decide_trip'
    when p_source = 'technology.requisitions' and split_part(p_key, ':', 1) = 'Approve a department purchase' then 'approve_department_requisition'
  end
$$;
revoke all on function _face_id_step(text, text) from public, anon, authenticated;

-- Runs the approval as the person, once the payment-release service has checked the phone's signature (0273).
create or replace function _approval_verified(c release_challenges) returns jsonb
language plpgsql security definer set search_path = public as $$
declare step text := _face_id_step(c.approval_source, c.approval_key);
        id_ text := substr(c.approval_key, position(':' in c.approval_key) + 1); out jsonb;
begin
  if step = 'tr_decide_trip' then id_ := split_part(c.approval_key, ':', 2); end if;
  if c.approval_source = 'finance.expense_reports' and position(':' in c.approval_key) = 0 then id_ := c.approval_key; end if;
  out := case step
    when 'approve_requisition' then approve_requisition(id_)
    when 'decide_expense_report' then decide_expense_report(id_, true, c.approval_note)
    when 'certify_pay_app' then certify_pay_app(id_)
    when 'approve_pay_app' then approve_pay_app(id_)
    when 'tr_decide_trip' then tr_decide_trip(id_, true, c.approval_note)
    when 'approve_department_requisition' then approve_department_requisition(id_, c.approval_note)
  end;
  if coalesce((out ->> 'allowed')::boolean, true) then
    perform write_audit('approval.face_id', 'Allowed', format('%s %s', c.approval_source, c.approval_key));
    out := coalesce(out, '{}'::jsonb) || jsonb_build_object('allowed', true, 'face_id', true);
  end if;
  return out;
end $$;
revoke all on function _approval_verified(release_challenges) from public, anon, authenticated;

-- ------------------------------------------------------------------------------------------------ the phone's screens
-- In the website's menu order, shown to the same people as the website's menu (0281): the stack's staff and the
-- cabinet, and Network and Cybersecurity to whoever may see them. Signatures and Settings (0278) stay at 900 and after.
select _register_app_screen('technology', 'Overview', 'Technology', 'Technology overview', 'desktopcomputer', '_app_menu_may(text,text)', 10);
select _register_app_screen('technology', 'Equipment', 'Technology', 'Equipment', 'laptopcomputer.and.iphone', '_app_menu_may(text,text)', 40);
select _register_app_screen('technology', 'Supplies', 'Technology', 'Supplies', 'shippingbox', '_app_menu_may(text,text)', 50);
select _register_app_screen('technology', 'Replacement plan', 'Technology', 'Replacement plan', 'calendar.badge.clock', '_app_menu_may(text,text)', 60);
select _register_app_screen('technology', 'Purchasing', 'Technology', 'Purchasing', 'cart', '_app_menu_may(text,text)', 70);
select _register_app_screen('technology', 'Network', 'Technology', 'Network', 'network', '_app_menu_may(text,text)', 80);
select _register_app_screen('technology', 'Cybersecurity', 'Technology', 'Cybersecurity', 'lock.shield', '_app_menu_may(text,text)', 90);
select _register_app_screen('technology', 'Team', 'Technology', 'Team', 'person.3', '_app_menu_may(text,text)', 100);
select _register_app_screen('technology', 'Automations', 'Technology', 'Automations', 'gearshape.2', '_app_menu_may(text,text)', 110);

select _hand_functions_to_app();
