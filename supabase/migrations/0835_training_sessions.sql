-- 0835: training sessions people come to: sign-up, a wait list, sign-in on the day, credit hours and a transcript (rivals audit, December 2026).
-- Employee Stack, Training (campus/Training), described once by the server for the website and the phone:
--   everyone            the sessions they can sign up for, the ones they are in, their hours, what they finished, and a transcript to print
--   whoever offers one  its list, its wait list, its sign-in code, who came and their hours. Human Resources, and anyone who supervises people
--   a supervisor        which of their own staff still owe a required training
-- A seat that opens goes to whoever has waited longest, and they are told. The code is 6 digits, works only around the session's own time, and
-- shows only to whoever leads it. Hours count when the session is finished, for the people who were there.
-- A session can count for a required training (0063, 0834): finishing it then records the finish, and Human Resources alone says so.
-- Hours here are the district's own count. Whether they count toward renewing a certificate is for the person and the State, and no screen says they do.
-- Space: one row for each session and one for each person on it. No timed job.
-- Checks: stacks/people/tests/training_sessions.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0835: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create table training_sessions (
  id uuid primary key default gen_random_uuid(), title text not null, about text, place text not null, starts_at timestamptz not null, ends_at timestamptz not null, seats int check (seats between 1 and 5000),
  hours numeric(5,2) not null default 0 check (hours between 0 and 100), requirement text, leader uuid not null references people(id), code text not null, status text not null default 'Open' check (status in ('Open', 'Finished', 'Called off')),
  created_by uuid references people(id) default current_person_id(), created_at timestamptz not null default now(), check (ends_at > starts_at)
);
select _org_table('training_sessions');
select _legal_hold_guard_on('training_sessions');
alter table training_sessions add constraint training_sessions_requirement foreign key (org_id, requirement) references training_requirements (org_id, id);
create index training_sessions_when on training_sessions (org_id, starts_at); create index training_sessions_leader on training_sessions (leader); create index training_sessions_created_by on training_sessions (created_by); create index training_sessions_req on training_sessions (org_id, requirement);
create table training_signups (
  id uuid primary key default gen_random_uuid(), session uuid not null references training_sessions(id) on delete cascade, person uuid not null references people(id), state text not null check (state in ('In', 'Waiting', 'Left')),
  asked_at timestamptz not null default clock_timestamp(), here_at timestamptz, here_by uuid references people(id), hours numeric(5,2) check (hours between 0 and 100)
);
select _org_table('training_signups');
select _legal_hold_guard_on('training_signups');
create unique index training_signups_once on training_signups (org_id, session, person);
create index training_signups_session on training_signups (session); create index training_signups_person on training_signups (person); create index training_signups_here_by on training_signups (here_by);
revoke all on training_sessions, training_signups from anon, authenticated;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('people.training_seat', 'employee', 'A seat opened in a training you were waiting for', false, '{inapp,email}', 'You have a seat: {what}', '{when}, {where}. If you can''t come, give up your seat so someone else can have it.', '#/campus/training'),
  ('people.training_change', 'employee', 'A training you signed up for changed or was called off', false, '{inapp,email}', '{what}', '{list}', '#/campus/training')
on conflict (topic) do nothing;
-- The weekly notice to a supervisor (0809) opens the list it is about
update notification_topics set link = '#/campus/training' where topic = 'people.training_team' and link = '#/campus/my-team';

-- ---------------------------------------------------------------- who
create function _offers_training() returns boolean language sql stable security definer set search_path = public as $$ select coalesce(_hr_at_least(2) or _desk_may() or _leads_people(current_person_id()), false) $$;
create function _runs_session(s training_sessions) returns boolean language sql stable security definer set search_path = public as $$ select coalesce(current_person_id() in (s.leader, s.created_by) or _hr_at_least(2) or _desk_may(), false) $$;
create function _my_staff_now() returns setof uuid language sql stable security definer set search_path = public as $$
  select x.person from position_assignments mine join positions q on q.reports_to = mine.position join position_assignments x on x.position = q.id
   where mine.person = current_person_id() and mine.starts <= current_date and (mine.ends is null or mine.ends >= current_date) and x.starts <= current_date and (x.ends is null or x.ends >= current_date) and x.person <> mine.person
  union select a.person_id from role_assignments a where a.supervisor = current_person_id() and assignment_active(a) and a.person_id <> current_person_id() $$;
create function _session_when(s training_sessions) returns text language sql stable security definer set search_path = public as $$
  select to_char(s.starts_at at time zone _tz(), 'FMDay, FMMonth FMDD, FMHH12:MI AM') || ' to ' || to_char(s.ends_at at time zone _tz(), case when (s.starts_at at time zone _tz())::date = (s.ends_at at time zone _tz())::date then 'FMHH12:MI AM' else 'FMMonth FMDD, FMHH12:MI AM' end) $$;

-- Seats that are open go to whoever has waited longest. Nothing moves once the session has begun: who is there is who came.
create function _fill_session(p_session uuid) returns int language plpgsql security definer set search_path = public as $$
declare s training_sessions; x training_signups; n int := 0;
begin
  select * into s from training_sessions where id = p_session for update;
  while s.status = 'Open' and s.starts_at > now() and (s.seats is null or (select count(*) from training_signups where session = s.id and state = 'In') < s.seats) loop
    select * into x from training_signups where session = s.id and state = 'Waiting' order by asked_at, id limit 1;
    exit when x.id is null;
    update training_signups set state = 'In' where id = x.id;
    perform notify(x.person, 'people.training_seat', jsonb_build_object('what', s.title, 'when', _session_when(s), 'where', s.place)); n := n + 1;
  end loop;
  return n;
end $$;
-- The hours, and the finish of the required training it counts for, follow whether the person was there. Run again after a correction.
create function _credit_session(p_signup uuid) returns void language plpgsql security definer set search_path = public as $$
declare x training_signups; s training_sessions; mark text;
begin
  select * into x from training_signups where id = p_signup; select * into s from training_sessions where id = x.session; mark := 'session:' || s.id;
  if s.status <> 'Finished' then return; end if;
  if x.here_at is null then delete from training_records where person = x.person and external_id = mark;
  elsif s.requirement is not null and not exists (select 1 from training_records where person = x.person and external_id = mark) then
    insert into training_records (person, requirement, completed_on, source, external_id) values (x.person, s.requirement, (s.starts_at at time zone _tz())::date, 'Session: ' || s.title, mark);
  end if;
end $$;

-- ---------------------------------------------------------------- offering one
create function training_session_save(p_id uuid, p_title text, p_starts timestamptz, p_minutes int, p_place text, p_seats int default null, p_hours numeric default null, p_about text default null, p_requirement text default null, p_leader_email text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s training_sessions; me uuid := current_person_id(); lead_ uuid; hr boolean := _hr_at_least(2) or _desk_may(); id_ uuid; moved boolean; x record; c text;
begin
  if p_id is not null then select * into s from training_sessions where id = p_id for update;
    if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'That session is no longer here.'); end if;
    if not _runs_session(s) then return refuse('people.training.session', 'Whoever offers a session changes it.', p_id::text); end if;
    if s.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', 'That session is over.'); end if;
  elsif not _offers_training() then return refuse('people.training.session', 'Human Resources and people who supervise staff offer training sessions.'); end if;
  if length(coalesce(trim(p_title), '')) not between 3 and 160 then return jsonb_build_object('allowed', false, 'reason', 'Name the session.'); end if;
  if length(coalesce(trim(p_place), '')) not between 2 and 200 then return jsonb_build_object('allowed', false, 'reason', 'Say where it is: a room, or online and how to join.'); end if;
  if p_starts is null or (p_starts < now() and p_starts is distinct from s.starts_at) then return jsonb_build_object('allowed', false, 'reason', 'Choose a day and time that is still to come.'); end if;
  if coalesce(p_minutes, 0) not between 5 and 4320 then return jsonb_build_object('allowed', false, 'reason', 'Say how many minutes it lasts, 5 or more.'); end if;
  if p_seats is not null and p_seats not between 1 and 5000 then return jsonb_build_object('allowed', false, 'reason', 'Seats is a number from 1, or empty for no limit.'); end if;
  if coalesce(p_hours, 0) not between 0 and 100 then return jsonb_build_object('allowed', false, 'reason', 'Credit hours is a number from 0 to 100.'); end if;
  p_requirement := nullif(p_requirement, '');
  if p_requirement is distinct from s.requirement and p_requirement is not null then
    if not hr then return refuse('people.training.session', 'Human Resources (Specialist or above) says what counts for a required training.'); end if;
    if not exists (select 1 from training_requirements where id = p_requirement) then return jsonb_build_object('allowed', false, 'reason', 'That required training is no longer here.'); end if;
  end if;
  lead_ := coalesce(s.leader, me);
  if nullif(trim(p_leader_email), '') is not null then
    select id into lead_ from people where active and lower(email) = lower(trim(p_leader_email)) order by created_at limit 1;
    if lead_ is null then return jsonb_build_object('allowed', false, 'reason', 'Nobody who works here has that email.'); end if;
  end if;
  if p_id is null then
    -- a code no other session has while this one is still to come
    loop c := lpad((('x' || left(md5(gen_random_uuid()::text), 7))::bit(28)::int % 1000000)::text, 6, '0'); exit when not exists (select 1 from training_sessions where code = c and status = 'Open'); end loop;
    insert into training_sessions (title, about, place, starts_at, ends_at, seats, hours, requirement, leader, code) values (trim(p_title), nullif(trim(p_about), ''), trim(p_place), p_starts, p_starts + make_interval(mins => p_minutes), p_seats, coalesce(p_hours, 0), p_requirement, lead_, c) returning id into id_;
  else
    moved := p_starts <> s.starts_at or trim(p_place) <> s.place;
    update training_sessions set title = trim(p_title), about = nullif(trim(p_about), ''), place = trim(p_place), starts_at = p_starts, ends_at = p_starts + make_interval(mins => p_minutes), seats = p_seats, hours = coalesce(p_hours, 0), requirement = p_requirement, leader = lead_ where id = p_id returning * into s;
    id_ := p_id;
    if moved then for x in select person from training_signups where session = p_id and state <> 'Left' loop
      perform notify(x.person, 'people.training_change', jsonb_build_object('what', 'Changed: ' || s.title, 'list', format('It is now %s, %s.', _session_when(s), s.place))); end loop; end if;
    perform _fill_session(p_id);
  end if;
  perform write_audit('people.training.session', 'Allowed', format('%s session "%s"', case when p_id is null then 'offered' else 'changed' end, trim(p_title)));
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
create function training_session_cancel(p_id uuid, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare s training_sessions; x record; n int := 0;
begin
  select * into s from training_sessions where id = p_id for update;
  if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'That session is no longer here.'); end if;
  if not _runs_session(s) then return refuse('people.training.session', 'Whoever offers a session calls it off.', p_id::text); end if;
  if s.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', 'That session is over.'); end if;
  update training_sessions set status = 'Called off' where id = p_id;
  for x in select person from training_signups where session = p_id and state <> 'Left' loop
    perform notify(x.person, 'people.training_change', jsonb_build_object('what', 'Called off: ' || s.title, 'list', concat_ws(' ', format('It was set for %s.', _session_when(s)), nullif(trim(p_why), '')))); n := n + 1; end loop;
  perform write_audit('people.training.session', 'Allowed', format('called off "%s", %s told', s.title, n));
  return jsonb_build_object('allowed', true, 'say', case when n = 0 then 'Called off.' else format('Called off. %s told.', _n_words(n, 'person was', 'people were')) end);
end $$;

-- ---------------------------------------------------------------- going to one
create function training_sign_up(p_session uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); s training_sessions; x training_signups; st text;
begin
  if me is null or not exists (select 1 from people where id = me and active) then return jsonb_build_object('allowed', false, 'reason', 'Training sessions are for people who work here.'); end if;
  select * into s from training_sessions where id = p_session for update;
  if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'That session is no longer here.'); end if;
  if s.status <> 'Open' or s.starts_at <= now() then return jsonb_build_object('allowed', false, 'reason', 'Sign-up for that session is over.'); end if;
  select * into x from training_signups where session = s.id and person = me;
  if x.state in ('In', 'Waiting') then return jsonb_build_object('allowed', true, 'state', x.state, 'say', case x.state when 'In' then 'You have a seat already.' else 'You are on the wait list already.' end); end if;
  st := case when s.seats is null or (select count(*) from training_signups where session = s.id and state = 'In') < s.seats then 'In' else 'Waiting' end;
  insert into training_signups (session, person, state) values (s.id, me, st) on conflict (org_id, session, person) do update set state = excluded.state, asked_at = excluded.asked_at;
  return jsonb_build_object('allowed', true, 'state', st, 'say', case st when 'In' then 'You have a seat.' else 'It is full. You are on the wait list, and you will be told if a seat opens.' end);
end $$;
create function training_give_up(p_session uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare s training_sessions;
begin
  select * into s from training_sessions where id = p_session for update;
  if s.id is null or s.status <> 'Open' or s.starts_at <= now() then return jsonb_build_object('allowed', false, 'reason', 'That session has begun or is over.'); end if;
  update training_signups set state = 'Left' where session = p_session and person = current_person_id() and state <> 'Left';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'You are not on that session.'); end if;
  perform _fill_session(p_session);
  return jsonb_build_object('allowed', true);
end $$;
-- The code is read out in the room. It works from an hour before the session until an hour after it, for anyone who came, signed up or not.
create function training_sign_in(p_code text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); s training_sessions;
begin
  if me is null or not exists (select 1 from people where id = me and active) then return jsonb_build_object('allowed', false, 'reason', 'Training sessions are for people who work here.'); end if;
  -- Ten wrong codes in an hour and it waits, so the code can't be guessed from somewhere else
  if (select count(*) from (select * from audit_log where org_id = current_org() order by id desc limit 3000) l where l.actor = me and l.action = 'people.training.signin' and l.outcome <> 'Allowed' and l.at > now() - interval '1 hour') >= 10 then return jsonb_build_object('allowed', false, 'reason', 'Too many wrong codes. Ask whoever leads the session to sign you in.'); end if;
  select * into s from training_sessions where status = 'Open' and code = regexp_replace(coalesce(p_code, ''), '\D', '', 'g') and now() between starts_at - interval '1 hour' and ends_at + interval '1 hour' for update;
  if s.id is null then return refuse('people.training.signin', 'That isn''t the code of a session going on now. Check it with whoever leads the session.'); end if;
  insert into training_signups (session, person, state, here_at, here_by) values (s.id, me, 'In', now(), me)
    on conflict (org_id, session, person) do update set state = 'In', here_at = coalesce(training_signups.here_at, excluded.here_at), here_by = coalesce(training_signups.here_by, excluded.here_by);
  return jsonb_build_object('allowed', true, 'say', format('You are signed in to %s.', s.title));
end $$;

-- ---------------------------------------------------------------- on the day, and after
create function training_mark_here(p_session uuid, p_person uuid, p_here boolean, p_hours numeric default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare s training_sessions; id_ uuid;
begin
  select * into s from training_sessions where id = p_session for update;
  if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'That session is no longer here.'); end if;
  if not _runs_session(s) then return refuse('people.training.session', 'Whoever leads the session signs people in.', p_session::text); end if;
  if s.status = 'Called off' then return jsonb_build_object('allowed', false, 'reason', 'That session was called off.'); end if;
  if s.starts_at > now() + interval '1 hour' then return jsonb_build_object('allowed', false, 'reason', 'Sign-in opens an hour before it begins.'); end if;
  if s.status = 'Finished' and p_person = current_person_id() and not (_hr_at_least(2) or _desk_may()) then return refuse('people.training.session', 'Someone else changes your own hours after the session is finished.'); end if;
  if p_hours is not null and p_hours not between 0 and 100 then return jsonb_build_object('allowed', false, 'reason', 'Hours is a number from 0 to 100.'); end if;
  if not exists (select 1 from people where id = p_person and active) then return jsonb_build_object('allowed', false, 'reason', 'Choose someone who works here now.'); end if;
  insert into training_signups (session, person, state, here_at, here_by, hours) values (s.id, p_person, 'In', case when p_here then now() end, case when p_here then current_person_id() end, case when p_here then p_hours end)
    on conflict (org_id, session, person) do update set state = 'In', here_at = case when p_here then coalesce(training_signups.here_at, now()) end, here_by = case when p_here then coalesce(training_signups.here_by, excluded.here_by) end, hours = case when p_here then coalesce(p_hours, training_signups.hours) end
    returning id into id_;
  perform _credit_session(id_);
  perform write_audit('people.training.attended', 'Allowed', format('"%s": %s %s', s.title, p_person, case when p_here then concat_ws(', ', 'was there', p_hours || ' hours') else 'was not there' end));
  return jsonb_build_object('allowed', true);
end $$;
create function training_session_finish(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare s training_sessions; n int; x record;
begin
  select * into s from training_sessions where id = p_id for update;
  if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'That session is no longer here.'); end if;
  if not _runs_session(s) then return refuse('people.training.session', 'Whoever leads the session finishes it.', p_id::text); end if;
  if s.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', 'That session is over.'); end if;
  if s.starts_at > now() then return jsonb_build_object('allowed', false, 'reason', 'It hasn''t begun yet.'); end if;
  select count(*) into n from training_signups where session = p_id and here_at is not null;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'Nobody is signed in yet. Sign in the people who came first.'); end if;
  update training_sessions set status = 'Finished' where id = p_id;
  for x in select id from training_signups where session = p_id and here_at is not null loop perform _credit_session(x.id); end loop;
  perform write_audit('people.training.session', 'Allowed', format('finished "%s", %s there', s.title, n));
  return jsonb_build_object('allowed', true, 'say', format('Finished. %s it.', _n_words(n, 'person has credit for', 'people have credit for')));
end $$;

-- ---------------------------------------------------------------- what someone finished: sessions, required trainings and staff courses, once each
create function _training_done(p_person uuid) returns table(on_ date, title text, detail text, hours numeric) language sql stable security definer set search_path = public as $$
  select (s.starts_at at time zone _tz())::date, s.title, concat_ws(', ', 'Session', s.place), coalesce(x.hours, s.hours) from training_signups x join training_sessions s on s.id = x.session where x.person = p_person and x.here_at is not null and s.status = 'Finished'
  union all select r.completed_on, coalesce(q.title, r.requirement), r.source, null from training_records r left join training_requirements q on q.id = r.requirement where r.person = p_person and coalesce(r.external_id, '') not like 'session:%'
  union all select (t.finished_at at time zone _tz())::date, c.title, 'Staff course', null from staff_course_tries t join staff_courses c on c.id = t.course where t.person = p_person and t.passed and t.finished_at is not null and c.requirement is null $$;
create function _hours_words(p numeric) returns text language sql immutable set search_path = public as $$ select trim_scale(p) || case when p = 1 then ' hour' else ' hours' end $$;
create function _training_year(d date) returns int language sql immutable set search_path = public as $$ select extract(year from d)::int - case when extract(month from d) < 8 then 1 else 0 end $$;

create function training_transcript_paper(p_person uuid default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare who uuid := coalesce(p_person, current_person_id()); p people; out jsonb; y record;
begin
  if current_person_id() is null or not (who = current_person_id() or _hr_sees() or _desk_may() or who in (select _my_staff_now())) then return jsonb_build_object('allowed', false, 'reason', 'A transcript is for the person, their supervisor and Human Resources.'); end if;
  select * into p from people where id = who;
  if p.id is null then return jsonb_build_object('allowed', false, 'reason', 'Nobody by that name.'); end if;
  out := _paper('h1', 'Training transcript') || _paper_facts('Name', p.full_name, 'Employee ID', p.employee_id, 'Job title', p.title, 'District', _district_name(), 'Credit hours in all', trim_scale(coalesce((select sum(d.hours) from _training_done(who) d), 0))::text);
  for y in select _training_year(d.on_) yr, sum(d.hours) hrs, jsonb_agg(concat_ws(' · ', to_char(d.on_, 'FMMon FMDD, YYYY'), d.title, d.detail, case when d.hours > 0 then _hours_words(d.hours) end) order by d.on_ desc, d.title) lines from _training_done(who) d group by 1 order by 1 desc loop
    out := out || _paper('h2', y.yr || '-' || (y.yr + 1)) || _paper('p', case when y.hrs > 0 then 'Credit: ' || _hours_words(y.hrs) end) || jsonb_build_array(jsonb_build_object('k', 'list', 'x', y.lines));
  end loop;
  if not exists (select 1 from _training_done(who)) then out := out || _paper('p', 'Nothing finished is on record yet.'); end if;
  return jsonb_build_object('allowed', true, 'title', 'Training transcript, ' || p.full_name, 'made_at', now(), 'blocks', out, 'foot', format('Printed %s by %s from %s''s own records. A year runs from August 1.', to_char(now() at time zone _tz(), 'FMMonth FMDD, YYYY'), _time_name(current_person_id()), _district_name()));
end $$;
-- The sign-in sheet on paper, for a room with no phones
create function training_roster_paper(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare s training_sessions; l jsonb;
begin
  select * into s from training_sessions where id = p_id;
  if s.id is null or not _runs_session(s) then return jsonb_build_object('allowed', false, 'reason', 'The list is for whoever leads the session.'); end if;
  select jsonb_agg(_hire_strip(p.full_name) || coalesce(', ' || p.title, '') || case when x.here_at is not null then ' · signed in ' || to_char(x.here_at at time zone _tz(), 'FMHH12:MI AM') else ' · ____________________' end order by p.full_name) into l from training_signups x join people p on p.id = x.person where x.session = p_id and x.state = 'In';
  return jsonb_build_object('allowed', true, 'title', 'Sign-in sheet, ' || s.title, 'made_at', now(), 'blocks', _paper('h1', s.title) || _paper_facts('When', _session_when(s), 'Where', s.place, 'Led by', _hire_strip((select full_name from people where id = s.leader)), 'Credit hours', trim_scale(s.hours)::text)
    || case when l is null then _paper('p', 'Nobody is signed up.') else jsonb_build_array(jsonb_build_object('k', 'list', 'x', l)) end, 'foot', 'Printed ' || to_char(now() at time zone _tz(), 'FMMonth FMDD, YYYY'));
end $$;

-- ---------------------------------------------------------------- the screen. ref: a session, for whoever runs it or wants to read about it
create function _session_fields(s training_sessions) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(_gc_f('p_title', 'What it is called', 'text', true, s.title), _gc_f('p_starts', 'When it begins', 'datetime', true, to_char(s.starts_at at time zone _tz(), 'YYYY-MM-DD"T"HH24:MI'), '{"as":"iso"}'),
      _gc_f('p_minutes', 'Minutes it lasts', 'number', true, coalesce((extract(epoch from s.ends_at - s.starts_at) / 60)::int, 60)::text, '{"as":"int"}'), _gc_f('p_place', 'Where', 'text', true, s.place, '{"help":"A room, or online and how to join."}'),
      _gc_f('p_seats', 'Seats', 'number', false, s.seats::text, '{"as":"int","help":"Leave it empty for no limit. Past it, people wait in line."}'), _gc_f('p_hours', 'Credit hours', 'number', false, trim_scale(s.hours)::text, '{"as":"number"}'), _gc_f('p_about', 'What it covers', 'long', false, s.about))
    || case when _hr_at_least(2) or _desk_may() then jsonb_build_array(_gc_f('p_requirement', 'Counts for a required training', 'choice', false, s.requirement, jsonb_build_object('none', 'None', 'options', (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', title) order by title), '[]') from training_requirements where active or id = s.requirement)))) else '[]'::jsonb end
    || jsonb_build_array(_gc_f('p_leader_email', 'Email of who leads it', 'email', false, case when s.leader is not null and s.leader <> current_person_id() then (select email from people where id = s.leader) end, '{"help":"Leave it empty if you do."}')) $$;
create function people_training_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); ref text := p_args ->> 'ref'; raw text := nullif(trim(coalesce(p_args ->> 'q', '')), ''); q text; s training_sessions; runs boolean; x training_signups; n_in int; n_wait int; n_here int; blank training_sessions; acts jsonb := '[]'; secs jsonb := '[]'; rows_ jsonb; open_ boolean; y int := _training_year((now() at time zone _tz())::date); hrs numeric; led jsonb; hr boolean := _hr_at_least(2) or _desk_may(); owes int;
begin
  if me is null then return null; end if;
  if ref is not null then
    if ref !~ '^[0-9a-f-]{36}$' then return null; end if;
    select * into s from training_sessions where id = ref::uuid;
    if s.id is null then return null; end if;
    runs := _runs_session(s); select * into x from training_signups where session = s.id and person = me;
    select count(*) filter (where state = 'In'), count(*) filter (where state = 'Waiting'), count(*) filter (where here_at is not null) into n_in, n_wait, n_here from training_signups where session = s.id;
    open_ := s.status = 'Open' and s.starts_at > now();
    if open_ and coalesce(x.state, 'Left') = 'Left' then acts := jsonb_build_array(_gc_a('up', case when s.seats is not null and n_in >= s.seats then 'Join the wait list' else 'Sign up' end, 'training_sign_up', jsonb_build_object('p_session', s.id), '[]', '{"done":"{say}","style":"primary"}'));
    elsif open_ then acts := jsonb_build_array(_gc_a('down', case x.state when 'In' then 'Give up my seat' else 'Leave the wait list' end, 'training_give_up', jsonb_build_object('p_session', s.id), '[]', '{"confirm":"Give up your place?","done":"Done.","style":"destructive"}')); end if;
    if runs then
      if s.status = 'Open' then acts := acts || jsonb_build_array(_gc_a('edit', 'Change it', 'training_session_save', jsonb_build_object('p_id', s.id), _session_fields(s), '{"done":"Saved."}'))
        || case when s.starts_at <= now() then jsonb_build_array(_gc_a('finish', 'Finish and give credit', 'training_session_finish', jsonb_build_object('p_id', s.id), '[]', jsonb_build_object('confirm', format('Give credit to %s signed in? You can still correct one person afterwards.', _n_words(n_here, 'person', 'people')), 'done', '{say}', 'style', 'primary', 'disabled', case when n_here = 0 then 'Nobody is signed in yet.' end))) else '[]'::jsonb end
        || jsonb_build_array(_gc_a('off', 'Call it off', 'training_session_cancel', jsonb_build_object('p_id', s.id), jsonb_build_array(_gc_f('p_why', 'Why, for the people signed up', 'text')), '{"confirm":"Call it off? Everyone signed up is told.","done":"{say}","style":"destructive"}')); end if;
      acts := acts || jsonb_build_array(_gc_print('Print the sign-in sheet', 'training_roster_paper', jsonb_build_object('p_id', s.id)));
      select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', _hire_strip(p.full_name), 'detail', p.title, 'value', case when z.here_at is not null then _hours_words(coalesce(z.hours, s.hours)) end,
          'status', case when z.here_at is not null then 'Here' when z.state = 'Waiting' then 'On the wait list' when s.status = 'Finished' then 'Did not come' else 'Signed up' end, 'tone', case when z.here_at is not null then 'ok' when z.state = 'Waiting' then 'warn' end,
          'actions', case when s.status <> 'Called off' and s.starts_at <= now() + interval '1 hour' then case when z.here_at is null then jsonb_build_array(_gc_a('here', 'Here', 'training_mark_here', jsonb_build_object('p_session', s.id, 'p_person', z.person, 'p_here', true), '[]', '{"done":"Signed in."}'))
            else jsonb_build_array(_gc_a('hours', 'Change the hours', 'training_mark_here', jsonb_build_object('p_session', s.id, 'p_person', z.person, 'p_here', true), jsonb_build_array(_gc_f('p_hours', 'Credit hours', 'number', true, trim_scale(coalesce(z.hours, s.hours))::text, '{"as":"number"}')), '{"done":"Saved."}'),
              _gc_a('not', 'Not here', 'training_mark_here', jsonb_build_object('p_session', s.id, 'p_person', z.person, 'p_here', false), '[]', '{"confirm":"Take away their sign-in and any credit?","done":"Saved.","style":"destructive"}')) end end)) order by z.state = 'Waiting', case when z.state = 'Waiting' then z.asked_at end, p.full_name) into rows_
        from training_signups z join people p on p.id = z.person where z.session = s.id and z.state <> 'Left';
      secs := jsonb_build_array(_gc_sec('Who is on it', rows_, 'Nobody has signed up yet.'));
      if raw is not null and s.status <> 'Called off' and s.starts_at <= now() + interval '1 hour' then
        q := '%' || replace(replace(replace(lower(raw), '\', '\\'), '%', '\%'), '_', '\_') || '%';
        select jsonb_agg(_gc_row(jsonb_build_object('id', 'a' || p.id, 'title', _hire_strip(p.full_name), 'detail', p.title, 'actions', jsonb_build_array(_gc_a('here', 'Here', 'training_mark_here', jsonb_build_object('p_session', s.id, 'p_person', p.id, 'p_here', true), '[]', '{"done":"Signed in."}')))) order by p.full_name) into rows_
          from (select * from people p where p.active and lower(p.full_name) like q and not exists (select 1 from training_signups z where z.session = s.id and z.person = p.id and z.state <> 'Left') order by p.full_name limit 20) p;
        secs := jsonb_build_array(_gc_sec('Came without signing up', rows_, 'Nobody else by that name.')) || secs;
      end if;
    end if;
    return _gc_strip(jsonb_build_object('title', s.title, 'intro', concat_ws(' · ', _session_when(s), s.place), 'back', jsonb_build_object('screen', 'Training', 'label', 'All training'),
      'search', case when runs and s.status <> 'Called off' and s.starts_at <= now() + interval '1 hour' then jsonb_build_object('prompt', 'Find someone who came without signing up', 'q', p_args ->> 'q') end,
      'tiles', jsonb_build_array(_gc_tile('Status', case when s.status = 'Open' and s.starts_at <= now() then 'Going on' else s.status end), _gc_tile('Seats taken', case when s.seats is null then _sc_int(n_in) else format('%s of %s', _sc_int(n_in), _sc_int(s.seats)) end), _gc_tile('Credit hours', trim_scale(s.hours)::text))
        || case when runs then jsonb_build_array(_gc_tile('Waiting', _sc_int(n_wait), case when n_wait > 0 then 'warn' end), _gc_tile('Signed in', _sc_int(n_here))) else '[]'::jsonb end
        || case when runs and s.status = 'Open' then jsonb_build_array(_gc_tile('Sign-in code', substr(s.code, 1, 3) || ' ' || substr(s.code, 4), null, 'Read it out in the room. It works from an hour before.')) else '[]'::jsonb end,
      'actions', acts,
      'sections', jsonb_build_array(_gc_sec('About it', jsonb_build_array(_gc_row(jsonb_build_object('id', 'about', 'title', 'Led by ' || _hire_strip((select full_name from people where id = s.leader)), 'body', s.about, 'detail', 'Counts for ' || (select title from training_requirements where id = s.requirement),
        'status', case x.state when 'In' then case when x.here_at is not null then 'You were there' when s.status = 'Finished' then 'You did not come' else 'You have a seat' end when 'Waiting' then 'You are on the wait list' end))), null, '{"read":true}')) || secs));
  end if;

  -- everyone's page
  select coalesce(sum(d.hours), 0) into hrs from _training_done(me) d where _training_year(d.on_) = y;
  select count(*) into owes from _training_rows(me) t where t.status <> 'Complete';
  if exists (select 1 from training_sessions z where z.status = 'Open' and now() between z.starts_at - interval '1 hour' and z.ends_at + interval '1 hour') then
    acts := jsonb_build_array(_gc_a('code', 'Sign in with the code', 'training_sign_in', '{}', jsonb_build_array(_gc_f('p_code', 'The code read out in the room', 'text', true)), '{"done":"{say}","style":"primary"}')); end if;
  if _offers_training() then acts := acts || jsonb_build_array(_gc_a('new', 'Offer a session', 'training_session_save', '{"p_id":null}', _session_fields(blank), '{"done":"It is on everyone''s Training screen."}')); end if;
  acts := acts || jsonb_build_array(_gc_print('Print my transcript', 'training_transcript_paper', '{}'));
  select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.title, 'detail', concat_ws(' · ', _session_when(z), z.place), 'value', case when z.hours > 0 then _hours_words(z.hours) end, 'status', case u.state when 'In' then case when u.here_at is not null then 'Signed in' else 'You have a seat' end else 'On the wait list' end, 'tone', case u.state when 'In' then 'ok' else 'warn' end,
      'open', jsonb_build_object('screen', 'Training', 'ref', z.id))) order by z.starts_at) into rows_ from training_signups u join training_sessions z on z.id = u.session where u.person = me and u.state <> 'Left' and z.status = 'Open' and z.ends_at > now() - interval '1 day';
  if rows_ is not null then secs := secs || jsonb_build_array(_gc_sec('You are going to', rows_)); end if;
  select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.title, 'detail', concat_ws(' · ', _session_when(z), z.place, 'Counts for ' || r.title), 'value', case when z.hours > 0 then _hours_words(z.hours) end,
      'status', case when z.seats is null then null when z.seats > c.n then _n_words(z.seats - c.n, 'seat left', 'seats left') else 'Full, with a wait list' end, 'tone', case when z.seats <= c.n then 'warn' end, 'open', jsonb_build_object('screen', 'Training', 'ref', z.id),
      'actions', jsonb_build_array(_gc_a('up', case when z.seats <= c.n then 'Join the wait list' else 'Sign up' end, 'training_sign_up', jsonb_build_object('p_session', z.id), '[]', '{"done":"{say}"}')))) order by z.starts_at) into rows_
    from (select * from training_sessions where status = 'Open' and starts_at > now() order by starts_at limit 100) z cross join lateral (select count(*) n from training_signups where session = z.id and state = 'In') c left join training_requirements r on r.id = z.requirement
   where not exists (select 1 from training_signups u where u.session = z.id and u.person = me and u.state <> 'Left');
  secs := secs || jsonb_build_array(_gc_sec('Sessions to sign up for', rows_, 'No session is planned right now.'));
  select jsonb_agg(_gc_row(jsonb_build_object('id', 'l' || z.id, 'title', z.title, 'detail', concat_ws(' · ', _session_when(z), z.place), 'value', format('%s signed up', c.n), 'status', case when z.status = 'Open' and z.ends_at < now() then 'Finish it to give credit' when z.status <> 'Open' then z.status end, 'tone', case when z.status = 'Open' and z.ends_at < now() then 'warn' end,
      'open', jsonb_build_object('screen', 'Training', 'ref', z.id))) order by z.status <> 'Open', case when z.status = 'Open' then z.starts_at end, z.starts_at desc) into led
    from (select * from training_sessions t where (hr or me in (t.leader, t.created_by)) and t.starts_at > now() - interval '1 year' order by t.status <> 'Open', t.starts_at desc limit 60) z cross join lateral (select count(*) n from training_signups where session = z.id and state = 'In') c;
  if led is not null then secs := secs || jsonb_build_array(_gc_sec(case when hr then 'Sessions the district offers' else 'Sessions you offer' end, led)); end if;
  -- a supervisor: who of their own staff still owes one
  select jsonb_agg(_gc_row(jsonb_build_object('id', 's' || t.person, 'title', t.name, 'detail', t.what, 'status', case when t.late > 0 then 'Past due' else 'Still to finish' end, 'tone', case when t.late > 0 then 'bad' else 'warn' end,
      'actions', jsonb_build_array(_gc_print('Print their transcript', 'training_transcript_paper', jsonb_build_object('p_person', t.person))))) order by t.late = 0, t.name) into rows_
    from (select r.person, _hire_strip(min(r.name)) as name, string_agg(r.title || ', due ' || _gc_day(r.due), ' · ' order by r.due, r.title) what, count(*) filter (where r.status = 'Overdue') late from (select m from _my_staff_now() m limit 200) g cross join lateral _training_rows(g.m) r where r.status <> 'Complete' group by r.person) t;
  if exists (select 1 from _my_staff_now()) then secs := secs || jsonb_build_array(_gc_sec('Your staff who still owe a training', rows_, 'Everyone who reports to you is up to date.')); end if;
  select jsonb_agg(_gc_row(jsonb_build_object('id', 'd' || d.o, 'title', d.title, 'detail', concat_ws(' · ', _gc_day(d.on_), d.detail), 'value', case when d.hours > 0 then _hours_words(d.hours) end)) order by d.o) into rows_ from (select *, row_number() over (order by on_ desc, title) o from _training_done(me)) d where d.o <= 40;
  secs := secs || jsonb_build_array(_gc_sec('What you have finished', rows_, 'Nothing yet.', '{"footer":"The newest 40. Your transcript has everything. Took one somewhere else? Send Human Resources the certificate."}'));
  return _gc_strip(jsonb_build_object('intro', 'Training sessions to go to, what you have finished, and your credit hours.', 'private', true,
    'tiles', jsonb_build_array(_gc_tile('Credit hours this year', trim_scale(hrs)::text, null, 'Since August 1'), _gc_tile('Required training to finish', _sc_int(owes), case when owes > 0 then 'warn' end, case when owes > 0 then 'It is on My day and in My courses' end)),
    'actions', acts, 'sections', secs));
end $$;

select _register_provider('screen', 'people.training', 'people', 'people_training_screen(jsonb)', 'campus/Training');
insert into app_menu_screens (stack, screen, needs) values
  ('campus', 'Training', array[]::text[]);
select pg_temp.swap('_campus_app_may(text,text)', $x$if p_screen = 'My courses' then return true; end if;$x$, $x$if p_screen in ('My courses', 'Training') then return true; end if;$x$);
select _register_app_screen('campus', 'Training', 'Employee', 'Training', 'graduationcap', '_campus_app_may(text,text)', 26);
-- Human Resources prints anyone's transcript from the person's row on Required training
do $do$ begin
  perform pg_temp.swap('people_required_training_screen(jsonb)', $x$'p_requirement', x ->> 'id'), done_f, '{"done":"Recorded."}')) end)) order by o) into owes$x$, $x$'p_requirement', x ->> 'id'), done_f, '{"done":"Recorded."}')) || case when raw is not null then jsonb_build_array(_gc_print('Print their transcript', 'training_transcript_paper', jsonb_build_object('p_person', x ->> 'p'))) else '[]'::jsonb end end)) order by o) into owes$x$);
end $do$;

revoke all on function _offers_training(), _runs_session(training_sessions), _my_staff_now(), _session_when(training_sessions), _fill_session(uuid), _credit_session(uuid), _training_done(uuid), _training_year(date), _hours_words(numeric), _session_fields(training_sessions), people_training_screen(jsonb),
  training_session_save(uuid, text, timestamptz, int, text, int, numeric, text, text, text), training_session_cancel(uuid, text), training_sign_up(uuid), training_give_up(uuid), training_sign_in(text), training_mark_here(uuid, uuid, boolean, numeric), training_session_finish(uuid), training_transcript_paper(uuid), training_roster_paper(uuid) from public, anon, authenticated;
grant execute on function training_session_save(uuid, text, timestamptz, int, text, int, numeric, text, text, text), training_session_cancel(uuid, text), training_sign_up(uuid), training_give_up(uuid), training_sign_in(text), training_mark_here(uuid, uuid, boolean, numeric), training_session_finish(uuid), training_transcript_paper(uuid), training_roster_paper(uuid) to authenticated;
select _hand_functions_to_app();
