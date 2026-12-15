-- 0227 The iPhone app does the work itself (docs/work-orders/2026-12-15-app-native.md).
--
-- The phone showed every demo login (one per stack and role, so the same person many times) and sent every to-do
-- to the web. This adds the reads the phone needs to do the work on its own screens. Nothing here decides or
-- writes: every change still goes through the stack's own function and its own check (update_work_order,
-- issue_part, approve_absence, deny_absence), with the person's own access.
--
--   demo_people()            one row per demo person: their job title, what they do and their stack
--   facilities.mine (todo)   the work orders assigned to me, so a technician's "waiting on you" lists them
--   my_work_orders()         my work orders, and for whoever may assign them, the ones waiting for someone
--   work_order_card(p_id)    one work order with its campus (and where it is), equipment, parts and what I may do

-- ---------------------------------------------------------------- Core: the demo people, once each
-- demo_personas has a row per (stack, role), so a person who works in three stacks is listed three times. The phone
-- lists people, not logins: each person once, with their job title, under the stack of the login that matches it.
-- It reads only demo_personas, which any signed-in visitor can already read (0008), as the visitor, so it is not a
-- SECURITY DEFINER function and nothing crosses the org wall. A login keeps its person's job title beside it, copied
-- when the demo seeds write it; demo_personas only ever points at demo people.
alter table demo_personas add column if not exists person_title text;

create or replace function _demo_persona_title() returns trigger
language plpgsql set search_path = public as $$
begin
  new.person_title := (select p.title from people p where p.id = new.person);
  return new;
end $$;
revoke all on function _demo_persona_title() from public;
drop trigger if exists demo_persona_title on demo_personas;
create trigger demo_persona_title before insert or update of person on demo_personas
  for each row execute function _demo_persona_title();
update demo_personas d set person_title = p.title from people p where p.id = d.person;

create or replace function demo_people() returns jsonb
language sql stable set search_path = public as $$
  with pick as (
    select distinct on (d.person) d.person, d.key, d.label, d.description, d.sort,
           coalesce(nullif(d.person_title, ''), nullif(d.role_label, ''), d.label) as name
      from demo_personas d
     where d.person is not null and coalesce(d.stack, '') <> 'core'
     order by d.person, (d.role_label = d.person_title) desc, d.is_default desc, d.sort, d.key),
  rows as (
    select k.*, min(k.sort) over (partition by k.label) as area_sort from pick k)
  select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', name, 'title', description, 'area', label)
           order by area_sort, label, sort, key), '[]')
    from rows
$$;
grant execute on function demo_people() to authenticated;
revoke execute on function demo_people() from public, anon;

-- ---------------------------------------------------------------- Work Order: one work order, as the phone shows it
-- The same facts the Work Order Stack's screen shows (app/pages/workorders.js), with the campus's map point so the
-- phone can give directions. May the person change it? The rule is update_work_order's own (0004): the assignee or a
-- Facilities manager (or the chief over Facilities); priority and assignment are a manager's.
create or replace function _work_order_json(w work_orders, me uuid, is_mgr boolean) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', w.id, 'title', w.title, 'detail', coalesce(w.detail, ''), 'room', coalesce(w.room, ''),
    'priority', w.priority, 'status', w.status, 'kind', w.kind, 'category', coalesce(w.category, ''),
    'note', coalesce(w.note, ''), 'requested_by', coalesce(w.requested_by, ''),
    'due_at', w.due_at, 'created_at', w.created_at, 'completed_at', w.completed_at,
    'sla', s.sla, 'hours_left', s.hours_left,
    'campus', case when l.id is null then null else jsonb_build_object('key', l.key, 'name', l.name,
                'lat', (l.data ->> 'lat')::numeric, 'lng', (l.data ->> 'lng')::numeric) end,
    'asset', case when a.id is null then null else jsonb_build_object('key', a.key, 'name', a.name) end,
    'assigned_to', w.assigned_to, 'assignee', (select p.full_name from people p where p.id = w.assigned_to),
    'mine', coalesce(w.assigned_to = me, false),
    'may_update', w.status <> 'Completed' and (coalesce(is_mgr, false) or coalesce(w.assigned_to = me, false)),
    'may_assign', w.status <> 'Completed' and coalesce(is_mgr, false))
  from (select 1) one
  left join records l on l.id = w.location
  left join records a on a.id = w.asset
  left join work_order_sla s on s.work_order = w.id
$$;
revoke all on function _work_order_json(work_orders, uuid, boolean) from public, anon, authenticated;

create or replace function _facilities_manager(p uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select p is not null and (person_rank(p, dept_for('facilities')) >= 3 or chief_over(p, dept_for('facilities')))
$$;
revoke all on function _facilities_manager(uuid) from public, anon, authenticated;

-- Who a work order can go to: the Maintenance department, as the Work Order Stack's assign list has it.
create or replace function _maintenance_team() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', coalesce(p.title, '')) order by p.full_name), '[]')
    from people p
   where p.active and exists (select 1 from role_assignments r where r.person_id = p.id and r.department_id = 'maintenance'
                                and (r.ends is null or r.ends >= current_date))
$$;
revoke all on function _maintenance_team() from public, anon, authenticated;

-- The phone's work order list. Mine first (by deadline), then, for whoever may assign, the open ones nobody has.
-- Completed work orders from the last week stay on my list so a technician can see what they just closed.
create or replace function my_work_orders() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); mgr boolean;
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see your work orders.');
  end if;
  if not exists (select 1 from org_stacks o where o.org_id = current_org() and o.stack_id = 'facilities') then
    return jsonb_build_object('allowed', false, 'reason', 'Your district does not use the Work Order Stack.');
  end if;
  mgr := _facilities_manager(me);
  return jsonb_build_object('allowed', true, 'may_assign', mgr,
    'mine', (select coalesce(jsonb_agg(_work_order_json(w, me, mgr)
                      order by (w.status = 'Completed'), w.due_at nulls last, w.id), '[]')
               from work_orders w
              where w.assigned_to = me and (w.status <> 'Completed' or w.completed_at > now() - interval '7 days')),
    'waiting', case when mgr then (select coalesce(jsonb_agg(_work_order_json(w, me, mgr) order by w.due_at nulls last, w.id), '[]')
                                     from work_orders w where w.status = 'Open' and w.assigned_to is null)
                    else '[]'::jsonb end,
    'team', case when mgr then _maintenance_team() else '[]'::jsonb end);
end $$;
grant execute on function my_work_orders() to authenticated;
revoke execute on function my_work_orders() from public, anon;

-- One work order: its facts, the parts already used, the warehouse's parts in stock (for issue_part) and, for a
-- manager, who it can be assigned to. Anyone on staff may read a work order (the stack's screens show them all);
-- what they may change is said by may_update and may_assign, and enforced again by update_work_order.
create or replace function work_order_card(p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); mgr boolean; w work_orders; staff boolean;
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see work orders.');
  end if;
  select * into w from work_orders where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No work order ' || coalesce(p_id, '') || '.'); end if;
  mgr := _facilities_manager(me);
  staff := person_rank(me, dept_for('facilities')) >= 1 or mgr;
  return jsonb_build_object('allowed', true) || _work_order_json(w, me, mgr) || jsonb_build_object(
    'parts', (select coalesce(jsonb_agg(jsonb_build_object('item', i.key, 'name', i.name, 'qty', p.qty, 'unit_cost', p.unit_cost,
                                                           'at', p.issued_at) order by p.issued_at), '[]')
                from work_order_parts p join records i on i.id = p.item where p.work_order = w.id),
    -- issue_part takes parts from the central warehouse; only Facilities staff may issue them (issue_part, 0003)
    'stock', case when staff and w.status <> 'Completed' then
               (select coalesce(jsonb_agg(jsonb_build_object('item', i.key, 'name', i.name, 'on_hand', v.on_hand) order by i.name), '[]')
                  from inventory v join records i on i.id = v.item join records l on l.id = v.location
                 where l.kind = 'location' and l.key = 'WH-MAIN' and v.on_hand > 0)
             else '[]'::jsonb end,
    'may_issue_parts', staff and w.status <> 'Completed',
    'team', case when mgr and w.status <> 'Completed' then _maintenance_team() else '[]'::jsonb end);
end $$;
grant execute on function work_order_card(text) to authenticated;
revoke execute on function work_order_card(text) from public, anon;

-- ---------------------------------------------------------------- Work Order: what is assigned to me
-- A technician's work orders wait on them. The assign to-do (0208) waits on a manager; this one on the assignee.
create or replace function facilities_mine_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select w.id, w.id || ': ' || w.title,
         concat_ws(' · ', w.priority || ' priority', w.status, (select r.name from records r where r.id = w.location)),
         (w.due_at at time zone _tz())::date, '#/work_orders/work-orders'
    from work_orders w
   where w.assigned_to = current_person_id() and w.status <> 'Completed'
$$;
revoke all on function facilities_mine_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'facilities.mine', 'facilities', 'facilities_mine_todo(jsonb)', 'Work orders assigned to me');

-- ---------------------------------------------------------------- Finance: the card behind an approval
-- The phone's decision card (docs/work-orders/2026-12-15-app-native.md) needs the stack's own checks for the asks it
-- can decide: a requisition and an invoice. A requisition's checks are recommend_requisition's, split into a name and
-- the sentence; an invoice's are read here. `recommend` says which of Approve, Hold or Decline the checks point to.
-- Like every review provider this reads only (0210); the decision itself runs approve_requisition,
-- decide_requisition or approve_invoice, each with its own authority check. Other finance asks have no card yet.
create or replace function finance_needs_review(p_args jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k text := p_args ->> 'key'; v_kind text; v_id text; r jsonb; reasons jsonb; q requisitions; i invoices; vp vendor_profiles;
        ven text; acct text; due date; days int; second numeric := setting_num('ap_second_approval');
        pp int := coalesce(setting_num('prompt_pay_days'), 30)::int; rec jsonb; recommend text;
begin
  v_kind := split_part(k, ':', 1);
  v_id := substr(k, length(v_kind) + 2);
  if v_kind = 'Approve a requisition' then
    select * into q from requisitions where requisitions.id = v_id;
    if not found then return null; end if;
    r := recommend_requisition(v_id);
    select coalesce(jsonb_agg(case when position(': ' in x ->> 'text') between 2 and 30
             then jsonb_build_object('name', split_part(x ->> 'text', ': ', 1), 'ok', x -> 'ok',
                                     'text', initcap(left(substr(x ->> 'text', position(': ' in x ->> 'text') + 2), 1)) || substr(x ->> 'text', position(': ' in x ->> 'text') + 3))
             else jsonb_build_object('name', 'Note', 'ok', x -> 'ok', 'text', x ->> 'text') end), '[]')
      into reasons from jsonb_array_elements(coalesce(r -> 'reasons', '[]')) x;
    rec := _review_rec(reasons, 'Approve', 'Review, then decide', 'Do not approve');
    recommend := case when (rec ->> 'tone') = 'bad' and exists (select 1 from jsonb_array_elements(reasons) x
                                                                where x ->> 'name' = 'Duplicate' and (x ->> 'ok') = 'false') then 'decline'
                      when (rec ->> 'tone') = 'bad' then 'hold' else 'approve' end;
    ven := (select name from records where records.id = q.vendor); acct := (select name from records where records.id = q.account);
    return jsonb_build_object(
      'facts', jsonb_build_array(jsonb_build_array('Requisition', q.id), jsonb_build_array('Amount', money_text(q.amount)),
                                 jsonb_build_array('Vendor', coalesce(ven, 'None')), jsonb_build_array('Account', coalesce(acct, 'None')),
                                 jsonb_build_array('Requested by', coalesce((select full_name from people where people.id = q.requested_by), 'Unknown'))),
      'rec', rec || jsonb_build_object('summary', coalesce(r ->> 'summary', rec ->> 'summary'), 'recommend', recommend));
  elsif v_kind in ('Approve an invoice', 'Second approval') then
    select * into i from invoices where invoices.id = v_id;
    if not found then return null; end if;
    select * into vp from vendor_profiles where vendor = i.vendor;
    ven := (select name from records where records.id = i.vendor);
    due := greatest(i.invoice_date, coalesce(i.received, i.invoice_date)) + pp;
    days := due - current_date;
    reasons := jsonb_build_array(
      jsonb_build_object('name', 'Three-way match', 'ok', true,
        'text', 'The purchase order, what was received and the invoice agree' || coalesce(' (' || i.po || ')', '') || '.'),
      case when i.status = 'Needs second approval'
           then jsonb_build_object('name', 'Second approval', 'ok', true, 'text', format('First approved by %s. At %s it needs a second approver, and you are not the one who entered or first approved it.',
                  coalesce((select full_name from people where people.id = i.approved_by), 'someone'), money_text(coalesce(i.pay_amount, i.amount))))
           when second is not null and coalesce(i.pay_amount, i.amount) >= second
           then jsonb_build_object('name', 'Second approval', 'ok', null, 'text', format('At %s, a second approver signs off after you.', money_text(coalesce(i.pay_amount, i.amount))))
           else jsonb_build_object('name', 'Second approval', 'ok', true, 'text', 'Under the amount that needs a second approver.') end,
      case when days < 0 then jsonb_build_object('name', 'Prompt payment', 'ok', null, 'text', format('Payment was due %s, %s day(s) ago.', to_char(due, 'FMMon FMDD'), -days),
                  'fix', 'Approve today so it can go in the next payment run.')
           when days <= 10 then jsonb_build_object('name', 'Prompt payment', 'ok', null, 'text', format('Payment is due %s, in %s day(s).', to_char(due, 'FMMon FMDD'), days),
                  'fix', 'Approve soon so it can go in the next payment run.')
           else jsonb_build_object('name', 'Prompt payment', 'ok', true, 'text', format('Payment is due %s.', to_char(due, 'FMMon FMDD'))) end,
      case when nullif(trim(vp.payment_hold), '') is not null then jsonb_build_object('name', 'Vendor', 'ok', false, 'text', ven || ' has a payment hold: ' || vp.payment_hold,
                  'fix', 'Find out why with Accounts Payable before you approve.')
           when not coalesce(vp.w9_on_file, false) then jsonb_build_object('name', 'Vendor', 'ok', false, 'text', 'No W-9 on file for ' || ven || ', so it can''t be paid.',
                  'fix', 'Ask the vendor for a W-9 first.')
           else jsonb_build_object('name', 'Vendor', 'ok', true, 'text', 'W-9 on file for ' || ven || ' and no payment hold.') end);
    rec := _review_rec(reasons, 'Approve', 'Approve, and mind the note', 'Hold it for now');
    return jsonb_build_object(
      'facts', jsonb_build_array(jsonb_build_array('Invoice', ven || ' ' || i.invoice_no), jsonb_build_array('Amount', money_text(coalesce(i.pay_amount, i.amount))),
                                 jsonb_build_array('Due', to_char(due, 'FMMon FMDD, YYYY'))),
      'rec', rec || jsonb_build_object('recommend', case when (rec ->> 'tone') = 'bad' then 'hold' else 'approve' end));
  end if;
  return null;
end $$;
revoke all on function finance_needs_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'finance.needs_me', 'finance', 'finance_needs_review(jsonb)', 'Deciding a requisition or an invoice');

select _hand_functions_to_app();
