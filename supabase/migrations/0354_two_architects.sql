-- 0354: at least two System Architects, and the superintendent behind them (2026-12-22).
--
-- The owner's rule (2026-12-22): "You need at least 2 architect roles at all times and the superintendent should have
-- architect access as the third backup. It can just be in their menu and not a major component of what they do but an
-- option in settings to log in as architect."
--
--   Two at all times.  Turning one off, or recording a last day for one, is refused while it would leave fewer than two.
--                      A dismissal or a pause works at once whatever it leaves, and tells the others the same minute.
--                      A new district starts with the one who signed it up, and Core asks for the second until it has one.
--   Someone on staff   can be named without losing their staff record. They step into the work from Settings.
--   The superintendent steps in from Settings, with a reason, for an hour, on the device they are holding. The
--                      System Architects are told, and it is in the audit log. Whoever holds the superintendent's level
--                      is the backup, an acting one included, and it ends the moment they no longer do.
--
-- Stepping in is a second record, as a System Architect's hat always was (0014): while it is on, the person is the
-- System Architect and nobody else. They read no district records, not even the ones the superintendent may, and approve
-- nothing. What they set up in that hour they can't then approve as themselves, and they can't give themselves a role.

-- ------------------------------------------------------------------ what is kept
alter table people add column belongs_to uuid references people(id) on delete cascade;
alter table people add column architect text check (architect in ('Named', 'Backup'));
alter table people add constraint people_architect_record check ((belongs_to is null) = (architect is null) and (belongs_to is null or level = 6));
create unique index people_belongs_to on people (belongs_to) where belongs_to is not null;
comment on column people.belongs_to is 'A System Architect record of someone who also has a staff record (0354). They use it from Settings, an hour at a time.';

create table architect_turns (
  id           uuid primary key default gen_random_uuid(),
  person       uuid not null references people(id) on delete cascade,   -- who stepped in
  as_person    uuid not null references people(id) on delete cascade,   -- the System Architect record they use
  auth_user_id uuid not null,
  session_id   text,                                                    -- the device they stepped in on, and no other
  reason       text,
  started_at   timestamptz not null default now(),
  ends_at      timestamptz not null,
  ended_at     timestamptz
);
create index architect_turns_open on architect_turns (auth_user_id) where ended_at is null;
select _org_table('architect_turns');
revoke all on architect_turns from anon, authenticated;

alter table staff_departures add column keeps_architect boolean not null default false;
alter table staff_pauses add column keeps_architect boolean not null default false;
comment on column staff_departures.keeps_architect is 'Nobody else could have run the district''s setup, so the System Architect account stays on until someone is named (0354).';

create trigger a_who_changed after insert or update or delete or truncate on architect_turns for each statement execute function _who_changed();
alter table architect_turns enable always trigger a_who_changed;

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'two architects: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ who is signed in
-- The body that finds the person stays as it was, under its own name. A turn is looked at only after it has.
do $$ declare def text := replace(pg_get_functiondef('_current_person_id_now()'::regprocedure), E'\r', ''); begin
  execute replace(def, 'FUNCTION public._current_person_id_now()', 'FUNCTION public._signed_in_person()');
end $$;
create function _this_session() returns text
language sql stable security definer set search_path = public as $$ select nullif(auth.jwt() ->> 'session_id', '') $$;

create or replace function _current_person_id_now() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select t.as_person from architect_turns t join people s on s.id = t.person join people b on b.id = t.as_person
      where t.auth_user_id = auth.uid() and t.session_id is not distinct from _this_session()
        and t.person = me.id and t.ended_at is null and t.ends_at > now()
        and b.active and b.level = 6 and (b.architect = 'Named' or s.level = 5)
      order by t.started_at desc limit 1), me.id)
  from (select _signed_in_person() as id) me
$$;

-- Every record of one person: the sign-ins they share (0350), and now a System Architect record that belongs to them
create or replace function _access_records(p_person uuid) returns setof uuid
language sql stable security definer set search_path = public as $$
  with own as (
    select p_person as id
    union select b.person_id from account_hats a join account_hats b on b.auth_user_id = a.auth_user_id where a.person_id = p_person
    union select h.person_id from people p join account_hats h on h.auth_user_id = p.auth_user_id where p.id = p_person
    union select p.id from account_hats a join people p on p.auth_user_id = a.auth_user_id where a.person_id = p_person
    union select p.belongs_to from people p where p.id = p_person and p.belongs_to is not null)
  select id from own union select p.id from people p join own on p.belongs_to = own.id
$$;

-- A System Architect account ends or pauses with the person's staff access now, unless nobody else could run the setup
create or replace function _access_state(p_person uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when not exists (select 1 from staff_departures where status in ('Planned', 'Ended') and ends_at <= now())
     and not exists (select 1 from staff_pauses where resumed_at is null) then null
    when coalesce(l.level, 0) not between 1 and 6 then null
    when exists (select 1 from staff_departures d where d.status in ('Planned', 'Ended') and d.ends_at <= now()
                   and not (l.level = 6 and d.keeps_architect) and d.person in (select _access_records(p_person))) then 'ended'
    when exists (select 1 from staff_pauses s where s.resumed_at is null and not (s.keeps_architect and l.level = 6)
                   and s.person in (select _access_records(p_person))) then 'paused' end
  from (select (select level from people where id = p_person) as level) l
$$;

-- ------------------------------------------------------------------ how many there are
-- One who could step in tomorrow: on, able to sign in, not ended, not paused and not on their way out
create function _architect_ready(p_architect uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select a.active and a.level = 6
      and (case when a.belongs_to is null then a.auth_user_id is not null or a.email is not null or a.demo
                else s.active and s.level between 1 and 5 and _access_state(s.id) is null end)
      and _access_state(a.id) is null
      and not exists (select 1 from staff_departures d where d.status = 'Planned' and d.person in (select _access_records(a.id)))
    from people a left join people s on s.id = a.belongs_to where a.id = p_architect), false)
$$;
-- The district's own System Architects, without this person if one is named. The superintendent is not counted.
create function _architects(p_without uuid default null) returns int
language sql stable security definer set search_path = public as $$
  select count(*)::int from people a
   where a.org_id = current_org() and a.level = 6 and a.active and a.architect is distinct from 'Backup' and _architect_ready(a.id)
     and (p_without is null or a.id not in (select _access_records(p_without)))
$$;
create function _backup_ready(p_without uuid default null) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people s where s.org_id = current_org() and s.level = 5 and s.active
      and (s.auth_user_id is not null or s.email is not null or s.demo) and _access_state(s.id) is null
      and (p_without is null or s.id not in (select _access_records(p_without))))
$$;
-- This person is a System Architect in their own right, not as the superintendent's backup
create function _holds_architect(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people a where a.id in (select _access_records(p_person)) and a.level = 6 and a.active and a.architect is distinct from 'Backup')
$$;
-- Two records of one person: what one set up, the other can't approve
create function _same_person(p_a uuid, p_b uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(p_a = p_b or exists (select 1 from people p where (p.id = p_a and p.belongs_to = p_b) or (p.id = p_b and p.belongs_to = p_a)), false)
$$;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.architect_backup', 'core', 'The superintendent used System Architect access', true, '{inapp,email}',
   '{person} is working as System Architect', '{person} stepped in as System Architect until {until}. Reason given: {reason}', '#/core/overview'),
  ('core.architect_needed', 'core', 'Another System Architect is needed', true, '{inapp,email}',
   'Name another System Architect', 'Your district has {have} and keeps at least two. A System Architect or the superintendent names one in Core, on the Overview screen.', '#/core/overview'),
  ('core.architect_changed', 'core', 'System Architects changed', true, '{inapp,email}',
   '{person} {what}', '{by} made the change. If you didn''t expect it, look at the audit log in Core.', '#/core/overview')
on conflict (topic) do nothing;

-- Tells every System Architect, at the record they read, and the superintendent when asked to
create function _tell_architects(p_topic text, p_data jsonb, p_superintendent boolean default false) returns void
language sql security definer set search_path = public as $$
  select notify(x.id, p_topic, p_data) from (
    select distinct coalesce(a.belongs_to, a.id) as id from people a
     where a.org_id = current_org() and a.level = 6 and a.active and a.architect is distinct from 'Backup'
    union select s.id from people s where p_superintendent and s.org_id = current_org() and s.level = 5 and s.active) x
$$;
create function _tell_if_short() returns void
language plpgsql security definer set search_path = public as $$
declare n int := _architects();
begin
  if n < 2 then
    perform _tell_architects('core.architect_needed', jsonb_build_object('have', case n when 0 then 'no System Architect' else 'one System Architect' end), true);
  end if;
end $$;

-- ------------------------------------------------------------------ naming one, and ending one
create function name_architect(p_email text, p_full_name text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; me uuid := current_person_id(); s people; made uuid; mail text := lower(trim(coalesce(p_email, '')));
begin
  a := authorize('system.architect.name');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if mail !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return jsonb_build_object('allowed', false, 'reason', 'Enter their work email.'); end if;
  select * into s from people where lower(email) = mail;
  if s.id is null then
    if coalesce(trim(p_full_name), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'No one has that email yet. Enter their name too, and they become a System Architect the first time they sign in.'); end if;
    insert into people (email, full_name, title, level, auth_user_id) values (mail, trim(p_full_name), 'System Architect', 6, auth_user_for_email(mail)) returning id into made;
  elsif s.level = 6 then
    if s.active and _access_state(s.id) is null then return jsonb_build_object('allowed', false, 'reason', format('%s is already a System Architect.', s.full_name)); end if;
    if _access_state(s.id) is not null then return refuse('system.architect.name', 'Their access ended or is paused. Human Resources changes that first.', mail); end if;
    update people set active = true where id = s.id;
    made := s.id;
  elsif s.level = 0 then
    return refuse('system.architect.name', 'A trustee can''t be a System Architect.', mail);
  elsif s.level = 5 then
    return refuse('system.architect.name', 'The superintendent is already the backup. Name someone else, so the backup is a third person.', mail);
  elsif not s.active or _access_state(s.id) is not null then
    return refuse('system.architect.name', format('%s''s staff access is off or paused. Choose someone whose access is on.', s.full_name), mail);
  elsif exists (select 1 from staff_departures where person = s.id and status = 'Planned') then
    return refuse('system.architect.name', format('%s is leaving. Choose someone who is staying.', s.full_name), mail);
  else
    select id into made from people where belongs_to = s.id;
    if made is not null and (select active and architect = 'Named' from people where id = made) then
      return jsonb_build_object('allowed', false, 'reason', format('%s is already a System Architect.', s.full_name));
    end if;
    if made is null then
      insert into people (full_name, title, level, belongs_to, architect, demo) values (s.full_name || ' (System Architect)', 'System Architect', 6, s.id, 'Named', s.demo) returning id into made;
    else
      update people set active = true, architect = 'Named', full_name = s.full_name || ' (System Architect)' where id = made;
    end if;
  end if;
  perform _publish('core.architect.named', jsonb_build_object('person', made), null);
  perform _tell_architects('core.architect_changed', jsonb_build_object('person', coalesce(s.full_name, trim(p_full_name)), 'what', 'is now a System Architect',
    'by', (select full_name from people where id = me)));
  return a || jsonb_build_object('id', made, 'have', _architects(), 'from_settings', s.id is not null and s.level between 1 and 5);
end $$;

create function end_architect(p_architect uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; me uuid := current_person_id(); t people;
begin
  a := authorize('system.architect.end');
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into t from people where id = p_architect and level = 6 and architect is distinct from 'Backup';
  if t.id is null or not t.active then return jsonb_build_object('allowed', false, 'reason', 'Choose a System Architect from the list.'); end if;
  if t.id = me or _same_person(t.id, me) then return refuse('system.architect.end', 'You can''t end your own System Architect access. Another one does.', t.full_name); end if;
  if _architects(t.id) < 2 then
    return refuse('system.architect.end', 'A district keeps at least two System Architects. Name another first, then end this one.', t.full_name);
  end if;
  update people set active = false where id = t.id;
  update architect_turns set ended_at = now() where as_person = t.id and ended_at is null;
  perform _publish('core.architect.ended', jsonb_build_object('person', t.id), null);
  perform _tell_architects('core.architect_changed', jsonb_build_object('person', replace(t.full_name, ' (System Architect)', ''), 'what', 'is no longer a System Architect',
    'by', (select full_name from people where id = me)));
  return a || jsonb_build_object('have', _architects());
end $$;

-- ------------------------------------------------------------------ stepping in, from Settings
create function start_architect(p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := _signed_in_person(); p people; rec uuid; why text := left(nullif(trim(coalesce(p_reason, '')), ''), 300); until timestamptz := now() + interval '1 hour'; said text;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if current_person_id() is distinct from me then return jsonb_build_object('allowed', false, 'reason', 'You are already working as System Architect.'); end if;
  select * into p from people where id = me;
  if p.level = 6 then return jsonb_build_object('allowed', false, 'reason', 'You are signed in as System Architect.'); end if;
  if p.level = 5 then
    if why is null then return jsonb_build_object('allowed', false, 'reason', 'Say why, in a few words. The System Architects see it.'); end if;
  elsif not exists (select 1 from people where belongs_to = me and architect = 'Named' and active) then
    return refuse('core.architect.start', 'Only a System Architect, or the superintendent as the backup, can do this.');
  end if;
  if not _mfa_fresh() then return refuse('core.architect.start', 'Enter a code from your authenticator app again first.'); end if;
  if p.level = 5 then
    insert into people (full_name, title, level, belongs_to, architect, demo) values (p.full_name || ' (System Architect backup)', 'System Architect backup', 6, me, 'Backup', p.demo)
      on conflict (belongs_to) where belongs_to is not null do update set active = true;
  end if;
  select id into rec from people where belongs_to = me;
  perform write_audit('core.architect.start', 'Allowed', concat_ws('; ', case when p.level = 5 then 'superintendent as backup' else 'named' end, why));
  perform _publish('core.architect.started', jsonb_build_object('person', me, 'backup', p.level = 5), null);
  update architect_turns set ended_at = now() where auth_user_id = auth.uid() and session_id is not distinct from _this_session() and ended_at is null;
  said := to_char(until at time zone _tz(), 'FMHH12:MI AM');
  if p.level = 5 then
    perform _tell_architects('core.architect_backup', jsonb_build_object('person', p.full_name, 'until', said, 'reason', why));
  end if;
  insert into architect_turns (person, as_person, auth_user_id, session_id, reason, ends_at) values (me, rec, auth.uid(), _this_session(), why, until);
  return jsonb_build_object('allowed', true, 'until', until, 'until_text', said);
end $$;

create function stop_architect() returns jsonb
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  update architect_turns set ended_at = least(now(), ends_at) where auth_user_id = auth.uid() and session_id is not distinct from _this_session() and ended_at is null;
  get diagnostics n = row_count;
  if n > 0 then perform write_audit('core.architect.stop', 'Allowed', null); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- What Settings needs to offer it, and nothing for anyone else
create function my_architect() returns jsonb
language sql stable security definer set search_path = public as $$
  select case when p.id is null then jsonb_build_object('allowed', true, 'may', false)
    else jsonb_build_object('allowed', true,
      'may', p.level = 5 or n.id is not null,
      'kind', case when p.level = 5 then 'Backup' when n.id is not null then 'Named' end,
      'on', t.ends_at is not null, 'until', t.ends_at, 'until_text', to_char(t.ends_at at time zone _tz(), 'FMHH12:MI AM'))
      || case when p.level = 5 or n.id is not null then jsonb_build_object('have', _architects()) else '{}'::jsonb end end
  from (select _signed_in_person() as id) me
  left join people p on p.id = me.id
  left join people n on n.belongs_to = p.id and n.architect = 'Named' and n.active
  left join lateral (select x.ends_at from architect_turns x where x.person = p.id and x.auth_user_id = auth.uid()
      and x.session_id is not distinct from _this_session() and x.ended_at is null and x.ends_at > now() order by x.started_at desc limit 1) t on true
$$;

-- Core › Overview, and the phone while someone is stepping in
create function architects_overview() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or coalesce(current_level(), 0) not in (5, 6) then
    return jsonb_build_object('allowed', false, 'reason', 'Only a System Architect and the superintendent see this.');
  end if;
  return jsonb_build_object('allowed', true, 'have', _architects(), 'least', 2, 'can_change', current_level() = 6,
    'architects', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'name', coalesce(s.full_name, a.full_name), 'email', coalesce(s.email, a.email),
          'on_staff', s.id is not null, 'you', a.id = me or _same_person(a.id, me), 'ready', _architect_ready(a.id),
          'note', case when _access_state(a.id) = 'paused' or _access_state(s.id) = 'paused' then 'Paused'
                       when d.last_day is not null then 'Last day ' || to_char(d.last_day, 'FMMonth FMDD')
                       when a.belongs_to is null and a.auth_user_id is null and not a.demo then 'Hasn''t signed in yet' end) order by coalesce(s.full_name, a.full_name)), '[]')
        from people a left join people s on s.id = a.belongs_to
        left join lateral (select min(x.last_day) last_day from staff_departures x where x.status = 'Planned' and x.person in (select _access_records(a.id))) d on true
       where a.level = 6 and a.active and a.architect is distinct from 'Backup'),
    'backup', (select coalesce(jsonb_agg(jsonb_build_object('name', p.full_name) order by p.full_name), '[]') from people p where p.level = 5 and p.active and _access_state(p.id) is null),
    'used', (select coalesce(jsonb_agg(jsonb_build_object('name', p.full_name, 'at', u.started_at, 'reason', u.reason) order by u.started_at desc), '[]')
               from (select t.* from architect_turns t join people b on b.id = t.as_person where b.architect = 'Backup' order by t.started_at desc limit 5) u join people p on p.id = u.person));
end $$;

-- ------------------------------------------------------------------ the doors that were already there
do $$ begin
  -- The staff form and file can't take the district below two, or turn a staff record into a System Architect's
  perform pg_temp.swap('save_person(text,text,integer,text,text,boolean)', $x$  select last_day into left_on from staff_departures$x$,
    $x$  if pid is not null and pid = (select belongs_to from people where id = me) then
    return refuse('system.people.save', 'This is your own staff record. Another System Architect changes it.', p_email);
  end if;
  if exists (select 1 from people where id = pid and level = 6 and active) and (p_level <> 6 or not coalesce(p_active, true)) and _architects(pid) < 2 then
    return refuse('system.people.save', 'A district keeps at least two System Architects. Name another first, then change this one.', p_email);
  end if;
  if p_level = 6 and exists (select 1 from people where id = pid and level < 6) then
    return refuse('system.people.save', 'They have a staff record. Name them a System Architect in Core, on the Overview screen, and they keep it.', p_email);
  end if;
  select last_day into left_on from staff_departures$x$);
  -- No one gives themselves a role, a permission, an office or an approval by stepping in
  perform pg_temp.swap('_staffing_problem(uuid,text,integer)', 'if p_person = me then', 'if _same_person(p_person, me) then');
  perform pg_temp.swap('set_person_capability(uuid,text,text,text)', 'if p_person = me then', 'if _same_person(p_person, me) then');
  perform pg_temp.swap('assign_role(uuid,text,text,uuid,date)', $x$  if _access_state(p_person) = 'ended' then$x$,
    $x$  if _same_person(p_person, current_person_id()) then return refuse('system.role.assign', 'You can''t assign yourself a role.', p_department); end if;
  if _access_state(p_person) = 'ended' then$x$);
  perform pg_temp.swap('save_org_unit(text,text,text,text,text,text)', $x$. Load people first.'); end if;$x$,
    $x$. Load people first.'); end if;
    if _same_person(head, current_person_id()) then return refuse('system.org.save', 'You can''t put yourself at the head of an office. Another System Architect does.', p_id); end if;$x$);
  perform pg_temp.swap('save_approval_rule(text,text,text,text,integer,text)', $x$    if (select level from people where id = approver) = 6 then$x$,
    $x$    if _same_person(approver, current_person_id()) then return refuse('system.authority.add', 'You can''t name yourself an approver. Another System Architect does.', p_action); end if;
    if (select level from people where id = approver) = 6 then$x$);
  -- A second person is a second person
  perform pg_temp.swap('check_authority(uuid,text,text,numeric,uuid[])', 'if p_person = any(p_creators) then',
    'if p_person = any(p_creators) or exists (select 1 from people x where x.belongs_to = p_person and x.id = any(p_creators)) then');
  perform pg_temp.swap('approve_backup_key(uuid)', 'if k.added_by = me then', 'if _same_person(k.added_by, me) then');
  perform pg_temp.swap('approve_backup_storage()', 'if s.storage_proposed_by = me then', 'if _same_person(s.storage_proposed_by, me) then');
  perform pg_temp.swap('mfa_reset_decide(uuid,boolean)', 'if me in (r.requested_by, r.person_id) then', 'if _same_person(r.requested_by, me) or _same_person(r.person_id, me) then');

  -- Leaving: a planned last day waits for a replacement; an ending or a pause doesn't
  perform pg_temp.swap('record_departure_notice(uuid,date,date,text)', $x$  if why is not null then return refuse($x$,
    $x$  if why is null then why := _architect_leaving(p_person); end if;
  if why is not null then return refuse($x$);
  perform pg_temp.swap('terminate_employee(uuid,date,text)', $x$  if _access_end(p_last_day) > now() then$x$,
    $x$  if _access_end(p_last_day) > now() and _architect_leaving(p_person) is not null then return refuse('people.employee.terminate', _architect_leaving(p_person), p_person::text); end if;
  if _access_end(p_last_day) > now() then$x$);
  perform pg_temp.swap('_finish_departure(uuid)', 'who uuid; auth uuid;', 'who uuid; auth uuid; held boolean; keeps boolean;');
  perform pg_temp.swap('_finish_departure(uuid)', $x$  update staff_departures set status = 'Ended', finished_at = now() where id = d.id;$x$,
    $x$  held := _holds_architect(d.person);
  keeps := held and _architects(d.person) = 0 and not _backup_ready(d.person);
  update staff_departures set status = 'Ended', finished_at = now(), keeps_architect = keeps where id = d.id;$x$);
  perform pg_temp.swap('_finish_departure(uuid)', $x$  -- The record of their second sign-in step, unless$x$,
    $x$  if not keeps then
    update people set active = false where level = 6 and active and id in (select _access_records(d.person));
    update architect_turns set ended_at = now() where ended_at is null and person in (select _access_records(d.person));
  end if;
  if held then perform _tell_if_short(); end if;
  -- The record of their second sign-in step, unless$x$);
  perform pg_temp.swap('pause_access(uuid,text)', $x$  insert into staff_pauses (person, reason, paused_by) values (p_person, left(trim(p_reason), 500), current_person_id());$x$,
    $x$  insert into staff_pauses (person, reason, paused_by, keeps_architect) values (p_person, left(trim(p_reason), 500), current_person_id(),
    _holds_architect(p_person) and _architects(p_person) = 0 and not _backup_ready(p_person));
  if _holds_architect(p_person) then perform _tell_if_short(); end if;$x$);
  perform pg_temp.swap('_departure_flags(uuid)', $x$    select 4, 'Also has a System Architect account, which stays on. Another System Architect turns it off in Core.'
      from _access_records(p_person) x join people p on p.id = x where p.level = 6 and p.active having count(*) > 0) z$x$,
    $x$    select 4, 'Is a System Architect. That access ends with the rest.' where _holds_architect(p_person)
    union all
    select 5, 'Nobody else could run the district''s setup, so their System Architect account stayed on. Name another in Core, then end it.'
      from staff_departures d where d.person = p_person and d.status = 'Ended' and d.keeps_architect and _holds_architect(p_person)) z$x$);
  -- Who is signed in says when a turn ends, so the website can show it on every screen
  perform pg_temp.swap('whoami()', $x$    'renter_org', (select$x$, $x$    'architect_until', (select t.ends_at from architect_turns t where t.as_person = current_person_id() and t.auth_user_id = auth.uid()
        and t.session_id is not distinct from _this_session() and t.ended_at is null and t.ends_at > now() order by t.started_at desc limit 1),
    'renter_org', (select$x$);
end $$;

-- Null when this person may be given a last day; otherwise what has to happen first
create function _architect_leaving(p_person uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when _holds_architect(p_person) and _architects(p_person) < 2
    then 'They are a System Architect, and a district keeps at least two. A System Architect or the superintendent names another in Core first. To stop their access today, use End access now.' end
$$;

-- A record nobody is using is off, so it is in no list of people
create or replace function _close_turns() returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  update architect_turns set ended_at = ends_at where ended_at is null and ends_at <= now();
  get diagnostics n = row_count;
  update people b set active = false where b.architect = 'Backup' and b.active and not exists (select 1 from architect_turns t where t.as_person = b.id and t.ended_at is null);
  return n;
end $$;
do $$ begin
  perform pg_temp.swap('sweep_all_organizations()', $x$'access', hr_access_sweep(),$x$, $x$'access', hr_access_sweep(), 'architect_turns', _close_turns(),$x$);
  perform pg_temp.swap('stop_architect()', $x$  if n > 0 then perform write_audit$x$, $x$  perform _close_turns();
  if n > 0 then perform write_audit$x$);
end $$;
revoke all on function _this_session(), _signed_in_person(), _architect_ready(uuid), _architects(uuid), _backup_ready(uuid), _holds_architect(uuid), _same_person(uuid, uuid),
  _tell_architects(text, jsonb, boolean), _tell_if_short(), _architect_leaving(uuid), _close_turns() from public, anon, authenticated;

select _hand_functions_to_app();
