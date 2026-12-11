-- 0204 The App, phase 1: my work (docs/work-orders/2026-12-10-app.md; docs/design/app.md).
--
-- One answer to "what is waiting on me?", so the App, the bell and the phone badge can all show the same list and
-- the same number. Core never reads a stack's tables: a stack that has asks waiting on a person registers a `todo`
-- provider (0144), and my_work() calls the providers of the stacks the district has turned on.
--
--   todo   f(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
--
-- A provider answers for the signed-in person only (current_person_id()), applies its stack's own rule for who the ask
-- waits on, and must not write: listing an ask is not a decision, so nothing is logged or refused here. The official
-- action still passes the stack's own check when the person opens the link and acts.
-- Nothing here closes an ask. A row leaves the list when its stack stops returning it.

alter table core_providers drop constraint core_providers_kind_check;
alter table core_providers add constraint core_providers_kind_check
  check (kind in ('report_feed', 'audience', 'sync_import', 'records_search', 'todo'));

create or replace function _provider_shape(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind
    when 'report_feed' then 'TABLE(record_type text, record_key text, source_ref text, data jsonb)'
    when 'audience'    then 'TABLE(person uuid, channel_hints jsonb)'
    when 'sync_import' then 'jsonb'
    when 'records_search' then 'TABLE(ref text, title text, kind text, at timestamp with time zone, held_by text, dup_key text, meta jsonb)'
    when 'todo'        then 'TABLE(key text, title text, detail text, due date, link text)' end
$$;

-- ---------------------------------------------------------------- Work Order: open work orders nobody is assigned to
-- Waits on whoever may assign one: a Facilities manager or above, or the chief over the department (the same rule
-- update_work_order enforces, 0003).
create or replace function facilities_assign_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select w.id, 'Assign ' || w.id || ': ' || w.title,
         concat_ws(' · ', w.priority || ' priority', (select r.name from records r where r.id = w.location)),
         null::date, '#/work_orders/work-orders'
    from work_orders w
   where w.status = 'Open' and w.assigned_to is null
     and (person_rank(current_person_id(), dept_for('facilities')) >= 3 or chief_over(current_person_id(), dept_for('facilities')))
$$;
revoke all on function facilities_assign_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'facilities.assign', 'facilities', 'facilities_assign_todo(jsonb)', 'Work orders waiting to be assigned');

-- ---------------------------------------------------------------- Human Resource: leave requests waiting on a supervisor
-- Waits on the employee's supervisor, or a campus administrator who may approve absences there: the first two answers
-- of _hr_may_decide (0063), read without writing to the audit log. No one is shown their own request. The link is the
-- Employee Stack's Absences screen, where a supervisor or campus administrator decides (HR's own queue is #/hr/leave).
create or replace function people_absence_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select a.id::text, 'Decide ' || p.full_name || '''s leave request',
         t.name || ' · ' || to_char(a.starts, 'FMMon FMDD') || case when a.ends > a.starts then ' to ' || to_char(a.ends, 'FMMon FMDD') else '' end,
         a.starts, '#/campus/absences'
    from absences a join people p on p.id = a.person
    join leave_types t on t.org_id = a.org_id and t.id = a.leave_type
   where a.status = 'Requested' and a.person <> current_person_id()
     and (hr_supervisor(a.person) = current_person_id() or campus_may('campus.absence.approve', a.person))
$$;
revoke all on function people_absence_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'people.absences', 'people', 'people_absence_todo(jsonb)', 'Leave requests waiting on a supervisor');

-- ---------------------------------------------------------------- Core: my work
-- The person's open task assignments (the one task engine), then each turned-on stack's asks. A provider that fails
-- is named in `unavailable` and the rest of the list still shows. The System Architect reads no records, so has no list.
create or replace function my_work() returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); items jsonb; p record; got jsonb; off jsonb := '[]';
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see your work.');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('source', 'core.tasks', 'stack', 'core', 'key', a.id::text, 'title', k.title,
           'detail', k.details, 'due', k.due, 'link', null)), '[]')
    into items
    from task_assignments a join tasks k on k.id = a.task_id
   where a.assignee = me and a.status = 'Assigned' and k.status = 'Open';
  for p in select c.key, c.module, c.label from core_providers c
            where c.kind = 'todo'
              and (c.module = 'core' or exists (select 1 from org_stacks o where o.org_id = current_org() and o.stack_id = c.module))
            order by c.key loop
    begin
      got := call_provider('todo', p.key, '{}');
      items := items || coalesce((select jsonb_agg(x || jsonb_build_object('source', p.key, 'stack', p.module))
                                    from jsonb_array_elements(got) x), '[]');
    exception when others then
      off := off || jsonb_build_object('source', p.key, 'label', p.label);
    end;
  end loop;
  return jsonb_build_object('allowed', true, 'count', jsonb_array_length(items), 'unavailable', off,
    'items', (select coalesce(jsonb_agg(x order by x ->> 'due' nulls last, x ->> 'title'), '[]') from jsonb_array_elements(items) x));
end $$;
grant execute on function my_work() to authenticated;
revoke execute on function my_work() from public, anon;

select _hand_functions_to_app();
