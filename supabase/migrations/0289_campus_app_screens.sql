-- 0289: the Employee Stack (app id `campus`) screens on the phone (batch 4 of the native rebuild plan, 2026-12-21).
-- The website's My day, My HR, Absences, Subs, Staff, Access, Sub jobs, My schedule and My profile (app/pages/campus.js,
-- and My HR from app/pages/hr.js) already read through server functions that check the person: my_day, my_hr,
-- my_leave, my_time, my_relations, campus_absences, campus_staff_list, campus_fill_board, campus_job_subs, my_sub_home
-- and capability_matrix. The phone calls those same functions, and every change goes through the website's own
-- functions (punch, campus_request_absence, withdraw_absence, approve_absence, deny_absence, sub_favorite,
-- campus_job_action, campus_assign_sub, campus_post_job, sub_accept, sub_set_days, sub_drop, sub_save_profile,
-- complete_onboarding_item, submit_timesheet, set_time_pin, acknowledge_discipline, appeal_grievance, file_grievance,
-- request_accommodation, set_person_capability, staff_department), which check again who may. Nothing here sends
-- money out or changes a payroll step or bank details.
--
-- The website reads three things straight from tables, which the phone can't: the leave types for a leave request
-- (leave_types, readable by staff at levels 1 to 5 and the superintendent), the campuses and categories for My day's
-- Work order and Tech ticket forms (records and settings), and the people on the campus team for the Access screen
-- (role_assignments and people, readable by the department's own staff). Each gets one reader here, returning what the
-- same person reads on the website. My day's work order and tech ticket go through create_work_order and
-- create_it_ticket, as on the website.

-- A substitute: the website's menu shows a substitute (a role whose base is Substitute) the sub screens only.
create or replace function _campus_app_is_sub() returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and exists (
    select 1 from role_assignments a join roles r on r.name = a.role
     where a.person_id = current_person_id() and assignment_active(a) and r.base = 'Substitute')
$$;

-- Who sees each phone screen, as the website's menu decides it (app/app.js and stacks/manifest.js): a substitute gets
-- Sub jobs, My schedule and My profile; everyone else signed in gets My day, My HR and Absences, and Subs, Staff and
-- Access by the capability the website's menu asks for (0281's needs, through _app_menu_may).
create or replace function _campus_app_may(p_stack text, p_screen text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare sub boolean;
begin
  if p_stack <> 'campus' or current_person_id() is null then return false; end if;
  sub := _campus_app_is_sub();
  if p_screen in ('Sub jobs', 'My schedule', 'My profile') then return sub; end if;
  if sub then return false; end if;
  if p_screen in ('My day', 'My HR', 'Absences') then return true; end if;
  if p_screen in ('Subs', 'Staff', 'Access') then return coalesce(_app_menu_may(p_stack, p_screen), false); end if;
  return false;
end $$;

-- ------------------------------------------------------------------------------------------------ leave types
-- The leave a request can be for, as the website's Request leave form lists it (active types, in the district's order).
create or replace function campus_app_leave_types() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to request leave.'); end if;
  if not (coalesce(current_level(), 0) between 1 and 5 or coalesce(reads_all(), false)) then
    return jsonb_build_object('allowed', false, 'reason', 'Leave is requested by district staff. Substitutes mark days off under Sub jobs.');
  end if;
  return jsonb_build_object(
    'allowed', true,
    'types', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'paid', t.paid, 'counts', t.counts,
                                                           'protects_job', t.protects_job, 'basis', t.basis)
                                        order by t.sort, t.name), '[]')
                from leave_types t where t.active));
end $$;

-- ------------------------------------------------------------------------------------------------ quick requests
-- My day's Work order and Tech ticket forms: the campuses (location records with a map point, as the website lists
-- them, and the locations of the district's campuses) and the district's categories, which the website reads from
-- records and settings. The work order and ticket themselves go through
-- create_work_order and create_it_ticket, as on the website.
create or replace function campus_app_request_options() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to send a work order or a tech ticket.'); end if;
  if not (coalesce(current_level(), 0) between 1 and 5 or coalesce(reads_all(), false)) then
    return jsonb_build_object('allowed', false, 'reason', 'Work orders and tech tickets are sent by district staff.');
  end if;
  return jsonb_build_object(
    'allowed', true,
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'key', r.key, 'name', replace(r.name, ' (demo)', ''))
                                           order by r.name), '[]')
                   from records r
                  where r.kind = 'location'
                    and (r.data ->> 'lat' is not null
                         or exists (select 1 from org_units u where u.kind = 'campus' and u.location = r.id))),
    'wo_categories', coalesce((select value from settings where key = 'wo_categories'),
                              '["HVAC", "Electrical", "Plumbing", "General"]'::jsonb),
    'it_categories', coalesce((select value from settings where key = 'it_categories'),
                              '["Device", "Network", "Account and access", "Software", "Classroom AV", "Printing"]'::jsonb));
end $$;

-- ------------------------------------------------------------------------------------------------ Access
-- The people the website's Access panel lists: the campus team of the caller's own campus department (everyone with a
-- job title there), or, for someone with no campus department, every active staff member. What each person can do is
-- capability_matrix's, which checks again who may see it; changes go through set_person_capability and
-- staff_department. The superintendent reads the team but is not offered changes, as capability_matrix decides.
create or replace function campus_app_access() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); dept text; manage boolean;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see campus access.'); end if;
  manage := coalesce(current_level(), 0) = 6 or coalesce(has_capability(me, 'campus.team.manage'), false);
  if not manage and not coalesce(reads_all(), false) and not coalesce(stack_parts('campus'), '[]'::jsonb) ? 'reader' then
    return jsonb_build_object('allowed', false,
      'reason', 'Campus access is for the principal and others who manage the campus team. Your own access is set by your job title.');
  end if;
  select a.department_id into dept
    from role_assignments a
   where a.person_id = me and assignment_active(a) and a.department_id like 'campus\_%' and a.department_id <> 'campus_services'
   order by a.starts, a.department_id limit 1;
  return jsonb_build_object(
    'allowed', true,
    'can_manage', manage,
    'can_add', manage and dept is not null,
    'department', dept,
    'department_name', (select u.name from org_units u where u.id = dept),
    'team', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title,
                                                          'roles', (select coalesce(jsonb_agg(distinct a.role), '[]')
                                                                      from role_assignments a
                                                                     where a.person_id = p.id and assignment_active(a)
                                                                       and (dept is null or a.department_id = dept)))
                                       order by p.full_name), '[]')
               from people p
              where p.active and p.id <> me
                and (case when dept is null then p.level between 1 and 5
                          else exists (select 1 from role_assignments a where a.person_id = p.id and a.department_id = dept
                                          and assignment_active(a)) end)),
    'candidates', case when manage and dept is not null then
                    (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'name', x.full_name, 'title', x.title)
                                               order by x.full_name), '[]')
                       from (select p.id, p.full_name, p.title from people p
                              where p.active and p.level between 1 and 5 and p.id <> me
                                and not exists (select 1 from role_assignments a where a.person_id = p.id and a.department_id = dept
                                                   and assignment_active(a))
                              order by p.full_name limit 500) x)
                  else '[]'::jsonb end,
    'roles', case when manage and dept is not null then
               (select coalesce(jsonb_agg(jsonb_build_object('name', r.name, 'base', r.base) order by r.base, r.name), '[]')
                  from roles r
                 where r.base in ('Teacher', 'Instructional Aide', 'Attendance Clerk', 'Administrative Assistant', 'Counselor',
                                  'Assistant Principal', 'Principal', 'Director'))
             else '[]'::jsonb end);
end $$;

revoke all on function _campus_app_is_sub(), _campus_app_may(text, text) from public, anon, authenticated;
grant execute on function campus_app_leave_types(), campus_app_request_options(), campus_app_access() to authenticated;
revoke execute on function campus_app_leave_types(), campus_app_request_options(), campus_app_access() from public, anon;

-- ------------------------------------------------------------------------------------------------ the phone's screens
-- In the website's menu order: the default menu, then the substitute's. Signatures (0278) stays at 920.
select _register_app_screen('campus', 'My day', 'Employee', 'My day', 'sun.horizon', '_campus_app_may(text,text)', 10);
select _register_app_screen('campus', 'My HR', 'Employee', 'My HR', 'person.text.rectangle', '_campus_app_may(text,text)', 20);
select _register_app_screen('campus', 'Absences', 'Employee', 'Absences', 'calendar.badge.minus', '_campus_app_may(text,text)', 30);
select _register_app_screen('campus', 'Subs', 'Employee', 'Sub jobs to fill', 'person.badge.clock', '_campus_app_may(text,text)', 40);
select _register_app_screen('campus', 'Staff', 'Employee', 'Campus staff', 'person.3', '_campus_app_may(text,text)', 50);
select _register_app_screen('campus', 'Access', 'Employee', 'Campus access', 'key', '_campus_app_may(text,text)', 60);
select _register_app_screen('campus', 'Sub jobs', 'Employee', 'Sub jobs', 'calendar', '_campus_app_may(text,text)', 70);
select _register_app_screen('campus', 'My schedule', 'Employee', 'My schedule', 'calendar.badge.clock', '_campus_app_may(text,text)', 80);
select _register_app_screen('campus', 'My profile', 'Employee', 'My profile', 'person.crop.circle', '_campus_app_may(text,text)', 90);

select _hand_functions_to_app();
