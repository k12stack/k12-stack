-- 0290: the Human Resources stack's screens on the phone (batch 4 of the native rebuild plan, 2026-12-21).
-- The website's HR screens (app/pages/hr.js, app/pages/hiring.js) read their tables and views directly; the phone can
-- only call server functions, so each screen that read tables gets one reader here. My HR, Jobs and Substitutes
-- already read server functions on the website (my_hr, my_leave, my_time, my_relations, internal_jobs, hr_subs), and
-- the phone calls those same functions.
--
-- The readers run as k12_app, which reads every row of its own district, so each one applies the same test the
-- table's row security gives the person on the website:
--   hr_employees, employee_credentials, position_assignments, absences, timesheets, time_punches, leave_ledger,
--   onboarding_items, background_checks:      HR staff (hr_staff()), the person themselves, or someone they report to
--                                               (hr_reports_to), or the superintendent reading (reads_all()).
--   pay_rates:                                  HR staff, or the person themselves.
--   registry_checks, time_clocks:               HR staff.
--   positions:                                  staff (level 1-5) of HR, Business and Finance or the position's
--                                               department.
--   work_calendars, pay_dates, calendar_workdays,
--   credential_types, leave_types:              any staff member (level 1-5).
--   er_cases, er_notes:                         HR (er_staff()), the investigator assigned, the employee (not an
--                                               investigation; notes marked for them), a supervisor (discipline).
--   employment_contracts:                       hr_can_see(person).
--   applications, interviews:                   hiring_access(application) is not null.
--   job_postings:                               HR staff, an open/closed/filled posting, its hiring manager or requester.
-- Who sees each screen follows the website's menu (0281): every screen but My HR, Jobs and My hiring is on the HR
-- menu for HR staff and the cabinet (Substitutes needs hr.sub.manage); My HR is on everyone's menu; Jobs and My
-- hiring are on the employee menu, for people who are not HR staff.
--
-- Every change goes through the website's own function for that screen, which checks again who may. Nothing here
-- sends money, runs or changes a payroll step, or changes bank details. Entering or approving a pay rate and saving a
-- work calendar (its pay dates and contract days) change what people are paid, so they stay on the website.

-- A campus or person name as the website shows it (it drops the demo marker).
create or replace function _hr8_place(p_name text) returns text
language sql immutable set search_path = public as $$
  select replace(replace(coalesce(p_name, ''), ' (demo)', ''), ' (synthetic)', '')
$$;

create or replace function _hr8_refuse(p_reason text) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('allowed', false, 'reason', p_reason)
$$;

-- HR staff (which includes the HR chief and the superintendent), or the superintendent reading.
create or replace function _hr8_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and (coalesce(hr_staff(), false) or coalesce(reads_all(), false))
$$;

-- Someone who works HR: a role in Human Resources or the chief over it. The superintendent reads but is not offered
-- HR's own changes; each change's function checks again.
create or replace function _hr8_worker() returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null
     and (coalesce(person_rank(current_person_id(), 'human_resources'), 0) >= 1
          or coalesce(chief_over(current_person_id(), 'human_resources'), false))
$$;

-- The people a person reporting up to the signed-in person (hr_reports_to), worked out once per read.
create or replace function _hr8_reports() returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(p.id), '{}') from people p
   where current_person_id() is not null and p.id <> current_person_id() and hr_reports_to(p.id, current_person_id())
$$;

-- The row test of the person-keyed HR tables (hr_read), once per read: null for HR staff and the superintendent
-- reading (every row), otherwise the person themselves and everyone who reports up to them.
create or replace function _hr8_scope() returns uuid[]
language sql stable security definer set search_path = public as $$
  select case when current_person_id() is null then '{}'::uuid[]
              when _hr8_staff() then null
              else array[current_person_id()] || _hr8_reports() end
$$;

-- Calendars, credential and leave types (staff_read): any staff member.
create or replace function _hr8_level() returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null
     and (coalesce(current_level() between 1 and 5, false) or coalesce(reads_all(), false))
$$;

-- positions (staff_read): HR, Business and Finance, or the position's own department.
create or replace function _hr8_position(p_dept text) returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null
     and ((coalesce(current_level() between 1 and 5, false)
           and (coalesce(app_staff('hr', 'business_office'), false) or coalesce(dept_staff(p_dept), false)))
          or coalesce(reads_all(), false))
$$;

-- The people the website's pickers offer, by name, with the employee ID where HR may see it.
create or replace function _hr8_people() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', _hr8_place(p.full_name),
                                               'employee_id', case when coalesce(hr_staff(), false) then employee_id_of(p.id) end)
                            order by p.full_name), '[]')
    from people p
   where p.active and coalesce(p.level, 0) between 1 and 5
$$;

-- Who may open a screen: the website's menu (0281), plus My HR for everyone signed in, and the employee menu's Jobs
-- and My hiring for people who are not HR staff.
create or replace function _hr_app_may(p_stack text, p_screen text) returns boolean
language plpgsql stable security definer set search_path = public as $$
begin
  if current_person_id() is null then return false; end if;
  if p_stack <> 'hr' then return coalesce(_app_menu_may(p_stack, p_screen), false); end if;
  if p_screen = 'My HR' then return true; end if;
  if p_screen in ('Jobs', 'My hiring') then return not coalesce(hr_staff(), false); end if;
  return coalesce(_app_menu_may(p_stack, p_screen), false);
end $$;

-- ------------------------------------------------------------------------------------------------ Overview
create or replace function hr_app_overview() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); vis uuid[] := _hr8_scope(); whole boolean := _hr8_staff();
  pw boolean := _hr8_staff() or (coalesce(current_level() between 1 and 5, false) and coalesce(app_staff('hr', 'business_office'), false));
begin
  if me is null then return _hr8_refuse('Sign in to see the Human Resources overview.'); end if;
  if not coalesce(_app_menu_may('hr', 'Overview'), false) then
    return _hr8_refuse('The Human Resources overview is for Human Resources staff and the cabinet. Your own pay, leave and time are under My HR.');
  end if;
  return (
    with r as (select * from hr_roster x where x.status <> 'Terminated' and (vis is null or x.person = any (vis))),
         c as (select * from credential_status x where (vis is null or x.person = any (vis))),
         p as (select * from position_status x where (pw or _hr8_position(x.department_id)))
    select jsonb_build_object(
      'allowed', true,
      'scope', case when _hr8_staff() then 'district' else 'mine' end,
      'employees', (select count(*) from r),
      'no_contract', (select count(*) from r where contract_type is null),
      'positions', (select count(*) from p),
      'vacant', (select count(*) from p where status = 'Vacant'),
      'missing_credential', (select count(*) from p where missing_credential),
      'not_allowed', (select count(*) from p where missing_credential and cert_status = 'Not allowed'),
      'expiring', (select count(*) from c where status in ('Expiring', 'Critical')),
      'critical', (select count(*) from c where status = 'Critical'),
      'expired', (select count(*) from c where status = 'Expired'),
      'pay_rates_waiting', (select count(*) from pay_rates x where x.status = 'Pending' and (whole or x.person = me)),
      'onboarding_open', (select count(*) from onboarding_items x where x.done_at is null and (vis is null or x.person = any (vis))),
      'leave_waiting', (select count(*) from absences x where x.status = 'Requested' and (vis is null or x.person = any (vis))),
      'attention', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'name', _hr8_place(a.full_name), 'credential', a.credential,
                                                                 'expires', a.expires, 'days_left', a.days_left, 'status', a.status)
                                              order by a.days_left nulls last), '[]')
                      from (select * from c where status in ('Expired', 'Critical', 'Expiring') order by days_left nulls last limit 10) a),
      'calendars', case when _hr8_level() then
                     (select coalesce(jsonb_agg(jsonb_build_object('code', k.code, 'name', k.name, 'school_year', k.school_year,
                                                                   'contract_days', k.contract_days, 'checks', k.checks,
                                                                   'next_pay', k.next_pay) order by k.code), '[]')
                        from calendar_summary k)
                   else '[]'::jsonb end));
end $$;

-- ------------------------------------------------------------------------------------------------ People
create or replace function hr_app_people() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); vis uuid[] := _hr8_scope(); whole boolean := _hr8_staff();
begin
  if me is null or not coalesce(_app_menu_may('hr', 'People'), false) then
    return _hr8_refuse('People is for Human Resources staff and the cabinet. Your own record is under My HR.');
  end if;
  return jsonb_build_object(
    'allowed', true,
    'can_edit', _hr8_worker(),
    'contract_types', '["Probationary", "Term", "Continuing", "Non-Chapter 21", "At-will"]'::jsonb,
    'people', (select coalesce(jsonb_agg(jsonb_build_object(
        'person', r.person, 'name', _hr8_place(r.full_name), 'employee_id', r.employee_id, 'title', r.title,
        'position_code', r.position_code, 'position_title', r.position_title, 'campus', _hr8_place(l.name),
        'supervisor', _hr8_place(s.full_name), 'hire_date', r.hire_date, 'employment_type', r.employment_type,
        'pay_type', r.pay_type, 'flsa', r.flsa, 'status', r.status, 'last_day', r.last_day,
        'contract_type', r.contract_type, 'contract_starts', r.contract_starts, 'contract_ends', r.contract_ends,
        'cleared_on', r.cleared_on, 'registry_checked_on', case when _hr8_staff() then r.registry_checked_on end,
        'credentials_due', r.credentials_due, 'onboarding_open', r.onboarding_open,
        'credentials', (select coalesce(jsonb_agg(jsonb_build_object('credential', c.credential, 'expires', c.expires,
                                                                     'status', c.status, 'verified', c.verified)
                                                  order by c.expires nulls last), '[]')
                          from credential_status c where c.person = r.person),
        'clearances', (select coalesce(jsonb_agg(jsonb_build_object('kind', b.kind, 'checked_on', b.checked_on, 'result', b.result)
                                                 order by b.checked_on desc), '[]')
                         from background_checks b where b.person = r.person),
        'registry', case when _hr8_staff() then
                      (select coalesce(jsonb_agg(jsonb_build_object('checked_on', g.checked_on, 'result', g.result)
                                                 order by g.checked_on desc), '[]')
                         from registry_checks g where g.person = r.person)
                    else '[]'::jsonb end,
        'contracts', (select coalesce(jsonb_agg(jsonb_build_object('contract_type', k.contract_type, 'starts', k.starts, 'ends', k.ends,
                                                                   'board_date', k.board_date, 'board_action', k.board_action)
                                                order by k.starts desc), '[]')
                        from employment_contracts k
                       where k.person = r.person and (coalesce(hr_can_see(k.person), false) or coalesce(reads_all(), false))),
        'pay', case when (whole or r.person = me) then
                 (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'effective', x.effective, 'contract_amount', x.contract_amount,
                                                               'check_amount', x.check_amount, 'checks', x.checks, 'status', x.status)
                                            order by x.effective desc), '[]')
                    from pay_rates x where x.person = r.person)
               else '[]'::jsonb end)
        order by r.full_name), '[]')
      from hr_roster r
      left join records l on l.id = r.campus
      left join people s on s.id = r.supervisor
     where (vis is null or r.person = any (vis))));
end $$;

-- ------------------------------------------------------------------------------------------------ Positions
create or replace function hr_app_positions() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
  pw boolean := _hr8_staff() or (coalesce(current_level() between 1 and 5, false) and coalesce(app_staff('hr', 'business_office'), false));
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Positions'), false) then
    return _hr8_refuse('Positions is for Human Resources staff and the cabinet.');
  end if;
  return (
    with p as (select * from position_status x where (pw or _hr8_position(x.department_id)))
    select jsonb_build_object(
      'allowed', true,
      'can_edit', _hr8_worker(),
      'count', (select count(*) from p),
      'filled', (select count(*) from p where status = 'Filled'),
      'vacant', (select count(*) from p where status = 'Vacant'),
      'missing_credential', (select count(*) from p where missing_credential),
      'positions', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', p.id, 'code', p.code, 'title', p.title, 'status', p.status, 'campus', nullif(_hr8_place(l.name), ''),
          'department', p.department_id, 'calendar_code', p.calendar_code, 'account', a.name, 'pay_grade', p.pay_grade,
          'credential', p.credential, 'subject_area', p.subject_area, 'grade_band', p.grade_band,
          'holder', p.holder, 'holder_name', _hr8_place(p.holder_name), 'holder_since', p.holder_since,
          'missing_credential', coalesce(p.missing_credential, false), 'cert_status', p.cert_status, 'cert_reason', p.cert_reason,
          'cert_exception', p.cert_exception, 'cert_exception_until', p.cert_exception_until)
          order by p.code), '[]')
        from p left join records l on l.id = p.campus left join records a on a.id = p.account),
      'subjects', '["Elementary, all subjects", "Reading and language arts", "Mathematics", "Science", "Social studies", "Other"]'::jsonb,
      'grade_bands', '["K-5", "6-8", "9-12"]'::jsonb,
      'exceptions', '["School district teaching permit (TEC 21.055)", "Commissioner waiver (TEC 7.056)"]'::jsonb,
      'campuses', (select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', _hr8_place(name)) order by name), '[]')
                     from records where kind = 'location'),
      'accounts', (select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', _hr8_place(name)) order by key), '[]')
                     from records where kind = 'account_code'),
      'calendars', case when _hr8_level() then
                     (select coalesce(jsonb_agg(distinct code), '[]') from work_calendars) else '[]'::jsonb end,
      'credential_types', case when _hr8_level() then
                            (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', name) order by id), '[]')
                               from credential_types where active) else '[]'::jsonb end,
      'people', case when _hr8_worker() then _hr8_people() else '[]'::jsonb end));
end $$;

-- ------------------------------------------------------------------------------------------------ Hiring
create or replace function hr_app_hiring() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Hiring'), false) then
    return _hr8_refuse('Hiring is for Human Resources staff and the cabinet. Applicants sent to you are under My hiring.');
  end if;
  return (
    with j as (select * from job_postings x
                where coalesce(hr_staff(), false) or x.status in ('Open', 'Closed', 'Filled') or x.hiring_manager = me
                   or x.requested_by = me or coalesce(reads_all(), false)),
         a as (select * from applications x where hiring_access(x.id) is not null or coalesce(reads_all(), false))
    select jsonb_build_object(
      'allowed', true,
      'can_approve', _hr8_worker(),
      'open_postings', (select count(*) from j where status = 'Open'),
      'pending_postings', (select count(*) from j where status = 'Pending approval'),
      'new_applications', (select count(*) from a where status = 'Submitted'),
      'manager_review', (select count(*) from a where status = 'Manager review'),
      'interviews_this_week', (select count(*) from interviews i
                                where i.status = 'Scheduled' and i.starts_at < now() + interval '7 days'
                                  and (hiring_access(i.application) is not null or coalesce(reads_all(), false))),
      'offers', (select count(*) from a where status = 'Offer'),
      'hired', (select count(*) from a where status = 'Hired'),
      'affidavits_to_review', case when _hr8_staff() then
                                (select count(*) from application_affidavits f where f.any_yes and f.reviewed_at is null) end,
      'postings', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', j.id, 'job_no', j.job_no, 'title', j.title, 'campus', nullif(_hr8_place(l.name), ''), 'category', j.category,
          'status', j.status, 'visibility', j.visibility, 'listing', j.listing, 'closes_on', j.closes_on,
          'hiring_manager', nullif(_hr8_place(m.full_name), ''),
          'applicants', (select count(*) from a where a.posting = j.id and a.status <> 'Withdrawn'))
          order by j.created_at desc), '[]')
        from j left join records l on l.id = j.campus left join people m on m.id = j.hiring_manager),
      'applicants', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', a.id, 'app_no', a.app_no, 'name', _hr8_place(a.snapshot ->> 'full_name'), 'job', j.title, 'job_no', j.job_no,
          'status', a.status, 'rating', a.rating, 'meets_minimum', a.meets_minimum, 'internal', a.internal,
          'knockout', a.knockout, 'submitted_at', a.submitted_at)
          order by array_position(array['Submitted', 'HR screening', 'Manager review', 'Interview', 'References', 'Recommended',
                                        'Offer', 'Hired', 'Not selected', 'Withdrawn'], a.status), a.submitted_at desc), '[]')
        from a left join job_postings j on j.id = a.posting),
      'job_descriptions', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', d.id, 'code', d.code, 'title', d.title, 'version', d.version, 'category', d.category, 'flsa', d.flsa,
          'pay_grade', d.pay_grade, 'status', d.status, 'credential', t.name,
          'positions', (select count(*) from positions p where p.job_description = d.id))
          order by d.code), '[]')
        from job_descriptions d left join credential_types t on t.id = d.credential_type and t.org_id = d.org_id)));
end $$;

-- ------------------------------------------------------------------------------------------------ Credentials
create or replace function hr_app_credentials() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); vis uuid[] := _hr8_scope();
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Credentials'), false) then
    return _hr8_refuse('Credentials is for Human Resources staff and the cabinet. Your own are under My HR.');
  end if;
  return jsonb_build_object(
    'allowed', true,
    'can_edit', _hr8_worker(),
    'credentials', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', c.id, 'person', c.person, 'name', _hr8_place(c.full_name), 'employee_id', c.employee_id,
        'credential', c.credential, 'kind', c.kind, 'number', c.number, 'issued', c.issued, 'expires', c.expires,
        'days_left', c.days_left, 'status', c.status, 'verified', c.verified)
        order by c.expires nulls last, c.full_name), '[]')
      from credential_status c where (vis is null or c.person = any (vis))),
    'types', case when _hr8_level() then
               (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'kind', t.kind, 'renew_years', t.renew_years,
                                                             'cpe_hours', t.cpe_hours, 'basis', t.basis, 'sbec', coalesce(t.sbec, false),
                                                             'active', t.active) order by t.id), '[]')
                  from credential_types t)
             else '[]'::jsonb end,
    'kinds', '["Certificate", "License", "Training", "Endorsement"]'::jsonb,
    'people', case when _hr8_worker() then _hr8_people() else '[]'::jsonb end);
end $$;

-- ------------------------------------------------------------------------------------------------ Clearances
create or replace function hr_app_clearances() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); vis uuid[] := _hr8_scope();
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Clearances'), false) then
    return _hr8_refuse('Clearances is for Human Resources staff and the cabinet.');
  end if;
  return jsonb_build_object(
    'allowed', true,
    'can_edit', _hr8_worker(),
    'checks', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', b.id, 'person', b.person, 'name', _hr8_place(p.full_name), 'kind', b.kind, 'checked_on', b.checked_on,
        'result', b.result, 'entered_by', _hr8_place(e.full_name))
        order by b.checked_on desc), '[]')
      from background_checks b join people p on p.id = b.person left join people e on e.id = b.entered_by
     where (vis is null or b.person = any (vis))),
    'registry', case when _hr8_staff() then
      (select coalesce(jsonb_agg(jsonb_build_object(
          'id', g.id, 'person', g.person, 'name', _hr8_place(p.full_name), 'checked_on', g.checked_on, 'result', g.result,
          'entered_by', _hr8_place(e.full_name))
          order by g.checked_on desc), '[]')
         from registry_checks g join people p on p.id = g.person left join people e on e.id = g.entered_by)
      else '[]'::jsonb end,
    'people', case when _hr8_worker() then _hr8_people() else '[]'::jsonb end);
end $$;

-- ------------------------------------------------------------------------------------------------ Calendars
create or replace function hr_app_calendars() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Calendars'), false) then
    return _hr8_refuse('Work calendars are for Human Resources staff and the cabinet. Your own paydays are under My HR.');
  end if;
  if not _hr8_level() then return jsonb_build_object('allowed', true, 'calendars', '[]'::jsonb); end if;
  return jsonb_build_object(
    'allowed', true,
    'calendars', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', k.id, 'code', k.code, 'name', k.name, 'school_year', k.school_year, 'first_day', k.first_day,
        'last_day', k.last_day, 'pay_frequency', k.pay_frequency, 'contract_days', k.contract_days, 'checks', k.checks,
        'first_pay', k.first_pay, 'last_pay', k.last_pay, 'next_pay', k.next_pay,
        'pay_dates', (select coalesce(jsonb_agg(d.pay_date order by d.pay_date), '[]') from pay_dates d where d.calendar = k.id),
        'months', (select coalesce(jsonb_agg(jsonb_build_object('month', m.month, 'workdays', m.n) order by m.month), '[]')
                     from (select to_char(w.day, 'YYYY-MM') as month, count(*) n from calendar_workdays w
                            where w.calendar = k.id group by 1) m))
        order by k.code, k.school_year), '[]')
      from calendar_summary k));
end $$;

-- ------------------------------------------------------------------------------------------------ Pay rates
-- Shown only. Entering and approving a pay rate change what someone is paid, so they stay on the website.
create or replace function hr_app_pay_rates() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); whole boolean := _hr8_staff();
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Pay rates'), false) then
    return _hr8_refuse('Pay rates are for Human Resources staff and the cabinet. How your own pay is figured is under My HR.');
  end if;
  return (
    with x as (select * from pay_rates r where (whole or r.person = me))
    select jsonb_build_object(
      'allowed', true,
      'waiting', (select count(*) from x where status = 'Pending'),
      'approved', (select count(*) from x where status = 'Approved'),
      'rates', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', x.id, 'person', x.person, 'name', _hr8_place(p.full_name), 'basis', x.basis, 'calendar', k.code,
          'effective', x.effective, 'pay_type', x.pay_type, 'annual_rate', x.annual_rate, 'hourly_rate', x.hourly_rate,
          'days_paid', x.days_paid, 'contract_days', x.contract_days, 'contract_amount', x.contract_amount,
          'check_amount', x.check_amount, 'checks', x.checks, 'first_check', x.first_check, 'status', x.status)
          order by x.entered_at desc), '[]')
        from x join people p on p.id = x.person left join work_calendars k on k.id = x.calendar)));
end $$;

-- ------------------------------------------------------------------------------------------------ Leave
create or replace function hr_app_leave() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); vis uuid[] := _hr8_scope();
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Leave'), false) then
    return _hr8_refuse('Leave is for Human Resources staff and the cabinet. Your own leave is under My HR.');
  end if;
  return (
    with a as (select * from absence_status x where (vis is null or x.person = any (vis))),
         ok as (select * from a where status = 'Approved')
    select jsonb_build_object(
      'allowed', true,
      'can_edit', _hr8_worker(),
      'today', current_date,
      'waiting', (select count(*) from a where status = 'Requested'),
      'out_today', (select count(*) from ok where starts <= current_date and ends >= current_date),
      'days_used', (select coalesce(sum(workdays), 0) from ok),
      'approved_count', (select count(*) from ok),
      'docked', (select coalesce(sum(dock_amount), 0) from ok where dock_amount > 0),
      'docked_count', (select count(*) from ok where dock_amount > 0),
      'on_fmla', (select count(*) from ok where leave_type = 'FML' and ends >= current_date),
      'absences', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', a.id, 'person', a.person, 'name', _hr8_place(a.full_name), 'employee_id', a.employee_id,
          'leave_type', a.leave_type, 'leave_name', a.leave_name, 'counts', a.counts, 'starts', a.starts, 'ends', a.ends,
          'partial_days', a.partial_days, 'workdays', a.workdays, 'calendar_days', a.calendar_days, 'charged', a.charged,
          'unpaid_days', a.unpaid_days, 'dock_amount', a.dock_amount, 'status', a.status, 'note', a.note,
          'decision_note', a.decision_note, 'fml_eligible', a.fml_eligible, 'fml_basis', a.fml_basis -> 'lines',
          'fml_notice_due', a.fml_notice_due, 'fml_notice_sent', a.fml_notice_sent,
          'fml_designation_sent', a.fml_designation_sent)
          order by a.starts desc), '[]')
        from (select * from a order by starts desc limit 200) a),
      'balances', (select coalesce(jsonb_agg(jsonb_build_object(
          'person', b.person, 'name', _hr8_place(b.full_name), 'leave_type', b.leave_type, 'leave_name', b.leave_name,
          'added', coalesce(b.added, 0), 'used', coalesce(b.used, 0), 'balance', coalesce(b.balance, 0))
          order by b.full_name, b.leave_type), '[]')
        from leave_balances b where (vis is null or b.person = any (vis))),
      'types', case when _hr8_level() then
                 (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'source', t.source, 'counts', t.counts,
                                                               'paid', t.paid, 'balance', t.balance, 'protects_job', t.protects_job,
                                                               'annual_grant', t.annual_grant, 'limit_amount', t.limit_amount,
                                                               'limit_period', t.limit_period, 'basis', t.basis, 'note', t.note,
                                                               'active', t.active) order by t.sort, t.id), '[]')
                    from leave_types t)
               else '[]'::jsonb end,
      'school_years', case when _hr8_level() then
                        (select coalesce(jsonb_agg(y order by y desc), '[]') from (select distinct school_year y from work_calendars) s)
                      else '[]'::jsonb end,
      'people', case when _hr8_worker() then _hr8_people() else '[]'::jsonb end));
end $$;

-- ------------------------------------------------------------------------------------------------ Time
create or replace function hr_app_time() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); vis uuid[] := _hr8_scope();
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Time'), false) then
    return _hr8_refuse('Time is for Human Resources staff and the cabinet. Your own time is under My HR.');
  end if;
  return (
    with t as (select x.*, x.week_end < current_date as ended from timesheet_status x where (vis is null or x.person = any (vis))),
         pu as (select * from punch_log x where (vis is null or x.person = any (vis))),
         last as (select distinct on (person) person, kind, punched_at from pu where voided_at is null
                   order by person, punched_at desc)
    select jsonb_build_object(
      'allowed', true,
      'can_edit', _hr8_worker(),
      'on_clock', (select count(*) from last where kind = 'In' and punched_at > now() - interval '16 hours'),
      'waiting', (select count(*) from t where status <> 'Approved' and ended and hours > 0 and problems = 0),
      'needs_fix', (select count(*) from t where problems > 0 and status <> 'Approved'),
      'overtime_waiting', (select coalesce(sum(overtime_hours), 0) from t where status <> 'Approved' and ended and hours > 0),
      'kiosks', case when _hr8_staff() then (select count(*) from time_clocks where active) else 0 end,
      'timesheets', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', t.id, 'person', t.person, 'name', _hr8_place(t.full_name), 'employee_id', t.employee_id,
          'week_start', t.week_start, 'week_end', t.week_end, 'ended', t.ended, 'status', t.status, 'hours', t.hours,
          'regular_hours', t.regular_hours, 'overtime_hours', t.overtime_hours, 'comp_hours', t.comp_hours,
          'leave_days', t.leave_days, 'problems', t.problems, 'exceptions', t.exceptions, 'decision_note', t.decision_note)
          order by t.week_start desc, t.full_name), '[]')
        from (select * from t order by week_start desc limit 200) t),
      'punches', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', x.id, 'person', x.person, 'name', _hr8_place(x.full_name), 'punched_at', x.punched_at, 'kind', x.kind,
          'source', x.source, 'clock', x.clock, 'note', x.note, 'voided_at', x.voided_at, 'void_reason', x.void_reason)
          order by x.punched_at desc), '[]')
        from (select * from pu order by punched_at desc limit 150) x),
      'clocks', case when _hr8_staff() then
                  (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'campus', coalesce(nullif(_hr8_place(l.name), ''), c.campus),
                                                                'active', c.active, 'last_seen', c.last_seen)
                                             order by c.active desc, c.name), '[]')
                     from time_clocks c left join records l on l.kind = 'location' and l.key = c.campus)
                else '[]'::jsonb end,
      'campuses', (select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', _hr8_place(name)) order by name), '[]')
                     from records where kind = 'location'),
      'people', case when _hr8_worker() then _hr8_people() else '[]'::jsonb end));
end $$;

-- ------------------------------------------------------------------------------------------------ Kiosk
-- The kiosk's clocks. The punch itself goes through kiosk_punch with the kiosk's key and the employee's ID and PIN,
-- which the phone never keeps.
create or replace function hr_app_kiosk() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Kiosk'), false) then
    return _hr8_refuse('The kiosk is set up by Human Resources. Clock in or out from My HR.');
  end if;
  if not _hr8_staff() then return jsonb_build_object('allowed', true, 'clocks', '[]'::jsonb); end if;
  return jsonb_build_object(
    'allowed', true,
    'clocks', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', c.id, 'name', c.name, 'campus', coalesce(nullif(_hr8_place(l.name), ''), c.campus),
        'demo_hint', case when c.name like '%(demo)%'
                          then 'Demo: the key is DEMO-KIOSK. Try employee ID DEMO-0019 with PIN 2580, or DEMO-1115 with 1357.' end)
        order by c.name), '[]')
      from time_clocks c left join records l on l.kind = 'location' and l.key = c.campus
     where c.active));
end $$;

-- ------------------------------------------------------------------------------------------------ Relations
create or replace function hr_app_relations() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
  er boolean := coalesce(er_staff(), false) or coalesce(reads_all(), false);
  rep uuid[] := case when coalesce(er_staff(), false) or coalesce(reads_all(), false) then '{}'::uuid[] else _hr8_reports() end;
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Relations'), false) then
    return _hr8_refuse('Employee relations is for Human Resources staff and the cabinet. Your own records are under My HR.');
  end if;
  return (
    with c as (select * from er_case_status x where (er or x.assigned_to = me or (x.person = me and x.kind <> 'Investigation') or (x.kind = 'Discipline' and x.person = any (rep))))
    select jsonb_build_object(
      'allowed', true,
      'can_act', coalesce(er_staff(), false),
      'to_acknowledge', (select count(*) from c where kind = 'Discipline' and acknowledged_at is null
                                                    and status in ('Issued', 'Pending board action', 'Recommended')),
      'board', (select count(*) from c where status = 'Pending board action'),
      'investigations_open', (select count(*) from c where kind = 'Investigation' and closed_on is null and status not in ('Closed', 'Rescinded')),
      'investigations_overdue', (select count(*) from c where kind = 'Investigation' and overdue),
      'reports_due', (select count(*) from c where report_track is not null and reported_at is null),
      'reports_overdue', (select count(*) from c where report_overdue),
      'grievances_open', (select count(*) from c where kind = 'Grievance' and closed_on is null and status not in ('Closed', 'Rescinded')),
      'accommodations_open', (select count(*) from c where kind = 'Accommodation' and status in ('Requested', 'In discussion')),
      'cases', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', c.id, 'case_no', c.case_no, 'kind', c.kind, 'person', c.person, 'name', _hr8_place(c.full_name),
          'employee_id', c.employee_id, 'title', c.title, 'status', c.status, 'opened_on', c.opened_on, 'due', c.due,
          'closed_on', c.closed_on, 'assigned_to', c.assigned_to, 'assigned_name', nullif(_hr8_place(c.assigned_name), ''),
          'category', c.category, 'step', c.step, 'step_name', c.step_name, 'days_suspended', c.days_suspended,
          'dock_amount', c.dock_amount, 'board_action', c.board_action, 'acknowledged_at', c.acknowledged_at,
          'allegation', c.allegation, 'involves_student', c.involves_student, 'finding', c.finding, 'level', c.level,
          'untimely', c.untimely, 'basis', c.basis, 'granted', c.granted, 'review_on', c.review_on, 'outcome', c.outcome,
          'overdue', coalesce(c.overdue, false), 'report_track', c.report_track, 'report_to', c.report_to,
          'report_due_at', c.report_due_at, 'reported_at', c.reported_at, 'report_overdue', coalesce(c.report_overdue, false),
          'notes', (select coalesce(jsonb_agg(jsonb_build_object('kind', n.kind, 'body', n.body, 'at', n.entered_at,
                                                                 'by', nullif(_hr8_place(w.full_name), ''),
                                                                 'visible_to_employee', n.visible_to_employee)
                                              order by n.entered_at), '[]')
                      from er_notes n left join people w on w.id = n.entered_by
                     where n.case_id = c.id
                       and (er or c.assigned_to = me
                            or (n.visible_to_employee and c.person = me and c.kind <> 'Investigation'))))
          order by c.opened_on desc, c.case_no desc), '[]')
        from c),
      'people', case when coalesce(er_staff(), false) then _hr8_people() else '[]'::jsonb end));
end $$;

-- ------------------------------------------------------------------------------------------------ Onboarding
create or replace function hr_app_onboarding() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); vis uuid[] := _hr8_scope();
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Onboarding'), false) then
    return _hr8_refuse('Onboarding is for Human Resources staff and the cabinet. Your own checklist is under My HR.');
  end if;
  return jsonb_build_object(
    'allowed', true,
    'can_edit', _hr8_worker(),
    'people', (select coalesce(jsonb_agg(jsonb_build_object(
        'person', g.person, 'name', _hr8_place(p.full_name), 'done', g.done, 'total', g.total, 'items', g.items)
        order by g.done::numeric / greatest(g.total, 1), p.full_name), '[]')
      from (select o.person, count(*) filter (where o.done_at is not null) done, count(*) total,
                   jsonb_agg(jsonb_build_object('id', o.id, 'label', o.label, 'owner', o.owner, 'item_key', o.item_key,
                                                'due', o.due, 'done_at', o.done_at, 'note', o.note,
                                                'closes_itself', o.item_key in ('clearance', 'credential', 'registry'))
                             order by o.due nulls last, o.label) items
              from onboarding_items o where (vis is null or o.person = any (vis)) group by o.person) g
      join people p on p.id = g.person));
end $$;

-- ------------------------------------------------------------------------------------------------ My hiring
-- The hiring manager's and interview panel's own: the jobs they hire for, the interviews they sit on, and the
-- applicants HR sent them (the website's My hiring).
create or replace function hr_app_my_hiring() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not _hr_app_may('hr', 'My hiring') then
    return _hr8_refuse('My hiring is for hiring managers and interview panels. Human Resources works every applicant under Hiring.');
  end if;
  return (
    with a as (select * from applications x
                where hiring_access(x.id) is not null
                  and (x.status not in ('Submitted', 'HR screening') or x.assigned_to = me)),
         i as (select * from interviews x
                where me = any (x.panel) and x.status = 'Scheduled' and hiring_access(x.application) is not null),
         j as (select * from job_postings x where x.hiring_manager = me)
    select jsonb_build_object(
      'allowed', true,
      'jobs_open', (select count(*) from j where status = 'Open'),
      'to_review', (select count(*) from a where status = 'Manager review'),
      'recommended', (select count(*) from a where status = 'Recommended'),
      'interviews', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', i.id, 'starts_at', i.starts_at, 'minutes', i.minutes, 'mode', i.mode, 'location', i.location,
          'candidate', _hr8_place(ap.snapshot ->> 'full_name'), 'job', jp.title)
          order by i.starts_at), '[]')
        from i left join applications ap on ap.id = i.application left join job_postings jp on jp.id = ap.posting),
      'applicants', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', a.id, 'app_no', a.app_no, 'name', _hr8_place(a.snapshot ->> 'full_name'), 'job', jp.title, 'job_no', jp.job_no,
          'status', a.status, 'rating', a.rating, 'meets_minimum', a.meets_minimum, 'internal', a.internal,
          'knockout', a.knockout, 'submitted_at', a.submitted_at)
          order by array_position(array['Submitted', 'HR screening', 'Manager review', 'Interview', 'References', 'Recommended',
                                        'Offer', 'Hired', 'Not selected', 'Withdrawn'], a.status), a.submitted_at desc), '[]')
        from a left join job_postings jp on jp.id = a.posting),
      'jobs', (select coalesce(jsonb_agg(jsonb_build_object(
          'id', j.id, 'job_no', j.job_no, 'title', j.title, 'status', j.status, 'closes_on', j.closes_on,
          'applicants', (select count(*) from applications x where x.posting = j.id))
          order by j.created_at desc), '[]')
        from j)));
end $$;

revoke all on function _hr8_place(text), _hr8_refuse(text), _hr8_staff(), _hr8_worker(), _hr8_reports(), _hr8_scope(),
                       _hr8_level(), _hr8_position(text), _hr8_people(),
                       _hr_app_may(text, text) from public, anon, authenticated;
-- The readers run as k12_app, which owns only the SECURITY DEFINER ones (_hand_functions_to_app).
grant execute on function _hr8_place(text), _hr8_refuse(text) to k12_app;
grant execute on function hr_app_overview(), hr_app_people(), hr_app_positions(), hr_app_hiring(), hr_app_credentials(),
                          hr_app_clearances(), hr_app_calendars(), hr_app_pay_rates(), hr_app_leave(), hr_app_time(),
                          hr_app_kiosk(), hr_app_relations(), hr_app_onboarding(), hr_app_my_hiring()
  to authenticated;
revoke execute on function hr_app_overview(), hr_app_people(), hr_app_positions(), hr_app_hiring(), hr_app_credentials(),
                           hr_app_clearances(), hr_app_calendars(), hr_app_pay_rates(), hr_app_leave(), hr_app_time(),
                           hr_app_kiosk(), hr_app_relations(), hr_app_onboarding(), hr_app_my_hiring()
  from public, anon;

-- ------------------------------------------------------------------------------------------------ the phone's screens
-- In the website's menu order. Signatures, Settings and Import (0278) stay at 900 and after.
select _register_app_screen('hr', 'Overview', 'Human Resources', 'Overview', 'gauge.with.dots.needle.33percent', '_app_menu_may(text,text)', 10);
select _register_app_screen('hr', 'People', 'Human Resources', 'People', 'person.2', '_app_menu_may(text,text)', 20);
select _register_app_screen('hr', 'Positions', 'Human Resources', 'Positions', 'briefcase', '_app_menu_may(text,text)', 30);
select _register_app_screen('hr', 'Hiring', 'Human Resources', 'Hiring', 'person.badge.plus', '_app_menu_may(text,text)', 40);
select _register_app_screen('hr', 'Credentials', 'Human Resources', 'Credentials', 'checkmark.seal', '_app_menu_may(text,text)', 50);
select _register_app_screen('hr', 'Clearances', 'Human Resources', 'Clearances', 'checkmark.shield', '_app_menu_may(text,text)', 60);
select _register_app_screen('hr', 'Calendars', 'Human Resources', 'Work calendars', 'calendar', '_app_menu_may(text,text)', 70);
select _register_app_screen('hr', 'Pay rates', 'Human Resources', 'Pay rates', 'dollarsign.circle', '_app_menu_may(text,text)', 80);
select _register_app_screen('hr', 'Leave', 'Human Resources', 'Leave and absences', 'calendar.badge.clock', '_app_menu_may(text,text)', 90);
select _register_app_screen('hr', 'Substitutes', 'Human Resources', 'Substitutes', 'person.2.circle', '_app_menu_may(text,text)', 100);
select _register_app_screen('hr', 'Time', 'Human Resources', 'Time', 'clock', '_app_menu_may(text,text)', 110);
select _register_app_screen('hr', 'Kiosk', 'Human Resources', 'Kiosk', 'clock.badge.checkmark', '_app_menu_may(text,text)', 120);
select _register_app_screen('hr', 'Relations', 'Human Resources', 'Employee relations', 'bubble.left.and.bubble.right', '_app_menu_may(text,text)', 130);
select _register_app_screen('hr', 'Onboarding', 'Human Resources', 'Onboarding', 'list.bullet.clipboard', '_app_menu_may(text,text)', 140);
select _register_app_screen('hr', 'My HR', 'Human Resources', 'My HR', 'person.text.rectangle', '_hr_app_may(text,text)', 150);
select _register_app_screen('hr', 'Jobs', 'Human Resources', 'Jobs in our district', 'magnifyingglass', '_hr_app_may(text,text)', 160);
select _register_app_screen('hr', 'My hiring', 'Human Resources', 'My hiring', 'person.crop.rectangle.stack', '_hr_app_may(text,text)', 170);

select _hand_functions_to_app();
