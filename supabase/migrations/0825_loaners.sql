-- 0825 A loaner while a device is repaired, and a repair ticket from a damage record.
--
-- A loaner is handed out on the repair ticket, to the person who sent it or to the student who has the device being repaired.
-- When the repair closes, the loaner is due back that day and the person is told so; it is off the list only when somebody
-- says it is back, because closing a ticket doesn't put a laptop on a shelf. A student's loaner is also an ordinary
-- check-out (0378), so a student's items stay one list, and it can be taken back from either screen.
-- A device recorded as damaged on Check-out opens a ticket in one press. The ticket names the device, never the student.
--
--   hand_out_loaner(p_ticket, p_tag, p_to, p_due)   lends a device on a ticket ('Sender' or 'Student')
--   take_back_loaner(p_id, p_condition)             it is back (or lost, for a member of staff)
--   open_repair_ticket(p_loss)                      a ticket from a damage record
--   technology_loaners_screen(p_args)               Loaners: past due, out, back lately, damaged with no ticket
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn);
begin
  if position(p_from in d) = 0 then raise exception '0825: % is not the version this expects near: %', p_fn, left(p_from, 80); end if;
  execute replace(d, p_from, p_to);
end $$;

create table if not exists it_loaners (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  ticket text not null references it_tickets(id) on delete cascade,
  device uuid not null references records(id),
  person uuid references people(id),
  holder text not null,                                        -- the name as it was, or "A student"; never a student's name
  checkout uuid references checkouts(id) on delete set null,   -- a student's loaner is a check-out like any other
  condition_out text not null default 'Good',
  out_on date not null default _access_today(),
  out_by uuid references people(id),
  due_on date,                                                 -- blank: when the repair is done
  back_on date,
  back_by uuid references people(id),
  back_as text check (back_as in ('Returned', 'Lost')),
  condition_in text,
  check ((back_on is null) = (back_as is null))
);
select _org_table('it_loaners');
select _legal_hold_guard_on('it_loaners');
revoke select on it_loaners from authenticated;
create unique index if not exists it_loaners_one_ticket on it_loaners (ticket) where back_on is null;
create unique index if not exists it_loaners_one_device on it_loaners (device) where back_on is null;
create index if not exists it_loaners_ticket on it_loaners (ticket);

alter table checkout_losses add column if not exists ticket text references it_tickets(id) on delete set null;

-- The student who has the device a ticket is about: from the damage record it came from, or whoever has it checked out now.
create or replace function _it_ticket_student(t it_tickets) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce((select l.student from checkout_losses l where l.ticket = t.id and l.org_id = t.org_id order by l.recorded_at desc limit 1),
                  (select c.student from checkouts c where c.device = t.device and c.closed_on is null and c.org_id = t.org_id limit 1))
$$;

-- Who has it, as this person may read it: a student's name only for somebody who covers that campus on Check-out.
create or replace function _loaner_holder(l it_loaners) returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select case when _checkout_ok(s.campus) then s.first_name || ' ' || s.last_name else 'A student at ' || coalesce(_checkout_campus_name(s.campus), 'another campus') end
                     from checkouts c join students s on s.id = c.student where c.id = l.checkout), l.holder)
$$;

create or replace function _loaner_words(l it_loaners) returns text
language sql stable security definer set search_path = public as $$
  select (select r.key from records r where r.id = l.device) || case when l.back_on is not null then case l.back_as when 'Lost' then ' was lost by ' else ' came back from ' end || _loaner_holder(l) || ' ' || _gc_day(l.back_on)
    else ' is out to ' || _loaner_holder(l) || case when l.due_on is null then ', until the repair is done' when l.due_on < _access_today() then ', and was due back ' || _gc_day(l.due_on) else ', due back ' || _gc_day(l.due_on) end end || '.'
$$;

create or replace function hand_out_loaner(p_ticket text, p_tag text, p_to text default 'Sender', p_due date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t it_tickets; i record; st students; cid uuid; r jsonb; lid uuid; at_ text;
begin
  select * into t from it_tickets where id = p_ticket and org_id = current_org() for update;
  if t.id is null or not coalesce(has_capability(me, 'technology.ticket.work'), false) then
    return refuse('technology.loaner.out', 'Handing out a loaner on a ticket needs "Work tickets".', p_ticket); end if;
  if t.status in ('Resolved', 'Closed') then return jsonb_build_object('allowed', false, 'reason', t.id || ' is closed. Open it again, or hand the device out on Check-out.'); end if;
  if exists (select 1 from it_loaners where ticket = t.id and back_on is null) then return jsonb_build_object('allowed', false, 'reason', 'This ticket already has a loaner out. Take that one back first.'); end if;
  if p_due < _access_today() then return jsonb_build_object('allowed', false, 'reason', 'The due date can''t be in the past.'); end if;
  if coalesce(p_to, '') not in ('Sender', 'Student') then return jsonb_build_object('allowed', false, 'reason', 'Choose who it goes to.'); end if;
  select * into i from _checkout_find(p_tag);
  if i.id is null or i.what <> 'Device' then return jsonb_build_object('allowed', false, 'reason', 'No device has the tag ' || coalesce(nullif(trim(p_tag), ''), '(blank)') || '.'); end if;
  if i.id = t.device then return jsonb_build_object('allowed', false, 'reason', 'That is the device being repaired.'); end if;
  if i.status <> 'In service' then return jsonb_build_object('allowed', false, 'reason', format('It is listed as %s. Change that before it goes out.', lower(i.status))); end if;
  perform pg_advisory_xact_lock(hashtextextended(i.id::text, 378));
  select ticket into at_ from it_loaners where device = i.id and back_on is null;
  if at_ is not null then return jsonb_build_object('allowed', false, 'reason', i.code || ' is already out as a loaner on ' || at_ || '.'); end if;
  if exists (select 1 from it_tickets x where x.device = i.id and x.status not in ('Resolved', 'Closed')) then return jsonb_build_object('allowed', false, 'reason', i.code || ' has an open ticket of its own. Choose one that works.'); end if;
  if exists (select 1 from checkouts c where c.device = i.id and c.closed_on is null) then return jsonb_build_object('allowed', false, 'reason', i.code || ' is checked out to a student.'); end if;
  if p_to = 'Student' then
    select * into st from students where id = _it_ticket_student(t);
    if st.id is null then return jsonb_build_object('allowed', false, 'reason', 'No student is on record as having the device on this ticket.'); end if;
    r := check_out(st.campus, jsonb_build_array(jsonb_build_object('student', st.id, 'code', i.code)), p_due);
    if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
    if (r ->> 'done')::int <> 1 then return jsonb_build_object('allowed', false, 'reason', r -> 'results' -> 0 ->> 'reason'); end if;
    select id into cid from checkouts where device = i.id and closed_on is null;
  elsif t.requester_person is null and nullif(trim(coalesce(t.requester, '')), '') is null then
    return jsonb_build_object('allowed', false, 'reason', 'Nobody is on record as sending this ticket.');
  end if;
  insert into it_loaners (ticket, device, person, holder, checkout, out_by, due_on)
    values (t.id, i.id, case when p_to = 'Sender' then t.requester_person end,
            case when p_to = 'Student' then 'A student' else coalesce((select full_name from people where id = t.requester_person), t.requester) end, cid, me, p_due) returning id into lid;
  perform write_audit('technology.loaner.out', 'Allowed', t.id || '; ' || i.code);
  return jsonb_build_object('allowed', true, 'id', lid, 'words', (select _loaner_words(l) from it_loaners l where l.id = lid));
end $$;

create or replace function take_back_loaner(p_id uuid, p_condition text default 'Good') returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); l it_loaners; c checkouts; r jsonb; tag text;
begin
  select * into l from it_loaners where id = p_id and org_id = current_org() for update;
  if l.id is null or not coalesce(has_capability(me, 'technology.ticket.work'), false) then
    return refuse('technology.loaner.in', 'Taking back a loaner needs "Work tickets".', p_id::text); end if;
  if l.back_on is not null then return jsonb_build_object('allowed', false, 'reason', 'That loaner is already off the list.'); end if;
  if coalesce(p_condition, '') not in ('New', 'Good', 'Worn', 'Damaged', 'Lost') then return jsonb_build_object('allowed', false, 'reason', 'Choose a condition from the list.'); end if;
  select key into tag from records where id = l.device;
  select * into c from checkouts where id = l.checkout and closed_on is null;
  if c.id is not null then
    if p_condition = 'Lost' then return jsonb_build_object('allowed', false, 'reason', 'A student has this one. Record it as lost from the student''s list on Check-out.'); end if;
    r := check_in(c.campus, jsonb_build_array(jsonb_build_object('checkout', c.id, 'condition', p_condition)));   -- its trigger closes the loaner
    if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
    if (r ->> 'done')::int <> 1 then return jsonb_build_object('allowed', false, 'reason', r -> 'results' -> 0 ->> 'reason'); end if;
  else
    update it_loaners set back_on = _access_today(), back_by = me, back_as = case when p_condition = 'Lost' then 'Lost' else 'Returned' end, condition_in = nullif(p_condition, 'Lost') where id = l.id;
    if p_condition = 'Lost' then update records set data = data || '{"status": "Lost"}', updated_by = me, updated_at = now() where id = l.device and kind = 'device'; end if;
  end if;
  perform write_audit('technology.loaner.in', 'Allowed', l.ticket || '; ' || tag || '; ' || p_condition);
  return jsonb_build_object('allowed', true, 'id', l.id, 'words', (select _loaner_words(x) from it_loaners x where x.id = l.id));
end $$;

-- A student's loaner taken back, or lost, on Check-out is off this list too.
create or replace function _checkout_loaner_back() returns trigger language plpgsql security definer set search_path = public as $$
begin
  update it_loaners set back_on = new.closed_on, back_by = new.closed_by, back_as = case when new.closed_as = 'Lost' then 'Lost' else 'Returned' end, condition_in = new.condition_in
   where checkout = new.id and back_on is null;
  return null;
end $$;
drop trigger if exists checkout_loaner_back on checkouts;
create trigger checkout_loaner_back after update of closed_on on checkouts for each row
  when (old.closed_on is null and new.closed_on is not null) execute function _checkout_loaner_back();

-- The repair is done, so the loaner is due back today, whoever closed the ticket.
create or replace function _ticket_loaner_due() returns trigger language plpgsql security definer set search_path = public as $$
begin
  with l as (update it_loaners set due_on = _access_today() where ticket = new.id and back_on is null and (due_on is null or due_on > _access_today()) returning checkout)
  update checkouts c set due_on = _access_today() from l where c.id = l.checkout and c.closed_on is null;
  return null;
end $$;
drop trigger if exists ticket_loaner_due on it_tickets;
create trigger ticket_loaner_due after update of status on it_tickets for each row
  when (new.status in ('Resolved', 'Closed') and old.status not in ('Resolved', 'Closed')) execute function _ticket_loaner_due();

create or replace function _loaner_due_words(p_ticket text) returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select ' The loaner, ' || r.key || ', is due back now.' from it_loaners l join records r on r.id = l.device where l.ticket = p_ticket and l.back_on is null), '')
$$;

-- What a ticket shows about its loaner, for the people who work it.
create or replace function _it_ticket_loaner(t it_tickets, me uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when _it_side(me) or coalesce(reads_all(), false) then jsonb_strip_nulls(jsonb_build_object(
    'id', l.id, 'words', _loaner_words(l), 'late', l.back_on is null and l.due_on < _access_today(), 'out', l.id is not null and l.back_on is null,
    'may_hand', has_capability(me, 'technology.ticket.work') and t.status not in ('Resolved', 'Closed') and (l.id is null or l.back_on is not null),
    'may_take', has_capability(me, 'technology.ticket.work') and l.id is not null and l.back_on is null,
    'to', case when has_capability(me, 'technology.ticket.work') then
      (case when t.requester_person is not null or nullif(trim(coalesce(t.requester, '')), '') is not null then jsonb_build_array(jsonb_build_object('value', 'Sender', 'label', coalesce(t.requester, 'The person who sent it') || ', who sent it')) else '[]'::jsonb end)
      || case when _it_ticket_student(t) is not null then jsonb_build_array(jsonb_build_object('value', 'Student', 'label', 'The student who has the device')) else '[]'::jsonb end end)) end
  from (select 1) one left join lateral (select * from it_loaners x where x.ticket = t.id order by x.back_on is null desc, x.out_on desc, x.id limit 1) l on true
$$;

create or replace function open_repair_ticket(p_loss uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l checkout_losses; c checkouts; s students; d records; r jsonb;
begin
  select * into l from checkout_losses where id = p_loss and org_id = current_org() for update;
  select * into s from students where id = l.student;
  if l.id is null or not _checkout_ok(s.campus) then return refuse('technology.checkout.repair', 'That damage record isn''t at one of your campuses here.', p_loss::text); end if;
  if l.ticket is not null then return jsonb_build_object('allowed', true, 'id', l.ticket, 'already', true); end if;
  select * into c from checkouts where id = l.checkout; select * into d from records where id = c.device;
  if l.kind <> 'Damaged' or l.status <> 'Recorded' or d.id is null then return jsonb_build_object('allowed', false, 'reason', 'A repair ticket is for a damaged device. Books and lost items have none.'); end if;
  r := create_it_ticket('Repair ' || d.name || ' (' || d.key || ')', 'Recorded as damaged on Check-out ' || _gc_day((l.recorded_at at time zone _tz())::date) || '.' || coalesce(' ' || l.label || '.', ''),
                        'Device', 'Medium', d.data ->> 'location', null, d.key, null, 'Check-out', null);
  if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
  update checkout_losses set ticket = r ->> 'id' where id = l.id;
  perform write_audit('technology.checkout.repair', 'Allowed', r ->> 'id');
  return jsonb_build_object('allowed', true, 'id', r ->> 'id');
end $$;

-- ===== Where the older functions learn about it =====
do $do$ begin
  perform pg_temp.swap('check_out(uuid,jsonb,date)', $x$elsif i.what <> 'Title' and i.campus is distinct from p_campus then$x$, $x$elsif exists (select 1 from it_loaners b where b.device = i.id and b.back_on is null) then why := 'It is out as a loaner on a repair ticket. Take it back first.';
    elsif i.what <> 'Title' and i.campus is distinct from p_campus then$x$);
  perform pg_temp.swap('change_device(text,jsonb,text)', $x$    nu := nu || jsonb_build_object('retired_on', current_date, 'retired_why', why);$x$, $x$    if exists (select 1 from it_loaners b where b.device = d.id and b.back_on is null) then
      return refuse('technology.device.manage', d.key || ' is out as a loaner. Take it back on Loaners first.', d.key); end if;
    nu := nu || jsonb_build_object('retired_on', current_date, 'retired_why', why);$x$);
  perform pg_temp.swap('it_device(text)', $x$    'open_tickets',$x$, $x$    'loaner', (select _loaner_words(b) from it_loaners b where b.device = d.id and b.back_on is null),
    'open_tickets',$x$);
  perform pg_temp.swap('it_ticket_card(text)', $x$    'next', _it_ticket_next(t, me, may_assign),$x$, $x$    'next', _it_ticket_next(t, me, may_assign),
    'loaner', _it_ticket_loaner(t, me),$x$);
  perform pg_temp.swap('_it_ticket_changed(text,text,text)', $x$or say it isn''t fixed.');$x$, $x$or say it isn''t fixed.' || _loaner_due_words(t.id));$x$);
  perform pg_temp.swap('_it_ticket_changed(text,text,text)', $x$IT closed it. Open the ticket to see what was done.');$x$, $x$IT closed it. Open the ticket to see what was done.' || _loaner_due_words(t.id));$x$);
  perform pg_temp.swap('checkout_overview(uuid,text)', $x$j ->> 'name' as name
       from checkout_losses l$x$, $x$j ->> 'name' as name, l.ticket, l.kind = 'Damaged' and k.device is not null and l.ticket is null as may_repair
       from checkout_losses l$x$);
end $do$;

-- ===== The Loaners screen, the same on the website and the phone =====
create or replace function technology_loaners_screen(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); work boolean := coalesce(has_capability(current_person_id(), 'technology.ticket.work'), false); today date := _access_today(); scope uuid[]; t it_tickets; j jsonb; out_rows jsonb; back jsonb;
  cond jsonb := '[{"value":"Good","label":"Good"},{"value":"Worn","label":"Worn"},{"value":"Damaged","label":"Damaged"},{"value":"Lost","label":"Lost"}]';
begin
  if not coalesce(app_staff('technology') or reads_all(), false) then return null; end if;
  if p_args ->> 'ref' is not null then
    select * into t from it_tickets where id = p_args ->> 'ref' and org_id = current_org();
    if t.id is null or not coalesce(_it_ticket_visible(t, me), false) then return null; end if;
    j := _it_ticket_loaner(t, me);
    return jsonb_build_object('title', 'Loaner for ' || t.id, 'intro', t.title, 'back', jsonb_build_object('screen', 'Loaners', 'label', 'Loaners'),
      'note', case when (j ->> 'may_hand')::boolean then 'When the repair is closed, the loaner is due back that day and the person who sent the ticket is told.' end,
      'actions', case when (j ->> 'may_hand')::boolean and jsonb_array_length(coalesce(j -> 'to', '[]')) > 0 then jsonb_build_array(_gc_a('hand', 'Hand out a loaner', 'hand_out_loaner', jsonb_build_object('p_ticket', t.id), jsonb_build_array(
            _gc_f('p_tag', 'Its tag', 'text', true, null, '{"help":"The asset tag or the serial number."}'),
            _gc_f('p_to', 'Who takes it', 'choice', true, case when _it_ticket_student(t) is not null then 'Student' else 'Sender' end, jsonb_build_object('options', j -> 'to')),
            _gc_f('p_due', 'Due back', 'date', false, null, '{"help":"Leave it blank to lend it until the repair is done.","blank":"omit"}')), '{"style":"primary","submit":"Hand it out","done":"Handed out."}')) else '[]'::jsonb end,
      'sections', jsonb_build_array(_gc_sec('On this ticket', (select jsonb_agg(_gc_row(jsonb_build_object('id', l.id, 'title', _loaner_words(l), 'detail', concat_ws(' · ', 'Handed out ' || _gc_day(l.out_on), 'by ' || (select full_name from people where id = l.out_by), case when l.condition_in is not null then 'came back ' || lower(l.condition_in) end),
            'status', case when l.back_on is null and l.due_on < today then 'Past due' when l.back_on is null then 'Out' else l.back_as end, 'tone', case when l.back_on is null and l.due_on < today or l.back_as = 'Lost' then 'bad' when l.back_on is null then 'warn' else 'ok' end,
            'actions', case when work and l.back_on is null then jsonb_build_array(_gc_a('back', 'It is back', 'take_back_loaner', jsonb_build_object('p_id', l.id), jsonb_build_array(_gc_f('p_condition', 'Condition', 'choice', true, 'Good', jsonb_build_object('options', cond))), '{"submit":"Save","done":"Off the list."}')) end)) order by l.back_on nulls first, l.out_on desc)
          from it_loaners l where l.ticket = t.id), 'No loaner has gone out on this ticket.')));
  end if;
  scope := _checkout_scope(me);
  select jsonb_agg(_gc_row(jsonb_build_object('id', l.id, 'title', r.key || ' · ' || _loaner_holder(l), 'detail', concat_ws(' · ', l.ticket || ', ' || x.title, 'out since ' || _gc_day(l.out_on)),
           'value', case when l.due_on is null then 'When the repair is done' else 'Due ' || _gc_day(l.due_on) end, 'status', case when l.due_on < today then _n_words(today - l.due_on, 'day', 'days') || ' late' end, 'tone', case when l.due_on < today then 'bad' end,
           'open', jsonb_build_object('screen', 'Loaners', 'ref', l.ticket),
           'actions', case when work then jsonb_build_array(_gc_a('back', 'It is back', 'take_back_loaner', jsonb_build_object('p_id', l.id), jsonb_build_array(_gc_f('p_condition', 'Condition', 'choice', true, 'Good', jsonb_build_object('options', cond))), '{"submit":"Save","done":"Off the list."}')) end)
         || jsonb_build_object('late', coalesce(l.due_on < today, false))) order by l.due_on nulls last, r.key)
    into out_rows from (select * from it_loaners where back_on is null order by due_on nulls last limit 300) l join records r on r.id = l.device join it_tickets x on x.id = l.ticket;
  select jsonb_agg(_gc_row(jsonb_build_object('id', l.id, 'title', r.key || ' · ' || _loaner_holder(l), 'detail', l.ticket, 'value', _gc_day(l.back_on), 'status', case when l.back_as = 'Lost' then 'Lost' when l.condition_in = 'Damaged' then 'Damaged' end, 'tone', 'bad', 'open', jsonb_build_object('screen', 'Loaners', 'ref', l.ticket))) order by l.back_on desc, r.key)
    into back from (select * from it_loaners where back_on >= today - 30 order by back_on desc limit 100) l join records r on r.id = l.device;
  return jsonb_build_object('title', 'Loaners', 'intro', 'Devices lent while someone''s own is repaired. Hand one out from its ticket.',
    'tiles', jsonb_build_array(_gc_tile('Out now', jsonb_array_length(coalesce(out_rows, '[]'))::text), _gc_tile('Past due', (select count(*) from jsonb_array_elements(coalesce(out_rows, '[]')) z where (z ->> 'late')::boolean)::text,
        case when exists (select 1 from jsonb_array_elements(coalesce(out_rows, '[]')) z where (z ->> 'late')::boolean) then 'bad' else 'ok' end)),
    'sections', jsonb_build_array(
      _gc_sec('Past due', (select jsonb_agg(z - 'late' order by o) from jsonb_array_elements(coalesce(out_rows, '[]')) with ordinality u(z, o) where (z ->> 'late')::boolean), 'Nothing is late.'),
      _gc_sec('Out', (select jsonb_agg(z - 'late' order by o) from jsonb_array_elements(coalesce(out_rows, '[]')) with ordinality u(z, o) where not (z ->> 'late')::boolean), 'No other loaner is out.'),
      _gc_sec('Back in the last 30 days', back, 'None.'))
    || case when cardinality(scope) = 0 then '[]'::jsonb else jsonb_build_array(_gc_sec('Damaged devices with no repair ticket', (select jsonb_agg(_gc_row(jsonb_build_object('id', l.id, 'title', d.name || ' (' || d.key || ')', 'detail', concat_ws(' · ', l.label, 'recorded ' || _gc_day((l.recorded_at at time zone _tz())::date)),
          'actions', jsonb_build_array(_gc_a('repair', 'Open a repair ticket', 'open_repair_ticket', jsonb_build_object('p_loss', l.id), '[]', '{"done":"A repair ticket is open with Technology."}')))) order by l.recorded_at desc)
        from checkout_losses l join checkouts c on c.id = l.checkout join records d on d.id = c.device join students s on s.id = l.student where l.kind = 'Damaged' and l.status = 'Recorded' and l.ticket is null and s.campus = any (scope)), 'Every damaged device has a ticket.')) end);
end $$;

-- A loaner past due waits on whoever handed it out, on their list of what waits on them.
create or replace function technology_loaners_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language plpgsql stable security definer set search_path = public as $$
declare n int; d date;
begin
  if current_person_id() is null then return; end if;
  select count(*), min(due_on) into n, d from it_loaners where back_on is null and due_on < _access_today() and out_by = current_person_id();
  if n > 0 then return query select 'loaners-late', 'Loaners past due: ' || n, 'You handed them out. Open Loaners to see who has them, and mark each one when it is back.', d, '#/technology/loaners'; end if;
end $$;

select _register_provider('screen', 'technology.loaners', 'technology', 'technology_loaners_screen(jsonb)', 'technology/Loaners');
select _register_provider('todo', 'technology.loaners', 'technology', 'technology_loaners_todo(jsonb)', 'Loaners past due');
insert into app_menu_screens (stack, screen, needs) values
  ('technology', 'Loaners', array[]::text[]);
select _register_app_screen('technology', 'Loaners', 'Technology', 'Loaners', 'arrow.left.arrow.right', '_app_menu_may(text,text)', 46);

revoke all on function _it_ticket_student(it_tickets), _loaner_holder(it_loaners), _loaner_words(it_loaners), _checkout_loaner_back(), _ticket_loaner_due(), _loaner_due_words(text), _it_ticket_loaner(it_tickets, uuid),
  technology_loaners_screen(jsonb), technology_loaners_todo(jsonb), hand_out_loaner(text, text, text, date), take_back_loaner(uuid, text), open_repair_ticket(uuid) from public, anon, authenticated;
grant execute on function hand_out_loaner(text, text, text, date), take_back_loaner(uuid, text), open_repair_ticket(uuid) to authenticated;
select _hand_functions_to_app();
