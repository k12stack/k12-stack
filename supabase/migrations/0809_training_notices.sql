-- 0809: required training says so by itself (rivals audit, December 2026).
-- To the person     when a training is asked of them, before it is due, and once when it is past due. One message a morning, whatever it holds.
-- To the supervisor on the first weekday of the week, who of their own staff is past due: names and how many, never why.
-- Who owes what is _training_rows (0782), the same list every screen reads. The supervisor is the one HR's positions name (hr_supervisor), or
-- else the one on the person's department role.
-- Nothing old goes out: a past due notice only follows one that was sent before the date, and the trainings a district already asks for are
-- not announced again. One switch turns all of it off.
-- _daily_training_notices() is one of the daily steps the weekday morning timer calls inside each district. It is not a timer itself.
-- Space: one small row for each person who has been told anything, changed in place; one date on training_requirements; two settings.
-- Checks: stacks/people/tests/training_notices.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0809: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, s.k, s.v::jsonb, s.b, 'Human Resources', s.l, s.d, s.t, 'department:human_resources', s.lo, s.hi from organizations o cross join (values
  ('training_notices_on', 'true', 'A district choice. No law asks for the reminder.', 'Remind people about required training', 'A message when a training is asked of someone, before it is due and once when it is past due, and each week to a supervisor whose staff are past due.', 'boolean', null::numeric, null::numeric),
  ('training_remind_days', '14', 'A district choice. No law sets the number.', 'Days before a required training is due to remind', 'One reminder, this many days before the date.', 'number', 3, 60)
) as s(k, v, b, l, d, t, lo, hi) on conflict do nothing;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('people.training_assigned', 'employee', 'A required training was given to you', false, '{inapp}', 'Required training for you: {what}', '{list}{more} Open My day to start.', '#/campus/my-day'),
  ('people.training_due', 'employee', 'A required training is due soon or past due', false, '{inapp,email}', '{what}', '{list}{more} If you finished it somewhere else, send Human Resources the certificate.', '#/campus/my-day'),
  ('people.training_team', 'employee', 'People who report to you are past due on training', false, '{inapp,email}', '{what} past due on required training', '{list}{more} Ask them to finish it this week.', '#/campus/my-team')
on conflict (topic) do nothing;

alter table training_requirements add column asked_on date;   -- the day it was first asked for, or asked of more people; null for what was there before 0809

-- What each person has been told. told: requirement id -> {due, said: assigned, soon or late}; "*week" -> the Monday of the last supervisor summary.
create table training_notices (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id), told jsonb not null default '{}'
);
select _org_table('training_notices');
select _legal_hold_guard_on('training_notices');
create unique index training_notices_person on training_notices (org_id, person);
revoke all on training_notices from anon, authenticated;

do $do$ begin
  perform pg_temp.swap('save_training_requirement(text,text,text,text,integer,integer,text,boolean)', $x$(id, title, basis, audience, due_month, due_day, renews, active)$x$, $x$(id, title, basis, audience, due_month, due_day, renews, active, asked_on)$x$);
  perform pg_temp.swap('save_training_requirement(text,text,text,text,integer,integer,text,boolean)', $x$p_renews, coalesce(p_active, true))$x$, $x$p_renews, coalesce(p_active, true), (now() at time zone _tz())::date)$x$);
  perform pg_temp.swap('save_training_requirement(text,text,text,text,integer,integer,text,boolean)', $x$renews = excluded.renews, active = excluded.active;$x$, $x$renews = excluded.renews, active = excluded.active,
    -- asked for again, or of a different group: the people it is new to are told
    asked_on = case when (excluded.active and not training_requirements.active) or (training_requirements.audience <> 'All staff' and training_requirements.audience <> excluded.audience) then excluded.asked_on else training_requirements.asked_on end;$x$);
end $do$;

create function _training_supervisor(p_person uuid) returns uuid language sql stable security definer set search_path = public as $$
  select p.id from (values (1, hr_supervisor(p_person)),
      (2, (select a.supervisor from role_assignments a where a.person_id = p_person and a.supervisor is not null and assignment_active(a) order by a.starts desc limit 1))) v(n, id)
    join people p on p.id = v.id and p.active and p.id <> p_person and _access_state(p.id) is distinct from 'ended' order by v.n limit 1
$$;

create function _daily_training_notices() returns int language plpgsql security definer set search_path = public as $$
declare x record; n int := 0; today date := (now() at time zone _tz())::date; days int := coalesce(setting_num('training_remind_days'), 14)::int; monday date := date_trunc('week', (now() at time zone _tz()))::date;
begin
  if not coalesce((_setting('training_notices_on') #>> '{}')::boolean, true) then return 0; end if;
  for x in
    with owes as (
      select t.person, t.id, t.title, t.due, w.told -> t.id as was,
             (w.told -> t.id is null and t.due >= today and (q.asked_on >= today - 14 or h.hire_date between today - 14 and today)) as fresh
        from _training_rows() t join training_requirements q on q.id = t.id left join hr_employees h on h.person = t.person left join training_notices w on w.person = t.person
       where t.status <> 'Complete'),
    say as (
      select *, case when fresh then 'assigned'
                     when due < today and was ->> 'due' = due::text and was ->> 'said' <> 'late' then 'late'
                     when due between today and today + days and (was ->> 'due' is distinct from due::text or was ->> 'said' = 'assigned') then 'soon' end as what from owes),
    lines as (select *, format('%s, %s %s.', title, case when what = 'late' then 'was due' else 'due' end, to_char(due, 'FMMonth FMDD')) as line from say where what is not null)
    select person, what = 'assigned' as fresh, count(*) as n, count(*) filter (where what = 'late') as late, (array_agg(line order by due, title))[1:8] as lines,
           -- given and due within the reminder's days: the one message does for both
           jsonb_object_agg(id, jsonb_build_object('due', due, 'said', case when what = 'assigned' and due <= today + days then 'soon' else what end)) as told
      from lines group by person, what = 'assigned' order by person, 2 loop
    insert into training_notices as w (person, told) values (x.person, x.told) on conflict (org_id, person) do update set told = w.told || excluded.told;
    perform notify(x.person, case when x.fresh then 'people.training_assigned' else 'people.training_due' end, jsonb_build_object(
      'what', case when x.fresh then x.n || case when x.n = 1 then ' training' else ' trainings' end
                   else concat_ws(', ', case when x.late > 0 then case when x.late = 1 then '1 required training is past due' else x.late || ' required trainings are past due' end end,
                                        case when x.n > x.late then case when x.late > 0 then (x.n - x.late) || ' due soon' when x.n = 1 then 'A required training is due soon' else x.n || ' required trainings are due soon' end end) end,
      'list', array_to_string(x.lines, ' '), 'more', case when x.n > 8 then format(' And %s more.', x.n - 8) else '' end));
    n := n + 1;
  end loop;
  -- Supervisors, the first time this runs in a week
  for x in
    with late as (select t.person, _hire_strip(min(t.name)) as name, count(*) as n from _training_rows() t where t.status = 'Overdue' group by t.person),
         under as (select _training_supervisor(l.person) as boss, l.* from late l)
    select u.boss, count(*) as people, (array_agg(u.name || case when u.n > 1 then format(' (%s trainings)', u.n) else '' end order by u.name))[1:15] as names
      from under u left join training_notices w on w.person = u.boss
     where u.boss is not null and coalesce(w.told ->> '*week', '') <> monday::text group by u.boss loop
    insert into training_notices as w (person, told) values (x.boss, jsonb_build_object('*week', monday)) on conflict (org_id, person) do update set told = w.told || excluded.told;
    perform notify(x.boss, 'people.training_team', jsonb_build_object('what', case when x.people = 1 then '1 person on your staff is' else x.people || ' people on your staff are' end,
      'list', array_to_string(x.names, ', ') || '.', 'more', case when x.people > 15 then format(' And %s more.', x.people - 15) else '' end));
    n := n + 1;
  end loop;
  return n;
end $$;

revoke all on function _daily_training_notices(), _training_supervisor(uuid) from public, anon, authenticated;
select _hand_functions_to_app();
