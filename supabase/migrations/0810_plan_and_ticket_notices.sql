-- 0810: plans and technology tickets say when something is due (rivals audit, December 2026).
-- Plans     An action step's owner hears once before its date and once after. Whoever leads a plan (its owner, or the head of its campus or
--           department) hears before a review date, with how many objectives still have no review, and once after it if some still don't.
--           Only the plan in force counts: approved, and not replaced by a newer version.
-- Tickets   The technician hears when a ticket is given to them, and once when it goes past the time it already carries (due_at, 0025).
--           The supervisor hears when it is still open the hours after that the district sets. A ticket past due that nobody has goes to
--           the head of Information Technology at once. A ticket waiting on the person who asked is left out: IT can't move it.
--           No title and no words from the ticket (0358): a notice can be read on a locked phone.
-- When      _daily_planning_notices() is a daily step for the weekday morning timer. _daily_technology_notices() is one too, and the hourly
--           sweep that is already there (sweep_all_organizations) also calls it from 7 to 6 on weekdays, because a ticket is due by the hour.
-- Nothing old goes out: a step or review that was past due before the date it could be reminded of is left alone, and so is every ticket past
-- due the day this goes live. One switch for each area turns it off.
-- Space: one small row for each reminder about a plan, two timestamps on it_tickets, four settings. No new timed job.
-- Checks: stacks/planning/tests/plan_notices.test.sql and stacks/technology/tests/ticket_notices_demo.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0810: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, s.k, s.v::jsonb, 'A district choice. No law asks for the message.', s.c, s.l, s.d, s.t, s.ow, s.lo, s.hi from organizations o cross join (values
  ('planning_notices_on', 'true', 'Planning and Funding', 'Remind people about action steps and plan reviews', 'One message before the date and one after, to the person the step is assigned to or whoever leads the plan.', 'boolean', 'department:improvement_planning', null::numeric, null::numeric),
  ('planning_remind_days', '7', 'Planning and Funding', 'Days before a step or a review is due to remind', 'One reminder, this many days before the date.', 'number', 'department:improvement_planning', 3, 60),
  ('it_notices_on', 'true', 'Technology', 'Tell technicians and supervisors about tickets', 'When a ticket is given to a technician, when it is past due, and when it is still open some hours later, to the supervisor.', 'boolean', 'department:technology', null, null),
  ('it_late_supervisor_hours', '24', 'Technology', 'Hours past due before the supervisor is told', 'The technician is told first. 0 tells both at once.', 'number', 'department:technology', 0, 168)
) as s(k, v, c, l, d, t, ow, lo, hi) on conflict do nothing;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('planning.step_due', 'planning', 'An action step you have is due soon or past due', false, '{inapp,email}', '{what}', '{list}{more} Mark a step done on the plan when it is.', '#/planning_funding/plans{plan}'),
  ('planning.review_due', 'planning', 'A plan you lead has reviews due soon or past due', false, '{inapp,email}', '{what}', '{list} The person responsible for each objective writes its review. You can write one too.', '#/planning_funding/reviews'),
  ('technology.ticket_assigned', 'technology', 'A ticket was given to you', false, '{inapp,email}', 'Ticket {ticket} is yours', '{detail}', '#/technology/my-work?t={ticket}'),
  ('technology.ticket_late', 'technology', 'A ticket you have is past due', false, '{inapp,email}', '{what} past due', '{list} Fix it, or say on the ticket what it is waiting for.', '#/technology/my-work{ticket}'),
  ('technology.ticket_late_team', 'technology', 'A ticket on your team is still past due', false, '{inapp,email}', '{what} still past due', '{list}{more} Help move it, or give it to someone else.', '#/technology/tickets')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ plans
create table pf_reminders (
  id uuid primary key default gen_random_uuid(), action uuid references pf_actions(id) on delete cascade, plan uuid references pf_plans(id) on delete cascade, review_window uuid references pf_review_windows(id) on delete cascade,
  person uuid not null references people(id), flag text not null check (flag in ('Due soon', 'Past due')), due_on date not null, sent_on date not null,
  check ((action is not null) <> (plan is not null and review_window is not null))
);
select _org_table('pf_reminders');
select _legal_hold_guard_on('pf_reminders');
create index pf_reminders_action on pf_reminders (action); create index pf_reminders_plan on pf_reminders (plan, review_window);
revoke all on pf_reminders from anon, authenticated;

create function _pf_plan_lead(p pf_plans) returns uuid language sql stable security definer set search_path = public as $$
  select x.id from (values (1, p.owner), (2, (select head_person from org_units where id = p.unit))) v(n, id)
    join people x on x.id = v.id and x.active and _access_state(x.id) is distinct from 'ended' order by v.n limit 1
$$;

create function _daily_planning_notices() returns int language plpgsql security definer set search_path = public as $$
declare x record; n int := 0; today date := _pf_today(); days int := coalesce(setting_num('planning_remind_days'), 7)::int;
begin
  if not coalesce((_setting('planning_notices_on') #>> '{}')::boolean, true) then return 0; end if;
  -- Action steps: one message a person, however many
  for x in
    with steps as (
      select a.id, a.title, a.owner, a.due_on, p.id as plan, p.title as plan_title, case when a.due_on < today then 'Past due' else 'Due soon' end as flag
        from pf_actions a join pf_strategies s on s.id = a.strategy join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal join pf_plans p on p.id = g.plan and p.status = 'Approved'
       where a.status = 'Open' and a.owner is not null and a.due_on <= today + days),
    say as (
      select s.* from steps s where not exists (select 1 from pf_reminders r where r.action = s.id and r.due_on = s.due_on and r.flag = s.flag)
         and (s.flag = 'Due soon' or exists (select 1 from pf_reminders r where r.action = s.id and r.due_on = s.due_on)))   -- late only after a word before the date
    select owner, count(*) as n, count(*) filter (where flag = 'Past due') as late, count(distinct plan) as plans, min(plan::text) as plan,
           jsonb_agg(jsonb_build_object('id', id, 'flag', flag, 'due', due_on)) as marks,
           (array_agg(format('%s (%s), %s %s.', title, plan_title, case when flag = 'Past due' then 'was due' else 'due' end, to_char(due_on, 'FMMonth FMDD')) order by due_on, title))[1:8] as lines
      from say group by owner loop
    insert into pf_reminders (action, person, flag, due_on, sent_on) select (m ->> 'id')::uuid, x.owner, m ->> 'flag', (m ->> 'due')::date, today from jsonb_array_elements(x.marks) m;
    perform notify(x.owner, 'planning.step_due', jsonb_build_object('list', array_to_string(x.lines, ' '), 'more', case when x.n > 8 then format(' And %s more.', x.n - 8) else '' end,
      'plan', case when x.plans = 1 then '?plan=' || x.plan else '' end,
      'what', concat_ws(', ', case when x.late > 0 then _pp_plural(x.late, 'action step is past due', 'action steps are past due') end,
                              case when x.n > x.late then case when x.late > 0 then (x.n - x.late) || ' due soon' else _pp_plural(x.n - x.late, 'action step is due soon', 'action steps are due soon') end end)));
    n := n + 1;
  end loop;
  -- Reviews: one message for each review date, whatever the number of plans someone leads
  for x in
    with open_ as (
      select w.id as win, w.name, w.due_on, p.id as plan, p.title, _pf_plan_lead(p) as lead, case when w.due_on < today then 'Past due' else 'Due soon' end as flag, count(*) as total,
             count(*) filter (where not exists (select 1 from pf_reviews r where r.objective = o.id and r.review_window = w.id and r.status = 'Filed')) as owed
        from pf_review_windows w join pf_plans p on p.school_year = w.school_year and p.status = 'Approved' join pf_goals g on g.plan = p.id join pf_objectives o on o.goal = g.id
       where w.opens_on <= today and w.due_on <= today + days group by w.id, p.id),
    say as (
      select s.* from open_ s where s.owed > 0 and s.lead is not null and not exists (select 1 from pf_reminders r where r.plan = s.plan and r.review_window = s.win and r.due_on = s.due_on and r.flag = s.flag)
         and (s.flag = 'Due soon' or exists (select 1 from pf_reminders r where r.plan = s.plan and r.review_window = s.win and r.due_on = s.due_on)))
    select lead, win, name, due_on, flag, array_agg(plan) as plans, string_agg(format('%s: %s of %s still to review.', title, owed, _pp_plural(total, 'objective', 'objectives')), ' ' order by title) as list
      from say group by lead, win, name, due_on, flag loop
    insert into pf_reminders (plan, review_window, person, flag, due_on, sent_on) select p, x.win, x.lead, x.flag, x.due_on, today from unnest(x.plans) p;
    perform notify(x.lead, 'planning.review_due', jsonb_build_object('list', x.list, 'what', format('%s %s %s', x.name, case when x.flag = 'Past due' then 'was due' else 'is due' end, to_char(x.due_on, 'FMMonth FMDD'))));
    n := n + 1;
  end loop;
  return n;
end $$;

-- ------------------------------------------------------------------ technology tickets
-- Which due time each of them has been told about. A new due time (a new priority, a ticket opened again) is a new notice.
alter table it_tickets add column late_told timestamptz, add column late_boss_told timestamptz;
update it_tickets set late_told = due_at, late_boss_told = due_at where due_at < now() and status not in ('Resolved', 'Closed');   -- already late the day this goes live

-- The technician it was just given to, unless they took it themselves. A sheet of old tickets tells nobody.
create function _it_tell_assigned(p_id text) returns void language plpgsql security definer set search_path = public as $$
declare t it_tickets;
begin
  select * into t from it_tickets where id = p_id;
  if t.assigned_to is null or t.assigned_to is not distinct from current_person_id() or t.status in ('Resolved', 'Closed') or t.channel = 'Import'
     or not coalesce((_setting('it_notices_on') #>> '{}')::boolean, true) then return; end if;
  perform notify(t.assigned_to, 'technology.ticket_assigned', jsonb_build_object('ticket', t.id, 'detail',
    concat_ws(' ', t.priority || ' priority' || coalesce(', at ' || (select name from records where id = t.location), '') || '.',
      case when t.due_at < now() then 'It is past due.' when t.due_at is not null then 'Due ' || to_char(t.due_at at time zone _tz(), 'FMDay, FMMonth FMDD "at" FMHH12:MI AM') || '.' end, 'Open it to see what they need.')), t.trace);
end $$;
do $do$ begin
  perform pg_temp.swap('create_it_ticket(text,text,text,text,text,text,text,text,text,uuid)', $x$  perform write_audit('technology.ticket.create', 'Allowed', tid);$x$, $x$  perform _it_tell_assigned(tid);
  perform write_audit('technology.ticket.create', 'Allowed', tid);$x$);
  perform pg_temp.swap('update_it_ticket(text,text,text,uuid,text)', $x$  perform write_audit('technology.ticket.update', 'Allowed',$x$, $x$  if p_assign_to is distinct from t.assigned_to and p_assign_to is not null then perform _it_tell_assigned(p_id); end if;
  perform write_audit('technology.ticket.update', 'Allowed',$x$);
end $do$;

create function _it_lead() returns uuid language sql stable security definer set search_path = public as $$
  select p.id from (select 1 as n, head_person as id from org_units where id = dept_for('technology')
      union all select 2, a.person_id from role_assignments a join roles r on r.name = a.role where a.department_id = dept_for('technology') and r.base = 'Director' and assignment_active(a)
      union all select 3, chief_head_over(dept_for('technology'))) v
    join people p on p.id = v.id and p.active and _access_state(p.id) is distinct from 'ended' order by v.n limit 1
$$;

create function _daily_technology_notices() returns int language plpgsql security definer set search_path = public as $$
declare x record; n int := 0; wait_ interval := make_interval(hours => coalesce(setting_num('it_late_supervisor_hours'), 24)::int);
begin
  if not coalesce((_setting('it_notices_on') #>> '{}')::boolean, true) then return 0; end if;
  for x in
    select t.assigned_to as who, array_agg(t.id order by t.due_at) as ids from it_tickets t
     where t.assigned_to is not null and t.status not in ('Resolved', 'Closed', 'Waiting on requester') and t.due_at < now() and t.late_told is distinct from t.due_at group by 1 loop
    update it_tickets set late_told = due_at where id = any (x.ids);
    perform notify(x.who, 'technology.ticket_late', jsonb_build_object('what', case when cardinality(x.ids) = 1 then 'Ticket ' || x.ids[1] || ' is' else cardinality(x.ids) || ' of your tickets are' end,
      'ticket', case when cardinality(x.ids) = 1 then '?t=' || x.ids[1] else '' end, 'list', (select string_agg(_it_late_line(i), ' ' order by o) from unnest(x.ids[1:8]) with ordinality u(i, o))));
    n := n + 1;
  end loop;
  for x in
    with late as (select t.id, t.due_at, coalesce(_supervisor_of(t.assigned_to), _it_lead()) as boss, t.assigned_to from it_tickets t
                   where t.status not in ('Resolved', 'Closed', 'Waiting on requester') and t.late_boss_told is distinct from t.due_at and t.due_at < now() - case when t.assigned_to is null then interval '0' else wait_ end)
    select boss, array_agg(id order by due_at) as ids from late where boss is not null and boss is distinct from assigned_to group by boss loop
    update it_tickets set late_boss_told = due_at where id = any (x.ids);
    perform notify(x.boss, 'technology.ticket_late_team', jsonb_build_object('what', case when cardinality(x.ids) = 1 then 'Ticket ' || x.ids[1] || ' is' else cardinality(x.ids) || ' tickets are' end,
      'list', (select string_agg(_it_late_line(i, true), ' ' order by o) from unnest(x.ids[1:8]) with ordinality u(i, o)), 'more', case when cardinality(x.ids) > 8 then format(' And %s more.', cardinality(x.ids) - 8) else '' end));
    n := n + 1;
  end loop;
  return n;
end $$;
create function _it_late_line(p_id text, p_who boolean default false) returns text language sql stable security definer set search_path = public as $$
  select format('%s: %s priority, was due %s%s.', t.id, lower(t.priority), to_char(t.due_at at time zone _tz(), 'FMMonth FMDD "at" FMHH12:MI AM'),
                case when p_who then coalesce(', with ' || (select _hire_strip(full_name) from people where id = t.assigned_to), ', with nobody') else '' end) from it_tickets t where t.id = p_id
$$;

-- By the hour, in working hours, with the sweep that already visits every district
create function _it_hourly() returns int language sql security definer set search_path = public as $$
  select case when extract(isodow from l) < 6 and l::time between '07:00' and '18:00' then _daily_technology_notices() else 0 end from (select now() at time zone _tz() as l) z
$$;
do $do$ begin
  perform pg_temp.swap('sweep_all_organizations()', $x$'picture_recordings', _picture_sweep()$x$, $x$'picture_recordings', _picture_sweep(), 'tickets_past_due', _it_hourly()$x$);
end $do$;

revoke all on function _daily_planning_notices(), _pf_plan_lead(pf_plans), _it_tell_assigned(text), _it_lead(), _daily_technology_notices(), _it_late_line(text, boolean), _it_hourly() from public, anon, authenticated;
select _hand_functions_to_app();
