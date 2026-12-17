-- 0254: the outbound gate for AI calls (security records: ai-security-policy.md, rules R1 to R7; vulnerability register
-- K12-SEC-032, -033, -034). Founder, 2026-12-15: "make sure that confidential data doesn't leave the app via API. Data
-- that leaves needs to be screened and not leave to an external server. An internal API can be used if that is what the
-- district decides to build. Each district should bring their own API key for now."; "Only PII should be blocked.";
-- "That rule should stay in place across the build. All PII that gets sent out should be filtered."
--
-- The screen itself runs in the server functions (supabase/functions/_shared/outbound.js): every outbound call goes
-- through one gate, and a test fails the build if a server function calls another host any other way. This migration is
-- the database's half:
--   1. _ai_host_ok: the same provider allow-list as outbound.js, for addresses people save (R3). A test compares them.
--   2. ai_internal_servers: a model server the district runs itself (R5). Data sent there is not filtered: it does not
--      leave the district. Only the people who keep the district's AI key declare one, and never at a provider's address.
--   3. ai_route and ai_key_for_call: the server functions learn the signed-in person's district from the database, then
--      read that district's key (or internal server, or the person's own key where the district allows it) with the
--      service key. A key is never read for a district other than the caller's (R2), and never by a browser.
--   4. ai_my_key() is no longer callable from the browser's role (K12-SEC-032), and a personal key's server address
--      must be on the allow-list (K12-SEC-033).
--   5. Personal AI keys stay allowed unless the district turns them off. Founder, 2026-12-16: "allow personal keys
--      because the text will be filtered before leaving the network." What they send passes the same filter, and their
--      server address must be on the provider list (4).
--   6. ai_outbound_note: what the screen removed or refused goes in the district's AI log (ai_use_log). Never the text.
--   7. pir_assist_input: items flagged as student, personnel, legal or security material go only to the district's own
--      model server, whatever the district's setting says.
-- Nothing here makes a provider or a feature compliant with FERPA or Educ. Code ch. 32 on its own.

-- ---------------------------------------------------------------- 1. the provider allow-list
-- Keep in step with PROVIDER_HOSTS and PROVIDER_HOST_SUFFIXES in supabase/functions/_shared/outbound.js.
create or replace function _ai_provider_hosts() returns text[] language sql immutable set search_path = public as $$
  select array['api.anthropic.com', 'api.openai.com', 'generativelanguage.googleapis.com', 'ai-gateway.vercel.sh']
$$;
create or replace function _ai_provider_host_suffixes() returns text[] language sql immutable set search_path = public as $$
  select array['.openai.azure.com']
$$;

create or replace function _ai_private_host(p_host text) returns boolean language plpgsql immutable set search_path = public as $$
declare h text := lower(trim(both '[]' from coalesce(p_host, ''))); o int[];
begin
  if h = '' then return true; end if;
  if h = 'localhost' or h like '%.localhost' or h like '%.local' or h like '%.internal' or h like '%.lan' or h like '%.home.arpa' then return true; end if;
  if position('.' in h) = 0 and position(':' in h) = 0 then return true; end if;
  if h ~ '^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$' then
    o := string_to_array(h, '.')::int[];
    return o[1] in (0, 10, 127) or (o[1] = 169 and o[2] = 254) or (o[1] = 172 and o[2] between 16 and 31) or (o[1] = 192 and o[2] = 168)
      or (o[1] = 100 and o[2] between 64 and 127) or o[1] >= 224;
  end if;
  if position(':' in h) > 0 then return h in ('::', '::1') or h ~ '^f[cd]' or h ~ '^fe[89ab]' or h like '::ffff:%'; end if;
  return false;
end $$;

-- p_internal false: an outside provider (https, on the list, standard port, no user name or password in it).
-- p_internal true: the district's own server (http only on a private address; never a provider's address).
create or replace function _ai_host_ok(p_url text, p_internal boolean default false) returns boolean language plpgsql immutable set search_path = public as $$
declare m text[]; scheme text; auth text; host text; port text;
begin
  m := regexp_match(coalesce(p_url, ''), '^(https?)://(?:([^/@\s]*)@)?(\[[0-9a-fA-F:.]+\]|[^/:?#\s]+)(?::(\d+))?(?:[/?#][^\s]*)?$');
  if m is null then return false; end if;
  scheme := m[1]; auth := m[2]; host := lower(m[3]); port := m[4];
  if auth is not null then return false; end if;
  if host = any (_ai_provider_hosts()) or exists (select 1 from unnest(_ai_provider_host_suffixes()) s where host like '%' || s and length(host) > length(s)) then
    return not p_internal and scheme = 'https' and (port is null or port = '443');
  end if;
  if not p_internal then return false; end if;
  return scheme = 'https' or _ai_private_host(host);
end $$;

-- ---------------------------------------------------------------- 2. the district's own model server (R5)
create table ai_internal_servers (
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  url text not null check (_ai_host_ok(url, true)),
  api text not null default 'ollama' check (api in ('ollama', 'openai')),
  model text not null check (length(trim(model)) between 2 and 120),
  key_cipher bytea, last4 text,
  declared_by uuid references people(id),
  declared_at timestamptz not null default now(),
  used_at timestamptz,
  primary key (org_id)
);
select _org_table('ai_internal_servers');
revoke all on ai_internal_servers from public, anon, authenticated;

create or replace function ai_internal_server_status() returns jsonb language sql stable security definer set search_path = public as $$
  select case when current_person_id() is null or coalesce(current_level(), 6) = 6
    then jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.')
    else jsonb_build_object('allowed', true, 'set', s.org_id is not null, 'url', s.url, 'api', s.api, 'model', s.model,
      'has_key', s.key_cipher is not null, 'last4', s.last4, 'declared_at', s.declared_at, 'used_at', s.used_at,
      'may_set', _ai_key_keeper(current_person_id()),
      'says', 'A model server the district runs itself. What K12 Stack sends there is not filtered, because it does not leave the district. Declare only a server the district controls.')
    end
    from (select 1) one left join ai_internal_servers s on s.org_id = current_org()
$$;

create or replace function ai_internal_server_save(p_url text, p_model text, p_api text default 'ollama', p_key text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare me uuid := current_person_id(); u text := trim(coalesce(p_url, '')); k text := nullif(trim(coalesce(p_key, '')), '');
begin
  if not _ai_key_keeper(me) then
    return refuse('ai.internal_server', 'Only a chief, the CTO, the privacy officer or the Superintendent declares the district''s own model server.');
  end if;
  if coalesce(p_api, '') not in ('ollama', 'openai') then return refuse('ai.internal_server', 'Choose how the server answers: Ollama, or the OpenAI chat shape.'); end if;
  if length(trim(coalesce(p_model, ''))) < 2 then return refuse('ai.internal_server', 'Name the model, as the server spells it.'); end if;
  if not _ai_host_ok(u, true) then
    return refuse('ai.internal_server', 'That is not an address for a server the district runs: use https, or http on the district''s own network, and not an AI company''s address.');
  end if;
  if k is not null and (length(k) < 8 or length(k) > 400 or k ~ '\s') then return refuse('ai.internal_server', 'That does not look like a key for the server.'); end if;
  insert into ai_internal_servers (url, api, model, key_cipher, last4, declared_by)
  values (u, p_api, left(trim(p_model), 120), case when k is null then null else sis_encrypt(k) end, right(k, 4), me)
  on conflict (org_id) do update set url = excluded.url, api = excluded.api, model = excluded.model, key_cipher = excluded.key_cipher,
    last4 = excluded.last4, declared_by = excluded.declared_by, declared_at = now(), used_at = null;
  perform _ai_audit('ai.internal_server.set', format('%s, %s, %s', u, p_api, left(trim(p_model), 120)));
  return ai_internal_server_status();
exception when raise_exception then
  if sqlerrm = 'sis_key_missing' then return refuse('ai.internal_server', 'The district''s encryption key is not set up, so no key can be stored. The System Architect sets it (vault secret k12_sis_key).'); end if;
  raise;
end $$;

create or replace function ai_internal_server_remove() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _ai_key_keeper(current_person_id()) then
    return refuse('ai.internal_server', 'Only a chief, the CTO, the privacy officer or the Superintendent removes the district''s own model server.');
  end if;
  if exists (select 1 from ai_internal_servers where org_id = current_org()) then
    delete from ai_internal_servers where org_id = current_org();
    perform _ai_audit('ai.internal_server.removed', 'Removed.');
  end if;
  return ai_internal_server_status();
end $$;

-- ---------------------------------------------------------------- 3. which model a call may use
-- As the signed-in person: their district, and what it has. No key, no address of a key.
create or replace function ai_route() returns jsonb language sql stable security definer set search_path = public as $$
  select case when current_person_id() is null or coalesce(current_level(), 6) = 6 or current_org() is null
    then jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.')
    else jsonb_build_object('allowed', true, 'org', current_org(), 'person', current_person_id(),
      'internal', jsonb_build_object('set', exists (select 1 from ai_internal_servers s where s.org_id = current_org())),
      'district', (select jsonb_build_object('has_key', k.org_id is not null, 'provider', k.provider, 'model', k.model)
                     from (select 1) one left join ai_district_keys k on k.org_id = current_org()),
      'personal', jsonb_build_object('allowed', _ai_personal_on(),
        'has_key', exists (select 1 from ai_personal_keys p where p.org_id = current_org() and p.person = current_person_id())))
    end
$$;

-- With the service key only, for the district ai_route named. The person must belong to that district; a personal key
-- is read only where that district allows personal keys. Every read is in the audit log.
create or replace function ai_key_for_call(p_org uuid, p_person uuid, p_source text) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare d ai_district_keys; s ai_internal_servers; p ai_personal_keys;
begin
  if p_org is null or p_person is null then return null; end if;
  perform set_config('k12.org', p_org::text, true);
  if not exists (select 1 from people where id = p_person and org_id = p_org and active) then return null; end if;
  if p_source = 'internal' then
    select * into s from ai_internal_servers where org_id = p_org;
    if s.org_id is null or not _ai_host_ok(s.url, true) then return null; end if;
    update ai_internal_servers set used_at = now() where org_id = p_org;
    insert into audit_log (actor, action, outcome, detail) values (p_person, 'ai.internal_server.used', 'Allowed', format('%s, %s', s.url, s.model));
    return jsonb_build_object('url', s.url, 'api', s.api, 'model', s.model,
      'key', case when s.key_cipher is null then null else pgp_sym_decrypt(s.key_cipher, _sis_key()) end);
  elsif p_source = 'district' then
    select * into d from ai_district_keys where org_id = p_org;
    if d.org_id is null then return null; end if;
    update ai_district_keys set used_at = now() where org_id = p_org;
    insert into audit_log (actor, action, outcome, detail) values (p_person, 'ai.district_key.used', 'Allowed', format('%s, %s', d.provider, d.model));
    return jsonb_build_object('provider', d.provider, 'model', d.model, 'key', pgp_sym_decrypt(d.key_cipher, _sis_key()));
  elsif p_source = 'personal' then
    if not _ai_personal_on() then return null; end if;
    select * into p from ai_personal_keys where org_id = p_org and person = p_person;
    if p.person is null or (p.base_url is not null and not _ai_host_ok(p.base_url, false)) then return null; end if;
    update ai_personal_keys set used_at = now() where org_id = p_org and person = p_person;
    insert into audit_log (actor, action, outcome, detail) values (p_person, 'ai.personal_key.used', 'Allowed', format('%s, %s', p.provider, p.model));
    return jsonb_build_object('provider', p.provider, 'model', p.model, 'base_url', p.base_url, 'key', pgp_sym_decrypt(p.key_cipher, _sis_key()));
  end if;
  return null;
exception when raise_exception then
  if sqlerrm = 'sis_key_missing' then return null; end if;
  raise;
end $$;

-- ---------------------------------------------------------------- 4. personal keys: not from the browser, allowed hosts only
revoke execute on function ai_my_key() from public, anon, authenticated;

create or replace function ai_my_key_save(p_provider text, p_model text, p_key text, p_base_url text default null) returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare me uuid := current_person_id(); k text := trim(coalesce(p_key, '')); u text := nullif(trim(coalesce(p_base_url, '')), '');
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if not _ai_personal_on() then return refuse('ai.personal_key', 'Your district has turned personal AI keys off (setting ai_personal_keys). The district''s own key is used instead.'); end if;
  if p_provider not in ('anthropic', 'openai') then return refuse('ai.personal_key', 'Choose Anthropic, or OpenAI (or a server that speaks its shape).'); end if;
  if length(trim(coalesce(p_model, ''))) < 2 then return refuse('ai.personal_key', 'Name the model, as your provider spells it.'); end if;
  if length(k) < 20 or length(k) > 400 or k ~ '\s' then return refuse('ai.personal_key', 'That does not look like an API key.'); end if;
  if u is not null and (p_provider <> 'openai' or not _ai_host_ok(u, false)) then
    return refuse('ai.personal_key', 'A server address is only for OpenAI-shaped servers on K12 Stack''s list of AI providers (OpenAI, Azure OpenAI, Google, Vercel AI Gateway).');
  end if;
  insert into ai_personal_keys (person, provider, model, base_url, key_cipher, last4)
  values (me, p_provider, left(trim(p_model), 120), u, sis_encrypt(k), right(k, 4))
  on conflict (org_id, person) do update set provider = excluded.provider, model = excluded.model, base_url = excluded.base_url,
    key_cipher = excluded.key_cipher, last4 = excluded.last4, set_at = now(), used_at = null;
  perform _ai_audit('ai.personal_key.set', format('%s, %s, ending %s', p_provider, left(trim(p_model), 120), right(k, 4)));
  return ai_my_key_status();
exception when raise_exception then
  if sqlerrm = 'sis_key_missing' then return refuse('ai.personal_key', 'The district''s encryption key is not set up, so no key can be stored. The System Architect sets it (vault secret k12_sis_key).'); end if;
  raise;
end $$;

-- ---------------------------------------------------------------- 5. personal keys: allowed unless the district turns them off
-- Same default as 0201 ("allowed" when the setting is missing). Only the text of the district's choice changes.
create or replace function _ai_personal_on() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(_setting('ai_personal_keys') #>> '{}', 'allowed') <> 'off'
$$;
update settings
   set basis = 'A district choice. "allowed" (the default): a person may save their own AI key, from a provider on K12 Stack''s list, and use it for drafting help on their own work. Everything sent passes the same PII filter as the district''s key, and every suggestion names the model that made it. "off": only the district''s own key or its own model server is used.'
 where key = 'ai_personal_keys';

-- ---------------------------------------------------------------- 6. what the screen did, in the district's AI log
-- Called by the server functions as the signed-in person. Counts and classes only: never the text.
create or replace function ai_outbound_note(p_feature text, p_vendor text, p_model text, p_destination text, p_host text,
  p_outcome text, p_classes text[] default '{}', p_removed jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if current_person_id() is null or current_org() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if coalesce(p_outcome, '') not in ('Sent', 'Removed', 'Refused') or coalesce(p_destination, '') not in ('internal', 'external') then
    return jsonb_build_object('allowed', false, 'reason', 'Not a screen result.');
  end if;
  insert into ai_use_log (person_id, vendor, model, use_case, action, data_categories, outcome, reasons)
  values (current_person_id(), left(p_vendor, 80), left(p_model, 120), left(coalesce(p_feature, 'unknown'), 60), 'outbound.' || lower(p_outcome),
    coalesce((select array_agg(left(c, 40)) from unnest(p_classes[1:10]) c), '{}'),
    case when p_outcome = 'Refused' then 'Denied' else 'Allowed' end,
    jsonb_build_array(jsonb_build_object('destination', p_destination, 'host', left(p_host, 120),
      'removed', (select coalesce(jsonb_object_agg(left(k, 40), least(greatest(v::int, 0), 10000)), '{}')
                    from jsonb_each_text(case when jsonb_typeof(p_removed) = 'object' then p_removed else '{}' end) e(k, v) where v ~ '^\d+$'))));
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- 7. public information: flagged items stay inside
-- Same as 0179, with p_internal: true only when the district has declared its own model server and the service is
-- sending there. Items the keyword rules flag (student, personnel, legal or security material) and a request that is
-- itself about such material go to a model only then, and only where the district's setting is 'policy'.
drop function if exists pir_assist_input(uuid, text, text, text);
create or replace function pir_assist_input(p_request uuid, p_kind text, p_vendor text, p_model text, p_internal boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); o record; r pir_requests; chk jsonb; cats text[]; txt text;
        inside boolean := coalesce(p_internal, false) and exists (select 1 from ai_internal_servers s where s.org_id = current_org());
        flagged text := case when inside then coalesce(_setting('pir_ai_flagged_items') #>> '{}', 'never') else 'never' end;
        items jsonb := '[]'; held int := 0; f pir_found; fc text[]; ok boolean;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from _pir_open_request(p_request); r := o.r;
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  if p_kind not in ('reading', 'item') then return refuse('pir.manage', 'Suggest a reading of the request, or a first look at the found items.'); end if;
  if nullif(trim(coalesce(p_vendor, '')), '') is null or nullif(trim(coalesce(p_model, '')), '') is null then
    return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'No model is connected.'); end if;
  txt := concat_ws(' ', r.summary, r.request_text);
  if p_kind = 'reading' then
    cats := array(select k.ai_category from jsonb_array_elements(_pir_cues(txt)) c join pir_review_categories k on k.key = c ->> 'category');
    if cardinality(cats) > 0 and flagged <> 'policy' then
      return jsonb_build_object('allowed', true, 'use', 'rules', 'why', case when inside then 'The request itself looks like it concerns student, personnel, legal or security material, and the district does not send that to a model.'
        else 'The request itself looks like it concerns student, personnel, legal or security material, which goes only to a model server the district runs itself.' end); end if;
    chk := ai_check(p_vendor, p_model, 'drafting', 'suggest', cats);
    if not (chk ->> 'allowed')::boolean then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'District AI policy does not allow it: ' || (select string_agg(x, ' ') from jsonb_array_elements_text(chk -> 'reasons') x)); end if;
    return jsonb_build_object('allowed', true, 'use', 'model', 'input', jsonb_build_object('request_text', left(r.request_text, 4000), 'summary', r.summary, 'date_from', r.date_from, 'date_to', r.date_to, 'today', _pir_today(),
      'departments', (select coalesce(jsonb_agg(jsonb_build_object('unit', u.id, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'department' and u.id <> 'public_information_office')));
  end if;
  for f in select x.* from pir_found x where x.request = p_request and not exists (select 1 from pir_suggestions s where s.found = x.id) and not exists (select 1 from pir_reviews v where v.found = x.id) order by x.found_at, x.id limit 40 loop
    fc := array(select k.ai_category from jsonb_array_elements(_pir_cues(_pir_item_text(f))) c join pir_review_categories k on k.key = c ->> 'category');
    ok := cardinality(fc) = 0 or (flagged = 'policy' and (ai_check(p_vendor, p_model, 'classification_suggestions', 'suggest', fc) ->> 'allowed')::boolean);
    if ok then items := items || jsonb_build_object('id', f.id, 'title', left(f.title, 300), 'kind', f.kind, 'from', f.meta ->> 'from', 'dated', (f.at at time zone _pir_tz())::date, 'held_by', f.held_by);
    else held := held + 1; end if;
  end loop;
  if jsonb_array_length(items) = 0 then
    return jsonb_build_object('allowed', true, 'use', 'rules', 'why', case when held > 0 then 'Every item waiting looks like student, personnel, legal or security material, and is not sent to a model.' else 'No found item is waiting for a first look.' end); end if;
  chk := ai_check(p_vendor, p_model, 'classification_suggestions', 'suggest', '{}');
  if not (chk ->> 'allowed')::boolean then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'District AI policy does not allow it: ' || (select string_agg(x, ' ') from jsonb_array_elements_text(chk -> 'reasons') x)); end if;
  return jsonb_build_object('allowed', true, 'use', 'model', 'held_back', held,
    'input', jsonb_build_object('request_text', left(r.request_text, 4000), 'summary', r.summary, 'items', items,
      'categories', (select jsonb_agg(jsonb_build_object('key', key, 'label', label) order by sort) from pir_review_categories)));
end $$;

-- ---------------------------------------------------------------- 8. names of the district's own people (R7, "Fix names first")
-- Which phrases in a text going to an outside model are the name of one of this district's people: a student, a staff
-- member, a guardian, a registration's student or adult, a board member, an applicant's reference or a signer. The Edge
-- Function replaces each with [name] (_shared/outbound.js). Two- and three-word runs of the text are compared, ignoring
-- case and punctuation, with "first last" and "last first" for students and the first and last word of a full name.
-- Only phrases already in the text come back, so the answer never adds a name the caller didn't have. Service key only:
-- a signed-in person could otherwise test whether a name belongs to someone enrolled. p_org comes from ai_route on the
-- server, so one district's call never reads another district's names (R2).
create or replace function _ai_first_last(p text) returns text language sql immutable set search_path = public as $$
  select case when btrim(coalesce(p, '')) ~ '\s' then lower(split_part(btrim(p), ' ', 1) || ' ' || regexp_replace(btrim(p), '^.*\s', '')) end
$$;
create index if not exists students_ai_name on students (org_id, lower(first_name || ' ' || last_name));
create index if not exists students_ai_name_reversed on students (org_id, lower(last_name || ' ' || first_name));
create index if not exists people_ai_name on people (org_id, lower(full_name));
create index if not exists people_ai_first_last on people (org_id, _ai_first_last(full_name));
create index if not exists guardians_ai_name on guardians (org_id, lower(full_name));
create index if not exists guardians_ai_first_last on guardians (org_id, _ai_first_last(full_name));

create or replace function ai_names_in_text(p_org uuid, p_text text) returns text[]
language plpgsql security definer set search_path = public as $$
declare w text[]; n int;
begin
  if p_org is null or coalesce(p_text, '') = '' then return '{}'; end if;
  perform set_config('k12.org', p_org::text, true);           -- the row-level wall then shows this district's rows only
  select array_agg(lower(m[1]) order by o) into w
    from regexp_matches(left(p_text, 100000), '([[:alpha:]]+(?:[''-][[:alpha:]]+)*)', 'g') with ordinality as t(m, o);
  n := coalesce(array_length(w, 1), 0);
  if n < 2 then return '{}'; end if;
  return coalesce((
    with c as (select distinct x from (
             select w[i] || ' ' || w[i + 1] as x from generate_series(1, n - 1) i
             union all select w[i] || ' ' || w[i + 1] || ' ' || w[i + 2] from generate_series(1, n - 2) i) s)
    select array_agg(x order by x) from c where
         exists (select 1 from students s where s.org_id = p_org and (lower(s.first_name || ' ' || s.last_name) = c.x or lower(s.last_name || ' ' || s.first_name) = c.x))
      or exists (select 1 from people p where p.org_id = p_org and (lower(p.full_name) = c.x or _ai_first_last(p.full_name) = c.x))
      or exists (select 1 from guardians g where g.org_id = p_org and (lower(g.full_name) = c.x or _ai_first_last(g.full_name) = c.x))
      or exists (select 1 from registrations r where r.org_id = p_org and (lower(r.first_name || ' ' || r.last_name) = c.x
                 or lower(r.last_name || ' ' || r.first_name) = c.x or lower(r.adult_name) = c.x or _ai_first_last(r.adult_name) = c.x))
      or exists (select 1 from board_members b where b.org_id = p_org and (lower(b.name) = c.x or _ai_first_last(b.name) = c.x))
      or exists (select 1 from application_references a where a.org_id = p_org and (lower(a.name) = c.x or _ai_first_last(a.name) = c.x))
      or exists (select 1 from sig_recipients r where r.org_id = p_org and (lower(r.name) = c.x or _ai_first_last(r.name) = c.x))
  ), '{}');
end $$;

-- ---------------------------------------------------------------- the re-encrypt list knows the new sealed column
create or replace function _sis_encrypted_columns() returns table (tbl text, col text) language sql immutable set search_path = public as $$
  values ('discipline_incidents', 'narrative_enc'), ('discipline_students', 'statement_enc'), ('discipline_actions', 'notes_enc'),
         ('restraint_log', 'description_enc'), ('program_cases', 'referral_reason_enc'), ('program_events', 'notes_enc'),
         ('program_plans', 'present_levels_enc'), ('program_plans', 'meeting_notes_enc'),
         ('plan_goals', 'area_enc'), ('plan_goals', 'goal_enc'), ('plan_goals', 'measure_enc'), ('plan_goals', 'baseline_enc'),
         ('plan_goal_progress', 'note_enc'), ('plan_services', 'service_enc'), ('plan_accommodations', 'text_enc'),
         ('ai_personal_keys', 'key_cipher'), ('sig_seal_identities', 'key_cipher'), ('ai_district_keys', 'key_cipher'),
         ('tr_rider_needs', 'note_enc'), ('tr_incidents', 'what_enc'), ('ai_internal_servers', 'key_cipher')
$$;
revoke all on function _sis_encrypted_columns() from public, anon, authenticated;

-- ---------------------------------------------------------------- grants
revoke all on function _ai_provider_hosts(), _ai_provider_host_suffixes(), _ai_private_host(text), _ai_host_ok(text, boolean) from public, anon, authenticated;
grant execute on function ai_internal_server_status(), ai_internal_server_save(text, text, text, text), ai_internal_server_remove(),
  ai_route(), ai_outbound_note(text, text, text, text, text, text, text[], jsonb), pir_assist_input(uuid, text, text, text, boolean) to authenticated;
revoke execute on function ai_internal_server_status(), ai_internal_server_save(text, text, text, text), ai_internal_server_remove(),
  ai_route(), ai_outbound_note(text, text, text, text, text, text, text[], jsonb), pir_assist_input(uuid, text, text, text, boolean) from public, anon;
revoke all on function ai_key_for_call(uuid, uuid, text), ai_names_in_text(uuid, text), _ai_first_last(text) from public, anon, authenticated;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function ai_key_for_call(uuid, uuid, text), ai_names_in_text(uuid, text) to service_role;
  end if;
end $$;

select _hand_functions_to_app();
