-- Safety and Security on the phone, first part: Today, the weekly door inspection, re-checks and reporting a problem.
-- Thomas, Dec 19: "I never want anything to be available on the web and not the app." The phone calls the stack's own
-- functions (0261, 0262), which check again who may and write the read log as the website does. This adds what the
-- phone needs to hold the person's hand: the two safety steps that wait on one person as to-dos (this week's door
-- walk at a campus they walk, and a fixed door or lock waiting for their re-check), and the Safety screens on the
-- phone's Areas list for the people who may open them. The other Safety screens follow, stack by stack.

-- ---------------------------------------------------------------- who sees what
-- May the person open Safety at all: the department's view, or a campus lead on their own campus.
create or replace function _ss_sees_any() returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and (_ss_can('safety.view') or cardinality(_ss_my_campuses()) > 0)
$$;
-- May the person walk the doors at any campus.
create or replace function _ss_inspects_any() returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and exists (
    select 1 from org_units u where u.kind = 'campus' and u.location is not null and _ss_may_inspect(u.location))
$$;
-- May the person report a door or lock: any member of staff the district's rules allow.
create or replace function _ss_may_report() returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and check_authority(current_person_id(), 'safety.deficiency.report', 'safety') is null
$$;
revoke all on function _ss_sees_any(), _ss_inspects_any(), _ss_may_report() from public, anon, authenticated;

-- ---------------------------------------------------------------- to-dos
-- The steps that are one person's: the weekly walk at a campus the person leads or is named to walk (the department's
-- people may walk any campus, but the walk is the campus's own duty, so it waits on the campus), and a fixed door or
-- lock waiting for its re-check at a campus the person leads, where they did not fix it themselves. Read from the
-- tables, not the screens, so a to-do list does not fill the read log.
create or replace function safety_doors_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  with today as (select _ss_week(_ss_today()) as wk)
  select 'ss-doors:' || u.location, 'Walk the exterior doors at ' || _ss_campus_name(u.location),
         'This week''s door inspection is due: ' || (select count(*) from ss_doors x where x.campus = u.location and _ss_sweep_door(x))
           || ' doors, each closed, latched and locked.',
         (t.wk + 4)::date, '#/safety/doors'
    from org_units u, today t
   where u.kind = 'campus' and u.location is not null
     and (_ss_campus_lead(u.location) or _ss_named('safety.inspection.record', u.location))
     and coalesce((select p.in_use from ss_campus_profile p where p.campus = u.location), true)
     and exists (select 1 from ss_doors x where x.campus = u.location and _ss_sweep_door(x))
     and (_ss_week_state(u.location, t.wk) ->> 'state') = 'Due this week'
  union all
  select 'ss-recheck:' || f.id, 'Re-check ' || coalesce(_ss_door_label(f.door), f.item, 'a door or lock') || ' at ' || _ss_campus_name(f.campus),
         'It was fixed ' || to_char(f.fixed_at, 'FMMon FMDD') || coalesce(' by ' || _ss_person(f.fixed_by), '') || '. Check it closes, latches and locks.',
         (f.fixed_at::date + coalesce(setting_num('safety_recheck_days'), 5)::int), '#/safety/doors'
    from ss_deficiencies f
   where f.status = 'Fixed, awaiting re-check' and f.fixed_by is distinct from current_person_id()
     and _ss_campus_lead(f.campus)
$$;
revoke all on function safety_doors_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'safety.doors', 'safety', 'safety_doors_todo(jsonb)', 'Door inspections and re-checks waiting on you');

-- ---------------------------------------------------------------- the phone's screens
select _register_app_screen('safety', 'Today', 'Safety and Security', 'Safety today', 'shield.lefthalf.filled', '_ss_sees_any()', 10);
select _register_app_screen('safety', 'Doors', 'Safety and Security', 'Door inspection', 'door.left.hand.closed', '_ss_inspects_any()', 20);
select _register_app_screen('safety', 'Report a problem', 'Safety and Security', 'Report a door or lock', 'lock.trianglebadge.exclamationmark', '_ss_may_report()', 30);

select _hand_functions_to_app();
