-- Absences with sub coverage, the substitute engine, staff self-service ("My day"), campus views and integrations.
-- Every write is a server function that checks the signed-in person. Subs accept by a one-time link with no sign-in:
-- the link carries the district id and a 256-bit secret, and only its hash is stored.

-- ---------------------------------------------------------------- small helpers
create or replace function _setting(p_key text) returns jsonb language sql stable security definer set search_path to 'public' as $$
  select value from settings where key = p_key
$$;
create or replace function _tz() returns text language sql stable security definer set search_path to 'public' as $$
  select coalesce(_setting('district_timezone') #>> '{}', _setting('hr_time_zone') #>> '{}', 'America/Chicago')
$$;
create or replace function _app_url() returns text language sql stable security definer set search_path to 'public' as $$
  select coalesce(nullif(_setting('app_url') #>> '{}', ''), 'https://app.k12stack.org')
$$;
-- HR at or above a base role (1 Clerk ... 5 Director), or the chief over HR
create or replace function _hr_at_least(p_rank int) returns boolean language sql stable security definer set search_path to 'public' as $$
  select exists (select 1 from role_assignments a join roles r on r.name = a.role
                  where a.person_id = current_person_id() and a.department_id = 'human_resources' and assignment_active(a) and role_rank(r.base) >= p_rank)
      or chief_over(current_person_id(), 'human_resources')
$$;
-- Texts are logged like email; only real districts send them
create or replace function _queue_sms(p_kind text, p_phone text, p_body text, p_at timestamptz default now()) returns uuid
language plpgsql security definer set search_path to 'public' as $$
declare o organizations; st text := 'Queued'; err text; id_ uuid; ph text := regexp_replace(coalesce(p_phone, ''), '[^0-9+]', '', 'g');
begin
  if length(regexp_replace(ph, '\D', '', 'g')) < 10 then return null; end if;
  select * into o from organizations where id = current_org();
  if o.id is null then return null; end if;
  if o.kind <> 'district' then st := 'Skipped'; err := 'Demo districts log texts but don''t send them.'; end if;
  insert into sms_outbox (kind, to_phone, body, status, error, next_try_at) values (p_kind, ph, left(p_body, 600), st, err, coalesce(p_at, now()))
  returning id into id_;
  return id_;
end $$;

-- ---------------------------------------------------------------- absences: campus staff can enter and approve
create or replace function request_absence(p_person uuid, p_leave_type text, p_starts date, p_ends date default null, p_partial_days numeric default null,
  p_use_order text[] default null, p_note text default null, p_event_date date default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); a jsonb; plan jsonb; aid uuid; e date := coalesce(p_ends, p_starts);
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  perform _hr_ensure_leave_types();
  if p_person is distinct from me then
    if campus_may('campus.absence.enter', p_person) then
      perform write_audit('people.absence.enter', 'Allowed', 'campus office');
    else
      a := authorize('people.absence.enter', 'human_resources', null, '{}');
      if not (a ->> 'allowed')::boolean then return a; end if;
    end if;
  else
    perform write_audit('people.absence.request', 'Allowed', p_leave_type);
  end if;
  if p_starts is null or e < p_starts then return refuse('people.absence.request', 'Enter a first day and a last day on or after it.', p_leave_type); end if;
  if e - p_starts > 400 then return refuse('people.absence.request', 'Enter one absence of up to a year at a time.', p_leave_type); end if;
  if p_leave_type = 'ASLT' and (p_event_date is null or e > p_event_date + 730) then
    return refuse('people.absence.request', 'Assault leave needs the date of the assault and ends within two years of it (TEC 22.003(b)).', p_leave_type);
  end if;
  if exists (select 1 from absences where person = p_person and status in ('Requested', 'Approved') and daterange(starts, ends, '[]') && daterange(p_starts, e, '[]')) then
    return refuse('people.absence.request', 'These dates overlap another absence. Change or withdraw that one first.', p_leave_type);
  end if;
  plan := _hr_absence_plan(p_person, p_leave_type, p_starts, e, p_partial_days, p_use_order);
  if plan ? 'problem' then return refuse('people.absence.request', plan ->> 'problem', p_leave_type); end if;
  insert into absences (person, leave_type, starts, ends, partial_days, use_order, note, event_date, workdays, calendar_days, charged,
    unpaid_days, daily_rate, dock_amount, requested_by, campus)
  values (p_person, p_leave_type, p_starts, e, p_partial_days, p_use_order, nullif(trim(p_note), ''), p_event_date,
    (plan ->> 'workdays')::numeric, (plan ->> 'calendar_days')::int, plan -> 'charged', (plan ->> 'unpaid_days')::numeric,
    (plan ->> 'daily_rate')::numeric, (plan ->> 'dock_amount')::numeric, me, campus_of(p_person))
  returning id into aid;
  return jsonb_build_object('allowed', true, 'id', aid) || plan;
end $$;

create or replace function _hr_may_decide(p_person uuid) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if me = p_person then return refuse('people.absence.approve', 'No one approves their own absence.', p_person::text); end if;
  if hr_supervisor(p_person) = me then
    perform write_audit('people.absence.approve', 'Allowed', 'supervisor');
    return jsonb_build_object('allowed', true);
  end if;
  if campus_may('campus.absence.approve', p_person) then
    perform write_audit('people.absence.approve', 'Allowed', 'campus administrator');
    return jsonb_build_object('allowed', true);
  end if;
  return authorize('people.absence.approve', 'human_resources', null, array[p_person]);
end $$;

-- ---------------------------------------------------------------- the substitute engine
create or replace function _sub_rate(j sub_jobs, p_sub uuid) returns numeric language sql stable security definer set search_path to 'public' as $$
  select round(coalesce(
      (_setting('subs_pay_rates') ->> case when j.kind = 'Teacher' and coalesce((select certified from sub_profiles where person = p_sub), false)
                                            then 'Teacher (certified)' else j.kind end)::numeric,
      (_setting('subs_pay_rates') ->> j.kind)::numeric)
    * case when j.portion = 'Full day' then 1 else 0.5 end, 2)
$$;

-- Why this sub can't take this job, or null if they can
create or replace function _sub_why_not(j sub_jobs, p_sub uuid) returns text language plpgsql stable security definer set search_path to 'public' as $$
declare p sub_profiles;
begin
  select * into p from sub_profiles where person = p_sub;
  if p.person is null then return 'Not in the substitute pool.'; end if;
  if p.status <> 'Active' then return 'Not active in the substitute pool.'; end if;
  if not exists (select 1 from people where id = p_sub and active) then return 'This account is not active.'; end if;
  if not (j.kind = any (p.kinds)) then return 'Doesn''t take ' || lower(j.kind) || ' jobs.'; end if;
  if coalesce((_setting('subs_teacher_needs_cert') #>> '{}')::boolean, false) and j.kind in ('Teacher', 'Special education teacher') and not p.certified then
    return 'Teacher jobs need a certified sub (district policy).';
  end if;
  if j.campus = any (p.blocked_campuses) then return 'This campus asked not to use this sub.'; end if;
  if cardinality(p.campuses) > 0 and not (j.campus = any (p.campuses)) then return 'Not one of this sub''s campuses.'; end if;
  if p_sub = j.absent_person then return 'Can''t cover their own absence.'; end if;
  if exists (select 1 from sub_unavailable u where u.person = p_sub and u.day between j.starts and j.ends) then return 'Marked unavailable on one of these days.'; end if;
  if exists (select 1 from generate_series(j.starts, j.ends, interval '1 day') d
              where extract(isodow from d) between 1 and 5 and not (extract(isodow from d)::int = any (p.weekdays))) then
    return 'Doesn''t work one of these weekdays.';
  end if;
  if exists (select 1 from sub_jobs o where o.assigned_sub = p_sub and o.status = 'Filled' and o.id <> j.id
               and daterange(o.starts, o.ends, '[]') && daterange(j.starts, j.ends, '[]') and o.start_time < j.end_time and j.start_time < o.end_time) then
    return 'Already booked at that time.';
  end if;
  return null;
end $$;

-- When a message may go out: now, or at the end of quiet hours (jobs starting today always go now)
create or replace function _sub_send_at(j sub_jobs) returns timestamptz language plpgsql stable security definer set search_path to 'public' as $$
declare tz text := _tz(); lt timestamp := now() at time zone _tz();
  qs time := coalesce(_setting('subs_quiet_start') #>> '{}', '21:00')::time; qe time := coalesce(_setting('subs_quiet_end') #>> '{}', '05:30')::time;
begin
  if j.starts <= lt::date then return now(); end if;
  if (qs > qe and (lt::time >= qs or lt::time < qe)) or (qs < qe and lt::time >= qs and lt::time < qe) then
    return ((case when lt::time >= qe then lt::date + 1 else lt::date end) + qe) at time zone tz;
  end if;
  return now();
end $$;

create or replace function _sub_when(j sub_jobs) returns text language sql stable set search_path to 'public' as $$
  select to_char(j.starts, 'Dy Mon FMDD') || case when j.ends > j.starts then ' to ' || to_char(j.ends, 'Dy Mon FMDD') else '' end
      || ', ' || to_char(j.start_time, 'FMHH12:MI AM') || '–' || to_char(j.end_time, 'FMHH12:MI AM')
$$;
create or replace function _place(p_id uuid) returns text language sql stable security definer set search_path to 'public' as $$
  select replace(coalesce((select name from records where id = p_id), 'District office'), ' (demo)', '')
$$;

-- Offer a job to one sub: a one-time link by text and email
create or replace function _sub_offer(j sub_jobs, p_sub uuid, p_stage text) returns uuid language plpgsql security definer set search_path to 'public' as $$
declare p sub_profiles; tok text; oid uuid; at_ timestamptz := _sub_send_at(j); link text; ch text[] := '{}'; body text; pay numeric; em text; nm text; eid uuid;
begin
  if exists (select 1 from sub_offers where job = j.id and sub = p_sub) then return null; end if;
  select * into p from sub_profiles where person = p_sub;
  select coalesce(p.email, email), full_name into em, nm from people where id = p_sub;
  tok := current_org()::text || '.' || replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  link := _app_url() || '/#/accept/' || tok;
  pay := _sub_rate(j, p_sub);
  body := format('%s at %s, %s%s.', j.title, _place(j.campus), _sub_when(j), case when pay is not null then ', $' || trim(to_char(pay, 'FM999990.00')) || ' for the day' else '' end);
  if p.sms_ok and p.phone is not null then
    if _queue_sms('sub_offer', p.phone, 'Sub job: ' || body || ' First to accept gets it: ' || link, at_) is not null then ch := array_append(ch, 'Text'); end if;
  end if;
  if p.email_ok and em is not null then
    eid := _queue_email('sub_offer', null, em, nm, 'Sub job: ' || j.title || ', ' || to_char(j.starts, 'Dy Mon FMDD'),
      body || E'\n\nThe first substitute to accept gets the job. Open the link to see the details and accept or pass.', link, 'See the job');
    if eid is not null then update email_outbox set next_try_at = greatest(next_try_at, at_) where id = eid; ch := array_append(ch, 'Email'); end if;
  end if;
  insert into sub_offers (job, sub, token_hash, stage, send_at, channels)
    values (j.id, p_sub, encode(sha256(convert_to(tok, 'UTF8')), 'hex'), p_stage, at_, ch) returning id into oid;
  return oid;
end $$;

-- Send a job to whoever should see it next: favorites first, then every eligible sub
create or replace function _sub_dispatch(p_job uuid) returns int language plpgsql security definer set search_path to 'public' as $$
declare j sub_jobs; n int := 0; s uuid;
begin
  select * into j from sub_jobs where id = p_job;
  if j.id is null or j.status <> 'Open' or j.ends < (now() at time zone _tz())::date then return 0; end if;
  if j.stage = 'Favorites' and j.favorites_until > now() then
    for s in select distinct f.sub from sub_favorites f where f.owner_person = j.absent_person or f.campus = j.campus loop
      if _sub_why_not(j, s) is null and _sub_offer(j, s, 'Favorites') is not null then n := n + 1; end if;
    end loop;
    return n;
  end if;
  if j.stage = 'Favorites' then update sub_jobs set stage = 'Everyone' where id = j.id; j.stage := 'Everyone'; end if;
  for s in select person from sub_profiles where status = 'Active' loop
    if _sub_why_not(j, s) is null and _sub_offer(j, s, 'Everyone') is not null then n := n + 1; end if;
  end loop;
  return n;
end $$;

-- Tell everyone a job is filled
create or replace function _sub_tell_filled(p_job uuid) returns void language plpgsql security definer set search_path to 'public' as $$
declare j sub_jobs; s record; a record;
begin
  select * into j from sub_jobs where id = p_job;
  select p.full_name, coalesce(sp.email, p.email) as email, sp.phone, sp.sms_ok into s from people p left join sub_profiles sp on sp.person = p.id where p.id = j.assigned_sub;
  select full_name, email into a from people where id = j.absent_person;
  if s.email is not null then
    perform _queue_email('sub_confirmed', null, s.email, s.full_name, 'You have the job: ' || j.title || ', ' || to_char(j.starts, 'Dy Mon FMDD'),
      format(E'You''re booked. Confirmation %s.\n\n%s at %s, %s.%s\n\nCheck in at the front office. If something comes up, cancel from your schedule as early as you can.',
        j.confirm_code, j.title, _place(j.campus), _sub_when(j), case when j.notes is not null then E'\n\nNotes from the campus: ' || j.notes else '' end),
      _app_url() || '/#/campus', 'Open my schedule');
  end if;
  if s.phone is not null and s.sms_ok then
    perform _queue_sms('sub_confirmed', s.phone, format('You''re booked: %s at %s, %s. Confirmation %s.', j.title, _place(j.campus), _sub_when(j), j.confirm_code));
  end if;
  if a.email is not null then
    perform _queue_email('sub_assigned', null, a.email, a.full_name, 'Your sub is set for ' || to_char(j.starts, 'Dy Mon FMDD'),
      format(E'%s will cover %s, %s.', s.full_name, j.title, _sub_when(j)), _app_url() || '/#/campus', 'See my absences');
  end if;
end $$;

-- Take a job. One update with "status = Open" in it, under a row lock: the first sub wins and no one is double-booked.
create or replace function _sub_take(p_job uuid, p_sub uuid, p_via text) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare j sub_jobs; why text; code text := upper(substr(md5(gen_random_uuid()::text), 1, 6));
begin
  select * into j from sub_jobs where id = p_job for update;
  if j.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such job.'); end if;
  if j.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'taken', j.status = 'Filled',
      'reason', case when j.status = 'Filled' and j.assigned_sub = p_sub then 'You already have this job.'
                     when j.status = 'Filled' then 'Another substitute accepted this job first.'
                     else 'This job was ' || lower(j.status) || '.' end);
  end if;
  if p_via in ('Link', 'App') and j.stage = 'Favorites' and j.favorites_until > now()
     and not exists (select 1 from sub_favorites f where f.sub = p_sub and (f.owner_person = j.absent_person or f.campus = j.campus)) then
    return jsonb_build_object('allowed', false, 'reason', 'The campus''s favorite subs get first look at this job until '
      || to_char(j.favorites_until at time zone _tz(), 'FMHH12:MI AM') || '. If it''s still open then, you can take it.');
  end if;
  why := _sub_why_not(j, p_sub);
  if why is not null then return refuse('student.sub.accept', why, j.job_no); end if;
  update sub_jobs set status = 'Filled', assigned_sub = p_sub, assigned_at = now(), assigned_via = p_via, confirm_code = code,
    pay_rate = _sub_rate(j, p_sub),
    history = history || jsonb_build_array(jsonb_build_object('at', now(), 'what', 'Filled', 'sub', p_sub, 'via', p_via, 'by', current_person_id()))
  where id = j.id;
  update sub_offers set response = case when sub = p_sub then 'Accepted' else 'Taken' end, responded_at = now()
   where job = j.id and (sub = p_sub or response is null);
  perform _publish('student.sub_job.filled', jsonb_build_object('job', j.id, 'job_no', j.job_no, 'sub', p_sub, 'absence', j.absence, 'via', p_via), null);
  perform write_audit('student.sub.assigned', 'Allowed', j.job_no || ' via ' || p_via);
  perform _sub_tell_filled(j.id);
  return jsonb_build_object('allowed', true, 'job_no', j.job_no, 'confirm_code', code);
end $$;

-- Cancel the job behind an absence that was denied or withdrawn, and tell the sub if one was booked
create or replace function _sub_cancel(p_job uuid, p_reason text, p_status text default 'Cancelled') returns void language plpgsql security definer set search_path to 'public' as $$
declare j sub_jobs; s record;
begin
  select * into j from sub_jobs where id = p_job for update;
  if j.id is null or j.status not in ('Open', 'Filled') then return; end if;
  update sub_jobs set status = p_status,
    history = history || jsonb_build_array(jsonb_build_object('at', now(), 'what', p_status, 'note', p_reason, 'by', current_person_id()))
  where id = j.id;
  update sub_offers set response = 'Cancelled', responded_at = now() where job = j.id and response is null;
  if j.status = 'Filled' then
    select p.full_name, coalesce(sp.email, p.email) as email, sp.phone, sp.sms_ok into s from people p left join sub_profiles sp on sp.person = p.id where p.id = j.assigned_sub;
    if s.email is not null then
      perform _queue_email('sub_cancelled', null, s.email, s.full_name, 'Job cancelled: ' || j.title || ', ' || to_char(j.starts, 'Dy Mon FMDD'),
        format(E'The campus cancelled this job, so you don''t need to come in: %s at %s, %s.\n\nReason: %s', j.title, _place(j.campus), _sub_when(j), p_reason), null, null);
    end if;
    if s.phone is not null and s.sms_ok then
      perform _queue_sms('sub_cancelled', s.phone, format('Cancelled: %s at %s, %s. You don''t need to come in.', j.title, _place(j.campus), _sub_when(j)));
    end if;
  end if;
end $$;

-- Post a job for an absence
create or replace function _sub_post(p_absence uuid) returns uuid language plpgsql security definer set search_path to 'public' as $$
declare a absences; pos record; jid uuid; j sub_jobs; hrs jsonb := coalesce(_setting('subs_job_hours'), '{}'); fav int := coalesce((_setting('subs_favorites_minutes') #>> '{}')::int, 30);
begin
  select * into a from absences where id = p_absence;
  select p.id, p.title, p.campus, p.sub_kind into pos from position_assignments x join positions p on p.id = x.position
   where x.person = a.person and x.starts <= a.starts + 60 and (x.ends is null or x.ends >= a.starts) order by x.starts desc limit 1;
  if pos.id is null or pos.sub_kind is null then return null; end if;
  insert into sub_jobs (absence, absent_person, position, campus, kind, title, starts, ends, start_time, end_time, portion, notes, reason, posted_by)
  values (a.id, a.person, pos.id, pos.campus, pos.sub_kind, pos.title, a.starts, a.ends,
    coalesce((hrs -> a.portion ->> 0)::time, '07:30'), coalesce((hrs -> a.portion ->> 1)::time, '15:30'), a.portion, a.sub_notes, 'Absence', a.requested_by)
  returning * into j;
  update sub_jobs set pay_rate = _sub_rate(j, null) where id = j.id;
  if a.prearranged_sub is not null and (_sub_take(j.id, a.prearranged_sub, 'Prearranged') ->> 'allowed')::boolean then return j.id; end if;
  if fav > 0 and j.starts > (now() at time zone _tz())::date
     and exists (select 1 from sub_favorites f where (f.owner_person = j.absent_person or f.campus = j.campus) and _sub_why_not(j, f.sub) is null) then
    update sub_jobs set stage = 'Favorites', favorites_until = _sub_send_at(j) + make_interval(mins => fav) where id = j.id;
  end if;
  perform _sub_dispatch(j.id);
  return j.id;
end $$;

-- Absences drive their sub jobs
create or replace function _absence_subs() returns trigger language plpgsql security definer set search_path to 'public' as $$
declare jid uuid;
begin
  if current_setting('k12.cloning', true) = 'on' then return null; end if;
  if new.status not in ('Requested', 'Approved') then
    for jid in select id from sub_jobs where absence = new.id and status in ('Open', 'Filled') loop
      perform _sub_cancel(jid, 'The absence was ' || lower(new.status) || '.');
    end loop;
    return null;
  end if;
  if not new.needs_sub then
    for jid in select id from sub_jobs where absence = new.id and status in ('Open', 'Filled') loop
      perform _sub_cancel(jid, 'A sub is no longer needed.', 'No sub needed');
    end loop;
    return null;
  end if;
  if (coalesce(_setting('subs_post_when') #>> '{}', 'request') = 'request' or new.status = 'Approved')
     and not exists (select 1 from sub_jobs where absence = new.id and status in ('Open', 'Filled', 'Unfilled')) then
    perform _sub_post(new.id);
  end if;
  return null;
end $$;
drop trigger if exists absence_subs on absences;
create trigger absence_subs after insert or update of status, needs_sub on absences for each row execute function _absence_subs();

-- ---------------------------------------------------------------- staff ask for leave and a sub in one step
create or replace function campus_request_absence(p_person uuid, p_leave_type text, p_starts date, p_ends date default null, p_portion text default 'Full day',
  p_note text default null, p_needs_sub boolean default false, p_sub_notes text default null, p_prearranged uuid default null, p_event_date date default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare r jsonb; aid uuid; partial numeric; who uuid := coalesce(p_person, current_person_id()); j record;
begin
  if coalesce(p_portion, 'Full day') not in ('Full day', 'Morning', 'Afternoon') then return jsonb_build_object('allowed', false, 'reason', 'Pick full day, morning or afternoon.'); end if;
  if p_portion in ('Morning', 'Afternoon') then
    if coalesce(p_ends, p_starts) <> p_starts then
      return jsonb_build_object('allowed', false, 'reason', 'A half-day absence is one day. Enter longer absences as whole days.');
    end if;
    partial := 0.5;
  end if;
  r := request_absence(who, p_leave_type, p_starts, p_ends, partial, null, p_note, p_event_date);
  if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
  aid := (r ->> 'id')::uuid;
  update absences set portion = coalesce(p_portion, 'Full day'), sub_notes = nullif(trim(p_sub_notes), ''), prearranged_sub = p_prearranged,
    needs_sub = coalesce(p_needs_sub, false) where id = aid;
  select job_no, status, (select full_name from people where id = assigned_sub) as sub into j from sub_jobs where absence = aid and status <> 'Cancelled' order by posted_at desc limit 1;
  return r || jsonb_build_object('sub_job', case when j.job_no is null then null else jsonb_build_object('job_no', j.job_no, 'status', j.status, 'sub', j.sub) end,
    'needs_sub', p_needs_sub, 'sub_kind_missing', p_needs_sub and j.job_no is null and coalesce(_setting('subs_post_when') #>> '{}', 'request') = 'request');
end $$;

-- ---------------------------------------------------------------- the link in the text or email (no sign-in)
create or replace function _sub_offer_by_token(p_token text) returns sub_offers language plpgsql security definer set search_path to 'public' as $$
declare o uuid; off sub_offers;
begin
  begin o := split_part(coalesce(p_token, ''), '.', 1)::uuid; exception when others then return null; end;
  if length(split_part(p_token, '.', 2)) < 40 then return null; end if;
  perform set_config('k12.org', o::text, true);
  select * into off from sub_offers where token_hash = encode(sha256(convert_to(p_token, 'UTF8')), 'hex');
  return off;
end $$;

create or replace function sub_offer_view(p_token text) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare off sub_offers; j sub_jobs; a text;
begin
  off := _sub_offer_by_token(p_token);
  if off.id is null then return jsonb_build_object('allowed', false, 'reason', 'This link isn''t valid. It may be from an old message, or it was copied only in part.'); end if;
  update sub_offers set opened_at = coalesce(opened_at, now()) where id = off.id;
  select * into j from sub_jobs where id = off.job;
  select split_part(full_name, ' ', 1) || ' ' || left(split_part(full_name, ' ', 2), 1) || '.' into a from people where id = j.absent_person;
  return jsonb_build_object('allowed', true,
    'district', (select value #>> '{}' from settings where key = 'district_name'),
    'sub', (select full_name from people where id = off.sub),
    'job', jsonb_build_object('job_no', j.job_no, 'title', j.title, 'kind', j.kind, 'campus', _place(j.campus),
      'address', (select data ->> 'address' from records where id = j.campus),
      'starts', j.starts, 'ends', j.ends, 'start_time', to_char(j.start_time, 'FMHH12:MI AM'), 'end_time', to_char(j.end_time, 'FMHH12:MI AM'),
      'portion', j.portion, 'pay', _sub_rate(j, off.sub), 'notes', j.notes, 'covering', a, 'reason', j.reason),
    'status', j.status, 'mine', j.assigned_sub = off.sub, 'confirm_code', case when j.assigned_sub = off.sub then j.confirm_code end,
    'response', off.response, 'why_not', case when j.status = 'Open' then _sub_why_not(j, off.sub) end,
    'favorites_until', case when j.stage = 'Favorites' and j.favorites_until > now() then j.favorites_until end,
    'texts_on', (select sms_ok from sub_profiles where person = off.sub));
end $$;

create or replace function sub_offer_respond(p_token text, p_action text) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare off sub_offers; r jsonb;
begin
  off := _sub_offer_by_token(p_token);
  if off.id is null then return jsonb_build_object('allowed', false, 'reason', 'This link isn''t valid.'); end if;
  if p_action = 'accept' then
    r := _sub_take(off.job, off.sub, 'Link');
    return r;
  elsif p_action = 'decline' then
    update sub_offers set response = coalesce(response, 'Declined'), responded_at = coalesce(responded_at, now()) where id = off.id;
    return jsonb_build_object('allowed', true, 'note', 'Got it. We won''t hold this one for you.');
  elsif p_action = 'stop_texts' then
    update sub_profiles set sms_ok = false where person = off.sub;
    return jsonb_build_object('allowed', true, 'note', 'Texts are off. You''ll still get email, and you can turn texts back on in your profile.');
  end if;
  return jsonb_build_object('allowed', false, 'reason', 'Unknown action.');
end $$;

-- ---------------------------------------------------------------- the substitute's own screens
create or replace function my_sub_home(p_month date default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); p sub_profiles; m date := date_trunc('month', coalesce(p_month, current_date))::date; j sub_jobs;
  open_by_day jsonb := '{}'; jobs jsonb := '[]'; today date := (now() at time zone _tz())::date; sy date;
begin
  select * into p from sub_profiles where person = me;
  if p.person is null then return jsonb_build_object('allowed', false, 'reason', 'You''re not in the substitute pool yet. HR adds substitutes.'); end if;
  sy := make_date(extract(year from today)::int - case when extract(month from today) < 8 then 1 else 0 end, 8, 1);
  -- Open jobs I can take, next 45 days, and how many on each day of the month
  for j in select * from sub_jobs where status = 'Open' and ends >= today and starts <= greatest(today + 45, (m + interval '1 month')::date)
              and not (stage = 'Favorites' and favorites_until > now()
                       and not exists (select 1 from sub_favorites f where f.sub = me and (f.owner_person = sub_jobs.absent_person or f.campus = sub_jobs.campus)))
            order by starts, start_time loop
    if _sub_why_not(j, me) is null then
      jobs := jobs || jsonb_build_object('id', j.id, 'job_no', j.job_no, 'title', j.title, 'kind', j.kind, 'campus', _place(j.campus), 'starts', j.starts, 'ends', j.ends,
        'start_time', to_char(j.start_time, 'FMHH12:MI AM'), 'end_time', to_char(j.end_time, 'FMHH12:MI AM'), 'portion', j.portion, 'pay', _sub_rate(j, me),
        'notes', j.notes, 'reason', j.reason);
      select open_by_day || coalesce(jsonb_object_agg(d::date::text, coalesce((open_by_day ->> d::date::text)::int, 0) + 1), '{}') into open_by_day
        from generate_series(greatest(j.starts, m), least(j.ends, (m + interval '1 month - 1 day')::date), interval '1 day') d;
    end if;
  end loop;
  return jsonb_build_object('allowed', true,
    'profile', jsonb_build_object('phone', p.phone, 'email', coalesce(p.email, (select email from people where id = me)), 'sms_ok', p.sms_ok, 'email_ok', p.email_ok,
      'kinds', p.kinds, 'certified', p.certified, 'weekdays', p.weekdays, 'campuses', p.campuses, 'status', p.status),
    'month', m,
    'days', (select jsonb_agg(jsonb_build_object('day', d::date, 'dow', extract(isodow from d)::int,
        'off', exists (select 1 from sub_unavailable u where u.person = me and u.day = d::date)
               or (extract(isodow from d) between 1 and 5 and not (extract(isodow from d)::int = any (p.weekdays))),
        'marked', exists (select 1 from sub_unavailable u where u.person = me and u.day = d::date),
        'open', coalesce((open_by_day ->> d::date::text)::int, 0),
        'booked', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'job_no', x.job_no, 'title', x.title, 'campus', _place(x.campus),
            'time', to_char(x.start_time, 'FMHH12:MI') || '–' || to_char(x.end_time, 'FMHH12:MI AM')) order by x.start_time), '[]')
          from sub_jobs x where x.assigned_sub = me and x.status = 'Filled' and d::date between x.starts and x.ends)) order by d)
      from generate_series(m, (m + interval '1 month - 1 day')::date, interval '1 day') d),
    'open_jobs', jobs,
    'upcoming', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'job_no', x.job_no, 'title', x.title, 'campus', _place(x.campus), 'starts', x.starts, 'ends', x.ends,
        'start_time', to_char(x.start_time, 'FMHH12:MI AM'), 'end_time', to_char(x.end_time, 'FMHH12:MI AM'), 'pay', x.pay_rate, 'notes', x.notes,
        'confirm_code', x.confirm_code, 'covering', (select full_name from people where id = x.absent_person)) order by x.starts), '[]')
      from sub_jobs x where x.assigned_sub = me and x.status = 'Filled' and x.ends >= today),
    'history', (select coalesce(jsonb_agg(jsonb_build_object('job_no', x.job_no, 'title', x.title, 'campus', _place(x.campus), 'starts', x.starts, 'ends', x.ends,
        'pay', x.pay_rate, 'days', (select count(*) from generate_series(x.starts, x.ends, interval '1 day') d where extract(isodow from d) between 1 and 5)) order by x.starts desc), '[]')
      from sub_jobs x where x.assigned_sub = me and x.status = 'Filled' and x.ends < today and x.ends >= today - 120),
    'earned_this_year', (select coalesce(sum(x.pay_rate * (select count(*) from generate_series(x.starts, x.ends, interval '1 day') d where extract(isodow from d) between 1 and 5)), 0)
      from sub_jobs x where x.assigned_sub = me and x.status = 'Filled' and x.ends < today and x.starts >= sy),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', _place(u.location)) order by u.name), '[]') from org_units u where u.kind = 'campus' and u.location is not null),
    'cancel_hours', coalesce((_setting('subs_cancel_hours') #>> '{}')::int, 12));
end $$;

create or replace function sub_set_days(p_days date[], p_available boolean) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id();
begin
  if not exists (select 1 from sub_profiles where person = me) then return jsonb_build_object('allowed', false, 'reason', 'Only substitutes set availability.'); end if;
  if exists (select 1 from unnest(p_days) d where d < (now() at time zone _tz())::date) then return jsonb_build_object('allowed', false, 'reason', 'Pick today or later.'); end if;
  if exists (select 1 from sub_jobs x, unnest(p_days) d where not p_available and x.assigned_sub = me and x.status = 'Filled' and d between x.starts and x.ends) then
    return jsonb_build_object('allowed', false, 'reason', 'You have a job on one of those days. Cancel the job first.');
  end if;
  if p_available then delete from sub_unavailable where person = me and day = any (p_days);
  else insert into sub_unavailable (person, day) select me, d from unnest(p_days) d on conflict do nothing; end if;
  return jsonb_build_object('allowed', true, 'days', cardinality(p_days));
end $$;

create or replace function sub_save_profile(p_phone text, p_email text, p_sms_ok boolean, p_email_ok boolean, p_weekdays int[], p_campuses uuid[])
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id();
begin
  if not exists (select 1 from sub_profiles where person = me) then return jsonb_build_object('allowed', false, 'reason', 'Only substitutes have a sub profile.'); end if;
  if p_sms_ok and length(regexp_replace(coalesce(p_phone, ''), '\D', '', 'g')) < 10 then return jsonb_build_object('allowed', false, 'reason', 'Enter a 10-digit mobile number to get texts.'); end if;
  if exists (select 1 from unnest(coalesce(p_weekdays, '{}')) d where d not between 1 and 7) then return jsonb_build_object('allowed', false, 'reason', 'Weekdays are 1 (Monday) to 7 (Sunday).'); end if;
  update sub_profiles set phone = nullif(trim(p_phone), ''), email = nullif(lower(trim(p_email)), ''), sms_ok = coalesce(p_sms_ok, false), email_ok = coalesce(p_email_ok, true),
    weekdays = coalesce(p_weekdays, weekdays), campuses = coalesce(p_campuses, '{}') where person = me;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function sub_accept(p_job uuid) returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if not exists (select 1 from sub_profiles where person = current_person_id()) then return jsonb_build_object('allowed', false, 'reason', 'Only substitutes take sub jobs.'); end if;
  return _sub_take(p_job, current_person_id(), 'App');
end $$;

create or replace function sub_drop(p_job uuid, p_reason text) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); j sub_jobs; hrs int := coalesce((_setting('subs_cancel_hours') #>> '{}')::int, 12); who record;
begin
  select * into j from sub_jobs where id = p_job for update;
  if j.id is null or j.assigned_sub is distinct from me or j.status <> 'Filled' then return jsonb_build_object('allowed', false, 'reason', 'This isn''t one of your jobs.'); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why, so the campus can plan.'); end if;
  if ((j.starts + j.start_time) at time zone _tz()) - now() < make_interval(hours => hrs) then
    return refuse('student.sub.drop', format('It''s within %s hours of the start. Call the campus office at %s so they can cover the class.', hrs, _place(j.campus)), j.job_no);
  end if;
  update sub_jobs set status = 'Open', assigned_sub = null, assigned_at = null, assigned_via = null, confirm_code = null, stage = 'Everyone',
    history = history || jsonb_build_array(jsonb_build_object('at', now(), 'what', 'Sub cancelled', 'sub', me, 'note', p_reason))
  where id = j.id;
  delete from sub_offers where job = j.id and sub = me;
  perform write_audit('student.sub.drop', 'Allowed', j.job_no);
  -- Tell the campus office and the person who's out, then send the job back out
  for who in select distinct p.full_name, p.email from role_assignments a join roles r on r.name = a.role join org_units u on u.id = a.department_id
               join people p on p.id = a.person_id
              where u.kind = 'campus' and u.location = j.campus and r.base in ('Administrative Assistant', 'Principal') and assignment_active(a) and p.email is not null
              union select full_name, email from people where id = j.absent_person and email is not null loop
    perform _queue_email('sub_dropped', null, who.email, who.full_name, 'A sub cancelled: ' || j.title || ', ' || to_char(j.starts, 'Dy Mon FMDD'),
      format(E'%s cancelled %s (%s). The job is open again and was sent to other subs.\n\nReason given: %s', (select full_name from people where id = me), j.job_no, _sub_when(j), p_reason),
      _app_url() || '/#/campus/subs', 'Open the fill board');
  end loop;
  perform _sub_dispatch(j.id);
  return jsonb_build_object('allowed', true);
end $$;

-- Favorites: a teacher's own list, or the campus list
create or replace function sub_favorite(p_sub uuid, p_scope text, p_on boolean) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); camp uuid := campus_of(current_person_id());
begin
  if not exists (select 1 from sub_profiles where person = p_sub) then return jsonb_build_object('allowed', false, 'reason', 'That person isn''t a substitute.'); end if;
  if p_scope = 'campus' then
    if not has_capability(me, 'campus.sub.fill') or camp is null then return refuse('student.sub.favorite', 'Only the campus office keeps the campus favorites list.', p_sub::text); end if;
    if p_on then insert into sub_favorites (sub, campus) select p_sub, camp where not exists (select 1 from sub_favorites where sub = p_sub and campus = camp);
    else delete from sub_favorites where sub = p_sub and campus = camp; end if;
  else
    if p_on then insert into sub_favorites (sub, owner_person) select p_sub, me where not exists (select 1 from sub_favorites where sub = p_sub and owner_person = me);
    else delete from sub_favorites where sub = p_sub and owner_person = me; end if;
  end if;
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- the campus office: fill board
create or replace function _sub_job_visible(j sub_jobs) returns boolean language sql stable security definer set search_path to 'public' as $$
  select has_capability(current_person_id(), 'hr.sub.manage')
      or (has_capability(current_person_id(), 'campus.sub.fill') and j.campus = any (campus_scope(current_person_id())))
      or j.absent_person = current_person_id()
$$;

create or replace function campus_fill_board(p_from date default null, p_to date default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); f date := coalesce(p_from, (now() at time zone _tz())::date); t date := coalesce(p_to, coalesce(p_from, (now() at time zone _tz())::date) + 14);
  contact boolean := has_capability(current_person_id(), 'campus.sub.contact') or has_capability(current_person_id(), 'hr.sub.manage');
begin
  if not (has_capability(me, 'campus.sub.fill') or has_capability(me, 'hr.sub.manage')) then return refuse('student.sub.board', 'You don''t fill sub jobs.', null); end if;
  return jsonb_build_object('allowed', true, 'from', f, 'to', t, 'contact', contact,
    'campuses', (select coalesce(jsonb_agg(_place(c)), '[]') from unnest(campus_scope(me)) c),
    'positions', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'title', p.title, 'campus', _place(p.campus), 'kind', p.sub_kind,
        'holder', (select pe.full_name from position_assignments x join people pe on pe.id = x.person where x.position = p.id and x.ends is null limit 1)) order by p.title), '[]')
      from positions p where p.sub_kind is not null and (p.campus = any (campus_scope(me)) or has_capability(me, 'hr.sub.manage'))),
    'jobs', (select coalesce(jsonb_agg(jsonb_build_object('id', j.id, 'job_no', j.job_no, 'title', j.title, 'kind', j.kind, 'campus', _place(j.campus),
        'starts', j.starts, 'ends', j.ends, 'start_time', to_char(j.start_time, 'FMHH12:MI AM'), 'end_time', to_char(j.end_time, 'FMHH12:MI AM'),
        'portion', j.portion, 'status', j.status, 'stage', j.stage, 'favorites_until', j.favorites_until, 'reason', j.reason, 'notes', j.notes, 'pay', j.pay_rate,
        'absent', (select full_name from people where id = j.absent_person),
        'sub', (select full_name from people where id = j.assigned_sub),
        'sub_phone', case when contact then (select phone from sub_profiles where person = j.assigned_sub) end,
        'via', j.assigned_via, 'confirm_code', j.confirm_code,
        'offers', (select count(*) from sub_offers o where o.job = j.id),
        'opened', (select count(*) from sub_offers o where o.job = j.id and o.opened_at is not null),
        'declined', (select count(*) from sub_offers o where o.job = j.id and o.response = 'Declined'),
        'history', j.history) order by j.starts, j.status <> 'Open', j.start_time), '[]')
      from sub_jobs j where j.starts <= t and j.ends >= f and j.status <> 'Cancelled' and _sub_job_visible(j)));
end $$;

-- Who can take this job, with phone numbers, so the office can call down the list
create or replace function campus_job_subs(p_job uuid) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare j sub_jobs; contact boolean := has_capability(current_person_id(), 'campus.sub.contact') or has_capability(current_person_id(), 'hr.sub.manage');
begin
  select * into j from sub_jobs where id = p_job;
  if j.id is null or not _sub_job_visible(j) or not (has_capability(current_person_id(), 'campus.sub.fill') or has_capability(current_person_id(), 'hr.sub.manage')) then
    return jsonb_build_object('allowed', false, 'reason', 'You can''t see this job.');
  end if;
  return jsonb_build_object('allowed', true, 'contact', contact,
    'subs', (select coalesce(jsonb_agg(x order by x.favorite desc, x.worked_here desc, x.name), '[]') from (
      select p.full_name as name, sp.person as id, case when contact then sp.phone end as phone, case when contact then coalesce(sp.email, p.email) end as email,
        sp.certified, sp.kinds,
        exists (select 1 from sub_favorites f where f.sub = sp.person and (f.owner_person = j.absent_person or f.campus = j.campus)) as favorite,
        (select count(*) from sub_jobs x where x.assigned_sub = sp.person and x.campus = j.campus and x.status = 'Filled' and x.ends < current_date) as worked_here,
        (select o.response from sub_offers o where o.job = j.id and o.sub = sp.person) as response,
        (select o.opened_at is not null from sub_offers o where o.job = j.id and o.sub = sp.person) as opened,
        (select case when o.send_at > now() then 'Queued' else 'Sent' end from sub_offers o where o.job = j.id and o.sub = sp.person) as offer,
        _sub_why_not(j, sp.person) as why_not
      from sub_profiles sp join people p on p.id = sp.person where sp.status = 'Active') x));
end $$;

create or replace function campus_assign_sub(p_job uuid, p_sub uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare j sub_jobs; r jsonb;
begin
  select * into j from sub_jobs where id = p_job;
  if j.id is null or not (has_capability(current_person_id(), 'hr.sub.manage') or (has_capability(current_person_id(), 'campus.sub.fill') and j.campus = any (campus_scope(current_person_id())))) then
    return refuse('student.sub.assign', 'You don''t fill sub jobs for this campus.', p_job::text);
  end if;
  r := _sub_take(p_job, p_sub, 'Office');
  if coalesce((r ->> 'allowed')::boolean, false) and nullif(trim(p_note), '') is not null then
    update sub_jobs set history = history || jsonb_build_array(jsonb_build_object('at', now(), 'what', 'Note', 'note', p_note, 'by', current_person_id())) where id = p_job;
  end if;
  return r;
end $$;

create or replace function campus_post_job(p_position uuid, p_starts date, p_ends date, p_portion text, p_notes text, p_reason text) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare pos positions; j sub_jobs; hrs jsonb := coalesce(_setting('subs_job_hours'), '{}'); por text := coalesce(p_portion, 'Full day');
begin
  select * into pos from positions where id = p_position;
  if pos.id is null then return jsonb_build_object('allowed', false, 'reason', 'Pick a position.'); end if;
  if not (has_capability(current_person_id(), 'hr.sub.manage') or (has_capability(current_person_id(), 'campus.sub.fill') and pos.campus = any (campus_scope(current_person_id())))) then
    return refuse('student.sub.post', 'You don''t post sub jobs for this campus.', pos.code);
  end if;
  if pos.sub_kind is null then return jsonb_build_object('allowed', false, 'reason', 'This position has no sub type set. HR sets it on the position.'); end if;
  if p_starts is null or coalesce(p_ends, p_starts) < p_starts then return jsonb_build_object('allowed', false, 'reason', 'Enter a first day and a last day on or after it.'); end if;
  if p_starts < (now() at time zone _tz())::date then return jsonb_build_object('allowed', false, 'reason', 'Post jobs for today or later.'); end if;
  insert into sub_jobs (position, campus, kind, title, starts, ends, start_time, end_time, portion, notes, reason, absent_person)
  values (pos.id, pos.campus, pos.sub_kind, pos.title, p_starts, coalesce(p_ends, p_starts), coalesce((hrs -> por ->> 0)::time, '07:30'), coalesce((hrs -> por ->> 1)::time, '15:30'),
    por, nullif(trim(p_notes), ''), coalesce(nullif(p_reason, ''), 'Vacancy'),
    case when coalesce(nullif(p_reason, ''), 'Vacancy') <> 'Vacancy'   -- a vacancy covers no one
         then (select x.person from position_assignments x where x.position = pos.id and x.ends is null limit 1) end)
  returning * into j;
  update sub_jobs set pay_rate = _sub_rate(j, null) where id = j.id;
  perform write_audit('student.sub.post', 'Allowed', j.job_no);
  return jsonb_build_object('allowed', true, 'job_no', j.job_no, 'offered', _sub_dispatch(j.id));
end $$;

create or replace function campus_job_action(p_job uuid, p_action text, p_note text default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare j sub_jobs; n int;
begin
  select * into j from sub_jobs where id = p_job;
  if j.id is null or not (has_capability(current_person_id(), 'hr.sub.manage') or (has_capability(current_person_id(), 'campus.sub.fill') and j.campus = any (campus_scope(current_person_id())))) then
    return refuse('student.sub.change', 'You don''t manage sub jobs for this campus.', p_job::text);
  end if;
  if p_action = 'resend' then
    n := _sub_dispatch(j.id);
    return jsonb_build_object('allowed', true, 'offered', n);
  elsif p_action in ('cancel', 'no_sub_needed') then
    if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why.'); end if;
    perform _sub_cancel(j.id, p_note, case when p_action = 'cancel' then 'Cancelled' else 'No sub needed' end);
    return jsonb_build_object('allowed', true);
  elsif p_action = 'release' then
    if j.status <> 'Filled' then return jsonb_build_object('allowed', false, 'reason', 'No sub is booked on this job.'); end if;
    update sub_jobs set status = 'Open', assigned_sub = null, assigned_at = null, assigned_via = null, confirm_code = null, stage = 'Everyone',
      history = history || jsonb_build_array(jsonb_build_object('at', now(), 'what', 'Released', 'sub', j.assigned_sub, 'note', p_note, 'by', current_person_id()))
    where id = j.id;
    delete from sub_offers where job = j.id and sub = j.assigned_sub;
    return jsonb_build_object('allowed', true, 'offered', _sub_dispatch(j.id));
  end if;
  return jsonb_build_object('allowed', false, 'reason', 'Unknown action.');
end $$;

-- ---------------------------------------------------------------- campus leaders: who's out, coverage, approvals, patterns
create or replace function campus_overview(p_day date default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); d date := coalesce(p_day, (now() at time zone _tz())::date); sc uuid[] := campus_scope(current_person_id());
  sy date; may_approve boolean := has_capability(current_person_id(), 'campus.absence.approve');
begin
  if cardinality(sc) = 0 or not has_capability(me, 'campus.absence.view') then return null; end if;
  sy := make_date(extract(year from d)::int - case when extract(month from d) < 8 then 1 else 0 end, 8, 1);
  return jsonb_build_object('day', d, 'campuses', (select jsonb_agg(_place(c)) from unnest(sc) c), 'may_approve', may_approve,
    'staff', (select count(distinct x.person) from position_assignments x join positions p on p.id = x.position where p.campus = any (sc) and x.ends is null),
    'out', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'name', pe.full_name, 'title', pe.title, 'portion', a.portion, 'status', a.status,
        'leave', (select name from leave_types where id = a.leave_type), 'needs_sub', a.needs_sub,
        'sub', (select jsonb_build_object('job_no', j.job_no, 'status', j.status, 'sub', (select full_name from people where id = j.assigned_sub))
                from sub_jobs j where j.absence = a.id and j.status <> 'Cancelled' order by j.posted_at desc limit 1)) order by pe.full_name), '[]')
      from absences a join people pe on pe.id = a.person
     where a.status in ('Requested', 'Approved') and d between a.starts and a.ends and campus_of(a.person) = any (sc)),
    'coverage', (select jsonb_build_object('jobs', count(*), 'filled', count(*) filter (where status = 'Filled'), 'open', count(*) filter (where status = 'Open'),
        'unfilled', count(*) filter (where status = 'Unfilled'))
      from sub_jobs where d between starts and ends and campus = any (sc) and status in ('Open', 'Filled', 'Unfilled')),
    'open_next_2_weeks', (select count(*) from sub_jobs where status = 'Open' and campus = any (sc) and starts between d and d + 14),
    'pending', case when may_approve then (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'name', pe.full_name, 'title', pe.title, 'starts', a.starts, 'ends', a.ends,
        'portion', a.portion, 'workdays', a.workdays, 'leave', (select name from leave_types where id = a.leave_type), 'note', a.note,
        'unpaid_days', a.unpaid_days, 'needs_sub', a.needs_sub,
        'sub', (select jsonb_build_object('job_no', j.job_no, 'status', j.status, 'sub', (select full_name from people where id = j.assigned_sub))
                from sub_jobs j where j.absence = a.id and j.status <> 'Cancelled' order by j.posted_at desc limit 1)) order by a.starts), '[]')
      from absences a join people pe on pe.id = a.person
     where a.status = 'Requested' and a.person <> me and campus_of(a.person) = any (sc)) end,
    -- Patterns worth a conversation: many absences, or most of them next to a weekend
    'patterns', (select coalesce(jsonb_agg(x order by x.days desc), '[]') from (
        select pe.full_name as name, pe.title, sum(a.workdays) as days, count(*) as absences,
          count(*) filter (where extract(isodow from a.starts) in (1, 5) or extract(isodow from a.ends) in (1, 5)) as mon_fri,
          count(*) filter (where a.unpaid_days > 0) as unpaid
        from absences a join people pe on pe.id = a.person
        where a.status = 'Approved' and a.starts >= sy and campus_of(a.person) = any (sc) and a.leave_type not in ('FML', 'ASLT', 'JURY', 'MIL')
        group by pe.full_name, pe.title having count(*) >= 3) x));
end $$;

create or replace function campus_absences(p_from date, p_to date) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare sc uuid[] := campus_scope(current_person_id());
begin
  if not has_capability(current_person_id(), 'campus.absence.view') then return refuse('student.absence.view', 'You don''t see campus absences.', null); end if;
  return jsonb_build_object('allowed', true, 'rows', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'person', a.person, 'name', pe.full_name, 'title', pe.title,
      'starts', a.starts, 'ends', a.ends, 'portion', a.portion, 'workdays', a.workdays, 'status', a.status, 'leave', (select name from leave_types where id = a.leave_type),
      'needs_sub', a.needs_sub, 'unpaid_days', a.unpaid_days,
      'sub', (select jsonb_build_object('job_no', j.job_no, 'status', j.status, 'sub', (select full_name from people where id = j.assigned_sub))
              from sub_jobs j where j.absence = a.id and j.status <> 'Cancelled' order by j.posted_at desc limit 1)) order by a.starts desc, pe.full_name), '[]')
    from absences a join people pe on pe.id = a.person
   where a.starts <= p_to and a.ends >= p_from and campus_of(a.person) = any (sc)));
end $$;

create or replace function campus_staff_list() returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare sc uuid[] := campus_scope(current_person_id()); d date := (now() at time zone _tz())::date;
begin
  if not has_capability(current_person_id(), 'campus.staff.view') then return refuse('student.staff.view', 'You don''t see the campus staff list.', null); end if;
  return jsonb_build_object('allowed', true, 'rows', (select coalesce(jsonb_agg(jsonb_build_object('id', pe.id, 'name', pe.full_name, 'title', p.title, 'campus', _place(p.campus),
      'roles', campus_roles(pe.id), 'email', pe.email,
      'out', exists (select 1 from absences a where a.person = pe.id and a.status in ('Requested', 'Approved') and d between a.starts and a.ends)) order by _place(p.campus), pe.full_name), '[]')
    from position_assignments x join positions p on p.id = x.position join people pe on pe.id = x.person
   where x.ends is null and p.campus = any (sc) and pe.active));
end $$;

-- ---------------------------------------------------------------- My day: what every staff member needs, from their own lens
create or replace function my_training() returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); d date := (now() at time zone _tz())::date; sy int; teacher boolean; hourly boolean; camp boolean;
begin
  sy := extract(year from d)::int - case when extract(month from d) < 8 then 1 else 0 end;
  teacher := 'Teacher' = any (campus_roles(me)) or exists (select 1 from position_assignments x join positions p on p.id = x.position where x.person = me and x.ends is null and p.title ~* 'teacher');
  hourly := exists (select 1 from hr_employees where person = me and pay_type = 'Hourly');
  camp := campus_of(me) is not null;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'title', r.title, 'basis', r.basis, 'renews', r.renews,
      'due', due, 'completed_on', last.completed_on, 'source', last.source,
      'status', case when done then 'Complete' when due < d then 'Overdue' when due <= d + 30 then 'Due soon' else 'To do' end) order by done, due), '[]')
    from training_requirements r
    left join lateral (select t.completed_on, t.source from training_records t where t.person = me and t.requirement = r.id order by t.completed_on desc limit 1) last on true
    cross join lateral (select make_date(sy + case when coalesce(r.due_month, 10) >= 8 then 0 else 1 end, coalesce(r.due_month, 10), least(coalesce(r.due_day, 1), 28)) as due) dd
    cross join lateral (select coalesce(case r.renews when 'Once' then last.completed_on is not null
                                             when 'Every 2 years' then last.completed_on >= make_date(sy - 1, 8, 1)
                                             else last.completed_on >= make_date(sy, 8, 1) end, false) as done) dn
    where r.active and (r.audience = 'All staff' or (r.audience = 'Campus staff' and camp) or (r.audience = 'Teachers' and teacher) or (r.audience = 'Hourly' and hourly)));
end $$;

create or replace function my_pay_stubs(p_limit int default 26) returns jsonb language sql stable security definer set search_path to 'public' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'pay_date', pay_date, 'period_start', period_start, 'period_end', period_end, 'gross', gross, 'net', net,
    'hours', hours, 'earnings', earnings, 'deductions', deductions, 'ytd', ytd, 'source', source) order by pay_date desc), '[]')
  from (select * from pay_stubs where person = current_person_id() order by pay_date desc limit least(coalesce(p_limit, 26), 60)) s
$$;

create or replace function my_day() returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); h jsonb; e hr_employees; rq text := coalesce(_setting('time_clock_required') #>> '{}', 'Hourly'); clock boolean; d date := (now() at time zone _tz())::date;
begin
  if me is null or coalesce(current_level(), 6) = 6 then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see your day.'); end if;
  begin h := my_hr(); exception when others then h := '{}'; end;
  select * into e from hr_employees where person = me;
  clock := e.person is not null and (rq = 'Everyone' or (rq = 'Hourly' and e.pay_type = 'Hourly'));
  return jsonb_build_object('allowed', true,
    'person', coalesce(h -> 'person', (select jsonb_build_object('id', id, 'name', full_name, 'title', title) from people where id = me)),
    'position', h -> 'position', 'calendar', h -> 'calendar', 'credentials', coalesce(h -> 'credentials', '[]'), 'pay', h -> 'pay', 'supervisor', h -> 'supervisor',
    'roles', campus_roles(me), 'campus', _place(campus_of(me)), 'campus_id', campus_of(me),
    'is_sub', exists (select 1 from sub_profiles where person = me),
    'employee', case when e.person is null then null else jsonb_build_object('hire_date', e.hire_date, 'pay_type', e.pay_type, 'trs_member', e.trs_member,
       'trs_service_years', e.trs_service_years, 'years_here', round(((d - e.hire_date) / 365.25)::numeric, 1)) end,
    'stubs', my_pay_stubs(6),
    'leave', (select my_leave(me)),
    'absences', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'starts', a.starts, 'ends', a.ends, 'portion', a.portion, 'status', a.status, 'workdays', a.workdays,
        'leave', (select name from leave_types where id = a.leave_type), 'needs_sub', a.needs_sub, 'unpaid_days', a.unpaid_days,
        'sub', (select jsonb_build_object('job_no', j.job_no, 'status', j.status, 'sub', (select full_name from people where id = j.assigned_sub))
                from sub_jobs j where j.absence = a.id and j.status <> 'Cancelled' order by j.posted_at desc limit 1)) order by a.starts desc), '[]')
      from absences a where a.person = me and a.ends >= d - 90),
    'clock', clock, 'time', case when clock then (select my_time()) end,
    'training', my_training(),
    'caps', my_capabilities('campus'),
    'leader', campus_overview(d),
    'favorites', (select coalesce(jsonb_agg(jsonb_build_object('id', f.sub, 'name', p.full_name)), '[]') from sub_favorites f join people p on p.id = f.sub where f.owner_person = me),
    'sources', (select coalesce(jsonb_object_agg(i.domain, jsonb_build_object('mode', i.mode, 'connector', c.name)), '{}')
      from org_integrations i left join integration_connectors c on c.id = i.connector where i.mode <> 'native'));
end $$;

-- ---------------------------------------------------------------- HR: the substitute pool, training, pay stubs (also used by import and sync)
create or replace function save_substitute(p_email text, p_full_name text, p_phone text, p_kinds text[], p_certified boolean default false,
  p_status text default 'Active', p_cleared_on date default null, p_employee_id text default null, p_status_note text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare pid uuid; em text := lower(trim(p_email)); bad text;
begin
  if not has_capability(current_person_id(), 'hr.sub.manage') then return refuse('people.sub.save', 'Only HR manages the substitute pool.', em); end if;
  if em !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return jsonb_build_object('allowed', false, 'reason', 'Enter a valid email.'); end if;
  select k into bad from unnest(coalesce(p_kinds, '{}')) k where k not in ('Teacher', 'Special education teacher', 'Instructional aide', 'Custodian', 'Cafeteria', 'Office', 'Nurse', 'Bus driver') limit 1;
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', 'Unknown job type: ' || bad); end if;
  if p_status not in ('Active', 'Inactive', 'Do not use') then return jsonb_build_object('allowed', false, 'reason', 'Status is Active, Inactive or Do not use.'); end if;
  select id into pid from people where lower(email) = em limit 1;
  if pid is null then
    insert into people (full_name, title, level, active, email, employee_id) values (trim(p_full_name), 'Substitute', 1, true, em, nullif(trim(p_employee_id), ''))
    returning id into pid;
  end if;
  insert into role_assignments (person_id, department_id, role, starts) values (pid, 'campus_services', 'Substitute', current_date)
    on conflict (person_id, department_id) do nothing;
  insert into sub_profiles (person, phone, email, kinds, certified, status, status_note, cleared_on)
  values (pid, nullif(trim(p_phone), ''), em, coalesce(p_kinds, '{Teacher}'), coalesce(p_certified, false), p_status, p_status_note, p_cleared_on)
  on conflict (person) do update set phone = coalesce(excluded.phone, sub_profiles.phone), kinds = excluded.kinds, certified = excluded.certified,
    status = excluded.status, status_note = excluded.status_note, cleared_on = coalesce(excluded.cleared_on, sub_profiles.cleared_on);
  perform write_audit('people.sub.save', 'Allowed', em);
  return jsonb_build_object('allowed', true, 'id', pid);
end $$;

create or replace function hr_subs() returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare d date := (now() at time zone _tz())::date;
begin
  if not has_capability(current_person_id(), 'hr.sub.manage') then return refuse('people.sub.view', 'Only HR sees the whole substitute pool.', null); end if;
  return jsonb_build_object('allowed', true,
    'subs', (select coalesce(jsonb_agg(jsonb_build_object('id', sp.person, 'name', p.full_name, 'email', coalesce(sp.email, p.email), 'phone', sp.phone, 'kinds', sp.kinds,
        'certified', sp.certified, 'status', sp.status, 'cleared_on', sp.cleared_on, 'sms_ok', sp.sms_ok,
        'jobs_this_year', (select count(*) from sub_jobs x where x.assigned_sub = sp.person and x.status = 'Filled' and x.starts >= d - 365),
        'last_worked', (select max(x.ends) from sub_jobs x where x.assigned_sub = sp.person and x.status = 'Filled' and x.ends < d),
        'booked', (select count(*) from sub_jobs x where x.assigned_sub = sp.person and x.status = 'Filled' and x.ends >= d)) order by p.full_name), '[]')
      from sub_profiles sp join people p on p.id = sp.person),
    'fill_rate', (select jsonb_build_object('jobs', count(*), 'filled', count(*) filter (where status = 'Filled'), 'unfilled', count(*) filter (where status = 'Unfilled'))
      from sub_jobs where starts between d - 30 and d - 1 and status in ('Filled', 'Unfilled')));
end $$;

create or replace function save_training_requirement(p_id text, p_title text, p_basis text, p_audience text, p_due_month int, p_due_day int, p_renews text, p_active boolean default true)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if not _hr_at_least(2) then return refuse('people.training.require', 'HR (Specialist or above) sets required training.', p_id); end if;
  if p_id !~ '^[A-Za-z0-9_-]{2,40}$' then return jsonb_build_object('allowed', false, 'reason', 'The id is 2 to 40 letters, digits, - or _.'); end if;
  if p_audience not in ('All staff', 'Campus staff', 'Teachers', 'Hourly') then return jsonb_build_object('allowed', false, 'reason', 'Audience is All staff, Campus staff, Teachers or Hourly.'); end if;
  if p_renews not in ('Yearly', 'Once', 'Every 2 years') then return jsonb_build_object('allowed', false, 'reason', 'Renews is Yearly, Once or Every 2 years.'); end if;
  insert into training_requirements (id, title, basis, audience, due_month, due_day, renews, active)
  values (p_id, p_title, p_basis, p_audience, p_due_month, p_due_day, p_renews, coalesce(p_active, true))
  on conflict (org_id, id) do update set title = excluded.title, basis = excluded.basis, audience = excluded.audience, due_month = excluded.due_month,
    due_day = excluded.due_day, renews = excluded.renews, active = excluded.active;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function record_training(p_person uuid, p_requirement text, p_completed_on date, p_source text default 'K12 Stack', p_external_id text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if not _hr_at_least(1) then return refuse('people.training.record', 'HR records training completions.', p_requirement); end if;
  if not exists (select 1 from training_requirements where id = p_requirement) then return jsonb_build_object('allowed', false, 'reason', 'Unknown training: ' || p_requirement); end if;
  if p_completed_on > current_date then return jsonb_build_object('allowed', false, 'reason', 'The completion date is in the future.'); end if;
  insert into training_records (person, requirement, completed_on, source, external_id) values (p_person, p_requirement, p_completed_on, coalesce(p_source, 'K12 Stack'), p_external_id);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function import_pay_stub(p_person uuid, p_pay_date date, p_gross numeric, p_net numeric, p_hours numeric, p_deductions jsonb,
  p_earnings jsonb default '[]', p_source text default 'Payroll import', p_external_id text default null, p_period_start date default null, p_period_end date default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if not _hr_at_least(2) then return refuse('people.pay.import', 'HR (Specialist or above) loads pay stubs from payroll.', null); end if;
  if p_net > p_gross then return jsonb_build_object('allowed', false, 'reason', 'Net pay is more than gross pay.'); end if;
  if jsonb_typeof(coalesce(p_deductions, '[]')) <> 'array' then return jsonb_build_object('allowed', false, 'reason', 'Deductions must be a list.'); end if;
  insert into pay_stubs (person, pay_date, period_start, period_end, gross, net, hours, earnings, deductions, source, external_id)
  values (p_person, p_pay_date, p_period_start, p_period_end, p_gross, p_net, p_hours, coalesce(p_earnings, '[]'), coalesce(p_deductions, '[]'), coalesce(p_source, 'Payroll import'),
    coalesce(p_external_id, p_pay_date::text))
  on conflict (person, pay_date, external_id) do update set gross = excluded.gross, net = excluded.net, hours = excluded.hours, earnings = excluded.earnings,
    deductions = excluded.deductions, loaded_at = now();
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- integrations: what each kind of data comes from
create or replace function integrations_state() returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if coalesce(current_level(), 0) < 3 then return refuse('core.integrations.view', 'Directors, chiefs and the System Architect see integrations.', null); end if;
  return jsonb_build_object('allowed', true, 'architect', current_level() = 6,
    'domains', '[{"id":"staff","label":"Staff and positions"},{"id":"pay","label":"Pay stubs, rates and deductions"},{"id":"leave","label":"Leave balances"},
                 {"id":"absences","label":"Absences"},{"id":"substitutes","label":"Substitutes and sub jobs"},{"id":"time","label":"Time and attendance"},
                 {"id":"training","label":"Required training"},{"id":"students","label":"Students and schedules"},{"id":"discipline","label":"Student discipline"},
                 {"id":"purchasing","label":"Requisitions and purchase orders"},{"id":"gl","label":"Budget and general ledger"},{"id":"vendors","label":"Vendors"}]'::jsonb,
    'connectors', (select coalesce(jsonb_agg(to_jsonb(c) order by c.sort), '[]') from integration_connectors c),
    'settings', (select coalesce(jsonb_agg(jsonb_build_object('domain', i.domain, 'connector', i.connector, 'mode', i.mode, 'schedule', i.schedule, 'status', i.status,
        'last_run', i.last_run, 'config', i.config, 'secret_name', i.secret_name, 'set_at', i.set_at, 'set_by', (select full_name from people where id = i.set_by))), '[]')
      from org_integrations i),
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('domain', r.domain, 'connector', r.connector, 'direction', r.direction, 'started_at', r.started_at,
        'finished_at', r.finished_at, 'rows_in', r.rows_in, 'rows_out', r.rows_out, 'errors', r.errors, 'status', r.status) order by r.started_at desc), '[]')
      from (select * from sync_runs order by started_at desc limit 25) r));
end $$;

create or replace function set_integration(p_domain text, p_connector text, p_mode text, p_schedule text, p_config jsonb default '{}', p_secret_name text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare c integration_connectors;
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('core.integrations.set', 'Only the System Architect connects outside systems.', p_domain); end if;
  if p_mode = 'native' then
    delete from org_integrations where domain = p_domain;
    perform write_audit('core.integrations.set', 'Allowed', p_domain || ': K12 Stack is the record');
    return jsonb_build_object('allowed', true);
  end if;
  select * into c from integration_connectors where id = p_connector;
  if c.id is null then return jsonb_build_object('allowed', false, 'reason', 'Pick a system.'); end if;
  if not (p_domain = any (c.domains)) then return jsonb_build_object('allowed', false, 'reason', c.name || ' doesn''t hold that kind of data.'); end if;
  if p_mode not in ('read', 'two_way') then return jsonb_build_object('allowed', false, 'reason', 'Mode is K12 Stack, read from, or two-way.'); end if;
  if exists (select 1 from jsonb_object_keys(coalesce(p_config, '{}')) k where k ~* '(pass|secret|token|key|credential)') then
    return jsonb_build_object('allowed', false, 'reason', 'Don''t put passwords or keys in the settings. Store the credential as a server secret and enter only its name.');
  end if;
  insert into org_integrations (domain, connector, mode, schedule, config, secret_name, status)
  values (p_domain, p_connector, p_mode, coalesce(p_schedule, 'nightly'), coalesce(p_config, '{}'), nullif(trim(p_secret_name), ''), 'Waiting for first sync')
  on conflict (org_id, domain) do update set connector = excluded.connector, mode = excluded.mode, schedule = excluded.schedule, config = excluded.config,
    secret_name = excluded.secret_name, set_by = current_person_id(), set_at = now(),
    status = case when org_integrations.connector = excluded.connector then org_integrations.status else 'Waiting for first sync' end;
  perform write_audit('core.integrations.set', 'Allowed', format('%s: %s from %s, %s', p_domain, p_mode, p_connector, p_schedule));
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- the sweep: favorites window, new eligible subs, unfilled jobs
create or replace function sub_sweep() returns int language plpgsql security definer set search_path to 'public' as $$
declare j record; n int := 0; lt timestamp := now() at time zone _tz();
begin
  update sub_jobs set status = 'Unfilled', history = history || jsonb_build_array(jsonb_build_object('at', now(), 'what', 'Unfilled'))
   where status = 'Open' and (starts < lt::date or (starts = lt::date and start_time < lt::time - interval '1 hour'));
  for j in select id from sub_jobs where status = 'Open' and ends >= lt::date loop
    n := n + _sub_dispatch(j.id);
  end loop;
  return n;
end $$;
create or replace function sub_sweep_all() returns int language plpgsql security definer set search_path to 'public' as $$
declare o uuid; n int := 0;
begin
  for o in select distinct org_id from sub_jobs where status = 'Open' loop
    perform set_config('k12.org', o::text, true);
    n := n + sub_sweep();
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- ---------------------------------------------------------------- bulk import: substitutes, pay stubs, training
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('''substitutes''' in d) = 0 then
    d := replace(d, $x$when 'leave_balances' then$x$, $x$when 'substitutes' then
      perform _ok(save_substitute(_cell(r,'email'), _cell(r,'full_name'), _cell(r,'phone'), string_to_array(coalesce(_cell(r,'job_types'), 'Teacher'), '|'),
        coalesce(_yes(r,'certified'), false), coalesce(_cell(r,'status'), 'Active'), _cell(r,'cleared_on')::date, _cell(r,'employee_id')));
      return 'Saved sub ' || _cell(r,'email');
    when 'pay_stubs' then
      perform _ok(import_pay_stub(_hr_person(_cell(r,'employee_id')), _cell(r,'pay_date')::date, _cell(r,'gross')::numeric, _cell(r,'net')::numeric,
        _cell(r,'hours')::numeric, coalesce(_cell(r,'deductions')::jsonb, '[]'), coalesce(_cell(r,'earnings')::jsonb, '[]'),
        coalesce(_cell(r,'source'), 'Payroll import'), _cell(r,'check_number'), _cell(r,'period_start')::date, _cell(r,'period_end')::date));
      return 'Loaded pay for ' || _cell(r,'employee_id') || ' on ' || _cell(r,'pay_date');
    when 'training_requirements' then
      perform _ok(save_training_requirement(_cell(r,'id'), _cell(r,'title'), _cell(r,'basis'), coalesce(_cell(r,'audience'), 'All staff'),
        _cell(r,'due_month')::int, _cell(r,'due_day')::int, coalesce(_cell(r,'renews'), 'Yearly'), coalesce(_yes(r,'active'), true)));
      return 'Saved training ' || _cell(r,'id');
    when 'training_records' then
      perform _ok(record_training(_hr_person(_cell(r,'employee_id')), _cell(r,'training_id'), _cell(r,'completed_on')::date, coalesce(_cell(r,'source'), 'Training import')));
      return 'Recorded ' || _cell(r,'training_id') || ' for ' || _cell(r,'employee_id');
    when 'leave_balances' then$x$);
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
 ('substitutes', 'Substitutes', 'The substitute pool: who can take which jobs. Each sub signs in with this email and gets job offers by text and email.', 'Human Resources (Specialist+)',
  '[{"name":"email","required":true,"type":"email","help":"The sub signs in with it.","example":"pat.lee@example.org"},
    {"name":"full_name","required":true,"type":"text","help":"","example":"Pat Lee"},
    {"name":"phone","required":false,"type":"phone","help":"Mobile, for job texts.","example":"281-555-0142"},
    {"name":"job_types","required":false,"type":"list with |","help":"Teacher | Special education teacher | Instructional aide | Custodian | Cafeteria | Office | Nurse | Bus driver","example":"Teacher|Instructional aide"},
    {"name":"certified","required":false,"type":"yes | no","help":"Holds a Texas teaching certificate.","example":"no"},
    {"name":"status","required":false,"type":"Active | Inactive | Do not use","help":"","example":"Active"},
    {"name":"cleared_on","required":false,"type":"date YYYY-MM-DD","help":"Fingerprint clearance (TEC 22.0834).","example":"2026-08-01"},
    {"name":"employee_id","required":false,"type":"text","help":"Payroll id, for sub pay.","example":"S20031"}]'::jsonb, 160),
 ('pay_stubs', 'Pay stubs', 'Pay history from the payroll system, so staff see their checks and deductions in My day. Loads again safely: the same check number updates in place.', 'Human Resources (Specialist+)',
  '[{"name":"employee_id","required":true,"type":"text","help":"HR id, as on Core › People.","example":"E10442"},
    {"name":"pay_date","required":true,"type":"date YYYY-MM-DD","help":"","example":"2026-11-25"},
    {"name":"check_number","required":false,"type":"text","help":"Payroll''s check or advice number.","example":"DD-118204"},
    {"name":"period_start","required":false,"type":"date YYYY-MM-DD","help":"","example":"2026-11-01"},
    {"name":"period_end","required":false,"type":"date YYYY-MM-DD","help":"","example":"2026-11-15"},
    {"name":"gross","required":true,"type":"number","help":"","example":"4875.00"},
    {"name":"net","required":true,"type":"number","help":"","example":"3612.40"},
    {"name":"hours","required":false,"type":"number","help":"Hourly staff.","example":""},
    {"name":"deductions","required":false,"type":"JSON list","help":"Each with code, name, amount, pretax.","example":"[{\"code\":\"TRS\",\"name\":\"TRS member\",\"amount\":399.75,\"pretax\":true}]"},
    {"name":"earnings","required":false,"type":"JSON list","help":"Each with code, name, hours, amount.","example":""},
    {"name":"source","required":false,"type":"text","help":"The payroll system.","example":"Skyward"}]'::jsonb, 161),
 ('training_requirements', 'Required training', 'The trainings staff must complete, who must take them, and when they''re due each school year.', 'Human Resources (Specialist+)',
  '[{"name":"id","required":true,"type":"text","help":"Short id that never changes.","example":"CHILD-ABUSE"},
    {"name":"title","required":true,"type":"text","help":"","example":"Child abuse and maltreatment prevention"},
    {"name":"basis","required":false,"type":"text","help":"The law or policy.","example":"TEC 38.0041; FFG(LEGAL)"},
    {"name":"audience","required":false,"type":"All staff | Campus staff | Teachers | Hourly","help":"","example":"All staff"},
    {"name":"due_month","required":false,"type":"1-12","help":"","example":"10"},
    {"name":"due_day","required":false,"type":"1-31","help":"","example":"1"},
    {"name":"renews","required":false,"type":"Yearly | Once | Every 2 years","help":"","example":"Yearly"},
    {"name":"active","required":false,"type":"yes | no","help":"","example":"yes"}]'::jsonb, 162),
 ('training_records', 'Training completions', 'Completions from the district''s training system (for example a learning management system export).', 'Human Resources (Clerk+)',
  '[{"name":"employee_id","required":true,"type":"text","help":"HR id.","example":"E10442"},
    {"name":"training_id","required":true,"type":"required training id","help":"","example":"CHILD-ABUSE"},
    {"name":"completed_on","required":true,"type":"date YYYY-MM-DD","help":"","example":"2026-08-14"},
    {"name":"source","required":false,"type":"text","help":"","example":"Vector Solutions"}]'::jsonb, 163)
on conflict (kind) do nothing;

grant execute on function sub_offer_view(text), sub_offer_respond(text, text) to anon, authenticated;

select _hand_functions_to_app();
