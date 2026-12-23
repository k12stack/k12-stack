-- 0355: every hand-off between stacks does something (docs/work-orders/2026-12-23-hand-offs.md).
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - 14 of the listed links between stacks had no code. The event was stored, marked Pending, and nobody was told;
--   - a purchase at or over the Board's threshold could never become a purchase order. The Board's yes was published and
--     nothing heard it, so every approver was still refused;
--   - a purchase stopped at a contract's limit went no further, and no one was asked to raise the limit;
--   - a new hire's accounts and a leaver's accounts and equipment were asked of nobody in Technology;
--   - the leaver's checklist was made, and no function could tick a line of it;
--   - an absence, a safety notice to send and a bus incident reached nobody;
--   - a hand-off that failed was written down where no screen shows it.
--
-- What is built, and the rule kept: a stack still never writes another stack's tables. Each function here belongs to the
-- stack that hears the event. A link with nothing left to do is taken off the list instead of waiting forever, and from now
-- on a link can't be listed without its function.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'hand-offs: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('procurement.board_decided', 'procurement', 'The Board approved a purchase or a contract limit', false, '{inapp,email}',
   'The Board approved {what}', '{action}. {next}', '#/business_office/requisitions'),
  ('capital.board_decided', 'capital', 'The Board approved a change order', false, '{inapp,email}',
   'The Board approved {what}', '{action}. It can be approved now, and the project budget changes with it.', '#/projects/change-orders'),
  ('technology.order_ready', 'technology', 'A purchase order is ready to place', false, '{inapp,email}',
   '{po} is ready to order', 'The purchase order for {title} is approved. Place it with the vendor.', '#/technology/purchasing'),
  ('technology.account_work', 'technology', 'Accounts and equipment for someone starting or leaving', false, '{inapp,email}',
   '{what}', 'Ticket {ticket} is open for it, due {due}.', '#/technology/tickets'),
  ('rentals.org_waiting', 'rentals', 'An organization is waiting to be verified', false, '{inapp,email}',
   'An organization signed up to rent', '{name} is waiting to be verified before it can book.', '#/facility_rentals/organizations'),
  ('safety.notice_to_send', 'safety', 'A safety notice is waiting to be sent', false, '{inapp,email}',
   'A notice is waiting to be sent', 'A notice to {audience} was added to an incident at {campus}. Someone sends it and marks it done.', '#/safety/incidents'),
  ('transportation.bus_incident', 'transportation', 'A bus incident names one of your students', false, '{inapp,email}',
   'A bus incident names a student at your campus', 'Transportation recorded an incident ({kind}) that names a student at {campus}. Open it to see what happened.', '#/campus/today')
on conflict (topic) do nothing;

-- ================================================================== Purchasing: the Board's yes
alter table requisitions add column board_amount numeric(14,2), add column board_action text, add column board_at timestamptz;
comment on column requisitions.board_amount is 'What the Board approved for this purchase (0355). A larger amount needs a new vote.';

-- The part of an amount that staff decide. The Board decides from its threshold up; below it, and once it has said yes, the
-- step is for whoever holds the highest staff limit, which is what an amount a cent under the threshold asks for.
create function _staff_part(p_amount numeric) returns numeric
language sql stable security definer set search_path = public as $$ select least(p_amount, coalesce(board_threshold(), p_amount + 1) - 0.01) $$;

-- Has the Board said yes to this purchase? Its own vote, or the vote on the contract that Purchasing made for it.
create function _board_said_yes(q requisitions) returns boolean
language sql stable security definer set search_path = public as $$
  select board_threshold() is null or q.amount < board_threshold() or coalesce(q.board_amount >= q.amount, false)
      or exists (select 1 from solicitations s where s.requisition = q.id and s.status = 'Contracted' and coalesce(s.board_action, '') <> '' and s.award_amount >= q.amount)
$$;
-- Where the Board's decision stands, in words for the person who is waiting
create function _board_waiting_words(q requisitions) returns text
language sql stable security definer set search_path = public as $$
  select format('%s is at or over the Board''s %s threshold, so the Board approves it first. ', money_text(q.amount), money_text(board_threshold()))
    || coalesce((select case when m.status = 'Held' then format('It was on the agenda for %s and the Board has not approved it.', to_char(m.meeting_date, 'FMMonth FMDD'))
                             when m.id is not null then format('It is on the agenda for %s.', to_char(m.meeting_date, 'FMMonth FMDD'))
                             when i.status = 'Withdrawn' then 'Its agenda item was withdrawn. Board Services can propose it again.'
                             else 'It is proposed to Board Services and not on an agenda yet.' end
                   from agenda_items i left join board_meetings m on m.id = i.meeting where i.source_kind = 'requisition' and i.source_ref = q.id),
                'It has not been proposed to the Board yet.')
$$;

do $$ begin
  perform pg_temp.swap('approve_requisition(text)', $x$  if q.dept_approved_by is not null then
    a := authorize('procurement.po.approve', 'purchasing', q.amount, array[q.requested_by, q.dept_approved_by]);
  else
    a := authorize('procurement.po.approve', q.department, q.amount, array[q.requested_by]);
  end if;
  if not (a ->> 'allowed')::boolean then return a; end if;$x$,
  $x$  if q.dept_approved_by is not null then
    a := authorize('procurement.po.approve', 'purchasing', _staff_part(q.amount), array[q.requested_by, q.dept_approved_by]);
  else
    a := authorize('procurement.po.approve', q.department, _staff_part(q.amount), array[q.requested_by]);
  end if;
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _board_said_yes(q) then return refuse('procurement.po.approve', _board_waiting_words(q), p_req); end if;$x$);
  -- A department says yes before the Board does, and anyone who could approve it may send it back
  perform pg_temp.swap('approve_department_requisition(text,text)', $x$'.requisition.approve', q.department, q.amount, array$x$, $x$'.requisition.approve', q.department, _staff_part(q.amount), array$x$);
  perform pg_temp.swap('decide_requisition(text,text,text)', $x$q.department, q.amount, array$x$, $x$q.department, _staff_part(q.amount), array$x$);
  perform pg_temp.swap('technology_requisitions_todo(jsonb)', $x$q.department, q.amount, array_remove$x$, $x$q.department, _staff_part(q.amount), array_remove$x$);
  perform pg_temp.swap('_requisition_sent(jsonb,jsonb)', $x$q.department, q.amount, array$x$, $x$q.department, _staff_part(q.amount), array$x$);
  perform pg_temp.swap('_requisition_sent(jsonb,jsonb)', $x$case when q.status = 'Pending approval' then$x$, $x$case when q.status = 'Pending approval' and not _board_said_yes(q) then _board_waiting_words(q)
      when q.status = 'Pending approval' then$x$);
  perform pg_temp.swap('needs_me()', $x$     where q.status = 'Pending approval'
       and check_authority(me, 'procurement.po.approve', case when q.dept_approved_by is not null then 'purchasing' else q.department end, q.amount,$x$,
  $x$     where q.status = 'Pending approval' and _board_said_yes(q)
       and check_authority(me, 'procurement.po.approve', case when q.dept_approved_by is not null then 'purchasing' else q.department end, _staff_part(q.amount),$x$);
  perform pg_temp.swap('recommend_requisition(text)', $x$    if q.amount >= thr then
      bad := bad + 1; reasons := reasons || jsonb_build_object('ok', false, 'text', format('Approval: %s is at or over the %s board threshold. It needs board approval.', money_text(q.amount), money_text(thr)));$x$,
  $x$    if not _board_said_yes(q) then
      bad := bad + 1; reasons := reasons || jsonb_build_object('ok', false, 'text', 'Approval: ' || _board_waiting_words(q));
    elsif q.amount >= thr then
      reasons := reasons || jsonb_build_object('ok', true, 'text', format('Approval: the Board approved it (%s).', coalesce(q.board_action,
        (select s.board_action from solicitations s where s.requisition = q.id and s.status = 'Contracted' limit 1))));$x$);
  -- Only a purchase that can go ahead once the Board says yes is proposed. One held for a bid, or stopped, comes back
  -- through here when it is released.
  perform pg_temp.swap('governance_on_requisition(bigint)', $x$  if thr is null or (e ->> 'amount')::numeric < thr then return; end if;$x$,
  $x$  if thr is null or (e ->> 'amount')::numeric < thr then return; end if;
  if coalesce(e ->> 'status', 'Pending approval') <> 'Pending approval' or exists (select 1 from requisitions q where q.id = e ->> 'requisition' and _board_said_yes(q)) then return; end if;$x$);
end $$;

-- A purchase waiting for approval reaches Board Services whichever way it got there: sent, approved by its department
-- (Technology's own event says so), coded, or released by a bid or a new contract limit
create function _requisition_pending() returns trigger
language plpgsql security definer set search_path = public as $$
declare thr numeric := board_threshold();
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return null; end if;
  if new.status = 'Pending approval' and thr is not null and new.amount >= thr
     and not exists (select 1 from agenda_items i where i.source_kind = 'requisition' and i.source_ref = new.id) and not _board_said_yes(new) then
    perform _publish('procurement.requisition.submitted', jsonb_build_object('requisition', new.id, 'status', new.status, 'amount', new.amount), new.trace);
  end if;
  return null;
end $$;
create trigger requisitions_pending after update of status on requisitions for each row when (new.status is distinct from old.status) execute function _requisition_pending();

-- ------------------------------------------------------------------ a contract at its limit
alter table contract_terms add column first_nte numeric(14,2);
update contract_terms set first_nte = nte;
comment on column contract_terms.first_nte is 'The limit the Board first approved. Tex. Educ. Code § 44.0411(d) is checked against it (0355).';

create function _first_limit() returns trigger language plpgsql set search_path = public as $$
begin new.first_nte := coalesce(new.first_nte, new.nte); return new; end $$;
create trigger contract_terms_first before insert on contract_terms for each row execute function _first_limit();

create function _contract_limit_reached() returns trigger
language plpgsql security definer set search_path = public as $$
declare k contract_terms; needed numeric;
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return null; end if;
  select * into k from contract_terms t where t.vendor = new.vendor and t.starts <= current_date order by t.ends desc limit 1;
  if not found or k.ends < current_date then return null; end if;
  needed := k.nte + new.amount - contract_left(k.contract);
  if needed <= k.nte then return null; end if;
  if coalesce(k.first_nte, k.nte) >= 1000000 and needed > coalesce(k.first_nte, k.nte) * 1.25 then
    update requisitions set note = format('%s The contract started at %s, and Tex. Educ. Code § 44.0411(d) does not allow a contract of $1 million or more to go up by more than 25 percent. Purchasing rebids it.',
      new.note, money_text(coalesce(k.first_nte, k.nte))) where id = new.id;
    return null;
  end if;
  perform _publish('procurement.contract.limit_reached', jsonb_build_object('contract', k.contract, 'key', (select key from records where id = k.contract),
    'vendor', (select name from records where id = k.vendor), 'limit', k.nte, 'needed', needed, 'requisition', new.id), new.trace);
  return null;
end $$;
create trigger requisitions_over_limit_new after insert on requisitions for each row when (new.status = 'Stopped: over contract limit') execute function _contract_limit_reached();
create trigger requisitions_over_limit after update of status on requisitions for each row
  when (new.status = 'Stopped: over contract limit' and old.status is distinct from new.status) execute function _contract_limit_reached();

-- Board and Governance hears it: one item for each contract and limit. The amount is the new limit, and Board Services or
-- Purchasing may change it before the meeting. No forecast is made up.
create function governance_on_contract_limit(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb; ref text; at numeric;
begin
  select payload into e from events where id = p_event;
  ref := (e ->> 'contract') || ':' || (e ->> 'limit'); at := (e ->> 'needed')::numeric;
  update agenda_items set amount = greatest(amount, at), updated_at = now() where source_kind = 'contract_limit' and source_ref = ref and status = 'Proposed' and meeting is null;
  perform _gov_propose(p_event, 'contract_limit', ref, format('Raise the limit on contract %s with %s', e ->> 'key', e ->> 'vendor'), 'approval', 'Purchasing', at,
    format('Purchase %s would pass the contract''s Board-approved limit of %s. The smallest limit that covers it is %s.', e ->> 'requisition', money_text((e ->> 'limit')::numeric), money_text(at)),
    'Approve the new limit as presented.');
end $$;

-- ------------------------------------------------------------------ what the Board decided, back in Purchasing
create function _tell_board_decided(p_people uuid[], p_what text, p_action text, p_next text, p_event bigint) returns void
language sql security definer set search_path = public as $$
  select notify(x, 'procurement.board_decided', jsonb_build_object('what', p_what, 'action', p_action, 'next', p_next), p_event) from (select distinct unnest(p_people) x) y where x is not null
$$;
create function procurement_on_board_approved(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb; q requisitions; c record; k contract_terms; cid uuid; said text; n int := 0;
begin
  select payload into e from events where id = p_event;
  said := e ->> 'board_action';
  if e ->> 'source' = 'requisition' then
    update requisitions set board_amount = coalesce((e ->> 'amount')::numeric, amount), board_action = said, board_at = now() where id = e ->> 'ref' returning * into q;
    if q.id is null then return; end if;
    perform _tell_board_decided(array[q.requested_by] || case when q.status = 'Pending approval' and _board_said_yes(q) then
        (select array_agg(w.id) from _who_may('procurement.po.approve', case when q.dept_approved_by is not null then 'purchasing' else q.department end, _staff_part(q.amount),
           array_remove(array[q.requested_by, q.dept_approved_by], null)) w) end,
      format('%s, %s', q.id, q.title), said, case when q.status = 'Pending approval' then 'The purchase order can be issued now.' else format('The purchase is %s.', q.status) end, p_event);
  elsif e ->> 'source' = 'solicitation' then
    update solicitations set board_action = said where id = e ->> 'ref' and status = 'Awarded';
    if not found then return; end if;
    perform _tell_board_decided((select array_agg(w.id) from _who_may('procurement.contract.save', dept_for('purchasing')) w), 'the award of ' || (e ->> 'ref'), said, 'Record the contract, and the purchase it was for is released.', p_event);
  elsif e ->> 'source' = 'contract_limit' then
    cid := split_part(e ->> 'ref', ':', 1)::uuid;
    if (e ->> 'amount') is null then return; end if;
    update contract_terms set nte = greatest(nte, (e ->> 'amount')::numeric), board_action = said where contract = cid returning * into k;
    if k.contract is null then return; end if;
    for q in select * from requisitions where vendor = k.vendor and status = 'Stopped: over contract limit' order by created_at loop
      select * into c from requisition_checks(q.vendor, q.account, q.amount);
      continue when c.status = q.status;
      -- what the Board saw was the limit and the purchase that needed it, so this vote doesn't stand in for a purchase's own
      update requisitions set status = c.status, note = c.note, contract = c.contract where id = q.id;
      perform _publish('procurement.requisition.released', jsonb_build_object('requisition', q.id, 'contract', k.contract, 'status', c.status), p_event);
      perform _tell_board_decided(array[q.requested_by], 'a higher contract limit', said, format('%s is %s.', q.id, lower(c.status)), p_event);
      n := n + 1;
    end loop;
    perform write_audit('procurement.contract.limit', 'Allowed', format('%s now %s (%s); %s purchase(s) checked again', (select key from records where id = k.contract), money_text(k.nte), said, n));
  end if;
end $$;

-- Capital Projects: the Board's action is on the change order, so nobody types it in again
create function capital_on_board_approved(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb; c change_orders;
begin
  select payload into e from events where id = p_event;
  if e ->> 'source' <> 'change_order' then return; end if;
  update change_orders set board_action = e ->> 'board_action', note = format('%s. Approve it to change the project budget.', e ->> 'board_action')
   where id = e ->> 'ref' and status = 'Needs board approval' returning * into c;
  if c.id is null then return; end if;
  perform notify(w.id, 'capital.board_decided', jsonb_build_object('what', format('change order %s', c.id), 'action', e ->> 'board_action'), p_event)
    from _who_may('capital.change_order.approve', dept_for('capital'), null, array_remove(array[c.submitted_by], null)) w;
end $$;
do $$ begin
  perform pg_temp.swap('approve_change_order(text,text)', $x$  short := co.amount$x$, $x$  p_board_action := coalesce(nullif(trim(p_board_action), ''), co.board_action);
  short := co.amount$x$);
end $$;

-- ================================================================== Technology: people starting and leaving, and orders to place
alter table it_tickets add column about uuid references people(id) on delete set null, add column about_what text check (about_what in ('Starting', 'Leaving'));
comment on column it_tickets.about is 'The person whose accounts and equipment this ticket is for, when Human Resource''s record opened it (0355).';

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'leaver_ticket_days', '7'::jsonb, 'District practice.', 'Human Resources', 'Tell Technology someone is leaving (days before)',
  'How many days before someone''s last day Technology gets a ticket to close their accounts and collect equipment. Until then only Human Resource''s own screens show that they are leaving. A dismissal tells Technology at once.',
  'number', 'department:human_resources', 0, 60 from organizations o on conflict do nothing;

create function _it_people_ticket(p_person uuid, p_what text, p_title text, p_detail text, p_due timestamptz, p_priority text, p_event bigint) returns text
language plpgsql security definer set search_path = public as $$
declare tid text; ev bigint;
begin
  if not exists (select 1 from org_stacks where stack_id = 'technology') then return null; end if;
  update it_tickets set due_at = p_due, detail = p_detail, priority = p_priority where about = p_person and about_what = p_what and status not in ('Resolved', 'Closed') returning id into tid;
  if tid is not null then return tid; end if;
  insert into it_tickets (title, detail, category, priority, status, requester, channel, due_at, about, about_what, trace)
    values (p_title, p_detail, 'Account and access', p_priority, 'New', 'Human Resources', 'Human Resources', p_due, p_person, p_what, p_event) returning id into tid;
  ev := _publish('technology.ticket.opened', jsonb_build_object('ticket', tid, 'priority', p_priority, 'location', null, 'assigned_to', null), p_event);
  perform notify(p.id, 'technology.account_work', jsonb_build_object('what', p_title, 'ticket', tid, 'due', to_char(p_due at time zone _tz(), 'FMMonth FMDD')), ev)
    from people p where p.active and p.level between 1 and 5 and p.id in (select a.person_id from role_assignments a join catalog_departments d on d.department_id = a.department_id and d.app_id = 'technology' where assignment_active(a))
     and has_capability(p.id, 'technology.ticket.assign');
  return tid;
end $$;

create function technology_on_hired(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb; p people; starts date;
begin
  select payload into e from events where id = p_event;
  select * into p from people where id = (e ->> 'person')::uuid;
  if p.id is null then return; end if;
  starts := coalesce((e ->> 'starts')::date, _access_today());
  if starts < _access_today() - 14 then return; end if;   -- someone who started long ago and is only now recorded has their accounts
  update it_tickets set status = 'Closed', resolved_at = now(), resolution = 'They were hired again.' where about = p.id and about_what = 'Leaving' and status not in ('Resolved', 'Closed');
  perform _it_people_ticket(p.id, 'Starting', format('Set up accounts and equipment: %s', p.full_name),
    format('Starts %s as %s. They need a district email and network account, and any equipment the job uses. Their K12 Stack account links itself the first time they sign in with that email.',
      to_char(starts, 'FMMonth FMDD, YYYY'), coalesce((select title from positions where code = e ->> 'position'), p.title, 'staff')),
    (starts::timestamp + interval '8 hours') at time zone _tz(), 'Medium', p_event);
end $$;

-- "leaving soon" is raised once: at the district's number of days before, or at once when notice is shorter. It carries no reason.
create function technology_on_leaving(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare ev events; p people; last_ date; done boolean;
begin
  select * into ev from events where id = p_event;
  select * into p from people where id = (ev.payload ->> 'person')::uuid;
  if p.id is null then return; end if;
  if ev.name = 'people.employee.notice_cancelled' then
    update it_tickets set status = 'Closed', resolved_at = now(), resolution = 'They are staying.' where about = p.id and about_what = 'Leaving' and status not in ('Resolved', 'Closed');
    return;
  end if;
  last_ := (ev.payload ->> 'last_day')::date; done := ev.name = 'people.employee.terminated';
  if done and exists (select 1 from it_tickets where about = p.id and about_what = 'Leaving' and created_at > now() - interval '90 days') then return; end if;
  perform _it_people_ticket(p.id, 'Leaving', format('Close accounts and collect equipment: %s', p.full_name),
    format('Last day %s. Close their district email and network account and collect their equipment, after Human Resource checks for a legal hold. %s', to_char(last_, 'FMMonth FMDD, YYYY'),
      case when done then 'Their K12 Stack access has ended.' else 'Their K12 Stack access ends by itself that day.' end),
    case when done then now() else (last_::timestamp + interval '17 hours') at time zone _tz() end, case when done then 'High' else 'Medium' end, p_event);
end $$;

alter table staff_departures add column told_technology_at timestamptz;
create function _leaving_soon() returns int
language plpgsql security definer set search_path = public as $$
declare d record; n int := 0; days int := coalesce((_setting('leaver_ticket_days') #>> '{}')::int, 7);
begin
  for d in select * from staff_departures where status = 'Planned' and told_technology_at is null and last_day <= _access_today() + days for update loop
    update staff_departures set told_technology_at = now() where id = d.id;
    perform _publish('people.employee.leaving_soon', jsonb_build_object('person', d.person, 'last_day', d.last_day), null);
    n := n + 1;
  end loop;
  return n;
end $$;
do $$ begin
  perform pg_temp.swap('hr_access_sweep()', $x$  return jsonb_build_object('ended', n, 'left_before', n_old);$x$, $x$  return jsonb_build_object('ended', n, 'left_before', n_old, 'leaving_soon', _leaving_soon());$x$);
end $$;
-- Notice shorter than that tells Technology the same minute, and a new last day moves the ticket
create function _leaving_recorded() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' or new.status <> 'Planned' or new.ends_at <= now() then return null; end if;
  if tg_op = 'UPDATE' and new.last_day is distinct from old.last_day and new.told_technology_at is not null then
    perform _publish('people.employee.leaving_soon', jsonb_build_object('person', new.person, 'last_day', new.last_day), null);
  elsif new.told_technology_at is null then perform _leaving_soon(); end if;
  return null;
end $$;
create trigger staff_departures_soon after insert or update of last_day on staff_departures for each row execute function _leaving_recorded();

create function technology_on_po_released(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb; p purchase_orders;
begin
  select payload into e from events where id = p_event;
  select * into p from purchase_orders where id = e ->> 'po';
  if p.id is null or not exists (select 1 from catalog_departments where app_id = 'technology' and department_id = p.department) then return; end if;
  perform notify(x.id, 'technology.order_ready', jsonb_build_object('po', p.id, 'title', coalesce((select title from requisitions where id = p.requisition), 'a purchase')), p_event)
    from people x where x.active and x.level between 1 and 5 and x.id is distinct from p.issued_by
     and x.id in (select a.person_id from role_assignments a where a.department_id = p.department and assignment_active(a)) and has_capability(x.id, 'technology.purchase.place');
end $$;

-- ================================================================== Human Resource: the leaver's checklist
-- Two lines the law puts on the employer's side, with no date: how long the district has is for counsel to confirm.
create function people_on_terminated(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb;
begin
  select payload into e from events where id = p_event;
  update departure_checklists set items = items || jsonb_build_array(
      jsonb_build_object('item', 'Report the end of employment to TRS', 'authority', 'UNVERIFIED — LEGAL REVIEW REQUIRED (which report, and by when)', 'done', false),
      jsonb_build_object('item', 'Tell the health plan, so it sends the COBRA notice', 'authority', 'UNVERIFIED — LEGAL REVIEW REQUIRED (by when)', 'done', false))
   where id = (select id from departure_checklists where person_id = (e ->> 'person')::uuid and status = 'open' order by created_at desc limit 1) and not items @> '[{"item": "Report the end of employment to TRS"}]';
end $$;

create function tick_departure_item(p_checklist uuid, p_item int, p_done boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; c departure_checklists; line jsonb; all_done boolean;
begin
  a := authorize('people.employee.terminate', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from departure_checklists where id = p_checklist for update;
  if c.id is null or p_item is null or p_item < 0 or p_item >= jsonb_array_length(c.items) then return jsonb_build_object('allowed', false, 'reason', 'Choose a line of the checklist.'); end if;
  line := c.items -> p_item;
  line := (line - 'done_at' - 'done_by' - 'note') || jsonb_strip_nulls(jsonb_build_object('done', coalesce(p_done, false),
    'done_at', case when p_done then to_jsonb(now()) end, 'done_by', case when p_done then to_jsonb(current_person_id()) end, 'note', to_jsonb(nullif(left(trim(coalesce(p_note, '')), 300), ''))));
  c.items := jsonb_set(c.items, array[p_item::text], line);
  select bool_and(coalesce((x ->> 'done')::boolean, false)) into all_done from jsonb_array_elements(c.items) x;
  update departure_checklists set items = c.items, status = case when all_done then 'complete' else 'open' end where id = c.id;
  perform write_audit('people.departure.check', 'Allowed', format('%s: %s', line ->> 'item', case when p_done then 'done' else 'not done' end));
  return a || jsonb_build_object('id', c.id, 'complete', all_done);
end $$;
do $$ begin
  perform pg_temp.swap('people_leaving()', $x$          'recorded_by', _hr8_place(b.full_name)) order by d.ends_at desc), '[]')$x$, $x$          'recorded_by', _hr8_place(b.full_name),
          'checklist', (select jsonb_build_object('id', c.id, 'complete', c.status = 'complete',
              'items', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('item', x.v ->> 'item', 'authority', x.v ->> 'authority', 'done', coalesce((x.v ->> 'done')::boolean, false), 'note', x.v ->> 'note',
                  'done_by', (select _hr8_place(w.full_name) from people w where w.id::text = x.v ->> 'done_by'))) order by x.n) from jsonb_array_elements(c.items) with ordinality x(v, n)))
            from departure_checklists c where c.person_id = d.person order by c.created_at desc limit 1)) order by d.ends_at desc), '[]')$x$);
end $$;

-- ================================================================== Rentals, Safety, Transportation: tell the people whose step is next
create function rentals_on_org_registered(p_event bigint) returns void
language sql security definer set search_path = public as $$
  select notify(w.id, 'rentals.org_waiting', jsonb_build_object('name', o.name), p_event)
    from events e join rental_orgs o on o.id = (e.payload ->> 'org')::uuid, _who_may('rentals.org.verify', dept_for('rentals')) w where e.id = p_event
$$;
create function _campus_leaders(p_campus uuid) returns setof uuid
language sql stable security definer set search_path = public as $$
  select distinct a.person_id from org_units u join role_assignments a on a.department_id = u.id and assignment_active(a)
    join people p on p.id = a.person_id and p.active join roles r on r.name = a.role and r.base in ('Principal', 'Assistant Principal')
   where u.kind = 'campus' and u.location = p_campus
$$;
create function safety_on_notice_due(p_event bigint) returns void
language sql security definer set search_path = public as $$
  -- never what happened: only that a notice waits, and where
  select notify(x.id, 'safety.notice_to_send', jsonb_build_object('audience', lower(e.payload ->> 'audience'), 'campus', coalesce(_ss_campus_name((e.payload ->> 'campus')::uuid), 'the district')), p_event)
    from events e, lateral (select _campus_leaders((e.payload ->> 'campus')::uuid) id union select w.id from _who_may('safety.incident.record', dept_for('safety')) w) x
   where e.id = p_event and x.id is distinct from e.actor
$$;
create function campus_on_bus_incident(p_event bigint) returns void
language sql security definer set search_path = public as $$
  select notify(l, 'transportation.bus_incident', jsonb_build_object('kind', lower(e.payload ->> 'kind'), 'campus', coalesce(_ss_campus_name(c.id), 'your campus')), p_event)
    from events e, lateral (select distinct (s ->> 'campus')::uuid id from jsonb_array_elements(coalesce(e.payload -> 'students', '[]')) s where s ->> 'campus' is not null) c,
         lateral _campus_leaders(c.id) l
   where e.id = p_event and l is distinct from e.actor
$$;

-- ================================================================== Communications: an absence reaches the family the same day
create table absence_notices (
  id         uuid primary key default gen_random_uuid(),
  student    uuid not null references students(id) on delete cascade,
  day        date not null,
  status     text not null default 'Waiting' check (status in ('Waiting', 'Sent', 'Not needed', 'No one to tell')),
  told       int not null default 0,
  event      bigint references events(id),
  created_at timestamptz not null default now(),
  decided_at timestamptz
);
select _org_table('absence_notices');
create unique index absence_notices_once on absence_notices (org_id, student, day);
revoke all on absence_notices from anon, authenticated;
comment on table absence_notices is 'One line for each unexcused absence whose family is told the same day, if the district turns it on (0355).';

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, x.key, x.value, 'District practice. The notices that Tex. Educ. Code ch. 25 asks for are separate: UNVERIFIED — LEGAL REVIEW REQUIRED.', 'Attendance', x.label, x.about, x.kind, 'department:student_services', x.lo, x.hi
  from organizations o, (values
    ('absence_email_on', 'false'::jsonb, 'Email families about an absence the same day', 'When it is on, each adult who may receive a student''s information gets an email on the day of an unexcused absence with no note. It names no student and no reason: they sign in to see it.', 'boolean', null::numeric, null::numeric),
    ('absence_email_hour', '11'::jsonb, 'Send absence emails at (hour)', 'The hour of the school day when the emails go, in the district''s time zone. An absence corrected before then sends nothing.', 'number', 8, 17)) x(key, value, label, about, kind, lo, hi)
on conflict do nothing;

create function communications_on_absence(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb;
begin
  select payload into e from events where id = p_event;
  if not coalesce((_setting('absence_email_on') #>> '{}')::boolean, false) or coalesce((e ->> 'excused')::boolean, false) or (e ->> 'day')::date <> _access_today() then return; end if;
  insert into absence_notices (student, day, event) values ((e ->> 'student')::uuid, (e ->> 'day')::date, p_event) on conflict (org_id, student, day) do nothing;
end $$;

-- The hourly sweep sends them after the district's hour, once the roll has had time to be corrected
create function absence_notice_sweep() returns int
language plpgsql security definer set search_path = public as $$
declare r record; g record; n int; sent int := 0; site text;
begin
  if not coalesce((_setting('absence_email_on') #>> '{}')::boolean, false)
     or extract(hour from now() at time zone _tz()) < coalesce((_setting('absence_email_hour') #>> '{}')::int, 11) then return 0; end if;
  site := rtrim(coalesce(nullif(_setting('portal_base_url') #>> '{}', ''), 'https://app.k12stack.org'), '/') || '/#/family';
  for r in select * from absence_notices where status = 'Waiting' order by created_at for update skip locked loop
    if r.day <> _access_today() or coalesce(_att_kind(_daily_code(r.student, r.day)), '') <> 'absent'
       or exists (select 1 from absence_notes a where a.student = r.student and r.day between a.day_from and a.day_to) then
      update absence_notices set status = 'Not needed', decided_at = now() where id = r.id; continue;
    end if;
    n := 0;
    for g in select x.channel_hints h from student_guardians_audience(jsonb_build_object('students', jsonb_build_array(r.student))) x loop
      if _queue_email('family:absence', null, g.h ->> 'email', g.h ->> 'name',
           case when g.h ->> 'language' = 'es' then 'Ausencia de hoy' else 'An absence today' end,
           case when g.h ->> 'language' = 'es'
             then format('Un estudiante a su cargo fue marcado ausente hoy, %s, y la escuela no tiene una nota. Inicie sesión para verlo o enviar una nota.', to_char(r.day, 'DD/MM/YYYY'))
             else format('A student in your care was marked absent today, %s, and the school has no note. Sign in to see it or to send a note.', to_char(r.day, 'FMMonth FMDD')) end,
           site, case when g.h ->> 'language' = 'es' then 'Abrir K12 Stack' else 'Open K12 Stack' end) is not null then n := n + 1; end if;
    end loop;
    update absence_notices set status = case when n > 0 then 'Sent' else 'No one to tell' end, told = n, decided_at = now() where id = r.id;
    sent := sent + n;
  end loop;
  return sent;
end $$;
do $$ begin
  perform pg_temp.swap('sweep_all_organizations()', $x$'architect_turns', _close_turns(),$x$, $x$'architect_turns', _close_turns(), 'absences', absence_notice_sweep(),$x$);
end $$;

-- ================================================================== the list of links, and what it may hold
-- Taken off, because the work was already done another way and waiting for it was the mistake:
--   Finance on facilities.part.issued and technology.supply.used: the part's cost is on the work order, ticket and asset when
--     it is issued. The money was spent when the stock was bought; charging it to another department is a district's choice
--     that nothing here makes (docs/backlog.md).
--   Finance on finance.invoice.matched: an approved invoice waits in Payment runs by its own status.
--   Finance on people.position.vacated: people.position.saved already carries the vacancy to the position budget.
--   Payroll on people.calendar.saved: payroll reads the calendar's pay dates when it drafts a run.
--   Facilities on procurement.stock.low: the parts list reads the count itself; Purchasing drafts the reorder.
--   Purchasing on procurement.po.drafted: nothing raises it. The contract is checked when a purchase is sent and approved.
--   Purchasing on procurement.contract.limit_reached: Board and Governance hears it now.
delete from subscriptions where (stack, pattern) in (('finance', 'facilities.part.issued'), ('finance', 'technology.supply.used'), ('finance', 'finance.invoice.matched'),
  ('finance', 'people.position.vacated'), ('payroll', 'people.calendar.saved'), ('facilities', 'procurement.stock.low'), ('procurement', 'procurement.po.drafted'),
  ('procurement', 'procurement.contract.limit_reached'));
delete from event_inbox where status = 'Pending' and handled_at is null;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('procurement', 'governance.item.approved', 'Release the purchase the Board approved, or raise the contract''s limit', 'procurement_on_board_approved'),
  ('capital', 'governance.item.approved', 'Put the Board''s action on the change order, ready to approve', 'capital_on_board_approved'),
  ('governance', 'procurement.contract.limit_reached', 'Propose a higher contract limit for the Board', 'governance_on_contract_limit'),
  ('technology', 'people.employee.hired', 'Open a ticket for the new employee''s accounts and equipment', 'technology_on_hired'),
  ('technology', 'people.employee.leaving_soon', 'Open a ticket to close accounts and collect equipment', 'technology_on_leaving'),
  ('technology', 'people.employee.terminated', 'Open that ticket at once when there was no notice', 'technology_on_leaving'),
  ('technology', 'people.employee.notice_cancelled', 'Close the ticket when they stay', 'technology_on_leaving'),
  ('technology', 'procurement.po.released', 'Tell whoever has IT purchasing rights that an order is ready to place', 'technology_on_po_released'),
  ('people', 'people.employee.terminated', 'Add the retirement and health plan notices to the leaver''s checklist', 'people_on_terminated'),
  ('rentals', 'rentals.org.registered', 'Tell whoever verifies organizations that one is waiting', 'rentals_on_org_registered'),
  ('safety', 'safety.incident.notice_due', 'Tell campus leaders and Safety that a notice waits to be sent', 'safety_on_notice_due'),
  ('student', 'transportation.incident.reported', 'Tell the leaders of the student''s campus', 'campus_on_bus_incident'),
  ('communications', 'student.attendance.absent', 'Email the family the same day, if the district turns it on', 'communications_on_absence')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

alter table subscriptions alter column handler set not null;
comment on column subscriptions.handler is 'The function that does the work. A link is not listed until it has one (0355).';

-- ------------------------------------------------------------------ a hand-off that failed is seen, and can be tried again
create function failed_hand_offs() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) <> 6 then return jsonb_build_object('allowed', false, 'reason', 'Only a System Architect sees this.'); end if;
  return jsonb_build_object('allowed', true, 'failed', (select coalesce(jsonb_agg(jsonb_build_object('event', x.event_id, 'stack', x.stack, 'name', x.name, 'purpose', x.purpose, 'at', x.at, 'why', x.note) order by x.at desc), '[]')
    from (select i.event_id, i.stack, e.name, s.purpose, i.handled_at at, i.note from event_inbox i join events e on e.id = i.event_id left join subscriptions s on s.stack = i.stack and s.pattern = e.name
           where i.status = 'Failed' order by i.handled_at desc limit 50) x));
end $$;
create function retry_hand_off(p_event bigint, p_stack text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('system.hand_off.retry'); h text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select s.handler into h from event_inbox i join events e on e.id = i.event_id join subscriptions s on s.stack = i.stack and e.name like replace(s.pattern, '*', '%')
   where i.event_id = p_event and i.stack = p_stack and i.status = 'Failed' for update of i;
  if h is null then return jsonb_build_object('allowed', false, 'reason', 'That one isn''t waiting to be tried again.'); end if;
  begin
    execute format('select %s($1)', h::regproc) using p_event;
    update event_inbox set status = 'Handled', handled_at = now(), note = h where event_id = p_event and stack = p_stack;
    return a || jsonb_build_object('worked', true);
  exception when others then
    update event_inbox set handled_at = now(), note = left(h || ': ' || sqlerrm, 500) where event_id = p_event and stack = p_stack;
    return a || jsonb_build_object('worked', false, 'why', left(sqlerrm, 300));
  end;
end $$;

revoke all on function _staff_part(numeric), _board_said_yes(requisitions), _board_waiting_words(requisitions), _requisition_pending(), _contract_limit_reached(), governance_on_contract_limit(bigint),
  _tell_board_decided(uuid[], text, text, text, bigint), procurement_on_board_approved(bigint), capital_on_board_approved(bigint), _it_people_ticket(uuid, text, text, text, timestamptz, text, bigint),
  technology_on_hired(bigint), technology_on_leaving(bigint), _leaving_soon(), _leaving_recorded(), technology_on_po_released(bigint), people_on_terminated(bigint), rentals_on_org_registered(bigint),
  _campus_leaders(uuid), safety_on_notice_due(bigint), campus_on_bus_incident(bigint), communications_on_absence(bigint), absence_notice_sweep() from public, anon, authenticated;
revoke all on function tick_departure_item(uuid, int, boolean, text), failed_hand_offs(), retry_hand_off(bigint, text) from public, anon;
grant execute on function tick_departure_item(uuid, int, boolean, text), failed_hand_offs(), retry_hand_off(bigint, text) to authenticated;

select _hand_functions_to_app();
