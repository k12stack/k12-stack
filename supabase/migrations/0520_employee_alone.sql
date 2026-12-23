-- 0520: the Employee Stack, used by itself (work order 2026-12-23, start a district; findings in alone/campus.json).
--
-- What was wrong, each seen in a district with only the Employee Stack on: leave, balances, substitutes, required training
-- and work calendars are kept under the authority of the Human Resources office, and that office exists only with the Human
-- Resource Stack. So nobody could load a calendar, nobody could ask for a day off, and nobody could add a substitute.
--
-- What is built: while Human Resource is off, and only then, one permission ("Set up leave, substitutes and calendars") lets
-- the Director of the Employee Stack, or anyone the System Architect names in Core > Access, do those few things and nothing
-- else. It opens no pay rate, pay stub, contract, certificate, discipline or hiring record, and it ends the moment the Human
-- Resource Stack is turned on. Nobody uses it on their own leave.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'employee alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------- 1. the permission, alive only while Human Resource is off ----------
create function _desk_on() returns boolean language sql stable security definer set search_path = public as $$
  select _stack_on('employee') and not _stack_on('people')
$$;
comment on function _desk_on() is 'The Employee Stack keeps its own calendars, balances, substitutes and training: it is on, and Human Resource is off (0520).';

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
  ('campus.desk.manage', 'campus', 'Set up', 'Set up leave, substitutes and calendars',
   'Load work calendars, positions, leave balances, substitutes and required training, and set the rules for them. It works only while the Human Resource Stack is off. It never opens pay, contracts, certificates or discipline.', true, 50)
on conflict (key) do nothing;
-- Whoever runs the stack has it: the same Directors who already manage the campus team's access
insert into role_capabilities (org_id, base, capability)
  select org_id, 'Director', 'campus.desk.manage' from role_capabilities where base = 'Director' and capability = 'campus.team.manage'
on conflict do nothing;

do $do$ begin
  perform pg_temp.swap('_campus_setup(uuid)', $x$('Director', 'hr.absence.settings')) x(base, cap)$x$, $x$('Director', 'hr.absence.settings'), ('Director', 'campus.desk.manage')) x(base, cap)$x$);
  -- Off with Human Resource on; and with it off, whoever has it manages the substitute pool HR would have managed
  perform pg_temp.swap('_has_capability_now(uuid,text)', $x$  if app is null or p_person is null then return false; end if;$x$, $x$  if app is null or p_person is null then return false; end if;
  if p_cap = 'campus.desk.manage' and not _desk_on() then return false; end if;
  if p_cap = 'hr.sub.manage' and _desk_on() then return _has_capability_now(p_person, 'campus.desk.manage'); end if;$x$);
end $do$;
-- What a person may do changes with the stacks that are on, so a stack turned on or off is seen at once (0353)
create trigger a_who_changed after insert or update or delete or truncate on org_stacks for each statement execute function _who_changed();
alter table org_stacks enable always trigger a_who_changed;

-- The only Human Resources decisions it stands in for. Approving leave is not one: supervisors and campus leaders do that.
create function _desk_does(p_action text) returns boolean language sql stable security definer set search_path = public as $$
  select p_action = any (array['people.calendar.save', 'people.position.save', 'people.employee.place', 'people.leave.grant', 'people.leave.adjust', 'people.absence.enter'])
     and _desk_on()
$$;
create function _desk_may(p_person uuid default null) returns boolean language sql stable security definer set search_path = public as $$
  select _desk_on() and has_capability(coalesce(p_person, current_person_id()), 'campus.desk.manage')
$$;

do $do$ begin
  perform pg_temp.swap('check_authority(uuid,text,text,numeric,uuid[])', $x$  if not exists (select 1 from authority_rules where action = p_action) then$x$,
$x$  if p_department = 'human_resources' and _desk_does(p_action) and _desk_may(p_person) then return null; end if;   -- 0520: Human Resource is off
  if not exists (select 1 from authority_rules where action = p_action) then$x$);
  -- Placing a person already on staff in their position is not hiring, and here nothing about hiring is kept or asked for
  perform pg_temp.swap('load_employee(text,date,text,text,text,text)', $x$  a := authorize('people.employee.hire', 'human_resources', null, array_remove(array[who.id], null));$x$,
$x$  a := authorize(case when _desk_does('people.employee.place') and _desk_may() then 'people.employee.place' else 'people.employee.hire' end, 'human_resources', null, array_remove(array[who.id], null));$x$);
  perform pg_temp.swap('load_employee(text,date,text,text,text,text)', $x$  if not exists (select 1 from background_checks b$x$, $x$  if not _desk_on() and not exists (select 1 from background_checks b$x$);
  perform pg_temp.swap('record_training(uuid,text,date,text,text)', $x$if not _hr_at_least(1) then$x$, $x$if not _hr_at_least(1) and not _desk_may() then$x$);
  perform pg_temp.swap('save_training_requirement(text,text,text,text,int,int,text,boolean)', $x$if not _hr_at_least(2) then$x$, $x$if not _hr_at_least(2) and not _desk_may() then$x$);
end $do$;

-- ---------- 2. the rules for leave and substitutes: one group of settings, shown by both stacks ----------
update settings set category = 'Leave and substitutes' where key like 'subs\_%' or key in ('hr_leave_default_order', 'hr_leave_round_to');
insert into app_stack_settings (stack, category) values
  ('hr', 'Leave and substitutes'),
  ('campus', 'Leave and substitutes');
do $do$ begin
  perform pg_temp.swap('setting_problem(text)', $x$    work := split_part(s.owner, ':', 2);$x$, $x$    work := split_part(s.owner, ':', 2);
    if work = 'human_resources' and s.category = 'Leave and substitutes' and _desk_on() then   -- 0520: Human Resource is off
      return case when not _desk_may() then 'Only the Director of the Employee Stack, or someone the System Architect names, changes this.' end; end if;$x$);
  perform pg_temp.swap('my_stack_settings(text)', $x$                         when s.owner like 'department:%' then$x$, $x$                         when s.owner = 'department:human_resources' and s.category = 'Leave and substitutes' and _desk_on() then 'Director of the Employee Stack'
                         when s.owner like 'department:%' then$x$);
end $do$;

-- Settings and Import in the Employee Stack, for whoever may use them. Both are the screens every stack shares.
insert into app_shared_screens (stack, screen, area, needs, sort) values
  ('campus', 'Settings', 'Employee', array['campus.desk.manage']::text[], 900),
  ('campus', 'Import', 'Employee', array['campus.desk.manage']::text[], 910);
-- With Human Resource on, its own Settings and Import are the place, so these two stay away, for the superintendent too
do $do$ begin
  perform pg_temp.swap('_app_shared_may(text,text)', $x$  parts := coalesce(stack_parts(p_stack), '[]');$x$, $x$  if p_stack = 'campus' and p_screen in ('Settings', 'Import') and not _desk_on() then return false; end if;
  parts := coalesce(stack_parts(p_stack), '[]');$x$);
end $do$;
select _register_app_screen('campus', 'Settings', 'Employee', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('campus', 'Import', 'Employee', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);

-- ---------- 3. leave that works on the first day ----------
do $do$ begin
  perform pg_temp.swap('_hr_absence_plan(uuid,text,date,date,numeric,text[],uuid)', $x$'This person has no work calendar. Hire them into a position with a calendar first.'$x$,
$x$'No work calendar is set for this person for that date, so the days can''t be counted. Load the Work calendars sheet, then put the calendar''s code on their position with the Positions sheet.'$x$);
  -- Whoever may enter or approve an absence is charged against the real balance. leave_balance() answers nothing to someone
  -- who may not look at the balance (a principal who is not the person's supervisor), and nothing was read as zero: the days
  -- were counted as unpaid. The balance itself is still shown only to the person, their supervisor and HR.
  perform pg_temp.swap('_hr_absence_plan(uuid,text,date,date,numeric,text[],uuid)', $x$      bal := leave_balance(p_person, k) - $x$, $x$      bal := _leave_balance_now(p_person, k) - $x$);
end $do$;
create function _leave_balance_now(p_person uuid, p_leave_type text) returns numeric language sql stable security definer set search_path = public as $$
  select case when p_leave_type = 'COMP' then trunc(greatest(_comp_balance(p_person), 0) / _hr_hours_per_day(p_person, current_date), 2)
              else (select coalesce(sum(days), 0) from leave_ledger where person = p_person and leave_type = p_leave_type) end
$$;

-- A substitute's day is confirmed even when another program does the paying: with no payroll here there is no account to ask for
do $do$ begin
  perform pg_temp.swap('confirm_sub_day(uuid,date,boolean,text,text)', $x$  if acct is null then return refuse('student.sub.confirm', 'There is no account to charge. HR chooses the substitute account in Human Resources settings.', j.job_no); end if;$x$,
$x$  if acct is null and _stack_on('payroll') then return refuse('student.sub.confirm', 'There is no account to charge. Choose the substitute account in Settings, under Leave and substitutes.', j.job_no); end if;$x$);
  perform pg_temp.swap('confirm_sub_day(uuid,date,boolean,text,text)', $x$There is no substitute pay rate for %s jobs. HR sets it in Human Resources settings.$x$, $x$There is no substitute pay rate for %s jobs. Set it in Settings, under Leave and substitutes.$x$);
  perform pg_temp.swap('confirm_sub_day(uuid,date,boolean,text,text)', $x$jsonb_build_array(jsonb_build_object('account', acct, 'percent', 100))$x$, $x$case when acct is null then '[]'::jsonb else jsonb_build_array(jsonb_build_object('account', acct, 'percent', 100)) end$x$);
end $do$;

-- ---------- 4. the Substitutes sheet in a district with Human Resource and not the Employee Stack ----------
-- The substitute's sign-in role belongs to a department that comes with the Employee Stack. Without it the person and their
-- details are kept, and the role is given the day that stack is turned on.
do $do$ begin
  perform pg_temp.swap('save_substitute(text,text,text,text[],boolean,text,date,text,text)', $x$  insert into role_assignments (person_id, department_id, role, starts) values (pid, 'campus_services', 'Substitute', current_date)
    on conflict (person_id, department_id) do nothing;$x$, $x$  if exists (select 1 from org_units where id = 'campus_services') and exists (select 1 from roles where name = 'Substitute') then
    insert into role_assignments (person_id, department_id, role, starts) values (pid, 'campus_services', 'Substitute', current_date)
      on conflict (person_id, department_id) do nothing; end if;$x$);
end $do$;
-- A substitute who signed in before anyone added them is joined to that sign-in, the way Staff and accounts does it
do $do$ begin
  perform pg_temp.swap('save_substitute(text,text,text,text[],boolean,text,date,text,text)', $x$insert into people (full_name, title, level, active, email, employee_id) values (trim(p_full_name), 'Substitute', 1, true, em, nullif(trim(p_employee_id), ''))$x$,
    $x$insert into people (full_name, title, level, active, email, employee_id, auth_user_id) values (trim(p_full_name), 'Substitute', 1, true, em, nullif(trim(p_employee_id), ''), auth_user_for_email(em))$x$);
end $do$;
create function _subs_on_stack() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.stack_id = 'employee' and coalesce(current_setting('k12.cloning', true), '') <> 'on' then
    insert into role_assignments (org_id, person_id, department_id, role, starts)
      select new.org_id, s.person, 'campus_services', 'Substitute', current_date from sub_profiles s
       where s.org_id = new.org_id and exists (select 1 from org_units u where u.org_id = new.org_id and u.id = 'campus_services')
         and exists (select 1 from roles r where r.org_id = new.org_id and r.name = 'Substitute')
      on conflict (person_id, department_id) do nothing;
  end if;
  return new;
end $$;
-- After campus_on_stack, which gives a district the Substitute role (triggers run in name order)
create trigger subs_on_stack after insert on org_stacks for each row execute function _subs_on_stack();

-- ---------- 5. two new sheets ----------
create function _dates_from(p_text text, p_what text) returns date[] language plpgsql immutable set search_path = public as $$
declare t text; out_ date[] := '{}'; m text[];
begin
  foreach t in array regexp_split_to_array(trim(coalesce(p_text, '')), '[\s,;|]+') loop
    continue when t = '';
    m := regexp_match(t, '^(\d{4}-\d{2}-\d{2})(?:\.\.(\d{4}-\d{2}-\d{2}))?$');
    if m is null then raise exception '% are dates like 2026-09-07, or a range like 2026-12-21..2027-01-01. This one can''t be read: %', p_what, t; end if;
    if coalesce(m[2]::date, m[1]::date) - m[1]::date not between 0 and 120 then raise exception '% has a range that ends before it starts, or runs over 120 days: %', p_what, t; end if;
    out_ := out_ || array(select g::date from generate_series(m[1]::date, coalesce(m[2]::date, m[1]::date), interval '1 day') g);
  end loop;
  return out_;
end $$;

create function _load_calendar(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare res jsonb;
begin
  res := _ok(save_work_calendar(_cell(r, 'calendar_code'), _cell(r, 'school_year'), _cell(r, 'name'), _cell(r, 'first_day')::date, _cell(r, 'last_day')::date,
    _dates_from(_cell(r, 'holidays'), 'Holidays'), _cell(r, 'first_pay_date')::date, nullif(_dates_from(_cell(r, 'pay_dates'), 'Pay dates'), '{}'), coalesce(_cell(r, 'pay_frequency'), 'Semimonthly')));
  return format('Calendar %s, %s: %s workdays', _cell(r, 'calendar_code'), _cell(r, 'school_year'), res ->> 'contract_days');
end $$;

-- An absence the old program already has. It arrives as a request, and the person's supervisor or campus leader still approves
-- it. With a substitute named, that person is booked and nobody else is messaged.
create function _load_absence(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare who uuid := _hr_person(_cell(r, 'employee_id')); lt text; sub_ uuid; res jsonb; s date := _cell(r, 'starts')::date;
begin
  if current_person_id() is null or (check_authority(current_person_id(), 'people.absence.enter', 'human_resources') is not null and not campus_may('campus.absence.enter', who)) then
    raise exception 'You can''t enter absences for this person.'; end if;
  if s is null or s < (now() at time zone _tz())::date then raise exception 'This sheet is for days still to come. Leave already taken belongs in the balances.'; end if;
  perform _hr_ensure_leave_types();
  select id into lt from leave_types where active and (id = upper(_cell(r, 'leave_type')) or lower(name) = lower(_cell(r, 'leave_type'))) limit 1;
  if lt is null then raise exception 'There is no leave type "%". Use one of: %', _cell(r, 'leave_type'), (select string_agg(id || ' (' || name || ')', ', ' order by sort) from leave_types where active); end if;
  if _cell(r, 'substitute_email') is not null then
    select p.person into sub_ from sub_profiles p join people x on x.id = p.person where lower(coalesce(p.email, x.email)) = lower(_cell(r, 'substitute_email')) limit 1;
    if sub_ is null then raise exception 'There is no substitute with the email %. Load Substitutes first.', _cell(r, 'substitute_email'); end if;
  end if;
  if exists (select 1 from absences a where a.person = who and a.starts = s and a.ends = coalesce(_cell(r, 'ends')::date, s) and a.status in ('Requested', 'Approved')) then return 'Already on file'; end if;
  res := _ok(campus_request_absence(who, lt, s, _cell(r, 'ends')::date, coalesce(_cell(r, 'portion'), 'Full day'), _cell(r, 'note'),
                                    sub_ is not null or coalesce(_yes(r, 'needs_sub'), false), null, sub_, null));
  return format('%s, %s: waiting for approval%s', _cell(r, 'employee_id'), s, case when res #>> '{sub_job,status}' = 'Filled' then ', substitute booked' when res #>> '{sub_job,job_no}' is not null then ', substitute job posted' else '' end);
end $$;

do $do$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  case p_kind
  when 'employees' then$x$, $x$  case p_kind
  when 'work_calendars' then return _load_calendar(r);
  when 'absences_booked' then return _load_absence(r);
  when 'employees' then$x$);
end $do$;
-- sheets: work_calendars absences_booked
insert into import_kinds (kind, title, description, who, columns, sort, in_pieces) values
  ('work_calendars', 'Work calendars', 'The days each group of staff works, and the days they are paid. Nobody can ask for a day off until their position has a calendar. Load this first, then put the code on each position. Saturdays and Sundays are never workdays. Loading the same code and year again replaces it.', 'Human Resources (Manager and above), or the Employee Stack''s Director when Human Resources is off', '[{"name": "calendar_code", "required": true, "type": "text", "help": "A short code: letters, digits, - or _.", "example": "187"}, {"name": "school_year", "required": true, "type": "YYYY-YYYY", "help": "", "example": "2026-2027"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Teachers, 187 days"}, {"name": "first_day", "required": true, "type": "date YYYY-MM-DD", "help": "The first day this group works.", "example": "2026-08-05"}, {"name": "last_day", "required": true, "type": "date YYYY-MM-DD", "help": "The last day this group works.", "example": "2027-05-28"}, {"name": "holidays", "required": false, "type": "dates", "help": "Weekdays off, with a space between them. Use two dots for a run of days.", "example": "2026-09-07 2026-11-23..2026-11-27 2026-12-21..2027-01-01"}, {"name": "pay_frequency", "required": false, "type": "Semimonthly | Monthly | Biweekly", "help": "Blank means Semimonthly.", "example": "Semimonthly"}, {"name": "first_pay_date", "required": false, "type": "date YYYY-MM-DD", "help": "Blank means the first usual payday after the first day.", "example": "2026-08-31"}, {"name": "pay_dates", "required": false, "type": "dates", "help": "Only if your paydays follow no pattern. List every one.", "example": ""}]'::jsonb, 96, true),
  ('absences_booked', 'Absences already booked', 'Days off your present program already has for days still to come. Each one arrives as a request, and the person''s supervisor approves it here. Name the substitute if one is booked: nobody else is asked. Load Substitutes and Leave balances first.', 'Human Resources (Clerk and above), or the Employee Stack''s Director when Human Resources is off', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id, as on Staff and accounts.", "example": "E10442"}, {"name": "leave_type", "required": true, "type": "leave type", "help": "The code or the name, like LSL or Local sick leave.", "example": "LSL"}, {"name": "starts", "required": true, "type": "date YYYY-MM-DD", "help": "Today or later.", "example": "2027-02-11"}, {"name": "ends", "required": false, "type": "date YYYY-MM-DD", "help": "Blank means one day.", "example": "2027-02-12"}, {"name": "portion", "required": false, "type": "Full day | Morning | Afternoon", "help": "Blank means Full day.", "example": "Full day"}, {"name": "needs_sub", "required": false, "type": "yes | no", "help": "With yes and no substitute named, the job goes out to substitutes when it loads.", "example": "yes"}, {"name": "substitute_email", "required": false, "type": "email", "help": "The substitute already booked.", "example": "pat.lee@example.org"}, {"name": "note", "required": false, "type": "text", "help": "For the supervisor. Never a reason that is about health.", "example": ""}]'::jsonb, 97, true)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort, in_pieces = excluded.in_pieces;
update import_kinds set who = 'Human Resources (Manager+), or the Employee Stack''s Director when Human Resources is off' where kind = 'positions';
update import_kinds set who = 'Human Resources (Manager and above), or the Employee Stack''s Director when Human Resources is off' where kind = 'employees';
update import_kinds set who = 'Human Resources (Specialist+), or the Employee Stack''s Director when Human Resources is off' where kind = 'leave_balances';
update import_kinds set who = 'Human Resources (Specialist+), or the Employee Stack''s Director when Human Resources is off' where kind = 'substitutes';
update import_kinds set who = 'Human Resources (Specialist+), or the Employee Stack''s Director when Human Resources is off' where kind = 'training_requirements';
update import_kinds set who = 'Human Resources (Clerk+), or the Employee Stack''s Director when Human Resources is off' where kind = 'training_records';
-- end sheets
insert into app_stack_imports (stack, kind) values
  ('hr', 'work_calendars'), ('hr', 'absences_booked'),
  ('campus', 'work_calendars'), ('campus', 'positions'), ('campus', 'employees'), ('campus', 'leave_balances'), ('campus', 'substitutes'),
  ('campus', 'absences_booked'), ('campus', 'training_requirements'), ('campus', 'training_records')
on conflict do nothing;

revoke all on function _desk_on(), _desk_does(text), _desk_may(uuid), _leave_balance_now(uuid, text), _subs_on_stack(), _dates_from(text, text), _load_calendar(jsonb), _load_absence(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
