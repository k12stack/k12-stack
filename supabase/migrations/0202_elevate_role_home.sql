-- 0202 Elevate: each person's own home screen and menu, by the part they play (owner request, 2026-12-10: "A teacher
-- sees what they need to see. A coach sees only what they need. An appraiser sees what they need to see and the
-- Director sees what they need... The dashboards should support and promote efficiency for their specific roles.")
--
--   * elevate_roles() names the parts the signed-in person plays, from the records themselves, not from a title:
--       employee     has an appraisal, a shared visit or a growth plan
--       appraiser    appraises someone in an appraisal not yet closed
--       coach        is assigned to coach someone today
--       lead         heads a campus
--       instruction  is the chief over Educator Effectiveness (the Chief Academic Officer by default)
--       office       works in Educator Effectiveness
--     The app shows a screen in the menu only to the parts that use it (manifest menuNeeds, "role:<part>"). Hiding a
--     screen is for focus, not security: every server function still checks who may see what.
--   * elevate_home() is one answer for the Overview, a section per part, each led by what needs the person next. It
--     carries no rating, score or ranking, and the office's section is counts and dates only (Educ. Code 21.355, 0200).

create or replace function elevate_roles() returns jsonb language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() id, _elv_today() today)
  select coalesce(to_jsonb(array_remove(array[
    case when exists (select 1 from elv_evaluations e where e.employee = me.id) or exists (select 1 from elv_observations o where o.employee = me.id and o.status = 'Shared')
              or exists (select 1 from elv_plans p where p.employee = me.id) then 'employee' end,
    case when exists (select 1 from elv_evaluations e where e.appraiser = me.id and e.status <> 'Closed') then 'appraiser' end,
    case when exists (select 1 from elv_coaches c where c.coach = me.id and c.starts <= me.today and (c.ends is null or c.ends >= me.today)) then 'coach' end,
    case when exists (select 1 from org_units u where u.kind = 'campus' and u.head_person = me.id) then 'lead' end,
    case when chief_head_over('educator_effectiveness') = me.id then 'instruction' end,
    case when exists (select 1 from role_assignments ra where ra.person_id = me.id and ra.department_id = 'educator_effectiveness' and assignment_active(ra)) then 'office' end
  ], null)), '[]'::jsonb)
  from me where me.id is not null
$$;

-- Steps of an appraisal still to do, for one side of it.
create or replace function _elv_open_steps(p_evaluation uuid, p_who text) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('what', i ->> 'what', 'due', i ->> 'due', 'status', i ->> 'status', 'who', i ->> 'who') order by i ->> 'due' nulls last), '[]')
    from jsonb_array_elements(_elv_deadlines(p_evaluation) -> 'items') i
   where i ->> 'status' in ('Overdue', 'Due soon', 'Open') and i ->> 'who' ilike '%' || p_who || '%'
$$;
revoke all on function _elv_open_steps(uuid, text) from public, anon, authenticated;

create or replace function elevate_home() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := current_person_id(); roles jsonb := elevate_roles(); today date := _elv_today();
  target int := coalesce((_setting('elevate_feedback_target_days') #>> '{}')::int, 5); out jsonb; ev uuid;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  out := jsonb_build_object('allowed', true, 'name', (select full_name from people where id = me), 'today', today, 'roles', roles, 'target_days', target,
    'cycle', (select jsonb_build_object('name', c.name, 'starts', c.starts, 'ends', c.ends) from elv_cycles c where c.status = 'Open' order by c.starts desc limit 1));

  -- The person being appraised: what is theirs to do, and nothing about anyone else.
  if roles ? 'employee' then
    ev := _elv_open_evaluation(me);
    out := out || jsonb_build_object('employee', jsonb_build_object(
      'evaluation', (select jsonb_build_object('id', e.id, 'status', e.status, 'appraiser', ap.full_name, 'framework', f.short || ', version ' || f.version)
                       from elv_evaluations e join people ap on ap.id = e.appraiser join elv_frameworks f on f.id = e.framework where e.id = ev),
      'steps', case when ev is null then '[]'::jsonb else _elv_open_steps(ev, 'employee') end,
      'to_acknowledge', (select e.id from elv_evaluations e where e.employee = me and e.status = 'Summative shared' order by e.summative_shared_at desc limit 1),
      'to_answer', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'kind', o.kind, 'observer', p.full_name, 'shared_at', o.shared_at) order by o.shared_at desc), '[]')
                      from elv_observations o join people p on p.id = o.observer
                     where o.employee = me and o.status = 'Shared' and o.shared_at > now() - interval '30 days' and not exists (select 1 from elv_responses r where r.observation = o.id)),
      'goals_to_agree', (select count(*) from elv_goals g where g.evaluation = ev and g.status = 'Draft'),
      'plan_open', (select count(*) from elv_plan_items i join elv_plans p on p.id = i.plan where p.employee = me and p.status = 'Active' and i.status in ('Planned', 'In progress')),
      'plan_due', (select count(*) from elv_plan_items i join elv_plans p on p.id = i.plan where p.employee = me and p.status = 'Active' and i.status in ('Planned', 'In progress') and i.due_on <= today + 14),
      'coaches', (select coalesce(jsonb_agg(p.full_name order by p.full_name), '[]') from elv_coaches c join people p on p.id = c.coach
                   where c.employee = me and c.starts <= today and (c.ends is null or c.ends >= today))));
  end if;

  -- The appraiser: one queue, most pressing first.
  if roles ? 'appraiser' then
    out := out || jsonb_build_object('appraiser', (
      with mine as (select e.id, e.status, p.full_name from elv_evaluations e join people p on p.id = e.employee where e.appraiser = me and e.status <> 'Closed'),
      st as (select m.id, m.full_name, s from mine m, jsonb_array_elements(_elv_open_steps(m.id, 'appraiser')) s where s ->> 'status' in ('Overdue', 'Due soon')),
      dr as (select o.id, p.full_name, o.kind, (o.started_at at time zone 'America/Chicago')::date seen, today - (o.started_at at time zone 'America/Chicago')::date days
               from elv_observations o join people p on p.id = o.employee where o.observer = me and o.status = 'Draft'),
      cf as (select c.kind, c.scheduled_at, m.id, m.full_name from elv_conferences c join mine m on m.id = c.evaluation where c.held_at is null and c.scheduled_at between now() and now() + interval '14 days'),
      q as (select 1 rank, s ->> 'what' what, full_name employee, id evaluation, null::uuid observation, s ->> 'due' due, s ->> 'status' status from st where s ->> 'status' = 'Overdue'
            union all select 2, 'Share feedback: ' || lower(kind), full_name, null, id, (seen + target)::text, 'Past the district target' from dr where days > target
            union all select 3, s ->> 'what', full_name, id, null, s ->> 'due', s ->> 'status' from st where s ->> 'status' = 'Due soon'
            union all select 4, 'Conference: ' || lower(kind), full_name, id, null, (scheduled_at at time zone 'America/Chicago')::date::text, 'Scheduled' from cf
            union all select 5, 'Finish the draft: ' || lower(kind), full_name, null, id, (seen + target)::text, 'Draft' from dr where days <= target)
      select jsonb_build_object(
        'people', (select count(*) from mine),
        'overdue', (select count(*) from st where s ->> 'status' = 'Overdue'),
        'due_soon', (select count(*) from st where s ->> 'status' = 'Due soon'),
        'drafts', (select count(*) from dr), 'drafts_late', (select count(*) from dr where days > target),
        'awaiting_ack', (select count(*) from mine where status = 'Summative shared'),
        'conferences', (select count(*) from cf),
        'queue', (select coalesce(jsonb_agg(jsonb_build_object('what', what, 'employee', employee, 'evaluation', evaluation, 'observation', observation, 'due', due, 'status', status) order by rank, due nulls last), '[]')
                    from (select * from q order by rank, due nulls last limit 15) z))));
  end if;

  -- The coach: the teachers they coach, and when they last saw each. No appraisal data.
  if roles ? 'coach' then
    out := out || jsonb_build_object('coach', jsonb_build_object('teachers', (
      select coalesce(jsonb_agg(jsonb_build_object('employee', p.full_name, 'employee_id', c.employee, 'focus', c.focus, 'since', c.starts,
          'last_visit', lv.at, 'days', case when lv.at is null then null else today - (lv.at at time zone 'America/Chicago')::date end,
          'drafts', (select count(*) from elv_observations o where o.observer = me and o.employee = c.employee and o.status = 'Draft'),
          'plan_open', (select count(*) from elv_plan_items i join elv_plans pl on pl.id = i.plan where pl.employee = c.employee and pl.status = 'Active' and i.status in ('Planned', 'In progress')))
        order by lv.at nulls first, p.full_name), '[]')
        from elv_coaches c join people p on p.id = c.employee
        left join lateral (select max(o.started_at) at from elv_observations o where o.observer = me and o.employee = c.employee and o.status <> 'Discarded') lv on true
       where c.coach = me and c.starts <= today and (c.ends is null or c.ends >= today))));
  end if;

  -- The campus leader: the campus's appraisals by stage, and each appraiser's overdue steps. Counts only.
  if roles ? 'lead' then
    out := out || jsonb_build_object('lead', (
      with ev as (select e.id, e.status, e.appraiser, ap.full_name appraiser_name, u.name campus
                    from elv_evaluations e join elv_cycles c on c.id = e.cycle and c.status = 'Open' join org_units u on u.id = e.campus and u.head_person = me join people ap on ap.id = e.appraiser),
           od as (select ev.id, (select count(*) from jsonb_array_elements(_elv_open_steps(ev.id, '')) s where s ->> 'status' = 'Overdue') n from ev)
      select jsonb_build_object('campuses', (select coalesce(jsonb_agg(distinct campus), '[]') from ev),
        'total', (select count(*) from ev),
        'by_status', (select coalesce(jsonb_object_agg(status, n), '{}') from (select status, count(*) n from ev group by status) s),
        'overdue', (select coalesce(sum(n), 0) from od),
        'by_appraiser', (select coalesce(jsonb_agg(jsonb_build_object('appraiser', a, 'mine', a_id = me, 'appraisals', n, 'overdue', o) order by o desc, a), '[]')
                           from (select ev.appraiser_name a, ev.appraiser a_id, count(*) n, sum(od.n)::int o from ev join od on od.id = ev.id group by 1, 2) z),
        'visits_shared_30', (select count(*) from elv_observations o join ev on ev.id = o.evaluation where o.status = 'Shared' and o.shared_at > now() - interval '30 days'))));
  end if;

  -- The office: the cycle in counts and dates, never content.
  if roles ? 'office' then
    out := out || jsonb_build_object('office', (
      with ev as (select e.id, e.status from elv_evaluations e join elv_cycles c on c.id = e.cycle and c.status = 'Open'),
           od as (select ev.id, (select count(*) from jsonb_array_elements(_elv_open_steps(ev.id, '')) s where s ->> 'status' = 'Overdue') n from ev)
      select jsonb_build_object('total', (select count(*) from ev),
        'by_status', (select coalesce(jsonb_object_agg(status, n), '{}') from (select status, count(*) n from ev group by status) s),
        'overdue_steps', (select coalesce(sum(n), 0) from od), 'appraisals_overdue', (select count(*) from od where n > 0),
        'second_appraisals', (select count(*) from elv_second_appraisals s where s.status <> 'Recorded'),
        'orientation_needed', (select count(*) from ev where _elv_needs_orientation(ev.id) and _elv_orientation(ev.id) is null),
        'frameworks_waiting', (select count(*) from elv_frameworks f where f.status = 'Draft'),
        'measures_waiting', (select count(*) from elv_growth_measures m where m.status = 'Draft'),
        'calendar_not_given', (select count(*) from elv_cycles c where c.status = 'Open' and c.calendar_given_on is null),
        'coaching', (select count(*) from elv_coaches c where c.starts <= today and (c.ends is null or c.ends >= today)),
        'can_manage', _elv_can('elevate.office.manage'))));
  end if;

  -- The chief over instruction: campuses as groups, never people.
  if roles ? 'instruction' then
    out := out || jsonb_build_object('instruction', jsonb_build_object('campuses', (
      select coalesce(jsonb_agg(jsonb_build_object('campus', u.name, 'appraisals', x.n, 'visits_shared_30', x.v) order by u.name), '[]')
        from (select e.campus, count(distinct e.id) n, count(o.id) filter (where o.status = 'Shared' and o.shared_at > now() - interval '30 days') v
                from elv_evaluations e join elv_cycles c on c.id = e.cycle and c.status = 'Open' left join elv_observations o on o.evaluation = e.id group by e.campus) x
        join org_units u on u.id = x.campus)));
  end if;
  return out;
end $$;

-- A sample file in the demo has no bytes behind it; the screen says so instead of opening it.
create or replace function _elv_visit_files_json(p_observation uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'kind', f.kind, 'name', f.name, 'path', f.path, 'mime', f.mime, 'bytes', f.bytes, 'seconds', f.seconds, 'sample', f.sample,
      'transcript', f.transcript, 'transcript_by', f.transcript_by, 'transcript_model', f.transcript_model, 'added_at', f.added_at) order by f.added_at), '[]')
    from elv_visit_files f where f.observation = p_observation
$$;
revoke all on function _elv_visit_files_json(uuid) from public, anon, authenticated;

grant execute on function elevate_roles(), elevate_home() to authenticated;
revoke execute on function elevate_roles(), elevate_home() from public, anon;
select _hand_functions_to_app();
