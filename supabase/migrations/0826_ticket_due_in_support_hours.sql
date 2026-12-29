-- 0826 When a tech ticket is due, counted in the hours Technology works.
--
-- A ticket sent on Friday afternoon with eight hours to fix it was "past due" on Saturday morning, and one that waited three
-- days for an answer from the person who sent it was late the whole time. Now the hours are support hours: each working day on
-- the district's own calendar (0378's school year: a holiday doesn't count; with no calendar for a day, Monday to Friday do),
-- between the two times in Settings. The time a ticket waits on the person who sent it is added back when they answer.
--   * The hours for each priority are the district's setting, unchanged. An open ticket keeps the due time it has.
--   * A ticket Human Resources opened for a first or last day keeps that day: it isn't a repair with hours to run.
--   * The notices of 0810 read the same due time, so nobody is told that a paused or weekend ticket is late.
-- Two clocks would confuse people, so every screen says one word for this: Due.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0826: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, s.key, s.value::jsonb, 'District practice.', 'Technology', s.label, s.description, s.kind, 'department:technology' from organizations o cross join (values
  ('it_count_support_hours', 'true', 'Count support hours only', 'When a ticket is due is counted in the hours Technology works: nights, weekends and holidays on the district calendar are left out. Off counts every hour of the day.', 'boolean'),
  ('it_day_starts', '"07:30"', 'Support starts at', 'The time Technology starts work, such as 07:30.', 'text'),
  ('it_day_ends', '"16:30"', 'Support ends at', 'The time Technology finishes, such as 16:30.', 'text')) s(key, value, label, description, kind) on conflict do nothing;

alter table it_tickets add column if not exists waiting_since timestamptz;
alter table it_tickets add column if not exists paused_minutes int not null default 0;
update it_tickets set waiting_since = now() where status = 'Waiting on requester' and waiting_since is null;

create or replace function _it_work_day(p_day date) returns boolean
language sql stable security definer set search_path = public as $$
  select case calendar_day_kind(p_day) when 'instruction' then true when 'staff_day' then true when 'holiday' then false else extract(isodow from p_day) < 6 end
$$;

-- The day's start and end, as set; 7:30 to 4:30 when a setting can't be read as times in order.
create or replace function _it_day() returns time[]
language sql stable security definer set search_path = public as $$
  select case when pg_input_is_valid(a, 'time') and pg_input_is_valid(b, 'time') then case when a::time < b::time then array[a::time, b::time] end end
    from (select coalesce(_setting('it_day_starts') #>> '{}', '') a, coalesce(_setting('it_day_ends') #>> '{}', '') b) s
$$;

create or replace function _it_counts_hours() returns boolean
language sql stable security definer set search_path = public as $$ select coalesce((_setting('it_count_support_hours') #>> '{}')::boolean, true) $$;

-- The moment p_hours of support time after p_from.
create or replace function _it_add_hours(p_from timestamptz, p_hours numeric) returns timestamptz
language plpgsql stable security definer set search_path = public as $$
declare left_ interval := make_interval(secs => greatest(coalesce(p_hours, 0), 0) * 3600); at_ timestamp; d date; day_ time[] := coalesce(_it_day(), array['07:30'::time, '16:30'::time]); a timestamp; b timestamp; z text := _tz(); n int := 0;
begin
  if p_from is null or left_ = interval '0' or not _it_counts_hours() then return p_from + left_; end if;
  at_ := p_from at time zone z; d := at_::date;
  while n < 800 loop
    if _it_work_day(d) then
      a := greatest(d + day_[1], at_); b := d + day_[2];
      if b > a then
        if b - a >= left_ then return (a + left_) at time zone z; end if;
        left_ := left_ - (b - a);
      end if;
    end if;
    d := d + 1; n := n + 1;
  end loop;
  return p_from + make_interval(secs => coalesce(p_hours, 0) * 3600);   -- no working day in two years: the calendar is wrong, not the ticket
end $$;

-- Minutes of support time between two moments.
create or replace function _it_minutes_between(p_from timestamptz, p_to timestamptz) returns int
language sql stable security definer set search_path = public as $$
  select case when p_from is null or p_to is null or p_to <= p_from then 0
    when not _it_counts_hours() then round(extract(epoch from p_to - p_from) / 60)::int
    else coalesce((select round(sum(greatest(extract(epoch from least(d::date + day_[2], z.b) - greatest(d::date + day_[1], z.a)), 0)) / 60)::int
           from (select p_from at time zone _tz() a, p_to at time zone _tz() b, coalesce(_it_day(), array['07:30'::time, '16:30'::time]) day_) z,
                lateral generate_series(z.a::date, least(z.b::date, z.a::date + 800), interval '1 day') d where _it_work_day(d::date)), 0) end
$$;

-- Waiting on the person who sent it stops the clock; their answer starts it again. A ticket already late stays late.
create or replace function _it_ticket_pause() returns trigger language plpgsql security definer set search_path = public as $$
declare m int;
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return new; end if;
  if new.status = 'Waiting on requester' then new.waiting_since := coalesce(new.waiting_since, now()); return new; end if;
  if old.status = 'Waiting on requester' and old.waiting_since is not null then
    m := _it_minutes_between(old.waiting_since, now());
    if new.about is null and old.due_at > old.waiting_since and m > 0 then
      new.paused_minutes := old.paused_minutes + m;
      new.due_at := _it_add_hours(new.due_at, m / 60.0);
    end if;
  end if;
  new.waiting_since := null;
  return new;
end $$;
drop trigger if exists it_ticket_pause on it_tickets;
create trigger it_ticket_pause before update of status on it_tickets for each row when (new.status is distinct from old.status) execute function _it_ticket_pause();

-- Stopped while it waits on the person who sent it, and it wasn't late already.
create or replace function _it_paused(t it_tickets) returns boolean
language sql immutable set search_path = public as $$ select coalesce(t.status = 'Waiting on requester' and t.about is null and t.due_at > t.waiting_since, false) $$;

create or replace view it_ticket_sla with (security_invoker = true) as
 select id as ticket,
        case when status in ('Resolved', 'Closed') then case when resolved_at <= due_at then 'Met' else 'Missed' end
             when status = 'Waiting on requester' and about is null and waiting_since is not null and due_at > waiting_since then 'Paused'
             when due_at < now() then 'Breached'
             when due_at < now() + interval '4 hours' then 'At risk'
             else 'On track' end as sla,
        round(extract(epoch from due_at - now()) / 3600, 1) as hours_left
   from it_tickets t;

do $do$ begin
  perform pg_temp.swap('create_it_ticket(text,text,text,text,text,text,text,text,text,uuid)', 'now() + make_interval(hours => it_response_hours(p_priority)::int)', '_it_add_hours(now(), it_response_hours(p_priority))');
  perform pg_temp.swap('update_it_ticket(text,text,text,uuid,text)', 'created_at + make_interval(hours => it_response_hours(p_priority)::int)', '_it_add_hours(created_at, it_response_hours(p_priority) + paused_minutes / 60.0)');
  perform pg_temp.swap('reply_it_ticket(text,text,text)', 'now() + make_interval(hours => it_response_hours(priority)::int)', '_it_add_hours(now(), it_response_hours(priority))');
  perform pg_temp.swap('it_tickets_page(text,uuid,text,integer,integer)', 't.created_at, t.due_at, t.assigned_to', 't.created_at, t.due_at, t.assigned_to, _it_paused(t) as paused');
  perform pg_temp.swap('it_tickets_page(text,uuid,text,integer,integer)', 'not s.done and s.due_at < now()', 'not s.done and s.due_at < now() and not s.paused');
  perform pg_temp.swap('technology_tickets_answer(jsonb)', 'count(*) filter (where t.due_at < now())', 'count(*) filter (where t.due_at < now() and not _it_paused(t))');
  -- The figures on the Overview read open tickets once: a paused one has no due time there
  perform pg_temp.swap('technology_ticket_measures(jsonb)', $x$op as (select * from it_tickets where status not in ('Resolved', 'Closed'))$x$,
    $x$op as (select t.id, t.title, t.assigned_to, t.priority, t.created_at, case when not _it_paused(t) then t.due_at end as due_at from it_tickets t where t.status not in ('Resolved', 'Closed'))$x$);
end $do$;

revoke all on function _it_work_day(date), _it_day(), _it_counts_hours(), _it_paused(it_tickets), _it_add_hours(timestamptz, numeric), _it_minutes_between(timestamptz, timestamptz), _it_ticket_pause() from public, anon, authenticated;
select _hand_functions_to_app();
