-- 0143 Wave 1, Phase A: ID-01 Sign in with Microsoft and ID-02 District sign-in rules
-- (docs/work-orders/2026-12-03-money-and-people-loop.md; decision 0003, G6).
--
-- ID-01. Supabase's provider id for Microsoft Entra ID is `azure`, and it needs the `email` scope
-- (https://supabase.com/docs/guides/auth/social-sign-in/auth-azure, read 2026-12-03). The owner registers the Entra
-- application and turns the provider on; until then the app says "Not connected in this demo".
-- One person, one staff record: link_staff_account (0008) linked a sign-in to a staff record by email alone. It now
-- links only an email the provider has verified (email_confirmed_at), so an unverified Microsoft or Google address
-- can never claim someone's record. Supabase links a Google and a Microsoft sign-in with the same verified email to
-- the same account; when it does not, the second account finds the record already linked and gets nothing.
--
-- ID-02. Each district may limit staff sign-in by provider, email domain and Microsoft tenant (org_sign_in). The
-- check sits inside current_person_id(), so a sign-in outside the rules is no staff member anywhere on the server,
-- not only on the screen; check_sign_in() is what the app calls at session start to log the refusal and say why.
-- The action is system.sign_in.configure, not core.sign_in.configure as the work order wrote: check_authority gives
-- `system.%` to the System Architect alone, which is exactly the rule the card asks for.
-- Candidates, renters, guardians and students sign in through their own portals and are not staff: they never pass
-- through current_person_id()'s staff branches, so the staff rules do not touch them. Demo sessions are exempt.
-- The Microsoft tenant id is read from the token's user_metadata (custom_claims.tid, or the issuer URL). Which of the
-- two Supabase fills for an Entra sign-in is to be confirmed when the owner's Entra app is live.

-- ------------------------------------------------------------------ ID-01 verified email only
create or replace function link_staff_account() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.email is not null and new.email_confirmed_at is not null then
    update people set auth_user_id = new.id
      where lower(email) = lower(new.email) and auth_user_id is null and active and not demo;
  end if;
  return new;
end $$;
drop trigger if exists link_staff_account on auth.users;
create trigger link_staff_account after insert or update of email, email_confirmed_at on auth.users
  for each row execute function link_staff_account();

-- ------------------------------------------------------------------ ID-02 the district's rules
create table org_sign_in (
  providers text[] not null default '{google,azure,email}'
            check (providers <@ array['google', 'azure', 'email', 'classlink', 'clever'] and cardinality(providers) > 0),
  domains   text[] not null default '{}',   -- lower-case, no @; empty means any
  tenants   text[] not null default '{}',   -- Microsoft tenant ids; empty means any
  saved_by  uuid references people(id),
  saved_at  timestamptz not null default now()
);
select _org_table('org_sign_in');
alter table org_sign_in add primary key (org_id);
create policy org_sign_in_read on org_sign_in for select to authenticated using (current_level() between 1 and 6);

-- What the signed-in token says, in one place.
create or replace function _sign_in_claims() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'provider', coalesce(auth.jwt() #>> '{app_metadata,provider}', ''),
    'domain', lower(split_part(coalesce(auth.jwt() ->> 'email', ''), '@', 2)),
    'tenant', coalesce(auth.jwt() #>> '{user_metadata,custom_claims,tid}',
                       substring(coalesce(auth.jwt() #>> '{user_metadata,iss}', '') from 'login\.microsoftonline\.com/([0-9a-fA-F-]{36})'), ''))
$$;

-- Why these claims may not sign in to this district as staff, or null. Pure: no logging, so it can sit in
-- current_person_id(). p_rules lets save_org_sign_in ask "would I still get in?" before saving.
create or replace function _sign_in_refusal(p_rules org_sign_in default null, p_claims jsonb default null)
returns text language plpgsql stable security definer set search_path = public as $$
declare r org_sign_in := p_rules; c jsonb := coalesce(p_claims, _sign_in_claims());
begin
  if r is null then select * into r from org_sign_in where org_id = current_org(); end if;
  if r.org_id is null and p_rules is null then return null; end if;
  if c ->> 'provider' <> all (r.providers) then
    return format('This district does not allow sign-in with %s. Use %s.',
                  coalesce(nullif(_provider_name(c ->> 'provider'), ''), 'that account'),
                  (select string_agg(_provider_name(p), ' or ') from unnest(r.providers) p));
  end if;
  if cardinality(r.domains) > 0 and c ->> 'domain' <> all (r.domains) then
    return format('Sign in with your district email (%s).', (select string_agg('@' || d, ', ') from unnest(r.domains) d));
  end if;
  if c ->> 'provider' = 'azure' and cardinality(r.tenants) > 0 and c ->> 'tenant' <> all (r.tenants) then
    return 'That Microsoft account is not in this district''s Microsoft directory. Sign in with your district account.';
  end if;
  return null;
end $$;

create or replace function _provider_name(p text) returns text language sql immutable set search_path = public as $$
  select case p when 'google' then 'Google' when 'azure' then 'Microsoft' when 'email' then 'an emailed code'
                when 'classlink' then 'ClassLink' when 'clever' then 'Clever' else p end
$$;

-- current_person_id (0014) with the district's sign-in rules on the two staff branches. Demo sessions unchanged.
create or replace function current_person_id() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select h.person_id from account_hats h join people p on p.id = h.person_id
      where h.auth_user_id = auth.uid() and h.active and p.active and _sign_in_refusal() is null),
    (select id from people where auth_user_id = auth.uid() and active and _sign_in_refusal() is null order by level desc limit 1),
    (select p.id from demo_sessions s join demo_personas d on d.key = s.persona
       join people p on (p.id = d.person or p.template_id = d.person)
      where s.auth_user_id = auth.uid() and p.active and p.demo and demo_mode()
      order by (p.template_id is not null) desc limit 1))
$$;

-- Session start: is this sign-in allowed here? A refusal is logged and the app signs the person out with the reason.
create or replace function check_sign_in() returns jsonb language plpgsql security definer set search_path = public as $$
declare why text;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    return jsonb_build_object('allowed', true);
  end if;
  if not exists (select 1 from people where auth_user_id = auth.uid() and active) then
    return jsonb_build_object('allowed', true);           -- not staff: candidates, renters, families
  end if;
  why := _sign_in_refusal();
  if why is null then return jsonb_build_object('allowed', true); end if;
  return refuse('system.sign_in.check', why, (_sign_in_claims() - 'tenant')::text);
end $$;
grant execute on function check_sign_in() to authenticated;

create or replace function save_org_sign_in(p_providers text[], p_domains text[] default '{}', p_tenants text[] default '{}')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r org_sign_in; why text;
begin
  a := authorize('system.sign_in.configure');
  if not (a ->> 'allowed')::boolean then return a; end if;
  r.org_id := current_org();
  r.providers := (select array_agg(distinct lower(trim(x))) from unnest(coalesce(p_providers, '{}')) x where trim(x) <> '');
  r.domains := coalesce((select array_agg(distinct lower(trim(both ' @' from x))) from unnest(coalesce(p_domains, '{}')) x where trim(x) <> ''), '{}');
  r.tenants := coalesce((select array_agg(distinct lower(trim(x))) from unnest(coalesce(p_tenants, '{}')) x where trim(x) <> ''), '{}');
  if r.providers is null then
    return refuse('system.sign_in.configure', 'Pick at least one way to sign in.');
  end if;
  if exists (select 1 from unnest(r.providers) p where p not in ('google', 'azure', 'email', 'classlink', 'clever')) then
    return refuse('system.sign_in.configure', 'Choose from Google, Microsoft, an emailed code, ClassLink or Clever.');
  end if;
  if exists (select 1 from unnest(r.domains) d where d !~ '^[a-z0-9.-]+\.[a-z]{2,}$') then
    return refuse('system.sign_in.configure', 'Write each email domain like district.org, without the @.');
  end if;
  if exists (select 1 from unnest(r.tenants) t where t !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$') then
    return refuse('system.sign_in.configure', 'A Microsoft tenant id looks like 0a1b2c3d-1234-5678-9abc-def012345678. Find it in Entra ID, Overview.');
  end if;
  why := _sign_in_refusal(r);
  if why is not null then
    return refuse('system.sign_in.configure', 'These rules would lock you out: ' || why || ' Keep a way in for yourself.');
  end if;
  insert into org_sign_in (providers, domains, tenants, saved_by) values (r.providers, r.domains, r.tenants, current_person_id())
    on conflict (org_id) do update set providers = excluded.providers, domains = excluded.domains,
                                       tenants = excluded.tenants, saved_by = excluded.saved_by, saved_at = now();
  perform write_audit('system.sign_in.configure', 'Allowed',
    format('providers=%s; domains=%s; tenants=%s', array_to_string(r.providers, ','), array_to_string(r.domains, ','), cardinality(r.tenants)));
  return a || jsonb_build_object('providers', r.providers, 'domains', r.domains, 'tenants', r.tenants);
end $$;

-- ------------------------------------------------------------------ import kind sign_in_rules
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''sign_in_rules''' in d) = 0 then
    d := replace(d, $x$  when 'org_units' then$x$, $x$  when 'sign_in_rules' then
    perform _ok(save_org_sign_in(string_to_array(replace(_cell(r,'providers'), ' ', ''), ','),
                                 string_to_array(replace(coalesce(_cell(r,'email_domains'), ''), ' ', ''), ','),
                                 string_to_array(replace(coalesce(_cell(r,'microsoft_tenants'), ''), ' ', ''), ',')));
    return 'Sign-in rules saved';
  when 'org_units' then$x$);
    if position('when ''sign_in_rules''' in d) = 0 then raise exception '_import_row did not take sign_in_rules'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
('sign_in_rules', 'Sign-in rules', 'How staff may sign in to this district: which providers, which email domains and which Microsoft tenants. One row. Candidates, renters and families are not bound by it.', 'System Architect', '[{"name": "providers", "required": true, "type": "list: google, azure, email, classlink, clever", "help": "Comma-separated. azure is Microsoft.", "example": "azure, google"}, {"name": "email_domains", "required": false, "type": "list of domains", "help": "Comma-separated, without the @. Blank = any.", "example": "district.example"}, {"name": "microsoft_tenants", "required": false, "type": "list of tenant ids", "help": "Comma-separated Entra tenant ids. Blank = any.", "example": ""}]'::jsonb, 48)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;


select _hand_functions_to_app();
