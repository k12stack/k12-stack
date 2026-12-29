-- 0782: hiring, substitutes and training say and do what is true (rivals audit, December 2026).
-- Hiring    An offer is by the year, the hour or the day, and the letter and the candidate's page say which. A substitute is hired from a
--           pool posting with no position code and lands in the substitute pool. Interviews that are over leave this week's count.
-- Subs      A substitute with no cleared fingerprint check on file isn't offered a job and can't accept one. The date rule: the check
--           cleared on or before the first day of the job, and it is no older than the district's own limit when there is one. A check
--           recorded under Clearances counts too. For counsel: the section the form cites for substitutes (0063). A campus can stop
--           offers to a substitute, with its reason, and undo it. A day to confirm stays until someone confirms it; holidays and
--           closures on the school calendar, and days marked as not worked, are not counted.
-- Training  One list answers who owes what (_training_rows): My day, the new screen Required training, the sheet Training still due and
--           each course's list. Someone new has a set number of days from the first day, never less than everyone else.
-- Space: one small column on sub_profiles, one setting for each district. No new table, no timed job.
-- Checks: stacks/people/tests/hiring_subs_training.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0782: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------------------------------------------------------------- offers by the year, the hour or the day
create function _offer_pay(p_amount numeric, p_per text) returns text language sql immutable set search_path = public, pg_temp as $$
  select case coalesce(p_per, 'year') when 'hour' then to_char(p_amount, 'FM$999,999,990.00') || ' an hour' when 'day' then to_char(p_amount, 'FM$999,999,990.00') || ' a day' else _hire_money(p_amount) || ' a year' end
$$;
drop function make_offer(uuid, numeric, date, date, text);
create function make_offer(p_id uuid, p_salary numeric, p_start date, p_respond_by date, p_note text default null, p_per text default 'year') returns jsonb
language plpgsql security definer set search_path = public as $$
declare ap applications := _hire_app(p_id); j job_postings; a jsonb; f application_affidavits; per text := coalesce(p_per, 'year'); offer_ jsonb;
begin
  if ap.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such application.'); end if;
  a := authorize('people.offer.make', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if ap.status <> 'Recommended' then return refuse('people.offer.make', 'The hiring manager recommends a finalist first (after interviews and references).', ap.app_no); end if;
  select * into f from application_affidavits where application = p_id;
  if f.application is null then return refuse('people.offer.make', 'No pre-employment affidavit on file (TEC 22A.055).', ap.app_no); end if;
  if f.reviewed_at is null then return refuse('people.offer.make', 'HR reviews the pre-employment affidavit before an offer.', ap.app_no); end if;
  if p_salary is null or p_salary <= 0 or p_start is null or p_respond_by is null then return refuse('people.offer.make', 'Enter the pay, start date and the date to answer by.', ap.app_no); end if;
  if per not in ('year', 'hour', 'day') then return refuse('people.offer.make', 'The pay is for a year, an hour or a day.', ap.app_no); end if;
  if (per = 'hour' and p_salary > 500) or (per = 'day' and p_salary > 5000) then return refuse('people.offer.make', format('That says %s. Check the amount, or choose a year.', _offer_pay(p_salary, per)), ap.app_no); end if;
  select * into j from job_postings where id = ap.posting;
  offer_ := jsonb_build_object('salary', p_salary, 'per', per, 'pay', _offer_pay(p_salary, per), 'start', p_start, 'respond_by', p_respond_by, 'made_by', current_person_id(), 'made_at', now());
  -- Outside the posted numbers, or not the kind of pay that was posted: a second person agrees first (0574); the candidate sees nothing yet
  if p_salary > j.salary_max or p_salary < j.salary_min then
    if nullif(trim(p_note), '') is null then return refuse('people.offer.make', 'This is outside the posted pay. Say why in the note, for the second person who approves it.', ap.app_no); end if;
    update applications set offer_waiting = offer_ || jsonb_build_object('why', trim(p_note)), updated_at = now() where id = p_id;
    perform _hire_event(p_id, 'Note', format('Offer of %s waits for a second person: it is outside the posted pay.', _offer_pay(p_salary, per)), false);
    return a || jsonb_build_object('waiting', true, 'note', 'This is outside the posted pay, so a second person approves it before the candidate sees it.');
  end if;
  perform _send_offer(p_id, offer_ || jsonb_build_object('note', nullif(trim(p_note), '')));
  return a;
end $$;
create or replace function _send_offer(p_id uuid, p_offer jsonb) returns void language plpgsql security definer set search_path = public as $$
begin
  update applications set status = 'Offer', offer = p_offer, offer_waiting = null, updated_at = now() where id = p_id;
  perform _hire_event(p_id, 'Offer', format('Offer made: %s starting %s. Please answer by %s.', _offer_pay((p_offer ->> 'salary')::numeric, p_offer ->> 'per'),
    to_char((p_offer ->> 'start')::date, 'FMMonth FMDD, YYYY'), to_char((p_offer ->> 'respond_by')::date, 'FMMonth FMDD')), true);
end $$;
update doc_templates set body = replace(body, 'at an annual salary of {{offer.salary}}', 'at {{offer.pay}}') where key = 'offer_letter' and body like '%at an annual salary of {{offer.salary}}%';

-- ---------------------------------------------------------------- a substitute hired from a pool posting
-- Why a person can't start working yet: the two checks hire_employee asks for, for someone who takes no position. Null when they are on file.
create function _hire_checks(p_person uuid, p_starts date) returns text language plpgsql stable security definer set search_path = public as $$
declare valid int := hr_setting_int('hr_clearance_valid_days', 0); reg_days int := hr_setting_int('hr_registry_check_days', 0); reg registry_checks;
begin
  if not exists (select 1 from background_checks b where b.person = p_person and b.result = 'Cleared' and b.checked_on <= p_starts and (valid = 0 or b.checked_on >= p_starts - valid)) then
    return 'A cleared fingerprint check must be on file before the start date. Record it in Clearances first.'; end if;
  select * into reg from registry_checks where person = p_person order by checked_on desc, created_at desc limit 1;
  if reg.id is null then return 'Check the Do Not Hire Registry and record the result in Clearances before hiring (TEC 22A.151).'; end if;
  if reg.result = 'Listed' then return 'This person is on the Do Not Hire Registry and can''t be hired (TEC 22A.151).'; end if;
  if reg_days > 0 and reg.checked_on < current_date - reg_days then
    return format('The registry check is from %s. District practice asks for one in the last %s days; check again and record it (TEC 22A.151).', to_char(reg.checked_on, 'FMMon FMDD, YYYY'), reg_days); end if;
  return null;
end $$;
drop function hire_applicant(uuid, date, text, text, text, text);
create function hire_applicant(p_id uuid, p_starts date, p_position_code text default null, p_employment_type text default 'Full time', p_pay_type text default 'Salaried', p_flsa text default 'Exempt',
  p_sub_kinds text[] default null, p_sub_certified boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare ap applications := _hire_app(p_id); j job_postings; a jsonb; pid uuid; empno text; pos_code text; r jsonb; o organizations; pool boolean; why text; bad text;
begin
  if ap.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such application.'); end if;
  a := authorize('people.employee.hire', 'human_resources', null, null);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if ap.status <> 'Offer' or coalesce(ap.offer->>'response', '') <> 'Accepted' then return refuse('people.employee.hire', 'Hire after the candidate accepts the offer.', ap.app_no); end if;
  select * into j from job_postings where id = ap.posting;
  select * into o from organizations where id = current_org();
  if p_starts is null then return refuse('people.employee.hire', 'Enter the start date.', ap.app_no); end if;
  if coalesce(p_employment_type, '') not in ('Full time', 'Part time', 'Substitute', 'Temporary') then return refuse('people.employee.hire', 'Employment is Full time, Part time, Substitute or Temporary.', ap.app_no); end if;
  if coalesce(p_pay_type, '') not in ('Salaried', 'Hourly') then return refuse('people.employee.hire', 'The pay type is Salaried or Hourly.', ap.app_no); end if;
  pos_code := coalesce(nullif(upper(trim(p_position_code)), ''), (select code from positions where id = j.position));
  pool := pos_code is null and p_employment_type = 'Substitute';
  if pos_code is null and not pool then return refuse('people.employee.hire', 'This was a pool posting. Pick the vacant position the person fills, or hire them as a Substitute.', ap.app_no); end if;
  if pool then
    select k into bad from unnest(coalesce(p_sub_kinds, '{Teacher}')) k where k not in ('Teacher', 'Special education teacher', 'Instructional aide', 'Custodian', 'Cafeteria', 'Office', 'Nurse', 'Bus driver') limit 1;
    if bad is not null then return refuse('people.employee.hire', 'Unknown job type: ' || bad, ap.app_no); end if;
  end if;
  -- the person: an internal candidate keeps their record; otherwise create one with the next employee number
  pid := coalesce(ap.hired_person, ap.person);
  if pid is null and exists (select 1 from people where lower(email) = lower(ap.snapshot->>'email')) then
    return refuse('people.employee.hire', format('Someone with this email is already on file: %s. If it is the same person, hire them from Positions, on the record they already have. If it is not, give the new person another email first.',
      (select _hr8_place(full_name) || coalesce(', employee ' || employee_id, '') from people where lower(email) = lower(ap.snapshot->>'email') limit 1)), ap.app_no);
  end if;
  if pid is null then
    empno := _next_employee_id();
    insert into people (full_name, title, level, email, employee_id, active, auth_user_id)
    values (ap.snapshot->>'full_name', case when pool then 'Substitute' else j.title end, 1, ap.snapshot->>'email', empno, true,
      case when o.kind = 'district' and not exists (select 1 from people where auth_user_id = ap.candidate) then ap.candidate end)
    returning id into pid;
    update applications set hired_person = pid where id = p_id;
    perform _hire_event(p_id, 'Note', 'Employee record created: ' || empno || '.', false);
  else
    empno := (select employee_id from people where id = pid);
  end if;
  if pool then
    if not exists (select 1 from people where id = pid and active) then return refuse('people.employee.hire', 'Their record is closed. Open it in Core › People first, then hire again.', ap.app_no); end if;
    why := _hire_checks(pid, p_starts);
    r := case when why is null then a || jsonb_build_object('pool', true) else refuse('people.employee.hire', why, ap.app_no) end;
  else
    r := hire_employee(pid, pos_code, p_starts, p_employment_type, p_pay_type, p_flsa);
  end if;
  if not coalesce((r ->> 'allowed')::boolean, false) then
    return r || jsonb_build_object('employee_id', empno, 'person', pid, 'next', 'The employee record exists. Record the fingerprint clearance and the Do Not Hire Registry check in Clearances, then hire again.');
  end if;
  if pool then   -- the same record Add a substitute makes (save_substitute, 0063)
    if exists (select 1 from org_units where id = 'campus_services') and exists (select 1 from roles where name = 'Substitute') then
      insert into role_assignments (person_id, department_id, role, starts) values (pid, 'campus_services', 'Substitute', current_date) on conflict (person_id, department_id) do nothing; end if;
    insert into sub_profiles (person, phone, email, kinds, certified, status, cleared_on)
    values (pid, nullif(trim(ap.snapshot ->> 'phone'), ''), lower(trim(ap.snapshot ->> 'email')), coalesce(p_sub_kinds, '{Teacher}'), coalesce(p_sub_certified, false), 'Active',
      (select max(checked_on) from background_checks where person = pid and result = 'Cleared'))
    on conflict (person) do update set kinds = excluded.kinds, certified = excluded.certified, status = 'Active', cleared_on = greatest(excluded.cleared_on, sub_profiles.cleared_on),
      phone = coalesce(sub_profiles.phone, excluded.phone), email = coalesce(sub_profiles.email, excluded.email);
    perform write_audit('people.sub.save', 'Allowed', ap.app_no || ' hired into the substitute pool');
  end if;
  update applications set status = 'Hired', updated_at = now() where id = p_id;
  if j.position is not null or (select count(*) from applications x where x.posting = j.id and x.status = 'Hired') >= j.openings then
    update job_postings set status = 'Filled', closed_at = now(), updated_at = now() where id = j.id;
    update applications set status = 'Not selected', updated_at = now() where posting = j.id and id <> p_id and status not in ('Hired', 'Not selected', 'Withdrawn');
  end if;
  perform _hire_event(p_id, 'Status', case when pool then 'Hired. Welcome! You are in the substitute pool; job offers come by text and email.' else 'Hired. Welcome! HR will send your onboarding steps.' end, true);
  return r || jsonb_build_object('employee_id', empno, 'person', pid);
end $$;

do $do$ begin
  perform pg_temp.swap('respond_offer(uuid,boolean,text)', 'Record the fingerprint clearance, then hire', 'Record the fingerprint clearance and the Do Not Hire Registry check, then hire');
  perform pg_temp.swap('ensure_hiring_defaults()', 'at an annual salary of {{offer.salary}}', 'at {{offer.pay}}');
  perform pg_temp.swap('people_hiring_desk_screen(jsonb)', $x$'value', to_char((a.offer_waiting ->> 'salary')::numeric, 'FM$999,999,990.00'), 'detail'$x$,
    $x$'value', _offer_pay((a.offer_waiting ->> 'salary')::numeric, a.offer_waiting ->> 'per'), 'detail'$x$);
  -- an interview nobody marked completed is not this week's
  perform pg_temp.swap('hr_app_hiring()', $x$i.status = 'Scheduled' and i.starts_at < now() + interval '7 days'$x$,
    $x$i.status = 'Scheduled' and i.starts_at >= (now() at time zone _tz())::date::timestamp at time zone _tz() and i.starts_at < now() + interval '7 days'$x$);
  perform pg_temp.swap('hr_app_my_hiring()', $x$'job', jp.title)
          order by i.starts_at)$x$, $x$'job', jp.title,
          'past', i.starts_at < (now() at time zone _tz())::date::timestamp at time zone _tz())
          order by i.starts_at < (now() at time zone _tz())::date::timestamp at time zone _tz(), i.starts_at)$x$);
end $do$;

-- ---------------------------------------------------------------- substitutes: cleared before any offer
-- Why no job can go to this substitute on a day, whatever the job is. Null when nothing holds them.
create function _sub_hold(p_sub uuid, p_day date) returns text language plpgsql stable security definer set search_path = public as $$
declare got date; valid int := hr_setting_int('hr_clearance_valid_days', 0); last_ record;
begin
  -- what a registry or criminal history check says is for Human Resources only (0219), so the words here don't say it
  if (select result from registry_checks where person = p_sub order by checked_on desc, created_at desc limit 1) = 'Listed' then return 'Human Resources has to clear this person first.'; end if;
  got := greatest((select cleared_on from sub_profiles where person = p_sub), (select max(checked_on) from background_checks where person = p_sub and result = 'Cleared'));
  select result, checked_on into last_ from background_checks where person = p_sub order by checked_on desc, entered_at desc limit 1;
  if last_.result = 'Needs review' and (got is null or last_.checked_on >= got) then return 'Human Resources has to clear this person first.'; end if;
  if got is null then return 'No cleared fingerprint check is on file. Human Resources records its date before a substitute is offered a job.'; end if;
  if got > p_day then return format('The fingerprint check cleared on %s, after this job starts.', to_char(got, 'FMMon FMDD, YYYY')); end if;
  if valid > 0 and got < p_day - valid then return format('The fingerprint check is from %s. This district asks for one from the last %s days.', to_char(got, 'FMMon FMDD, YYYY'), valid); end if;
  return null;
end $$;
do $do$ begin
  perform pg_temp.swap('_sub_why_not(sub_jobs,uuid)', $x$return 'This account is not active.'; end if;
$x$, $x$return 'This account is not active.'; end if;
  if _sub_hold(p_sub, j.starts) is not null then return _sub_hold(p_sub, j.starts); end if;
$x$);
  perform pg_temp.swap('save_substitute(text,text,text,text[],boolean,text,date,text,text)', $x$  return jsonb_build_object('allowed', true, 'id', pid);$x$,
    $x$  return jsonb_strip_nulls(jsonb_build_object('allowed', true, 'id', pid, 'note', case when p_status = 'Active' then 'Saved, but no job is offered yet. ' || _sub_hold(pid, (now() at time zone _tz())::date) end));$x$);
  perform pg_temp.swap('_hr_subs_body()', $x$'cleared_on', sp.cleared_on, $x$, $x$'cleared_on', sp.cleared_on, 'hold', case when sp.status = 'Active' then _sub_hold(sp.person, d) end, $x$);
end $do$;

-- A campus stops offers to one substitute, with a reason its office and Human Resources can read, and can undo it.
alter table sub_profiles add column blocked_why jsonb not null default '{}';   -- campus id: {why, by, on}
create function sub_keep_away(p_job uuid, p_sub uuid, p_on boolean, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare j sub_jobs; nm text; n int; me uuid := current_person_id();
begin
  select * into j from sub_jobs where id = p_job;
  if j.id is null or j.campus is null or not _sub_may_confirm(j.campus) then return refuse('student.sub.keep_away', 'The campus office or Human Resources decides which substitutes a campus is offered.', p_job::text); end if;
  select full_name into nm from people p join sub_profiles s on s.person = p.id where p.id = p_sub;
  if nm is null then return jsonb_build_object('allowed', false, 'reason', 'That person isn''t a substitute.'); end if;
  if p_sub = me then return refuse('student.sub.keep_away', 'This isn''t decided by the substitute it is about.', p_job::text); end if;
  if p_on then
    if length(trim(coalesce(p_why, ''))) < 5 then return refuse('student.sub.keep_away', 'Say why. The campus office and Human Resources can read it; the substitute can''t.', p_job::text); end if;
    update sub_profiles set blocked_campuses = array_append(array_remove(blocked_campuses, j.campus), j.campus),
      blocked_why = blocked_why || jsonb_build_object(j.campus::text, jsonb_build_object('why', left(trim(p_why), 500), 'by', me, 'on', (now() at time zone _tz())::date)) where person = p_sub;
    delete from sub_favorites where sub = p_sub and campus = j.campus;
  else
    update sub_profiles set blocked_campuses = array_remove(blocked_campuses, j.campus), blocked_why = blocked_why - j.campus::text where person = p_sub;
  end if;
  perform write_audit('student.sub.keep_away', 'Allowed', format('%s: %s %s', _place(j.campus), case when p_on then 'no offers to' else 'offers again to' end, nm));
  select count(*) into n from sub_jobs where assigned_sub = p_sub and campus = j.campus and status = 'Filled' and ends >= (now() at time zone _tz())::date;
  return jsonb_build_object('allowed', true, 'say', case when p_on then format('%s won''t be offered jobs at %s.', _hire_strip(nm), _place(j.campus))
      || case when n > 0 then format(' %s booked here already; use "Sub can''t come" on the job to change that.', case when n = 1 then 'One job is' else n || ' jobs are' end) else '' end
    else format('%s can be offered jobs at %s again.', _hire_strip(nm), _place(j.campus)) end);
end $$;
do $do$ begin
  perform pg_temp.swap('_campus_job_subs_body(uuid)', $x$        _sub_why_not(j, sp.person) as why_not
$x$, $x$        _sub_why_not(j, sp.person) as why_not, j.campus = any (sp.blocked_campuses) as kept_away,
        case when j.campus = any (sp.blocked_campuses) then sp.blocked_why -> j.campus::text ->> 'why' end as kept_away_why
$x$);
end $do$;

-- ---------------------------------------------------------------- the days a substitute is paid for
-- A weekday, unless the school calendar has it as a holiday or a closure. A staff day counts: a custodian's or an office job runs then.
create function _sub_day_counts(p_day date, p_campus uuid) returns boolean language sql stable security definer set search_path = public as $$
  select extract(isodow from p_day) < 6 and coalesce(calendar_day_kind(p_day, p_campus), 'instruction') not in ('holiday', 'closure') $$;
-- What one job came to so far: the days the office confirmed as they were confirmed, and the rest at the job's rate.
create function _sub_job_worked(j sub_jobs, out days int, out amount numeric) language sql stable security definer set search_path = public as $$
  select count(*)::int, coalesce(sum(case when c.id is null then j.pay_rate else c.amount end), 0)
    from generate_series(j.starts, least(j.ends, (now() at time zone _tz())::date), interval '1 day') d
    left join sub_days c on c.job = j.id and c.day = d::date and c.undone_at is null
   where case when c.id is null then _sub_day_counts(d::date, j.campus) else c.worked and c.sub = j.assigned_sub end $$;
create or replace function _sub_days_waiting() returns table(job uuid, job_no text, day date, sub uuid, title text, campus uuid, portion text, rate numeric)
language sql stable security definer set search_path = public as $$
  with me as materialized (select current_person_id() is not null and has_capability(current_person_id(), 'hr.sub.manage') as everywhere, (now() at time zone _tz())::date as today,
                                  case when has_capability(current_person_id(), 'campus.sub.fill') then campus_scope(current_person_id()) else '{}' end as campuses)
  select j.id, j.job_no, d::date, j.assigned_sub, j.title, j.campus, case when j.portion = 'Full day' then 'Full day' else 'Half day' end, j.pay_rate
    from me join sub_jobs j on me.everywhere or j.campus = any (me.campuses)
    cross join lateral generate_series(greatest(j.starts, me.today - 365), least(j.ends, me.today), interval '1 day') d
   where j.status = 'Filled' and j.assigned_sub is not null and j.ends >= me.today - 365 and _sub_day_counts(d::date, j.campus)
     and not exists (select 1 from sub_days x where x.job = j.id and x.day = d::date and x.undone_at is null)
$$;
do $do$ begin
  perform pg_temp.swap('my_sub_home(date)', $x$        'pay', x.pay_rate, 'days', (select count(*) from generate_series(x.starts, x.ends, interval '1 day') d where extract(isodow from d) between 1 and 5)) order by x.starts desc), '[]')
      from sub_jobs x where$x$, $x$        'pay', x.pay_rate, 'days', w.days, 'amount', w.amount) order by x.starts desc), '[]')
      from sub_jobs x cross join lateral _sub_job_worked(x) w where$x$);
  perform pg_temp.swap('my_sub_home(date)', $x$(select coalesce(sum(x.pay_rate * (select count(*) from generate_series(x.starts, x.ends, interval '1 day') d where extract(isodow from d) between 1 and 5)), 0)
      from sub_jobs x where x.assigned_sub = me and x.status = 'Filled' and x.ends < today and x.starts >= sy)$x$,
    $x$(select coalesce(sum(w.amount), 0) from sub_jobs x cross join lateral _sub_job_worked(x) w where x.assigned_sub = me and x.status = 'Filled' and x.starts < today and x.starts >= sy)$x$);
  perform pg_temp.swap('my_sub_home(date)', $x$  return jsonb_build_object('allowed', true,
    'profile'$x$, $x$  return jsonb_build_object('allowed', true, 'hold', _sub_hold(me, today),
    'profile'$x$);
end $do$;

-- ---------------------------------------------------------------- training: who owes what
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'hr_training_new_hire_days', '30', 'A district choice.', 'Human Resources', 'Days a new hire has to finish required training',
       'Counted from the first day of work. If everyone''s own date is later, that date stands.', 'number', 'department:human_resources', 0, 365 from organizations o on conflict do nothing;
-- One person's required training, or everyone's: staff who haven't left, and active substitutes.
create function _training_rows(p_person uuid default null) returns table(person uuid, name text, job text, email text, id text, title text, basis text, renews text, due date, completed_on date, source text, status text)
language sql stable security definer set search_path = public as $$
  with t as materialized (select (now() at time zone _tz())::date as d, hr_setting_int('hr_training_new_hire_days', 30) as new_days),
  y as materialized (select t.*, extract(year from d)::int - case when extract(month from d) < 8 then 1 else 0 end as sy from t),
  who as materialized (
    select p.id, p.full_name, p.title, p.email, h.hire_date, coalesce(h.pay_type = 'Hourly', false) as hourly, campus_of(p.id) is not null as camp,
           ('Teacher' = any (campus_roles(p.id)) or exists (select 1 from position_assignments x join positions q on q.id = x.position where x.person = p.id and x.ends is null and q.title ~* 'teacher')) as teacher
      from people p left join hr_employees h on h.person = p.id
     where case when p_person is not null then p.id = p_person
                else p.active and (h.status <> 'Terminated' or exists (select 1 from sub_profiles s where s.person = p.id and s.status = 'Active')) end)
  select w.id, w.full_name, w.title, w.email, r.id, r.title, r.basis, r.renews, dd.due, last.completed_on, last.source,
         case when dn.done then 'Complete' when dd.due < y.d then 'Overdue' when dd.due <= y.d + 30 then 'Due soon' else 'To do' end
    from y cross join who w
    join training_requirements r on r.active and (r.audience = 'All staff' or (r.audience = 'Campus staff' and w.camp) or (r.audience = 'Teachers' and w.teacher) or (r.audience = 'Hourly' and w.hourly))
    left join lateral (select x.completed_on, x.source from training_records x where x.person = w.id and x.requirement = r.id order by x.completed_on desc limit 1) last on true
    -- everyone's date, or for someone new the first day and the days a new hire has, whichever is later
    cross join lateral (select greatest(make_date(y.sy + case when coalesce(r.due_month, 10) >= 8 then 0 else 1 end, coalesce(r.due_month, 10), least(coalesce(r.due_day, 1), 28)), w.hire_date + y.new_days) as due) dd
    cross join lateral (select coalesce(case r.renews when 'Once' then last.completed_on is not null
                                             when 'Every 2 years' then last.completed_on >= make_date(y.sy - 1, 8, 1)
                                             else last.completed_on >= make_date(y.sy, 8, 1) end, false) as done) dn
$$;
create or replace function my_training() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'title', t.title, 'basis', t.basis, 'renews', t.renews, 'due', t.due, 'completed_on', t.completed_on, 'source', t.source, 'status', t.status)
                            order by t.status = 'Complete', t.due), '[]') from _training_rows(current_person_id()) t where current_person_id() is not null $$;

-- The sheet for another training program lists what is due, not the staff
insert into feeds (feed, app_id, department, title, gate, api, private, sql_, sort) values
  ('training_due', 'hr', 'human_resources', 'Required training still due', 'office', 'never', '{"name": "who", "email": "contact"}',
   'select t.name, t.email, t.job as title, t.title as training, t.id as training_id, t.due, t.status, t.renews from _training_rows() t where t.status <> ''Complete'' order by t.due, 1, 4', 54);
update setup_edges set feed = 'training_due' where feed = 'staff' and app_id = 'hr' and goes_out = 'Training still due';

do $do$ begin
  perform pg_temp.swap('record_training(uuid,text,date,text,text)', $x$  if p_completed_on > current_date$x$,
    $x$  if p_completed_on is null then return jsonb_build_object('allowed', false, 'reason', 'Enter the day they finished it.'); end if;
  if not exists (select 1 from people where id = p_person) then return jsonb_build_object('allowed', false, 'reason', 'Choose the person who finished it.'); end if;
  if p_completed_on > current_date$x$);
  -- a new requirement made on the screen gets its id from its title
  perform pg_temp.swap('save_training_requirement(text,text,text,text,integer,integer,text,boolean)', $x$  if p_id !~ $x$, $x$  if nullif(trim(p_title), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Name the training.'); end if;
  if p_due_month not between 1 and 12 or p_due_day not between 1 and 31 then return jsonb_build_object('allowed', false, 'reason', 'The due date is a month and a day from 1 to 31.'); end if;
  if p_id is null then
    p_id := 'T-' || coalesce(nullif(trim(both '-' from left(lower(regexp_replace(p_title, '[^A-Za-z0-9]+', '-', 'g')), 30)), ''), 'training');
    if exists (select 1 from training_requirements where id = p_id) then p_id := p_id || '-' || left(md5(clock_timestamp()::text), 5); end if;
  end if;
  if p_id !~ $x$);
end $do$;

-- Who hasn't started a course that counts for a required training they still owe
create or replace function staff_course_people(p_id uuid, p_find text default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not _hr_at_least(1) then return jsonb_build_object('allowed', false, 'reason', 'Staff courses are kept by Human Resources.'); end if;
  return (with latest as (select distinct on (t.person) t.person, t.finished_at, t.started_at, t.passed, t.score from staff_course_tries t where t.course = p_id order by t.person, t.passed is true desc, t.started_at desc),
    every_ as (select l.*, false as waiting from latest l
      union all select r.person, null, null, null, null, true from staff_courses c join _training_rows() r on r.id = c.requirement and r.status <> 'Complete'
        where c.id = p_id and c.status = 'Open' and not exists (select 1 from latest l where l.person = r.person)),
    named as (select l.*, p.full_name, p.title job from every_ l join people p on p.id = l.person where coalesce(trim(p_find), '') = '' or p.full_name ilike '%' || replace(replace(trim(p_find), '%', ''), '_', '') || '%'),
    page as (select * from named order by passed is true, waiting desc, full_name limit 200)              -- who still has to finish comes first
    select jsonb_build_object('allowed', true, 'title', (select title from staff_courses where id = p_id), 'total', (select count(*) from named), 'not_started', (select count(*) from named where waiting),
      'people', (select coalesce(jsonb_agg(jsonb_build_object('person', g.person, 'name', g.full_name, 'title', g.job, 'status', case when g.waiting then 'Not started' when g.finished_at is null then 'Taking it' when g.passed then 'Finished' else 'Below the pass mark' end,
        'on', coalesce(g.finished_at, g.started_at), 'score', g.score, 'tries', (select count(*) from staff_course_tries x where x.course = p_id and x.person = g.person)) order by g.passed is true, g.waiting desc, g.full_name), '[]') from page g)));
end $$;

-- The screen: who still owes what, recording a finish, and the requirements themselves. Ref: one requirement's id.
create function people_required_training_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare may boolean := _hr_at_least(1); sets boolean := _hr_at_least(2); ref text := p_args ->> 'ref'; q text := nullif(lower(trim(coalesce(p_args ->> 'q', ''))), ''); today date := (now() at time zone _tz())::date;
  req training_requirements; rows_ jsonb; owes jsonb; reqs jsonb; c record; mo jsonb; fields jsonb;
begin
  if not _hr_sees() then return null; end if;
  if ref is not null then select * into req from training_requirements where id = ref; if req.id is null then return null; end if; end if;
  select jsonb_agg(to_jsonb(t)) into rows_ from _training_rows() t where ref is null or t.id = ref;
  select count(distinct x ->> 'person') filter (where x ->> 'status' = 'Overdue') late, count(distinct x ->> 'person') filter (where x ->> 'status' = 'Due soon') soon,
         count(*) filter (where x ->> 'status' = 'Complete') done, count(*) n, count(*) filter (where x ->> 'status' <> 'Complete') owed into c from jsonb_array_elements(coalesce(rows_, '[]')) x;
  select jsonb_agg(_gc_row(jsonb_build_object('id', (x ->> 'person') || '|' || (x ->> 'id'), 'title', _hire_strip(x ->> 'name'), 'detail', concat_ws(' · ', x ->> 'job', x ->> 'title'),
      'value', case when x ->> 'status' = 'Complete' then 'Done ' || _gc_day((x ->> 'completed_on')::date) else 'Due ' || _gc_day((x ->> 'due')::date) end,
      'status', x ->> 'status', 'tone', case x ->> 'status' when 'Overdue' then 'bad' when 'Due soon' then 'warn' when 'Complete' then 'ok' end,
      'actions', case when may then jsonb_build_array(_gc_a('done', 'Record a finish', 'record_training', jsonb_build_object('p_person', x ->> 'person', 'p_requirement', x ->> 'id'),
        jsonb_build_array(_gc_f('p_completed_on', 'Day they finished', 'date', true, today::text), _gc_f('p_source', 'Where they took it, or who provided it', 'text', true)), '{"done":"Recorded."}')) end)) order by o) into owes
    from (select x, row_number() over (order by x ->> 'status' = 'Complete', x ->> 'due', x ->> 'name') o from jsonb_array_elements(coalesce(rows_, '[]')) x
           where case when q is null then x ->> 'status' <> 'Complete' else lower(x ->> 'name') like '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%' end order by 2 limit 100) z;
  mo := (select jsonb_agg(jsonb_build_object('value', m::text, 'label', to_char(make_date(2026, m, 1), 'FMMonth')) order by m) from generate_series(1, 12) m);
  fields := jsonb_build_array(_gc_f('p_title', 'Training', 'text', true), _gc_f('p_basis', 'What requires it', 'text', false, null, '{"help":"The law or the district policy. Leave it empty if you haven''t read it."}'),
    _gc_f('p_audience', 'Who takes it', 'choice', true, 'All staff', jsonb_build_object('options', _gc_words(array['All staff', 'Campus staff', 'Teachers', 'Hourly']))),
    _gc_f('p_renews', 'How often', 'choice', true, 'Yearly', jsonb_build_object('options', _gc_words(array['Yearly', 'Once', 'Every 2 years']))),
    _gc_f('p_due_month', 'Due month', 'choice', true, '10', jsonb_build_object('as', 'int', 'options', mo)), _gc_f('p_due_day', 'Due day', 'number', true, '1', '{"as":"int"}'));
  select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', r.title, 'detail', concat_ws(' · ', r.audience, r.renews, 'Due ' || to_char(make_date(2026, coalesce(r.due_month, 10), least(coalesce(r.due_day, 1), 28)), 'FMMonth FMDD')),
      'value', case when r.active then format('%s of %s done', s.done, s.n) end, 'status', case when not r.active then 'Not asked for now' end, 'open', case when r.active then jsonb_build_object('screen', 'Required training', 'ref', r.id) end,
      'facts', jsonb_build_array(jsonb_build_array('What requires it', r.basis)),
      'actions', case when sets then jsonb_build_array(_gc_a('edit', 'Change it', 'save_training_requirement', jsonb_build_object('p_id', r.id),
        (select jsonb_agg(case f ->> 'name' when 'p_title' then f || jsonb_build_object('value', r.title) when 'p_basis' then jsonb_strip_nulls(f || jsonb_build_object('value', r.basis)) when 'p_audience' then f || jsonb_build_object('value', r.audience)
            when 'p_renews' then f || jsonb_build_object('value', r.renews) when 'p_due_month' then f || jsonb_build_object('value', coalesce(r.due_month, 10)::text) else f || jsonb_build_object('value', coalesce(r.due_day, 1)::text) end order by o) from jsonb_array_elements(fields) with ordinality z(f, o))
          || jsonb_build_array(_gc_f('p_active', 'Ask for it now?', 'yesno', true, case when r.active then 'Yes' else 'No' end, '{"as":"bool"}')), '{"done":"Saved."}')) end)) order by r.active desc, r.sort, r.title) into reqs
    from training_requirements r left join lateral (select count(*) n, count(*) filter (where x ->> 'status' = 'Complete') done from jsonb_array_elements(coalesce(rows_, '[]')) x where x ->> 'id' = r.id) s on true
   where ref is null;
  return _gc_strip(jsonb_build_object('title', req.title, 'intro', case when ref is null then 'Who still owes a required training, and the trainings themselves. Finishing a staff course that counts for one clears it here.' else concat_ws(' · ', req.audience, req.renews, req.basis) end, 'private', true,
    'back', case when ref is not null then jsonb_build_object('screen', 'Required training', 'label', 'All required training') end,
    'search', jsonb_build_object('prompt', 'Find a person, finished or not', 'q', p_args ->> 'q'),
    'tiles', jsonb_build_array(_gc_tile('People overdue', _sc_int(c.late), case when c.late > 0 then 'bad' end), _gc_tile('Due in 30 days', _sc_int(c.soon), case when c.soon > 0 then 'warn' end),
      _gc_tile('Done', case when c.n > 0 then round(100.0 * c.done / c.n) || '%' else 'Nothing asked for' end, null, format('%s of %s', _sc_int(c.done), _sc_int(c.n)))),
    'actions', case when sets and ref is null then jsonb_build_array(_gc_a('new', 'Add a required training', 'save_training_requirement', '{"p_id":null,"p_active":true}', fields, '{"done":"Added. It shows on the page of everyone it is for.","style":"primary"}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec(case when q is null then 'Still to finish' else 'People who match' end, owes, case when q is null then 'Nobody owes any training.' else 'Nobody by that name is on the list.' end,
        jsonb_build_object('footer', concat_ws(' ', case when q is null and c.owed > 100 then format('The first 100 of %s, earliest due date first. Find anyone else by name.', _sc_int(c.owed)) end,
          format('Someone new has %s days from the first day, or until everyone''s date if that is later.', hr_setting_int('hr_training_new_hire_days', 30))))))
      || case when ref is null then jsonb_build_array(_gc_sec('Required trainings', reqs, 'No training is asked for yet.')) else '[]'::jsonb end));
end $$;
select _register_provider('screen', 'people.required_training', 'people', 'people_required_training_screen(jsonb)', 'hr/Required training');
insert into app_menu_screens (stack, screen, needs) values
  ('hr', 'Required training', array[]::text[]);
select _register_app_screen('hr', 'Required training', 'Human Resources', 'Required training', 'checklist', '_app_menu_may(text,text)', 56);

revoke all on function _offer_pay(numeric, text), _send_offer(uuid, jsonb), _hire_checks(uuid, date), _sub_hold(uuid, date), _sub_day_counts(date, uuid), _sub_job_worked(sub_jobs), _sub_days_waiting(), _training_rows(uuid),
  my_training(), people_required_training_screen(jsonb), staff_course_people(uuid, text), make_offer(uuid, numeric, date, date, text, text), hire_applicant(uuid, date, text, text, text, text, text[], boolean), sub_keep_away(uuid, uuid, boolean, text) from public, anon, authenticated;
grant execute on function my_training(), staff_course_people(uuid, text), make_offer(uuid, numeric, date, date, text, text), hire_applicant(uuid, date, text, text, text, text, text[], boolean), sub_keep_away(uuid, uuid, boolean, text) to authenticated;
select _hand_functions_to_app();
