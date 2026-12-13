-- 0225 The App: more of what waits on a person (docs/work-orders/2026-12-10-role-home-and-need-to-know.md, tasks 6 and 8).
--
-- Four stacks already answer "what is mine to do?" on their own screens. Each now says the same thing to my work
-- (0208) through a `todo` provider, so the App's list and its count hold it too. A provider adds no rule: it is the
-- stack's own answer, or the stack's own table read by the rule the stack's screen already applies, for the signed-in
-- person only. None writes.
--
--   finance.needs_me      Business and Finance: needs_me() (0124), the list above its Overview
--   technology.tickets    Technology: the tickets on My work (assigned to me and not finished)
--   elevate.appraisal     Elevate: my own appraisal steps, and the appraiser's queue, as elevate_home() (0202) lists them
--   governance.owned      Board and Governance: open directives I am responsible for, and active priorities I own
--
-- Business and Finance approvals were kept off my work in phase 1 because `authorize` logs every time it is asked
-- (decision D7). needs_me() never used `authorize`: it asks check_authority, which answers the same question and
-- writes nothing, and has done since 0124. So the authority model is untouched, and D7 is not needed for this list.
--
-- Public Information's department work is not a provider. Each assignment already opens a Core task for the person
-- (0177), which my work lists as a task; a provider would list it twice.
--
-- Also here: a substitute can be someone's favorite once (task 8).

-- ---------------------------------------------------------------- Business and Finance: what needs me
create or replace function finance_needs_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select n.kind || ':' || n.id, n.kind || ': ' || n.title, n.why, n.due, '#/business_office/' || n.link
    from needs_me() n
$$;
revoke all on function finance_needs_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'finance.needs_me', 'finance', 'finance_needs_todo(jsonb)', 'Business and Finance decisions waiting on you');

-- ---------------------------------------------------------------- Technology: my tickets
-- The same rows as the stack's My work screen: assigned to me and neither resolved nor closed.
create or replace function technology_ticket_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select t.id, t.id || ': ' || t.title,
         concat_ws(' · ', t.priority || ' priority', t.status, (select r.name from records r where r.id = t.location)),
         (t.due_at at time zone _tz())::date, '#/technology/my-work'
    from it_tickets t
   where t.assigned_to = current_person_id() and t.status not in ('Resolved', 'Closed')
$$;
revoke all on function technology_ticket_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'technology.tickets', 'technology', 'technology_ticket_todo(jsonb)', 'Technology tickets assigned to you');

-- ---------------------------------------------------------------- Elevate: my appraisal, and my queue as an appraiser
-- The rows elevate_home() (0202) shows this person, by the same rules and the same helpers, without the rest of that
-- screen (the campus and coaching sections run the deadline rules over many more appraisals, and my work is read on
-- every open of the App). The employee's side is the steps of their own open appraisal and a summative waiting for
-- their acknowledgment; answering shared feedback is their choice, not an ask, so it is not listed. The appraiser's
-- side is the stack's queue: late and near steps, feedback not yet shared, and conferences in the next two weeks.
create or replace function elevate_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  with me as materialized (select current_person_id() id, _elv_today() today, coalesce((_setting('elevate_feedback_target_days') #>> '{}')::int, 5) target),
       own as materialized (select _elv_open_evaluation(me.id) id from me where me.id is not null),
       mine as materialized (select e.id, p.full_name from me join elv_evaluations e on e.appraiser = me.id and e.status <> 'Closed' join people p on p.id = e.employee),
       st as materialized (select m.id, m.full_name, s from mine m, jsonb_array_elements(_elv_open_steps(m.id, 'appraiser')) s where s ->> 'status' in ('Overdue', 'Due soon')),
       dr as (select o.id, p.full_name, o.kind, (o.started_at at time zone 'America/Chicago')::date seen
                from me join elv_observations o on o.observer = me.id and o.status = 'Draft' join people p on p.id = o.employee),
       x as (
         select 'step:' || (s ->> 'what') k, s ->> 'what' t, 'Your appraisal · ' || (s ->> 'status') d, s ->> 'due' due, 'my-appraisal' l
           from own, jsonb_array_elements(_elv_open_steps(own.id, 'employee')) s where own.id is not null
         union all
         select 'acknowledge:' || a.id, 'Acknowledge your summative appraisal', 'Your appraiser shared it with you', null, 'my-appraisal'
           from (select e.id from me join elv_evaluations e on e.employee = me.id and e.status = 'Summative shared' order by e.summative_shared_at desc limit 1) a
         union all
         select st.id || ':' || (s ->> 'what'), s ->> 'what', st.full_name || ' · ' || (s ->> 'status'), s ->> 'due', 'command-center' from st
         union all
         select dr.id || ':feedback', case when me.today - dr.seen > me.target then 'Share feedback: ' else 'Finish the draft: ' end || lower(dr.kind),
                dr.full_name || ' · ' || case when me.today - dr.seen > me.target then 'Past the district target' else 'Draft' end, (dr.seen + me.target)::text, 'command-center'
           from dr, me
         union all
         select c.id || ':conference', 'Conference: ' || lower(c.kind), m.full_name || ' · Scheduled', (c.scheduled_at at time zone 'America/Chicago')::date::text, 'command-center'
           from elv_conferences c join mine m on m.id = c.evaluation where c.held_at is null and c.scheduled_at between now() and now() + interval '14 days')
  select x.k, x.t, x.d, case when x.due ~ '^\d{4}-\d{2}-\d{2}' then left(x.due, 10)::date end, '#/elevate/' || x.l from x
$$;
revoke all on function elevate_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'elevate.appraisal', 'elevate', 'elevate_todo(jsonb)', 'Appraisal steps waiting on you');

-- ---------------------------------------------------------------- Board and Governance: what I own
-- An open directive names the person responsible, and an active priority names its owner. Each is listed for that
-- person when they may open the stack's screens at all (governance.view, the rule governance_directives() and
-- governance_workspace() apply), so the link never opens a screen they cannot read.
create or replace function governance_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'directive:' || d.id, 'Board directive: ' || left(d.description, 140),
         concat_ws(' · ', d.status, 'From the ' || to_char(m.meeting_date, 'FMMonth FMDD') || ' meeting'), d.due_on, '#/governance/directives'
    from board_directives d join board_meetings m on m.id = d.meeting
   where d.responsible = current_person_id() and d.status in ('Open', 'In progress') and _gov_can('governance.view')
  union all
  select 'priority:' || g.id, g.kind || ': ' || g.title, g.department, g.due_on, '#/governance/workspace'
    from governance_priorities g
   where g.owner = current_person_id() and g.status = 'Active' and _gov_can('governance.view')
$$;
revoke all on function governance_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'governance.owned', 'governance', 'governance_todo(jsonb)', 'Board directives and priorities you own');

-- ---------------------------------------------------------------- Employee: a favorite substitute, once
-- Nothing stopped the same substitute being listed twice on one teacher's list or one campus's, and the demo seed
-- added its rows again on every load, so My day showed a name twice. Keep the oldest of each and hold the rule.
delete from sub_favorites a using sub_favorites b
 where a.org_id = b.org_id and a.sub = b.sub
   and a.owner_person is not distinct from b.owner_person and a.campus is not distinct from b.campus
   and (a.added_at, a.id) > (b.added_at, b.id);
create unique index if not exists sub_favorites_person_once on sub_favorites (org_id, sub, owner_person) where owner_person is not null;
create unique index if not exists sub_favorites_campus_once on sub_favorites (org_id, sub, campus) where campus is not null;

select _hand_functions_to_app();
