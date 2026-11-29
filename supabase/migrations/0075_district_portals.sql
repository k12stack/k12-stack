-- District portals and family welcome emails.
-- Each district gets stable links it can put on its own website: one page listing its portals, and one link per
-- portal (families, staff, jobs, facility rentals, the bond dashboard). And a district may send verified parents a
-- welcome email with a one-time link to register for the family portal.
-- Design: docs/design/lms-family-access.md (family access) and docs/design/district-portals.md.

-- ===========================================================================
-- 1. District choices (settings registry)
-- ===========================================================================
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value, options)
select o.id, s.k, s.v, s.b, s.c, s.l, s.d, s.t, s.ow, s.mn, s.mx, s.op
  from organizations o, (values
  ('portal_base_url', '"https://app.k12stack.org"'::jsonb, 'Where the district runs K12 Stack. A district on its own server sets its own address.',
   'Portals', 'Portal web address', 'The address every portal link and email link starts with.', 'text', 'architect', null::numeric, null::numeric, null::jsonb),
  ('family_welcome_mode', '"manual"', 'District practice. Welcome emails invite verified parents and guardians to register for the family portal.',
   'Parent portal', 'Family welcome emails', 'off: never send. manual: the campus office sends them when ready. on_verification: send one as soon as the campus verifies a parent.',
   'text', 'department:campus_services', null, null, '["off", "manual", "on_verification"]'::jsonb),
  ('family_welcome_days', '14', 'District practice. A welcome link works once and expires.',
   'Parent portal', 'Welcome links expire after this many days', null, 'number', 'department:campus_services', 1, 60, null),
  ('family_welcome_message', '""', 'District practice. A short note from the district added to every welcome email.',
   'Parent portal', 'Welcome email note', 'Optional. Plain text, a few sentences.', 'text', 'department:campus_services', null, null, null),
  ('family_email_reply_to', '""', 'District practice. Where replies to family emails go.',
   'Parent portal', 'Reply-to address for family emails', 'Leave empty to use the campus office.', 'text', 'department:campus_services', null, null, null)
  ) s(k, v, b, c, l, d, t, ow, mn, mx, op)
on conflict do nothing;

create or replace function _portal_base() returns text language sql stable set search_path = public as $$
  select rtrim(coalesce(nullif((select value #>> '{}' from settings where key = 'portal_base_url'), ''), 'https://app.k12stack.org'), '/')
$$;
create or replace function _portal_link(p_portal text default null, p_rest text default null) returns text language sql stable set search_path = public as $$
  select _portal_base() || '/#/d/' || (select slug from organizations where id = current_org())
         || coalesce('/' || p_portal, '') || coalesce('/' || p_rest, '')
$$;
create or replace function _district_display() returns text language sql stable set search_path = public as $$
  select coalesce(nullif((select display_name from brand_kits limit 1), ''), (select value #>> '{}' from settings where key = 'district_name'),
                  (select name from organizations where id = current_org()))
$$;

-- ===========================================================================
-- 2. The portal directory: what a district's website links to
-- ===========================================================================
-- Inside one district (k12_app; the wall applies). Only public facts: names, colors, which portals are open.
create or replace function _district_portals() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare b brand_kits; o organizations; jobs int;
begin
  select * into o from organizations where id = current_org();
  select * into b from brand_kits limit 1;
  select count(*) into jobs from job_postings jp where jp.visibility in ('External', 'Both') and _hire_live(jp);
  return jsonb_build_object('found', true, 'slug', o.slug, 'district', _district_display(), 'sample', o.kind <> 'district',
    'color', coalesce(b.primary_color, '#1F4E79'), 'accent', coalesce(b.accent_color, '#C8102E'), 'logo', b.logo, 'website', b.website,
    'city', b.city, 'state', coalesce(b.state, 'TX'), 'base', _portal_base(),
    'portals', jsonb_build_array(
      jsonb_build_object('key', 'family', 'name', 'Family portal', 'open', exists (select 1 from org_stacks where stack_id = 'student'),
        'blurb', 'Parents and guardians: your students, and family members you invite. Sign in with the email the campus has on file.'),
      jsonb_build_object('key', 'staff', 'name', 'Staff sign-in', 'open', true,
        'blurb', 'District employees: sign in with your district account.'),
      jsonb_build_object('key', 'jobs', 'name', 'Jobs', 'open', jobs > 0, 'count', jobs,
        'blurb', 'Open positions. One profile works for every district on K12 Stack.'),
      jsonb_build_object('key', 'rentals', 'name', 'Facility rentals', 'open', exists (select 1 from org_stacks where stack_id = 'rentals'),
        'blurb', 'Community groups: request a gym, field or room. The district confirms insurance and rates.'),
      jsonb_build_object('key', 'bond', 'name', 'Bond dashboard', 'open', o.public_slug_dashboard,
        'blurb', 'How bond money is being spent, project by project.')));
end $$;

-- Any visitor (the page starts an anonymous session, as the rest of the app does): finds the district by its slug
-- through _hire_orgs and switches into it, the way careers_job does, then shows only the public directory above.
-- Owned by k12_app like every other function, so it adds nothing to the cross-district allowlist.
create or replace function district_portals(p_district text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare o record;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('found', false); end if;
  perform set_config('k12.org', o.id::text, true);
  return _district_portals();
end $$;

-- For district staff: every link and a ready-to-paste snippet for the district website
create or replace function district_portal_links() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare d jsonb; p jsonb; out jsonb := '[]';
begin
  if current_person_id() is null or (select current_level()) not between 1 and 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in as district staff.');
  end if;
  d := _district_portals();
  for p in select * from jsonb_array_elements(d -> 'portals') loop
    out := out || (p || jsonb_build_object('url', _portal_link(p ->> 'key'),
      'snippet', format('<a href="%s" target="_blank" rel="noopener">%s</a>', _portal_link(p ->> 'key'), p ->> 'name')));
  end loop;
  return jsonb_build_object('allowed', true, 'district', d ->> 'district', 'directory', _portal_link(),
    'directory_snippet', format('<a href="%s" target="_blank" rel="noopener">%s portals</a>', _portal_link(), d ->> 'district'),
    'portals', out);
end $$;

-- ===========================================================================
-- 3. Family welcome emails
-- ===========================================================================
create table family_welcomes (
  id           uuid primary key default gen_random_uuid(),
  guardian     uuid not null references guardians(id),
  token_sha256 text not null unique,
  sent_by      uuid references people(id),          -- null when sent automatically on verification
  sent_at      timestamptz not null default now(),
  expires_at   timestamptz not null,
  claimed_at   timestamptz,
  email        uuid references email_outbox(id) on delete set null
);
select _org_table('family_welcomes');
select _legal_hold_guard_on('family_welcomes');
create policy family_welcomes_read on family_welcomes for select to authenticated using (
  exists (select 1 from student_guardians sg where sg.guardian = family_welcomes.guardian and _student_staff(sg.student, 'campus.family.manage')));
revoke insert, update, delete, truncate on family_welcomes from authenticated, anon;
grant select on family_welcomes to authenticated;

-- Sends one welcome. Skips parents who have already registered, whose identity isn't verified, or who already have
-- a live link (unless p_resend). Returns 'queued' or why it was skipped.
create or replace function _send_family_welcome(p_guardian uuid, p_resend boolean default false) returns text
language plpgsql security definer set search_path = public as $$
declare g guardians; tok text; days int; kids text; eid uuid; note text; reply text;
begin
  select * into g from guardians where id = p_guardian;
  if g.id is null then return 'not found'; end if;
  if g.auth_user_id is not null then return 'already registered'; end if;
  if not exists (select 1 from student_guardians where guardian = g.id and active and identity_verified) then return 'not verified'; end if;
  if not p_resend and exists (select 1 from family_welcomes where guardian = g.id and claimed_at is null and expires_at > now()) then
    return 'link already sent';
  end if;
  days := coalesce((select (value #>> '{}')::int from settings where key = 'family_welcome_days'), 14);
  tok := current_org()::text || '.' || replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  select string_agg(s.first_name, ', ' order by s.first_name) into kids
    from student_guardians sg join students s on s.id = sg.student
   where sg.guardian = g.id and sg.active and sg.identity_verified and s.status = 'enrolled';
  note := nullif(trim((select value #>> '{}' from settings where key = 'family_welcome_message')), '');
  reply := nullif(trim((select value #>> '{}' from settings where key = 'family_email_reply_to')), '');
  eid := _queue_email('family_welcome', null, g.email, g.full_name, 'Welcome to the ' || _district_display() || ' family portal',
    format(E'Hello %s,\n\n%s has set up your family portal account%s. Register with this email address (%s) to see your students and invite family members.\n\n%sThe link works once and expires in %s days. If it expires, ask the campus office for a new one.\n\nIf you didn''t expect this email, you can ignore it.',
      coalesce(nullif(split_part(g.full_name, ' ', 1), ''), 'there'), _district_display(), coalesce(' for ' || kids, ''), g.email,
      coalesce(note || E'\n\n', ''), days),
    _portal_link('family', 'welcome/' || tok), 'Register for the family portal', coalesce(reply, ''));
  if eid is null then return 'bad email address'; end if;
  insert into family_welcomes (guardian, token_sha256, sent_by, expires_at, email)
  values (g.id, encode(sha256(convert_to(tok, 'UTF8')), 'hex'), current_person_id(), now() + make_interval(days => days), eid);
  return 'queued';
end $$;

-- The campus office sends welcome emails to the verified families at the campuses it serves (or one campus).
create or replace function send_family_welcomes(p_campus_key text default null, p_resend boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); g uuid; r text; tally jsonb := '{}'; scope uuid[]; loc uuid;
begin
  if not has_capability(me, 'campus.family.manage') then
    return refuse('student.family.welcome', 'Only campus staff who verify families send welcome emails.', p_campus_key);
  end if;
  if (select value #>> '{}' from settings where key = 'family_welcome_mode') = 'off' then
    return jsonb_build_object('allowed', false, 'reason', 'The district has turned welcome emails off (Settings › Family welcome emails).');
  end if;
  scope := campus_scope(me);
  if p_campus_key is not null then
    select id into loc from records where kind = 'location' and key = p_campus_key;
    if loc is null or not loc = any (scope) then return jsonb_build_object('allowed', false, 'reason', 'Choose one of your campuses.'); end if;
    scope := array[loc];
  end if;
  for g in select distinct sg.guardian from student_guardians sg join students s on s.id = sg.student
            where sg.active and sg.identity_verified and s.status = 'enrolled' and s.campus = any (scope) loop
    r := _send_family_welcome(g, coalesce(p_resend, false));
    tally := jsonb_set(tally, array[r], to_jsonb(coalesce((tally ->> r)::int, 0) + 1));
  end loop;
  perform write_audit('student.family.welcome', 'Allowed', format('%s %s', coalesce(p_campus_key, 'all my campuses'), tally));
  perform _publish('student.family.welcomed', jsonb_build_object('campus', p_campus_key, 'result', tally), null);
  return jsonb_build_object('allowed', true, 'queued', coalesce((tally ->> 'queued')::int, 0), 'result', tally);
end $$;

-- One parent at a time, e.g. a new link for someone whose link expired
create or replace function send_family_welcome(p_guardian uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r text;
begin
  if not exists (select 1 from student_guardians sg where sg.guardian = p_guardian and _student_staff(sg.student, 'campus.family.manage')) then
    return refuse('student.family.welcome', 'Only campus staff who verify this family send their welcome email.', p_guardian::text);
  end if;
  if (select value #>> '{}' from settings where key = 'family_welcome_mode') = 'off' then
    return jsonb_build_object('allowed', false, 'reason', 'The district has turned welcome emails off.');
  end if;
  r := _send_family_welcome(p_guardian, true);
  perform write_audit('student.family.welcome', case when r = 'queued' then 'Allowed' else 'Denied' end, format('guardian %s: %s', p_guardian, r));
  if r <> 'queued' then return jsonb_build_object('allowed', false, 'reason', 'Not sent: ' || r || '.'); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- Automatic mode: the moment the campus verifies a parent
create or replace function _welcome_on_verify() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.identity_verified and not coalesce(old.identity_verified, false) and new.active
     and (select value #>> '{}' from settings where key = 'family_welcome_mode') = 'on_verification'
     and coalesce(current_setting('k12.cloning', true), '') <> 'on' then
    perform _send_family_welcome(new.guardian);
  end if;
  return new;
end $$;
drop trigger if exists welcome_on_verify on student_guardians;
create trigger welcome_on_verify after insert or update of identity_verified on student_guardians
  for each row execute function _welcome_on_verify();

-- The parent opens the link, signs in with the same email, and the account is theirs.
create or replace function claim_family_account(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare w family_welcomes; g guardians; em text;
begin
  if coalesce(p_token, '') !~ '^[0-9a-f-]{36}\.[0-9a-f]{64}$' then return jsonb_build_object('allowed', false, 'reason', 'This registration link isn''t valid.'); end if;
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  perform set_config('k12.org', split_part(p_token, '.', 1), true);
  select * into w from family_welcomes where token_sha256 = encode(sha256(convert_to(p_token, 'UTF8')), 'hex');
  if w.id is null or w.claimed_at is not null then return jsonb_build_object('allowed', false, 'reason', 'This registration link isn''t valid or was already used.'); end if;
  if w.expires_at < now() then return jsonb_build_object('allowed', false, 'reason', 'This link has expired. Ask the campus office for a new one.'); end if;
  select * into g from guardians where id = w.guardian;
  em := lower(coalesce(auth.jwt() ->> 'email', ''));
  if em <> lower(g.email) then
    perform write_audit('student.family.register', 'Denied', format('guardian %s: signed-in email differs', g.id));
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with the email address the welcome was sent to.');
  end if;
  if g.auth_user_id is not null and g.auth_user_id <> auth.uid() then
    return jsonb_build_object('allowed', false, 'reason', 'This family account is already registered. Contact the campus office.');
  end if;
  if exists (select 1 from guardians x where x.auth_user_id = auth.uid() and x.id <> g.id) then
    return jsonb_build_object('allowed', false, 'reason', 'You already have a family account in this district. Contact the campus office to combine them.');
  end if;
  update guardians set auth_user_id = auth.uid() where id = g.id;
  update family_welcomes set claimed_at = now() where id = w.id;
  update family_welcomes set expires_at = least(expires_at, now()) where guardian = g.id and claimed_at is null;
  perform write_audit('student.family.register', 'Allowed', format('guardian %s', g.id));
  perform _publish('student.family.registered', jsonb_build_object('guardian', g.id), null);
  return jsonb_build_object('allowed', true);
end $$;

-- A parent who signs in with the campus's email on file but has no link (lost it): the account links on first
-- sign-in only if the email is verified by the sign-in provider (Google, or an emailed code).
create or replace function link_family_account(p_district text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o record; g guardians; em text := lower(coalesce(auth.jwt() ->> 'email', ''));
begin
  if auth.uid() is null or em = '' then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your email.'); end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such district.'); end if;
  perform set_config('k12.org', o.id::text, true);
  select * into g from guardians where auth_user_id = auth.uid();
  if g.id is not null then return jsonb_build_object('allowed', true, 'linked', true); end if;
  select * into g from guardians where lower(email) = em and auth_user_id is null;
  if g.id is null or not exists (select 1 from student_guardians where guardian = g.id and active and identity_verified) then
    -- Never says whether the address is on file
    return jsonb_build_object('allowed', true, 'linked', false);
  end if;
  update guardians set auth_user_id = auth.uid() where id = g.id;
  perform write_audit('student.family.register', 'Allowed', format('guardian %s by verified sign-in', g.id));
  perform _publish('student.family.registered', jsonb_build_object('guardian', g.id), null);
  return jsonb_build_object('allowed', true, 'linked', true);
end $$;

-- ===========================================================================
-- 4. Invitations now send their email (0073 returned the link only)
-- ===========================================================================
-- invite_family keeps its checks; it now also emails the invitee. Patch only the success path.
do $$ declare d text; begin
  d := pg_get_functiondef('invite_family(uuid, text, text, text[])'::regprocedure);
  if position('family_invite' in d) = 0 then
    d := replace(d, $x$  perform write_audit('student.family.invite', 'Allowed', format('guardian %s student %s scopes %s', me, p_student, p_scopes));$x$,
      $x$  perform write_audit('student.family.invite', 'Allowed', format('guardian %s student %s scopes %s', me, p_student, p_scopes));
  perform _queue_email('family_invite', null, lower(trim(p_email)), null,
    (select full_name from guardians where id = me) || ' invited you to the ' || _district_display() || ' family portal',
    format(E'Hello,\n\n%s invited you to follow %s at %s, as %s. You''ll be able to see: %s.\n\nAccept with this email address (%s). The link works once and expires in %s days.\n\nIf you didn''t expect this, you can ignore it.',
      (select full_name from guardians where id = me), st.first_name, _district_display(), p_relationship,
      replace(array_to_string(p_scopes, ', '), '_', ' '), lower(trim(p_email)), days),
    _portal_link('family', 'invite/' || tok), 'Accept the invitation',
    coalesce(nullif(trim((select value #>> '{}' from settings where key = 'family_email_reply_to')), ''), ''));$x$);
    execute d;
  end if;
end $$;

-- A pending invitation the caregiver wants to take back
create or replace function cancel_family_invitation(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i family_invitations;
begin
  select * into i from family_invitations where id = p_id;
  if i.id is null or i.invited_by is distinct from current_guardian_id() then return jsonb_build_object('allowed', false, 'reason', 'No such invitation.'); end if;
  if i.status <> 'pending' then return jsonb_build_object('allowed', false, 'reason', 'Only a pending invitation can be cancelled.'); end if;
  update family_invitations set status = 'revoked' where id = p_id;
  perform write_audit('student.family.invite_cancel', 'Allowed', format('invitation %s', p_id));
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 5. The family portal's home screen
-- ===========================================================================
-- What a signed-in parent or invitee sees: their students, what each area allows (from the permission engine,
-- without opening any record), and, for the primary caregiver, the family members they invited.
create or replace function family_home() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_guardian_id(); g guardians; kids jsonb := '[]'; s record; p jsonb; areas jsonb; gr family_access_grants;
begin
  if me is null then return jsonb_build_object('allowed', false, 'registered', false,
    'reason', 'This sign-in isn''t linked to a family account. Use the link in your welcome email, or ask the campus office.'); end if;
  select * into g from guardians where id = me;
  for s in select st.*, sg.relationship, sg.is_primary, (select name from records where id = st.campus) campus_name
             from students st join student_guardians sg on sg.student = st.id
            where sg.guardian = me and sg.active and sg.identity_verified and st.status = 'enrolled' order by st.first_name loop
    p := _parent_permissions(s.id, me) -> 'permissions';
    select jsonb_object_agg(a, jsonb_build_object('open', coalesce((p -> _area_category(a) ->> 'access')::boolean, false),
             'basis', p -> _area_category(a) ->> 'basis'))
      into areas from unnest(array['grades', 'attendance', 'discipline', 'fees', 'messages', 'transportation']) a;
    kids := kids || jsonb_build_object('id', s.id, 'name', s.first_name || ' ' || s.last_name, 'grade', s.grade, 'campus', s.campus_name,
      'relationship', s.relationship, 'primary', s.is_primary, 'areas', areas, 'age18', _age_on(s.birth_date) >= 18,
      'family', case when s.is_primary then (
         select coalesce(jsonb_agg(jsonb_build_object('grant', fg.id, 'name', x.full_name, 'email', x.email, 'scopes', to_jsonb(fg.scopes),
                  'since', fg.created_at) order by fg.created_at), '[]')
           from family_access_grants fg join guardians x on x.id = fg.guardian where fg.student = s.id and fg.active) end,
      'pending', case when s.is_primary then (
         select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'email', i.email, 'relationship', i.relationship, 'scopes', to_jsonb(i.scopes),
                  'expires', i.expires_at) order by i.created_at), '[]')
           from family_invitations i where i.student = s.id and i.status = 'pending' and i.expires_at > now()) end);
  end loop;
  -- Students someone invited this person to follow
  for gr in select * from family_access_grants where guardian = me and active loop
    select st.*, (select name from records where id = st.campus) campus_name into s from students st where st.id = gr.student;
    kids := kids || jsonb_build_object('id', s.id, 'name', s.first_name || ' ' || s.last_name, 'grade', s.grade, 'campus', s.campus_name,
      'relationship', 'invited', 'primary', false, 'invited_by', (select full_name from guardians where id = gr.granted_by),
      'areas', (select jsonb_object_agg(a, jsonb_build_object('open', a = any (gr.scopes) or (a = 'fees' and gr.scopes && array['fees_view', 'fees_pay']),
                  'basis', 'Invited by the primary caregiver'))
                  from unnest(array['grades', 'attendance', 'discipline', 'fees', 'messages', 'transportation']) a));
  end loop;
  return jsonb_build_object('allowed', true, 'registered', true, 'name', g.full_name, 'email', g.email, 'district', _district_display(),
    'scopes', to_jsonb(_family_scopes()), 'students', kids);
end $$;

-- For the campus office: each verified family and where their registration stands
create or replace function family_registration_status(p_campus_key text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[];
begin
  if not has_capability(me, 'campus.family.manage') then
    return jsonb_build_object('allowed', false, 'reason', 'Only campus staff who verify families see this.');
  end if;
  scope := campus_scope(me);
  if p_campus_key is not null then scope := array(select id from records where kind = 'location' and key = p_campus_key and id = any (scope)); end if;
  return jsonb_build_object('allowed', true, 'mode', (select value #>> '{}' from settings where key = 'family_welcome_mode'),
    'link', _portal_link('family'),
    'families', coalesce((select jsonb_agg(f order by f ->> 'status', f ->> 'name') from (
      select jsonb_build_object('guardian', g.id, 'name', g.full_name, 'email', g.email,
        'students', string_agg(distinct s.first_name || ' ' || s.last_name, ', '),
        'campus', string_agg(distinct (select key from records where id = s.campus), ', '),
        'status', case when g.auth_user_id is not null then 'Registered'
                       when exists (select 1 from family_welcomes w where w.guardian = g.id and w.claimed_at is null and w.expires_at > now()) then 'Welcome sent'
                       when exists (select 1 from family_welcomes w where w.guardian = g.id) then 'Link expired'
                       else 'Not invited yet' end,
        'last_sent', (select max(sent_at) from family_welcomes w where w.guardian = g.id)) f
        from guardians g join student_guardians sg on sg.guardian = g.id and sg.active and sg.identity_verified
        join students s on s.id = sg.student and s.status = 'enrolled' and s.campus = any (scope)
       group by g.id) x), '[]'));
end $$;

-- ===========================================================================
-- 6. Grants
-- ===========================================================================
revoke all on function _portal_base(), _portal_link(text, text), _district_display(), _district_portals(),
  _send_family_welcome(uuid, boolean), _welcome_on_verify() from public, anon, authenticated;
revoke all on function district_portal_links(), send_family_welcomes(text, boolean), send_family_welcome(uuid), claim_family_account(text),
  link_family_account(text), cancel_family_invitation(uuid), family_home(), family_registration_status(text) from public, anon;
grant execute on function district_portal_links(), send_family_welcomes(text, boolean), send_family_welcome(uuid), claim_family_account(text),
  link_family_account(text), cancel_family_invitation(uuid), family_home(), family_registration_status(text) to authenticated;
revoke all on function district_portals(text) from public, anon;
grant execute on function district_portals(text) to authenticated;

select _hand_functions_to_app();
