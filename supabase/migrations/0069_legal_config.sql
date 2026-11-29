-- Core Legal & Governance Engine, phase 2: each district's own legal configuration.
-- Spec: docs/knowledge-base/legal-governance/12-cross-module-dependencies.md (change lifecycle)
--       and 15-implementation-plan.md (phase 2).
--
-- A district never edits the Texas baseline (0067). It records its own decisions here, behind the
-- organization wall, one versioned change at a time:
--   propose_legal_change  -> impact preview runs; blocked changes are refused
--   approve_legal_change  -> each required role signs; nobody approves their own proposal
--   effective date        -> legal_value() returns the new value from that date
--   rollback_legal_change -> proposes the earlier value again, through the same approvals
-- Nothing here destroys records or changes existing record dates (SG-09).

-- ---------------------------------------------------------------- legal roles
-- Who holds the roles legal settings require. The Superintendent records them; the RMO must cite the
-- board designation (LGC §203.025).
create table legal_role_holders (
  id          uuid primary key default gen_random_uuid(),
  role        text not null check (role in ('records_management_officer', 'legal_counsel', 'board_secretary',
                                           'privacy_officer', 'chief_technology_officer')),
  person_id   uuid not null references people(id),
  reference   text not null,                    -- board minutes, contract or appointment
  assigned_by uuid not null references people(id),
  assigned_at timestamptz not null default now(),
  ended_at    timestamptz
);
select _org_table('legal_role_holders');
create unique index legal_role_holders_active on legal_role_holders (org_id, role, person_id) where ended_at is null;

-- ---------------------------------------------------------------- versions, values, approvals
create table legal_config_versions (
  id               uuid primary key default gen_random_uuid(),
  version          int not null,
  baseline_version text not null references legal_baselines(version),
  setting_key      text not null,
  status           text not null check (status in ('pending_approval', 'approved', 'rejected', 'withdrawn', 'superseded')),
  effective_date   date not null,
  change_reason    text not null,
  impact           jsonb not null,               -- the preview shown when it was proposed
  rollback_of      uuid references legal_config_versions(id),
  proposed_by      uuid not null references people(id),
  proposed_at      timestamptz not null default now(),
  decided_at       timestamptz
);
select _org_table('legal_config_versions');
create unique index legal_config_versions_number on legal_config_versions (org_id, version);
create index legal_config_versions_key on legal_config_versions (org_id, setting_key, status, effective_date);

create table legal_config_values (
  id                     uuid primary key default gen_random_uuid(),
  version_id             uuid not null references legal_config_versions(id) on delete cascade,
  setting_key            text not null,
  value                  jsonb not null,
  decision_reference     text not null,          -- board item, regulation, contract or RMO decision
  policy_document_sha256 text,                   -- the adopted policy, filed once (CLAUDE.md principle 5)
  legal_review_status    text not null default 'not_needed' check (legal_review_status in ('not_needed', 'pending', 'approved', 'rejected')),
  next_review_date       date
);
select _org_table('legal_config_values');
create unique index legal_config_values_one on legal_config_values (version_id, setting_key);

create table legal_config_approvals (
  id          uuid primary key default gen_random_uuid(),
  version_id  uuid not null references legal_config_versions(id) on delete cascade,
  approver    uuid not null references people(id),
  role        text not null,
  decision    text not null check (decision in ('approve', 'reject')),
  note        text,
  decided_at  timestamptz not null default now()
);
select _org_table('legal_config_approvals');
create unique index legal_config_approvals_once on legal_config_approvals (version_id, approver);

-- Staff read the configuration and its history; trustees and signed-out visitors don't. Writes only through the functions below.
create policy legal_role_holders_read on legal_role_holders for select to authenticated using ((select current_level()) between 1 and 5);
create policy legal_config_versions_read on legal_config_versions for select to authenticated using ((select current_level()) between 1 and 5);
create policy legal_config_values_read on legal_config_values for select to authenticated using ((select current_level()) between 1 and 5);
create policy legal_config_approvals_read on legal_config_approvals for select to authenticated using ((select current_level()) between 1 and 5);
grant select on legal_role_holders, legal_config_versions, legal_config_values, legal_config_approvals to authenticated;

-- ---------------------------------------------------------------- helpers
create or replace function _legal_def(p_key text) returns legal_setting_defs
language sql stable security definer set search_path = public as $$
  select * from legal_setting_defs where key = p_key and baseline_version = current_legal_baseline()
$$;

create or replace function _holds_legal_role(p_person uuid, p_role text) returns boolean
language sql stable security definer set search_path = public as $$
  select case p_role
    when 'board_action' then exists (select 1 from people where id = p_person and level = 5)
    else exists (select 1 from legal_role_holders where person_id = p_person and role = p_role and ended_at is null)
  end
$$;

-- People who may propose legal configuration: the Superintendent, a chief, or a holder of a legal role.
-- The System Architect configures structure, not legal policy (CLAUDE.md authority model).
create or replace function _may_propose_legal(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people where id = p_person and level = 5)
      or exists (select 1 from org_units where kind = 'chief' and head_person = p_person)
      or exists (select 1 from legal_role_holders where person_id = p_person and ended_at is null)
$$;

-- The value in effect today: the newest approved version whose date has come, else the baseline default.
create or replace function legal_value(p_key text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select v.value from legal_config_values v join legal_config_versions c on c.id = v.version_id
      where v.setting_key = p_key and c.status = 'approved' and c.effective_date <= current_date
      order by c.effective_date desc, c.version desc limit 1),
    (select data -> 'default_value' from legal_setting_defs where key = p_key and baseline_version = current_legal_baseline()))
$$;

-- Series-scoped settings reach only the modules that hold those series (reference model, DEPT_MODULES).
create or replace function _legal_series_modules(p_series text[]) returns text[]
language sql stable security definer set search_path = public as $$
  select array(select distinct m from (
    select unnest(array['document_management', 'governance', 'backups', 'search_analytics', 'ai_assistant']) m
    union
    select jsonb_array_elements_text(coalesce(map -> d, '[]')) from retention_series s, unnest(s.departments) d,
      (select '{"Student Services":["sis","parent_portal"],"Special Education":["sis","parent_portal"],
                "Campus Administration":["campus","sis"],"Curriculum and Instruction":["lms","sis"],
                "Transportation":["transportation"],"Maintenance and Facilities":["work_orders"],
                "Design and Construction":["projects"],"Finance and Accounting":["business_office"],
                "Purchasing and Procurement":["business_office"],"Human Resources":["hr"],
                "Technology and Information Systems":["technology"],"Superintendent and Board":["governance"],
                "Communications and Public Information":["communications"],"Food Service":["sis"],
                "Athletics":["sis"],"Risk Management and Safety":["governance"]}'::jsonb map) x
     where s.series_number = any (p_series)) q order by m)
$$;

-- Existing records a change reaches. Phase 3 (0070) replaces this with counts from record classifications.
create or replace function _legal_affected_records(p_key text, p_value jsonb) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('count', null, 'note', 'Record classification arrives in phase 3; record counts will show then.')
$$;

-- ---------------------------------------------------------------- impact preview
-- Shown before any significant change is saved (spec §11). Never changes anything.
create or replace function legal_impact_preview(p_key text, p_value jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  d legal_setting_defs := _legal_def(p_key);
  dep jsonb;
  t text := jsonb_typeof(p_value);
  blocked text[] := '{}';
  conflicts jsonb := '[]';
  related text[];
  modules text[];
  workflows text[];
  rules jsonb;
  k text; e jsonb; destroy_by text[];
begin
  if d.key is null then
    return jsonb_build_object('setting', p_key, 'blocked', true, 'blocked_reasons', jsonb_build_array('No such legal setting.'));
  end if;
  select data into dep from legal_setting_deps where baseline_version = d.baseline_version and key = p_key;

  -- 1. Type and allowed values
  if d.value_type = 'boolean' and t <> 'boolean' then blocked := array_append(blocked, ('Enter true or false.')::text); end if;
  if d.value_type = 'number' and t <> 'number' then blocked := array_append(blocked, ('Enter a number.')::text); end if;
  if d.value_type in ('text', 'enum') and t <> 'string' then blocked := array_append(blocked, ('Enter text.')::text); end if;
  if d.value_type = 'list' and t <> 'array' then blocked := array_append(blocked, ('Enter a list.')::text); end if;
  if d.value_type in ('object', 'person') and t <> 'object' then blocked := array_append(blocked, ('Enter an object.')::text); end if;
  if d.value_type = 'enum' and jsonb_typeof(d.data -> 'allowed_values') = 'array' and not (d.data -> 'allowed_values') @> jsonb_build_array(p_value) then
    blocked := array_append(blocked, (format('Choose one of: %s.', (select string_agg(x, ', ') from jsonb_array_elements_text(d.data -> 'allowed_values') x)))::text);
  end if;
  if d.value_type = 'list' and t = 'array' and jsonb_typeof(d.data -> 'allowed_values') = 'array'
     and exists (select 1 from jsonb_array_elements(p_value) x where not (d.data -> 'allowed_values') @> jsonb_build_array(x)) then
    blocked := array_append(blocked, ('The list has values that aren''t allowed.')::text);
  end if;

  -- 2. Authority: some settings are law, not district choices
  if not d.district_modifiable then
    blocked := array_append(blocked, (format('This is a %s; the district can''t change it.', replace(d.category, '_', ' ')))::text);
  end if;

  -- 3. Setting-specific rules
  if p_key = 'holds.triggers' and t = 'object' then
    foreach k in array array['filed_litigation', 'public_information_request', 'audit'] loop
      if coalesce(p_value ->> k, 'automatic') = 'none' then
        blocked := array_append(blocked, (format('"%s" can''t be set to no hold (LGC §202.002; 13 TAC §7.131).', k))::text);
      end if;
    end loop;
  end if;
  if p_key = 'holds.release_authority' and t = 'array' and (p_value ? 'ai' or p_value ? 'system_architect') then
    blocked := array_append(blocked, ('AI and the System Architect can never release a hold (SG-03).')::text);
  end if;
  if p_key = 'records.local_extensions' and t = 'object' then
    select record_series into destroy_by from legal_rules where baseline_version = d.baseline_version and rule_id = 'R-TX-REC-017';
    for k, e in select * from jsonb_each(p_value) loop
      if not exists (select 1 from retention_series where series_number = k) then
        blocked := array_append(blocked, (format('%s isn''t a series in the baseline.', k))::text);
      elsif k = any (destroy_by) then
        blocked := array_append(blocked, (format('%s must be destroyed by a deadline; it can''t be extended (CF-002).', k))::text);
        conflicts := conflicts || jsonb_build_object('conflict', 'CF-002', 'series', k, 'rules', jsonb_build_array('R-TX-REC-002', 'R-TX-REC-017'));
      elsif jsonb_typeof(e -> 'extra_years') <> 'number' or (e ->> 'extra_years')::numeric <= 0 then
        blocked := array_append(blocked, (format('%s: an extension must add years. Districts may lengthen retention, never shorten it (LGC §203.042).', k))::text);
      end if;
    end loop;
  end if;
  if p_key = 'records.av_interpretations' and t = 'object' then
    for k, e in select * from jsonb_each(p_value) loop
      if not exists (select 1 from retention_series where series_number = k and retention_period like 'AV%') then
        blocked := array_append(blocked, (format('%s isn''t an AV series.', k))::text);
      elsif not (d.data -> 'allowed_values') @> jsonb_build_array(e -> 'interpretation') then
        blocked := array_append(blocked, (format('%s: choose an allowed AV interpretation.', k))::text);
      elsif exists (select 1 from unnest(array['responsible_authority', 'rationale', 'departments', 'approval_date', 'next_review_date']) f
                     where coalesce(e ->> f, '') in ('', '[]')) then
        blocked := array_append(blocked, (format('%s: record the responsible authority, rationale, departments, approval date and next review date.', k))::text);
      end if;
    end loop;
  end if;

  -- 4. Reach: related settings (both directions, transitively), modules, workflows, rules
  with recursive r(skey) as (
    select p_key
    union
    select y.n from r, legal_setting_deps x,
      lateral (select jsonb_array_elements_text(x.data -> 'dependent_settings') union select jsonb_array_elements_text(x.data -> 'depended_on_by')) y(n)
     where x.baseline_version = d.baseline_version and x.key = r.skey)
  select array_agg(r.skey order by r.skey) into related from r where r.skey <> p_key;
  if p_key in ('records.local_extensions', 'records.av_interpretations') and t = 'object' then
    modules := _legal_series_modules(array(select jsonb_object_keys(p_value)));
  else
    select array_agg(distinct m order by m) into modules
      from legal_setting_defs s, jsonb_array_elements_text(s.data -> 'affected_modules') m
     where s.baseline_version = d.baseline_version and s.key = any (array_append(coalesce(related, '{}'), p_key));
  end if;
  select array_agg(distinct w order by w) into workflows
    from legal_setting_defs s, jsonb_array_elements_text(s.data -> 'affected_workflows') w
   where s.baseline_version = d.baseline_version and s.key = any (array_append(coalesce(related, '{}'), p_key));
  select coalesce(jsonb_agg(jsonb_build_object('rule_id', r.rule_id, 'citation', r.citation, 'verification_status', r.verification_status) order by r.rule_id), '[]')
    into rules from legal_rules r
   where r.baseline_version = d.baseline_version and r.rule_id in (select jsonb_array_elements_text(dep -> 'governing_rules'));

  return jsonb_build_object(
    'setting', p_key,
    'name', d.name,
    'what_changes', format('%s: %s → %s', d.name, legal_value(p_key)::text, p_value::text),
    'old_value', legal_value(p_key),
    'new_value', p_value,
    'why_it_matters', d.data ->> 'legal_significance',
    'explanation', d.data ->> 'explanation',
    'operational_consequence', d.data ->> 'operational_consequence',
    'category', d.category,
    'mandatory_or_discretionary', case d.category when 'mandatory_legal_requirement' then 'mandatory' when 'regulatory_requirement' then 'mandatory'
                                                  when 'unresolved_legal_interpretation' then 'unresolved' else 'discretionary' end,
    'legal_review', d.legal_review,
    'authority', rules,
    'affected_modules', coalesce(to_jsonb(modules), '[]'),
    'affected_workflows', coalesce(to_jsonb(workflows), '[]'),
    'related_settings', coalesce(to_jsonb(related), '[]'),
    'affected_records', _legal_affected_records(p_key, p_value),
    'historical_records_affected', d.significant_change,
    'retroactive_policy', legal_value('records.retroactive_change_policy'),
    'additional_approvals', coalesce(dep -> 'required_approvals', '[]'),
    'migration_needed', d.significant_change,
    'migration_behavior', d.data ->> 'migration_behavior',
    'rollback_behavior', d.data ->> 'rollback_behavior',
    'conflicts', conflicts,
    'blocked', cardinality(blocked) > 0,
    'blocked_reasons', to_jsonb(blocked));
end $$;

-- ---------------------------------------------------------------- lifecycle
create or replace function assign_legal_role(p_role text, p_person uuid, p_reference text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not exists (select 1 from people where id = me and level = 5) then
    return refuse('legal.role.assign', 'Only the Superintendent records who holds a legal role.', p_role);
  end if;
  if coalesce(trim(p_reference), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Cite the designation: board minutes, contract or appointment.');
  end if;
  if not exists (select 1 from people where id = p_person and level between 1 and 5) then
    return jsonb_build_object('allowed', false, 'reason', 'Legal roles go to district staff.');
  end if;
  insert into legal_role_holders (role, person_id, reference, assigned_by) values (p_role, p_person, p_reference, me)
    on conflict do nothing;
  perform write_audit('legal.role.assign', 'Allowed', format('%s → %s (%s)', p_role, p_person, p_reference));
  return jsonb_build_object('allowed', true);
exception when check_violation then
  return jsonb_build_object('allowed', false, 'reason', 'Unknown legal role.');
end $$;

create or replace function propose_legal_change(p_key text, p_value jsonb, p_reason text, p_decision_reference text,
                                                p_effective_date date default current_date, p_policy_sha256 text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  me uuid := current_person_id();
  d legal_setting_defs := _legal_def(p_key);
  preview jsonb;
  vid uuid;
  n int;
begin
  if not _may_propose_legal(me) then
    return refuse('legal.config.propose', 'Only the Superintendent, a chief or a holder of a legal role proposes legal settings.', p_key);
  end if;
  if coalesce(trim(p_reason), '') = '' or coalesce(trim(p_decision_reference), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Give a reason and the decision it comes from (board item, regulation, contract or RMO decision).');
  end if;
  if p_effective_date < current_date then
    return jsonb_build_object('allowed', false, 'reason', 'A change can''t take effect in the past (SG-09).');
  end if;
  preview := legal_impact_preview(p_key, p_value);
  if (preview ->> 'blocked')::boolean then
    perform write_audit('legal.config.propose', 'Denied', format('%s: %s', p_key, preview -> 'blocked_reasons'));
    return jsonb_build_object('allowed', false, 'reason', preview -> 'blocked_reasons' ->> 0, 'impact', preview);
  end if;
  select coalesce(max(version), 0) + 1 into n from legal_config_versions;
  insert into legal_config_versions (version, baseline_version, setting_key, status, effective_date, change_reason, impact, proposed_by)
  values (n, d.baseline_version, p_key, 'pending_approval', p_effective_date, p_reason, preview, me) returning id into vid;
  insert into legal_config_values (version_id, setting_key, value, decision_reference, policy_document_sha256, legal_review_status)
  values (vid, p_key, p_value, p_decision_reference, p_policy_sha256, case when d.legal_review = 'required' then 'pending' else 'not_needed' end);
  perform write_audit('legal.config.propose', 'Allowed', format('v%s %s: %s → %s', n, p_key, preview -> 'old_value', p_value));
  perform _publish('core.legal_config.proposed', jsonb_build_object('version', n, 'id', vid, 'key', p_key), null);
  return jsonb_build_object('allowed', true, 'id', vid, 'version', n, 'impact', preview,
                            'approvals_needed', preview -> 'additional_approvals');
end $$;

-- Roles still missing on a pending version.
create or replace function legal_change_missing_roles(p_version uuid) returns text[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(r order by r), '{}') from legal_config_versions c,
    jsonb_array_elements_text(c.impact -> 'additional_approvals') r
   where c.id = p_version
     and not exists (select 1 from legal_config_approvals a where a.version_id = c.id and a.decision = 'approve' and a.role = r)
$$;

create or replace function approve_legal_change(p_version uuid, p_role text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); c legal_config_versions; missing text[];
begin
  select * into c from legal_config_versions where id = p_version for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such change.'); end if;
  if c.status <> 'pending_approval' then return jsonb_build_object('allowed', false, 'reason', format('This change is %s.', replace(c.status, '_', ' '))); end if;
  if c.proposed_by = me then return refuse('legal.config.approve', 'No one approves their own proposal.', c.setting_key); end if;
  if exists (select 1 from people where id = me and level = 6) then
    return refuse('legal.config.approve', 'The System Architect never approves.', c.setting_key);
  end if;
  if not (c.impact -> 'additional_approvals') ? p_role then
    return jsonb_build_object('allowed', false, 'reason', format('This change doesn''t need a %s approval.', replace(p_role, '_', ' ')));
  end if;
  if not _holds_legal_role(me, p_role) then
    return refuse('legal.config.approve', format('You don''t hold the %s role.', replace(p_role, '_', ' ')), c.setting_key);
  end if;
  if p_role = 'board_action' and coalesce(trim(p_note), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Cite the board action (meeting date and item).');
  end if;
  if exists (select 1 from legal_config_approvals where version_id = p_version and approver = me) then
    return jsonb_build_object('allowed', false, 'reason', 'You''ve already signed this change. Each role needs a different person.');
  end if;
  insert into legal_config_approvals (version_id, approver, role, decision, note) values (p_version, me, p_role, 'approve', p_note);
  missing := legal_change_missing_roles(p_version);
  if cardinality(missing) = 0 then
    update legal_config_versions set status = 'approved', decided_at = now() where id = p_version;
    update legal_config_values set legal_review_status = case when legal_review_status = 'pending' then 'approved' else legal_review_status end
     where version_id = p_version;
    -- Earlier approved versions of the same setting stay as history; legal_value picks by effective date.
    perform _publish('core.legal_config.approved', jsonb_build_object('version', c.version, 'id', c.id, 'key', c.setting_key,
                                                                      'effective_date', c.effective_date), null);
  end if;
  perform write_audit('legal.config.approve', 'Allowed', format('v%s %s as %s', c.version, c.setting_key, p_role));
  return jsonb_build_object('allowed', true, 'status', case when cardinality(missing) = 0 then 'approved' else 'pending_approval' end,
                            'still_needed', to_jsonb(missing));
end $$;

create or replace function reject_legal_change(p_version uuid, p_role text, p_note text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); c legal_config_versions;
begin
  select * into c from legal_config_versions where id = p_version for update;
  if not found or c.status <> 'pending_approval' then return jsonb_build_object('allowed', false, 'reason', 'Only a pending change can be rejected.'); end if;
  if c.proposed_by = me then
    update legal_config_versions set status = 'withdrawn', decided_at = now() where id = p_version;
    perform write_audit('legal.config.withdraw', 'Allowed', format('v%s %s', c.version, c.setting_key));
    return jsonb_build_object('allowed', true, 'status', 'withdrawn');
  end if;
  if not ((c.impact -> 'additional_approvals') ? p_role and _holds_legal_role(me, p_role)) then
    return refuse('legal.config.reject', 'Only a required approver can reject this change.', c.setting_key);
  end if;
  if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why.'); end if;
  insert into legal_config_approvals (version_id, approver, role, decision, note) values (p_version, me, p_role, 'reject', p_note);
  update legal_config_versions set status = 'rejected', decided_at = now() where id = p_version;
  perform write_audit('legal.config.reject', 'Allowed', format('v%s %s: %s', c.version, c.setting_key, p_note));
  return jsonb_build_object('allowed', true, 'status', 'rejected');
end $$;

-- Roll back = propose the value that was in effect before that version, through the same approvals.
create or replace function rollback_legal_change(p_version uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare c legal_config_versions; prior jsonb; res jsonb;
begin
  select * into c from legal_config_versions where id = p_version;
  if not found or c.status <> 'approved' then return jsonb_build_object('allowed', false, 'reason', 'Only an approved change can be rolled back.'); end if;
  select v.value into prior from legal_config_values v join legal_config_versions x on x.id = v.version_id
   where x.setting_key = c.setting_key and x.status = 'approved' and x.id <> c.id
     and (x.effective_date, x.version) < (c.effective_date, c.version)
   order by x.effective_date desc, x.version desc limit 1;
  prior := coalesce(prior, (_legal_def(c.setting_key)).data -> 'default_value');
  res := propose_legal_change(c.setting_key, prior, concat('Rollback of v', c.version, ': ', p_reason), concat('Rollback of v', c.version));
  if (res ->> 'allowed')::boolean then
    update legal_config_versions set rollback_of = c.id where id = (res ->> 'id')::uuid;
  end if;
  return res;
end $$;

-- What the Legal & Compliance screens list: each setting with its current value, pending changes and status.
create or replace function legal_settings_overview(p_section text default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'key', d.key, 'name', d.name, 'category', d.category, 'section', d.ui_section,
           'current_value', legal_value(d.key), 'default_value', d.data -> 'default_value',
           'district_modifiable', d.district_modifiable, 'legal_review', d.legal_review,
           'explanation', d.data ->> 'explanation', 'affected_modules', d.data -> 'affected_modules',
           'last_change', (select jsonb_build_object('version', c.version, 'status', c.status, 'effective_date', c.effective_date,
                                                     'proposed_by', c.proposed_by, 'proposed_at', c.proposed_at)
                             from legal_config_versions c where c.setting_key = d.key order by c.version desc limit 1),
           'pending', exists (select 1 from legal_config_versions c where c.setting_key = d.key and c.status = 'pending_approval'))
         order by d.ui_section, d.key), '[]')
    from legal_setting_defs d
   where d.baseline_version = current_legal_baseline() and (p_section is null or d.ui_section = p_section)
     and (select current_level()) between 1 and 5
$$;

revoke all on function legal_value(text), legal_impact_preview(text, jsonb), assign_legal_role(text, uuid, text),
  propose_legal_change(text, jsonb, text, text, date, text), approve_legal_change(uuid, text, text),
  reject_legal_change(uuid, text, text), rollback_legal_change(uuid, text), legal_change_missing_roles(uuid),
  legal_settings_overview(text), _legal_def(text), _holds_legal_role(uuid, text), _may_propose_legal(uuid),
  _legal_series_modules(text[]), _legal_affected_records(text, jsonb) from public, anon;
grant execute on function legal_value(text), legal_impact_preview(text, jsonb), assign_legal_role(text, uuid, text),
  propose_legal_change(text, jsonb, text, text, date, text), approve_legal_change(uuid, text, text),
  reject_legal_change(uuid, text, text), rollback_legal_change(uuid, text), legal_change_missing_roles(uuid),
  legal_settings_overview(text) to authenticated;

select _hand_functions_to_app();
