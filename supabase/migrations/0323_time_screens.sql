-- 0323: Time and pay, part 4: what the website's and the phone's screens read, and what waits in each person's work
-- list (the gap plan of 2026-12-22; the rules are in 0320 to 0322).
--
--   * My team (Employee Stack): a supervisor's weeks to approve, a second job's hours to confirm, extra duty to decide or
--     confirm, and grant time records to confirm. The menu shows it only to someone with people or jobs under them.
--   * Jobs and shifts (Human Resource Stack): extra duty and second jobs, account splits, shifts, places, badges, comp
--     time and grant time records.
--   * A substitute's days to confirm, on Subs (a campus office) and Substitutes (HR).
--   * My day and My HR: which job to clock in to, comp time, extra duty asked for, and grant time records to sign.
--   * The work list: each week, request, record and day waits as its own to-do. On the phone an approval or a signature
--     takes Face ID, checked by the district the same way as every other approval (0273, 0299). On the website it is
--     done on the screen the to-do opens.
-- Every function here only reads. Writes go through 0320 to 0322, which check again who may.

-- ------------------------------------------------------------------ who leads someone
create or replace function _time_leads() returns boolean
language sql stable security definer set search_path = public as $$
  with me as materialized (select current_person_id() as id)
  select me.id is not null and (
    exists (select 1 from position_assignments b join positions p on p.reports_to = b.position
              join position_assignments a on a.position = p.id and a.starts <= current_date + 60 and (a.ends is null or a.ends >= current_date)
             where b.person = me.id and b.starts <= current_date and (b.ends is null or b.ends >= current_date) and a.person <> b.person)
    or exists (select 1 from time_jobs j where j.supervisor = me.id and j.status in ('Requested', 'Approved'))) from me
$$;

-- Starts from the positions this person holds, so it never asks who supervises every employee in the district
create or replace function _time_team() returns uuid[]
language sql stable security definer set search_path = public as $$
  with me as materialized (select current_person_id() as id),
  under as materialized (
    select distinct a.person from me join position_assignments b on b.person = me.id and b.starts <= current_date and (b.ends is null or b.ends >= current_date)
      join positions p on p.reports_to = b.position
      join position_assignments a on a.position = p.id and a.starts <= current_date + 60 and (a.ends is null or a.ends >= current_date) and a.person <> me.id)
  select coalesce(array_agg(u.person), '{}') from under u cross join me where hr_supervisor(u.person) = me.id
$$;

do $$
declare def text; f text; a text := $x$    union select 'manager' from r where rnk >= 3 or chief$x$;
begin
  -- 0295 keeps the parts in two functions: one for a single question, one for a list that asks about every stack
  foreach f in array case when to_regprocedure('_stack_parts_now(text)') is null then array['stack_parts(text)'] else array['_stack_parts_now(text)', '_stack_parts_stack_now(text)'] end loop
    select replace(pg_get_functiondef(f::regprocedure), E'\r', '') into def;
    if position(a in def) = 0 then raise exception 'time: % changed; update this migration', f; end if;
    execute replace(def, a, $x$    union select 'supervisor' from me where p_stack = 'campus' and _time_leads()
$x$ || a);
  end loop;
  a := $x$if p_screen in ('Subs', 'Staff', 'Access') then$x$;
  select replace(pg_get_functiondef('_campus_app_may(text, text)'::regprocedure), E'\r', '') into def;
  if position(a in def) = 0 then raise exception 'time: _campus_app_may changed; update this migration'; end if;
  execute replace(def, a, $x$if p_screen in ('Subs', 'Staff', 'Access', 'My team') then$x$);
end $$;

insert into app_menu_screens (stack, screen, needs) values
  ('hr', 'Jobs and shifts', array[]::text[]),
  ('campus', 'My team', array['part:supervisor']::text[])
on conflict (stack, screen) do update set needs = excluded.needs;
select _register_app_screen('hr', 'Jobs and shifts', 'Human Resources', 'Jobs and shifts', 'calendar.day.timeline.left', '_app_menu_may(text,text)', 115);
select _register_app_screen('campus', 'My team', 'Employee', 'My team', 'person.2.badge.gearshape', '_campus_app_may(text,text)', 35);

-- ------------------------------------------------------------------ the website's two views
create or replace view timesheet_status with (security_invoker = true) as
  select t.id, t.person, p.full_name, employee_id_of(p.id) as employee_id, t.week_start, t.week_start + 6 as week_end, t.status,
         t.regular_hours + t.overtime_hours as hours, t.regular_hours, t.overtime_hours, t.comp_hours, t.leave_days,
         jsonb_array_length(t.exceptions) as problems, t.exceptions, t.submitted_at, t.decided_at, t.decision_note, hr_supervisor(t.person) as supervisor,
         t.overtime_paid, t.flags
    from timesheets t join people p on p.id = t.person;
create or replace view punch_log with (security_invoker = true) as
  select x.id, x.person, p.full_name, employee_id_of(p.id) as employee_id, x.punched_at, x.kind, x.source, c.name as clock, x.note, x.voided_at, x.void_reason, x.entered_by,
         j.title as job, x.place, x.place_result, x.offline, x.clock_off_seconds
    from time_punches x join people p on p.id = x.person left join time_clocks c on c.id = x.clock left join time_jobs j on j.id = x.job;

-- ------------------------------------------------------------------ one shape for each thing, used by every reader
create or replace function _time_name(p_person uuid) returns text language sql stable security definer set search_path = public as $$
  select replace(replace(full_name, ' (synthetic)', ''), ' (demo)', '') from people where id = p_person
$$;

create or replace function _time_job_row(j time_jobs) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', j.id, 'person', j.person, 'name', _time_name(j.person), 'kind', j.kind, 'title', j.title, 'reason', j.reason, 'pay_as', j.pay_as,
    'rate', j.rate, 'flat_amount', j.flat_amount, 'planned_hours', j.planned_hours, 'estimate', j.estimate, 'campus', case when j.campus is not null then _place(j.campus) end,
    'supervisor', _time_name(j.supervisor), 'accounts', _split_text(j.splits), 'splits', j.splits, 'starts', j.starts, 'ends', j.ends, 'status', j.status,
    'requested_by', _time_name(j.requested_by), 'note', j.decision_note, 'decided_by', _time_name(j.decided_by), 'worked_hours', j.worked_hours, 'worked_on', j.worked_on,
    'clocks_in', _hr_time_employee(j.person) is null,
    'can_decide', j.status = 'Requested' and _job_may_decide(j) is null,
    'can_confirm', j.status = 'Approved' and j.starts <= _hr_local_today() and _hr_time_employee(j.person) is not null and j.person <> current_person_id()
       and (current_person_id() in (j.supervisor, hr_supervisor(j.person)) or check_authority(current_person_id(), 'people.extra_duty.approve', 'human_resources', j.estimate, array[j.person]) is null),
    'can_cancel', (j.status = 'Requested' and current_person_id() in (j.requested_by, j.person))
       or (j.status in ('Requested', 'Approved') and (hr_supervisor(j.person) = current_person_id() or check_authority(current_person_id(), 'people.time.jobs', 'human_resources', null, array[j.person]) is null)))
$$;

create or replace function _time_week_row(t timesheets) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', t.id, 'person', t.person, 'name', _time_name(t.person), 'week_start', t.week_start, 'week_end', t.week_start + 6, 'status', t.status,
    'ended', t.week_start + 7 <= _hr_local_today(), 'hours', t.regular_hours + t.overtime_hours, 'regular_hours', t.regular_hours, 'overtime_hours', t.overtime_hours,
    'comp_hours', t.comp_hours, 'leave_days', t.leave_days, 'signed', t.submitted_at is not null and t.status = 'Submitted', 'exceptions', t.exceptions, 'flags', t.flags, 'note', t.decision_note,
    'waiting_on', (select coalesce(jsonb_agg(jsonb_build_object('job', w.job, 'title', w.title, 'hours', w.hours, 'supervisor', _time_name(w.supervisor))), '[]') from _job_hours_waiting(t.id) w))
$$;

create or replace function _grant_time_row(g grant_time_records) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', g.id, 'person', g.person, 'name', _time_name(g.person), 'period_start', g.period_start, 'period_end', g.period_end, 'basis', g.basis, 'lines', g.lines,
    'status', g.status, 'statement', g.statement, 'signed_at', g.signed_at, 'signed_with', g.signed_with, 'confirmed_by', _time_name(g.confirmed_by), 'confirmed_at', g.confirmed_at, 'note', g.note,
    'differs', g.differs, 'settled_at', g.settled_at, 'settled_note', g.settled_note)
$$;

create or replace function _time_accounts() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', _hr8_place(name)) order by name), '[]') from (select key, name from records where kind = 'account_code' order by name limit 1000) x
$$;

-- ------------------------------------------------------------------ My time (My day and My HR, website and phone)
do $$
declare def text; a text; b text;
begin
  select replace(pg_get_functiondef('my_time()'::regprocedure), E'\r', '') into def;
  a := $x$  if why is not null then return jsonb_build_object('allowed', true, 'tracked', false, 'why', why); end if;$x$;
  if position(a in def) = 0 then raise exception 'time: my_time changed; update this migration'; end if;
  def := replace(def, a, $x$  if why is not null then return jsonb_build_object('allowed', true, 'tracked', false, 'why', why) || _my_time_more(me); end if;$x$);
  a := $x$    'week', _hr_time_calc(me, wk),$x$;
  if position(a in def) = 0 then raise exception 'time: my_time changed; update this migration'; end if;
  def := replace(def, a, a || $x$
    'jobs', _time_jobs_today(me, _hr_local_today()),
    'current', (select case when x.kind = 'In' and x.punched_at > now() - interval '16 hours' then jsonb_build_object('job', x.job, 'title', coalesce(j.title, 'Regular work'), 'since', x.punched_at) end
                  from time_punches x left join time_jobs j on j.id = x.job where x.person = me and x.voided_at is null order by x.punched_at desc, (x.kind = 'In') desc limit 1),
    'places', case when exists (select 1 from time_places where active) then coalesce(_setting('hr_time_places') #>> '{}', 'Off') else 'Off' end,
    'face_id', coalesce((_setting('hr_time_face_id') #>> '{}')::boolean, false),
    'overtime_as', case when _hr_overtime_is_comp() then 'Comp time' else 'Pay' end,$x$);
  a := $x$'comp_hours', comp_hours, 'exceptions', exceptions,$x$;
  if position(a in def) = 0 then raise exception 'time: my_time changed; update this migration'; end if;
  def := replace(def, a, a || $x$ 'flags', flags,$x$);
  a := $x$limit 8) x));$x$;
  if position(a in def) = 0 then raise exception 'time: my_time changed; update this migration'; end if;
  execute replace(def, a, $x$limit 8) x)) || _my_time_more(me);$x$);
end $$;

-- What everyone has, whether or not they clock in: comp time, extra duty and grant time records
create or replace function _my_time_more(p_me uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'comp', case when _hr_time_employee(p_me) is null and (_hr_overtime_is_comp() or exists (select 1 from comp_ledger where person = p_me)) then jsonb_build_object(
        'balance', _comp_balance(p_me), 'agreed_on', (select agreed_on from comp_agreements where person = p_me and ends is null order by agreed_on desc limit 1),
        'limit', (select limit_hours from comp_agreements where person = p_me and ends is null order by agreed_on desc limit 1),
        'entries', (select coalesce(jsonb_agg(jsonb_build_object('day', entry_date, 'kind', kind, 'hours', hours, 'note', note) order by entered_at desc), '[]')
                      from (select * from comp_ledger where person = p_me order by entered_at desc limit 12) c)) end,
    'extra_duty', (select coalesce(jsonb_agg(_time_job_row(j) order by j.starts desc), '[]') from (select * from time_jobs where person = p_me and ends >= current_date - 60 order by starts desc limit 20) j),
    'grant_records', (select coalesce(jsonb_agg(_grant_time_row(g) order by g.period_end desc), '[]')
                        from (select * from grant_time_records where person = p_me and status <> 'Replaced' order by period_end desc limit 8) g),
    'can_ask', exists (select 1 from hr_employees where person = p_me and status <> 'Terminated'))
$$;

-- ------------------------------------------------------------------ My team
create or replace function team_time_app() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); team uuid[]; today date := _hr_local_today(); wk date := _hr_week_start(_hr_local_today());
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if not _time_leads() then return jsonb_build_object('allowed', false, 'reason', 'My team is for someone who supervises people or a job. No one reports to you in Human Resources'' positions.'); end if;
  team := _time_team();
  return jsonb_build_object('allowed', true,
    'weeks', (select coalesce(jsonb_agg(_time_week_row(t) order by t.week_start, _time_name(t.person)), '[]')
                from (select * from timesheets where person = any (team) and status <> 'Approved' and minutes_worked > 0 and week_start + 7 <= today and week_start >= wk - 91 order by week_start limit 200) t),
    'job_hours', (select coalesce(jsonb_agg(jsonb_build_object('timesheet', t.id, 'job', w.job, 'name', _time_name(t.person), 'title', w.title, 'hours', w.hours, 'week_start', t.week_start) order by t.week_start), '[]')
                    from (select distinct s.* from time_jobs j join timesheets s on s.person = j.person and s.status <> 'Approved' and s.minutes_worked > 0 and s.week_start + 7 <= today and s.week_start >= wk - 91
                           where j.supervisor = me) t cross join lateral _job_hours_waiting(t.id) w where w.supervisor = me),
    'extra_duty', (select coalesce(jsonb_agg(_time_job_row(j) order by j.status = 'Requested' desc, j.starts desc), '[]')
                     from (select * from time_jobs where (person = any (team) or supervisor = me) and status not in ('Cancelled') and ends >= today - 45 order by starts desc limit 100) j),
    'grant_records', (select coalesce(jsonb_agg(_grant_time_row(g) order by g.period_end), '[]') from grant_time_records g where g.person = any (team) and g.status = 'To confirm'),
    'now', (select coalesce(jsonb_agg(jsonb_build_object('person', x.person, 'name', _time_name(x.person), 'since', x.punched_at, 'job', coalesce(j.title, 'Regular work'), 'place_result', x.place_result,
                                                         'week_hours', (select regular_hours + overtime_hours from timesheets where person = x.person and week_start = wk)) order by _time_name(x.person)), '[]')
              from (select distinct on (person) * from time_punches where person = any (team) and voided_at is null and punched_at > now() - interval '16 hours' order by person, punched_at desc, (kind = 'In') desc) x
              left join time_jobs j on j.id = x.job where x.kind = 'In'),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', _time_name(p.id), 'clocks_in', _hr_time_employee(p.id) is null) order by p.full_name), '[]')
                 from people p join hr_employees e on e.person = p.id and e.status <> 'Terminated' where p.id = any (team)),
    'accounts', _time_accounts());
end $$;

-- ------------------------------------------------------------------ Jobs and shifts (HR)
create or replace function hr_jobs_app() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not coalesce(_hr8_staff(), false) then return _hr8_refuse('Jobs and shifts is for Human Resources staff. Your own extra duty is on My day, and your team''s is on My team.'); end if;
  return jsonb_build_object('allowed', true, 'can_edit', _hr8_worker(),
    'may', jsonb_build_object('jobs', check_authority(me, 'people.time.jobs', 'human_resources') is null, 'comp', check_authority(me, 'people.comp.manage', 'human_resources') is null,
                              'grants', check_authority(me, 'people.grant_time.build', 'human_resources') is null),
    'jobs', (select coalesce(jsonb_agg(_time_job_row(j) order by j.status = 'Requested' desc, j.starts desc), '[]')
               from (select * from time_jobs where ends >= current_date - 120 order by (status = 'Requested') desc, starts desc limit 300) j),
    'splits', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'person', s.person, 'name', _time_name(s.person), 'starts', s.starts, 'accounts', _split_text(s.splits), 'splits', s.splits, 'note', s.note)
                                         order by _time_name(s.person), s.starts desc), '[]') from (select * from pay_splits order by starts desc limit 500) s),
    'shifts', (select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'who', coalesce(_time_name(w.person), format('Everyone in %s (%s)', p.title, p.code)), 'weekdays', w.weekdays,
                                                            'start', to_char(w.start_time, 'FMHH12:MI AM'), 'end', to_char(w.end_time, 'FMHH12:MI AM'), 'overnight', w.end_time <= w.start_time, 'starts', w.starts, 'ends', w.ends)
                                         order by w.person is null, _time_name(w.person), p.code), '[]')
                 from work_shifts w left join positions p on p.id = w.position where w.ends is null or w.ends >= current_date - 14),
    'places', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'name', _hr8_place(x.name), 'campus', case when x.campus is not null then _place(x.campus) end, 'lat', x.lat, 'lng', x.lng, 'radius', x.radius_m) order by x.name), '[]')
                 from time_places x where x.active),
    'badges', (select coalesce(jsonb_agg(jsonb_build_object('person', b.person, 'name', _time_name(b.person), 'made_at', b.made_at) order by _time_name(b.person)), '[]') from time_badges b),
    'comp', (select coalesce(jsonb_agg(jsonb_build_object('person', c.person, 'name', _time_name(c.person), 'balance', _comp_balance(c.person), 'agreed_on', g.agreed_on, 'limit', g.limit_hours, 'limit_reason', g.limit_reason)
                                       order by _time_name(c.person)), '[]')
               from (select person from comp_agreements where ends is null union select person from comp_ledger group by person having sum(hours) <> 0) c
               left join lateral (select * from comp_agreements a where a.person = c.person and a.ends is null order by agreed_on desc limit 1) g on true),
    'payouts', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'person', x.person, 'name', _time_name(x.person), 'reason', x.reason, 'hours', x.hours, 'rate', x.rate, 'amount', x.amount, 'used', x.basis ->> 'used',
                                                             'status', x.status, 'can_decide', x.status = 'Draft' and check_authority(me, 'people.comp.payout', 'human_resources', x.amount, array[x.person, x.entered_by]) is null)
                                          order by x.status = 'Draft' desc, x.entered_at desc), '[]') from (select * from comp_payouts order by entered_at desc limit 60) x),
    'grant_records', (select coalesce(jsonb_agg(_grant_time_row(g) order by g.status = 'Confirmed', g.period_end desc, _time_name(g.person)), '[]')
                        from (select * from grant_time_records where status <> 'Replaced' order by period_end desc limit 300) g),
    'settings', jsonb_build_object('overtime_as', case when _hr_overtime_is_comp() then 'Comp time' else 'Pay' end, 'places', coalesce(_setting('hr_time_places') #>> '{}', 'Off'),
      'face_id', coalesce((_setting('hr_time_face_id') #>> '{}')::boolean, false), 'badge_pin', coalesce((_setting('hr_time_badge_pin') #>> '{}')::boolean, false)),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', _time_name(p.id), 'employee_id', employee_id_of(p.id), 'clocks_in', _hr_time_employee(p.id) is null) order by p.full_name), '[]')
                 from people p join hr_employees e on e.person = p.id and e.status <> 'Terminated'),
    'positions', (select coalesce(jsonb_agg(jsonb_build_object('value', code, 'label', format('%s (%s)', title, code)) order by title, code), '[]') from positions),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('value', key, 'label', _hr8_place(name)) order by name), '[]') from records where kind = 'location'),
    'accounts', _time_accounts());
end $$;

-- ------------------------------------------------------------------ a substitute's days
create or replace function sub_days_app() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not (has_capability(me, 'hr.sub.manage') or has_capability(me, 'campus.sub.fill')) then
    return jsonb_build_object('allowed', false, 'reason', 'A substitute''s days are confirmed by the campus office or Human Resources.'); end if;
  return jsonb_build_object('allowed', true,
    'waiting', (select coalesce(jsonb_agg(jsonb_build_object('job', w.job, 'job_no', w.job_no, 'day', w.day, 'name', _time_name(w.sub), 'title', w.title, 'campus', _place(w.campus), 'portion', w.portion, 'rate', w.rate)
                                          order by w.day, _time_name(w.sub)), '[]') from _sub_days_waiting() w),
    'confirmed', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'job_no', j.job_no, 'day', d.day, 'name', _time_name(d.sub), 'title', j.title, 'campus', _place(j.campus), 'worked', d.worked, 'portion', d.portion,
                                                               'amount', d.amount, 'note', d.note, 'confirmed_by', _time_name(d.confirmed_by)) order by d.day desc, _time_name(d.sub)), '[]')
                    from (select * from sub_days where undone_at is null and day >= current_date - 30 order by day desc limit 200) d join sub_jobs j on j.id = d.job where _sub_may_confirm(j.campus)));
end $$;

-- ------------------------------------------------------------------ HR's Time screen says what to look at
do $$
declare def text; a text := $x$'exceptions', t.exceptions, 'decision_note', t.decision_note)$x$;
begin
  select replace(pg_get_functiondef('hr_app_time()'::regprocedure), E'\r', '') into def;
  if position(a in def) = 0 then raise exception 'time: hr_app_time changed; update this migration'; end if;
  def := replace(def, a, $x$'exceptions', t.exceptions, 'flags', t.flags, 'decision_note', t.decision_note)$x$);
  a := $x$'source', x.source, 'clock', x.clock,$x$;
  if position(a in def) = 0 then raise exception 'time: hr_app_time changed; update this migration'; end if;
  execute replace(def, a, a || $x$ 'job', x.job, 'place_result', x.place_result, 'place', x.place, 'offline', x.offline,$x$);
end $$;

-- ------------------------------------------------------------------ the work list
create or replace function _key_id(p_key text, p_part int default 2) returns uuid language plpgsql immutable set search_path = public as $$
begin return split_part(p_key, ':', p_part)::uuid; exception when others then return null; end $$;

create or replace function _hr_approval_due(p_week date) returns date language sql stable security definer set search_path = public as $$
  select p_week + 7 + hr_setting_int('hr_time_approval_days', 2)
$$;

create or replace function timesheet_approve_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'approve:' || t.id, format('Approve %s''s timesheet for the week of %s', _time_name(t.person), to_char(t.week_start, 'FMMon FMDD')),
         concat_ws(' · ', trim_scale(t.regular_hours + t.overtime_hours) || ' hours', case when t.overtime_hours > 0 then trim_scale(t.overtime_hours) || ' overtime' end,
                   case when jsonb_array_length(t.exceptions) > 0 then 'Punches to fix first' end,
                   case when jsonb_array_length(t.flags) > 0 then format('%s to look at', jsonb_array_length(t.flags)) end),
         _hr_approval_due(t.week_start), '#/campus/my-team'
    from timesheets t
   where t.person = any ((select _time_team())::uuid[]) and t.status <> 'Approved' and t.minutes_worked > 0
     and t.week_start + 7 <= _hr_local_today() and t.week_start >= _hr_week_start(_hr_local_today()) - 91
  union all
  select format('job:%s:%s', t.id, w.job), format('Confirm %s''s %s hours for %s', _time_name(t.person), trim_scale(w.hours), w.title),
         'Week of ' || to_char(t.week_start, 'FMMon FMDD') || ' · Their own supervisor approves the week after you', _hr_approval_due(t.week_start), '#/campus/my-team'
    from (select distinct s.* from time_jobs j join timesheets s on s.person = j.person and s.status <> 'Approved' and s.minutes_worked > 0
             and s.week_start + 7 <= _hr_local_today() and s.week_start >= _hr_week_start(_hr_local_today()) - 91 where j.supervisor = current_person_id()) t
    cross join lateral _job_hours_waiting(t.id) w where w.supervisor = current_person_id()
$$;

create or replace function timesheet_approve_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := split_part(p_args ->> 'key', ':', 1); t timesheets; w record; reasons jsonb;
begin
  select * into t from timesheets where id = _key_id(p_args ->> 'key');
  if not found then return null; end if;
  if k = 'job' then
    select * into w from _job_hours_waiting(t.id) x where x.job = _key_id(p_args ->> 'key', 3);
    if w.job is null then return null; end if;
    return jsonb_build_object('facts', jsonb_build_array(jsonb_build_array('Employee', _time_name(t.person)), jsonb_build_array('Job', w.title), jsonb_build_array('Week of', to_char(t.week_start, 'FMMon FMDD')), jsonb_build_array('Hours', trim_scale(w.hours)::text)),
      'rec', _review_rec(jsonb_build_array(jsonb_build_object('name', 'Your part', 'ok', true, 'text', 'You answer for this job''s hours only. Confirm them if they match the work.')), 'Ready to confirm', 'Review, then confirm', 'Do not confirm yet'));
  end if;
  reasons := jsonb_build_array(
    case when jsonb_array_length(t.exceptions) = 0 then jsonb_build_object('name', 'Clock-ins and clock-outs', 'ok', true, 'text', 'Every clock-in has its clock-out.')
         else jsonb_build_object('name', 'Clock-ins and clock-outs', 'ok', false, 'text', t.exceptions ->> 0, 'fix', 'Add the missing punch on My team, with a reason.') end,
    case when exists (select 1 from _job_hours_waiting(t.id)) then jsonb_build_object('name', 'Second job', 'ok', false, 'text',
              (select string_agg(format('%s confirms %s hours of %s first.', _time_name(supervisor), trim_scale(hours), title), ' ') from _job_hours_waiting(t.id)), 'fix', 'Wait for them, or ask them today.')
         else jsonb_build_object('name', 'Second job', 'ok', true, 'text', 'No other supervisor has hours to confirm.') end,
    case when t.overtime_hours = 0 then jsonb_build_object('name', 'Overtime', 'ok', true, 'text', 'No overtime this week.')
         else jsonb_build_object('name', 'Overtime', 'ok', null, 'text', format('%s hours past 40%s.', trim_scale(t.overtime_hours), case when t.comp_hours > 0 then format(', %s hours of it kept as comp time', trim_scale(t.comp_hours)) else ', paid at 1.5 times the regular rate' end),
              'fix', 'Overtime that was worked is paid, even if no one asked for it. Talk with them if it wasn''t planned.') end,
    case when jsonb_array_length(t.flags) = 0 then jsonb_build_object('name', 'Shifts and places', 'ok', true, 'text', 'Nothing out of the ordinary.')
         else jsonb_build_object('name', 'Shifts and places', 'ok', null, 'text', (select string_agg(x ->> 'text', ' ') from (select x from jsonb_array_elements(t.flags) x limit 3) y), 'fix', 'Ask about it. Pay follows the punches.') end);
  return jsonb_build_object('facts', jsonb_build_array(jsonb_build_array('Employee', _time_name(t.person)), jsonb_build_array('Week', format('%s to %s', to_char(t.week_start, 'FMMon FMDD'), to_char(t.week_start + 6, 'FMMon FMDD'))),
      jsonb_build_array('Hours', trim_scale(t.regular_hours + t.overtime_hours)::text), jsonb_build_array('Signed by them', case when t.status = 'Submitted' then 'Yes' else 'Not yet' end)),
    'rec', _review_rec(reasons, 'Ready to approve', 'Review before approving', 'Do not approve yet'),
    'next', jsonb_build_object('who', 'Payroll', 'mine', false, 'text', 'After you approve, payroll pays these hours on the next run.'));
end $$;

create or replace function extra_duty_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'decide:' || j.id, format('Decide extra duty for %s: %s', _time_name(j.person), j.title),
         concat_ws(' · ', format('%s to %s', to_char(j.starts, 'FMMon FMDD'), to_char(j.ends, 'FMMon FMDD')), 'about ' || to_char(j.estimate, 'FM$999,990.00')), j.starts, '#/campus/my-team'
    from time_jobs j where j.status = 'Requested' and current_person_id() is not null and j.person <> current_person_id() and j.requested_by is distinct from current_person_id() and hr_supervisor(j.person) = current_person_id()
  union all
  select 'decide:' || j.id, format('Decide %s for %s: %s', lower(j.kind), _time_name(j.person), j.title),
         concat_ws(' · ', format('%s to %s', to_char(j.starts, 'FMMon FMDD'), to_char(j.ends, 'FMMon FMDD')), 'about ' || to_char(j.estimate, 'FM$999,990.00')), j.starts, '#/hr/jobs-and-shifts'
    from time_jobs j where j.status = 'Requested' and coalesce(_hr8_worker(), false) and (hr_supervisor(j.person) is null or hr_supervisor(j.person) in (j.requested_by, j.person))
     and hr_supervisor(j.person) is distinct from current_person_id() and _job_may_decide(j) is null
  union all
  select 'confirm:' || j.id, format('Confirm the work is done: %s, %s', _time_name(j.person), j.title), 'It is paid once you confirm it', j.ends, '#/campus/my-team'
    from time_jobs j where j.status = 'Approved' and current_person_id() is not null and j.ends <= _hr_local_today() and _hr_time_employee(j.person) is not null and j.person <> current_person_id()
     and coalesce(j.supervisor, hr_supervisor(j.person)) = current_person_id()
$$;

create or replace function extra_duty_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare j time_jobs; b jsonb; k text := split_part(p_args ->> 'key', ':', 1);
begin
  select * into j from time_jobs where id = _key_id(p_args ->> 'key');
  if not found then return null; end if;
  b := _job_budget(j.splits, _job_estimate(j));
  return jsonb_build_object('facts', jsonb_build_array(jsonb_build_array('Employee', _time_name(j.person)), jsonb_build_array('Work', j.title), jsonb_build_array('Dates', format('%s to %s', to_char(j.starts, 'FMMon FMDD'), to_char(j.ends, 'FMMon FMDD'))),
      jsonb_build_array('Pay', case when j.pay_as = 'Flat' then to_char(j.flat_amount, 'FM$999,990.00') || ' for the work' else format('about %s hours, %s', trim_scale(coalesce(j.planned_hours, 0)), to_char(_job_estimate(j), 'FM$999,990.00')) end),
      jsonb_build_array('Charged to', _split_text(j.splits)), jsonb_build_array('Asked for by', _time_name(j.requested_by))),
    'rec', _review_rec(case when k = 'confirm' then jsonb_build_array(jsonb_build_object('name', 'The work', 'ok', null, 'text', 'Confirm it only if it was done.', 'fix', 'Enter the day it was finished on My team.'))
      else jsonb_build_array(
        case when not (b ->> 'ok')::boolean then jsonb_build_object('name', 'Budget', 'ok', false, 'text', (b ->> 'short') || '.', 'fix', 'Move budget first, or ask HR to choose another account.')
             when b ->> 'unbudgeted' is not null then jsonb_build_object('name', 'Budget', 'ok', null, 'text', format('No budget is entered this year for %s, so room can''t be checked.', b ->> 'unbudgeted'), 'fix', 'Check with the budget owner.')
             else jsonb_build_object('name', 'Budget', 'ok', true, 'text', 'There is room today. Approving doesn''t hold the money.') end,
        case when j.pay_as = 'Hourly' and _hr_time_employee(j.person) is null then jsonb_build_object('name', 'Overtime', 'ok', null, 'text', 'These hours count toward overtime with their regular job (29 CFR 778.115).', 'fix', 'Plan the week so it stays under 40, or expect overtime.')
             else jsonb_build_object('name', 'Overtime', 'ok', true, 'text', 'This person doesn''t earn overtime.') end) end, 'Ready to approve', 'Review, then decide', 'Do not approve yet'));
end $$;

create or replace function grant_time_sign_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'sign:' || g.id, format('Sign: your time record, %s to %s', to_char(g.period_start, 'FMMon FMDD'), to_char(g.period_end, 'FMMon FMDD')),
         case when g.note is not null then 'Sent back: ' || g.note else 'A grant pays part of your work, so you sign for how you spent your time' end, (g.built_at at time zone _tz())::date + 10, '#/campus/my-hr'
    from grant_time_records g where g.status = 'To sign' and g.person = current_person_id()
$$;
create or replace function grant_time_sign_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare g grant_time_records;
begin
  select * into g from grant_time_records where id = _key_id(p_args ->> 'key') and person = current_person_id();
  if not found then return null; end if;
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Period', format('%s to %s', to_char(g.period_start, 'FMMon FMDD'), to_char(g.period_end, 'FMMon FMDD, YYYY'))), jsonb_build_array('Based on', lower(g.basis)))
      || (select jsonb_agg(jsonb_build_array(coalesce(x ->> 'grant', x ->> 'name'), trim_scale((x ->> 'percent')::numeric) || '%') order by o) from jsonb_array_elements(g.lines) with ordinality y(x, o)),
    'rec', _review_rec(jsonb_build_array(jsonb_build_object('name', 'Is this how you spent your time?', 'ok', case when g.basis = 'Approved hours' then true end, 'text',
        case when g.basis = 'Approved hours' then 'It comes from your approved hours.' else 'It starts from how your pay was planned. Your record has to show the work you did (2 CFR 200.430(g)).' end,
        'fix', 'If it isn''t right, change the percents on My HR, then sign.')), 'Ready to sign', 'Check it before you sign', 'Do not sign yet'),
    'next', jsonb_build_object('who', coalesce(_time_name(hr_supervisor(g.person)), 'Human Resources'), 'mine', false, 'text', 'After you sign, your supervisor confirms it.'));
end $$;

create or replace function grant_time_confirm_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'confirm:' || g.id, format('Confirm %s''s time record, %s to %s', _time_name(g.person), to_char(g.period_start, 'FMMon FMDD'), to_char(g.period_end, 'FMMon FMDD')),
         case when g.differs then 'Not the split it was charged to' else 'Matches how it was charged' end, (g.signed_at at time zone _tz())::date + 5, '#/campus/my-team'
    from grant_time_records g where g.status = 'To confirm' and current_person_id() is not null and g.person <> current_person_id() and hr_supervisor(g.person) = current_person_id()
$$;
create or replace function grant_time_confirm_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare g grant_time_records;
begin
  select * into g from grant_time_records where id = _key_id(p_args ->> 'key');
  if not found then return null; end if;
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Employee', _time_name(g.person)), jsonb_build_array('Signed', to_char(g.signed_at at time zone _tz(), 'FMMon FMDD')))
      || (select jsonb_agg(jsonb_build_array(coalesce(x ->> 'grant', x ->> 'name'), trim_scale((x ->> 'percent')::numeric) || '%') order by o) from jsonb_array_elements(g.lines) with ordinality y(x, o)),
    'rec', _review_rec(jsonb_build_array(case when g.differs then jsonb_build_object('name', 'How it was charged', 'ok', null, 'text', 'They worked a different split from the one their pay was charged to.', 'fix', 'Confirm it if it is true. HR then corrects the charge.')
      else jsonb_build_object('name', 'How it was charged', 'ok', true, 'text', 'The work matches the accounts their pay was charged to.') end), 'Ready to confirm', 'Review, then confirm', 'Do not confirm yet'));
end $$;

create or replace function sub_days_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'day:' || w.day, format('Confirm %s substitute%s for %s', count(*), case when count(*) = 1 then '' else 's' end, to_char(w.day, 'FMDy FMMon FMDD')),
         string_agg(_time_name(w.sub), ', ' order by _time_name(w.sub)), w.day + 1, case when me.fills then '#/campus/subs' else '#/hr/substitutes' end
    from (select has_capability(current_person_id(), 'campus.sub.fill') as fills, has_capability(current_person_id(), 'hr.sub.manage') as manages, (now() at time zone _tz())::date as today offset 0) me
    cross join lateral (select * from _sub_days_waiting()) w where not me.manages or w.day < me.today - 2 group by w.day, me.fills
$$;

do $$
declare f text;
begin
  foreach f in array array['timesheet_approve_todo', 'timesheet_approve_review', 'extra_duty_todo', 'extra_duty_review', 'grant_time_sign_todo', 'grant_time_sign_review', 'grant_time_confirm_todo',
                           'grant_time_confirm_review', 'sub_days_todo'] loop
    execute format('revoke all on function %s(jsonb) from public, anon, authenticated', f);
  end loop;
end $$;
select _register_provider('todo', 'people.timesheets', 'people', 'timesheet_approve_todo(jsonb)', 'Timesheets waiting for your approval');
select _register_provider('review', 'people.timesheets', 'people', 'timesheet_approve_review(jsonb)', 'Approving a timesheet');
select _register_provider('todo', 'people.extra_duty', 'people', 'extra_duty_todo(jsonb)', 'Extra duty to decide or confirm');
select _register_provider('review', 'people.extra_duty', 'people', 'extra_duty_review(jsonb)', 'Deciding extra duty');
select _register_provider('todo', 'people.grant_time_sign', 'people', 'grant_time_sign_todo(jsonb)', 'Your grant time records to sign');
select _register_provider('review', 'people.grant_time_sign', 'people', 'grant_time_sign_review(jsonb)', 'Signing a grant time record');
select _register_provider('todo', 'people.grant_time_confirm', 'people', 'grant_time_confirm_todo(jsonb)', 'Grant time records to confirm');
select _register_provider('review', 'people.grant_time_confirm', 'people', 'grant_time_confirm_review(jsonb)', 'Confirming a grant time record');
select _register_provider('todo', 'employee.sub_days', 'employee', 'sub_days_todo(jsonb)', 'Substitutes'' days to confirm for pay');

-- On the phone these take Face ID, through the same check as every other approval (0273, 0299)
do $$
declare def text; a text;
begin
  select replace(pg_get_functiondef('_face_id_step(text, text)'::regprocedure), E'\r', '') into def;
  a := $x$    when p_source = 'learning.agreements' and split_part(p_key, ':', 1) = 'agreement' then 'respond_supplemental_agreement'$x$;
  if position(a in def) = 0 then raise exception 'time: _face_id_step changed; update this migration'; end if;
  execute replace(def, a, a || $x$
    when p_source = 'people.timesheets' and split_part(p_key, ':', 1) = 'approve' then 'approve_timesheet'
    when p_source = 'people.timesheets' and split_part(p_key, ':', 1) = 'job' then 'confirm_job_hours'
    when p_source = 'people.extra_duty' and split_part(p_key, ':', 1) = 'decide' then 'decide_extra_duty'
    when p_source = 'people.grant_time_sign' and split_part(p_key, ':', 1) = 'sign' then 'sign_grant_time'
    when p_source = 'people.grant_time_confirm' and split_part(p_key, ':', 1) = 'confirm' then 'confirm_grant_time'$x$);
  select replace(pg_get_functiondef('_approval_verified(release_challenges)'::regprocedure), E'\r', '') into def;
  a := $x$    when 'respond_supplemental_agreement' then _agreement_sign_verified(c)$x$;
  if position(a in def) = 0 then raise exception 'time: _approval_verified changed; update this migration'; end if;
  execute replace(def, a, a || $x$
    when 'approve_timesheet' then approve_timesheet(_key_id(c.approval_key), c.approval_note)
    when 'confirm_job_hours' then confirm_job_hours(_key_id(c.approval_key), _key_id(c.approval_key, 3))
    when 'decide_extra_duty' then decide_extra_duty(_key_id(c.approval_key), true, c.approval_note)
    when 'sign_grant_time' then case when c.person is distinct from current_person_id() then jsonb_build_object('allowed', false, 'reason', 'That Face ID check was made for someone else. Nothing was signed.')
                                     else _sign_grant_time(_key_id(c.approval_key), c.approval_values -> 'percents', 'the K12 Stack app, confirmed with Face ID') end
    when 'confirm_grant_time' then confirm_grant_time(_key_id(c.approval_key), true, c.approval_note)$x$);
end $$;

-- Signing on the phone with the percents corrected first: they wait with the one-time check, as a document's entries do
create or replace function grant_time_challenge(p_id uuid, p_percents jsonb, p_phone uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare g grant_time_records; s jsonb; out jsonb;
begin
  select * into g from grant_time_records where id = p_id and person = current_person_id() and status = 'To sign';
  if not found then return refuse('people.grant_time.sign', 'This record isn''t waiting for your signature.', p_id::text); end if;
  s := _grant_time_signed(g, p_percents);
  if s ? 'problem' then return refuse('people.grant_time.sign', s ->> 'problem', p_id::text); end if;
  out := approval_challenge('people.grant_time_sign', 'sign:' || p_id, null, p_phone);
  if coalesce((out ->> 'allowed')::boolean, false) then
    update release_challenges set approval_values = jsonb_build_object('percents', p_percents) where id = (out ->> 'challenge')::uuid;
  end if;
  return out;
end $$;

do $$
declare f text;
begin
  for f in select p.oid::regprocedure::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public'
            and p.proname in ('_time_leads', '_time_team', '_time_job_row', '_time_week_row', '_grant_time_row', '_time_accounts', '_my_time_more', '_time_name', '_key_id', '_hr_approval_due') loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
  foreach f in array array['team_time_app()', 'hr_jobs_app()', 'sub_days_app()', 'grant_time_challenge(uuid, jsonb, uuid)'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;

-- ------------------------------------------------------------------ punches from the clocks a district already has
do $$
declare d text;
begin
  d := replace(pg_get_functiondef('_import_row'::regproc), E'\r', '');
  if position('when ''time_punches''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'time_punches' then
      perform _ok(import_time_punch(_cell(r,'employee_id'), _cell(r,'date')::date, _cell(r,'time')::time, _cell(r,'in_or_out'), _cell(r,'job'), _cell(r,'clock')));
      return format('%s %s, %s at %s', _cell(r,'employee_id'), lower(_cell(r,'in_or_out')), _cell(r,'date'), _cell(r,'time'));
    when 'student_families' then$x$);
    if position('when ''time_punches''' in d) = 0 then raise exception '_import_row did not take time_punches'; end if;
    execute d;
  end if;
end $$;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('time_punches', 'Punches from another time clock', 'One row per clock-in or clock-out, exported from the time clocks the district already has. A row loaded twice counts once. A week that is already approved is not changed.', 'Human Resources (Specialist and above)', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id.", "example": "E10442"}, {"name": "date", "required": true, "type": "date YYYY-MM-DD", "help": "The day on the clock, in the district''s time zone.", "example": "2026-12-14"}, {"name": "time", "required": true, "type": "time HH:MM", "help": "The time on the clock, as 24-hour time.", "example": "07:28"}, {"name": "in_or_out", "required": true, "type": "In | Out", "help": "", "example": "In"}, {"name": "job", "required": false, "type": "text", "help": "The name of an approved second job or extra duty. Blank means their regular work.", "example": ""}, {"name": "clock", "required": false, "type": "text", "help": "Which clock it came from.", "example": "Riverbend front office"}]'::jsonb, 88)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values
  ('hr', 'time_punches')
on conflict do nothing;

-- The superintendent reads what the district's other tables let them read (0224), and changes nothing by it
do $$
declare t text;
begin
  foreach t in array array['sub_days', 'time_places', 'pay_items', 'comp_agreements', 'time_job_oks', 'comp_ledger', 'time_jobs', 'comp_payouts', 'grant_time_records', 'work_shifts', 'pay_splits'] loop
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
  end loop;
end $$;

select _hand_functions_to_app();
