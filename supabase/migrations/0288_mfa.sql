-- 0288 A second sign-in step (multi-factor authentication) for staff, checked on the server.
-- Founder, 2026-12-21: "We need to work on backups and MFA. Allow for local backup setting and incorporate MFA."
--
-- How it works (Supabase Auth, https://supabase.com/docs/guides/auth/auth-mfa, read 2026-12-21):
--   * A person adds an authenticator app (TOTP) through Supabase Auth's own MFA API (enroll, challenge, verify). TOTP is
--     free on every Supabase plan. Supabase gives no recovery codes; a person may add up to 10 factors, so the app asks
--     everyone to add a second one as a spare.
--   * Once the code is checked, the session's token says aal2 ("Authenticator Assurance Level 2"); before that, aal1.
--     The token is signed by Supabase Auth, so the browser can't claim aal2.
--
-- Where it is enforced: inside current_person_id(), next to the district's sign-in rules (0143). A session that must
-- pass the second step and hasn't is no staff member anywhere on the server: every read policy and every server
-- function sees nobody. The screens only follow. Demo sessions (anonymous, synthetic data) are unchanged.
--
-- Who must use it: whoever is in a group the district requires. Defaults: admin (System Architect, Superintendent,
-- every chief) and finance (Purchasing, Payroll, Accounts Payable and the chief over them). Admin can't be turned off.
-- Anyone who has turned it on for themselves must use it from then on, whatever their role, so a stolen Google sign-in
-- can't simply skip the step. Every district gets 14 days to set it up, counted from this migration for districts that
-- already exist and from the day a new district is made: until then people who must use it are asked at every sign-in
-- and may wait. The System Architect can shorten or end the window (save_mfa_rules).
--
-- Why K12 Stack keeps its own list of who has turned it on (mfa_people) instead of reading auth.mfa_factors: k12_app
-- can't read the auth schema's tables, and a trusted reader would join the reviewed cross-district list, which needs
-- the owner's approval (CLAUDE.md, Organizations). The list is written only from a session whose signed token says aal2.
--
-- Recovery that doesn't weaken it: there are no recovery codes to steal. A lost phone is fixed by the spare factor, or by
-- a reset that two different administrators approve (neither may be the person), after checking who the person is in
-- person or on a video call. The reset is logged, the person is told, and they must set up a new factor at once.
--
-- Fresh second step for sensitive actions (_mfa_fresh): the backup download, MFA rules and resets ask that the second
-- step was passed within the last few minutes (amr claim, method totp).

-- ------------------------------------------------------------------ the district's rule
create table org_mfa (
  require_groups text[] not null default '{admin,finance}'
                 check (require_groups <@ array['admin', 'finance', 'hr', 'student_records', 'technology', 'all']
                        and 'admin' = any (require_groups)),
  enroll_by      timestamptz,                 -- until then, people who must use it may wait; null = required now
                                              -- (no row: 14 days after the district was made, see _mfa_rule)
  fresh_minutes  int not null default 15 check (fresh_minutes between 5 and 60),
  saved_by       uuid references people(id),
  saved_at       timestamptz not null default now()
);
select _org_table('org_mfa');
alter table org_mfa add primary key (org_id);
create policy org_mfa_read on org_mfa for select to authenticated using ((select auth.uid()) is not null);
-- Everyone signed in reads it already; the superintendent's read-only seat gets its own rule, as every staff-read table does (0224).
create policy superintendent_reads on org_mfa for select to authenticated using ((select reads_all()));

-- Districts that exist today get 14 days to set it up.
insert into org_mfa (org_id, enroll_by) select id, now() + interval '14 days' from organizations on conflict do nothing;

-- Who has turned it on (one row per sign-in account in each district). Written only from an aal2 session.
create table mfa_people (
  auth_user_id      uuid not null,
  first_verified_at timestamptz not null default now(),
  last_verified_at  timestamptz not null default now()
);
select _org_table('mfa_people');
alter table mfa_people add primary key (org_id, auth_user_id);
-- No read policy: server functions only.

-- ------------------------------------------------------------------ the token
create or replace function _mfa_aal() returns text language sql stable set search_path = public as $$
  select coalesce(nullif(auth.jwt() ->> 'aal', ''), 'aal1')
$$;

-- Was the second step passed within the last p_minutes? Demo sessions in a demo district pass: they are anonymous,
-- the data is synthetic, and the demo has to show the screens.
create or replace function _mfa_fresh(p_minutes int default null) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare mins int := coalesce(p_minutes, (select fresh_minutes from org_mfa where org_id = current_org()), 15);
begin
  if coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false)
     and exists (select 1 from demo_sessions where auth_user_id = auth.uid()) and demo_mode() then
    return true;
  end if;
  if _mfa_aal() <> 'aal2' then return false; end if;
  return exists (
    select 1 from jsonb_array_elements(coalesce(auth.jwt() -> 'amr', '[]'::jsonb)) e
     where e ->> 'method' in ('totp', 'phone', 'webauthn')
       and (e ->> 'timestamp')::bigint >= extract(epoch from now() - make_interval(mins => mins))::bigint);
end $$;

-- ------------------------------------------------------------------ who must use it
create or replace function _mfa_groups(p_person uuid) returns text[]
language sql stable security definer set search_path = public as $$
  select array_remove(array[
    case when p.level in (5, 6) or chief_over(p.id, null) then 'admin' end,
    case when exists (select 1 from role_assignments a where a.person_id = p.id and assignment_active(a)
                       and a.department_id = any (app_departments('business_office')))
           or exists (select 1 from unnest(app_departments('business_office')) d where chief_over(p.id, d)) then 'finance' end,
    case when exists (select 1 from role_assignments a where a.person_id = p.id and assignment_active(a)
                       and a.department_id = any (app_departments('hr')))
           or exists (select 1 from unnest(app_departments('hr')) d where chief_over(p.id, d)) then 'hr' end,
    case when exists (select 1 from role_assignments a where a.person_id = p.id and assignment_active(a)
                       and a.department_id = 'student_services')
           or chief_over(p.id, 'student_services') then 'student_records' end,
    case when exists (select 1 from role_assignments a where a.person_id = p.id and assignment_active(a)
                       and a.department_id = any (app_departments('technology')))
           or exists (select 1 from unnest(app_departments('technology')) d where chief_over(p.id, d)) then 'technology' end,
    case when p.level between 1 and 6 then 'all' end], null)
  from people p where p.id = p_person
$$;

-- The rule for the person's district, with the defaults when the district saved none.
create or replace function _mfa_rule(p_person uuid) returns org_mfa
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select m from org_mfa m where m.org_id = (select org_id from people where id = p_person)),
    (select row(array['admin', 'finance'], o.created_at + interval '14 days', 15, null, now(), o.id)::org_mfa
       from organizations o where o.id = (select org_id from people where id = p_person)))
$$;

create or replace function _mfa_required(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(_mfa_groups(p_person) && (_mfa_rule(p_person)).require_groups, false)
$$;

-- What this session still owes before p_person counts as signed in: null (nothing), 'verify' (enter a code) or
-- 'enroll' (set it up). Pure: no logging, so it can sit in current_person_id(). The aal2 check comes first, so a
-- session that passed the second step pays nothing more.
create or replace function _mfa_need(p_person uuid) returns text
language plpgsql stable security definer set search_path = public as $$
declare r org_mfa;
begin
  if _mfa_aal() = 'aal2' then return null; end if;
  if exists (select 1 from mfa_people m join people p on p.org_id = m.org_id
              where p.id = p_person and m.auth_user_id = auth.uid()) then
    return 'verify';
  end if;
  if not _mfa_required(p_person) then return null; end if;
  r := _mfa_rule(p_person);
  if r.enroll_by is not null and now() < r.enroll_by then return null; end if;
  return 'enroll';
end $$;

-- current_person_id (0143) with the second step on the two staff branches. Demo sessions unchanged.
create or replace function current_person_id() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select h.person_id from account_hats h join people p on p.id = h.person_id
      where h.auth_user_id = auth.uid() and h.active and p.active and _sign_in_refusal() is null
        and _mfa_need(h.person_id) is null),
    (select id from people where auth_user_id = auth.uid() and active and _sign_in_refusal() is null
        and _mfa_need(id) is null
      order by level desc limit 1),
    (select p.id from demo_sessions s join demo_personas d on d.key = s.persona
       join people p on (p.id = d.person or p.template_id = d.person)
      where s.auth_user_id = auth.uid() and p.active and p.demo and demo_mode()
      order by (p.template_id is not null) desc limit 1))
$$;

-- The staff records this sign-in account holds in the current district (hats included).
create or replace function _mfa_my_people() returns setof uuid
language sql stable security definer set search_path = public as $$
  select p.id from people p where p.auth_user_id = auth.uid() and p.active
  union
  select h.person_id from account_hats h join people p on p.id = h.person_id
   where h.auth_user_id = auth.uid() and h.active and p.active
$$;

-- Record that this account passed the second step (only an aal2 token can).
create or replace function _mfa_note() returns boolean
language plpgsql security definer set search_path = public as $$
declare first boolean;
begin
  if auth.uid() is null or _mfa_aal() <> 'aal2' or not exists (select 1 from _mfa_my_people()) then return false; end if;
  first := not exists (select 1 from mfa_people where auth_user_id = auth.uid());
  insert into mfa_people (auth_user_id) values (auth.uid())
    on conflict (org_id, auth_user_id) do update set last_verified_at = now();
  if first then perform write_audit('core.mfa.enrolled', 'Allowed', 'Second sign-in step turned on'); end if;
  return true;
end $$;

-- Session start: is this sign-in allowed here, and does it still owe the second step?
--   {allowed: true}                                    nothing owed
--   {allowed: true, mfa: 'soon', enroll_by}            must set it up by that date; may wait for now
--   {allowed: false, mfa: 'verify' | 'enroll', reason} show the code screen or the set-up screen; don't sign out
--   {allowed: false, reason}                           the district's sign-in rules refuse it (0143): sign out
create or replace function check_sign_in() returns jsonb language plpgsql security definer set search_path = public as $$
declare why text; need text; soon timestamptz;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    return jsonb_build_object('allowed', true);
  end if;
  if not exists (select 1 from people where auth_user_id = auth.uid() and active) then
    return jsonb_build_object('allowed', true);           -- not staff: candidates, renters, families
  end if;
  why := _sign_in_refusal();
  if why is not null then
    return refuse('system.sign_in.check', why, (_sign_in_claims() - 'tenant')::text);
  end if;
  if _mfa_aal() = 'aal2' then
    perform _mfa_note();
    return jsonb_build_object('allowed', true, 'aal', 'aal2');
  end if;
  select case when bool_or(n = 'verify') then 'verify' when bool_or(n = 'enroll') then 'enroll' end into need
    from (select _mfa_need(id) n from _mfa_my_people() id) x;
  if need = 'verify' then
    return jsonb_build_object('allowed', false, 'mfa', 'verify', 'reason', 'Enter the code from your authenticator app.');
  elsif need = 'enroll' then
    return jsonb_build_object('allowed', false, 'mfa', 'enroll',
      'reason', 'Your role needs a second sign-in step. Set up an authenticator app to continue.');
  end if;
  select min((_mfa_rule(id)).enroll_by) into soon from _mfa_my_people() id where _mfa_required(id);
  if soon is not null then
    return jsonb_build_object('allowed', true, 'mfa', 'soon', 'enroll_by', soon,
      'reason', 'Your role needs a second sign-in step. Set it up before ' || to_char(soon at time zone 'America/Chicago', 'FMMonth FMDD') || '.');
  end if;
  return jsonb_build_object('allowed', true);
end $$;
grant execute on function check_sign_in() to authenticated;

-- The signed-in account's own second step: what the screens show. Works before the second step is passed.
create or replace function mfa_status() returns jsonb language plpgsql security definer set search_path = public as $$
declare ids uuid[]; groups text[]; req boolean; r org_mfa; on_ boolean;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    return jsonb_build_object('staff', false, 'aal', _mfa_aal());
  end if;
  select array_agg(id) into ids from _mfa_my_people() id;
  if ids is null then return jsonb_build_object('staff', false, 'aal', _mfa_aal()); end if;
  select array_agg(distinct g) into groups from unnest(ids) i, unnest(_mfa_groups(i)) g;
  req := exists (select 1 from unnest(ids) i where _mfa_required(i));
  r := _mfa_rule(ids[1]);
  on_ := exists (select 1 from mfa_people where auth_user_id = auth.uid());
  return jsonb_build_object(
    'staff', true, 'aal', _mfa_aal(), 'turned_on', on_, 'required', req,
    'groups', coalesce(groups, '{}'), 'district_requires', r.require_groups, 'enroll_by', r.enroll_by,
    'fresh', _mfa_fresh(), 'fresh_minutes', r.fresh_minutes,
    'can_turn_off', on_ and not req,
    'last_verified_at', (select last_verified_at from mfa_people where auth_user_id = auth.uid()));
end $$;
grant execute on function mfa_status() to authenticated;

-- Called by the app right after a code checks out (the token is now aal2).
create or replace function mfa_verified() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _mfa_note() then
    return jsonb_build_object('allowed', false, 'reason', 'Enter a code from your authenticator app first.');
  end if;
  return jsonb_build_object('allowed', true);
end $$;
grant execute on function mfa_verified() to authenticated;

-- Before removing the last factor: someone whose role doesn't need it may turn it off, right after passing it.
create or replace function mfa_turn_off() returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'You are not signed in.'); end if;
  if not _mfa_fresh(10) then
    return refuse('core.mfa.turn_off', 'Enter a code from your authenticator app again, then turn it off.');
  end if;
  if exists (select 1 from _mfa_my_people() id where _mfa_required(id)) then
    return refuse('core.mfa.turn_off', 'Your role needs a second sign-in step, so it stays on. You can replace the app, but keep at least one.');
  end if;
  delete from mfa_people where auth_user_id = auth.uid();
  perform write_audit('core.mfa.turn_off', 'Allowed', 'Second sign-in step turned off');
  perform notify(me, 'core.mfa_changed', jsonb_build_object('what', 'turned off'));
  return jsonb_build_object('allowed', true);
end $$;
grant execute on function mfa_turn_off() to authenticated;

-- ------------------------------------------------------------------ the district's rule, set by the System Architect
create or replace function mfa_rules() returns jsonb language sql stable security definer set search_path = public as $$
  select case when current_level() = 6 or core_admin() then
    jsonb_build_object(
      'require_groups', coalesce((select require_groups from org_mfa where org_id = current_org()), array['admin', 'finance']),
      'enroll_by', (_mfa_rule(current_person_id())).enroll_by,
      'fresh_minutes', coalesce((select fresh_minutes from org_mfa where org_id = current_org()), 15),
      'groups', jsonb_build_array(
        jsonb_build_object('id', 'admin', 'label', 'Administrators', 'help', 'System Architect, Superintendent and every chief. Always required.', 'locked', true),
        jsonb_build_object('id', 'finance', 'label', 'Finance', 'help', 'Purchasing, Payroll, Accounts Payable and the chief over them.'),
        jsonb_build_object('id', 'hr', 'label', 'Human Resources', 'help', 'Human Resources staff and their chief.'),
        jsonb_build_object('id', 'student_records', 'label', 'Student Records', 'help', 'Student Services staff and their chief.'),
        jsonb_build_object('id', 'technology', 'label', 'Information Technology', 'help', 'IT staff and their chief.'),
        jsonb_build_object('id', 'all', 'label', 'Everyone on staff', 'help', 'Every staff sign-in.')),
      'turned_on', (select count(*) from mfa_people where org_id = current_org()),
      'must_but_not_on', (select count(*) from people p where p.active and not p.demo and p.auth_user_id is not null
                             and _mfa_required(p.id)
                             and not exists (select 1 from mfa_people m where m.auth_user_id = p.auth_user_id)))
  else jsonb_build_object('allowed', false, 'reason', 'Only administrators see the sign-in rules.') end
$$;
grant execute on function mfa_rules() to authenticated;

create or replace function save_mfa_rules(p_groups text[], p_enroll_by timestamptz default null, p_fresh_minutes int default 15)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; g text[];
begin
  a := authorize('system.sign_in.configure');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _mfa_fresh() then
    return refuse('system.sign_in.configure', 'Enter a code from your authenticator app again before changing these rules.');
  end if;
  g := (select array_agg(distinct lower(trim(x))) from unnest(coalesce(p_groups, '{}')) x where trim(x) <> '');
  g := array(select distinct x from unnest(coalesce(g, '{}') || array['admin']) x);
  if exists (select 1 from unnest(g) x where x not in ('admin', 'finance', 'hr', 'student_records', 'technology', 'all')) then
    return refuse('system.sign_in.configure', 'Choose from administrators, finance, human resources, student records, information technology or everyone.');
  end if;
  if p_fresh_minutes is null or p_fresh_minutes not between 5 and 60 then
    return refuse('system.sign_in.configure', 'Ask again for the code between 5 and 60 minutes after it was entered.');
  end if;
  if p_enroll_by is not null and p_enroll_by > now() + interval '90 days' then
    return refuse('system.sign_in.configure', 'Give people at most 90 days to set it up.');
  end if;
  insert into org_mfa (require_groups, enroll_by, fresh_minutes, saved_by)
    values (g, p_enroll_by, p_fresh_minutes, current_person_id())
    on conflict (org_id) do update set require_groups = excluded.require_groups, enroll_by = excluded.enroll_by,
      fresh_minutes = excluded.fresh_minutes, saved_by = excluded.saved_by, saved_at = now();
  perform write_audit('system.sign_in.configure', 'Allowed',
    format('mfa groups=%s; enroll_by=%s; fresh=%s', array_to_string(g, ','), coalesce(p_enroll_by::text, 'now'), p_fresh_minutes));
  return a || jsonb_build_object('require_groups', g, 'enroll_by', p_enroll_by, 'fresh_minutes', p_fresh_minutes);
end $$;
grant execute on function save_mfa_rules(text[], timestamptz, int) to authenticated;

-- ------------------------------------------------------------------ a lost phone: a reset two administrators approve
create table mfa_resets (
  id            uuid primary key default gen_random_uuid(),
  person_id     uuid not null references people(id) on delete cascade,
  auth_user_id  uuid not null,
  reason        text not null check (length(trim(reason)) >= 10),
  checked_how   text not null check (checked_how in ('in_person', 'video_call', 'call_back')),
  requested_by  uuid not null references people(id),
  requested_at  timestamptz not null default now(),
  decided_by    uuid references people(id),
  decided_at    timestamptz,
  status        text not null default 'requested' check (status in ('requested', 'approved', 'declined', 'done', 'expired')),
  done_at       timestamptz,
  check (requested_by <> person_id),
  check (decided_by is null or (decided_by <> requested_by and decided_by <> person_id))
);
select _org_table('mfa_resets');
create index on mfa_resets (status);
-- No read policy: mfa_resets_list() shows them to the people who may act.

-- Who may ask for or approve a reset: the System Architect, the Superintendent, a chief, or the Director of IT.
create or replace function _mfa_reset_staff(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people p where p.id = p_person and p.active
                  and (p.level in (5, 6) or chief_over(p.id, null) or person_rank(p.id, 'technology') >= 5))
$$;

create or replace function mfa_reset_request(p_person uuid, p_reason text, p_checked_how text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); who people; rid uuid;
begin
  if me is null or not _mfa_reset_staff(me) then
    return refuse('core.mfa.reset', 'Only the System Architect, the Superintendent, a chief or the Director of IT can ask for a reset.');
  end if;
  if not _mfa_fresh() then return refuse('core.mfa.reset', 'Enter a code from your authenticator app again first.'); end if;
  select * into who from people where id = p_person and active;
  if not found or who.auth_user_id is null then return refuse('core.mfa.reset', 'That person has no sign-in here.'); end if;
  if who.auth_user_id = auth.uid() then
    return refuse('core.mfa.reset', 'No one resets their own sign-in. Use your spare factor, or ask another administrator.');
  end if;
  if p_checked_how not in ('in_person', 'video_call', 'call_back') then
    return refuse('core.mfa.reset', 'Say how you checked who they are: in person, on a video call, or by calling back the number on file.');
  end if;
  if length(trim(coalesce(p_reason, ''))) < 10 then
    return refuse('core.mfa.reset', 'Say in a sentence why the reset is needed.');
  end if;
  update mfa_resets set status = 'expired' where person_id = p_person and status = 'requested';
  insert into mfa_resets (person_id, auth_user_id, reason, checked_how, requested_by)
    values (p_person, who.auth_user_id, trim(p_reason), p_checked_how, me) returning id into rid;
  perform write_audit('core.mfa.reset', 'Allowed', format('requested for %s; checked %s', who.full_name, p_checked_how));
  perform notify(s.id, 'core.mfa_reset', jsonb_build_object('person', who.full_name, 'what', 'is waiting for a second approval'))
    from people s where s.active and s.id <> me and s.id <> p_person and _mfa_reset_staff(s.id) and not s.demo;
  return jsonb_build_object('allowed', true, 'id', rid);
end $$;
grant execute on function mfa_reset_request(uuid, text, text) to authenticated;

create or replace function mfa_reset_decide(p_reset uuid, p_approve boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r mfa_resets;
begin
  if me is null or not _mfa_reset_staff(me) then
    return refuse('core.mfa.reset', 'Only the System Architect, the Superintendent, a chief or the Director of IT can approve a reset.');
  end if;
  if not _mfa_fresh() then return refuse('core.mfa.reset', 'Enter a code from your authenticator app again first.'); end if;
  select * into r from mfa_resets where id = p_reset for update;
  if not found or r.status <> 'requested' then return refuse('core.mfa.reset', 'That reset is no longer waiting.'); end if;
  if r.requested_at < now() - interval '24 hours' then
    update mfa_resets set status = 'expired' where id = r.id;
    return refuse('core.mfa.reset', 'That request is more than a day old. Ask again.');
  end if;
  if me in (r.requested_by, r.person_id) then
    return refuse('core.mfa.reset', 'A second administrator, not the one who asked and not the person, approves a reset.');
  end if;
  update mfa_resets set status = case when p_approve then 'approved' else 'declined' end, decided_by = me, decided_at = now()
   where id = r.id;
  if p_approve then
    delete from mfa_people where auth_user_id = r.auth_user_id;
    perform _mfa_reset_kick();
    perform notify(r.person_id, 'core.mfa_changed', jsonb_build_object('what', 'reset by two administrators. Set up a new authenticator app when you next sign in'));
  end if;
  perform write_audit('core.mfa.reset', 'Allowed', format('%s for %s', case when p_approve then 'approved' else 'declined' end,
                                                         (select full_name from people where id = r.person_id)));
  return jsonb_build_object('allowed', true, 'status', case when p_approve then 'approved' else 'declined' end);
end $$;
grant execute on function mfa_reset_decide(uuid, boolean) to authenticated;

create or replace function mfa_resets_list() returns jsonb language sql stable security definer set search_path = public as $$
  select case when _mfa_reset_staff(current_person_id()) then coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', r.id, 'person', p.full_name, 'person_id', r.person_id, 'reason', r.reason, 'checked_how', r.checked_how,
      'requested_by', q.full_name, 'requested_at', r.requested_at, 'status', r.status,
      'decided_by', d.full_name, 'decided_at', r.decided_at, 'done_at', r.done_at,
      'mine', r.requested_by = current_person_id(),
      'can_decide', r.status = 'requested' and r.requested_by <> current_person_id() and r.person_id <> current_person_id())
      order by r.requested_at desc)
      from mfa_resets r join people p on p.id = r.person_id join people q on q.id = r.requested_by
      left join people d on d.id = r.decided_by
     where r.requested_at > now() - interval '90 days'), '[]'::jsonb)
  else '[]'::jsonb end
$$;
grant execute on function mfa_resets_list() to authenticated;

-- For the mfa-reset Edge Function (service key): approved resets whose factors Supabase Auth still has to remove.
create or replace function _mfa_resets_due() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'auth_user_id', auth_user_id)), '[]'::jsonb)
    from mfa_resets where status = 'approved' and decided_at > now() - interval '7 days'
$$;
create or replace function _mfa_reset_done(p_reset uuid) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  update mfa_resets set status = 'done', done_at = now() where id = p_reset and status = 'approved';
  return found;
end $$;

-- Ask the mfa-reset Edge Function to remove the factors now; the schedule below catches anything it missed.
create or replace function public._mfa_reset_kick() returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  perform net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/mfa-reset', body := '{}'::jsonb,
    headers := public._kick_headers(), timeout_milliseconds := 5000);
exception when others then null;
end $$;
do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    begin perform cron.unschedule('mfa-reset'); exception when others then null; end;
    perform cron.schedule('mfa-reset', '*/10 * * * *', $c$
      select net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/mfa-reset', body := '{}'::jsonb,
        headers := public._kick_headers(), timeout_milliseconds := 10000)
      where exists (select 1 from public.mfa_resets where status = 'approved')$c$);
  end if;
exception when others then raise notice 'mfa-reset schedule not set: %', sqlerrm;
end $$;

-- ------------------------------------------------------------------ notices
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.mfa_changed', 'core', 'Your second sign-in step changed', true, '{inapp,email}',
   'Your sign-in step was {what}', 'Your second sign-in step was {what}. If you didn''t expect this, tell your IT department now.', '#/me/security'),
  ('core.mfa_reset', 'core', 'A sign-in reset needs approval', true, '{inapp,email}',
   'A sign-in reset for {person} {what}', 'A reset of {person}''s second sign-in step {what}. A second administrator must approve it.', '#/core/security')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ import kind mfa_rules
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''mfa_rules''' in d) = 0 then
    d := replace(d, $x$  when 'sign_in_rules' then$x$, $x$  when 'mfa_rules' then
    perform _ok(save_mfa_rules(string_to_array(replace(_cell(r,'required_groups'), ' ', ''), ','),
                               nullif(_cell(r,'set_up_by'), '')::timestamptz,
                               coalesce(nullif(_cell(r,'ask_again_minutes'), '')::int, 15)));
    return 'Second sign-in step rules saved';
  when 'sign_in_rules' then$x$);
    if position('when ''mfa_rules''' in d) = 0 then raise exception '_import_row did not take mfa_rules'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
('mfa_rules', 'Second sign-in step', 'Which staff must use a second sign-in step (an authenticator app). One row. Administrators always must. Whoever imports it must have entered their own code in the last few minutes.', 'System Architect', '[{"name": "required_groups", "required": true, "type": "list: admin, finance, hr, student_records, technology, all", "help": "Comma-separated. admin is always included.", "example": "admin, finance"}, {"name": "set_up_by", "required": false, "type": "date YYYY-MM-DD", "help": "Until this day people may wait to set it up. Blank = required now. At most 90 days ahead.", "example": ""}, {"name": "ask_again_minutes", "required": false, "type": "number 5 to 60", "help": "How recent the code must be for sensitive actions such as a backup download. Default 15.", "example": "15"}]'::jsonb, 49)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
revoke execute on function _mfa_resets_due(), _mfa_reset_done(uuid), _mfa_reset_kick() from public, anon, authenticated;
grant execute on function _mfa_resets_due(), _mfa_reset_done(uuid) to service_role;
