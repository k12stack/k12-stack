-- 0358: a help desk that answers, and how-to guides (docs/work-orders/2026-12-23-help-desk-guides-directory.md).
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - a teacher who sent IT a ticket couldn't see it again: my_it_tickets answered "Technology tickets are for the Technology
--     department", and the only trace was the assistant's list of open requests, whose link opens the technicians' screen;
--   - nobody was told when IT fixed it, or when IT was waiting on them. There was no notice about a ticket at all;
--   - the two of them had nowhere to talk. A ticket had one note, and each new note replaced the last;
--   - that note was open to anyone: update_it_ticket checked a new status, priority or person, and never a note alone, so any
--     signed-in account could write one on any ticket, closed ones aside;
--   - and anyone on staff could read any ticket nobody had been given yet, by its number: _it_ticket_visible answered "unknown"
--     instead of "no" when a ticket had no technician, and it_ticket_card took that for yes;
--   - a ticket the help desk opened for someone by name was never that person's;
--   - there was no how-to guide anywhere. The written procedures (0277) are for technicians, and a teacher is refused.
--
-- What is built:
--   1. My tickets, for every staff member: what they sent, where it stands, the replies, and a way to answer, close it or say
--      it isn't fixed. my_it_tickets answers it, beside the technician's own list; it_ticket_card carries the replies.
--   2. Notices: IT answered, IT needs something from you, it is fixed; and to the technician, the person answered.
--   3. How-to guides. A department writes one; a second person in it approves before staff see it; the approved words stay up
--      while a new version waits. Staff search them, and the ones that fit are offered while a ticket is being written.
-- Not here: a ticket opened by email. It needs a mail service that receives, and the owner hasn't chosen one.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'help desk: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ================================================================== 1. my tickets
create table it_ticket_replies (
  id       uuid primary key default gen_random_uuid(),
  ticket   text not null references it_tickets(id) on delete cascade,
  person   uuid references people(id) deferrable,
  from_it  boolean not null,                 -- IT's side of the talk, or the person who asked
  body     text not null check (length(body) between 1 and 4000),
  at       timestamptz not null default now()
);
select _org_table('it_ticket_replies');
create index it_ticket_replies_ticket on it_ticket_replies (ticket, at);
create index it_tickets_requester on it_tickets (requester_person, created_at desc) where requester_person is not null;
select _legal_hold_guard_on('it_ticket_replies');
revoke all on it_ticket_replies from anon, authenticated;   -- read through my_it_tickets() and it_ticket_card()

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('technology.ticket_news', 'technology', 'News on a ticket you sent to IT', false, '{inapp,email}',
   'Your ticket {ticket}: {what}', '{next}', '#/campus/my-tickets?t={ticket}'),
  ('technology.ticket_answered', 'technology', 'Someone answered on a ticket you have', false, '{inapp}',
   '{ticket}: {what}', '{next}', '#/technology/my-work?t={ticket}')
on conflict (topic) do nothing;

-- Tells whoever asked. No title and no words from the ticket: a notice can be read on a locked phone or in an inbox.
create function _it_tell_requester(t it_tickets, p_what text, p_next text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if t.requester_person is null or t.requester_person is not distinct from current_person_id() then return; end if;
  perform notify(t.requester_person, 'technology.ticket_news', jsonb_build_object('ticket', t.id, 'what', p_what, 'next', p_next), t.trace);
end $$;

-- After IT's change (update_it_ticket): what the person who asked needs to hear, and nothing for a change that is IT's own
create function _it_ticket_changed(p_id text, p_was text, p_note text) returns void
language plpgsql security definer set search_path = public as $$
declare t it_tickets;
begin
  select * into t from it_tickets where id = p_id;
  if t.status = p_was and not (t.status = 'Waiting on requester' and nullif(trim(p_note), '') is not null) then return; end if;
  if t.status = 'Waiting on requester' then
    if nullif(trim(p_note), '') is not null then
      insert into it_ticket_replies (ticket, person, from_it, body) values (t.id, current_person_id(), true, left(trim(p_note), 4000));
    end if;
    perform _it_tell_requester(t, 'IT needs something from you', 'IT can''t go on until you answer. Open the ticket to read it and reply.');
  elsif t.status = 'Resolved' then
    perform _it_tell_requester(t, 'fixed', 'IT marked it fixed. Open the ticket to see what was done, close it, or say it isn''t fixed.');
  elsif t.status = 'Closed' then
    perform _it_tell_requester(t, 'closed', 'IT closed it. Open the ticket to see what was done.');
  end if;
end $$;

do $do$ begin
  perform pg_temp.swap('_it_ticket_visible(it_tickets,uuid)', 't.requester_person = me or t.created_by = me or t.assigned_to = me', 'coalesce(t.requester_person = me, false) or coalesce(t.created_by = me, false) or coalesce(t.assigned_to = me, false)');
  -- A note is work on the ticket, like a status. The person who asked answers with a reply instead.
  perform pg_temp.swap('update_it_ticket(text,text,text,uuid,text)', $x$  if t.status = 'Closed' then return$x$,
$x$  if not _it_side(me) then
    return refuse('technology.ticket.work', 'Technology works this ticket. To add something to a ticket you sent, reply to it on My tickets.', p_id);
  end if;
  if t.status = 'Closed' then return$x$);
  perform pg_temp.swap('update_it_ticket(text,text,text,uuid,text)', $x$  perform write_audit('technology.ticket.update', 'Allowed', concat_ws$x$,
$x$  perform _it_ticket_changed(p_id, t.status, p_note);
  perform write_audit('technology.ticket.update', 'Allowed', concat_ws$x$);
  -- Opened for someone by the name or work email of exactly one person on staff: it is that person's ticket
  perform pg_temp.swap('create_it_ticket(text,text,text,text,text,text,text,text,text,uuid)', 'case when p_requester is null then me end', 'case when p_requester is null then me else _it_who(p_requester) end');
end $do$;

-- IT's side of a ticket: whoever works, gives out, closes or takes in tickets, the help desk included
create function _it_side(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select has_capability(p_person, 'technology.ticket.work') or has_capability(p_person, 'technology.ticket.assign') or has_capability(p_person, 'technology.ticket.close') or has_capability(p_person, 'technology.ticket.create')
$$;
create function _it_who(p_name text) returns uuid
language sql stable security definer set search_path = public as $$
  select case when count(*) = 1 then min(id::text)::uuid end from people
   where active and level between 1 and 5 and belongs_to is null
     and (lower(email) = lower(trim(p_name)) or lower(regexp_replace(full_name, ' \((synthetic|demo)\)$', '')) = lower(trim(p_name)))
$$;

-- One ticket as the person who asked sees it: where it stands and whose move it is, with none of IT's costs or notes
create function _it_sent_json(t it_tickets) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', t.id, 'title', t.title, 'detail', coalesce(t.detail, ''), 'category', coalesce(t.category, ''),
    'status', t.status, 'created_at', t.created_at, 'resolved_at', t.resolved_at, 'resolution', coalesce(t.resolution, ''),
    'place', concat_ws(' · ', (select replace(r.name, ' (demo)', '') from records r where r.id = t.location), nullif(t.room, '')),
    'assignee', (select p.full_name from people p where p.id = t.assigned_to),
    'open', t.status not in ('Resolved', 'Closed'), 'waiting_on_me', t.status = 'Waiting on requester',
    'next', case
      when t.status = 'Closed' then 'Closed.'
      when t.status = 'Resolved' then 'IT marked it fixed. Close it, or say it isn''t fixed.'
      when t.status = 'Waiting on requester' then 'IT is waiting on your answer.'
      when t.assigned_to is null then 'Waiting for IT to give it to a technician.'
      when t.status = 'Waiting on parts' then 'Waiting on parts.'
      else (select p.full_name from people p where p.id = t.assigned_to) || ' has it.' end,
    'replies', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'who', case when r.person = t.requester_person then 'You' else coalesce(p.full_name, 'IT') end,
                    'mine', r.person is not distinct from t.requester_person, 'body', r.body, 'at', r.at) order by r.at, r.id), '[]')
                  from it_ticket_replies r left join people p on p.id = r.person where r.ticket = t.id),
    'may_reply', t.status <> 'Closed', 'may_close', t.status <> 'Closed', 'may_reopen', t.status = 'Resolved')
$$;

-- Everyone on staff now gets an answer. "sent" is what they asked IT for; "mine" and "waiting" stay the technician's lists.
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
  return jsonb_build_object('allowed', true, 'may_assign', assigner, 'works_tickets', assigner or worker,
    'sent', (select coalesce(jsonb_agg(_it_sent_json(x) order by (x.status not in ('Resolved', 'Closed')) desc, x.created_at desc, x.id desc), '[]')
               from (select t.* from it_tickets t where t.org_id = current_org() and t.requester_person = me
                      order by (t.status not in ('Resolved', 'Closed')) desc, t.created_at desc limit 100) x),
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

do $do$ begin
  perform pg_temp.swap('it_ticket_card(text)', $x$    'next', _it_ticket_next(t, me, may_assign),$x$, $x$    'next', _it_ticket_next(t, me, may_assign),
    'replies', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'who', case when r.person = me then 'You' else coalesce(rp.full_name, 'IT') end, 'mine', r.person is not distinct from me,
                                                             'from_it', r.from_it, 'body', r.body, 'at', r.at) order by r.at, r.id), '[]')
                  from it_ticket_replies r left join people rp on rp.id = r.person where r.ticket = t.id),
    'may_reply', t.status <> 'Closed' and (t.requester_person = me or (t.requester_person is not null and _it_side(me))),
    'sent_by_me', t.requester_person is not distinct from me,$x$);
  -- "Where my requests stand" sent a teacher to the technicians' screen
  perform pg_temp.swap('core_my_requests_answer(jsonb)', $x$'#/technology/tickets'$x$, $x$'#/campus/my-tickets'$x$);
end $do$;

-- p_then: 'Reopen' (it isn't fixed; the person who asked) or 'Wait' (IT asks something and stops until the answer comes)
create function reply_it_ticket(p_id text, p_body text, p_then text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t it_tickets; mine boolean; st text; why text; words text := left(trim(p_body), 4000);
begin
  if me is null or coalesce(current_level(), 0) not between 1 and 5 then return refuse('technology.ticket.reply', 'Sign in with your own staff account to reply.', p_id); end if;
  select * into t from it_tickets where id = p_id and org_id = current_org() for update;
  if not found or not _it_ticket_visible(t, me) then return refuse('technology.ticket.reply', 'No ticket ' || coalesce(p_id, '') || ' that you can see.', p_id); end if;
  mine := t.requester_person is not distinct from me;
  if not mine and not _it_side(me) then why := 'Only the person who sent this ticket and IT reply here.';
  elsif not mine and t.requester_person is null then why := 'Nobody on staff is on record as sending this ticket, so there is no one to read a reply. Keep a note instead.';
  elsif t.status = 'Closed' then why := p_id || ' is closed. Send a new ticket if the problem is back.';
  elsif coalesce(words, '') = '' then why := 'Write your reply first.';
  elsif p_then is not null and p_then not in ('Reopen', 'Wait') then why := 'A reply can reopen the ticket or wait for an answer.';
  elsif p_then = 'Reopen' and not (mine and t.status = 'Resolved') then why := 'Only the person who sent it can say a fixed ticket isn''t fixed.';
  elsif p_then = 'Wait' and (mine or t.status = 'Resolved') then why := 'IT waits on an answer while a ticket is open.'; end if;
  if why is not null then return refuse('technology.ticket.reply', why, p_id); end if;

  insert into it_ticket_replies (ticket, person, from_it, body) values (t.id, me, not mine, words);
  st := case when p_then = 'Wait' then 'Waiting on requester'
             when p_then = 'Reopen' or (mine and t.status = 'Waiting on requester') then
               case when t.assigned_to is null then 'New' when p_then = 'Reopen' then 'Assigned' else 'In progress' end
             else t.status end;
  update it_tickets set status = st, resolved_at = case when p_then = 'Reopen' then null else resolved_at end,
      -- Back in the queue with a fresh response time, set by the same priority
      due_at = case when p_then = 'Reopen' then now() + make_interval(hours => it_response_hours(priority)::int) else due_at end
    where id = t.id;
  if mine then
    if t.assigned_to is not null and t.assigned_to <> me then
      perform notify(t.assigned_to, 'technology.ticket_answered', jsonb_build_object('ticket', t.id,
        'what', case when p_then = 'Reopen' then 'they say it isn''t fixed' else 'they answered' end,
        'next', case when p_then = 'Reopen' then 'The ticket is open again. Read what they wrote.' else 'Open the ticket to read it.' end), t.trace);
    end if;
  elsif p_then = 'Wait' then
    perform _it_tell_requester(t, 'IT needs something from you', 'IT can''t go on until you answer. Open the ticket to read it and reply.');
  else
    perform _it_tell_requester(t, 'IT replied', 'Open the ticket to read it.');
  end if;
  perform _publish('technology.ticket.replied', jsonb_build_object('ticket', t.id, 'from_it', not mine, 'status', st), t.trace);
  perform write_audit('technology.ticket.reply', 'Allowed', concat_ws('; ', t.id, p_then));
  return jsonb_build_object('allowed', true, 'id', t.id, 'status', st);
end $$;

-- The person who asked closes their own ticket: it is fixed, or they don't need it any more
create function close_my_ticket(p_id text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t it_tickets;
begin
  if me is null or coalesce(current_level(), 0) not between 1 and 5 then return refuse('technology.ticket.close_mine', 'Sign in with your own staff account.', p_id); end if;
  select * into t from it_tickets where id = p_id and org_id = current_org() for update;
  if not found or t.requester_person is distinct from me then return refuse('technology.ticket.close_mine', 'You close tickets you sent. ' || coalesce(p_id, 'That one') || ' isn''t one of them.', p_id); end if;
  if t.status = 'Closed' then return refuse('technology.ticket.close_mine', p_id || ' is already closed.', p_id); end if;
  if nullif(trim(p_note), '') is not null then insert into it_ticket_replies (ticket, person, from_it, body) values (t.id, me, false, left(trim(p_note), 4000)); end if;
  update it_tickets set status = 'Closed', resolved_at = coalesce(resolved_at, now()), resolution = coalesce(resolution, 'Closed by the person who sent it.') where id = t.id;
  update it_time_entries set ended_at = now(), minutes = greatest(1, round(extract(epoch from now() - started_at) / 60)) where ticket = t.id and ended_at is null;
  if t.assigned_to is not null and t.assigned_to <> me and t.status <> 'Resolved' then
    perform notify(t.assigned_to, 'technology.ticket_answered', jsonb_build_object('ticket', t.id, 'what', 'closed by the person who sent it', 'next', 'Nothing more to do. Any timer on it was stopped.'), t.trace);
  end if;
  perform _publish('technology.ticket.updated', jsonb_build_object('ticket', t.id, 'status', 'Closed', 'assigned_to', t.assigned_to), t.trace);
  perform write_audit('technology.ticket.close_mine', 'Allowed', t.id);
  return jsonb_build_object('allowed', true, 'id', t.id, 'status', 'Closed');
end $$;

-- The ticket is stuck until this person answers, so it waits on their list like anything else that does
create function technology_ticket_answer_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select t.id, 'Answer IT on ' || t.id, t.title, null::date, '#/campus/my-tickets?t=' || t.id
    from it_tickets t where t.requester_person = current_person_id() and t.status = 'Waiting on requester'
$$;
select _register_provider('todo', 'technology.ticket_answer', 'technology', 'technology_ticket_answer_todo(jsonb)', 'Tickets waiting on your answer');

-- ================================================================== 2. how-to guides
create table staff_guides (
  id          uuid primary key default gen_random_uuid(),
  department  text not null,
  created_by  uuid references people(id) deferrable,
  created_at  timestamptz not null default now(),
  retired_by  uuid references people(id) deferrable,
  retired_at  timestamptz
);
select _org_table('staff_guides');
alter table staff_guides add constraint staff_guides_department_fkey foreign key (org_id, department) references org_units(org_id, id) deferrable;

create table staff_guide_versions (
  id          uuid primary key default gen_random_uuid(),
  guide       uuid not null references staff_guides(id) on delete cascade,
  n           int not null default 1,
  title       text not null check (length(title) between 3 and 120),
  keywords    text not null default '' check (length(keywords) <= 500),  -- other words people use for it, with commas
  body        text not null check (length(body) between 10 and 20000),   -- plain text, a step to a line
  link        text check (link ~* '^https://'),                          -- a video or a longer page, where the district keeps it
  status      text not null default 'Draft' check (status in ('Draft', 'Waiting', 'Sent back', 'Published', 'Replaced')),
  written_by  uuid references people(id) deferrable,
  written_at  timestamptz not null default now(),
  decided_by  uuid references people(id) deferrable,
  decided_at  timestamptz,
  reason      text,
  search      tsvector generated always as (setweight(to_tsvector('english'::regconfig, title), 'A') || setweight(to_tsvector('english'::regconfig, keywords), 'B')
                                            || setweight(to_tsvector('english'::regconfig, body), 'D')) stored,
  unique (guide, n)
);
select _org_table('staff_guide_versions');
create unique index staff_guide_versions_up on staff_guide_versions (guide) where status = 'Published';
create unique index staff_guide_versions_next on staff_guide_versions (guide) where status in ('Draft', 'Waiting', 'Sent back');
create index staff_guide_versions_search on staff_guide_versions using gin (search) where status = 'Published';
select _legal_hold_guard_on('staff_guide_versions');

create table staff_guide_marks (             -- one per person, so a count is people and not clicks
  guide          uuid not null references staff_guides(id) on delete cascade,
  person         uuid not null references people(id) on delete cascade,
  helped         boolean not null,
  before_ticket  boolean not null default false,   -- it was offered while they were writing a ticket, and they didn't need one
  at             timestamptz not null default now(),
  primary key (guide, person)
);
select _org_table('staff_guide_marks');
revoke all on staff_guides, staff_guide_versions, staff_guide_marks from anon, authenticated;   -- read through the functions below

-- An approved guide stays as it was approved. A change is a new version.
create function _staff_guide_keep() returns trigger language plpgsql set search_path = public as $$
begin
  if old.status in ('Published', 'Replaced') and (new.title, new.keywords, new.body, new.link, new.written_by, new.decided_by, new.n) is distinct from
     (old.title, old.keywords, old.body, old.link, old.written_by, old.decided_by, old.n) then raise exception 'An approved guide is not edited. Save a new version.'; end if;
  return new;
end $$;
create trigger staff_guide_keep before update on staff_guide_versions for each row execute function _staff_guide_keep();

insert into authority_rules (org_id, action, role_min, note)
select o.id, r.a, r.m, r.n from organizations o cross join (values
  ('employee.guide.write', 'Clerk', 'Write a how-to guide for your own department'),
  ('employee.guide.approve', 'Manager', 'Approve or send back your department''s guides, never one you wrote')) r(a, m, n)
where not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = r.a);

-- Null when an address is one staff can be sent to: https, a real host name, and no name or password in front of it
create function _https_problem(p_address text) returns text
language sql immutable set search_path = public as $$
  select case when coalesce(trim(p_address), '') = '' then 'Enter the address.'
    when length(trim(p_address)) > 500 then 'That address is too long.'
    when trim(p_address) !~* '^https://' then 'The address has to start with https://.'
    when trim(p_address) !~* '^https://[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+(:[0-9]{1,5})?([/?#][^\s<>"''\\]*)?$' then 'That isn''t a full web address, like https://help.district.example/start.' end
$$;

create function _guide_staff() returns text      -- null when this person may read guides
language sql stable security definer set search_path = public as $$
  select case when current_person_id() is null or coalesce(current_level(), 0) not between 1 and 5 then 'Guides are for district staff. Sign in with your own staff account.' end
$$;

create function _guide_row(v staff_guide_versions, p_department text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', v.guide, 'version', v.id, 'n', v.n, 'title', v.title, 'department', p_department,
    'department_name', (select u.name from org_units u where u.id = p_department),
    'summary', left(regexp_replace(v.body, '\s+', ' ', 'g'), 160) || case when length(v.body) > 160 then '…' else '' end,
    'status', v.status, 'link', v.link, 'updated', coalesce(v.decided_at, v.written_at),
    'helped', (select count(*) from staff_guide_marks m where m.guide = v.guide and m.helped),
    'not_helped', (select count(*) from staff_guide_marks m where m.guide = v.guide and not m.helped),
    'saved_tickets', (select count(*) from staff_guide_marks m where m.guide = v.guide and m.helped and m.before_ticket))
$$;

-- Search. Blank words list them all, the most helpful first.
create function find_guides(p_words text default null, p_department text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare q tsquery; w text := trim(coalesce(p_words, '')); n int; rows jsonb;
begin
  if _guide_staff() is not null then return jsonb_build_object('allowed', false, 'reason', _guide_staff()); end if;
  if w <> '' then q := websearch_to_tsquery('english', w); end if;
  with hit as (
    select v, g.department, case when w = '' then 0 else ts_rank(v.search, q) + case when v.title ilike '%' || replace(replace(w, '%', ''), '_', '') || '%' then 1 else 0 end end r
      from staff_guide_versions v join staff_guides g on g.id = v.guide
     where v.status = 'Published' and g.retired_at is null and (p_department is null or g.department = p_department)
       -- Whole words by meaning, or the letters typed so far in the title or its other names
       and (w = '' or v.search @@ q or (length(w) >= 3 and (v.title || ', ' || v.keywords) ilike '%' || replace(replace(w, '%', ''), '_', '') || '%')))
  select (select count(*) from hit), (select coalesce(jsonb_agg(x.j order by x.r desc, (x.j ->> 'helped')::int desc, x.j ->> 'title'), '[]')
            from (select _guide_row(h.v, h.department) j, h.r from hit h order by h.r desc, (h.v).title limit 100) x) into n, rows;
  return jsonb_build_object('allowed', true, 'guides', rows, 'count', n,
    'departments', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name) order by u.name), '[]') from org_units u
                     where exists (select 1 from staff_guides g join staff_guide_versions v on v.guide = g.id and v.status = 'Published' where g.department = u.id and g.retired_at is null)),
    'may_write', exists (select 1 from role_assignments a where a.person_id = current_person_id() and assignment_active(a) and check_authority(current_person_id(), 'employee.guide.write', a.department_id) is null)
                 or exists (select 1 from org_units u where u.kind = 'chief' and u.head_person = current_person_id()));
end $$;

-- Offered while a request is being written: up to three guides from the department that would get it, whose title or other
-- names share a word with it. Nothing typed is kept.
create function guides_for_request(p_words text, p_stack text default 'technology') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare any_ tsquery; deps text[];
begin
  if _guide_staff() is not null or p_stack not in ('technology', 'work_orders') then return '[]'; end if;
  deps := app_departments(p_stack);
  select string_agg(quote_literal(l), ' | ')::tsquery into any_ from unnest(tsvector_to_array(to_tsvector('english', left(coalesce(p_words, ''), 500)))) l where length(l) >= 3;
  if any_ is null then return '[]'; end if;
  return (select coalesce(jsonb_agg(_guide_row(x.v, x.department) || jsonb_build_object('body', (x.v).body) order by x.hits desc, x.r desc), '[]')
            from (select v, g.department, ts_rank(v.search, any_) r,
                         (select count(*) from unnest(tsvector_to_array(ts_filter(v.search, '{a,b}'))) l where l = any (tsvector_to_array(to_tsvector('english', left(p_words, 500))))) hits
                    from staff_guide_versions v join staff_guides g on g.id = v.guide
                   where v.status = 'Published' and g.retired_at is null and g.department = any (deps) and ts_filter(v.search, '{a,b}') @@ any_
                   order by hits desc, r desc limit 3) x);
end $$;

create function read_guide(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); g staff_guides; v staff_guide_versions; nxt staff_guide_versions; writer boolean; approver boolean;
begin
  if _guide_staff() is not null then return jsonb_build_object('allowed', false, 'reason', _guide_staff()); end if;
  select * into g from staff_guides where id = p_id;
  writer := g.id is not null and check_authority(me, 'employee.guide.write', g.department) is null;
  approver := g.id is not null and check_authority(me, 'employee.guide.approve', g.department) is null;
  select * into v from staff_guide_versions where guide = p_id and status = 'Published';
  if writer or approver then select * into nxt from staff_guide_versions where guide = p_id and status in ('Draft', 'Waiting', 'Sent back'); end if;
  if g.id is null or (v.id is null and nxt.id is null) or (g.retired_at is not null and not (writer or approver)) then
    return jsonb_build_object('allowed', false, 'reason', 'That guide isn''t up any more.'); end if;
  return jsonb_build_object('allowed', true, 'retired', g.retired_at is not null, 'may_edit', writer, 'may_retire', approver and g.retired_at is null,
    'my_mark', (select m.helped from staff_guide_marks m where m.guide = p_id and m.person = me))
    || case when v.id is null then '{}'::jsonb else _guide_row(v, g.department) || jsonb_build_object('body', v.body, 'keywords', v.keywords,
         'by', (select full_name from people where id = v.written_by), 'approved_by', (select full_name from people where id = v.decided_by)) end
    || jsonb_build_object('next', case when nxt.id is null then null else _guide_row(nxt, g.department) || jsonb_build_object('body', nxt.body, 'keywords', nxt.keywords,
         'by', (select full_name from people where id = nxt.written_by), 'reason', nxt.reason,
         'may_decide', nxt.status = 'Waiting' and check_authority(me, 'employee.guide.approve', g.department, null, array[nxt.written_by]) is null) end);
end $$;

create function mark_guide(p_id uuid, p_helped boolean, p_before_ticket boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if _guide_staff() is not null then return refuse('employee.guide.mark', _guide_staff(), p_id::text); end if;
  if p_helped is null or not exists (select 1 from staff_guide_versions v join staff_guides g on g.id = v.guide where v.guide = p_id and v.status = 'Published' and g.retired_at is null) then
    return jsonb_build_object('allowed', false, 'reason', 'That guide isn''t up any more.'); end if;
  insert into staff_guide_marks (guide, person, helped, before_ticket) values (p_id, current_person_id(), p_helped, p_helped and coalesce(p_before_ticket, false))
    on conflict (guide, person) do update set helped = excluded.helped, before_ticket = excluded.before_ticket or (staff_guide_marks.before_ticket and excluded.helped), at = now();
  return jsonb_build_object('allowed', true, 'helped', (select count(*) from staff_guide_marks where guide = p_id and helped));
end $$;

-- The departments this person writes or approves for, and what is on the way
create function guide_desk() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); deps text[]; appr text[];
begin
  if _guide_staff() is not null then return jsonb_build_object('allowed', false, 'reason', _guide_staff()); end if;
  select coalesce(array_agg(u.id) filter (where check_authority(me, 'employee.guide.write', u.id) is null), '{}'),
         coalesce(array_agg(u.id) filter (where check_authority(me, 'employee.guide.approve', u.id) is null), '{}') into deps, appr
    from org_units u where u.kind in ('department', 'campus');
  if cardinality(deps) = 0 and cardinality(appr) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Guides are written by the people in a department.'); end if;
  return jsonb_build_object('allowed', true,
    'departments', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name) order by u.name), '[]') from org_units u where u.id = any (deps)),
    'coming', (select coalesce(jsonb_agg(_guide_row(v, g.department) || jsonb_build_object('body', v.body, 'keywords', v.keywords, 'reason', v.reason, 'by', p.full_name, 'mine', v.written_by = me,
                    'may_edit', g.department = any (deps), 'may_decide', v.status = 'Waiting' and check_authority(me, 'employee.guide.approve', g.department, null, array[v.written_by]) is null) order by (v.status = 'Waiting') desc, v.written_at, v.title), '[]')
                 from staff_guide_versions v join staff_guides g on g.id = v.guide left join people p on p.id = v.written_by
                where v.status in ('Draft', 'Waiting', 'Sent back') and g.retired_at is null and g.department = any (deps || appr)));
end $$;

create function save_guide(p_id uuid, p_department text, p_title text, p_body text, p_keywords text default null, p_link text default null, p_send boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; me uuid := current_person_id(); g staff_guides; v staff_guide_versions; why text; t text := trim(p_title); b text := trim(replace(p_body, E'\r', '')); st text := case when p_send then 'Waiting' else 'Draft' end;
begin
  if p_id is not null then select * into g from staff_guides where id = p_id for update; end if;
  a := authorize('employee.guide.write', coalesce(g.department, p_department));
  if not (a ->> 'allowed')::boolean then
    return a || jsonb_build_object('reason', case when me is null then a ->> 'reason' else 'You write guides for a department you work in.' end); end if;
  if p_id is not null and (g.id is null or g.retired_at is not null) then why := 'That guide isn''t up any more. Start a new one.';
  elsif length(coalesce(t, '')) not between 3 and 120 then why := 'Give it a title of 3 to 120 letters, the way someone would ask for it.';
  elsif length(coalesce(b, '')) not between 10 and 20000 then why := 'Write the steps: up to 20,000 letters.';
  elsif length(coalesce(p_keywords, '')) > 500 then why := 'Keep the other names under 500 letters.';
  elsif nullif(trim(p_link), '') is not null then why := _https_problem(p_link); end if;
  if why is not null then return refuse('employee.guide.write', why, p_id::text); end if;
  if g.id is null then insert into staff_guides (department, created_by) values (p_department, me) returning * into g; end if;
  update staff_guide_versions set title = t, keywords = coalesce(trim(p_keywords), ''), body = b, link = nullif(trim(p_link), ''), status = st, written_by = me, written_at = now(), decided_by = null, decided_at = null,
         reason = case when p_send then null else reason end
   where guide = g.id and status in ('Draft', 'Waiting', 'Sent back') returning * into v;
  if v.id is null then
    insert into staff_guide_versions (guide, n, title, keywords, body, link, status, written_by)
      values (g.id, 1 + coalesce((select max(n) from staff_guide_versions where guide = g.id), 0), t, coalesce(trim(p_keywords), ''), b, nullif(trim(p_link), ''), st, me) returning * into v;
  end if;
  return a || jsonb_build_object('id', g.id, 'version', v.id, 'status', st);
end $$;

-- One or a whole file's worth, up to 200. Yours are left for someone else, and the answer says how many.
create function decide_guides(p_versions uuid[], p_approve boolean, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; me uuid := current_person_id(); r record; done int := 0; own int := 0; ev bigint;
begin
  if _guide_staff() is not null then return refuse('employee.guide.approve', _guide_staff(), null); end if;
  if coalesce(cardinality(p_versions), 0) not between 1 and 200 then return refuse('employee.guide.approve', 'Choose up to 200 guides.', null); end if;
  if not coalesce(p_approve, false) and coalesce(trim(p_reason), '') = '' then return refuse('employee.guide.approve', 'Say what to change, so the writer can fix it.', null); end if;
  for r in select v.*, g.department from staff_guide_versions v join staff_guides g on g.id = v.guide where v.id = any (p_versions) and v.status = 'Waiting' and g.retired_at is null order by v.written_at, v.id for update of v loop
    if cardinality(p_versions) > 1 and r.written_by = me then own := own + 1; continue; end if;
    a := authorize('employee.guide.approve', r.department, null, array[r.written_by]);
    if not (a ->> 'allowed')::boolean then
      return a || jsonb_build_object('reason', case when r.written_by = me then 'You wrote this one. Someone else in the department approves it.' else 'A manager in the department approves its guides.' end, 'decided', done); end if;
    if p_approve then
      update staff_guide_versions set status = 'Replaced' where guide = r.guide and status = 'Published';
      update staff_guide_versions set status = 'Published', decided_by = me, decided_at = now(), reason = null where id = r.id;
      ev := _publish('employee.guide.published', jsonb_build_object('guide', r.guide, 'version', r.n, 'department', r.department), null);
    else
      update staff_guide_versions set status = 'Sent back', decided_by = me, decided_at = now(), reason = left(trim(p_reason), 1000) where id = r.id;
    end if;
    done := done + 1;
  end loop;
  if done = 0 then return refuse('employee.guide.approve', case when own > 0 then 'You wrote these. Someone else in the department approves them.' else 'Nothing there is waiting for approval.' end, null); end if;
  return jsonb_build_object('allowed', true, 'decided', done, 'own', own, 'event', ev);
end $$;

create function retire_guide(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; g staff_guides;
begin
  select * into g from staff_guides where id = p_id for update;
  if g.id is null then return refuse('employee.guide.approve', 'That guide isn''t up any more.', p_id::text); end if;
  a := authorize('employee.guide.approve', g.department);
  if not (a ->> 'allowed')::boolean then return a || jsonb_build_object('reason', 'A manager in the department takes a guide down.'); end if;
  if g.retired_at is not null then return refuse('employee.guide.approve', 'That guide is already down.', p_id::text); end if;
  update staff_guides set retired_at = now(), retired_by = current_person_id() where id = p_id;
  return a || jsonb_build_object('event', _publish('employee.guide.retired', jsonb_build_object('guide', p_id, 'department', g.department), null));
end $$;

-- One line a department, not one a guide: a file of two hundred is one thing to do
create function employee_guides_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  with w as (select g.department, v.written_by, v.status, v.title, v.id from staff_guide_versions v join staff_guides g on g.id = v.guide where v.status in ('Waiting', 'Sent back') and g.retired_at is null)
  select 'approve:' || x.department, case when x.n = 1 then 'Approve a how-to guide' else format('Approve %s how-to guides', x.n) end,
         (select u.name from org_units u where u.id = x.department) || ': ' || x.first_, null::date, '#/campus/how-to-guides?desk=1'
    from (select w.department, count(*) n, min(w.title) first_ from w where w.status = 'Waiting' and w.written_by is distinct from current_person_id() group by w.department) x
   where check_authority(current_person_id(), 'employee.guide.approve', x.department) is null
  union all
  select 'fix:' || w.id, 'Fix your how-to guide', w.title || ' was sent back.', null::date, '#/campus/how-to-guides?desk=1' from w where w.status = 'Sent back' and w.written_by = current_person_id()
$$;
select _register_provider('todo', 'employee.guides', 'employee', 'employee_guides_todo(jsonb)', 'How-to guides to approve or fix');

-- A sheet of guides. The same department and title replaces what is waiting; a guide already up gets a new version.
create function _load_guide(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare dep text; g uuid; v staff_guide_versions; b text := replace(_cell(r, 'steps'), '|', E'\n');
begin
  select id into dep from org_units where kind in ('department', 'campus') and (id = _cell(r, 'department') or lower(name) = lower(_cell(r, 'department'))) order by (id = _cell(r, 'department')) desc limit 1;
  if dep is null then raise exception 'There is no department "%".', _cell(r, 'department'); end if;
  select x.guide into g from staff_guide_versions x join staff_guides y on y.id = x.guide where y.department = dep and y.retired_at is null and lower(x.title) = lower(_cell(r, 'title')) and x.status <> 'Replaced' order by x.n desc limit 1;
  select * into v from staff_guide_versions where guide = g and status in ('Published', 'Waiting') order by (status = 'Waiting') desc limit 1;
  if v.id is not null and v.body = trim(b) and v.keywords = coalesce(_cell(r, 'other_names'), '') and v.link is not distinct from _cell(r, 'link')
     and check_authority(current_person_id(), 'employee.guide.write', dep) is null then return 'Already on file'; end if;
  perform _ok(save_guide(g, dep, _cell(r, 'title'), b, _cell(r, 'other_names'), _cell(r, 'link'), true));
  return _cell(r, 'title') || ', waiting for a second person to approve it';
end $$;

revoke all on function _it_tell_requester(it_tickets, text, text), _it_ticket_changed(text, text, text), _it_who(text), _it_side(uuid), _it_sent_json(it_tickets), _guide_staff(), _guide_row(staff_guide_versions, text), _https_problem(text),
  _staff_guide_keep(), _load_guide(jsonb), technology_ticket_answer_todo(jsonb), employee_guides_todo(jsonb) from public, anon, authenticated;
revoke all on function reply_it_ticket(text, text, text), close_my_ticket(text, text), find_guides(text, text), guides_for_request(text, text), read_guide(uuid), mark_guide(uuid, boolean, boolean), guide_desk(),
  save_guide(uuid, text, text, text, text, text, boolean), decide_guides(uuid[], boolean, text), retire_guide(uuid) from public, anon;
grant execute on function my_it_tickets(), reply_it_ticket(text, text, text), close_my_ticket(text, text), find_guides(text, text), guides_for_request(text, text), read_guide(uuid), mark_guide(uuid, boolean, boolean), guide_desk(),
  save_guide(uuid, text, text, text, text, text, boolean), decide_guides(uuid[], boolean, text), retire_guide(uuid) to authenticated;

select _hand_functions_to_app();
