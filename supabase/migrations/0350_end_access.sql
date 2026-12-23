-- 0350: End access when someone leaves (docs/work-orders/2026-12-22-end-access.md, phase 1).
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - terminate_employee changed Human Resources' status and nothing else. The person could still sign in, approve and
--     change records; no handler ever removed an account (0340 said so on Core, Stacks).
--   - a delegation from someone who had left still counted, so another person could go on approving in their name;
--   - notices, emails included, still went to them;
--   - a person with two staff records on one sign-in kept the second when the first was turned off;
--   - one status meant both "gave notice" and "gone", so a person working out their notice could not clock in and their
--     position opened the day HR typed the date;
--   - saving a person again, or loading the staff file, turned an ended account back on.
--
-- The rules now:
--   1. The notice date and the last day are two facts. Recording notice changes nothing about access, pay or the clock.
--   2. Access ends at a time, checked on every request (_access_state, asked by current_person_id and check_authority).
--      It does not wait for a job. If the hourly job stops, access still ends.
--   3. The time is the end of the last day in the district's time zone, or an earlier hour the district sets
--      (access_ends_hour). "End access now" is one step.
--   4. It ends the person: every staff record on the same sign-in. A family, student, applicant, renter or trustee
--      account on that sign-in is separate and stays.
--   5. Nothing they did is deleted, and their name stays on it.
--   6. A pause is not an ending. It stops access and nothing else: employment, pay and the position stay as they are.
--   7. Only a rehire turns an ended person on again, with none of their old roles.
-- Who may do it: whoever may record a separation today (people.employee.terminate: Manager and above in Human Resources,
-- and the chief over it), never for themselves. No authority rule changes.
-- Not here: a person's System Architect account. The authority model says nothing about HR ending one, so this file
-- leaves it on and says so on the screen. The owner decided on 2026-12-22; 0354 builds it.
-- Hand-over of open work, a Technology ticket for the Microsoft or Google account and the checklist are phase 2.

-- ------------------------------------------------------------------ what is kept
create table staff_departures (
  id           uuid primary key default gen_random_uuid(),
  person       uuid not null references people(id) on delete cascade,
  notice_date  date,
  last_day     date not null,
  ends_at      timestamptz not null,       -- when access ends; the one time every request is checked against
  reason       text,                       -- the employment reason (Resignation, Retirement and so on)
  note         text,
  how          text not null default 'Last day' check (how in ('Last day', 'Ended now', 'Before 0350')),
  status       text not null default 'Planned' check (status in ('Planned', 'Ended', 'Cancelled', 'Rehired')),
  recorded_by  uuid references people(id),
  recorded_at  timestamptz not null default now(),
  finished_at  timestamptz,                -- when the clean-up ran: roles, classes, keys and the position
  closed_by    uuid references people(id), -- who cancelled it or rehired them
  closed_at    timestamptz
);
create unique index staff_departures_open on staff_departures (person) where status in ('Planned', 'Ended');
create index staff_departures_due on staff_departures (ends_at) where status = 'Planned';

create table staff_pauses (
  id          uuid primary key default gen_random_uuid(),
  person      uuid not null references people(id) on delete cascade,
  reason      text not null,
  paused_by   uuid references people(id),
  paused_at   timestamptz not null default now(),
  resumed_by  uuid references people(id),
  resumed_at  timestamptz
);
create unique index staff_pauses_open on staff_pauses (person) where resumed_at is null;

select _org_table('staff_departures');
select _org_table('staff_pauses');
select _legal_hold_guard_on('staff_departures');
select _legal_hold_guard_on('staff_pauses');
-- A planned departure is often not announced yet, so no browser reads these tables: people_leaving() answers Human
-- Resources, and my_hr() tells the person.
revoke all on staff_departures, staff_pauses from anon, authenticated;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'access_ends_hour', '24'::jsonb,
  'District practice. NIST SP 800-53 PS-4 (a security standard, not a Texas law) says to turn off access when employment ends.',
  'Human Resources', 'Staff access ends on the last day at (hour)',
  'The hour on a person''s last day when their K12 Stack access ends, in the district''s time zone: 24 is midnight at the end of the day, 17 is 5 PM. End access now does not wait for it.',
  'number', 'department:human_resources', 12, 24
  from organizations o on conflict do nothing;

-- ------------------------------------------------------------------ the one check
-- Every staff record that shares a sign-in with this one, itself included
create function _access_records(p_person uuid) returns setof uuid
language sql stable security definer set search_path = public as $$
  select p_person
  union select b.person_id from account_hats a join account_hats b on b.auth_user_id = a.auth_user_id where a.person_id = p_person
  union select h.person_id from people p join account_hats h on h.auth_user_id = p.auth_user_id where p.id = p_person
  union select p.id from account_hats a join people p on p.auth_user_id = a.auth_user_id where a.person_id = p_person
$$;

-- Null when the person's access is on; 'ended' or 'paused' when it is not. Asked at the moment of each request, so an
-- open session stops at the set time with no job run. The System Architect's account (6) and a trustee's (0) are not
-- staff access: ending or pausing a staff record leaves them alone.
create function _access_state(p_person uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when not exists (select 1 from staff_departures where status in ('Planned', 'Ended') and ends_at <= now())
     and not exists (select 1 from staff_pauses where resumed_at is null) then null
    when coalesce((select level from people where id = p_person), 0) not between 1 and 5 then null
    when exists (select 1 from staff_departures d where d.status in ('Planned', 'Ended') and d.ends_at <= now()
                   and d.person in (select _access_records(p_person))) then 'ended'
    when exists (select 1 from staff_pauses s where s.resumed_at is null and s.person in (select _access_records(p_person))) then 'paused' end
$$;

-- The moment access ends for a last day: the end of that day, or the district's own hour, on the district's clock.
-- Worked out on the clock on the wall, so it is right in the evening and on the days the clocks change.
create function _access_end(p_last_day date) returns timestamptz
language sql stable security definer set search_path = public as $$
  select (p_last_day::timestamp + make_interval(hours => coalesce((_setting('access_ends_hour') #>> '{}')::int, 24))) at time zone _tz()
$$;
create function _access_today() returns date
language sql stable security definer set search_path = public as $$ select (now() at time zone _tz())::date $$;

-- "December 31 at midnight" or "December 31 at 5:00 PM", in the district's time zone
create function _access_said(p_ends_at timestamptz) returns text
language sql stable security definer set search_path = public as $$
  select case when l::time = '00:00' then to_char(l - interval '1 day', 'FMMonth FMDD, YYYY') || ' at midnight'
              else to_char(l, 'FMMonth FMDD, YYYY "at" FMHH12:MI AM') end
    from (select p_ends_at at time zone _tz() as l) x
$$;
revoke all on function _access_records(uuid), _access_state(uuid), _access_end(date), _access_today(), _access_said(timestamptz) from public, anon, authenticated;

-- ------------------------------------------------------------------ where the check is asked
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'end access: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

do $$ begin
  -- Who is signed in: a staff hat, a staff record, or a demo login
  perform pg_temp.swap('_current_person_id_now()', 'and _mfa_need(h.person_id) is null)', 'and _mfa_need(h.person_id) is null and _access_state(h.person_id) is null)');
  perform pg_temp.swap('_current_person_id_now()', 'and _mfa_need(id) is null', 'and _mfa_need(id) is null and _access_state(id) is null');
  perform pg_temp.swap('_current_person_id_now()', 'and p.active and p.demo and demo_mode()', 'and p.active and p.demo and demo_mode() and _access_state(p.id) is null');
  -- The second sign-in step is asked only of a person whose access is on
  perform pg_temp.swap('_mfa_my_people()', 'where p.auth_user_id = auth.uid() and p.active', 'where p.auth_user_id = auth.uid() and p.active and _access_state(p.id) is null');
  perform pg_temp.swap('_mfa_my_people()', 'and h.active and p.active', 'and h.active and p.active and _access_state(p.id) is null');
  -- Approving: the person, and anyone whose authority they borrow through a delegation
  perform pg_temp.swap('check_authority(uuid,text,text,numeric,uuid[])', 'if lvl is null then return ''You are not an active user.''; end if;',
    'if lvl is null or _access_state(p_person) is not null then return ''You are not an active user.''; end if;');
  perform pg_temp.swap('check_authority(uuid,text,text,numeric,uuid[])', 'where c.who <> all(p_creators)', 'where c.who <> all(p_creators) and (c.pref = 0 or _access_state(c.who) is null)');
  -- The time clock: a PIN or a badge
  perform pg_temp.swap('_kiosk_who(text,text,text)', 'where b.code_hash = _hr_hash(''badge'', upper(trim(p_badge)));', 'where b.code_hash = _hr_hash(''badge'', upper(trim(p_badge))) and _access_state(p.id) is null;');
  perform pg_temp.swap('_kiosk_who(text,text,text)', 'where employee_id = trim(p_employee_id) and active;', 'where employee_id = trim(p_employee_id) and active and _access_state(id) is null;');
  -- Notices: none once access has ended. While it is paused, one is kept in the app for later and nothing goes to an
  -- email address, a phone number or a device.
  perform pg_temp.swap('notify(uuid,text,jsonb,bigint)', 'if not found then return jsonb_build_object(''sent'', false, ''reason'', ''No active person''); end if;',
    'if not found or _access_state(p_person) = ''ended'' then return jsonb_build_object(''sent'', false, ''reason'', ''No active person''); end if;');
  perform pg_temp.swap('notify(uuid,text,jsonb,bigint)', 'ch := coalesce(pr.channels, t.default_channels);',
    E'ch := coalesce(pr.channels, t.default_channels);\n  if _access_state(p_person) = ''paused'' then ch := ''{inapp}''; end if;');
  perform pg_temp.swap('notify(uuid,text,jsonb,bigint)', 'if nid is not null and exists (select 1 from push_subscriptions where person = p_person) then',
    'if nid is not null and _access_state(p_person) is null and exists (select 1 from push_subscriptions where person = p_person) then');
  -- Keys and connections the server uses for a person
  perform pg_temp.swap('ai_key_for_call(uuid,uuid,text)', 'if not exists (select 1 from people where id = p_person and org_id = p_org and active) then return null; end if;',
    'if not exists (select 1 from people where id = p_person and org_id = p_org and active) or _access_state(p_person) is not null then return null; end if;');
  perform pg_temp.swap('oauth_tokens_get(uuid,uuid,text)', 'if t.person is null then', 'if t.person is null or _access_state(p_person) is not null then');
end $$;

-- What to tell someone whose staff access has ended or is paused. Only the words here: the check is above.
create function _access_message(p_person uuid) returns text
language sql stable security definer set search_path = public as $$
  select case _access_state(p_person)
    when 'paused' then 'Your staff access is paused. Contact Human Resources.'
    when 'ended' then coalesce((select 'Your staff access ended on ' || to_char(d.last_day, 'FMMonth FMDD, YYYY') || '. For pay stubs or records, contact Human Resources.'
        from staff_departures d where d.status in ('Planned', 'Ended') and d.ends_at <= now() and d.person in (select _access_records(p_person)) order by d.ends_at desc limit 1),
      'Your staff access has ended. For pay stubs or records, contact Human Resources.') end
$$;
revoke all on function _access_message(uuid) from public, anon, authenticated;

-- check_sign_in: when none of this sign-in's staff records is on, say why. If the sign-in is also a family's, a
-- student's, an applicant's, a renter's or a trustee's, it stays signed in ("staff_ended" carries the words); if not,
-- it is refused with them, and the website and the phone sign it out and show them, as they do for any refusal.
do $$ begin
  perform pg_temp.swap('check_sign_in()', $x$  if not exists (select 1 from people where auth_user_id = auth.uid() and active) then
    return jsonb_build_object('allowed', true);           -- not staff: candidates, renters, families
  end if;$x$, $x$  if not exists (select 1 from _mfa_my_people()) then
    select _access_message(x.id) into why
      from (select id, active from people where auth_user_id = auth.uid()
            union select p.id, p.active from account_hats h join people p on p.id = h.person_id where h.auth_user_id = auth.uid()) x
     where _access_state(x.id) is not null order by x.active desc limit 1;
    if why is null then return jsonb_build_object('allowed', true); end if;           -- not staff: candidates, renters, families
    if current_guardian_id() is not null or current_student_id() is not null or current_renter_org() is not null
       or exists (select 1 from candidates where auth_user_id = auth.uid()) then
      return jsonb_build_object('allowed', true, 'staff_ended', why);
    end if;
    return jsonb_build_object('allowed', false, 'reason', why, 'ended', true);
  end if;$x$);
end $$;

-- ------------------------------------------------------------------ the end of employment and of access
-- What terminate_employee used to do on the day it was typed now happens when the last day is over.
create function _finish_departure(p_id uuid) returns bigint
language plpgsql security definer set search_path = public as $$
declare d staff_departures; r record; ev bigint; who uuid; auth uuid;
begin
  select * into d from staff_departures where id = p_id and status = 'Planned' for update;
  if d.id is null then return null; end if;
  update staff_departures set status = 'Ended', finished_at = now() where id = d.id;

  if exists (select 1 from hr_employees where person = d.person and status <> 'Terminated') then
    update hr_employees set status = 'Terminated', last_day = d.last_day where person = d.person;
    ev := _publish('people.employee.terminated', jsonb_build_object('person', d.person, 'employee_id', (select employee_id from people where id = d.person),
      'last_day', d.last_day, 'reason', d.reason), null);
    if _hr_final_pay(d.person, d.last_day) is not null then
      perform _publish('people.final_pay.figured', jsonb_build_object('person', d.person) || _hr_final_pay(d.person, d.last_day), ev);
    end if;
    for r in select x.id, x.position, p.code from position_assignments x join positions p on p.id = x.position
        where x.person = d.person and x.ends is null loop
      update position_assignments set ends = greatest(d.last_day, starts) where id = r.id;
      update positions set status = 'Vacant' where id = r.position;
      perform _publish('people.position.vacated', jsonb_build_object('position', r.code, 'last_day', d.last_day), ev);
    end loop;
    update pay_rates set status = 'Withdrawn' where person = d.person and status = 'Pending';
  end if;

  -- Every staff record on the same sign-in. Roles, delegations and classes get an end date; keys and links go.
  for who in select x from _access_records(d.person) x join people p on p.id = x where p.level between 1 and 5 loop
    update people set active = false where id = who and active;
    update role_assignments set ends = least(coalesce(ends, d.last_day), d.last_day) where person_id = who and (ends is null or ends > d.last_day);
    update delegations set ends = greatest(least(ends, d.last_day), starts) where (from_person = who or to_person = who) and ends > d.last_day;
    update class_staff set ends_on = d.last_day where person = who and (ends_on is null or ends_on > d.last_day);
    update email_outbox set status = 'Skipped', error = 'Their staff access ended before it was sent.'
     where status = 'Queued' and kind like 'notification:%' and to_email = (select lower(email) from people where id = who);
    delete from sms_outbox where status = 'Queued' and kind like 'notification:%'
       and to_phone in (select sms_phone from notification_prefs where person = who and sms_phone is not null);
    delete from push_subscriptions where person = who;
    delete from time_pins where person = who;
    delete from time_badges where person = who;
    delete from ai_personal_keys where person = who;
    delete from connection_tokens where person = who;
    delete from connection_oauth_states where person = who;
    update release_keys set removed_at = now() where person = who and removed_at is null;
    auth := coalesce(auth, (select auth_user_id from people where id = who), (select auth_user_id from account_hats where person_id = who limit 1));
  end loop;
  -- The record of their second sign-in step, unless the same sign-in still has an account that is on
  if auth is not null and not exists (select 1 from people where auth_user_id = auth and active)
     and not exists (select 1 from account_hats h join people p on p.id = h.person_id where h.auth_user_id = auth and p.active) then
    delete from mfa_people where auth_user_id = auth;
  end if;
  perform _publish('people.employee.access_ended', jsonb_build_object('person', d.person, 'ended_at', d.ends_at), ev);
  return ev;
end $$;
revoke all on function _finish_departure(uuid) from public, anon, authenticated;

-- Every hour: finish what is due. Also takes in anyone marked Terminated before this file existed, whose account was
-- left on; Human Resources sees them in the list of people who left.
create function hr_access_sweep() returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record; n_old int := 0; n int := 0;
begin
  if current_org() is null then return jsonb_build_object('skipped', 'no organization'); end if;
  insert into staff_departures (person, last_day, ends_at, how)
    select e.person, coalesce(e.last_day, _access_today()), _access_end(coalesce(e.last_day, _access_today() - 1)), 'Before 0350'
      from hr_employees e join people p on p.id = e.person
     where e.status = 'Terminated' and p.active and p.level between 1 and 5
       and not exists (select 1 from staff_departures d where d.person = e.person and d.status in ('Planned', 'Ended'));
  get diagnostics n_old = row_count;
  for r in select id from staff_departures where status = 'Planned' and ends_at <= now() order by ends_at loop
    perform _finish_departure(r.id);
    n := n + 1;
  end loop;
  return jsonb_build_object('ended', n, 'left_before', n_old);
end $$;
revoke all on function hr_access_sweep() from public, anon, authenticated;

do $$ begin
  perform pg_temp.swap('sweep_all_organizations()', $x$facilities_sweep() || jsonb_build_object('hr', hr_sweep(),$x$, $x$facilities_sweep() || jsonb_build_object('access', hr_access_sweep(), 'hr', hr_sweep(),$x$);
  -- Notice of a resignation during an investigation starts the report's clock, as it did when notice and leaving were one
  -- step: the clock does not wait for the last day (TEC 22A.051(d)(1)).
  perform pg_temp.swap('hr_misconduct_sweep()', $x$e.status = 'Terminated'$x$,
    $x$(e.status = 'Terminated' or exists (select 1 from staff_departures d where d.person = e.person and d.status = 'Planned'))$x$);
end $$;

-- ------------------------------------------------------------------ what Human Resources does
create function _departure_reasons() returns text[] language sql immutable set search_path = public as $$
  select array['Resignation', 'Retirement', 'End of contract', 'Non-renewal', 'Termination', 'Other'] $$;

-- Null when this person can be given notice, ended or paused here; otherwise why not
create function _departure_problem(p_person uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.id is null then 'Choose a person.'
    when p.level = 6 then 'The System Architect''s account isn''t staff access. Another System Architect changes it in Core.'
    when p.level = 0 then 'A trustee''s account isn''t staff access. Board Services changes it.'
    when _access_state(p.id) = 'ended' or not p.active then 'Their staff access has already ended.' end
  from (select p_person as id_) x left join people p on p.id = x.id_
$$;
revoke all on function _departure_reasons(), _departure_problem(uuid) from public, anon, authenticated;

-- Records or changes the last day. Payroll hears it at once, so a check drafted before the last day is right.
create function _plan_departure(p_person uuid, p_notice date, p_last_day date, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d staff_departures; ev bigint;
begin
  select * into d from staff_departures where person = p_person and status = 'Planned' for update;
  if d.id is null then
    insert into staff_departures (person, notice_date, last_day, ends_at, reason, recorded_by)
      values (p_person, p_notice, p_last_day, _access_end(p_last_day), p_reason, current_person_id()) returning * into d;
  else
    update staff_departures set notice_date = coalesce(p_notice, notice_date), last_day = p_last_day, ends_at = _access_end(p_last_day),
      reason = coalesce(p_reason, reason), recorded_by = current_person_id(), recorded_at = now() where id = d.id returning * into d;
  end if;
  update hr_employees set last_day = p_last_day where person = p_person;
  ev := _publish('people.employee.notice_given', jsonb_build_object('person', p_person, 'last_day', p_last_day), null);
  if _hr_final_pay(p_person, p_last_day) is not null then
    perform _publish('people.final_pay.figured', jsonb_build_object('person', p_person) || _hr_final_pay(p_person, p_last_day), ev);
  end if;
  return jsonb_build_object('event', ev, 'last_day', d.last_day, 'access_ends', d.ends_at, 'access_ends_text', _access_said(d.ends_at));
end $$;
revoke all on function _plan_departure(uuid, date, date, text) from public, anon, authenticated;

create function record_departure_notice(p_person uuid, p_notice_date date, p_last_day date, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; why text;
begin
  a := authorize('people.employee.terminate', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  why := _departure_problem(p_person);
  if why is null and not exists (select 1 from hr_employees where person = p_person and status <> 'Terminated') then why := 'This person isn''t an active employee.'; end if;
  if why is null and p_last_day is null then why := 'Enter the last day worked.'; end if;
  if why is null and p_last_day < _access_today() then why := 'That last day has passed. Use End access now.'; end if;
  if why is null and p_notice_date > least(_access_today(), p_last_day) then why := 'The notice date can''t be after today or after the last day.'; end if;
  if why is null and (p_reason is null or p_reason <> all (_departure_reasons())) then why := 'Reason is Resignation, Retirement, End of contract, Non-renewal, Termination or Other.'; end if;
  if why is not null then return refuse('people.employee.terminate', why, p_person::text); end if;
  return a || jsonb_build_object('status', 'Leaving') || _plan_departure(p_person, coalesce(p_notice_date, _access_today()), p_last_day, p_reason);
end $$;

create function change_last_day(p_person uuid, p_last_day date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; why text;
begin
  a := authorize('people.employee.terminate', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from staff_departures where person = p_person and status = 'Planned' and ends_at > now()) then why := 'No last day is recorded for this person.';
  elsif p_last_day is null then why := 'Enter the last day worked.';
  elsif p_last_day < _access_today() then why := 'That last day has passed. Use End access now.'; end if;
  if why is not null then return refuse('people.employee.terminate', why, p_person::text); end if;
  return a || jsonb_build_object('status', 'Leaving') || _plan_departure(p_person, null, p_last_day, null);
end $$;

create function cancel_notice(p_person uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; d uuid;
begin
  a := authorize('people.employee.terminate', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update staff_departures set status = 'Cancelled', closed_by = current_person_id(), closed_at = now()
   where person = p_person and status = 'Planned' and ends_at > now() returning id into d;
  if d is null then return refuse('people.employee.terminate', 'No last day is recorded for this person.', p_person::text); end if;
  update hr_employees set last_day = null where person = p_person and status <> 'Terminated';
  return a || jsonb_build_object('event', _publish('people.employee.notice_cancelled', jsonb_build_object('person', p_person), null));
end $$;

create function end_access_now(p_person uuid, p_reason text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; why text; d uuid; ev bigint;
begin
  a := authorize('people.employee.terminate', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  why := _departure_problem(p_person);
  if why is null and (p_reason is null or p_reason <> all (_departure_reasons())) then why := 'Reason is Resignation, Retirement, End of contract, Non-renewal, Termination or Other.'; end if;
  if why is not null then return refuse('people.employee.terminate', why, p_person::text); end if;
  update staff_departures set last_day = _access_today(), ends_at = now(), reason = p_reason, note = nullif(trim(p_note), ''), how = 'Ended now',
    recorded_by = current_person_id(), recorded_at = now() where person = p_person and status = 'Planned' returning id into d;
  if d is null then
    insert into staff_departures (person, last_day, ends_at, reason, note, how, recorded_by)
      values (p_person, _access_today(), now(), p_reason, nullif(trim(p_note), ''), 'Ended now', current_person_id()) returning id into d;
  end if;
  ev := _finish_departure(d);
  update staff_pauses set resumed_at = now(), resumed_by = current_person_id() where person = p_person and resumed_at is null;
  return a || jsonb_build_object('status', 'Ended', 'event', ev, 'last_day', _access_today());
end $$;

-- A pause: leave during an investigation, or an account someone else may have. Employment, pay and the position stay.
create function pause_access(p_person uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; why text;
begin
  a := authorize('people.employee.terminate', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  why := _departure_problem(p_person);
  if why is null and coalesce(trim(p_reason), '') = '' then why := 'Say why, in a few words. Human Resources sees it; the person does not.'; end if;
  if why is null and exists (select 1 from staff_pauses where person = p_person and resumed_at is null) then why := 'Their access is already paused.'; end if;
  if why is not null then return refuse('people.employee.terminate', why, p_person::text); end if;
  insert into staff_pauses (person, reason, paused_by) values (p_person, left(trim(p_reason), 500), current_person_id());
  return a || jsonb_build_object('status', 'Paused', 'event', _publish('people.employee.access_paused', jsonb_build_object('person', p_person), null));
end $$;

create function resume_access(p_person uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; s uuid;
begin
  a := authorize('people.employee.terminate', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update staff_pauses set resumed_at = now(), resumed_by = current_person_id() where person = p_person and resumed_at is null returning id into s;
  if s is null then return refuse('people.employee.terminate', 'Their access isn''t paused.', p_person::text); end if;
  return a || jsonb_build_object('event', _publish('people.employee.access_resumed', jsonb_build_object('person', p_person), null));
end $$;

-- Keeps its name and its answer for the phones already out there. A last day still to come, today included, is notice;
-- one that has passed ends employment and access at once.
create or replace function terminate_employee(p_person uuid, p_last_day date, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; why text; d uuid; ev bigint;
begin
  a := authorize('people.employee.terminate', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from hr_employees where person = p_person and status <> 'Terminated') then
    return refuse('people.employee.terminate', 'This person isn''t an active employee.', p_person::text);
  end if;
  if p_last_day is null then return refuse('people.employee.terminate', 'Enter the last day worked.', p_person::text); end if;
  if p_reason is not null and p_reason <> all (_departure_reasons()) then
    return refuse('people.employee.terminate', 'Reason is Resignation, Retirement, End of contract, Non-renewal, Termination or Other.', p_reason);
  end if;
  why := _departure_problem(p_person);
  if why is not null then return refuse('people.employee.terminate', why, p_person::text); end if;
  if _access_end(p_last_day) > now() then
    return a || jsonb_build_object('status', 'Leaving') || _plan_departure(p_person, null, p_last_day, p_reason);
  end if;
  update staff_departures set last_day = p_last_day, ends_at = _access_end(p_last_day), reason = coalesce(p_reason, reason), recorded_by = current_person_id(), recorded_at = now()
   where person = p_person and status = 'Planned' returning id into d;
  if d is null then
    insert into staff_departures (person, last_day, ends_at, reason, recorded_by)
      values (p_person, p_last_day, _access_end(p_last_day), p_reason, current_person_id()) returning id into d;
  end if;
  ev := _finish_departure(d);
  return a || jsonb_build_object('status', 'Ended', 'event', ev);
end $$;

-- ------------------------------------------------------------------ the list Human Resources sees
-- A post with nobody behind it is worth knowing at notice, not on the last day.
create function _departure_flags(p_person uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(f order by n), '[]') from (
    select 1 as n, 'Leads ' || string_agg(u.name, ' and ' order by u.name) || '. Name someone else.' as f
      from org_units u where u.head_person in (select _access_records(p_person)) having count(*) > 0
    union all
    select 2, format('Named in person as an approver for %s kind%s of approval.', count(distinct action), case when count(distinct action) = 1 then '' else 's' end)
      from authority_rules where person_id in (select _access_records(p_person)) having count(*) > 0
    union all
    select 3, format('%s %s to them.', count(*), case when count(*) = 1 then 'person reports' else 'people report' end)
      from position_assignments mine join positions q on q.reports_to = mine.position
      join position_assignments theirs on theirs.position = q.id and theirs.ends is null
     where mine.person = p_person and mine.ends is null having count(*) > 0
    union all
    select 4, 'Also has a System Architect account, which stays on. Another System Architect turns it off in Core.'
      from _access_records(p_person) x join people p on p.id = x where p.level = 6 and p.active having count(*) > 0) z
$$;
revoke all on function _departure_flags(uuid) from public, anon, authenticated;

create function people_leaving() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); today date := _access_today();
begin
  if me is null or not coalesce(_app_menu_may('hr', 'Positions'), false) or not _hr8_staff() then
    return _hr8_refuse('People leaving is for Human Resources staff.');
  end if;
  return jsonb_build_object('allowed', true, 'today', today,
    'can_act', check_authority(me, 'people.employee.terminate', 'human_resources') is null,
    'reasons', to_jsonb(_departure_reasons()),
    'ends_hour', coalesce((_setting('access_ends_hour') #>> '{}')::int, 24),
    'leaving', (select coalesce(jsonb_agg(jsonb_build_object('person', d.person, 'name', _hr8_place(p.full_name), 'title', p.title,
          'notice_date', d.notice_date, 'last_day', d.last_day, 'days_left', d.last_day - today, 'access_ends', d.ends_at, 'access_ends_text', _access_said(d.ends_at),
          'reason', d.reason, 'recorded_by', _hr8_place(b.full_name), 'flags', _departure_flags(d.person)) order by d.last_day, p.full_name), '[]')
        from staff_departures d join people p on p.id = d.person left join people b on b.id = d.recorded_by
       where d.status = 'Planned' and d.ends_at > now()),
    'paused', (select coalesce(jsonb_agg(jsonb_build_object('person', s.person, 'name', _hr8_place(p.full_name), 'title', p.title,
          'since', s.paused_at, 'reason', s.reason, 'paused_by', _hr8_place(b.full_name)) order by s.paused_at), '[]')
        from staff_pauses s join people p on p.id = s.person left join people b on b.id = s.paused_by where s.resumed_at is null),
    'left', (select coalesce(jsonb_agg(jsonb_build_object('person', d.person, 'name', _hr8_place(p.full_name), 'title', p.title,
          'last_day', d.last_day, 'access_ended', d.ends_at, 'access_ended_text', _access_said(d.ends_at), 'reason', d.reason, 'note', d.note, 'how', d.how,
          'recorded_by', _hr8_place(b.full_name)) order by d.ends_at desc), '[]')
        from staff_departures d join people p on p.id = d.person left join people b on b.id = d.recorded_by
       where (d.status = 'Ended' or (d.status = 'Planned' and d.ends_at <= now())) and d.ends_at > now() - interval '400 days'));
end $$;

-- ------------------------------------------------------------------ turning a person on again
do $$ begin
  -- Saving a person leaves their account as it is unless the caller says on or off; an ended person stays off
  perform pg_temp.swap('save_person(text,text,integer,text,text,boolean)', 'p_active boolean DEFAULT true', 'p_active boolean DEFAULT NULL::boolean');
  perform pg_temp.swap('save_person(text,text,integer,text,text,boolean)', 'declare a jsonb; pid uuid; me uuid := current_person_id();', 'declare a jsonb; pid uuid; me uuid := current_person_id(); left_on date;');
  perform pg_temp.swap('save_person(text,text,integer,text,text,boolean)', 'p_employee_id, p_active,', 'p_employee_id, coalesce(p_active, true),');
  perform pg_temp.swap('save_person(text,text,integer,text,text,boolean)', '  if pid is null then', $x$  select last_day into left_on from staff_departures where person = pid and status = 'Ended';
  if left_on is not null and p_active then
    return refuse('system.people.save', format('Their employment ended on %s. Human Resources turns the account on again by rehiring them, in Positions.', to_char(left_on, 'FMMonth FMDD, YYYY')), p_email);
  end if;
  if pid is null then$x$);
  perform pg_temp.swap('save_person(text,text,integer,text,text,boolean)', 'active = p_active where id = pid;', 'active = coalesce(p_active, active) where id = pid;');
  perform pg_temp.swap('save_person(text,text,integer,text,text,boolean)', $x$'active', p_active), null);$x$, $x$'active', (select active from people where id = pid)), null);$x$);
  perform pg_temp.swap('save_person(text,text,integer,text,text,boolean)', $x$return a || jsonb_build_object('id', pid);$x$, $x$return a || jsonb_build_object('id', pid) || case when left_on is null then '{}'::jsonb
    else jsonb_build_object('warning', format('Saved. Their staff access ended on %s and stays off until Human Resources rehires them.', to_char(left_on, 'FMMonth FMDD, YYYY'))) end;$x$);

  -- A rehire keeps the person's one record. Their old roles, classes and keys do not come back.
  perform pg_temp.swap('hire_employee(uuid,text,date,text,text,text)', 'reg registry_checks;', 'reg registry_checks; back boolean;');
  perform pg_temp.swap('hire_employee(uuid,text,date,text,text,text)', $x$  if not exists (select 1 from people where id = p_person and active) then$x$,
    $x$  if exists (select 1 from staff_departures where person = p_person and status = 'Planned') then
    return refuse('people.employee.hire', 'They have a last day on file. Cancel their notice first, in People leaving.', p_position_code);
  end if;
  back := exists (select 1 from staff_departures where person = p_person and status = 'Ended');
  if not back and not exists (select 1 from people where id = p_person and active) then$x$);
  perform pg_temp.swap('hire_employee(uuid,text,date,text,text,text)', $x$  insert into hr_employees (person, hire_date,$x$, $x$  if back then
    update staff_departures set status = 'Rehired', closed_by = current_person_id(), closed_at = now() where person = p_person and status = 'Ended';
    -- back the same day they left: a role that ends today is still good today, so close what is left of the old ones
    update role_assignments set ends = current_date - 1 where person_id = p_person and (ends is null or ends >= current_date);
    update delegations set starts = least(starts, current_date - 1), ends = current_date - 1 where (from_person = p_person or to_person = p_person) and ends >= current_date;
    update class_staff set ends_on = current_date - 1 where person = p_person and (ends_on is null or ends_on >= current_date);
    update people set active = true where id = p_person;
  end if;
  insert into hr_employees (person, hire_date,$x$);
  perform pg_temp.swap('hire_employee(uuid,text,date,text,text,text)', $x$jsonb_build_object('event', ev, 'warning', warn);$x$, $x$jsonb_build_object('event', ev, 'warning', warn, 'rehired', back);$x$);
  -- People a hiring manager can choose from, on the phone: those here now, and those who left and could come back
  perform pg_temp.swap('_hr8_people()', $x$   where p.active and coalesce(p.level, 0) between 1 and 5$x$,
    $x$   where coalesce(p.level, 0) between 1 and 5 and (p.active or (coalesce(hr_staff(), false) and exists (select 1 from staff_departures d where d.person = p.id and d.status = 'Ended')))$x$);
  perform pg_temp.swap('_hr8_people()', $x$'name', _hr8_place(p.full_name),$x$, $x$'name', _hr8_place(p.full_name) || case when p.active then '' else ' (left)' end, 'left', not p.active,$x$);
end $$;

-- An application from an email that already has a staff record: say so, where it used to fail with a duplicate error
do $$ begin
  perform pg_temp.swap('hire_applicant(uuid,date,text,text,text,text)', E'  if pid is null then\n    empno := _next_employee_id();', $x$  if pid is null and exists (select 1 from people where lower(email) = lower(ap.snapshot->>'email')) then
    return refuse('people.employee.hire', format('Someone with this email is already on file: %s. If it is the same person, hire them from Positions, on the record they already have. If it is not, give the new person another email first.',
      (select _hr8_place(full_name) || coalesce(', employee ' || employee_id, '') from people where lower(email) = lower(ap.snapshot->>'email') limit 1)), ap.app_no);
  end if;
  if pid is null then
    empno := _next_employee_id();$x$);
end $$;

-- ------------------------------------------------------------------ who hears about it
create function payroll_on_notice(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; who uuid;
begin
  select * into e from events where id = p_event;
  who := (e.payload ->> 'person')::uuid;
  if e.name = 'people.employee.notice_cancelled' then
    update payroll_people set status = 'Active', ends = null, final_pay = null, trace = p_event, updated_at = now() where person = who;
  else   -- regular checks go on until the last day; the one after it is the last check (0324)
    perform _payroll_person(who);
    update payroll_people set status = 'Ended', ends = (e.payload ->> 'last_day')::date, trace = p_event, updated_at = now() where person = who;
  end if;
end $$;
revoke all on function payroll_on_notice(bigint) from public, anon, authenticated;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('payroll', 'people.employee.notice_given', 'Payroll: the last day, so the last check is right however early the run is drafted', 'payroll_on_notice'),
  ('payroll', 'people.employee.notice_cancelled', 'Payroll: they are staying; regular checks go on', 'payroll_on_notice');
-- These two listed work nothing did. Access now ends in Core, whatever a stack does, so Technology's line goes. The badge
-- is turned off with the rest; what is left of the other line is named for what it is.
delete from subscriptions where stack = 'technology' and pattern = 'people.employee.terminated' and handler is null;
update subscriptions set purpose = 'Not built yet: the TRS and COBRA notices. Badge, PIN and sign-in end by themselves (0350)'
 where stack = 'people' and pattern = 'people.employee.terminated' and handler is null;

grant execute on function record_departure_notice(uuid, date, date, text), change_last_day(uuid, date), cancel_notice(uuid), end_access_now(uuid, text, text),
  pause_access(uuid, text), resume_access(uuid), people_leaving() to authenticated;
revoke all on function record_departure_notice(uuid, date, date, text), change_last_day(uuid, date), cancel_notice(uuid), end_access_now(uuid, text, text),
  pause_access(uuid, text), resume_access(uuid), people_leaving() from public, anon;

select _hand_functions_to_app();
